import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/match_controller.dart';
import '../../logic/volleyball_rules.dart';
import '../../models/match_models.dart';
import '../theme/app_theme.dart';

class SettingsSheet extends StatefulWidget {
  const SettingsSheet({
    super.key,
    required this.controller,
  });

  final MatchController controller;

  static Future<void> show(BuildContext context, MatchController controller) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Directionality(
          textDirection: controller.language.textDirection,
          child: FractionallySizedBox(
            heightFactor: 0.9,
            child: SettingsSheet(controller: controller),
          ),
        ),
      ),
    );
  }

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  late final TextEditingController _teamAController;
  late final TextEditingController _teamBController;
  late int _teamAColor;
  late int _teamBColor;
  bool _showAllVoices = false;

  @override
  void initState() {
    super.initState();
    final state = widget.controller.state;
    _teamAController = TextEditingController(text: state.teamA.name);
    _teamBController = TextEditingController(text: state.teamB.name);
    _teamAColor = state.teamA.colorValue;
    _teamBColor = state.teamB.colorValue;
    widget.controller.refreshVoices();
  }

  @override
  void dispose() {
    _teamAController.dispose();
    _teamBController.dispose();
    super.dispose();
  }

  void _saveTeams() {
    widget.controller.updateTeams(
      teamAName: _teamAController.text,
      teamAColor: _teamAColor,
      teamBName: _teamBController.text,
      teamBColor: _teamBColor,
    );
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(widget.controller.l10n.tr('savedTeamsToast')),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = ScoreboardColors.of(context);
    return DefaultTabController(
      length: 4,
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final l10n = widget.controller.l10n;
          final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
          return SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomInset),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                    child: Row(
                      children: [
                        Icon(Icons.tune_rounded, color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.tr('settingsTitle'),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded),
                          tooltip: l10n.tr('close'),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      decoration: BoxDecoration(
                        color: c.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.border),
                      ),
                      child: TabBar(
                        indicatorSize: TabBarIndicatorSize.tab,
                        dividerColor: Colors.transparent,
                        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                        indicator: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        labelColor: Colors.white,
                        unselectedLabelColor: c.textSecondary,
                        labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5),
                        tabs: [
                          Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.tr('tabTeams')))),
                          Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.tr('tabRules')))),
                          Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.tr('tabVoice')))),
                          Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.tr('tabAbout')))),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _buildTeamsTab(c, l10n),
                        _buildRulesTab(c, l10n),
                        _buildTtsTab(c, l10n),
                        _buildAboutTab(c, l10n),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTeamsTab(ScoreboardColors c, AppLocalizations l10n) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              _TeamEditorCard(
                label: l10n.tr('teamFirst'),
                nameLabel: l10n.tr('teamNameLabel'),
                pickColorLabel: l10n.tr('pickTeamColor'),
                controller: _teamAController,
                selectedColor: _teamAColor,
                colors: c,
                onColorSelected: (value) {
                  setState(() => _teamAColor = value);
                  widget.controller.updateTeams(teamAColor: value);
                },
                onSubmitted: (_) => _saveTeams(),
              ),
              const SizedBox(height: 14),
              _TeamEditorCard(
                label: l10n.tr('teamSecond'),
                nameLabel: l10n.tr('teamNameLabel'),
                pickColorLabel: l10n.tr('pickTeamColor'),
                controller: _teamBController,
                selectedColor: _teamBColor,
                colors: c,
                onColorSelected: (value) {
                  setState(() => _teamBColor = value);
                  widget.controller.updateTeams(teamBColor: value);
                },
                onSubmitted: (_) => _saveTeams(),
              ),
            ],
          ),
        ),
        // SafeArea-padded bottom action bar so buttons never overlap Android nav bar.
        Container(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + safeBottom),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.border)),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _saveTeams,
                    icon: const Icon(Icons.check_rounded, size: 20),
                    label: Text(
                      l10n.tr('saveTeams'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: widget.controller.toggleSwapSides,
                    icon: const Icon(Icons.swap_horiz_rounded, size: 20),
                    label: Text(
                      l10n.tr('swapSides'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRulesTab(ScoreboardColors c, AppLocalizations l10n) {
    final settings = widget.controller.state.settings;
    final currentLang = widget.controller.language;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + safeBottom),
      children: [
        _SectionCard(
          colors: c,
          title: l10n.tr('languageSection'),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: AppLanguage.values.map((lang) {
              final selected = lang == currentLang;
              return ChoiceChip(
                label: Text(
                  '${lang.nativeName} (${lang.isRtl ? "RTL" : "LTR"})',
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
                selected: selected,
                onSelected: (_) async {
                  final prevA = widget.controller.l10n.tr('defaultTeamA');
                  final prevB = widget.controller.l10n.tr('defaultTeamB');
                  await widget.controller.setLanguage(lang);
                  if (_teamAController.text == prevA) {
                    _teamAController.text = widget.controller.state.teamA.name;
                  }
                  if (_teamBController.text == prevB) {
                    _teamBController.text = widget.controller.state.teamB.name;
                  }
                },
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        _SectionCard(
          colors: c,
          title: l10n.tr('matchFormatSection'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: MatchFormat.values.map((format) {
                  final selected = settings.format == format;
                  final label = switch (format) {
                    MatchFormat.bestOf5 => l10n.tr('formatBestOf5'),
                    MatchFormat.bestOf3 => l10n.tr('formatBestOf3'),
                    MatchFormat.open => l10n.tr('formatOpen'),
                  };
                  return ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) {
                      widget.controller.updateMatchSettings(
                        settings.copyWith(format: format),
                      );
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  l10n.tr('tieBreakToggleTitle'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  settings.format == MatchFormat.bestOf5
                      ? l10n.tr('tieBreakToggleSub5')
                      : settings.format == MatchFormat.bestOf3
                          ? l10n.tr('tieBreakToggleSub3')
                          : l10n.tr('tieBreakToggleSubOpen'),
                  style: TextStyle(color: c.textSecondary, fontSize: 12),
                ),
                value: settings.enableTieBreak15,
                onChanged: (value) {
                  widget.controller.updateMatchSettings(
                    settings.copyWith(enableTieBreak15: value),
                  );
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  l10n.tr('autoCourtSwitchTitle'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  l10n.tr('autoCourtSwitchSub'),
                  style: TextStyle(color: c.textSecondary, fontSize: 12),
                ),
                value: settings.autoCourtSwitch,
                onChanged: (value) {
                  widget.controller.updateMatchSettings(
                    settings.copyWith(autoCourtSwitch: value),
                  );
                },
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.amber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.amber.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.balance_rounded, color: c.amber, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.tr('deuceRuleInfo'),
                        style: TextStyle(fontSize: 12, color: c.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _SectionCard(
          colors: c,
          title: l10n.tr('displaySection'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: OrientationPreference.values.map((mode) {
                  final selected = settings.orientation == mode;
                  final label = switch (mode) {
                    OrientationPreference.auto => l10n.tr('orientationAuto'),
                    OrientationPreference.landscape => l10n.tr('orientationLandscape'),
                    OrientationPreference.portrait => l10n.tr('orientationPortrait'),
                  };
                  return ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) {
                      widget.controller.updateMatchSettings(
                        settings.copyWith(orientation: mode),
                      );
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.tr('keepScreenOn')),
                value: settings.keepScreenOn,
                onChanged: (v) {
                  widget.controller.updateMatchSettings(settings.copyWith(keepScreenOn: v));
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.tr('hapticsTitle')),
                value: settings.hapticEnabled,
                onChanged: (v) {
                  widget.controller.updateMatchSettings(settings.copyWith(hapticEnabled: v));
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.tr('announceUndoTitle')),
                value: settings.announceUndo,
                onChanged: (v) {
                  widget.controller.updateMatchSettings(settings.copyWith(announceUndo: v));
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.tr('darkModeTitle')),
                subtitle: Text(
                  settings.darkMode ? l10n.tr('darkModeSub') : l10n.tr('lightModeSub'),
                  style: TextStyle(color: c.textSecondary, fontSize: 12),
                ),
                value: settings.darkMode,
                onChanged: (v) {
                  widget.controller.updateMatchSettings(settings.copyWith(darkMode: v));
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTtsTab(ScoreboardColors c, AppLocalizations l10n) {
    final tts = widget.controller.ttsSettings;
    final status = widget.controller.ttsStatus;
    final langCode = widget.controller.language.code;
    final allVoices = widget.controller.availableVoices;
    final langVoices = allVoices.where((v) => v.matchesLanguage(langCode)).toList();
    final displayedVoices =
        (_showAllVoices || langVoices.isEmpty) ? allVoices : langVoices;

    final selectedVoiceValue = displayedVoices.any((v) => v.name == tts.voiceName)
        ? tts.voiceName
        : null;

    final teamAName = widget.controller.state.teamA.name;
    final teamBName = widget.controller.state.teamB.name;
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + safeBottom),
      children: [
        _SectionCard(
          colors: c,
          title: l10n.tr('ttsStatusTitle'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    status.ready
                        ? (langVoices.isNotEmpty || status.hasArabic
                            ? Icons.check_circle_rounded
                            : Icons.warning_amber_rounded)
                        : Icons.info_outline_rounded,
                    color: status.ready
                        ? (langVoices.isNotEmpty || status.hasArabic ? c.emerald : c.amber)
                        : c.textSecondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      !status.ready
                          ? (status.error ?? l10n.tr('ttsInitializing'))
                          : (langVoices.isNotEmpty || (langCode == 'ar' && status.hasArabic))
                              ? l10n.tr('ttsReady', {'count': langVoices.length})
                              : l10n.tr('ttsMissingLang'),
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.textPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: widget.controller.reinitializeTts,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(l10n.tr('refreshVoices')),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.controller.openDeviceTtsSettings,
                    icon: const Icon(Icons.settings_voice_rounded, size: 18),
                    label: Text(l10n.tr('deviceTtsSettings')),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _SectionCard(
          colors: c,
          title: l10n.tr('voiceControlsTitle'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  l10n.tr('autoTtsTitle'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  l10n.tr('autoTtsSub'),
                  style: TextStyle(color: c.textSecondary, fontSize: 12),
                ),
                value: tts.enabled,
                onChanged: (v) {
                  widget.controller.updateTtsSettings(tts.copyWith(enabled: v));
                },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.tr('voiceLabel'),
                      style: TextStyle(fontWeight: FontWeight.w700, color: c.textPrimary),
                    ),
                  ),
                  if (langVoices.isNotEmpty)
                    TextButton(
                      onPressed: () => setState(() => _showAllVoices = !_showAllVoices),
                      child: Text(
                        _showAllVoices ? l10n.tr('langVoicesOnly') : l10n.tr('showAllVoices'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                ],
              ),
              if (displayedVoices.isNotEmpty)
                DropdownButtonFormField<String?>(
                  initialValue: selectedVoiceValue,
                  isExpanded: true,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(l10n.tr('defaultVoice')),
                    ),
                    ...displayedVoices.map(
                      (voice) => DropdownMenuItem<String?>(
                        value: voice.name,
                        child: Text(voice.label, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    if (value == null) {
                      widget.controller.updateTtsSettings(tts.copyWith(clearVoice: true));
                      return;
                    }
                    final picked = displayedVoices.firstWhere((v) => v.name == value);
                    widget.controller.updateTtsSettings(
                      tts.copyWith(voiceName: picked.name, voiceLocale: picked.locale),
                    );
                  },
                )
              else
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    l10n.tr('noVoicesHint'),
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
                ),
              const SizedBox(height: 16),
              _LabeledSlider(
                label: l10n.tr('volumeLabel'),
                valueText: '${(tts.volume * 100).round()}%',
                value: tts.volume,
                min: 0.1,
                max: 1.0,
                onChanged: (v) => widget.controller.updateTtsSettings(tts.copyWith(volume: v)),
              ),
              _LabeledSlider(
                label: l10n.tr('rateLabel'),
                valueText: '${tts.rate.toStringAsFixed(2)}x',
                value: tts.rate,
                min: 0.5,
                max: 1.6,
                onChanged: (v) => widget.controller.updateTtsSettings(tts.copyWith(rate: v)),
              ),
              _LabeledSlider(
                label: l10n.tr('pitchLabel'),
                valueText: tts.pitch.toStringAsFixed(2),
                value: tts.pitch,
                min: 0.75,
                max: 1.35,
                onChanged: (v) => widget.controller.updateTtsSettings(tts.copyWith(pitch: v)),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () {
                  widget.controller.speakPreview(
                    VolleyballRules.milestoneAnnouncement(
                      teamName: teamAName,
                      score: 5,
                      l10n: l10n,
                    ),
                  );
                },
                icon: const Icon(Icons.volume_up_rounded),
                label: Text(l10n.tr('testVoiceBtn')),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _SectionCard(
          colors: c,
          title: l10n.tr('phrasesPreviewTitle'),
          child: Column(
            children: [
              _PhrasePreviewTile(
                title: l10n.tr('phraseMilestoneLabel'),
                phrase: VolleyballRules.milestoneAnnouncement(
                  teamName: teamAName,
                  score: 5,
                  l10n: l10n,
                ),
                listenTooltip: l10n.tr('listenTooltip'),
                onTest: () => widget.controller.speakPreview(
                  VolleyballRules.milestoneAnnouncement(
                    teamName: teamAName,
                    score: 5,
                    l10n: l10n,
                  ),
                ),
              ),
              _PhrasePreviewTile(
                title: l10n.tr('phraseTie5Label'),
                phrase: VolleyballRules.tie5Announcement(10, l10n),
                listenTooltip: l10n.tr('listenTooltip'),
                onTest: () => widget.controller.speakPreview(
                  VolleyballRules.tie5Announcement(10, l10n),
                ),
              ),
              _PhrasePreviewTile(
                title: l10n.tr('phraseDeuceLabel'),
                phrase: VolleyballRules.deuceAnnouncement(l10n),
                listenTooltip: l10n.tr('listenTooltip'),
                onTest: () => widget.controller.speakPreview(
                  VolleyballRules.deuceAnnouncement(l10n),
                ),
              ),
              _PhrasePreviewTile(
                title: l10n.tr('phraseSetWonLabel'),
                phrase: VolleyballRules.setWonAnnouncement(teamBName, l10n),
                listenTooltip: l10n.tr('listenTooltip'),
                onTest: () => widget.controller.speakPreview(
                  VolleyballRules.setWonAnnouncement(teamBName, l10n),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAboutTab(ScoreboardColors c, AppLocalizations l10n) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    const fireOrange = Color(0xFFFF6B00);
    const fireAmber = Color(0xFFFFB020);
    const fireCrimson = Color(0xFFDC2626);

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + safeBottom),
      children: [
        // Maker credit hero card: 3 flaming fiery helmets + "Created by Delta Team"
        Container(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                fireCrimson.withValues(alpha: 0.22),
                fireOrange.withValues(alpha: 0.12),
                c.surface,
              ],
            ),
            border: Border.all(
              color: fireOrange.withValues(alpha: 0.65),
              width: 1.8,
            ),
            boxShadow: [
              BoxShadow(
                color: fireOrange.withValues(alpha: 0.18),
                blurRadius: 24,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Column(
            children: [
              Text(
                l10n.tr('aboutDeveloperHeading'),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c.textSecondary,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 14),
              // Circular glowing frame for the 3 flaming helmets emblem
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [fireAmber, fireOrange, fireCrimson],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: fireOrange.withValues(alpha: 0.48),
                      blurRadius: 22,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/images/delta_team_emblem.png',
                    width: 164,
                    height: 164,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 164,
                      height: 164,
                      color: const Color(0xFF0B1324),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.sports_motorsports_rounded, color: fireOrange, size: 36),
                          Icon(Icons.sports_motorsports_rounded, color: fireAmber, size: 48),
                          Icon(Icons.sports_motorsports_rounded, color: fireOrange, size: 36),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              // Exact English maker text flanked by fire icons
              Directionality(
                textDirection: TextDirection.ltr,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B1324).withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: fireAmber.withValues(alpha: 0.65),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.local_fire_department_rounded, color: fireOrange, size: 20),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          l10n.tr('aboutMadeBy'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.local_fire_department_rounded, color: fireAmber, size: 20),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.tr('aboutTagline'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: c.textSecondary,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // App metadata card
        _SectionCard(
          colors: c,
          title: l10n.tr('aboutTitle'),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.sports_volleyball_rounded,
                      color: Theme.of(context).colorScheme.primary,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            l10n.tr('appTitle'),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.tr('aboutAppSubtitle'),
                          style: TextStyle(fontSize: 12, color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 10),
              _AboutInfoRow(
                label: l10n.tr('aboutVersionLabel'),
                value: 'v2.2.0',
                colors: c,
                forceLtrValue: true,
              ),
              const SizedBox(height: 8),
              _AboutInfoRow(
                label: l10n.tr('aboutEngineLabel'),
                value: l10n.tr('aboutEngineValue'),
                colors: c,
              ),
              const SizedBox(height: 8),
              _AboutInfoRow(
                label: l10n.tr('aboutSecurityLabel'),
                value: l10n.tr('aboutSecurityValue'),
                colors: c,
                forceLtrValue: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AboutInfoRow extends StatelessWidget {
  const _AboutInfoRow({
    required this.label,
    required this.value,
    required this.colors,
    this.forceLtrValue = false,
  });

  final String label;
  final String value;
  final ScoreboardColors colors;
  final bool forceLtrValue;

  @override
  Widget build(BuildContext context) {
    final valueWidget = Text(
      value,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: colors.textPrimary,
      ),
      textAlign: TextAlign.end,
    );
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12.5, color: colors.textSecondary, fontWeight: FontWeight.w600),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: forceLtrValue
              ? Directionality(textDirection: TextDirection.ltr, child: valueWidget)
              : valueWidget,
        ),
      ],
    );
  }
}

class _TeamEditorCard extends StatelessWidget {
  const _TeamEditorCard({
    required this.label,
    required this.nameLabel,
    required this.pickColorLabel,
    required this.controller,
    required this.selectedColor,
    required this.colors,
    required this.onColorSelected,
    required this.onSubmitted,
  });

  final String label;
  final String nameLabel;
  final String pickColorLabel;
  final TextEditingController controller;
  final int selectedColor;
  final ScoreboardColors colors;
  final ValueChanged<int> onColorSelected;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Color(selectedColor).withValues(alpha: 0.65),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: Color(selectedColor),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: controller,
            maxLength: 40,
            textInputAction: TextInputAction.done,
            onSubmitted: onSubmitted,
            decoration: InputDecoration(
              labelText: nameLabel,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              isDense: true,
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            pickColorLabel,
            style: TextStyle(fontSize: 12, color: colors.textSecondary, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: TeamColorPalette.swatches.map((swatch) {
              final isSelected = swatch.value == selectedColor;
              return Tooltip(
                message: swatch.name,
                child: InkWell(
                  onTap: () => onColorSelected(swatch.value),
                  borderRadius: BorderRadius.circular(99),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Color(swatch.value),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? Colors.white : Colors.transparent,
                        width: 2.5,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: Color(swatch.value).withValues(alpha: 0.6),
                                blurRadius: 8,
                                spreadRadius: 1,
                              ),
                            ]
                          : null,
                    ),
                    child: isSelected
                        ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
                        : null,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.colors,
    required this.title,
    required this.child,
  });

  final ScoreboardColors colors;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _LabeledSlider extends StatelessWidget {
  const _LabeledSlider({
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const Spacer(),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                valueText,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _PhrasePreviewTile extends StatelessWidget {
  const _PhrasePreviewTile({
    required this.title,
    required this.phrase,
    required this.listenTooltip,
    required this.onTest,
  });

  final String title;
  final String phrase;
  final String listenTooltip;
  final VoidCallback onTest;

  @override
  Widget build(BuildContext context) {
    final c = ScoreboardColors.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(title, style: TextStyle(fontSize: 12, color: c.textSecondary)),
      subtitle: Text(
        phrase,
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.textPrimary),
      ),
      trailing: IconButton(
        onPressed: onTest,
        icon: const Icon(Icons.play_circle_outline_rounded),
        tooltip: listenTooltip,
      ),
    );
  }
}
