import 'package:flutter/services.dart';

import '../models/match_models.dart';

/// Bridge to the native Kotlin Android managers (`VolleyTtsManager`,
/// `MatchStorageManager`, and `ScreenManager`).
class NativeBridge {
  NativeBridge({this._onTtsStatusChanged}) {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  static const MethodChannel _channel = MethodChannel('com.volley.scoreboard/native');

  final void Function(TtsStatus status)? _onTtsStatusChanged;

  Future<void> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onTtsStatusChanged' && call.arguments is Map) {
      _onTtsStatusChanged?.call(TtsStatus.fromMap(call.arguments as Map));
    }
  }

  // --- TTS ---

  Future<TtsStatus> initTts() async {
    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>('ttsInit');
      if (result != null) return TtsStatus.fromMap(result);
    } on MissingPluginException {
      // Graceful fallback in widget tests or non-Android environments.
    } on PlatformException {
      // Keep app usable even if TTS service is unavailable.
    }
    return const TtsStatus();
  }

  Future<TtsStatus> getTtsStatus() async {
    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>('ttsGetStatus');
      if (result != null) return TtsStatus.fromMap(result);
    } catch (_) {}
    return const TtsStatus();
  }

  Future<List<TtsVoiceInfo>> getVoices() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('ttsGetVoices');
      if (raw == null) return const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map(TtsVoiceInfo.fromMap)
          .where((v) => v.name.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<bool> setVoice({String? voiceName, String? locale}) async {
    try {
      final ok = await _channel.invokeMethod<bool>('ttsSetVoice', {
        'voiceName': voiceName,
        'locale': locale,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> speak({
    required String text,
    required TtsSettings settings,
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('ttsSpeak', {
        'text': text,
        'volume': settings.volume,
        'rate': settings.rate,
        'pitch': settings.pitch,
        'voiceName': settings.voiceName,
        'locale': settings.voiceLocale,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopSpeech() async {
    try {
      await _channel.invokeMethod<void>('ttsStop');
    } catch (_) {}
  }

  Future<bool> openTtsSettings() async {
    try {
      return (await _channel.invokeMethod<bool>('ttsOpenSettings')) ?? false;
    } catch (_) {
      return false;
    }
  }

  // --- Local Storage (Kotlin SharedPreferences) ---

  Future<void> saveString(String key, String value) async {
    try {
      await _channel.invokeMethod<bool>('storageSave', {
        'key': key,
        'value': value,
      });
    } catch (_) {}
  }

  Future<String?> loadString(String key) async {
    try {
      return await _channel.invokeMethod<String>('storageLoad', {'key': key});
    } catch (_) {
      return null;
    }
  }

  // --- Screen & Orientation ---

  Future<void> setFullscreen(bool enabled) async {
    try {
      await _channel.invokeMethod<bool>('screenSetFullscreen', {
        'enabled': enabled,
      });
    } catch (_) {}
  }

  Future<void> setOrientation(OrientationPreference mode) async {
    try {
      await _channel.invokeMethod<bool>('screenSetOrientation', {
        'mode': mode.nativeKey,
      });
    } catch (_) {}
  }

  Future<void> setKeepScreenOn(bool enabled) async {
    try {
      await _channel.invokeMethod<bool>('screenSetKeepOn', {
        'enabled': enabled,
      });
    } catch (_) {}
  }

  void dispose() {
    _channel.setMethodCallHandler(null);
  }
}
