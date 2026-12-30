// Impressum, privacy notice and licence terms of the game. Plain Dart without
// Flutter, so the in-game dialog and tool/legal_pages.dart, which writes the
// pages at /impressum/, /datenschutz/ and /lizenzen/ next to the web build,
// share one text.

class LegalBlock {
  const LegalBlock(this.heading, this.body);

  final String? heading;
  final String body;
}

const _owner =
    'Daniel Bocksteger\n'
    'Kalkar IT Solutions\n'
    'Kirchstraße 42\n'
    '47546 Kalkar\n'
    'Deutschland';

const _mail = 'hi@panzergefecht.de';
const _phone = '+49 157 81286921';

/// VAT identification number (USt-IdNr.) for the Impressum, § 5 (1) no. 6
/// DDG. Empty until the tax office issues it; the line only shows once it is
/// set, so filling it in is the whole change on launch day.
const vatId = 'DE466825530';

/// Whether the apps sell anything (docs/purchases.md). On since 1.10.2 (28),
/// the first store build with `PURCHASES=true`: it adds the purchase paragraphs to
/// the privacy notice and the licence terms and drops "non-commercial" from
/// the Impressum. The texts never depend on the build, so the web pages say
/// the same as every app.
const purchasesOffered = true;

/// Whether the source code is under the MIT licence
/// (docs/open-source/README.md). Off until every author agreed; it changes
/// the licence page only, together with the files at the root.
const openSourced = false;

const imprint = [
  LegalBlock('Angaben gemäß § 5 DDG', _owner),
  LegalBlock('Kontakt', 'E-Mail: $_mail\nTelefon: $_phone'),
  if (vatId != '')
    LegalBlock(
      'Umsatzsteuer-ID',
      'Umsatzsteuer-Identifikationsnummer gemäß § 27a Umsatzsteuergesetz: '
          '$vatId',
    ),
  LegalBlock(
    'Verantwortlich für den Inhalt nach § 18 Abs. 2 MStV',
    'Daniel Bocksteger, Anschrift wie oben',
  ),
  LegalBlock(
    null,
    purchasesOffered
        ? '\nPanzergefecht ist kostenlos spielbar; in den Apps gibt es '
              'freiwillige Käufe ohne spielerischen Vorteil. Es steht in '
              'keiner Verbindung zu Streitkräften oder Fahrzeugherstellern.'
        : '\nPanzergefecht ist ein privates, nicht kommerzielles Spiel. Es '
              'steht in keiner Verbindung zu Streitkräften oder '
              'Fahrzeugherstellern.',
  ),
];

