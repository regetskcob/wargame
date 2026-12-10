import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:wargame/src/db/server_status.dart';
import 'package:wargame/src/game/game_mode.dart';
import 'package:wargame/src/game/tank_game.dart';
import 'package:wargame/src/l10n/l10n.dart';
import 'package:wargame/src/net/room.dart';
import 'package:wargame/src/ui/start_page.dart';
import 'package:wargame/src/ui/theme.dart';
import 'package:wargame/src/ui/widgets/leaderboard.dart';

import '../helpers/fakes.dart';

void main() {
  setUp(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await openLocalStore();
    L10n.lang.value = AppLang.de;
  });

  tearDown(() => ServerStatus.available.value = true);

  Future<TankGame> show(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final game = offlineGame()..changeMode();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGameTheme(),
        home: StartPage(game: game),
      ),
    );
    await tester.pump();
    return game;
  }

  /// Past a sheet sliding in or out; the backdrop never settles.
  Future<void> wait(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('the page asks with whom first, not for the way to play', (
    tester,
  ) async {
    await show(tester);
    expect(find.text('Panzerduelle und Verteidigung'), findsOneWidget);
    expect(find.text('Allein'), findsOneWidget);
    expect(find.text('Mit anderen'), findsOneWidget);
    expect(find.text('Stützpunkt halten'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('alone, every way to play opens its waiting room', (
    tester,
  ) async {
    final game = await show(tester);
    await tester.tap(find.text('Allein'));
    await tester.pump();
    expect(find.text('Gefecht'), findsOneWidget);
    expect(find.text('Fahnenraub'), findsOneWidget);
    await tester.tap(find.text('Stützpunkt halten'));
    await tester.pump();
    expect(game.mode.value, GameMode.defense);
    expect(game.choosingMode.value, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('with others the battle is the one against people', (
    tester,
  ) async {
    final game = await show(tester);
    await tester.tap(find.text('Mit anderen'));
    await tester.pump();
    await tester.tap(find.text('Der letzte Panzer gewinnt'));
    await tester.pump();
    expect(game.mode.value, GameMode.multi);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the way back leads to the first question', (tester) async {
    await show(tester);
    await tester.tap(find.text('Allein'));
    await tester.pump();
    await tester.tap(find.text('Zurück'));
    await tester.pump();
    expect(find.text('Mit anderen'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('without the server playing with others says so and stays', (
    tester,
  ) async {
    ServerStatus.available.value = false;
    await show(tester);
    expect(find.text('Gerade nicht verfügbar'), findsOneWidget);
    await tester.tap(find.text('Mit anderen'));
    await tester.pump();
    expect(find.text('Allein'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the ranking opens from the row of signs', (tester) async {
    await show(tester);
    await tester.tap(find.byTooltip('Bestenliste'));
    await wait(tester);
    expect(find.byType(Leaderboard), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
