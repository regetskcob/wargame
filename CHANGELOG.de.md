# Änderungsprotokoll

Was jede Store-Version von Panzergefecht gebracht hat, neueste zuerst, als
ihre wichtigsten Punkte. Die Build-Nummer steht in Klammern; die Web-Version
unter <https://panzergefecht.de/play/> ist immer der neueste Stand
von `main`. Die Store-Texte eines Release liegen in
`store/ios/metadata/*/release_notes.txt`. Diese Datei ist die deutsche
Fassung von [`CHANGELOG.md`](CHANGELOG.md) und wird mit ihr zusammen
gepflegt.

## 1.11.6 – 2026-12-29

- Das Kommandeur-Paket ist in den Testversionen kaufbar: eigene Tarnungen und Feldzeichen, Startwetter, Einsatzarchiv und Einsatzakte. Einmalig bezahlt, ohne Vorteil im Gefecht; in TestFlight wird nichts abgebucht
- Nach deiner ersten gewonnenen Runde bietet das Spiel das Paket einmal an; danach steht es auf der Kontoseite, mit „Käufe wiederherstellen“ daneben
- Website und Store-Texte nennen das eine freiwillige Paket und sind wieder aktuell
- Die Website führt direkt zum offenen Test bei Google Play; einer Gruppe muss vorher niemand mehr beitreten
- Spielregeln für Rufnamen und faires Spiel samt Meldeweg, im Spiel und auf der Website; das Impressum nennt eine Telefonnummer, und die Rechtsseiten gibt es auch auf Englisch

## 1.11.5 (36) – 2026-12-23

- Ein Sieg gegen andere zählt für die Wertung erst, wenn auch das Spiel des Unterlegenen die Niederlage meldet. Fehlt diese Bestätigung, etwa weil jemand vorher gegangen ist, bleibt deine Wertung, wie sie war; der Rest der Runde zählt wie bisher
- Am Rundenende kann die Wertung deshalb einen Moment später steigen, sobald die Bestätigung da ist
- Runden gegen Gäste bewegen die Wertung nicht mehr, weder nach oben noch nach unten
- Die Geräte prüfen strenger, wie schnell die anderen Panzer unterwegs sind. Wer nur kurz hängt, hat genug Luft
- Bricht ein Panzer in einer Runde immer wieder die Regeln, bestätigt dein Spiel seinen Sieg nicht
- Einen Server, der jede Runde mitrechnet, gibt es weiterhin nicht: Schummeln wird schwerer, aber nicht unmöglich
- Wer gewonnen hat und danach noch von einer fliegenden Granate getroffen wird, bleibt Sieger: Der Endbildschirm springt nicht mehr auf Niederlage
- Nach einer sehr kurzen Runde nimmt „Neues Spiel“ wieder alle im Raum mit; bisher konnte jemand in der Lobby stehen bleiben
- Es können viel mehr Räume gleichzeitig spielen, die Meldung „Alle Räume belegt“ kommt deutlich seltener

## 1.11.4 (35) – 2026-12-17

- Ein TestFlight-Build ohne Käufe, zum Testen
- Die Einstellungen zeigen oben, ob dieses Gerät die Vollversion hat oder was sie kostet, mit Kaufen und Wiederherstellen direkt dort (nur wo Käufe an sind)
- Der Raum-Schritt der Gefechtsauswahl lässt unter seinen Knöpfen keinen leeren Streifen mehr

## 1.11.4 (34) – 2026-12-15

- Die Kamera hält deinen Panzer im Blick, wenn ein Menü oder eine Karte die Bildmitte verdeckt: das Verteidigungs-Menü, der Countdown und die Frage zum Verlassen, auch am Rand des Feldes
- Die Bauliste in der Verteidigung bleibt stehen: Eine neue Zeile zum Aufrüsten schiebt die Geschütze nicht mehr nach unten, und das Menü verrutscht nicht mehr, wenn eine Welle startet oder sich die Münzen ändern
- Geschütze, die dort nicht stehen können, wo dein Panzer ist, sind ausgegraut und nennen den Grund, etwa auf der Straße oder zu nah am Geschütz
- Treffer auf Soldaten und Hubschrauber zählen, die Trefferquote in der Verteidigung zeigt also mehr als 0 %
- Nach dem Verlassen einer Runde geht es zurück in den Raum; Gäste finden auf dem Endbildschirm einen klaren Weg zurück, und wer ausgeschieden ist, erfährt, worauf er wartet
- Gems, die nichts bewirken würden, bleiben im Inventar, die Warnung bei knapper Munition kommt einmal, und jede volle Kiste sagt „Inventar voll“
- Die Einführung nennt die Spielweisen wie die Startseite, startet von ihrer letzten Karte eine Runde und überspringt bei einem späten Tipp keine Karte mehr
- Game-Center-Banner für schon vollständige Abzeichen erscheinen nicht mehr bei jedem Start

