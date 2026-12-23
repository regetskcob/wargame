import 'dart:math';

import 'package:flutter/material.dart';

import '../app/env.dart';
import 'components/tank_painter.dart';
import '../l10n/l10n.dart';

class GameConfig {
  static const worldRadius = 900.0;

  /// World units that fit along the shorter side of the window.
  static const viewShortSide = 720.0;

  /// The same for a defense round, wide enough to see most of the field:
  /// the road, the guns and where the next wave comes from.
  static const defenseViewShortSide = 1150.0;

  /// The watch looks a bit closer: on its small screen tanks and shells at
  /// the phone's distance are hard to make out.
  static const watchZoom = 1.12;

  /// Upright phones look closer still, see `viewScale`. Below this short
  /// side in logical pixels a screen counts as a phone.
  static const uprightPhoneZoom = 1.2;
  static const phoneShortSide = 500.0;

  /// Top speed of every tank in a solo round on the watch. Steering with the
  /// crown is slower than with a thumb, so the round runs a little calmer.
  /// Only solo: in a shared round all players drive alike.
  static const watchSoloSpeed = 0.85;

  /// How far the ground and the danger zone are drawn from the middle, far
  /// enough that a wide window never shows the void.
  static const groundReach = worldRadius * 2.8;

  /// Players found 240 too hectic, so tanks drive a tenth slower since 1.8.2.
  /// Older clients still at 240 stay inside the plausibility slack.
  static const tankMaxSpeed = 216.0;
  static const tankAcceleration = 1000.0;
  static const tankBrake = 2000.0;
  static const tankRollingResistance = 1600.0;
  static const tankReverseSpeed = 100.0;
  static const tankRotationSpeed = 3.0;
  static const tankMaxHp = 100.0;
  static const tankRadius = 24.0;

  static const fireCooldown = 0.25;
  static const bulletSpeed = 420.0;
  static const bulletTtl = 1.4;
  static const bulletDamage = 15.0;
  static const treeBumpDamage = 5.0;

  /// Ten states a second: the other side moves the tank on with its speed
  /// in between. Realtime's free plan allows 100 messages a second for the
  /// whole project, and every state counts once per receiver.
  static const stateSyncInterval = 0.1;

  /// Pilots a room holds, spectators included. Every message counts once
  /// per receiver, so the load of a room grows with the square of its
  /// pilots: two with CPU tanks need about 70 a second, within the free
  /// plan's 100, four about 230, within Pro's 2500, the plan the project is
  /// on. Whoever comes later is turned away. Set by the build, see
  /// [Env.maxPilots].
  static const maxPilots = Env.maxPilots;

  /// What this version brings beyond the first maps: 1 adds the mountain
  /// forest and the islands, the defense layouts riverbank and hairpin and
  /// the Igel, also among the enemies of a defense round. Raise it with the next content that older clients would
  /// read differently out of a round seed, and gate that content on it.
  static const contentLevel = 1;

  /// Realtime messages a second for the whole project, kept by `RoomSlots`.
  /// See [Env.realtimeBudget].
  static const realtimeBudget = Env.realtimeBudget;

  /// Messages a second Realtime counts for a room of [pilots], sent plus
  /// delivered, as `message_budget_test.dart` measures them: about 11 per
  /// pilot and receiver, and 13 more for the host's CPU tanks, 19 for the
  /// bigger crew that fills the sides of a capture the flag round and 30
  /// for the waves of a defense (enemies, guns, squads, aircraft; two
  /// players at wave 2 sent 75 to 105 a second on a local stack). A pilot
  /// alone sends nothing.
  static int roomLoad(
    int pilots, {
    required bool cpu,
    bool flag = false,
    bool defense = false,
  }) => pilots < 2
      ? 0
      : (11 * pilots +
                (defense
                    ? 30
                    : cpu
                    ? (flag ? 19 : 13)
                    : 0)) *
            pilots;

  /// The same for one phone controller and its screen, on a channel of
  /// their own (`pad_budget_test.dart`).
  static const padLoad = 32;
  static const silentTankTimeout = Duration(seconds: 8);

