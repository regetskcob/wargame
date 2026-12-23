import 'dart:async';
import 'dart:async' as async;
import 'dart:io' show File, exit;
import 'dart:math';
import 'dart:ui'
    show Canvas, Color, Gradient, ImageByteFormat, Offset, Paint, Rect, Size;

import 'package:clock/clock.dart';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/experimental.dart' show Rectangle;
import 'package:flame/game.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show OffsetLayer, RendererBinding;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult, MediaQuery;
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../app/overlay_ids.dart';
import '../audio/audio_service.dart';
import '../db/account_service.dart';
import '../db/profile_service.dart';
import '../db/room_slots.dart';

import '../db/score_service.dart';
import '../store/open_shop.dart';
import '../store/product.dart';
import '../store/commander_offer.dart';
import '../store/shop.dart';
import '../db/supabase_schema.g.dart' show PlayersRow;
import '../app/env.dart';
import '../haptics.dart';
import '../tv/tv_input.dart';
import '../watch/watch_support.dart';
import 'game_config.dart';
import '../net/net_events.dart';
import '../net/host_rank.dart';
import '../net/net_service.dart';
import '../net/payloads/death_payload.dart';
import '../net/payloads/defense_payload.dart';
import '../net/payloads/flag_payload.dart';
import '../net/payloads/hit_payload.dart';
import '../net/payloads/lobby_presence.dart';
import '../net/payloads/obstacle_payload.dart';
import '../net/payloads/soldier_payload.dart';
import '../net/payloads/special_payload.dart';
import '../net/payloads/power_up_payload.dart';
import '../net/payloads/round_start_payload.dart';
import '../net/payloads/tank_state_payload.dart';
import '../net/payloads/shoot_payload.dart';
import '../net/payloads/strike_payload.dart';
import '../net/replay.dart';
import '../net/replay_store.dart';
import '../net/retry_backoff.dart';
import '../net/room_directory.dart';
import '../watch/account_link.dart';
import '../net/room.dart';
import 'components/aim_overlay.dart';
import 'components/artillery_strike.dart';
import 'components/tree.dart';
import 'components/mine.dart';
import 'components/cover_field.dart';
import 'components/drone.dart';
import 'components/grenade.dart';
import 'components/effects.dart';
import 'components/mud_field.dart';
import 'components/squad_route.dart';
import 'components/obstacle.dart';
import 'island_shape.dart';
import 'map_theme.dart';
import 'pilot_progress.dart';
import 'weather.dart';
import 'plausibility.dart';
import 'components/bullet.dart';
import 'components/explosion.dart';
import 'components/flag_field.dart';
import 'components/player_tank.dart';
import 'components/power_up.dart';
import 'components/smoke_cloud.dart';
import 'components/supply_depot.dart';
import 'components/remote_tank.dart';
import 'components/ground.dart';
import 'components/storm_zone.dart';
import 'defense/aircraft.dart';
import 'defense/ally_brain.dart';
import 'defense/defense_brain.dart';
import 'defense/defense_director.dart';
import 'defense/defense_field.dart';
import 'defense/defense_map.dart';
import 'defense/tower.dart';
import 'flag_match.dart';
import 'game_mode.dart';
import 'infantry.dart';
import 'inventory.dart';
import 'game_phase.dart';
import 'bot_brain.dart';
import 'bot_level.dart';
import 'components/soldier.dart';
import 'kill_feed.dart';
import 'components/tank_base.dart';
import 'components/tank_painter.dart';
import 'components/wreck.dart';
import 'round_stats.dart';
import 'special_weapon.dart';
import 'tank_stats.dart';
import 'terrain.dart';
import 'touch_input.dart';
import 'upgrades.dart';
import 'round_state.dart';
import '../l10n/l10n.dart';
import '../vision/vision_support.dart';

part 'tank_game/lobby.dart';
part 'tank_game/round.dart';
part 'tank_game/replay.dart';
part 'tank_game/defense.dart';
part 'tank_game/air.dart';
part 'tank_game/infantry.dart';
part 'tank_game/items.dart';
part 'tank_game/combat.dart';
part 'tank_game/targeting.dart';
part 'tank_game/view.dart';
part 'tank_game/flag.dart';
part 'tank_game/supply.dart';
part 'tank_game/shots.dart';
part 'tank_game/identity.dart';
part 'tank_game/commander.dart';

