import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/game/pilot_progress.dart';
import 'package:wargame/src/game/progress.dart';
import 'package:wargame/src/ui/theme.dart';
import 'package:wargame/src/ui/widgets/career_sheet.dart';

import '../../helpers/fakes.dart';

void main() {
  Future<PilotProgress> open(WidgetTester tester, int xp) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final progress = PilotProgress(
      scores: FakeScores(),
      profiles: FakeProfiles(),
    )..rank.value = Rank.of(xp);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGameTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showCareerSheet(context, progress: progress),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return progress;
  }

  testWidgets('pulled up, the sheet shows the whole career ladder', (
    tester,
  ) async {
    await open(tester, Rank.xpFor(6) + 100);
    expect(find.text('Karriere'), findsOneWidget);
    expect(find.text('Karriereleiter'), findsOneWidget);
    final sheet = tester.getRect(find.byType(CareerSheet)).height;
    // Testers asked to pull the small sheet higher for the ladder.
    await tester.drag(find.text('Karriereleiter'), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(CareerSheet)).height, greaterThan(sheet));
    await tester.dragUntilVisible(
      find.text(Rank.titleOf(Rank.titled)),
      find.byType(CareerSheet),
      const Offset(0, -200),
    );
    expect(find.text('${Rank.xpFor(Rank.titled)} EP'), findsOneWidget);
  });

  testWidgets('each rung names what its rank opens', (tester) async {
    await open(tester, 0);
    final rung = find.ancestor(
      of: find.text(Rank.titleOf(3)),
      matching: find.byType(RankRung),
    );
    expect(
      find.descendant(of: rung, matching: find.textContaining('Keiler')),
      findsOneWidget,
    );
  });
}
