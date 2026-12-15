import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../watch/watch_support.dart';

/// Mirrors badges and standings to Game Center on Apple devices, so they
/// show in Apple's Games app, on the player's profile and to their friends.
/// The native side is `GameCenterPlugin.swift` (the same file in `ios/`,
/// `tvos/` and `macos/`).
///
/// Game Center is only a mirror: the rating, experience and badges of an
/// account come from `record_round` as before, and only what the server
/// took goes on to Game Center (see `PilotProgress`). Signing in is quiet,
/// with no sheet and no button, and every call fails quietly: a player not
/// signed in to Game Center on the device simply plays without it.
class GameCenter {
  GameCenter({MethodChannel? channel, bool? supported})
    : _channel = channel ?? const MethodChannel('wargame/game_center'),
      supported = supported ?? _onApple;

  final MethodChannel _channel;

  /// Off on Android, the web and both watches (the watch app has no
  /// plugin), so the calls never reach a missing channel there.
  final bool supported;

  static bool get _onApple =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS) &&
      !onWatch;

  /// The ids in App Store Connect. Badges keep their code
  /// (`Achievement.code`) behind the prefix.
  static const _prefix = 'de.regetskcob.wargame';
  static String achievementId(String code) => '$_prefix.badge.$code';
  static const rating = '$_prefix.rating';
  static const xp = '$_prefix.xp';
  static const waves = '$_prefix.waves';

  Future<bool>? _signIn;

  /// Signs in, quietly. Calls while one is under way wait for its answer;
  /// after a no, the next call asks again, since the player may have
  /// signed in in the settings since.
  Future<bool> signIn() => _signIn ??= _ask('signIn', null).then((done) {
    if (!done) {
      _signIn = null;
    }
    return done;
  });

  Future<void> unlock(Iterable<String> codes) async {
    final ids = [for (final code in codes) achievementId(code)];
    if (ids.isEmpty || !await _ready) {
      return;
    }
    await _ask('unlock', {'ids': ids});
  }

  Future<void> submit(String board, int value) async {
    if (value <= 0 || !await _ready) {
      return;
    }
    await _ask('submit', {'board': board, 'value': value});
  }

  Future<bool> get _ready async => supported && await signIn();

  Future<bool> _ask(String method, Object? arguments) async {
    if (!supported) {
      return false;
    }
    try {
      final done = await _channel
          .invokeMethod<bool>(method, arguments)
          .timeout(const Duration(seconds: 20));
      return done ?? false;
    } on Object {
      // No plugin (an old build, a test), no network, no player.
      return false;
    }
  }
}
