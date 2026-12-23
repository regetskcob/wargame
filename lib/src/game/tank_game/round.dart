part of '../tank_game.dart';

/// A round from start to end: the round start and its world, spawning, tank state from the others, deaths and kills, respawn and resupply, the end of the round, spectating and clearing up.
extension TankGameRound on TankGame {
  void _setGround(MapTheme theme, {bool plain = false}) {
    _ground?.removeFromParent();
    _ground = Ground(theme, plain: plain);
    world.add(_ground!);
    mapName.value = theme.name;
  }

  /// Whether [member] is still shown in a round that is over here. Realtime
  /// takes few presence updates (`PresenceThrottle`), so after a round of a
  /// few seconds "round over" waits, and the next round left the guest out.
  bool _behind(LobbyPresence member) {
    final ended = _endedRound;
    final at = member.startedAt;
    return ended != null && at != null && at <= ended;
  }

  /// Starts a round. A duel on the Apple TV hands both of its games the
  /// same [seed] and [startedAt], so both play the same map and waves at
  /// the same time.
  void startRound({int? seed, int? startedAt}) {
    if (phase.value != GamePhase.lobby || !canStart) {
      return;
    }
    // Single player with a second player on the same Apple TV: both
    // together against the CPU tanks, in a round the other one hears of.
    final together = mode.value == GameMode.solo && localGuest;
    final solo = mode.value == GameMode.solo && !together;
    final defending = mode.value == GameMode.defense;
    final flag = mode.value == GameMode.flag;
    // Players still looking at the last end screen come along as well.
    final ids = <String>{
      myId,
      if (!solo)
        for (final member in roster.value)
          if (member.phase == GamePhase.lobby.name ||
              member.phase == GamePhase.roundOver.name ||
              _behind(member))
            member.id,
    }.toList();
    final random = Random();
    // A phone in the room leaves no Realtime room for CPU tanks. Capturing
    // the flag and a game without a room channel, as on the watch, always
    // fill the field up with CPU tanks. So does a pilot alone in the room,
    // who would otherwise drive an empty field until the zone ends it;
    // alone nothing is sent, so a phone costs no budget then.
    final alone = ids.length == 1 && net.alone;
    final fill =
        (fillWithBots.value || flag || net.offline || alone) &&
        !defending &&
        (!roomHasPhone || alone);
    final botCount = botsFor(
      solo: solo || together,
      humans: ids.length,
      fill: fill,
      teams: teamMode.value || flag,
      fillTo: flag ? GameConfig.flagFillTo : GameConfig.fillTo,
      // Two on one screen play side by side against the CPU tanks, which
      // is no round of two even sides.
      teamSize: together ? null : teamSize.value,
      random: random,
    );
    final bots = <String, int>{for (var i = 1; i <= botCount; i++) 'cpu-$i': 0};
    ids
      ..addAll(bots.keys)
      ..sort();
    final teams = defending
        ? <String, int>{}
        : together
        ? {for (final id in ids) id: bots.containsKey(id) ? 2 : 1}
        : _assignTeams(ids, force: flag, fill: fill, bots: bots.keys.toSet());
    if (fill && !together && teams.isNotEmpty) {
      // The people's picks are honoured, so a room where all of them took
      // one side left the other short (3 against 1 in a battle of four):
      // CPU tanks even the sides out.
      var red = teams.values.where((t) => t == 1).length;
      var blue = teams.values.where((t) => t == 2).length;
      while (red != blue && ids.length < RoundStartPayload.maxTanks) {
        final id = 'cpu-${bots.length + 1}';
        bots[id] = 0;
        ids.add(id);
        if (red < blue) {
          teams[id] = 1;
          red++;
        } else {
          teams[id] = 2;
          blue++;
        }
      }
      ids.sort();
    }
    _equipBots(ids, bots, teams, random);
    // A duel takes exactly two players, the host on the left.
    final humans = [
      for (final id in ids)
        if (!bots.containsKey(id)) id,
    ];
    final lanes = defending && duelNext.value && humans.length == 2
        ? [myId, humans.firstWhere((id) => id != myId)]
        : const <String>[];
    final roundSeed = seed ?? _freshSeed(random);
    final payload = RoundStartPayload(
      seed: roundSeed,
      // The countdown gives the others time to get the start. Alone there
      // is nobody to wait for, only the moment to look at the field.
      startedAt:
          startedAt ??
          clock.now().millisecondsSinceEpoch +
              (humans.length > 1
                      ? GameConfig.countdownSeconds
                      : GameConfig.soloCountdownSeconds) *
                  1000,
      participants: ids,
      teams: teams,
      bots: bots,
      botHost: bots.isEmpty && !defending && !flag ? null : myId,
      defense: defending,
      flag: flag,
      lanes: lanes,
      // Also without CPU tanks: the level sets fuel, ammo and terrain.
      botLevel: botLevel.value.index,
      // Everybody sees who wished the sky; older clients skip the field.
      skyBy: _skyWishedFor(roundSeed, searched: seed == null) ? myId : null,
    );
    if (!solo) {
      net.send(NetEvent.roundStart, payload.toJson());
    }
    _roundsStarted++;
    _applyRoundStart(payload);
  }

  /// Gives every CPU tank of [bots] a vehicle one of the people in [ids]
  /// drives (`GameConfig.mirrorStyle`) and a paint. In a round of red
  /// against blue the side with fewer people first gets the vehicles of
  /// the other side's people that have no counterpart, so two people on one
  /// side meet their own two vehicles. The CPU tanks left over then come in
  /// pairs, the n-th of one side in the same vehicle as the n-th of the
  /// other: drawn one by one, a side could end up in three Spitzmaus (60
  /// armour) against three Hermelin (100).
  void _equipBots(
    List<String> ids,
    Map<String, int> bots,
    Map<String, int> teams,
    Random random,
  ) {
    final driven = [
      for (final id in ids)
        if (!bots.containsKey(id)) GameConfig.typeOf(_styleFor(id)),
    ];
    int paint(TankType type) =>
        GameConfig.styleOf(type.index, random.nextInt(GameConfig.freeColors));
    TankType draw() =>
        GameConfig.typeOf(GameConfig.mirrorStyle(random, driven));
    if (teams.isEmpty) {
      for (final id in bots.keys) {
        bots[id] = paint(draw());
      }
      return;
    }
    final people = [
      for (final team in const [1, 2])
        [
          for (final id in ids)
            if (!bots.containsKey(id) && teams[id] == team)
              GameConfig.typeOf(_styleFor(id)),
        ]..sort((a, b) => b.level.compareTo(a.level)),
    ];
    final sides = [
      for (final team in const [1, 2])
        [
          for (final id in bots.keys.toList()..sort())
            if (teams[id] == team) id,
        ],
    ];
    for (var side = 0; side < 2; side++) {
      final other = people[1 - side];
      var matched = people[side].length;
      while (matched < other.length && sides[side].isNotEmpty) {
        bots[sides[side].removeAt(0)] = paint(other[matched++]);
      }
    }
    final pairs = max(sides[0].length, sides[1].length);
    for (var i = 0; i < pairs; i++) {
      final type = draw();
      for (final side in sides) {
        if (i < side.length) {
          bots[side[i]] = paint(type);
        }
      }
    }
  }

