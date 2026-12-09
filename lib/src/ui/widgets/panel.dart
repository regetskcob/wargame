import 'package:flutter/material.dart';
import 'package:horizont/horizont.dart';
import 'package:spielwerk/spielwerk.dart';

import '../theme.dart';

/// The shapes of every box in the game: no bevels, one quiet hairline in
/// `line`. A free-standing card or plate takes the card radius of Spielwerk
/// (`SwRadius.plate`, 20), whatever stands in a row with buttons and fields
/// (a slot, a chip, a plate inside a panel) takes their radius
/// (`HzSoft.control`, 8).
class GameShapes {
  static RoundedRectangleBorder card({
    Color? edge,
    double width = HzLine.hairline,
  }) => RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(SwRadius.plate),
    side: BorderSide(color: edge ?? GameColors.line, width: width),
  );

  static RoundedRectangleBorder chip({
    Color? edge,
    double width = HzLine.hairline,
  }) => RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(HzSoft.control),
    side: BorderSide(color: edge ?? GameColors.line, width: width),
  );
}

/// A box inside a page or panel: sunken ground, the radius of the buttons
/// beside it.
class Plate extends StatelessWidget {
  const Plate({
    required this.child,
    this.padding = const EdgeInsets.all(HzSpace.s12),
    this.color,
    this.edge,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// The ground; [GameColors.sunken] by default.
  final Color? color;

  /// The outline; [GameColors.line] by default.
  final Color? edge;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: color ?? GameColors.sunken,
        shape: GameShapes.chip(edge: edge),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// The plate of every HUD element and floating menu: Spielwerk's floating
/// plate, a little see-through over the round, with the one outline and the
/// shadow that lifts it off the ground.
class Panel extends StatelessWidget {
  const Panel({
    required this.child,
    this.padding = const EdgeInsets.all(HzSpace.s16),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: GameColors.panel,
        shape: GameShapes.card(edge: GameColors.panelEdge),
        shadows: spielwerk.lift,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// A small heading that names a section or a situation, written as it
/// stands. Takes the place of Horizont's `Kennung`, which sets its text in
/// capitals: the game avoids capitals, they read as shouting on a screen
/// full of short labels.
class SectionMark extends StatelessWidget {
  const SectionMark(
    this.text, {
    this.count,
    this.oneLine = false,
    this.color,
    super.key,
  });

  final String text;

  /// An optional count after the term.
  final int? count;

  /// Whether the term is cut to one line.
  final bool oneLine;

  /// Overrides the muted text colour.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = color == null
        ? GameType.kennung
        : GameType.kennung.copyWith(color: color);
    return Text(
      count == null ? text : '$text$horizontMetaSeparator$count',
      style: style,
      maxLines: oneLine ? 1 : null,
      overflow: oneLine ? TextOverflow.ellipsis : null,
    );
  }
}
