package com.volley.scoreboard.volley_scoreboard

import android.content.Context
import android.content.SharedPreferences

/**
 * Persists match state, event history, team customization, and TTS preferences
 * locally on Android using SharedPreferences.
 */
class MatchStorageManager(context: Context) {

    private val prefs: SharedPreferences = context.applicationContext.getSharedPreferences(
        PREFS_NAME,
        Context.MODE_PRIVATE,
    )

    fun saveString(key: String, value: String): Boolean {
        return prefs.edit().putString(key, value).commit()
    }

    fun loadString(key: String): String? {
        return prefs.getString(key, null)
    }

    fun removeKey(key: String): Boolean {
        return prefs.edit().remove(key).commit()
    }

    companion object {
        private const val PREFS_NAME = "volley_scoreboard_storage"
    }
}