  /// The money a kill brought, rising from where it happened: the play test
  /// found the funds standing still with no clue what earns them.
  void _showGain(Vector2? at, int gain) {
    if (at == null || replaying.value) {
      return;
    }
    world.add(
      ItemCallout(
        position: at + Vector2(0, -44),
        text: '+$gain',
        color: const Color(0xFFFFC107),
      ),
    );
  }

  /// A random seed on the map the host picked, if any. The first round of a
  /// session opens by day under a clear sky: in the play test it began at
  /// night twice, which hides the field from somebody still learning it.
  ///
  /// The newer maps and defense layouts only come up when everybody in the
  /// room knows them ([roomContent]): an older client reads the classic map
  /// out of the same seed and would play on another field. A newer map
  /// picked for such a room gives way to a random classic one.
  int _freshSeed(Random random) {
    final fresh = roomContent >= GameConfig.contentLevel;
    final maps = fresh ? MapTheme.all.length : MapTheme.classic;
    final layouts = fresh ? DefenseMap.layoutCount : DefenseMap.classicLayouts;
    final wish = owns(Product.commander) ? skyWish.value : const SkyWish();
    for (var tries = 0; ; tries++) {
      final picked = mapChoice.value;
      final map = picked != null && picked < maps
          ? picked
          : random.nextInt(maps);
      final seed = DefenseMap.markFresh(
        DefenseMap.seedForLayout(
          MapTheme.seedFor(random.nextInt(1 << 30), map),
          Env.shotLayout ?? random.nextInt(layouts),
        ),
        fresh: fresh,
      );
      // The hardest wish, a night in fog, fits one seed in thirty, so 400
      // tries all but never run out; of plain seeds about one in eleven is
      // gentle. A wish outranks the gentle first round: the host asked.
      final fits = wish.isEmpty
          ? _roundsStarted > 0 || TankGame._gentle(seed)
          : wish.fits(seed);
      if (fits || tries >= 400) {
        return seed;
      }
    }
  }

  void spectateLiveMatch() {
    if (phase.value != GamePhase.lobby) {
      return;
    }
    final live = liveMatch;
    if (live == null) {
      return;
    }
    final participants = [
      for (final member in roster.value)
        if (member.id != myId &&
            member.inMatch &&
            TankGame._liveMatchPhases.contains(member.phase))
          member.id,
    ]..sort();
    if (participants.isEmpty) {
      return;
    }
    final payload = RoundStartPayload(
      seed: live.seed!,
      startedAt: live.startedAt!,
      participants: participants,
      teams: {
        if (!live.defense)
          for (final member in roster.value)
            if (member.inMatch && member.team > 0) member.id: member.team,
      },
      defense: live.defense,
      flag: live.flag,
      botHost: live.botHost,
    );
    _applyRoundStart(payload);
  }

  void _onRoundStart(RoundStartPayload payload) {
    if (!payload.plausibleAt(clock.now().millisecondsSinceEpoch)) {
      return;
    }
    // A real round beats watching an old one.
    if (replaying.value) {
      stopReplay();
    }
    final activeRound = round;
    // Players still looking at the results join a rematch straight away.
    if (phase.value == GamePhase.lobby ||
        (phase.value == GamePhase.roundOver &&
            payload.participants.contains(myId))) {
      _applyRoundStart(payload);
      return;
    }
    final beforeStart =
        phase.value == GamePhase.countdown ||
        phase.value == GamePhase.spectating;
    if (beforeStart && activeRound != null && _outranks(payload, activeRound)) {
      _applyRoundStart(payload);
      return;
    }
    if (activeRound != null && _overForOthers(payload, activeRound)) {
      _finishLeftBehind(activeRound);
      _applyRoundStart(payload);
    }
  }

  /// Whether [next] proves that [current] is over for everybody still in
  /// it but this game. A lost death message leaves a guest alone in the
  /// old round until the silence is noticed; the host takes it along
  /// ([_behind]), and a guest that did not listen stood in the new round
  /// as an empty tank.
  bool _overForOthers(RoundStartPayload next, RoundState current) {
    final running =
        phase.value == GamePhase.playing || phase.value == GamePhase.spectating;
    if (!running ||
        // Two hosts starting at once are settled by [_outranks].
        clock.now().millisecondsSinceEpoch < current.startedAt ||
        next.startedAt <= current.startedAt ||
        !next.participants.contains(myId)) {
      return false;
    }
    final host = current.botHost;
    final others = {
      for (final id in current.alive)
        if (!current.isBot(id)) id else ?host,
    }..remove(myId);
    return others.isNotEmpty && others.every(next.participants.contains);
  }

  /// Ends [current] the way the silence would have ended it a moment later,
  /// so the last one standing still gets the win. Who fell silent first
  /// goes first: in a team battle the order decides which side has won.
  void _finishLeftBehind(RoundState current) {
    if (current.respawns) {
      return;
    }
    final silent = remoteTanks.entries.toList()
      ..sort((a, b) => a.value.lastSeen.compareTo(b.value.lastSeen));
    for (final MapEntry(key: id) in silent) {
      if (phase.value == GamePhase.roundOver) {
        return;
      }
      _handleRemoteDeath(id, explode: false);
    }
  }

  bool _outranks(RoundStartPayload payload, RoundState current) {
    if (payload.startedAt != current.startedAt) {
      return payload.startedAt < current.startedAt;
    }
    return payload.seed < current.seed;
  }

