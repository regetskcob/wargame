import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/net/nearby_link.dart';
import 'package:wargame/src/net/net_service.dart';
import 'package:wargame/src/net/room.dart';
import 'package:wargame/src/ui/theme.dart';
import 'package:wargame/src/ui/widgets/nearby_rooms.dart';

import '../../helpers/fake_air.dart';
import '../../helpers/fakes.dart';

void main() {
  late FakeAir air;
  late NearbyLink link;
  late List<(String, bool)> switches;

  setUp(() {
    air = FakeAir();
    link = air.device('a');
    switches = [];
    onRoomSwitch = (room, {required host}) => switches.add((room, host));
  });

  tearDown(() => onRoomSwitch = null);

  Future<void> show(WidgetTester tester, {NetService? net}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: buildGameTheme(),
          home: Scaffold(
            body: NearbyRooms(
              game: offlineGame(net: net),
              link: link,
            ),
          ),
        ),
      );

  testWidgets('searching lists the rooms close by, and one tap joins', (
    tester,
  ) async {
    await show(tester);
    // Nothing looks into the local network before somebody asks for it.
    expect(link.scanning, isFalse);

    await tester.tap(find.text('SUCHEN'));
    await tester.pump();
    expect(link.scanning, isTrue);
    expect(find.textContaining('Noch kein Raum'), findsOneWidget);

    link.handleEvent({
      'type': 'found',
      'id': 'x',
      'info': {'r': 'ROOM1', 'n': 'ANNA', 'p': '2'},
    });
    await tester.pump();
    expect(find.text('ROOM1'), findsOneWidget);
    expect(find.text('ANNA · 2 Piloten'), findsOneWidget);

    await tester.tap(find.text('BEITRETEN'));
    expect(switches, [('ROOM1', false)]);
    expect(isNearbyRoom(), isTrue);

    // Leaving the page stops the search.
    await tester.pumpWidget(const SizedBox());
    expect(link.scanning, isFalse);
  });

  testWidgets('opening a room hosts a fresh one close by', (tester) async {
    await show(tester);
    await tester.tap(find.text('RAUM ÖFFNEN'));
    expect(switches.single.$2, isTrue);
    expect(isNearbyRoom(), isTrue);

    // Any other room is on the server again.
    openFreshRoom();
    expect(isNearbyRoom(), isFalse);
  });

  testWidgets('a room close by offers the way back online', (tester) async {
    await show(
      tester,
      net: NetService(myId: 'me', room: 'ROOM1', nearby: link),
    );
    expect(find.text('SUCHEN'), findsNothing);
    await tester.tap(find.text('ZURÜCK INS NETZ'));
    expect(switches.single.$2, isTrue);
    expect(isNearbyRoom(), isFalse);
  });
}
