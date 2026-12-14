import 'dart:math';

import 'package:flutter/material.dart';

import '../../game/components/tank_painter.dart';
import '../../game/game_config.dart';
import '../../game/map_theme.dart';

/// The world behind the start page: the battlefield from above, with a few
/// vehicles on patrol. Drawn with the game's own colours and tanks, without
/// a round behind it, so it costs no second game and no message.
///
/// The patrols keep to the ground the plate leaves open, so nothing drives
/// under the title and little under the plate. With reduced motion the
/// scene stands still.
class StartBackdrop extends StatefulWidget {
  const StartBackdrop({super.key});

  @override
  State<StartBackdrop> createState() => _StartBackdropState();
}

class _StartBackdropState extends State<StartBackdrop>
    with SingleTickerProviderStateMixin {
  /// One round of the slowest patrol.
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 90),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(painter: _BackdropPainter(_clock)),
    );
  }
}

/// A vehicle on its round: an ellipse around [center] (in parts of the
/// screen), [laps] times per pass of the clock, negative for the other way.
typedef _Patrol = ({
  TankType type,
  int color,
  Offset center,
  Size reach,
  int laps,
  double start,
});

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.clock) : super(repaint: clock);

  final Animation<double> clock;

  static const _theme = MapTheme.forest;

  /// On a phone the plate takes nearly the whole width, so the only open
  /// ground is the strip between the name and the plate and the one below
  /// the plate: the rounds are flat and lie there, not under the plate.
  /// The two under the name share one round, half a lap apart and at the
  /// same pace: on rounds of their own in that thin strip they drove over
  /// each other, as a tester saw.
  static const _narrow = <_Patrol>[
    (
      type: TankType.dachs,
      color: 0,
      center: Offset(0.5, 0.262),
      reach: Size(0.4, 0.028),
      laps: 2,
      start: 0.1,
    ),
    (
      type: TankType.fuchs,
      color: 2,
      center: Offset(0.5, 0.262),
      reach: Size(0.4, 0.028),
      laps: 2,
      start: 0.6,
    ),
    (
      type: TankType.keiler,
      color: 1,
      center: Offset(0.5, 0.93),
      reach: Size(0.4, 0.025),
      laps: -1,
      start: 0.55,
    ),
  ];

  /// Wide, the plate stands in the middle and leaves both sides open: one
  /// round on each side, one across the strip under the name. That one
  /// turns before the side rounds, so it never meets them at their top.
  static const _wide = <_Patrol>[
    (
      type: TankType.dachs,
      color: 0,
      center: Offset(0.12, 0.58),
      reach: Size(0.07, 0.3),
      laps: 2,
      start: 0.1,
    ),
    (
      type: TankType.keiler,
      color: 1,
      center: Offset(0.88, 0.58),
      reach: Size(0.07, 0.3),
      laps: -1,
      start: 0.55,
    ),
    (
      type: TankType.fuchs,
      color: 2,
      center: Offset(0.5, 0.235),
      reach: Size(0.3, 0.022),
      laps: 3,
      start: 0.8,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = _theme.ground;
    canvas.drawRect(Offset.zero & size, paint);
    // The same patches and trees on every start, laid out for this size.
    final random = Random(1916);
    for (var i = 0; i < 26; i++) {
      final at = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height,
      );
      paint.color = _theme.patches[i % _theme.patches.length].withValues(
        alpha: 0.55,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: at,
          width: 80 + random.nextDouble() * 180,
          height: 50 + random.nextDouble() * 110,
        ),
        paint,
      );
    }
    final tank = backdropTank(size);
    final patrols = size.width < 600 ? _narrow : _wide;
    // The worn track of each patrol, under the trees and the vehicles.
    for (final patrol in patrols) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(
            patrol.center.dx * size.width,
            patrol.center.dy * size.height,
          ),
          width: patrol.reach.width * size.width * 2,
          height: patrol.reach.height * size.height * 2,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = tank * 0.62
          ..color = _theme.ring,
      );
    }
    for (var i = 0; i < 34; i++) {
      final at = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height,
      );
      final radius = 12 + random.nextDouble() * 16;
      // Clear of the patrols' band, so no vehicle drives through a crown,
      // and of the name in the middle of the top, so it stays readable.
      final part = at.dy / size.height;
      final across = at.dx / size.width;
      final margin = (tank * 0.5 + radius) / size.shortestSide;
      if (patrols.any(
        (p) =>
            (across - p.center.dx).abs() < p.reach.width + margin &&
            (part - p.center.dy).abs() < p.reach.height + margin,
      )) {
        continue;
      }
      if (part < 0.26 && across > 0.12 && across < 0.88) continue;
      canvas
        ..drawCircle(at, radius, paint..color = _theme.treeOuter)
        ..drawCircle(at, radius * 0.6, paint..color = _theme.treeInner);
    }
    for (final patrol in patrols) {
      final angle = (clock.value * patrol.laps + patrol.start) * 2 * pi;
      final rx = patrol.reach.width * size.width;
      final ry = patrol.reach.height * size.height;
      final at = _place(patrol, size, clock.value);
      // The way it drives: the tangent, turned around for the other way.
      final way = patrol.laps.sign.toDouble();
      final dx = -sin(angle) * rx * way;
      final dy = cos(angle) * ry * way;
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        // The game's angles: 0 points up, positive turns clockwise.
        ..rotate(atan2(dx, -dy))
        ..translate(-tank / 2, -tank / 2);
      paintTank(
        canvas,
        tank,
        patrol.type,
        GameConfig.tankColors[patrol.color % GameConfig.tankColors.length],
        turretAngle: sin(angle * 3 + patrol.start * 7) * 0.6,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => false;
}

/// Where [patrol] stands on a screen of [size] at [time] (0 to 1, one pass
/// of the clock).
Offset _place(_Patrol patrol, Size size, double time) {
  final angle = (time * patrol.laps + patrol.start) * 2 * pi;
  return Offset(
    (patrol.center.dx + cos(angle) * patrol.reach.width) * size.width,
    (patrol.center.dy + sin(angle) * patrol.reach.height) * size.height,
  );
}

/// Where every patrol of the start page stands on a screen of [size] at
/// [time], for the test that keeps them apart.
@visibleForTesting
List<Offset> backdropPlaces(Size size, double time) => [
  for (final patrol
      in size.width < 600 ? _BackdropPainter._narrow : _BackdropPainter._wide)
    _place(patrol, size, time),
];

/// How big a vehicle of the start page is drawn on a screen of [size].
@visibleForTesting
double backdropTank(Size size) => (size.shortestSide * 0.1).clamp(34.0, 58.0);
