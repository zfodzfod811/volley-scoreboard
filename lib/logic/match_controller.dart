import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../models/match_models.dart';
import '../services/native_bridge.dart';
import 'volleyball_rules.dart';

class MatchController extends ChangeNotifier {
  MatchController({NativeBridge? bridge}) : _providedBridge = bridge {
    _bridge = bridge ?? NativeBridge(onTtsStatusChanged: _handleTtsStatusChanged);
  }

  static const String _matchStorageKey = 'match_state_json_v1';
  static const String _ttsStorageKey = 'tts_settings_json_v1';
  static const int _maxUndoHistory = 100;
  static const int _maxEventLog = 150;
  static const int timeoutDurationSeconds = 30;

  final NativeBridge? _providedBridge;
  late final NativeBridge _bridge;

  MatchState _state = MatchState.initial();
  TtsSettings _ttsSettings = const TtsSettings();
  TtsStatus _ttsStatus = const TtsStatus();
  List<TtsVoiceInfo> _availableVoices = const [];
  bool _isFullscreen = false;
  bool _isLoaded = false;
  int _eventSeq = 0;

  // Transient UI feedback pulse
  TeamSide? _lastScoredSide;
  int _pulseToken = 0;
  String? _activeBannerText;
  bool _activeBannerIsCourtSwitch = false;
  int _bannerToken = 0;

  // Optional 30-second timeout countdown timer
  Timer? _timeoutTimer;
  TeamSide? _activeTimeoutTeam;
  int _timeoutSecondsRemaining = 0;
  bool _timeoutPaused = false;

  MatchState get state => _state;
  TtsSettings get ttsSettings => _ttsSettings;
  TtsStatus get ttsStatus => _ttsStatus;
  List<TtsVoiceInfo> get availableVoices => _availableVoices;
  bool get isFullscreen => _isFullscreen;
  bool get isLoaded => _isLoaded;
  TeamSide? get lastScoredSide => _lastScoredSide;
  int get pulseToken => _pulseToken;
  String? get activeBannerText => _activeBannerText;
  bool get activeBannerIsCourtSwitch => _activeBannerIsCourtSwitch;
  int get bannerToken => _bannerToken;

  TeamSide? get activeTimeoutTeam => _activeTimeoutTeam;
  int get timeoutSecondsRemaining => _timeoutSecondsRemaining;
  bool get timeoutPaused => _timeoutPaused;
  bool get hasActiveTimeout => _activeTimeoutTeam != null;

  AppLanguage get language => AppLanguage.fromCode(_state.settings.languageCode);
  AppLocalizations get l10n => AppLocalizations.of(language);

  int get currentTargetPoints => VolleyballRules.targetPointsForSet(
        currentSetNumber: _state.currentSetNumber,
        settings: _state.settings,
      );

  bool get isCurrentSetTieBreak => VolleyballRules.isTieBreakSet(
        currentSetNumber: _state.currentSetNumber,
        settings: _state.settings,
      );

  CriticalPointInfo? get criticalPoint => VolleyballRules.checkCriticalPoint(
        state: _state,
        targetPoints: currentTargetPoints,
      );

  Future<void> initialize() async {
    await AppLocalizations.preloadAll();
    await _loadPersistedState();
    await _bridge.setKeepScreenOn(_state.settings.keepScreenOn);
    await _bridge.setOrientation(_state.settings.orientation);

    final status = await _bridge.getTtsStatus();
    _ttsStatus = status;
    if (status.ready) {
      await refreshVoices();
    } else {
      await _bridge.initTts();
    }

    _isLoaded = true;
    notifyListeners();
  }

  void _handleTtsStatusChanged(TtsStatus status) {
    _ttsStatus = status;
    if (status.ready) {
      refreshVoices();
    }
    notifyListeners();
  }

  Future<void> refreshVoices() async {
    final voices = await _bridge.getVoices();
    _availableVoices = voices;
    if (_ttsSettings.voiceName != null || _ttsSettings.voiceLocale != null) {
      await _bridge.setVoice(
        voiceName: _ttsSettings.voiceName,
        locale: _ttsSettings.voiceLocale,
      );
    } else {
      await _bridge.setVoice(locale: language.defaultTtsLocale);
    }
    notifyListeners();
  }

