// Devices close by talk to each other without the server (`NearbyLink`):
// who gets into the session, what each topic hears, and how presences
// come and go.
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/net/nearby_link.dart';

import '../helpers/fake_air.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeAir air;

  setUp(() => air = FakeAir());

  test('a room shows a hash of its code and takes the code itself', () async {
    air
        .device('a')
        .open(
          'game-arena-ROOM1',
          code: 'ROOM1',
          advertise: true,
          seek: true,
          info: {'r': 'ROOM1', 'n': 'ANNA'},
        );
    await air.settle();

    final config = air.configs['a']!;
    final shown = config['advertise']! as Map;
    expect(shown['h'], NearbyLink.hashOf('ROOM1'));
    expect(shown['r'], 'ROOM1');
    expect(config['accept'], ['ROOM1']);
    // Everybody in a room looks for everybody: the smaller name invites.
    expect(config['seek'], [
      {'h': NearbyLink.hashOf('ROOM1'), 'c': 'ROOM1', 'm': true},
    ]);
  });

  test('a phone looks for its screen without showing itself', () async {
    air.device('phone').open('pad-ABCDEFGH', code: 'ABCDEFGH', seek: true);
    air.device('tv').open('pad-ABCDEFGH', code: 'ABCDEFGH', advertise: true);
    await air.settle();

    expect(air.configs['phone']!['advertise'], isNull);
    expect(air.configs['phone']!['seek'], [
      {'h': NearbyLink.hashOf('ABCDEFGH'), 'c': 'ABCDEFGH', 'm': false},
    ]);
    // The pairing code steers a tank: only its hash is in the air.
    final shown = air.configs['tv']!['advertise']! as Map;
    expect(shown.values, isNot(contains('ABCDEFGH')));
    expect(air.configs['tv']!['seek'], isEmpty);
  });

  test('a device with a room and a pairing shows both', () async {
    final tv = air.device('tv');
    tv.open('game-arena-ROOM1', code: 'ROOM1', advertise: true, seek: true);
    tv.open('pad-ABCDEFGH', code: 'ABCDEFGH', advertise: true);
    await air.settle();

    final shown = air.configs['tv']!['advertise']! as Map;
    expect((shown['h'] as String).split(','), {
      NearbyLink.hashOf('ROOM1'),
      NearbyLink.hashOf('ABCDEFGH'),
    });
    expect(air.configs['tv']!['accept'], {'ROOM1', 'ABCDEFGH'});
  });

  test('closing the last channel takes the device off the air', () async {
    final channel = air.device('a').open('t', code: 'ROOM1', advertise: true);
    await air.settle();
    channel.close();
    await air.settle();

    expect(air.configs['a']!['advertise'], isNull);
    expect(air.configs['a']!['seek'], isEmpty);
  });

  test('presences reach everybody, also those who come later', () async {
    final a = air.device('a').open('t', code: 'ROOM1')..track({'id': 'anna'});
    final b = air.device('b').open('t', code: 'ROOM1')..track({'id': 'ben'});
    var changes = 0;
    a.onPresence = () => changes++;
    air.connect(['a', 'b']);
    await air.settle();

    expect(a.presences, [
      {'id': 'anna'},
      {'id': 'ben'},
    ]);
    expect(b.others, [
      {'id': 'anna'},
    ]);
    expect(changes, greaterThan(0));

    b.track({'id': 'ben', 'team': 1});
    await air.settle();
    expect(a.others, [
      {'id': 'ben', 'team': 1},
    ]);
  });

  test('who drops out of the session leaves', () async {
    final a = air.device('a').open('t', code: 'ROOM1')..track({'id': 'anna'});
    air.device('b').open('t', code: 'ROOM1').track({'id': 'ben'});
    final left = <Map<String, dynamic>>[];
    a.onLeave = left.add;
    air.connect(['a', 'b']);
    await air.settle();

    air.connect(['a']);
    await air.settle();
    expect(a.others, isEmpty);
    expect(left, [
      {'id': 'ben'},
    ]);
  });

  test('closing a channel says goodbye', () async {
    final a = air.device('a').open('t', code: 'ROOM1')..track({'id': 'anna'});
    final b = air.device('b').open('t', code: 'ROOM1')..track({'id': 'ben'});
    air.connect(['a', 'b']);
    await air.settle();

    b.close();
    await air.settle();
    expect(a.others, isEmpty);
  });

  test('a topic hears only its own messages', () async {
    final heard = <String>[];
    final room = air.device('a').open('room', code: 'ROOM1');
    final b = air.device('b');
    b.open('room', code: 'ROOM1').onMessage = (event, json) =>
        heard.add('room $event ${json['x']}');
    b.open('pad', code: 'ABCDEFGH').onMessage = (event, json) =>
        heard.add('pad $event');
    air.connect(['a', 'b']);
    await air.settle();

    room.send('shoot', {'x': 1});
    room.send('state', {'x': 2}, reliable: false);
    await air.settle();

    expect(heard, ['room shoot 1', 'room state 2']);
    expect(air.of('shoot').single.reliable, isTrue);
    expect(air.of('state').single.reliable, isFalse);
  });

  test('nothing goes on the air while nobody is connected', () async {
    air.device('a').open('t', code: 'ROOM1')
      ..track({'id': 'anna'})
      ..send('shoot', {});
    await air.settle();
    expect(air.sent, isEmpty);
  });

  test('two games on one device hear each other', () async {
    final tv = air.device('tv');
    final first = tv.open('t', code: 'ROOM1')..track({'id': 'one'});
    final second = tv.open('t', code: 'ROOM1')..track({'id': 'two'});
    final heard = <String>[];
    second.onMessage = (event, _) => heard.add(event);
    first.send('shoot', {});
    await air.settle();

    expect(heard, ['shoot']);
    expect(first.others, [
      {'id': 'two'},
    ]);
    // Others coming and going does not make the second game leave.
    air.device('phone').open('t', code: 'ROOM1');
    air.connect(['tv', 'phone']);
    air.connect(['tv']);
    await air.settle();
    expect(first.others, [
      {'id': 'two'},
    ]);
  });

  test('rooms close by are listed while scanning', () async {
    final link = air.device('a')..scan(on: true);
    await air.settle();
    expect(air.configs['a']!['scan'], isTrue);

    link
      ..handleEvent({
        'type': 'found',
        'id': 'x',
        'info': {'h': 'abc', 'r': 'ROOM1', 'n': 'ANNA', 'p': '2'},
      })
      // The second pilot of the same room shows it as well.
      ..handleEvent({
        'type': 'found',
        'id': 'y',
        'info': {'h': 'abc', 'r': 'ROOM1', 'n': 'ANNA', 'p': '2'},
      })
      // A screen waiting for phones is no room.
      ..handleEvent({
        'type': 'found',
        'id': 'z',
        'info': {'h': 'def'},
      });
    expect(link.rooms.value, [
      const NearbyRoom(room: 'ROOM1', host: 'ANNA', players: 2),
    ]);

    link
      ..handleEvent({'type': 'lost', 'id': 'x'})
      ..handleEvent({'type': 'lost', 'id': 'y'});
    expect(link.rooms.value, isEmpty);

    link.scan(on: false);
    await air.settle();
    expect(air.configs['a']!['scan'], isFalse);
  });

  test('what does not parse is dropped', () async {
    final a = air.device('a').open('t', code: 'ROOM1');
    final heard = <String>[];
    a.onMessage = (event, _) => heard.add(event);
    air.device('a')
      ..handleEvent('nonsense')
      ..handleEvent({'type': 'data', 'd': '{not json', 'from': 'b'})
      ..handleEvent({'type': 'data', 'd': '[1]', 'from': 'b'})
      ..handleEvent({'type': 'data', 'd': '{"c":"t","e":1}', 'from': 'b'});
    expect(heard, isEmpty);
  });

  test(
    'a device let in for one topic can neither read nor steer another',
    () async {
      // The screen hosts an open room and has a phone paired: the guest of
      // the room is in the same session, but does not know the pad code.
      final screen = air.device('tv');
      final pad = screen.open('pad-SECRET', code: 'SECRET', advertise: true);
      final heard = <String>[];
      pad.onMessage = (event, _) => heard.add(event);
      final phone = air.device('phone').open('pad-SECRET', code: 'SECRET');
      final guest = air.device('guest');
      air.connect(['tv', 'phone', 'guest']);
      await air.settle();

      phone.send('act', {'k': 'fire'});
      await air.settle();
      expect(heard, ['act']);
      // Nothing on the air names the topic or its code.
      expect(air.wire.any((text) => text.contains('SECRET')), isFalse);

      // A message heard in the air and sent again passes the tag, but not
      // twice.
      final press = air.wire.last;
      air.device('tv').handleEvent({
        'type': 'data',
        'd': press,
        'from': 'guest',
      });
      expect(heard, ['act']);

      // The guest knows the topic's name but not its code: dropped.
      guest.open('pad-SECRET', code: 'GUESS').send('act', {'k': 'fire'});
      await air.settle();
      expect(heard, ['act']);
    },
  );
}
