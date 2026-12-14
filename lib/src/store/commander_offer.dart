import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether this device has seen the commander offer on an end screen.
abstract interface class OfferMemory {
  /// True once the offer was shown; true as well when it cannot be read,
  /// so a broken store never shows it twice.
  Future<bool> load();
  Future<void> save();
}

/// The commander pack offered once, on the end screen of the first round a
/// free player wins (docs/purchases.md, "When the game offers it"). Most
/// purchases happen early and at a high point, and a won round is the
/// highest a game has; after that the offer stays on the account page.
///
/// Never during play: only [roundWon] shows it, which the game calls when
/// the end screen comes up. Never without a store that sells: a build with
/// purchases off has no shop and so no [canSell].
class CommanderOffer {
  CommanderOffer({required this._memory});

  final OfferMemory _memory;

  /// Whether the end screen shows the offer right now.
  final visible = ValueNotifier<bool>(false);

  /// Shown already, on this device. Taken as shown until [load] knows
  /// better: a round won in the first second after launch is no reason to
  /// risk showing it twice.
  var _shown = true;

  Future<void> load() async {
    _shown = await _memory.load();
  }

  /// A round was won. Shows the offer if this is the first time it can:
  /// the player does not own the pack, this device can buy it and it was
  /// never shown here. A win before the store answered counts for nothing,
  /// the next one gets the offer.
  void roundWon({required bool owned, required bool canSell}) {
    if (_shown || owned || !canSell) {
      return;
    }
    _shown = true;
    visible.value = true;
    unawaited(_memory.save());
  }

  /// "Later", or the end screen went away.
  void close() => visible.value = false;
}

/// [OfferMemory] in the shared preferences of the device.
class PrefsOfferMemory implements OfferMemory {
  static const _key = 'commander_offer_shown';

  @override
  Future<bool> load() async {
    try {
      return await SharedPreferencesAsync().getBool(_key) ?? false;
    } on Object {
      return true;
    }
  }

  @override
  Future<void> save() async {
    try {
      await SharedPreferencesAsync().setBool(_key, true);
    } on Object {
      // Shown again after the next launch at worst, once.
    }
  }
}
