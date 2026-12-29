# Panzergefecht – Leitfaden für Claude

Panzerspiel in Oliv (Flutter 3.47 + Flame 2.0, Supabase als einziges
Backend, kein eigener Server). Live unter <https://panzergefecht.de/> (Landingpage, Spiel unter `play/`),
dazu iOS/Android-Apps (`de.regetskcob.wargame`) und eine Apple-Watch-App.
Die README ist das Schaufenster für Besucher (Screenshots, Modi, Highlights,
Schnellstart), die ausführliche Referenz liegt in `docs/` (`gameplay.md`,
`platforms.md`, `tv.md`, `netcode.md`, `development.md`,
`release-test-plan.md`); diese Datei ist der
Schnelleinstieg.

Beim Sitzungsstart zeigt der Hook `tool/session_context.sh` Branch, Abstand zu
`origin/main`, letzte Commits und die neueste Migration. Erst lesen, dann
vorschlagen: Vieles, was nach "neuer Idee" klingt, existiert schon
(README → Highlights, `docs/gameplay.md`, `git log`).

## Spielmodi in einem Satz

- `GameMode.solo` – allein gegen CPU-Panzer (Bot-Stufen leicht/mittel/schwer
  steuern Mechanik: Hügel, Treibstoff, Munition, Gems).
- `GameMode.multi` – Last Tank Standing gegen Menschen (+ Bots zum Auffüllen,
  Teams möglich).
- `GameMode.defense` – Tower Defense im Trupp gegen Wellen (Host ist
  Autorität), Stützpunkt wächst, nach Welle 8 Verlängerung.
- `GameMode.flag` – Capture the Flag, Rot gegen Blau mit Wiedereinstieg,
  CPU-Panzer füllen auf 3 gegen 3; der Host ist Autorität über die Fahnen
  (`flag_match.dart`, Event `flag`).

## Architektur in 7 Punkten

1. **Eine Runde = `{seed, startedAt}`.** Welt, Wetter, Tag/Nacht, Fallschirm-
   wellen folgen deterministisch aus dem Seed. Nur Ereignisse gehen übers Netz.
2. **Peer-autoritativ:** Jeder simuliert seinen Panzer und seine Geschosse,
   das Opfer wendet Schaden selbst an. Im Verteidigungsmodus ist der Host
   Autorität über Wellen, Stützpunkt und Geschütz-HP.
3. **Ein Realtime-Kanal pro Raum** (`game-arena-<room>`), Events in
   `lib/src/net/net_events.dart`, Payloads in `lib/src/net/payloads/`.
   Presence für Lobby, Host-Rolle, Raumliste (`game-rooms`), Handy-Controller
   (`pad-<CODE>`).
4. **`plausibility.dart`** prüft fremde Nachrichten (kein Anti-Cheat).
5. **Wertung nur über RPC `record_round`** (Elo, EP, Abzeichen); Gäste ohne
   Wertung. RLS ist gehärtet (Migration 0011/0012).
6. **Replays** = aufgezeichnete Nachrichten + Seed, rein lokal.
7. **Realtime-Budget:** Jede Nachricht zählt einmal gesendet und einmal pro
   Empfänger, projektweit 100/s und 2 Mio./Monat im Free-Plan. Darum
   `state` mit 10/s, CPU-Panzer gebündelt in `states`, allein im Raum wird
   nichts gesendet, Presence gedrosselt. Raumgröße `MAX_PILOTS` (Standard
   4) und ein Last-Budget `REALTIME_BUDGET` (Standard 2000/s, Pro-Plan;
   im Free-Plan 2 und 80) folgen dem
   Supabase-Plan: Räume ab zwei Piloten und Handy-Controller belegen ihre
   Last über `claim_load` (Migrationen 0015/0016/0028, `RoomSlots`), mit Handy
   im Raum keine CPU-Auffüllung, jedes Handy auf eigener Spur
   `pad-<CODE>-<Handy>`. Ohne
   Server startet das Spiel trotzdem (`ServerStatus`). Zahlen und Tests:
   `docs/netcode.md` „Realtime limits“.

