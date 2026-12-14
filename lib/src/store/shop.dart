import 'dart:async';

import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart';
import 'product.dart';

/// A product as the store offers it, with the price in the buyer's
/// currency.
class Offer {
  const Offer({required this.product, required this.price});

  final Product product;
  final String price;
}

/// A purchase the store reports, new or restored.
class StorePurchase {
  const StorePurchase({
    required this.product,
    required this.transactionId,
    this.restored = false,
    this.pending = false,
    this.failed = false,
    this.canceled = false,
    this.handle,
  });

  final Product product;
  final String transactionId;

  final bool restored;

  /// Waiting for a parent's approval or a payment to clear.
  final bool pending;
  final bool failed;

  /// The buyer closed the store's sheet: nothing to say.
  final bool canceled;

  /// The plugin's own purchase object, handed back to finish it.
  final Object? handle;
}

/// Apple's or Google's store, behind one face so the shop can be tested
/// without either.
abstract interface class StoreGateway {
  /// `app_store` or `play`.
  String get store;
  Future<bool> available();
  Future<List<Offer>> offers(Set<Product> products);
  Future<void> buy(Product product);
  Future<void> restore();
  Stream<List<StorePurchase>> get purchases;

  /// Tells the store the purchase was handled, so it stops reporting it.
  Future<void> finish(StorePurchase purchase);
}

/// Where this device remembers what was bought here. A purchase counts
/// only on the platform it was made on: the store of that platform is the
/// proof, there is no account or server behind it (docs/purchases.md).
abstract interface class OwnedStore {
  /// What was bought on this device; empty when it cannot be read.
  Future<Set<Product>> load();
  Future<void> save(Set<Product> owned);
}

/// The shop on the account page. Off unless the build has `PURCHASES=true`
/// and the platform has a store (docs/purchases.md). A purchase belongs to
/// the store account of the platform, not to the game's account: guests
/// buy too, and "Restore purchases" brings it back on another device of
/// the same platform.
class Shop {
  Shop({required this._gateway, required this._owned});

  /// A shop that sells nothing, for tests. It still knows what was bought.
  Shop.closed({required OwnedStore owned}) : this(gateway: null, owned: owned);

  final StoreGateway? _gateway;
  final OwnedStore _owned;
  StreamSubscription<List<StorePurchase>>? _updates;

  /// Whether this device can buy at all. The section stays away otherwise.
  final open = ValueNotifier<bool>(false);
  final offers = ValueNotifier<List<Offer>>(const []);
  final owned = ValueNotifier<Set<Product>>(const {});
  final busy = ValueNotifier<bool>(false);

  /// What the last purchase or restore came to, for a line under the
  /// buttons.
  final message = ValueNotifier<String?>(null);

  /// Whether the player asked to restore. The store reports the restored
  /// purchases after `restore()` has returned, so `busy` cannot tell.
  var _restoreAsked = false;

  bool owns(Product product) => owned.value.contains(product);

  Future<void> start() async {
    owned.value = await _owned.load();
    final gateway = _gateway;
    if (gateway == null || !await gateway.available()) {
      return;
    }
    _updates = gateway.purchases.listen(_handle);
    offers.value = await gateway.offers(Product.values.toSet());
    open.value = offers.value.isNotEmpty;
    // Google Play does not report earlier purchases by itself: ask once
    // quietly, or a paid purchase stays unacknowledged and is refunded
    // after three days. Apple sends open purchases at launch on its own,
    // and asking there could prompt for the Apple ID.
    if (owned.value.isEmpty && gateway.store == 'play') {
      try {
        await gateway.restore();
      } on Object {
        // Asked again with the next start or "Restore purchases".
      }
    }
  }

  Future<void> buy(Product product) async {
    final gateway = _gateway;
    if (gateway == null || busy.value) {
      return;
    }
    busy.value = true;
    message.value = null;
    try {
      await gateway.buy(product);
    } on Object {
      busy.value = false;
      message.value = _failed;
    }
  }

  Future<void> restore() async {
    final gateway = _gateway;
    if (gateway == null || busy.value) {
      return;
    }
    busy.value = true;
    message.value = null;
    _restoreAsked = true;
    try {
      await gateway.restore();
    } on Object {
      message.value = _failed;
    } finally {
      busy.value = false;
    }
  }

  Future<void> _handle(List<StorePurchase> purchases) async {
    final gateway = _gateway!;
    for (final purchase in purchases) {
      if (purchase.pending) {
        message.value = tr(
          'Der Kauf wartet noch auf die Freigabe.',
          'The purchase is waiting for approval.',
        );
        continue;
      }
      if (purchase.failed || purchase.canceled) {
        message.value = purchase.canceled ? null : _failed;
        await gateway.finish(purchase);
        continue;
      }
      owned.value = {...owned.value, purchase.product};
      await _owned.save(owned.value);
      // A restore nobody asked for (Play at launch) counts without a line
      // under the buttons.
      if (!purchase.restored || _restoreAsked) {
        // One answer per tap: a later quiet restore stays quiet again.
        if (purchase.restored) _restoreAsked = false;
        message.value = purchase.restored
            ? tr('Käufe wiederhergestellt.', 'Purchases restored.')
            : tr('Danke für deine Unterstützung!', 'Thanks for your support!');
      }
      await gateway.finish(purchase);
    }
    busy.value = false;
  }

  void dispose() {
    unawaited(_updates?.cancel());
  }

  static String get _failed =>
      tr('Der Kauf hat nicht geklappt.', 'The purchase did not go through.');
}
