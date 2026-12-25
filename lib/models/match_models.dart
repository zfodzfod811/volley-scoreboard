import '../logic/security_sanitizer.dart';

enum TeamSide {
  teamA,
  teamB;

  TeamSide get opposite => this == TeamSide.teamA ? TeamSide.teamB : TeamSide.teamA;

  String toJson() => name;

  static TeamSide fromJson(String? value) {
    return value == 'teamB' ? TeamSide.teamB : TeamSide.teamA;
  }
}

enum MatchFormat {
  bestOf5(setsToWin: 3, maxSets: 5),
  bestOf3(setsToWin: 2, maxSets: 3),
  open(setsToWin: 0, maxSets: 0);

  const MatchFormat({
    required this.setsToWin,
    required this.maxSets,
  });

  final int setsToWin;
  final int maxSets;

  String toJson() => name;

  static MatchFormat fromJson(String? value) {
    return MatchFormat.values.firstWhere(
      (f) => f.name == value,
      orElse: () => MatchFormat.bestOf5,
    );
  }
}

enum OrientationPreference {
  auto('auto'),
  landscape('landscape'),
  portrait('portrait');

  const OrientationPreference(this.nativeKey);

  final String nativeKey;

  String toJson() => name;

  static OrientationPreference fromJson(String? value) {
    return OrientationPreference.values.firstWhere(
      (o) => o.name == value,
      orElse: () => OrientationPreference.auto,
    );
  }
}

enum MatchEventType {
  point,
  milestone5,
  tie5,
  deuce,
  setWon,
  matchWon,
  timeout,
  courtSwitch,
  manualEdit,
  undo,
  resetSet,
  resetMatch,
  info;

  String toJson() => name;

  static MatchEventType fromJson(String? value) {
    return MatchEventType.values.firstWhere(
      (t) => t.name == value,
      orElse: () => MatchEventType.info,
    );
  }
}

class TeamConfig {
  const TeamConfig({
    required this.side,
    required this.name,
    required this.colorValue,
  });

  final TeamSide side;
  final String name;
  final int colorValue;

  TeamConfig copyWith({
    String? name,
    int? colorValue,
  }) {
    final fallback = side == TeamSide.teamA ? 'Team A' : 'Team B';
    return TeamConfig(
      side: side,
      name: name != null
          ? SecuritySanitizer.sanitizeTeamName(name, fallback: fallback)
          : this.name,
      colorValue: colorValue != null
          ? SecuritySanitizer.sanitizeOpaqueColor(colorValue, fallback: this.colorValue)
          : this.colorValue,
    );
  }

  Map<String, dynamic> toJson() => {
        'side': side.toJson(),
        'name': name,
        'colorValue': colorValue,
      };

  factory TeamConfig.fromJson(Map<String, dynamic> json, TeamSide fallbackSide) {
    final fallbackName = fallbackSide == TeamSide.teamA ? 'Team A' : 'Team B';
    final fallbackColor = fallbackSide == TeamSide.teamA ? 0xFF0EA5E9 : 0xFFEF4444;
    return TeamConfig(
      side: json['side'] is String
          ? TeamSide.fromJson(json['side'] as String)
          : fallbackSide,
      name: SecuritySanitizer.sanitizeTeamName(
        json['name'] as String?,
        fallback: fallbackName,
      ),
      colorValue: SecuritySanitizer.sanitizeOpaqueColor(
        json['colorValue'],
        fallback: fallbackColor,
      ),
    );
  }
}

class SetRecord {
  const SetRecord({
    required this.setNumber,
    required this.scoreA,
    required this.scoreB,
    required this.targetPoints,
    required this.winner,
    required this.isTieBreak,
  });

  final int setNumber;
  final int scoreA;
  final int scoreB;
  final int targetPoints;
  final TeamSide winner;
  final bool isTieBreak;

  Map<String, dynamic> toJson() => {
        'setNumber': setNumber,
        'scoreA': scoreA,
        'scoreB': scoreB,
        'targetPoints': targetPoints,
        'winner': winner.toJson(),
        'isTieBreak': isTieBreak,
      };

