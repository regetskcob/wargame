// A room of people close by: the same room as on the server, with its
// messages going from device to device (`NetService.nearby`). It costs no
// Realtime messages and takes no slot of the budget.
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/game/game_mode.dart';
import 'package:wargame/src/game/game_phase.dart';
import 'package:wargame/src/game/tank_game.dart';
import 'package:wargame/src/net/net_events.dart';
import 'package:wargame/src/net/net_service.dart';
import 'package:wargame/src/net/payloads/lobby_presence.dart';
import 'package:wargame/src/net/payloads/shoot_payload.dart';
import 'package:wargame/src/net/room_key.dart';

import '../helpers/fake_air.dart';
import '../helpers/fakes.dart';

LobbyPresence _member(NetService net, String name) => LobbyPresence(
  id: net.myId,
  name: name,
  colorIndex: 0,
  phase: GamePhase.lobby.name,
  joinedAt: net.joinedAt,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeAir air;

  setUp(() => air = FakeAir());

  NetService join(String device, {bool host = false}) {
    final key = RoomKey.generate();
    return NetService(
      myId: key.id,
      room: 'ROOM1',
      isHost: host,
      key: key,
      nearby: air.device(device),
    );
  }

  const shot = {'bulletId': 'b1', 'x': 1.0, 'y': 2.0, 'dx': 1.0, 'dy': 0.0};

  test('two devices see each other and hear each other', () async {
    final anna = join('a', host: true);
    final ben = join('b');
    final rosters = <List<String>>[];
    final shots = <ShootPayload>[];
    anna.onRosterChanged = (roster) =>
        rosters.add([for (final member in roster) member.name]);
    ben.onShoot = shots.add;
    await anna.connect(_member(anna, 'ANNA'));
    await ben.connect(_member(ben, 'BEN'));
    expect(anna.alone, isTrue);

    air.connect(['a', 'b']);
    await air.settle();
    expect(rosters.last, ['ANNA', 'BEN']);
    expect(anna.alone, isFalse);
    // Both speak with keys, and each message carries the other's tag.
    expect(anna.isVerified(ben.myId), isTrue);

    anna.send(NetEvent.shoot, {...shot, 'id': anna.myId});
    await air.settle();
    expect(shots, hasLength(1));
    expect(shots.single.id, anna.myId);

    await anna.dispose();
    await ben.dispose();
  });

  test('a message in another pilot\'s name does not count', () async {
    final anna = join('a', host: true);
    final ben = join('b');
    final shots = <ShootPayload>[];
    ben.onShoot = shots.add;
    await anna.connect(_member(anna, 'ANNA'));
    await ben.connect(_member(ben, 'BEN'));
    // Somebody who got into the session with the room code, without a key.
    final rogue = air.device('c').open('game-arena-ROOM1', code: 'ROOM1');
    air.connect(['a', 'b', 'c']);
    await air.settle();

    rogue.send(NetEvent.shoot.name, {...shot, 'id': anna.myId});
    await air.settle();
    expect(shots, isEmpty);

    await anna.dispose();
    await ben.dispose();
  });

  test('tank states go out unrepeated, everything else for sure', () async {
    final anna = join('a', host: true);
    final ben = join('b');
    await anna.connect(_member(anna, 'ANNA'));
    await ben.connect(_member(ben, 'BEN'));
    air.connect(['a', 'b']);
    await air.settle();

    anna
      ..send(NetEvent.state, {'id': anna.myId})
      ..send(NetEvent.states, {'id': anna.myId})
      ..send(NetEvent.shoot, {...shot, 'id': anna.myId});
    await air.settle();
    expect(air.of('state').single.reliable, isFalse);
    expect(air.of('states').single.reliable, isFalse);
    expect(air.of('shoot').single.reliable, isTrue);

    await anna.dispose();
    await ben.dispose();
  });

  test('who walks away leaves the room', () async {
    final anna = join('a', host: true);
    final ben = join('b');
    final left = <String>[];
    anna.onPeerLeft = left.add;
    await anna.connect(_member(anna, 'ANNA'));
    await ben.connect(_member(ben, 'BEN'));
    air.connect(['a', 'b']);
    await air.settle();

    air.connect(['a']);
    await air.settle();
    expect(left, [ben.myId]);
    expect(anna.alone, isTrue);

    await anna.dispose();
    await ben.dispose();
  });

  test('closing the room reaches the guest', () async {
    final anna = join('a', host: true);
    final ben = join('b');
    final closed = <String>[];
    ben.onClose = closed.add;
    await anna.connect(_member(anna, 'ANNA'));
    await ben.connect(_member(ben, 'BEN'));
    air.connect(['a', 'b']);
    await air.settle();

    await anna.closeRoom();
    await air.settle();
    expect(closed, [anna.myId]);

    await ben.dispose();
  });

  test('the room shows its code, a pilot and how many play', () async {
    final anna = join('a', host: true);
    final ben = join('b');
    await anna.connect(_member(anna, 'ANNA'));
    await ben.connect(_member(ben, 'BEN'));
    air.connect(['a', 'b']);
    await air.settle();

    final shown = air.configs['a']!['advertise']! as Map;
    expect(shown['r'], 'ROOM1');
    expect(shown['n'], 'ANNA');
    expect(shown['p'], '2');

    await anna.dispose();
    await ben.dispose();
    await air.settle();
    expect(air.configs['a']!['advertise'], isNull);
  });

  test('the second player on a television is seen by the others', () async {
    final tv = air.device('tv');
    NetService on(RoomKey key) =>
        NetService(myId: key.id, room: 'ROOM1', key: key, nearby: tv);
    final first = on(RoomKey.generate());
    final second = on(RoomKey.generate());
    final ben = join('b');
    final rosters = <List<String>>[];
    final shots = <ShootPayload>[];
    ben.onRosterChanged = (roster) {
      rosters.add([for (final member in roster) member.name]..sort());
    };
    ben.onShoot = shots.add;
    await first.connect(_member(first, 'ONE'));
    await second.connect(_member(second, 'TWO'));
    await ben.connect(_member(ben, 'BEN'));
    air.connect(['tv', 'b']);
    await air.settle();
    expect(rosters.last, ['BEN', 'ONE', 'TWO']);

    second.send(NetEvent.shoot, {...shot, 'id': second.myId});
    await air.settle();
    expect(shots.single.id, second.myId);

    await first.dispose();
    await second.dispose();
    await ben.dispose();
  });

  test('a room nearby takes no slot of the Realtime budget', () async {
    final slots = FakeSlots();
    final net = join('a', host: true);
    final game = offlineGame(net: net, slots: slots)
      ..chooseMode(GameMode.multi)
      ..roster.value = [
        _member(net, 'ANNA'),
        const LobbyPresence(id: 'x', name: 'x', colorIndex: 0, phase: 'lobby'),
      ];
    await game.refreshRoomSlot();
    expect(slots.claimed, isEmpty);
    // Its pilots are found close by, not in the public list.
    expect(net.isNearby, isTrue);
  });
}
