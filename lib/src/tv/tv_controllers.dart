import 'package:flutter/material.dart';
import 'package:horizont/horizont.dart';
import 'package:spielwerk/spielwerk.dart';

import '../game/tank_game.dart';
import '../l10n/l10n.dart';
import '../net/pad_link.dart';
import '../ui/theme.dart';
import '../ui/widgets/pad_pairing.dart';
import '../ui/widgets/panel.dart';
import 'tv_input.dart';

/// On the Apple TV's start page: which controllers are in, and the way to
/// pair a phone as one, as in the browser.
class TvControllers extends StatelessWidget {
  const TvControllers({required this.game, super.key});

  final TankGame game;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: GameColors.sunken,
        shape: GameShapes.card(),
      ),
      child: Padding(
        padding: const EdgeInsets.all(HzSpace.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListenableBuilder(
              listenable: Listenable.merge([
                TvInput.instance.count,
                PadScreen.instance.phones,
              ]),
              // Who steers, as the row of places every game on Spielwerk
              // shows at a shared screen.
              builder: (context, _) =>
                  TvInput.instance.pads.isEmpty &&
                      PadScreen.instance.phones.value.isEmpty
                  ? Text(
                      onAppleTv
                          ? tr(
                              'Kein Controller verbunden. Die Siri Remote '
                                  'steuert die Menüs.',
                              'No controller connected. The Siri Remote '
                                  'steers the menus.',
                            )
                          : tr(
                              'Kein Controller verbunden. Die Fernbedienung '
                                  'steuert die Menüs.',
                              'No controller connected. The remote steers '
                                  'the menus.',
                            ),
                      style: GameType.callout.copyWith(
                        color: GameColors.textMuted,
                      ),
                    )
                  : Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SwSeats(
                        strings: swStrings,
                        seats: [
                          for (final (i, pad) in TvInput.instance.pads.indexed)
                            SwSeat(
                              label: '${i + 1}',
                              player: pad.kind == TvPadKind.remote
                                  ? remoteName
                                  : 'Controller',
                            ),
                          for (final (_, name)
                              in PadScreen.instance.phones.value)
                            SwSeat(
                              label: tr('Handy', 'Phone'),
                              player: name.isEmpty ? swStrings.connected : name,
                            ),
                        ],
                      ),
                    ),
            ),
            const PadBusyNotice(),
            const SizedBox(height: HzSpace.s16),
            ControllerSection(game: game),
          ],
        ),
      ),
    );
  }
}