## Wo finde ich was

| Thema | Ort |
| --- | --- |
| Herzstück `TankGame` | `lib/src/game/tank_game.dart` hält nur Felder, Konstruktor und die Flame-Overrides (`onLoad`, `update`, `render`, `onKeyEvent`, `onGameResize`). Die Methoden stehen nach Thema in `lib/src/game/tank_game/` als `extension TankGameXyz on TankGame` (`part`-Dateien, private Namen bleiben sichtbar): `lobby` (Warteraum, Pilot, Host, Raum schließen), `round` (Rundenstart bis Rundenende, Tode, Zuschauen), `replay`, `defense` (Wellen, Stützpunkt, Geschütze), `air`, `infantry`, `items` (Kisten, Gems, Inventar, Upgrades, Minen, Artillerie), `combat` (Schüsse, Treffer, Explosionen), `targeting` (nächster Gegner, Sicht), `view` (Kamera, Shake, Hinweise), `flag` (Capture the Flag: Fahnen, Wiedereinstieg, Bot-Ziele) |
| Balancing-Zahlen | `lib/src/game/game_config.dart`, `tank_stats.dart`, `upgrades.dart`, `bot_level.dart` |
| Bots | `bot_brain.dart`, `bot_items.dart`, `defense/defense_brain.dart`, `defense/ally_brain.dart` |
| Verteidigung | `lib/src/game/defense/` (`defense_director.dart` = Wellen, `tower.dart`, `aircraft.dart`, `defense_map.dart`) |
| Flame-Komponenten | `lib/src/game/components/` (`player_tank.dart`, `tank_painter.dart`, `soldier.dart`, …) |
| Netz | `lib/src/net/net_service.dart` (Kanal, `_listen`), `room_web.dart`/`room_stub.dart`, `pad_link.dart` |
| Nahverbindung | `lib/src/net/nearby_link.dart` + `NearbyPlugin.swift` (gleich in `ios/`, `tvos/`, `macos/`): Apple-Geräte im selben Zimmer sprechen über Multipeer direkt, ohne Realtime. Handy-Controller nimmt den Weg von selbst, Räume über „In der Nähe“ (`NetService.nearby`, `openNearbyRoom`); Android/Web/Uhr bleiben bei Realtime; `docs/netcode.md` „Devices close by“ |
| UI / Overlays | `lib/src/ui/` (`hud_overlay.dart`, `lobby_overlay.dart`, `launch_view.dart`, `welcome_view.dart`), Overlay-IDs in `app/overlay_ids.dart` |
| Navigation | go_router in `lib/src/app/routes.dart`: `/` = Spiel (alles in der Runde bleibt Flame-Overlay), darüber `/pad/:code` (Handy-Controller) und `/scan/room\|pad` (QR-Kamera). Raum bleibt im Web in `?room=` vor dem `#`, Dialoge weiter per `showDialog` |
| Watch | `lib/src/watch/` für Apple Watch und Wear OS (Android-App mit Watch-Screens, Krone über `WearPlugin.kt` → `wear_crown.dart`, runde Uhren mit `watchRound`/`watchInsets`, Wear-Bundle mit `--android-project-arg=wear=true` und Manifest aus `android/wear/`), verzweigen mit `onWatch` (beide Uhren), `onWear` bzw. `FlutterWatchosPlatform.isWatch` nur für eine |
| Apple TV | `tvos/` (flutter-tvos), `lib/src/tv/` (Steuerung, Fokusrahmen, zweiter Spieler mit eigener Spielinstanz im selben Raum + Split-Screen; Stützpunkt-Duell = Verteidigung mit `lanes`, Teams über `RoundState.teamOf`), verzweigen nur mit `onTv` (jeder Fernseher, auch Android TV/Fire TV) bzw. `onAppleTv`, nie `Platform.isIOS` allein; Native-Seite `tvos/Runner/GamepadPlugin.swift`, auf Android `GamepadPlugin.kt` (Fernbedienung als Pad); Stand aller TV-Plattformen in `docs/tv.md` |
| iMessage | `ios/MessagesExtension` (Swift, lädt nur ein: Blase mit Raum-Link, öffnet die App per `panzergefecht://play?room=…&mode=…&host=1`), Dart-Seite `listenForRoomLinks` + `chooseInvitedMode`; Rundenergebnis über App Group `group.de.regetskcob.wargame` (`ios/Shared/ChatResult.swift`, geschrieben in `ChatResultPlugin.swift` aus `lib/src/app/chat_result.dart`); Bilder aus `tool/store/imessage.py`; `docs/platforms.md` „iMessage“ |
| Design | Spielwerk (`~/dev/kalkar-it/spielwerk`, Repo `regetskcob/spielwerk`, Paket per Git-Tag in `pubspec.yaml`) ist das Designsystem der Spiele von Kalkar IT und setzt auf Horizont auf: schwebende Platte, Radien 20/28, Titelschrift je Spiel (hier `SwDisplay.sans`, Mona Sans: Panzergefecht trägt keine Serifen, Playfair bleibt Bahnbaron; nur der Spielname auf der Startseite steht seit Spielwerk 0.2.0 als Hausschrift in Playfair, `SwTheme.wordmark`). Keine Versalien: Texte stehen in normaler Schreibweise in `tr('…')`, kein Widget schreibt groß (`SectionMark` statt Horizonts `Kennung`), Ausnahmen nur Kürzel wie CPU, EP, QR, geteilte Abläufe (Einstellungen, Kopplung, Startseite, Einführung). Das Spiel ist dort `panzergefechtGame` (`lib/src/ui/product.dart`), `buildGameTheme()` baut `buildSpielwerkTheme`, `Panel` ist die Spielwerk-Platte, geteilte Wörter über `swStrings` (`l10n.dart`). Beide auf demselben Horizont-Tag halten (0.26.2; ab 0.27 braucht Horizont Flutter 3.50). Darunter: Designsystem Horizont (`~/dev/open-source/horizont`, Repo `regetskcob/horizont`, Paket per Git-Tag in `pubspec.yaml`, Landingpage als Hugo-Modul in `site/go.mod`); im Spiel `lib/src/ui/theme.dart` (`GameColors` liest die Slots aus `HorizontColors.resolve`, `GameType` = Schriftstile), Formen in `widgets/panel.dart`, Hinweise mit `HorizontNotice`, Kartenauswahl mit `HorizontSelectableCard`. Keine rohen Farben, Radien, Schriften in Widgets; Spielwelt-Farben bleiben beim Spiel |
| Texte DE/EN | `lib/src/l10n/l10n.dart` – jeder sichtbare Text in beiden Sprachen |
| DB | `supabase/migrations/NNNN_*.sql`, Dienste in `lib/src/db/`, generiert: `supabase_schema.g.dart` |
| Build-Flags | `lib/src/app/env.dart` (`SUPABASE_URL`, `SUPABASE_KEY`, `ROOM`, `ACCOUNTS`, `WEB_URL`) |
| Landingpage | `site/` (Hugo) an der Wurzel von panzergefecht.de, Spiel unter `/play/`; Texte und Bilder aus `store/ios/`, Ablauf in `docs/development.md` „Landing page“ |
| In-App-Käufe | `lib/src/store/` (`Shop`, `Product`, `PrefsOwnedStore`); ein Kauf „Kommandeur“ (4,99 €), gilt nur je Plattform, kein Konto und kein Server (Tabelle `entitlements` mit 0025 entfernt); jeder Store-Build verkauft (`PURCHASES=true` in `tool/release_env.sh`), Web, Uhr und TV nicht; `docs/purchases.md` |
| Store/Release | `store/ios`, `store/android` (je README), Release-Builds nur lokal (`tool/release.sh release [--upload]`, einzeln `ios`, `tvos`, `macos`, `android phone\|wear`, je `--upload`), CI validiert nur; vor jedem Upload `/release-test` nach `docs/release-test-plan.md` |
| Apple-Signierung | `apple/Signing.xcconfig` für alle drei Xcode-Projekte (Team, automatisch), lokal überschreibbar per `apple/Signing.local.xcconfig`; Werte für Widget, iMessage, App Group, URL-Schema und Link-Domain in `apple/App.xcconfig` (spiegelt `env.dart`, Test `apple_config_test.dart`); keine Signier-Werte in die `project.pbxproj` (nur `tvos/` trägt das Team zusätzlich, flutter-tvos liest es dort) |
| Tests | `test/` spiegelt `lib/src`, Fakes in `test/helpers/fakes.dart` |

