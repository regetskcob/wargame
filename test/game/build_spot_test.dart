import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/game/defense/tower.dart';
import 'package:wargame/src/game/game_config.dart';
import 'package:wargame/src/game/game_mode.dart';
import 'package:wargame/src/game/tank_game.dart';

import '../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the build list knows a spot is taken before the tap', () async {
    final game = await loadedGame(net: FakeNet()..othersPresent = true);
    game
      ..update(0)
      ..chooseMode(GameMode.defense)
      ..startRound(
        startedAt:
            clock.now().millisecondsSinceEpoch -
            GameConfig.firstWaveSeconds * 1000,
      )
      ..update(0)
      ..credits.value = 1000;
    final tank = game.myTank!;
    final map = game.defenseMap!;
    // Off the road, by the base: a free spot for a gun.
    final free = map.spawnFor(0, 1);
    tank.position.setFrom(free);
    game.update(1 / 30);
    expect(game.buildSpot.value.$1, isNull);

    game.buildTower(TowerKind.cannon);
    expect(game.towers, isNotEmpty);
    // A step aside, still too close to the gun just built.
    tank.position.setFrom(free + (map.base - free).normalized() * -10);
    game.update(1 / 30);
    expect(game.buildSpot.value.$1, isNotNull);
  });
}
