part of '../tank_game.dart';

/// The defense mode: setting up the base, enemy waves and allies, the base and its growth, the decision after the last wave, and the guns.
extension TankGameDefense on TankGame {
  /// The fixed map of a defense round: road, base and the players in front
  /// of it. The player who runs the enemies also gets the director.
  void _setUpDefense(RoundState activeRound) {
    final map = activeRound.duel
        ? DefenseMap.duelForSeed(activeRound.seed)
        : DefenseMap.forSeed(activeRound.seed);
    defenseMap = map;
    final field = DefenseField(seed: activeRound.seed, map: map);
    _defenseField = field;
    _setGround(field.theme, plain: true);
    conditions = Conditions.at(activeRound.seed, 0, field.theme);
    conditionsLabel.value = conditions!.label;
    _weather = WeatherLayer(conditions!);
    world.add(field);
    final ranges = TowerRanges();
    _extras.add(ranges);
    world.add(ranges);
    _fitCamera();
    // The screenshot mode brings funds for a row of guns, see Env.shots.
    credits.value = Env.shots ? 2000 : GameConfig.startCredits;
    _towerCounter = 0;
    _enemyGunCounter = 0;
    guard
      ..worldReach = DefenseMap.bounds.bottomRight.distance
      ..speedSlack = PlausibilityGuard.defenseSpeedSlack;
    _powerUpSlots = PowerUpSlot.scheduleDefense(
      activeRound.seed,
      map,
      activeRound.botLevel,
    );
    _raiseTerrain(
      activeRound,
      field.theme,
      area: DefenseMap.bounds,
      keepClear: map.bases,
    );
    soldierField = SoldierField(
      seed: activeRound.seed,
      startedAt: activeRound.startedAt,
      seeded: false,
      onArrive: _soldierArrived,
      walkable: (point) =>
          DefenseMap.bounds.deflate(60).contains(point.toOffset()) &&
          !map.inWater(point, margin: 20),
      crossings: [
        for (final bridge in map.bridges)
          (
            bridge.centre - bridge.along * bridge.halfLength,
            bridge.centre + bridge.along * bridge.halfLength,
          ),
      ],
    );
    _extras.add(soldierField!);
    world.add(soldierField!);
    defense.value = DefensePayload(
      id: activeRound.botHost ?? '',
      hp: GameConfig.baseHp,
      hp2: activeRound.duel ? GameConfig.baseHp : null,
      wave: 0,
      nextWaveAt: activeRound.startedAt + GameConfig.firstWaveSeconds * 1000,
    );
    final players = activeRound.participants;
    for (var i = 0; i < players.length; i++) {
      final id = players[i];
      // In a duel everybody starts at the base of their side.
      final lane = map.lanes[activeRound.laneOf(id) % map.lanes.length];
      final side = [
        for (final other in players)
          if (activeRound.laneOf(other) == activeRound.laneOf(id)) other,
      ];
      final spawn = lane.spawnFor(side.indexOf(id), side.length);
      final facing = TankGame._headingFrom(
        spawn,
        lane.road[lane.road.length - 2],
      );
      if (id == myId) {
        _spawnLocalTank(spawn, facing);
      } else {
        _addRemoteTank(id, spawn, facing);
      }
    }
    if (activeRound.botHost == myId) {
      final director = DefenseDirector(
        startedAt: activeRound.startedAt,
        // A duel is fought by the two players alone.
        allies: activeRound.duel
            ? 0
            : max(1, GameConfig.defenseSquad - players.length),
      );
      _extras.add(director);
      world.add(director);
    }
    // Two players on this screen watch their duel on one map.
    overview.value = activeRound.duel && localGuest;
    _fitCamera();
    _enterRound(activeRound);
  }

  /// The side the local player defends in a duel, else the only one.
  int get myLane => round?.laneOf(myId) ?? 0;

  /// The road and base of [lane], the only ones outside a duel.
  DefenseMap? laneMap(int lane) {
    final map = defenseMap;
    return map?.lanes[lane.clamp(0, map.lanes.length - 1)];
  }

  /// The local player's road and base.
  DefenseMap? get myLaneMap => laneMap(myLane);

  /// Host of a defense round: an enemy rolls in at the start of the road of
  /// [lane]. A troop a player sent fights for the side of [team]. A new
  /// host goes on with one of the old host's [from] where it was last seen.
  void spawnEnemy(String id, {int lane = 0, int team = 2, TankBase? from}) {
    final activeRound = round;
    final map = laneMap(lane);
    if (activeRound == null || map == null) {
      return;
    }
    final style = activeRound.enemyStyle(id);
    final controls = TouchInput();
    // In a duel the road starts at the other side's base: out in front of
    // it, not in it.
    final (at, _) = from != null
        ? (from.position, null)
        : map.duel
        ? map.alongRoad(DefenseMap.baseRadius + 40)
        : (map.entry, map.road[1]);
    final tank =
        PlayerTank(
            playerId: id,
            playerName: activeRound.botName(id),
            tankColor: _colorFor(id),
            tankType: GameConfig.typeOf(style),
            position: at.clone(),
            angle: from?.angle ?? TankGame._headingFrom(at, map.road[1]),
            controls: controls,
          )
          ..team = team
          ..endlessAmmo = true
          ..speedFactor = GameConfig.enemySpeed
          ..fireFactor = GameConfig.enemyFireFactor
          ..armorFactor = GameConfig.enemyArmorIn(defense.value?.wave ?? 0)
          ..syncInterval = GameConfig.enemySyncInterval;
    if (from != null) {
      tank.hp = from.hp;
    }
    activeRound.alive.add(id);
    aliveCount.value = activeRound.alive.length;
    botTanks[id] = tank;
    world.add(tank);
    final brain = DefenseBrain(
      tank: tank,
      controls: controls,
      map: map,
      lane: lane,
    );
    _extras.add(brain);
    world.add(brain);
  }

