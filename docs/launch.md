# Launch day

The steps that turn the tested apps into the public release, in order. The
details of purchases are in [purchases.md](purchases.md), the release flow
in [development.md](development.md).

## Before submitting

- The VAT id, the purchase texts and the sale itself are in place: every
  store build sells the Commander pack (`tool/release_env.sh`), the store
  descriptions, the App Review notes and the website name it.
- Buy and restore the pack once on an iPhone and on an Android phone with
  the build that goes out ([purchases.md](purchases.md#server-and-builds)).
- App Store Connect: put the build on the iOS, tvOS and macOS versions,
  attach the in-app purchase to the iOS version, check that both languages
  have their screenshots and enter the review account.
- Play Console: promote the tested release to production and check the
  countries.

## Store release instead of beta

When Apple and Google have approved the builds and the apps go public:

- `site/hugo.toml`: set `[params.stores]` `appStore` and `googlePlay` (the
  layout shows them as soon as they are set) and remove `[params.beta]`,
  which hides the links to TestFlight and the open test.
- `site/i18n/*.yaml`: `platformsNote`, `hero-kennung`, `device-*-text` and
  the "bald"/"soon" labels to what really is in the stores; the
  `secondary` button of the hero points to the stores instead of `#beta`.
- Only name Apple TV, Mac, Watch and Wear OS in the store texts once each
  was played on real hardware (decided 2026-10).

## Before the rush

- Run `/release-test` on the build that goes out.
- Watch the Realtime load in the Supabase dashboard on launch day.
  "Max events per second" in its Realtime settings must stand at the
  plan's limit (2500 on Pro): an upgrade from the free plan leaves it at 100.
  `REALTIME_BUDGET` keeps rooms out before Realtime closes every channel;
  what players see when everything is taken is in
  [netcode.md](netcode.md#realtime-limits).
