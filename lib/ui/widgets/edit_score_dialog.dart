import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/match_controller.dart';
import '../../logic/volleyball_rules.dart';
import '../../models/match_models.dart';
import '../theme/app_theme.dart';

/// Localized dialog allowing the referee to increase, decrease, or type exact
/// current-set scores and completed-sets balance.
class EditScoreDialog extends StatefulWidget {
  const EditScoreDialog({super.key, required this.controller});

  final MatchController controller;

  static Future<void> show(BuildContext context, MatchController controller) {
    return showDialog<void>(
      context: context,
      builder: (_) => Directionality(
        textDirection: controller.language.textDirection,
        child: EditScoreDialog(controller: controller),
      ),
    );
  }

  @override
  State<EditScoreDialog> createState() => _EditScoreDialogState();
}

class _EditScoreDialogState extends State<EditScoreDialog> {
  late int _scoreA;
  late int _scoreB;
  late int _setsA;
  late int _setsB;
  late final TextEditingController _scoreACtrl;
  late final TextEditingController _scoreBCtrl;

  @override
  void initState() {
    super.initState();
    final state = widget.controller.state;
    _scoreA = state.scoreA;
    _scoreB = state.scoreB;
    _setsA = state.setsA;
    _setsB = state.setsB;
    _scoreACtrl = TextEditingController(text: '$_scoreA');
    _scoreBCtrl = TextEditingController(text: '$_scoreB');
  }

  @override
  void dispose() {
    _scoreACtrl.dispose();
    _scoreBCtrl.dispose();
    super.dispose();
  }

  void _setScore(TeamSide side, int value) {
    final clamped = value.clamp(0, 999);
    setState(() {
      if (side == TeamSide.teamA) {
        _scoreA = clamped;
        _scoreACtrl.text = '$clamped';
        _scoreACtrl.selection = TextSelection.collapsed(offset: _scoreACtrl.text.length);
      } else {
        _scoreB = clamped;
        _scoreBCtrl.text = '$clamped';
        _scoreBCtrl.selection = TextSelection.collapsed(offset: _scoreBCtrl.text.length);
      }
    });
  }

  void _setSets(TeamSide side, int value) {
    final clamped = value.clamp(0, 99);
    setState(() {
      if (side == TeamSide.teamA) {
        _setsA = clamped;
      } else {
        _setsB = clamped;
      }
    });
  }