  /// Host of a defense round: a CPU comrade rolls out of the base to the
  /// post of [slot]. A new host goes on with one of the old host's [from]
  /// where it was last seen.
  void spawnAlly(String id, int slot, {TankBase? from}) {
    final activeRound = round;
    final map = defenseMap;
    if (activeRound == null || map == null) {
      return;
    }
    final style = activeRound.allyStyle(id);
    final route = map.allyRoute(slot);
    final at =
        from?.position.clone() ??
        map.base +
            (route.first - map.base).normalized() *
                (DefenseMap.baseRadius + 30);
    final controls = TouchInput();
    final tank =
        PlayerTank(
            playerId: id,
            playerName: activeRound.botName(id),
            tankColor: _colorFor(id),
            tankType: GameConfig.typeOf(style),
            position: at,
            angle: from?.angle ?? TankGame._headingFrom(at, route.first),
            controls: controls,
          )
          ..team = 1
          ..endlessAmmo = true
          ..syncInterval = GameConfig.enemySyncInterval;
    if (from != null) {
      tank.hp = from.hp;
    }
    activeRound.alive.add(id);
    aliveCount.value = activeRound.alive.length;
    botTanks[id] = tank;
    world.add(tank);
    final brain = AllyBrain(
      tank: tank,
      controls: controls,
      map: map,
      slot: slot,
    );
    _extras.add(brain);
    world.add(brain);
  }

  /// Host: enemy tanks of the current wave still on the field.
  int get enemiesAlive {
    final activeRound = round;
    if (activeRound == null) {
      return 0;
    }
    return botTanks.keys.where(activeRound.isEnemy).length;
  }

  /// Host of a defense round: a squad on foot marches in down the road.
  void spawnEnemySquad(String id, int wave, {int lane = 0}) {
    final map = laneMap(lane);
    if (map == null) {
      return;
    }
    _addSquad(
      SquadPayload(
        id: myId,
        owner: id,
        squad: id,
        x: map.entry.x,
        y: map.entry.y,
        at: clock.now().millisecondsSinceEpoch,
        rifles: 4,
        rockets: wave >= 3 ? 1 : 0,
        road: true,
        lane: lane,
      ),
      send: true,
    );
  }

  /// Host of a defense round: the base sends [count] squads on foot up the
  /// road against wave [wave], a few seconds apart. They hold a line and
  /// fight what comes.
  void spawnBaseSquads(int wave, int count, {int lane = 0}) {
    final map = laneMap(lane);
    if (map == null) {
      return;
    }
    final duel = round?.duel ?? false;
    final now = clock.now().millisecondsSinceEpoch;
    for (var i = 0; i < count; i++) {
      // In a duel the infantry fights for the side of its base.
      final id = duel ? 'ally-L$lane-q$wave-$i' : 'ally-q$wave-$i';
      _addSquad(
        SquadPayload(
          id: myId,
          owner: id,
          squad: id,
          x: map.base.x,
          y: map.base.y,
          at: now + i * 4000,
          rifles: GameConfig.squadRifles,
          rockets: count >= 3 ? 2 : 1,
          road: true,
          back: true,
          lane: lane,
        ),
        send: true,
      );
    }
    if (lane == myLane) {
      showNotice(tr('Eigene Infanterie rückt aus', 'Own infantry moving out'));
    }
  }

  /// Enemies of a defense round on the field: tanks, aircraft and soldiers.
  int get enemiesOnField {
    final activeRound = round;
    if (activeRound == null) {
      return 0;
    }
    return activeRound.alive.where(activeRound.isEnemy).length +
        aircraft.values.where((plane) => !plane.friendly).length +
        (soldierField?.all
                .where(
                  (s) =>
                      !s.dead &&
                      s.isMounted &&
                      activeRound.isEnemy(s.ownerId ?? ''),
                )
                .length ??
            0);
  }

  /// Whether anything of the current wave is still out there.
  bool get enemyForcesLeft {
    final activeRound = round;
    if (activeRound == null) {
      return false;
    }
    return botTanks.keys.any(activeRound.isEnemy) ||
        aircraft.values.any((plane) => !plane.remote && !plane.friendly) ||
        drones.values.any(
          (drone) => !drone.remote && activeRound.isEnemy(drone.ownerId),
        ) ||
        (soldierField?.all.any(
              (s) => !s.dead && activeRound.isEnemy(s.ownerId ?? ''),
            ) ??
            false);
  }

  /// Host: an enemy made it to the base and blows itself up there.
  void raidBase(PlayerTank enemy, {int lane = 0}) {
    if (enemy.hp <= 0) {
      return;
    }
    damageBase(GameConfig.raidDamage * enemy.stats.maxHp / 100, lane: lane);
    enemy.applyDamage(enemy.hp, killerId: null);
  }

  /// Host: enemy fire or a raid wore the base of [lane] down.
  void damageBase(double amount, {int lane = 0}) {
    final state = defense.value;
    if (state == null || round?.botHost != myId) {
      return;
    }
    publishDefense(
      state.withBase(lane, hp: max(0.0, state.hpOf(lane) - amount)),
    );
  }

  /// Whether a shot of [ownerId] wears down a gun of [towerOwner]: in a
  /// common round the enemy's shots the players' guns and the defenders'
  /// shots the enemy's, the other side's and the waves' in a duel.
  bool hurtsTower(String ownerId, String towerOwner) {
    final activeRound = round;
    if (activeRound == null) {
      return false;
    }
    if (!activeRound.duel) {
      return ownerId.isNotEmpty &&
          activeRound.isEnemy(ownerId) != activeRound.isEnemy(towerOwner);
    }
    final team = activeRound.teamOf(ownerId);
    return team != 0 && team != activeRound.teamOf(towerOwner);
  }

  /// Whether a shot of [ownerId] hurts the base of [lane]: the enemy's in a
  /// common round, the other side's and the waves' in a duel.
  bool hurtsBase(String ownerId, int lane) {
    final activeRound = round;
    if (activeRound == null) {
      return false;
    }
    if (!activeRound.duel) {
      return activeRound.isEnemy(ownerId);
    }
    final team = activeRound.teamOf(ownerId);
    return team != 0 && team != lane + 1;
  }

  /// Whether the defenders went on past the last regular wave.
  bool get extended => defense.value?.extended ?? false;

  /// Host, after the last wave of a stretch: another
  /// [GameConfig.defenseExtension] waves.
  void extendDefense() {
    final state = defense.value;
    if (state == null || round?.botHost != myId || !state.canExtend) {
      return;
    }
    publishDefense(
      state.copyWith(
        extended: true,
        until: state.wave + GameConfig.defenseExtension,
        nextWaveAt:
            clock.now().millisecondsSinceEpoch +
            GameConfig.waveBreakSeconds * 1000,
      ),
    );
  }

  /// Whether the host may let the next wave roll now: during a break, but
  /// not while the extension is up for decision.
  /// Whether this player runs the waves and so may call one early; the
  /// button for it stays in its place, see [canCallWave] for when it works.
  bool get callsWaves =>
      defense.value != null &&
      round?.botHost == myId &&
      defense.value!.result == DefenseResult.running;