## 1.11.3 (33) – 2026-12-15

- Game Center auf iPhone, iPad, Mac und Apple TV: Die zehn Abzeichen werden Erfolge, Wertung, Erfahrung und gehaltene Wellen in der Verteidigung kommen auf drei Bestenlisten. Dorthin geht nur, was der Server gewertet hat; Gäste erhalten die Abzeichen, die eine einzelne Runde zeigt, ohne Bestenlisten.

## 1.11.2 (32) – 2026-12-14

- Das Übernehmen in der Einweisung springt nicht mehr: Panzer, Gegner und Sticks bleiben, wo die Vorführung sie hatte, und der Zielkreis wächst ein, markiert mit Fahne und einer Linie vom Panzer, die Aufgabe direkt darüber.

## 1.11.1 (31) – 2026-12-14

- Die Karriere öffnet als Blatt, das sich bis zur Leiter aller Ränge
  hochziehen lässt, mit den EP je Rang und den Fahrzeugen und Tarnungen, die
  er freischaltet; die Pilotenkarte hat die runde Form der Karten daneben
- Die Einweisung behält ihren Text, wenn man Stick oder Tasten übernimmt,
  statt die Karte zusammenzuklappen, als käme schon der nächste Schritt
- Die Fahrzeuge hinter der Startseite fahren nicht mehr übereinander

## 1.11.0 (30) – 2026-12-14

- EP folgen der Stufe der CPU-Panzer: Eine Runde gegen sie zählt auf
  Leicht ×0,75, auf Mittel ×1 und auf Schwer ×1,5; die Stufenwahl sagt
  es dazu. Runden nur mit Menschen und die Verteidigung bleiben bei ×1
- Nach der ersten gewonnenen Runde bietet der Ergebnisbildschirm einmal das
  Kommandeur-Paket an, mit Store-Preis, Kaufen, Wiederherstellen und
  „Später“; nie während des Spiels und nur, wo das Gerät kaufen kann
- Hat ein Kommandeur als Gastgeber den Himmel gewünscht, sehen es alle im
  Countdown: „★ Himmel gewünscht von <Name> (Kommandeur)“

## 1.10.2 (28) – 2026-12-11

- Das Kommandeur-Paket ist käuflich: ein Paket mit allen sechs Vorteilen.
  Ein Kauf gilt auf der Plattform, auf der er gemacht wurde, ohne Prüfung
  auf dem Server und ohne Bindung ans Spielkonto; auch Gäste können kaufen,
  und „Käufe wiederherstellen“ holt das Paket auf ein anderes Gerät
  derselben Plattform
- Das Copyright unter macOS nennt Kalkar IT Solutions

## 1.10.1 (27) – 2026-12-11

- Spielen in der Nähe ist sicherer: Eine Einladung beweist den Code, statt
  ihn mitzuschicken, und Nachrichten einer Kopplung tragen ein Siegel aus
  ihrem Code. Wer als Gast in einem offenen Raum neben einem gekoppelten
  Handy sitzt, kann die Kopplung nicht mehr mitlesen und den Panzer nicht
  steuern. Geräte mit 1.10.0 finden diese in der Nähe nicht mehr
- Ein Handy, das auf den direkten Weg wechselt, gibt seinen Anteil am
  Realtime-Budget sofort zurück
- In der Warteschlange behält eine fehlende Antwort des Servers den Platz,
  statt hineinzugehen und wieder abgewiesen zu werden

## 1.10.0 (26) – 2026-12-10

- Das Impressum nennt Kalkar IT Solutions als Betreiber und zeigt die
  Umsatzsteuer-Identifikationsnummer
