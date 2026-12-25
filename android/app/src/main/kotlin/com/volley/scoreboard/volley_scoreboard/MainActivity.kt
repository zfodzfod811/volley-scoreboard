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
                val text = call.argument<String>("text") ?: ""
                val volume = (call.argument<Double>("volume") ?: 1.0).toFloat()
                val rate = (call.argument<Double>("rate") ?: 1.0).toFloat()
                val pitch = (call.argument<Double>("pitch") ?: 1.0).toFloat()
                val voiceName = call.argument<String>("voiceName")
                val localeTag = call.argument<String>("locale")
                val ok = ttsManager?.speak(
                    text = text,
                    volume = volume,
                    rate = rate,
                    pitch = pitch,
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

            // --- Local Persistence (SharedPreferences) ---
            "storageSave" -> {
                val key = call.argument<String>("key")
                val value = call.argument<String>("value")
                if (key == null || value == null) {
                    result.error("INVALID_ARGS", "key and value are required", null)
                } else {
                    result.success(storageManager.saveString(key, value))
                }
            }
            "storageLoad" -> {
                val key = call.argument<String>("key")
                if (key == null) {
                    result.error("INVALID_ARGS", "key is required", null)
                } else {
                    result.success(storageManager.loadString(key))
                }
            }
            "storageRemove" -> {
                val key = call.argument<String>("key")
                if (key == null) {
                    result.error("INVALID_ARGS", "key is required", null)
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