  /// Builds the world of a round. With [replay] every tank is driven by the
  /// recorded messages and the local player only watches.
  void _applyRoundStart(RoundStartPayload payload, {bool replay = false}) {
    _clearWorld();
    _lastActivity = clock.now();
    final activeRound = RoundState(
      seed: payload.seed,
      startedAt: payload.startedAt,
      participants: List.of(payload.participants)..sort(),
      teams: payload.teams,
      bots: payload.bots,
      botHost: payload.botHost,
      botLevel: BotLevel.of(payload.botLevel),
      defense: payload.defense,
      lanes: payload.defense ? payload.lanes : const [],
      flag: payload.flag && !payload.defense,
    );
    myTeam = activeRound.teamOf(myId);
    skyCredit.value = replay ? null : _skyCreditFor(payload.skyBy);
    // Two players on one screen share one view of the duel.
    GameConfig.swapSides =
        activeRound.duel &&
        !localGuest &&
        !sharesScreen &&
        activeRound.laneOf(myId) == 1;
    guard.reset();
    killFeed.value = const [];
    if (!replay) {
      progress.clearRound();
      // A duel counts for nobody, see _endDefense.
      if (activeRound.participants.contains(myId) && !activeRound.duel) {
        progress.startRound(cpu: activeRound.bots.length);
      }
      _uids
        ..clear()
        ..addAll({
          for (final member in roster.value)
            if (member.uid case final uid?
                when TankGame._accountIdPattern.hasMatch(uid) &&
                    payload.participants.contains(member.id))
              member.id: uid,
        });
      roundStats = RoundStats();
    }
    round = activeRound;
    if (activeRound.defense) {
      _setUpDefense(activeRound);
      return;
    }
    _coverField = CoverField(seed: payload.seed);
    _setGround(_coverField!.theme);
    conditions = Conditions.forSeed(payload.seed);
    conditionsLabel.value = conditions!.label;
    _weather = WeatherLayer(conditions!);
    // Capturing the flag needs the whole field, so no zone closes in.
    _stormZone = activeRound.flag
        ? null
        : StormZone(startedAt: payload.startedAt);
    final islands = _coverField!.theme.islands
        ? IslandShape.forSeed(payload.seed)
        : null;
    _powerUpSlots = [
      for (final slot in PowerUpSlot.schedule(
        payload.seed,
        activeRound.botLevel,
      ))
        // No crate drifts on the islands' water.
        if (islands == null)
          slot
        else
          PowerUpSlot(
            id: slot.id,
            appearsAt: slot.appearsAt,
            position: islands.onLand(slot.position),
            type: slot.type,
          ),
    ];
    world.add(_coverField!);
    _setUpSupply(activeRound);
    _raiseTerrain(
      activeRound,
      _coverField!.theme,
      area: Rect.fromCircle(
        center: Offset.zero,
        radius: GameConfig.worldRadius,
      ),
      keepClear: activeRound.flag
          ? [FlagMatch.baseOf(1), FlagMatch.baseOf(2)]
          : const [],
    );
    soldierField = SoldierField(
      seed: payload.seed,
      startedAt: payload.startedAt,
      onWave: () =>
          showNotice(tr('Fallschirmjäger im Anflug', 'Paratroopers inbound')),
      armedSides: activeRound.teamMode,
      // Soldiers keep to the land of the islands map.
      walkable: (point) =>
          point.length < GameConfig.worldRadius - 80 &&
          (islands?.land(point) ?? true),
      crossings: [
        for (final bridge in islands?.bridges ?? const <IslandBridge>[])
          (bridge.start, bridge.end),
      ],
    );
    _extras.add(soldierField!);
    world.add(soldierField!);
    soldiersRunOver.value = 0;
    if (_stormZone case final zone?) {
      world.add(zone);
    }
    mudField = MudField(seed: payload.seed, theme: _coverField!.theme);
    world.add(mudField!);
    for (var i = 0; i < activeRound.participants.length; i++) {
      final id = activeRound.participants[i];
      final slotAngle = 2 * pi * i / activeRound.participants.length;
      // On the islands a start in the water moves onto the nearest one.
      final onRing = Vector2(cos(slotAngle), sin(slotAngle))
        ..scale(GameConfig.spawnRadius);
      final ring = islands?.onLand(onRing, margin: 40) ?? onRing;
      final (spawn, facing) = activeRound.flag
          ? _flagSpawn(activeRound, id)
          : (ring, atan2(-ring.x, ring.y));
      if (id == myId && !replay) {
        _spawnLocalTank(spawn, facing);
      } else if (!replay &&
          activeRound.isBot(id) &&
          activeRound.botHost == myId) {
        _spawnBot(activeRound, id, spawn, facing);
      } else {
        _addRemoteTank(id, spawn, facing);
      }
    }
    if (activeRound.flag) {
      _setUpFlag();
    }
    _enterRound(activeRound, payload: payload, replay: replay);
  }

  /// A CPU tank this host drives, with the brain that steers it.
  void _spawnBot(RoundState activeRound, String id, Vector2 at, double facing) {
    final controls = TouchInput();
    final tank = PlayerTank(
      playerId: id,
      playerName: _nameFor(id),
      tankColor: _colorFor(id),
      tankType: GameConfig.typeOf(_styleFor(id)),
      position: at,
      angle: facing,
      controls: controls,
    );
    tank
      ..team = activeRound.teamOf(id)
      ..usesFuel = usesFuel
      ..endlessAmmo = endlessAmmo
      ..fireFactor = activeRound.botLevel.fireFactor;
    botTanks[id] = tank;
    world.add(tank);
    final brain = BotBrain(
      tank: tank,
      controls: controls,
      level: activeRound.botLevel,
      objective: activeRound.flag ? flagGoal : null,
    );
    _extras.add(brain);
    world.add(brain);
  }

  /// Last step of a round start. [payload] is given for rounds that are
  /// recorded for a replay, [replay] while one is shown.
  void _enterRound(
    RoundState activeRound, {
    RoundStartPayload? payload,
    bool replay = false,
  }) {
    hpNotifier.value = myMaxHp;
    inventory.clear();
    upgrades.value = const {};
    ammoNotifier.value = myMagazine;
    specialNotifier.value = null;
    aliveCount.value = activeRound.alive.length;
    winnerName.value = null;
    if (replay) {
      _setPhase(GamePhase.spectating);
      final targets = [...remoteTanks.keys];
      _spectateByIndex(max(0, targets.indexOf(myId)));
      return;
    }
    if (payload != null) {
      _recorder.start(
        payload,
        names: {for (final id in activeRound.participants) id: _nameFor(id)},
        styles: {for (final id in activeRound.participants) id: _styleFor(id)},
      );
    }
    if (activeRound.participants.contains(myId)) {
      _setPhase(GamePhase.countdown);
    } else {
      _setPhase(GamePhase.spectating);
      _spectateByIndex(0);
    }
    unawaited(pushPresence());
  }

