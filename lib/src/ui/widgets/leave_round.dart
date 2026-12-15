import 'package:flutter/material.dart';
import 'package:horizont/horizont.dart';

import '../../game/tank_game.dart';
import '../../l10n/l10n.dart';
import '../../tv/tv_input.dart';
import '../theme.dart';
import 'cover_report.dart';
import 'panel.dart';

/// A small, dim exit in the corner of a running round. It only asks: one
/// stray tap must not end a round.
class LeaveRoundButton extends StatelessWidget {
  const LeaveRoundButton({required this.game, super.key});

  final TankGame game;

  @override
  Widget build(BuildContext context) {
    // The remote's Menu button steps back on the Apple TV, and a button the
    // focus could reach would steal the arrows from the tank.
    if (onTv) {
      return const SizedBox.shrink();
    }
    return IconButton(
      tooltip: game.touchMode.value
          ? tr('Runde verlassen', 'Leave round')
          : tr('Runde verlassen (Esc)', 'Leave round (Esc)'),
      color: GameColors.textMuted,
      // A dark disc under it, or the dim icon vanished on snow and sand.
      style: IconButton.styleFrom(
        backgroundColor: GameColors.bg.withValues(alpha: 0.5),
      ),
      onPressed: () => game.leaveAsked.value = true,
      icon: const Icon(HorizontSymbols.logout),
    );
  }
}

/// The question after Escape or the exit button, in the middle of the
/// field. The round runs on behind it, it cannot be paused for the others.
class LeaveRoundPrompt extends StatelessWidget {
  const LeaveRoundPrompt({required this.game, super.key});

  final TankGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: game.leaveAsked,
      builder: (context, asked, _) {
        if (!asked) {
          return const SizedBox.shrink();
        }
        final keys = !game.touchMode.value && !onTv;
        // Leaving records nothing, neither a loss nor the experience: say
        // so, and once the defense is won let the host end it as a win
        // instead, the way out the extension was missing.
        final won = game.defenseWonAlready;
        final host = game.round?.botHost == game.myId;
        final String note;
        if (won && host) {
          note = tr(
            'Die Runde ist gewonnen. Beende sie, damit sie zählt; '
                'Verlassen wertet sie nicht.',
            'The victory is secured. End the round so it counts; leaving '
                'does not record it.',
          );
        } else if (won) {
          note = tr(
            'Die gewonnene Runde zählt, wenn der Gastgeber sie beendet. '
                'Verlassen wertet sie für dich nicht.',
            'The victory counts once the host ends the round. Leaving does '
                'not record it for you.',
          );
        } else {
          note = tr(
            'Die Runde wird dann nicht gewertet: keine EP, keine '
                'Abzeichen, keine Niederlage.',
            'The round is then not recorded: no XP, no badges, no defeat.',
          );
        }
        return Center(
          child: MouseRegion(
            onEnter: (_) => game.pointerOnHud = true,
            onExit: (_) => game.pointerOnHud = false,
            child: CoverReport(
              game: game,
              child: Panel(
                padding: const EdgeInsets.fromLTRB(
                  HzSpace.s24,
                  HzSpace.s16,
                  HzSpace.s24,
                  HzSpace.s16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tr('Runde verlassen?', 'Leave the round?'),
                      textAlign: TextAlign.center,
                      style: GameType.title,
                    ),
                    const SizedBox(height: HzSpace.s8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: Text(
                        note,
                        textAlign: TextAlign.center,
                        style: GameType.callout.copyWith(
                          color: GameColors.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(height: HzSpace.s16),
                    Wrap(
                      spacing: HzSpace.s8,
                      runSpacing: HzSpace.s8,
                      alignment: WrapAlignment.center,
                      children: [
                        OutlinedButton(
                          onPressed: () => game.leaveAsked.value = false,
                          child: Text(
                            keys
                                ? tr(
                                    'Weiterspielen (Esc)',
                                    'Keep playing (Esc)',
                                  )
                                : tr('Weiterspielen', 'Keep playing'),
                          ),
                        ),
                        if (won && host)
                          FilledButton.icon(
                            onPressed: () {
                              game.pointerOnHud = false;
                              game.leaveAsked.value = false;
                              game.withdrawDefense();
                            },
                            icon: const Icon(HorizontSymbols.flag),
                            label: Text(tr('Runde beenden', 'Win · End')),
                          ),
                        (won && host ? OutlinedButton.new : FilledButton.new)(
                          // Leaving is the irreversible action: critical,
                          // unless ending a won defense is the one to take.
                          style: won && host
                              ? null
                              : FilledButton.styleFrom(
                                  backgroundColor: GameColors.critical,
                                  foregroundColor: GameColors.onCritical,
                                ),
                          onPressed: () {
                            game.pointerOnHud = false;
                            game.leaveRound();
                          },
                          child: Text(
                            keys
                                ? tr('Verlassen (Enter)', 'Leave (Enter)')
                                : tr('Verlassen', 'Leave'),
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
      },
    );
  }
}
