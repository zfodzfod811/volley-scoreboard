import 'dart:convert';

import 'package:flutter/services.dart';

enum AppLanguage {
  ar('ar', 'العربية', 'AR', true, 'ar-IQ'),
  en('en', 'English', 'EN', false, 'en-US'),
  fr('fr', 'Français', 'FR', false, 'fr-FR'),
  es('es', 'Español', 'ES', false, 'es-ES');

  const AppLanguage(
    this.code,
    this.nativeName,
    this.shortCode,
    this.isRtl,
    this.defaultTtsLocale,
  );

  final String code;
  final String nativeName;
  final String shortCode;
  final bool isRtl;
  final String defaultTtsLocale;

  TextDirection get textDirection =>
      isRtl ? TextDirection.rtl : TextDirection.ltr;

  static AppLanguage fromCode(String? code) {
    return AppLanguage.values.firstWhere(
      (lang) => lang.code == code,
      orElse: () => AppLanguage.ar,
    );
  }
}

/// Loads and serves bundled JSON translations (`assets/i18n/{ar,en,fr,es}.json`).
class AppLocalizations {
  AppLocalizations(this.language, Map<String, String> values) : _values = values;

  final AppLanguage language;
  final Map<String, String> _values;

  static final Map<AppLanguage, Map<String, String>> _cache = {};

