import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/match_controller.dart';
import '../../logic/volleyball_rules.dart';
import '../../models/match_models.dart';
import '../theme/app_theme.dart';
import '../widgets/edit_score_dialog.dart';
import '../widgets/match_log_sheet.dart';
import '../widgets/serving_player_illustration.dart';
import '../widgets/settings_sheet.dart';

class ScoreboardScreen extends StatelessWidget {
  const ScoreboardScreen({super.key, required this.controller});

  final MatchController controller;

  Future<void> _confirmReset(BuildContext context, {required bool fullMatch}) async {
    final l10n = controller.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: controller.language.textDirection,
        child: AlertDialog(
          title: Text(
            fullMatch
                ? l10n.tr('resetMatchConfirmTitle')
                : l10n.tr('resetSetConfirmTitle'),
          ),
          content: Text(
            fullMatch
                ? l10n.tr('resetMatchConfirmBody')
                : l10n.tr('resetSetConfirmBody', {
                    'set': controller.state.currentSetNumber,
                  }),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.tr('cancel')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: ScoreboardColors.of(ctx).rose,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                fullMatch
                    ? l10n.tr('resetMatchAction')
                    : l10n.tr('resetSetAction'),
              ),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      if (fullMatch) {
        controller.resetMatch();
      } else {
        controller.resetCurrentSet();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;
        final l10n = controller.l10n;
        final c = ScoreboardColors.of(context);
        final isLandscape = MediaQuery.sizeOf(context).width >
            MediaQuery.sizeOf(context).height;
        final startSide =
            state.settings.sidesSwapped ? TeamSide.teamB : TeamSide.teamA;
        final endSide = startSide.opposite;

        return Scaffold(
          body: SafeArea(
            top: !controller.isFullscreen,
            bottom: !controller.isFullscreen,
            child: Stack(
              children: [
                Column(
                  children: [
                    _TopScoreHeader(
                      controller: controller,
                      l10n: l10n,
                      colors: c,
                      compact: isLandscape,
                    ),
                    if (controller.hasActiveTimeout)
                      _TimeoutCountdownBanner(
                        controller: controller,
                        l10n: l10n,
                        colors: c,
                        compact: isLandscape,
                      )
                    else if (state.isDeuce || controller.activeBannerText != null)
                      _StatusBannerStrip(
                        isDeuce: state.isDeuce,
                        isCourtSwitch: controller.activeBannerIsCourtSwitch,
                        bannerText: controller.activeBannerText,
                        l10n: l10n,
                        colors: c,
                        compact: isLandscape,
                      ),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          isLandscape ? 10 : 12,
                          isLandscape ? 6 : 8,
                          isLandscape ? 10 : 12,
                          isLandscape ? 6 : 8,
                        ),
                        child: isLandscape
                            ? Row(
                                children: [
                                  Expanded(
                                    child: _TeamScoreCard(
                                      controller: controller,
                                      side: startSide,
                                      l10n: l10n,
                                      colors: c,
                                      compact: true,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  _CenterSetsColumn(
                                    controller: controller,
                                    startSide: startSide,
                                    endSide: endSide,
                                    l10n: l10n,
                                    colors: c,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _TeamScoreCard(
                                      controller: controller,
                                      side: endSide,
                                      l10n: l10n,
                                      colors: c,
                                      compact: true,
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                children: [
                                  _PortraitSetsStrip(
                                    controller: controller,
                                    l10n: l10n,
                                    colors: c,
                                  ),
                                  const SizedBox(height: 10),
                                  Expanded(
                                    child: _TeamScoreCard(
                                      controller: controller,
                                      side: startSide,
                                      l10n: l10n,
                                      colors: c,
                                      compact: false,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Expanded(
                                    child: _TeamScoreCard(
                                      controller: controller,
                                      side: endSide,
                                      l10n: l10n,
                                      colors: c,
                                      compact: false,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    _BottomActionAndLogBar(
                      controller: controller,
                      l10n: l10n,
                      colors: c,
                      compact: isLandscape,
                      onResetSet: () => _confirmReset(context, fullMatch: false),
                      onResetMatch: () => _confirmReset(context, fullMatch: true),
                    ),
                  ],
                ),
                if (state.setWinner != null || state.matchWinner != null)
                  _WinnerOverlay(
                    controller: controller,
                    l10n: l10n,
                    colors: c,
                    onResetMatch: () => _confirmReset(context, fullMatch: true),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TopScoreHeader extends StatelessWidget {
  const _TopScoreHeader({
    required this.controller,
    required this.l10n,
    required this.colors,
    required this.compact,
  });

  final MatchController controller;
  final AppLocalizations l10n;
  final ScoreboardColors colors;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final ttsEnabled = controller.ttsSettings.enabled;
    final target = controller.currentTargetPoints;
    final isTieBreak = controller.isCurrentSetTieBreak;
    final orientationLabel = switch (state.settings.orientation) {
      OrientationPreference.auto => l10n.tr('orientationAuto'),
      OrientationPreference.landscape => l10n.tr('orientationLandscape'),
      OrientationPreference.portrait => l10n.tr('orientationPortrait'),
    };

    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 10, vertical: compact ? 6 : 8),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isTieBreak
                    ? colors.amber.withValues(alpha: 0.16)
                    : colors.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isTieBreak ? colors.amber : colors.border,
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isTieBreak
                          ? Icons.local_fire_department_rounded
                          : Icons.sports_volleyball_rounded,
                      size: 16,
                      color: isTieBreak ? colors.amber : Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isTieBreak
                          ? '${l10n.tr('tieBreakSetLabel', {'set': state.currentSetNumber})} • $target'
                          : '${l10n.tr('setLabel', {'set': state.currentSetNumber})} • $target',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: compact ? 12 : 13,
                        color: isTieBreak ? colors.amber : colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _HeaderIconButton(
                icon: Icons.edit_rounded,
                color: colors.textPrimary,
                tooltip: l10n.tr('editScore'),
                onPressed: () => EditScoreDialog.show(context, controller),
              ),
              _HeaderIconButton(
                icon: ttsEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                color: ttsEnabled ? colors.emerald : colors.rose,
                tooltip: ttsEnabled ? l10n.tr('mute') : l10n.tr('unmute'),
                onPressed: controller.toggleMute,
              ),
              _HeaderIconButton(
                icon: Icons.record_voice_over_rounded,
                color: colors.textPrimary,
                tooltip: l10n.tr('replayAnnouncement'),
                onPressed: controller.replayLastAnnouncement,
              ),
              _HeaderIconButton(
                icon: Icons.screen_rotation_rounded,
                color: colors.textPrimary,
                tooltip: l10n.tr('changeOrientation', {'mode': orientationLabel}),
                onPressed: controller.cycleOrientation,
              ),
              _HeaderIconButton(
                icon: controller.isFullscreen
                    ? Icons.fullscreen_exit_rounded
                    : Icons.fullscreen_rounded,
                color: controller.isFullscreen
                    ? Theme.of(context).colorScheme.primary
                    : colors.textPrimary,
                tooltip: controller.isFullscreen
                    ? l10n.tr('exitFullscreen')
                    : l10n.tr('enterFullscreen'),
                onPressed: controller.toggleFullscreen,
              ),
              _HeaderIconButton(
                icon: Icons.settings_rounded,
                color: colors.textPrimary,
                tooltip: l10n.tr('settings'),
                onPressed: () => SettingsSheet.show(context, controller),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, color: color, size: 21),
    );
  }
}

class _TimeoutCountdownBanner extends StatelessWidget {
  const _TimeoutCountdownBanner({
    required this.controller,
    required this.l10n,
    required this.colors,
    required this.compact,
  });

  final MatchController controller;
  final AppLocalizations l10n;
  final ScoreboardColors colors;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final teamSide = controller.activeTimeoutTeam;
    if (teamSide == null) return const SizedBox.shrink();
    final team = controller.state.teamFor(teamSide);
    final accent = Color(team.colorValue);
    final secs = controller.timeoutSecondsRemaining;
    final formatted = '00:${secs.toString().padLeft(2, '0')}';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: compact ? 6 : 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.2),
        border: Border(bottom: BorderSide(color: accent, width: 1.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.timer_rounded, color: accent, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.tr('timeoutActive', {'team': team.name}),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: compact ? 12.5 : 13.5,
                color: colors.textPrimary,
              ),
            ),
          ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                formatted,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            onPressed: controller.togglePauseTimeout,
            visualDensity: VisualDensity.compact,
            icon: Icon(
              controller.timeoutPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              color: colors.textPrimary,
            ),
          ),
          TextButton(
            onPressed: controller.dismissTimeout,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: colors.textPrimary,
            ),
            child: Text(
              l10n.tr('timeoutResume'),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBannerStrip extends StatelessWidget {
  const _StatusBannerStrip({
    required this.isDeuce,
    required this.isCourtSwitch,
    required this.bannerText,
    required this.l10n,
    required this.colors,
    required this.compact,
  });

  final bool isDeuce;
  final bool isCourtSwitch;
  final String? bannerText;
  final AppLocalizations l10n;
  final ScoreboardColors colors;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final highlight = isDeuce || isCourtSwitch;
    final bgColor = isCourtSwitch
        ? colors.emerald.withValues(alpha: 0.16)
        : (isDeuce
            ? colors.amber.withValues(alpha: 0.16)
            : Theme.of(context).colorScheme.primary.withValues(alpha: 0.14));
    final borderColor = isCourtSwitch
        ? colors.emerald.withValues(alpha: 0.6)
        : (isDeuce
            ? colors.amber.withValues(alpha: 0.6)
            : Theme.of(context).colorScheme.primary.withValues(alpha: 0.45));
    final textColor = isCourtSwitch
        ? colors.emerald
        : (isDeuce ? colors.amber : colors.textPrimary);

    final text = isCourtSwitch
        ? (bannerText ?? l10n.tr('courtSwitchBanner'))
        : (isDeuce ? l10n.tr('deuceBanner') : (bannerText ?? ''));

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: compact ? 5 : 7),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isCourtSwitch
                ? Icons.swap_horiz_rounded
                : (highlight ? Icons.bolt_rounded : Icons.campaign_rounded),
            size: 17,
            color: textColor,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: compact ? 12 : 13,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PortraitSetsStrip extends StatelessWidget {
  const _PortraitSetsStrip({
    required this.controller,
    required this.l10n,
    required this.colors,
  });

  final MatchController controller;
  final AppLocalizations l10n;
  final ScoreboardColors colors;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final colorA = Color(state.teamA.colorValue);
    final colorB = Color(state.teamB.colorValue);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: colorA, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        state.teamA.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: colors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.border),
                ),
                // Follow parent Row directionality so setsA always stays beside teamA
                // and setsB always stays beside teamB in both RTL (ar) and LTR (en/fr/es).
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${state.setsA}',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                        color: colorA,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      '  -  ',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                        color: colors.textSecondary,
                      ),
                    ),
                    Text(
                      '${state.setsB}',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                        color: colorB,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Text(
                        state.teamB.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: colors.textPrimary),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: colorB, shape: BoxShape.circle),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (state.completedSets.isNotEmpty) ...[
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: state.completedSets.map((setRec) {
                  final winColor = Color(state.teamFor(setRec.winner).colorValue);
                  return Container(
                    margin: const EdgeInsetsDirectional.only(end: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: winColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: winColor.withValues(alpha: 0.45)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${l10n.tr('shortSetTag', {'set': setRec.setNumber})}: ',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: colors.textSecondary,
                          ),
                        ),
                        Text(
                          '${setRec.scoreA}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: colorA,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        Text(
                          '-',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: colors.textSecondary,
                          ),
                        ),
                        Text(
                          '${setRec.scoreB}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: colorB,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CenterSetsColumn extends StatelessWidget {
  const _CenterSetsColumn({
    required this.controller,
    required this.startSide,
    required this.endSide,
    required this.l10n,
    required this.colors,
  });

  final MatchController controller;
  final TeamSide startSide;
  final TeamSide endSide;
  final AppLocalizations l10n;
  final ScoreboardColors colors;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final startSets = state.setsFor(startSide);
    final endSets = state.setsFor(endSide);
    final startColor = Color(state.teamFor(startSide).colorValue);
    final endColor = Color(state.teamFor(endSide).colorValue);

    return Container(
      width: 112,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            l10n.tr('sets'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
            ),
            // Follow parent Row directionality so startSets stays beside startSide card
            // and endSets stays beside endSide card in both RTL and LTR.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$startSets',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: startColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    ' - ',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: colors.textSecondary,
                    ),
                  ),
                  Text(
                    '$endSets',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: endColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (state.completedSets.isNotEmpty) ...[
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                itemCount: state.completedSets.length,
                separatorBuilder: (_, _) => const SizedBox(height: 5),
                itemBuilder: (context, idx) {
                  final rec = state.completedSets[idx];
                  final sStart = startSide == TeamSide.teamA ? rec.scoreA : rec.scoreB;
                  final sEnd = endSide == TeamSide.teamA ? rec.scoreA : rec.scoreB;
                  final winColor = Color(state.teamFor(rec.winner).colorValue);
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    decoration: BoxDecoration(
                      color: winColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${l10n.tr('shortSetTag', {'set': rec.setNumber})}: ',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: colors.textSecondary,
                            ),
                          ),
                          Text(
                            '$sStart',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: startColor,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            '-',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: colors.textSecondary,
                            ),
                          ),
                          Text(
                            '$sEnd',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: endColor,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ] else
            const Spacer(),
          const SizedBox(height: 6),
          IconButton(
            onPressed: controller.toggleSwapSides,
            tooltip: l10n.tr('swapSides'),
            icon: Icon(Icons.swap_horiz_rounded, color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _TeamScoreCard extends StatelessWidget {
  const _TeamScoreCard({
    required this.controller,
    required this.side,
    required this.l10n,
    required this.colors,
    required this.compact,
  });

  final MatchController controller;
  final TeamSide side;
  final AppLocalizations l10n;
  final ScoreboardColors colors;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final team = state.teamFor(side);
    final score = state.scoreFor(side);
    final accent = Color(team.colorValue);
    final isServing = state.servingSide == side && state.setWinner == null;
    final critical = controller.criticalPoint;
    final hasCritical = critical?.team == side;
    final isMatchPoint = hasCritical && (critical?.isMatchPoint ?? false);
    final isLocked = state.setWinner != null || state.matchWinner != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final timeoutsLeft = state.timeoutsRemainingFor(side);
    final buttonHeight = compact ? 44.0 : 50.0;

    final criticalColor = isMatchPoint ? colors.emerald : colors.amber;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isLocked ? null : () => controller.addPoint(side),
        borderRadius: BorderRadius.circular(24),
        splashColor: accent.withValues(alpha: 0.25),
        highlightColor: accent.withValues(alpha: 0.12),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                accent.withValues(alpha: isDark ? 0.25 : 0.14),
                colors.surface,
              ],
            ),
            border: Border.all(
              color: hasCritical
                  ? criticalColor
                  : (isServing ? accent : accent.withValues(alpha: 0.42)),
              width: hasCritical ? 2.6 : (isServing ? 2.2 : 1.3),
            ),
            boxShadow: isServing
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.22),
                      blurRadius: 18,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(23),
            child: Stack(
              children: [
                // Volleyball serving player illustration ONLY inside the serving team's card.
                if (isServing)
                  PositionedDirectional(
                    end: compact ? 8 : 12,
                    top: compact ? 38 : 44,
                    bottom: compact ? 64 : 74,
                    child: Center(
                      child: ServingPlayerIllustration(
                        color: accent,
                        size: compact ? 116 : 136,
                        opacity: isDark ? 0.26 : 0.20,
                        flipHorizontally: l10n.language.isRtl,
                      ),
                    ),
                  ),

                Padding(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 14 : 18,
                    compact ? 10 : 12,
                    compact ? 14 : 18,
                    compact ? 10 : 14,
                  ),
                  child: Column(
                    children: [
                      // Team Header Row: Team Name + Timeout pill + Serve / Critical Point Badge
                      Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: accent,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: accent.withValues(alpha: 0.65),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              team.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: compact ? 17 : 19,
                                fontWeight: FontWeight.w900,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          // Critical Point Badge (Set Point / Match Point)
                          if (hasCritical) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: criticalColor,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                isMatchPoint ? l10n.tr('matchPoint') : l10n.tr('setPoint'),
                                style: const TextStyle(
                                  color: Color(0xFF0B1220),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          // Serve Indicator Badge (tappable to toggle serve manually!)
                          if (isServing)
                            Tooltip(
                              message: l10n.tr('tapToSwitchServe'),
                              child: InkWell(
                                onTap: controller.toggleServe,
                                borderRadius: BorderRadius.circular(99),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: accent,
                                    borderRadius: BorderRadius.circular(99),
                                    boxShadow: [
                                      BoxShadow(
                                        color: accent.withValues(alpha: 0.45),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.sports_volleyball_rounded,
                                        size: 13,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        l10n.tr('serving'),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          else if (!isLocked && state.scoreA == 0 && state.scoreB == 0)
                            // At 0-0 allow direct manual selection of first server
                            InkWell(
                              onTap: () => controller.setServingSide(side),
                              borderRadius: BorderRadius.circular(99),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: colors.surfaceElevated,
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: colors.border),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.sports_volleyball_outlined,
                                      size: 12,
                                      color: colors.textSecondary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      l10n.tr('setServeHint'),
                                      style: TextStyle(
                                        color: colors.textSecondary,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),

                      // Subtle Timeout Counter Bar (max 2 timeouts per team per set)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: InkWell(
                            onTap: isLocked || timeoutsLeft == 0
                                ? null
                                : () => controller.callTimeout(side),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: timeoutsLeft > 0
                                    ? colors.surfaceElevated.withValues(alpha: 0.9)
                                    : colors.surfaceElevated.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: timeoutsLeft > 0
                                      ? accent.withValues(alpha: 0.4)
                                      : colors.border,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.timer_outlined,
                                    size: 13,
                                    color: timeoutsLeft > 0 ? accent : colors.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    l10n.tr('timeout'),
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: timeoutsLeft > 0
                                          ? colors.textPrimary
                                          : colors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  ...List.generate(MatchState.maxTimeoutsPerSet, (index) {
                                    final available = index < timeoutsLeft;
                                    return Container(
                                      width: 7,
                                      height: 7,
                                      margin: const EdgeInsetsDirectional.only(end: 3),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: available ? accent : colors.border,
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Huge Score Display
                      Expanded(
                        child: Center(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            transitionBuilder: (child, animation) => ScaleTransition(
                              scale: Tween<double>(begin: 0.86, end: 1.0).animate(
                                CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
                              ),
                              child: FadeTransition(opacity: animation, child: child),
                            ),
                            child: FittedBox(
                              key: ValueKey('${side.name}_$score'),
                              fit: BoxFit.contain,
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  '$score',
                                  style: TextStyle(
                                    fontSize: compact ? 138 : 122,
                                    height: 1.0,
                                    fontWeight: FontWeight.w900,
                                    color: colors.textPrimary,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Equal 50% / 50% width & height (+1 Point) and (-1 Point) buttons
                      // with strict LTR sign formatting so "-1" never flips to "1-" in RTL.
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: buttonHeight,
                              child: FilledButton(
                                onPressed: isLocked ? null : () => controller.addPoint(side),
                                style: FilledButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  elevation: 0,
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.add_circle_outline_rounded, size: 19),
                                      const SizedBox(width: 6),
                                      _SignedPointLabel(
                                        rawLabel: l10n.tr('pointPlus'),
                                        signToken: '+1',
                                        style: TextStyle(
                                          fontSize: compact ? 14 : 15.5,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SizedBox(
                              height: buttonHeight,
                              child: OutlinedButton(
                                onPressed: score > 0
                                    ? () => controller.decrementPoint(side)
                                    : null,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: colors.rose,
                                  disabledForegroundColor: colors.textSecondary.withValues(alpha: 0.45),
                                  side: BorderSide(
                                    color: score > 0
                                        ? colors.rose.withValues(alpha: 0.72)
                                        : colors.border,
                                    width: 1.5,
                                  ),
                                  backgroundColor: score > 0
                                      ? colors.rose.withValues(alpha: 0.12)
                                      : colors.surfaceElevated.withValues(alpha: 0.35),
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.remove_circle_outline_rounded, size: 19),
                                      const SizedBox(width: 6),
                                      _SignedPointLabel(
                                        rawLabel: l10n.tr('pointMinus'),
                                        signToken: '-1',
                                        style: TextStyle(
                                          fontSize: compact ? 14 : 15.5,
                                          fontWeight: FontWeight.w900,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ensures numeric tokens like `-1` and `+1` ALWAYS render LTR (`-1`, `+1`)
/// even inside Arabic RTL layouts, while keeping the localized word properly ordered.
class _SignedPointLabel extends StatelessWidget {
  const _SignedPointLabel({
    required this.rawLabel,
    required this.signToken,
    required this.style,
  });

  final String rawLabel;
  final String signToken;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final unitWord = rawLabel.replaceFirst(signToken, '').trim();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(signToken, style: style),
        ),
        if (unitWord.isNotEmpty) ...[
          const SizedBox(width: 5),
          Text(unitWord, style: style),
        ],
      ],
    );
  }
}

class _BottomActionAndLogBar extends StatelessWidget {
  const _BottomActionAndLogBar({
    required this.controller,
    required this.l10n,
    required this.colors,
    required this.compact,
    required this.onResetSet,
    required this.onResetMatch,
  });

  final MatchController controller;
  final AppLocalizations l10n;
  final ScoreboardColors colors;
  final bool compact;
  final VoidCallback onResetSet;
  final VoidCallback onResetMatch;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final latestEvent = state.events.isNotEmpty ? state.events.first : null;

    return Container(
      padding: EdgeInsets.fromLTRB(12, compact ? 6 : 8, 12, compact ? 6 : 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: FilledButton.tonalIcon(
              onPressed: state.canUndo ? controller.undoLastPoint : null,
              icon: const Icon(Icons.undo_rounded, size: 19),
              label: Text(
                state.canUndo
                    ? l10n.tr('undoCount', {'count': state.undoStack.length})
                    : l10n.tr('undo'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              style: FilledButton.styleFrom(
                padding: EdgeInsets.symmetric(vertical: compact ? 8 : 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: InkWell(
              onTap: () => MatchLogSheet.show(context, controller),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: compact ? 7 : 10),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.history_rounded,
                      size: 16,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        latestEvent != null
                            ? '${latestEvent.title} (${latestEvent.formattedScore})'
                            : l10n.tr('quickLogPlaceholder'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: latestEvent != null
                              ? colors.textPrimary
                              : colors.textSecondary,
                        ),
                      ),
                    ),
                    Icon(
                      controller.language.isRtl
                          ? Icons.chevron_left_rounded
                          : Icons.chevron_right_rounded,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            tooltip: l10n.tr('resetOptions'),
            onSelected: (value) {
              if (value == 'set') onResetSet();
              if (value == 'match') onResetMatch();
              if (value == 'swap') controller.toggleSwapSides();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'swap',
                child: Row(
                  children: [
                    const Icon(Icons.swap_horiz_rounded, size: 18),
                    const SizedBox(width: 8),
                    Text(l10n.tr('swapSides')),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'set',
                child: Row(
                  children: [
                    const Icon(Icons.refresh_rounded, size: 18),
                    const SizedBox(width: 8),
                    Text(l10n.tr('resetCurrentSet')),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'match',
                child: Row(
                  children: [
                    const Icon(Icons.restart_alt_rounded, size: 18, color: Colors.redAccent),
                    const SizedBox(width: 8),
                    Text(l10n.tr('resetMatch')),
                  ],
                ),
              ),
            ],
            child: Container(
              padding: EdgeInsets.all(compact ? 8 : 10),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.border),
              ),
              child: Icon(Icons.more_horiz_rounded, color: colors.textPrimary, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}

class _WinnerOverlay extends StatefulWidget {
  const _WinnerOverlay({
    required this.controller,
    required this.l10n,
    required this.colors,
    required this.onResetMatch,
  });

  final MatchController controller;
  final AppLocalizations l10n;
  final ScoreboardColors colors;
  final VoidCallback onResetMatch;

  @override
  State<_WinnerOverlay> createState() => _WinnerOverlayState();
}

class _WinnerOverlayState extends State<_WinnerOverlay> {
  TeamSide? _selectedTieBreakServer;

  @override
  Widget build(BuildContext context) {
    final state = widget.controller.state;
    final l10n = widget.l10n;
    final colors = widget.colors;
    final isMatchWon = state.matchWinner != null;
    final winnerSide = state.matchWinner ?? state.setWinner!;
    final winnerTeam = state.teamFor(winnerSide);
    final winnerColor = Color(winnerTeam.colorValue);

    final nextSetNumber = state.currentSetNumber + 1;
    final nextIsTieBreak = !isMatchWon &&
        VolleyballRules.isTieBreakSet(
          currentSetNumber: nextSetNumber,
          settings: state.settings,
        );
    final defaultFirstServer = state.setFirstServer.opposite;
    final chosenServer = _selectedTieBreakServer ?? defaultFirstServer;

    return Container(
      color: Colors.black.withValues(alpha: 0.66),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: winnerColor, width: 2),
            boxShadow: [
              BoxShadow(
                color: winnerColor.withValues(alpha: 0.35),
                blurRadius: 28,
                spreadRadius: 2,
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: winnerColor.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isMatchWon ? Icons.emoji_events_rounded : Icons.flag_rounded,
                    color: winnerColor,
                    size: 38,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  isMatchWon
                      ? l10n.tr('matchEndedTitle')
                      : l10n.tr('setEndedTitle', {'set': state.currentSetNumber}),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isMatchWon
                      ? l10n.tr('wonMatchSubtitle', {'team': winnerTeam.name})
                      : l10n.tr('wonSetSubtitle', {'team': winnerTeam.name}),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    color: winnerColor,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${state.scoreA}',
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              color: Color(state.teamA.colorValue),
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            '  -  ',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: colors.textSecondary,
                            ),
                          ),
                          Text(
                            '${state.scoreB}',
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              color: Color(state.teamB.colorValue),
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              state.teamA.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(state.teamA.colorValue),
                              ),
                            ),
                          ),
                          Text(
                            '  •  ',
                            style: TextStyle(fontSize: 12, color: colors.textSecondary),
                          ),
                          Flexible(
                            child: Text(
                              state.teamB.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(state.teamB.colorValue),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${l10n.tr('sets')}: ',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colors.textSecondary,
                      ),
                    ),
                    Text(
                      '${state.setsA}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Color(state.teamA.colorValue),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      ' - ',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colors.textSecondary,
                      ),
                    ),
                    Text(
                      '${state.setsB}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Color(state.teamB.colorValue),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                if (nextIsTieBreak) ...[
                  const SizedBox(height: 14),
                  Text(
                    l10n.tr('chooseFirstServer'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: colors.amber,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [TeamSide.teamA, TeamSide.teamB].map((side) {
                      final t = state.teamFor(side);
                      return ChoiceChip(
                        label: Text(t.name),
                        selected: chosenServer == side,
                        onSelected: (_) => setState(() => _selectedTieBreakServer = side),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: isMatchWon
                        ? widget.onResetMatch
                        : () => widget.controller.startNextSet(
                              firstServer: nextIsTieBreak ? chosenServer : null,
                            ),
                    style: FilledButton.styleFrom(
                      backgroundColor: winnerColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: Icon(
                      isMatchWon ? Icons.restart_alt_rounded : Icons.play_arrow_rounded,
                    ),
                    label: Text(
                      isMatchWon
                          ? l10n.tr('startNewMatch')
                          : l10n.tr('startNextSet', {'set': nextSetNumber}),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: widget.controller.undoLastPoint,
                      icon: const Icon(Icons.undo_rounded, size: 18),
                      label: Text(l10n.tr('undoLastPoint')),
                    ),
                    TextButton.icon(
                      onPressed: () => EditScoreDialog.show(context, widget.controller),
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: Text(l10n.tr('editScore')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
