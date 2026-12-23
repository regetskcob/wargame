import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../app/game_center.dart';
import '../db/profile_service.dart';
import '../db/score_service.dart';
import 'game_config.dart';
import 'components/tank_painter.dart';
import 'progress.dart';
import 'round_stats.dart';

/// Rank, rating and badges of the local pilot, and what the last round
/// brought. Loaded once at the start and brought up to date after every
/// round.
class PilotProgress {
  PilotProgress({
    required this.scores,
    required this.profiles,
    GameCenter? gameCenter,
    bool Function()? mirrored,
  }) : gameCenter = gameCenter ?? GameCenter(),
       _mirrored = mirrored ?? _always;

  final ScoreService scores;
  final ProfileService profiles;

  /// Where badges and standings are mirrored on Apple devices.
  final GameCenter gameCenter;

  /// Whether this pilot is the device's own: the second player of a split
  /// screen plays on the same Game Center player, so their rounds stay out.
  final bool Function() _mirrored;
  static bool _always() => true;

  void _unlock(Iterable<String> codes) {
    if (_mirrored()) {
      unawaited(gameCenter.unlock(codes));
    }
  }

  void _submit(String board, int value) {
    if (_mirrored()) {
      unawaited(gameCenter.submit(board, value));
    }
  }

  /// Badges a guest earned in this session. Guests have none on the
  /// server, so they only go to Game Center, once each.
  final _guestBadges = <String>{};

  final rank = ValueNotifier<Rank>(Rank.of(0));

  /// Null until a round against a rated opponent moved it, like the dash in
  /// the leaderboard.
  final rating = ValueNotifier<int?>(null);
  final badges = ValueNotifier<Set<String>>({});

  /// Filled in at the end of a round, cleared when the next one starts.
  final lastRecord = ValueNotifier<RoundRecord?>(null);
  final newBadges = ValueNotifier<List<Achievement>>(const []);
  final rankedUp = ValueNotifier<bool>(false);

  /// The last round went unrecorded because the pilot plays as a guest.
  final unranked = ValueNotifier<bool>(false);

  int _rounds = 0;

  /// The server's ticket for the round under way, while it is being taken.
  Future<String?>? _ticket;

  /// Whether the pilot's rank allows driving [type].
  bool vehicleUnlocked(TankType type) => rank.value.level >= type.level;

  /// Whether the pilot's rank allows paint scheme [color].
  bool unlocked(int color) =>
      rank.value.level >=
      GameConfig.colorLevels[color % GameConfig.colorLevels.length];

  Future<void> load() async {
    final scoreLoad = scores.myScore();
    final badgeLoad = profiles.achievements();
    final score = await scoreLoad;
    if (score != null) {
      rank.value = Rank.of(score.xp);
      rating.value = score.ratedRounds > 0 ? score.rating : null;
      _rounds = score.rounds;
    }
    badges.value = await badgeLoad;
    // Brings Game Center up to what the account holds, also for badges
    // and experience from before it was mirrored or from another device.
    if (!scores.isGuest) {
      _unlock(badges.value);
      _submit(GameCenter.xp, rank.value.xp);
      if (rating.value case final rated?) {
        _submit(GameCenter.rating, rated);
      }
    } else {
      if (_mirrored()) {
        unawaited(gameCenter.signIn());
      }
    }
  }

  void clearRound() {
    lastRecord.value = null;
    newBadges.value = const [];
    rankedUp.value = false;
    unranked.value = false;
  }

  /// The local pilot's round with [cpu] CPU tanks starts: takes the
  /// server's ticket that [recordRound] hands in at its end. Guests are not
  /// ranked and take none.
  void startRound({required int cpu}) {
    _ticket = scores.isGuest ? null : scores.startRound(cpu: cpu);
  }