  Future<void> _loadPersistedState() async {
    final savedMatch = await _bridge.loadString(_matchStorageKey);
    if (savedMatch != null && savedMatch.isNotEmpty) {
      try {
        final decoded = jsonDecode(savedMatch);
        if (decoded is Map<String, dynamic>) {
          _state = MatchState.fromJson(decoded);
        }
      } catch (_) {
        _state = MatchState.initial();
      }
    }

    final savedTts = await _bridge.loadString(_ttsStorageKey);
    if (savedTts != null && savedTts.isNotEmpty) {
      try {
        final decoded = jsonDecode(savedTts);
        if (decoded is Map<String, dynamic>) {
          _ttsSettings = TtsSettings.fromJson(decoded);
        }
      } catch (_) {
        _ttsSettings = const TtsSettings();
      }
    }
  }

  Future<void> _persistMatch() async {
    await _bridge.saveString(_matchStorageKey, jsonEncode(_state.toJson()));
  }

  Future<void> _persistTts() async {
    await _bridge.saveString(_ttsStorageKey, jsonEncode(_ttsSettings.toJson()));
  }

  String _nextEventId() {
    _eventSeq += 1;
    return '${DateTime.now().microsecondsSinceEpoch}_$_eventSeq';
  }

  List<MatchEvent> _prependEvent(List<MatchEvent> existing, MatchEvent event) {
    final updated = [event, ...existing];
    if (updated.length > _maxEventLog) {
      return updated.sublist(0, _maxEventLog);
    }
    return updated;
  }

  List<ScoreSnapshot> _pushUndo(List<ScoreSnapshot> existing, ScoreSnapshot snap) {
    final updated = [...existing, snap];
    if (updated.length > _maxUndoHistory) {
      return updated.sublist(updated.length - _maxUndoHistory);
    }
    return updated;
  }

  void _triggerHaptic(MatchEventType type) {
    if (!_state.settings.hapticEnabled) return;
    switch (type) {
      case MatchEventType.setWon:
      case MatchEventType.matchWon:
      case MatchEventType.deuce:
      case MatchEventType.courtSwitch:
        HapticFeedback.heavyImpact();
      case MatchEventType.milestone5:
      case MatchEventType.tie5:
      case MatchEventType.timeout:
        HapticFeedback.mediumImpact();
      default:
        HapticFeedback.lightImpact();
    }
  }

  Future<void> _announceIfEnabled(String text) async {
    if (!_ttsSettings.enabled) {
      await _bridge.stopSpeech();
      return;
    }
    await _bridge.speak(
      text: text,
      settings: _ttsSettings.copyWith(
        voiceLocale: _ttsSettings.voiceLocale ?? language.defaultTtsLocale,
      ),
    );
  }

  void _flashBanner(String text, {bool isCourtSwitch = false}) {
    _activeBannerText = text;
    _activeBannerIsCourtSwitch = isCourtSwitch;
    _bannerToken += 1;
  }

  // --- Match Scoring & Official FIVB Rules ---

  void addPoint(TeamSide side) {
    if (_state.setWinner != null || _state.matchWinner != null) return;

    final snapshot = _state.toSnapshot();
    final eval = VolleyballRules.evaluatePoint(
      currentState: _state,
      scoringSide: side,
      localizations: l10n,
    );

    final newA = _state.scoreA + (side == TeamSide.teamA ? 1 : 0);
    final newB = _state.scoreB + (side == TeamSide.teamB ? 1 : 0);

    var setsA = _state.setsA;
    var setsB = _state.setsB;
    var completedSets = List<SetRecord>.from(_state.completedSets);
    var updatedSettings = _state.settings;
    var courtSwitchedAt8 = _state.courtSwitchedAt8;

    if (eval.setWinner != null) {
      if (eval.setWinner == TeamSide.teamA) {
        setsA += 1;
      } else {
        setsB += 1;
      }
      completedSets.add(
        SetRecord(
          setNumber: _state.currentSetNumber,
          scoreA: newA,
          scoreB: newB,
          targetPoints: eval.targetPoints,
          winner: eval.setWinner!,
          isTieBreak: eval.isTieBreak,
        ),
      );
    }

    var events = _prependEvent(
      _state.events,
      MatchEvent(
        id: _nextEventId(),
        timestampIso: DateTime.now().toIso8601String(),
        type: eval.eventType,
        title: eval.eventTitle,
        subtitle: eval.eventSubtitle,
        teamSide: eval.setWinner ?? side,
        announcementText: eval.announcementText,
        setNumber: _state.currentSetNumber,
        scoreA: newA,
        scoreB: newB,
      ),
    );

    String? spokenAnnouncement = eval.announcementText;

    // FIVB rule: automatic court switch at 8 points in the decisive tie-break set.
    if (eval.shouldSwitchCourtAt8) {
      courtSwitchedAt8 = true;
      updatedSettings = updatedSettings.copyWith(
        sidesSwapped: !updatedSettings.sidesSwapped,
      );
      events = _prependEvent(
        events,
        MatchEvent(
          id: _nextEventId(),
          timestampIso: DateTime.now().toIso8601String(),
          type: MatchEventType.courtSwitch,
          title: l10n.tr('evCourtSwitchTitle'),
          subtitle: l10n.tr('evCourtSwitchAt8Sub'),
          setNumber: _state.currentSetNumber,
          scoreA: newA,
          scoreB: newB,
        ),
      );
      final switchCall = l10n.tr('ttsCourtSwitch');
      spokenAnnouncement = spokenAnnouncement != null
          ? '$spokenAnnouncement، $switchCall'
          : switchCall;
    }

    _state = _state.copyWith(
      scoreA: newA,
      scoreB: newB,
      setsA: setsA,
      setsB: setsB,
      completedSets: completedSets,
      isDeuce: eval.isDeuce,
      setWinner: eval.setWinner,
      clearSetWinner: eval.setWinner == null,
      matchWinner: eval.matchWinner,
      clearMatchWinner: eval.matchWinner == null,
      lastAnnouncement: spokenAnnouncement ?? _state.lastAnnouncement,
      servingSide: eval.nextServingSide,
      courtSwitchedAt8: courtSwitchedAt8,
      settings: updatedSettings,
      events: events,
      undoStack: _pushUndo(_state.undoStack, snapshot),
    );

    _lastScoredSide = side;
    _pulseToken += 1;

    if (eval.shouldSwitchCourtAt8) {
      _flashBanner(l10n.tr('courtSwitchAt8Banner'), isCourtSwitch: true);
    } else if (spokenAnnouncement != null) {
      _flashBanner(spokenAnnouncement);
    } else {
      _activeBannerText = null;
      _activeBannerIsCourtSwitch = false;
    }

    if (spokenAnnouncement != null) {
      _announceIfEnabled(spokenAnnouncement);
    } else {
      _bridge.stopSpeech();
    }

    _triggerHaptic(eval.shouldSwitchCourtAt8 ? MatchEventType.courtSwitch : eval.eventType);
    notifyListeners();
    _persistMatch();
  }

