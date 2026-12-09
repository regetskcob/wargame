import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horizont/horizont.dart';
import 'package:spielwerk/spielwerk.dart';
import 'package:wargame/src/ui/product.dart';
import 'package:wargame/src/ui/theme.dart';

void main() {
  test('the game theme is Spielwerk on Horizont in the dark', () {
    final theme = buildGameTheme();
    expect(theme.brightness, Brightness.dark);
    expect(theme.colorScheme.primary, GameColors.accent);
    expect(theme.colorScheme.surface, GameColors.bg);
    final ext = theme.extension<HorizontTheme>();
    expect(ext?.product, panzergefecht);
    // The plate and the display voice the games of Kalkar IT share.
    expect(theme.extension<SwTheme>()?.game, panzergefechtGame);
    // The serif for the name alone, headlines stay in Mona Sans.
    expect(GameType.display.fontFamily, 'packages/horizont/${HzFont.sans}');
    expect(
      theme.textTheme.headlineLarge?.fontFamily,
      'packages/horizont/${HzFont.sans}',
    );
  });
}