const privacy = [
  LegalBlock(
    'Verantwortlicher',
    '$_owner\nE-Mail: $_mail\n\n'
        'Diese Erklärung gilt für die Website panzergefecht.de mit dem Spiel '
        'im Browser und für alle Apps: iPhone, iPad, Mac, Apple Watch, '
        'Apple TV, Android, Wear OS und Android TV sowie die '
        'iMessage-Erweiterung.',
  ),
  LegalBlock(
    'Bereitstellung des Spiels',
    'Die Dateien des Spiels liegen bei GitHub Pages (GitHub Inc., USA). '
        'Beim Aufruf verarbeitet GitHub technisch notwendige Zugriffsdaten, '
        'darunter die IP-Adresse, um die Seite auszuliefern und gegen '
        'Missbrauch zu schützen. Das Spiel bringt alle Programmteile und '
        'Schriften selbst mit und lädt nichts von Servern Dritter. '
        'Rechtsgrundlage ist Art. 6 Abs. 1 lit. f '
        'DSGVO, unser Interesse ist ein funktionierendes und sicheres Spiel.\n\n'
        'Die Apps lädst du aus dem App Store von Apple oder aus Google Play. '
        'Für Download und Updates gelten die Datenschutzbestimmungen von '
        'Apple bzw. Google. Wir erhalten dabei keine Daten über dich, nur '
        'zusammengefasste Zahlen wie Downloads und, wenn du es in den '
        'Einstellungen deines Geräts erlaubt hast, Absturzberichte ohne '
        'Bezug zu deiner Person. Die Apps bringen ihre Schriften mit und '
        'laden nichts von Google.',
  ),
  LegalBlock(
    'Spielkonto und Spielstände',
    'Für Spielstände, Bestenliste und Mehrspieler nutzt das Spiel Supabase '
        '(Supabase Inc.) mit Servern in Irland (EU). Beim ersten Start wird '
        'ein anonymes Gastkonto mit einer zufälligen Kennung angelegt. Dazu '
        'werden gespeichert: dein Rufname und das gewählte Fahrzeug mit '
        'Tarnung. Gäste spielen ohne Wertung. Mit einem Konto kommen '
        'Spielstatistiken (gespielte und gewonnene Runden, Abschüsse, Schaden, Treffer, '
        'Überlebenszeit), Erfahrung, Rang, Wertung, Abzeichen und die '
        'Ergebnisse einzelner Runden dazu. Rechtsgrundlage ist Art. 6 Abs. 1 '
        'lit. b DSGVO, denn ohne diese Daten lässt sich das Spiel mit '
        'Fortschritt und Bestenliste nicht anbieten.',
  ),
  LegalBlock(
    'Öffentlich sichtbar',
    'In der Bestenliste stehen dein Rufname, deine Wertung und deine '
        'Statistiken für alle sichtbar. Öffnest du einen öffentlichen Raum, '
        'erscheint dein Rufname in der Raumliste. Wähle deshalb einen '
        'Rufnamen, der nicht deinen echten Namen enthält, wenn du das nicht '
        'möchtest.',
  ),
  LegalBlock(
    'Mehrspieler',
    'Während einer Runde gehen Positionen, Schüsse und ähnliche '
        'Spielereignisse sowie dein Rufname, Fahrzeug und Team über Supabase '
        'Realtime an die anderen Spieler im selben Raum. Diese Nachrichten '
        'werden nur weitergereicht und nicht dauerhaft gespeichert. Die '
        'Wiederholung der letzten Runde bleibt nur auf deinem Gerät.\n\n'
        'Solange das Spiel läuft, meldet es einmal pro Minute, dass du online '
        'bist und ob du gerade in einer Runde spielst. Daraus zählen Spiel und '
        'Widget „Piloten online“, wie viele gerade spielen; wer das ist, sieht '
        'niemand. Der Eintrag wird spätestens einen Tag nach der letzten '
        'Meldung gelöscht.',
  ),
  LegalBlock(
    'Kamera (nur in den Apps)',
    'Um einem Warteraum per QR-Code beizutreten, kannst du in der App die '
        'Kamera öffnen. Das Bild wird nur auf deinem Gerät nach dem Code '
        'durchsucht, weder gespeichert noch übertragen. Die App fragt vorher '
        'um Erlaubnis, du kannst sie in den Einstellungen jederzeit '
        'zurücknehmen und den Raumcode stattdessen eintippen.\n\n'
        'Unter Android erkennt Google ML Kit den Code. ML Kit arbeitet auf '
        'dem Gerät, meldet aber Kennzahlen zu Nutzung und Leistung der '
        'Erkennung sowie Angaben zu Gerät und App an Google (Google LLC, '
        'USA), etwa um Fehler zu beheben. Kamerabilder sind nicht darunter. '
        'Rechtsgrundlage ist Art. 6 Abs. 1 lit. f DSGVO, unser Interesse ist '
        'eine verlässliche Code-Erkennung. Unter iOS übernimmt das '
        'Betriebssystem die Erkennung.',
  ),
  LegalBlock(
    'Einladen über iMessage (nur iPhone und iPad)',
    'Über die iMessage-Erweiterung schickst du eine Einladung in einen '
        'Chat. Sie enthält den Raumcode, den Spielmodus und nach der Runde '
        'dein Ergebnis und geht wie jede Nachricht über Apples iMessage an '
        'die Personen im Chat; wir sehen davon nichts. Das Ergebnis reicht '
        'die App nur über einen gemeinsamen Speicher auf deinem Gerät an die '
        'Erweiterung weiter.',
  ),
  if (purchasesOffered)
    LegalBlock(
      'Käufe in den Apps',
      'In den Apps für iPhone, iPad, Mac und Android kannst du freiwillig '
          'etwas kaufen: das Kommandeur-Paket (Tarnungen, ein Feldzeichen auf '
          'deinem Panzer, das andere in der Runde sehen, das Startwetter einer '
          'Runde, ein Einsatzarchiv nur auf deinem Gerät, deine Bilanz je '
          'Fahrzeug). Es bringt keinen Vorteil im Spiel. Bezahlt '
          'wird allein über den App Store von Apple bzw. Google Play; '
          'Zahlungsdaten erhalten wir nie, es gelten die '
          'Datenschutzbestimmungen von Apple bzw. Google.\n\n'
          'Ein Kauf gehört zu deinem Apple- bzw. Google-Konto, nicht zu deinem '
          'Konto im Spiel, und gilt nur auf der Plattform, auf der du ihn '
          'gekauft hast. Die App merkt sich auf deinem Gerät, dass du gekauft '
          'hast; an uns geht dabei nichts. Auf einem neuen Gerät derselben '
          'Plattform holst du den Kauf über „Käufe wiederherstellen“ zurück.',
    ),
  LegalBlock(
    'Konto mit E-Mail-Adresse (freiwillig)',
    'Sicherst du dein Gastkonto mit einer E-Mail-Adresse, speichert Supabase '
        'die Adresse, um dich anzumelden und dir Anmelde- und '
        'Bestätigungsmails zu schicken. Verschickt werden diese Mails über '
        'den Mailserver unseres Mailanbieters do.de, eines Dienstes der '
        'Greenmark IT GmbH, Leinstraße 3, 31061 Alfeld (Leine), Deutschland, '
        'der dazu deine E-Mail-Adresse und den Inhalt der Mail erhält. Mit '
        'ihm besteht ein Vertrag zur Auftragsverarbeitung (Art. 28 DSGVO). Über '
        'denselben Anbieter empfangen und speichern wir E-Mails an $_mail. '
        'Die Adresse '
        'wird anderen Spielern '
        'nie angezeigt, öffentlich erscheint nur dein Rufname. Sofern eine '
        'Anmeldung mit GitHub oder Google angeboten wird und du sie nutzt, '
        'erhalten wir von dort deine E-Mail-Adresse und eine Kennung des '
        'Kontos. Rechtsgrundlage ist Art. 6 Abs. 1 lit. b DSGVO.',
  ),
  LegalBlock(
    'Feedback aus den Apps',
    'Schickst du uns unter Einstellungen, „Feedback geben“ einen '
        'Fehler, einen Wunsch oder eine Frage, erhalten wir deinen '
        'Text, die Bilder und Videos, die du anhängst, sowie Version '
        'der App, Gerätemodell, Systemversion und Sprache. Dein Konto '
        'im Spiel geht nicht mit. Aus Bildern und Videos entfernt die '
        'App vorher Aufnahmeort und Kameradaten, und du kannst Stellen '
        'auf Bildern schwärzen; dann verlassen sie dein Gerät nicht. '
        'Hängst du das Diagnosepaket an, zeigt dir die App vorher, was '
        'darin steht. Dafür merkt sie sich auf deinem Gerät höchstens '
        'einen Tag lang ihre letzten Schritte und Fehler, ohne deine '
        'Eingaben; auch das erhalten wir nur, wenn du es anhängst. '
        'Ebenso kannst du Berichte des Systems über Abstürze und Hänger '
        'der App anhängen; sie nennen Stellen im Programm, keine '
        'Inhalte. '
        'Eine E-Mail-Adresse brauchen wir nicht: Die App '
        'erzeugt einen zufälligen Schlüssel, mit dem nur dein Gerät '
        'deine Meldungen und unsere Antworten abrufen kann. Bei uns '
        'liegt davon nur ein Prüfwert.\n\n'
        'Wir nutzen die Meldung, um dir zu antworten und das Spiel zu '
        'verbessern (Art. 6 Abs. 1 lit. f DSGVO). Sie liegt bei '
        'Supabase auf Servern in Frankfurt am Main und in einem nicht '
        'öffentlichen Bereich von GitHub, wo wir sie bearbeiten. Gegen '
        'Missbrauch speichert der Server höchstens zwei Tage lang einen '
        'Prüfwert deiner IP-Adresse, nicht die Adresse selbst.\n\n'
        'Ist eine Meldung abgeschlossen, löschen wir Anhänge vier '
        'Wochen und die ganze Meldung ein halbes Jahr nach dem letzten '
        'Schritt, etwa einer Antwort oder der Version mit der Änderung. '
        'Eine offene Meldung löschen wir, wenn ein Jahr lang nichts '
        'dazu passiert ist. Du kannst jede Meldung jederzeit selbst in '
        'der App löschen. Am Server verschwindet sie sofort, bei GitHub '
        'in der Regel innerhalb eines Tages.',
  ),
  LegalBlock(
    'Speicherung auf deinem Gerät',
    'Das Spiel legt im lokalen Speicher deines Browsers oder der App die '
        'Anmeldesitzung, deine Wahl als Gast, ob du die Einweisung gesehen '
        'hast und im Browser den zuletzt eröffneten Raum ab. Es setzt '
        'keine Cookies, nutzt keine Analyse- oder Werbedienste und erstellt '
        'keine Nutzungsprofile.',
  ),
  LegalBlock(
    'Speicherdauer',
    'Die Daten deines Kontos bleiben gespeichert, solange das Konto besteht. '
        'Du kannst dein Konto, auch ein Gastkonto, jederzeit im Spiel löschen: '
        'oben über den Knopf Konto, dann „Konto löschen“. Dabei werden Rang, '
        'Wertung, Abzeichen, alle Spielstände, dein Rufname und eine '
        'hinterlegte E-Mail-Adresse sofort und endgültig gelöscht. Du kannst '
        'die Löschung auch per E-Mail an $_mail verlangen.',
  ),
  LegalBlock(
    'Übermittlung in die USA',
    'GitHub, Google und Supabase sind Unternehmen mit Sitz in den USA. '
        'Soweit dabei Daten in die USA gelangen, stützen sich die Anbieter '
        'auf das EU-US Data Privacy Framework oder auf '
        'EU-Standardvertragsklauseln.',
  ),
  LegalBlock(
    'Deine Rechte',
    'Du hast das Recht auf Auskunft, Berichtigung, Löschung, Einschränkung '
        'der Verarbeitung und Datenübertragbarkeit sowie das Recht, der '
        'Verarbeitung zu widersprechen (Art. 15 bis 21 DSGVO). Wende dich '
        'dazu an $_mail. Du kannst dich außerdem bei einer '
        'Datenschutz-Aufsichtsbehörde beschweren, zuständig ist die '
        'Landesbeauftragte für Datenschutz und Informationsfreiheit '
        'Nordrhein-Westfalen.',
  ),
  LegalBlock(null, '\nStand: 30. Dezember 2026'),
];