  factory SetRecord.fromJson(Map<String, dynamic> json) {
    return SetRecord(
      setNumber: SecuritySanitizer.clampInt(
        json['setNumber'],
        min: 1,
        max: SecuritySanitizer.maxSetNumber,
        fallback: 1,
      ),
      scoreA: SecuritySanitizer.clampInt(
        json['scoreA'],
        min: 0,
        max: SecuritySanitizer.maxScore,
        fallback: 0,
      ),
      scoreB: SecuritySanitizer.clampInt(
        json['scoreB'],
        min: 0,
        max: SecuritySanitizer.maxScore,
        fallback: 0,
      ),
      targetPoints: SecuritySanitizer.clampInt(
        json['targetPoints'],
        min: 15,
        max: 25,
        fallback: 25,
      ),
      winner: TeamSide.fromJson(json['winner'] as String?),
      isTieBreak: json['isTieBreak'] is bool ? json['isTieBreak'] as bool : false,
    );
  }
}

class MatchEvent {
  const MatchEvent({
    required this.id,
    required this.timestampIso,
    required this.type,
    required this.title,
    this.subtitle,
    this.teamSide,
    this.announcementText,
    required this.setNumber,
    required this.scoreA,
    required this.scoreB,
  });

  final String id;
  final String timestampIso;
  final MatchEventType type;
  final String title;
  final String? subtitle;
  final TeamSide? teamSide;
  final String? announcementText;
  final int setNumber;
  final int scoreA;
  final int scoreB;

  String get formattedScore => '$scoreA - $scoreB';

  String get formattedTime {
    final dt = DateTime.tryParse(timestampIso);
    if (dt == null) return '';
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestampIso': timestampIso,
        'type': type.toJson(),
        'title': title,
        'subtitle': subtitle,
        'teamSide': teamSide?.toJson(),
        'announcementText': announcementText,
        'setNumber': setNumber,
        'scoreA': scoreA,
        'scoreB': scoreB,
      };

  factory MatchEvent.fromJson(Map<String, dynamic> json) {
    final rawSub = json['subtitle'] as String?;
    final rawAnn = json['announcementText'] as String?;
    return MatchEvent(
      id: SecuritySanitizer.sanitizeText(json['id'] as String?, maxLength: 64),
      timestampIso: SecuritySanitizer.sanitizeText(
        json['timestampIso'] as String?,
        maxLength: 40,
      ),
      type: MatchEventType.fromJson(json['type'] as String?),
      title: SecuritySanitizer.sanitizeEventText(json['title'] as String?),
      subtitle: rawSub != null ? SecuritySanitizer.sanitizeEventText(rawSub) : null,
      teamSide: json['teamSide'] is String
          ? TeamSide.fromJson(json['teamSide'] as String)
          : null,
      announcementText: rawAnn != null ? SecuritySanitizer.sanitizeSpeechText(rawAnn) : null,
      setNumber: SecuritySanitizer.clampInt(
        json['setNumber'],
        min: 1,
        max: SecuritySanitizer.maxSetNumber,
        fallback: 1,
      ),
      scoreA: SecuritySanitizer.clampInt(
        json['scoreA'],
        min: 0,
        max: SecuritySanitizer.maxScore,
        fallback: 0,
      ),
      scoreB: SecuritySanitizer.clampInt(
        json['scoreB'],
        min: 0,
        max: SecuritySanitizer.maxScore,
        fallback: 0,
      ),
    );
  }
}

/// Complete immutable snapshot pushed onto the Undo stack before every action.
class ScoreSnapshot {
  const ScoreSnapshot({
    required this.scoreA,
    required this.scoreB,
    required this.setsA,
    required this.setsB,
    required this.currentSetNumber,
    required this.completedSets,
    required this.isDeuce,
    required this.setWinner,
    required this.matchWinner,
    required this.lastAnnouncement,
    required this.servingSide,
    required this.setFirstServer,
    required this.timeoutsUsedA,
    required this.timeoutsUsedB,
    required this.courtSwitchedAt8,
    required this.sidesSwapped,
    required this.eventsCount,
  });