  PlayerTank _spawnLocalTank(Vector2 at, double facing) {
    final tank = PlayerTank(
      playerId: myId,
      playerName: myName,
      tankColor: _colorFor(myId),
      tankType: GameConfig.typeOf(myColorIndex),
      position: at,
      angle: facing,
    );
    myTank = tank;
    tank
      ..own = true
      ..emblem = owns(Product.commander)
      ..team = round?.teamOf(myId) ?? 0
      ..usesFuel = usesFuel
      ..endlessAmmo = endlessAmmo;
    fuelNotifier.value = 1;
    _applyUpgrades(tank);
    world.add(tank);
    if (!overview.value) {
      camera.follow(tank, snap: true);
    }
    if (Env.shots && Env.shotDrive) {
      // The brain writes into the touch input the own tank reads.
      final brain = BotBrain(tank: tank, controls: touch);
      _extras.add(brain);
      world.add(brain);
    }
    return tank;
  }

  RemoteTank _addRemoteTank(String id, Vector2 at, double facing) {
    final style = _styleFor(id);
    final tank = RemoteTank(
      playerId: id,
      playerName: _nameFor(id),
      tankColor: _colorFor(id),
      tankType: GameConfig.typeOf(style),
      position: at,
      angle: facing,
    );
    tank
      ..team = round?.teamOf(id) ?? 0
      ..emblem = _rosterMember(id)?.star ?? false;
    remoteTanks[id] = tank;
    world.add(tank);
    return tank;
  }

  /// Lets the weather turn and day and night take turns when the seed and
  /// the round clock say so, and fades the old sky out while the new one
  /// comes in.
  void _turnWeather(double dt) {
    final current = _weather;
    if (current != null && current.opacity < 1) {
      current.opacity = min(1, current.opacity + dt / TankGame._weatherFade);
    }
    final passing = _passingWeather;
    if (passing != null) {
      passing
        ..update(dt)
        ..opacity -= dt / TankGame._weatherFade;
      if (passing.opacity <= 0) {
        _passingWeather = null;
      }
    }
    _weatherCheck -= dt;
    final activeRound = round;
    final now = conditions;
    if (_weatherCheck > 0 || activeRound == null || now == null) {
      return;
    }
    _weatherCheck = 1;
    final next = Conditions.at(activeRound.seed, _secondsIntoRound, now.theme);
    if (next.sky == now.sky && next.night == now.night) {
      return;
    }
    conditions = next;
    conditionsLabel.value = next.label;
    _passingWeather = current;
    _weather = WeatherLayer(next)..opacity = 0;
    if (phase.value == GamePhase.playing) {
      showNotice(switch ((next.sky == now.sky, next.night)) {
        (true, true) => tr('Die Nacht bricht herein', 'Night is falling'),
        (true, false) => tr('Der Tag bricht an', 'Day is breaking'),
        _ => tr(
          'Wetterumschwung: ${next.label}',
          'Weather change: ${next.label}',
        ),
      });
    }
  }

  /// Hills and hollows for the level of [activeRound], none on easy.
  void _raiseTerrain(
    RoundState activeRound,
    MapTheme theme, {
    required Rect area,
    Iterable<Vector2> keepClear = const [],
  }) {
    terrain = Terrain.forSeed(
      activeRound.seed,
      activeRound.botLevel,
      mountains: theme.mountains,
      area: area,
      keepClear: keepClear,
    );
    if (terrain.isFlat) {
      return;
    }
    _terrainLayer = TerrainLayer(
      terrain: terrain,
      theme: theme,
      seed: activeRound.seed,
    );
    world.add(_terrainLayer!);
  }

  void _updateRespawn(double dt) {
    if (_respawnTimer <= 0) {
      return;
    }
    _respawnTimer -= dt;
    respawnSeconds.value = max(0, _respawnTimer.ceil());
    if (_respawnTimer > 0) {
      return;
    }
    final activeRound = round;
    if (activeRound == null || phase.value != GamePhase.playing) {
      return;
    }
    if (activeRound.flag) {
      // Back at the own base.
      final (at, facing) = _flagSpawn(activeRound, myId);
      _spawnLocalTank(at, facing);
    } else {
      // In a duel back at the base of the own side.
      final map = myLaneMap;
      if (map == null) {
        return;
      }
      final at = activeRound.duel
          ? map.spawnFor(0, 1)
          : map.spawnFor(
              activeRound.participants.indexOf(myId),
              activeRound.participants.length,
            );
      _spawnLocalTank(
        at,
        TankGame._headingFrom(at, map.road[map.road.length - 2]),
      );
    }
    activeRound.alive.add(myId);
    aliveCount.value = activeRound.alive.length;
    hpNotifier.value = myMaxHp;
    ammoNotifier.value = myMagazine;
    specialNotifier.value = null;
  }

  /// Defense round: the base is the ammo dump. A tank next to it gets its
  /// magazine refilled bit by bit, since no gems lie on this map.
  void _resupply(double dt) {
    final tank = myTank;
    // In a duel only the own base hands out ammunition.
    final map = myLaneMap;
    if (tank == null || map == null || phase.value != GamePhase.playing) {
      nearTower.value = null;
      buildSpot.value = (null, null);
      return;
    }
    nearTower.value = _ownTowerAt(tank.position);
    final spots = towers.values.map((t) => t.position);
    // As buildTower asks it, so the list and the tap agree.
    final buildMap = defenseMap ?? map;
    buildSpot.value = (
      buildMap.whyNotBuild(tank.position, spots),
      buildMap.whyNotBuild(tank.position, spots, onRoad: true),
    );
    final near =
        tank.position.distanceTo(map.base) <
        DefenseMap.baseRadius + GameConfig.resupplyReach;
    if (near && tank.usesFuel && tank.fuel < 1) {
      tank.setFuel(tank.fuel + dt / GameConfig.resupplySeconds);
    }
    if (!near || tank.ammo >= tank.magazine) {
      _resupplied = 0;
      return;
    }
    _resupplied += dt * tank.magazine / GameConfig.resupplySeconds;
    if (_resupplied >= 1) {
      final rounds = _resupplied.floor();
      _resupplied -= rounds;
      tank.setAmmo(tank.ammo + rounds);
    }
  }

  /// The CPU tanks of a round, all in one message. Only the host that
  /// drives them sends it.
  void _onTankStates(TankStatesPayload payload) {
    if (payload.id != round?.botHost) {
      return;
    }
    payload.states.forEach(_onTankState);
  }