  bool get canCallWave {
    final state = defense.value;
    return state != null &&
        round?.botHost == myId &&
        state.result == DefenseResult.running &&
        state.nextWaveAt > clock.now().millisecondsSinceEpoch + 1000 &&
        !state.deciding;
  }

  /// Host: the next wave rolls at once instead of after the break. The
  /// play test counted some 95 s of waiting in a full defense round, most
  /// of it with nothing left to build.
  void callWaveNow() {
    if (!canCallWave) {
      return;
    }
    publishDefense(
      defense.value!.copyWith(nextWaveAt: clock.now().millisecondsSinceEpoch),
    );
  }

  /// Whether the win is safe, so that ending the round now counts as one:
  /// after the regular waves, and all through an extension.
  bool get defenseWonAlready {
    final state = defense.value;
    return state != null &&
        !state.duel &&
        state.result == DefenseResult.running &&
        (state.deciding || state.extended);
  }

  /// Host, once the win is safe: end the round as a win, also in the middle
  /// of a wave, so the round never has to be left without its win.
  void withdrawDefense() {
    final state = defense.value;
    if (state == null || round?.botHost != myId || !defenseWonAlready) {
      return;
    }
    publishDefense(state.copyWith(result: DefenseResult.won));
  }

  /// Host: applies a new state of the base and the waves and sends it, in
  /// its own name also when it goes on from a state the old host sent.
  void publishDefense(DefensePayload state) {
    final own = state.id == myId ? state : state.copyWith(id: myId);
    _applyDefense(own);
    net.send(NetEvent.defense, own.toJson());
  }

  /// The host of a defense round left for good: the next player in line
  /// runs the waves on, see [nextBotHost]. Every client switches to the
  /// new host by itself after the same grace and takes only its word from
  /// then on.
  void _handOverDefense(RoundState activeRound) {
    final next = nextBotHost(activeRound);
    activeRound.botHost = next;
    // Aircraft and drones of the waves fly only on the host's screen; the
    // others' copies vanished with its messages and are gone for good.
    for (final plane in aircraft.values.where((p) => p.remote).toList()) {
      activeRound.destroyedEnemies.add(plane.unitId);
      aircraft.remove(plane.unitId);
      plane.removeFromParent();
    }
    for (final drone in drones.values.toList()) {
      if (drone.remote && activeRound.isBot(drone.ownerId)) {
        drones.remove(drone.droneId);
        drone.removeFromParent();
      }
    }
    if (next == null) {
      return;
    }
    if (next != myId) {
      final name = _nameOf(next);
      showNotice(
        tr('$name führt jetzt die Wellen', '$name now runs the waves'),
      );
      return;
    }
    _takeOverDefense(activeRound);
    showNotice(tr('Du führst jetzt die Wellen', 'You now run the waves'));
  }

  /// This client is the new host: the enemies and comrades the old host
  /// drove go on from where they were last seen, now as its own CPU
  /// tanks, and a director picks the waves up from the last state heard.
  void _takeOverDefense(RoundState activeRound) {
    final state = defense.value;
    if (state == null || state.result != DefenseResult.running) {
      return;
    }
    for (final id in remoteTanks.keys.toList()) {
      final enemy = activeRound.isEnemy(id);
      final slot = activeRound.isAlly(id)
          ? int.tryParse(id.split('-')[1])
          : null;
      if (!enemy && slot == null) {
        continue;
      }
      final tank = remoteTanks.remove(id)!..removeFromParent();
      if (!activeRound.alive.contains(id) || tank.hp <= 0) {
        continue;
      }
      if (enemy) {
        spawnEnemy(
          id,
          lane: _enemyLane(activeRound, id),
          team: activeRound.teamOf(id),
          from: tank,
        );
      } else {
        spawnAlly(id, slot!, from: tank);
      }
    }
    // The enemy's guns already dug in keep their numbers.
    for (final tower in towers.values) {
      if (tower.ownerId == TankGame.enemyGunOwner) {
        _enemyGunCounter = max(_enemyGunCounter, tower.index + 1);
      }
    }
    final director = DefenseDirector(
      startedAt: activeRound.startedAt,
      allies: activeRound.duel
          ? 0
          : max(1, GameConfig.defenseSquad - activeRound.participants.length),
      resume: state,
      spawned: _spawnedIn(activeRound, state.wave),
    );
    _extras.add(director);
    world.add(director);
  }

  /// The road an enemy rolls down: a troop down the other side's, and in
  /// a duel the right road's units of the waves end in `b`.
  int _enemyLane(RoundState activeRound, String id) {
    final sent = activeRound.laneOfUnit(id);
    if (sent != null) {
      return 1 - sent;
    }
    return activeRound.duel && id.endsWith('b') ? 1 : 0;
  }

  /// How many units of [wave] the old host already sent, from the highest
  /// number of the wave this client knows of, on the field or destroyed.
  /// A new host sends only the rest, under numbers nobody has used yet.
  int _spawnedIn(RoundState activeRound, int wave) {
    final ids = [
      ...botTanks.keys,
      ...activeRound.alive,
      ...activeRound.destroyedEnemies,
      ...aircraft.keys,
      ...drones.keys,
      for (final soldier in soldierField?.all ?? const <Soldier>[])
        ?soldier.ownerId,
    ];
    var spawned = 0;
    for (final id in ids) {
      final match = TankGame._waveUnit.firstMatch(id);
      if (match != null && int.parse(match.group(1)!) == wave) {
        spawned = max(spawned, int.parse(match.group(2)!) + 1);
      }
    }
    return spawned;
  }

  void _onDefense(DefensePayload payload) {
    final activeRound = round;
    // Only the player who runs the waves says how the base stands.
    if (activeRound == null ||
        !activeRound.defense ||
        net.duplicateIds.contains(payload.id)) {
      return;
    }
    if (payload.id != activeRound.botHost) {
      if (!_takesWavesBack(activeRound, payload.id)) {
        return;
      }
      _handBackDefense(activeRound, payload.id);
    }
    _applyDefense(payload);
  }

