part of '../tank_game.dart';

/// The waiting room: modes and settings, the pilot and the account, the host role, the room listing, who is who, and closing or leaving the room.
extension TankGameLobby on TankGame {
  void setMode(GameMode value) => mode.value = value;

  /// Welcome page: go on without an account.
  void playAsGuest() => welcomed.value = true;

  /// Start page: take [value] and move on to the waiting room.
  void chooseMode(GameMode value, {bool duel = false}) {
    duelNext.value = duel && value == GameMode.defense;
    setupStep.value = 0;
    mode.value = value;
    configuring.value = false;
    choosingMode.value = false;
  }

  /// A chat invitation chose the mode already: skip the start page. The
  /// names are those of the Messages extension, unknown ones change
  /// nothing.
  void chooseInvitedMode(String name) {
    // Whoever invites a chat does not play alone.
    playAlone.value = false;
    switch (name) {
      case 'multi':
        chooseMode(GameMode.multi);
      case 'flag':
        chooseMode(GameMode.flag);
      case 'defense':
        chooseMode(GameMode.defense);
      case 'duel':
        chooseMode(GameMode.defense, duel: true);
    }
  }

  /// One tap from the start page into a solo round, with the tank and the
  /// settings used last. The play test needed two taps and the countdown.
  void quickStart() {
    if (!canStart) {
      return;
    }
    // Saved like a start from the waiting room does.
    setPilot(name: myName, colorIndex: myColorIndex);
    chooseMode(GameMode.solo);
    startRound();
  }

  /// Back to the start page, to play another way.
  void changeMode() => choosingMode.value = true;

  /// From the waiting room to the settings of the round.
  void editSettings() => configuring.value = true;

  /// The settings are done: back to the waiting room.
  void closeSettings() => configuring.value = false;

  void _updateListing() {
    final listed =
        isHost.value &&
        !beforeWaitingRoom &&
        (mode.value == GameMode.multi || mode.value == GameMode.flag) &&
        publicRoom.value;
    final current = phase.value;
    unawaited(
      directory.advertise(
        listed
            ? RoomListing(
                room: net.room,
                host: myName,
                players: max(1, roster.value.length),
                inMatch:
                    current != GamePhase.lobby &&
                    current != GamePhase.roundOver,
                teams: teamMode.value || mode.value == GameMode.flag,
              )
            : null,
      ),
    );
  }

  void _refreshTutorialDone() => tutorialDone.value = _tutorialSeen();

  /// Seen in this browser, or on the account for the current controls. A
  /// browser that saw it before accounts kept the marker hands it on.
  bool _tutorialSeen() {
    if (tutorialSeen()) {
      unawaited(accounts.rememberTutorialSeen(touch: touchMode.value));
      return true;
    }
    if (accounts.olderThanTutorial) {
      // Players from before the tutorial get the marker right away, for
      // both kinds of controls.
      rememberTutorialSeen();
      unawaited(() async {
        await accounts.rememberTutorialSeen(touch: true);
        await accounts.rememberTutorialSeen(touch: false);
      }());
      return true;
    }
    return accounts.tutorialSeen(touch: touchMode.value);
  }

  /// Opens the tutorial over everything else, from the welcome page, the
  /// start page or the waiting room.
  void showTutorial() {
    if (!overlays.isActive(OverlayIds.tutorial)) {
      overlays.add(OverlayIds.tutorial);
    }
  }

  /// Closes the tutorial and marks it as seen, whether it was finished or
  /// skipped.
  void closeTutorial() {
    rememberTutorialSeen();
    tutorialDone.value = true;
    unawaited(accounts.rememberTutorialSeen(touch: touchMode.value));
    overlays.remove(OverlayIds.tutorial);
  }

  /// "Let's go" at the end of the tutorial: it promises a round, so a host
  /// in the waiting room with the mode already picked goes straight into
  /// one. Anywhere else, or still choosing the mode, it only closes, and
  /// the start button is the next thing in sight.
  void finishTutorial() {
    closeTutorial();
    if (phase.value == GamePhase.lobby && !choosingMode.value && canStart) {
      startRound();
    }
  }

