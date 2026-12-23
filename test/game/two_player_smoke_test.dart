// Whole rounds take a few seconds each, many more on a busy machine:
// they get more than the default 30 s before they count as hung.
@Timeout(Duration(minutes: 3))
library;

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/game/game_config.dart';
import 'package:wargame/src/game/game_mode.dart';
import 'package:wargame/src/game/game_phase.dart';
import 'package:wargame/src/game/tank_game.dart';
import 'package:wargame/src/net/net_events.dart';
import 'package:wargame/src/net/payloads/lobby_presence.dart';
import 'package:wargame/src/net/payloads/round_start_payload.dart';
import 'package:wargame/src/net/payloads/soldier_payload.dart';

import '../helpers/fakes.dart';

// Smoke tests with two real games that hear each other through a loopback
// channel: round start, tank states, shots, hits, deaths, the defense and
// flag state of the host, the end of the round and its replay all cross
// the wire format here, so a message one side sends and the other cannot
// take shows up as a failure.

/// Host and guest in one room, both in the waiting room and seeing each
/// other.
Future<(TankGame, TankGame)> _room() async {
  final (hostNet, guestNet) = LoopbackNet.pair();
  final host = await loadedGame(net: hostNet);
  final guest = await loadedGame(net: guestNet);
  final roster = [
    LobbyPresence(
      id: host.myId,
      name: 'HOST',
      colorIndex: 0,
      phase: GamePhase.lobby.name,
      host: true,
    ),
    LobbyPresence(
      id: guest.myId,
      name: 'GUEST',
      colorIndex: 1,
      phase: GamePhase.lobby.name,
    ),
  ];
  for (final game in [host, guest]) {
    game.net.onRosterChanged?.call(roster);
    game.update(0);
  }
  return (host, guest);
}

/// Plays both games side by side, both tanks circling and firing.
Future<void> _play(List<TankGame> games, {double seconds = 10}) async {
  const dt = 1 / 30;
  for (var frame = 0; frame < seconds / dt; frame++) {
    for (final game in games) {
      game.touch
        ..thrust = true
        ..right = frame % 80 < 25
        ..fire = frame % 3 == 0;
      game.update(dt);
    }
    // Lets the messages of this frame arrive and new tanks finish loading.
    await Future<void>.delayed(Duration.zero);
  }
}