  /// Loads all four language JSON files into memory for instant runtime switching.
  static Future<void> preloadAll() async {
    for (final lang in AppLanguage.values) {
      if (_cache.containsKey(lang)) continue;
      try {
        final raw = await rootBundle.loadString('assets/i18n/${lang.code}.json');
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _cache[lang] = decoded.map(
            (key, value) => MapEntry(key, value?.toString() ?? ''),
          );
        }
      } catch (_) {
        // Fallback map below handles environments where rootBundle isn't loaded yet.
      }
    }
  }

  /// Registers translations programmatically (useful in pure unit tests).
  static void registerForTest(AppLanguage lang, Map<String, String> map) {
    _cache[lang] = Map<String, String>.from(map);
  }

  static AppLocalizations of(AppLanguage language) {
    return AppLocalizations(
      language,
      _cache[language] ?? _cache[AppLanguage.ar] ?? _fallbackArabic,
    );
  }

  String tr(String key, [Map<String, Object?> params = const {}]) {
    var template = _values[key] ?? _cache[AppLanguage.en]?[key] ?? _fallbackArabic[key] ?? key;
    params.forEach((paramKey, paramValue) {
      template = template.replaceAll('{$paramKey}', paramValue?.toString() ?? '');
    });
    return template;
  }

  // Minimal inline fallback for pure Dart unit tests before rootBundle preload.
  static const Map<String, String> _fallbackArabic = {
    'appTitle': 'Volley Score',
    'defaultTeamA': 'الفريق أ',
    'defaultTeamB': 'الفريق ب',
    'setLabel': 'الشوط {set}',
    'tieBreakSetLabel': 'الشوط {set} الحاسم',
    'serving': 'في الإرسال',
    'pointPlus': '+1 نقطة',
    'pointMinus': '-1 نقطة',
    'setPoint': 'نقطة الشوط',
    'matchPoint': 'نقطة المباراة',
    'deuceBadge': 'تمديد / Deuce',
    'deuceBanner': 'تمديد (Deuce) • يلزم فارق نقطتين لحسم الشوط',
    'courtSwitchBanner': 'تم تبديل جهة الملعب تلقائياً!',
    'courtSwitchAt8Banner': 'تم تبديل جهة الملعب عند النقطة 8 في الشوط الفاصل!',
    'timeout': 'وقت مستقطع',
    'timeoutShort': 'وقت مستقطع ({remaining}/2)',
    'timeoutActive': 'وقت مستقطع • {team}',
    'timeoutFinished': 'انتهى الوقت المستقطع',
    'timeoutExhausted': 'انتهت الأوقات المستقطعة في هذا الشوط',
    'evPoint': 'نقطة • {team}',
    'evDeuceLead': 'تقدم حاسم • {team}',
    'evDeuceSub': 'يحتاج نقطة إضافية لحسم الشوط',
    'evMilestoneSub': 'مضاعفة 5 نقاط',
    'evDeuceActiveSub': 'وضع فارق نقطتين نشط',
    'evTieTitle': 'تعادل {scoreA} - {scoreB}',
    'evTieSub': 'سجل {team} نقطة التعادل',
    'evDeuceTitle': 'تمديد / تعادل حاسم ({scoreA} - {scoreB})',
    'evDeuceRuleSub': 'يلزم فارق نقطتين لحسم الشوط',
    'evSetWonTitle': 'حسم الشوط {set} • {team}',
    'evSetWonSub': 'النتيجة النهائية للشوط {scoreA} - {scoreB}',
    'evMatchWonTitle': 'فوز بالمباراة • {team}',
    'evMatchWonSub': 'حسم الشوط {set} بنتيجة {scoreA} - {scoreB}',
    'evUndoTitle': 'تراجع عن آخر إجراء',
    'evUndoSub': 'النتيجة الآن {scoreA} - {scoreB}',
    'evManualDecTitle': 'إنقاص نقطة (-1) • {team}',
    'evManualEditTitle': 'تعديل يدوي للنتيجة ({scoreA} - {scoreB})',
    'evSetsSub': 'الأشواط: {setsA} - {setsB}',
    'evTimeoutTitle': 'وقت مستقطع • {team}',
    'evTimeoutSub': 'المتبقي في هذا الشوط: {remaining}/2',
    'evCourtSwitchTitle': 'تبديل جهة الملعب',
    'evCourtSwitchAt8Sub': 'منتصف الشوط الفاصل (8 نقاط)',
    'evCourtSwitchSetSub': 'بعد نهاية الشوط',
    'evStartSetTitle': 'بدء الشوط {set} (25 نقطة)',
    'evStartTieBreakTitle': 'بدء الشوط {set} الفاصل (15 نقطة)',
    'evResetSetTitle': 'إعادة ضبط الشوط {set}',
    'evResetSetSub': 'تم تصفير نقاط الشوط الحالي',
    'evResetMatchTitle': 'إعادة ضبط المباراة كاملة',
    'evResetMatchSub': 'مباراة جديدة بين {teamA} و{teamB}',
    'ttsMilestonePlural': 'نقاط',
    'ttsMilestoneSingular': 'نقطة',
    'ttsMilestone': 'أكمل {team} {score} {unit}',
    'ttsTie5': 'تعادل نقاط {score} مقابل {score}',
    'ttsDeuce': 'تعادل حاسم، يلزم فارق نقطتين',
    'ttsSetWon': 'انتهى الشوط لصالح {team}',
    'ttsMatchWon': 'انتهى الشوط لصالح {team}، مبروك الفوز بالمباراة',
    'ttsCurrentScore': 'النتيجة: {teamA} {scoreA}، مقابل {teamB} {scoreB}',
    'ttsCurrentTie': 'التعادل {score} مقابل {score}',
    'ttsCourtSwitch': 'تبديل جهة الملعب',
    'ttsTimeout': 'وقت مستقطع لصالح {team}',
    'ttsTimeoutEnd': 'انتهى الوقت المستقطع',
    'ttsUndo': 'تم التراجع، النتيجة الآن {scoreA} مقابل {scoreB}',
    'bannerResetSet': 'تم تصفير الشوط {set}',
    'bannerNewMatch': 'مباراة جديدة جاهزة',
    'bannerManualEdit': 'تم تعديل النتيجة إلى {scoreA} - {scoreB}',
    'bannerUndo': 'تم التراجع • النتيجة {scoreA} - {scoreB}',
    'bannerStartSet': 'بداية الشوط رقم {set}',
    'bannerStartTieBreak': 'بداية الشوط الفاصل حتى 15 نقطة',
    'orientationAuto': 'تلقائي',
    'orientationLandscape': 'أفقي (لوحة ملعب)',
    'orientationPortrait': 'عمودي (هاتف)',
    'orientationChangedBanner': 'اتجاه الشاشة: {mode}',
    'mutedBanner': 'تم كتم النداء الصوتي',
    'unmutedBanner': 'تم تشغيل النداء الصوتي',
    'formatBestOf5': 'أفضل من 5 أشواط (أولاً إلى 3)',
    'formatBestOf3': 'أفضل من 3 أشواط (أولاً إلى 2)',
    'formatOpen': 'لعب مفتوح',
    'editScore': 'تعديل النتيجة يدوياً',
    'saveScore': 'حفظ التعديل',
    'cancel': 'إلغاء',
  };
}
