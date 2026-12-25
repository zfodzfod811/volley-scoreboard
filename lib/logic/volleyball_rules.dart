import '../models/match_models.dart';

class PointEvaluation {
  const PointEvaluation({
    required this.targetPoints,
    required this.isTieBreak,
    required this.isDeuce,
    required this.isDeuceTieMoment,
    required this.isMultipleOf5Tie,
    required this.isMultipleOf5Milestone,
    required this.setWinner,
    required this.matchWinner,
    required this.eventType,
    required this.eventTitle,
    this.eventSubtitle,
    this.announcementText,
  });

  final int targetPoints;
  final bool isTieBreak;
  final bool isDeuce;
  final bool isDeuceTieMoment;
  final bool isMultipleOf5Tie;
  final bool isMultipleOf5Milestone;
  final TeamSide? setWinner;
  final TeamSide? matchWinner;
  final MatchEventType eventType;
  final String eventTitle;
  final String? eventSubtitle;
  final String? announcementText;
}

/// Pure, testable volleyball referee rules and Arabic TTS announcement engine.
class VolleyballRules {
  const VolleyballRules._();

  static const int normalSetTarget = 25;
  static const int tieBreakSetTarget = 15;

  /// Determines if the current set is the decisive tie-break set (15 points).
  /// - In Best-of-5: set 5 (when sets are 2-2, or currentSetNumber == 5).
  /// - In Best-of-3: set 3 (when sets are 1-1, or currentSetNumber == 3).
  /// - In Open play: false (all sets go to 25 unless switched manually).
  static bool isTieBreakSet({
    required int currentSetNumber,
    required MatchSettings settings,
  }) {
    if (!settings.enableTieBreak15) return false;
    if (settings.format == MatchFormat.open) return false;
    return currentSetNumber == settings.format.maxSets;
  }

  /// Target points required to win the current set (minimum before 2-point lead).
  static int targetPointsForSet({
    required int currentSetNumber,
    required MatchSettings settings,
  }) {
    return isTieBreakSet(currentSetNumber: currentSetNumber, settings: settings)
        ? tieBreakSetTarget
        : normalSetTarget;
  }

  /// Deuce threshold (`24` for 25-point sets, `14` for 15-point tie-break).
  static int deuceThresholdForTarget(int targetPoints) => targetPoints - 1;

  /// Whether the set is currently in Deuce / two-point lead mode.
  static bool isInDeuceMode({
    required int scoreA,
    required int scoreB,
    required int targetPoints,
  }) {
    final threshold = deuceThresholdForTarget(targetPoints);
    return scoreA >= threshold && scoreB >= threshold;
  }

  /// Returns the winning team if the 2-point margin rule is satisfied.
  static TeamSide? checkSetWinner({
    required int scoreA,
    required int scoreB,
    required int targetPoints,
  }) {
    if (scoreA >= targetPoints && (scoreA - scoreB) >= 2) {
      return TeamSide.teamA;
    }
    if (scoreB >= targetPoints && (scoreB - scoreA) >= 2) {
      return TeamSide.teamB;
    }
    return null;
  }

  /// Returns which team is on Set Point (1 point away from winning this set).
  static TeamSide? checkSetPointTeam({
    required int scoreA,
    required int scoreB,
    required int targetPoints,
  }) {
    if (checkSetWinner(scoreA: scoreA, scoreB: scoreB, targetPoints: targetPoints) != null) {
      return null;
    }
    final threshold = deuceThresholdForTarget(targetPoints);
    if (scoreA >= threshold && scoreA - scoreB >= 1) return TeamSide.teamA;
    if (scoreB >= threshold && scoreB - scoreA >= 1) return TeamSide.teamB;
    return null;
  }

  /// Correct Arabic noun for point counts in TTS announcements:
  /// - 3..10 (e.g. 5, 10) -> "نقاط"
  /// - 11+ (e.g. 15, 20, 25, 30) -> "نقطة"
  static String pointsWord(int count) {
    final mod100 = count % 100;
    if (mod100 >= 3 && mod100 <= 10) return 'نقاط';
    return 'نقطة';
  }

  static String milestoneAnnouncement({
    required String teamName,
    required int score,
  }) {
    return 'أكمل $teamName $score ${pointsWord(score)}';
  }

  static String tie5Announcement(int score) {
    return 'تعادل نقاط $score مقابل $score';
  }

  static const String deuceAnnouncement = 'تعادل حاسم، يلزم فارق نقطتين';

  static String setWonAnnouncement(String teamName) {
    return 'انتهى الشوط لصالح $teamName';
  }

  static String matchWonAnnouncement(String teamName) {
    return 'انتهى الشوط لصالح $teamName، مبروك الفوز بالمباراة';
  }

  static String currentScoreAnnouncement({
    required String teamAName,
    required int scoreA,
    required String teamBName,
    required int scoreB,
  }) {
    if (scoreA == scoreB) {
      return 'التعادل $scoreA مقابل $scoreB';
    }
    return 'النتيجة: $teamAName $scoreA، مقابل $teamBName $scoreB';
  }