/// The host starts a round of [mode] that the guest joins, past the
/// countdown on both sides.
Future<void> _start(TankGame host, TankGame guest, GameMode mode) async {
  host.chooseMode(mode);
  final now = clock.now().millisecondsSinceEpoch;
  host.startRound(
    startedAt: mode == GameMode.defense
        ? now - GameConfig.firstWaveSeconds * 1000
        : now - 1,
  );
  await Future<void>.delayed(Duration.zero);
  host.update(0);
  guest.update(0);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a battle of two players runs, ends with a death and replays', () async {
    final (host, guest) = await _room();
    await _start(host, guest, GameMode.multi);
    expect(host.phase.value, GamePhase.playing);
    expect(guest.phase.value, GamePhase.playing);
    expect(guest.round?.seed, host.round?.seed);
    await _play([host, guest]);
    // Each sees the other's tank where it drove.
    expect(host.remoteTanks.keys, contains(guest.myId));
    expect(guest.remoteTanks.keys, contains(host.myId));

    // Down to its last hit points first: the host takes no death from a
    // tank it last saw unharmed.
    guest.myTank!.hp = 1;
    await _play([host, guest], seconds: 1);
    guest.onLocalDeath(host.myId);
    await _play([host, guest], seconds: 1);
    expect(host.phase.value, GamePhase.roundOver);
    expect(host.round?.winnerId, host.myId);

    host.watchReplay();
    expect(host.replaying.value, isTrue);
    await _play([host], seconds: 4);
    host.stopReplay();
    expect(host.phase.value, GamePhase.lobby);
    expect(host.replaying.value, isFalse);
  });

  test('a winner hit by a late shell stays the winner', () async {
    final (host, guest) = await _room();
    await _start(host, guest, GameMode.multi);
    await _play([host, guest], seconds: 1);
    guest.myTank!.hp = 1;
    await _play([host, guest], seconds: 1);
    guest.onLocalDeath(host.myId);
    await _play([host, guest], seconds: 0.2);
    expect(host.phase.value, GamePhase.roundOver);
    expect(host.outcome.value, RoundOutcome.won);

    // The shell the guest fired before it fell arrives now.
    var ends = 0;
    host.phase.addListener(() => ends++);
    host.onLocalDeath(guest.myId);
    await _play([host, guest], seconds: 0.2);
    expect(ends, 0);
    expect(host.phase.value, GamePhase.roundOver);
    expect(host.outcome.value, RoundOutcome.won);
    expect(host.round?.winnerId, host.myId);
    expect(host.winnerName.value, host.myName);
  });

  test('a heavy tank killed by one shell dies for the other too', () async {
    final (host, guest) = await _room();
    // Two Keiler, the guest's as the roster says.
    host.myColorIndex = 0;
    guest.myColorIndex = 1;
    await _start(host, guest, GameMode.multi);
    final tank = guest.myTank!;
    // Above the guard's death ceiling, within one of the host's shells.
    tank.hp = 80;
    // Standing still, so nothing scrapes health off on the way, until the
    // once-a-second state has told the host.
    for (var frame = 0; frame < 45; frame++) {
      host.update(1 / 30);
      guest.update(1 / 30);
      await Future<void>.delayed(Duration.zero);
    }
    expect(host.guard.hpOf(guest.myId), 80);

    // One shell takes the rest: the hit has to reach the host before the
    // death, or the host keeps a silent tank that drives on.
    tank.applyDamage(tank.hp * 2, killerId: host.myId, hitBy: 'shell');
    await _play([host, guest], seconds: 1);
    expect(host.remoteTanks, isNot(contains(guest.myId)));
    expect(host.phase.value, GamePhase.roundOver);
    expect(host.round?.winnerId, host.myId);
    expect(guest.phase.value, GamePhase.roundOver);
  });

  test(
    'NEW GAME takes a guest still on the end screen into the next round',
    () async {
      final (host, guest) = await _room();
      await _start(host, guest, GameMode.multi);
      await _play([host, guest], seconds: 2);
      guest.myTank!.hp = 1;
      await _play([host, guest], seconds: 1);
      guest.onLocalDeath(host.myId);
      await _play([host, guest], seconds: 1);
      expect(host.phase.value, GamePhase.roundOver);
      expect(guest.phase.value, GamePhase.roundOver);

      // The host sees whatever the guest's presence said last.
      host.net.onRosterChanged?.call([
        (host.net as LoopbackNet).presence!,
        (guest.net as LoopbackNet).presence!,
      ]);
      host.rematch();
      await _play([host, guest], seconds: 1);
      expect(host.round?.participants, contains(guest.myId));
      expect(guest.round?.seed, host.round?.seed);
      expect(guest.phase.value, isNot(GamePhase.roundOver));
    },
  );

  test('NEW GAME takes a guest whose presence lags behind along', () async {
    final (host, guest) = await _room();
    await _start(host, guest, GameMode.multi);
    await _play([host, guest], seconds: 1);
    // The last presence that still fitted Realtime's limit: in the round.
    final behind = (guest.net as LoopbackNet).presence!;
    expect(behind.phase, isNot(GamePhase.roundOver.name));
    void roster() => host.net.onRosterChanged?.call([
      (host.net as LoopbackNet).presence!,
      behind,
    ]);
    guest.myTank!.hp = 1;
    await _play([host, guest], seconds: 1);
    guest.onLocalDeath(host.myId);
    await _play([host, guest], seconds: 1);
    expect(host.phase.value, GamePhase.roundOver);
    roster();
    host.rematch();
    await _play([host, guest], seconds: 1);
    expect(host.round?.participants, contains(guest.myId));
    expect(guest.round?.seed, host.round?.seed);
  });

  test('a guest that missed the last death follows NEW GAME', () async {
    final (host, guest) = await _room();
    await _start(host, guest, GameMode.multi);
    await _play([host, guest], seconds: 1);
    final old = guest.round!;
    // The host's death never reaches the guest.
    final hostNet = host.net as LoopbackNet;
    final wire = hostNet.peer;
    hostNet.peer = null;
    host.onLocalDeath(guest.myId);
    hostNet.peer = wire;
    expect(host.phase.value, GamePhase.roundOver);
    expect(guest.phase.value, GamePhase.playing);

    host.net.onRosterChanged?.call([
      hostNet.presence!,
      (guest.net as LoopbackNet).presence!,
    ]);
    host.rematch();
    await _play([host, guest], seconds: 1);
    expect(host.round?.participants, contains(guest.myId));
    expect(guest.round?.seed, host.round?.seed);
    expect(guest.round?.startedAt, host.round?.startedAt);
    // The old round ended first, as won.
    expect(old.winnerId, guest.myId);
  });

  test('a team round left behind goes to the side heard last', () async {
    final (host, guest) = await _room();
    final now = clock.now().millisecondsSinceEpoch;
    RoundStartPayload start(int startedAt) => RoundStartPayload(
      seed: 5,
      startedAt: startedAt,
      participants: [host.myId, guest.myId, 'mate'],
      teams: {host.myId: 2, guest.myId: 1, 'mate': 1},
    );
    guest.net.onRoundStart?.call(start(now - 1));
    guest.update(0);
    expect(guest.phase.value, GamePhase.playing);
    final old = guest.round!;
    guest.onLocalDeath(host.myId);
    expect(guest.phase.value, GamePhase.spectating);
    // The teammate fell silent before the opponent did.
    guest.remoteTanks['mate']!.lastSeen = clock.now().subtract(
      const Duration(seconds: 2),
    );
    guest.net.onRoundStart?.call(start(now + 3000));
    expect(old.winnerTeam, 2);
    expect(guest.round?.startedAt, now + 3000);
  });

  test('a round start without the opponent pulls nobody out', () async {
    final (host, guest) = await _room();
    await _start(host, guest, GameMode.multi);
    await _play([host, guest], seconds: 1);
    final running = guest.round;
    guest.net.onRoundStart?.call(
      RoundStartPayload(
        seed: 5,
        startedAt: clock.now().millisecondsSinceEpoch + 3000,
        participants: [guest.myId, 'eve'],
      ),
    );
    expect(guest.round, same(running));
    expect(guest.phase.value, GamePhase.playing);
  });

  test('a team battle with CPU tanks on both sides runs', () async {
    final (host, guest) = await _room();
    host
      ..teamMode.value = true
      ..fillWithBots.value = true;
    await _start(host, guest, GameMode.multi);
    expect(host.round?.teamMode, isTrue);
    expect(guest.round?.participants, host.round?.participants);
    expect(guest.round?.bots, host.round?.bots);
    // The host's CPU tanks reach the guest in bundles.
    await _play([host, guest], seconds: 1);
    expect(guest.remoteTanks.keys, containsAll(host.botTanks.keys));
    await _play([host, guest], seconds: 15);
  });

  test('a defense round of two runs on the host and the guest', () async {
    final (host, guest) = await _room();
    await _start(host, guest, GameMode.defense);
    expect(guest.round?.defense, isTrue);
    host.credits.value = guest.credits.value = 100000;
    await _play([host, guest], seconds: 30);
    // The host runs the waves, the guest only hears of them.
    expect(host.defense.value?.wave, greaterThanOrEqualTo(1));
    expect(guest.defense.value?.wave, host.defense.value?.wave);
  });

  test('capture the flag of two runs on the host and the guest', () async {
    final (host, guest) = await _room();
    await _start(host, guest, GameMode.flag);
    expect(guest.round?.flag, isTrue);
    await _play([host, guest], seconds: 15);
    expect(guest.round?.flagHost, host.myId);
  });

  test('a squad on foot stalks the other tank, the guest walks it the same '
      'way and nobody else can order it about', () async {
    // On a clock of its own: under the load of the whole suite the wall
    // clock ran on between the frames and the squad with it.
    var now = clock.now();
    await withClock(Clock(() => now), () async {
      final (host, guest) = await _room();
      await _start(host, guest, GameMode.multi);
      await _play([host, guest], seconds: 1);
      for (final game in [host, guest]) {
        game.touch
          ..thrust = false
          ..right = false
          ..fire = false;
      }
      final prey = host.remoteTanks[guest.myId]!;
      // Towards the middle of the field, out of rifle reach.
      final at =
          prey.position -
          prey.position.normalized() * (GameConfig.rifleRange * 1.8);
      final squad = SquadPayload(
        id: host.myId,
        owner: host.myId,
        squad: '${host.myId}-q9',
        x: at.x,
        y: at.y,
        at: clock.now().millisecondsSinceEpoch,
        rifles: 4,
      );
      host.soldierField!.addSquad(squad);
      // As though the guest had seen the host pick up the gem for it.
      guest.guard.allowSpecial(host.myId);
      host.net.send(NetEvent.squad, squad.toJson());
      await Future<void>.delayed(Duration.zero);
      for (var frame = 0; frame < 90; frame++) {
        host.update(1 / 30);
        guest.update(1 / 30);
        await Future<void>.delayed(Duration.zero);
        now = now.add(const Duration(microseconds: 33333));
      }
      final route = host.soldierField!.routes[squad.squad]!;
      final copy = guest.soldierField!.routes[squad.squad]!;
      expect(route.stalking, isTrue);
      // Up to where their rifles reach, not onto the tank.
      // Within reach of their rifles, not onto the tank, which may have
      // rolled on a little since.
      final reach = route.goal!.distanceTo(prey.position);
      // A tenth more: the goal is set when the squad picks its prey, and
      // the tank's last nudge can carry it a few units further (224 against
      // 220 in one run of the whole suite).
      expect(reach, lessThan(GameConfig.rifleRange * 1.1));
      expect(reach, greaterThan(GameConfig.rifleRange / 2));
      expect(copy.goal, route.goal);
      final t = host.soldierField!.clock;
      expect(copy.at(t).distanceTo(route.at(t)), lessThan(1));

      // The guest is not the squad's commander.
      guest.net.send(
        NetEvent.squadOrder,
        SquadOrderPayload(
          id: guest.myId,
          squad: squad.squad,
          at: clock.now().millisecondsSinceEpoch,
          x: 0,
          y: 0,
        ).toJson(),
      );
      await Future<void>.delayed(Duration.zero);
      expect(route.goal, copy.goal);
    });
  });
}
