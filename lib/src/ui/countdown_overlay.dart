import 'dart:async';

import 'package:flutter/material.dart';
import 'package:horizont/horizont.dart';

import '../game/tank_game.dart';
import '../l10n/l10n.dart';
import 'theme.dart';
import 'widgets/cover_report.dart';
import 'widgets/panel.dart';

class CountdownOverlay extends StatefulWidget {
  const CountdownOverlay({required this.game, super.key});

  final TankGame game;

  @override
  State<CountdownOverlay> createState() => _CountdownOverlayState();
}

class _CountdownOverlayState extends State<CountdownOverlay> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final startedAt = widget.game.round?.startedAt ?? 0;
    final remainingMs = startedAt - DateTime.now().millisecondsSinceEpoch;
    final seconds = (remainingMs / 1000).ceil().clamp(0, 9);
    return IgnorePointer(
      child: SafeArea(
        minimum: const EdgeInsets.all(16),
        // Above the middle, where the own tank waits for the start.
        child: Align(
          alignment: const Alignment(0, -0.45),
          // Long map names shrink on upright phones instead of overflowing.
          // On a plate rather than with shadows, so it reads on any ground.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: CoverReport(
              game: widget.game,
              child: Panel(
                padding: const EdgeInsets.symmetric(
                  horizontal: HzSpace.s32,
                  vertical: HzSpace.s16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ValueListenableBuilder<String>(
                      valueListenable: widget.game.mapName,
                      builder: (context, name, _) => Text(
                        tr('Gelände: $name', 'Terrain: $name'),
                        style: GameType.title,
                      ),
                    ),
                    ValueListenableBuilder<String?>(
                      valueListenable: widget.game.conditionsLabel,
                      builder: (context, label, _) => label == null
                          ? const SizedBox()
                          : Padding(
                              padding: const EdgeInsets.only(top: HzSpace.s4),
                              child: Text(
                                tr('Wetter: $label', 'Weather: $label'),
                                style: GameType.kennung,
                              ),
                            ),
                    ),
                    ValueListenableBuilder<String?>(
                      valueListenable: widget.game.skyCredit,
                      builder: (context, name, _) => name == null
                          ? const SizedBox()
                          : Padding(
                              padding: const EdgeInsets.only(top: HzSpace.s4),
                              child: SkyCredit(name: name),
                            ),
                    ),
                    // The count in mono, as large as the screen allows; the
                    // call to fire in the expanded capitals of a headline.
                    Text(
                      seconds > 0
                          ? '$seconds'
                          : tr('Feuer frei!', 'Fire at will!'),
                      style: seconds > 0
                          ? GameType.dataLarge.copyWith(
                              fontSize: 96,
                              height: 1.2,
                            )
                          // Same line height as the number: the plate
                          // keeps its height when the count runs out.
                          : GameType.banner.copyWith(
                              height: 96 * 1.2 / GameType.banner.fontSize!,
                            ),
                    ),
                    ValueListenableBuilder<bool>(
                      valueListenable: widget.game.touchMode,
                      builder: (context, touch, _) => touch
                          ? Padding(
                              padding: const EdgeInsets.only(top: HzSpace.s12),
                              child: Text(
                                tr(
                                  'Links fahren  ·  Rechts den Turm zielen',
                                  'Left to drive  ·  Right to aim the turret',
                                ),
                                style: GameType.kennung.copyWith(
                                  color: GameColors.text,
                                ),
                              ),
                            )
                          : const SizedBox(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Who wished the sky of this round, with the commander's star. Only a
/// credit: no price and no way to the shop, so it shows in every build,
/// also where purchases are off (docs/purchases.md).
class SkyCredit extends StatelessWidget {
  const SkyCredit({required this.name, super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    final style = GameType.kennung;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          HorizontSymbols.starFill,
          size: HzIconSize.inline,
          color: style.color,
        ),
        const SizedBox(width: HzSpace.s4),
        Text(
          tr(
            'Himmel gewünscht von $name (Kommandeur)',
            'Sky wished by $name (Commander)',
          ),
          style: style,
        ),
      ],
    );
  }
}
