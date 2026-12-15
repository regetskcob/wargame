import 'package:flutter/material.dart';
import 'package:horizont/horizont.dart';

import '../game/tank_game.dart';
import 'widgets/kill_feed_view.dart';
import 'widgets/leave_round.dart';
import 'widgets/mini_map.dart';
import 'theme.dart';
import 'widgets/panel.dart';
import '../l10n/l10n.dart';

class SpectatorOverlay extends StatelessWidget {
  const SpectatorOverlay({required this.game, super.key});

  final TankGame game;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ValueListenableBuilder<RoundOutcome>(
          valueListenable: game.outcome,
          builder: (context, outcome, _) => outcome == RoundOutcome.lost
              ? const _DestroyedBanner()
              : const SizedBox(),
        ),
        // Clear of the notch, the Dynamic Island and the home indicator.
        SafeArea(
          minimum: const EdgeInsets.all(HzSpace.s8),
          child: LayoutBuilder(
            builder: (context, box) {
              // Upright phones: the bar takes two lines at a readable size
              // and the kill feed moves under it instead of behind it.
              final narrow = box.maxWidth < 640;
              final gap = narrow ? 0.0 : HzSpace.s8;
              return Stack(
                fit: StackFit.expand,
                children: [
                  Positioned(
                    right: gap,
                    bottom: gap,
                    child: MiniMap(game: game, size: narrow ? 120 : 150),
                  ),
                  Padding(
                    padding: EdgeInsets.all(gap),
                    child: narrow
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _bar(narrow: true),
                              const SizedBox(height: HzSpace.s8),
                              Align(
                                alignment: Alignment.topLeft,
                                child: KillFeedView(
                                  feed: game.killFeed,
                                  compact: true,
                                ),
                              ),
                            ],
                          )
                        : Stack(
                            children: [
                              KillFeedView(feed: game.killFeed),
                              Align(
                                alignment: Alignment.topCenter,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: _bar(narrow: false),
                                ),
                              ),
                            ],
                          ),
                  ),
                  // Bottom left: the bar, the kill feed and the map take
                  // the other corners.
                  if (!game.replaying.value)
                    Align(
                      alignment: Alignment.bottomLeft,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // The banner fades after a moment; this says for
                          // as long as it lasts what the player waits for.
                          Panel(
                            padding: const EdgeInsets.symmetric(
                              horizontal: HzSpace.s12,
                              vertical: HzSpace.s8,
                            ),
                            child: Text(
                              tr(
                                'Ausgeschieden · du schaust zu, bis die Runde endet',
                                'Out · watching until the round ends',
                              ),
                              style: GameType.body.copyWith(
                                color: GameColors.textMuted,
                              ),
                            ),
                          ),
                          const SizedBox(height: HzSpace.s8),
                          LeaveRoundButton(game: game),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        LeaveRoundPrompt(game: game),
      ],
    );
  }

