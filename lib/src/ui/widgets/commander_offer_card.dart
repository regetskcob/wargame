import 'dart:async';

import 'package:flutter/material.dart';
import 'package:horizont/horizont.dart';

import '../../l10n/l10n.dart';
import '../../store/commander_offer.dart';
import '../../store/product.dart';
import '../../store/shop.dart';
import '../theme.dart';
import 'panel.dart';

/// The commander pack on the end screen of the first won round: what it
/// adds, the store's price, buy and restore, and "Later". Small and quiet
/// below the numbers, so the win stays the headline. Shown only while
/// [offer] is visible, which only happens where [shop] sells.
class CommanderOfferCard extends StatelessWidget {
  const CommanderOfferCard({
    required this.offer,
    required this.shop,
    super.key,
  });

  final CommanderOffer offer;
  final Shop shop;

  static const _product = Product.commander;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        offer.visible,
        shop.offers,
        shop.owned,
        shop.busy,
        shop.message,
      ]),
      builder: (context, _) {
        final price = shop.offers.value
            .where((o) => o.product == _product)
            .firstOrNull
            ?.price;
        if (!offer.visible.value || price == null) {
          return const SizedBox.shrink();
        }
        final owned = shop.owns(_product);
        final busy = shop.busy.value;
        return DecoratedBox(
          decoration: ShapeDecoration(
            color: GameColors.sunken,
            shape: GameShapes.card(),
          ),
          child: Padding(
            padding: const EdgeInsets.all(HzSpace.s12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      owned ? HorizontSymbols.starFill : HorizontSymbols.star,
                      color: GameColors.textMuted,
                      size: HzIconSize.row,
                    ),
                    const SizedBox(width: HzSpace.s8),
                    SectionMark(_product.title),
                  ],
                ),
                const SizedBox(height: HzSpace.s8),
                Text(
                  owned
                      ? tr(
                          'Danke! Alles ist freigeschaltet.',
                          'Thank you! Everything is unlocked.',
                        )
                      : tr(
                          'Gut gekämpft! Als Kommandeur wählst du Wetter und '
                              'Tageszeit für den ganzen Raum, fährst exklusive '
                              'Tarnungen mit Feldzeichen und behältst deine '
                              'Gefechte im Archiv. Einmal zahlen, kein Abo, '
                              'kein Vorteil im Gefecht.',
                          'Well fought! As a commander you pick weather and '
                              'time of day for the whole room, drive exclusive '
                              'paints with a mark and keep your battles in the '
                              'archive. Pay once, no subscription, no '
                              'advantage in battle.',
                        ),
                  style: GameType.callout,
                ),
                if (!owned) ...[
                  const SizedBox(height: HzSpace.s12),
                  OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () => unawaited(shop.buy(_product)),
                    icon: const Icon(HorizontSymbols.star),
                    label: Text(tr('Für $price kaufen', 'Buy for $price')),
                  ),
                ],
                const SizedBox(height: HzSpace.s4),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    if (!owned)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => unawaited(shop.restore()),
                        child: Text(
                          tr('Käufe wiederherstellen', 'Restore purchases'),
                        ),
                      ),
                    TextButton(
                      onPressed: offer.close,
                      child: Text(
                        owned
                            ? tr('Schließen', 'Close')
                            : tr('Später', 'Later'),
                      ),
                    ),
                  ],
                ),
                // After the purchase the thanks above says it all.
                if (shop.message.value case final message? when !owned)
                  Text(message, style: GameType.caption),
              ],
            ),
          ),
        );
      },
    );
  }
}
