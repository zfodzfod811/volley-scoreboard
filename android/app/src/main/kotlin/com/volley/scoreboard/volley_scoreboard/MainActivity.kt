package com.volley.scoreboard.volley_scoreboard

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private var methodChannel: MethodChannel? = null
    private var ttsManager: VolleyTtsManager? = null
    private lateinit var storageManager: MatchStorageManager
    private lateinit var screenManager: ScreenManager

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        storageManager = MatchStorageManager(this)
        screenManager = ScreenManager(this)
        screenManager.enableTapjackingProtection()

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        methodChannel = channel

        ttsManager = VolleyTtsManager(this) { statusMap ->
            runOnUiThread {
                channel.invokeMethod("onTtsStatusChanged", statusMap)
            }
        }

        channel.setMethodCallHandler(::handleMethodCall)
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                // --- Text-To-Speech ---
                "ttsInit" -> {
                    ttsManager?.initialize()
                    result.success(ttsManager?.getStatus())
                }
                "ttsGetStatus" -> {
                    result.success(ttsManager?.getStatus())
                }
                "ttsGetVoices" -> {
                    result.success(ttsManager?.getSortedVoices() ?: emptyList<Map<String, Any?>>())
                }
                "ttsSetVoice" -> {
                    val voiceName = call.argument<String>("voiceName")
                    val localeTag = call.argument<String>("locale")
                    val ok = ttsManager?.setVoice(voiceName, localeTag) ?: false
                    result.success(ok)
                }
                "ttsSpeak" -> {
                    val text = call.argument<String>("text")
                    if (text == null) {
                        result.error("INVALID_ARGS", "text is required", null)
                        return
                    }
                    val rawVolume = call.argument<Double>("volume") ?: 1.0
                    val rawRate = call.argument<Double>("rate") ?: 1.0
                    val rawPitch = call.argument<Double>("pitch") ?: 1.0
                    if (!rawVolume.isFinite() || !rawRate.isFinite() || !rawPitch.isFinite()) {
                        result.error("INVALID_ARGS", "Audio parameters must be finite", null)
                        return
                    }
                    val voiceName = call.argument<String>("voiceName")
                    val localeTag = call.argument<String>("locale")
                    val ok = ttsManager?.speak(
                        text = text,
                        volume = rawVolume.toFloat(),
                        rate = rawRate.toFloat(),
                        pitch = rawPitch.toFloat(),
                        voiceName = voiceName,
                        localeTag = localeTag,
                    ) ?: false
                    result.success(ok)
                }
                "ttsStop" -> {
                    ttsManager?.stop()
                    result.success(true)
                }
                "ttsOpenSettings" -> {
                    val ok = ttsManager?.openTtsSettings() ?: false
                    result.success(ok)
                }

                // --- Local Persistence (Keystore HMAC-protected SharedPreferences) ---
                "storageSave" -> {
                    val key = call.argument<String>("key")
                    val value = call.argument<String>("value")
                    if (key.isNullOrBlank() || value == null) {
                        result.error("INVALID_ARGS", "Valid key and value are required", null)
                    } else {
                        result.success(storageManager.saveString(key, value))
                    }
                }
                "storageLoad" -> {
                    val key = call.argument<String>("key")
                    if (key.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "Valid key is required", null)
                    } else {
                        result.success(storageManager.loadString(key))
                    }
                }
                "storageRemove" -> {
                    val key = call.argument<String>("key")
                    if (key.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "Valid key is required", null)
                    } else {
                        result.success(storageManager.removeKey(key))
                    }
                }

                // --- Screen & Orientation ---
                "screenSetFullscreen" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    screenManager.setFullscreen(enabled)
                    result.success(true)
                }
                "screenSetOrientation" -> {
                    val mode = call.argument<String>("mode") ?: "auto"
                    screenManager.setOrientation(mode)
                    result.success(true)
                }
                "screenSetKeepOn" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: true
                    screenManager.setKeepScreenOn(enabled)
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        } catch (_: Exception) {
            result.error("INTERNAL_ERROR", "Operation failed safely", null)
        }
    }

    override fun onDestroy() {
        ttsManager?.shutdown()
        ttsManager = null
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL_NAME = "com.volley.scoreboard/native"
    }
}