  final int scoreA;
  final int scoreB;
  final int setsA;
  final int setsB;
  final int currentSetNumber;
  final List<SetRecord> completedSets;
  final bool isDeuce;
  final TeamSide? setWinner;
  final TeamSide? matchWinner;
  final String? lastAnnouncement;
  final TeamSide? servingSide;
  final TeamSide setFirstServer;
  final int timeoutsUsedA;
  final int timeoutsUsedB;
  final bool courtSwitchedAt8;
  final bool sidesSwapped;
  final int eventsCount;

  Map<String, dynamic> toJson() => {
        'scoreA': scoreA,
        'scoreB': scoreB,
        'setsA': setsA,
        'setsB': setsB,
        'currentSetNumber': currentSetNumber,
        'completedSets': completedSets.map((s) => s.toJson()).toList(),
        'isDeuce': isDeuce,
        'setWinner': setWinner?.toJson(),
        'matchWinner': matchWinner?.toJson(),
        'lastAnnouncement': lastAnnouncement,
        'servingSide': servingSide?.toJson(),
        'setFirstServer': setFirstServer.toJson(),
        'timeoutsUsedA': timeoutsUsedA,
        'timeoutsUsedB': timeoutsUsedB,
        'courtSwitchedAt8': courtSwitchedAt8,
        'sidesSwapped': sidesSwapped,
        'eventsCount': eventsCount,
      };

  factory ScoreSnapshot.fromJson(Map<String, dynamic> json) {
    final setsRaw = (json['completedSets'] as List<dynamic>?) ?? const [];
    final rawLastAnn = json['lastAnnouncement'] as String?;
    return ScoreSnapshot(
      scoreA: SecuritySanitizer.clampInt(json['scoreA'], min: 0, max: SecuritySanitizer.maxScore, fallback: 0),
      scoreB: SecuritySanitizer.clampInt(json['scoreB'], min: 0, max: SecuritySanitizer.maxScore, fallback: 0),
      setsA: SecuritySanitizer.clampInt(json['setsA'], min: 0, max: SecuritySanitizer.maxSets, fallback: 0),
      setsB: SecuritySanitizer.clampInt(json['setsB'], min: 0, max: SecuritySanitizer.maxSets, fallback: 0),
      currentSetNumber: SecuritySanitizer.clampInt(
        json['currentSetNumber'],
        min: 1,
        max: SecuritySanitizer.maxSetNumber,
        fallback: 1,
      ),
      completedSets: setsRaw
          .whereType<Map<String, dynamic>>()
          .take(SecuritySanitizer.maxCompletedSets)
          .map(SetRecord.fromJson)
          .toList(),
      isDeuce: json['isDeuce'] is bool ? json['isDeuce'] as bool : false,
      setWinner: json['setWinner'] is String
          ? TeamSide.fromJson(json['setWinner'] as String)
          : null,
      matchWinner: json['matchWinner'] is String
          ? TeamSide.fromJson(json['matchWinner'] as String)
          : null,
      lastAnnouncement: rawLastAnn != null ? SecuritySanitizer.sanitizeSpeechText(rawLastAnn) : null,
      servingSide: json['servingSide'] is String
          ? TeamSide.fromJson(json['servingSide'] as String)
          : null,
      setFirstServer: TeamSide.fromJson(json['setFirstServer'] as String?),
      timeoutsUsedA: SecuritySanitizer.clampInt(
        json['timeoutsUsedA'],
        min: 0,
        max: MatchState.maxTimeoutsPerSet,
        fallback: 0,
      ),
      timeoutsUsedB: SecuritySanitizer.clampInt(
        json['timeoutsUsedB'],
        min: 0,
        max: MatchState.maxTimeoutsPerSet,
        fallback: 0,
      ),
      courtSwitchedAt8: json['courtSwitchedAt8'] is bool ? json['courtSwitchedAt8'] as bool : false,
      sidesSwapped: json['sidesSwapped'] is bool ? json['sidesSwapped'] as bool : false,
      eventsCount: SecuritySanitizer.clampInt(
        json['eventsCount'],
        min: 0,
        max: SecuritySanitizer.maxEventsCount,
        fallback: 0,
      ),
    );
  }
}

