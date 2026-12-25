package com.volley.scoreboard.volley_scoreboard

import android.content.Context
import android.content.SharedPreferences
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.nio.charset.StandardCharsets
import java.security.KeyStore
import java.security.MessageDigest
import javax.crypto.KeyGenerator
import javax.crypto.Mac
import javax.crypto.SecretKey

/**
 * Security-hardened local persistence using Android SharedPreferences (MODE_PRIVATE)
 * with strict key allowlisting, payload size limits, and Android Keystore-backed
 * HMAC-SHA256 tamper detection.
 */
class MatchStorageManager(context: Context) {

    private val prefs: SharedPreferences = context.applicationContext.getSharedPreferences(
        PREFS_NAME,
        Context.MODE_PRIVATE,
    )

    private fun getOrCreateHmacKey(): SecretKey? {
        return try {
            val keyStore = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
            val existing = keyStore.getKey(KEY_ALIAS, null)
            if (existing is SecretKey) return existing

            val generator = KeyGenerator.getInstance(
                KeyProperties.KEY_ALGORITHM_HMAC_SHA256,
                ANDROID_KEYSTORE,
            )
            val spec = KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_SIGN or KeyProperties.PURPOSE_VERIFY,
            )
                .setDigests(KeyProperties.DIGEST_SHA256)
                .build()
            generator.init(spec)
            generator.generateKey()
        } catch (_: Exception) {
            null
        }
    }

    private fun computeHmac(key: String, value: String): String? {
        val secretKey = getOrCreateHmacKey() ?: return null
        return try {
            val mac = Mac.getInstance(HMAC_ALGORITHM).apply { init(secretKey) }
            // Bind the key name and value together so payloads cannot be swapped between keys.
            val payload = "$key:$value".toByteArray(StandardCharsets.UTF_8)
            val digest = mac.doFinal(payload)
            Base64.encodeToString(digest, Base64.NO_WRAP)
        } catch (_: Exception) {
            null
        }
    }

    fun saveString(key: String, value: String): Boolean {
        if (key !in ALLOWED_KEYS) return false
        val bytes = value.toByteArray(StandardCharsets.UTF_8)
        if (bytes.size > MAX_VALUE_BYTES) return false

        val macTag = computeHmac(key, value) ?: return false
        return prefs.edit()
            .putString(key, value)
            .putString(hmacKeyFor(key), macTag)
            .commit()
    }

    fun loadString(key: String): String? {
        if (key !in ALLOWED_KEYS) return null
        val value = prefs.getString(key, null) ?: return null
        val storedMac = prefs.getString(hmacKeyFor(key), null)

        // Reject unsigned entries so deleting the HMAC key cannot bypass integrity verification.
        if (storedMac.isNullOrBlank()) {
            removeKey(key)
            return null
        }

        val expectedMac = computeHmac(key, value)
        if (expectedMac == null) {
            return null
        }

        val isValid = MessageDigest.isEqual(
            storedMac.toByteArray(StandardCharsets.UTF_8),
            expectedMac.toByteArray(StandardCharsets.UTF_8),
        )
        if (!isValid) {
            // Tampering or corruption detected: wipe entry and fail safely to defaults.
            removeKey(key)
            return null
        }
        return value
    }

    fun removeKey(key: String): Boolean {
        if (key !in ALLOWED_KEYS) return false
        return prefs.edit()
            .remove(key)
            .remove(hmacKeyFor(key))
            .commit()
    }

    private fun hmacKeyFor(key: String): String = "${key}__hmac"

    companion object {
        private const val PREFS_NAME = "volley_scoreboard_storage"
        private const val ANDROID_KEYSTORE = "AndroidKeyStore"
        private const val KEY_ALIAS = "volley_score_hmac_v1"
        private const val HMAC_ALGORITHM = "HmacSHA256"
        private const val MAX_VALUE_BYTES = 256 * 1024

        private val ALLOWED_KEYS = setOf(
            "match_state_json_v1",
            "tts_settings_json_v1",
        )
    }
}
