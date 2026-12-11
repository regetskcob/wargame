// Draws the review screenshot of the in-app purchase „Kommandeur“: the
// purchase section of the account page as the app shows it, with the price
// a store would report, on an iPhone 6.9" canvas (1320 x 2868), German and
// English, into store/ios/review/.
//
// Not part of the test suite (tag `media`, skipped by default):
//   flutter test tool/store/iap_review_test.dart --run-skipped --tags media
@Tags(['media'])
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/l10n/l10n.dart';
import 'package:wargame/src/store/product.dart';
import 'package:wargame/src/store/shop.dart';
import 'package:wargame/src/ui/theme.dart';
import 'package:wargame/src/ui/widgets/supporter_section.dart';

import '../../test/helpers/fakes.dart';

class _Store implements StoreGateway {
  _Store(this.price);

  final String price;

  @override
  String get store => 'app_store';

  @override
  Future<bool> available() async => true;

  @override
  Future<List<Offer>> offers(Set<Product> products) async => [
    for (final product in products) Offer(product: product, price: price),
  ];

  @override
  Future<void> buy(Product product) async {}

  @override
  Future<void> restore() async {}

  @override
  Stream<List<StorePurchase>> get purchases => const Stream.empty();

  @override
  Future<void> finish(StorePurchase purchase) async {}
}

Future<void> _loadFonts() async {
  const fonts = {
    'packages/horizont/MonaSans': [
      'MonaSans-Regular.ttf',
      'MonaSans-Medium.ttf',
      'MonaSans-SemiBold.ttf',
    ],
    'packages/horizont/MonaSansDisplayExpanded': [
      'MonaSansDisplayExpanded-Bold.ttf',
      'MonaSansDisplayExpanded-Black.ttf',
    ],
    'packages/horizont/MonaspaceArgon': [
      'MonaspaceArgon-Regular.otf',
      'MonaspaceArgon-SemiBold.otf',
    ],
    'packages/horizont/MaterialSymbolsSharp': ['MaterialSymbolsSharp-300.ttf'],
  };
  for (final MapEntry(:key, :value) in fonts.entries) {
    final loader = FontLoader(key);
    for (final file in value) {
      loader.addFont(rootBundle.load('packages/horizont/fonts/$file'));
    }
    await loader.load();
  }
}

void main() {
  for (final (lang, price, file) in [
    (AppLang.de, '4,99 €', 'kommandeur_de.png'),
    (AppLang.en, '€4.99', 'kommandeur_en.png'),
  ]) {
    testWidgets('review screenshot $file', (tester) async {
      await tester.runAsync(_loadFonts);
      L10n.lang.value = lang;
      tester.view
        ..physicalSize = const Size(1320, 2868)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final shop = Shop(gateway: _Store(price), owned: MemoryOwnedStore());
      await tester.runAsync(shop.start);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildGameTheme(),
            home: Scaffold(
              appBar: AppBar(title: Text(tr('Konto', 'Account'))),
              body: ListView(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                children: [SupporterSection(shop: shop)],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 3);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('store/ios/review/$file')
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}
