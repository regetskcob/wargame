import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/store/product.dart';
import 'package:wargame/src/store/shop.dart';
import 'package:wargame/src/ui/theme.dart';
import 'package:wargame/src/ui/widgets/commander_status_box.dart';

import '../../helpers/fakes.dart';

void main() {
  Future<void> pump(WidgetTester tester, Shop shop) => tester.pumpWidget(
    MaterialApp(
      theme: buildGameTheme(),
      home: Scaffold(body: CommanderStatusBox(shop: shop)),
    ),
  );

  testWidgets('offers the full version with its price, buys and restores', (
    tester,
  ) async {
    final store = FakeStoreGateway();
    final shop = Shop(gateway: store, owned: MemoryOwnedStore());
    await tester.runAsync(shop.start);
    await pump(tester, shop);
    expect(find.text('Vollversion'), findsOneWidget);
    await tester.tap(find.textContaining('wiederherstellen'));
    await tester.pump();
    expect(store.restored, 1);
    await tester.tap(find.textContaining('4,99 €'));
    await tester.pump();
    expect(store.bought, [Product.commander]);
  });

  testWidgets('says the full version is unlocked for an owner', (tester) async {
    final shop = Shop(
      gateway: FakeStoreGateway(),
      owned: MemoryOwnedStore({Product.commander}),
    );
    await tester.runAsync(shop.start);
    await pump(tester, shop);
    expect(find.textContaining('freigeschaltet'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('stays away where the device cannot buy', (tester) async {
    final shop = Shop.closed(owned: MemoryOwnedStore());
    await tester.runAsync(shop.start);
    await pump(tester, shop);
    expect(find.text('Vollversion'), findsNothing);
  });
}
