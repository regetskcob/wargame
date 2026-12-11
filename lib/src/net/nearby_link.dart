import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_watchos/flutter_watchos.dart';

/// A room somebody plays close by, found without a server.
@immutable
class NearbyRoom {
  const NearbyRoom({required this.room, required this.host, this.players = 1});

  final String room;

  /// Call sign of a pilot in it.
  final String host;
  final int players;

  @override
  bool operator ==(Object other) =>
      other is NearbyRoom &&
      other.room == room &&
      other.host == host &&
      other.players == players;

  @override
  int get hashCode => Object.hash(room, host, players);
}

/// Devices close by talking to each other directly, without the server:
/// Multipeer Connectivity on the iPhone, iPad, Apple TV and Mac
/// (`NearbyPlugin.swift`). A phone steering the game on a screen next to it
/// and a room of people on one sofa then cost none of the Realtime messages
/// that limit how many rooms play at once (`docs/netcode.md`).
///
/// One session per device carries every topic: the room's messages and the
/// phones' sticks. [open] gives a [NearbyChannel] for one topic, which
/// works much like a Realtime channel with presence. Who gets into the
/// session is decided by codes: a device shows a hash of each code it
/// takes part in, and whoever wants in must hand over the code itself.
class NearbyLink {
  NearbyLink({MethodChannel? methods, EventChannel? events})
    : _methods = methods ?? const MethodChannel('wargame/nearby'),
      _events = events ?? const EventChannel('wargame/nearby/events');

  static final instance = NearbyLink();

  /// Tests: stands in for the platform check.
  @visibleForTesting
  static bool? supportedOverride;

  /// Whether this device can talk to others nearby: the Apple apps except
  /// the watch. The Apple TV counts as iOS here. Android has no Multipeer
  /// and stays on Realtime.
  static bool get supported =>
      supportedOverride ??
      (!kIsWeb &&
          !FlutterWatchosPlatform.isWatch &&
          (defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.macOS));

  final MethodChannel _methods;
  final EventChannel _events;
  StreamSubscription<dynamic>? _subscription;

  final _channels = <NearbyChannel>[];
  var _devices = <String>{};
  var _scanning = false;
  final _found = <String, Map<String, String>>{};

  /// Rooms played close by, while [scan] is on.
  final rooms = ValueNotifier<List<NearbyRoom>>(const []);

  /// What a device shows of [code]: enough to find each other, not enough
  /// to get in.
  static String hashOf(String code) => sha256
      .convert(utf8.encode('panzer-nah:$code'))
      .toString()
      .substring(0, 12);

  /// A channel for [topic]. [code] lets others in: with [advertise] this
  /// device shows it, with [seek] it looks for those who do. A room does
  /// both, so everybody in it finds everybody. [info] is shown to all who
  /// look, as a room does with its code for the list of rooms.
  NearbyChannel open(
    String topic, {
    required String code,
    bool advertise = false,
    bool seek = false,
    Map<String, String> info = const {},
  }) {
    final channel = NearbyChannel._(
      this,
      topic,
      code: code,
      advertise: advertise,
      seek: seek,
      info: info,
    );
    _channels.add(channel);
    _listen();
    _configure();
    return channel;
  }

  /// Looks for rooms close by, for [rooms]. The system asks for the local
  /// network the first time, so only on somebody's wish.
  void scan({required bool on}) {
    if (_scanning == on) {
      return;
    }
    _scanning = on;
    if (!on) {
      _found.clear();
      rooms.value = const [];
    }
    _listen();
    _configure();
  }

  bool get scanning => _scanning;

  void _listen() {
    _subscription ??= _events.receiveBroadcastStream().listen(
      handleEvent,
      onError: (Object error) => debugPrint('Nearby link: $error'),
    );
  }

  var _configuring = false;

  /// Hands the native side everything wanted right now, once per turn of
  /// the event loop.
  void _configure() {
    if (_configuring) {
      return;
    }
    _configuring = true;
    scheduleMicrotask(() {
      _configuring = false;
      final shown = [
        for (final channel in _channels)
          if (channel.advertise) channel,
      ];
      final advertise = shown.isEmpty
          ? null
          : {
              for (final channel in shown) ...channel.info,
              'h': {for (final channel in shown) hashOf(channel.code)}
                  .join(','),
            };
      final seek = <String, bool>{
        for (final channel in _channels)
          if (channel.seek) channel.code: channel.advertise,
      };
      unawaited(
        _invoke('configure', {
          'advertise': advertise,
          'accept': [
            ...{for (final channel in shown) channel.code},
          ],
          'seek': [
            for (final MapEntry(key: code, value: mutual) in seek.entries)
              {'h': hashOf(code), 'c': code, 'm': mutual},
          ],
          'scan': _scanning,
        }),
      );
      if (_channels.isEmpty && !_scanning) {
        _devices = {};
        unawaited(_subscription?.cancel());
        _subscription = null;
      }
    });
  }