## Befehle

```sh
flutter pub get
tool/release.sh verify --quick        # Layout, format, analyze, test (ohne supabase-Tag), Coverage ≥ 75 %
tool/release.sh verify                # + web, Landingpage, iOS, macOS (no-codesign), Android, Wear OS
flutter run -d chrome --dart-define=ROOM=dev   # zweimal starten = 2 Spieler
```

`tool/release.sh` ist der eine Einstieg für Prüfen, Release-Builds und
Store-Bilder (`verify`, `android`, `ios`, `tvos`, `macos`, `upload`,
`shots`, `graphics`; Übersicht mit `tool/release.sh` ohne Argument).

Tests mit Tag `supabase` brauchen `supabase start` (lokaler Stack, Port 54621).

## Ordnerstruktur und Werkzeuge

Es gilt der gemeinsame Standard aller App-Repos, `tool/werkbank/STANDARD.md`
(Ordner, `store/`-Aufbau, Ablauf, Schlüssel). `tool/werkbank/` ist eine Kopie
des privaten werkbank-Repos und wird hier nie bearbeitet; Änderungen dort,
dann `~/dev/open-source/werkbank/install.sh ~/dev/kalkar-it/wargame` und ein PR. Einstellungen in
`tool/werkbank.conf`; `tool/werkbank/bin/werkbank layout` prüft die
Ordnerstruktur (Teil von `verify` und der CI).