  /// Signing in or out swaps the account: bring in its name, look and
  /// progress.
  void _onAccountChanged() {
    if (!accounts.isGuest) {
      welcomed.value = true;
    }
    _refreshTutorialDone();
    final id = accounts.user.value?.id;
    if (id == null || id == _accountId) {
      return;
    }
    _accountId = id;
    _adoptLanguage();
    unawaited(_refreshPilot());
  }

  /// The watch: the phone lent its account, or took it back. Name, look and
  /// progress follow.
  void reloadPilot() => unawaited(_refreshPilot());

  /// Loads the pilot from the server and shows it wherever it appears.
  Future<void> _refreshPilot() async {
    await _loadPilot();
    pilotVersion.value++;
    await pushPresence();
  }

  /// Speaks the language kept with the account. An account without one
  /// takes the language in use on this device.
  void _adoptLanguage() {
    final kept = accounts.language;
    if (kept == null) {
      _saveLanguage();
    } else if (kept != L10n.current) {
      unawaited(L10n.set(kept));
    }
  }

  void _saveLanguage() => unawaited(accounts.rememberLanguage(L10n.current));

  /// Name, look and progress from the last visit. Gives up after a few
  /// seconds so a slow network never holds up the lobby.
  /// The pilot from the server: call sign and style, and the progress that
  /// decides which of them may be used. Both load side by side, and the
  /// call sign counts even when the progress does not arrive: in the play
  /// test a slow progress threw away a loaded call sign, and a guest came
  /// back under another name. A call sign typed while this loads stays.
  Future<void> _loadPilot() async {
    // The second player on a shared screen signs in with the first one's
    // account: its call sign must not take the first one's name, or both
    // tanks of a split screen carried the same call sign.
    if (sharesScreen) {
      return;
    }
    final edits = _pilotEdits;
    final profileLoad = Future<PlayersRow?>.sync(profiles.load)
        .timeout(_pilotTimeout)
        .then<PlayersRow?>((row) => row, onError: (Object _) => null);
    final progressLoad = Future<void>.sync(progress.load)
        .timeout(_pilotTimeout)
        .then<void>((_) {}, onError: (Object _) {});
    final profile = await profileLoad;
    await progressLoad;
    if (_pilotEdits != edits) {
      return;
    }
    if (profile != null) {
      _adoptPilot(profile.name, profile.style);
    } else if (accounts.user.value?.userMetadata['call_sign']
        case final String name when name.isNotEmpty) {
      // Registered elsewhere, first time on this device.
      myName = name;
    } else {
      // Nothing from the server, or no answer: what this device knows.
      // Starting a round saves it there (see setPilot).
      _adoptStoredPilot();
    }
    rememberPilot(myName, myColorIndex);
  }

  static const _pilotTimeout = Duration(seconds: 5);

  /// Call sign and style kept on this device, before the server answers.
  void _adoptStoredPilot() {
    // The device's call sign belongs to the first player, see _loadPilot.
    if (sharesScreen) {
      return;
    }
    if (storedPilot() case (final name, final style)) {
      _adoptPilot(name, style);
    }
  }

  void _adoptPilot(String name, int style) {
    myName = name;
    final color = style % GameConfig.tankColors.length;
    final type = GameConfig.typeOf(style);
    myColorIndex = GameConfig.styleOf(
      progress.vehicleUnlocked(type) ? type.index : TankType.hermelin.index,
      progress.unlocked(color) ? color : 0,
    );
  }

  LobbyPresence _presencePayload() {
    return LobbyPresence(
      id: myId,
      name: myName,
      colorIndex: myColorIndex,
      phase: phase.value.name,
      team: phase.value == GamePhase.lobby ? teamPick : myTeam,
      host: isHost.value,
      owner: net.isHost,
      seed: round?.seed,
      startedAt: round?.startedAt,
      uid: scoreService.myId,
      defense: round?.defense ?? false,
      flag: round?.flag ?? false,
      botHost: switch (round) {
        final r? when r.defense => r.botHost,
        final r? when r.flag => r.flagHost,
        _ => null,
      },
      joinedAt: net.joinedAt,
      pad: padSteered.value && !padNearby.value,
      mode: isHost.value ? mode.value.name : null,
      content: GameConfig.contentLevel,
      star: owns(Product.commander),
      level: isHost.value ? botLevel.value.name : null,
      map: isHost.value ? mapChoice.value ?? -1 : null,
      teams: isHost.value && teamMode.value,
    );
  }