class MatchSettings {
  const MatchSettings({
    this.enableTieBreak15 = true,
    this.autoCourtSwitch = true,
    this.format = MatchFormat.bestOf5,
    this.keepScreenOn = true,
    this.hapticEnabled = true,
    this.sidesSwapped = false,
    this.darkMode = true,
    this.orientation = OrientationPreference.auto,
    this.announceUndo = false,
    this.announceScoreOnReplayIfEmpty = true,
    this.languageCode = 'ar',
  });

  final bool enableTieBreak15;
  final bool autoCourtSwitch;
  final MatchFormat format;
  final bool keepScreenOn;
  final bool hapticEnabled;
  final bool sidesSwapped;
  final bool darkMode;
  final OrientationPreference orientation;
  final bool announceUndo;
  final bool announceScoreOnReplayIfEmpty;
  final String languageCode;

  MatchSettings copyWith({
    bool? enableTieBreak15,
    bool? autoCourtSwitch,
    MatchFormat? format,
    bool? keepScreenOn,
    bool? hapticEnabled,
    bool? sidesSwapped,
    bool? darkMode,
    OrientationPreference? orientation,
    bool? announceUndo,
    bool? announceScoreOnReplayIfEmpty,
    String? languageCode,
  }) {
    return MatchSettings(
      enableTieBreak15: enableTieBreak15 ?? this.enableTieBreak15,
      autoCourtSwitch: autoCourtSwitch ?? this.autoCourtSwitch,
      format: format ?? this.format,
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
      hapticEnabled: hapticEnabled ?? this.hapticEnabled,
      sidesSwapped: sidesSwapped ?? this.sidesSwapped,
      darkMode: darkMode ?? this.darkMode,
      orientation: orientation ?? this.orientation,
      announceUndo: announceUndo ?? this.announceUndo,
      announceScoreOnReplayIfEmpty:
          announceScoreOnReplayIfEmpty ?? this.announceScoreOnReplayIfEmpty,
      languageCode: SecuritySanitizer.sanitizeLanguageCode(
        languageCode ?? this.languageCode,
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'enableTieBreak15': enableTieBreak15,
        'autoCourtSwitch': autoCourtSwitch,
        'format': format.toJson(),
        'keepScreenOn': keepScreenOn,
        'hapticEnabled': hapticEnabled,
        'sidesSwapped': sidesSwapped,
        'darkMode': darkMode,
        'orientation': orientation.toJson(),
        'announceUndo': announceUndo,
        'announceScoreOnReplayIfEmpty': announceScoreOnReplayIfEmpty,
        'languageCode': languageCode,
      };

  factory MatchSettings.fromJson(Map<String, dynamic> json) {
    return MatchSettings(
      enableTieBreak15: json['enableTieBreak15'] is bool ? json['enableTieBreak15'] as bool : true,
      autoCourtSwitch: json['autoCourtSwitch'] is bool ? json['autoCourtSwitch'] as bool : true,
      format: MatchFormat.fromJson(json['format'] as String?),
      keepScreenOn: json['keepScreenOn'] is bool ? json['keepScreenOn'] as bool : true,
      hapticEnabled: json['hapticEnabled'] is bool ? json['hapticEnabled'] as bool : true,
      sidesSwapped: json['sidesSwapped'] is bool ? json['sidesSwapped'] as bool : false,
      darkMode: json['darkMode'] is bool ? json['darkMode'] as bool : true,
      orientation: OrientationPreference.fromJson(json['orientation'] as String?),
      announceUndo: json['announceUndo'] is bool ? json['announceUndo'] as bool : false,
      announceScoreOnReplayIfEmpty: json['announceScoreOnReplayIfEmpty'] is bool
          ? json['announceScoreOnReplayIfEmpty'] as bool
          : true,
      languageCode: SecuritySanitizer.sanitizeLanguageCode(
        json['languageCode'] as String?,
      ),
    );
  }
}

class TtsVoiceInfo {
  const TtsVoiceInfo({
    required this.name,
    required this.locale,
    required this.label,
    required this.isArabic,
    required this.isNetwork,
    required this.quality,
  });

  final String name;
  final String locale;
  final String label;
  final bool isArabic;
  final bool isNetwork;
  final int quality;

  bool matchesLanguage(String langCode) {
    final normalized = locale.toLowerCase();
    final target = langCode.toLowerCase();
    return normalized == target || normalized.startsWith('$target-');
  }

  factory TtsVoiceInfo.fromMap(Map<dynamic, dynamic> map) {
    return TtsVoiceInfo(
      name: SecuritySanitizer.sanitizeVoiceName(map['name'] as String?) ?? '',
      locale: SecuritySanitizer.sanitizeLocaleTag(map['locale'] as String?) ?? '',
      label: SecuritySanitizer.sanitizeText(map['label'] as String?, maxLength: 80),
      isArabic: map['isArabic'] is bool ? map['isArabic'] as bool : false,
      isNetwork: map['isNetwork'] is bool ? map['isNetwork'] as bool : false,
      quality: SecuritySanitizer.clampInt(map['quality'], min: 0, max: 1000, fallback: 0),
    );
  }
}

class TtsStatus {
  const TtsStatus({
    this.ready = false,
    this.hasArabic = false,
    this.voiceName,
    this.locale,
    this.error,
  });

  final bool ready;
  final bool hasArabic;
  final String? voiceName;
  final String? locale;
  final String? error;

  factory TtsStatus.fromMap(Map<dynamic, dynamic> map) {
    final rawErr = map['error'] as String?;
    return TtsStatus(
      ready: map['ready'] is bool ? map['ready'] as bool : false,
      hasArabic: map['hasArabic'] is bool ? map['hasArabic'] as bool : false,
      voiceName: SecuritySanitizer.sanitizeVoiceName(map['voiceName'] as String?),
      locale: SecuritySanitizer.sanitizeLocaleTag(map['locale'] as String?),
      error: rawErr != null ? SecuritySanitizer.sanitizeText(rawErr, maxLength: 120) : null,
    );
  }
}

class TtsSettings {
  const TtsSettings({
    this.enabled = true,
    this.volume = 1.0,
    this.rate = 0.96,
    this.pitch = 1.0,
    this.voiceName,
    this.voiceLocale,
  });

  final bool enabled;
  final double volume;
  final double rate;
  final double pitch;
  final String? voiceName;
  final String? voiceLocale;

  TtsSettings copyWith({
    bool? enabled,
    double? volume,
    double? rate,
    double? pitch,
    String? voiceName,
    String? voiceLocale,
    bool clearVoice = false,
  }) {
    return TtsSettings(
      enabled: enabled ?? this.enabled,
      volume: volume != null
          ? SecuritySanitizer.clampFiniteDouble(volume, min: 0.0, max: 1.0, fallback: this.volume)
          : this.volume,
      rate: rate != null
          ? SecuritySanitizer.clampFiniteDouble(rate, min: 0.4, max: 2.0, fallback: this.rate)
          : this.rate,
      pitch: pitch != null
          ? SecuritySanitizer.clampFiniteDouble(pitch, min: 0.6, max: 1.5, fallback: this.pitch)
          : this.pitch,
      voiceName: clearVoice
          ? null
          : SecuritySanitizer.sanitizeVoiceName(voiceName ?? this.voiceName),
      voiceLocale: clearVoice
          ? null
          : SecuritySanitizer.sanitizeLocaleTag(voiceLocale ?? this.voiceLocale),
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'volume': volume,
        'rate': rate,
        'pitch': pitch,
        'voiceName': voiceName,
        'voiceLocale': voiceLocale,
      };

  factory TtsSettings.fromJson(Map<String, dynamic> json) {
    return TtsSettings(
      enabled: json['enabled'] is bool ? json['enabled'] as bool : true,
      volume: SecuritySanitizer.clampFiniteDouble(json['volume'], min: 0.0, max: 1.0, fallback: 1.0),
      rate: SecuritySanitizer.clampFiniteDouble(json['rate'], min: 0.4, max: 2.0, fallback: 0.96),
      pitch: SecuritySanitizer.clampFiniteDouble(json['pitch'], min: 0.6, max: 1.5, fallback: 1.0),
      voiceName: SecuritySanitizer.sanitizeVoiceName(json['voiceName'] as String?),
      voiceLocale: SecuritySanitizer.sanitizeLocaleTag(json['voiceLocale'] as String?),
    );
  }
}

class MatchState {
  const MatchState({
    required this.teamA,
    required this.teamB,
    required this.scoreA,
    required this.scoreB,
    required this.setsA,
    required this.setsB,
    required this.currentSetNumber,
    required this.completedSets,
    required this.isDeuce,
    required this.setWinner,
    required this.matchWinner,
    required this.lastAnnouncement,
    required this.servingSide,
    required this.setFirstServer,
    required this.timeoutsUsedA,
    required this.timeoutsUsedB,
    required this.courtSwitchedAt8,
    required this.events,
    required this.undoStack,
    required this.settings,
  });

  static const int maxTimeoutsPerSet = 2;

  factory MatchState.initial() => const MatchState(
        teamA: TeamConfig(
          side: TeamSide.teamA,
          name: 'الفريق أ',
          colorValue: 0xFF0EA5E9,
        ),
        teamB: TeamConfig(
          side: TeamSide.teamB,
          name: 'الفريق ب',
          colorValue: 0xFFEF4444,
        ),
        scoreA: 0,
        scoreB: 0,
        setsA: 0,
        setsB: 0,
        currentSetNumber: 1,
        completedSets: [],
        isDeuce: false,
        setWinner: null,
        matchWinner: null,
        lastAnnouncement: null,
        servingSide: TeamSide.teamA,
        setFirstServer: TeamSide.teamA,
        timeoutsUsedA: 0,
        timeoutsUsedB: 0,
        courtSwitchedAt8: false,
        events: [],
        undoStack: [],
        settings: MatchSettings(),
      );

  final TeamConfig teamA;
  final TeamConfig teamB;
  final int scoreA;
  final int scoreB;
  final int setsA;
  final int setsB;
  final int currentSetNumber;
  final List<SetRecord> completedSets;
  final bool isDeuce;
  final TeamSide? setWinner;
  final TeamSide? matchWinner;
  final String? lastAnnouncement;
  final TeamSide? servingSide;
  final TeamSide setFirstServer;
  final int timeoutsUsedA;
  final int timeoutsUsedB;
  final bool courtSwitchedAt8;
  final List<MatchEvent> events;
  final List<ScoreSnapshot> undoStack;
  final MatchSettings settings;

  TeamConfig teamFor(TeamSide side) => side == TeamSide.teamA ? teamA : teamB;
  int scoreFor(TeamSide side) => side == TeamSide.teamA ? scoreA : scoreB;
  int setsFor(TeamSide side) => side == TeamSide.teamA ? setsA : setsB;
  int timeoutsUsedFor(TeamSide side) =>
      side == TeamSide.teamA ? timeoutsUsedA : timeoutsUsedB;
  int timeoutsRemainingFor(TeamSide side) =>
      (maxTimeoutsPerSet - timeoutsUsedFor(side)).clamp(0, maxTimeoutsPerSet);

  bool get canUndo => undoStack.isNotEmpty;

  ScoreSnapshot toSnapshot() => ScoreSnapshot(
        scoreA: scoreA,
        scoreB: scoreB,
        setsA: setsA,
        setsB: setsB,
        currentSetNumber: currentSetNumber,
        completedSets: List<SetRecord>.from(completedSets),
        isDeuce: isDeuce,
        setWinner: setWinner,
        matchWinner: matchWinner,
        lastAnnouncement: lastAnnouncement,
        servingSide: servingSide,
        setFirstServer: setFirstServer,
        timeoutsUsedA: timeoutsUsedA,
        timeoutsUsedB: timeoutsUsedB,
        courtSwitchedAt8: courtSwitchedAt8,
        sidesSwapped: settings.sidesSwapped,
        eventsCount: events.length,
      );

  MatchState copyWith({
    TeamConfig? teamA,
    TeamConfig? teamB,
    int? scoreA,
    int? scoreB,
    int? setsA,
    int? setsB,
    int? currentSetNumber,
    List<SetRecord>? completedSets,
    bool? isDeuce,
    TeamSide? setWinner,
    bool clearSetWinner = false,
    TeamSide? matchWinner,
    bool clearMatchWinner = false,
    String? lastAnnouncement,
    bool clearLastAnnouncement = false,
    TeamSide? servingSide,
    bool clearServingSide = false,
    TeamSide? setFirstServer,
    int? timeoutsUsedA,
    int? timeoutsUsedB,
    bool? courtSwitchedAt8,
    List<MatchEvent>? events,
    List<ScoreSnapshot>? undoStack,
    MatchSettings? settings,
  }) {
    return MatchState(
      teamA: teamA ?? this.teamA,
      teamB: teamB ?? this.teamB,
      scoreA: scoreA ?? this.scoreA,
      scoreB: scoreB ?? this.scoreB,
      setsA: setsA ?? this.setsA,
      setsB: setsB ?? this.setsB,
      currentSetNumber: currentSetNumber ?? this.currentSetNumber,
      completedSets: completedSets ?? this.completedSets,
      isDeuce: isDeuce ?? this.isDeuce,
      setWinner: clearSetWinner ? null : (setWinner ?? this.setWinner),
      matchWinner: clearMatchWinner ? null : (matchWinner ?? this.matchWinner),
      lastAnnouncement: clearLastAnnouncement
          ? null
          : (lastAnnouncement ?? this.lastAnnouncement),
      servingSide: clearServingSide ? null : (servingSide ?? this.servingSide),
      setFirstServer: setFirstServer ?? this.setFirstServer,
      timeoutsUsedA: timeoutsUsedA ?? this.timeoutsUsedA,
      timeoutsUsedB: timeoutsUsedB ?? this.timeoutsUsedB,
      courtSwitchedAt8: courtSwitchedAt8 ?? this.courtSwitchedAt8,
      events: events ?? this.events,
      undoStack: undoStack ?? this.undoStack,
      settings: settings ?? this.settings,
    );
  }

  Map<String, dynamic> toJson() => {
        'teamA': teamA.toJson(),
        'teamB': teamB.toJson(),
        'scoreA': scoreA,
        'scoreB': scoreB,
        'setsA': setsA,
        'setsB': setsB,
        'currentSetNumber': currentSetNumber,
        'completedSets': completedSets.map((s) => s.toJson()).toList(),
        'isDeuce': isDeuce,
        'setWinner': setWinner?.toJson(),
        'matchWinner': matchWinner?.toJson(),
        'lastAnnouncement': lastAnnouncement,
        'servingSide': servingSide?.toJson(),
        'setFirstServer': setFirstServer.toJson(),
        'timeoutsUsedA': timeoutsUsedA,
        'timeoutsUsedB': timeoutsUsedB,
        'courtSwitchedAt8': courtSwitchedAt8,
        'events': events.map((e) => e.toJson()).toList(),
        'undoStack': undoStack.map((u) => u.toJson()).toList(),
        'settings': settings.toJson(),
      };

  factory MatchState.fromJson(Map<String, dynamic> json) {
    final completedRaw = (json['completedSets'] as List<dynamic>?) ?? const [];
    final eventsRaw = (json['events'] as List<dynamic>?) ?? const [];
    final undoRaw = (json['undoStack'] as List<dynamic>?) ?? const [];
    final rawLastAnn = json['lastAnnouncement'] as String?;
    return MatchState(
      teamA: json['teamA'] is Map<String, dynamic>
          ? TeamConfig.fromJson(json['teamA'] as Map<String, dynamic>, TeamSide.teamA)
          : MatchState.initial().teamA,
      teamB: json['teamB'] is Map<String, dynamic>
          ? TeamConfig.fromJson(json['teamB'] as Map<String, dynamic>, TeamSide.teamB)
          : MatchState.initial().teamB,
      scoreA: SecuritySanitizer.clampInt(json['scoreA'], min: 0, max: SecuritySanitizer.maxScore, fallback: 0),
      scoreB: SecuritySanitizer.clampInt(json['scoreB'], min: 0, max: SecuritySanitizer.maxScore, fallback: 0),
      setsA: SecuritySanitizer.clampInt(json['setsA'], min: 0, max: SecuritySanitizer.maxSets, fallback: 0),
      setsB: SecuritySanitizer.clampInt(json['setsB'], min: 0, max: SecuritySanitizer.maxSets, fallback: 0),
      currentSetNumber: SecuritySanitizer.clampInt(
        json['currentSetNumber'],
        min: 1,
        max: SecuritySanitizer.maxSetNumber,
        fallback: 1,
      ),
      completedSets: completedRaw
          .whereType<Map<String, dynamic>>()
          .take(SecuritySanitizer.maxCompletedSets)
          .map(SetRecord.fromJson)
          .toList(),
      isDeuce: json['isDeuce'] is bool ? json['isDeuce'] as bool : false,
      setWinner: json['setWinner'] is String
          ? TeamSide.fromJson(json['setWinner'] as String)
          : null,
      matchWinner: json['matchWinner'] is String
          ? TeamSide.fromJson(json['matchWinner'] as String)
          : null,
      lastAnnouncement: rawLastAnn != null ? SecuritySanitizer.sanitizeSpeechText(rawLastAnn) : null,
      servingSide: json['servingSide'] is String
          ? TeamSide.fromJson(json['servingSide'] as String)
          : TeamSide.teamA,
      setFirstServer: TeamSide.fromJson(json['setFirstServer'] as String?),
      timeoutsUsedA: SecuritySanitizer.clampInt(
        json['timeoutsUsedA'],
        min: 0,
        max: MatchState.maxTimeoutsPerSet,
        fallback: 0,
      ),
      timeoutsUsedB: SecuritySanitizer.clampInt(
        json['timeoutsUsedB'],
        min: 0,
        max: MatchState.maxTimeoutsPerSet,
        fallback: 0,
      ),
      courtSwitchedAt8: json['courtSwitchedAt8'] is bool ? json['courtSwitchedAt8'] as bool : false,
      events: eventsRaw
          .whereType<Map<String, dynamic>>()
          .take(SecuritySanitizer.maxEventsCount)
          .map(MatchEvent.fromJson)
          .toList(),
      undoStack: undoRaw
          .whereType<Map<String, dynamic>>()
          .take(SecuritySanitizer.maxUndoCount)
          .map(ScoreSnapshot.fromJson)
          .toList(),
      settings: json['settings'] is Map<String, dynamic>
          ? MatchSettings.fromJson(json['settings'] as Map<String, dynamic>)
          : const MatchSettings(),
    );
  }
}

class TeamColorPalette {
  static const List<({String name, int value})> swatches = [
    (name: 'Sky Blue', value: 0xFF0EA5E9),
    (name: 'Crimson', value: 0xFFEF4444),
    (name: 'Emerald', value: 0xFF10B981),
    (name: 'Orange', value: 0xFFF97316),
    (name: 'Royal Purple', value: 0xFF8B5CF6),
    (name: 'Amber Gold', value: 0xFFF59E0B),
    (name: 'Pink', value: 0xFFEC4899),
    (name: 'Teal', value: 0xFF14B8A6),
    (name: 'Indigo', value: 0xFF3B82F6),
    (name: 'Lime', value: 0xFF84CC16),
  ];
}