  void _onTankState(TankStatePayload raw) {
    final activeRound = round;
    if (activeRound == null) {
      return;
    }
    final tank = remoteTanks[raw.id];
    if (tank == null) {
      // In a defense round enemies roll in during the round and players come
      // back after they were destroyed.
      final joins =
          (activeRound.defense &&
              !activeRound.destroyedEnemies.contains(raw.id) &&
              (activeRound.isEnemy(raw.id) ||
                  activeRound.isAlly(raw.id) ||
                  activeRound.participants.contains(raw.id))) ||
          _respawnedInFlag(activeRound, raw.id);
      // A wave has a handful of tanks on the road at once; a flood of
      // made up `td-` ids must not put hundreds on every screen.
      if (joins &&
          activeRound.defense &&
          !activeRound.participants.contains(raw.id) &&
          remoteTanks.length >= TankGame.maxRemoteTanks) {
        return;
      }
      if (joins) {
        activeRound.alive.add(raw.id);
        aliveCount.value = activeRound.alive.length;
      }
      if (!activeRound.alive.contains(raw.id)) {
        return;
      }
      // A tank that comes back starts somewhere else: judge it afresh.
      guard.forget(raw.id);
    }
    final checked = guard.checkState(raw.id, x: raw.x, y: raw.y, hp: raw.hp);
    final payload = TankStatePayload(
      id: raw.id,
      x: checked.x,
      y: checked.y,
      vx: raw.vx,
      vy: raw.vy,
      rotation: raw.rotation,
      hp: checked.hp,
      turret: raw.turret,
      shielded: raw.shielded,
    );
    if (tank != null) {
      tank.applyState(payload);
      return;
    }
    _addRemoteTank(
      payload.id,
      Vector2(payload.x, payload.y),
      payload.rotation,
    ).applyState(payload);
  }

  /// A tank of a capture the flag round is back from its base. A state
  /// sent just before it went down does not count.
  bool _respawnedInFlag(RoundState activeRound, String id) {
    if (!activeRound.flag || !activeRound.participants.contains(id)) {
      return false;
    }
    if (activeRound.left.contains(id)) {
      // Gone for longer than the grace, but back in the room: when the
      // project went over its message limit everybody dropped at once.
      if (_rosterMember(id) == null || activeRound.isBot(id)) {
        return false;
      }
      activeRound.left.remove(id);
    }
    final down = activeRound.downAt[id];
    return down == null ||
        clock.now().millisecondsSinceEpoch - down >
            GameConfig.respawnSeconds * 500;
  }

  /// Top speed factor of every tank in this round, see
  /// [GameConfig.watchSoloSpeed].
  double get tankSpeedScale =>
      onWatch && mode.value == GameMode.solo ? GameConfig.watchSoloSpeed : 1.0;

  double get _secondsIntoRound {
    final started = round?.startedAt;
    return started == null
        ? 0
        : (clock.now().millisecondsSinceEpoch - started) / 1000;
  }

  void _onDeath(DeathPayload payload) {
    final tag = payload.round;
    if (tag != null && !replaying.value && tag != round?.startedAt) {
      return;
    }
    if (round?.alive.contains(payload.id) != true ||
        !guard.allowDeath(payload.id)) {
      return;
    }
    _recordKill(payload.id, payload.killerId);
    _handleRemoteDeath(payload.id, explode: true);
  }

  void onLocalDeath(String? killerId) {
    final tank = myTank;
    if (tank == null) {
      return;
    }
    net.send(
      NetEvent.death,
      DeathPayload(
        id: myId,
        killerId: killerId,
        round: round?.startedAt,
      ).toJson(),
    );
    _recordKill(myId, killerId);
    if (round?.respawns ?? false) {
      // Defenders and flag hunters come back after a short while, the
      // round goes on.
      round?.alive.remove(myId);
      world.add(
        Explosion(position: tank.position.clone(), color: tank.tankColor),
      );
      shake(12);
      if (!(round?.flag ?? false)) {
        _addWreck(tank);
      }
      AudioService.play('explosion');
      Haptics.destroyed();
      tank.removeFromParent();
      myTank = null;
      camera.stop();
      aliveCount.value = round?.alive.length ?? 0;
      _respawnTimer = GameConfig.respawnSeconds;
      respawnSeconds.value = _respawnTimer.ceil();
      return;
    }
    roundStats.finish(_secondsIntoRound);
    round?.markDead(myId);
    world.add(
      Explosion(position: tank.position.clone(), color: tank.tankColor),
    );
    shake(12);
    _addWreck(tank);
    AudioService.play('explosion');
    Haptics.destroyed();
    // A shell still in the air after the last enemy fell must not turn a
    // won round into a defeat: that flashed "Victory", then "Defeat".
    if (outcome.value == RoundOutcome.none) outcome.value = RoundOutcome.lost;
    tank.removeFromParent();
    myTank = null;
    aliveCount.value = round?.alive.length ?? 0;
    // The round is decided and recorded already. Going on to spectate ended
    // it a second time, without a winner: the end screen turned to defeat.
    if (phase.value == GamePhase.roundOver) {
      camera.stop();
      return;
    }
    _setPhase(GamePhase.spectating);
    _spectateByIndex(0);
    unawaited(pushPresence());
    _checkRoundEnd();
  }

  void _addWreck(TankBase tank) {
    final wreck = Wreck(
      position: tank.position.clone(),
      angle: tank.angle,
      tankType: tank.tankType,
      hullSize: tank.size.x,
    );
    // A long defense round leaves a hull for every enemy tank; the oldest
    // go so the field does not fill up with them.
    final wrecks = _extras.whereType<Wreck>().where(
      (w) => !w.isRemoving && !w.isRemoved,
    );
    if (wrecks.length >= Wreck.maxOnField) {
      wrecks.first.removeFromParent();
    }
    _extras.add(wreck);
    world.add(wreck);
  }

  void _recordKill(String victimId, String? killerId) {
    final activeRound = round;
    if (activeRound == null) {
      return;
    }
    if (killerId == null && activeRound.isEnemy(victimId)) {
      // An enemy that blew itself up at the base, the base bar shows it.
      return;
    }
    if (killerId == myId && victimId != myId) {
      if (!replaying.value) {
        roundStats.kills++;
      }
      final PositionComponent? victim =
          remoteTanks[victimId] ?? botTanks[victimId] ?? aircraft[victimId];
      if (victim != null) {
        world.add(KillMarker(position: victim.position.clone()));
        shake(4);
      }
      // In a duel the other player's tank pays as well.
      if (activeRound.isEnemy(victimId) ||
          (activeRound.duel && activeRound.lanes.contains(victimId))) {
        final gain = GameConfig.bountyIn(
          aircraft.containsKey(victimId)
              ? GameConfig.creditsPerAircraft
              : GameConfig.creditsPerKill,
          defense.value?.wave ?? 1,
        );
        credits.value += gain;
        _showGain(victim?.position, gain);
      }
    }
    final entry = KillEntry(
      victim: _nameOf(victimId),
      victimTeam: activeRound.teamOf(victimId),
      killer: killerId == null ? null : _nameOf(killerId),
      killerTeam: killerId == null ? 0 : activeRound.teamOf(killerId),
      byMe: killerId == myId,
      meDied: victimId == myId,
      at: clock.now(),
    );
    killFeed.value = [
      ...killFeed.value,
      entry,
    ].reversed.take(6).toList().reversed.toList();
  }

