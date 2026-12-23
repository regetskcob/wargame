# Panzergefecht

A 2D tank battle in olive drab: last tank standing against CPU tanks or
other people, or together against waves of enemy tanks in a tower defense
mode, or red against blue in capture the flag. In German and English,
without ads.

**[▶ Play in the browser](https://panzergefecht.de/)** · iOS and
Android apps · Mac · Apple TV, Android TV and Fire TV · Apple Watch and
Wear OS (in progress)

One Flutter code base for all of them, no game server: Flame draws the
battle, Supabase carries the multiplayer. If you are here for the code,
start with [what this game shows about Flutter](docs/flutter-showcase.md)
and [the netcode](docs/netcode.md).

<p align="center">
  <img src="store/ios/screenshots/en-US/ipad13_02_verteidigung.png" alt="A defense round on an iPad in the snow: the road, a river with bridges, the base and its guns" width="720">
</p>

<p align="center">
  <img src="store/ios/screenshots/en-US/iphone69_01_gefecht.png" alt="A town battle with two sticks, aim assist and the closing zone" width="170">
  <img src="store/ios/screenshots/en-US/iphone69_02_verteidigung.png" alt="Defense: building guns at the base by the river" width="170">
  <img src="store/ios/screenshots/en-US/iphone69_03_fahrzeuge.png" alt="Picking a vehicle and its paint" width="170">
  <img src="store/ios/screenshots/en-US/iphone69_04_modi.png" alt="The start page with the four ways to play" width="170">
</p>

<sub>Screenshots in German: [store/ios/screenshots/de-DE](store/ios/screenshots/de-DE).</sub>

## Ways to play

- **Single player:** alone against 1 to 4 CPU tanks on three levels; the
  CPU tanks drive what the people in the round drive, so every rank meets
  its match.
- **Multiplayer:** free for all or red against blue, in private rooms (link,
  code or QR code) or public ones from the room list. Late joiners watch.
- **Defense:** together against 8 waves of tanks, helicopters, jets and
  drones. Build guns, upgrade the tank, watch the base grow from a
  watchtower to a citadel, and extend by four waves at a time up to 20.
- **Capture the flag:** red against blue, steal the other side's flag and
  bring it home, with CPU tanks filling both sides.
- **Two on one screen:** split screen on the Apple TV, a tablet (iPad or
  Android), a Mac or in the browser with two controllers or phones (on a
  computer the keyboard counts as one), and a **duel** of two bases against
  each other.

## Highlights

- Nine vehicles from Spitzmaus to Wolf, unlocked by rank,
  each with its own armour, speed and gun.
- Six grounds, from mountain forest to islands in shallow water, with
  changing weather, day and night, destructible buildings
  and soldiers on foot that fight.
- Crates and gems: repair, smoke, shield, mines, artillery, a mortar, a
  kamikaze drone, paratroopers, an air strike.
- Fuel stations and ammo depots to stop at, that blow up when shot; in
  capture the flag each side guards its own.
- Ranks, an Elo rating, badges, a leaderboard by points for rounds, wins,
  kills, accuracy and rating, replays and a rematch button.
- Game Center on Apple devices: the badges as achievements, rating,
  experience and defense waves as leaderboards.
- Keyboard and mouse, touch sticks with aim assist, game controllers, the
  Siri Remote, or a phone as a controller for the big screen.
- An iOS widget with the pilots online.
- An iMessage app that invites the chat into a room: a group fights, two
  can also hold the base together or duel, and the result of the round
  takes the place of the invitation.
- Apple devices in the same room find each other without the server: a
  room on the sofa and a phone steering the television play from device to
  device, also without internet.
- No game server: the netcode runs entirely on Supabase Realtime, and every
  message carries a tag per receiver from the sender's own key, so nobody
  can play in somebody else's name.

All features with their numbers (damage tables, defense thresholds) are in
[docs/gameplay.md](docs/gameplay.md).

## How it is built

| Layer | What we use |
| --- | --- |
| Game and UI | [Flutter](https://flutter.dev) 3.47 with [Flame](https://flame-engine.org) 2.0, styled by the design system [Horizont](https://github.com/regetskcob/horizont) and Spielwerk, the layer the games of Kalkar IT share on top of it (dark on olive ground, signal yellow, floating plates, Mona Sans and Monaspace) |
| Netcode | [Supabase Realtime](https://supabase.com/docs/guides/realtime): one Broadcast channel per room, Presence for lobby, host role and room list |
| Data and accounts | Supabase Postgres with row level security, Supabase Auth (guests, e-mail), typed access through `supabase_flutter` 3.0.0-dev.9 and `supabase_typegen` 0.5.1 |
| Hosting | GitHub Pages, built by GitHub Actions on every push to `main` |

A round is just `{seed, startedAt}`: every client builds the same world from
the seed, and only events go over the network. Each client simulates its own
tank and the victim of a hit applies the damage itself, so there is no game
server to run. Rated results go through one database function,
`record_round`. More in [docs/netcode.md](docs/netcode.md).

The typed database layer is the Supabase v3 groundwork, merged into
[supabase-flutter](https://github.com/supabase/supabase-flutter) and
published to pub.dev ([#1634](https://github.com/supabase/supabase-flutter/pull/1634)
typed tables, [#1635](https://github.com/supabase/supabase-flutter/pull/1635)
the code generator). Everything resolves from pub.dev except Horizont and
Spielwerk, git dependencies pinned to a tag; there are no
`dependency_overrides`.

## Getting started

You need [Flutter](https://flutter.dev) 3.47 or newer, and for a local
backend the [Supabase CLI](https://supabase.com/docs/guides/local-development)
2.x with Docker.

```sh
flutter pub get
supabase start   # local stack, API on port 54621, applies the migrations
flutter run -d chrome \
  --dart-define=SUPABASE_URL=http://127.0.0.1:54621 \
  --dart-define=SUPABASE_KEY=<publishable key printed by supabase start> \
  --dart-define=ROOM=dev
```

Start it twice to play against yourself: games with the same `ROOM` meet in
the same arena. Without the defines a build talks to the live game's
Supabase project (`lib/src/app/env.dart`), whose message budget all players
share, so please develop against the local stack or your own project. With
no backend at all the game still starts and single player works offline.

- [Development](docs/development.md): tests, checks, the typed models,
  migrations and the landing page.
- [Running your own copy](docs/forking.md): your own Supabase project,
  domain, app ids and signing.

## Project structure

| Path | Contents |
| --- | --- |
| `lib/src/game` | The Flame game (`TankGame`), its rules, config and bots; `tank_game/` holds its methods by topic, `components/` the tanks, shells and terrain, `defense/` the defense mode |
| `lib/src/net` | Realtime rooms, events and payloads |
| `lib/src/db` | Supabase services and the generated schema |
| `lib/src/ui` | Overlays, widgets, tutorial and theme |
| `lib/src/app`, `audio`, `l10n`, `legal` | App shell and environment, sound, German and English texts, legal pages |
| `lib/src/watch`, `lib/src/tv` | Apple Watch and Wear OS screens; TV controls, focus and two players on one screen |
| `lib/src/store` | In-app purchases (prepared, off) |
| `test`, `integration_test` | Unit, widget and golden tests mirroring `lib/src`; whole-app tests on a device |
| `android`, `ios`, `macos`, `web`, `watchos`, `tvos` | Platform runners, with the iOS widget and the iMessage extension under `ios` |
| `apple` | Signing settings shared by the Xcode projects |
| `supabase` | Migrations, edge functions, config and mail templates |
| `site` | The landing page at panzergefecht.de (Hugo) |
| `store` | App Store and Google Play texts, icons and screenshots |
| `tool` | `release.sh` (checks, release builds, store pictures) and its helpers |
| `docs` | The reference behind this page |

## Documentation

- [Gameplay in detail](docs/gameplay.md): every feature, damage tables,
  defense thresholds.
- [Platforms](docs/platforms.md): iOS and Android apps, the Mac, Apple
  Watch, Apple TV and two players on one screen.
- [Televisions](docs/tv.md): Apple TV, Android TV, Fire TV and Vega OS,
  what works where and what is next.
- [Netcode and Realtime limits](docs/netcode.md): events, authority, rooms,
  and what fits which Supabase plan.
- [What this game shows about Flutter](docs/flutter-showcase.md): where to
  read which technique.
- [In-app purchases](docs/purchases.md): two packs, prepared but not live,
  and what going live takes.
- [Development](docs/development.md): tests, checks, the typed models,
  deploying.
- [Running your own copy](docs/forking.md): backend, domain, app ids and
  signing of a fork.
- [Release test plan](docs/release-test-plan.md): what the maintainer checks
  before a store upload.
- [Going open source](docs/open-source/README.md): prepared, not active.

## Roadmap

**Next**

- GitHub and Google logins: create the OAuth apps and switch the providers
  on in Supabase. The game shows their buttons on its own.
- The Apple Watch version on a real watch (crown sensitivity, text sizes),
  with the tutorial and sign-in.
- Wear OS: the watch screens, crown steering, the round layout and the Wear
  OS bundle are ready; next the form factor in the Play Console and a real
  watch.
- The iMessage app on real phones and in a group chat.
- The Apple Vision Pro (iPad app, look and pinch to fire) in its simulator
  and on a real headset.
- Replays for defense rounds, and replays to share through Supabase Storage.
- Round results checked on the server through an Edge Function instead of
  trusting what each client reports. Until then a win over a person needs
  the loser's word, and numbers are clamped and bounded by the time of a
  server ticket taken at the round's start.
- More tests (about 81 % of the loaded lines are covered, CI holds a floor
  of 75 %): the defense rules as a pure function with an injected clock,
  `record_round` and the policies with pgTAP in CI, golden tests for HUD,
  shop, lobby and leaderboards, and the app shell and Apple TV split screen,
  which no test loads yet.
- In-app purchases: a supporter pack (paints, a mark on the tank) and a
  commander pack (opening weather for the whole room, battle archive, service
  record), no advantage in play; prepared but off
  ([docs/purchases.md](docs/purchases.md)).

**Ideas**

- Defense: difficulty levels and a leaderboard for the extension.
- Single player missions: escort, hold the position, take the flag.
- King of the hill for multiplayer.
- Loadouts that unlock with experience, such as ammunition types.
- Seasons and weekly challenges on top of `round_results`.
- Friends, clans and shared replays.
- Key bindings, colour blindness settings, and the web version as a PWA.

## License

© 2026 Daniel Bocksteger. All rights reserved. The source code is public for
reading only, it is not open source; see [LICENSE](LICENSE). Third-party
components keep their own licences, listed in the game under "Licences" and
at <https://panzergefecht.de/lizenzen/>.
