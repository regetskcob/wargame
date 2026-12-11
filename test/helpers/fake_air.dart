import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/net/nearby_link.dart';

/// The air between devices close by, without Multipeer: every device gets
/// a [NearbyLink] whose native side is this class. [connect] puts devices
/// into one session, as the invitations would, and what one sends reaches
/// the others in it.
class FakeAir {
  final _links = <String, NearbyLink>{};
  var _session = <String>{};

  /// What each device last asked of its native side.
  final configs = <String, Map<Object?, Object?>>{};

  /// Every message put on the air: who sent it, the message, and whether
  /// it was to be sent again when lost.
  final sent = <({String from, Map<String, dynamic> message, bool reliable})>[];

  /// Every message exactly as it went over the air.
  final wire = <String>[];

  NearbyLink device(String name) {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final methods = MethodChannel('air/$name');
    final events = EventChannel('air/$name/events');
    messenger
      ..setMockMethodCallHandler(methods, (call) async {
        final arguments = call.arguments as Map<Object?, Object?>;
        switch (call.method) {
          case 'configure':
            configs[name] = arguments;
          case 'send':
            final text = arguments['d']! as String;
            wire.add(text);
            sent.add((
              from: name,
              // The body of what went over the air; topic and tag stay
              // around it.
              message: jsonDecode(
                (jsonDecode(text) as Map<String, dynamic>)['b']! as String,
              ) as Map<String, dynamic>,
              reliable: arguments['r']! as bool,
            ));
            if (_session.contains(name)) {
              for (final other in _session.where((other) => other != name)) {
                _links[other]!.handleEvent({
                  'type': 'data',
                  'd': text,
                  'from': name,
                });
              }
            }
        }
        return name;
      })
      ..setMockStreamHandler(
        events,
        MockStreamHandler.inline(onListen: (_, _) {}),
      );
    return _links[name] = NearbyLink(methods: methods, events: events);
  }

  /// Puts [names] into one session and tells each who else is in it.
  void connect(Iterable<String> names) {
    final before = _session;
    _session = names.toSet();
    for (final name in {...before, ..._session}) {
      _links[name]!.handleEvent({
        'type': 'peers',
        'ids': _session.contains(name)
            ? [
                for (final other in _session)
                  if (other != name) other,
              ]
            : const <String>[],
      });
    }
  }

  /// Lets the method calls and their answers run.
  Future<void> settle() async {
    for (var i = 0; i < 6; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  /// Messages on the air with the event [event].
  Iterable<({String from, Map<String, dynamic> message, bool reliable})> of(
    String event,
  ) => sent.where((entry) => entry.message['e'] == event);
}
