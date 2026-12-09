// Whole rounds take a few seconds each, many more on a busy machine:
// they get more than the default 30 s before they count as hung.
@Timeout(Duration(minutes: 3))
library;

import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spielwerk/testing.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:wargame/src/app/overlay_ids.dart';
import 'package:wargame/src/game/bot_level.dart';
import 'package:wargame/src/game/components/power_up.dart';
import 'package:wargame/src/game/game_config.dart';
import 'package:wargame/src/game/game_mode.dart';
import 'package:wargame/src/game/game_phase.dart';
import 'package:wargame/src/game/kill_feed.dart';
import 'package:wargame/src/game/tank_game.dart';
import 'package:wargame/src/l10n/l10n.dart';
import 'package:wargame/src/net/room.dart';
import 'package:wargame/src/store/product.dart';
import 'package:wargame/src/store/shop.dart';
import 'package:wargame/src/tv/tv_input.dart';
import 'package:wargame/src/ui/closed_overlay.dart';
import 'package:wargame/src/ui/countdown_overlay.dart';
import 'package:wargame/src/ui/hud_overlay.dart';
import 'package:wargame/src/ui/lobby_overlay.dart';
import 'package:wargame/src/ui/round_over_overlay.dart';
import 'package:wargame/src/ui/spectator_overlay.dart';
import 'package:wargame/src/ui/theme.dart';
import 'package:wargame/src/ui/welcome_view.dart';
import 'package:wargame/src/ui/widgets/tablet_scale.dart';

import '../helpers/fakes.dart';

// Smoke tests for the overlays on top of the game: each one is built from
// a real game in the phase it belongs to, on a desktop and a phone, in
// German and English, and must lay out without an overflow or an error.
// They do not check what the overlays say; that is for focused tests.

/// The overlays of the app, as `GameApp` builds them outside the TV and
/// the watch.
Widget _overlay(String id, TankGame game) => switch (id) {
  OverlayIds.lobby => LobbyOverlay(game: game),
  OverlayIds.countdown => CountdownOverlay(game: game),
  OverlayIds.hud => TabletScale(child: HudOverlay(game: game)),
  OverlayIds.spectator => SpectatorOverlay(game: game),
  OverlayIds.roundOver => MenuScale(child: RoundOverOverlay(game: game)),
  OverlayIds.closed => MenuScale(child: ClosedOverlay(game: game)),
  _ => const SizedBox.shrink(),
};

/// Any seed does; a fixed one makes a failure repeat.
const _seed = 20261010;

const _screens = {
  'desktop': Size(1280, 720),
  'phone': Size(844, 390),
  // Most of the play test's pictures were taken upright.
  'upright': Size(390, 844),
  // Issue 18: the 13" iPad both ways, which scales the menus, and the 11"
  // held sideways.
  'tablet 13 upright': Size(1024, 1366),
  'tablet 13 sideways': Size(1366, 1024),
  'tablet 11 sideways': Size(1194, 834),
};