  /// Evaluates a single newly scored point and determines rules state, log text,
  /// and highest-priority non-overlapping Arabic TTS call.
  static PointEvaluation evaluatePoint({
    required MatchState currentState,
    required TeamSide scoringSide,
  }) {
    final isTieBreak = isTieBreakSet(
      currentSetNumber: currentState.currentSetNumber,
      settings: currentState.settings,
    );
    final targetPoints = isTieBreak ? tieBreakSetTarget : normalSetTarget;
    final deuceThreshold = deuceThresholdForTarget(targetPoints);

    final newA = currentState.scoreA + (scoringSide == TeamSide.teamA ? 1 : 0);
    final newB = currentState.scoreB + (scoringSide == TeamSide.teamB ? 1 : 0);
    final scoringScore = scoringSide == TeamSide.teamA ? newA : newB;
    final scoringTeam = currentState.teamFor(scoringSide);

    final setWinner = checkSetWinner(
      scoreA: newA,
      scoreB: newB,
      targetPoints: targetPoints,
    );

    TeamSide? matchWinner;
    if (setWinner != null && currentState.settings.format.setsToWin > 0) {
      final projectedSets = currentState.setsFor(setWinner) + 1;
      if (projectedSets >= currentState.settings.format.setsToWin) {
        matchWinner = setWinner;
      }
    }

    final isDeuce = setWinner == null &&
        isInDeuceMode(scoreA: newA, scoreB: newB, targetPoints: targetPoints);
    final isDeuceTieMoment =
        setWinner == null && newA == newB && newA >= deuceThreshold;
    final isMultipleOf5Tie =
        setWinner == null && !isDeuceTieMoment && newA == newB && newA > 0 && newA % 5 == 0;
    final isMultipleOf5Milestone =
        setWinner == null && !isDeuceTieMoment && !isMultipleOf5Tie && scoringScore > 0 && scoringScore % 5 == 0;

    // Priority order prevents conflicting or stacked TTS announcements:
    // 1. Set / Match won
    // 2. Deuce tie (24-24+, or 14-14+ in tie-break)
    // 3. Multiple-of-5 tie (5-5, 10-10, 15-15, 20-20...)
    // 4. Multiple-of-5 milestone (5, 10, 15, 20, 25...)
    // 5. Regular point
    if (setWinner != null) {
      final winnerTeam = currentState.teamFor(setWinner);
      if (matchWinner != null) {
        return PointEvaluation(
          targetPoints: targetPoints,
          isTieBreak: isTieBreak,
          isDeuce: false,
          isDeuceTieMoment: false,
          isMultipleOf5Tie: false,
          isMultipleOf5Milestone: false,
          setWinner: setWinner,
          matchWinner: matchWinner,
          eventType: MatchEventType.matchWon,
          eventTitle: 'فوز بالمباراة • ${winnerTeam.name}',
          eventSubtitle: 'حسم الشوط ${currentState.currentSetNumber} بنتيجة $newA - $newB',
          announcementText: matchWonAnnouncement(winnerTeam.name),
        );
      }
      return PointEvaluation(
        targetPoints: targetPoints,
        isTieBreak: isTieBreak,
        isDeuce: false,
        isDeuceTieMoment: false,
        isMultipleOf5Tie: false,
        isMultipleOf5Milestone: false,
        setWinner: setWinner,
        matchWinner: null,
        eventType: MatchEventType.setWon,
        eventTitle: 'حسم الشوط ${currentState.currentSetNumber} • ${winnerTeam.name}',
        eventSubtitle: 'النتيجة النهائية للشوط $newA - $newB',
        announcementText: setWonAnnouncement(winnerTeam.name),
      );
    }

    if (isDeuceTieMoment) {
      return PointEvaluation(
        targetPoints: targetPoints,
        isTieBreak: isTieBreak,
        isDeuce: true,
        isDeuceTieMoment: true,
        isMultipleOf5Tie: false,
        isMultipleOf5Milestone: false,
        setWinner: null,
        matchWinner: null,
        eventType: MatchEventType.deuce,
        eventTitle: 'تعادل حاسم ($newA - $newB)',
        eventSubtitle: 'يلزم فارق نقطتين لحسم الشوط',
        announcementText: deuceAnnouncement,
      );
    }

    if (isMultipleOf5Tie) {
      return PointEvaluation(
        targetPoints: targetPoints,
        isTieBreak: isTieBreak,
        isDeuce: isDeuce,
        isDeuceTieMoment: false,
        isMultipleOf5Tie: true,
        isMultipleOf5Milestone: false,
        setWinner: null,
        matchWinner: null,
        eventType: MatchEventType.tie5,
        eventTitle: 'تعادل $newA - $newB',
        eventSubtitle: 'سجل ${scoringTeam.name} نقطة التعادل',
        announcementText: tie5Announcement(newA),
      );
    }

    if (isMultipleOf5Milestone) {
      return PointEvaluation(
        targetPoints: targetPoints,
        isTieBreak: isTieBreak,
        isDeuce: isDeuce,
        isDeuceTieMoment: false,
        isMultipleOf5Tie: false,
        isMultipleOf5Milestone: true,
        setWinner: null,
        matchWinner: null,
        eventType: MatchEventType.milestone5,
        eventTitle: 'أكمل ${scoringTeam.name} $scoringScore ${pointsWord(scoringScore)}',
        eventSubtitle: isDeuce ? 'وضع فارق نقطتين نشط' : 'مضاعفة 5 نقاط',
        announcementText: milestoneAnnouncement(
          teamName: scoringTeam.name,
          score: scoringScore,
        ),
      );
    }

    final pointLabel = isDeuce ? 'تقدم حاسم • ${scoringTeam.name}' : 'نقطة • ${scoringTeam.name}';
    return PointEvaluation(
      targetPoints: targetPoints,
      isTieBreak: isTieBreak,
      isDeuce: isDeuce,
      isDeuceTieMoment: false,
      isMultipleOf5Tie: false,
      isMultipleOf5Milestone: false,
      setWinner: null,
      matchWinner: null,
      eventType: MatchEventType.point,
      eventTitle: pointLabel,
      eventSubtitle: isDeuce ? 'يحتاج نقطة إضافية لحسم الشوط' : null,
      announcementText: null,
    );
  }
}
