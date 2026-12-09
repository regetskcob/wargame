import 'package:flutter/material.dart';
import 'package:horizont/horizont.dart';
import 'package:spielwerk/spielwerk.dart';

import 'product.dart';

/// The colour slots of Horizont for Panzergefecht: always dark, on the
/// game's own olive "Gelände" neutrals, with signal yellow as the one accent.
///
/// Every slot is read from `HorizontColors.resolve(panzergefecht, dark)`, so
/// the accent and the Gelände neutrals live only in `product.dart`. They are
/// `final`, not `const`: overlays read them at build time like any theme
/// value. The colours of the world itself (ground, teams, camouflage) belong
/// to the game and live in `game_config.dart` and `map_theme.dart`.
abstract final class GameColors {
  static final _c = HorizontColors.resolve(panzergefecht, Brightness.dark);

  /// Page background: the ground behind every menu.
  static final bg = _c.bg;

  /// Raised surfaces: cards, sheets, fields.
  static final surface = _c.surface;

  /// Sunken surfaces: wells inside a card, bands, tracks of a bar.
  static final sunken = _c.sunken;

  /// Hairlines between rows and sections, and the outline of everything
  /// framed in the menus (card, field, button, chip, dialog): Horizont's soft
  /// style, where the tinted ground gives the order, not the outline.
  static final line = _c.line;

  /// The strong outline, at least 3:1 on every surface: only where a frame
  /// has to stand out against the moving round (HUD controls, the mini map)
  /// or tells enabled from disabled.
  static final lineStrong = _c.lineStrong;

  /// Ink.
  static final text = _c.text;

  /// Secondary text, Kennungen, meta lines.
  static final textMuted = _c.textMuted;

  /// Decorative only, never for reading.
  static final textFaint = _c.textFaint;

  /// Fill of the one primary action: signal yellow.
  static final accent = _c.accent;

  /// Text and icons on [accent].
  static final onAccent = _c.onAccent;

  /// Background of the selection.
  static final accentTint = _c.accentTint;

  /// The accent as text, icon or line: the selection, the player's own.
  static final accentText = _c.accentText;

  /// Status: good, done, healed, won.
  static final positive = _c.positive;

  /// Background of [positive].
  static final positiveTint = _c.positiveTint;

  /// Status: attention, running low.
  static final warning = _c.warning;

  /// Background of [warning].
  static final warningTint = _c.warningTint;

  /// Status: hit, destroyed, error, irreversible.
  static final critical = _c.critical;

  /// Background of [critical].
  static final criticalTint = _c.criticalTint;

  /// Text and icons on [critical].
  static final onCritical = _c.onCritical;

  /// Status: note, information.
  static final info = _c.info;

  /// Background of [info].
  static final infoTint = _c.infoTint;

  /// A HUD plate over the running round: Spielwerk's floating plate, the
  /// surface a little see-through, so the ground under the corners stays
  /// readable.
  static final panel = spielwerk.plate;

  /// The outline of a floating plate.
  static final panelEdge = spielwerk.plateEdge;
}

/// What Spielwerk adds to Horizont for the game: the floating plate and the
/// display voice. Read without a context, like [GameColors]: the game has
/// one theme.
final SwTheme spielwerk = buildSpielwerkTheme(
  panzergefechtGame,
  Brightness.dark,
).extension<SwTheme>()!;

/// The type of the game: Mona Sans to operate and for headlines, Monaspace
/// for every value that is counted or measured. No serif anywhere: the
/// display voice of Spielwerk is set to Mona Sans for this game.
///
/// Nothing is set in capitals: texts are written as they stand in
/// `l10n.dart` and at their call sites, and no widget uppercases them.
/// Capitals read as shouting on a screen full of short labels.
abstract final class GameType {
  static TextStyle _sans(HzTypeSpec step, FontWeight weight) =>
      horizontTextStyle(step, GameColors.text).copyWith(fontWeight: weight);

  /// The name of the game on the title screens.
  static final display = spielwerk.display.copyWith(
    fontSize: 30,
    height: 36 / 30,
    letterSpacing: 0,
  );

  /// A word that fills the screen for a moment (destroyed, fire at will).
  static final banner = _sans(
    HzType.title1,
    FontWeight.w800,
  ).copyWith(fontSize: 40, height: 44 / 40);

  /// Headline of a screen or an overlay (round over, waiting room).
  static final headline = _sans(HzType.title1, FontWeight.w800);

  /// Title of a panel or a dialog.
  static final title = _sans(HzType.title3, FontWeight.w700);

  /// A small heading naming a section or a situation
  /// (`Warteraum · Code UNM3C`), in Mona Sans.
  static final kennung = horizontTextStyle(
    HzType.caption,
    GameColors.textMuted,
  ).copyWith(fontWeight: FontWeight.w600);

  /// A small mark on the HUD over the running round, mostly with a measured
  /// value beside it (`STÜTZPUNKT · NORD  120`, `85 %`, `340 m`): Horizont's
  /// Kennung in Monaspace, so digits keep their width while they count.
  static final hudMark = horizontTextStyle(
    HzType.kennung,
    GameColors.textMuted,
  );

  /// A measured value: scores, times, ammunition, codes.
  static final data = horizontTextStyle(HzType.data, GameColors.text);

  /// A value that carries a screen: the room code, the countdown, the
  /// remaining tanks. Monaspace at the size, line and weight of `title-1`,
  /// as the scale has no larger mono step.
  static final dataLarge = horizontTextStyle(HzType.data, GameColors.text)
      .copyWith(
        fontSize: HzType.title1.size,
        height: HzType.title1.line / HzType.title1.size,
        fontWeight: HzType.title1.weight,
      );

  /// Body text of the menus.
  static final body = horizontTextStyle(HzType.body, GameColors.text);

  /// Smaller running text and list rows.
  static final callout = horizontTextStyle(HzType.callout, GameColors.text);

  /// Labels of controls and short names.
  static final label = horizontTextStyle(HzType.label, GameColors.text);

  /// Help lines and meta text.
  static final caption = horizontTextStyle(
    HzType.caption,
    GameColors.textMuted,
  );

  /// Long reading text (help, legal): Literata.
  static final reading = horizontTextStyle(HzType.reading, GameColors.text);
}

/// The outline of everything framed, as a side for borders that are built
/// by hand (Horizont's components carry it already): `line`, as in
/// Horizont's soft style.
final hairline = BorderSide(color: GameColors.line);

/// Spielwerk's dark theme for Panzergefecht: Horizont's soft style with the
/// floating plate, the rounder sheets and the display voice of the games.
///
/// The game has no light mode: it is played on its ground, and menus sit on
/// top of a round. Its menus keep touch density everywhere, also with a
/// pointer: they are full-screen panels played with a pad, a remote or a
/// thumb as often as with a mouse, and 28 pt controls looked lost on them.
ThemeData buildGameTheme() {
  final base = buildSpielwerkTheme(panzergefechtGame, Brightness.dark);
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displayLarge: GameType.banner,
      displayMedium: GameType.banner,
      headlineLarge: GameType.headline,
      headlineMedium: GameType.headline,
      headlineSmall: GameType.title,
    ),
  );
}
