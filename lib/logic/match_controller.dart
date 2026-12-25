import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/match_models.dart';
import '../services/native_bridge.dart';
import 'volleyball_rules.dart';

class MatchController extends ChangeNotifier {
  MatchController({NativeBridge? bridge}) : _providedBridge = bridge {
    _bridge = bridge ?? NativeBridge(onTtsStatusChanged: _handleTtsStatusChanged);
  }

  static const String _matchStorageKey = 'match_state_json_v1';
  static const String _ttsStorageKey = 'tts_settings_json_v1';
  static const int _maxUndoHistory = 80;
  static const int _maxEventLog = 120;

  final NativeBridge? _providedBridge;
  late final NativeBridge _bridge;

  MatchState _state = MatchState.initial();
  TtsSettings _ttsSettings = const TtsSettings();
  TtsStatus _ttsStatus = const TtsStatus();
  List<TtsVoiceInfo> _availableVoices = const [];
  bool _isFullscreen = false;
  bool _isLoaded = false;
  int _eventSeq = 0;

  // Transient UI feedback pulse for scoreboard animations
  TeamSide? _lastScoredSide;
  int _pulseToken = 0;
  String? _activeBannerText;
  int _bannerToken = 0;

  MatchState get state => _state;
  TtsSettings get ttsSettings => _ttsSettings;
  TtsStatus get ttsStatus => _ttsStatus;
  List<TtsVoiceInfo> get availableVoices => _availableVoices;
  bool get isFullscreen => _isFullscreen;
  bool get isLoaded => _isLoaded;
  TeamSide? get lastScoredSide => _lastScoredSide;
  int get pulseToken => _pulseToken;
  String? get activeBannerText => _activeBannerText;
  int get bannerToken => _bannerToken;

  int get currentTargetPoints => VolleyballRules.targetPointsForSet(
        currentSetNumber: _state.currentSetNumber,
        settings: _state.settings,
      );

  bool get isCurrentSetTieBreak => VolleyballRules.isTieBreakSet(
        currentSetNumber: _state.currentSetNumber,
        settings: _state.settings,
      );

  TeamSide? get setPointTeam => VolleyballRules.checkSetPointTeam(
        scoreA: _state.scoreA,
        scoreB: _state.scoreB,
        targetPoints: currentTargetPoints,
      );

  Future<void> initialize() async {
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
    // Apply saved voice once voices are available
    if (_ttsSettings.voiceName != null || _ttsSettings.voiceLocale != null) {
      await _bridge.setVoice(
        voiceName: _ttsSettings.voiceName,
        locale: _ttsSettings.voiceLocale,
      );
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
        HapticFeedback.heavyImpact();
      case MatchEventType.milestone5:
      case MatchEventType.tie5:
        HapticFeedback.mediumImpact();
      default:
        HapticFeedback.lightImpact();
    }
  }

  Future<void> _announceIfEnabled(String text) async {
    // Always cut off previous speech first to avoid overlapping rapid calls.
    if (!_ttsSettings.enabled) {
      await _bridge.stopSpeech();
      return;
    }
    await _bridge.speak(text: text, settings: _ttsSettings);
  }

  void _flashBanner(String text) {
    _activeBannerText = text;
    _bannerToken += 1;
  }

  // --- Match Scoring Actions ---

  void addPoint(TeamSide side) {
    // Stop scoring if the current set or match has already been won.
    if (_state.setWinner != null || _state.matchWinner != null) return;

    final snapshot = _state.toSnapshot();
    final eval = VolleyballRules.evaluatePoint(
      currentState: _state,
      scoringSide: side,
    );

    final newA = _state.scoreA + (side == TeamSide.teamA ? 1 : 0);
    final newB = _state.scoreB + (side == TeamSide.teamB ? 1 : 0);

    var setsA = _state.setsA;
    var setsB = _state.setsB;
    var completedSets = List<SetRecord>.from(_state.completedSets);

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

    final event = MatchEvent(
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
    );

    final lastAnnouncement = eval.announcementText ?? _state.lastAnnouncement;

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
      lastAnnouncement: lastAnnouncement,
      servingSide: side,
      events: _prependEvent(_state.events, event),
      undoStack: _pushUndo(_state.undoStack, snapshot),
    );