  /// Broadcast is fire and forget, so a death message can get lost, and a
  /// player whose window froze never sends one. Every tank sends its state at
  /// least once a second, so one that has been silent for long is gone.
  /// Without this the round would wait forever for an enemy that is not there.
  void _dropSilentTanks() {
    final current = phase.value;
    if (current != GamePhase.playing && current != GamePhase.spectating) {
      return;
    }
    final now = clock.now();
    for (final entry in remoteTanks.entries.toList()) {
      if (now.difference(entry.value.lastSeen) > GameConfig.silentTankTimeout) {
        _handleRemoteDeath(entry.key, explode: false);
      }
    }
  }

  /// A bot of this client was destroyed.
  void onBotDeath(PlayerTank bot, String? killerId) {
    final activeRound = round;
    if (activeRound == null || !botTanks.containsKey(bot.playerId)) {
      return;
    }
    net.send(
      NetEvent.death,
      DeathPayload(
        id: bot.playerId,
        killerId: killerId,
        round: activeRound.startedAt,
      ).toJson(),
    );
    _recordKill(bot.playerId, killerId);
    activeRound.markDead(bot.playerId);
    if (activeRound.flag) {
      _botRespawns[bot.playerId] = GameConfig.respawnSeconds;
    } else {
      activeRound.destroyedEnemies.add(bot.playerId);
    }
    aliveCount.value = activeRound.alive.length;
    world.add(Explosion(position: bot.position.clone(), color: bot.tankColor));
    shakeAt(bot.position, 8);
    // Rounds where tanks come back would leave far too many wrecks, only
    // the explosion stays.
    if (!activeRound.respawns) {
      _addWreck(bot);
    }
    AudioService.play('explosion', distance: _distanceToView(bot.position));
    botTanks.remove(bot.playerId);
    bot.removeFromParent();
    _refreshSpectateTarget();
    _checkRoundEnd();
  }

  void _onPeerLeft(String id, {bool confirmed = false}) {
    if (replaying.value) {
      return;
    }
    // A phone that switches networks drops out of the presence for a few
    // seconds and comes back with the same id. In a running round that
    // must not wreck its tank, its guns or, for the host of a defense, the
    // whole base: only who is still gone after a grace counts as left.
    final running = const {
      GamePhase.countdown,
      GamePhase.playing,
      GamePhase.spectating,
    }.contains(phase.value);
    if (!confirmed && round != null && running) {
      _confirmLeft(id, round!, clock.now());
      return;
    }
    final tank = remoteTanks.remove(id);
    tank?.removeFromParent();
    final activeRound = round;
    if (activeRound != null && activeRound.defense) {
      if (activeRound.botHost == id) {
        // The next player in line runs the waves on. The host's guns stay,
        // the base's own among them, and the new host fires them.
        activeRound.left.add(id);
        _handOverDefense(activeRound);
        if (activeRound.botHost == null) {
          // Nobody is left to run the waves, the base is lost.
          _endDefense(won: false);
          return;
        }
      } else {
        for (final tower in towers.values.where((t) => t.ownerId == id)) {
          tower.removeFromParent();
        }
        towers.removeWhere((_, tower) => tower.ownerId == id);
      }
    }
    if (activeRound != null && activeRound.botHost == id) {
      // Nobody simulates the bots any more. In capture the flag they come
      // back with the next player in line, at their base after the usual
      // wait, or the sides would stay short for the rest of the round.
      final heir = activeRound.flag ? nextBotHost(activeRound) : null;
      if (heir == null) {
        activeRound.left.addAll(activeRound.bots.keys);
      }
      activeRound.botHost = heir ?? activeRound.botHost;
      for (final botId in activeRound.bots.keys) {
        if (activeRound.alive.contains(botId)) {
          _handleRemoteDeath(botId, explode: false);
        }
        if (heir == myId) {
          _botRespawns[botId] = GameConfig.respawnSeconds;
        }
      }
    }
    if (activeRound != null &&
        activeRound.flag &&
        activeRound.participants.contains(id)) {
      activeRound.left.add(id);
      _handOverFlags(activeRound);
    }
    if (activeRound != null && activeRound.markDead(id)) {
      aliveCount.value = activeRound.alive.length;
      _refreshSpectateTarget();
      _checkRoundEnd();
    }
  }

  /// Counts [id] as gone once it stayed away for the grace, and for as long
  /// as this game's own channel was down lately ([GameConfig.outageGrace]):
  /// when the project is over its message limit everybody drops at once
  /// and comes back on their own backoff.
  void _confirmLeft(String id, RoundState during, DateTime since) {
    Future<void>.delayed(peerLeftGrace, () {
      if (!identical(round, during) || _rosterMember(id) != null) {
        return;
      }
      if (net.blindFor(outageGrace) &&
          clock.now().difference(since) < outageGrace) {
        _confirmLeft(id, during, since);
        return;
      }
      _onPeerLeft(id, confirmed: true);
    });
  }

  /// Who runs the flags or the waves after their authority left for good:
  /// of the people still in the round and in the room, the first in the
  /// room's ranking once the server told it ([TankGameIdentity._rankOf]),
  /// else the first by id. Every client picks the same one from the same
  /// roster without a word on the wire, and a player posing as the first
  /// comer does not get the role.
  String? nextBotHost(RoundState activeRound) {
    final present = {myId, for (final member in roster.value) member.id};
    final next = [
      for (final id in activeRound.participants)
        if (!activeRound.isBot(id) &&
            !activeRound.left.contains(id) &&
            present.contains(id))
          id,
    ]..sort();
    if (next.isEmpty) {
      return null;
    }
    final rank = _rankOf([
      for (final member in roster.value)
        if (next.contains(member.id)) member,
      if (next.contains(myId) && !roster.value.any((m) => m.id == myId))
        _presencePayload(),
    ]);
    return rank != null && rank.isNotEmpty ? rank.first : next.first;
  }