  /// How long a player missing from the room's presence during a round has
  /// to come back before they count as gone (a phone switching networks).
  static const peerLeftGrace = Duration(seconds: 6);

  /// How long players missing from the room count as away, not gone, after
  /// this game's own channel dropped. Above the project's message limit
  /// Realtime closes the channels of every room, and each client comes
  /// back on its own backoff (2, 4, 8, 16 seconds): measured on a local
  /// stack, two players of a defense round each saw the other gone for
  /// longer than [peerLeftGrace], and both ran the waves from then on.
  static const outageGrace = Duration(seconds: 45);
  static const keepaliveInterval = 1.0;
  static const remoteLerpFactorPerSecond = 12.0;

  /// How long a remote tank rolls on with its last speed when no state
  /// comes: a moving tank sends ten a second, so this rides out a few lost
  /// ones. Past it the tank stops where it is, since a player whose round
  /// ended, who died unheard or whose app froze sends nothing more, and
  /// their tank drove on straight across the field and off it.
  static const remoteExtrapolationSeconds = 0.5;
  static const remoteTeleportDistance = 200.0;

  static const zoneGraceSeconds = 20.0;
  static const zoneShrinkSeconds = 90.0;
  static const zoneMinRadius = 120.0;
  static const zoneDamagePerSecond = 10.0;
  // Once closed the zone holds a while, then draws in to nothing while its
  // damage keeps rising, so no round can run on for good: two tanks hiding
  // in the last circle, or one left alone, still meet an end.
  static const zoneHoldSeconds = 30.0;
  static const zoneFinalSeconds = 60.0;
  static const zoneDamageRampPerSecond = 0.5;

  static const treeCount = 50;
  static const soldierSquads = 6;
  static const soldiersPerSquad = 4;
  static const buildingCount = 7;
  static const barrierCount = 14;
  static const spawnRadius = 600.0;

  static const powerUpSlots = 18;
  static const powerUpFirstAt = 5.0;
  static const powerUpEvery = 6.0;
  static const defensePowerUpSlots = 80;
  static const defensePowerUpFirstAt = 10.0;
  static const defensePowerUpEvery = 9.0;
  static const repairAmount = 40.0;
  static const rapidFireSeconds = 8.0;
  static const rapidFireFactor = 0.45;

  /// Paratroopers drop in waves and walk like the other infantry once down.
  static const paraFirstWave = 18.0;
  static const paraWaveEvery = 22.0;
  static const paraWaves = 5;
  static const paraPerWave = 4;
  static const paraFallSeconds = 4.0;

  static const smokeRadius = 130.0;
  static const smokeSeconds = 10.0;

  /// A shield lets only part of the damage through for a few seconds.
  static const shieldSeconds = 8.0;
  static const shieldFactor = 0.4;

  static const minesPerCrate = 3;
  static const mineRadius = 12.0;
  static const mineArmSeconds = 1.0;
  static const mineDamage = 35.0;

  /// Seconds between calling in a barrage and the shells landing.
  static const artilleryDelay = 2.5;
  static const artilleryRadius = 110.0;
  static const artilleryDamage = 45.0;

  /// A bomb from a jet, the enemy's, the base's or the bomber of a gem:
  /// a tenth harder than an artillery shell.
  static const bombDamage = artilleryDamage * 1.1;
  static const artilleryRange = 360.0;

  /// Defense: the base, the waves and the guns the players put down. After
  /// [defenseWaves] the win is safe and the host may extend by
  /// [defenseExtension] waves at a time, up to [defenseMaxWaves], with
  /// higher steps for guns and tank, the rocket launcher and tougher
  /// enemies.
  static const defenseWaves = 8;

  /// Waves one extension adds. Endless waves left no clear end in the play
  /// test: the round only stopped when the base fell or somebody pulled out.
  static const defenseExtension = 4;

  /// The round ends as a win after this wave, however often it was
  /// extended.
  static const defenseMaxWaves = 20;

  /// How long the defenders have to decide whether to extend.
  static const extendDecisionSeconds = 25;

  /// Every wave of the extension makes enemy tanks this much tougher.
  static const extensionToughness = 0.12;