  /// Manually toggles serve ownership between Team A and Team B.
  void toggleServe() {
    final next = (_state.servingSide ?? TeamSide.teamA).opposite;
    setServingSide(next);
  }

  /// Manually assigns serve ownership (used when tapping serve badge or picking first server).
  void setServingSide(TeamSide side) {
    if (_state.servingSide == side &&
        !(_state.scoreA == 0 && _state.scoreB == 0)) {
      return;
    }
    final snapshot = _state.toSnapshot();
    final isOpeningPoint = _state.scoreA == 0 && _state.scoreB == 0;
    _state = _state.copyWith(
      servingSide: side,
      setFirstServer: isOpeningPoint ? side : _state.setFirstServer,
      undoStack: _pushUndo(_state.undoStack, snapshot),
    );
    if (_state.settings.hapticEnabled) {
      HapticFeedback.selectionClick();
    }
    notifyListeners();
    _persistMatch();
  }

  /// Decrements a team's current set score by 1 (minimum 0) with undo support,
  /// Deuce/winner recalculation, TTS cut-off, and local persistence.
  void decrementPoint(TeamSide side) {
    final current = _state.scoreFor(side);
    if (current <= 0) return;

    final nextA = side == TeamSide.teamA ? _state.scoreA - 1 : _state.scoreA;
    final nextB = side == TeamSide.teamB ? _state.scoreB - 1 : _state.scoreB;
    _applyManualScoreChange(
      newScoreA: nextA,
      newScoreB: nextB,
      customTitle: l10n.tr('evManualDecTitle', {'team': _state.teamFor(side).name}),
      teamSide: side,
    );
  }

  /// Manually sets current set scores (and optionally previous sets tally).
  void setManualScore({
    required int scoreA,
    required int scoreB,
    int? setsA,
    int? setsB,
  }) {
    final clampedA = scoreA.clamp(0, 999);
    final clampedB = scoreB.clamp(0, 999);
    final clampedSetsA = setsA?.clamp(0, 99);
    final clampedSetsB = setsB?.clamp(0, 99);

    _applyManualScoreChange(
      newScoreA: clampedA,
      newScoreB: clampedB,
      overrideSetsA: clampedSetsA,
      overrideSetsB: clampedSetsB,
      customTitle: l10n.tr('evManualEditTitle', {
        'scoreA': clampedA,
        'scoreB': clampedB,
      }),
    );
  }