// English reading copies of the texts above, shown in the game when English is
// chosen. The German texts are the binding ones.

const _ownerEn =
    'Daniel Bocksteger\n'
    'Kalkar IT Solutions\n'
    'Kirchstraße 42\n'
    '47546 Kalkar\n'
    'Germany';

const imprintEn = [
  LegalBlock('Information pursuant to § 5 DDG', _ownerEn),
  LegalBlock('Contact', 'E-mail: $_mail\nPhone: $_phone'),
  if (vatId != '')
    LegalBlock(
      'VAT ID',
      'VAT identification number pursuant to § 27a of the German VAT Act: '
          '$vatId',
    ),
  LegalBlock(
    'Responsible for the content pursuant to § 18 (2) MStV',
    'Daniel Bocksteger, address as above',
  ),
  LegalBlock(
    null,
    '${purchasesOffered ? '\nPanzergefecht is free to play; the apps offer '
              'optional purchases without any advantage in the game.' : '\nPanzergefecht is a private, non-commercial game.'} It has no '
    'connection to any armed forces or vehicle manufacturer.\n\nThis is an '
    'English reading copy. The German text is binding.',
  ),
];

const privacyEn = [
  LegalBlock(
    'Controller',
    '$_ownerEn\nE-mail: $_mail\n\n'
        'This notice applies to the website panzergefecht.de with the game in '
        'the browser and to all apps: iPhone, iPad, Mac, Apple Watch, '
        'Apple TV, Android, Wear OS and Android TV as well as the iMessage '
        'extension.',
  ),
  LegalBlock(
    'Providing the game',
    'The files of the game are hosted on GitHub Pages (GitHub Inc., USA). '
        'When you open the page, GitHub processes technically necessary '
        'access data, including the IP address, to deliver the page and to '
        'protect it against abuse. The game brings all its program parts '
        'and fonts with it and loads nothing from third-party servers. '
        'The legal basis is Art. 6 (1) (f) GDPR, our interest is a '
        'working and secure game.\n\n'
        'You download the apps from Apple\'s App Store or from Google Play. '
        'The privacy terms of Apple or Google apply to downloads and '
        'updates. We receive no data about you, only aggregated figures such '
        'as downloads and, if you allowed it in your device settings, crash '
        'reports that do not identify you. The apps bring their fonts with '
        'them and load nothing from Google.',
  ),
  LegalBlock(
    'Game account and saved games',
    'The game uses Supabase (Supabase Inc.) with servers in Ireland (EU) '
        'for saved games, the leaderboard and multiplayer. On first start an '
        'anonymous guest account with a random identifier is created. The '
        'following is stored: your call sign and the chosen vehicle with '
        'camouflage. Guests play without ranking. With an account, game '
        'statistics (rounds, wins, kills, damage, hits, survival time), '
        'experience, rank, rating, badges and the results of individual '
        'rounds are added. The legal basis is Art. 6 (1) (b) GDPR, because '
        'the game cannot be offered with progress and a leaderboard without '
        'this data.',
  ),
  LegalBlock(
    'Publicly visible',
    'The leaderboard shows your call sign, your rating and your statistics '
        'to everyone. If you open a public room, your call sign appears in '
        'the room list. If you do not want that, choose a call sign that '
        'does not contain your real name.',
  ),
  LegalBlock(
    'Multiplayer',
    'During a round, positions, shots and similar game events as well as '
        'your call sign, vehicle and team are sent to the other players in '
        'the same room via Supabase Realtime. These messages are only passed '
        'on and not stored permanently. The replay of the last round stays '
        'on your device only.\n\n'
        'While the game runs, it reports once a minute that you are online '
        'and whether you are in a round. From this the game and the "Pilots '
        'online" widget count how many are playing; nobody sees who. The '
        'entry is deleted at the latest one day after the last report.',
  ),
  LegalBlock(
    'Camera (apps only)',
    'To join a waiting room by QR code, you can open the camera in the app. '
        'The image is searched for the code on your device only and is '
        'neither stored nor transmitted. The app asks for permission first, '
        'you can withdraw it in the settings at any time and type the room '
        'code instead.\n\n'
        'On Android, Google ML Kit recognises the code. ML Kit works on the '
        'device but reports figures on the use and performance of the '
        'recognition as well as details of the device and the app to Google '
        '(Google LLC, USA), for example to fix bugs. Camera images are not '
        'among them. The legal basis is Art. 6 (1) (f) GDPR, our interest is '
        'reliable code recognition. On iOS, the operating system does the '
        'recognition.',
  ),
  LegalBlock(
    'Inviting through iMessage (iPhone and iPad only)',
    'With the iMessage extension you send an invitation into a chat. It '
        'holds the room code, the game mode and, after the round, your '
        'result, and it reaches the people in the chat through Apple\'s '
        'iMessage like any message; we see none of it. The app passes the '
        'result to the extension only through a shared storage on your '
        'device.',
  ),
  if (purchasesOffered)
    LegalBlock(
      'Purchases in the apps',
      'In the apps for iPhone, iPad, Mac and Android you can buy things '
          'voluntarily: the commander pack (paints, a mark on your tank, which '
          'others in a round see, the opening weather of a round, a battle '
          'archive kept only on your device, your score per vehicle). It '
          'brings no advantage in the game. Payment runs '
          'through Apple\'s App Store or Google Play alone; we never receive '
          'payment details, the privacy terms of Apple or Google apply.\n\n'
          'A purchase belongs to your Apple or Google account, not to your '
          'account in the game, and counts only on the platform you bought it '
          'on. The app remembers on your device that you bought it; nothing '
          'is sent to us. On a new device of the same platform you bring the '
          'purchase back with "Restore purchases".',
    ),
  LegalBlock(
    'Account with e-mail address (optional)',
    'If you secure your guest account with an e-mail address, Supabase '
        'stores the address to sign you in and to send you sign-in and '
        'confirmation mails. These mails are sent through the mail server of '
        'our mail provider do.de, a service of Greenmark IT GmbH, '
        'Leinstraße 3, 31061 Alfeld (Leine), Germany, which receives your '
        'e-mail address and the content of the mail for this purpose. A data '
        'processing agreement is in place with it (Art. 28 GDPR). E-mails '
        'to $_mail are received and stored through the same provider. The '
        'address '
        'is never shown to other players, only your call sign appears '
        'publicly. If a sign-in with GitHub or Google is offered and you use '
        'it, we receive your e-mail address and an identifier of the account '
        'from there. The legal basis is Art. 6 (1) (b) GDPR.',
  ),
  LegalBlock(
    'Feedback from the apps',
    'If you send us a bug, a wish or a question under Settings, '
        '“Send feedback”, we receive your text, the pictures and videos '
        'you attach, and the app version, device model, system version '
        'and language. Your account in the game is not sent. The app '
        'removes the place of capture and camera data from pictures and '
        'videos first, and you can black out parts of a picture; what '
        'you cover never leaves your device. If you attach the '
        'diagnostics, the app shows you beforehand what is in them. For '
        'this it keeps its last steps and errors on your device for a '
        'day at most, without anything you typed; we only receive them '
        'if you attach them. You can also attach reports of the system '
        'about crashes and hangs of the app; they name places in the '
        'code, no content. We '
        'need no email address: the app creates a random key with which '
        'only your device can fetch your reports and our answers. We '
        'only keep a checksum of it.\n\n'
        'We use the report to answer you and to improve the game (Art. '
        '6 (1) (f) GDPR). It is stored with Supabase on servers in '
        'Frankfurt am Main and in a non-public area of GitHub, where we '
        'work on it. To prevent abuse, the server keeps a checksum of '
        'your IP address for at most two days, not the address itself.\n\n'
        'Once a report is closed, we delete attachments four weeks and '
        'the whole report half a year after the last step, such as an '
        'answer or the version with the change. We delete an open '
        'report when nothing has happened for a year. You can delete '
        'any report yourself in the app at any time. It disappears from '
        'the server at once and from GitHub usually within a day.',
  ),
  LegalBlock(
    'Storage on your device',
    'The game keeps the sign-in session, your choice to play as a guest, '
        'whether you have seen the briefing and, in the browser, the room '
        'opened last in the local storage of your browser or the app. It '
        'sets no cookies, uses no analytics or advertising services and '
        'creates no usage profiles.',
  ),
  LegalBlock(
    'Retention',
    'The data of your account stays stored as long as the account exists. '
        'You can delete your account, a guest account too, in the game at '
        'any time: via the Account button at the top, then "Delete account". '
        'Rank, rating, badges, all saved games, your call sign and a stored '
        'e-mail address are deleted immediately '
        'and permanently. You can '
        'also request deletion by e-mail to $_mail.',
  ),
  LegalBlock(
    'Transfer to the USA',
    'GitHub, Google and Supabase are companies based in the USA. Where data '
        'reaches the USA, the providers rely on the EU-US Data Privacy '
        'Framework or on EU standard contractual clauses.',
  ),
  LegalBlock(
    'Your rights',
    'You have the right of access, rectification, erasure, restriction of '
        'processing and data portability as well as the right to object to '
        'processing (Art. 15 to 21 GDPR). Contact $_mail for this. You can '
        'also lodge a complaint with a data protection supervisory '
        'authority; the competent one is the State Commissioner for Data '
        'Protection and Freedom of Information of North Rhine-Westphalia.',
  ),
  LegalBlock(
    null,
    '\nAs of: 30 December 2026\n\nThis is an English reading copy. The German '
    'text is binding.',
  ),
];

