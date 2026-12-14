import 'dart:math';

import 'game_config.dart';
import '../l10n/l10n.dart';

/// How well the CPU tanks fight.
enum BotLevel {
  easy(
    'Leicht',
    'Easy',
    aimError: 0.24,
    reaction: 0.8,
    think: 0.28,
    lead: 0.4,
    holdFire: 10,
  ),
  normal(
    'Mittel',
    'Normal',
    aimError: 0.16,
    reaction: 0.5,
    think: 0.15,
    lead: 0.8,
    holdFire: 8,
  ),
  hard(
    'Schwer',
    'Hard',
    aimError: 0.075,
    reaction: 0.3,
    think: 0.1,
    lead: 1,
    holdFire: 5,
  );

  const BotLevel(
    this._labelDe,
    this._labelEn, {
    required this.aimError,
    required this.reaction,
    required this.think,
    required this.lead,
    required this.holdFire,
  });

  final String _labelDe;
  final String _labelEn;

  String get label => tr(_labelDe, _labelEn);

  /// Largest aiming mistake in radians, before distance makes it worse.
  final double aimError;

  /// Seconds on target before the first shot.
  final double reaction;

  /// Seconds between decisions about where to drive.
  final double think;

  /// How much of the target's movement the aim leads, 0 to 1.
  final double lead;

  /// Seconds into the round before a CPU tank goes for people, unless it
  /// is hit first; other CPU tanks it fights from the start. A play test
  /// found new players destroyed within ten seconds, before they had found
  /// the sticks.
  final double holdFire;

  /// Rating a CPU tank of this level counts with.
  int get rating => switch (this) {
    BotLevel.easy => 800,
    BotLevel.normal => 1000,
    BotLevel.hard => 1200,
  };

  /// What the experience of a round with CPU tanks of this level is
  /// multiplied by. Testers found hard rounds earned no more than easy
  /// ones. The server applies it (record_round, migration 0026) from
  /// [rating], only when the round ticket counted CPU tanks; this copy is
  /// for the hint in the level choice.
  double get xpFactor => switch (this) {
    BotLevel.easy => 0.75,
    BotLevel.normal => 1,
    BotLevel.hard => 1.5,
  };

  /// How much closer a person seems than a CPU tank when a CPU tank picks
  /// its target: left to the nearest, the CPU tanks fought each other and
  /// doing nothing won; pulled too hard, all of them went for the player at
  /// once and normal could hardly be survived.
  double get humanPull => switch (this) {
    easy => 0.35,
    normal || hard => 0.5,
  };

  /// How much longer a CPU tank of this level takes between shots than a
  /// person in the same vehicle. Easy has its endless ammunition for that.
  double get fireFactor => switch (this) {
    easy => 1,
    normal => 1.6,
    hard => 1.2,
  };

  /// How far the touch aim assist reaches against CPU tanks of this level.
  /// On easy three in four idle phone players won with the full reach, so
  /// there it only helps with tanks already close.
  double get assistRange => switch (this) {
    easy => GameConfig.assistRangeEasy,
    normal || hard => GameConfig.assistRange,
  };

  /// Hard bots dodge barrages and keep their distance smarter.
  bool get evasive => this == hard;

  static BotLevel of(int? index) =>
      index == null || index < 0 || index >= values.length
      ? normal
      : values[index];
}

/// How many CPU tanks join a round. Alone there are always
/// [GameConfig.minBots] to [GameConfig.maxBots]. With other people only when
/// [fill] is on: up to [fillTo] tanks in all, and in a team round one more
/// if that makes the teams even. Whenever CPU tanks come, at least as many
/// as there are people: two on one screen against a single CPU tank, or
/// four in a room filled up to four with none, had nobody to fight. In a
/// round of teams a [teamSize] picked by the host goes first: both sides
/// are filled up to it.
int botsFor({
  required bool solo,
  required int humans,
  required bool fill,
  required bool teams,
  int fillTo = GameConfig.fillTo,
  int? teamSize,
  Random? random,
}) {
  // The host set the size of the teams: CPU tanks fill both sides up to
  // it, alone as with others. More people than that play without them.
  if (teams && teamSize != null && (solo || fill)) {
    return max(teamSize * 2 - humans, 0);
  }
  if (solo) {
    final roll = (random ?? Random()).nextInt(
      GameConfig.maxBots - GameConfig.minBots + 1,
    );
    return max(GameConfig.minBots + roll, humans);
  }
  if (!fill) {
    return 0;
  }
  var bots = max(fillTo - humans, humans);
  if (teams && (humans + bots).isOdd) {
    bots++;
  }
  return bots;
}