  /// Whether [id], who counted as gone and still runs the waves, takes
  /// them back from who runs them now. Above the project's message limit
  /// Realtime drops every room's channel, and a host who came back after
  /// the grace found a stand-in running the waves: both ran them on, each
  /// with a base of its own. The one ranking first keeps them, the same on
  /// every screen; anybody else who never ran them cannot claim them so.
  bool _takesWavesBack(RoundState activeRound, String id) {
    final runner = activeRound.botHost;
    return runner != null &&
        activeRound.left.contains(id) &&
        activeRound.participants.contains(id) &&
        !activeRound.isBot(id) &&
        _rosterMember(id) != null &&
        _firstOf(id, runner) == id;
  }

  /// [to] runs the waves again. A stand-in stops its director and lets go
  /// of the enemies and comrades it drove; everybody drops the units of
  /// the stand-in's waves and takes those of [to] from its next states.
  void _handBackDefense(RoundState activeRound, String to) {
    activeRound
      ..left.remove(to)
      ..botHost = to;
    for (final director in _extras.whereType<DefenseDirector>()) {
      director.removeFromParent();
    }
    bool wave(String id) => activeRound.isEnemy(id) || activeRound.isAlly(id);
    for (final id in botTanks.keys.where(wave).toList()) {
      botTanks.remove(id)!.removeFromParent();
      activeRound.alive.remove(id);
    }
    for (final id in remoteTanks.keys.where(wave).toList()) {
      remoteTanks.remove(id)!.removeFromParent();
      activeRound.alive.remove(id);
    }
    // The units of the two runs share their numbers: one destroyed here
    // may still roll on the screen of [to].
    activeRound.destroyedEnemies.removeWhere(wave);
    for (final plane in aircraft.values.where((p) => !p.remote).toList()) {
      aircraft.remove(plane.unitId);
      plane.removeFromParent();
    }
    for (final drone in drones.values.toList()) {
      if (!drone.remote && activeRound.isBot(drone.ownerId)) {
        drones.remove(drone.droneId);
        drone.removeFromParent();
      }
    }
    aliveCount.value = activeRound.alive.length;
    final name = to == myId ? tr('Du', 'You') : _nameOf(to);
    showNotice(tr('$name führt jetzt die Wellen', '$name now runs the waves'));
  }

  void _applyDefense(DefensePayload state) {
    final before = defense.value;
    for (final base in _defenseField?.bases ?? const <Headquarters>[]) {
      final hp = state.hpOf(base.lane);
      if (before != null && hp < before.hpOf(base.lane)) {
        base.flash();
        shakeAt(base.position, 4);
        AudioService.play(
          'hit',
          volume: 0.8,
          distance: _distanceToView(base.position),
        );
      }
      base
        ..hp = hp
        ..level = state.hqOf(base.lane);
    }
    defense.value = state;
    // In a duel only the own base's growth is news.
    final lane = myLane;
    if (before != null && state.hqOf(lane) > before.hqOf(lane)) {
      final hq = state.hqOf(lane);
      showNotice(
        tr(
          'Stützpunkt ausgebaut: ${GameConfig.hqName(hq)}  '
              '+${GameConfig.hqTowerStep} Geschütze',
          'Base upgraded: ${GameConfig.hqName(hq)}  '
              '+${GameConfig.hqTowerStep} guns',
        ),
      );
      AudioService.play('win', volume: 0.5);
    }
    final until = state.until;
    if (before != null && until != null && until != before.until) {
      showNotice(
        before.extended
            ? tr('Verlängert bis Welle $until', 'Extended to wave $until')
            : tr(
                'Verlängert bis Welle $until: Stufe 4 und 5, Raketenwerfer',
                'Extended to wave $until: levels 4 and 5, rocket launchers',
              ),
      );
      AudioService.play('go', volume: 0.6);
    } else if (before != null && state.extended && !before.extended) {
      // An older host extends without an end.
      showNotice(
        tr(
          'Verlängerung: Stufe 4 und 5, Raketenwerfer',
          'Extension: levels 4 and 5, rocket launchers',
        ),
      );
      AudioService.play('go', volume: 0.6);
    }
    if (before != null &&
        state.wave > 0 &&
        state.nextWaveAt > 0 &&
        before.nextWaveAt == 0) {
      // A wave was beaten off.
      credits.value += GameConfig.waveBonus;
      showNotice(
        state.deciding || state.result == DefenseResult.won
            ? tr(
                'Alle ${state.wave} Wellen abgewehrt  +${GameConfig.waveBonus}',
                'All ${state.wave} waves repelled  +${GameConfig.waveBonus}',
              )
            : tr(
                'Welle ${state.wave} abgewehrt  +${GameConfig.waveBonus}',
                'Wave ${state.wave} repelled  +${GameConfig.waveBonus}',
              ),
      );
    } else if (before != null && state.wave > before.wave) {
      showNotice(
        tr('Welle ${state.wave} rollt an', 'Wave ${state.wave} incoming'),
      );
      AudioService.play('go', volume: 0.6);
    }
    if (state.result != DefenseResult.running) {
      // A duel is won by the side whose base still stands.
      _endDefense(
        won: state.duel
            ? state.fell != myLane && state.fell != 2
            : state.result == DefenseResult.won,
      );
    }
  }

  /// Puts the chosen gun where the local tank stands, if there is money and
  /// room. Next to one of the player's own guns it upgrades that one
  /// instead.
  void buildTower([TowerKind? kind]) {
    final tank = myTank;
    final map = defenseMap;
    if (tank == null || map == null || phase.value != GamePhase.playing) {
      return;
    }
    final near = _ownTowerAt(tank.position);
    if (kind == null && near != null) {
      upgradeTower(near);
      return;
    }
    final build = kind ?? towerChoice.value;
    towerChoice.value = build;
    final mine = towers.values
        .where(
          (t) => t.ownerId == myId && !t.isHq && t.kind.isGun == build.isGun,
        )
        .length;
    final limit = build.isGun ? towerLimit : GameConfig.maxTrenches;
    final locked = build.lockedIn(defense.value?.wave ?? 0, extended: extended);
    final cost = buildCost(build);
    final reason = locked != null
        ? '${build.label} $locked'
        : credits.value < cost
        ? tr('Zu wenig Münzen', 'Not enough coins')
        : mine >= limit
        ? build.isGun
              ? tr('Höchstens $limit Geschütze', 'At most $limit guns')
              : tr('Höchstens $limit Gräben', 'At most $limit trenches')
        : map.whyNotBuild(
            tank.position,
            towers.values.map((t) => t.position),
            onRoad: !build.isGun,
          );
    if (reason != null) {
      showNotice(reason);
      return;
    }
    credits.value -= cost;
    // On the road a trench goes across it from edge to edge, so it is dug
    // on the middle of the road, wherever on it the tank stands.
    Vector2 at = tank.position;
    if (!build.isGun && map.distanceToRoad(at) < DefenseMap.roadHalfWidth) {
      (at, _) = map.nearestOnRoad(at);
    }
    final payload = TowerPayload(
      id: myId,
      index: _towerCounter++,
      x: at.x,
      y: at.y,
      kind: build.index,
    );
    _addTower(payload);
    net.send(NetEvent.tower, payload.toJson());
    AudioService.play('go', volume: 0.5);
    // On a phone the hint lives in a tooltip nobody opens; testers took the
    // trench for something that does nothing.
    showNotice('${build.label}: ${build.hint}');
  }

