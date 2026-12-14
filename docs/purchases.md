# In-app purchases

**Prepared, not live.** Every build has purchases off; nothing is on sale and
no store product exists yet. This page is for developers and maintainers: it
says what is built, how a purchase travels from the store to the game, and
what going live takes. It is also a worked example of in-app purchases in
Flutter with the official plugin alone: no server, no account and no
third-party purchase service.

Contents:

- [What is sold, and what never is](#what-is-sold-and-what-never-is)
- [How it works](#how-it-works)
- [Tests](#tests)
- [Going live](#going-live)

## What is sold, and what never is

One pack, a one-time (non-consumable) purchase that unlocks every extra.
It exists to pay the running costs (Supabase Pro, domain, hosting), which
make Panzergefecht the dearer of the two games to run, and its store text
says so.

| Pack | Store id | Price | Idea |
| --- | --- | --- | --- |
| Commander | `de.regetskcob.wargame.commander` | 4.99 € | the look and the battle: who you are, set it and keep it |

Until December 2026 there were two packs, a supporter pack (2.99 €) for the
look and a commander pack (7.99 €) for the battle. One offer at one price
is easier to decide on, so both became the commander pack. Neither was
ever on sale. The pack, its texts and perks are the `Product` enum in
[`product.dart`](../lib/src/store/product.dart).

### Commander: the look

- **Four exclusive paints** (`GameConfig.supporterColors`) in the camouflage
  row. They stay outside `tankColors`: the style on the wire is vehicle
  times paints plus paint, and paints only show in rounds alone. So they are
  local to the device (`TankGame.supporterPaint`) and need no message.
- **A mark on the hull** (`TankBase.emblem`), the only part of the look that
  reaches other players in every mode, because it leaves the team and seat
  colours alone.
- **A mark in the room list and ★ on the pilot card.** Both travel as `star`
  in the presence. That is the client's own word: faking it only fakes a
  picture.

### Commander: the battle

- **Opening sky:** the host picks weather and day or night in the settings
  (`SkyWish` in [`weather.dart`](../lib/src/game/weather.dart)). The seed
  already carries both, so the host searches for a fitting seed, and **one
  buys, all play**, older clients included. The weather may still turn
  later, as in any round; a wish outranks the gentle first round. So that
  the room sees whose sky it is, the round start names the wisher in an
  optional field `sky` (the pilot id), and the countdown shows
  "★ Sky wished by <name> (Commander)" to everybody. The credit only shows
  when that pilot's own presence carries `star`, as for the star in the
  room list. Older clients skip the field and play the same round. The
  credit has no price and no way to the shop, so it shows in every build,
  also where purchases are off.
- **Battle archive:** the last 10 rounds of at least 15 seconds as gzipped
  JSON in the app's support folder (`FileReplayStore` in
  [`replay_store.dart`](../lib/src/net/replay_store.dart)), behind ARCHIVE in
  the waiting room. Local like every replay, so no server cost. Not on the
  web and the watch, which have no such folder; the store texts must say so.
- **Service record:** score per vehicle on the opened pilot card, from the
  view `tank_scores` the server keeps anyway. ◆ on the pilot card.

### When the game offers it

The pack sits on the account page, and the game offers it once by itself:
on the end screen of the **first round a free player wins**, in any mode
with a winner (last tank standing, alone against CPU tanks, defense,
capture the flag). Most purchases happen on the day of the install, and a
game converts best at its high points; a won round is the highest. A small
card below the numbers says what the pack adds, shows the store's price
and offers buy, restore and "Later" (`CommanderOffer` in
[`commander_offer.dart`](../lib/src/store/commander_offer.dart),
`CommanderOfferCard`).

- Only once per device (`commander_offer_shown` in the shared preferences),
  never during play, never in a replay, never for an owner.
- Only where this device can buy: a build without `PURCHASES=true`, the
  web, the watch and the TV have no shop and so no offer and no buy
  button; `PURCHASES=false` owns everything. A win before the store
  answered does not count, the next one gets the card.

### Rules every product follows

- **Nothing that decides a fight.** Vehicles stay tied to the rank;
  experience and rating cannot be bought, so the Elo rating and the
  leaderboard stay honest. Since CPU tanks mirror the players' vehicles
  (issue #24), a stronger tank would not even help against them, only
  against people.
- **No ads, no subscription, no loot boxes.** The store text says "No ads,
  no tracking" and stays true.
- **A purchase counts per platform.** It belongs to the Apple or Google
  account that paid, not to the game's account: guests buy too, and
  "Restore purchases" brings it back on another device of the same
  platform. The web, the watch and the TV have no store and so no perks.
  No server, no table, no receipt check: the perks are cosmetic, so a
  forged purchase only fakes a picture on the forger's own device.

### Weighed and not built (yet)

| Idea | Verdict |
| --- | --- |
| Stronger tanks | No: pay-to-win against people, breaks the rating. A *sidegrade* vehicle (other role and look, the strength of an existing rank) would be fair. |
| Phone controller, split screen, base duel | Possible as a "living room pack": one phone stays free so the TV and the web play without a remote; the second phone, split screen and duel are premium. Each phone lane costs Realtime budget, which makes a price defensible. The TV has no store in the plugin and purchases count per platform, so a TV pack would need its own store first. Weakens the TV app as a showcase. |
| Map packs | Possible as "one buys, all play": a host who owns a pack picks its maps, guests play them for free, so the player base does not split. The content level gate (`roomContent`, see [netcode.md](netcode.md#content-level)) already keeps newer maps out of rooms that lack them and could check the host's ownership the same way. |
| Paid map choice | No: every host picks the map for free already. The commander's sky choice takes its place. |
| Paints seen by others | Rounds with others paint hulls by team and seat so players tell each other apart; the supporter's mark shows there instead. |

New products need no migration: the game holds the list in the `Product`
enum, the device remembers keys.

## How it works

```text
account page --buy--> App Store / Google Play --purchase--> Shop
                                                              |
                                  finish the purchase, add the product
                                                              v
                          OwnedStore on the device (shared preferences)
                                                              |
                                                              v
                          Shop.owned -> TankGame.owns(product) gates each perk
```

- **The switch:** `PURCHASES`, the same in every Kalkar IT app
  (tool/werkbank/STANDARD.md, "In-app purchases"; [`env.dart`](../lib/src/app/env.dart)).
  `true` sells: every store build sets it (`tool/release_env.sh`), TestFlight
  and Play licence testers buy in the sandbox for free. `false`
  (`PURCHASES=false tool/release.sh …`) sells nothing and `TankGame.owns` is
  true for every perk. Without the define (debug, tests, web, forks)
  `TankGame.shop` is null, the account page shows nothing, the plugin is
  never called and `owns` is false, so such a build shows no perk at all.
- **Where one can buy:** iPhone, iPad and Mac (StoreKit 2) and Android (Play
  Billing), through the official `in_app_purchase` plugin. The web, the
  watch and the TV get no shop at all; the plugin has no implementation
  there and is never touched ([`open_shop.dart`](../lib/src/store/open_shop.dart)).
- **`Shop`** ([`shop.dart`](../lib/src/store/shop.dart)) keeps offers, owned
  products, busy state and a message line. It talks to the store through
  the `StoreGateway` interface (`PluginStoreGateway` in
  [`store_gateway.dart`](../lib/src/store/store_gateway.dart)) and remembers
  purchases through `OwnedStore` (`PrefsOwnedStore` in `open_shop.dart`), so
  tests run without either. A purchase or restore counts at once and is
  finished in the store. A cancel says nothing; a pending purchase waits.
- **Asking the store:** Apple sends open purchases at launch by itself.
  Google Play does not, so on Android the shop restores once quietly while
  the device owns nothing; otherwise a paid purchase would stay
  unacknowledged and be refunded after three days. After a new install the
  player taps "Restore purchases".

A fork that wants to sell under its own name changes the bundle id in
`Product.storeId` and creates its own product in the store consoles.

## Tests

- [`test/store/shop_test.dart`](../test/store/shop_test.dart): the shop
  with a fake store and device, and the section on the account page.
- [`test/store/packs_test.dart`](../test/store/packs_test.dart): products,
  sky wish and archive.
- [`test/game/packs_in_game_test.dart`](../test/game/packs_in_game_test.dart):
  the perks in a running game, the sky credit and the offer after the
  first won round.
- [`test/store/commander_offer_test.dart`](../test/store/commander_offer_test.dart):
  when the offer shows, the `sky` field of the round start and the card on
  the end screen.

## Going live

These are maintainer steps for the hosted game.

### Store consoles, money and law

1. App Store Connect: accept the **Paid Apps Agreement**, add bank account
   and tax forms.
2. Create the in-app purchase `de.regetskcob.wargame.commander` (4.99 €),
   non-consumable, with
   German and English name and description and a review screenshot of the
   account page section.
3. Play Console: the same product.
4. Decide who sells (a private person or a business) and put that name, the
   legal form and a VAT id if there is one into the Impressum
   ([`legal_text.dart`](../lib/src/legal/legal_text.dart), `_owner`). The
   purchase texts are written and wait behind `purchasesOffered` there: the
   privacy notice (paragraph "Käufe in den Apps"), the licence terms
   ("Käufe") and the Impressum without "nicht kommerziell".
5. App privacy in App Store Connect: nothing new, the purchase stays on the
   device and is not collected.

### Server and builds

1. TestFlight build (purchases are on in every store build): buy with a
   sandbox tester, delete and reinstall the app and restore; the same on
   Android with a licence tester.
2. Done in 1.10.2 (28): `PURCHASES` is on in `tool/release_env.sh` and
   `purchasesOffered` is set in `legal_text.dart`, so the web pages and the
   apps carry the purchase texts from the first build that sells.

### Open before going live

- A refund or revocation does not take the pack back on a device that
  already has it. Accepted: the perks are cosmetic.
- The App Review notes
  (`store/ios/metadata/review_information/notes.txt`) still say the game has
  no purchases.
