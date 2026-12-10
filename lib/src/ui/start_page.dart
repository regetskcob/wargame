import 'dart:async';

import 'package:flutter/material.dart';
import 'package:horizont/horizont.dart';
import 'package:spielwerk/spielwerk.dart';

import '../app/env.dart';
import '../db/server_status.dart';
import '../game/game_config.dart';
import '../game/game_mode.dart';
import '../game/tank_game.dart';
import '../l10n/l10n.dart';
import '../net/nearby_link.dart';
import '../net/room.dart';
import '../tv/local_duo_panel.dart';
import '../tv/tv_input.dart';
import 'account_page.dart';
import 'launch_view.dart';
import 'product.dart';
import 'theme.dart';
import 'widgets/leaderboard.dart';
import 'widgets/legal.dart';
import 'widgets/nearby_rooms.dart';
import 'widgets/pilot_card.dart';
import 'widgets/room_list.dart';
import 'widgets/rooms_busy_notice.dart';
import 'widgets/server_notice.dart';
import 'widgets/start_backdrop.dart';

/// Spielwerk's theme for this game with Playfair as its display voice,
/// read for the name on the start page only.
final SwTheme _serifName = buildSpielwerkTheme(
  const SwGame(
    product: panzergefecht,
    display: SwDisplay.playfair,
    brightness: Brightness.dark,
  ),
  Brightness.dark,
).extension<SwTheme>()!;

/// The start page on phones, tablets, the Mac and in the browser: the start
/// page every game on Spielwerk shares, with a battlefield behind it. One
/// tap starts a round with the settings used last; below it stand the three
/// games. Whether one plays alone or with others is the first step of the
/// setup that follows, since each of the three goes both ways. What was a
/// column of its own before (open rooms, ranking, badges) opens from the
/// plate.
///
/// The television keeps [LaunchView]: its remote walks rows and columns,
/// and it shows the controllers beside the ways to play.
class StartPage extends StatelessWidget {
  const StartPage({required this.game, super.key});

  final TankGame game;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        game.accounts.user,
        game.progress.badges,
        game.tutorialDone,
        L10n.lang,
      ]),
      builder: (context, _) {
        final guest = Env.accounts && game.accounts.isGuest;
        final badges = game.progress.badges.value.length;
        final theme = Theme.of(context);
        // Only the name on this page speaks in Bahnbaron's serif, as a
        // trial; every other headline of the game stays sans.
        return Theme(
          data: theme.copyWith(
            extensions: [
              ...theme.extensions.values.where((e) => e is! SwTheme),
              SwTheme.of(context).copyWith(display: _serifName.display),
            ],
          ),
          child: SwStartPage(
            strings: swStrings,
            backdrop: const StartBackdrop(),
            subtitle: tr(
              'Panzerduelle und Verteidigung',
              'Tank duels and defense',
            ),
            notice: _Notices(game: game),
            header: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _QuickStarts(game: game),
                _PilotLine(game: game, guest: guest),
              ],
            ),
            modes: [
              SwMode(
                id: GameMode.solo.name,
                icon: Icons.gps_fixed_rounded,
                label: tr('Gefecht', 'Battle'),
                subtitle: tr('Der letzte Panzer gewinnt', 'Last tank standing'),
                onTap: () => game.chooseMode(GameMode.solo),
              ),
              SwMode(
                id: GameMode.defense.name,
                icon: HorizontSymbols.shield,
                label: tr('Verteidigung', 'Defense'),
                subtitle: tr(
                  'Stützpunkt gegen Wellen halten',
                  'Hold the base against waves',
                ),
                onTap: () => game.chooseMode(GameMode.defense),
              ),
              SwMode(
                id: GameMode.flag.name,
                icon: HorizontSymbols.flag,
                label: tr('Fahnenraub', 'Capture the flag'),
                subtitle: tr('Rot gegen Blau', 'Red against Blue'),
                onTap: () => game.chooseMode(GameMode.flag),
              ),
            ],
            actions: [
              // A guest has no rank and no badges; the line under the main
              // button leads to an account instead.
              if (!guest)
                SwStartAction(
                  icon: Icons.military_tech_rounded,
                  label: tr('Rang und Abzeichen', 'Rank and badges'),
                  badge: badges == 0 ? null : '$badges',
                  onTap: () => unawaited(
                    _sheet(
                      context,
                      PilotCard(
                        progress: game.progress,
                        owned: game.shop?.owned,
                      ),
                    ),
                  ),
                ),
              SwStartAction(
                icon: Icons.leaderboard_rounded,
                label: tr('Bestenliste', 'Leaderboard'),
                onTap: () => unawaited(
                  _sheet(context, Leaderboard(game: game, rows: 10)),
                ),
              ),
              SwStartAction(
                icon: HorizontSymbols.school,
                label: swStrings.intro,
                // The briefing never opens by itself, so it stands out until
                // the player went through it once.
                badge: game.tutorialDone.value ? null : '1',
                onTap: game.showTutorial,
              ),
              SwStartAction(
                icon: HorizontSymbols.settings,
                label: swStrings.settings,
                onTap: () => showGameSettings(context, game),
              ),
            ],
            footer: const LegalLinks(),
          ),
        );
      },
    );
  }
}