/// Shows what the game has open right now, as the GameWidget would.
/// With [tv] the pages sit in the television's safe margin and scale, as in
/// `GameApp`.
Future<void> _show(
  WidgetTester tester,
  TankGame game,
  Size size, {
  bool tv = false,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  await tester.pumpWidget(
    ValueListenableBuilder<AppLang>(
      valueListenable: L10n.lang,
      builder: (context, lang, _) => MaterialApp(
        builder: tv
            ? (context, child) => TvSafeArea(
                child: FixedScale(scale: tvScaleFor(size), child: child!),
              )
            : null,
        locale: lang.locale,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: [for (final l in AppLang.values) l.locale],
        theme: buildGameTheme(),
        home: Scaffold(
          backgroundColor: GameColors.bg,
          body: ListenableBuilder(
            listenable: game.phase,
            builder: (context, _) => Stack(
              fit: StackFit.expand,
              children: [
                for (final id in game.overlays.activeOverlays)
                  _overlay(id, game),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  // Long enough for entry animations, short of a repeating one settling.
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Plays [seconds] of the round outside the fake clock of the test, so
/// the round's own timers and tanks loading in run as in the app.
///
/// No tank falls meanwhile: tanks take hits but are patched up to half
/// their armour after each frame. A solo round has a single CPU tank, and
/// now and then the shots sank it within three seconds, which won the
/// round and took the HUD away before the test looked at it. The bots
/// steer with an unseeded random, so a fixed seed alone does not stop it.
Future<void> _play(WidgetTester tester, TankGame game, double seconds) =>
    tester.runAsync(() async {
      const dt = 1 / 30;
      for (var frame = 0; frame < seconds / dt; frame++) {
        game.touch
          ..thrust = true
          ..fire = frame.isEven;
        game.update(dt);
        for (final tank in [?game.myTank, ...game.botTanks.values]) {
          tank.hp = max(tank.hp, tank.stats.maxHp / 2);
        }
        await Future<void>.delayed(Duration.zero);
      }
    });

/// Changes the game outside the fake clock, so timers it starts run as in
/// the app.
Future<void> _act(WidgetTester tester, void Function() change) =>
    tester.runAsync(() async => change());

/// A page of its own, as the router shows it.
Future<void> _page(WidgetTester tester, Widget page, Size size) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildGameTheme(),
      home: Scaffold(backgroundColor: GameColors.bg, body: page),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpWidget(const SizedBox());
}

Future<TankGame> _game(WidgetTester tester, {Shop? shop}) async {
  final game = await tester.runAsync(
    () => loadedGame(net: FakeNet()..othersPresent = true, shop: shop),
  );
  return game!;
}

Future<void> _start(WidgetTester tester, TankGame game, GameMode mode) async {
  await _act(tester, () => _startNow(game, mode));
  await _play(tester, game, 0.2);
}

void _startNow(TankGame game, GameMode mode) {
  game
    ..chooseMode(mode)
    ..fillWithBots.value = true;
  final now = clock.now().millisecondsSinceEpoch;
  game.startRound(
    // The same field, weather and paratrooper waves on every run.
    seed: _seed,
    startedAt: mode == GameMode.defense
        ? now - GameConfig.firstWaveSeconds * 1000
        : now - 1,
  );
}

/// The game's own font instead of the test font, whose square glyphs are
/// far wider: an overflow here is one a player would see.
Future<void> _loadFonts() => loadSpielwerkFonts();

/// The start page for a guest who has not chosen yet, choosing the mode,
/// its settings, then the room of each mode.
Future<void> _everyLobbyPage(
  WidgetTester tester,
  Size size, {
  bool tv = false,
  Shop? shop,
}) async {
  final game = await _game(tester, shop: shop);
  if (shop != null) {
    await tester.runAsync(shop.refresh);
  }
  expect(game.overlays.isActive(OverlayIds.lobby), isTrue);
  game.welcomed.value = false;
  await _show(tester, game, size, tv: tv);
  expect(find.byType(WelcomeView), findsOneWidget);
  game
    ..welcomed.value = true
    ..choosingMode.value = true;
  await _show(tester, game, size, tv: tv);
  game
    ..choosingMode.value = false
    ..configuring.value = true;
  await _show(tester, game, size, tv: tv);
  game.configuring.value = false;
  for (final mode in GameMode.values) {
    game.chooseMode(mode);
    await _show(tester, game, size, tv: tv);
    expect(find.byType(LobbyOverlay), findsOneWidget, reason: '$mode');
  }
  await tester.pumpWidget(const SizedBox());
}

class _OwnsAll implements PurchaseServer {
  @override
  Future<Set<Product>> owned() async => Product.values.toSet();

  @override
  Future<bool> verify(String store, StorePurchase purchase) async => true;
}

void main() {
  setUpAll(_loadFonts);

  setUp(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await openLocalStore();
  });

  tearDown(() => L10n.lang.value = AppLang.de);

  for (final lang in AppLang.values) {
    // The television: 1920 by 1080 in the safe margin, scaled by
    // tvScaleFor, as GameApp does.
    testWidgets('every page of the waiting room lays out on a television '
        '(${lang.code})', (tester) async {
      L10n.lang.value = lang;
      onAndroidTvForTesting = true;
      addTearDown(() => onAndroidTvForTesting = false);
      addTearDown(tester.view.reset);
      await _everyLobbyPage(tester, const Size(1920, 1080), tv: true);
    });
  }

  for (final mode in [GameMode.solo, GameMode.defense, GameMode.flag]) {
    testWidgets('the HUD of ${mode.name} lays out in the safe margin of a '
        'television', (tester) async {
      onAndroidTvForTesting = true;
      addTearDown(() => onAndroidTvForTesting = false);
      addTearDown(tester.view.reset);
      final game = await _game(tester);
      await _start(tester, game, mode);
      game.touchMode.value = false;
      await _show(tester, game, const Size(1920, 1080), tv: true);
      await _play(tester, game, 3);
      await _show(tester, game, const Size(1920, 1080), tv: true);
      expect(find.byType(HudOverlay), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final lang in AppLang.values) {
    for (final MapEntry(key: screen, value: size) in _screens.entries) {
      final where = '${lang.code}, $screen';

      testWidgets('every page of the waiting room lays out ($where)', (
        tester,
      ) async {
        L10n.lang.value = lang;
        addTearDown(tester.view.reset);
        await _everyLobbyPage(tester, size);
      });

      testWidgets('the waiting room lays out with both packs ($where)', (
        tester,
      ) async {
        L10n.lang.value = lang;
        addTearDown(tester.view.reset);
        await _everyLobbyPage(
          tester,
          size,
          shop: Shop.closed(server: _OwnsAll(), signedIn: () => true),
        );
      });

      testWidgets('the countdown lays out ($where)', (tester) async {
        L10n.lang.value = lang;
        addTearDown(tester.view.reset);
        final game = await _game(tester);
        await _act(
          tester,
          () => game
            ..chooseMode(GameMode.solo)
            ..startRound(),
        );
        expect(game.phase.value, GamePhase.countdown);
        await _show(tester, game, size);
        expect(find.byType(CountdownOverlay), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      });

      for (final mode in [GameMode.solo, GameMode.defense, GameMode.flag]) {
        testWidgets('the HUD of ${mode.name} and what follows a death lay '
            'out ($where)', (tester) async {
          L10n.lang.value = lang;
          addTearDown(tester.view.reset);
          final game = await _game(tester);
          await _start(tester, game, mode);
          expect(game.phase.value, GamePhase.playing);
          await _show(tester, game, size);
          expect(find.byType(HudOverlay), findsOneWidget);
          await _play(tester, game, 3);
          // A full inventory, with touch controls and with keyboard and
          // mouse.
          for (final type in PowerUpType.values.take(4)) {
            game.inventory.add(type);
          }
          for (final touch in [true, false]) {
            game.touchMode.value = touch;
            await _show(tester, game, size);
            expect(find.byType(HudOverlay), findsOneWidget, reason: '$touch');
          }

          // A battle goes on without this player, defense and flag bring
          // the tank back after a while.
          await _act(tester, () => game.onLocalDeath(null));
          await _show(tester, game, size);
          if (game.phase.value == GamePhase.spectating) {
            expect(find.byType(SpectatorOverlay), findsOneWidget);
            await _act(tester, game.leaveRound);
            await _show(tester, game, size);
          }
          await tester.pumpWidget(const SizedBox());
        });
      }

      testWidgets('a full kill feed fits into the keyboard HUD ($where)', (
        tester,
      ) async {
        L10n.lang.value = lang;
        addTearDown(tester.view.reset);
        final game = await _game(tester);
        await _act(tester, () => game.botLevel.value = BotLevel.hard);
        await _start(tester, game, GameMode.flag);
        game
          ..touchMode.value = false
          // The feed keeps six lines, see _recordKill.
          ..killFeed.value = [
            for (var i = 0; i < 6; i++)
              KillEntry(
                victim: 'PANZER $i',
                victimTeam: 1 + i % 2,
                killer: 'PANZER ${i + 1}',
                killerTeam: 2 - i % 2,
                byMe: i == 0,
                meDied: false,
                at: clock.now(),
              ),
          ];
        await _show(tester, game, size);
        expect(find.byType(HudOverlay), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('the defense decision, the extension and the question to '
          'leave lay out ($where)', (tester) async {
        L10n.lang.value = lang;
        addTearDown(tester.view.reset);
        final game = await _game(tester);
        await _start(tester, game, GameMode.defense);
        game.touchMode.value = screen != 'desktop';
        final now = clock.now().millisecondsSinceEpoch;
        await _act(
          tester,
          () => game.publishDefense(
            game.defense.value!.copyWith(
              wave: GameConfig.defenseWaves,
              nextWaveAt: now + 20000,
            ),
          ),
        );
        expect(game.defense.value!.deciding, isTrue);
        await _show(tester, game, size);
        expect(find.byType(HudOverlay), findsOneWidget);
        await _act(tester, game.extendDefense);
        await _act(
          tester,
          () => game.publishDefense(
            game.defense.value!.copyWith(wave: 10, nextWaveAt: 0),
          ),
        );
        game.leaveAsked.value = true;
        await _show(tester, game, size);
        expect(find.byType(HudOverlay), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('the end of a battle lays out ($where)', (tester) async {
        L10n.lang.value = lang;
        addTearDown(tester.view.reset);
        final game = await _game(tester);
        // Alone and without CPU tanks a battle ends with this tank.
        await _act(tester, () {
          game
            ..fillWithBots.value = false
            ..chooseMode(GameMode.multi)
            ..startRound(startedAt: clock.now().millisecondsSinceEpoch - 1);
        });
        await _play(tester, game, 0.5);
        await _act(tester, () => game.onLocalDeath(null));
        await _play(tester, game, 0.5);
        expect(game.phase.value, GamePhase.roundOver);
        await _show(tester, game, size);
        expect(find.byType(RoundOverOverlay), findsOneWidget);
        // New game, back and replay in one width, not three.
        final widths = find
            .descendant(
              of: find.byType(RoundOverOverlay),
              matching: find.byWidgetPredicate(
                (w) => w is FilledButton || w is OutlinedButton,
              ),
            )
            .evaluate()
            .map((e) => (e.renderObject! as RenderBox).size.width.round())
            .toSet();
        expect(widths, hasLength(1), reason: '$widths');
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('a closed room lays out ($where)', (tester) async {
        L10n.lang.value = lang;
        addTearDown(tester.view.reset);
        final game = await _game(tester);
        await _page(tester, ClosedOverlay(game: game), size);
      });
    }
  }
}