  void _apply() {
    final parsedA = int.tryParse(_scoreACtrl.text.trim()) ?? _scoreA;
    final parsedB = int.tryParse(_scoreBCtrl.text.trim()) ?? _scoreB;
    widget.controller.setManualScore(
      scoreA: parsedA,
      scoreB: parsedB,
      setsA: _setsA,
      setsB: _setsB,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.controller.state;
    final l10n = widget.controller.l10n;
    final c = ScoreboardColors.of(context);
    final target = widget.controller.currentTargetPoints;
    final previewWinner = VolleyballRules.checkSetWinner(
      scoreA: _scoreA,
      scoreB: _scoreB,
      targetPoints: target,
    );
    final previewIsMatchWin = previewWinner != null &&
        state.settings.format.setsToWin > 0 &&
        ((previewWinner == TeamSide.teamA ? _setsA : _setsB) +
                (state.setWinner == previewWinner ? 0 : 1)) >=
            state.settings.format.setsToWin;
    final previewDeuce = previewWinner == null &&
        VolleyballRules.isInDeuceMode(
          scoreA: _scoreA,
          scoreB: _scoreB,
          targetPoints: target,
        );

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      title: Row(
        children: [
          Icon(Icons.edit_rounded, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.tr('editScore'),
              style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.tr('currentSetScores', {
                  'set': state.currentSetNumber,
                  'target': target,
                }),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: c.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              _ScoreAdjustRow(
                teamName: state.teamA.name,
                teamColor: Color(state.teamA.colorValue),
                controller: _scoreACtrl,
                colors: c,
                decrementTooltip: l10n.tr('decrementPoint'),
                incrementTooltip: l10n.tr('incrementPoint'),
                onDecrement: () => _setScore(TeamSide.teamA, _scoreA - 1),
                onIncrement: () => _setScore(TeamSide.teamA, _scoreA + 1),
                onChanged: (txt) {
                  final parsed = int.tryParse(txt);
                  if (parsed != null) {
                    setState(() => _scoreA = parsed.clamp(0, 999));
                  }
                },
              ),
              const SizedBox(height: 10),
              _ScoreAdjustRow(
                teamName: state.teamB.name,
                teamColor: Color(state.teamB.colorValue),
                controller: _scoreBCtrl,
                colors: c,
                decrementTooltip: l10n.tr('decrementPoint'),
                incrementTooltip: l10n.tr('incrementPoint'),
                onDecrement: () => _setScore(TeamSide.teamB, _scoreB - 1),
                onIncrement: () => _setScore(TeamSide.teamB, _scoreB + 1),
                onChanged: (txt) {
                  final parsed = int.tryParse(txt);
                  if (parsed != null) {
                    setState(() => _scoreB = parsed.clamp(0, 999));
                  }
                },
              ),
              const SizedBox(height: 16),
              Text(
                l10n.tr('previousSetsBalance'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: c.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _SetsStepperTile(
                      teamName: state.teamA.name,
                      teamColor: Color(state.teamA.colorValue),
                      value: _setsA,
                      colors: c,
                      onDecrement: () => _setSets(TeamSide.teamA, _setsA - 1),
                      onIncrement: () => _setSets(TeamSide.teamA, _setsA + 1),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SetsStepperTile(
                      teamName: state.teamB.name,
                      teamColor: Color(state.teamB.colorValue),
                      value: _setsB,
                      colors: c,
                      onDecrement: () => _setSets(TeamSide.teamB, _setsB - 1),
                      onIncrement: () => _setSets(TeamSide.teamB, _setsB + 1),
                    ),
                  ),
                ],
              ),
              if (previewWinner != null || previewDeuce) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: (previewWinner != null ? c.emerald : c.amber)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: (previewWinner != null ? c.emerald : c.amber)
                          .withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        previewWinner != null
                            ? (previewIsMatchWin ? Icons.emoji_events_rounded : Icons.flag_rounded)
                            : Icons.bolt_rounded,
                        size: 18,
                        color: previewWinner != null ? c.emerald : c.amber,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          previewWinner != null
                              ? l10n.tr(
                                  previewIsMatchWin ? 'editWillWinMatch' : 'editWillWinSet',
                                  {'team': state.teamFor(previewWinner).name},
                                )
                              : l10n.tr('deuceBanner'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: previewWinner != null ? c.emerald : c.amber,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.tr('cancel')),
        ),
        FilledButton.icon(
          onPressed: _apply,
          icon: const Icon(Icons.check_rounded, size: 18),
          label: Text(
            l10n.tr('saveScore'),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

class _ScoreAdjustRow extends StatelessWidget {
  const _ScoreAdjustRow({
    required this.teamName,
    required this.teamColor,
    required this.controller,
    required this.colors,
    required this.decrementTooltip,
    required this.incrementTooltip,
    required this.onDecrement,
    required this.onIncrement,
    required this.onChanged,
  });

  final String teamName;
  final Color teamColor;
  final TextEditingController controller;
  final ScoreboardColors colors;
  final String decrementTooltip;
  final String incrementTooltip;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: teamColor.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: teamColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              teamName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                color: colors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filledTonal(
            onPressed: onDecrement,
            tooltip: decrementTooltip,
            icon: const Icon(Icons.remove_rounded),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 58,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: controller,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(3),
                ],
                onChanged: onChanged,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  color: colors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filled(
            onPressed: onIncrement,
            style: IconButton.styleFrom(backgroundColor: teamColor, foregroundColor: Colors.white),
            tooltip: incrementTooltip,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
    );
  }
}

class _SetsStepperTile extends StatelessWidget {
  const _SetsStepperTile({
    required this.teamName,
    required this.teamColor,
    required this.value,
    required this.colors,
    required this.onDecrement,
    required this.onIncrement,
  });

  final String teamName;
  final Color teamColor;
  final int value;
  final ScoreboardColors colors;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Text(
            teamName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: teamColor),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              InkWell(
                onTap: onDecrement,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(Icons.remove_circle_outline_rounded, size: 22, color: colors.textSecondary),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '$value',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                      color: colors.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              InkWell(
                onTap: onIncrement,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(Icons.add_circle_outline_rounded, size: 22, color: teamColor),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