Ausnahmen vom Standard:

- **Wurzel** (`WB_TOP_EXTRA`): `apple/` (gemeinsame Signier-Einstellung der
  drei Xcode-Projekte). `tvos/`, `watchos/` und `.mcp.json` sind
  Standard.
- **`store/ios/`** hat neben `metadata/` und `screenshots/` noch `header/`,
  `icon/`, `mac/`, `tv/`, `watch/`, `license.txt` und
  `apple-app-site-association`, statt `store/macos/screenshots/` und
  `store/graphics/`: Die Landingpage bindet `header/`, `mac/`, `tv/` und
  `watch/` per Hugo-Mount ein (`site/hugo.toml`), `tool/store/compose.py`
  und `tool/store_shots.sh` schreiben bzw. lesen dort. Ein Umzug ginge
  nur zusammen mit Seite und Werkzeugen.
- **Rohaufnahmen** liegen nicht unter `store/raw/`, sondern in einem
  frei gewählten Ordner (`tool/release.sh shots /tmp/raw`), weil sie
  nicht eingecheckt werden.
- **Release-Dateien:** `build/release/panzergefecht-<phone|wear>-<version>-<build>.aab`
  (zwei Bundles je Version) statt `panzergefecht-<version>.aab`; iOS, Apple
  TV und Mac gehen als Archiv in den Xcode-Organizer statt als IPA nach
  `build/release/`, weil die Watch-App eingebettet und geprüft werden muss.
  Darum rufen `android` und `ios` nicht `werkbank android|ios` auf, sondern
  die Skripte des Projekts, die Version, Signaturprüfung und Simulatoren
  aus der werkbank nehmen.
- **Hochladen** über die werkbank: Apple mit dem in Xcode angemeldeten Konto
  (`upload-apple`), Google Play mit dem Dienstkonto (`upload-play`, Texte aus
  `store/android/play-notes.txt`); fastlane nur noch für den
  Store-Eintrag (`android … --metadata`).
