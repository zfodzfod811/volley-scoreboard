/// Centralized input sanitization and bounds enforcement helpers to prevent
/// injection, Unicode bidi spoofing, malformed storage tampering, and UI DoS.
class SecuritySanitizer {
  const SecuritySanitizer._();

  static const int maxTeamNameLength = 40;
  static const int maxEventTextLength = 160;
  static const int maxSpeechTextLength = 400;
  static const int maxJsonLength = 256 * 1024;
  static const int maxScore = 999;
  static const int maxSets = 99;
  static const int maxSetNumber = 99;
  static const int maxCompletedSets = 50;
  static const int maxEventsCount = 150;
  static const int maxUndoCount = 100;

  static const Set<String> allowedLanguages = {'ar', 'en', 'fr', 'es'};
  static const Set<String> allowedStorageKeys = {
    'match_state_json_v1',
    'tts_settings_json_v1',
  };

  // Strips ASCII control chars and Unicode zero-width / bidirectional override chars (e.g. U+202E).
  static final RegExp _unsafeCharsRegex = RegExp(
    r'[\u0000-\u001F\u007F\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]',
  );
  static final RegExp _multiSpaceRegex = RegExp(r'\s+');
  static final RegExp _voiceNameRegex = RegExp(r'^[a-zA-Z0-9._:-]{1,128}$');
  static final RegExp _localeTagRegex = RegExp(r'^[a-zA-Z]{2,3}(-[a-zA-Z0-9]{2,8})*$');

  /// Strips control & bidi override chars, normalizes whitespace, and caps length.
  static String sanitizeText(String? raw, {required int maxLength}) {
    if (raw == null || raw.isEmpty) return '';
    final cleaned = raw
        .replaceAll(_unsafeCharsRegex, ' ')
        .replaceAll(_multiSpaceRegex, ' ')
        .trim();
    if (cleaned.length <= maxLength) return cleaned;
    return cleaned.substring(0, maxLength).trim();
  }

  static String sanitizeTeamName(String? raw, {required String fallback}) {
    final cleaned = sanitizeText(raw, maxLength: maxTeamNameLength);
    return cleaned.isEmpty ? fallback : cleaned;
  }

  static String sanitizeSpeechText(String? raw) {
    return sanitizeText(raw, maxLength: maxSpeechTextLength);
  }

  static String sanitizeEventText(String? raw) {
    return sanitizeText(raw, maxLength: maxEventTextLength);
  }

  static String sanitizeLanguageCode(String? code) {
    if (code != null && allowedLanguages.contains(code)) return code;
    return 'ar';
  }

  /// Forces fully opaque alpha (0xFF) so tampered colors cannot hide UI text or cards.
  static int sanitizeOpaqueColor(Object? raw, {required int fallback}) {
    if (raw is! int) return fallback;
    return 0xFF000000 | (raw & 0x00FFFFFF);
  }

  static int clampInt(Object? raw, {required int min, required int max, required int fallback}) {
    if (raw is! int) return fallback;
    if (raw < min) return min;
    if (raw > max) return max;
    return raw;
  }

  static double clampFiniteDouble(
    Object? raw, {
    required double min,
    required double max,
    required double fallback,
  }) {
    if (raw is! num) return fallback;
    final val = raw.toDouble();
    if (!val.isFinite) return fallback;
    return val.clamp(min, max);
  }

  static String? sanitizeVoiceName(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return _voiceNameRegex.hasMatch(raw) ? raw : null;
  }

  static String? sanitizeLocaleTag(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return _localeTagRegex.hasMatch(raw) ? raw : null;
  }

  static bool isAllowedStorageKey(String key) => allowedStorageKeys.contains(key);
}
