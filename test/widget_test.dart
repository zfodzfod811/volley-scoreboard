import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:volley_scoreboard/l10n/app_localizations.dart';
import 'package:volley_scoreboard/logic/match_controller.dart';
import 'package:volley_scoreboard/logic/volleyball_rules.dart';
import 'package:volley_scoreboard/main.dart';
import 'package:volley_scoreboard/models/match_models.dart';
import 'package:volley_scoreboard/services/native_bridge.dart';

class FakeNativeBridge extends NativeBridge {
  final List<String> spokenTexts = [];
  int stopCalls = 0;
  final Map<String, String> storage = {};
  String? lastLocale;
  bool fullscreen = false;
  OrientationPreference orientation = OrientationPreference.auto;
  bool keepScreenOn = true;

  @override
  Future<TtsStatus> initTts() async => const TtsStatus(
        ready: true,
        hasArabic: true,
        voiceName: 'ar-iq-local',
        locale: 'ar-IQ',
      );

  @override
  Future<TtsStatus> getTtsStatus() async => const TtsStatus(
        ready: true,
        hasArabic: true,
        voiceName: 'ar-iq-local',
        locale: 'ar-IQ',
      );

  @override
  Future<List<TtsVoiceInfo>> getVoices() async => const [
        TtsVoiceInfo(
          name: 'ar-iq-local',
          locale: 'ar-IQ',
          label: 'العربية (العراق)',
          isArabic: true,
          isNetwork: false,
          quality: 400,
        ),
        TtsVoiceInfo(
          name: 'en-us-local',
          locale: 'en-US',
          label: 'English (US)',
          isArabic: false,
          isNetwork: false,
          quality: 400,
        ),
      ];

  @override
  Future<bool> setVoice({String? voiceName, String? locale}) async {
    lastLocale = locale;
    return true;
  }

  @override
  Future<bool> speak({
    required String text,
    required TtsSettings settings,
  }) async {
    spokenTexts.add(text);
    return true;
  }

  @override
  Future<void> stopSpeech() async {
    stopCalls += 1;
  }

  @override
  Future<void> saveString(String key, String value) async {
    storage[key] = value;
  }

  @override
  Future<String?> loadString(String key) async => storage[key];

  @override
  Future<void> setFullscreen(bool enabled) async {
    fullscreen = enabled;
  }

  @override
  Future<void> setOrientation(OrientationPreference mode) async {
    orientation = mode;
  }

