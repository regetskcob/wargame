import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:horizont/horizont.dart';
import 'package:spielwerk/spielwerk.dart';

import '../app/env.dart';
import '../db/room_slots.dart';
import '../db/server_status.dart';
import '../game/game_config.dart';
import '../game/game_mode.dart';
import '../game/tank_game.dart';
import '../l10n/l10n.dart';
import '../net/nearby_link.dart';
import '../net/room.dart';
import '../tv/local_duo_panel.dart';
import '../tv/seats.dart';
import '../tv/tv_input.dart';
import 'account_page.dart';
import 'launch_view.dart';
import 'theme.dart';
import 'widgets/leaderboard.dart';
import 'widgets/legal.dart';
import 'widgets/nearby_rooms.dart';
import 'widgets/pilot_card.dart';
import 'widgets/room_list.dart';
import 'widgets/rooms_busy_notice.dart';
import 'widgets/server_notice.dart';
import 'widgets/start_backdrop.dart';

/// The start page on phones, tablets, the Mac and in the browser: the start
/// page every game on Spielwerk shares, with a battlefield behind it. One
/// tap starts a round with the settings used last. Below it the first
/// question is with whom, alone or with others; each answer opens a page in
/// the same look with the ways to play, since every one of them goes both
/// ways. What was a column of its own before (open rooms, ranking, badges)
/// opens from the plate.
///
/// The television keeps [LaunchView]: its remote walks rows and columns,
/// and it shows the controllers beside the ways to play.
class StartPage extends StatefulWidget {
  const StartPage({required this.game, super.key});

  final TankGame game;

  @override
  State<StartPage> createState() => _StartPageState();
}

/// With whom: the question the start page asks first.
enum _Company { alone, others }

class _StartPageState extends State<StartPage> {
  /// The answer, while its page with the ways to play is open.
  _Company? _company;

  TankGame get game => widget.game;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // The way back leads from the ways to play to the first question.
      canPop: _company == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _company = null);
      },
      child: ListenableBuilder(
        listenable: Listenable.merge([
          ServerStatus.available,
          RoomSlots.load,
          game.accounts.user,
          game.progress.badges,
          game.tutorialDone,
          game.directory.rooms,
          TvInputSeats.listenable,
          L10n.lang,
        ]),
        builder: (context, _) => switch (_company) {
          null => _first(context),
          final company => _ways(context, company),
        },
      ),
    );
  }

  /// Whether a room on the server can be opened or joined.
  bool get _online => ServerStatus.available.value;

  /// Playing with others needs the server, or people close by, who play
  /// from device to device without it.
  bool get _reachable => _online || game.net.isNearby || NearbyLink.supported;

  /// The public rooms, where there is a server to list them.
  int get _openRooms => _online && roomLink(game.net.room).isNotEmpty
      ? game.directory.rooms.value.length
      : 0;

  Widget _first(BuildContext context) {
    final guest = Env.accounts && game.accounts.isGuest;
    final badges = game.progress.badges.value.length;
    final open = _openRooms;
    return SwStartPage(
      strings: swStrings,
      backdrop: const StartBackdrop(),
      subtitle: tr('Panzerduelle und Verteidigung', 'Tank duels and defense'),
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
          id: _Company.alone.name,
          icon: HorizontSymbols.person,
          label: tr('Allein', 'Alone'),
          subtitle: tr(
            'Mit und gegen CPU-Panzer',
            'With and against CPU tanks',
          ),
          onTap: () => setState(() => _company = _Company.alone),
        ),
        SwMode(
          id: _Company.others.name,
          icon: HorizontSymbols.groups,
          label: tr('Mit anderen', 'With others'),
          subtitle: !_reachable
              ? tr('Gerade nicht verfügbar', 'Not available now')
              : RoomSlots.allTaken
              ? tr('Alle Räume belegt', 'All rooms taken')
              : open == 1
              ? tr('1 Raum offen', '1 room open')
              : open > 1
              ? tr('$open Räume offen', '$open rooms open')
              : tr('Raum eröffnen oder beitreten', 'Open or join a room'),
          onTap: () {
            if (_reachable) setState(() => _company = _Company.others);
          },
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
                PilotCard(progress: game.progress, owned: game.shop?.owned),
              ),
            ),
          ),
        SwStartAction(
          icon: Icons.leaderboard_rounded,
          label: tr('Bestenliste', 'Leaderboard'),
          onTap: () =>
              unawaited(_sheet(context, Leaderboard(game: game, rows: 10))),
        ),
        SwStartAction(
          icon: HorizontSymbols.school,
          label: swStrings.intro,
          // The briefing never opens by itself, so it stands out until the
          // player went through it once.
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
    );
  }

  /// The ways to play, alone or with others: the same three either way,
  /// each with its waiting room, where vehicle, map and level are set and,
  /// with others, the room is shared.
  Widget _ways(BuildContext context, _Company company) {
    final alone = company == _Company.alone;
    // Alone the game goes on without the server; a room for others needs
    // it, or a room of people close by.
    final open = alone || _online || game.net.isNearby;
    SwMode way(
      GameMode mode,
      IconData icon,
      String label,
      String subtitle, {
      bool duel = false,
    }) => SwMode(
      id: duel ? 'duel' : mode.name,
      icon: icon,
      label: label,
      subtitle: open
          ? subtitle
          : tr('Gerade nicht verfügbar', 'Not available now'),
      onTap: () {
        if (open) game.chooseMode(mode, duel: duel);
      },
    );
    return SwStartPage(
      strings: swStrings,
      backdrop: const StartBackdrop(),
      title: alone ? tr('Allein', 'Alone') : tr('Mit anderen', 'With others'),
      subtitle: alone
          ? tr('Mit und gegen CPU-Panzer', 'With and against CPU tanks')
          : tr('Raum eröffnen und einladen', 'Open a room and invite'),
      notice: alone ? null : _RoomsPill(game: game),
      header: Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: () => setState(() => _company = null),
          icon: const Icon(Icons.arrow_back_rounded, size: HzIconSize.row),
          label: Text(swStrings.back),
        ),
      ),
      modes: [
        way(
          alone ? GameMode.solo : GameMode.multi,
          Icons.gps_fixed_rounded,
          tr('Gefecht', 'Battle'),
          alone
              ? tr('Allein gegen CPU-Panzer', 'Alone against CPU tanks')
              : tr('Der letzte Panzer gewinnt', 'Last tank standing'),
        ),
        way(
          GameMode.defense,
          HorizontSymbols.shield,
          tr('Verteidigung', 'Defense'),
          alone
              ? tr('Stützpunkt halten', 'Hold the base')
              : tr(
                  'Im Trupp den Stützpunkt halten',
                  'Hold the base as a squad',
                ),
        ),
        way(
          GameMode.flag,
          HorizontSymbols.flag,
          tr('Fahnenraub', 'Capture the flag'),
          alone
              ? tr(
                  'Rot gegen Blau, mit CPU-Panzern',
                  'Red against Blue, with CPU tanks',
                )
              : tr('Rot gegen Blau', 'Red against Blue'),
        ),
        // Two on this screen, once both have something to steer with.
        if (!alone &&
            padsSupported &&
            duelSeats().length >= 2 &&
            splitScreenFits())
          way(
            GameMode.defense,
            HorizontSymbols.splitscreen,
            tr('Duell', 'Duel'),
            tr('Zu zweit an diesem Bildschirm', 'Two on this screen'),
            duel: true,
          ),
      ],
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
/// taken.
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
      ],
    );
  }
}