  void _applyManualScoreChange({
    required int newScoreA,
    required int newScoreB,
    int? overrideSetsA,
    int? overrideSetsB,
    required String customTitle,
    TeamSide? teamSide,
  }) {
    final unchangedScores =
        newScoreA == _state.scoreA && newScoreB == _state.scoreB;
    final unchangedSets = (overrideSetsA == null || overrideSetsA == _state.setsA) &&
        (overrideSetsB == null || overrideSetsB == _state.setsB);
    if (unchangedScores && unchangedSets) return;

    final snapshot = _state.toSnapshot();
    _bridge.stopSpeech();

    final targetPoints = currentTargetPoints;
    final isTieBreak = isCurrentSetTieBreak;

    var setsA = _state.setsA;
    var setsB = _state.setsB;
    var completedSets = List<SetRecord>.from(_state.completedSets);
    if (_state.setWinner != null &&
        completedSets.isNotEmpty &&
        completedSets.last.setNumber == _state.currentSetNumber) {
      final removed = completedSets.removeLast();
      if (removed.winner == TeamSide.teamA && setsA > 0) setsA -= 1;
      if (removed.winner == TeamSide.teamB && setsB > 0) setsB -= 1;
    }

    final setsAExplicitlyChanged =
        overrideSetsA != null && overrideSetsA != _state.setsA;
    final setsBExplicitlyChanged =
        overrideSetsB != null && overrideSetsB != _state.setsB;

    if (setsAExplicitlyChanged) setsA = overrideSetsA;
    if (setsBExplicitlyChanged) setsB = overrideSetsB;

    final newSetWinner = VolleyballRules.checkSetWinner(
      scoreA: newScoreA,
      scoreB: newScoreB,
      targetPoints: targetPoints,
    );

    TeamSide? newMatchWinner;
    if (newSetWinner != null) {
      if (newSetWinner == TeamSide.teamA) {
        setsA += 1;
      } else {
        setsB += 1;
      }
      completedSets.add(
        SetRecord(
          setNumber: _state.currentSetNumber,
          scoreA: newScoreA,
          scoreB: newScoreB,
          targetPoints: targetPoints,
          winner: newSetWinner,
          isTieBreak: isTieBreak,
        ),
      );
      if (_state.settings.format.setsToWin > 0) {
        final winnerSets = newSetWinner == TeamSide.teamA ? setsA : setsB;
        if (winnerSets >= _state.settings.format.setsToWin) {
          newMatchWinner = newSetWinner;
        }
      }
    }

    final newIsDeuce = newSetWinner == null &&
        VolleyballRules.isInDeuceMode(
          scoreA: newScoreA,
          scoreB: newScoreB,
          targetPoints: targetPoints,
        );

    final deuceThreshold = VolleyballRules.deuceThresholdForTarget(targetPoints);
    String? announcement;
    if (newSetWinner != null) {
      final wName = _state.teamFor(newSetWinner).name;
      announcement = newMatchWinner != null
          ? VolleyballRules.matchWonAnnouncement(wName, l10n)
          : VolleyballRules.setWonAnnouncement(wName, l10n);
    } else if (newScoreA == newScoreB && newScoreA >= deuceThreshold) {
      announcement = VolleyballRules.deuceAnnouncement(l10n);
    }

    final courtSwitchedAt8 = isTieBreak &&
        (newScoreA >= VolleyballRules.tieBreakCourtSwitchPoint ||
            newScoreB >= VolleyballRules.tieBreakCourtSwitchPoint) &&
        _state.courtSwitchedAt8;

    final event = MatchEvent(
      id: _nextEventId(),
      timestampIso: DateTime.now().toIso8601String(),
      type: MatchEventType.manualEdit,
      title: customTitle,
      subtitle: newSetWinner != null
          ? l10n.tr('evSetWonTitle', {
              'set': _state.currentSetNumber,
              'team': _state.teamFor(newSetWinner).name,
            })
          : (newIsDeuce
              ? l10n.tr('evDeuceActiveSub')
              : l10n.tr('evSetsSub', {'setsA': setsA, 'setsB': setsB})),
      teamSide: newSetWinner ?? teamSide,
      announcementText: announcement,
      setNumber: _state.currentSetNumber,
      scoreA: newScoreA,
      scoreB: newScoreB,
    );

    _state = _state.copyWith(
      scoreA: newScoreA,
      scoreB: newScoreB,
      setsA: setsA,
      setsB: setsB,
      completedSets: completedSets,
      isDeuce: newIsDeuce,
      setWinner: newSetWinner,
      clearSetWinner: newSetWinner == null,
      matchWinner: newMatchWinner,
      clearMatchWinner: newMatchWinner == null,
      courtSwitchedAt8: courtSwitchedAt8,
      lastAnnouncement: announcement ?? _state.lastAnnouncement,
      events: _prependEvent(_state.events, event),
      undoStack: _pushUndo(_state.undoStack, snapshot),
    );

    _flashBanner(
      announcement ??
          l10n.tr('bannerManualEdit', {
            'scoreA': newScoreA,
            'scoreB': newScoreB,
          }),
    );
    if (announcement != null) {
      _announceIfEnabled(announcement);
    }
    if (_state.settings.hapticEnabled) {
      HapticFeedback.selectionClick();
    }
    notifyListeners();
    _persistMatch();
  }

