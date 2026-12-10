import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:wargame/src/db/server_status.dart';
import 'package:wargame/src/game/game_mode.dart';
import 'package:wargame/src/game/tank_game.dart';
import 'package:wargame/src/l10n/l10n.dart';
import 'package:wargame/src/net/room.dart';
import 'package:wargame/src/ui/lobby_overlay.dart';
import 'package:wargame/src/ui/theme.dart';
import 'package:wargame/src/ui/widgets/room_invite.dart';

import '../helpers/fakes.dart';

void main() {
  setUp(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await openLocalStore();
    L10n.lang.value = AppLang.de;
  });

  tearDown(() {
    ServerStatus.available.value = true;
    debugDefaultTargetPlatformOverride = null;
  });

  Future<TankGame> show(WidgetTester tester, GameMode mode) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final game = (await tester.runAsync(loadedGame))!
      ..welcomed.value = true
      ..chooseMode(mode);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGameTheme(),
        home: Scaffold(body: LobbyOverlay(game: game)),
      ),
    );
    await tester.pump();
    return game;
  }

  Future<void> next(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Weiter'));
    await tester.tap(find.text('Weiter'));
    await tester.pump();
  }

  testWidgets('the first step asks with whom and in which teams', (
    tester,
  ) async {
    final game = await show(tester, GameMode.solo);
    expect(find.text('Allein'), findsOneWidget);
    await tester.tap(find.text('Mit anderen'));
    await tester.pump();
    expect(game.mode.value, GameMode.multi);
    // The answer stays on the step: the teams follow below it.
    expect(game.setupStep.value, 0);
    expect(find.text('Mit CPU auffüllen'), findsOneWidget);
    await tester.ensureVisible(find.text('Teams'));
    await tester.tap(find.text('Teams'));
    await tester.pump();
    // Among people only the room decides the size of the teams.
    expect(find.text('Teamgröße'), findsNothing);
    await tester.tap(find.text('Mit CPU auffüllen'));
    await tester.pump();
    await tester.ensureVisible(find.text('4 gegen 4'));
    await tester.tap(find.text('4 gegen 4'));
    await tester.pump();
    expect(game.teamSize.value, 4);
    expect(find.text('Deine Seite'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('mission and terrain share the second step', (tester) async {
    await show(tester, GameMode.flag);
    await next(tester);
    expect(find.text('Schwierigkeit'), findsOneWidget);
    expect(find.text('Gefechtsplatz'), findsOneWidget);
    // Who fights whom was asked before.
    expect(find.text('Teamgröße'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('alone the setup ends at the tank, without a room', (
    tester,
  ) async {
    final game = await show(tester, GameMode.defense);
    await next(tester);
    await next(tester);
    expect(game.setupStep.value, 2);
    expect(find.text('Starten'), findsOneWidget);
    expect(find.text('Raum'), findsNothing);
    expect(find.byType(RoomInvite), findsNothing);
    // The left button leads back a step: there is no room to close.
    await tester.ensureVisible(find.text('Zurück'));
    await tester.tap(find.text('Zurück'));
    await tester.pump();
    expect(game.setupStep.value, 1);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('with others the room is the last step, with the invitation', (
    tester,
  ) async {
    final game = await show(tester, GameMode.flag);
    await tester.tap(find.text('Mit anderen'));
    await tester.pump();
    expect(game.playAlone.value, isFalse);
    // The bar jumps to any step.
    await tester.tap(find.text('Raum'));
    await tester.pump();
    expect(find.byType(RoomInvite), findsOneWidget);
    expect(find.text('Starten'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('without the server only alone can be picked', (tester) async {
    ServerStatus.available.value = false;
    final game = await show(tester, GameMode.solo);
    expect(find.text('Gerade nicht verfügbar'), findsOneWidget);
    await tester.tap(find.text('Mit anderen'));
    await tester.pump();
    expect(game.mode.value, GameMode.solo);
    expect(game.setupStep.value, 0);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('the first step leads back to the start page', (tester) async {
    final game = await show(tester, GameMode.solo);
    await tester.tap(find.text('Zurück'));
    await tester.pump();
    expect(game.choosingMode.value, isTrue);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });
}