/// Above the ways to play with others: the way into a room somebody else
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

/// The main button, to swipe through: straight into a round alone, with
/// the vehicle and the settings used last, in one of the three ways that
/// need nobody else.
class _QuickStarts extends StatefulWidget {
  const _QuickStarts({required this.game});

  final TankGame game;

  @override
  State<_QuickStarts> createState() => _QuickStartsState();
}

class _QuickStartsState extends State<_QuickStarts> {
  static const _modes = [GameMode.solo, GameMode.defense, GameMode.flag];

  final _pages = PageController(viewportFraction: 0.94);
  var _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    return ListenableBuilder(
      listenable: Listenable.merge([
        game.pilotVersion,
        game.botLevel,
        game.progress.rank,
        game.progress.unranked,
        game.tutorialDone,
      ]),
      builder: (context, _) {
        final tank = GameConfig.typeOf(game.myColorIndex).label;
        final level = game.botLevel.value.label;
        final ranked =
            !(Env.accounts && game.accounts.isGuest) &&
            !game.progress.unranked.value;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 76 * MediaQuery.textScalerOf(context).scale(1),
              child: PageView(
                // Mouse and trackpad swipe as well (browser, Mac).
                scrollBehavior: ScrollConfiguration.of(context)
                    .copyWith(dragDevices: PointerDeviceKind.values.toSet()),
                controller: _pages,
                onPageChanged: (page) => setState(() => _page = page),
                children: [
                  for (final mode in _modes)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: HzSpace.s4,
                      ),
                      child: _QuickStart(
                        title: switch (mode) {
                          GameMode.defense => tr('Verteidigung', 'Defense'),
                          GameMode.flag => tr('Fahnenraub', 'Capture the flag'),
                          _ =>
                            game.tutorialDone.value
                                ? tr('Weiterkämpfen', 'Fight on')
                                : tr('Erstes Gefecht', 'First battle'),
                        },
                        subtitle: [
                          if (mode == GameMode.solo)
                            tr('Einzelspieler', 'Single player'),
                          tank,
                          level,
                        ].join(horizontMetaSeparator),
                        trailing: mode == GameMode.solo && ranked
                            ? '${tr('Rang', 'Rank')} '
                                  '${game.progress.rank.value.level}'
                            : null,
                        onTap: () => game.quickStart(mode),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: HzSpace.s8),
            Semantics(
              label: tr(
                'Schnellstart ${_page + 1} von ${_modes.length}',
                'Quick start ${_page + 1} of ${_modes.length}',
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _modes.length; i++)
                    GestureDetector(
                      onTap: () => unawaited(
                        _pages.animateToPage(
                          i,
                          duration: HzMotion.base,
                          curve: Curves.easeOut,
                        ),
                      ),
                      child: AnimatedContainer(
                        duration: HzMotion.base,
                        margin: const EdgeInsets.all(HzSpace.s4),
                        width: i == _page ? 18 : 8,
                        height: 8,
                        decoration: ShapeDecoration(
                          color: i == _page
                              ? GameColors.accent
                              : GameColors.lineStrong,
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// One page of the main button: the accent fill, the only one on the page.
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