    _lastScoredSide = side;
    _pulseToken += 1;

    if (eval.announcementText != null) {
      _flashBanner(eval.announcementText!);
      _announceIfEnabled(eval.announcementText!);
    } else {
      // Cancel any ongoing previous announcement on rapid follow-up point!
      _bridge.stopSpeech();
    }

    _triggerHaptic(eval.eventType);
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
      customTitle: 'إنقاص نقطة (-1) • ${_state.teamFor(side).name}',
      teamSide: side,
    );
  }

  /// Manually sets current set scores (and optionally previous sets counts),
  /// automatically recalculating Deuce status and set/match winner state.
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
      customTitle: 'تعديل يدوي للنتيجة ($clampedA - $clampedB)',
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

    // Revert the just-completed set record if the current set had ended.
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
          ? VolleyballRules.matchWonAnnouncement(wName)
          : VolleyballRules.setWonAnnouncement(wName);
    } else if (newScoreA == newScoreB && newScoreA >= deuceThreshold) {
      announcement = VolleyballRules.deuceAnnouncement;
    }

    final event = MatchEvent(
      id: _nextEventId(),
      timestampIso: DateTime.now().toIso8601String(),
      type: MatchEventType.manualEdit,
      title: customTitle,
      subtitle: newSetWinner != null
          ? 'تم حسم الشوط لصالح ${_state.teamFor(newSetWinner).name}'
          : (newIsDeuce
              ? 'وضع التعادل الحاسم نشط (فرق نقطتين)'
              : 'الأشواط: $setsA - $setsB'),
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
      lastAnnouncement: announcement ?? _state.lastAnnouncement,
      events: _prependEvent(_state.events, event),
      undoStack: _pushUndo(_state.undoStack, snapshot),
    );

    _flashBanner(
      announcement ?? 'تم تعديل النتيجة إلى $newScoreA - $newScoreB',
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

  /// Undoes the last recorded point, restoring exact previous counters, set state,
  /// Deuce state, event history consistency, and announcer memory.
  void undoLastPoint() {
    if (_state.undoStack.isEmpty) return;

    final updatedUndo = List<ScoreSnapshot>.from(_state.undoStack);
    final previous = updatedUndo.removeLast();

    // Immediately cut off any active speech from the undone point.
    _bridge.stopSpeech();

    final trimmedEvents = List<MatchEvent>.from(_state.events);
    if (trimmedEvents.isNotEmpty) {
      // Remove the latest scoring or manual edit event so the match log stays accurate after undo.
      final first = trimmedEvents.first;
      if (first.type == MatchEventType.point ||
          first.type == MatchEventType.milestone5 ||
          first.type == MatchEventType.tie5 ||
          first.type == MatchEventType.deuce ||
          first.type == MatchEventType.setWon ||
          first.type == MatchEventType.matchWon ||
          first.type == MatchEventType.manualEdit) {
        trimmedEvents.removeAt(0);
      }
    }

    final undoEvent = MatchEvent(
      id: _nextEventId(),
      timestampIso: DateTime.now().toIso8601String(),
      type: MatchEventType.undo,
      title: 'تراجع عن آخر نقطة',
      subtitle: 'النتيجة الآن ${previous.scoreA} - ${previous.scoreB}',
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
      events: _prependEvent(trimmedEvents, undoEvent),
      undoStack: updatedUndo,
    );

    _flashBanner('تم التراجع • النتيجة ${previous.scoreA} - ${previous.scoreB}');
    if (_state.settings.announceUndo) {
      _announceIfEnabled('تم التراجع، النتيجة الآن ${previous.scoreA} مقابل ${previous.scoreB}');
    }

    if (_state.settings.hapticEnabled) {
      HapticFeedback.selectionClick();
    }
    notifyListeners();
    _persistMatch();
  }

  /// Starts the next set after a set ends (preserves match history & completed sets).
  void startNextSet() {
    if (_state.setWinner == null || _state.matchWinner != null) return;

    final nextSetNumber = _state.currentSetNumber + 1;
    final nextIsTieBreak = VolleyballRules.isTieBreakSet(
      currentSetNumber: nextSetNumber,
      settings: _state.settings,
    );

    final startEvent = MatchEvent(
      id: _nextEventId(),
      timestampIso: DateTime.now().toIso8601String(),
      type: MatchEventType.info,
      title: nextIsTieBreak
          ? 'بدء الشوط $nextSetNumber الحاسم (15 نقطة)'
          : 'بدء الشوط $nextSetNumber (25 نقطة)',
      subtitle: 'نتيجة الأشواط ${_state.setsA} - ${_state.setsB}',
      setNumber: nextSetNumber,
      scoreA: 0,
      scoreB: 0,
    );

    _bridge.stopSpeech();
    _state = _state.copyWith(
      scoreA: 0,
      scoreB: 0,
      currentSetNumber: nextSetNumber,
      isDeuce: false,
      clearSetWinner: true,
      clearLastAnnouncement: true,
      clearServingSide: true,
      events: _prependEvent(_state.events, startEvent),
      undoStack: const [],
    );

    final msg = nextIsTieBreak
        ? 'بداية الشوط الحاسم حتى خمسة عشر نقطة'
        : 'بداية الشوط رقم $nextSetNumber';
    _flashBanner(msg);
    notifyListeners();
    _persistMatch();
  }

  void resetCurrentSet() {
    _bridge.stopSpeech();
    final event = MatchEvent(
      id: _nextEventId(),
      timestampIso: DateTime.now().toIso8601String(),
      type: MatchEventType.resetSet,
      title: 'إعادة ضبط الشوط ${_state.currentSetNumber}',
      subtitle: 'تم تصفير نقاط الشوط الحالي',
      setNumber: _state.currentSetNumber,
      scoreA: 0,
      scoreB: 0,
    );

    // If the current set had just been finalized, revert that set's win count & record.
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
      clearServingSide: true,
      events: _prependEvent(_state.events, event),
      undoStack: const [],
    );

    _flashBanner('تم تصفير الشوط ${_state.currentSetNumber}');
    notifyListeners();
    _persistMatch();
  }

  void resetMatch() {
    _bridge.stopSpeech();
    final event = MatchEvent(
      id: _nextEventId(),
      timestampIso: DateTime.now().toIso8601String(),
      type: MatchEventType.resetMatch,
      title: 'إعادة ضبط المباراة كاملة',
      subtitle: 'مباراة جديدة بين ${_state.teamA.name} و${_state.teamB.name}',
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
      servingSide: null,
      events: [event],
      undoStack: const [],
      settings: _state.settings.copyWith(sidesSwapped: false),
    );

    _flashBanner('مباراة جديدة جاهزة');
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

  // --- Team & Settings ---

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
      _flashBanner('تم كتم النداء الصوتي');
    } else {
      _flashBanner('تم تشغيل النداء الصوتي');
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
        );
    _flashBanner(text);
    // Allow manual replay even if user clicked the replay icon explicitly,
    // while keeping mute state respected unless they want to test.
    if (_ttsSettings.enabled) {
      await _bridge.speak(text: text, settings: _ttsSettings);
    }
    notifyListeners();
  }

  Future<void> speakPreview(String text) async {
    await _bridge.speak(text: text, settings: _ttsSettings);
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
        locale: newSettings.voiceLocale,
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
    _flashBanner('اتجاه الشاشة: ${next.label}');
  }

  @override
  void dispose() {
    _bridge.stopSpeech();
    if (_providedBridge == null) {
      _bridge.dispose();
    }
    super.dispose();
  }
}