  void _handleRemoteDeath(String id, {required bool explode}) {
    final activeRound = round;
    if (activeRound == null) {
      return;
    }
    activeRound.markDead(id);
    if (activeRound.isEnemy(id) || activeRound.isAlly(id)) {
      activeRound.destroyedEnemies.add(id);
    }
    aliveCount.value = activeRound.alive.length;
    final tank = remoteTanks.remove(id);
    if (tank != null) {
      if (explode) {
        world.add(
          Explosion(position: tank.position.clone(), color: tank.tankColor),
        );
        shakeAt(tank.position, 8);
        if (!activeRound.isEnemy(id) &&
            !activeRound.isAlly(id) &&
            !activeRound.flag) {
          _addWreck(tank);
        }
        AudioService.play(
          'explosion',
          distance: _distanceToView(tank.position),
        );
      }
      tank.removeFromParent();
    }
    _refreshSpectateTarget();
    _checkRoundEnd();
  }

  void _checkRoundEnd() {
    final activeRound = round;
    if (activeRound == null) {
      return;
    }
    if (phase.value == GamePhase.lobby || phase.value == GamePhase.roundOver) {
      return;
    }
    if (activeRound.defense || activeRound.flag) {
      // Only the base decides a defense round, see [_applyDefense], and
      // only the flags a capture the flag round, see [_checkFlagEnd].
      return;
    }
    if (activeRound.teamMode) {
      final teams = activeRound.alive.map(activeRound.teamOf).toSet();
      if (teams.length > 1) {
        return;
      }
      final team = teams.isEmpty ? null : teams.first;
      _endRound(
        team == null
            ? null
            : activeRound.alive.firstWhere(
                (id) => activeRound.teamOf(id) == team,
              ),
        winnerTeam: team,
      );
      return;
    }
    if (activeRound.participants.length < 2) {
      if (activeRound.alive.isNotEmpty) {
        return;
      }
    } else if (activeRound.alive.length > 1) {
      return;
    }
    final winnerId = activeRound.alive.length == 1
        ? activeRound.alive.first
        : null;
    _endRound(winnerId);
  }

  void _endRound(String? winnerId, {int? winnerTeam}) {
    final activeRound = round;
    if (activeRound == null) {
      return;
    }
    activeRound
      ..winnerId = winnerId
      ..winnerTeam = winnerTeam;
    if (replaying.value) {
      // The replay runs to its last message and ends by itself.
      return;
    }
    roundStats.finish(_secondsIntoRound);
    final teamWin = winnerTeam != null;
    final myTeamWon = teamWin && myTeam == winnerTeam;
    if (teamWin) {
      winnerName.value = 'Team ${GameConfig.teamNames[winnerTeam]}';
    } else if (winnerId == null) {
      winnerName.value = null;
    } else if (winnerId == myId) {
      winnerName.value = myName;
    } else {
      winnerName.value =
          remoteTanks[winnerId]?.playerName ??
          _rosterMember(winnerId)?.name ??
          (activeRound.isBot(winnerId)
              ? activeRound.botName(winnerId)
              : tr('Panzer', 'Tank'));
    }
    final won = teamWin ? myTeamWon : winnerId != null && winnerId == myId;
    if (activeRound.participants.contains(myId)) {
      final placements = activeRound.placementsOf(myId);
      final cpu = activeRound.cpuPlacementsOf(myId);
      // A tank that kept breaking the rules is no rated opponent: without
      // this pilot's word its win does not count (migration 0027).
      List<String> accounts(List<String> ids) => [
        for (final id in ids)
          if (!guard.suspicious(id)) ?_uids[id],
      ];
      unawaited(
        progress.recordRound(
          name: myName,
          stats: roundStats,
          won: won,
          tankType: GameConfig.typeOf(myColorIndex),
          hpLeft: max(0, myTank?.hp ?? 0),
          soldiers: soldiersRunOver.value,
          night: conditions?.night ?? false,
          beaten: accounts(placements.beaten),
          beatenBy: accounts(placements.beatenBy),
          cpuBeaten: cpu.beaten,
          cpuBeatenBy: cpu.beatenBy,
          cpuRating: activeRound.botLevel.rating,
        ),
      );
    }
    if (won) {
      outcome.value = RoundOutcome.won;
      AudioService.play('win');
      Haptics.roundOver(won: true);
      _offerCommander();
    } else if (activeRound.participants.contains(myId)) {
      outcome.value = RoundOutcome.lost;
      AudioService.play('lose');
      Haptics.roundOver(won: false);
    }
    if (winnerId != null) {
      final winner = winnerId == myId
          ? myTank
          : remoteTanks[winnerId] ?? botTanks[winnerId];
      if (winner != null) {
        final fireworks = Fireworks(centre: () => winner.position);
        _extras.add(fireworks);
        world.add(fireworks);
      }
    }
    roundOverAt = clock.now();
    _setPhase(GamePhase.roundOver);
    _leaveEndScreenLater(activeRound);
    // NEW GAME takes along whoever the host's roster shows on the end
    // screen; without this the presence still said "playing" and a guest
    // waiting there was left out of the rematch.
    unawaited(pushPresence());
  }

  /// The first seconds of a round with CPU tanks, while they leave people
  /// alone ([BotLevel.holdFire]). The aim assist only aims then: in the
  /// play test it opened fire by itself, the CPU tanks shot back and the
  /// round was lost before the player had moved. Firing by hand still
  /// starts the fight.
  bool get ceasefire {
    final active = round;
    if (active == null || active.defense || active.bots.isEmpty) {
      return false;
    }
    final elapsed =
        (clock.now().millisecondsSinceEpoch - active.startedAt) / 1000;
    return elapsed < active.botLevel.holdFire;
  }

  /// Back to the waiting room after a while, but only with other people in
  /// the round, who wait for the next one. Alone the end screen stays until
  /// the player picks: in the play test the ten seconds ran out before the
  /// numbers were read, and the screen vanished under the finger.
  void _leaveEndScreenLater(RoundState activeRound) {
    final others = activeRound.participants.any(
      (id) => id != myId && !activeRound.isBot(id),
    );
    if (!others) {
      lobbyAt.value = null;
      return;
    }
    lobbyAt.value =
        clock.now().millisecondsSinceEpoch + GameConfig.roundOverSeconds * 1000;
    Future<void>.delayed(
      const Duration(seconds: GameConfig.roundOverSeconds),
      () {
        if (round == activeRound && phase.value == GamePhase.roundOver) {
          backToLobby();
        }
      },
    );
  }

  void backToLobby() {
    overview.value = false;
    if (phase.value != GamePhase.roundOver) {
      return;
    }
    _clearWorld();
    round = null;
    GameConfig.swapSides = false;
    myTeam = 0;
    _lastActivity = clock.now();
    _setPhase(GamePhase.lobby);
    unawaited(pushPresence());
  }

  /// Whether the player is in a round that leaving would cut short.
  bool get inRound => switch (phase.value) {
    // The countdown shows no question and is over in a moment.
    GamePhase.playing ||
    GamePhase.spectating => round != null && !replaying.value,
    _ => false,
  };