- **Release** wie in allen Projekten: `tool/release.sh release --dry-run`, dann
  `release --upload` (Vorprüfung mit Changelog und Release-Texten, alle vier
  Plattformen über `build_<plattform>` in `tool/werkbank.conf`, Tag
  `v<version>`, Bericht in `build/release/`).

## Arbeitsweise (vom Nutzer festgelegt)

- **Direkt auf `main`**, keine PRs: Branch mit `origin/main` mergen, prüfen,
  pushen. Push auf `main` deployt sofort per GitHub Pages.
- **Vor jedem Push grün, im Umfang passend zur Änderung**, im Abschluss
  nennen, was lief. Skill `/ship`. Kleine Änderungen nur an Dart-Code oder
  Doku: `tool/release.sh verify --quick` reicht (den Web-Build macht `pages`).
  Voller Lauf (`tool/release.sh verify`: Web, iOS, Android) bei `pubspec.*`,
  `ios/`, `android/`, `tvos/`, Watch, Assets, Plugins, Versionsnummer,
  größeren Umbauten und vor Store-Releases. Auf `main` prüft nur der
  Workflow `pages` (Linux, ein Job); native Builds in CI nur von Hand
  (`gh workflow run ci`), weil macOS-Minuten im privaten Repo zehnfach
  zählen (`docs/development.md` „CI minutes“).
- Code, Kommentare, Commit-Messages, README und `docs/` auf **Englisch**; Commits als
  ganzer Satz im Imperativ ohne Präfix ("Put leave on the left …").
  Mit dem Nutzer auf Deutsch sprechen.
- Kommentare erklären das *Warum*; `docs/` (Gameplay, Plattformen, Netcode)
  und README (Highlights, Roadmap) mitpflegen, wenn sich Verhalten ändert.
  Die README bleibt kurz: Details und Tabellen gehören nach `docs/`.
- **Plattenplatz:** Ist die Aufgabe einer Sitzung mit `/ship` oder
  `/release` abgeschlossen, räumt sie zuletzt ihren Worktree mit
  `tool/finish_worktree.sh` weg (samt Builds, Xcode-DerivedData,
  Claude-Scratchpad unter `/private/tmp/claude-<uid>/` und gemergtem
  Branch; verweigert bei ungesicherter Arbeit). Liegengebliebene zeigt
  `tool/finish_worktree.sh --all --dry-run`.
- `CHANGELOG.md` (Englisch) und `CHANGELOG.de.md` (Deutsch) laufen
  parallel: jede Änderung an einem kommt im selben Commit ins andere.
- `dart format` ist in CI Pflicht.
- Neue Netz-Events: Skill `/net-event`. Neue Migration: Skill `/db-migration`.
- `TankGame` wächst nicht wieder zu: neue Felder in `tank_game.dart`, neue
  Methoden in die passende Datei unter `tank_game/` (oder eine neue
  `part`-Datei mit eigener Extension). Statische Member dort mit
  `TankGame.` ansprechen. Dateien, die Methoden von `TankGame` aufrufen,
  müssen `tank_game.dart` selbst importieren, sonst sieht Dart die
  Extensions nicht.

## Stolperfallen

- `supabase db push` aus einem Worktree: vorher `supabase/.temp` aus dem
  Hauptcheckout (erste Zeile von `git worktree list`) in den Worktree kopieren.
- Nach `supabase_typegen` die Default-Fallbacks für nachträglich ergänzte
  Spalten in `supabase_schema.g.dart` wiederherstellen (siehe `docs/development.md`).
- SQL ohne Docker prüfen: PGlite (npm) im Scratchpad mit auth-Stub.
- Live-Auth-Einstellungen (SMTP, Redirects, OAuth) setzt der Nutzer im
  Supabase-Dashboard, nicht Claude.
- Die Repo ist **öffentlich**: keine Secrets, keine `key.properties`.
- Plugins ohne `*_watchos`-Paket (`app_links`, `share_plus`,
  `mobile_scanner`) werfen auf der Uhr `MissingPluginException`.