  // --- Timeouts (Max 2 per team per set, 30 seconds each) ---

  bool callTimeout(TeamSide side) {
    if (_state.setWinner != null || _state.matchWinner != null) return false;
    final used = _state.timeoutsUsedFor(side);
    if (used >= MatchState.maxTimeoutsPerSet) {
      _flashBanner(l10n.tr('timeoutExhausted'));
      notifyListeners();
      return false;
    }

    final snapshot = _state.toSnapshot();
    final nextUsed = used + 1;
    final remaining = MatchState.maxTimeoutsPerSet - nextUsed;
    final teamName = _state.teamFor(side).name;

    final event = MatchEvent(
      id: _nextEventId(),
      timestampIso: DateTime.now().toIso8601String(),
      type: MatchEventType.timeout,
      title: l10n.tr('evTimeoutTitle', {'team': teamName}),
      subtitle: l10n.tr('evTimeoutSub', {'remaining': remaining}),
      teamSide: side,
      announcementText: l10n.tr('ttsTimeout', {'team': teamName}),
      setNumber: _state.currentSetNumber,
      scoreA: _state.scoreA,
      scoreB: _state.scoreB,
    );

    _state = _state.copyWith(
      timeoutsUsedA: side == TeamSide.teamA ? nextUsed : _state.timeoutsUsedA,
      timeoutsUsedB: side == TeamSide.teamB ? nextUsed : _state.timeoutsUsedB,
      events: _prependEvent(_state.events, event),
      undoStack: _pushUndo(_state.undoStack, snapshot),
    );

    _startTimeoutCountdown(side);
    _announceIfEnabled(l10n.tr('ttsTimeout', {'team': teamName}));
    _triggerHaptic(MatchEventType.timeout);
    notifyListeners();
    _persistMatch();
    return true;
  }