  Future<void> pushPresence() => net.updatePresence(_presencePayload());

  void _pushModeAsHost() {
    if (isHost.value) {
      unawaited(pushPresence());
    }
  }

  void setTeamPick(int team) {
    teamPick = team;
    unawaited(pushPresence());
  }

  /// Teams for a round: picks are honoured, and the people on AUTO are
  /// spread by the rank of their vehicle so a new player gets a veteran at
  /// their side (issue 24: CPU tanks mirror the people's vehicles, so a
  /// room of a Wolf and a starter on opposite sides was decided by the
  /// vehicles). With CPU tanks to even out the sides ([fill]) the strongest
  /// and the weakest go together, pair by pair, to the weaker side; without,
  /// the sides must stay even, so each goes to the smaller side, the weaker
  /// one on a tie. CPU tanks ([bots]) fill up whichever side is smaller.
  /// [force] makes teams without the switch in the lobby, for capturing the
  /// flag.
  Map<String, int> _assignTeams(
    List<String> ids, {
    bool force = false,
    bool fill = false,
    Set<String> bots = const {},
  }) {
    if (!teamMode.value && !force) {
      return const {};
    }
    final teams = <String, int>{};
    for (final id in ids) {
      if (bots.contains(id)) {
        continue;
      }
      final pick = id == myId ? teamPick : _rosterMember(id)?.team ?? 0;
      if (pick == 1 || pick == 2) {
        teams[id] = pick;
      }
    }
    // The second player on this screen goes along with the first when they
    // capture the flag together, else to the other side, whatever was
    // picked.
    final mate = partner?.myId;
    if (force && mate != null && ids.contains(mate)) {
      final mine = teams[myId] ?? 1;
      teams[myId] = mine;
      teams[mate] = duoTogether.value ? mine : FlagMatch.otherTeam(mine);
    }
    int strength(String id) => GameConfig.typeOf(_styleFor(id)).level;
    int size(int team) => teams.values.where((t) => t == team).length;
    int sum(int team) => [
      for (final entry in teams.entries)
        if (entry.value == team) strength(entry.key),
    ].fold(0, (a, b) => a + b);
    int weaker() => sum(1) <= sum(2) ? 1 : 2;
    int smaller() =>
        size(1) != size(2) ? (size(1) < size(2) ? 1 : 2) : weaker();
    // Strongest first; the same vehicle keeps the room's order.
    final auto = [
      for (final id in ids)
        if (!bots.contains(id) && !teams.containsKey(id)) id,
    ]..sort((a, b) => strength(b).compareTo(strength(a)));
    if (fill) {
      while (auto.isNotEmpty) {
        final team = weaker();
        teams[auto.removeAt(0)] = team;
        if (auto.isNotEmpty) {
          teams[auto.removeLast()] = team;
        }
      }
    } else {
      for (final id in auto) {
        teams[id] = smaller();
      }
    }
    for (final id in ids) {
      if (!teams.containsKey(id)) {
        teams[id] = size(1) <= size(2) ? 1 : 2;
      }
    }
    return teams;
  }

  /// The difficulty picked in the waiting room, kept on this device for
  /// the next start.
  void chooseLevel(BotLevel level) {
    botLevel.value = level;
    rememberLevel(level.index);
  }

  /// The call sign given when registering: shown everywhere instead of the
  /// e-mail address.
  void claimCallSign(String name) {
    setPilot(name: name, colorIndex: myColorIndex);
    pilotVersion.value++;
  }

  void setPilot({required String name, required int colorIndex}) {
    _pilotEdits++;
    myName = name.trim().isEmpty ? myName : name.trim();
    final color = colorIndex % GameConfig.tankColors.length;
    if (progress.unlocked(color) &&
        progress.vehicleUnlocked(GameConfig.typeOf(colorIndex))) {
      myColorIndex = colorIndex;
    }
    rememberPilot(myName, myColorIndex);
    AccountLink.instance.nameChangedOnPhone();
    unawaited(pushPresence());
    // Typing a name calls this on every key, so save once it settles.
    _saveTimer?.cancel();
    _saveTimer = async.Timer(const Duration(milliseconds: 800), () {
      unawaited(profiles.save(name: myName, style: myColorIndex));
    });
  }

