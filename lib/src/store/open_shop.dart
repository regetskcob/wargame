import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/env.dart';
import '../tv/tv_input.dart';
import '../watch/watch_support.dart';
import 'product.dart';
import 'shop.dart';
import 'store_gateway.dart';

/// The shop for this build and device, or null while purchases are off
/// (`PURCHASES`, see docs/purchases.md) and where there is no store: the
/// web, the watch and the TV. A purchase counts only on the platform it
/// was bought on, so those stay without.
Shop? openShop() {
  if (!Env.purchases) {
    return null;
  }
  final storeHere =
      !kIsWeb &&
      !onWatch &&
      !onTv &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.android);
  if (!storeHere) {
    return null;
  }
  return Shop(gateway: PluginStoreGateway(), owned: PrefsOwnedStore());
}

/// [OwnedStore] in the shared preferences of the device. The store is the
/// proof: Apple sends open purchases at launch, Play is asked once, and
/// "Restore purchases" brings them back after a new install.
class PrefsOwnedStore implements OwnedStore {
  static const _key = 'owned_products';

  @override
  Future<Set<Product>> load() async {
    try {
      final keys = await SharedPreferencesAsync().getStringList(_key);
      return {for (final key in keys ?? const <String>[]) ?Product.byKey(key)};
    } on Object {
      return const {};
    }
  }

  @override
  Future<void> save(Set<Product> owned) async {
    try {
      await SharedPreferencesAsync().setStringList(_key, [
        for (final product in owned) product.key,
      ]);
    } on Object {
      // Counted for this run; the store reports it again next time.
    }
  }
}
