import 'package:material_ui/material_ui.dart';

import '../../logic/match_controller.dart';
import '../../models/match_models.dart';
import '../theme/app_theme.dart';

class MatchLogSheet extends StatefulWidget {
  const MatchLogSheet({super.key, required this.controller});

  final MatchController controller;

  static Future<void> show(BuildContext context, MatchController controller) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => Directionality(
        textDirection: controller.language.textDirection,
        child: FractionallySizedBox(
          heightFactor: 0.84,
          child: MatchLogSheet(controller: controller),
        ),
      ),
    );
  }

  @override
  State<MatchLogSheet> createState() => _MatchLogSheetState();
}

enum _LogFilter { all, milestones, ties, sets }

class _MatchLogSheetState extends State<MatchLogSheet> {
  _LogFilter _filter = _LogFilter.all;

  @override
  Widget build(BuildContext context) {
    final c = ScoreboardColors.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        final l10n = widget.controller.l10n;
        final filtered = state.events.where((e) {
          return switch (_filter) {
            _LogFilter.all => true,
            _LogFilter.milestones =>
              e.type == MatchEventType.milestone5 || e.type == MatchEventType.tie5,
            _LogFilter.ties =>
              e.type == MatchEventType.tie5 || e.type == MatchEventType.deuce,
            _LogFilter.sets =>
              e.type == MatchEventType.setWon ||
                  e.type == MatchEventType.matchWon ||
                  e.type == MatchEventType.courtSwitch,
          };
        }).toList();

        return SafeArea(
          top: false,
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
                    Icon(Icons.history_rounded, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.tr('logTitle'),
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
              if (state.completedSets.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.tr('completedSetsTitle', {
                            'setsA': state.setsA,
                            'setsB': state.setsB,
                          }),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: state.completedSets.map((setRec) {
                            final winnerColor = Color(state.teamFor(setRec.winner).colorValue);
                            final colorA = Color(state.teamA.colorValue);
                            final colorB = Color(state.teamB.colorValue);
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: winnerColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: winnerColor.withValues(alpha: 0.45)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${l10n.tr('shortSetTag', {'set': setRec.setNumber})}${setRec.isTieBreak ? l10n.tr('shortTieBreakTag') : ''}: ',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    '${setRec.scoreA}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: colorA,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                  Text(
                                    ' - ',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    '${setRec.scoreB}',
                                    style: TextStyle(
                                      fontSize: 12,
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
                      ],
                    ),
                  ),
                ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _chip(l10n.tr('filterAll'), _LogFilter.all),
                    const SizedBox(width: 8),
                    _chip(l10n.tr('filterMilestones'), _LogFilter.milestones),
                    const SizedBox(width: 8),
                    _chip(l10n.tr('filterTies'), _LogFilter.ties),
                    const SizedBox(width: 8),
                    _chip(l10n.tr('filterSets'), _LogFilter.sets),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          l10n.tr('noEvents'),
                          style: TextStyle(color: c.textSecondary, fontSize: 14),
                        ),
                      )
                    : ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          4,
                          16,
                          24 + MediaQuery.paddingOf(context).bottom,
                        ),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final event = filtered[index];
                          final accent = _eventColor(event, state, c);
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: accent.withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.16),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(_eventIcon(event.type), color: accent, size: 18),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        event.title,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                      if (event.subtitle != null) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          event.subtitle!,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: c.textSecondary,
                                          ),
                                        ),
                                      ],
                                      if (event.announcementText != null) ...[
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Icon(Icons.volume_up_rounded, size: 13, color: accent),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                event.announcementText!,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: accent,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: c.surfaceElevated,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Directionality(
                                        textDirection: TextDirection.ltr,
                                        child: Text(
                                          event.formattedScore,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12,
                                            color: c.textPrimary,
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${l10n.tr('shortSetTag', {'set': event.setNumber})} • ${event.formattedTime}',
                                      style: TextStyle(fontSize: 10.5, color: c.textSecondary),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _chip(String label, _LogFilter value) {
    return ChoiceChip(
      label: Text(label),
      selected: _filter == value,
      onSelected: (_) => setState(() => _filter = value),
    );
  }

  Color _eventColor(MatchEvent e, MatchState state, ScoreboardColors c) {
    return switch (e.type) {
      MatchEventType.deuce => c.amber,
      MatchEventType.setWon || MatchEventType.matchWon => c.emerald,
      MatchEventType.tie5 => c.amber,
      MatchEventType.courtSwitch => c.amber,
      MatchEventType.timeout => const Color(0xFF38BDF8),
      MatchEventType.manualEdit => e.teamSide != null
          ? Color(state.teamFor(e.teamSide!).colorValue)
          : c.amber,
      MatchEventType.undo => c.rose,
      MatchEventType.resetSet || MatchEventType.resetMatch => c.rose,
      MatchEventType.milestone5 => e.teamSide != null
          ? Color(state.teamFor(e.teamSide!).colorValue)
          : c.amber,
      MatchEventType.point => e.teamSide != null
          ? Color(state.teamFor(e.teamSide!).colorValue)
          : c.textSecondary,
      MatchEventType.info => c.textSecondary,
    };
  }

  IconData _eventIcon(MatchEventType type) {
    return switch (type) {
      MatchEventType.point => Icons.sports_volleyball_rounded,
      MatchEventType.milestone5 => Icons.looks_5_rounded,
      MatchEventType.tie5 => Icons.compare_arrows_rounded,
      MatchEventType.deuce => Icons.bolt_rounded,
      MatchEventType.setWon => Icons.flag_rounded,
      MatchEventType.matchWon => Icons.emoji_events_rounded,
      MatchEventType.timeout => Icons.timer_rounded,
      MatchEventType.courtSwitch => Icons.swap_horiz_rounded,
      MatchEventType.manualEdit => Icons.edit_rounded,
      MatchEventType.undo => Icons.undo_rounded,
      MatchEventType.resetSet || MatchEventType.resetMatch => Icons.restart_alt_rounded,
      MatchEventType.info => Icons.info_outline_rounded,
    };
  }
}