  LobbyPresence? get liveMatch {
    for (final member in roster.value) {
      // The own presence still says playing for a moment after leaving a
      // round, and nobody watches themselves.
      if (member.id != myId &&
          member.inMatch &&
          TankGame._liveMatchPhases.contains(member.phase)) {
        return member;
      }
    }
    return null;
  }

  /// Only the host starts a round. When the host leaves, the role moves on.
  bool get canStart => isHost.value;

  void _setHost(bool value) {
    if (isHost.value == value) {
      return;
    }
    isHost.value = value;
    if (!value && mode.value == GameMode.solo) {
      // Guests always play together, the settings belong to the host.
      mode.value = GameMode.multi;
    }
    unawaited(pushPresence());
  }

  /// Makes sure the room has exactly one host. Presence takes a moment to
  /// travel, so a missing or doubled host is only fixed once it lasts.
  /// Once the server told who owns the room and who came when, the host is
  /// whoever ranks first ([rightfulHost]); before that, and in rooms of
  /// older builds, the player with the smallest id stands in, and a
  /// stand-in hands back as soon as the owner of the room returns.
  void _settleHost(double dt) {
    final members = roster.value;
    if (phase.value == GamePhase.closed || !members.any((m) => m.id == myId)) {
      _hostlessFor = _hostClashFor = 0;
      return;
    }
    final rightful = rightfulHost;
    if (rightful != null) {
      _hostlessFor = 0;
      final mine = rightful == myId;
      _hostClashFor = mine != isHost.value ? _hostClashFor + dt : 0;
      if (_hostClashFor >= GameConfig.hostSettleSeconds) {
        _hostClashFor = 0;
        _setHost(mine);
      }
      return;
    }
    final hosts = [
      for (final member in members)
        if (member.host) member.id,
    ];
    _hostlessFor = hosts.isEmpty && !isHost.value ? _hostlessFor + dt : 0;
    _hostClashFor = hosts.length > 1 ? _hostClashFor + dt : 0;
    final first = (members.map((m) => m.id).toList()..sort()).first;
    if (_hostlessFor >= GameConfig.hostSettleSeconds && first == myId) {
      _hostlessFor = 0;
      _setHost(true);
    }
    // The owner only steps down for another owner: the same browser in a
    // second tab.
    final outranked = members.any(
      (m) => m.outranksHost(myId, iOwn: net.isHost),
    );
    if (_hostClashFor >= GameConfig.hostSettleSeconds &&
        isHost.value &&
        outranked) {
      _hostClashFor = 0;
      _setHost(false);
    }
  }

  /// Red against blue is coming up: every tank drives in its side's
  /// colour, so choosing a camouflage makes no sense. The defense always
  /// plays it, the defenders red and the attackers blue.
  bool get teamsAhead =>
      mode.value == GameMode.flag ||
      mode.value == GameMode.defense ||
      teamMode.value;

  /// Colour of a player's tank as the lobby previews it: the side's colour
  /// in red against blue (neutral while AUTO has not decided yet),
  /// camouflage alone, one colour per seat when playing with others.
  Color lobbyColorOf(String id, int style) {
    if (mode.value == GameMode.defense) {
      // A duel takes exactly two players. Each sees their own side red,
      // two on one screen the host's left base red.
      final players = {myId, for (final member in roster.value) member.id};
      if (!duelNext.value || players.length != 2) {
        return GameConfig.teamColors[1];
      }
      if (!localGuest && !sharesScreen) {
        return GameConfig.teamColors[id == myId ? 1 : 2];
      }
      final host = id == myId ? isHost.value : _rosterMember(id)?.host;
      return GameConfig.teamColors[host ?? false ? 1 : 2];
    }
    if (teamsAhead) {
      final team = id == myId ? teamPick : _rosterMember(id)?.team ?? 0;
      return GameConfig.teamColors[team.clamp(0, 2)];
    }
    if (!mode.value.withOthers) {
      final paint = id == myId ? _myPaint : null;
      return paint ?? GameConfig.colorOf(style);
    }
    final seats = {myId, for (final member in roster.value) member.id}.toList()
      ..sort();
    return GameConfig.playerColor(max(0, seats.indexOf(id)));
  }

