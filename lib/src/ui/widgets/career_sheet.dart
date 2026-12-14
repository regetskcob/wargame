import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:horizont/horizont.dart';

import '../../game/components/tank_painter.dart';
import '../../game/game_config.dart';
import '../../game/pilot_progress.dart';
import '../../game/progress.dart';
import '../../l10n/l10n.dart';
import '../../store/product.dart';
import '../theme.dart';
import 'panel.dart';
import 'pilot_card.dart';

/// Opens the career as a sheet from the start page: the pilot's card first,
/// and pulled higher the ladder of all ranks with what each one opens.
/// Testers asked to pull the small sheet up for the details of the ladder.
Future<void> showCareerSheet(
  BuildContext context, {
  required PilotProgress progress,
  ValueListenable<Set<Product>>? owned,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (sheet) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.42,
    minChildSize: 0.3,
    maxChildSize: 0.92,
    snap: true,
    builder: (context, controller) =>
        CareerSheet(progress: progress, owned: owned, controller: controller),
  ),
);

/// What the career sheet holds; [controller] lets the list pull the sheet.
class CareerSheet extends StatelessWidget {
  const CareerSheet({
    required this.progress,
    this.owned,
    this.controller,
    super.key,
  });

  final PilotProgress progress;
  final ValueListenable<Set<Product>>? owned;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Rank>(
      valueListenable: progress.rank,
      builder: (context, rank, _) {
        // One rank past the titled ones shows that the ladder goes on.
        final last = rank.level > Rank.titled ? rank.level + 1 : Rank.titled;
        return ListView(
          controller: controller,
          padding: EdgeInsets.fromLTRB(
            HzSpace.s16,
            0,
            HzSpace.s16,
            HzSpace.s16 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Text(tr('Karriere', 'Career'), style: GameType.title),
            const SizedBox(height: HzSpace.s12),
            PilotCard(progress: progress, owned: owned),
            const SizedBox(height: HzSpace.s24),
            SectionMark(tr('Karriereleiter', 'Career ladder')),
            const SizedBox(height: HzSpace.s8),
            for (var level = 1; level <= last; level++)
              RankRung(level: level, current: rank.level),
          ],
        );
      },
    );
  }
}

/// One rank on the ladder: its number, title, the experience it takes in
/// all, and the vehicles and paints it opens. Reached ranks stand in full
/// colour, the current one in the selection, the ones ahead dim.
class RankRung extends StatelessWidget {
  const RankRung({required this.level, required this.current, super.key});

  final int level;
  final int current;

  @override
  Widget build(BuildContext context) {
    final here = level == current;
    final reached = level <= current;
    final color = reached ? GameColors.text : GameColors.textMuted;
    final opens = [
      for (final type in TankType.values)
        if (type.level == level && level > 1) type.label,
      for (var i = 0; i < GameConfig.colorLevels.length; i++)
        if (GameConfig.colorLevels[i] == level && level > 1)
          GameConfig.colorName(i),
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: HzSpace.s8),
      padding: const EdgeInsets.symmetric(
        horizontal: HzSpace.s12,
        vertical: HzSpace.s8,
      ),
      decoration: ShapeDecoration(
        color: here ? GameColors.accentTint : null,
        shape: GameShapes.chip(edge: here ? GameColors.accent : null),
      ),
      child: Row(
        children: [
          Opacity(
            opacity: reached ? 1 : 0.5,
            child: RankBadge(level: level, size: 30),
          ),
          const SizedBox(width: HzSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Rank.titleOf(level),
                  style: GameType.kennung.copyWith(
                    color: here ? GameColors.accentText : color,
                  ),
                ),
                if (opens.isNotEmpty)
                  Text(
                    '${tr('Neu', 'New')}: ${opens.join(', ')}',
                    style: GameType.caption,
                  ),
              ],
            ),
          ),
          Text(
            level == 1
                ? tr('Start', 'Start')
                : '${Rank.xpFor(level)} ${tr('EP', 'XP')}',
            style: GameType.data.copyWith(fontSize: 12, color: color),
          ),
        ],
      ),
    );
  }
}
