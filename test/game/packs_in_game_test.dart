import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/game/game_config.dart';
import 'package:wargame/src/game/game_mode.dart';
import 'package:wargame/src/game/game_phase.dart';
import 'package:wargame/src/game/tank_game.dart';
import 'package:wargame/src/game/weather.dart';
import 'package:wargame/src/net/payloads/lobby_presence.dart';
import 'package:wargame/src/net/payloads/round_start_payload.dart';
import 'package:wargame/src/store/product.dart';
import 'package:wargame/src/store/shop.dart';

import '../helpers/fakes.dart';

Future<TankGame> _game(Set<Product> owns) async {
  final shop = Shop.closed(owned: MemoryOwnedStore(owns));
  final game = await loadedGame(shop: shop);
  await shop.start();
  return game;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('without purchases nobody owns anything', () async {
    final game = await loadedGame();
    expect(game.shop, isNull);
    expect(game.owns(Product.commander), isFalse);
    game.chooseSupporterPaint(1);
    expect(game.supporterPaint.value, isNull);
  });

  test('the commander sets the opening sky of a round', () async {
    final game = await _game({Product.commander});
    game
      ..skyWish.value = const SkyWish(sky: Sky.fog, night: true)
      ..chooseMode(GameMode.solo)
      ..startRound();
    final seed = game.round!.seed;
    expect(Conditions.forSeed(seed).sky, Sky.fog);
    expect(Conditions.nightAt(seed, 0), isTrue);
  });

  test('a wish without the purchase changes nothing', () async {
    final game = await _game({});
    game
      ..skyWish.value = const SkyWish(sky: Sky.fog, night: true)
      ..chooseMode(GameMode.solo)
      ..startRound();
    // The gentle first round, as for everybody.
    expect(Conditions.forSeed(game.round!.seed).sky, Sky.clear);
  });

  test(
    'the supporter drives an exclusive paint and carries the mark',
    () async {
      final game = await _game({Product.commander});
      game
        ..chooseMode(GameMode.solo)
        ..chooseSupporterPaint(2);
      expect(game.supporterPaint.value, 2);
      expect(
        game.lobbyColorOf(game.myId, game.myColorIndex),
        GameConfig.supporterColors[2],
      );
      game.startRound();
      await game.ready();
      game.update(4);
      final tank = game.myTank!;
      expect(tank.tankColor, GameConfig.supporterColors[2]);
      expect(tank.emblem, isTrue);
    },
  );

  test('with others in the room the paint stays at home', () async {
    final game = await _game({Product.commander});
    game
      ..chooseMode(GameMode.solo)
      ..chooseSupporterPaint(2)
      ..chooseMode(GameMode.multi);
    expect(
      game.lobbyColorOf(game.myId, game.myColorIndex),
      isNot(GameConfig.supporterColors[2]),
    );
  });

  test('losing the pack loses the paint', () async {
    final game = await _game({});
    game
      ..chooseMode(GameMode.solo)
      ..supporterPaint.value = 2;
    expect(
      game.lobbyColorOf(game.myId, game.myColorIndex),
      GameConfig.colorOf(game.myColorIndex),
    );
  });

  group('the sky credit', () {
    test('the commander who wished the sky is named', () async {
      final game = await _game({Product.commander});
      game
        ..skyWish.value = const SkyWish(sky: Sky.fog)
        ..chooseMode(GameMode.solo)
        ..startRound();
      expect(game.skyCredit.value, game.myName);
    });

    test('a sky by chance names nobody', () async {
      final game = await _game({Product.commander});
      game
        ..chooseMode(GameMode.solo)
        ..startRound();
      expect(game.skyCredit.value, isNull);
    });

    test('a wish without the pack names nobody', () async {
      final game = await _game({});
      game
        ..skyWish.value = const SkyWish(sky: Sky.fog)
        ..chooseMode(GameMode.solo)
        ..startRound();
      expect(game.skyCredit.value, isNull);
    });

    LobbyPresence host({required bool star}) => LobbyPresence(
      id: 'host',
      name: 'Bussard',
      colorIndex: 0,
      phase: GamePhase.lobby.name,
      host: true,
      owner: true,
      star: star,
    );

    RoundStartPayload start({String? skyBy}) => RoundStartPayload(
      seed: 4242,
      startedAt: clock.now().millisecondsSinceEpoch + 3000,
      participants: const ['host', 'me'],
      skyBy: skyBy,
    );

    test('a guest without the pack sees whose sky it is', () async {
      final game = await loadedGame();
      game.net.onRosterChanged?.call([host(star: true)]);
      game.net.onRoundStart?.call(start(skyBy: 'host'));
      expect(game.round, isNotNull);
      expect(game.skyCredit.value, 'Bussard');
    });

    test('nobody is credited without the star in their own presence', () async {
      final game = await loadedGame();
      game.net.onRosterChanged?.call([host(star: false)]);
      game.net.onRoundStart?.call(start(skyBy: 'host'));
      expect(game.round, isNotNull);
      expect(game.skyCredit.value, isNull);
    });
  });

  group('the offer after the first won round', () {
    Future<TankGame> selling(
      MemoryOfferMemory memory, {
      Set<Product> owns = const {},
    }) async {
      final shop = Shop(
        gateway: FakeStoreGateway(),
        owned: MemoryOwnedStore(owns),
      );
      final game = await loadedGame(shop: shop, offerMemory: memory);
      await shop.start();
      await game.commanderOffer.load();
      return game;
    }

    Future<void> winSolo(TankGame game) async {
      game
        ..chooseMode(GameMode.solo)
        ..startRound(startedAt: clock.now().millisecondsSinceEpoch - 1);
      await game.ready();
      game.update(1 / 60);
      for (final bot in game.botTanks.values.toList()) {
        game.onBotDeath(bot, game.myId);
      }
      game.update(1 / 60);
      expect(game.outcome.value, RoundOutcome.won);
    }

    test('comes up once, on the end screen of the first win', () async {
      final memory = MemoryOfferMemory();
      final game = await selling(memory);
      expect(game.commanderOffer.visible.value, isFalse);
      await winSolo(game);
      expect(game.phase.value, GamePhase.roundOver);
      expect(game.commanderOffer.visible.value, isTrue);
      expect(memory.shown, isTrue);
      game.backToLobby();
      expect(game.commanderOffer.visible.value, isFalse);

      final later = await selling(memory);
      await winSolo(later);
      expect(later.commanderOffer.visible.value, isFalse);
    });

    test('not for an owner', () async {
      final game = await selling(
        MemoryOfferMemory(),
        owns: {Product.commander},
      );
      await winSolo(game);
      expect(game.commanderOffer.visible.value, isFalse);
    });

    test('not in a build with purchases off', () async {
      final memory = MemoryOfferMemory();
      final game = await loadedGame(offerMemory: memory);
      await winSolo(game);
      expect(game.commanderOffer.visible.value, isFalse);
      expect(memory.shown, isFalse);
    });
  });
}