  Color _colorFor(String id) {
    final activeRound = round;
    // Red against blue, and every defense: the hull tells friend from foe.
    if (activeRound != null && (activeRound.teamMode || activeRound.defense)) {
      final team = activeRound.teamOf(id);
      if (team > 0) {
        return GameConfig.teamColors[team];
      }
    }
    if (activeRound != null && activeRound.distinctColors) {
      final seat = activeRound.participants.indexOf(id);
      if (seat >= 0) {
        return GameConfig.playerColor(seat);
      }
    }
    final paint = id == myId ? _myPaint : null;
    return paint ?? GameConfig.colorOf(_styleFor(id));
  }

  /// The supporter paint in use, as long as the account owns the pack.
  Color? get _myPaint => switch (supporterPaint.value) {
    // A round with others shows the same look on every screen, and they
    // only know the style on the wire.
    final index? when owns(Product.commander) && !mode.value.withOthers =>
      GameConfig.supporterColors[index],
    _ => null,
  };

  /// Takes the supporter paint at [index], or back to the usual schemes
  /// with null. Without the pack only the way back works.
  void chooseSupporterPaint(int? index) {
    if (index != null &&
        (!owns(Product.commander) ||
            index < 0 ||
            index >= GameConfig.supporterColors.length)) {
      return;
    }
    supporterPaint.value = index;
    unawaited(_saveSupporterPaint(index));
  }

  Future<void> _loadSupporterPaint() async {
    if (shop == null) {
      return;
    }
    try {
      final index = await SharedPreferencesAsync().getInt(TankGame._paintKey);
      if (index != null &&
          index >= 0 &&
          index < GameConfig.supporterColors.length) {
        supporterPaint.value = index;
      }
    } on Object {
      // The usual paints then.
    }
  }

  Future<void> _saveSupporterPaint(int? index) async {
    try {
      final store = SharedPreferencesAsync();
      await (index == null
          ? store.remove(TankGame._paintKey)
          : store.setInt(TankGame._paintKey, index));
    } on Object {
      // Only forgotten at the next start.
    }
  }

  void _pushOwned() => unawaited(pushPresence());

  LobbyPresence? _rosterMember(String id) {
    for (final member in roster.value) {
      if (member.id == id) {
        return member;
      }
    }
    return null;
  }

  int _styleFor(String id) {
    if (_replayPlayer?.replay.styles[id] case final style?) {
      return style;
    }
    if (id == myId) {
      return myColorIndex;
    }
    final activeRound = round;
    if (activeRound != null && activeRound.isEnemy(id)) {
      return activeRound.enemyStyle(id);
    }
    if (activeRound != null && activeRound.isAlly(id)) {
      return activeRound.allyStyle(id);
    }
    return activeRound?.bots[id] ?? _rosterMember(id)?.colorIndex ?? 0;
  }

  String _nameFor(String id) {
    if (_replayPlayer?.replay.names[id] case final name?) {
      return name;
    }
    if (id == myId) {
      return myName;
    }
    if (id.startsWith('inf-')) {
      final team = int.tryParse(id.substring(4)) ?? 0;
      return '${tr('Infanterie', 'Infantry')} ${GameConfig.teamNames[team.clamp(0, 2)]}'
          .trim();
    }
    final activeRound = round;
    if (activeRound != null && activeRound.isBot(id)) {
      return activeRound.botName(id);
    }
    return _rosterMember(id)?.name ?? tr('Panzer', 'Tank');
  }

  String _nameOf(String id) =>
      id == myId ? myName : remoteTanks[id]?.playerName ?? _nameFor(id);

  bool isTeammate(String id) => id != myId && sameTeam(myId, id);

  /// True for two different tanks of the same team, never in a free for all.
  bool sameTeam(String a, String b) {
    final activeRound = round;
    if (activeRound == null || a == b) {
      return false;
    }
    final team = activeRound.teamOf(a);
    return team > 0 && team == activeRound.teamOf(b);
  }

  /// Closes the waiting room: as host for everybody, as guest just for you.
  /// The host closed it on purpose, so a closed screen would only be in the
  /// way: they go straight on to choosing the next mode.
  Future<void> closeRoom() async {
    if (phase.value == GamePhase.closed) {
      return;
    }
    final host = isHost.value;
    _enterClosed(
      host
          ? null
          : tr(
              'Du hast den Warteraum verlassen.',
              'You left the waiting room.',
            ),
    );
    if (!host) {
      await net.dispose();
      return;
    }
    await net.closeRoom();
    await backToStart();
  }

