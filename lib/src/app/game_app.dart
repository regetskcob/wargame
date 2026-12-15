import 'dart:async';
import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kPrimaryMouseButton;
import 'package:flutter/material.dart';
import 'package:spielwerk/spielwerk.dart';
import 'package:flutter_watchos/flutter_watchos.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../db/account_service.dart';
import '../db/online_service.dart';
import '../db/profile_service.dart';
import '../db/room_registry.dart';
import '../db/score_service.dart';
import '../game/game_phase.dart';
import '../game/tank_game.dart';
import '../l10n/l10n.dart';
import '../net/nearby_link.dart';
import '../net/net_service.dart';
import '../net/room_key.dart';
import '../net/pad_link.dart';
import '../net/room.dart';
import '../watch/account_link.dart';
import '../watch/linked_services.dart';
import '../ui/theme.dart';
import '../ui/account_page.dart';
import '../ui/closed_overlay.dart';
import '../ui/controller_view.dart';
import '../ui/countdown_overlay.dart';
import '../ui/hud_overlay.dart';
import '../ui/loading_view.dart';
import '../ui/lobby_overlay.dart';
import '../ui/round_over_overlay.dart';
import '../ui/spectator_overlay.dart';
import '../ui/tutorial/tutorial_overlay.dart';
import '../tv/duel_hud.dart';
import '../tv/second_player.dart';
import '../tv/split_view.dart';
import '../tv/tv_focus_frame.dart';
import '../tv/tv_input.dart';
import '../ui/widgets/language_rebuild.dart';
import '../ui/widgets/tablet_scale.dart';
import '../watch/watch_lobby.dart';
import '../watch/watch_overlays.dart';
import '../watch/watch_support.dart';
import 'chat_result.dart';
import 'env.dart';
import 'overlay_ids.dart';
import 'routes.dart';

class GameApp extends StatefulWidget {
  const GameApp({super.key});

  @override
  State<GameApp> createState() => _GameAppState();
}

class _GameAppState extends State<GameApp> {
  late TankGame game;
  late ChatResultBridge _chatResult;
  final _gameFocus = FocusNode(debugLabel: 'game');
  late final GoRouter _router = buildRouter(
    game: _gamePage,
    account: (_) => AccountPage(game: game),
  );

  /// Counts the games, so the page with the game is built anew when a room
  /// switch brings another one. The router builds its pages on its own.
  final _gameSwitches = ValueNotifier(0);
  late final _online = OnlineService(
    Supabase.instance.client,
    inMatch: () => game.phase.value != GamePhase.lobby,
  );

  @override
  void initState() {
    super.initState();
    game = _createGame(resolveRoom(), host: isRoomHost());
    _chatResult = ChatResultBridge(game)..attach();
    _online.start();
    onRoomSwitch = _switchRoom;
    onPadLink = _openPad;
    onModeLink = (mode) => game.chooseInvitedMode(mode);
    listenForRoomLinks();
    PadScreen.instance.game = game;
    unawaited(PadScreen.instance.resume());
    _second?.attach();
    if (Env.shotScene == 'pad') {
      // The store picture of the phone as a controller (shots.dart).
      _openPad('PZGFKATZ');
    }
  }

  /// A second player on a big screen (TV, browser, tablet), with a game of
  /// their own.
  late final SecondPlayer? _second = padsSupported
      ? SecondPlayer(() => game)
      : null;

  /// Between rounds the second player may come or go.
  void _phaseChanged() => _second?.update();

  /// A pairing link opened on this device: it becomes the controller of
  /// the screen that showed it.
  void _openPad(String text) {
    final code = padCodeFrom(text);
    if (code == null) {
      return;
    }
    // A link that started the app can come in before the router has shown
    // its first page.
    unawaited(
      WidgetsBinding.instance.endOfFrame.then((_) {
        if (mounted) {
          unawaited(_router.push<void>(Routes.pad(code, name: game.myName)));
        }
      }),
    );
  }

  TankGame _createGame(String room, {required bool host}) {
    final client = Supabase.instance.client;
    // The watch plays without a room, so it needs no key to speak with.
    final watch = FlutterWatchosPlatform.isWatch;
    final nearby = isNearbyRoom() && NearbyLink.supported;
    final key = watch ? null : RoomKey.generate();
    final myId = key?.id ?? _randomId();
    // The watch speaks as the phone's account, when it lent one.
    final link = AccountLink.instance;
    final linked = watch ? linkedClient(link, client) : null;
    final game =
        TankGame(
            net: NetService(
              myId: myId,
              room: room,
              isHost: host,
              offline: watch,
              key: key,
              // A room of people close by asks the server nothing.
              registry: watch || nearby ? null : RoomRegistry(client),
              nearby: nearby ? NearbyLink.instance : null,
            ),
            myId: myId,
            scoreService: linked == null
                ? ScoreService(client)
                : LinkedScores(link, client, linked, pending: PendingRounds()),
            profiles: linked == null
                ? ProfileService(client)
                : LinkedProfiles(link, client, linked),
            accounts: AccountService(client),
          )
          ..phase.addListener(_reclaimFocus)
          ..phase.addListener(_phaseChanged)
          ..tvMenu.addListener(_menuClosed)
          ..leaveAsked.addListener(_menuClosed)
          // Somebody from another device came or went: the second player may
          // need a connection of their own, or no longer.
          ..roster.addListener(_phaseChanged);
    if (watch) {
      link.account.addListener(game.reloadPilot);
    }
    return game;
  }