- Alles aus Build 25 darunter

## 1.10.0 (25) – 2026-12-10

- Neues App-Icon im Stil von Bahnbaron: der Keiler aus dem Spiel auf einem
  Feldweg vor dunklem Nachtfeld, auch im Top-Shelf des Apple TV, in
  Nachrichten und auf dem Startbildschirm.
- Menüs und HUD folgen Spielwerk, dem gemeinsamen Aussehen der Spiele von
  Kalkar IT: rundere, schwebende Platten, dazu
  dieselben Einstellungen (Ton, Sprache, Einführung) und dieselbe
  Kopplungskarte wie in Bahnbaron
- Eine neue Startseite: ein Gefechtsfeld mit Fahrzeugen auf Streife
  hinter einer Platte, mit einem Hauptknopf, der sofort ein Gefecht
  allein startet, und den drei Spielarten darunter; Räume, Bestenliste
  und Abzeichen öffnen sich von dort
- Der Name des Spiels auf der Startseite steht in Playfair, der Schrift,
  die die Spiele von Kalkar IT für ihre Namen teilen
- Eine Runde wird Schritt für Schritt eingerichtet statt auf einer
  langen Seite: mit wem (allein oder mit anderen, bei jeder Spielart)
  und in welchen Teams, Einsatz und Gelände, Panzer und, mit anderen,
  der Raum
- Am Handy ist das Bau-Menü der Verteidigung eine Liste mit Namen: wofür
  ein Geschütz ist, was es kostet und warum es noch nicht geht, unter
  Knöpfen mit den Worten Bauen und Panzer statt zweier Symbole
- Teams gibt es in drei Größen, 2, 3 oder 4 je Seite, im Gefecht und im
  Fahnenraub; CPU-Panzer füllen beide Seiten darauf auf
- Texte stehen in normaler Schreibweise statt in Großbuchstaben, in Menüs,
  HUD und Hinweisen
- Die Einweisung erklärt drei Dinge mehr: das Sperrgebiet, das jede Runde
  beendet, die Regeln beim Fahnenraub und die Wege, zusammen zu spielen
  (Raumcode, Geräte in der Nähe, zu zweit an einem Bildschirm, Handy als
  Controller)
- Die Fahrzeuge stehen in einem Raster nach ihrer Anzahl: zwei mal zwei,
  drei über zwei oder drei mal drei, nie drei und ein einzelnes darunter
- Mit Sticks auf dem Bildschirm liegt das Inventar auf quer gehaltenen
  Handys und Tablets als Reihe unter den Anzeigen, statt in den Fahr-Stick
  zu laufen
- Impressum, Datenschutz und Lizenzen stehen statt am Fuß der Startseite in den Einstellungen; die Zeile „ein Projekt von regetskcob“ entfällt.

## 1.9.0 (24) – 2026-11-22

- Feindliche Jets halten mehr aus (150 statt 80 Panzerung), werfen vier
  Bomben und fliegen dorthin, wo deine Geschütze am dichtesten stehen,
  Flak zuerst
- CPU-Panzer auf „schwer“ zielen genauer und schießen schneller; allein auf
  „leicht“ erfasst die Zielhilfe nur noch nahe Panzer
- Wer schon da war, findet die Einweisung als kleines „?“ neben dem
  Konto-Knopf auf der Startseite
- Ton auf iPhone, iPad, Mac und Android läuft über einen Mischer, späte
  Verteidigungswellen behalten ihre Bildrate
- In der Nähe: iPhone, iPad, Mac und Apple TV im selben Zimmer spielen
  direkt von Gerät zu Gerät, ohne Server und ohne Internet; so einen Raum
  öffnest oder suchst du auf der Startseite unter „In der Nähe“
- Ein Handy als Controller neben seinem Apple-Bildschirm steuert ihn
  direkt, mit weniger Verzögerung, und der Raum behält seine CPU-Panzer
- Andrang zum Start: Sind alle Räume des Servers belegt, wartet, wer in
  einen Raum kommt, in einer Warteschlange statt abgewiesen zu werden, sieht
  seinen Platz und eine ungefähre Wartezeit und kommt von selbst in den
  Raum, sobald er dran ist