// The rules of the game: what others see (call signs, behaviour in public
// rooms), how to report something and what we do about it.

const rules = [
  LegalBlock(
    'Wofür die Regeln gelten',
    'Diese Regeln gelten für Panzergefecht im Browser und in allen Apps. '
        'Anbieter ist Daniel Bocksteger, Kalkar IT Solutions, die Anschrift '
        'steht im Impressum. Für Download und Käufe gelten zusätzlich die '
        'Bedingungen von Apple bzw. Google.',
  ),
  LegalBlock(
    'Dein Rufname',
    'Deinen Rufnamen sehen andere in der Runde, in der Raumliste und in der '
        'Bestenliste. Nicht erlaubt sind Rufnamen, die\n'
        '• jemanden beleidigen, bedrohen oder herabsetzen,\n'
        '• zu Hass oder Gewalt aufrufen oder verbotene Kennzeichen und '
        'Parolen verwenden,\n'
        '• sexuelle Inhalte haben,\n'
        '• private Angaben enthalten oder vorgeben, jemand anderes zu sein,\n'
        '• für etwas werben.',
  ),
  LegalBlock(
    'Fair spielen',
    'Spiele ohne Programme oder Eingriffe, die dir einen Vorteil '
        'verschaffen, und nutze Fehler im Spiel nicht aus. Störe weder die '
        'Runden anderer noch die Server.',
  ),
  LegalBlock(
    'Etwas melden',
    'Fällt dir ein Rufname oder ein Verhalten auf, das gegen diese Regeln '
        'oder ein Gesetz verstößt, schreib an $_mail. Nenn uns den '
        'Rufnamen, wann und wo du ihn gesehen hast und was dich stört. Ein '
        'Mensch sieht sich jede Meldung an, und wir antworten dir.',
  ),
  LegalBlock(
    'Was wir tun können',
    'Bei einem Verstoß können wir einen Rufnamen ändern, Einträge aus der '
        'Bestenliste nehmen oder ein Konto sperren oder löschen, je nachdem, '
        'wie schwer er wiegt. Kennen wir deine E-Mail-Adresse, schreiben wir '
        'dir, was wir getan haben und warum. Hältst du das für falsch, '
        'antworte uns, dann prüfen wir es noch einmal.',
  ),
  LegalBlock(
    'Verfügbarkeit und Haftung',
    'Wir entwickeln das Spiel weiter, Funktionen können dazukommen, sich '
        'ändern oder wegfallen, und die Server können zeitweise nicht '
        'erreichbar sein.\n\n'
        'Wir haften unbeschränkt bei Vorsatz und grober Fahrlässigkeit, bei '
        'Verletzung von Leben, Körper oder Gesundheit und nach dem '
        'Produkthaftungsgesetz. Bei leichter Fahrlässigkeit haften wir nur, '
        'wenn wir eine Pflicht verletzen, auf deren Erfüllung du vertrauen '
        'darfst, und dann nur für den vorhersehbaren, typischen Schaden. '
        'Deine gesetzlichen Rechte bei Käufen bleiben unberührt.',
  ),
  LegalBlock(
    'Änderungen und Recht',
    'Ändern wir diese Regeln, steht die neue Fassung hier. Es gilt '
        'deutsches Recht; lebst du als Verbraucher in einem anderen Land, '
        'behältst du den Schutz der dort zwingenden Vorschriften.',
  ),
  LegalBlock(null, '\nStand: 30. Dezember 2026'),
];

