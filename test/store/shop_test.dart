import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/ui/theme.dart';
import 'package:wargame/src/store/product.dart';
import 'package:wargame/src/store/shop.dart';
import 'package:wargame/src/ui/widgets/supporter_section.dart';

import '../helpers/fakes.dart';

class _Store implements StoreGateway {
  final updates = StreamController<List<StorePurchase>>.broadcast();
  final bought = <Product>[];
  final finished = <StorePurchase>[];
  var restored = 0;
  var open = true;

  var name = 'app_store';

  @override
  String get store => name;

  @override
  Future<bool> available() async => open;

  @override
  Future<List<Offer>> offers(Set<Product> products) async => [
    for (final product in products) Offer(product: product, price: '4,99 €'),
  ];

  @override
  Future<void> buy(Product product) async => bought.add(product);

  @override
  Future<void> restore() async => restored++;

  @override
  Stream<List<StorePurchase>> get purchases => updates.stream;

  @override
  Future<void> finish(StorePurchase purchase) async => finished.add(purchase);
}

StorePurchase _purchase({
  bool pending = false,
  bool canceled = false,
  bool restored = false,
}) => StorePurchase(
  product: Product.commander,
  transactionId: '2000000123',
  pending: pending,
  canceled: canceled,
  restored: restored,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Store store;
  late MemoryOwnedStore device;
  Shop shop() => Shop(gateway: store, owned: device);

  setUp(() {
    store = _Store();
    device = MemoryOwnedStore();
  });

  Future<void> deliver(StorePurchase purchase) async {
    store.updates.add([purchase]);
    await pumpEventQueue();
  }

  test(
    'opens with the store\'s offer and reads what the device bought',
    () async {
      device.owned = {Product.commander};
      final s = shop();
      await s.start();
      expect(s.open.value, isTrue);
      expect(s.offers.value.map((o) => o.price), ['4,99 €']);
      expect(s.owns(Product.commander), isTrue);
    },
  );

  test('a closed shop sells nothing but still knows what was bought', () async {
    final s = Shop.closed(owned: MemoryOwnedStore({Product.commander}));
    await s.start();
    expect(s.open.value, isFalse);
    expect(s.owns(Product.commander), isTrue);
  });

  test('no store on the device keeps the shop shut', () async {
    store.open = false;
    final s = shop();
    await s.start();
    expect(s.open.value, isFalse);
  });

  test('a purchase counts, is remembered on the device and finished', () async {
    final s = shop();
    await s.start();
    await s.buy(Product.commander);
    expect(s.busy.value, isTrue);
    await deliver(_purchase());
    expect(s.owns(Product.commander), isTrue);
    expect(device.owned, {Product.commander});
    expect(store.finished, hasLength(1));
    expect(s.busy.value, isFalse);
    expect(s.message.value, contains('Danke'));
  });

  test('restoring brings the purchase back', () async {
    final s = shop();
    await s.start();
    await s.restore();
    expect(store.restored, 1);
    await deliver(_purchase(restored: true));
    expect(s.owns(Product.commander), isTrue);
    expect(s.message.value, contains('wiederhergestellt'));
  });

  test(
    'one tap on restore answers once, a later restore stays quiet',
    () async {
      final s = shop();
      await s.start();
      await s.restore();
      await deliver(_purchase(restored: true));
      s.message.value = null;
      await deliver(_purchase(restored: true));
      expect(s.message.value, isNull);
    },
  );

  test('Play is asked once and quietly at launch', () async {
    store.name = 'play';
    final s = shop();
    await s.start();
    expect(store.restored, 1);
    await deliver(_purchase(restored: true));
    expect(s.owns(Product.commander), isTrue);
    expect(s.message.value, isNull);
  });

  test(
    'a buy after a quiet launch with nothing to restore still thanks',
    () async {
      store.name = 'play';
      final s = shop();
      await s.start();
      await s.buy(Product.commander);
      await deliver(_purchase());
      expect(s.message.value, contains('Danke'));
    },
  );

  test('the App Store is not asked at launch', () async {
    final s = shop();
    await s.start();
    expect(store.restored, 0);
  });

  test('cancelled says nothing, pending waits', () async {
    final s = shop();
    await s.start();
    await deliver(_purchase(canceled: true));
    expect(s.message.value, isNull);
    expect(store.finished, hasLength(1));
    await deliver(_purchase(pending: true));
    expect(s.message.value, isNotNull);
    expect(s.owns(Product.commander), isFalse);
  });

  group('section', () {
    Future<void> pump(WidgetTester tester, Shop s) => tester.pumpWidget(
      MaterialApp(
        theme: buildGameTheme(),
        home: Scaffold(body: SupporterSection(shop: s)),
      ),
    );

    testWidgets('buys with one tap, without an account', (tester) async {
      final s = shop();
      await s.start();
      await pump(tester, s);
      expect(find.textContaining('4,99 €'), findsOneWidget);
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(store.bought, [Product.commander]);
    });

    testWidgets('after buying it thanks and offers no second purchase', (
      tester,
    ) async {
      device.owned = {Product.commander};
      final s = shop();
      await s.start();
      await pump(tester, s);
      expect(find.byType(FilledButton), findsNothing);
      expect(find.textContaining('Danke'), findsOneWidget);
      expect(find.byType(OutlinedButton), findsOneWidget);
    });
  });
}
