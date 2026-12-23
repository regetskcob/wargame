import 'package:flutter_test/flutter_test.dart';
import 'package:wargame/src/app/game_center.dart';
import 'package:wargame/src/db/profile_service.dart';
import 'package:wargame/src/db/score_service.dart';
import 'package:wargame/src/db/supabase_schema.g.dart';
import 'package:wargame/src/game/components/tank_painter.dart';
import 'package:wargame/src/game/pilot_progress.dart';
import 'package:wargame/src/game/round_stats.dart';

import '../helpers/fakes.dart';

/// Hands out numbered tickets and keeps what each round was recorded with.
class _TicketScores implements ScoreService {
  _TicketScores({this.guest = false});

  final bool guest;
  final cpuAsked = <int>[];
  final recordedWith = <String?>[];

  @override
  bool get isGuest => guest;

  @override
  Future<String?> startRound({int cpu = 0}) async {
    cpuAsked.add(cpu);
    return 'ticket-${cpuAsked.length}';
  }

  @override
  Future<RoundRecord?> recordRound({
    required String name,
    required RoundStats stats,
    required bool won,
    required int tankType,
    List<String> beaten = const [],
    List<String> beatenBy = const [],
    int cpuBeaten = 0,
    int cpuBeatenBy = 0,
    int cpuRating = 1000,
    String? ticket,
    int waves = 0,
    bool wavesBaseFell = false,
  }) async {
    recordedWith.add(ticket);
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Keeps what would go to Game Center.
class _Center extends GameCenter {
  _Center() : super(supported: true);

  final unlocked = <String>[];
  final boards = <String, int>{};
  int signIns = 0;

  @override
  Future<bool> signIn() async {
    signIns++;
    return true;
  }

  @override
  Future<void> unlock(Iterable<String> codes) async => unlocked.addAll(codes);

  @override
  Future<void> submit(String board, int value) async => boards[board] = value;
}

/// An account whose rounds the server takes.
class _AccountScores implements ScoreService {
  _AccountScores({this.guest = false, this.recorded = true, this.later});

  /// What the account holds when asked after the round.
  final ScoresRow? later;
  final bool guest;
  final bool recorded;

  @override
  bool get isGuest => guest;

  @override
  Future<String?> startRound({int cpu = 0}) async => 'ticket';

  @override
  Future<RoundRecord?> recordRound({
    required String name,
    required RoundStats stats,
    required bool won,
    required int tankType,
    List<String> beaten = const [],
    List<String> beatenBy = const [],
    int cpuBeaten = 0,
    int cpuBeatenBy = 0,
    int cpuRating = 1000,
    String? ticket,
    int waves = 0,
    bool wavesBaseFell = false,
  }) async => recorded
      ? const RoundRecord(rating: 1016, ratingChange: 16, xp: 340, xpGained: 60)
      : null;

  @override
  Future<List<TankScoresRow>> myTankScores() async => const [];

  @override
  Future<ScoresRow?> myScore() async => later;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Profiles implements ProfileService {
  _Profiles([this.owned = const {}]);

  final Set<String> owned;

  @override
  Future<Set<String>> achievements() async => owned;

  @override
  Future<void> unlock(Iterable<String> codes) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<void> finish(PilotProgress progress) => progress.recordRound(
    name: 'Darwin',
    stats: RoundStats(),
    won: true,
    tankType: TankType.hermelin,
    hpLeft: 50,
    soldiers: 0,
    night: false,
    beaten: const [],
    beatenBy: const [],
    cpuBeaten: 3,
  );

  test('a round hands in the ticket taken at its start, once', () async {
    final scores = _TicketScores();
    final progress = PilotProgress(scores: scores, profiles: FakeProfiles());
    progress.startRound(cpu: 3);
    await finish(progress);
    expect(scores.cpuAsked, [3]);
    expect(scores.recordedWith, ['ticket-1']);
    // A second recording without a new start has no ticket left to use.
    await finish(progress);
    expect(scores.recordedWith, ['ticket-1', null]);
    progress.startRound(cpu: 0);
    await finish(progress);
    expect(scores.recordedWith.last, 'ticket-2');
  });

  test('guests take no ticket', () async {
    final scores = _TicketScores(guest: true);
    final progress = PilotProgress(scores: scores, profiles: FakeProfiles());
    progress.startRound(cpu: 4);
    await finish(progress);
    expect(scores.cpuAsked, isEmpty);
    expect(scores.recordedWith, isEmpty);
    expect(progress.unranked.value, isTrue);
  });

  test('the ticket goes into the parameters only when there is one', () {
    Map<String, dynamic> params(String? ticket) => ScoreService.roundParams(
      name: 'Darwin',
      stats: RoundStats(),
      won: false,
      tankType: 0,
      ticket: ticket,
    );
    expect(params('abc')['p_ticket'], 'abc');
    // Old databases refuse parameters they do not know.
    expect(params(null).containsKey('p_ticket'), isFalse);
  });

  test('only a defense round sends its waves', () {
    Map<String, dynamic> params(int waves) => ScoreService.roundParams(
      name: 'Darwin',
      stats: RoundStats(),
      won: true,
      tankType: 0,
      waves: waves,
      wavesBaseFell: true,
    );
    expect(params(14)['p_waves'], 14);
    expect(params(14)['p_waves_base_fell'], isTrue);
    expect(params(0).keys.where((k) => k.startsWith('p_waves')), isEmpty);
  });

  testWidgets('a win the loser confirms later shows on the end screen', (
    tester,
  ) async {
    final progress = PilotProgress(
      scores: _AccountScores(
        later: ScoresRow({'rating': 1028, 'xp': 350, 'rated_rounds': 1}),
      ),
      profiles: _Profiles(),
    );
    Future<void> beat() => progress.recordRound(
      name: 'Darwin',
      stats: RoundStats(),
      won: true,
      tankType: TankType.hermelin,
      hpLeft: 50,
      soldiers: 0,
      night: false,
      beaten: const ['somebody'],
      beatenBy: const [],
    );
    await beat();
    expect(progress.lastRecord.value?.ratingChange, 16);
    await tester.pump(PilotProgress.confirmWait);
    expect(progress.lastRecord.value?.ratingChange, 28);
    expect(progress.lastRecord.value?.xpGained, 70);
    expect(progress.rating.value, 1028);

    // Not once the next round is under way.
    await beat();
    progress.clearRound();
    await tester.pump(PilotProgress.confirmWait);
    expect(progress.lastRecord.value, isNull);
  });

  group('Game Center', () {
    Future<void> win(PilotProgress progress, {int waves = 0}) =>
        progress.recordRound(
          name: 'Darwin',
          stats: RoundStats()..kills = 1,
          won: true,
          tankType: TankType.hermelin,
          hpLeft: 50,
          soldiers: 0,
          night: false,
          beaten: const [],
          beatenBy: const [],
          waves: waves,
        );

    test(
      'a recorded round mirrors experience, rating, waves and badges',
      () async {
        final center = _Center();
        final progress = PilotProgress(
          scores: _AccountScores(),
          profiles: _Profiles(),
          gameCenter: center,
        );
        await win(progress, waves: 27);
        expect(center.boards, {
          GameCenter.xp: 340,
          GameCenter.rating: 1016,
          // The server counts at most 20.
          GameCenter.waves: 20,
        });
        expect(center.unlocked, containsAll(['first_kill', 'first_win']));
      },
    );

    test('a refused round sends nothing', () async {
      final center = _Center();
      final progress = PilotProgress(
        scores: _AccountScores(recorded: false),
        profiles: _Profiles(),
        gameCenter: center,
      );
      await win(progress);
      expect(center.boards, isEmpty);
      expect(center.unlocked, isEmpty);
    });

    test('loading brings Game Center up to the account', () async {
      final center = _Center();
      final progress = PilotProgress(
        scores: _AccountScores(),
        profiles: _Profiles({'veteran'}),
        gameCenter: center,
      );
      await progress.load();
      await Future<void>.delayed(Duration.zero);
      expect(center.unlocked, ['veteran']);
    });

    test(
      'guests earn badges in Game Center only, each once, no boards',
      () async {
        final center = _Center();
        final progress = PilotProgress(
          scores: _AccountScores(guest: true),
          profiles: _Profiles(),
          gameCenter: center,
        );
        await win(progress, waves: 9);
        final first = [...center.unlocked];
        expect(first, containsAll(['first_kill', 'first_win']));
        // Neither the number of rounds nor the vehicles won with are known.
        expect(first, isNot(contains('veteran')));
        await win(progress, waves: 9);
        expect(center.unlocked, first);
        expect(center.boards, isEmpty);
        expect(progress.badges.value, isEmpty);
      },
    );

    test('the second player of a split screen stays out', () async {
      final center = _Center();
      final progress = PilotProgress(
        scores: _AccountScores(),
        profiles: _Profiles(),
        gameCenter: center,
        mirrored: () => false,
      );
      await win(progress);
      expect(center.boards, isEmpty);
      expect(center.unlocked, isEmpty);
    });
  });
}