const rulesEn = [
  LegalBlock(
    'What the rules cover',
    'These rules apply to Panzergefecht in the browser and in all apps. The '
        'provider is Daniel Bocksteger, Kalkar IT Solutions; the address is '
        'in the legal notice. For downloads and purchases the terms of Apple '
        'or Google apply as well.',
  ),
  LegalBlock(
    'Your call sign',
    'Others see your call sign in the round, in the room list and on the '
        'leaderboard. Call signs must not\n'
        '• insult, threaten or degrade anyone,\n'
        '• call for hatred or violence or use banned symbols and slogans,\n'
        '• have sexual content,\n'
        '• contain private details or pretend to be someone else,\n'
        '• advertise anything.',
  ),
  LegalBlock(
    'Play fair',
    'Play without programs or tampering that give you an advantage, and do '
        'not exploit bugs in the game. Disrupt neither the rounds of others '
        'nor the servers.',
  ),
  LegalBlock(
    'Reporting something',
    'If you notice a call sign or behaviour that breaks these rules or the '
        'law, write to $_mail. Tell us the call sign, when and where you saw '
        'it and what is wrong with it. A person looks at every report, and '
        'we answer you.',
  ),
  LegalBlock(
    'What we can do',
    'If the rules are broken, we can change a call sign, take entries off '
        'the leaderboard or block or delete an account, depending on how '
        'serious it is. If we know your e-mail address, we tell you what we '
        'did and why. If you think that is wrong, reply to us and we will '
        'check it again.',
  ),
  LegalBlock(
    'Availability and liability',
    'We keep developing the game; features can be added, change or go, and '
        'the servers can be unreachable at times.\n\n'
        'We are liable without limit for intent and gross negligence, for '
        'injury to life, body or health and under the German Product '
        'Liability Act. For slight negligence we are liable only if we '
        'breach a duty you may rely on, and then only for the foreseeable, '
        'typical damage. Your statutory rights for purchases stay unaffected.',
  ),
  LegalBlock(
    'Changes and law',
    'If we change these rules, the new version is published here. German law '
        'applies; if you live in another country as a consumer, you keep the '
        'protection of its mandatory rules.',
  ),
  LegalBlock(
    null,
    '\nAs of: 29 December 2026\n\nThis is an English reading copy. The '
    'German text is binding.',
  ),
];