  /// Says so once when the funds start to reach for a gun or an upgrade:
  /// testers never looked at the number and missed when to shop.
  void _onFunds() {
    final reach =
        defenseMap != null &&
        phase.value == GamePhase.playing &&
        (anyTowerAffordable || anyUpgradeAffordable);
    if (reach && !_fundsReached) {
      showNotice(
        tr(
          'Münzen reichen: bauen oder aufrüsten',
          'Enough coins: build or upgrade',
        ),
      );
    }
    _fundsReached = reach;
  }

  /// A defense duel: pays for a tank that rolls down the other side's road
  /// against its base. The player who runs the waves sends it.
  void sendTroops() {
    final activeRound = round;
    if (activeRound == null ||
        !activeRound.duel ||
        phase.value != GamePhase.playing) {
      return;
    }
    if (credits.value < GameConfig.troopCost) {
      showNotice(tr('Zu wenig Münzen', 'Not enough coins'));
      return;
    }
    // The host lets one order a sender through per gap; a tap faster than
    // that would pay for a tank that never rolls.
    final now = clock.now();
    final last = _lastTroops[myId];
    if (last != null && now.difference(last) < TankGame.minTroopsGap) {
      return;
    }
    _lastTroops[myId] = now;
    credits.value -= GameConfig.troopCost;
    final payload = TroopsPayload(id: myId, serial: _troopCounter++);
    if (activeRound.botHost == myId) {
      _launchTroops(payload);
    } else {
      net.send(NetEvent.troops, payload.toJson());
    }
    showNotice(tr('Panzer in Marsch', 'Tank on its way'));
    AudioService.play('go', volume: 0.5);
  }

  void _onTroops(TroopsPayload payload) {
    final activeRound = round;
    // Only a player of the duel sends troops, and only the player who runs
    // the waves sends them on their way.
    if (activeRound == null ||
        !activeRound.duel ||
        activeRound.botHost != myId ||
        !activeRound.lanes.contains(payload.id) ||
        net.duplicateIds.contains(payload.id)) {
      return;
    }
    // Troops cost money the sender's game counts, which a flood skips: one
    // tank per sender and gap is more than any purse buys.
    final now = clock.now();
    final last = _lastTroops[payload.id];
    if (last != null && now.difference(last) < TankGame.minTroopsGap) {
      return;
    }
    _lastTroops[payload.id] = now;
    _launchTroops(payload);
  }

  void _launchTroops(TroopsPayload payload) {
    final activeRound = round;
    if (activeRound == null) {
      return;
    }
    final from = activeRound.laneOf(payload.id);
    final wave = max(1, defense.value?.wave ?? 1);
    final tag = payload.id.length > 4 ? payload.id.substring(0, 4) : payload.id;
    spawnEnemy(
      'td-s$from-$wave-$tag${payload.serial}',
      lane: 1 - from,
      team: from + 1,
    );
  }

  /// Whether a gun or trench of [kind] could go up now as far as the funds,
  /// the wave and the limit go; where the tank stands is for the build to
  /// say.
  bool canAffordTower(TowerKind kind) {
    if (!kind.unlockedIn(defense.value?.wave ?? 0, extended: extended) ||
        credits.value < buildCost(kind)) {
      return false;
    }
    final mine = towers.values
        .where(
          (t) => t.ownerId == myId && !t.isHq && t.kind.isGun == kind.isGun,
        )
        .length;
    return mine < (kind.isGun ? towerLimit : GameConfig.maxTrenches);
  }

  /// Whether the own gun next to the tank can go up a level now.
  bool get canAffordNearTower {
    final near = nearTower.value;
    return near != null &&
        near.kind.upgradable &&
        near.level < TowerKind.levelLimit(extended: extended) &&
        credits.value >= near.kind.upgradeCost(near.level);
  }

  /// Whether the next step of [kind] for the own tank is within the funds.
  bool canAffordUpgrade(UpgradeKind kind) {
    final level = _level(kind);
    return level < GameConfig.upgradeLimit(extended: extended) &&
        credits.value >= kind.costFrom(level);
  }

  /// Something to build or a gun to upgrade, for the dot on the guns button.
  bool get anyTowerAffordable =>
      canAffordNearTower || TowerKind.values.any(canAffordTower);

  /// An upgrade for the tank, for the dot on the upgrades button.
  bool get anyUpgradeAffordable => UpgradeKind.values.any(canAffordUpgrade);

  /// B builds this kind of gun next.
  void cycleTowerKind() {
    if (defenseMap == null) {
      return;
    }
    final wave = defense.value?.wave ?? 0;
    var next = towerChoice.value;
    for (var i = 0; i < TowerKind.values.length; i++) {
      next = TowerKind.values[(next.index + 1) % TowerKind.values.length];
      if (next.unlockedIn(wave, extended: extended)) {
        break;
      }
    }
    towerChoice.value = next;
    showNotice('${next.label} ${buildCost(next)}');
  }

  /// What the next gun or trench of [kind] costs the local player: every
  /// one of the same kind they already have makes it dearer.
  int buildCost(TowerKind kind) {
    final owned = towers.values
        .where((t) => t.ownerId == myId && !t.isHq && t.kind == kind)
        .length;
    return (kind.cost * (1 + GameConfig.towerCostStep * owned)).round();
  }

  /// How many guns a player may have: more as the base grows.
  int get towerLimit =>
      GameConfig.maxTowers +
      GameConfig.hqTowerStep * ((defense.value?.hqOf(myLane) ?? 1) - 1);