  /// Factor on the damage an enemy tank takes in [wave].
  static double enemyArmorIn(int wave) =>
      1 / (1 + extensionToughness * max(0, wave - defenseWaves));
  static const baseHp = 1500.0;

  /// The base grows from a watchtower to barracks to a fortress after waves
  /// beaten off while losing at most [hqCleanLoss] of its hit points. Each
  /// step adds hit points, a comrade, room for two more guns and a gun on
  /// the base itself.
  static const hqCount = 4;
  static const _hqNamesDe = ['Wachturm', 'Kaserne', 'Festung', 'Zitadelle'];
  static const _hqNamesEn = ['Watchtower', 'Barracks', 'Fortress', 'Citadel'];
  static const hqCleanWaves = [0, 2, 4, 7];
  static const hqCleanLoss = 0.15;
  static const hqHpStep = 500.0;
  static const hqTowerStep = 2;

  static int hqLevelFor(int cleanWaves) {
    var level = 1;
    for (var i = 1; i < hqCleanWaves.length; i++) {
      if (cleanWaves >= hqCleanWaves[i]) {
        level = i + 1;
      }
    }
    return level;
  }

  static double baseMaxHp(int hq) => baseHp + hqHpStep * (hq - 1);
  static String hqName(int hq) {
    final i = (hq - 1).clamp(0, _hqNamesDe.length - 1);
    return tr(_hqNamesDe[i], _hqNamesEn[i]);
  }

  static const raidDamage = 120.0;
  static const firstWaveSeconds = 8;
  static const waveBreakSeconds = 12;
  static const enemySpawnEvery = 1.6;
  static const maxEnemiesAlive = 6;

  /// Helicopters, jets and drones of the waves in the air at once per road.
  /// Late waves, above all the endless duel, would otherwise stack them up
  /// faster than the guns bring them down.
  static const maxEnemyAirAlive = 8;
  static const enemySpeed = 0.6;
  static const enemyFireFactor = 3.0;
  static const enemySyncInterval = 0.1;
  static const respawnSeconds = 6.0;

  /// Capture the flag. The bases sit on the ring where the battle modes
  /// start, which the woods, buildings and mud already leave free.
  static const flagBaseX = spawnRadius;
  static const flagBaseRadius = 70.0;

  /// How close a tank has to come to pick up, return or bring home a flag.
  static const flagReach = 45.0;
  static const flagCaptures = 3;
  static const flagRoundSeconds = 480.0;

  /// A flag lying in the field goes home by itself after this long.
  static const flagReturnSeconds = 20.0;

  /// The carrier is slower and cannot use its special weapon, so the
  /// others have a chance to catch it.
  static const flagCarrierSpeed = 0.85;

  /// The authority repeats the whole flag state this often, so a lost
  /// message or a late spectator catches up.
  static const flagSyncSeconds = 5.0;

  /// CPU tanks fill a flag round up to three a side.
  static const flagFillTo = 6;

  /// The team sizes a host can pick for a round of teams; twice the
  /// largest is what a round start carries at most.
  static const teamSizes = [2, 3, 4];

  /// Nobody holds the base alone: CPU comrades fill the squad up to this
  /// size, at least one of them even with a full room. They come back from
  /// the base a while after they were destroyed.
  static const defenseSquad = 4;
  static const allyRespawnSeconds = 10.0;
  static const allyRange = 440.0;

  /// How far the touch aim assist looks for a target.
  static const assistRange = 420.0;
  static const assistRangeEasy = 360.0;

  /// The base's own aircraft: a helicopter every wave from [supportFromWave]
  /// on, a bombing jet as well from [supportJetFromWave], some seconds into
  /// the wave so the enemy is on the road.
  static const supportFromWave = 3;
  static const supportJetFromWave = 5;
  static const supportJetDelay = 14.0;
  static const supportHelicopterSeconds = 40.0;
  static const supportHelicopterReach = 520.0;

  /// How close to the base a tank refills, and how long a full magazine
  /// takes there.
  static const resupplyReach = 130.0;
  static const resupplySeconds = 4.0;
  static const startCredits = 150;
  static const creditsPerKill = 20;
  static const waveBonus = 50;