  Future<void> _invoke(String method, Object? arguments) async {
    try {
      await _methods.invokeMethod<Object?>(method, arguments);
    } on MissingPluginException {
      // A platform without the plugin: nobody is ever found.
    } on PlatformException catch (error) {
      debugPrint('Nearby link $method: $error');
    }
  }

  /// One event of the native side: who is connected, a message, or a
  /// device found or lost while scanning.
  @visibleForTesting
  void handleEvent(dynamic event) {
    if (event is! Map) {
      return;
    }
    switch (event['type']) {
      case 'peers':
        final ids = event['ids'];
        final next = {
          if (ids is List)
            for (final id in ids)
              if (id is String) id,
        };
        final came = next.difference(_devices).isNotEmpty;
        _devices = next;
        for (final channel in List.of(_channels)) {
          channel._devicesChanged(next, announce: came);
        }
      case 'data':
        final text = event['d'];
        final from = event['from'];
        if (text is! String || from is! String) {
          return;
        }
        // Anybody in the session can send anything: what does not parse is
        // dropped.
        final Object? message;
        try {
          message = jsonDecode(text);
        } on FormatException {
          return;
        }
        if (message is Map<String, dynamic>) {
          _open(message, from);
        }
      case 'found':
        final id = event['id'];
        final info = event['info'];
        if (id is String && info is Map) {
          _found[id] = {
            for (final MapEntry(:key, :value) in info.entries)
              if (key is String && value is String) key: value,
          };
          _emitRooms();
        }
      case 'lost':
        if (_found.remove(event['id']) != null) {
          _emitRooms();
        }
    }
  }

  void _emitRooms() {
    final here = {for (final channel in _channels) channel.code};
    final byRoom = <String, NearbyRoom>{};
    for (final info in _found.values) {
      final room = info['r'];
      if (room == null || room.isEmpty || here.contains(room)) {
        continue;
      }
      final name = info['n'] ?? '';
      byRoom[room] = NearbyRoom(
        room: room,
        host: name.length > 16 ? name.substring(0, 16) : name,
        players: int.tryParse(info['p'] ?? '') ?? 1,
      );
    }
    final next = byRoom.values.toList()
      ..sort((a, b) => a.room.compareTo(b.room));
    if (!listEquals(next, rooms.value)) {
      rooms.value = next;
    }
  }

  /// What goes over the air for [topic] instead of its name: the names
  /// hold the codes (`pad-<code>`), and every device in the session hears
  /// every message, also those let in for another topic.
  static String topicId(String topic) => sha256
      .convert(utf8.encode('panzer-nah-topic:$topic'))
      .toString()
      .substring(0, 16);

  /// The tag that proves a message of a topic was sent by somebody who
  /// knows its code: without it a device let in for an open room could
  /// steer the tank of a phone paired to the same screen.
  static String tagOf(String code, String body) => Hmac(
    sha256,
    utf8.encode('panzer-nah-msg:$code'),
  ).convert(utf8.encode(body)).toString();

  /// A message from another device: only the channels of its topic whose
  /// code checks out get it.
  void _open(Map<String, dynamic> wire, String device) {
    final topic = wire['t'];
    final body = wire['b'];
    final tag = wire['m'];
    if (topic is! String || body is! String || tag is! String) {
      return;
    }
    final Object? message;
    try {
      message = jsonDecode(body);
    } on FormatException {
      return;
    }
    if (message is! Map<String, dynamic>) {
      return;
    }
    for (final channel in List.of(_channels)) {
      if (topicId(channel.topic) == topic && tagOf(channel.code, body) == tag) {
        channel._incoming(message, device);
      }
    }
  }

  void _route(Map<String, dynamic> message, String device, NearbyChannel? not) {
    final topic = message['c'];
    for (final channel in List.of(_channels)) {
      if (channel.topic == topic && !identical(channel, not)) {
        channel._incoming(message, device);
      }
    }
  }

  void _send(
    NearbyChannel from,
    Map<String, dynamic> message, {
    required bool reliable,
  }) {
    final text = jsonEncode(message);
    // Another game on this device in the same topic (the second player on a
    // television) hears it too: the session sends nothing back to its own
    // device.
    if (_channels.any(
      (channel) => channel.topic == from.topic && !identical(channel, from),
    )) {
      scheduleMicrotask(
        () => _route(jsonDecode(text) as Map<String, dynamic>, _here, from),
      );
    }
    if (_devices.isNotEmpty) {
      final body = jsonEncode({
        for (final MapEntry(:key, :value) in message.entries)
          if (key != 'c') key: value,
      });
      final wire = jsonEncode({
        't': topicId(from.topic),
        'b': body,
        'm': tagOf(from.code, body),
      });
      unawaited(_invoke('send', {'d': wire, 'r': reliable}));
    }
  }

  void _close(NearbyChannel channel) {
    _channels.remove(channel);
    _configure();
  }

  /// Stands for this device where a message came from another game on it.
  static const _here = '~here';
}

