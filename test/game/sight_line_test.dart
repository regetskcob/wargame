import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:wargame/src/game/tank_game.dart';

import '../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // An upright phone in logical pixels, as the iPhone 18 Pro has it.
  final phone = Vector2(402, 874);

  test('with nothing over the field the tank stays in the middle', () async {
    final game = await loadedGame();
    game
      ..onGameResize(phone)
      ..touchMode.value = true;
    expect(game.sightLine(), 0.5);
  });

  test(
    'the open build panel moves the tank below it, above the sticks',
    () async {
      final game = await loadedGame();
      game
        ..onGameResize(phone)
        ..touchMode.value = true
        ..setCover('panel', const Rect.fromLTRB(145, 61, 393, 340));
      final y = game.sightLine() * phone.y;
      expect(y, greaterThan(340 + 24));
      expect(y, lessThan(phone.y - 220));
    },
  );

  test('the countdown card moves the tank out from under it', () async {
    final game = await loadedGame();
    game
      ..onGameResize(phone)
      ..touchMode.value = true
      ..setCover('countdown', const Rect.fromLTRB(59, 217, 343, 432));
    final y = game.sightLine() * phone.y;
    expect(y < 217 || y > 432, isTrue, reason: 'at $y');
  });

  test('a menu at the side leaves the middle alone', () async {
    final game = await loadedGame();
    game
      ..onGameResize(phone)
      ..touchMode.value = true
      ..setCover('side', const Rect.fromLTRB(335, 56, 402, 780));
    expect(game.sightLine(), 0.5);
  });

  test('a cover taken back lets the tank return to the middle', () async {
    final game = await loadedGame();
    game
      ..onGameResize(phone)
      ..setCover('panel', const Rect.fromLTRB(145, 61, 393, 340))
      ..setCover('panel', null);
    expect(game.sightLine(), 0.5);
  });
}