  /// Bounties shrink with every wave by this share of the first wave's, so
  /// the larger waves later on do not flood the players with funds: every
  /// further gun has to be earned harder, while the wave bonus stays.
  static const bountyDecay = 0.2;

  /// What a kill worth [base] in the first wave brings in [wave], never
  /// less than one.
  static int bountyIn(int base, int wave) =>
      max(1, (base / (1 + bountyDecay * max(0, wave - 1))).round());

  /// Every further gun of the same kind a player builds costs this share of
  /// its price more, so a wall of one kind gets dear.
  static const towerCostStep = 0.3;

  /// From [enemyGunsFromWave] on the enemy digs in guns of its own beside
  /// the first stretch of the road, one more every second wave up to
  /// [maxEnemyGuns], and rebuilds the ones the players destroyed. They fire
  /// slower than the players' guns by [enemyGunCooldown] and bring
  /// [creditsPerGun] (shrinking like any bounty) to whoever destroys them.
  static const enemyGunsFromWave = 3;
  static const maxEnemyGuns = 4;
  static const enemyGunCooldown = 1.8;
  static const creditsPerGun = 60;

  /// How many guns the enemy holds in [wave].
  static int enemyGunsIn(int wave) => wave < enemyGunsFromWave
      ? 0
      : min(maxEnemyGuns, 1 + (wave - enemyGunsFromWave) ~/ 2);

  /// Level of the enemy's guns in [wave]: one step every three waves.
  static int enemyGunLevelIn(int wave) =>
      (1 + max(0, wave - enemyGunsFromWave) ~/ 3).clamp(1, 5);

  /// What a tank sent against the other side of a defense duel costs.
  static const troopCost = 120;
  static const towerCost = 100;
  static const maxTowers = 6;

  /// Trenches: how many a player may dig, how long one is beside the road
  /// (on it, it spans the road) and how wide, what share of a hit still
  /// gets through to a tank in it and how fast a tank crawls over one.
  static const maxTrenches = 4;
  static const trenchLength = 76.0;
  static const trenchHalfWidth = 16.0;
  static const trenchCover = 0.5;
  static const trenchCrossSpeed = 0.25;

  /// A tank that crossed a trench stays this slow a while longer, its
  /// tracks still clogged with earth: the trench alone is too narrow to
  /// hold anything up.
  static const trenchMireSeconds = 1.5;

  /// From this wave on one man of every trench carries an anti-tank rocket
  /// launcher: without it a trench could do nothing against tanks.
  static const trenchRocketFromWave = 4;
  static const trenchRocketDamage = 30.0;
  static const trenchRocketCooldown = 3.0;
  static const towerSpacing = 60.0;
  static const towerRange = 420.0;
  static const towerCooldown = 0.45;
  static const towerDamage = 18.0;
  static const towerBulletSpeed = 560.0;

  /// Share of the full magazine an ammo gem puts back.
  static const ammoRefillShare = 0.6;

  /// At or below this share of the magazine the HUD warns.
  static const ammoLowShare = 0.2;

  static const grenadeCharges = 3;
  static const grenadeCooldown = 1.1;
  static const grenadeRange = 380.0;
  static const grenadeMinRange = 90.0;
  static const grenadeFlightSeconds = 0.9;
  static const grenadeRadius = 85.0;
  static const grenadeDamage = 45.0;

  static const droneCharges = 1;
  static const droneCooldown = 1.5;
  static const droneSpeed = 230.0;
  static const droneTurnRate = 3.2;
  static const droneSeconds = 10.0;
  static const droneTrigger = 34.0;
  static const droneRadius = 75.0;
  static const droneDamage = 60.0;
  static const droneSyncInterval = 0.08;

  /// A portable mortar from a gem: further and harder than the grenade
  /// launcher, but slow to land.
  static const mortarCharges = 4;
  static const mortarCooldown = 1.8;
  static const mortarRange = 560.0;
  static const mortarMinRange = 140.0;
  static const mortarFlightSeconds = 1.6;
  static const mortarRadius = 95.0;
  static const mortarDamage = 55.0;