/// One topic on the [NearbyLink], with presence: everybody on it tracks a
/// small record of themselves and sees those of the others, which go away
/// when their device does.
class NearbyChannel {
  NearbyChannel._(
    this._link,
    this.topic, {
    required this.code,
    required this.advertise,
    required this.seek,
    required Map<String, String> info,
    // ignore: prefer_initializing_formals, the field is private, the name is not
  }) : _info = info;

  final NearbyLink _link;
  final String topic;
  final String code;
  final bool advertise;
  final bool seek;

  /// Tells this end apart from the others on the topic.
  final id = [
    for (var i = 0; i < 12; i++) Random().nextInt(16).toRadixString(16),
  ].join();

  Map<String, String> get info => _info;
  Map<String, String> _info;

  /// What this device shows to those who look, see [NearbyLink.open].
  set info(Map<String, String> value) {
    if (mapEquals(value, _info)) {
      return;
    }
    _info = value;
    if (!_closed) {
      _link._configure();
    }
  }

  /// A message of somebody else on the topic.
  void Function(String event, Map<String, dynamic> payload)? onMessage;

  /// Somebody came, went or changed their record.
  void Function()? onPresence;

  /// The record of somebody who went.
  void Function(Map<String, dynamic> record)? onLeave;

  Map<String, dynamic>? _own;
  String? _ownJson;
  final _others = <String, ({String device, Map<String, dynamic> record})>{};
  var _reliableSent = 0;
  var _passingSent = 0;

  /// The highest count heard of each end, see [_fresh].
  final _seen = <String, int>{};
  var _closed = false;

  /// Everybody's records, the own one first.
  List<Map<String, dynamic>> get presences => [
    ?_own,
    for (final other in _others.values) other.record,
  ];

  /// The records of the others.
  List<Map<String, dynamic>> get others => [
    for (final other in _others.values) other.record,
  ];

  /// Shows [record] to the others, also to those who come later.
  void track(Map<String, dynamic> record) {
    final json = jsonEncode(record);
    if (_closed || json == _ownJson) {
      return;
    }
    _ownJson = json;
    _own = jsonDecode(json) as Map<String, dynamic>;
    _announce();
    onPresence?.call();
  }

  void _announce({bool reply = false}) {
    final own = _own;
    if (own != null) {
      _raw(_presence, {...own, if (reply) _replyMark: 1}, reliable: true);
    }
  }

  /// Sends [payload] to everybody else on the topic. Without [reliable] a
  /// lost message is not sent again, right for what the next one replaces.
  void send(
    String event,
    Map<String, dynamic> payload, {
    bool reliable = true,
  }) => _raw(event, payload, reliable: reliable);

  void _raw(
    String event,
    Map<String, dynamic> payload, {
    required bool reliable,
  }) {
    if (_closed) {
      return;
    }
    _link._send(this, {
      'c': topic,
      'f': id,
      'e': event,
      'p': payload,
      // Counted apart: what is sent again when lost comes in order, the
      // rest may pass it.
      if (reliable) 'n': _reliableSent++ else 'u': _passingSent++,
    }, reliable: reliable);
  }

  void _incoming(Map<String, dynamic> message, String device) {
    final from = message['f'];
    final event = message['e'];
    final payload = message['p'];
    if (_closed ||
        from is! String ||
        from == id ||
        event is! String ||
        payload is! Map<String, dynamic> ||
        !_fresh(from, message)) {
      return;
    }
    switch (event) {
      case _presence:
        final known = _others.containsKey(from);
        final reply = payload.remove(_replyMark) != null;
        _others[from] = (device: device, record: payload);
        if (!known && !reply) {
          // The newcomer may have missed this end's record.
          _announce(reply: true);
        }
        onPresence?.call();
      case _bye:
        _drop([from]);
      default:
        onMessage?.call(event, payload);
    }
  }

  /// Whether [message] of the end [from] is new: a tagged message heard in
  /// the air and sent again (a press, the sticks) would still check out,
  /// so each end counts what it sends and nothing older passes twice.
  bool _fresh(String from, Map<String, dynamic> message) {
    final (key, count) = switch (message) {
      {'n': final int n} => (from, n),
      {'u': final int u} => ('$from~u', u),
      _ => (null, 0),
    };
    if (key == null || count <= (_seen[key] ?? -1)) {
      return false;
    }
    _seen[key] = count;
    return true;
  }

  void _devicesChanged(Set<String> devices, {required bool announce}) {
    _drop([
      for (final MapEntry(key: from, value: other) in _others.entries)
        if (other.device != NearbyLink._here && !devices.contains(other.device))
          from,
    ]);
    if (announce) {
      _announce();
    }
  }

  void _drop(List<String> ends) {
    final left = [for (final end in ends) ?_others.remove(end)];
    if (left.isEmpty) {
      return;
    }
    for (final other in left) {
      onLeave?.call(other.record);
    }
    onPresence?.call();
  }

  /// Leaves the topic. The others see this end go.
  void close() {
    if (_closed) {
      return;
    }
    _raw(_bye, const {}, reliable: true);
    _closed = true;
    _others.clear();
    _link._close(this);
  }

  static const _presence = '~p';
  static const _bye = '~b';
  static const _replyMark = '~re';
}