  /// Who is being watched, how many are left and the switch to the next tank.
  Widget _bar({required bool narrow}) {
    final name = ValueListenableBuilder<String?>(
      valueListenable: game.spectatingName,
      builder: (context, name, _) => Text(
        name == null
            ? tr('Beobachte', 'Watching')
            : tr('Beobachte $name', 'Watching $name'),
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
      ),
    );
    final title = [
      if (game.replaying.value) ...[
        Icon(
          HorizontSymbols.movie,
          size: HzIconSize.row,
          color: GameColors.textMuted,
        ),
        const SizedBox(width: HzSpace.s8),
        Text(tr('Wiederholung', 'Replay'), style: GameType.hudMark),
        const SizedBox(width: HzSpace.s12),
      ] else ...[
        Icon(
          HorizontSymbols.visibility,
          size: HzIconSize.row,
          color: GameColors.textMuted,
        ),
        const SizedBox(width: HzSpace.s8),
      ],
      if (narrow) Flexible(child: name) else name,
      const SizedBox(width: HzSpace.s12),
      ValueListenableBuilder<int>(
        valueListenable: game.aliveCount,
        builder: (context, alive, _) => Text(
          tr('noch $alive', '$alive left'),
          style: GameType.data.copyWith(color: GameColors.textMuted),
        ),
      ),
    ];
    final next = ListenableBuilder(
      listenable: Listenable.merge([
        game.spectatingName,
        game.aliveCount,
        game.replayMap,
      ]),
      builder: (context, _) {
        final count = game.remoteTanks.length + game.botTanks.length;
        // Over the whole map the camera follows nobody; the button stays
        // where it is, so the bar does not change its width.
        final whole = game.wholeMap;
        return Tooltip(
          message: whole
              ? tr(
                  'Über der Gesamtkarte folgt die Kamera keinem Panzer',
                  'Over the whole map the camera follows no tank',
                )
              : count > 1
              ? tr('Zum nächsten Panzer wechseln', 'Switch to the next tank')
              : tr('Es ist nur ein Panzer im Feld', 'Only one tank is left'),
          child: TextButton(
            onPressed: count > 1 && !whole ? game.spectateNext : null,
            child: Text(
              count > 1
                  ? tr(
                      'Nächster Panzer (${game.spectateNumber}/$count)',
                      'Next tank (${game.spectateNumber}/$count)',
                    )
                  : tr('Nächster Panzer', 'Next tank'),
            ),
          ),
        );
      },
    );
    // The whole map from above instead of behind one tank, replays only.
    final map = game.replaying.value
        ? ValueListenableBuilder<bool>(
            valueListenable: game.replayMap,
            builder: (context, on, _) {
              final label = game.touchMode.value
                  ? tr('Gesamtkarte', 'Whole map')
                  : tr('Gesamtkarte (M)', 'Whole map (M)');
              // On is the selection: the accent line on its tint.
              final style = TextButton.styleFrom(
                backgroundColor: on ? GameColors.accentTint : null,
                foregroundColor: on ? GameColors.accentText : null,
                side: on
                    ? BorderSide(
                        color: GameColors.accentText,
                        width: HzLine.selection,
                      )
                    : null,
              );
              const icon = Icon(HorizontSymbols.map, size: HzIconSize.row);
              return Semantics(
                toggled: on,
                child: narrow
                    ? Tooltip(
                        message: label,
                        child: TextButton(
                          style: style,
                          onPressed: game.toggleReplayMap,
                          child: icon,
                        ),
                      )
                    : TextButton.icon(
                        style: style,
                        onPressed: game.toggleReplayMap,
                        icon: icon,
                        label: Text(label),
                      ),
              );
            },
          )
        : null;
    // The way out of a replay sits beside the next tank: on its own low in
    // the field it floated apart from everything and over the tanks.
    final end = game.replaying.value
        ? TextButton.icon(
            onPressed: game.stopReplay,
            icon: const Icon(HorizontSymbols.stopCircle, size: HzIconSize.row),
            label: Text(
              game.touchMode.value
                  ? tr('Beenden', 'End')
                  : tr('Beenden (Esc)', 'End (Esc)'),
            ),
          )
        : null;
    return Panel(
      padding: EdgeInsets.symmetric(
        horizontal: narrow ? HzSpace.s12 : HzSpace.s16,
        vertical: HzSpace.s8,
      ),
      child: narrow
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: title,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(child: next),
                    if (map != null) ...[
                      const SizedBox(width: HzSpace.s4),
                      map,
                    ],
                    if (end != null) ...[
                      const SizedBox(width: HzSpace.s8),
                      Flexible(child: end),
                    ],
                  ],
                ),
              ],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...title,
                const SizedBox(width: HzSpace.s12),
                next,
                if (map != null) ...[const SizedBox(width: HzSpace.s8), map],
                if (end != null) ...[const SizedBox(width: HzSpace.s8), end],
              ],
            ),
    );
  }
}

/// Flashes over the screen for a moment when the player's own tank is lost:
/// the critical tint over the field, and the word with its sign on a plate
/// that settles from a little larger, without overshoot.
class _DestroyedBanner extends StatelessWidget {
  const _DestroyedBanner();

  @override
  Widget build(BuildContext context) {
    // The flash keeps its timing, it says how long the moment lasts; only
    // the zoom goes when the platform asks for less motion.
    final still = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 2800),
        builder: (context, t, _) {
          final fade = t < 0.12
              ? t / 0.12
              : t > 0.7
              ? ((1 - t) / 0.3).clamp(0.0, 1.0)
              : 1.0;
          return Opacity(
            opacity: fade,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: GameColors.critical.withValues(alpha: 0.28 * (1 - t)),
                ),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: HzSpace.s24,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Transform.scale(
                        scale: still
                            ? 1
                            : 1.4 -
                                  0.4 *
                                      HzMotion.standard.transform(
                                        (t * 4).clamp(0.0, 1.0),
                                      ),
                        child: Panel(
                          padding: const EdgeInsets.symmetric(
                            horizontal: HzSpace.s24,
                            vertical: HzSpace.s12,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                HorizontStatus.critical.icon,
                                size: HzIconSize.tab * 2,
                                color: GameColors.critical,
                              ),
                              const SizedBox(width: HzSpace.s16),
                              Text(
                                tr('Zerstört', 'Destroyed'),
                                style: GameType.banner.copyWith(
                                  fontSize: 56,
                                  height: 64 / 56,
                                  color: GameColors.critical,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