  void _onClose(String id) {
    final sender = _rosterMember(id);
    if (sender == null || !sender.host || phase.value == GamePhase.closed) {
      return;
    }
    // Anybody can claim to be host in their own presence. Once the server
    // ranked the room only its host closes it. Before, while the owner is
    // in the room only the owner closes it, and an id two presences claim
    // is somebody posing as another.
    final rightful = rightfulHost;
    final owners = roster.value.where((m) => m.owner).toList();
    if (rightful != null
        ? rightful != id
        : net.duplicateIds.contains(id) ||
              owners.length > 1 ||
              (owners.length == 1 && owners.single.id != id)) {
      return;
    }
    // A host that closes the room leaves its channel right after. Anybody
    // can send a close in the host's name, but not take the host's
    // presence away: the room only closes once the host is really gone.
    if (!net.isLocalPeer(id) && !_closeConfirmed(id)) {
      return;
    }
    _closedByHost();
  }

  void _closedByHost() {
    if (phase.value == GamePhase.closed) {
      return;
    }
    _enterClosed(
      tr(
        'Der Gastgeber hat den Warteraum geschlossen.',
        'The host closed the waiting room.',
      ),
    );
    fireAndForget(net.dispose(), 'Leaving the room');
  }

  /// Nobody started a round or came and went for a long time: leave the
  /// room, so forgotten tabs do not keep it open forever.
  @visibleForTesting
  void closeWhenIdle({DateTime? now}) {
    if (phase.value != GamePhase.lobby || dozing) {
      return;
    }
    final idle = (now ?? clock.now()).difference(_lastActivity);
    if (idle < GameConfig.lobbyIdleTimeout) {
      return;
    }
    if (beforeWaitingRoom) {
      // No waiting room on screen to close: leave the room quietly and
      // join it again with the next step.
      dozing = true;
      roster.value = const [];
      fireAndForget(net.dispose(), 'Leaving the room');
      return;
    }
    _enterClosed(
      tr(
        'Der Warteraum wurde nach '
            '${GameConfig.lobbyIdleTimeout.inMinutes} Minuten ohne Aktivität '
            'geschlossen.',
        'The waiting room was closed after '
            '${GameConfig.lobbyIdleTimeout.inMinutes} minutes without '
            'activity.',
      ),
    );
    fireAndForget(net.dispose(), 'Leaving the room');
  }

  /// Whether the player still looks at the welcome page or, as host, at
  /// the start page: the room is joined, but no waiting room is shown.
  bool get beforeWaitingRoom =>
      !welcomed.value || (choosingMode.value && isHost.value);

  /// Moving on to the waiting room counts as activity and joins the room
  /// again after dozing.
  void _wake() {
    if (beforeWaitingRoom) {
      return;
    }
    // Always, not only after dozing: a start page left in a background tab
    // runs no frames, so it never dozed, and its old time closed the
    // waiting room the moment it opened.
    _lastActivity = clock.now();
    if (!dozing) {
      return;
    }
    dozing = false;
    fireAndForget(net.connect(_presencePayload()), 'Joining the room');
  }

  void _enterClosed(String? reason) {
    leaveQueue();
    _dropSlot();
    _clearWorld();
    round = null;
    GameConfig.swapSides = false;
    myTeam = 0;
    roster.value = const [];
    closedReason.value = reason;
    canRejoin.value = false;
    _setPhase(GamePhase.closed);
  }

  /// Leaves this room for good, before the apps swap in a game for another
  /// one: the channels close, timers stop and nothing writes anymore.
  Future<void> leave() async {
    if (_saveTimer?.isActive ?? false) {
      // A name typed just now still goes out.
      _saveTimer!.cancel();
      try {
        await profiles.save(name: myName, style: myColorIndex);
      } on Object {
        // Leaving the room matters more.
      }
    }
    _noticeTimer?.cancel();
    leaveQueue();
    _dropSlot();
    pauseEngine();
    L10n.lang.removeListener(_saveLanguage);
    accounts.dispose();
    await directory.dispose();
    await net.dispose();
  }

  /// Back into the room the player left mid-round, as a guest in its
  /// waiting room until the others' round is over.
  Future<void> rejoinRoom() async {
    if (phase.value != GamePhase.closed || !canRejoin.value) {
      return;
    }
    canRejoin.value = false;
    leaveQueue();
    closedReason.value = null;
    _setHost(false);
    _lastActivity = clock.now();
    _setPhase(GamePhase.lobby);
    await net.connect(_presencePayload());
  }

