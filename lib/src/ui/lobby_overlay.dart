import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:horizont/horizont.dart';

import '../db/room_slots.dart';
import '../db/server_status.dart';
import '../tv/seats.dart';

import '../game/game_config.dart';
import '../game/bot_level.dart';
import '../game/game_mode.dart';
import '../game/map_theme.dart';
import '../game/tank_game.dart';
import '../game/weather.dart';
import '../store/product.dart';
import '../net/payloads/lobby_presence.dart';
import '../game/components/tank_painter.dart';
import 'theme.dart';
import 'launch_view.dart';
import 'start_page.dart';
import 'welcome_view.dart';
import 'account_page.dart';
import 'widgets/choice_row.dart';
import 'widgets/fit_or_scroll.dart';
import 'widgets/game_dialog.dart';
import 'widgets/mute_button.dart';
import 'widgets/panel.dart';
import 'widgets/player_list.dart';
import 'widgets/replay_archive_dialog.dart';
import 'widgets/room_invite.dart';
import 'widgets/rooms_busy_notice.dart';
import 'widgets/server_notice.dart';
import 'widgets/tablet_scale.dart';
import 'widgets/tank_choice.dart';
import '../l10n/l10n.dart';
import '../tv/tv_input.dart';

class LobbyOverlay extends StatefulWidget {
  const LobbyOverlay({required this.game, super.key});

  final TankGame game;

  @override
  State<LobbyOverlay> createState() => _LobbyOverlayState();
}

class _LobbyOverlayState extends State<LobbyOverlay> {
  late int _colorIndex;
  late int _teamPick = widget.game.teamPick;
  bool _closeArmed = false;
  Timer? _closeTimer;

  @override
  void initState() {
    super.initState();
    _colorIndex = widget.game.myColorIndex;
    widget.game.pilotVersion.addListener(_reloadPilot);
  }

  /// Another account was signed in: show its look.
  void _reloadPilot() {
    setState(() => _colorIndex = widget.game.myColorIndex);
  }

  @override
  void dispose() {
    widget.game.pilotVersion.removeListener(_reloadPilot);
    _closeTimer?.cancel();
    super.dispose();
  }

  void _pick({int? type, int? color}) {
    final progress = widget.game.progress;
    if (color != null && !progress.unlocked(color)) {
      return;
    }
    if (type != null && !progress.vehicleUnlocked(TankType.values[type])) {
      return;
    }
    if (color != null) {
      widget.game.chooseSupporterPaint(null);
    }
    setState(() {
      _colorIndex = GameConfig.styleOf(
        type ?? GameConfig.typeOf(_colorIndex).index,
        color ?? _colorIndex % GameConfig.tankColors.length,
      );
    });
    _apply();
  }

  void _apply() {
    widget.game.setPilot(name: widget.game.myName, colorIndex: _colorIndex);
  }

