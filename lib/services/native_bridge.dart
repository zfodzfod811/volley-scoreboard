import 'package:flutter/services.dart';

import '../logic/security_sanitizer.dart';
import '../models/match_models.dart';

/// Hardened bridge to native Kotlin Android managers (`VolleyTtsManager`,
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
      // Safe fallback in widget tests or non-Android environments.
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
    final safeVoice = SecuritySanitizer.sanitizeVoiceName(voiceName);
    final safeLocale = SecuritySanitizer.sanitizeLocaleTag(locale);
    if (safeVoice == null && safeLocale == null) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('ttsSetVoice', {
        'voiceName': safeVoice,
        'locale': safeLocale,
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
    final safeText = SecuritySanitizer.sanitizeSpeechText(text);
    if (safeText.isEmpty) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('ttsSpeak', {
        'text': safeText,
        'volume': SecuritySanitizer.clampFiniteDouble(
          settings.volume,
          min: 0.0,
          max: 1.0,
          fallback: 1.0,
        ),
        'rate': SecuritySanitizer.clampFiniteDouble(
          settings.rate,
          min: 0.4,
          max: 2.0,
          fallback: 0.96,
        ),
        'pitch': SecuritySanitizer.clampFiniteDouble(
          settings.pitch,
          min: 0.6,
          max: 1.5,
          fallback: 1.0,
        ),
        'voiceName': SecuritySanitizer.sanitizeVoiceName(settings.voiceName),
        'locale': SecuritySanitizer.sanitizeLocaleTag(settings.voiceLocale),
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

  // --- Local Storage (Keystore HMAC-protected SharedPreferences) ---

  Future<void> saveString(String key, String value) async {
    if (!SecuritySanitizer.isAllowedStorageKey(key)) return;
    if (value.length > SecuritySanitizer.maxJsonLength) return;
    try {
      await _channel.invokeMethod<bool>('storageSave', {
        'key': key,
        'value': value,
      });
    } catch (_) {}
  }

  Future<String?> loadString(String key) async {
    if (!SecuritySanitizer.isAllowedStorageKey(key)) return null;
    try {
      final raw = await _channel.invokeMethod<String>('storageLoad', {'key': key});
      if (raw == null || raw.length > SecuritySanitizer.maxJsonLength) return null;
      return raw;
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