  /// Records the round and hands out the badges it earned.
  Future<void> recordRound({
    required String name,
    required RoundStats stats,
    required bool won,
    required TankType tankType,
    required double hpLeft,
    required int soldiers,
    required bool night,
    required List<String> beaten,
    required List<String> beatenBy,
    int cpuBeaten = 0,
    int cpuBeatenBy = 0,
    int cpuRating = 1000,
    int waves = 0,
    bool wavesBaseFell = false,
  }) async {
    // Only accounts are ranked: no experience, rating or badges for guests.
    // Their badges only go to Game Center, as far as one round tells them.
    if (scores.isGuest) {
      unranked.value = true;
      final earned = Achievement.newlyEarned(
        RoundContext(
          stats: stats,
          won: won,
          hpLeft: hpLeft,
          soldiers: soldiers,
          night: night,
          tankType: tankType,
        ),
        _guestBadges,
      );
      _guestBadges.addAll(earned.map((a) => a.code));
      _unlock(earned.map((a) => a.code));
      return;
    }
    // Every ticket counts once: the next round takes a new one.
    final ticket = _ticket;
    _ticket = null;
    final record = await scores.recordRound(
      name: name,
      stats: stats,
      won: won,
      tankType: tankType.index,
      beaten: beaten,
      beatenBy: beatenBy,
      cpuBeaten: cpuBeaten,
      cpuBeatenBy: cpuBeatenBy,
      cpuRating: cpuRating,
      ticket: await ticket,
      waves: waves,
      wavesBaseFell: wavesBaseFell,
    );
    // A refused round earns no badges either: the database only takes
    // badges right after a recorded round.
    if (record == null) {
      return;
    }
    _rounds++;
    final before = rank.value.level;
    rank.value = Rank.of(record.xp);
    if (rating.value != null || record.ratingChange != 0) {
      rating.value = record.rating;
    } else {
      // A rated round can leave the rating where it was: ask whether this
      // one counted.
      final score = await scores.myScore();
      if (score != null && score.ratedRounds > 0) {
        rating.value = score.rating;
      }
    }
    rankedUp.value = rank.value.level > before;
    lastRecord.value = record;
    _submit(GameCenter.xp, record.xp);
    if (rating.value case final rated?) {
      _submit(GameCenter.rating, rated);
    }
    if (beaten.isNotEmpty) {
      unawaited(_lateGain(record));
    }
    // The server counts at most 20 waves (migration 0022), and the board
    // shows what it counted.
    _submit(GameCenter.waves, min(waves, 20));
    final tanksWithWins = <TankType>{
      if (won) tankType,
      for (final row in await scores.myTankScores())
        if ((row.wins ?? 0) > 0 && row.tankType != null)
          TankType.values[row.tankType! % TankType.values.length],
    };
    final earned = Achievement.newlyEarned(
      RoundContext(
        stats: stats,
        won: won,
        hpLeft: hpLeft,
        soldiers: soldiers,
        night: night,
        tankType: tankType,
        totalRounds: _rounds,
        tanksWithWins: tanksWithWins,
      ),
      badges.value,
    );
    if (earned.isEmpty) {
      return;
    }
    badges.value = {...badges.value, for (final a in earned) a.code};
    newBadges.value = earned;
    unawaited(profiles.unlock(earned.map((a) => a.code)));
    _unlock(earned.map((a) => a.code));
  }

  /// How long the opponents' games get to confirm a win.
  static const confirmWait = Duration(seconds: 4);

  /// A win over people counts once their games recorded the defeat
  /// (migration 0027), often a moment after this pilot's own round went in:
  /// asks once more and adds what came on top of [record].
  Future<void> _lateGain(RoundRecord record) async {
    await Future<void>.delayed(confirmWait);
    // The next round is under way, its end shows the totals.
    if (!identical(lastRecord.value, record)) {
      return;
    }
    final score = await scores.myScore();
    if (score == null || !identical(lastRecord.value, record)) {
      return;
    }
    final gained = score.xp - record.xp;
    final change = score.rating - record.rating;
    if (gained <= 0 && change <= 0) {
      return;
    }
    final before = rank.value.level;
    rank.value = Rank.of(score.xp);
    rating.value = score.rating;
    if (rank.value.level > before) {
      rankedUp.value = true;
    }
    lastRecord.value = RoundRecord(
      rating: score.rating,
      ratingChange: record.ratingChange + change,
      xp: score.xp,
      xpGained: record.xpGained + gained,
    );
    _submit(GameCenter.xp, score.xp);
    _submit(GameCenter.rating, score.rating);
  }
}