/// Whether the welcome page comes before the start page. Everybody else
/// lands right on the three ways to play and signs in from the account
/// button there; only a mail link that failed to sign in here needs the
/// page, to explain why and to take the code instead.
bool needsWelcome({
  required bool accounts,
  required bool guest,
  bool mailLinkFailed = false,
}) => accounts && guest && mailLinkFailed;

class TankGame extends FlameGame
    with HasKeyboardHandlerComponents, HasCollisionDetection {
  TankGame({
    required this.net,
    required this.myId,
    required this.scoreService,
    required this.profiles,
    required this.accounts,
    this._directory,
    this._slots,
    Shop? shop,
    ReplayStore? replayStore,
    OfferMemory? offerMemory,
  }) : _givenShop = shop,
       _givenReplays = replayStore,
       _givenOfferMemory = offerMemory,
       super(camera: CameraComponent()) {
    welcomed.addListener(_wake);
    choosingMode.addListener(_wake);
  }

  final NetService net;
  final String myId;
  final ScoreService scoreService;
  final ProfileService profiles;
  final AccountService accounts;

  /// Bumped whenever name and look were loaded anew, after signing in.
  final pilotVersion = ValueNotifier<int>(0);
  String? _accountId;

  /// Rank, rating and badges of the local pilot.
  late final progress = PilotProgress(
    scores: scoreService,
    profiles: profiles,
    mirrored: () => !sharesScreen,
  );

  final Shop? _givenShop;
  final ReplayStore? _givenReplays;
  final OfferMemory? _givenOfferMemory;

  /// The two packs on the account page, null while purchases are off for
  /// this build (docs/purchases.md).
  late final Shop? shop = _givenShop ?? openShop();

  /// Whether this device owns [product]: always in a build that gives
  /// everything for free (`PURCHASES=false`), never in one without a shop.
  bool owns(Product product) => Env.allFree || (shop?.owns(product) ?? false);

  /// The commander's archive on this device, null where there is no file
  /// system to keep it in: the web and the watch.
  late final ReplayStore? replayStore =
      _givenReplays ?? (onWatch ? null : openReplayStore());

  /// How the host wants the next round to open, with the commander pack.
  final skyWish = ValueNotifier<SkyWish>(const SkyWish());

  /// Who wished the sky of the current round, for the credit in the
  /// countdown; null when nobody did (docs/purchases.md).
  final skyCredit = ValueNotifier<String?>(null);

  /// The commander pack offered once on the end screen of the first won
  /// round; only ever shown where [shop] sells.
  late final commanderOffer = CommanderOffer(
    memory: _givenOfferMemory ?? PrefsOfferMemory(),
  );

  /// The chosen paint of the supporter pack, an index into
  /// `GameConfig.supporterColors`; null for the usual schemes. Only on this
  /// device: paints show in rounds alone, nobody else ever sees it.
  final supporterPaint = ValueNotifier<int?>(null);
  static const _paintKey = 'supporter_paint';

  /// When the last round that ended here started, see `_behind`.
  int? _endedRound;

  /// Account ids of the players in the current round, for the rating.
  final _uids = <String, String>{};

  /// What an account id looks like. Anything else in a presence would make
  /// the database refuse the whole round for the player who records it.
  static final _accountIdPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );
  async.Timer? _saveTimer;

  /// Counts the player's own changes to call sign and style, so a profile
  /// arriving late from the server does not undo them.
  var _pilotEdits = 0;

  final phase = ValueNotifier<GamePhase>(GamePhase.lobby);
  final roster = ValueNotifier<List<LobbyPresence>>([]);
  late final hpNotifier = ValueNotifier<double>(myMaxHp);
  final aliveCount = ValueNotifier<int>(0);

  /// On-screen controls: shown on phones and tablets, or after the first touch.
  /// The Apple TV counts as iOS but has no touch screen.
  final touchMode = ValueNotifier<bool>(
    !onTv &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.android),
  );
  final touch = TouchInput();
  late final _watchSteering = WatchSteering(touch);
  late final _tvSteering = TvSteering(this);

  /// The next defense round is a duel: two players, a base each at either
  /// end of the road, each side's waves against the other.
  final duelNext = ValueNotifier<bool>(false);

  /// Whether the host sets a round up for themselves alone: the setup then
  /// leaves the invitation and the list of crews out. Somebody who joins
  /// all the same shows up as ever. The battle alone is [GameMode.solo].
  final playAlone = ValueNotifier<bool>(true);

  /// The step of the setup the host is on, kept here so it outlives the
  /// overlay: back from a round the host stands on the last step, one tap
  /// from the next round.
  final setupStep = ValueNotifier<int>(0);

  /// Troops this player sent in a defense duel, for their ids.
  int _troopCounter = 0;

  /// A defense duel of two players on this screen: the whole field at once,
  /// from above, with both players' tanks on it, instead of a camera behind
  /// the own tank.
  final overview = ValueNotifier<bool>(false);

  /// Escape or the exit button asked whether to leave the running round.
  final leaveAsked = ValueNotifier<bool>(false);

  /// On a television the Menu button opened the round menu: the remote
  /// walks the guns, the upgrades and the way out instead of driving.
  final tvMenu = ValueNotifier<bool>(false);

  /// The second player's game on this screen, while there is one.
  TankGame? partner;

  /// A second player on the same Apple TV joined this room with a game of
  /// their own: single player rounds take them along.
  bool localGuest = false;

  /// This is the second player's game on an Apple TV, on the same screen
  /// as the first one's.
  bool sharesScreen = false;

  /// Which controller of the Apple TV steers here: the first, in a duel
  /// the one of the half, -1 for none when a phone steers the half.
  int tvPlayer = onTv ? 0 : -1;

  /// A touch on the screen took over from the controller of [tvPlayer]:
  /// the touch sticks show until the controller is used again. In a play
  /// test a phone that saw a controller hid its sticks for good, and no
  /// touch brought them back.
  final touchOverPad = ValueNotifier<bool>(false);

  /// The compact plates without touch: a split screen's second game shows
  /// them when the first one does, or the two halves wore different HUDs.
  final compactHud = ValueNotifier<bool>(false);

  /// Mouse position in widget pixels, null until a mouse is seen. The turret
  /// follows it.
  Vector2? pointer;

  /// The mouse is over a HUD button, so a click there does not fire.
  bool pointerOnHud = false;

  TrackLayer? _tracks;

  /// How the local player came out of the last round, for the end screens.
  final outcome = ValueNotifier<RoundOutcome>(RoundOutcome.none);
  final _extras = <Component>[];

  /// Seconds of rapid fire left, and the last crate the player picked up.
  final rapidFireSeconds = ValueNotifier<int>(0);
  final shieldSeconds = ValueNotifier<int>(0);
  final notice = ValueNotifier<String?>(null);
  async.Timer? _noticeTimer;

  /// Rounds left in the local tank's magazine.
  late final ammoNotifier = ValueNotifier<int>(myMagazine);

  /// Special weapon of the local tank and its charges, null without one.
  final specialNotifier = ValueNotifier<(SpecialWeapon, int)?>(null);

  /// Drones in the air, the local ones and those of other players.
  final drones = <String, Drone>{};

  /// Enemy helicopters and jets of a defense round.
  final aircraft = <String, Aircraft>{};

  /// What the local player picked up and can set off later.
  final inventory = Inventory();

  /// Upgrades of the local tank in a defense round, by their level.
  final upgrades = ValueNotifier<Map<UpgradeKind, int>>(const {});

  /// Which gun B puts down, and the player's own gun right next to the tank,
  /// which B upgrades instead.
  final towerChoice = ValueNotifier<TowerKind>(TowerKind.cannon);
  final nearTower = ValueNotifier<Tower?>(null);

  /// Why nothing can be built where the own tank stands: a gun, then a
  /// trench (which may lie across the road); null where it can. The build
  /// list showed every gun ready and the tap only then said "too close to
  /// the nearest gun".
  final buildSpot = ValueNotifier<(String?, String?)>((null, null));

  final random = Random();
  int _squadCounter = 0;

  /// Hills of the current round, flat on the easy level.
  Terrain terrain = Terrain.flat;
  TerrainLayer? _terrainLayer;

  /// Share of fuel left in the local tank.
  final fuelNotifier = ValueNotifier<double>(1);

  /// The level of the round: CPU tanks fight better, and from the middle
  /// level on fuel and shells run out and the land gets hilly.
  BotLevel get difficulty => round?.botLevel ?? botLevel.value;

  bool get usesFuel => difficulty != BotLevel.easy;
  bool get endlessAmmo => difficulty == BotLevel.easy;

  /// Blasts already applied, since a drone's blast also arrives by message.
  final _blasts = <String>{};

  List<PowerUpSlot> _powerUpSlots = const [];
  final powerUps = <int, PowerUp>{};
  final _gone = <int>{};
  final smokes = <SmokeCloud>[];
  final mines = <String, Mine>{};
  int _specialCounter = 0;
  final winnerName = ValueNotifier<String?>(null);
  RoundStats roundStats = RoundStats();
  final killFeed = ValueNotifier<List<KillEntry>>(const []);

  /// Computer controlled tanks this client simulates.
  final botTanks = <String, PlayerTank>{};

  /// Alone against CPU tanks, against other people, or together against
  /// waves. Only the host can change it, everybody who joins plays along.
  final mode = ValueNotifier<GameMode>(GameMode.multi);

  /// Whether the player got past the welcome page, see [needsWelcome].
  late final welcomed = ValueNotifier<bool>(
    !needsWelcome(
      accounts: Env.accounts,
      guest: accounts.isGuest,
      mailLinkFailed: AccountService.mailLinkFailed,
    ),
  );

  /// Whether the host still looks at the start page with the three ways to
  /// play. Players who joined by a link go straight to the waiting room.
  late final choosingMode = ValueNotifier<bool>(net.isHost);

  /// Whether the host looks at the settings of the round, opened from the
  /// waiting room. Rounds start with the defaults until then.
  final configuring = ValueNotifier<bool>(false);

  /// Whether this player runs the room: picks mode and map and starts the
  /// round. The one who opened the room keeps the role for good. Only when
  /// they are gone does somebody else stand in, until they are back.
  late final isHost = ValueNotifier<bool>(net.isHost);
  double _hostlessFor = 0;
  double _hostClashFor = 0;

  /// Last time anything happened in the room, to close it when it idles.
  DateTime _lastActivity = clock.now();

  /// Why the room was closed, shown on the closed screen.
  final closedReason = ValueNotifier<String?>(null);

  /// Menus and cards over the field, by who reported them, in screen
  /// pixels; the camera keeps the tank out from under them.
  final _covers = <Object, Rect>{};

  /// The sight line the camera's bounds were last fitted for.
  double _fittedSight = 0.5;

  /// The closed screen came from leaving a round by choice: the room is
  /// still there and the way back into it is offered.
  final canRejoin = ValueNotifier<bool>(false);

  /// When the end screen came up; keys there wait a moment, see
  /// [TankGameRound.handleEscape].
  DateTime? roundOverAt;

  /// The crate "inventory full" was last said for, so standing on it does
  /// not repeat it every frame.
  Object? _fullCrate;

  /// Defense round: the fixed map, how the base and the waves stand, the
  /// local player's money for guns and every gun on the field.
  DefenseMap? defenseMap;
  DefenseField? _defenseField;
  final defense = ValueNotifier<DefensePayload?>(null);
  final credits = ValueNotifier<int>(0);

  /// Whether the funds reached for a gun or an upgrade at the last change,
  /// so the notice comes once when they start to.
  bool _fundsReached = false;
  final towers = <String, Tower>{};
  int _towerCounter = 0;

  /// The guns the enemy digs in belong to this id, an enemy's like the
  /// waves' `td-…`, and are run by the player who runs the waves.
  static const enemyGunOwner = 'td-g';

  /// Guns, trenches and base guns one builder can have at most, with room
  /// to spare: a message beyond it is a flood, not a build.
  static const maxTowersPerBuilder = 40;

  /// Remote tanks a defense round shows at once: six enemies a lane, the
  /// comrades and the players, with plenty of room to spare.
  static const maxRemoteTanks = 60;

  /// Aircraft in the air at once, both sides, with room to spare.
  static const maxAircraft = 30;

  /// Drones in the air at once, the enemy's included, with room to spare.
  static const maxDrones = 40;

  /// How far from its tank a remote grenade may start: the barrel's end
  /// plus a few frames of drive between state messages.
  static const maxLaunchOffset = 160.0;

  /// The shortest gap between two grenades of one remote player.
  static const minGrenadeGap = Duration(milliseconds: 150);

  /// How often and how far apart a close is checked against the host's
  /// presence before it counts.
  static const closeChecks = 4;
  static const closeCheckGap = Duration(milliseconds: 1500);

  /// The shortest gap between two troop orders of one duel player.
  static const minTroopsGap = Duration(milliseconds: 800);

  /// When each duel player last sent troops.
  final _lastTroops = <String, DateTime>{};

  /// The shortest gap between two repairs or rapid fires of one remote
  /// player that lift the plausibility limits.
  static const minUseGap = Duration(seconds: 2);

  /// How far from a crate a remote tank may be that took it: its reach
  /// plus the drive between two states, with room to spare.
  static const maxPickupReach = 260.0;

  /// When each remote player last used a repair or rapid fire.
  final _lastUse = <String, DateTime>{};

  /// When each remote player last launched a grenade.
  final _lastGrenade = <String, DateTime>{};
  int _enemyGunCounter = 0;

  /// A unit of the defense waves: `td-<wave>-<n>` for a tank, with a
  /// letter in front for the others and a `b` behind on the right road of
  /// a duel. A new host counts what the old one already sent by them.
  static final _waveUnit = RegExp(r'^td-(?:[hjdi]-)?(\d+)-(\d+)b?$');

  /// Seconds until the local tank is back after it was destroyed in a
  /// defense round, 0 while it is on the field.
  final respawnSeconds = ValueNotifier<int>(0);
  double _respawnTimer = 0;

  /// Capture the flag: where both flags are and the score, null in any
  /// other round. The authority's last full state goes out again every few
  /// seconds.
  FlagMatch? flagMatch;
  double _flagSync = 0;
  bool _flagOvertime = false;

  /// Seconds the flag host still repeats the final score after the round,
  /// see [TankGameFlag._repeatFinalScore].
  double _flagAfterglow = 0;

  /// Who ran the flags of this round before the one running them now.
  final _formerFlagHosts = <String>{};

  /// Host: CPU tanks of a capture the flag round waiting to come back, with
  /// the seconds left.
  final _botRespawns = <String, double>{};

  /// Whether the host lists this room publicly. Private rooms are only
  /// reachable by their link or code.
  final publicRoom = ValueNotifier<bool>(false);

  /// Records the current round, and the last one to watch again.
  final _recorder = ReplayRecorder();
  final lastReplay = ValueNotifier<Replay?>(null);
  final replaying = ValueNotifier<bool>(false);
  ReplayPlayer? _replayPlayer;

  /// A replay watched from above, the whole map at once, instead of behind
  /// one tank. Kept for the next replay; a running round never uses it.
  final replayMap = ValueNotifier<bool>(false);

  /// The public list of rooms.
  late final directory =
      _directory ??
      // A room of people close by is found close by, not in the public list.
      RoomDirectory(room: net.room, offline: net.offline || net.isNearby);
  final RoomDirectory? _directory;

  /// The project-wide slots for rooms with more than one pilot.
  late final slots = _slots ?? RoomSlots(Supabase.instance.client);
  final RoomSlots? _slots;
  async.Timer? _slotTimer;

  /// The place in line while this pilot waits for a slot to come into the
  /// room (migration 0023), null when not waiting.
  final queueSpot = ValueNotifier<QueueSpot?>(null);
  async.Timer? _queueTimer;

  /// How often a waiting pilot asks for their place. Database calls, not
  /// Realtime messages, so a long line costs nothing of the budget.
  static const queuePoll = Duration(seconds: 10);
  int? _queueLoad;
  Future<void>? _queueLeaving;

  /// Asks in a row the server did not answer. After a few the pilot goes
  /// back in, as a claim without an answer lets in: a database that cannot
  /// say must not keep anybody out for good.
  var _queueMisses = 0;
  static const queueMissesBeforeIn = 3;
  var _slotHeld = false;
  int? _claimedLoad;

  /// Team wanted in the lobby (0 for any) and the one given for the round.
  int teamPick = 0;
  int myTeam = 0;

  /// How well CPU tanks fight, and whether they fill up a room with few
  /// people. The screenshot mode starts on easy, whose endless ammunition
  /// and full tank keep empty gauges out of the store pictures. So does a
  /// device that never played a round: the first one should teach, not
  /// punish.
  /// After the first round the level last chosen on this device.
  final botLevel = ValueNotifier<BotLevel>(
    Env.shots || !roundPlayed() ? BotLevel.easy : BotLevel.of(storedLevel()),
  );
  final fillWithBots = ValueNotifier<bool>(false);

  /// Whether a paired phone steers this game's tank. Set by `PadScreen`.
  final padSteered = ValueNotifier<bool>(false);

  /// Every phone steering this game reaches it directly (`NearbyLink`), so
  /// none of them costs Realtime messages. Set by the pairing.
  final padNearby = ValueNotifier<bool>(false);

  /// Whether the next round starts with red against blue.
  final teamMode = ValueNotifier<bool>(false);

  /// How many tanks a side holds in a round of teams, people and CPU tanks
  /// together. `null` leaves it at what the mode takes by itself.
  final teamSize = ValueNotifier<int?>(null);

  /// Two players on this screen capturing the flag: on the same side
  /// against the CPU tanks, or one red and one blue.
  final duoTogether = ValueNotifier<bool>(true);
  final spectatingName = ValueNotifier<String?>(null);

  String myName = 'Panzer-${1000 + Random().nextInt(9000)}';
  int myColorIndex = GameConfig.randomStarterStyle(Random());

  RoundState? round;

  /// Throws out what other players broadcast if their tank cannot do it.
  late final guard = PlausibilityGuard(statsOf: _statsOf);

  TankStats get myStats => TankStats.of(GameConfig.typeOf(myColorIndex));

  /// Rounds in a full magazine of the local tank, upgrades included.
  int get myMagazine =>
      (myStats.ammo *
              UpgradeKind.magazine.factorAt(_level(UpgradeKind.magazine)))
          .round();

  int _level(UpgradeKind kind) => upgrades.value[kind] ?? 0;
  double get myMaxHp => myStats.maxHp;

  TankStats _statsOf(String playerId) {
    return TankStats.of(GameConfig.typeOf(_styleFor(playerId)));
  }

  PlayerTank? myTank;
  final remoteTanks = <String, RemoteTank>{};
  final bullets = <String, Bullet>{};

  CoverField? _coverField;

  /// Fuel stations and ammunition depots of the round, none on the easy
  /// level and in defense rounds.
  SupplyField? supplyField;

  /// Whether the local tank was told to stop on the depot it rolls over.
  bool _depotHinted = false;
  SoldierField? soldierField;

  /// Soldiers this player has run over in the current round.
  final soldiersRunOver = ValueNotifier<int>(0);
  Ground? _ground;
  MudField? mudField;

  /// When the end screen goes back to the waiting room by itself, in
  /// milliseconds since the epoch; null while it waits for the player.
  final lobbyAt = ValueNotifier<int?>(null);

  /// Map picked in the lobby, null for a random one.
  final mapChoice = ValueNotifier<int?>(null);

  /// What the host of this room set, as a guest reads it from the host's
  /// presence; null for the host itself and before the host said.
  final hostSettings = ValueNotifier<({BotLevel level, int? map, bool teams})?>(
    null,
  );

  /// Rounds this game started as host, to open the first one gently.
  var _roundsStarted = 0;

  /// Whether a round with [seed] starts under a clear sky and stays in
  /// daylight for its first minute.
  static bool _gentle(int seed) =>
      Conditions.forSeed(seed).sky == Sky.clear &&
      [for (var t = 0.0; t <= 60; t += 5) t]
          .every((t) => !Conditions.nightAt(seed, t));

  /// Weather and time of day of the current round.
  Conditions? conditions;
  final conditionsLabel = ValueNotifier<String?>(null);
  WeatherLayer? _weather;

  /// The weather that is giving way, faded out over a few seconds.
  WeatherLayer? _passingWeather;
  double _weatherCheck = 0;
  static const _weatherFade = 5.0;
  final mapName = ValueNotifier<String>(MapTheme.forest.name);
  StormZone? _stormZone;
  int _bulletCounter = 0;
  int _spectateIndex = 0;
  int _lastTick = -1;
  double _staleTimer = 0;
  double _engineTimer = 0;

  double _shake = 0;
  double _damageFlash = 0;
  final _shakeRandom = Random();

  @override
  void render(Canvas canvas) {
    final rattle = _shake > 0.2;
    if (rattle) {
      canvas.save();
      canvas.translate(
        (_shakeRandom.nextDouble() * 2 - 1) * _shake,
        (_shakeRandom.nextDouble() * 2 - 1) * _shake,
      );
    }
    super.render(canvas);
    if (rattle) {
      canvas.restore();
    }
    final tank = myTank;
    final playing =
        (phase.value == GamePhase.playing ||
            phase.value == GamePhase.countdown) &&
        tank != null;
    final passing = _passingWeather;
    if (passing != null) _renderWeather(canvas, passing, playing, tank);
    final weather = _weather;
    if (weather != null) _renderWeather(canvas, weather, playing, tank);
    if (_damageFlash > 0.01) {
      final size = canvasSize;
      final edge = Paint()
        ..shader = Gradient.radial(
          Offset(size.x / 2, size.y / 2),
          size.length / 1.6,
          [
            const Color(0x00D32F2F),
            Color.fromRGBO(211, 47, 47, 0.55 * _damageFlash),
          ],
        );
      canvas.drawRect(Offset.zero & Size(size.x, size.y), edge);
    }
  }

  @override
  Future<void> onLoad() async {
    _setGround(MapTheme.forest);
    _tracks = TrackLayer();
    world.add(_tracks!);
    world
      ..add(AimOverlay())
      ..add(InfantryCommand());
    net
      ..onTankState = _onTankState
      ..onTankStates = _onTankStates
      ..onShoot = _onShoot
      ..onHit = _onHit
      ..onDeath = _onDeath
      ..onPickup = _onPickup
      ..onSmoke = _onSmoke
      ..onObstacle = _onObstacle
      ..onSoldier = _onSoldier
      ..onMine = _onMine
      ..onArtillery = _onArtillery
      ..onDefense = _onDefense
      ..onTower = _onTower
      ..onTroops = _onTroops
      ..onFlag = _onFlag
      ..onGrenade = _onGrenade
      ..onDrone = _onDrone
      ..onBlast = _onBlast
      ..onAir = _onAir
      ..onSquad = _onSquad
      ..onSquadOrder = _onSquadOrder
      ..onUse = _onUse
      ..onRoundStart = _onRoundStart
      ..onRosterChanged = _onRosterChanged
      ..onPeerLeft = _onPeerLeft
      ..onClose = _onClose
      ..admits = _admits;
    _accountId = scoreService.myId;
    // The start page does not wait for the server: the call sign kept on
    // this device shows at once, the server's copy follows below.
    _adoptStoredPilot();
    accounts.user.addListener(_onAccountChanged);
    unawaited(shop?.start());
    // A pack bought or restored shows in the room at once.
    shop?.owned.addListener(_pushOwned);
    unawaited(_loadSupporterPaint());
    if (shop != null) {
      unawaited(commanderOffer.load());
    }
    _adoptLanguage();
    L10n.lang.addListener(_saveLanguage);
    net.recorder = _recorder;
    padSteered.addListener(_onPadSteered);
    padNearby.addListener(_onPadSteered);
    credits.addListener(_onFunds);
    // Guests read the host's mode and settings from its presence.
    for (final setting in <Listenable>[mode, botLevel, mapChoice, teamMode]) {
      setting.addListener(_pushModeAsHost);
    }
    await net.connect(_presencePayload());
    directory.connect();
    for (final notifier in <Listenable>[
      publicRoom,
      choosingMode,
      welcomed,
      mode,
      isHost,
      teamMode,
      phase,
      roster,
    ]) {
      notifier.addListener(_updateListing);
    }
    overlays.add(OverlayIds.lobby);
    _refreshTutorialDone();
    touchMode.addListener(_refreshTutorialDone);
    unawaited(_refreshPilot());
    final scene = Env.shotScene;
    if (scene != null) {
      unawaited(_stageShot(scene));
    }
  }

  /// Whether the player went through the tutorial for the current
  /// controls. It never opens by itself, the buttons that open it stand out
  /// until then.
  final tutorialDone = ValueNotifier<bool>(true);

  /// Escape leaves a replay, asks before leaving a running round and goes
  /// from the results back to the waiting room.
  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    if (event is KeyDownEvent && handleEscape(event.logicalKey)) {
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.keyM &&
        replaying.value) {
      toggleReplayMap();
      return KeyEventResult.handled;
    }
    // The Apple TV sends swipes and clicks as arrows and enter as well.
    // While the tank drives they must not walk the focus off to the HUD
    // and press its buttons.
    if (onTv &&
        (phase.value == GamePhase.countdown ||
            phase.value == GamePhase.playing)) {
      return KeyEventResult.handled;
    }
    return super.onKeyEvent(event, keysPressed);
  }

  /// Host: the latest state of every CPU tank, sent together.
  final _botStates = <String, TankStatePayload>{};
  double _sinceBotStates = 0;

  /// A CPU tank of this host has a new state to tell the others.
  void queueBotState(TankStatePayload state) => _botStates[state.id] = state;

  void _sendBotStates(double dt) {
    _sinceBotStates += dt;
    if (_sinceBotStates < GameConfig.stateSyncInterval || _botStates.isEmpty) {
      return;
    }
    _sinceBotStates = 0;
    final states = _botStates.values.toList();
    _botStates.clear();
    for (var i = 0; i < states.length; i += TankStatesPayload.maxStates) {
      net.send(
        NetEvent.states,
        TankStatesPayload(
          id: myId,
          states: states.sublist(
            i,
            min(states.length, i + TankStatesPayload.maxStates),
          ),
        ).toJson(),
      );
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _keepInSight(dt);
    _sendBotStates(dt);
    _shake = max(0, _shake - dt * 28);
    _weather?.update(dt);
    _turnWeather(dt);
    _damageFlash = max(0, _damageFlash - dt * 2.5);
    final activeRound = round;
    if (phase.value == GamePhase.countdown && activeRound != null) {
      final remainingMs =
          activeRound.startedAt - clock.now().millisecondsSinceEpoch;
      final seconds = (remainingMs / 1000).ceil();
      if (seconds > 0 && seconds != _lastTick) {
        _lastTick = seconds;
        AudioService.play('tick');
        Haptics.tick();
      }
      if (remainingMs <= 0) {
        _lastTick = -1;
        _setPhase(GamePhase.playing);
        AudioService.play('go');
        Haptics.go();
      }
    }
    _watchSteering.update(
      playing: phase.value == GamePhase.playing,
      tank: myTank,
      tankAngle: myTank?.angle ?? 0,
    );
    _tvSteering.update();
    _playReplay();
    _updatePowerUps();
    _updateRespawn(dt);
    _updateFlag(dt);
    _resupply(dt);
    _updateSupply(dt);
    _staleTimer += dt;
    if (_staleTimer >= 1) {
      _settleHost(_staleTimer);
      _staleTimer = 0;
      _dropSilentTanks();
      closeWhenIdle();
      // Planes, drones, brains and wrecks that are gone would otherwise stay
      // referenced until the round ends; once a second keeps it cheap.
      _extras.removeWhere((extra) => extra.isRemoved);
    }
    _engineTimer += dt;
    if (_engineTimer >= 0.1) {
      _engineTimer = 0;
      final tank = myTank;
      if (phase.value == GamePhase.playing && tank != null) {
        unawaited(AudioService.engine(tank.load.abs()));
      } else {
        unawaited(AudioService.stopEngine());
      }
    }
  }

  static final _liveMatchPhases = {
    GamePhase.countdown.name,
    GamePhase.playing.name,
  };

  static double _headingFrom(Vector2 from, Vector2 to) =>
      atan2(to.x - from.x, -(to.y - from.y));

  double _resupplied = 0;

  static const _defenseMargin = 60.0;

  /// Screen pixels the mini map and its padding take from the right edge,
  /// see `HudOverlay`.
  static const _hudReserve = 170.0;

  /// Screen pixels the closed defense panel takes from the top on phones
  /// and tablets, below the safe area, see `HudOverlay`.
  static const _topHudReserve = 90.0;

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _fitCamera();
  }

  /// Left the room quietly after a long time on the start or welcome page.
  @visibleForTesting
  var dozing = false;

  /// How long a player has to be gone in a running round before it counts
  /// as left, [GameConfig.peerLeftGrace]; tests shorten it.
  @visibleForTesting
  var peerLeftGrace = GameConfig.peerLeftGrace;

  /// How long players stay away instead of gone after the own channel
  /// dropped, [GameConfig.outageGrace]; tests shorten it.
  @visibleForTesting
  var outageGrace = GameConfig.outageGrace;
}

enum RoundOutcome { none, won, lost }