/// What lay open on the old start page, as a sheet over the new one.
Future<void> _sheet(BuildContext context, Widget child) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            HzSpace.s16,
            0,
            HzSpace.s16,
            HzSpace.s16,
          ),
          child: child,
        ),
      ),
    );

/// The quiet lines above the plate: the server is away, every room is
/// taken, and the way into a room somebody else opened.
class _Notices extends StatelessWidget {
  const _Notices({required this.game});

  final TankGame game;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ServerNotice(),
        RoomsBusyNotice(slots: game.slots),
        _RoomsPill(game: game),
      ],
    );
  }
}

/// Joining is no game of its own: the way into a room somebody else
/// opened, on the server, close by or by its code.
class _RoomsPill extends StatelessWidget {
  const _RoomsPill({required this.game});

  final TankGame game;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        ServerStatus.available,
        game.directory.rooms,
      ]),
      builder: (context, _) {
        final listed =
            ServerStatus.available.value && roomLink(game.net.room).isNotEmpty;
        if (!listed && !NearbyLink.supported && !padsSupported) {
          return const SizedBox.shrink();
        }
        final open = listed ? game.directory.rooms.value.length : 0;
        return _Pill(
          icon: HorizontSymbols.login,
          label: open == 0
              ? tr('Einem Raum beitreten', 'Join a room')
              : open == 1
              ? tr('1 Raum offen · beitreten', '1 room open · join')
              : tr('$open Räume offen · beitreten', '$open rooms open · join'),
          onTap: () => unawaited(
            _sheet(
              context,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (listed) RoomList(game: game),
                  if (listed && NearbyLink.supported)
                    const SizedBox(height: HzSpace.s24),
                  if (NearbyLink.supported) NearbyRooms(game: game),
                  if (padsSupported) const LocalDuoPanel(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A line on the plate's ground that stands over the world.
class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: GameColors.panel,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: HzSpace.s16,
            vertical: HzSpace.s8,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: HzIconSize.inline, color: GameColors.textMuted),
              const SizedBox(width: HzSpace.s8),
              Flexible(child: Text(label, style: GameType.callout)),
              const SizedBox(width: HzSpace.s4),
              Icon(
                HorizontSymbols.chevronRight,
                size: HzIconSize.inline,
                color: GameColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The main button: straight into a battle alone, with the vehicle and the
/// level used last. The three games below it lead through the setup.
class _QuickStarts extends StatelessWidget {
  const _QuickStarts({required this.game});

  final TankGame game;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        game.pilotVersion,
        game.botLevel,
        game.progress.rank,
        game.progress.unranked,
        game.tutorialDone,
      ]),
      builder: (context, _) {
        final ranked =
            !(Env.accounts && game.accounts.isGuest) &&
            !game.progress.unranked.value;
        return SizedBox(
          height: 76 * MediaQuery.textScalerOf(context).scale(1),
          child: _QuickStart(
            title: game.tutorialDone.value
                ? tr('Weiterkämpfen', 'Fight on')
                : tr('Erstes Gefecht', 'First battle'),
            subtitle: [
              tr('Allein', 'Alone'),
              GameConfig.typeOf(game.myColorIndex).label,
              game.botLevel.value.label,
            ].join(horizontMetaSeparator),
            trailing: ranked
                ? '${tr('Rang', 'Rank')} ${game.progress.rank.value.level}'
                : null,
            onTap: game.quickStart,
          ),
        );
      },
    );
  }
}

/// The main button's face: the accent fill, the only one on the page.
class _QuickStart extends StatelessWidget {
  const _QuickStart({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final String? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = GameColors.onAccent;
    return Material(
      color: GameColors.accent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SwRadius.plate),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: HzSpace.s16),
          child: Row(
            children: [
              Icon(Icons.play_arrow_rounded, color: ink, size: HzIconSize.bar),
              const SizedBox(width: HzSpace.s12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title,
                        maxLines: 1,
                        style: GameType.title.copyWith(color: ink),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        subtitle,
                        maxLines: 1,
                        style: GameType.callout.copyWith(color: ink),
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing case final text?) ...[
                const SizedBox(width: HzSpace.s12),
                Text(text, style: GameType.label.copyWith(color: ink)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Who plays here: the call sign with the way into the account, for a
/// guest the way to one.
class _PilotLine extends StatelessWidget {
  const _PilotLine({required this.game, required this.guest});

  final TankGame game;
  final bool guest;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: game.pilotVersion,
      builder: (context, _, _) => TextButton.icon(
        onPressed: () => AccountPage.open(context),
        icon: Icon(
          guest ? HorizontSymbols.login : HorizontSymbols.accountCircle,
          size: HzIconSize.row,
        ),
        label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            guest
                ? '${game.myName}$horizontMetaSeparator'
                      '${tr('Anmelden', 'Sign in')}'
                : game.myName,
            maxLines: 1,
          ),
        ),
      ),
    );
  }
}
