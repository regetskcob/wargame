import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/net/payloads/round_start_payload.dart';
import 'package:wargame/src/store/commander_offer.dart';
import 'package:wargame/src/store/product.dart';
import 'package:wargame/src/store/shop.dart';
import 'package:wargame/src/ui/theme.dart';
import 'package:wargame/src/ui/widgets/commander_offer_card.dart';

import '../helpers/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the offer after the first won round', () {
    late MemoryOfferMemory memory;
    late CommanderOffer offer;

    setUp(() async {
      memory = MemoryOfferMemory();
      offer = CommanderOffer(memory: memory);
      await offer.load();
    });

    test('shows once and is remembered', () async {
      offer.roundWon(owned: false, canSell: true);
      expect(offer.visible.value, isTrue);
      await pumpEventQueue();
      expect(memory.shown, isTrue);
      offer
        ..close()
        ..roundWon(owned: false, canSell: true);
      expect(offer.visible.value, isFalse);
    });

    test('a device that saw it never sees it again', () async {
      final again = CommanderOffer(memory: MemoryOfferMemory(shown: true));
      await again.load();
      again.roundWon(owned: false, canSell: true);
      expect(again.visible.value, isFalse);
    });

    test('nothing before the device knows whether it was shown', () {
      final fresh = CommanderOffer(memory: MemoryOfferMemory())
        ..roundWon(owned: false, canSell: true);
      expect(fresh.visible.value, isFalse);
    });

    test('nothing for an owner', () {
      offer.roundWon(owned: true, canSell: true);
      expect(offer.visible.value, isFalse);
      expect(memory.shown, isFalse);
    });

    test('nothing where the device cannot buy, and it waits for the next '
        'win', () {
      offer.roundWon(owned: false, canSell: false);
      expect(offer.visible.value, isFalse);
      expect(memory.shown, isFalse);
      offer.roundWon(owned: false, canSell: true);
      expect(offer.visible.value, isTrue);
    });
  });

  group('who wished the sky travels in the round start', () {
    test('as the pilot id, and back', () {
      const payload = RoundStartPayload(
        seed: 1,
        startedAt: 2,
        participants: ['host'],
        skyBy: 'host',
      );
      expect(payload.toJson()['sky'], 'host');
      expect(RoundStartPayload.fromJson(payload.toJson()).skyBy, 'host');
    });

    test('not at all for a sky by chance, as older clients send it', () {
      const payload = RoundStartPayload(
        seed: 1,
        startedAt: 2,
        participants: ['host'],
      );
      expect(payload.toJson().containsKey('sky'), isFalse);
      expect(RoundStartPayload.fromJson(payload.toJson()).skyBy, isNull);
    });

    test('nonsense is dropped', () {
      for (final sky in <Object>['', 'x' * 65, 7, true]) {
        final json = {
          'seed': 1,
          'startedAt': 2,
          'participants': ['host'],
          'sky': sky,
        };
        expect(RoundStartPayload.fromJson(json).skyBy, isNull);
      }
    });
  });

  group('the card on the end screen', () {
    late FakeStoreGateway store;
    late Shop shop;
    late CommanderOffer offer;

    setUp(() async {
      store = FakeStoreGateway();
      shop = Shop(gateway: store, owned: MemoryOwnedStore());
      await shop.start();
      offer = CommanderOffer(memory: MemoryOfferMemory());
      await offer.load();
      offer.roundWon(owned: false, canSell: true);
    });

    Future<void> pump(WidgetTester tester) => tester.pumpWidget(
      MaterialApp(
        theme: buildGameTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: CommanderOfferCard(offer: offer, shop: shop),
          ),
        ),
      ),
    );

    testWidgets('names the pack and the store price, and buys', (tester) async {
      await pump(tester);
      expect(find.text(Product.commander.title), findsOneWidget);
      await tester.tap(find.textContaining('4,99 €'));
      await tester.pump();
      expect(store.bought, [Product.commander]);
    });

    testWidgets('restores', (tester) async {
      await pump(tester);
      await tester.tap(find.textContaining('wiederherstellen'));
      await tester.pump();
      expect(store.restored, 1);
    });

    testWidgets('goes away with later', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Später'));
      await tester.pump();
      expect(offer.visible.value, isFalse);
      expect(find.text(Product.commander.title), findsNothing);
    });
  });
}