// The licence terms: the game itself is not open source, the components it
// is built from are, and their notices come with the game.

const licensesUrl = 'https://panzergefecht.de/lizenzen/';

const licenses = [
  LegalBlock(
    'Panzergefecht',
    openSourced
        ? '© 2026 Daniel Bocksteger und die Mitwirkenden.\n\n'
              'Das Spiel ist Open Source und ein Schaufenster dafür, was '
              'Flutter kann. Freiwillige Käufe tragen Server, Domain und '
              'Hosting. Name und App-Icon sind von der Lizenz ausgenommen.'
        : '© 2026 Daniel Bocksteger. Alle Rechte vorbehalten.\n\n'
              'Spiel, Quelltext, Grafiken, Klänge und Texte sind '
              'urheberrechtlich geschützt. Du darfst das Spiel über die '
              'Website und die offiziellen App-Stores kostenlos privat '
              'spielen. Jede weitere Nutzung, insbesondere Vervielfältigen, '
              'Bearbeiten, Weitergeben, öffentliches Zugänglichmachen oder '
              'eigene Builds und Server, ist ohne vorherige schriftliche '
              'Zustimmung nicht erlaubt.',
  ),
  LegalBlock(
    'Quelltext',
    openSourced
        ? 'Der Quelltext steht unter der MIT-Lizenz: '
              'https://github.com/regetskcob/wargame'
        : 'Der Quelltext ist nicht Open Source: Es wird kein Recht '
              'eingeräumt, ihn ganz oder in Teilen zu nutzen, zu kopieren, zu '
              'verändern oder zu verbreiten.',
  ),
  LegalBlock(
    'Komponenten von Dritten',
    'Das Spiel baut auf quelloffenen Komponenten auf, darunter Flutter, '
        'Flame, Supabase und audioplayers, unter den Lizenzen BSD, MIT und '
        'Apache 2.0. Das Designsystem Horizont steht unter der MIT-Lizenz; '
        'mit ihm kommen die Schriften Horizont Sans und Horizont Mono '
        '(zugeschnitten aus Mona Sans und Monaspace) und Literata unter der '
        'SIL Open Font License 1.1 und die Symbole Material Symbols unter '
        'der Apache-Lizenz 2.0. '
        'Unter Android erkennt Google ML Kit QR-Codes, nach den '
        'Nutzungsbedingungen von Google. Die vollständigen Lizenztexte '
        'zeigt die Schaltfläche unten, im Web stehen sie auch unter '
        '$licensesUrl.\n\n'
        'Diese Rechte bleiben von den Vorbehalten oben unberührt: Für die '
        'Komponenten gelten allein ihre eigenen Lizenzen.',
  ),
  if (purchasesOffered)
    LegalBlock(
      'Käufe',
      'Käufe in den Apps schließt du mit Apple bzw. Google ab; es gelten '
          'deren Bedingungen, bei Apple die Standard-Lizenzvereinbarung für '
          'Apps (EULA). Ein Kauf schaltet nur Zusätze ohne spielerischen '
          'Vorteil frei, gilt nur auf der Plattform, auf der du gekauft hast, '
          'und lässt sich dort unter „Käufe wiederherstellen“ zurückholen. '
          'Erstattungen beantragst du bei Apple bzw. Google.',
    ),
  LegalBlock(
    'Marken',
    '${purchasesOffered ? 'Panzergefecht ist kostenlos spielbar.' : 'Panzergefecht ist ein privates, nicht kommerzielles Spiel.'} '
        'Fahrzeugnamen sind erfunden. Genannte Marken gehören ihren '
        'Inhabern.',
  ),
];