- Store-Texte ohne den Hinweis auf das neue Design von 1.8.0, die
  Lizenzangaben nennen die Schriften Horizont Sans, Horizont Mono und
  Literata

## 1.8.3 (22) – 2026-11-13

- Vorbereitet, in jedem Build noch aus: zwei Pakete statt einem, getrennt oder
  zusammen zu kaufen, beide ohne Vorteil im Gefecht. Unterstützer (2,99 €): vier
  exklusive Tarnungen, ein Feldzeichen auf dem Panzer, ein Ehrenzeichen in der
  Raumliste. Kommandeur (7,99 €): Der Gastgeber bestimmt Startwetter und
  Tageszeit für den ganzen Raum, dazu ein Einsatzarchiv der letzten zehn Runden
  und die Bilanz je Fahrzeug
- Menüs in der weichen Stufe von Horizont (Horizont 0.13.2): rundere Ecken,
  ruhigere Umrisse, Abschnittskennungen in Mona Sans statt Mono. Die gewählte
  Option einer Auswahlzeile und der offene Reiter im Laden der Verteidigung
  sind eine Tönung mit Häkchen und halbfettem Wort, ohne Linie am Fuß, damit
  sie neben dem Fokus auf dem Fernseher erkennbar bleiben. Das HUD einer
  laufenden Runde behält seine kräftigen Umrisse und Mono-Werte
- Gebaut mit aktuellen Werkzeugen: Flutter 3.47.9 auf allen Plattformen,
  neuere Plugins für QR-Scanner und Käufe. Auch die Landingpage nimmt Rahmen
  und Schriften aus Horizont 0.13.0
- Build 21 und die Web-Version vom 12. November hatten einen neueren
  Supabase-Client, der Spielnachrichten in anderer Form übergibt: Spieler in
  einem Raum sahen einander nicht mehr. Build 22 nimmt wieder den Client von
  1.8.2, und ein Test hält die Form fest

## 1.8.2 (19, Google Play 20) – 2026-10-29

- Panzer fahren etwas langsamer, vorwärts wie rückwärts um etwa ein
  Zehntel, damit Runden weniger hektisch wirken
- Die Lizenzbedingungen nennen das Designsystem Horizont unter der
  MIT-Lizenz und seine Schriften mit ihren neuen Namen, Horizont Sans und
  Horizont Mono, zugeschnitten aus Mona Sans und Monaspace
- Die Live-Aktivität samt Dynamic Island ist entfallen: iOS zeigt sie nur,
  solange das Spiel im Hintergrund liegt, sie erschien also erst nach der
  Runde mit alten Werten. Das Ergebnis für den iMessage-Chat bleibt
- Menüs auf Horizont 0.9.0: Die gewählte Option einer Auswahlzeile ist
  Horizonts Auswahl und sagt Screenreadern, dass sie gewählt ist, Abstände
  liegen auf dem Raster, und große Werte wie der Raumcode nehmen eine
  Größe der Typo-Skala
- Auf dem Fernseher sind die Menüs etwas größer (1,5) und halten einen
  sicheren Rand zum Bildschirmrand, das HUD bleibt darin in den Ecken;
  Symbolknöpfe stehen in Textfarbe, der Akzent markiert nur Gewähltes
- Die Browserleiste des Web-Spiels nimmt den Seitengrund an, hell oder
  dunkel
- Das Web-Spiel lädt nichts mehr von Google: Renderer und Ersatzschriften
  kommen von panzergefecht.de selbst
- Die Apps tragen Apples Privacy Manifests, und die Datenschutzerklärung
  nennt alle Plattformen, Google Play und den Online-Zähler

## 1.8.1 (18) – 2026-10-27

- Der Browser-Tab von Spiel und Landingpage zeigt wieder das App-Icon
  statt der Horizont-Glyphe
- Die Minimap folgt wieder der Runde: Panzer, Geschütze, Flugzeuge und
  Kisten bewegen sich darauf, statt dass das Bild nach dem ersten Frame
  stehen bleibt
- Panzer anderer Spieler halten an, wenn von ihnen nichts mehr kommt,
  statt geradeaus übers Feld weiterzufahren, wie nach einer verlorenen
  Schlacht auf dem Endbildschirm