  /// Host: the base grew to [level] and gets guns of its own, a cannon on
  /// the barracks and flak on the fortress besides.
  void armBase(int level, {int lane = 0}) {
    final map = laneMap(lane);
    final activeRound = round;
    if (map == null || activeRound == null) {
      return;
    }
    // In a duel the guns of a base belong to the player of its side, and
    // fight for that side. Otherwise to the host that armed it first: a new
    // host upgrades those instead of putting a second set beside them.
    final owner = activeRound.duel
        ? activeRound.lanes[lane]
        : towers.values.where((t) => t.isHq).firstOrNull?.ownerId ?? myId;
    final guns = [
      if (level >= 2)
        (Tower.hqIndex, TowerKind.cannon, map.base, min(level - 1, 3)),
      if (level >= 3)
        (
          Tower.hqIndex + 1,
          TowerKind.flak,
          map.base + Vector2(-34, 30),
          level - 2,
        ),
      if (level >= 4)
        (Tower.hqIndex + 2, TowerKind.rockets, map.base + Vector2(34, 30), 1),
    ];
    for (final (index, kind, at, gunLevel) in guns) {
      final payload = TowerPayload(
        id: owner,
        index: index,
        x: at.x,
        y: at.y,
        kind: kind.index,
        level: gunLevel,
      );
      _addTower(payload);
      net.send(NetEvent.tower, payload.toJson());
    }
  }

  /// Host: enemy fire hit [tower] for [damage]. Everybody learns how much
  /// is left, at nothing it is gone.
  void damageTower(Tower tower, double damage) {
    if (round?.botHost != myId || tower.isHq || !tower.isMounted) {
      return;
    }
    tower
      ..hp -= damage
      ..hit();
    net.send(
      NetEvent.tower,
      TowerPayload(
        id: tower.ownerId,
        index: tower.index,
        x: tower.position.x,
        y: tower.position.y,
        kind: tower.kind.index,
        level: tower.level,
        hp: max(0, tower.hp),
        from: myId,
      ).toJson(),
    );
    if (tower.hp <= 0) {
      _destroyTower(tower);
    }
  }

  void _destroyTower(Tower tower) {
    if (towers.remove(tower.id) == null) {
      return;
    }
    world.add(Explosion(position: tower.position.clone(), color: tower.color));
    addCrater(tower.position, 22);
    shakeAt(tower.position, 8);
    AudioService.play('explosion', distance: _distanceToView(tower.position));
    if (tower.ownerId == myId) {
      showNotice(
        tr('${tower.kind.label} zerstört', '${tower.kind.label} destroyed'),
      );
    } else if ((round?.isEnemy(tower.ownerId) ?? false) &&
        tower.lastHitBy == myId) {
      final bounty = GameConfig.bountyIn(
        GameConfig.creditsPerGun,
        defense.value?.wave ?? 1,
      );
      credits.value += bounty;
      if (!replaying.value) {
        roundStats.kills++;
      }
      world.add(KillMarker(position: tower.position.clone()));
      _showGain(tower.position, bounty);
      showNotice(
        tr(
          'Feindliche ${tower.kind.label} zerstört  +$bounty',
          'Enemy ${tower.kind.label} destroyed  +$bounty',
        ),
      );
    }
    if (nearTower.value == tower) {
      nearTower.value = null;
    }
    tower.removeFromParent();
  }

  /// A blast of [ownerId] at [at] wears down the hostile guns and trenches
  /// around it. Only the host keeps their score, every client notes who
  /// hit them.
  void _blastTowers(String ownerId, Vector2 at, double radius, double damage) {
    for (final tower in towers.values.toList()) {
      if (!hurtsTower(ownerId, tower.ownerId)) {
        continue;
      }
      final distance = tower.position.distanceTo(at);
      if (distance <= radius + 26) {
        tower.lastHitBy = ownerId;
        damageTower(tower, damage * (1 - 0.5 * (distance / (radius + 26))));
      }
    }
  }

  /// The closest gun or trench within [range] of [from] that does not
  /// belong to the side of [of]: the defenders' for the enemy, the enemy's
  /// for the defenders, in a duel the other side's.
  Tower? nearestTower(Vector2 from, double range, {String? of}) {
    final activeRound = round;
    final own = activeRound == null || of == null
        ? null
        : activeRound.teamOf(of);
    return _nearestOf(from, range, [
      for (final tower in towers.values)
        // The guns of a base cannot be destroyed: no use shooting at them.
        if (tower.hp > 0 &&
            !tower.isHq &&
            (own == null || activeRound!.teamOf(tower.ownerId) != own))
          tower,
    ]);
  }

  /// Whether the tank of [of] at [at] stands in a trench of its own side.
  /// A trench across the road gives the enemy rolling over it no cover.
  bool inTrench(Vector2 at, {required String of}) => towers.values.any(
    (t) =>
        t.kind == TowerKind.trench &&
        t.isMounted &&
        !hurtsTower(of, t.ownerId) &&
        t.covers(at, margin: 8),
  );

  /// Whether a tank of [trench]'s side sits in it.
  bool trenchHolds(Tower trench) =>
      trench.kind == TowerKind.trench &&
      _allTanks.any(
        (tank) =>
            tank.hp > 0 &&
            !hurtsTower(tank.playerId, trench.ownerId) &&
            trench.covers(tank.position, margin: 8),
      );

  /// Whether a tank at [at] is crossing a trench, of either side: it
  /// crawls over the dug earth.
  bool overTrench(Vector2 at) =>
      defenseMap != null &&
      towers.values.any(
        (t) =>
            t.kind == TowerKind.trench &&
            t.isMounted &&
            t.covers(at, margin: GameConfig.tankRadius * 0.5),
      );

  /// One of the local player's guns within reach of [at].
  Tower? _ownTowerAt(Vector2 at) {
    for (final tower in towers.values) {
      if (tower.ownerId == myId &&
          !tower.isHq &&
          tower.position.distanceTo(at) < 48) {
        return tower;
      }
    }
    return null;
  }