  @override
  Future<void> setKeepScreenOn(bool enabled) async {
    keepScreenOn = enabled;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await AppLocalizations.preloadAll();
  });

  group('FIVB VolleyballRules & Localized TTS', () {
    test('announces multiples of 5 with Arabic grammar and detects ties', () {
      final l10nAr = AppLocalizations.of(AppLanguage.ar);
      var state = MatchState.initial().copyWith(scoreA: 4, scoreB: 1);
      final eval5 = VolleyballRules.evaluatePoint(
        currentState: state,
        scoringSide: TeamSide.teamA,
        localizations: l10nAr,
      );
      expect(eval5.announcementText, 'أكمل الفريق أ 5 نقاط');

      state = MatchState.initial().copyWith(scoreA: 14, scoreB: 8);
      final eval15 = VolleyballRules.evaluatePoint(
        currentState: state,
        scoringSide: TeamSide.teamA,
        localizations: l10nAr,
      );
      expect(eval15.announcementText, 'أكمل الفريق أ 15 نقطة');

      state = MatchState.initial().copyWith(scoreA: 4, scoreB: 5);
      final evalTie = VolleyballRules.evaluatePoint(
        currentState: state,
        scoringSide: TeamSide.teamA,
        localizations: l10nAr,
      );
      expect(evalTie.announcementText, 'تعادل نقاط 5 مقابل 5');
    });

    test('distinguishes Set Point vs Match Point and enforces Deuce 2-point lead', () {
      var state = MatchState.initial().copyWith(scoreA: 24, scoreB: 20, setsA: 0);
      final sp = VolleyballRules.checkCriticalPoint(state: state, targetPoints: 25);
      expect(sp?.team, TeamSide.teamA);
      expect(sp?.isMatchPoint, isFalse);

      state = state.copyWith(setsA: 2); // Best of 5: 1 set away from match victory
      final mp = VolleyballRules.checkCriticalPoint(state: state, targetPoints: 25);
      expect(mp?.team, TeamSide.teamA);
      expect(mp?.isMatchPoint, isTrue);

      state = MatchState.initial().copyWith(scoreA: 24, scoreB: 23);
      final evalDeuce = VolleyballRules.evaluatePoint(
        currentState: state,
        scoringSide: TeamSide.teamB,
      );
      expect(evalDeuce.isDeuce, isTrue);
      expect(evalDeuce.setWinner, isNull);
      expect(evalDeuce.announcementText, 'تعادل حاسم، يلزم فارق نقطتين');

      final evalWin = VolleyballRules.evaluatePoint(
        currentState: state.copyWith(scoreA: 25, scoreB: 24, isDeuce: true),
        scoringSide: TeamSide.teamA,
      );
      expect(evalWin.setWinner, TeamSide.teamA);
    });

    test('triggers court switch at 8 points in tie-break and supports 4 languages', () {
      final state = MatchState.initial().copyWith(
        currentSetNumber: 5,
        setsA: 2,
        setsB: 2,
        scoreA: 7,
        scoreB: 5,
      );
      final eval8 = VolleyballRules.evaluatePoint(
        currentState: state,
        scoringSide: TeamSide.teamA,
      );
      expect(eval8.isTieBreak, isTrue);
      expect(eval8.shouldSwitchCourtAt8, isTrue);

      expect(AppLocalizations.of(AppLanguage.en).tr('serving'), 'Serving');
      expect(AppLocalizations.of(AppLanguage.fr).tr('serving'), 'Au service');
      expect(AppLocalizations.of(AppLanguage.es).tr('serving'), 'Al saque');
      expect(AppLocalizations.of(AppLanguage.ar).tr('serving'), 'في الإرسال');
    });
  });

  group('MatchController FIVB Side-out, Court Switch, Timeouts & Undo', () {
    test('Side-out transfers serve and Undo restores serve, score, and court switch', () async {
      final bridge = FakeNativeBridge();
      final controller = MatchController(bridge: bridge);
      await controller.initialize();

      expect(controller.state.servingSide, TeamSide.teamA);
      controller.addPoint(TeamSide.teamB); // Side-out!
      expect(controller.state.servingSide, TeamSide.teamB);

      controller.undoLastPoint();
      expect(controller.state.scoreB, 0);
      expect(controller.state.servingSide, TeamSide.teamA);

      // Jump to tie-break 7-5 and hit 8 -> automatic court switch
      controller.updateMatchSettings(
        controller.state.settings.copyWith(
          format: MatchFormat.bestOf5,
          enableTieBreak15: true,
          autoCourtSwitch: true,
        ),
      );
      controller.setManualScore(scoreA: 25, scoreB: 20);
      controller.startNextSet();
      expect(controller.state.settings.sidesSwapped, isTrue);
      expect(controller.state.setFirstServer, TeamSide.teamB);
      expect(controller.state.servingSide, TeamSide.teamB);

      // Move to set 5 (tie-break)
      controller.setManualScore(scoreA: 25, scoreB: 20);
      controller.startNextSet(); // set 3
      controller.setManualScore(scoreA: 20, scoreB: 25);
      controller.startNextSet(); // set 4
      controller.setManualScore(scoreA: 20, scoreB: 25);
      controller.startNextSet(firstServer: TeamSide.teamA); // set 5 TB

      final swappedBefore8 = controller.state.settings.sidesSwapped;
      for (var i = 0; i < 8; i++) {
        controller.addPoint(TeamSide.teamA);
      }
      expect(controller.state.courtSwitchedAt8, isTrue);
      expect(controller.state.settings.sidesSwapped, isNot(swappedBefore8));

      // Undo the 8th point -> reverts court switch cleanly!
      controller.undoLastPoint();
      expect(controller.state.scoreA, 7);
      expect(controller.state.courtSwitchedAt8, isFalse);
      expect(controller.state.settings.sidesSwapped, swappedBefore8);

      controller.dispose();
    });

    test('Timeouts limit to 2 per team per set and revert on Undo', () async {
      final bridge = FakeNativeBridge();
      final controller = MatchController(bridge: bridge);
      await controller.initialize();

      expect(controller.callTimeout(TeamSide.teamA), isTrue);
      expect(controller.state.timeoutsRemainingFor(TeamSide.teamA), 1);
      expect(controller.callTimeout(TeamSide.teamA), isTrue);
      expect(controller.state.timeoutsRemainingFor(TeamSide.teamA), 0);
      expect(controller.callTimeout(TeamSide.teamA), isFalse);

      controller.dismissTimeout();
      controller.undoLastPoint();
      expect(controller.state.timeoutsRemainingFor(TeamSide.teamA), 1);

      controller.dispose();
    });

    test('setLanguage updates TTS locale and switches default team names', () async {
      final bridge = FakeNativeBridge();
      final controller = MatchController(bridge: bridge);
      await controller.initialize();

      await controller.setLanguage(AppLanguage.en);
      expect(controller.language, AppLanguage.en);
      expect(controller.language.isRtl, isFalse);
      expect(bridge.lastLocale, 'en-US');
      expect(controller.state.teamA.name, 'Team A');

      await controller.setLanguage(AppLanguage.fr);
      expect(controller.state.teamA.name, 'Équipe A');

      controller.dispose();
    });
  });

  testWidgets('Equal 50/50 +1/-1 buttons, serve indicator, and language switch work', (tester) async {
    final bridge = FakeNativeBridge();
    final controller = MatchController(bridge: bridge);

    await tester.pumpWidget(VolleyScoreboardApp(controller: controller));
    await tester.pumpAndSettle();

    // Only one "في الإرسال" badge is shown at a time (on Team A initially)
    expect(find.text('في الإرسال'), findsOneWidget);

    // Equal width and height for +1 and -1 buttons on the first card
    final plusSize = tester.getSize(find.byType(FilledButton).first);
    final minusSize = tester.getSize(find.byType(OutlinedButton).first);
    expect((plusSize.width - minusSize.width).abs(), lessThanOrEqualTo(1.0));
    expect((plusSize.height - minusSize.height).abs(), lessThanOrEqualTo(1.0));

    // Manual serve toggle by tapping the serve badge moves serve to Team B
    await tester.tap(find.text('في الإرسال'));
    await tester.pumpAndSettle();
    expect(controller.state.servingSide, TeamSide.teamB);

    // Switching to English flips UI to LTR and updates serve badge text
    await controller.setLanguage(AppLanguage.en);
    await tester.pumpAndSettle();
    expect(find.text('Serving'), findsOneWidget);
  });

  group('Security Hardening & Anti-Tampering', () {
    test('strips control & Unicode bidi override spoofing characters and caps length', () {
      final malicious = 'Team\u202E\u0000\u200B${'X' * 100}';
      final state = MatchState.initial().copyWith(
        teamA: MatchState.initial().teamA.copyWith(name: malicious, colorValue: 0x00FF0000),
      );
      expect(state.teamA.name.contains('\u202E'), isFalse);
      expect(state.teamA.name.contains('\u0000'), isFalse);
      expect(state.teamA.name.length, lessThanOrEqualTo(40));
      // Alpha channel must be forced opaque (0xFF)
      expect((state.teamA.colorValue >> 24) & 0xFF, 0xFF);
    });

    test('clamps tampered JSON values and rejects invalid keys/locales/NaN', () {
      final tamperedJson = <String, dynamic>{
        'scoreA': 9999999,
        'scoreB': -50,
        'setsA': 5000,
        'currentSetNumber': -2,
        'timeoutsUsedA': 99,
        'timeoutsUsedB': -5,
        'settings': {'languageCode': '../../evil'},
        'teamA': {'name': 'A\u202Eevil', 'colorValue': 'not-an-int'},
      };
      final parsed = MatchState.fromJson(tamperedJson);
      expect(parsed.scoreA, 999);
      expect(parsed.scoreB, 0);
      expect(parsed.setsA, 99);
      expect(parsed.currentSetNumber, 1);
      expect(parsed.timeoutsUsedA, 2);
      expect(parsed.timeoutsUsedB, 0);
      expect(parsed.settings.languageCode, 'ar');
      expect(parsed.teamA.name.contains('\u202E'), isFalse);

      final badTts = TtsSettings.fromJson({
        'volume': double.nan,
        'rate': double.infinity,
        'pitch': -10.0,
        'voiceName': '../bad voice; rm -rf /',
        'locale': 'en;drop',
      });
      expect(badTts.volume, 1.0);
      expect(badTts.rate, 0.96);
      expect(badTts.pitch, 0.6);
      expect(badTts.voiceName, isNull);
    });
  });

  testWidgets('Settings About tab displays Created by Delta Team emblem and credit', (tester) async {
    final bridge = FakeNativeBridge();
    final controller = MatchController(bridge: bridge);

    await tester.pumpWidget(VolleyScoreboardApp(controller: controller));
    await tester.pumpAndSettle();

    // Open Settings sheet
    await tester.tap(find.byIcon(Icons.settings_rounded));
    await tester.pumpAndSettle();

    // Tap the About ("حول التطبيق") tab
    await tester.tap(find.text('حول التطبيق'));
    await tester.pumpAndSettle();

    expect(find.text('Created by Delta Team'), findsOneWidget);
    expect(find.text('v2.2.1'), findsOneWidget);
  });

  testWidgets('Sets count aligns with its own team side in both Arabic RTL and English LTR', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final bridge = FakeNativeBridge();
    final controller = MatchController(bridge: bridge);
    await controller.initialize();

    // Red (Team B) wins sets 1 and 2; Blue (Team A) wins set 3 -> setsA = 1, setsB = 2.
    controller.setManualScore(scoreA: 17, scoreB: 25);
    controller.startNextSet();
    controller.setManualScore(scoreA: 23, scoreB: 25);
    controller.startNextSet();
    controller.setManualScore(scoreA: 25, scoreB: 0);
    controller.startNextSet();

    expect(controller.state.setsA, 1);
    expect(controller.state.setsB, 2);

    await tester.pumpWidget(VolleyScoreboardApp(controller: controller));
    await tester.pumpAndSettle();

    // Arabic RTL: Team A (Blue, setsA=1) is on the RIGHT; Team B (Red, setsB=2) is on the LEFT.
    final arTeamAX = tester.getCenter(find.text('الفريق أ').first).dx;
    final arTeamBX = tester.getCenter(find.text('الفريق ب').first).dx;
    final arOneX = tester.getCenter(find.text('1').first).dx;
    final arTwoX = tester.getCenter(find.text('2').first).dx;
    expect(arTeamAX, greaterThan(arTeamBX));
    expect(arOneX, greaterThan(arTwoX)); // '1' (Blue/A) stays beside Team A on the right!

    // English LTR: Team A (Blue, setsA=1) is on the LEFT; Team B (Red, setsB=2) is on the RIGHT.
    await controller.setLanguage(AppLanguage.en);
    await tester.pumpAndSettle();
    final enTeamAX = tester.getCenter(find.text('Team A').first).dx;
    final enTeamBX = tester.getCenter(find.text('Team B').first).dx;
    final enOneX = tester.getCenter(find.text('1').first).dx;
    final enTwoX = tester.getCenter(find.text('2').first).dx;
    expect(enTeamAX, lessThan(enTeamBX));
    expect(enOneX, lessThan(enTwoX)); // '1' (Blue/A) stays beside Team A on the left!
  });
}
