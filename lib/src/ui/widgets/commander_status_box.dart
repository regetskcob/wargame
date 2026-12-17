import 'dart:async';

import 'package:flutter/material.dart';
import 'package:horizont/horizont.dart';

import '../../l10n/l10n.dart';
import '../../store/product.dart';
import '../../store/shop.dart';
import '../theme.dart';
import 'panel.dart';

/// The first thing in the settings: whether this device has the full game
/// (the commander pack) or what it costs, with buy and restore right there.
/// The full list of perks stays on the account page. Empty where [shop]
/// neither sells nor remembers a purchase (docs/purchases.md).
class CommanderStatusBox extends StatelessWidget {
  const CommanderStatusBox({required this.shop, super.key});

  final Shop shop;

  static const _product = Product.commander;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        shop.open,
        shop.offers,
        shop.owned,
        shop.busy,
        shop.message,
      ]),
      builder: (context, _) {
        final owned = shop.owns(_product);
        final price = shop.offers.value
            .where((o) => o.product == _product)
            .firstOrNull
            ?.price;
        if (!owned && (!shop.open.value || price == null)) {
          return const SizedBox.shrink();
        }
        final busy = shop.busy.value;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            HzSpace.s16,
            HzSpace.s8,
            HzSpace.s16,
            HzSpace.s8,
          ),
          child: DecoratedBox(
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
                      Expanded(
                        child: SectionMark(tr('Vollversion', 'Full version')),
                      ),
                    ],
                  ),
                  const SizedBox(height: HzSpace.s8),
                  Text(
                    owned
                        ? tr(
                            '${_product.title} ist freigeschaltet. Danke für '
                                'deine Unterstützung!',
                            '${_product.title} is unlocked. Thanks for your '
                                'support!',
                          )
                        : tr(
                            'Du spielst die freie Version. ${_product.title} '
                                'schaltet alles frei, einmal zahlen, kein Abo.',
                            'You play the free version. ${_product.title} '
                                'unlocks everything, pay once, no '
                                'subscription.',
                          ),
                    style: GameType.callout,
                  ),
                  if (!owned) ...[
                    const SizedBox(height: HzSpace.s12),
                    FilledButton(
                      onPressed: busy
                          ? null
                          : () => unawaited(shop.buy(_product)),
                      child: Text(tr('Für $price kaufen', 'Buy for $price')),
                    ),
                    const SizedBox(height: HzSpace.s4),
                    TextButton(
                      onPressed: busy ? null : () => unawaited(shop.restore()),
                      child: Text(
                        tr('Käufe wiederherstellen', 'Restore purchases'),
                      ),
                    ),
                  ],
                  if (shop.message.value case final message?) ...[
                    const SizedBox(height: HzSpace.s8),
                    Text(message, style: GameType.caption),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
