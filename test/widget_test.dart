import 'package:flutter_test/flutter_test.dart';
import 'package:volley_scoreboard/logic/match_controller.dart';
import 'package:volley_scoreboard/logic/volleyball_rules.dart';
import 'package:volley_scoreboard/main.dart';
import 'package:volley_scoreboard/models/match_models.dart';
import 'package:volley_scoreboard/services/native_bridge.dart';

class FakeNativeBridge extends NativeBridge {
  final List<String> spokenTexts = [];
  int stopCalls = 0;
  final Map<String, String> storage = {};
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
          label: 'العربية (العراق) • محلي',
          isArabic: true,
          isNetwork: false,
          quality: 400,
        ),
      ];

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
  group('VolleyballRules & Arabic TTS logic', () {
    test('announces multiple of 5 milestone with proper Arabic noun', () {
      var state = MatchState.initial().copyWith(scoreA: 4, scoreB: 1);
      final eval5 = VolleyballRules.evaluatePoint(
        currentState: state,
        scoringSide: TeamSide.teamA,
      );
      expect(eval5.isMultipleOf5Milestone, isTrue);
      expect(eval5.announcementText, 'أكمل الفريق أ 5 نقاط');

      state = MatchState.initial().copyWith(scoreA: 14, scoreB: 8);
      final eval15 = VolleyballRules.evaluatePoint(
        currentState: state,
        scoringSide: TeamSide.teamA,
      );
      expect(eval15.isMultipleOf5Milestone, isTrue);
      expect(eval15.announcementText, 'أكمل الفريق أ 15 نقطة');
    });

    test('announces tie at multiples of 5', () {
      final state = MatchState.initial().copyWith(scoreA: 4, scoreB: 5);
      final eval = VolleyballRules.evaluatePoint(
        currentState: state,
        scoringSide: TeamSide.teamA,
      );
      expect(eval.isMultipleOf5Tie, isTrue);
      expect(eval.announcementText, 'تعادل نقاط 5 مقابل 5');
    });

    test('activates Deuce at 24-24 and enforces 2-point lead', () {
      var state = MatchState.initial().copyWith(scoreA: 24, scoreB: 23);
      final eval24 = VolleyballRules.evaluatePoint(
        currentState: state,
        scoringSide: TeamSide.teamB,
      );
      expect(eval24.isDeuce, isTrue);
      expect(eval24.isDeuceTieMoment, isTrue);
      expect(eval24.setWinner, isNull);
      expect(eval24.announcementText, 'تعادل حاسم، يلزم فارق نقطتين');

      // 25-24 should NOT win the set
      state = MatchState.initial().copyWith(scoreA: 24, scoreB: 24, isDeuce: true);
      final eval2524 = VolleyballRules.evaluatePoint(
        currentState: state,
        scoringSide: TeamSide.teamA,
      );
      expect(eval2524.setWinner, isNull);
      expect(eval2524.isDeuce, isTrue);

      // 25-25 triggers Deuce tie call again (priority over multiple-of-5 tie)
      state = MatchState.initial().copyWith(scoreA: 25, scoreB: 24, isDeuce: true);
      final eval2525 = VolleyballRules.evaluatePoint(
        currentState: state,
        scoringSide: TeamSide.teamB,
      );
      expect(eval2525.isDeuceTieMoment, isTrue);
      expect(eval2525.announcementText, 'تعادل حاسم، يلزم فارق نقطتين');

      // 26-24 wins the set
      state = MatchState.initial().copyWith(scoreA: 25, scoreB: 24, isDeuce: true);
      final evalWin = VolleyballRules.evaluatePoint(
        currentState: state,
        scoringSide: TeamSide.teamA,
      );
      expect(evalWin.setWinner, TeamSide.teamA);
      expect(evalWin.announcementText, 'انتهى الشوط لصالح الفريق أ');
    });

    test('5th tie-break set uses 15-point target and 14-14 deuce rule', () {
      final state = MatchState.initial().copyWith(
        currentSetNumber: 5,
        setsA: 2,
        setsB: 2,
        scoreA: 14,
        scoreB: 13,
      );
      final tieEval = VolleyballRules.evaluatePoint(
        currentState: state,
        scoringSide: TeamSide.teamB,
      );
      expect(tieEval.isTieBreak, isTrue);
      expect(tieEval.targetPoints, 15);
      expect(tieEval.isDeuceTieMoment, isTrue);
      expect(tieEval.announcementText, 'تعادل حاسم، يلزم فارق نقطتين');

      final winState = state.copyWith(scoreA: 15, scoreB: 14, isDeuce: true);
      final winEval = VolleyballRules.evaluatePoint(
        currentState: winState,
        scoringSide: TeamSide.teamA,
      );
      expect(winEval.setWinner, TeamSide.teamA);
      expect(winEval.matchWinner, TeamSide.teamA);
    });
  });

  group('MatchController state, undo, and persistence', () {
    test('records points, cancels speech on rapid non-milestone, and undoes cleanly', () async {
      final bridge = FakeNativeBridge();
      final controller = MatchController(bridge: bridge);
      await controller.initialize();

      for (var i = 0; i < 5; i++) {
        controller.addPoint(TeamSide.teamA);
      }
      expect(controller.state.scoreA, 5);
      expect(bridge.spokenTexts, contains('أكمل الفريق أ 5 نقاط'));

      final prevStops = bridge.stopCalls;
      controller.addPoint(TeamSide.teamA); // 6-0 cancels ongoing TTS
      expect(bridge.stopCalls, greaterThan(prevStops));
      expect(controller.state.scoreA, 6);

      controller.undoLastPoint();
      expect(controller.state.scoreA, 5);
      expect(controller.state.canUndo, isTrue);
      expect(bridge.storage.containsKey('match_state_json_v1'), isTrue);

      controller.dispose();
    });

    test('decrementPoint and setManualScore recalculate Deuce and revert finished set', () async {
      final bridge = FakeNativeBridge();
      final controller = MatchController(bridge: bridge);
      await controller.initialize();

      // Decrement at 0 is a no-op
      controller.decrementPoint(TeamSide.teamA);
      expect(controller.state.scoreA, 0);

      // Jump manually to 24-24 -> Deuce mode activates
      controller.setManualScore(scoreA: 24, scoreB: 24);
      expect(controller.state.scoreA, 24);
      expect(controller.state.scoreB, 24);
      expect(controller.state.isDeuce, isTrue);
      expect(bridge.spokenTexts.last, 'تعادل حاسم، يلزم فارق نقطتين');

      // Manual edit to winning score 25-23 finishes set 1
      controller.setManualScore(scoreA: 25, scoreB: 23, setsA: 0, setsB: 0);
      expect(controller.state.setWinner, TeamSide.teamA);
      expect(controller.state.setsA, 1);
      expect(controller.state.completedSets.length, 1);

      // Decreasing winning score from 25-23 to 24-23 (keeping setsA param equal to current state)
      // must cleanly revert set win count back to 0 and reopen the set!
      controller.setManualScore(scoreA: 24, scoreB: 23, setsA: 1, setsB: 0);
      expect(controller.state.setWinner, isNull);
      expect(controller.state.setsA, 0);
      expect(controller.state.completedSets, isEmpty);

      // Direct -1 decrement reduces score by 1
      controller.decrementPoint(TeamSide.teamA);
      expect(controller.state.scoreA, 23);
      expect(controller.state.scoreB, 23);

      // Undo restores 24-23
      controller.undoLastPoint();
      expect(controller.state.scoreA, 24);

      controller.dispose();
    });
  });

  testWidgets('ScoreboardScreen supports +1, -1, and manual edit dialog', (tester) async {
    final bridge = FakeNativeBridge();
    final controller = MatchController(bridge: bridge);

    await tester.pumpWidget(VolleyScoreboardApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('الفريق أ'), findsWidgets);
    expect(find.text('الفريق ب'), findsWidgets);

    // +1 button increments score
    await tester.tap(find.text('+1 نقطة لـ الفريق أ'));
    await tester.pumpAndSettle();
    expect(controller.state.scoreA, 1);

    // -1 button decrements score back to 0
    await tester.tap(find.text('-1').first);
    await tester.pumpAndSettle();
    expect(controller.state.scoreA, 0);

    // Header manual edit button opens EditScoreDialog
    await tester.tap(find.byTooltip('تعديل النتيجة يدوياً'));
    await tester.pumpAndSettle();
    expect(find.text('تعديل النتيجة يدوياً'), findsOneWidget);
    expect(find.text('حفظ التعديل'), findsOneWidget);
  });
}