  /// Leaves the closed screen for the start page of a new room, hosted by
  /// this player.
  Future<void> backToStart() async {
    if (phase.value != GamePhase.closed) {
      return;
    }
    leaveQueue();
    if (openFreshRoom()) {
      return;
    }
    // No address bar to start over from: meet in the same room again.
    _setHost(true);
    choosingMode.value = true;
    _lastActivity = clock.now();
    closedReason.value = null;
    _setPhase(GamePhase.lobby);
    await net.connect(_presencePayload());
  }

  void _onRosterChanged(List<LobbyPresence> all) {
    final members = _admitted(all);
    if (phase.value != GamePhase.closed &&
        all.any((member) => member.id == myId) &&
        !members.any((member) => member.id == myId)) {
      _enterClosed(
        tr(
          'Der Raum ist voll: höchstens ${GameConfig.maxPilots} Piloten.',
          'The room is full: ${GameConfig.maxPilots} pilots at most.',
        ),
      );
      fireAndForget(net.dispose(), 'Leaving the room');
      return;
    }
    final before = {for (final member in roster.value) member.id};
    final after = {for (final member in members) member.id};
    if (before.length != after.length || !before.containsAll(after)) {
      _lastActivity = clock.now();
    }
    roster.value = members;
    _adoptHostMode(members);
    _watchSlot();
  }

  /// A guest's waiting room shows the way to play the host picked, not the
  /// one the guest came with: the round brings the host's mode anyway.
  void _adoptHostMode(List<LobbyPresence> members) {
    if (isHost.value || phase.value != GamePhase.lobby) {
      return;
    }
    for (final member in members) {
      if (!member.host || member.id == myId) {
        continue;
      }
      final level = BotLevel.values.asNameMap()[member.level];
      final map = member.map;
      hostSettings.value = level == null
          ? null
          : (
              level: level,
              map: map != null && map >= 0 && map < MapTheme.all.length
                  ? map
                  : null,
              teams: member.teams,
            );
      final picked = GameMode.values.asNameMap()[member.mode];
      // Guests always play together, a solo host is not waiting for them.
      if (picked != null && picked != GameMode.solo) {
        mode.value = picked;
      }
      return;
    }
  }

  /// The newest content every pilot in the room knows (see
  /// [GameConfig.contentLevel]); this game's own alone in a room by itself.
  int get roomContent => roster.value
      .where((member) => member.id != myId)
      .fold(GameConfig.contentLevel, (low, member) => min(low, member.content));

  /// Pilots in the room that Realtime carries: the second player on this
  /// device talks to this game directly and costs nothing.
  int get _pilotsOnline => net.isNearby
      // A room of people close by sends nothing over Realtime at all.
      ? 1
      : roster.value.where((member) => !net.isLocalPeer(member.id)).length;

  /// A phone steers somebody's tank in this room, this game's included.
  ///
  /// Only phones that reach their screen over Realtime count: those next
  /// to it talk to it directly, and a room of people close by costs
  /// nothing either way.
  bool get roomHasPhone =>
      !net.isNearby &&
      ((padSteered.value && !padNearby.value) ||
          roster.value.any((member) => member.pad));

  /// Realtime messages a second this room costs. With a phone in it there
  /// are no CPU tanks, except in defense, where the enemies are CPU tanks.
  int get _roomLoad => GameConfig.roomLoad(
    _pilotsOnline,
    cpu: !roomHasPhone || mode.value == GameMode.defense,
    flag: mode.value == GameMode.flag,
    defense: mode.value == GameMode.defense,
  );

  void _onPadSteered() {
    unawaited(pushPresence());
    _watchSlot();
  }