  /// Shells of a mortar emplacement in a defense round.
  static const shellRadius = 75.0;
  static const shellDamage = 50.0;
  static const shellFlightSeconds = 1.3;

  /// Inventory at the side of the screen: how many kinds it holds and how
  /// many of one kind stack in a slot.
  static const inventorySlots = 6;
  static const inventoryStack = 5;

  /// Smoke grenades from the inventory are thrown this far at most.
  static const smokeThrowRange = 300.0;
  static const smokeFlightSeconds = 0.8;

  /// Soldiers on foot. Riflemen are quick to fire and deadly to soldiers,
  /// the rocket launchers of paratroopers hurt tanks.
  static const rifleRange = 220.0;
  static const rifleCooldown = 1.3;
  static const rifleDamage = 1.0;
  static const rifleSpeed = 480.0;
  static const rocketRange = 300.0;
  static const rocketCooldown = 4.0;
  static const rocketDamage = 18.0;
  static const rocketSpeed = 300.0;

  /// Squads on foot off the road patrol a round of [patrolReach] about
  /// where they stand, at a walk. Their commander sends them after an enemy
  /// within [squadSight], at a quicker pace, to [stalkStandoff] of their
  /// weapon's range, and looks again every [squadThink] seconds, ordering
  /// at most every [squadOrderGap].
  static const patrolReach = 220.0;
  static const patrolSpeed = 26.0;
  static const stalkSpeed = 46.0;
  static const squadSight = 520.0;
  static const stalkStandoff = 0.75;
  static const squadThink = 1.0;
  static const squadOrderGap = 2.5;

  /// After this long without an enemy in sight a stalking squad goes back
  /// to patrolling where it stands.
  static const stalkGiveUp = 6.0;

  /// A squad from a gem, deployed next to the tank: riflemen and one rocket.
  static const squadRifles = 4;
  static const squadRockets = 1;

  /// A drop of paratroopers from a gem, all with rocket launchers.
  static const paraDropRockets = 4;
  static const paraDropRange = 420.0;

  /// Enemy soldiers march down the road of a defense round at this pace and
  /// hurt the base when they reach it.
  static const marchSpeed = 70.0;
  static const soldierRaidDamage = 25.0;
  static const creditsPerSoldier = 5;

  /// Enemy aircraft of a defense round.
  static const helicopterHp = 120.0;
  static const helicopterSpeed = 110.0;
  static const helicopterHover = 260.0;

  /// How far the last enemy of a wave keeps off: within sight of the tank
  /// it hunts on a phone.
  static const helicopterHoverLast = 150.0;
  static const helicopterCooldown = 1.8;
  static const helicopterDamage = 10.0;
  static const helicopterRange = 420.0;
  static const helicopterShotSpeed = 380.0;

  /// A jet takes three flak hits more than before and drops one bomb more:
  /// with the stronger flak, jets at 80 HP fell before their run mattered.
  static const jetHp = 150.0;
  static const jetSpeed = 420.0;
  static const jetBombs = 4;

  /// How often an enemy jet goes for the thickest cluster of the players'
  /// guns instead of the base or a tank, and how close guns count as one
  /// cluster.
  static const jetGunChance = 0.6;
  static const jetClusterReach = 180.0;
  static const airSyncInterval = 0.1;
  static const creditsPerAircraft = 40;

  /// Shells that are not built to hit aircraft only scratch a helicopter
  /// and never touch a jet. Flak and the Habicht hit them hard.
  static const groundGunVsHelicopter = 0.4;
  static const antiAirFactor = 2.0;

  /// Enemy kamikaze drones fly longer than the ones from gems, the road is
  /// long.
  static const enemyDroneSeconds = 18.0;

  /// Upgrades of the tank in a defense round: three steps, two more in the
  /// extension.
  static const upgradeBaseCost = 80;
  static const upgradeMaxLevel = 5;
  static int upgradeLimit({required bool extended}) => extended ? 5 : 3;