- Ein Panzer, den eine einzige schwere Granate oder Explosion zerstört,
  ist für alle sofort zerstört, sodass die Runde mit ihrem Ergebnis endet,
  statt dass die anderen acht Sekunden auf ein noch fahrendes Wrack warten

## 1.8.0 (17) – 2026-10-26

- Panzergefecht hat eine eigene Adresse: Spiel, Raum-Links und QR-Codes
  zeigen jetzt auf <https://panzergefecht.de/play/>, und früher geteilte
  Links öffnen weiter die App
- Neues Aussehen nach dem Designsystem Horizont, im Spiel und auf der
  Landingpage: ruhige Olivflächen mit Haarlinien, Signalgelb nur für die
  eine Hauptaktion und die Auswahl, neue Schriften und jede Zahl in
  Monaspace
- Neues App-Icon auf allen Plattformen, dazu passend Startbildschirme, Top
  Shelf des Apple TV, Banner von Android TV und die iMessage-Icons: der
  Panzer von der Seite auf dem Horizont
- Jedes Symbol in Menüs, HUD, Kisten, Tutorial, Fernseher und Uhr kommt
  aus Horizonts schlankem, kantigem Satz
- Der Warteraum wie im Entwurf: der Raumcode groß, die Besatzungen mit
  Zahl, die Fahrzeuge als Karten mit ihren Werten als Balken; auf dem iPad
  nutzt er hochkant wie quer den ganzen Bildschirm
- Auf iPhone, iPad und Mac öffnen Konto löschen, Steuerung und
  Kopplungscode als Dialoge des Systems
- Infanterie geht in der Verteidigung über die Brücken statt durch den
  Fluss
- NEUES SPIEL des Gastgebers nimmt alle mit, die noch auf dem
  Rundenende stehen, statt Gäste im Warteraum zurückzulassen
- Auf dem Fernseher ist die Anmelde-Karte der Startseite ein Fokus-Halt
  statt zwei, und Impressum und Datenschutz nennen info@panzergefecht.de
  als Kontakt
- Wer nach einem Verbindungsabbruch zurückkommt, schließt den Raumkanal
  nicht mehr gleich wieder, und Apple Watch und Fokusrahmen des Apple TV
  laufen ruhiger

## 1.7.0 (15) – 2026-10-18

- Die geschlossene Zone eines Gefechts hält 30 Sekunden und zieht sich
  dann ganz zusammen, mit jeder Sekunde mehr Schaden, so endet jede Runde
- Ein Gefecht, das allein im Raum beginnt, füllt sich mit CPU-Panzern auf,
  statt ohne Gegner weiterzulaufen
- Jede abgewehrte Welle nach der achten bringt in der Verteidigung 30
  Erfahrung, 15, wenn der Stützpunkt am Ende fällt
- Die Kamera fährt über den Rand des Verteidigungsfelds hinaus, so
  verdeckt das Feld oben weder Panzer noch Kisten
- Die deutschen Texte sagen überall „Gewonnen“ statt „Sieg“, vom
  Rundenende über die Bestenliste bis zur Uhr und zur Live-Aktivität
- Raum-Links aus dem Web öffnen die Mac-App, und ein Mac zählt nie als
  Handy, wie klein sein Fenster auch ist

## 1.6.1 (13) – 2026-10-12

- Auf dem Apple TV öffnet die Menü-Taste ein Rundenmenü: in der
  Verteidigung das Feld mit allen Geschützen und Upgrades, und immer den
  Weg hinaus, mit Wischen gewählt und per Klick oder Play/Pause gedrückt
- Zielhilfe und Kameraden nehmen sich einen Hubschrauber vor, wenn sonst
  nichts in Reichweite ist, so hält der letzte Hubschrauber eine Welle
  nicht mehr ewig offen
- Die Steuerungskarten der Einführung lassen sich auf dem Fernseher mit
  Fernbedienung und Controller ausprobieren, ein Klick drückt die Taste im
  Fokus
- Textfelder auf dem Fernseher öffnen die Tastatur erst per Klick, und die
  Kontoseite zeigt, dass die Anmelde-Mail unterwegs ist
- CPU-Panzer, die sich an einem Gebäude am Inselufer vorbeidrücken, werden
  nicht mehr ins tiefe Wasser geschoben