  /// With somebody else in the room messages flow, and the room needs a
  /// slot of the project's Realtime budget. Everybody in it keeps the slot
  /// fresh, and claims again at once when the room's load changes.
  void _watchSlot() {
    // The second player on this device costs nothing: only people on other
    // devices make the room take a slot.
    final shared = _pilotsOnline > 1 && phase.value != GamePhase.closed;
    if (!shared) {
      // Alone again, for now: no refresh, but a room that held its slot
      // keeps counting as one when the others come back.
      _slotTimer?.cancel();
      _slotTimer = null;
      _claimedLoad = null;
      return;
    }
    if (_slotTimer != null && _claimedLoad == _roomLoad) {
      return;
    }
    _slotTimer ??= async.Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(_claimSlot()),
    );
    unawaited(_claimSlot());
  }

  /// Claims the room's slot again at once, as the pairing does before the
  /// phones claim theirs. Nothing while the pilot is alone.
  Future<void> refreshRoomSlot() async {
    if (_pilotsOnline > 1 && phase.value != GamePhase.closed) {
      await _claimSlot();
    }
  }

  void _dropSlot() {
    _slotTimer?.cancel();
    _slotTimer = null;
    _slotHeld = false;
    _claimedLoad = null;
  }

  Future<void> _claimSlot() async {
    final load = _roomLoad;
    _claimedLoad = load;
    final ok = await slots.claim(net.room, load);
    if (_slotTimer == null) {
      return;
    }
    if (ok) {
      _slotHeld = true;
      return;
    }
    // The budget has no room for this one. Who just came in leaves again;
    // the room's owner stays and waits, and a room that already played
    // keeps playing.
    if (_slotHeld || net.isHost || phase.value == GamePhase.closed) {
      return;
    }
    // Out of the channel while waiting: a pilot in the room costs messages
    // even before playing. The line itself runs over the database.
    _enterClosed(
      tr(
        'Alle Räume sind gerade belegt. Du stehst in der Warteschlange und '
            'kommst von selbst in den Raum, sobald du dran bist.',
        'All rooms are taken right now. You are in the queue and join the '
            'room by yourself as soon as it is your turn.',
      ),
    );
    final leaving = net.dispose();
    fireAndForget(leaving, 'Leaving the room');
    _enterQueue(load, leaving);
  }

  /// [leaving] is the old channel going down: a turn that comes at once
  /// must not connect before it is gone, or its removal takes the new
  /// channel with it.
  void _enterQueue(int load, Future<void> leaving) {
    _queueLoad = load;
    _queueLeaving = leaving;
    queueSpot.value = QueueSpot.unknown;
    _queueTimer?.cancel();
    _queueTimer = async.Timer.periodic(
      TankGame.queuePoll,
      (_) => unawaited(_pollQueue()),
    );
    unawaited(_pollQueue());
  }

  Future<void> _pollQueue() async {
    final load = _queueLoad;
    if (load == null) {
      return;
    }
    final spot = await slots.queue(net.room, load);
    if (_queueLoad == null) {
      return;
    }
    if (identical(spot, QueueSpot.unanswered) &&
        ++_queueMisses < TankGame.queueMissesBeforeIn) {
      // One missing answer is no turn: going in now would only be turned
      // away again by the next claim.
      return;
    }
    if (spot != null && !identical(spot, QueueSpot.unanswered)) {
      _queueMisses = 0;
      queueSpot.value = spot;
      return;
    }
    // Our turn: the slot is held for the room, back in we go.
    final leaving = _queueLeaving;
    _stopQueue();
    if (leaving != null) {
      await leaving.catchError((Object _) {});
    }
    if (phase.value != GamePhase.closed) {
      return;
    }
    closedReason.value = null;
    _setPhase(GamePhase.lobby);
    fireAndForget(net.connect(_presencePayload()), 'Joining after the queue');
  }

  void _stopQueue() {
    _queueTimer?.cancel();
    _queueTimer = null;
    _queueLoad = null;
    _queueLeaving = null;
    _queueMisses = 0;
    queueSpot.value = null;
  }

  /// Gives up the place in line.
  void leaveQueue() {
    if (_queueLoad == null) {
      return;
    }
    _stopQueue();
    fireAndForget(slots.leaveQueue(), 'Leaving the queue');
  }

  /// Whether the host [id] that sent a close has left the room, else checks
  /// again a few times and closes once it has.
  bool _closeConfirmed(String id, {int attempt = 0}) {
    if (_rosterMember(id) == null) {
      return true;
    }
    if (attempt < TankGame.closeChecks) {
      Future<void>.delayed(TankGame.closeCheckGap, () {
        if (_closeConfirmed(id, attempt: attempt + 1)) {
          _closedByHost();
        }
      });
    }
    return false;
  }
}
