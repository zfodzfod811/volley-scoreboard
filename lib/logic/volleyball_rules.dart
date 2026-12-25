import '../l10n/app_localizations.dart';
import '../models/match_models.dart';

class CriticalPointInfo {
  const CriticalPointInfo({
    required this.team,
    required this.isMatchPoint,
  });

  final TeamSide team;
  final bool isMatchPoint;
}

class PointEvaluation {
  const PointEvaluation({
    required this.targetPoints,
    required this.isTieBreak,
    required this.isDeuce,
    required this.isDeuceTieMoment,
    required this.isMultipleOf5Tie,
    required this.isMultipleOf5Milestone,
    required this.shouldSwitchCourtAt8,
    required this.nextServingSide,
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
  final bool shouldSwitchCourtAt8;
  final TeamSide nextServingSide;
  final TeamSide? setWinner;
  final TeamSide? matchWinner;
  final MatchEventType eventType;
  final String eventTitle;
  final String? eventSubtitle;
  final String? announcementText;
}

/// Official FIVB volleyball scoring rules and localized TTS announcer engine.
class VolleyballRules {
  const VolleyballRules._();

  static const int normalSetTarget = 25;
  static const int tieBreakSetTarget = 15;
  static const int tieBreakCourtSwitchPoint = 8;

  /// Determines whether the current set is the decisive tie-break set (15 pts).
  /// - Best of 5: Set 5
  /// - Best of 3: Set 3
  /// - Open play: false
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

  /// Deuce threshold (`24` for 25-pt sets, `14` for 15-pt tie-break).
  static int deuceThresholdForTarget(int targetPoints) => targetPoints - 1;

  /// True when both teams have reached `targetPoints - 1` (24-24+ or 14-14+).
  static bool isInDeuceMode({
    required int scoreA,
    required int scoreB,
    required int targetPoints,
  }) {
    final threshold = deuceThresholdForTarget(targetPoints);
    return scoreA >= threshold && scoreB >= threshold;
  }

  /// Returns winning team when score >= target AND margin >= 2.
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

  /// Returns Set Point or Match Point info if either team is 1 point away from winning.
  static CriticalPointInfo? checkCriticalPoint({
    required MatchState state,
    required int targetPoints,
  }) {
    if (checkSetWinner(
          scoreA: state.scoreA,
          scoreB: state.scoreB,
          targetPoints: targetPoints,
        ) !=
        null) {
      return null;
    }
    final threshold = deuceThresholdForTarget(targetPoints);
    TeamSide? candidate;
    if (state.scoreA >= threshold && state.scoreA - state.scoreB >= 1) {
      candidate = TeamSide.teamA;
    } else if (state.scoreB >= threshold && state.scoreB - state.scoreA >= 1) {
      candidate = TeamSide.teamB;
    }
    if (candidate == null) return null;

    final setsToWin = state.settings.format.setsToWin;
    final isMatchPoint = setsToWin > 0 && (state.setsFor(candidate) + 1) >= setsToWin;
    return CriticalPointInfo(team: candidate, isMatchPoint: isMatchPoint);
  }

  /// FIVB court switch at 8 points in the decisive tie-break set (fires once).
  static bool shouldSwitchCourtAt8({
    required bool isTieBreak,
    required bool alreadySwitchedAt8,
    required bool autoCourtSwitch,
    required int newScoreA,
    required int newScoreB,
    required TeamSide? setWinner,
  }) {
    if (!isTieBreak || alreadySwitchedAt8 || !autoCourtSwitch || setWinner != null) {
      return false;
    }
    return newScoreA >= tieBreakCourtSwitchPoint ||
        newScoreB >= tieBreakCourtSwitchPoint;
  }

  /// Grammatical noun unit for point counts (Arabic 3..10 uses plural "نقاط", English 1 uses singular).
  static String pointsWord(int count, AppLocalizations l10n) {
    if (l10n.language == AppLanguage.ar) {
      final mod100 = count % 100;
      return (mod100 >= 3 && mod100 <= 10)
          ? l10n.tr('ttsMilestonePlural')
          : l10n.tr('ttsMilestoneSingular');
    }
    return count == 1
        ? l10n.tr('ttsMilestoneSingular')
        : l10n.tr('ttsMilestonePlural');
  }

  static String milestoneAnnouncement({
    required String teamName,
    required int score,
    required AppLocalizations l10n,
  }) {
    return l10n.tr('ttsMilestone', {
      'team': teamName,
      'score': score,
      'unit': pointsWord(score, l10n),
    });
  }

  static String tie5Announcement(int score, AppLocalizations l10n) {
    return l10n.tr('ttsTie5', {'score': score});
  }

  static String deuceAnnouncement(AppLocalizations l10n) => l10n.tr('ttsDeuce');

  static String setWonAnnouncement(String teamName, AppLocalizations l10n) {
    return l10n.tr('ttsSetWon', {'team': teamName});
  }

  static String matchWonAnnouncement(String teamName, AppLocalizations l10n) {
    return l10n.tr('ttsMatchWon', {'team': teamName});
  }

  static String currentScoreAnnouncement({
    required String teamAName,
    required int scoreA,
    required String teamBName,
    required int scoreB,
    required AppLocalizations l10n,
  }) {
    if (scoreA == scoreB) {
      return l10n.tr('ttsCurrentTie', {'score': scoreA});
    }
    return l10n.tr('ttsCurrentScore', {
      'teamA': teamAName,
      'scoreA': scoreA,
      'teamB': teamBName,
      'scoreB': scoreB,
    });
  }

  /// Evaluates a single newly scored point under official FIVB rules:
  /// - Side-out serve transition: point winner serves next.
  /// - 25/15 set targets with mandatory 2-point lead (Deuce).
  /// - Tie-break court switch trigger at 8 points.
  /// - Localized priority-ordered TTS announcements (no overlapping calls).
  static PointEvaluation evaluatePoint({
    required MatchState currentState,
    required TeamSide scoringSide,
    AppLocalizations? localizations,
  }) {
    final l10n = localizations ??
        AppLocalizations.of(AppLanguage.fromCode(currentState.settings.languageCode));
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

    final switchAt8 = shouldSwitchCourtAt8(
      isTieBreak: isTieBreak,
      alreadySwitchedAt8: currentState.courtSwitchedAt8,
      autoCourtSwitch: currentState.settings.autoCourtSwitch,
      newScoreA: newA,
      newScoreB: newB,
      setWinner: setWinner,
    );

    final isDeuce = setWinner == null &&
        isInDeuceMode(scoreA: newA, scoreB: newB, targetPoints: targetPoints);
    final isDeuceTieMoment =
        setWinner == null && newA == newB && newA >= deuceThreshold;
    final isMultipleOf5Tie = setWinner == null &&
        !isDeuceTieMoment &&
        newA == newB &&
        newA > 0 &&
        newA % 5 == 0;
    final isMultipleOf5Milestone = setWinner == null &&
        !isDeuceTieMoment &&
        !isMultipleOf5Tie &&
        scoringScore > 0 &&
        scoringScore % 5 == 0;

    // FIVB Side-out Rule: whichever team wins the rally holds serve next.
    final nextServingSide = scoringSide;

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
          shouldSwitchCourtAt8: false,
          nextServingSide: nextServingSide,
          setWinner: setWinner,
          matchWinner: matchWinner,
          eventType: MatchEventType.matchWon,
          eventTitle: l10n.tr('evMatchWonTitle', {'team': winnerTeam.name}),
          eventSubtitle: l10n.tr('evMatchWonSub', {
            'set': currentState.currentSetNumber,
            'scoreA': newA,
            'scoreB': newB,
          }),
          announcementText: matchWonAnnouncement(winnerTeam.name, l10n),
        );
      }
      return PointEvaluation(
        targetPoints: targetPoints,
        isTieBreak: isTieBreak,
        isDeuce: false,
        isDeuceTieMoment: false,
        isMultipleOf5Tie: false,
        isMultipleOf5Milestone: false,
        shouldSwitchCourtAt8: false,
        nextServingSide: nextServingSide,
        setWinner: setWinner,
        matchWinner: null,
        eventType: MatchEventType.setWon,
        eventTitle: l10n.tr('evSetWonTitle', {
          'set': currentState.currentSetNumber,
          'team': winnerTeam.name,
        }),
        eventSubtitle: l10n.tr('evSetWonSub', {'scoreA': newA, 'scoreB': newB}),
        announcementText: setWonAnnouncement(winnerTeam.name, l10n),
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
        shouldSwitchCourtAt8: switchAt8,
        nextServingSide: nextServingSide,
        setWinner: null,
        matchWinner: null,
        eventType: MatchEventType.deuce,
        eventTitle: l10n.tr('evDeuceTitle', {'scoreA': newA, 'scoreB': newB}),
        eventSubtitle: l10n.tr('evDeuceRuleSub'),
        announcementText: deuceAnnouncement(l10n),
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
        shouldSwitchCourtAt8: switchAt8,
        nextServingSide: nextServingSide,
        setWinner: null,
        matchWinner: null,
        eventType: MatchEventType.tie5,
        eventTitle: l10n.tr('evTieTitle', {'scoreA': newA, 'scoreB': newB}),
        eventSubtitle: l10n.tr('evTieSub', {'team': scoringTeam.name}),
        announcementText: tie5Announcement(newA, l10n),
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
        shouldSwitchCourtAt8: switchAt8,
        nextServingSide: nextServingSide,
        setWinner: null,
        matchWinner: null,
        eventType: MatchEventType.milestone5,
        eventTitle: milestoneAnnouncement(
          teamName: scoringTeam.name,
          score: scoringScore,
          l10n: l10n,
        ),
        eventSubtitle: isDeuce
            ? l10n.tr('evDeuceActiveSub')
            : l10n.tr('evMilestoneSub'),
        announcementText: milestoneAnnouncement(
          teamName: scoringTeam.name,
          score: scoringScore,
          l10n: l10n,
        ),
      );
    }

    return PointEvaluation(
      targetPoints: targetPoints,
      isTieBreak: isTieBreak,
      isDeuce: isDeuce,
      isDeuceTieMoment: false,
      isMultipleOf5Tie: false,
      isMultipleOf5Milestone: false,
      shouldSwitchCourtAt8: switchAt8,
      nextServingSide: nextServingSide,
      setWinner: null,
      matchWinner: null,
      eventType: MatchEventType.point,
      eventTitle: isDeuce
          ? l10n.tr('evDeuceLead', {'team': scoringTeam.name})
          : l10n.tr('evPoint', {'team': scoringTeam.name}),
      eventSubtitle: isDeuce ? l10n.tr('evDeuceSub') : null,
      announcementText: null,
    );
  }
}