  /// An id for a game without a key, as long as those of keys.
  static String _randomId() {
    final random = Random();
    return [
      for (var i = 0; i < RoomKey.idLength; i++)
        random.nextInt(16).toRadixString(16),
    ].join();
  }

  /// The apps' stand-in for loading another room's address: the old game
  /// leaves its room and a fresh one joins the new room.
  void _switchRoom(String room, {required bool host}) {
    final old = game;
    AccountLink.instance.account.removeListener(old.reloadPilot);
    old.phase
      ..removeListener(_reclaimFocus)
      ..removeListener(_phaseChanged);
    old.tvMenu.removeListener(_menuClosed);
    old.leaveAsked.removeListener(_menuClosed);
    old.roster.removeListener(_phaseChanged);
    _chatResult.detach();
    unawaited(old.leave());
    game = _createGame(room, host: host);
    _gameSwitches.value++;
    PadScreen.instance.game = game;
    _chatResult = ChatResultBridge(game)..attach();
    _second?.followRoom();
  }

  /// On a television the round menu and the question to leave had the
  /// focus: closed, the remote drives the tank again.
  void _menuClosed() {
    if (onTv && !game.tvMenu.value && !game.leaveAsked.value) {
      _reclaimFocus();
    }
  }

  // The lobby's text field and buttons own the keyboard focus. Once their
  // overlay is removed, nothing hands it back to the game, so key presses
  // never reach the tank.
  void _reclaimFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _gameFocus.requestFocus();
      }
    });
  }

  void _aimWithMouse(Offset position) {
    game.pointer = Vector2(position.dx, position.dy);
  }

  @override
  void dispose() {
    onRoomSwitch = null;
    onPadLink = null;
    onModeLink = null;
    _online.dispose();
    _chatResult.detach();
    game.phase
      ..removeListener(_reclaimFocus)
      ..removeListener(_phaseChanged);
    game.roster.removeListener(_phaseChanged);
    _second?.dispose();
    _router.dispose();
    _gameSwitches.dispose();
    _gameFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLang>(
      valueListenable: L10n.lang,
      builder: (context, lang, _) => _app(lang),
    );
  }

  Widget _app(AppLang lang) {
    return MaterialApp.router(
      routerConfig: _router,
      title: 'Panzergefecht',
      locale: lang.locale,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: [for (final l in AppLang.values) l.locale],
      debugShowCheckedModeBanner: false,
      theme: buildGameTheme(),
      // Picking another language redraws every page and overlay in it.
      // Seen from the sofa: everything a good deal larger.
      builder: (context, child) => SwScope(
        tv: onTv,
        child: LanguageRebuild(
          child: onTv
              ? TvFocusFrame(
                  // Not while the round menu or the question to leave are
                  // open: then the remote walks their buttons.
                  holdFocus: () =>
                      (game.phase.value == GamePhase.countdown ||
                          game.phase.value == GamePhase.playing) &&
                      !game.tvMenu.value &&
                      !game.leaveAsked.value,
                  // Up and down walk the menus in reading order, so a swipe
                  // never skips a button that is not straight below. Set in
                  // here, below the text editing keys, so a text field lets go
                  // of them too.
                  child: Shortcuts(
                    shortcuts: const {
                      SingleActivator(LogicalKeyboardKey.arrowDown):
                          NextFocusIntent(),
                      SingleActivator(LogicalKeyboardKey.arrowUp):
                          PreviousFocusIntent(),
                    },
                    child: TvSafeArea(
                      child: FixedScale(
                        scale: tvScaleFor(MediaQuery.sizeOf(context)),
                        child: child!,
                      ),
                    ),
                  ),
                )
              : child!,
        ),
      ),
    );
  }

  Widget _gamePage(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: _gameSwitches,
    builder: (context, _, _) =>
        onTv ? _TvBack(game: game, child: _home()) : _home(),
  );

  Widget _home() {
    final second = _second;
    final view = _view();
    return Scaffold(
      backgroundColor: GameColors.bg,
      body: second == null
          ? view
          : TvSplitView(host: game, second: second, child: view),
    );
  }

  Widget _view() {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        // A click on a button must not take the keyboard from the tank.
        if (game.phase.value != GamePhase.lobby) {
          _reclaimFocus();
        }
        if (event.kind == PointerDeviceKind.touch) {
          game.touchMode.value = true;
          if (!onTv) {
            game.touchOverPad.value = true;
          }
        } else if (event.kind == PointerDeviceKind.mouse) {
          _aimWithMouse(event.localPosition);
          if (event.buttons & kPrimaryMouseButton != 0 && !game.pointerOnHud) {
            game.touch.fire = true;
          }
        }
      },
      onPointerUp: (event) {
        if (event.kind == PointerDeviceKind.mouse) {
          game.touch.fire = false;
        }
      },
      onPointerCancel: (_) => game.touch.fire = false,
      onPointerMove: (event) {
        if (event.kind == PointerDeviceKind.mouse) {
          _aimWithMouse(event.localPosition);
        }
      },
      onPointerHover: (event) => _aimWithMouse(event.localPosition),
      child: ValueListenableBuilder<GamePhase>(
        valueListenable: game.phase,
        builder: (context, phase, child) => MouseRegion(
          cursor: phase == GamePhase.playing
              ? SystemMouseCursors.precise
              : MouseCursor.defer,
          onExit: (_) => game.touch.fire = false,
          child: child,
        ),
        child: GameWidget<TankGame>(
          // A new room brings a new game, which needs a fresh widget.
          key: ObjectKey(game),
          game: game,
          focusNode: _gameFocus,
          autofocus: true,
          // Loading the pilot and joining the room's channel take a moment.
          loadingBuilder: (context) => const LoadingView(),
          overlayBuilderMap: onWatch
              ? {
                  OverlayIds.lobby: (context, game) => WatchLobby(game: game),
                  OverlayIds.countdown: (context, game) =>
                      WatchCountdown(game: game),
                  OverlayIds.hud: (context, game) => WatchHud(game: game),
                  OverlayIds.spectator: (context, game) =>
                      WatchSpectator(game: game),
                  OverlayIds.roundOver: (context, game) =>
                      WatchRoundOver(game: game),
                  OverlayIds.closed: (context, game) => WatchClosed(game: game),
                  OverlayIds.tutorial: (context, game) =>
                      const SizedBox.shrink(),
                }
              : {
                  OverlayIds.lobby: (context, game) => LobbyOverlay(game: game),
                  OverlayIds.countdown: (context, game) =>
                      CountdownOverlay(game: game),
                  // A duel of two on this screen shows the whole field,
                  // with both players' plates.
                  OverlayIds.hud: (context, game) =>
                      ValueListenableBuilder<bool>(
                        valueListenable: game.overview,
                        builder: (context, overview, _) => overview
                            ? DuelOverviewHud(game: game)
                            : TabletScale(child: HudOverlay(game: game)),
                      ),
                  OverlayIds.spectator: (context, game) =>
                      SpectatorOverlay(game: game),
                  OverlayIds.roundOver: (context, game) => game.overview.value
                      ? DuelOverviewResult(game: game)
                      : MenuScale(child: RoundOverOverlay(game: game)),
                  OverlayIds.closed: (context, game) =>
                      MenuScale(child: ClosedOverlay(game: game)),
                  OverlayIds.tutorial: (context, game) =>
                      // On the Apple TV the controls follow the controller
                      // in hand.
                      ListenableBuilder(
                        listenable: Listenable.merge([
                          game.touchMode,
                          TvInput.instance.kind,
                        ]),
                        builder: (context, _) => TutorialOverlay(
                          touch: game.touchMode.value,
                          onClose: game.closeTutorial,
                          onFinish: game.finishTutorial,
                        ),
                      ),
                },
        ),
      ),
    );
  }
}

/// The Menu button of the Siri Remote, and B on a controller, step back
/// through the menus and leave the app only from the start page, as tvOS
/// expects. In a round they do nothing.
class _TvBack extends StatelessWidget {
  const _TvBack({required this.game, required this.child});

  final TankGame game;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !tvBack(game)) {
          unawaited(SystemNavigator.pop());
        }
      },
      child: child,
    );
  }
}

/// A browser that opened a pairing link, as a phone camera without the app
/// does. The browser game never becomes a controller: the page points to
/// the app and leads on to the game.
class ControllerApp extends StatelessWidget {
  const ControllerApp({required this.code, super.key});

  final String code;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLang>(
      valueListenable: L10n.lang,
      builder: (context, lang, _) => MaterialApp(
        title: 'Panzergefecht',
        locale: lang.locale,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: [for (final l in AppLang.values) l.locale],
        debugShowCheckedModeBanner: false,
        theme: buildGameTheme(),
        builder: (context, child) => SwScope(
          tv: onTv,
          child: LanguageRebuild(child: child!),
        ),
        home: ControllerView(
          code: code,
          name: tr('Handy', 'Phone'),
          onClose: leavePadPage,
        ),
      ),
    );
  }
}