  void upgradeTower(Tower tower) {
    if (!tower.kind.upgradable) {
      showNotice(
        tr(
          '${tower.kind.label}: nichts auszubauen',
          '${tower.kind.label}: nothing to upgrade',
        ),
      );
      return;
    }
    if (tower.level >= TowerKind.levelLimit(extended: extended)) {
      showNotice(
        tower.level >= TowerKind.maxLevel
            ? tr('Höchste Stufe', 'Maximum level')
            : tr(
                'Stufe ${tower.level + 1} in der Verlängerung',
                'Level ${tower.level + 1} in the extension',
              ),
      );
      return;
    }
    final cost = tower.kind.upgradeCost(tower.level);
    if (credits.value < cost) {
      showNotice(tr('Zu wenig Münzen', 'Not enough coins'));
      return;
    }
    credits.value -= cost;
    tower.upgradeTo(tower.level + 1);
    nearTower.value = null;
    nearTower.value = tower;
    net.send(
      NetEvent.tower,
      TowerPayload(
        id: myId,
        index: tower.index,
        x: tower.position.x,
        y: tower.position.y,
        kind: tower.kind.index,
        level: tower.level,
      ).toJson(),
    );
    AudioService.play('go', volume: 0.5);
    showNotice(
      tr(
        '${tower.kind.label} Stufe ${tower.level}',
        '${tower.kind.label} level ${tower.level}',
      ),
    );
  }

  void _onTower(TowerPayload payload) {
    final activeRound = round;
    if (activeRound == null || !activeRound.defense) {
      return;
    }
    // Only the host that runs the enemies tells what is left of a gun, and
    // only players in the round, or that host for the enemy, build guns.
    // Hosts from before `from` send no sender, and are still believed.
    if (payload.hp != null &&
        payload.from != null &&
        payload.from != activeRound.botHost) {
      return;
    }
    final builder =
        activeRound.participants.contains(payload.id) ||
        (activeRound.isEnemy(payload.id) &&
            (payload.from ?? activeRound.botHost) == activeRound.botHost);
    if (!builder || !payload.x.isFinite || !payload.y.isFinite) {
      return;
    }
    if (!towers.containsKey('${payload.id}#${payload.index}') &&
        towers.values.where((t) => t.ownerId == payload.id).length >=
            TankGame.maxTowersPerBuilder) {
      return;
    }
    _addTower(payload);
  }

  void _addTower(TowerPayload payload) {
    final known = towers['${payload.id}#${payload.index}'];
    final hp = payload.hp;
    if (known != null) {
      known.upgradeTo(payload.level.clamp(1, TowerKind.maxLevel));
      if (hp != null && hp < known.hp) {
        known
          ..hp = hp
          ..hit();
        if (hp <= 0) {
          _destroyTower(known);
        }
      }
      return;
    }
    if (hp != null && hp <= 0) {
      return;
    }
    final enemy = round?.isEnemy(payload.id) ?? false;
    final tower = Tower(
      ownerId: payload.id,
      index: payload.index,
      color: enemy ? GameConfig.teamColors[2] : _colorFor(payload.id),
      position: Vector2(payload.x, payload.y),
      kind:
          TowerKind.values[payload.kind.clamp(0, TowerKind.values.length - 1)],
      level: payload.level.clamp(1, TowerKind.maxLevel),
    );
    towers[tower.id] = tower;
    world.add(tower);
    if (enemy) {
      showNotice(
        tr(
          'Feind gräbt ${tower.kind.label} ein',
          'Enemy digs in ${tower.kind.label}',
        ),
      );
    }
  }

  /// Host, as a wave rolls in: the enemy digs in guns beside the first
  /// stretch of the road, as many as [GameConfig.enemyGunsIn] the wave,
  /// on the spots of [DefenseMap.enemyGunSpots] that are free. The ones
  /// still standing come up to the wave's level.
  void digInEnemyGuns(int wave) {
    final activeRound = round;
    final map = laneMap(0);
    if (activeRound == null ||
        activeRound.duel ||
        activeRound.botHost != myId ||
        map == null) {
      return;
    }
    final level = GameConfig.enemyGunLevelIn(wave);
    final standing = [
      for (final tower in towers.values)
        if (tower.ownerId == TankGame.enemyGunOwner) tower,
    ];
    for (final tower in standing) {
      if (tower.level < level) {
        tower.upgradeTo(level);
        net.send(
          NetEvent.tower,
          TowerPayload(
            id: tower.ownerId,
            index: tower.index,
            x: tower.position.x,
            y: tower.position.y,
            kind: tower.kind.index,
            level: tower.level,
            from: myId,
          ).toJson(),
        );
      }
    }
    var missing = GameConfig.enemyGunsIn(wave) - standing.length;
    for (var i = 0; i < map.enemyGunSpots.length && missing > 0; i++) {
      final at = map.enemyGunSpots[i];
      if (towers.values.any(
        (t) => t.position.distanceTo(at) < GameConfig.towerSpacing,
      )) {
        continue;
      }
      // Cannon and flak by turns, so the players' aircraft get no free
      // run over the enemy either.
      final index = _enemyGunCounter++;
      final payload = TowerPayload(
        id: TankGame.enemyGunOwner,
        index: index,
        x: at.x,
        y: at.y,
        kind: (index.isEven ? TowerKind.cannon : TowerKind.flak).index,
        level: level,
        // In the host's name, so an old host that comes back after a
        // takeover digs nothing in on the others' fields.
        from: myId,
      );
      _addTower(payload);
      net.send(NetEvent.tower, payload.toJson());
      missing--;
    }
  }

  /// A cannon or flak gun this client runs fires where it points: the
  /// local player's, or the enemy's on the player who runs the waves.
  void fireTower(Tower tower) {
    final owner = tower.ownerId;
    final bulletId = '$owner-${_bulletCounter++}';
    final (start, direction) = tower.nextShot();
    tower.fired(direction);
    _spawnBullet(
      bulletId: bulletId,
      ownerId: owner,
      position: start,
      direction: direction,
      color: tower.color,
      speed: tower.kind.shotSpeed,
      damage: tower.kind.groundDamageAt(tower.level),
      airDamage: tower.kind.airDamageAt(tower.level),
      burst: tower.kind.burst,
      antiAir: tower.kind.antiAir,
      small: tower.kind == TowerKind.trench,
    );
    net.send(
      NetEvent.shoot,
      ShootPayload(
        id: owner,
        bulletId: bulletId,
        x: start.x,
        y: start.y,
        dx: direction.x,
        dy: direction.y,
        tower: tower.index,
      ).toJson(),
    );
    AudioService.play(
      'autocannon',
      volume: switch (tower.kind) {
        TowerKind.flak => 0.3,
        TowerKind.trench => 0.15,
        _ => 0.5,
      },
      distance: _distanceToView(tower.position),
    );
  }

