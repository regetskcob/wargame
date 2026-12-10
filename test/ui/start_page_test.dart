import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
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

  testWidgets('the page holds the quick start and the three games', (
    tester,
  ) async {
    await show(tester);
    expect(find.text('Panzerduelle und Verteidigung'), findsOneWidget);
    expect(find.text('Gefecht'), findsOneWidget);
    expect(find.text('Verteidigung'), findsOneWidget);
    expect(find.text('Fahnenraub'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a game opens its setup at the first step', (tester) async {
    final game = await show(tester);
    game.setupStep.value = 3;
    await tester.tap(find.text('Stützpunkt gegen Wellen halten'));
    await tester.pump();
    expect(game.mode.value, GameMode.defense);
    expect(game.choosingMode.value, isFalse);
    expect(game.setupStep.value, 0);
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