  void _startTimeoutCountdown(TeamSide side) {
    _timeoutTimer?.cancel();
    _activeTimeoutTeam = side;
    _timeoutSecondsRemaining = timeoutDurationSeconds;
    _timeoutPaused = false;
    _timeoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_timeoutPaused) return;
      if (_timeoutSecondsRemaining <= 1) {
        timer.cancel();
        _timeoutSecondsRemaining = 0;
        _activeTimeoutTeam = null;
        _flashBanner(l10n.tr('timeoutFinished'));
        _announceIfEnabled(l10n.tr('ttsTimeoutEnd'));
        if (_state.settings.hapticEnabled) {
          HapticFeedback.heavyImpact();
        }
        notifyListeners();
      } else {
        _timeoutSecondsRemaining -= 1;
        notifyListeners();
      }
    });
  }

  void togglePauseTimeout() {
    if (_activeTimeoutTeam == null) return;
    _timeoutPaused = !_timeoutPaused;
    notifyListeners();
  }

  void dismissTimeout() {
    _timeoutTimer?.cancel();
    _timeoutTimer = null;
    _activeTimeoutTeam = null;
    _timeoutSecondsRemaining = 0;
    _timeoutPaused = false;
    notifyListeners();
  }

  /// Restores full previous snapshot (score, sets, serve, timeouts, court switch).
  void undoLastPoint() {
    if (_state.undoStack.isEmpty) return;

    final updatedUndo = List<ScoreSnapshot>.from(_state.undoStack);
    final previous = updatedUndo.removeLast();

    _bridge.stopSpeech();

    final trimmedEvents = List<MatchEvent>.from(_state.events);
    while (trimmedEvents.length > previous.eventsCount && trimmedEvents.isNotEmpty) {
      trimmedEvents.removeAt(0);
    }

    final undoEvent = MatchEvent(
      id: _nextEventId(),
      timestampIso: DateTime.now().toIso8601String(),
      type: MatchEventType.undo,
      title: l10n.tr('evUndoTitle'),
      subtitle: l10n.tr('evUndoSub', {
        'scoreA': previous.scoreA,
        'scoreB': previous.scoreB,
      }),
      setNumber: previous.currentSetNumber,
      scoreA: previous.scoreA,
      scoreB: previous.scoreB,
    );

    _state = _state.copyWith(
      scoreA: previous.scoreA,
      scoreB: previous.scoreB,
      setsA: previous.setsA,
      setsB: previous.setsB,
      currentSetNumber: previous.currentSetNumber,
      completedSets: previous.completedSets,
      isDeuce: previous.isDeuce,
      setWinner: previous.setWinner,
      clearSetWinner: previous.setWinner == null,
      matchWinner: previous.matchWinner,
      clearMatchWinner: previous.matchWinner == null,
      lastAnnouncement: previous.lastAnnouncement,
      clearLastAnnouncement: previous.lastAnnouncement == null,
      servingSide: previous.servingSide,
      clearServingSide: previous.servingSide == null,
      setFirstServer: previous.setFirstServer,
      timeoutsUsedA: previous.timeoutsUsedA,
      timeoutsUsedB: previous.timeoutsUsedB,
      courtSwitchedAt8: previous.courtSwitchedAt8,
      settings: _state.settings.copyWith(sidesSwapped: previous.sidesSwapped),
      events: _prependEvent(trimmedEvents, undoEvent),
      undoStack: updatedUndo,
    );

    _flashBanner(l10n.tr('bannerUndo', {
      'scoreA': previous.scoreA,
      'scoreB': previous.scoreB,
    }));
    if (_state.settings.announceUndo) {
      _announceIfEnabled(l10n.tr('ttsUndo', {
        'scoreA': previous.scoreA,
        'scoreB': previous.scoreB,
      }));
    }

    if (_state.settings.hapticEnabled) {
      HapticFeedback.selectionClick();
    }
    notifyListeners();
    _persistMatch();
  }

  /// Starts next set: alternates initial server (or uses manual choice), resets timeouts,
  /// and automatically switches court sides when FIVB autoCourtSwitch is enabled.
  void startNextSet({TeamSide? firstServer}) {
    if (_state.setWinner == null || _state.matchWinner != null) return;
    dismissTimeout();

    final nextSetNumber = _state.currentSetNumber + 1;
    final nextIsTieBreak = VolleyballRules.isTieBreakSet(
      currentSetNumber: nextSetNumber,
      settings: _state.settings,
    );
    final nextFirstServer = firstServer ?? _state.setFirstServer.opposite;
    final willSwitchSides = _state.settings.autoCourtSwitch;
    final nextSettings = willSwitchSides
        ? _state.settings.copyWith(sidesSwapped: !_state.settings.sidesSwapped)
        : _state.settings;

    var events = _prependEvent(
      _state.events,
      MatchEvent(
        id: _nextEventId(),
        timestampIso: DateTime.now().toIso8601String(),
        type: MatchEventType.info,
        title: nextIsTieBreak
            ? l10n.tr('evStartTieBreakTitle', {'set': nextSetNumber})
            : l10n.tr('evStartSetTitle', {'set': nextSetNumber}),
        subtitle: l10n.tr('evSetsSub', {
          'setsA': _state.setsA,
          'setsB': _state.setsB,
        }),
        setNumber: nextSetNumber,
        scoreA: 0,
        scoreB: 0,
      ),
    );

    if (willSwitchSides) {
      events = _prependEvent(
        events,
        MatchEvent(
          id: _nextEventId(),
          timestampIso: DateTime.now().toIso8601String(),
          type: MatchEventType.courtSwitch,
          title: l10n.tr('evCourtSwitchTitle'),
          subtitle: l10n.tr('evCourtSwitchSetSub'),
          setNumber: nextSetNumber,
          scoreA: 0,
          scoreB: 0,
        ),
      );
    }

    _bridge.stopSpeech();
    _state = _state.copyWith(
      scoreA: 0,
      scoreB: 0,
      currentSetNumber: nextSetNumber,
      isDeuce: false,
      clearSetWinner: true,
      clearLastAnnouncement: true,
      servingSide: nextFirstServer,
      setFirstServer: nextFirstServer,
      timeoutsUsedA: 0,
      timeoutsUsedB: 0,
      courtSwitchedAt8: false,
      settings: nextSettings,
      events: events,
      undoStack: const [],
    );

    _flashBanner(
      willSwitchSides
          ? l10n.tr('courtSwitchBanner')
          : (nextIsTieBreak
              ? l10n.tr('bannerStartTieBreak')
              : l10n.tr('bannerStartSet', {'set': nextSetNumber})),
      isCourtSwitch: willSwitchSides,
    );
    notifyListeners();
    _persistMatch();
  }

  void resetCurrentSet() {
    dismissTimeout();
    _bridge.stopSpeech();
    final event = MatchEvent(
      id: _nextEventId(),
      timestampIso: DateTime.now().toIso8601String(),
      type: MatchEventType.resetSet,
      title: l10n.tr('evResetSetTitle', {'set': _state.currentSetNumber}),
      subtitle: l10n.tr('evResetSetSub'),
      setNumber: _state.currentSetNumber,
      scoreA: 0,
      scoreB: 0,
    );

    var setsA = _state.setsA;
    var setsB = _state.setsB;
    var completed = List<SetRecord>.from(_state.completedSets);
    if (_state.setWinner != null &&
        completed.isNotEmpty &&
        completed.last.setNumber == _state.currentSetNumber) {
      final removed = completed.removeLast();
      if (removed.winner == TeamSide.teamA && setsA > 0) setsA -= 1;
      if (removed.winner == TeamSide.teamB && setsB > 0) setsB -= 1;
    }

    _state = _state.copyWith(
      scoreA: 0,
      scoreB: 0,
      setsA: setsA,
      setsB: setsB,
      completedSets: completed,
      isDeuce: false,
      clearSetWinner: true,
      clearMatchWinner: true,
      clearLastAnnouncement: true,
      servingSide: _state.setFirstServer,
      timeoutsUsedA: 0,
      timeoutsUsedB: 0,
      courtSwitchedAt8: false,
      events: _prependEvent(_state.events, event),
      undoStack: const [],
    );

    _flashBanner(l10n.tr('bannerResetSet', {'set': _state.currentSetNumber}));
    notifyListeners();
    _persistMatch();
  }

  void resetMatch() {
    dismissTimeout();
    _bridge.stopSpeech();
    final event = MatchEvent(
      id: _nextEventId(),
      timestampIso: DateTime.now().toIso8601String(),
      type: MatchEventType.resetMatch,
      title: l10n.tr('evResetMatchTitle'),
      subtitle: l10n.tr('evResetMatchSub', {
        'teamA': _state.teamA.name,
        'teamB': _state.teamB.name,
      }),
      setNumber: 1,
      scoreA: 0,
      scoreB: 0,
    );

    _state = MatchState(
      teamA: _state.teamA,
      teamB: _state.teamB,
      scoreA: 0,
      scoreB: 0,
      setsA: 0,
      setsB: 0,
      currentSetNumber: 1,
      completedSets: const [],
      isDeuce: false,
      setWinner: null,
      matchWinner: null,
      lastAnnouncement: null,
      servingSide: TeamSide.teamA,
      setFirstServer: TeamSide.teamA,
      timeoutsUsedA: 0,
      timeoutsUsedB: 0,
      courtSwitchedAt8: false,
      events: [event],
      undoStack: const [],
      settings: _state.settings.copyWith(sidesSwapped: false),
    );

    _flashBanner(l10n.tr('bannerNewMatch'));
    notifyListeners();
    _persistMatch();
  }

  void toggleSwapSides() {
    _state = _state.copyWith(
      settings: _state.settings.copyWith(
        sidesSwapped: !_state.settings.sidesSwapped,
      ),
    );
    if (_state.settings.hapticEnabled) {
      HapticFeedback.selectionClick();
    }
    notifyListeners();
    _persistMatch();
  }

  // --- Team, Language & Settings ---

  Future<void> setLanguage(AppLanguage nextLang) async {
    if (nextLang.code == _state.settings.languageCode) return;

    // Update default team names smoothly only if user hasn't customized them.
    final prevL10n = l10n;
    final nextL10n = AppLocalizations.of(nextLang);
    var nextTeamA = _state.teamA;
    var nextTeamB = _state.teamB;
    if (_state.teamA.name == prevL10n.tr('defaultTeamA')) {
      nextTeamA = nextTeamA.copyWith(name: nextL10n.tr('defaultTeamA'));
    }
    if (_state.teamB.name == prevL10n.tr('defaultTeamB')) {
      nextTeamB = nextTeamB.copyWith(name: nextL10n.tr('defaultTeamB'));
    }

    _state = _state.copyWith(
      teamA: nextTeamA,
      teamB: nextTeamB,
      settings: _state.settings.copyWith(languageCode: nextLang.code),
    );

    // Switch Kotlin TTS voice locale to match the newly selected UI language.
    _ttsSettings = _ttsSettings.copyWith(clearVoice: true);
    await _bridge.setVoice(locale: nextLang.defaultTtsLocale);
    await _persistTts();
    await _persistMatch();
    notifyListeners();
  }

  void updateTeams({
    String? teamAName,
    int? teamAColor,
    String? teamBName,
    int? teamBColor,
  }) {
    final cleanedA = teamAName?.trim();
    final cleanedB = teamBName?.trim();
    _state = _state.copyWith(
      teamA: _state.teamA.copyWith(
        name: (cleanedA != null && cleanedA.isNotEmpty) ? cleanedA : _state.teamA.name,
        colorValue: teamAColor ?? _state.teamA.colorValue,
      ),
      teamB: _state.teamB.copyWith(
        name: (cleanedB != null && cleanedB.isNotEmpty) ? cleanedB : _state.teamB.name,
        colorValue: teamBColor ?? _state.teamB.colorValue,
      ),
    );
    notifyListeners();
    _persistMatch();
  }

  void updateMatchSettings(MatchSettings newSettings) {
    final oldSettings = _state.settings;
    final newTarget = VolleyballRules.targetPointsForSet(
      currentSetNumber: _state.currentSetNumber,
      settings: newSettings,
    );
    final updatedDeuce = _state.setWinner == null &&
        VolleyballRules.isInDeuceMode(
          scoreA: _state.scoreA,
          scoreB: _state.scoreB,
          targetPoints: newTarget,
        );

    _state = _state.copyWith(
      settings: newSettings,
      isDeuce: updatedDeuce,
    );

    if (oldSettings.keepScreenOn != newSettings.keepScreenOn) {
      _bridge.setKeepScreenOn(newSettings.keepScreenOn);
    }
    if (oldSettings.orientation != newSettings.orientation) {
      _bridge.setOrientation(newSettings.orientation);
    }

    notifyListeners();
    _persistMatch();
  }

  // --- Audio / TTS ---

  void toggleMute() {
    final nextEnabled = !_ttsSettings.enabled;
    _ttsSettings = _ttsSettings.copyWith(enabled: nextEnabled);
    if (!nextEnabled) {
      _bridge.stopSpeech();
      _flashBanner(l10n.tr('mutedBanner'));
    } else {
      _flashBanner(l10n.tr('unmutedBanner'));
    }
    notifyListeners();
    _persistTts();
  }

  Future<void> replayLastAnnouncement() async {
    final text = _state.lastAnnouncement ??
        VolleyballRules.currentScoreAnnouncement(
          teamAName: _state.teamA.name,
          scoreA: _state.scoreA,
          teamBName: _state.teamB.name,
          scoreB: _state.scoreB,
          l10n: l10n,
        );
    _flashBanner(text);
    if (_ttsSettings.enabled) {
      await _bridge.speak(
        text: text,
        settings: _ttsSettings.copyWith(
          voiceLocale: _ttsSettings.voiceLocale ?? language.defaultTtsLocale,
        ),
      );
    }
    notifyListeners();
  }

  Future<void> speakPreview(String text) async {
    await _bridge.speak(
      text: text,
      settings: _ttsSettings.copyWith(
        voiceLocale: _ttsSettings.voiceLocale ?? language.defaultTtsLocale,
      ),
    );
  }

  Future<void> updateTtsSettings(TtsSettings newSettings) async {
    final voiceChanged = newSettings.voiceName != _ttsSettings.voiceName ||
        newSettings.voiceLocale != _ttsSettings.voiceLocale;
    _ttsSettings = newSettings;
    if (!newSettings.enabled) {
      await _bridge.stopSpeech();
    } else if (voiceChanged) {
      await _bridge.setVoice(
        voiceName: newSettings.voiceName,
        locale: newSettings.voiceLocale ?? language.defaultTtsLocale,
      );
    }
    notifyListeners();
    await _persistTts();
  }

  Future<void> openDeviceTtsSettings() async {
    await _bridge.openTtsSettings();
  }

  Future<void> reinitializeTts() async {
    await _bridge.initTts();
    await refreshVoices();
  }

  // --- Fullscreen & Orientation ---

  Future<void> toggleFullscreen() async {
    _isFullscreen = !_isFullscreen;
    await _bridge.setFullscreen(_isFullscreen);
    notifyListeners();
  }

  Future<void> cycleOrientation() async {
    final next = switch (_state.settings.orientation) {
      OrientationPreference.auto => OrientationPreference.landscape,
      OrientationPreference.landscape => OrientationPreference.portrait,
      OrientationPreference.portrait => OrientationPreference.auto,
    };
    updateMatchSettings(_state.settings.copyWith(orientation: next));
    final modeLabel = switch (next) {
      OrientationPreference.auto => l10n.tr('orientationAuto'),
      OrientationPreference.landscape => l10n.tr('orientationLandscape'),
      OrientationPreference.portrait => l10n.tr('orientationPortrait'),
    };
    _flashBanner(l10n.tr('orientationChangedBanner', {'mode': modeLabel}));
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    _bridge.stopSpeech();
    if (_providedBridge == null) {
      _bridge.dispose();
    }
    super.dispose();
  }
}
