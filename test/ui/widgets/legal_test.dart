import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horizont/horizont.dart';
import 'package:wargame/src/ui/theme.dart';
import 'package:wargame/src/ui/widgets/legal.dart';

void main() {
  Future<void> open(WidgetTester tester, String link) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGameTheme(),
        home: const Scaffold(body: LegalLinks()),
      ),
    );
    await tester.tap(find.text(link));
    await tester.pumpAndSettle();
  }

  testWidgets('the links stand alone, without a sender line', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGameTheme(),
        home: const Scaffold(body: LegalLinks()),
      ),
    );
    expect(find.text('ein Projekt von regetskcob'), findsNothing);
    expect(find.byType(HorizontMark), findsNothing);
    expect(find.text('Impressum'), findsOneWidget);
  });

  testWidgets('the settings rows open the same texts', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildGameTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) =>
                ListView(children: LegalLinks.legalRows(context)),
          ),
        ),
      ),
    );
    expect(find.byType(ListTile), findsNWidgets(4));
    for (final row in ['Datenschutz', 'Spielregeln']) {
      await tester.tap(find.text(row));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Schließen'), findsOneWidget);
      await tester.tap(find.byTooltip('Schließen'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the imprint names the operator and the address', (tester) async {
    await open(tester, 'Impressum');
    expect(find.textContaining('Kirchstraße 42'), findsWidgets);
    expect(find.textContaining('info@panzergefecht.de'), findsWidgets);
    await tester.tap(find.byTooltip('Schließen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Kirchstraße 42'), findsNothing);
  });

  testWidgets('the privacy notice covers Supabase and the leaderboard', (
    tester,
  ) async {
    await open(tester, 'Datenschutz');
    expect(find.textContaining('Supabase'), findsWidgets);
    expect(find.textContaining('Bestenliste'), findsWidgets);
  });

  testWidgets('the licences reserve all rights and open the component list', (
    tester,
  ) async {
    await open(tester, 'Lizenzen');
    expect(find.textContaining('Alle Rechte vorbehalten'), findsOneWidget);
    expect(find.textContaining('Mona Sans'), findsWidgets);
    await tester.tap(find.text('Lizenztexte der Komponenten'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
    // The fonts Horizont bundles are listed next to the packages.
    expect(find.text('Mona Sans'), findsOneWidget);
  });
}
