// Writes the Impressum, the privacy notice, the rules and the licence terms
// as plain pages next to the web build, so they open at <game>/impressum/,
// <game>/datenschutz/, <game>/regeln/ and <game>/lizenzen/ without starting
// the game, the first three in English under <game>/en/ as well. The App
// Store links the privacy page, the store texts the licence page.
//
//   dart run tool/legal_pages.dart build/web
//
// The text comes from lib/src/legal/legal_text.dart, the same the in-game
// dialog shows.

import 'dart:convert';
import 'dart:io';

import 'package:wargame/src/legal/legal_text.dart';

void main(List<String> args) {
  final out = Directory(args.isEmpty ? 'build/web' : args.first);
  _write(out, 'datenschutz', 'Datenschutz', privacy);
  _write(out, 'impressum', 'Impressum', imprint);
  _write(out, 'regeln', 'Spielregeln', rules);
  _write(out, 'en/privacy', 'Privacy', privacyEn, english: true);
  _write(out, 'en/legal-notice', 'Legal notice', imprintEn, english: true);
  _write(out, 'en/rules', 'Rules', rulesEn, english: true);
  // The component licences: the NOTICES file of the web build holds those of
  // every package and the engine, the fonts of Horizont come in full below
  // it (SIL Open Font License, Material Symbols under Apache 2.0).
  final escape = const HtmlEscape();
  final fonts = _horizontFonts();
  _write(
    out,
    'lizenzen',
    'Lizenzen',
    licenses,
    extra:
        '<h2>Lizenztexte der Komponenten</h2>\n'
        '<p><a href="../play/assets/NOTICES">Lizenztexte aller Pakete und '
        'der Flutter-Engine</a></p>\n'
        '<h2>Schriften</h2>\n'
        '<p>Horizont Sans und Horizont Mono (zugeschnitten aus Mona Sans '
        'und Monaspace) und Literata unter der SIL Open Font License 1.1, '
        'Material Symbols unter der Apache-Lizenz 2.0, gebündelt im '
        'Designsystem Horizont, das selbst unter der MIT-Lizenz steht.</p>\n'
        '<pre>${escape.convert(fonts.ofl)}</pre>\n'
        '<pre>${escape.convert(fonts.symbols)}</pre>\n',
  );
}

/// The licence texts that come with the fonts of the Horizont package,
/// found through the package config `flutter pub get` writes.
({String ofl, String symbols}) _horizontFonts() {
  final config = jsonDecode(
    File('.dart_tool/package_config.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final horizont = (config['packages'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((p) => p['name'] == 'horizont');
  // rootUri is absolute or relative to the config file, without a slash.
  final root = Directory.current.uri
      .resolve('.dart_tool/')
      .resolve('${horizont['rootUri']}/');
  String read(String name) =>
      File.fromUri(root.resolve('fonts/$name')).readAsStringSync();
  return (ofl: read('OFL.txt'), symbols: read('MaterialSymbols-LICENSE.txt'));
}

void _write(
  Directory out,
  String slug,
  String title,
  List<LegalBlock> text, {
  String extra = '',
  bool english = false,
}) {
  final escape = const HtmlEscape();
  final root = english ? '../../' : '../';
  String paragraphs(String body) => body
      .trim()
      .split('\n\n')
      .map((p) => '<p>${escape.convert(p).replaceAll('\n', '<br>')}</p>')
      .join('\n');
  final body = StringBuffer();
  for (final block in text) {
    if (block.heading != null) {
      body.writeln('<h2>${escape.convert(block.heading!)}</h2>');
    }
    body.writeln(paragraphs(block.body));
  }
  body.write(extra);
  final page =
      '''
<!doctype html>
<html lang="${english ? 'en' : 'de'}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>$title · Panzergefecht</title>
<link rel="icon" type="image/png" sizes="32x32" href="${root}favicon-32.png">
<style>
  /* The look of the landing page (site/assets/css): sand, olive, amber. The
     fonts are the ones it serves from Horizont under /fonts/. */
  @font-face { font-family: "Mona"; font-weight: 400; src: url("${root}fonts/MonaSans/MonaSans-Regular.woff2") format("woff2"); }
  @font-face { font-family: "Mona"; font-weight: 600; src: url("${root}fonts/MonaSans/MonaSans-SemiBold.woff2") format("woff2"); }
  @font-face { font-family: "Mona Breit"; font-weight: 900; src: url("${root}fonts/MonaSans/MonaSansDisplayExpanded-Black.woff2") format("woff2"); }
  @font-face { font-family: "Monaspace Argon"; font-weight: 400; src: url("${root}fonts/Monaspace/MonaspaceArgon-Regular.woff2") format("woff2"); }
  * { box-sizing: border-box; margin: 0; }
  html { -webkit-text-size-adjust: 100%; text-size-adjust: 100%; }
  body { --rand: clamp(16px, 3vw, 40px); color-scheme: dark; background: #141a0e; color: #e6e2d3; font: 1.0625rem/1.55 "Mona", system-ui, sans-serif; }
  .leiste { display: flex; align-items: center; min-height: 64px; padding: 10px var(--rand); }
  .leiste a:first-child { margin-right: auto; padding: 8px 0; color: inherit; font-weight: 600; font-size: 1.125rem; text-decoration: none; }
  .knopf { display: inline-flex; align-items: center; min-height: 44px; padding: 10px 18px; border-radius: 10px; background: #ffb300; color: #1a1405; font-weight: 600; text-decoration: none; }
  h1 { padding: clamp(40px, 6vw, 88px) var(--rand); border-bottom: 4px solid #ffb300; background: #cda664 radial-gradient(circle at 88% 20%, #bd9455 0 14%, transparent 14.2%); color: #6f4e22; font: 900 clamp(1.9rem, 7vw, 6rem)/1 "Mona Breit", "Mona", sans-serif; letter-spacing: -.02em; }
  main { max-width: calc(720px + 2 * var(--rand)); padding: 16px var(--rand) 80px; }
  h2 { margin: 40px 0 10px; font-size: 1.375rem; font-weight: 600; line-height: 1.25; }
  p { margin: 0 0 12px; overflow-wrap: anywhere; }
  main a { color: #ffc233; text-underline-offset: 4px; }
  :focus-visible { outline: 3px solid currentColor; outline-offset: 3px; }
  pre { margin-bottom: 24px; color: #b4ba9e; font: 12px/16px "Monaspace Argon", ui-monospace, monospace; white-space: pre-wrap; }
</style>
</head>
<body>
<header class="leiste"><a href="../">Panzergefecht</a><a class="knopf" href="${root}play/">${english ? 'Play' : 'Spielen'}</a></header>
<h1>$title</h1>
<main>
$body</main>
</body>
</html>
''';
  final file = File('${out.path}/$slug/index.html')
    ..createSync(recursive: true)
    ..writeAsStringSync(page);
  stdout.writeln('Wrote ${file.path}');
}
