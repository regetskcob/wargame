part of '../tank_game.dart';

/// The commander pack where others see it: the offer on the end screen of
/// the first won round, and the credit for a wished sky at round start
/// (docs/purchases.md).
extension TankGameCommander on TankGame {
  /// The player won a round: the end screen offers the commander pack, the
  /// first time it can (`CommanderOffer.roundWon`). Never in a replay,
  /// never where this device cannot buy.
  void _offerCommander() {
    if (replaying.value) {
      return;
    }
    final shop = this.shop;
    final canSell =
        shop != null &&
        shop.open.value &&
        shop.offers.value.any((o) => o.product == Product.commander);
    commanderOffer.roundWon(owned: owns(Product.commander), canSell: canSell);
  }

  /// Whether a round this device starts on [seed] opens under a sky the
  /// host wished. A seed handed in (a store picture, a test) or a search
  /// that ran out of tries gets no credit.
  bool _skyWishedFor(int seed, {required bool searched}) {
    if (!searched || !owns(Product.commander)) {
      return false;
    }
    final wish = skyWish.value;
    return !wish.isEmpty && wish.fits(seed);
  }

  /// The name to credit with the sky of a round [wishedBy] started, or
  /// null for none. The round start only says who; whether that pilot is a
  /// commander is their own presence's word (`star`), as for the star in
  /// the room list, so a forged round start cannot dress up somebody else.
  String? _skyCreditFor(String? wishedBy) {
    if (wishedBy == null) {
      return null;
    }
    if (wishedBy == myId) {
      return owns(Product.commander) ? myName : null;
    }
    final member = _rosterMember(wishedBy);
    return member != null && member.star ? member.name : null;
  }
}