## 1.6.0 (12) – 2026-10-11

- Zwei neue Gelände: der Bergwald mit dichtem Wald, Geröll und Hügeln,
  und die Inseln mit mehr Wasser als Land, verbunden durch Holzbrücken,
  mit Flachwasser, durch das Panzer langsam waten
- Zwei neue Karten für die Verteidigung, Flussufer und Haarnadel, und ein
  neuntes Fahrzeug ab Stufe 6: der Igel, ein Raketenwerfer mit vier
  Raketen je Salve, ab Welle 6 auch auf der Gegnerseite
- CPU-Panzer fahren, was die Menschen in der Runde fahren, so trifft jede
  Stufe auf ihresgleichen; bei Rot gegen Blau wird verteilt, wer auf AUTO
  steht, sodass Neulinge mit Erfahrenen zusammen spielen
- Wenn CPU-Panzer mitspielen, dann mindestens so viele wie Spieler; sie
  gleichen zu kleine Teams aus, auf beiden Seiten in denselben Fahrzeugen,
  und Kameraden in der Verteidigung fahren die Fahrzeuge ihrer Welle
- Niemand kann mehr in fremdem Namen spielen: Jede Nachricht trägt ein
  Zeichen, das nur ihr Absender setzen kann, und wer einen Raum leitet,
  sagt der Server
- Verlässt der Gastgeber einer Verteidigung die Runde endgültig, übernimmt
  der nächste Spieler Wellen, Stützpunkt und Geschütze; Runden gegen
  CPU-Panzer zählen für die Zeit, die der Server gemessen hat
- Mörser und Haubitzen halten ihre Granaten dorthin vor, wo das Ziel sein
  wird, so hält ein Mörser Panzer auf der Straße auf
- Eine Wiederholung kann die ganze Karte von oben zeigen (*Gesamtkarte*
  oder die Taste M)
- Gäste sehen im Warteraum Schwierigkeit, Gelände und Teams des
  Gastgebers, und alles heißt überall gleich: Münzen, Geschütze und
  Aufrüstung
- Korrekturen: Ein Warteraum schließt sich nach einer Pause im
  Hintergrund-Tab nicht mehr, die Startseite bleibt ruhig, Töne kommen in
  einer vollen Verteidigung nicht mehr zu spät, und ein zweiter Daumen
  übernimmt einen Stick

## 1.5.0 (11) – 2026-10-11

- Gräben sind besetzt: drei Schützen und ein MG feuern auf Soldaten und
  Panzer, jeder zielt selbst und blickt dorthin, woher der Feind kommt, und
  ab Welle 4 trägt einer eine Panzerfaust; auf der Straße liegt ein Graben
  quer von Rand zu Rand, Panzer beider Seiten kriechen darüber und bleiben
  danach kurz langsam, und feindliche Granaten setzen ihm jetzt zu
- Fußgruppen patrouillieren, statt auf ihrem Platz zu stehen, und pirschen
  sich an feindliche Panzer und Soldaten heran, die in Sicht kommen
- Stufen dauern länger: jede Stufe beginnt bei 0 und braucht den Schritt,
  den die Karte früher als Summe zeigte, und die Karte zählt innerhalb der
  Stufe
- Der letzte feindliche Hubschrauber einer Welle kommt zu den Verteidigern,
  statt weit draußen zu warten, und Panzergranaten treffen ihn etwas härter
- Der Verteidigungsladen markiert nach dem Kauf nichts mehr: Knöpfe sind
  nur hell, wenn das Geld reicht, sonst blass; Bauen sagt, wofür Geschütz
  oder Graben gut ist, und ein Hinweis meldet, sobald das Geld reicht
- Geschütze und Soldaten halten auf Soldaten vor, die quer durch ihr Feuer
  laufen
- Der Knopf zum Beenden der Wiederholung sitzt in der Leiste neben dem
  nächsten Panzer
- Konto löschen steht ganz unten auf der Kontoseite

## 1.4.1 (10) – 2026-10-11

- Tablets nutzen ihren Bildschirm in den Menüs: Startseite und Warteraum
  beginnen oben und nehmen die ganze Breite, zwei Spalten, wo Platz ist,
  Fahrzeugkarten wachsen mit, die Balken stehen daneben