  /// Fuel, from the middle difficulty on. A full tank lasts about this many
  /// seconds at full throttle, standing still burns a little. Empty, the
  /// engine only crawls.
  static const fuelSeconds = 95.0;
  static const fuelIdleShare = 0.15;
  static const fuelLowShare = 0.25;
  static const emptyTankSpeed = 0.3;

  /// Share of the tank a canister puts back.
  static const canisterShare = 0.65;

  /// Fuel stations and ammunition depots, from the middle difficulty on.
  /// [depotRadius] is the pad a tank parks on, slower than [depotStandSpeed]
  /// counts as standing. A full tank or magazine takes [depotFillSeconds].
  /// The [depotCoreRadius] in the middle takes shells, after
  /// [depotRebuildSeconds] a destroyed one stands again.
  static const depotRadius = 62.0;
  static const depotCoreRadius = 18.0;
  static const depotStandSpeed = 14.0;
  static const depotFillSeconds = 6.0;
  static const depotHp = 160.0;
  static const depotRebuildSeconds = 45.0;

  /// A depot that goes up takes the tanks around it along.
  static const depotBlastRadius = 110.0;
  static const depotBlastDamage = 45.0;

  /// Depots of a free for all, half fuel and half ammunition, on a ring
  /// inside the start positions so the closing zone keeps some of them.
  static const depotCount = 4;
  static const depotRingMin = 260.0;
  static const depotRingMax = 470.0;

  /// In capture the flag each team has its own pair behind its base.
  static const flagDepotBehind = 130.0;
  static const flagDepotSide = 120.0;

  /// The bomber from a gem on the hard level.
  static const airstrikeBombs = 4;
  static const airstrikeReach = 700.0;

  static const countdownSeconds = 3;

  /// The same when no other person is in the round: CPU tanks need no
  /// time to hear of the start.
  static const soloCountdownSeconds = 2;

  /// How many CPU tanks a single player round rolls, both ends included.
  static const minBots = 1;
  static const maxBots = 4;

  /// With other people, CPU tanks fill the field up to this many tanks.
  static const fillTo = 4;

  /// How long the end screen of a round with other people stays before it
  /// goes back to the waiting room. Alone it stays until the player picks.
  static const roundOverSeconds = 15;

  /// Paint schemes: Flecktarn green, Wüstentarn sand, Wintertarn white and
  /// NATO grey for everybody, then four that come with higher ranks.
  static const tankColors = [
    Color(0xFF6B7F3A),
    Color(0xFFC2A878),
    Color(0xFFD8DCD6),
    Color(0xFF8C8C84),
    Color(0xFF3E5C7A),
    Color(0xFF2C2C2A),
    Color(0xFF8B3E2B),
    Color(0xFFC9A227),
  ];

  static const _colorNamesDe = [
    'Flecktarn',
    'Wüstentarn',
    'Wintertarn',
    'NATO-Grau',
    'Marineblau',
    'Nachtschwarz',
    'Rostrot',
    'Ehrengold',
  ];
  static const _colorNamesEn = [
    'Woodland',
    'Desert',
    'Winter',
    'NATO grey',
    'Navy blue',
    'Midnight black',
    'Rust red',
    'Honour gold',
  ];

  /// Name of the paint scheme at [index].
  static String colorName(int index) =>
      tr(_colorNamesDe[index], _colorNamesEn[index]);

  /// Rank a paint scheme needs.
  static const colorLevels = [1, 1, 1, 1, 3, 5, 7, 10];

  /// Paints of the supporter pack. They stay out of [tankColors]: the look
  /// on the wire is a vehicle times the number of schemes plus a scheme, and
  /// a longer list would change it for every older client. Paints only show
  /// in rounds alone anyway, with others the hull tells players apart, so
  /// these need no message at all.
  static const supporterColors = [
    Color(0xFF4A3F6B),
    Color(0xFF1F5C57),
    Color(0xFFB8B6AF),
    Color(0xFF7A1F2B),
  ];

  static const _supporterNamesDe = [
    'Dämmerviolett',
    'Tiefseegrün',
    'Platin',
    'Bordeaux',
  ];
  static const _supporterNamesEn = [
    'Dusk violet',
    'Deep sea green',
    'Platinum',
    'Bordeaux',
  ];

