// Draws the vehicles that patrol behind the landing page (site/) from the
// game's own painter, so the page shows the same tanks as the start page of
// the app (lib/src/ui/widgets/start_backdrop.dart) without loading the game.
//
// One sheet, site/assets/backdrop/tanks.png: a row per vehicle in the order
// of [_patrols], a column per turret angle from -[_sweep] to +[_sweep]. The
// page's script (site/assets/js/backdrop.js) reads the same layout.
//
// And the name as the start page sets it, site/assets/backdrop/name.png:
// Playfair Display in black, in the accent over the world, with its shadow.
// The site has no Playfair of its own, and the whole face for one word
// would weigh more than the picture.
//
// Not part of the test suite (tag `media`, skipped by default). Start it
// through tool/site/backdrop_sprites.sh after a vehicle's look changes.
@Tags(['media'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spielwerk/spielwerk.dart';
import 'package:spielwerk/testing.dart';
import 'package:wargame/src/game/components/tank_painter.dart';
import 'package:wargame/src/game/game_config.dart';
import 'package:wargame/src/ui/theme.dart';

const _out = 'site/assets/backdrop';

/// The vehicles and paints of the start page's patrols.
const _patrols = [
  (TankType.dachs, 0),
  (TankType.keiler, 1),
  (TankType.fuchs, 2),
];

/// Turret angles per vehicle, and how far the turret turns each way: the
/// start page swings it by sin(...) * 0.6.
const _frames = 9;
const _sweep = 0.6;

/// A cell of the sheet, and the vehicle's square in its middle: the barrel
/// reaches beyond the square, so the cell leaves room around it.
const _cell = 192;
const _tank = 104.0;

Future<void> _save(
  WidgetTester tester,
  ui.Picture picture,
  int w,
  int h,
  String path,
) async {
  await tester.runAsync(() async {
    final image = await picture.toImage(w, h);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
  picture.dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('backdrop tanks', (tester) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    for (var row = 0; row < _patrols.length; row++) {
      final (type, color) = _patrols[row];
      for (var col = 0; col < _frames; col++) {
        final angle = -_sweep + 2 * _sweep * col / (_frames - 1);
        canvas
          ..save()
          ..translate(
            col * _cell + (_cell - _tank) / 2,
            row * _cell + (_cell - _tank) / 2,
          );
        paintTank(
          canvas,
          _tank,
          type,
          GameConfig.tankColors[color % GameConfig.tankColors.length],
          turretAngle: angle,
        );
        canvas.restore();
      }
    }
    await _save(
      tester,
      recorder.endRecording(),
      _cell * _frames,
      _cell * _patrols.length,
      '$_out/tanks.png',
    );
  });

  testWidgets('name', (tester) async {
    await tester.runAsync(loadSpielwerkFonts);
    final sw = buildGameTheme().extension<SwTheme>()!;
    // Four times the start page's 40 px, sharp on a large screen.
    const size = 160.0;
    const shadow = 48.0;
    final painter = TextPainter(
      text: TextSpan(
        text: SwDisplay.playfair.write('Panzergefecht'),
        style: sw.wordmark.copyWith(
          fontSize: size,
          height: 1.1,
          letterSpacing: SwDisplay.playfair.tracking * size,
          color: sw.onWorld,
          shadows: const [
            Shadow(blurRadius: 12 * size / 40, color: Color(0x8A000000)),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final recorder = ui.PictureRecorder();
    painter.paint(ui.Canvas(recorder), const Offset(shadow, shadow));
    await _save(
      tester,
      recorder.endRecording(),
      (painter.width + 2 * shadow).ceil(),
      (painter.height + 2 * shadow).ceil(),
      '$_out/name.png',
    );
    painter.dispose();
  });
}
