import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/ui/theme.dart';
import 'package:wargame/src/ui/widgets/touch_controls.dart';
import 'package:wargame/src/net/room.dart';
import 'package:wargame/src/tv/tv_input.dart';
import 'package:wargame/src/ui/tutorial/demo_painter.dart';
import 'package:wargame/src/ui/tutorial/practice.dart';
import 'package:wargame/src/ui/tutorial/tutorial_overlay.dart';
import 'package:wargame/src/ui/tutorial/tutorial_steps.dart';
import 'package:wargame/src/vision/vision_support.dart';

void main() {
  Future<List<int>> pump(
    WidgetTester tester, {
    required bool touch,
    Size size = const Size(1280, 720),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final closed = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGameTheme(),
        home: TutorialOverlay(
          key: UniqueKey(),
          touch: touch,
          onClose: () => closed.add(1),
        ),
      ),
    );
    await tester.pump();
    return closed;
  }

  Finder onCard(String text) => find.descendant(
    of: find.byKey(TutorialOverlay.cardKey),
    matching: find.text(text),
  );

  DemoPainter painter(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((p) => p.painter)
      .whereType<DemoPainter>()
      .where((p) => !p.fingers)
      .single;

  Future<void> next(WidgetTester tester) async {
    await tester.tap(find.text('Weiter'));
    await tester.pump(const Duration(milliseconds: 300));
  }

  test('touch and keyboard explain their own controls, then share the '
      'tour', () {
    final touch = tutorialSteps(touch: true);
    final keys = tutorialSteps(touch: false);
    expect(touch.first.text, contains('Daumen'));
    expect(keys.first.text, contains('W fährt'));
    expect(
      touch.take(controlSteps(touch: true)).map((s) => s.scene),
      contains(DemoScene.assist),
    );
    expect(
      keys.take(controlSteps(touch: false)).map((s) => s.scene),
      isNot(contains(DemoScene.assist)),
    );
    expect(
      touch.skip(controlSteps(touch: true)).map((s) => s.title),
      keys.skip(controlSteps(touch: false)).map((s) => s.title),
    );
    expect(touch.last.scene, DemoScene.ready);
  });

  test('a Vision Pro explains looking and pinching with the same scenes', () {
    final touch = tutorialSteps(touch: true);
    onVisionForTesting = true;
    addTearDown(() => onVisionForTesting = false);
    final vision = tutorialSteps(touch: true);
    expect(vision.map((s) => s.scene), touch.map((s) => s.scene));
    expect(vision.first.text, contains('Zeigefinger'));
    expect(vision[1].text, contains('hinsiehst'));
    expect(
      vision.take(controlSteps(touch: true)).map((s) => s.text),
      everyElement(isNot(contains('Stick'))),
    );
  });

  testWidgets('walks through every card and closes at the end', (tester) async {
    final closed = await pump(tester, touch: true);
    final steps = tutorialSteps(touch: true);
    for (final step in steps.take(steps.length - 1)) {
      expect(onCard(step.title), findsOneWidget);
      await next(tester);
    }
    expect(onCard(steps.last.title), findsOneWidget);
    expect(closed, isEmpty);
    await tester.tap(find.text("Los geht's"));
    await tester.pump();
    expect(closed, hasLength(1));
  });

  testWidgets('each device gets its own controls', (tester) async {
    await pump(tester, touch: true);
    expect(find.textContaining('Steuerung Touch'), findsOneWidget);
    expect(onCard('Zielhilfe'), findsNothing);
    expect(onCard('Fahren'), findsOneWidget);
    await pump(tester, touch: false);
    expect(find.textContaining('Steuerung Tastatur & Maus'), findsOneWidget);
    expect(onCard('Fahren'), findsOneWidget);
  });

  testWidgets('the quick tour plays on by itself', (tester) async {
    await pump(tester, touch: false);
    for (var i = 0; i < controlSteps(touch: false); i++) {
      await next(tester);
    }
    final tour = tutorialSteps(touch: false)[controlSteps(touch: false)];
    expect(onCard(tour.title), findsOneWidget);
    expect(find.text(tour.chips.first.label), findsOneWidget);
    // Not before there was time to read it.
    await tester.pump(TutorialOverlay.tourCard);
    expect(onCard(tour.title), findsOneWidget);
    await tester.pump(
      TutorialOverlay.cardTime(tour) - TutorialOverlay.tourCard,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(onCard(tour.title), findsNothing);
  });

  testWidgets('keys step through and escape skips', (tester) async {
    final closed = await pump(tester, touch: false);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(onCard('Zielen'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(onCard('Fahren'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(closed, hasLength(1));
  });

  testWidgets('every scene paints on a small phone in landscape', (
    tester,
  ) async {
    for (final touch in [true, false]) {
      await pump(tester, touch: touch, size: const Size(740, 360));
      for (var i = 0; i < tutorialSteps(touch: touch).length - 1; i++) {
        // Through one whole pass of the scene.
        for (var t = 0; t < 6; t++) {
          await tester.pump(const Duration(milliseconds: 600));
        }
        expect(tester.takeException(), isNull);
        if (find.text('Weiter').evaluate().isEmpty) {
          break;
        }
        await next(tester);
      }
    }
  });

  testWidgets('the card keeps its height and WEITER its place', (tester) async {
    for (final size in const [Size(1280, 720), Size(740, 360)]) {
      await pump(tester, touch: true, size: size);
      final weiter = tester.getCenter(find.text('Weiter'));
      final card = tester.getSize(find.byKey(TutorialOverlay.cardKey));
      final steps = tutorialSteps(touch: true);
      for (var i = 1; i < steps.length; i++) {
        await tester.tap(find.text('Weiter'));
        await tester.pump(const Duration(milliseconds: 300));
        final button = i == steps.length - 1 ? "Los geht's" : 'Weiter';
        expect(tester.getCenter(find.text(button)), weiter, reason: '$i');
        expect(tester.getSize(find.byKey(TutorialOverlay.cardKey)), card);
      }
    }
  });

  testWidgets('skipping marks the tutorial as done like finishing', (
    tester,
  ) async {
    final closed = await pump(tester, touch: false);
    await tester.tap(find.text('Überspringen'));
    await tester.pump();
    expect(closed, hasLength(1));
  });

  test('the tutorial is remembered once seen', () {
    expect(tutorialSeen(), isFalse);
    rememberTutorialSeen();
    expect(tutorialSeen(), isTrue);
  });

  testWidgets('a controls card moves on by itself while nobody takes over', (
    tester,
  ) async {
    await pump(tester, touch: true);
    expect(onCard('Fahren'), findsOneWidget);
    final drive = tutorialSteps(touch: true).first;
    await tester.pump(TutorialOverlay.cardTime(drive));
    await tester.pump(const Duration(milliseconds: 300));
    expect(onCard('Zielen'), findsOneWidget);
  });

  testWidgets('a thumb on the stick takes over and the card waits', (
    tester,
  ) async {
    await pump(tester, touch: true);
    expect(painter(tester).practice, isNull);
    expect(painter(tester).invite, isTrue);
    final drive = tutorialSteps(touch: true).first;
    final card = tester.getSize(find.byKey(TutorialOverlay.cardKey));
    final gesture = await tester.startGesture(const Offset(120, 620));
    await tester.pump();
    final practice = painter(tester).practice!;
    final start = practice.pos;
    expect(find.textContaining('Du steuerst'), findsOneWidget);
    // The card stays as it was, with its text: testers read a card that
    // folded at the first touch as the next step.
    expect(onCard('Fahren'), findsOneWidget);
    expect(find.text(drive.text), findsOneWidget);
    expect(tester.getSize(find.byKey(TutorialOverlay.cardKey)), card);
    // Push the stick to the right and hold it there.
    await gesture.moveBy(const Offset(60, 0));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(practice.pos.dx, greaterThan(start.dx));
    // Long past the card's time it still waits for WEITER.
    await tester.pump(
      TutorialOverlay.cardTime(tutorialSteps(touch: true).first) * 2,
    );
    expect(onCard('Fahren'), findsOneWidget);
    await gesture.up();
    await next(tester);
    expect(onCard('Zielen'), findsOneWidget);
    expect(painter(tester).practice, isNull);
  });

  // Testers saw the tank jump, the sticks change and a ring pop up out of
  // nowhere when their thumb landed: the training ground carries on from
  // the demonstration, on the very controls it showed.
  for (final (index, scene) in [(0, DemoScene.drive), (2, DemoScene.fire)]) {
    testWidgets(
      'taking over the ${scene.name} card keeps everything in place',
      (tester) async {
        const size = Size(430, 932);
        await pump(tester, touch: true, size: size);
        for (var i = 0; i < index; i++) {
          await next(tester);
        }
        await tester.pump(const Duration(milliseconds: 700));
        // The game's own controls already show the demonstration.
        final controls = tester.widget<Opacity>(
          find
              .ancestor(
                of: find.byType(TouchControls),
                matching: find.byType(Opacity),
              )
              .first,
        );
        expect(controls.opacity, 1);
        if (scene == DemoScene.drive) {
          expect(
            tester
                .widget<TouchControls>(find.byType(TouchControls))
                .pose!
                .value,
            isA<StickPose>().having((p) => p.drive, 'drive', isNotNull),
          );
        }
        final demo = painter(tester);
        final was = demo.handover(size);
        final areas = demo.controlAreas(size);
        final gesture = await tester.startGesture(const Offset(60, 880));
        await tester.pump();
        final practice = painter(tester).practice!;
        expect((practice.pos - was.pos).distance, lessThan(1));
        expect(practice.heading, was.heading);
        expect(practice.turret, was.turret);
        if (scene == DemoScene.drive) {
          final ring = practice.ring!;
          expect(practice.trail, isNotEmpty);
          // Away from the tank and clear of every stick and button.
          expect(
            (ring - practice.pos).distance,
            greaterThan(practice.tankSize * 1.5),
          );
          // Not on the aim assist's button, where testers found it.
          expect(areas.any((area) => area.contains(ring)), isFalse);
          // It grows in rather than popping up.
          expect(TutorialPractice.appearing(practice.age), lessThan(0.2));
        } else {
          expect(practice.targets.first.at, was.enemies.first.$1);
          expect(practice.targets.first.heading, was.enemies.first.$2);
          expect(TutorialPractice.appearing(practice.targets.first.shown), 1);
        }
        await gesture.up();
      },
    );
  }

  // In portrait the card keeps its text while practising; in landscape
  // there is no room for that, the text folds and the stage stays usable.
  testWidgets('a phone in landscape keeps room to practise under the card', (
    tester,
  ) async {
    await pump(tester, touch: true, size: const Size(740, 360));
    final gesture = await tester.startGesture(const Offset(100, 300));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final practice = painter(tester).practice!;
    expect(practice.bounds.height, greaterThan(150));
    expect(practice.bounds.contains(practice.ring!), isTrue);
    await gesture.up();
  });

  testWidgets('a game key takes over on a computer, the arrows then drive', (
    tester,
  ) async {
    await pump(tester, touch: false);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyW);
    await tester.pump();
    final practice = painter(tester).practice!;
    final start = practice.pos;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyW);
    // Ahead is where the demonstrated tank pointed when W took over.
    final moved = practice.pos - start;
    final ahead = TutorialPractice.dir(practice.heading);
    expect(moved.dx * ahead.dx + moved.dy * ahead.dy, greaterThan(20));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(onCard('Fahren'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(onCard('Zielen'), findsOneWidget);
    expect(painter(tester).practice, isNull);
  });

  testWidgets('the quick tour offers no training ground', (tester) async {
    await pump(tester, touch: false);
    for (var i = 0; i < controlSteps(touch: false); i++) {
      await next(tester);
    }
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyW);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyW);
    expect(painter(tester).practice, isNull);
    expect(painter(tester).invite, isFalse);
  });

  group('on a television', () {
    setUp(() => onAndroidTvForTesting = true);
    tearDown(() {
      onAndroidTvForTesting = false;
      TvInput.instance.receive({'pads': <Object?>[]});
    });

    testWidgets('swipes do not turn the card and a focused ZURÜCK goes back', (
      tester,
    ) async {
      await pump(tester, touch: false);
      await next(tester);
      expect(onCard('Zielen'), findsOneWidget);
      // The remote's touch surface sends arrows: they steer, not page.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(onCard('Zielen'), findsOneWidget);
      // The click arrives as enter and belongs to the button in focus.
      Focus.of(tester.element(find.text('Zurück'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 300));
      expect(onCard('Fahren'), findsOneWidget);
    });

    testWidgets('a thumb on the remote takes over the practice tank', (
      tester,
    ) async {
      await pump(tester, touch: false);
      expect(painter(tester).invite, isTrue);
      TvInput.instance.receive({
        'pads': [
          {'kind': 'remote', 'lx': 1.0, 'ly': 0.0},
        ],
      });
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      final practice = painter(tester).practice!;
      final start = practice.pos;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(practice.pos.dx, greaterThan(start.dx));
      expect(find.textContaining('Du steuerst'), findsOneWidget);
      // The click fires while practising, it does not move on.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(onCard('Fahren'), findsOneWidget);
    });
  });
}
