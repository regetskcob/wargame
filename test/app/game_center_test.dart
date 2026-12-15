import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/app/game_center.dart';
import 'package:wargame/src/game/progress.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('wargame/game_center');
  late List<MethodCall> calls;
  late bool signedIn;

  setUp(() {
    calls = [];
    signedIn = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return call.method == 'signIn' ? signedIn : true;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('badges and boards go out under their ids', () async {
    final center = GameCenter(supported: true);
    await center.unlock(['first_win', 'veteran']);
    await center.submit(GameCenter.rating, 1234);
    // A yes is kept: one sign-in for both.
    expect(calls.map((c) => c.method), ['signIn', 'unlock', 'submit']);
    expect(calls[1].arguments, {
      'ids': [
        'de.regetskcob.wargame.badge.first_win',
        'de.regetskcob.wargame.badge.veteran',
      ],
    });
    expect(calls[2].arguments, {
      'board': 'de.regetskcob.wargame.rating',
      'value': 1234,
    });
  });

  test('nothing goes out without a player, and a no is asked again', () async {
    signedIn = false;
    final center = GameCenter(supported: true);
    await center.unlock(['first_win']);
    await center.submit(GameCenter.xp, 50);
    expect(calls.map((c) => c.method), ['signIn', 'signIn']);
    // Signed in in the settings since.
    signedIn = true;
    await center.submit(GameCenter.xp, 50);
    expect(calls.map((c) => c.method).skip(2), ['signIn', 'submit']);
  });

  test('empty badges and zero scores are not sent', () async {
    final center = GameCenter(supported: true);
    await center.unlock(const []);
    await center.submit(GameCenter.waves, 0);
    expect(calls, isEmpty);
  });

  test('off where there is no Game Center', () async {
    final center = GameCenter(supported: false);
    expect(await center.signIn(), isFalse);
    await center.unlock(['first_win']);
    expect(calls, isEmpty);
    // Android in tests: off by default.
    expect(GameCenter().supported, isFalse);
  });

  test('a missing plugin fails quietly', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    final center = GameCenter(supported: true);
    expect(await center.signIn(), isFalse);
    await center.unlock(['first_win']);
  });

  test('every badge has an achievement in the store tool, with a picture', () {
    // tool/store/game_center.py creates the achievements in App Store
    // Connect: a badge missing there would be sent and never show.
    final tool = File('tool/store/game_center.py').readAsStringSync();
    for (final achievement in Achievement.all) {
      expect(
        tool,
        contains('("${achievement.code}", '),
        reason: achievement.code,
      );
      expect(
        File('store/ios/game-center/${achievement.code}.png').existsSync(),
        isTrue,
        reason: achievement.code,
      );
    }
    for (final board in [GameCenter.rating, GameCenter.xp, GameCenter.waves]) {
      expect(tool, contains('("${board.split('.').last}", '), reason: board);
    }
  });
}