  /// The rocket man of [trench] fires at a tank in [direction].
  void fireTrenchRocket(Tower trench, Vector2 direction) {
    final owner = trench.ownerId;
    final bulletId = '$owner-${_bulletCounter++}';
    final start = trench.crewAt(0) + direction * 10;
    trench.fired(direction, from: start);
    _trenchRocket(trench, bulletId, start, direction);
    net.send(
      NetEvent.shoot,
      ShootPayload(
        id: owner,
        bulletId: bulletId,
        x: start.x,
        y: start.y,
        dx: direction.x,
        dy: direction.y,
        tower: trench.index,
        rocket: true,
      ).toJson(),
    );
  }

  void _trenchRocket(
    Tower trench,
    String bulletId,
    Vector2 start,
    Vector2 direction,
  ) {
    _spawnBullet(
      bulletId: bulletId,
      ownerId: trench.ownerId,
      position: start,
      direction: direction,
      color: const Color(0xFFFF8A3D),
      speed: GameConfig.rocketSpeed,
      damage: GameConfig.trenchRocketDamage,
    );
    AudioService.play('cannon', volume: 0.35, distance: _distanceToView(start));
  }

  /// A mortar or howitzer this client runs lobs a shell onto [at]: the
  /// local player's, or one a host who left behind.
  void fireMortarTower(Tower tower, Vector2 at) {
    final from = tower.position.clone();
    tower.fired((at - from).normalized());
    final power = tower.kind.blast * tower.kind.damageFactor(tower.level);
    final owner = tower.ownerId;
    final grenadeId = '$owner-t${_bulletCounter++}';
    _launchGrenade(
      grenadeId,
      owner,
      from,
      at,
      weapon: SpecialWeapon.shell,
      power: power,
    );
    net.send(
      NetEvent.grenade,
      GrenadePayload(
        id: owner,
        grenadeId: grenadeId,
        x: from.x,
        y: from.y,
        tx: at.x,
        ty: at.y,
        weapon: SpecialWeapon.shell.name,
        power: power,
        tower: tower.index,
      ).toJson(),
    );
    AudioService.play('cannon', distance: _distanceToView(from));
  }

  /// What [tower] should shoot at now. Flak goes for aircraft and drones
  /// first, the cannon for tanks, the rockets for tanks and then aircraft,
  /// the mortar for tanks and soldiers out of
  /// its short range.
  PositionComponent? towerTarget(Tower tower) {
    final at = tower.position;
    final range = tower.range;
    // A gun fights everything not of its own side: the players' the waves
    // and the enemy's guns, the enemy's the players, their comrades, guns
    // and aircraft, in a duel the other player and their troops as well.
    final activeRound = round;
    if (activeRound == null) {
      return null;
    }
    final own = activeRound.teamOf(tower.ownerId);
    TankBase? tanks() => nearestHostile(at, range, own);
    final soldiers = _hostileSoldiers(own);
    Soldier? soldier() => _nearestOf(at, range, soldiers);
    Tower? guns() => nearestTower(at, range, of: tower.ownerId);
    bool hostile(String id) =>
        activeRound.teamOf(id) != 0 && activeRound.teamOf(id) != own;
    PositionComponent? air() => _nearestOf(at, range, [
      for (final plane in aircraft.values)
        if (plane.hp > 0 && hostile(plane.unitId)) plane,
      for (final drone in drones.values)
        if (hostile(drone.ownerId)) drone,
    ]);
    switch (tower.kind) {
      case TowerKind.flak:
        return air() ?? tanks() ?? guns();
      case TowerKind.cannon:
        return tanks() ?? soldier() ?? guns();
      case TowerKind.rockets:
        return tanks() ?? air() ?? soldier() ?? guns();
      case TowerKind.trench:
        // Riflemen and a machine gun: soldiers first, a tank only scratched.
        return soldier() ?? tanks();
      case TowerKind.mortar || TowerKind.howitzer:
        bool outside(PositionComponent c) =>
            c.position.distanceTo(at) >= tower.kind.minRange;
        final target = _nearestOf(at, range, [
          for (final tank in _allTanks)
            if (tank.team != 0 &&
                tank.team != own &&
                tank.hp > 0 &&
                outside(tank))
              tank,
        ]);
        final gun = guns();
        return target ??
            _nearestOf(at, range, [
              for (final soldier in soldiers)
                if (outside(soldier)) soldier,
            ]) ??
            (gun != null && outside(gun) ? gun : null);
    }
  }

  /// The base held through every wave, or it fell.
  void _endDefense({required bool won}) {
    final activeRound = round;
    if (activeRound == null ||
        phase.value == GamePhase.lobby ||
        phase.value == GamePhase.roundOver) {
      return;
    }
    _respawnTimer = 0;
    respawnSeconds.value = 0;
    roundStats.finish(_secondsIntoRound);
    winnerName.value = won ? tr('Stützpunkt', 'Base') : null;
    final state = defense.value;
    if (activeRound.participants.contains(myId)) {
      // A duel is fought by two players on one account: it counts for
      // nobody.
      if (!activeRound.duel) {
        unawaited(
          progress.recordRound(
            name: myName,
            stats: roundStats,
            won: won,
            tankType: GameConfig.typeOf(myColorIndex),
            hpLeft: max(0, myTank?.hp ?? 0),
            soldiers: 0,
            night: false,
            beaten: const [],
            beatenBy: const [],
            // Every wave held beyond the regular ones earns experience,
            // half as much when the base fell in the end.
            waves: state?.wavesHeld ?? 0,
            wavesBaseFell: state != null && state.hp <= 0,
          ),
        );
      }
      outcome.value = won ? RoundOutcome.won : RoundOutcome.lost;
      AudioService.play(won ? 'win' : 'lose');
      Haptics.roundOver(won: won);
      if (won) {
        _offerCommander();
      }
    }
    final fell = state?.fell ?? -1;
    // In a duel the base that fell goes up, whoever looks at it.
    final base = activeRound.duel && fell >= 0
        ? _defenseField?.baseOf(fell == 2 ? myLane : fell)
        : _defenseField?.headquarters;
    if (base != null) {
      // An extended round is won even when the base falls at last.
      if (!activeRound.duel && won && (state?.hp ?? 1) > 0) {
        final fireworks = Fireworks(centre: () => base.position);
        _extras.add(fireworks);
        world.add(fireworks);
      } else {
        world.add(
          Explosion(
            position: base.position.clone(),
            color: const Color(0xFFFFB300),
          ),
        );
        shakeAt(base.position, 14);
        AudioService.play('explosion');
      }
    }
    _setPhase(GamePhase.roundOver);
    _leaveEndScreenLater(activeRound);
  }
}
