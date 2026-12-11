// A phone next to its screen talks to it directly (`NearbyLink`): nothing
// of it goes over Realtime, it needs no slot of the budget, and the room
// keeps its CPU tanks.
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/game/game_config.dart';
import 'package:wargame/src/game/game_mode.dart';
import 'package:wargame/src/game/tank_game.dart';
import 'package:wargame/src/net/pad_link.dart';
import 'package:wargame/src/net/payloads/pad_payload.dart';

import '../helpers/fakes.dart';

Map<String, dynamic> _phone(String id, String name) => {
  'role': 'pad',
  'id': id,
  'name': name,
  'lane': true,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the screen', () {
    late PadScreen screen;
    late TankGame main;
    late FakeSlots slots;
    late List<String> near;
    late List<String> net;

    setUp(() {
      screen = PadScreen.instance..clearRoutes();
      slots = FakeSlots();
      main = offlineGame(slots: slots);
      near = [];
      net = [];
      screen
        ..game = main
        ..code.value = 'ABCDEFGH'
        ..debugNearPeers(const [])
        ..onNearSend = ((event, _) => near.add(event))
        ..onSend = (event, _, _) => net.add(event);
    });

    tearDown(() {
      screen
        ..debugNearPeers(const [])
        ..code.value = null
        ..busy.value = false
        ..onSend = null
        ..onNearSend = null;
    });

    test('a phone close by steers without a slot', () async {
      screen.debugNearPeers([_phone('a', 'Anna')]);
      await screen.debugClaimSlot();

      expect(screen.paired.value, 'Anna');
      expect(screen.reachesDirectly('a'), isTrue);
      expect(slots.claims.where((key) => key.startsWith('pad-')), isEmpty);
      expect(main.padSteered.value, isTrue);
      expect(main.padNearby.value, isTrue);

      screen.debugPadInput(
        const PadInput(id: '', drive: (0, -1)).toJson()..['id'] = 'a',
      );
      expect(main.touch.drive, (0.0, -1.0));
    });

    test('the room keeps its CPU tanks for a phone close by', () {
      main.chooseMode(GameMode.multi);
      screen.debugNearPeers([_phone('a', 'Anna')]);
      expect(main.roomHasPhone, isFalse);

      // The same phone over Realtime makes room for itself.
      screen
        ..debugNearPeers(const [])
        ..debugPeers(const [('a', 'Anna')], lanes: {'a'});
      expect(main.padNearby.value, isFalse);
      expect(main.roomHasPhone, isTrue);
    });

    test('the status goes straight to the phone', () {
      screen
        ..debugNearPeers([_phone('a', 'Anna')])
        ..debugTick();
      expect(near, ['status']);
      expect(net, isEmpty);
    });

    test('a slot that was refused is no longer needed close by', () async {
      slots.free = false;
      screen.debugPeers(const [('a', 'Anna')], lanes: {'a'});
      await screen.debugClaimSlot();
      expect(screen.busy.value, isTrue);

      screen.debugNearPeers([_phone('a', 'Anna')]);
      await screen.debugClaimSlot();
      expect(screen.busy.value, isFalse);
      expect(screen.gameOf('a'), same(main));
    });

    test('a phone that goes direct gives its share back at once', () async {
      screen.debugPeers(const [('a', 'Anna')], lanes: {'a'});
      await screen.debugClaimSlot();
      expect(slots.claimed.last, ('pad-ABCDEFGH', GameConfig.padLoad));

      screen.debugNearPeers([_phone('a', 'Anna')]);
      await screen.debugClaimSlot();
      expect(slots.claimed.last, ('pad-ABCDEFGH', 0));

      // Lowered once: the next round of claims asks nothing.
      final claims = slots.claimed.length;
      await screen.debugClaimSlot();
      expect(slots.claimed, hasLength(claims));
    });

    test('in a duel only the phone over Realtime takes a share', () async {
      final left = offlineGame(slots: slots);
      final right = offlineGame(slots: slots);
      screen
        ..debugNearPeers([_phone('a', 'Anna')])
        ..debugPeers(const [('a', 'Anna'), ('b', 'Ben')], lanes: {'a', 'b'})
        ..route('a', left)
        ..route('b', right);
      await screen.debugClaimSlot();

      expect(slots.claimed.last, ('pad-ABCDEFGH', 32));
      expect(left.padNearby.value, isTrue);
      expect(right.padNearby.value, isFalse);
    });
  });

  group('the phone', () {
    test('sends its sticks straight to a screen close by, every reading', () {
      fakeAsync((async) {
        var near = 0;
        var net = 0;
        final remote = PadRemote('ABCDEFGH')
          ..onNearSend = ((event, _) => near++)
          ..onSend = ((event, _, _) => net++)
          ..debugNearPeers([
            {'role': 'screen', 'id': 's', 'name': 'screen', 'lane': true},
          ]);
        expect(remote.screenOnline.value, isTrue);

        for (var i = 0; i < 25; i++) {
          // Each reading a step of the stick further.
          remote.input.drive = (0, (i % 16) / 16);
          remote.tick();
          async.elapse(PadRemote.tickInterval);
        }
        // Over Realtime half of these would wait for the gap of 80 ms.
        expect(near, 25);
        expect(net, 0);

        remote.act(PadActionKind.item);
        expect(near, 26);
      });
    });

    test('falls back to Realtime when the screen is out of reach', () {
      fakeAsync((async) {
        final near = <String>[];
        final net = <String>[];
        final remote = PadRemote('ABCDEFGH')
          ..onNearSend = ((event, _) => near.add(event))
          ..onSend = ((event, _, _) => net.add(event))
          ..debugNearPeers([
            {'role': 'screen', 'id': 's', 'name': 'screen', 'lane': true},
          ])
          ..debugNearPeers(const [])
          ..debugScreen(lanes: true);

        remote.input.drive = (0, 1);
        remote.tick();
        expect(near, isEmpty);
        expect(net, ['pad']);
      });
    });
  });
}