const licensesEn = [
  LegalBlock(
    'Panzergefecht',
    openSourced
        ? '© 2026 Daniel Bocksteger and the contributors.\n\n'
              'The game is open source and a showcase of what Flutter can do. '
              'Voluntary purchases pay for server, domain and hosting. Name '
              'and app icon are not covered by the licence.'
        : '© 2026 Daniel Bocksteger. All rights reserved.\n\n'
              'The game, its source code, graphics, sounds and texts are '
              'protected by copyright. You may play the game privately and '
              'free of charge through the website and the official app stores. '
              'Any other use, in particular copying, modifying, passing on, '
              'making it publicly available or running your own builds and '
              'servers, is not permitted without prior written consent.',
  ),
  LegalBlock(
    'Source code',
    openSourced
        ? 'The source code is under the MIT licence: '
              'https://github.com/regetskcob/wargame'
        : 'The source code is not open source: no right is granted to use, '
              'copy, modify or distribute it in whole or in part.',
  ),
  LegalBlock(
    'Third-party components',
    'The game is built on open source components, among them Flutter, '
        'Flame, Supabase and audioplayers, under the BSD, MIT and Apache 2.0 '
        'licences. The design system Horizont is under the MIT licence; with '
        'it come the fonts Horizont Sans and Horizont Mono (cut from Mona '
        'Sans and Monaspace) and Literata under the SIL Open Font License '
        '1.1, and the Material Symbols under the Apache License 2.0. On '
        'Android, '
        'Google ML Kit recognises QR codes under the Google terms of '
        'service. The button below shows the full licence texts, on the web '
        'they are also at $licensesUrl.\n\n'
        'These rights are not affected by the reservations above: the '
        'components are governed by their own licences alone.',
  ),
  if (purchasesOffered)
    LegalBlock(
      'Purchases',
      'You make purchases in the apps with Apple or Google, under their '
          'terms; at Apple the Standard License Agreement for apps (EULA). '
          'A purchase only unlocks extras without an advantage in the game, '
          'counts only on the platform you bought it on and can be brought '
          'back there with "Restore purchases". Ask Apple or Google for '
          'refunds.',
    ),
  LegalBlock(
    'Trademarks',
    '${purchasesOffered ? 'Panzergefecht is free to play.' : 'Panzergefecht is a private, non-commercial game.'} '
        'The vehicle names are made up. Trademarks mentioned belong to their '
        'owners.',
  ),
  LegalBlock(
    null,
    '\nThis is an English reading copy. The German text is binding.',
  ),
];