  /// Title, what the round is about and the sound switch.
  Widget _header(
    BuildContext context,
    String title, {
    List<Widget> extra = const [],
  }) {
    final game = widget.game;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  title,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
              ),
            ),
            ...extra,
            AccountButton(game: game),
            const MuteButton(),
          ],
        ),
        const SizedBox(height: 4),
        ValueListenableBuilder<GameMode>(
          valueListenable: game.mode,
          builder: (context, mode, _) => Text(switch (mode) {
            GameMode.solo => tr(
              'Allein: Du gegen CPU-Panzer.',
              'Alone: You against CPU tanks.',
            ),
            GameMode.multi => tr(
              'Mit anderen: Der letzte Panzer im Feld gewinnt.',
              'With others: The last tank in the field wins.',
            ),
            GameMode.defense when game.duelNext.value => tr(
              'Duell: Rot gegen Blau, ein Stützpunkt an jedem Ende der '
                  'Straße. Eure Wellen rollen zum anderen, wessen Stützpunkt '
                  'zuerst fällt, verliert.',
              'Duel: red against blue, a base at either end of the road. '
                  'Your waves roll to the other one, whose base falls first '
                  'loses.',
            ),
            GameMode.defense => tr(
              'Verteidigung: Haltet den Stützpunkt gegen alle Wellen.',
              'Defense: Hold the base against all waves.',
            ),
            GameMode.flag => tr(
              'Fahnenraub: Holt die Fahne der anderen und bringt sie zum '
                  'eigenen Stützpunkt. ${GameConfig.flagCaptures} Eroberungen '
                  'gewinnen.',
              'Capture the flag: Steal the other side\'s flag and bring it '
                  'to your base. ${GameConfig.flagCaptures} captures win.',
            ),
          }, style: GameType.callout.copyWith(color: GameColors.textMuted)),
        ),
      ],
    );
  }

  /// Difficulty, CPU tanks and teams. Host only.
  Widget _battleSection(BuildContext context, {bool party = true}) {
    final game = widget.game;
    return _Section(
      icon: HorizontSymbols.tune,
      title: tr('Einsatz', 'Mission'),
      child: ValueListenableBuilder<GameMode>(
        valueListenable: game.mode,
        builder: (context, mode, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label(context, tr('Schwierigkeit', 'Difficulty')),
            ValueListenableBuilder<BotLevel>(
              valueListenable: game.botLevel,
              builder: (context, level, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ChoiceRow<BotLevel>(
                    options: [
                      for (final option in BotLevel.values)
                        (option, option.label, null),
                    ],
                    selected: level,
                    onSelected: (v) => game.chooseLevel(v ?? level),
                  ),
                  const SizedBox(height: HzSpace.s8),
                  _hint(switch (level) {
                    BotLevel.easy => tr(
                      'Flaches Gelände, voller Tank und Munition ohne Ende. '
                          'CPU-Panzer zielen ungenau. EP zählen ×0,75.',
                      'Flat terrain, a full tank and endless ammunition. '
                          'CPU tanks aim poorly. XP count ×0.75.',
                    ),
                    BotLevel.normal => tr(
                      'Hügel bremsen bergauf. Munition und Treibstoff gehen '
                          'aus: Sammle Gems und Kanister oder halte an '
                          'Tankstelle und Munitionsdepot.',
                      'Hills slow you down uphill. Ammunition and fuel run '
                          'out: collect gems and fuel cans or stop at a fuel '
                          'station or ammo depot.',
                    ),
                    BotLevel.hard => tr(
                      'Steile Hügel, knapper Nachschub und treffsichere '
                          'CPU-Panzer. Dazu gibt es Luftschläge als Gem. '
                          'EP zählen ×1,5.',
                      'Steep hills, scarce supplies and sharp-shooting CPU '
                          'tanks. Air strikes come as gems. XP count ×1.5.',
                    ),
                  }),
                ],
              ),
            ),
            if (party) ..._partyChoices(context, mode),
          ],
        ),
      ),
    );
  }

  /// Who fights whom: CPU tanks to fill up, free for all or teams, their
  /// size and the side the host takes. In the setup these stand with the
  /// question "with whom", on the television with the mission.
  List<Widget> _partyChoices(BuildContext context, GameMode mode) {
    final game = widget.game;
    return [
      if (mode == GameMode.multi) ...[
        const SizedBox(height: HzSpace.s16),
        _label(context, tr('CPU-Panzer', 'CPU tanks')),
        ValueListenableBuilder<bool>(
          valueListenable: game.fillWithBots,
          builder: (context, fill, _) => ChoiceRow<bool>(
            options: [
              (false, tr('Nur Menschen', 'Humans only'), null),
              (true, tr('Mit CPU auffüllen', 'Fill with CPU'), null),
            ],
            selected: fill,
            onSelected: (v) => game.fillWithBots.value = v ?? false,
          ),
        ),
        ListenableBuilder(
          listenable: Listenable.merge([game.roster, game.padSteered]),
          builder: (context, _) => game.roomHasPhone
              ? Padding(
                  padding: const EdgeInsets.only(top: HzSpace.s8),
                  child: Text(
                    tr(
                      'Mit Handy-Controller im Raum ohne CPU-Panzer, '
                          'damit der Server beides trägt.',
                      'With a phone controller in the room there are no '
                          'CPU tanks, so the server carries both.',
                    ),
                    style: GameType.caption,
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
      if (mode == GameMode.flag) ...[
        if (game.partner != null) ...[
          const SizedBox(height: HzSpace.s16),
          _label(context, tr('Zu zweit', 'Two players')),
          ValueListenableBuilder<bool>(
            valueListenable: game.duoTogether,
            builder: (context, together, _) => ChoiceRow<bool>(
              options: [
                (true, tr('Zusammen', 'Together'), null),
                (false, tr('Gegeneinander', 'Against each other'), null),
              ],
              selected: together,
              onSelected: (v) => game.duoTogether.value = v ?? together,
            ),
          ),
        ],
        const SizedBox(height: HzSpace.s16),
        _label(context, tr('Teamgröße', 'Team size')),
        _teamSizeRow(GameConfig.flagFillTo ~/ 2),
        const SizedBox(height: HzSpace.s16),
        _label(context, tr('Deine Seite', 'Your side')),
        _teamPickRow(),
        const SizedBox(height: HzSpace.s8),
        _hint(
          tr(
            'CPU-Panzer füllen beide Seiten auf die Teamgröße auf. '
                'Zerstörte Panzer kehren nach '
                '${GameConfig.respawnSeconds.round()} s am Stützpunkt '
                'zurück.',
            'CPU tanks fill both sides up to the team size. Destroyed '
                'tanks return to their base after '
                '${GameConfig.respawnSeconds.round()} s.',
          ),
        ),
      ] else if (mode != GameMode.defense) ...[
        const SizedBox(height: HzSpace.s16),
        _label(context, tr('Aufstellung', 'Sides')),
        _teamChoice(),
      ],
    ];
  }

  /// Who fights whom in the setup, in a frame of its own below the
  /// answers: CPU tanks, free for all or teams, their size and the own
  /// side. Wide, the groups stand in one row and wrap; on a phone they are
  /// a list with a hairline between them.
  Widget _partyCard() {
    final game = widget.game;
    return ListenableBuilder(
      listenable: Listenable.merge([
        game.mode,
        game.teamMode,
        game.fillWithBots,
        game.roster,
        game.padSteered,
      ]),
      builder: (context, _) {
        final mode = game.mode.value;
        final flag = mode == GameMode.flag;
        final teams = flag || game.teamMode.value;
        final groups = <(String, Widget)>[
          if (mode == GameMode.multi)
            (
              tr('CPU-Panzer', 'CPU tanks'),
              ChoiceRow<bool>(
                options: [
                  (false, tr('Nur Menschen', 'Humans only'), null),
                  (true, tr('Mit CPU auffüllen', 'Fill with CPU'), null),
                ],
                selected: game.fillWithBots.value,
                onSelected: (v) => game.fillWithBots.value = v ?? false,
              ),
            ),
          if (flag && game.partner != null)
            (
              tr('Zu zweit', 'Two players'),
              ValueListenableBuilder<bool>(
                valueListenable: game.duoTogether,
                builder: (context, together, _) => ChoiceRow<bool>(
                  options: [
                    (true, tr('Zusammen', 'Together'), null),
                    (false, tr('Gegeneinander', 'Against each other'), null),
                  ],
                  selected: together,
                  onSelected: (v) => game.duoTogether.value = v ?? together,
                ),
              ),
            ),
          if (!flag && mode != GameMode.defense)
            (
              tr('Aufstellung', 'Sides'),
              ChoiceRow<bool>(
                options: [
                  (false, tr('Alle gegen alle', 'Free for all'), null),
                  (true, 'Teams', null),
                ],
                selected: game.teamMode.value,
                onSelected: (v) => game.teamMode.value = v ?? false,
              ),
            ),
          // The size is what CPU tanks fill the sides up to: among people
          // only, the room decides it.
          if (teams &&
              mode != GameMode.defense &&
              !(mode == GameMode.multi && !game.fillWithBots.value))
            (
              tr('Teamgröße', 'Team size'),
              _teamSizeRow(
                (flag ? GameConfig.flagFillTo : GameConfig.fillTo) ~/ 2,
              ),
            ),
          if (teams && mode != GameMode.defense)
            (tr('Deine Seite', 'Your side'), _teamPickRow()),
        ];
        if (groups.isEmpty) {
          // Defense has no sides to set: without a word the step would
          // look as if the team settings were missing.
          if (mode != GameMode.defense) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: HzSpace.s12),
            child: Text(
              tr(
                'In der Verteidigung kämpft ihr alle als ein Trupp gegen '
                    'die Wellen. Teams gibt es hier nicht.',
                'In defense you all fight as one squad against the waves. '
                    'There are no teams here.',
              ),
              style: GameType.caption,
            ),
          );
        }
        final hints = [
          if (mode == GameMode.multi && game.roomHasPhone)
            tr(
              'Mit Handy-Controller im Raum ohne CPU-Panzer, damit der '
                  'Server beides trägt.',
              'With a phone controller in the room there are no CPU '
                  'tanks, so the server carries both.',
            ),
          if (flag)
            tr(
              'CPU-Panzer füllen beide Seiten auf die Teamgröße auf. '
                  'Zerstörte Panzer kehren nach '
                  '${GameConfig.respawnSeconds.round()} s am Stützpunkt '
                  'zurück.',
              'CPU tanks fill both sides up to the team size. Destroyed '
                  'tanks return to their base after '
                  '${GameConfig.respawnSeconds.round()} s.',
            )
          else if (teams)
            tr(
              'Auto teilt nach Fahrzeug: Neulinge spielen mit Erfahrenen.',
              'Auto splits by vehicle: new players team up with veterans.',
            ),
        ];
        Widget group((String, Widget) g) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [_label(context, g.$1), g.$2],
        );
        return Padding(
          padding: const EdgeInsets.only(top: HzSpace.s16),
          child: Material(
            color: GameColors.sunken,
            shape: GameShapes.card(),
            child: Padding(
              padding: const EdgeInsets.all(HzSpace.s16),
              child: LayoutBuilder(
                builder: (context, box) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (box.maxWidth < _tilesBeside)
                      for (final (i, g) in groups.indexed) ...[
                        if (i > 0)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: HzSpace.s12,
                            ),
                            child: Divider(height: 1, color: GameColors.line),
                          ),
                        group(g),
                      ]
                    else
                      Wrap(
                        spacing: HzSpace.s32,
                        runSpacing: HzSpace.s16,
                        children: [for (final g in groups) group(g)],
                      ),
                    for (final hint in hints) ...[
                      const SizedBox(height: HzSpace.s12),
                      Text(hint, style: GameType.caption),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Free for all or red against blue, and the side the host takes.
  Widget _teamChoice() {
    final game = widget.game;
    return ValueListenableBuilder<bool>(
      valueListenable: game.teamMode,
      builder: (context, teams, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ChoiceRow<bool>(
            options: [
              (false, tr('Alle gegen alle', 'Free for all'), null),
              (true, 'Teams', null),
            ],
            selected: teams,
            onSelected: (v) => game.teamMode.value = v ?? false,
          ),
          if (teams) ...[
            // The size is what CPU tanks fill the sides up to: among
            // people only, the room decides it.
            ListenableBuilder(
              listenable: Listenable.merge([game.mode, game.fillWithBots]),
              builder: (context, _) =>
                  game.mode.value == GameMode.multi && !game.fillWithBots.value
                  ? const SizedBox.shrink()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: HzSpace.s16),
                        _label(context, tr('Teamgröße', 'Team size')),
                        _teamSizeRow(GameConfig.fillTo ~/ 2),
                      ],
                    ),
            ),
            const SizedBox(height: HzSpace.s16),
            _label(context, tr('Deine Seite', 'Your side')),
            _teamPickRow(),
            const SizedBox(height: HzSpace.s8),
            _hint(
              tr(
                'Auto teilt nach Fahrzeug: Neulinge spielen mit Erfahrenen.',
                'Auto splits by vehicle: new players team up with veterans.',
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// How many tanks a side holds, people and CPU tanks together; [usual]
  /// is what the game takes while the host picked nothing.
  Widget _teamSizeRow(int usual) {
    final game = widget.game;
    return ValueListenableBuilder<int?>(
      valueListenable: game.teamSize,
      builder: (context, size, _) => ChoiceRow<int>(
        options: [
          for (final n in GameConfig.teamSizes)
            (n, tr('$n gegen $n', '$n against $n'), null),
        ],
        selected: size ?? usual,
        onSelected: (v) => game.teamSize.value = v,
      ),
    );
  }

  /// The side the host wants to play on, AUTO to be spread by vehicle.
  Widget _teamPickRow() {
    return ChoiceRow<int>(
      options: [
        (0, 'Auto', null),
        (1, tr('Rot', 'Red'), GameConfig.teamColors[1]),
        (2, tr('Blau', 'Blue'), GameConfig.teamColors[2]),
      ],
      selected: _teamPick,
      onSelected: (v) {
        setState(() => _teamPick = v ?? 0);
        widget.game.setTeamPick(_teamPick);
      },
    );
  }

  /// The paints of the supporter pack: for an owner to pick, for anybody
  /// who could buy it to see, for nobody else.
  List<Widget> _supporterSwatches() {
    final game = widget.game;
    final owned = game.owns(Product.commander);
    if (!owned && game.shop?.open.value != true) {
      return const [];
    }
    return [
      for (var i = 0; i < GameConfig.supporterColors.length; i++)
        Tooltip(
          message: owned
              ? GameConfig.supporterColorName(i)
              : '${GameConfig.supporterColorName(i)}: '
                    '${tr('im Unterstützer-Paket', 'in the supporter pack')}',
          child: ColorSwatchButton(
            color: GameConfig.supporterColors[i],
            selected: game.supporterPaint.value == i,
            locked: !owned,
            onTap: () {
              game.chooseSupporterPaint(i);
              setState(() {});
            },
          ),
        ),
    ];
  }

  /// Opening weather and light, with the commander pack. The whole room
  /// plays it, whatever anybody else owns.
  List<Widget> _skyChoice() {
    final game = widget.game;
    return [
      const SizedBox(height: HzSpace.s12),
      Text(tr('Wetter zum Start', 'Opening weather'), style: GameType.kennung),
      const SizedBox(height: HzSpace.s4),
      ValueListenableBuilder<SkyWish>(
        valueListenable: game.skyWish,
        builder: (context, wish, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ChoiceRow<Sky>(
              allowNone: true,
              balance: true,
              options: [
                (Sky.clear, tr('Klar', 'Clear'), null),
                (Sky.precipitation, tr('Niederschlag', 'Rain, snow'), null),
                (Sky.fog, tr('Nebel', 'Fog'), null),
              ],
              selected: wish.sky,
              onSelected: (v) =>
                  game.skyWish.value = SkyWish(sky: v, night: wish.night),
            ),
            const SizedBox(height: HzSpace.s8),
            ChoiceRow<bool>(
              allowNone: true,
              balance: true,
              options: [
                (false, tr('Tag', 'Day'), null),
                (true, tr('Nacht', 'Night'), null),
              ],
              selected: wish.night,
              onSelected: (v) =>
                  game.skyWish.value = SkyWish(sky: wish.sky, night: v),
            ),
          ],
        ),
      ),
    ];
  }

  /// The ground. Host only.
  Widget _fieldSection(BuildContext context) {
    final game = widget.game;
    return _Section(
      icon: HorizontSymbols.landscape,
      title: tr('Gelände', 'Terrain'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ValueListenableBuilder<int?>(
            valueListenable: game.mapChoice,
            builder: (context, choice, _) => ChoiceRow<int>(
              allowNone: true,
              balance: true,
              options: [
                for (var i = 0; i < MapTheme.all.length; i++)
                  (i, MapTheme.all[i].name, null),
              ],
              selected: choice,
              onSelected: (v) => game.mapChoice.value = v,
            ),
          ),
          const SizedBox(height: HzSpace.s8),
          _hint(
            tr(
              'Ohne Auswahl zufällig. Wetter und Tageszeit wechseln von '
                  'selbst.',
              'Random without a choice. Weather and time of day change by '
                  'themselves.',
            ),
          ),
          if (game.shop?.owned case final owned?)
            ValueListenableBuilder(
              valueListenable: owned,
              builder: (context, _, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: game.owns(Product.commander)
                    ? _skyChoice()
                    : const [],
              ),
            ),
        ],
      ),
    );
  }

  /// The vehicles the player may drive, and the next one to earn. The
  /// rest stays out of sight until it comes closer.
  List<TankType> _offeredVehicles() {
    final unlocked = widget.game.progress.vehicleUnlocked;
    final all = StatBars.ordered(unlocked);
    return [...all.where(unlocked), ...all.where((t) => !unlocked(t)).take(1)];
  }

  /// Vehicle and paint: what every player sets.
  Widget _tankSection(BuildContext context, {bool titled = true}) {
    final game = widget.game;
    return _Section(
      icon: HorizontSymbols.shield,
      // In the setup the bar of steps names it already.
      title: titled ? tr('Dein Panzer', 'Your tank') : null,
      // Wide, the bars and the paint stand beside the vehicles instead of
      // stretching across the whole width below them.
      child: LayoutBuilder(
        builder: (context, box) {
          final bars = StatBars(type: GameConfig.typeOf(_colorIndex));
          final camo = ListenableBuilder(
            listenable: Listenable.merge([game.mode, game.teamMode]),
            // With others every tank drives in its own colour, in red
            // against blue in its team's.
            builder: (context, _) =>
                game.mode.value.withOthers || game.teamsAhead
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label(context, tr('Tarnung', 'Camouflage')),
                      ListenableBuilder(
                        listenable: Listenable.merge([
                          game.progress.rank,
                          game.supporterPaint,
                          ?game.shop?.owned,
                          ?game.shop?.open,
                        ]),
                        builder: (context, _) => _balanced(
                          children: [
                            for (
                              var i = 0;
                              i < GameConfig.tankColors.length;
                              i++
                            )
                              Tooltip(
                                message: game.progress.unlocked(i)
                                    ? GameConfig.colorName(i)
                                    : '${GameConfig.colorName(i)}: '
                                          '${tr('ab Stufe', 'from level')} '
                                          '${GameConfig.colorLevels[i]}',
                                child: ColorSwatchButton(
                                  color: GameConfig.tankColors[i],
                                  selected:
                                      game.supporterPaint.value == null &&
                                      i ==
                                          _colorIndex %
                                              GameConfig.tankColors.length,
                                  locked: !game.progress.unlocked(i),
                                  onTap: () => _pick(color: i),
                                ),
                              ),
                            ..._supporterSwatches(),
                          ],
                        ),
                      ),
                    ],
                  ),
          );
          final details = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bars,
              const SizedBox(height: HzSpace.s16),
              camo,
            ],
          );
          if (box.maxWidth < 640) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [_vehicles(), const SizedBox(height: 12), details],
            );
          }
          // An upright tablet: beside the bars the cards stayed small with
          // the lower half of the screen empty. They take the whole width,
          // the bars and the paint share the row below them.
          if (box.maxWidth < 900) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _vehicles(),
                const SizedBox(height: HzSpace.s16),
                // With others there is no paint to choose, and the bars
                // take the row alone.
                if (game.mode.value.withOthers || game.teamsAhead)
                  bars
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: bars),
                      const SizedBox(width: HzSpace.s32),
                      Expanded(child: camo),
                    ],
                  ),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: _vehicles()),
              const SizedBox(width: 24),
              Expanded(flex: 2, child: details),
            ],
          );
        },
      ),
    );
  }

  /// The vehicle cards, as many side by side as fit, growing into the free
  /// width up to a size where they still read as cards.
  Widget _vehicles() {
    final game = widget.game;
    return ListenableBuilder(
      listenable: Listenable.merge([
        game.roster,
        game.mode,
        game.teamMode,
        game.progress.rank,
      ]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final offered = _offeredVehicles();
          // A grid that follows the count: up to three side by side, and
          // as many on each row as the rows need. Four stand two by two,
          // five and six three over two or three, up to nine three by
          // three; never three and a single one below.
          final fit = (((box.maxWidth + 8) / 104).floor()).clamp(2, 3);
          final rows = (offered.length / fit).ceil();
          final columns = min(
            fit,
            max(2, (offered.length / max(1, rows)).ceil()),
          );
          // Phones keep the cards about as tall as ever, so the start
          // stays in reach below them.
          final width = min(
            (box.maxWidth - 8 * (columns - 1)) / columns,
            MediaQuery.sizeOf(context).shortestSide >= tabletShortSide
                ? TankChoice.maxWidth
                : 132.0,
          ).floorToDouble();
          // A last card alone on its row sits in the middle, not at the
          // left edge under the others. The full width, so the rows sit in
          // the middle of the box too: on phones, where the cards keep
          // their size, they stood at the left with a third left empty.
          return Center(
            // Exactly as wide as the columns, so the wrap cannot put one
            // more card on a row than the grid means to.
            child: SizedBox(
              width: columns * width + 8 * (columns - 1),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final type in offered)
                    TankChoice(
                      type: type,
                      width: width,
                      color: game.lobbyColorOf(game.myId, _colorIndex),
                      selected: type == GameConfig.typeOf(_colorIndex),
                      locked: !game.progress.vehicleUnlocked(type),
                      onTap: () => _pick(type: type.index),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Who is in the room, when playing with others.
  Widget _crewSection() {
    final game = widget.game;
    return _Section(
      // The list brings its own heading.
      child: ValueListenableBuilder<List<LobbyPresence>>(
        valueListenable: game.roster,
        builder: (context, roster, _) => PlayerList(
          members: roster,
          myId: game.myId,
          hostId: game.rightfulHost,
          colorOf: (member) => game.lobbyColorOf(member.id, member.colorIndex),
        ),
      ),
    );
  }

  /// Leave on the left and start on the right, both as wide, then watch
  /// and replay below. A replay that comes with the end of a round then
  /// leaves the start where it was, instead of pushing it down past the
  /// lower edge of a phone.
  ///
  /// In the setup [back] is the step before: alone there is no room to
  /// close, so the left button leads back instead.
  /// [reserve] keeps the unseen replay row in a menu that sits in the
  /// middle; the setup's bar is pinned to the lower edge, where the row
  /// would only be an empty band above the home indicator.
  Widget _actions({VoidCallback? back, bool reserve = true}) {
    final game = widget.game;
    return ValueListenableBuilder<List<LobbyPresence>>(
      valueListenable: game.roster,
      builder: (context, roster, _) {
        final live = game.liveMatch;
        final Widget leave;
        // Alone there is nobody to close the room for: just go back.
        if (back != null ||
            (game.mode.value == GameMode.solo && game.isHost.value)) {
          leave = OutlinedButton.icon(
            onPressed: back ?? game.changeMode,
            icon: const Icon(HorizontSymbols.arrowBack),
            label: _oneLine(tr('Zurück', 'Back')),
          );
        } else {
          leave = OutlinedButton.icon(
            onPressed: _confirmClose,
            // Less side padding than the theme, so the label keeps its full
            // size in half a phone width.
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: HzSpace.s12),
              foregroundColor: _closeArmed ? GameColors.critical : null,
              side: _closeArmed ? BorderSide(color: GameColors.critical) : null,
            ),
            icon: Icon(
              _closeArmed
                  ? HorizontSymbols.warningAmber
                  : HorizontSymbols.close,
            ),
            // Short enough for half a phone width at full size; the red
            // frame and the warning icon say that the second tap counts.
            label: _oneLine(switch ((_closeArmed, game.isHost.value)) {
              (true, true) => tr('Schließen', 'Close'),
              (true, false) => tr('Verlassen', 'Leave'),
              (false, true) => tr('Raum schließen', 'Close room'),
              (false, false) => tr('Raum verlassen', 'Leave room'),
            }),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: leave),
                const SizedBox(width: 12),
                Expanded(
                  child: _TvFirstFocus(
                    enabled: live == null && game.canStart,
                    builder: (focus) => FilledButton.icon(
                      focusNode: focus,
                      onPressed: live == null && game.canStart
                          ? () {
                              _apply();
                              game.startRound();
                            }
                          : null,
                      icon: const Icon(HorizontSymbols.flag),
                      label: _oneLine(
                        game.canStart
                            ? tr('Starten', 'Start')
                            : tr('Warte auf Gastgeber', 'Waiting for host'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            ValueListenableBuilder(
              valueListenable: game.lastReplay,
              // Without anything to watch the row keeps its room, unseen:
              // the menu sits in the middle and jumped up by half a row
              // when the first replay appeared.
              builder: (context, replay, _) =>
                  live == null && replay == null && !_archive && !reserve
                  ? const SizedBox.shrink()
                  : live == null && replay == null && !_archive
                  ? Visibility(
                      visible: false,
                      maintainSize: true,
                      maintainAnimation: true,
                      maintainState: true,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: OutlinedButton.icon(
                          onPressed: null,
                          icon: const Icon(HorizontSymbols.movie),
                          label: Text(
                            tr('Wiederholung ansehen', 'Watch replay'),
                          ),
                        ),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          if (live != null)
                            OutlinedButton.icon(
                              onPressed: game.spectateLiveMatch,
                              icon: const Icon(HorizontSymbols.visibility),
                              label: Text(
                                tr(
                                  'Laufendes Gefecht beobachten',
                                  'Watch the battle in progress',
                                ),
                              ),
                            ),
                          if (replay != null)
                            OutlinedButton.icon(
                              onPressed: game.watchReplay,
                              icon: const Icon(HorizontSymbols.movie),
                              label: Text(
                                tr('Wiederholung ansehen', 'Watch replay'),
                              ),
                            ),
                          if (_archive)
                            OutlinedButton.icon(
                              onPressed: () => showReplayArchive(context, game),
                              icon: const Icon(HorizontSymbols.inventory2),
                              label: Text(tr('Archiv', 'Archive')),
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  /// The commander's way into the archive, where this device can keep one.
  bool get _archive =>
      widget.game.replayStore != null && widget.game.owns(Product.commander);

  /// A button label on one line, shrinking where the half width is too
  /// narrow, so both buttons in the row stay as tall.
  Widget _oneLine(String text) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1));

  /// How to steer, behind the question mark in the heading, with the way
  /// into the briefing.
  void _showControls(BuildContext context) {
    final game = widget.game;
    final touch = game.touchMode.value;
    showGameDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog.adaptive(
        title: Text(tr('Steuerung', 'Controls')),
        content: Text(
          onTv
              ? tr(
                  'Controller: Linker Stick fährt, rechter Stick zielt, R2 '
                      'oder A feuert, L2 löst Waffen wie Granatwerfer, Mörser '
                      'und Drohne aus. X, Y und das Steuerkreuz setzen das '
                      'Inventar am linken Rand ein. In der Verteidigung baut '
                      'R1 ein Geschütz, L1 wechselt den Typ. '
                      '${_remoteControls()}',
                  'Controller: the left stick drives, the right stick aims, '
                      'R2 or A fires, L2 fires weapons such as grenade '
                      'launcher, mortar and drone. X, Y and the d-pad use the '
                      'inventory on the left edge. In defense, R1 builds a '
                      'gun and L1 switches the type. '
                      '${_remoteControls()}',
                )
              : touch
              ? tr(
                  'Linker Stick fährt: nach oben vorwärts, zur Seite lenken. '
                      'Rechter Stick richtet den Turm aus und feuert, sobald '
                      'du über den Ring schiebst. Kisten und Gems landen im '
                      'Inventar am linken Rand, ein Tipp setzt sie ein. '
                      'Waffen wie Granatwerfer, Mörser und Drohne löst du '
                      'danach mit dem runden Knopf über dem rechten Stick aus.',
                  'The left stick drives: up for forward, sideways to '
                      'steer. The right stick aims the turret and fires '
                      'as soon as you push past the ring. Crates and gems '
                      'land in the inventory on the left edge, a tap uses '
                      'them. Weapons such as grenade launcher, mortar and '
                      'drone are then fired with the round button above '
                      'the right stick.',
                )
              : tr(
                  'Fahren mit WASD oder Pfeiltasten, der Turm zielt auf die '
                      'Maus (oder Q und E), Feuer mit Leertaste oder '
                      'Linksklick. Kisten und Gems wandern ins Inventar am '
                      'linken Rand, du setzt sie mit 1 bis 6 oder einem Klick '
                      'ein. Waffen löst du danach mit F aus. In der '
                      'Verteidigung baut B ein Geschütz, V wechselt den Typ.',
                  'Drive with WASD or the arrow keys, the turret aims at '
                      'the mouse (or Q and E), fire with space or left '
                      'click. Crates and gems go to the inventory on the '
                      'left edge, use them with 1 to 6 or a click. '
                      'Weapons are then fired with F. In defense, B builds '
                      'a gun and V switches the type.',
                ),
        ),
        actions: [
          horizontDialogAction(
            dialog,
            label: tr('Einweisung', 'Briefing'),
            onPressed: () {
              Navigator.of(dialog).pop();
              game.showTutorial();
            },
          ),
          horizontDialogAction(
            dialog,
            label: 'OK',
            primary: true,
            onPressed: () => Navigator.of(dialog).pop(),
          ),
        ],
      ),
    );
  }

  /// The camouflage dabs in rows of even length: eight that do not fit in
  /// one row stand four and four, not seven and a lone one.
  Widget _balanced({required List<Widget> children}) => LayoutBuilder(
    builder: (context, box) {
      const step = 34.0 + 8;
      final fit = max(1, ((box.maxWidth + 8) / step).floor());
      final rows = (children.length / fit).ceil();
      final perRow = (children.length / max(1, rows)).ceil();
      return SizedBox(
        width: min(box.maxWidth, perRow * step - 8),
        child: Wrap(spacing: 8, runSpacing: 8, children: children),
      );
    },
  );

  Widget _label(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: HzSpace.s4, bottom: HzSpace.s8),
    child: SectionMark(text),
  );

  Widget _hint(String text) => Text(text, style: GameType.caption);

  /// Closing takes two clicks: the first one asks, the second one closes.
  void _confirmClose() {
    if (_closeArmed) {
      _closeTimer?.cancel();
      widget.game.closeRoom();
      return;
    }
    setState(() => _closeArmed = true);
    _closeTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() => _closeArmed = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // A guest stands in when the host leaves and hands back on return: the
    // whole lobby follows the role.
    return ValueListenableBuilder<bool>(
      valueListenable: widget.game.isHost,
      builder: (context, _, _) => _build(context),
    );
  }

  Widget _column(List<Widget> parts) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, part) in parts.indexed) ...[
        if (i > 0) const SizedBox(height: HzSpace.s24),
        part,
      ],
    ],
  );

  /// Two columns side by side, or one after the other on a narrow screen.
  Widget _columns(
    List<Widget> left,
    List<Widget> right, {
    required bool narrow,
    int leftFlex = 1,
    int rightFlex = 1,
  }) {
    if (narrow) {
      return _column([...left, ...right]);
    }
    // Each column a group of its own: a remote walks down the left one
    // before it moves on to the right.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: leftFlex,
          child: FocusTraversalGroup(child: _column(left)),
        ),
        const SizedBox(width: HzSpace.s32),
        Expanded(
          flex: rightFlex,
          child: FocusTraversalGroup(child: _column(right)),
        ),
      ],
    );
  }

  /// The settings of the round, opened by the host from the waiting room.
  Widget _settings(BuildContext context, {required bool narrow}) {
    final game = widget.game;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(context, tr('Einstellungen', 'Settings')),
        const SizedBox(height: HzSpace.s16),
        _columns(
          [_battleSection(context)],
          [_fieldSection(context)],
          narrow: narrow,
        ),
        const SizedBox(height: HzSpace.s16),
        // The same pair as below the waiting room: the way aside on the
        // left, the way on to the right, both as wide.
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: game.changeMode,
                icon: const Icon(HorizontSymbols.swapHoriz),
                label: _oneLine(tr('Modus wechseln', 'Change mode')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: game.closeSettings,
                icon: const Icon(HorizontSymbols.check),
                label: _oneLine(tr('Fertig', 'Done')),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// What the settings behind the gear hold, in one line that opens them.
  /// In the play test difficulty and terrain went unnoticed behind the gear.
  Widget _settingsSummary() {
    final game = widget.game;
    return ListenableBuilder(
      listenable: Listenable.merge([
        game.botLevel,
        game.mapChoice,
        game.teamMode,
        game.mode,
        game.hostSettings,
        game.isHost,
      ]),
      builder: (context, _) {
        // A guest reads the host's settings and cannot change them.
        final host = game.isHost.value;
        final theirs = game.hostSettings.value;
        if (!host && theirs == null) {
          return const SizedBox.shrink();
        }
        final map = host ? game.mapChoice.value : theirs!.map;
        final mode = game.mode.value;
        final parts = [
          (host ? game.botLevel.value : theirs!.level).label,
          map == null
              ? tr('Gelände zufällig', 'Random terrain')
              : MapTheme.all[map].name,
          if (mode == GameMode.solo || mode == GameMode.multi)
            (host ? game.teamMode.value : theirs!.teams)
                ? 'Teams'
                : tr('Alle gegen alle', 'Free for all'),
        ];
        return Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: host ? game.editSettings : null,
            // A Kennung that opens the settings: the line names the round,
            // in the accent only where the host can change it.
            style: TextButton.styleFrom(
              foregroundColor: GameColors.accentText,
              disabledForegroundColor: GameColors.textMuted,
              padding: const EdgeInsets.symmetric(
                horizontal: HzSpace.s8,
                vertical: HzSpace.s4,
              ),
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(HorizontSymbols.tune, size: HzIconSize.inline),
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                parts.join(horizontMetaSeparator),
                maxLines: 1,
                style: GameType.kennung.copyWith(
                  color: host ? GameColors.accentText : GameColors.textMuted,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// The host's setup outside the television, one question per step
  /// instead of one long page: with whom and in which teams, the mission
  /// with its terrain, the own tank and, with others, the room. The bar on top says where one
  /// is and jumps to any step; back from a round the host stands on the
  /// last one, where the start is.
  Widget _setup(BuildContext context, {required bool narrow}) {
    final game = widget.game;
    return ListenableBuilder(
      listenable: Listenable.merge([
        game.mode,
        game.playAlone,
        game.setupStep,
        game.roster,
        game.duelNext,
        ServerStatus.available,
        RoomSlots.load,
        TvInputSeats.listenable,
      ]),
      builder: (context, _) {
        final mode = game.mode.value;
        // Somebody who joined all the same is there, alone or not.
        final social =
            mode.withOthers &&
            (!game.playAlone.value || game.roster.value.length > 1);
        final steps = [
          _SetupStep.company,
          _SetupStep.mission,
          _SetupStep.tank,
          if (social) _SetupStep.room,
        ];
        final at = game.setupStep.value.clamp(0, steps.length - 1);
        void go(int step) => game.setupStep.value = step;
        return _setupPage(context, steps, at, go, narrow: narrow);
      },
    );
  }

  /// Back and on (or the start) of the setup, as a bar that holds still at
  /// the lower edge: below the steps the buttons jumped with every answer
  /// that changed a step's height.
  Widget _setupBar(BuildContext context) {
    final game = widget.game;
    return ListenableBuilder(
      listenable: Listenable.merge([
        game.mode,
        game.playAlone,
        game.setupStep,
        game.roster,
      ]),
      builder: (context, _) {
        final social =
            game.mode.value.withOthers &&
            (!game.playAlone.value || game.roster.value.length > 1);
        final last = social ? 3 : 2;
        final at = game.setupStep.value.clamp(0, last);
        void go(int step) => game.setupStep.value = step;
        if (at == last) {
          // With others the left button closes the room, as ever; the
          // bar of steps leads back to the steps before.
          return _actions(
            back: social ? null : () => go(at - 1),
            reserve: false,
          );
        }
        return Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: at == 0 ? game.changeMode : () => go(at - 1),
                icon: const Icon(HorizontSymbols.arrowBack),
                label: _oneLine(swStrings.back),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => go(at + 1),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: _oneLine(tr('Weiter', 'Next')),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _setupPage(
    BuildContext context,
    List<_SetupStep> steps,
    int at,
    ValueChanged<int> go, {
    required bool narrow,
  }) {
    final game = widget.game;
    final mode = game.mode.value;
    return Builder(
      builder: (context) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(
              context,
              switch (mode) {
                GameMode.defense when game.duelNext.value => tr(
                  'Duell',
                  'Duel',
                ),
                GameMode.defense => tr('Verteidigung', 'Defense'),
                GameMode.flag => tr('Fahnenraub', 'Capture the flag'),
                _ => tr('Gefecht', 'Battle'),
              },
              extra: [
                IconButton(
                  tooltip: tr('Steuerung', 'Controls'),
                  onPressed: () => _showControls(context),
                  icon: const Icon(HorizontSymbols.help),
                ),
              ],
            ),
            const SizedBox(height: HzSpace.s12),
            _StepBar(
              labels: [for (final step in steps) step.label],
              at: at,
              onTap: go,
            ),
            const SizedBox(height: HzSpace.s16),
            switch (steps[at]) {
              _SetupStep.company => _companySection(),
              // Who fights whom was the first step's; what is left of
              // the mission is short enough to share a step with the
              // ground.
              _SetupStep.mission => _columns(
                [_battleSection(context, party: false)],
                [_fieldSection(context)],
                narrow: narrow,
              ),
              _SetupStep.tank => _tankSection(context, titled: false),
              _SetupStep.room => _roomSection(narrow: narrow),
            },
          ],
        );
      },
    );
  }

  /// The first step: alone or with others, and who fights whom. Each of
  /// the three games goes both ways.
  /// From this width the answers of the first step stand side by side.
  static const _tilesBeside = 560.0;

  Widget _companySection() {
    final game = widget.game;
    final mode = game.mode.value;
    final battle = mode == GameMode.solo || mode == GameMode.multi;
    final duel = game.duelNext.value;
    final alone =
        !duel && (battle ? mode == GameMode.solo : game.playAlone.value);
    // A room for others needs the server, or people close by, who play
    // from device to device without it.
    final reachable = ServerStatus.available.value || game.net.isNearby;
    void pick({required bool alone, bool duel = false}) {
      game.playAlone.value = alone;
      if (battle) {
        game.setMode(alone ? GameMode.solo : GameMode.multi);
      }
      game.duelNext.value = duel && mode == GameMode.defense;
    }

    // No heading: the bar above names the step already.
    return _Section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The answers are the page: side by side and tall where there is
          // the width, one above the other on a phone.
          LayoutBuilder(
            builder: (context, box) {
              final tiles = <Widget>[
                _CompanyTile(
                  icon: HorizontSymbols.person,
                  title: tr('Allein', 'Alone'),
                  subtitle: battle
                      ? tr('Gegen CPU-Panzer', 'Against CPU tanks')
                      : tr(
                          'Mit und gegen CPU-Panzer',
                          'With and against CPU tanks',
                        ),
                  selected: alone,
                  onTap: () => pick(alone: true),
                ),
                _CompanyTile(
                  icon: HorizontSymbols.groups,
                  title: tr('Mit anderen', 'With others'),
                  subtitle: !reachable
                      ? tr('Gerade nicht verfügbar', 'Not available now')
                      : RoomSlots.allTaken
                      ? tr('Alle Räume belegt', 'All rooms taken')
                      : tr(
                          'Raum eröffnen und einladen',
                          'Open a room and invite',
                        ),
                  selected: !alone && !duel,
                  onTap: reachable ? () => pick(alone: false) : null,
                ),
                // Two on this screen, once both have something to steer with.
                if (mode == GameMode.defense &&
                    padsSupported &&
                    duelSeats().length >= 2 &&
                    splitScreenFits())
                  _CompanyTile(
                    icon: HorizontSymbols.splitscreen,
                    title: tr('Duell', 'Duel'),
                    subtitle: tr(
                      'Zu zweit an diesem Bildschirm',
                      'Two on this screen',
                    ),
                    selected: duel,
                    onTap: () => pick(alone: true, duel: true),
                  ),
              ];
              if (box.maxWidth < _tilesBeside) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, tile) in tiles.indexed) ...[
                      if (i > 0) const SizedBox(height: HzSpace.s12),
                      tile,
                    ],
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, tile) in tiles.indexed) ...[
                      if (i > 0) const SizedBox(width: HzSpace.s16),
                      Expanded(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 200),
                          child: tile,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
          // Who fights whom belongs to the same question: teams, their
          // size and the own side, and CPU tanks to fill a room up.
          _partyCard(),
        ],
      ),
    );
  }

  /// The last step with others: how they get in, and who is here.
  Widget _roomSection({required bool narrow}) {
    final game = widget.game;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ServerNotice(),
        if (game.roster.value.length < 2)
          RoomsBusyNotice(slots: game.slots, waiting: true),
        _columns([RoomInvite(game: game)], [_crewSection()], narrow: narrow),
      ],
    );
  }

  /// The width from which the waiting room stands beside the vehicles: a
  /// tablet held sideways, not an upright one.
  static const _roomBesideTanks = 1000.0;

  /// The waiting room: who is here, the player's own tank and the start.
  /// The host reaches the settings through the gear in the heading.
  Widget _room(BuildContext context, {required bool narrow}) {
    final host = widget.game.isHost.value;
    return ValueListenableBuilder<GameMode>(
      valueListenable: widget.game.mode,
      builder: (context, mode, _) {
        // Who is here and how to get others in. Alone, the tank is all.
        final room = [
          if (!host) const _JoinedBanner(),
          if (mode.withOthers) ...[
            if (host) RoomInvite(game: widget.game),
            _crewSection(),
          ],
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(
              context,
              mode.withOthers
                  ? tr('Warteraum', 'Waiting room')
                  : tr('Bereitstellung', 'Get ready'),
              extra: [
                IconButton(
                  tooltip: tr('Steuerung', 'Controls'),
                  onPressed: () => _showControls(context),
                  icon: const Icon(HorizontSymbols.help),
                ),
                if (host)
                  IconButton(
                    tooltip: tr('Einstellungen', 'Settings'),
                    onPressed: widget.game.editSettings,
                    icon: const Icon(HorizontSymbols.settings),
                  ),
              ],
            ),
            const SizedBox(height: HzSpace.s8),
            _settingsSummary(),
            const SizedBox(height: HzSpace.s16),
            if (mode.withOthers) ...[
              const ServerNotice(),
              ValueListenableBuilder(
                valueListenable: widget.game.roster,
                builder: (context, roster, _) => roster.length < 2
                    ? RoomsBusyNotice(slots: widget.game.slots, waiting: true)
                    : const SizedBox.shrink(),
              ),
            ],
            if (room.isEmpty)
              _tankSection(context)
            else
              LayoutBuilder(
                builder: (context, box) {
                  // An upright tablet is too narrow for the room beside the
                  // vehicles: the invitation and the crews stood in a strip
                  // with half the page empty below them, and the vehicles
                  // squeezed two by two. The room goes across above the
                  // vehicles instead, which get the whole width.
                  if (narrow || box.maxWidth >= _roomBesideTanks) {
                    // The invitation needs less than half the width; the
                    // vehicle cards grow into the rest.
                    return _columns(
                      room,
                      [_tankSection(context)],
                      narrow: narrow,
                      leftFlex: 2,
                      rightFlex: 3,
                    );
                  }
                  return _column([
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _column(room.sublist(0, 1))),
                        if (room.length > 1) ...[
                          const SizedBox(width: HzSpace.s32),
                          Expanded(child: _column(room.sublist(1))),
                        ],
                      ],
                    ),
                    _tankSection(context),
                  ]);
                },
              ),
            const SizedBox(height: HzSpace.s16),
            _actions(),
          ],
        );
      },
    );
  }

  Widget _frame({
    required bool phone,
    required bool narrow,
    required Widget child,
  }) {
    if (phone) {
      return Padding(padding: const EdgeInsets.all(8), child: child);
    }
    return Panel(
      padding: EdgeInsets.all(narrow ? HzSpace.s16 : HzSpace.s32),
      child: child,
    );
  }

  /// Phones and the apps on tablets show the menu without the outer plate:
  /// the screen edge already frames it. The television keeps it.
  bool _frameless(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 600 ||
      (!kIsWeb &&
          !onTv &&
          (defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.android));

  Widget _build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.game.choosingMode,
        widget.game.configuring,
        widget.game.welcomed,
      ]),
      builder: (context, _) {
        final game = widget.game;
        // The start page fills the screen by itself, world and all, and
        // scales itself. The television keeps its page of rows and columns.
        if (!onTv &&
            game.welcomed.value &&
            game.choosingMode.value &&
            game.isHost.value) {
          return StartPage(game: game);
        }
        // Large tablets draw the menus larger, as the HUD.
        return MenuScale(child: _page(context));
      },
    );
  }

  Widget _page(BuildContext context) {
    return Builder(
      builder: (context) => ColoredBox(
        // Without the plate on phones the backdrop carries the contrast.
        color: _frameless(context)
            ? GameColors.panel
            : GameColors.sunken.withValues(alpha: 0.6),
        // Keeps the menu clear of the notch and the Dynamic Island on
        // phones held sideways, the backdrop still covers the whole screen.
        // Phones scroll the page up to the lower screen edge instead of
        // cutting it off above the home indicator.
        child: SafeArea(
          bottom: !_frameless(context),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // A tablet held upright has the room for two columns, which
              // a phone held sideways at about the same width has not: its
              // columns would be as short as the screen is low.
              final narrow =
                  constraints.maxWidth <
                  (MediaQuery.sizeOf(context).shortestSide >= tabletShortSide
                      ? 720
                      : 820);
              final phone = _frameless(context);
              final host = widget.game.isHost.value;
              final page = !widget.game.welcomed.value
                  ? 0
                  : widget.game.choosingMode.value && host
                  ? 1
                  : widget.game.configuring.value && host
                  ? 2
                  : 3;
              // Phones and tablets start at the top: short pages leave the
              // room below them instead of floating in the middle of a
              // screen held in the hand, where a tall tablet left a band
              // above the title. The browser and the television show every
              // page in the middle.
              final setup = page == 3 && host && !onTv;
              final width = onTv
                  ? 1320.0
                  : phone
                  ? 1400.0
                  : 1040.0;
              final body = Align(
                alignment: phone ? Alignment.topCenter : Alignment.center,
                child: FitOrScroll(
                  // A fresh scroll position per page, so the waiting room
                  // opens at its top and not where the start page was left.
                  key: ValueKey(page),
                  padding: phone
                      ? EdgeInsets.fromLTRB(
                          8,
                          8,
                          8,
                          // The setup's bar below takes the home indicator.
                          8 +
                              (setup
                                  ? 0
                                  : MediaQuery.paddingOf(context).bottom),
                        )
                      : EdgeInsets.all(narrow ? 8 : 16),
                  child: ConstrainedBox(
                    // The television is wide: two columns where a browser
                    // stacks, so the pages need no scrolling there. Tablets
                    // use their whole width, the browser keeps the menu
                    // together in the middle of a wide window.
                    constraints: BoxConstraints(maxWidth: width),
                    child: _frame(
                      // Phones show the menu without the outer plate: the
                      // screen edge already frames it.
                      phone: phone,
                      narrow: narrow,
                      child: switch (page) {
                        0 => WelcomeView(game: widget.game),
                        1 => LaunchView(game: widget.game),
                        2 => _settings(context, narrow: narrow),
                        // The host sets the round up step by step; a guest
                        // and the television keep the one waiting room.
                        _ when host && !onTv => _setup(context, narrow: narrow),
                        _ => _room(context, narrow: narrow),
                      },
                    ),
                  ),
                ),
              );
              if (!setup) {
                return body;
              }
              return Column(
                children: [
                  Expanded(child: body),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: GameColors.panel,
                      border: Border(top: BorderSide(color: GameColors.line)),
                    ),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        HzSpace.s12,
                        16,
                        HzSpace.s12 +
                            (phone ? MediaQuery.paddingOf(context).bottom : 0),
                      ),
                      child: Center(
                        heightFactor: 1,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: width),
                          child: _setupBar(context),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// An answer of the setup's first step: a large tile with its sign on top,
/// tinted and outlined in the accent once chosen, dimmed while it cannot be.
class _CompanyTile extends StatelessWidget {
  const _CompanyTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;

  /// Null while the answer cannot be picked.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 600;
    final sign = Icon(
      icon,
      size: compact ? 28 : 40,
      color: selected ? GameColors.accentText : GameColors.text,
    );
    final hint = GameType.callout.copyWith(color: GameColors.textMuted);
    return Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? GameColors.accentTint : GameColors.sunken,
          shape: GameShapes.card(
            edge: selected ? GameColors.accent : null,
            width: selected ? HzLine.selection : HzLine.hairline,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: HzSpace.s16,
                vertical: compact ? HzSpace.s12 : HzSpace.s24,
              ),
              // A phone stacks the tiles: there each is a flat row, sign
              // beside the words, so the teams and the way on stay in
              // sight below them.
              child: compact
                  ? Row(
                      children: [
                        sign,
                        const SizedBox(width: HzSpace.s16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: GameType.title),
                              Text(subtitle, style: hint),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        sign,
                        const SizedBox(height: HzSpace.s12),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: GameType.title,
                        ),
                        const SizedBox(height: HzSpace.s4),
                        Text(
                          subtitle,
                          textAlign: TextAlign.center,
                          style: hint,
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The steps of the host's setup, in their order.
enum _SetupStep {
  company,
  mission,
  tank,
  room;

  String get label => switch (this) {
    company => tr('Mit wem', 'With whom'),
    mission => tr('Einsatz', 'Mission'),
    tank => tr('Panzer', 'Tank'),
    room => tr('Raum', 'Room'),
  };
}

/// Where the setup stands: one bar per step with its name, the ones done
/// and the current one in the accent. A tap jumps to a step.
class _StepBar extends StatelessWidget {
  const _StepBar({required this.labels, required this.at, required this.onTap});

  final List<String> labels;
  final int at;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: tr(
        'Schritt ${at + 1} von ${labels.length}',
        'Step ${at + 1} of ${labels.length}',
      ),
      child: Row(
        children: [
          for (final (i, label) in labels.indexed) ...[
            if (i > 0) const SizedBox(width: HzSpace.s4),
            Expanded(
              child: InkWell(
                onTap: () => onTap(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: HzSpace.s4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DecoratedBox(
                        decoration: ShapeDecoration(
                          color: i <= at
                              ? GameColors.accent
                              : GameColors.lineStrong,
                          shape: const StadiumBorder(),
                        ),
                        child: const SizedBox(height: 4),
                      ),
                      const SizedBox(height: HzSpace.s4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          label,
                          maxLines: 1,
                          // The step one stands on reads as the page's
                          // heading: larger and heavier than the others.
                          style: i == at
                              ? GameType.label.copyWith(
                                  color: GameColors.accentText,
                                  fontWeight: FontWeight.w700,
                                )
                              : GameType.caption.copyWith(
                                  color: GameColors.textMuted,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A group under a Kennung, opened by a hairline: the page's panel is the
/// only frame, sections are not boxes of their own (Horizont: content
/// before surface, lines instead of fills).
class _Section extends StatelessWidget {
  const _Section({required this.child, this.icon, this.title});

  final IconData? icon;
  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: GameColors.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: HzSpace.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Row(
                children: [
                  Icon(
                    icon,
                    size: HzIconSize.inline,
                    color: GameColors.textMuted,
                  ),
                  const SizedBox(width: HzSpace.s8),
                  SectionMark(title!),
                ],
              ),
              const SizedBox(height: HzSpace.s12),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

class ColorSwatchButton extends StatelessWidget {
  const ColorSwatchButton({
    required this.color,
    required this.selected,
    required this.onTap,
    this.locked = false,
    super.key,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  /// Needs a higher rank: dimmed with a lock.
  final bool locked;

  @override
  Widget build(BuildContext context) {
    // A round dab of colour, the chosen one in the 2 px selection ring
    // with a little air: always the same size, so nothing moves on picking.
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 34,
        height: 34,
        padding: const EdgeInsets.all(HzSpace.s4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? GameColors.accentText : Colors.transparent,
            width: HzLine.selection,
          ),
        ),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: locked ? color.withValues(alpha: 0.35) : color,
          ),
          child: locked
              ? Icon(HorizontSymbols.lock, size: 12, color: GameColors.text)
              : null,
        ),
      ),
    );
  }
}

/// Shown to players who joined by a link: no code, no settings, just waiting.
class _JoinedBanner extends StatelessWidget {
  const _JoinedBanner();

  @override
  Widget build(BuildContext context) {
    return HorizontNotice(
      HorizontStatus.info,
      icon: HorizontSymbols.hourglassTop,
      child: Text(
        tr(
          'Du bist dem Warteraum beigetreten. Der Gastgeber startet das '
              'Gefecht, sobald alle da sind.',
          'You joined the waiting room. The host starts the battle '
              'as soon as everyone is here.',
        ),
      ),
    );
  }
}

/// The remote's part of the controls on a television.
String _remoteControls() => onAppleTv
    ? tr(
        'Siri Remote: Der Daumen auf der Touchfläche zeigt die Fahrtrichtung, '
            'die Zielhilfe zielt, ein Klick feuert, Play/Pause löst die Waffe '
            'oder das oberste Inventarfeld aus.',
        'Siri Remote: your thumb on the touch surface sets the direction, the '
            'aim assist aims, a click fires, play/pause fires the weapon or '
            'uses the top inventory slot.',
      )
    : tr(
        'Fernbedienung: Das Steuerkreuz zeigt die Fahrtrichtung, die '
            'Zielhilfe zielt, OK feuert, Play/Pause oder Menü löst die Waffe '
            'oder das oberste Inventarfeld aus.',
        'Remote: the d-pad sets the direction, the aim assist aims, OK fires, '
            'play/pause or menu fires the weapon or uses the top inventory '
            'slot.',
      );

/// Takes the focus for the button it builds once it appears on a
/// television, as Start in the waiting room: the way down past every tank
/// and colour took a dozen presses of the remote, up reaches them from
/// there. `autofocus` does not do it, the game keeps the focus of its scope.
class _TvFirstFocus extends StatefulWidget {
  const _TvFirstFocus({required this.enabled, required this.builder});

  final bool enabled;
  final Widget Function(FocusNode focus) builder;

  @override
  State<_TvFirstFocus> createState() => _TvFirstFocusState();
}

class _TvFirstFocusState extends State<_TvFirstFocus> {
  final _focus = FocusNode(debugLabel: 'first on tv');

  @override
  void initState() {
    super.initState();
    if (onTv && widget.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _focus.requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_focus);
}