  /// Name of the supporter paint at [index].
  static String supporterColorName(int index) =>
      tr(_supporterNamesDe[index], _supporterNamesEn[index]);

  /// A player's look travels as one number, the vehicle times the number of
  /// paint schemes plus the scheme, so the wire format stays a single int.
  static final styleCount = TankType.values.length * tankColors.length;

  /// Multiplayer rounds paint every tank in its own colour instead of the
  /// camouflage, so players tell each other apart at a glance. The colours
  /// are classic military paints, the most different ones first. Red
  /// and blue are left out, they belong to the teams.
  static const playerColors = [
    Color(0xFFCDB57E), // Sandgelb
    Color(0xFFA9603A), // Lederbraun
    Color(0xFFE4DECB), // Wintertarn
    Color(0xFF8E9DA6), // Feldgrau
    Color(0xFF8E9B4E), // Gelboliv
    Color(0xFF8A6B4A), // Erdbraun
    Color(0xFF55703C), // Bronzegrün
    Color(0xFF5D6A70), // Basaltgrau
  ];

  /// Colour of the player at [index] in a multiplayer round.
  static Color playerColor(int index) =>
      playerColors[index % playerColors.length];

  static const lobbyIdleTimeout = Duration(minutes: 10);

  /// How long the room may be without a host, or with two, before it settles
  /// the question itself.
  static const hostSettleSeconds = 3.0;

  /// Team 0 plays alone, 1 is red, 2 is blue, before [swapSides].
  static const sideColors = [
    Color(0xFFE6E2D3),
    Color(0xFFE5533D),
    Color(0xFF4A90E2),
  ];
  static const _swappedColors = [
    Color(0xFFE6E2D3),
    Color(0xFF4A90E2),
    Color(0xFFE5533D),
  ];

  /// The defense shows the own side red. In a duel the right base is team
  /// 2, so its player sees the teams the other way round: their own side
  /// red and the left one blue. Set by the round, off between rounds and
  /// when two players share one screen.
  static bool swapSides = false;

  /// What [team] looks like on this screen, see [swapSides].
  static int shownTeam(int team) => swapSides && team > 0 ? 3 - team : team;

  /// Colour of each team as this screen shows it.
  static List<Color> get teamColors => swapSides ? _swappedColors : sideColors;

  static List<String> get teamNames {
    final names = ['', tr('Rot', 'Red'), tr('Blau', 'Blue')];
    return swapSides ? [names[0], names[2], names[1]] : names;
  }

  static int styleOf(int tankType, int color) =>
      tankType * tankColors.length + color;

  /// Paint schemes everybody has from the start.
  static const freeColors = 4;

  /// A vehicle for a CPU tank out of those the people in the round drive
  /// ([driven]), and one of the free paint schemes. Mirrored, a round is
  /// even by construction: a new player meets starters, a pilot in a Wolf
  /// meets Wolves. CPU tanks used to drive starters only, which was fair for
  /// a new player but left everybody of a higher rank with weak opponents
  /// (issue 24). Without anybody to mirror, a starter.
  static int mirrorStyle(Random random, List<TankType> driven) {
    final pool = driven.isNotEmpty
        ? driven
        : [
            for (final type in TankType.values)
              if (type.level <= 1) type,
          ];
    return styleOf(
      pool[random.nextInt(pool.length)].index,
      random.nextInt(freeColors),
    );
  }

  /// A vehicle everybody has from the start and a free paint scheme, for a
  /// fresh player: nobody begins in a vehicle their rank does not allow.
  static int randomStarterStyle(Random random) {
    final free = [
      for (final type in TankType.values)
        if (type.level <= 1) type,
    ];
    return styleOf(
      free[random.nextInt(free.length)].index,
      random.nextInt(freeColors),
    );
  }

  static Color colorOf(int style) => tankColors[style % tankColors.length];

  static TankType typeOf(int style) =>
      TankType.values[(style ~/ tankColors.length) % TankType.values.length];
}
