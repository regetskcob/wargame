import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/ui/tutorial/practice.dart';

void main() {
  const bounds = Rect.fromLTWH(0, 200, 1000, 600);

  test('the turret follows the mouse and a held click hits the target', () {
    final practice = TutorialPractice(touch: false, bounds: bounds);
    final target = practice.targets.first;
    practice
      ..mouse = target.at
      ..mouseDown = true;
    for (var i = 0; i < 60 && practice.hits == 0; i++) {
      practice.tick(0.05);
    }
    expect(practice.hits, 1);
    expect(target.standing, isFalse);
    // It comes back after a moment, somewhere clear of the tank.
    practice.mouseDown = false;
    for (var i = 0; i < 40; i++) {
      practice.tick(0.05);
    }
    expect(target.standing, isTrue);
    expect(
      (target.at - practice.pos).distance,
      greaterThan(practice.tankSize * 2),
    );
  });

  test('the driving card is done once the tank rolls into the ring', () {
    final practice = TutorialPractice(
      touch: true,
      bounds: bounds,
      goal: PracticeGoal.reach,
    );
    expect(practice.targets, isEmpty);
    final ring = practice.ring!;
    for (var i = 0; i < 200 && !practice.done; i++) {
      final to = ring - practice.pos;
      practice.input.drive = (to.dx / to.distance, to.dy / to.distance);
      practice.tick(0.05);
    }
    expect(practice.done, isTrue);
    expect(practice.ring, isNull);
    // The task's pill stays where the ring was.
    expect(practice.ringAt, ring);
  });

  test('a shooting card is done after three hits', () {
    final practice = TutorialPractice(touch: false, bounds: bounds);
    practice.mouseDown = true;
    for (var i = 0; i < 600 && !practice.done; i++) {
      final target = practice.targets.where((t) => t.standing).firstOrNull;
      practice
        ..mouse = target?.at
        ..tick(0.05);
    }
    expect(practice.hits, TutorialPractice.hitsNeeded);
    expect(practice.done, isTrue);
  });

  test('the drive stick turns the tank toward the thumb and drives', () {
    final practice = TutorialPractice(touch: true, bounds: bounds);
    final start = practice.pos;
    practice.input.drive = (1, 0);
    for (var i = 0; i < 30; i++) {
      practice.tick(0.05);
    }
    expect(practice.heading, closeTo(pi / 2, 0.05));
    expect(practice.pos.dx, greaterThan(start.dx + 50));
  });

  test('W drives ahead and the tank stays on the stage', () {
    final practice = TutorialPractice(touch: false, bounds: bounds);
    for (var i = 0; i < 200; i++) {
      practice.tick(0.05, pressed: {LogicalKeyboardKey.keyW});
    }
    expect(practice.pos.dy, greaterThanOrEqualTo(bounds.top));
    expect(practice.pos.dy, lessThan(bounds.center.dy));
  });

  test(
    'the aim assist turns onto a target and fires while the thumb rests',
    () {
      final practice = TutorialPractice(touch: true, bounds: bounds)
        ..input.assist = true;
      for (var i = 0; i < 80 && practice.hits == 0; i++) {
        practice.tick(0.05);
      }
      expect(practice.hits, greaterThan(0));
    },
  );

  test('grenades use up charges and come back', () {
    final practice = TutorialPractice(
      touch: false,
      bounds: bounds,
      grenades: true,
    );
    for (var shot = 0; shot < 3; shot++) {
      practice
        ..tick(0.05, pressed: {LogicalKeyboardKey.keyF})
        ..tick(0.05);
    }
    expect(practice.charges, 0);
    expect(practice.lobs, isNotEmpty);
    for (var i = 0; i < 60; i++) {
      practice.tick(0.05);
    }
    expect(practice.charges, 3);
  });

  test('it carries on from where the demonstration stood', () {
    final practice = TutorialPractice(
      touch: true,
      bounds: bounds,
      start: const PracticeStart(
        pos: Offset(300, 500),
        heading: 1,
        turret: 2,
        enemies: [(Offset(700, 400), -pi / 2)],
      ),
    );
    expect(practice.pos, const Offset(300, 500));
    expect(practice.heading, 1);
    expect(practice.turret, 2);
    final shown = practice.targets.first;
    expect(shown.at, const Offset(700, 400));
    expect(shown.heading, -pi / 2);
    // The one from the scene stands; the one added grows in.
    expect(TutorialPractice.appearing(shown.shown), 1);
    expect(TutorialPractice.appearing(practice.targets.last.shown), 0);
  });

  test('the ring keeps clear of the controls and away from the tank', () {
    const controls = [
      Rect.fromLTWH(0, 600, 300, 200),
      Rect.fromLTWH(700, 520, 300, 280),
    ];
    final practice = TutorialPractice(
      touch: true,
      bounds: bounds,
      goal: PracticeGoal.reach,
      avoid: controls,
    );
    final ring = practice.ring!;
    for (final area in controls) {
      expect(area.inflate(practice.tankSize * 0.8).contains(ring), isFalse);
    }
    expect(
      (ring - practice.pos).distance,
      greaterThan(practice.tankSize * 2.5),
    );
  });
}