- Große Tablets wie das 13"-iPad zeigen die Menüs größer, wie das HUD
- Das Konto ist eine eigene Seite mit zwei Spalten statt eines Fensters,
  das scrollte, und hat nur einen Weg zum Schließen
- Ein Sprachwechsel erreicht sofort jeden Text, auch die Rechtslinks und die
  Seiten unter dem Konto
- Tablets zeigen keinen Vibrationsschalter mehr, für den ihnen der Motor
  fehlt

## 1.4.0 (9) – 2026-10-10

- Ruhiger, schlanker Look: Rahmen nur noch an den äußeren Flächen, rahmenlose
  Kästen für Modi, Abschnitte und Panzerkarten, feine Linien an Knöpfen,
  umrissene kleine Symbole
- Konto: Den Rufnamen speichert der Haken oder Enter, die Registrierung
  übernimmt diesen Namen, die Sprache sitzt in der Titelzeile
- Gäste finden die Anmeldung auf einer Karte der Startseite
- Wer in einer verlorenen Schlacht länger durchhält, bekommt Erfahrung und
  sieht seinen Platz
- Das Handy als Controller trägt den ganzen Laden der Verteidigung
- Nur die App auf einem Handy wird Controller, nie ein Tablet oder Browser
- Zu zweit an einem Bildschirm: Jede Hälfte trägt ihre Teamfarbe
- CPU-Panzer sehen nachts, im Nebel und im Sand nicht weiter als Menschen
- Geräusche werden mit der Entfernung leiser, lange Verteidigungsrunden
  laufen flüssiger, Räume sind gegen Fluten, gefälschte Nachrichten und kurze
  Aussetzer geschützt
- Apple Watch: jeder Modus allein gegen CPU-Panzer, gewertet für das Konto
  auf dem iPhone

### Korrekturen

- Konto: Das E-Mail-Feld bietet die gespeicherte Adresse an, die Tastatur
  bleibt nach dem Schließen nicht mehr stehen, der Sprach-Chip folgt einem
  Tipp, die Beschriftung des Rufnamens wird nicht mehr abgeschnitten
- Räume: ein Host, wenn ein Browser seinen Raum in zwei Tabs öffnet, Gäste
  sehen im Warteraum den Modus des Hosts, Spieler über einen Raum-Link zählen
  zum Realtime-Budget, ein iPad mit zwei gekoppelten Handys flutet den Server
  nicht mehr
- Geteilter Bildschirm: startet erst, wenn der zweite Spieler in der Runde
  ist (keine leere Hälfte), Rahmen in Teamfarben, gleicher Modus und gleicher
  Endbildschirm für beide, benannter zweiter Spieler, auf Handys nie
  angeboten
- HUD: Die Zielhilfe bleibt an, wenn das HUD neu aufgebaut wird, eine
  Berührung holt die Sticks über einem Controller zurück, Gegnerpfeile zucken
  nicht mehr und rutschen nicht mehr über Anzeigen, Karte und Flächen, das
  Inventar weicht auf Tastatur-Bildschirmen der Verteidigungsleiste,
  Hinweise lassen die Sticks frei
- CPU-Panzer fahren die Fahrzeuge ihrer Stufe und greifen nach dem sanften
  Start an, Nichtstun gewinnt also nicht mehr
- Statistik: Die Trefferquote bleibt bei höchstens 100 %, eine
  Wertungsänderung von null wird ausgeblendet, die Bestenliste blendet leere
  und Gast-Zeilen aus und springt nicht mehr
- Der Startknopf bleibt an seinem Platz, wenn eine Wiederholung erscheint,
  die zuletzt gewählte Schwierigkeit bleibt auf dem Gerät gespeichert
- Fern-Reparaturen, Schnellfeuer und das Aufsammeln von Kisten werden auf
  Machbarkeit geprüft
- Das Motorgeräusch wird nicht mehr doppelt freigegeben

### Penetrations- und Lasttest ([#12](https://github.com/regetskcob/wargame/issues/12))

- Räume begrenzen Nachrichten pro Absender und Art und prüfen, was
  ankommt: gefälschte Rundenstarts, Raumschließungen, Explosionen, Granaten,
  endlose Geschwindigkeiten und Fluten erfundener Panzer, Flugzeuge, Drohnen,
  Geschütze, Truppen oder Gegenstände kommen nicht mehr durch