  /// Whether the end screen has been up long enough to take keys.
  bool get _endScreenSettled {
    final since = roundOverAt;
    return since == null ||
        clock.now().difference(since) >= const Duration(seconds: 1);
  }

  /// Escape and, while the leave question is open, Enter. True when the key
  /// was used up.
  bool handleEscape(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.escape) {
      if (replaying.value) {
        stopReplay();
        return true;
      }
      if (phase.value == GamePhase.roundOver) {
        // Escape was just the leave question's key in the round: a press
        // meant for that must not skip the results unread.
        if (!_endScreenSettled) {
          return true;
        }
        backToLobby();
        return true;
      }
      if (inRound) {
        // A second Escape takes the question back.
        leaveAsked.value = !leaveAsked.value;
        return true;
      }
      return false;
    }
    if (leaveAsked.value &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter)) {
      leaveRound();
      return true;
    }
    // Enter on the results is the filled button, for keyboards and pads
    // that have no pointer to reach it; rematch() checks the host itself.
    if (phase.value == GamePhase.roundOver &&
        !replaying.value &&
        _endScreenSettled &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter)) {
      rematch();
      return true;
    }
    return false;
  }

  /// Leaves the running round. Alone with CPU tanks the player is straight
  /// back in the waiting room. With other people in the round the player
  /// leaves the room as well: the others then see the tank go like any
  /// pilot who closes the tab, instead of waiting for one that no longer
  /// reports.
  void leaveRound() {
    leaveAsked.value = false;
    tvMenu.value = false;
    final activeRound = round;
    if (activeRound == null || !inRound) {
      return;
    }
    final others = activeRound.participants.any(
      (id) => id != myId && !activeRound.bots.containsKey(id),
    );
    if (others) {
      _enterClosed(tr('Du hast die Runde verlassen.', 'You left the round.'));
      canRejoin.value = true;
      fireAndForget(net.dispose(), 'Leaving the room');
      return;
    }
    overview.value = false;
    _clearWorld();
    round = null;
    GameConfig.swapSides = false;
    myTeam = 0;
    _lastActivity = clock.now();
    _setPhase(GamePhase.lobby);
    unawaited(pushPresence());
  }

  /// Host only: straight from the results into the next round, with the same
  /// settings and everybody who is still in the room.
  void rematch() {
    if (phase.value != GamePhase.roundOver || !canStart) {
      return;
    }
    backToLobby();
    startRound();
  }

  /// One based position of the watched tank, for the button label.
  int get spectateNumber => _spectateIndex + 1;

  void spectateNext() {
    _spectateByIndex(_spectateIndex + 1);
  }

  void _refreshSpectateTarget() {
    if (phase.value == GamePhase.spectating) {
      _spectateByIndex(_spectateIndex);
    }
  }

  void _spectateByIndex(int index) {
    final targets = [...remoteTanks.values, ...botTanks.values];
    if (targets.isEmpty) {
      spectatingName.value = null;
      camera.stop();
      return;
    }
    _spectateIndex = index % targets.length;
    final target = targets[_spectateIndex];
    spectatingName.value = target.playerName;
    if (!wholeMap) {
      camera.follow(target, snap: false);
    }
  }

  void _clearWorld() {
    _botStates.clear();
    _keepReplay(_recorder.finish());
    _setGround(MapTheme.forest);
    conditions = null;
    conditionsLabel.value = null;
    _weather = null;
    _passingWeather = null;
    _coverField?.removeFromParent();
    _coverField = null;
    _clearSupply();
    mudField?.removeFromParent();
    mudField = null;
    _stormZone?.removeFromParent();
    _stormZone = null;
    _defenseField?.removeFromParent();
    _defenseField = null;
    defenseMap = null;
    _fitCamera();
    defense.value = null;
    for (final tower in towers.values) {
      tower.removeFromParent();
    }
    towers.clear();
    credits.value = 0;
    flagMatch = null;
    _botRespawns.clear();
    _respawnTimer = 0;
    respawnSeconds.value = 0;
    myTank?.removeFromParent();
    myTank = null;
    for (final tank in remoteTanks.values) {
      tank.removeFromParent();
    }
    remoteTanks.clear();
    for (final bullet in bullets.values) {
      bullet.removeFromParent();
    }
    bullets.clear();
    _tracks?.clear();
    for (final bot in botTanks.values) {
      bot.removeFromParent();
    }
    botTanks.clear();
    for (final extra in _extras) {
      extra.removeFromParent();
    }
    _extras.clear();
    powerUps.clear();
    smokes.clear();
    mines.clear();
    shieldSeconds.value = 0;
    drones.clear();
    aircraft.clear();
    _terrainLayer?.removeFromParent();
    _terrainLayer = null;
    terrain = Terrain.flat;
    fuelNotifier.value = 1;
    inventory.clear();
    upgrades.value = const {};
    nearTower.value = null;
    soldierField = null;
    guard
      ..worldReach = GameConfig.worldRadius
      ..speedSlack = PlausibilityGuard.openSpeedSlack;
    _blasts.clear();
    specialNotifier.value = null;
    _gone.clear();
    _powerUpSlots = const [];
    rapidFireSeconds.value = 0;
    outcome.value = RoundOutcome.none;
    // The offer belongs to the end screen it came up on.
    commanderOffer.close();
    camera.stop();
    camera.moveTo(Vector2.zero());
    spectatingName.value = null;
    _spectateIndex = 0;
  }

  void _setPhase(GamePhase next) {
    if (phase.value == next) {
      return;
    }
    touch.reset();
    pointerOnHud = false;
    leaveAsked.value = false;
    tvMenu.value = false;
    if (next == GamePhase.roundOver &&
        !replaying.value &&
        (round?.participants.contains(myId) ?? false)) {
      rememberRoundPlayed();
    }
    if (next == GamePhase.roundOver && !replaying.value) {
      _endedRound = round?.startedAt;
    }
    phase.value = next;
    overlays
      ..removeAll(const [
        OverlayIds.lobby,
        OverlayIds.countdown,
        OverlayIds.hud,
        OverlayIds.spectator,
        OverlayIds.roundOver,
        OverlayIds.closed,
      ])
      ..add(switch (next) {
        GamePhase.lobby => OverlayIds.lobby,
        GamePhase.countdown => OverlayIds.countdown,
        GamePhase.playing => OverlayIds.hud,
        GamePhase.spectating => OverlayIds.spectator,
        GamePhase.roundOver => OverlayIds.roundOver,
        GamePhase.closed => OverlayIds.closed,
      });
  }
}
