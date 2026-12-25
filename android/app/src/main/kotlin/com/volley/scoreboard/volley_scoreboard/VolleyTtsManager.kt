package com.volley.scoreboard.volley_scoreboard

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.Voice
import java.util.Locale
import java.util.UUID

/**
 * Security-hardened native TextToSpeech manager with input sanitization, length limits,
 * finite float validation, strict voice/locale allowlist regexes, safe intent checks,
 * and immediate QUEUE_FLUSH cancellation to prevent overlapping speech.
 */
class VolleyTtsManager(
    private val context: Context,
    private val onStatusChanged: (Map<String, Any?>) -> Unit,
) : TextToSpeech.OnInitListener {

    @Volatile
    private var tts: TextToSpeech? = null
    @Volatile
    private var isInitialized = false
    @Volatile
    private var isInitializing = false
    private var initError: String? = null
    private var hasArabicSupport = false
    private var selectedVoiceName: String? = null
    private var selectedLocaleTag: String? = null

    init {
        initialize()
    }

    fun initialize() {
        if (isInitializing) return
        isInitializing = true
        initError = null
        try {
            tts?.shutdown()
            tts = TextToSpeech(context.applicationContext, this)
        } catch (_: Exception) {
            isInitializing = false
            isInitialized = false
            initError = "Unable to initialize TextToSpeech"
            emitStatus()
        }
    }

    override fun onInit(status: Int) {
        isInitializing = false
        val engine = tts
        if (status != TextToSpeech.SUCCESS || engine == null) {
            isInitialized = false
            hasArabicSupport = false
            initError = "Unable to initialize TextToSpeech engine"
            emitStatus()
            return
        }

        isInitialized = true
        initError = null

        engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) {}
            override fun onDone(utteranceId: String?) {}
            @Deprecated("Deprecated in Java")
            override fun onError(utteranceId: String?) {}
        })

        val preferredLocales = listOf(
            Locale.forLanguageTag("ar-IQ"),
            Locale.forLanguageTag("ar-SA"),
            Locale.forLanguageTag("ar-EG"),
            Locale.forLanguageTag("ar-JO"),
            Locale.forLanguageTag("ar-AE"),
            Locale.forLanguageTag("ar"),
        )

        var matchedLocale: Locale? = null
        for (locale in preferredLocales) {
            val result = engine.isLanguageAvailable(locale)
            if (result >= TextToSpeech.LANG_AVAILABLE) {
                matchedLocale = locale
                break
            }
        }

        if (matchedLocale != null) {
            engine.language = matchedLocale
            hasArabicSupport = true
            selectedLocaleTag = matchedLocale.toLanguageTag()
            selectedVoiceName = engine.voice?.name
        } else {
            val firstArabicVoice = getSortedVoices().firstOrNull { it["isArabic"] == true }
            if (firstArabicVoice != null) {
                hasArabicSupport = true
                setVoice(
                    firstArabicVoice["name"] as? String,
                    firstArabicVoice["locale"] as? String,
                )
            } else {
                hasArabicSupport = false
            }
        }

        emitStatus()
    }

    fun getStatus(): Map<String, Any?> = mapOf(
        "ready" to isInitialized,
        "hasArabic" to hasArabicSupport,
        "voiceName" to selectedVoiceName,
        "locale" to selectedLocaleTag,
        "error" to initError,
    )

    private fun emitStatus() {
        onStatusChanged(getStatus())
    }

    fun getSortedVoices(): List<Map<String, Any?>> {
        val engine = tts ?: return emptyList()
        val rawVoices: Set<Voice> = try {
            engine.voices ?: emptySet()
        } catch (_: Exception) {
            emptySet()
        }

        val mapped = rawVoices.map { voice ->
            val locale = voice.locale ?: Locale.ROOT
            val langCode = locale.language.lowercase(Locale.ROOT)
            val isArabic = langCode == "ar" || langCode.startsWith("ar-")
            val label = buildFriendlyLabel(locale, voice)
            mapOf(
                "name" to voice.name,
                "locale" to locale.toLanguageTag(),
                "label" to label,
                "isArabic" to isArabic,
                "isNetwork" to voice.isNetworkConnectionRequired,
                "quality" to voice.quality,
            )
        }

        return mapped.sortedWith(
            compareByDescending<Map<String, Any?>> { it["isArabic"] == true }
                .thenBy { it["isNetwork"] == true }
                .thenByDescending { (it["quality"] as? Int) ?: 0 }
                .thenBy { it["label"] as? String ?: "" },
        )
    }

    fun setVoice(voiceName: String?, localeTag: String?): Boolean {
        val engine = tts ?: return false
        if (!isInitialized) return false

        try {
            if (!voiceName.isNullOrBlank()) {
                if (!VOICE_NAME_REGEX.matches(voiceName)) return false
                val targetVoice = engine.voices?.firstOrNull { it.name == voiceName }
                if (targetVoice != null) {
                    val code = engine.setVoice(targetVoice)
                    if (code == TextToSpeech.SUCCESS) {
                        selectedVoiceName = targetVoice.name
                        selectedLocaleTag = targetVoice.locale?.toLanguageTag()
                        hasArabicSupport = hasArabicSupport ||
                            (targetVoice.locale?.language?.lowercase(Locale.ROOT) == "ar")
                        emitStatus()
                        return true
                    }
                }
            }

            if (!localeTag.isNullOrBlank()) {
                if (!LOCALE_TAG_REGEX.matches(localeTag)) return false
                val locale = Locale.forLanguageTag(localeTag)
                val code = engine.setLanguage(locale)
                if (code >= TextToSpeech.LANG_AVAILABLE) {
                    selectedLocaleTag = locale.toLanguageTag()
                    selectedVoiceName = engine.voice?.name
                    if (locale.language.lowercase(Locale.ROOT) == "ar") {
                        hasArabicSupport = true
                    }
                    emitStatus()
                    return true
                }
            }
        } catch (_: Exception) {
            return false
        }
        return false
    }

    fun speak(
        text: String,
        volume: Float = 1.0f,
        rate: Float = 1.0f,
        pitch: Float = 1.0f,
        voiceName: String? = null,
        localeTag: String? = null,
    ): Boolean {
        val sanitized = sanitizeSpeechText(text)
        if (sanitized.isEmpty()) return false
        val engine = tts ?: return false
        if (!isInitialized) return false

        try {
            if (!voiceName.isNullOrBlank() && voiceName != selectedVoiceName) {
                setVoice(voiceName, localeTag)
            } else if (!localeTag.isNullOrBlank() && localeTag != selectedLocaleTag) {
                setVoice(null, localeTag)
            }

            val safeRate = if (rate.isFinite()) rate.coerceIn(0.4f, 2.0f) else 1.0f
            val safePitch = if (pitch.isFinite()) pitch.coerceIn(0.6f, 1.5f) else 1.0f
            val safeVolume = if (volume.isFinite()) volume.coerceIn(0.0f, 1.0f) else 1.0f

            engine.setSpeechRate(safeRate)
            engine.setPitch(safePitch)

            // Cut off prior speech immediately so rapid calls never overlap.
            engine.stop()

            val params = Bundle().apply {
                putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, safeVolume)
            }
            val utteranceId = "volley_${UUID.randomUUID()}"
            val result = engine.speak(sanitized, TextToSpeech.QUEUE_FLUSH, params, utteranceId)
            return result == TextToSpeech.SUCCESS
        } catch (_: Exception) {
            return false
        }
    }

    fun stop() {
        try {
            tts?.stop()
        } catch (_: Exception) {
            // Safe no-op.
        }
    }

    fun openTtsSettings(): Boolean {
        return try {
            val intent = Intent(ACTION_TTS_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (intent.resolveActivity(context.packageManager) == null) {
                return false
            }
            context.startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        } catch (_: Exception) {
            false
        }
    }

    fun shutdown() {
        try {
            tts?.stop()
            tts?.shutdown()
        } catch (_: Exception) {
            // Safe cleanup.
        } finally {
            tts = null
            isInitialized = false
        }
    }

    private fun sanitizeSpeechText(raw: String): String {
        val stripped = raw
            .replace(CONTROL_AND_BIDI_REGEX, " ")
            .replace(MULTI_SPACE_REGEX, " ")
            .trim()
        return if (stripped.length > MAX_TTS_LENGTH) {
            stripped.substring(0, MAX_TTS_LENGTH)
        } else {
            stripped
        }
    }

    private fun buildFriendlyLabel(locale: Locale, voice: Voice): String {
        val lang = locale.language.lowercase(Locale.ROOT)
        val country = locale.country.uppercase(Locale.ROOT)
        val base = if (lang == "ar") {
            val dialect = when (country) {
                "IQ" -> "العراق"
                "SA" -> "السعودية"
                "EG" -> "مصر"
                "JO" -> "الأردن"
                "AE" -> "الإمارات"
                "KW" -> "الكويت"
                "QA" -> "قطر"
                "BH" -> "البحرين"
                "OM" -> "عُمان"
                "LB" -> "لبنان"
                "SY" -> "سوريا"
                "PS" -> "فلسطين"
                "YE" -> "اليمن"
                "MA" -> "المغرب"
                "DZ" -> "الجزائر"
                "TN" -> "تونس"
                "LY" -> "ليبيا"
                "SD" -> "السودان"
                else -> "فصحى / عام"
            }
            "العربية ($dialect)"
        } else {
            "${locale.displayLanguage} (${locale.toLanguageTag()})"
        }

        val modeTag = if (voice.isNetworkConnectionRequired) "Online" else "Local"
        val shortVoice = voice.name
            .substringAfterLast('-')
            .substringAfterLast('_')
            .uppercase(Locale.ROOT)
            .take(12)
        return "$base • $modeTag • $shortVoice"
    }

    companion object {
        private const val ACTION_TTS_SETTINGS = "com.android.settings.TTS_SETTINGS"
        private const val MAX_TTS_LENGTH = 400
        private val CONTROL_AND_BIDI_REGEX = Regex("[\\u0000-\\u001F\\u007F\\u200B-\\u200F\\u202A-\\u202E\\u2066-\\u2069\\uFEFF]")
        private val MULTI_SPACE_REGEX = Regex("\\s+")
        private val VOICE_NAME_REGEX = Regex("^[a-zA-Z0-9._:-]{1,128}$")
        private val LOCALE_TAG_REGEX = Regex("^[a-zA-Z]{2,3}(-[a-zA-Z0-9]{2,8})*$")
    }
}