- Wer bis zu sechs Sekunden aussetzt, behält Panzer, Geschütze und als Host
  die Verteidigung; Tode von vor einer Revanche zählen nicht mehr
- Ein Erbauer erfährt jetzt, wenn der Host sein Geschütz zerstört hat
- Rufnamen verlieren unsichtbare und Rechts-nach-links-Zeichen
- Migration 0018: Realtime-Plätze unter einem Budget aus der Datenbank,
  gewertete Gegner nur, solange sie online sind, Abschüsse und Schaden an die
  Zeit seit der letzten Runde gebunden, höchstens 300 Runden am Tag,
  Abzeichen mit der Serverzeit gestempelt
- Wer über einen Raum-Link kommt, zählt zum Realtime-Budget
- Lange Verteidigungsrunden häufen keine gefallenen Soldaten, Krater,
  Flecken, Wracks und Wiederholungs-Positionen mehr an
- Schnelleres Zeichnen: Auf einem iPad Pro 2018 stieg eine Verteidigung in
  Welle 30 von etwa 65 auf 95 fps
- Ein zweites Handy, das während der Ergebnisse gekoppelt wird, hinterlässt
  keine leere Hälfte mehr, und das Inventar hält sich von der Bauleiste der
  Verteidigung fern

## 1.3.0 (8) – 2026-10-10

- Aus iMessage einen Chat in einen Raum einladen, das Rundenergebnis
  erscheint dort
- Fahnenraub zu zweit an einem Bildschirm, miteinander oder gegeneinander
- Das iPhone vibriert mit dem Spiel (abschaltbar)
- Teamrunden färben jeden Panzer rot oder blau
- Die Flak stoppt Jets mit Annäherungszünder, die Verteidigung ist neu
  ausbalanciert
- Die Bestenliste zählt Punkte statt nur der Elo-Wertung
- Ein sanfter Start für neue Spieler, und die Startseite wartet nicht mehr
  auf den Server
- Auf hochkant gehaltenen Handys sitzt die Zielhilfe direkt über dem
  Ziel-Stick

## 1.2.1 (7) – 2026-10-09

- Fahnenraub als vierter Modus, Rot gegen Blau mit CPU-Panzern auf beiden
  Seiten
- Tankstellen und Munitionsdepots füllen den Panzer auf und fliegen bei
  Treffern in die Luft
- Eine laufende Runde lässt sich nach kurzer Rückfrage verlassen
- Fahrzeuge tragen Tiernamen
- Die Bestenliste passt auf ein Handy
- Aufgeräumteres Starten, Beitreten und Einweisen

## 1.2.0 (6) – 2026-10-09

- Die Apple-Watch-App ist in jedem Build eingebettet und geprüft (Build 5
  war ohne sie hinausgegangen), gebaut von `tool/archive_ios.sh`
- Neue Store-Screenshots auf Deutsch und Englisch
- Store-Beschreibung auf den aktuellen Funktionsumfang gebracht

## 1.1.0 (3–5) – 08.10.2026 bis 09.10.2026

- Eine Apple-Watch-Version des Spiels
- Ein Handy wird per QR-Code zum Controller des Spiels auf Computer oder
  Tablet
- Zu zweit an einem Bildschirm im Browser und auf dem iPad, ohne
  Realtime-Kosten
- Räume folgen dem, was der Supabase-Plan trägt (vier Piloten, ein
  gemeinsames Last-Budget), und sagen, wenn alle belegt sind
- Das Spiel bleibt allein spielbar, wenn der Server es abweist
- Aufgeräumterer Warteraum und Einstellungen
- Builds mit zusammengeklebten dart-defines brechen in Xcode ab (Build 4
  erreichte deswegen den Server nicht)

## 1.0.0 (1–2) – 2026-10-08

- Die erste Version für iPhone und iPad
- Einzelspieler, Mehrspieler und Verteidigung
- Acht Fahrzeuge
- Touch-Steuerung mit Zielhilfe, hochkant und quer
- Konten per E-Mail mit Rang, Wertung und Abzeichen; Gäste spielen ohne
  Wertung
- Build 2: das Handy als Controller
