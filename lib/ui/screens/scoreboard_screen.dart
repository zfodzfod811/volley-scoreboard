import 'package:material_ui/material_ui.dart';

import '../../logic/match_controller.dart';
import '../../models/match_models.dart';
import '../theme/app_theme.dart';
import '../widgets/edit_score_dialog.dart';
import '../widgets/match_log_sheet.dart';
import '../widgets/settings_sheet.dart';

class ScoreboardScreen extends StatelessWidget {
  const ScoreboardScreen({super.key, required this.controller});

  final MatchController controller;

  Future<void> _confirmReset(BuildContext context, {required bool fullMatch}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(fullMatch ? 'إعادة ضبط المباراة؟' : 'إعادة ضبط الشوط الحالي؟'),
          content: Text(
            fullMatch
                ? 'سيتم تصفير جميع الأشواط والنقاط الحالية وسجل المباراة، مع الاحتفاظ بأسماء وألوان الفرق وإعدادات الصوت.'
                : 'سيتم تصفير نقاط الشوط رقم ${controller.state.currentSetNumber} فقط.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: ScoreboardColors.of(ctx).rose,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(fullMatch ? 'إعادة ضبط الكل' : 'تصفير الشوط'),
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
        final c = ScoreboardColors.of(context);
        final isLandscape = MediaQuery.sizeOf(context).width >
            MediaQuery.sizeOf(context).height;
        final leftSide = state.settings.sidesSwapped ? TeamSide.teamB : TeamSide.teamA;
        final rightSide = leftSide.opposite;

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
                      colors: c,
                      compact: isLandscape,
                      onResetSet: () => _confirmReset(context, fullMatch: false),
                      onResetMatch: () => _confirmReset(context, fullMatch: true),
                    ),
                    if (state.isDeuce || controller.activeBannerText != null)
                      _StatusBannerStrip(
                        isDeuce: state.isDeuce,
                        bannerText: controller.activeBannerText,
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
                                      side: leftSide,
                                      colors: c,
                                      compact: true,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  _CenterSetsColumn(
                                    controller: controller,
                                    leftSide: leftSide,
                                    rightSide: rightSide,
                                    colors: c,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _TeamScoreCard(
                                      controller: controller,
                                      side: rightSide,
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
                                    colors: c,
                                  ),
                                  const SizedBox(height: 10),
                                  Expanded(
                                    child: _TeamScoreCard(
                                      controller: controller,
                                      side: leftSide,
                                      colors: c,
                                      compact: false,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Expanded(
                                    child: _TeamScoreCard(
                                      controller: controller,
                                      side: rightSide,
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
                    colors: c,
                    onResetMatch: controller.resetMatch,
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
    required this.colors,
    required this.compact,
    required this.onResetSet,
    required this.onResetMatch,
  });

  final MatchController controller;
  final ScoreboardColors colors;
  final bool compact;
  final VoidCallback onResetSet;
  final VoidCallback onResetMatch;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final ttsEnabled = controller.ttsSettings.enabled;
    final target = controller.currentTargetPoints;
    final isTieBreak = controller.isCurrentSetTieBreak;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12, vertical: compact ? 6 : 8),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          Container(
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
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isTieBreak ? Icons.local_fire_department_rounded : Icons.sports_volleyball_rounded,
                  size: 16,
                  color: isTieBreak ? colors.amber : Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  isTieBreak
                      ? 'الشوط ${state.currentSetNumber} حاسم • $target'
                      : 'الشوط ${state.currentSetNumber} • $target',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: compact ? 12 : 13,
                    color: isTieBreak ? colors.amber : colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          _HeaderIconButton(
            icon: Icons.edit_rounded,
            color: colors.textPrimary,
            tooltip: 'تعديل النتيجة يدوياً',
            onPressed: () => EditScoreDialog.show(context, controller),
          ),
          _HeaderIconButton(
            icon: ttsEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
            color: ttsEnabled ? colors.emerald : colors.rose,
            tooltip: ttsEnabled ? 'كتم الصوت' : 'تشغيل الصوت',
            onPressed: controller.toggleMute,
          ),
          _HeaderIconButton(
            icon: Icons.record_voice_over_rounded,
            color: colors.textPrimary,
            tooltip: 'إعادة نطق آخر نتيجة',
            onPressed: controller.replayLastAnnouncement,
          ),
          _HeaderIconButton(
            icon: Icons.screen_rotation_rounded,
            color: colors.textPrimary,
            tooltip: 'تغيير اتجاه الشاشة (${state.settings.orientation.label})',
            onPressed: controller.cycleOrientation,
          ),
          _HeaderIconButton(
            icon: controller.isFullscreen
                ? Icons.fullscreen_exit_rounded
                : Icons.fullscreen_rounded,
            color: controller.isFullscreen
                ? Theme.of(context).colorScheme.primary
                : colors.textPrimary,
            tooltip: controller.isFullscreen ? 'إنهاء ملء الشاشة' : 'ملء الشاشة',
            onPressed: controller.toggleFullscreen,
          ),
          _HeaderIconButton(
            icon: Icons.settings_rounded,
            color: colors.textPrimary,
            tooltip: 'الإعدادات',
            onPressed: () => SettingsSheet.show(context, controller),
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
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, color: color, size: 22),
    );
  }
}

class _StatusBannerStrip extends StatelessWidget {
  const _StatusBannerStrip({
    required this.isDeuce,
    required this.bannerText,
    required this.colors,
    required this.compact,
  });

  final bool isDeuce;
  final String? bannerText;
  final ScoreboardColors colors;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final bgColor = isDeuce
        ? colors.amber.withValues(alpha: 0.16)
        : Theme.of(context).colorScheme.primary.withValues(alpha: 0.14);
    final borderColor = isDeuce
        ? colors.amber.withValues(alpha: 0.6)
        : Theme.of(context).colorScheme.primary.withValues(alpha: 0.45);
    final textColor = isDeuce ? colors.amber : colors.textPrimary;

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
            isDeuce ? Icons.bolt_rounded : Icons.campaign_rounded,
            size: 17,
            color: textColor,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              isDeuce
                  ? (bannerText != null && bannerText!.contains('تعادل حاسم')
                      ? bannerText!
                      : 'تعادل حاسم • يلزم فارق نقطتين لحسم الشوط')
                  : (bannerText ?? ''),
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
    required this.colors,
  });

  final MatchController controller;
  final ScoreboardColors colors;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final colorA = Color(state.teamA.colorValue);
    final colorB = Color(state.teamB.colorValue);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                child: Text(
                  '${state.setsA}  -  ${state.setsB}',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    color: colors.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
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
                    margin: const EdgeInsets.only(left: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: winColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: winColor.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      'ش${setRec.setNumber}: ${setRec.scoreA}-${setRec.scoreB}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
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
    required this.leftSide,
    required this.rightSide,
    required this.colors,
  });

  final MatchController controller;
  final TeamSide leftSide;
  final TeamSide rightSide;
  final ScoreboardColors colors;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final leftSets = state.setsFor(leftSide);
    final rightSets = state.setsFor(rightSide);

    return Container(
      width: 108,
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
            'الأشواط',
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
            child: Text(
              '$leftSets - $rightSets',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: colors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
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
                  final sL = leftSide == TeamSide.teamA ? rec.scoreA : rec.scoreB;
                  final sR = rightSide == TeamSide.teamA ? rec.scoreA : rec.scoreB;
                  final winColor = Color(state.teamFor(rec.winner).colorValue);
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    decoration: BoxDecoration(
                      color: winColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'ش${rec.setNumber}: $sL-$sR',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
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
            tooltip: 'تبديل الجهتين',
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
    required this.colors,
    required this.compact,
  });

  final MatchController controller;
  final TeamSide side;
  final ScoreboardColors colors;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final team = state.teamFor(side);
    final score = state.scoreFor(side);
    final accent = Color(team.colorValue);
    final isServing = state.servingSide == side && state.setWinner == null;
    final isSetPoint = controller.setPointTeam == side;
    final isLocked = state.setWinner != null || state.matchWinner != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
                accent.withValues(alpha: isDark ? 0.24 : 0.14),
                colors.surface,
              ],
            ),
            border: Border.all(
              color: isSetPoint
                  ? colors.amber
                  : (isServing ? accent : accent.withValues(alpha: 0.45)),
              width: isSetPoint ? 2.5 : (isServing ? 2.0 : 1.4),
            ),
            boxShadow: isServing
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.18),
                      blurRadius: 16,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 14 : 18,
              compact ? 10 : 14,
              compact ? 14 : 18,
              compact ? 10 : 14,
            ),
            child: Column(
              children: [
                // Team Header Row
                Row(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.6),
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
                          fontSize: compact ? 18 : 20,
                          fontWeight: FontWeight.w900,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    if (isSetPoint)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: colors.amber,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: const Text(
                          'نقطة شوط',
                          style: TextStyle(
                            color: Color(0xFF0B1220),
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      )
                    else if (isServing)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: accent.withValues(alpha: 0.7)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.sports_volleyball_rounded, size: 12, color: accent),
                            const SizedBox(width: 4),
                            Text(
                              'إرسال',
                              style: TextStyle(
                                color: accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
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
                        child: Text(
                          '$score',
                          style: TextStyle(
                            fontSize: compact ? 150 : 132,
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
                // Dedicated Tactile +1 and -1 Score Controls
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: isLocked ? null : () => controller.addPoint(side),
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(vertical: compact ? 10 : 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
                        label: Text(
                          '+1 نقطة لـ ${team.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: compact ? 14 : 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'إنقاص نقطة (-1) لـ ${team.name}',
                      child: OutlinedButton(
                        onPressed: score > 0
                            ? () => controller.decrementPoint(side)
                            : null,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colors.rose,
                          side: BorderSide(
                            color: score > 0
                                ? colors.rose.withValues(alpha: 0.65)
                                : colors.border,
                            width: 1.4,
                          ),
                          backgroundColor: score > 0
                              ? colors.rose.withValues(alpha: 0.1)
                              : colors.surfaceElevated.withValues(alpha: 0.4),
                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 12 : 16,
                            vertical: compact ? 10 : 13,
                          ),
                          minimumSize: Size(compact ? 54 : 62, 0),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          '-1',
                          style: TextStyle(
                            fontSize: compact ? 14 : 16,
                            fontWeight: FontWeight.w900,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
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

class _BottomActionAndLogBar extends StatelessWidget {
  const _BottomActionAndLogBar({
    required this.controller,
    required this.colors,
    required this.compact,
    required this.onResetSet,
    required this.onResetMatch,
  });

  final MatchController controller;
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              // Undo Button
              Expanded(
                flex: 2,
                child: FilledButton.tonalIcon(
                  onPressed: state.canUndo ? controller.undoLastPoint : null,
                  icon: const Icon(Icons.undo_rounded, size: 19),
                  label: Text(
                    state.canUndo ? 'تراجع (${state.undoStack.length})' : 'تراجع',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  style: FilledButton.styleFrom(
                    padding: EdgeInsets.symmetric(vertical: compact ? 8 : 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Event Log Quick Strip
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
                                : 'السجل السريع للأحداث • اضغط لعرض الكل',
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
                        Icon(Icons.chevron_left_rounded, size: 18, color: colors.textSecondary),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Reset Menu
              PopupMenuButton<String>(
                tooltip: 'خيارات إعادة الضبط',
                onSelected: (value) {
                  if (value == 'set') onResetSet();
                  if (value == 'match') onResetMatch();
                  if (value == 'swap') controller.toggleSwapSides();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'swap',
                    child: Row(
                      children: [
                        Icon(Icons.swap_horiz_rounded, size: 18),
                        SizedBox(width: 8),
                        Text('تبديل جهتي الفريقين'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'set',
                    child: Row(
                      children: [
                        Icon(Icons.refresh_rounded, size: 18),
                        SizedBox(width: 8),
                        Text('إعادة ضبط الشوط الحالي'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'match',
                    child: Row(
                      children: [
                        Icon(Icons.restart_alt_rounded, size: 18, color: Colors.redAccent),
                        SizedBox(width: 8),
                        Text('إعادة ضبط المباراة كاملة'),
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
        ],
      ),
    );
  }
}

class _WinnerOverlay extends StatelessWidget {
  const _WinnerOverlay({
    required this.controller,
    required this.colors,
    required this.onResetMatch,
  });

  final MatchController controller;
  final ScoreboardColors colors;
  final VoidCallback onResetMatch;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final isMatchWon = state.matchWinner != null;
    final winnerSide = state.matchWinner ?? state.setWinner!;
    final winnerTeam = state.teamFor(winnerSide);
    final winnerColor = Color(winnerTeam.colorValue);

    return Container(
      color: Colors.black.withValues(alpha: 0.62),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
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
                    ? 'انتهت المباراة!'
                    : 'انتهى الشوط رقم ${state.currentSetNumber}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isMatchWon
                    ? 'فوز ${winnerTeam.name} بالمباراة'
                    : 'لصالح ${winnerTeam.name}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: winnerColor,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '${state.scoreA}  -  ${state.scoreB}',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    color: colors.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'نتيجة الأشواط: ${state.setsA} - ${state.setsB}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: isMatchWon ? onResetMatch : controller.startNextSet,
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
                        ? 'بدء مباراة جديدة'
                        : 'بدء الشوط ${state.currentSetNumber + 1}',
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
                    onPressed: controller.undoLastPoint,
                    icon: const Icon(Icons.undo_rounded, size: 18),
                    label: const Text('تراجع عن آخر نقطة'),
                  ),
                  TextButton.icon(
                    onPressed: () => EditScoreDialog.show(context, controller),
                    icon: const Icon(Icons.edit_rounded, size: 18),
                    label: const Text('تعديل النتيجة يدوياً'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
