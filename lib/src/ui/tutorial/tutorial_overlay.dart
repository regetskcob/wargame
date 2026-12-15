import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:horizont/horizont.dart';

import '../../game/special_weapon.dart';
import '../../game/touch_input.dart';
import '../theme.dart';
import '../widgets/panel.dart';
import '../widgets/touch_controls.dart';
import 'demo_painter.dart';
import 'practice.dart';
import 'tutorial_steps.dart';
import '../../l10n/l10n.dart';
import '../../tv/tv_input.dart';

/// The tutorial: first the controls, one card each, acted out on a small
/// training ground with a thumb on the sticks or with keys and mouse. Then
/// a quick tour through everything the game has. Every card plays on by
/// itself once there was time to read it.
///
/// On a controls card the player can take over at any time: a thumb on the
/// sticks, a game key or a click turns the scene into a training ground with
/// their own tank and the game's controls. From then on the card waits for
/// WEITER instead of moving on by itself, also once the task is done: the
/// card says so, the player decides when to go on.
///
/// A button opens it on the welcome page, the start page and in the
/// waiting room, always with the controls of the device it runs on.
class TutorialOverlay extends StatefulWidget {
  const TutorialOverlay({
    required this.touch,
    required this.onClose,
    this.onFinish,
    super.key,
  });

  /// Whether to explain the touch controls instead of keyboard and mouse.
  final bool touch;
  final VoidCallback onClose;

  /// "Let's go" on the last card; [onClose] when not given. Skipping still
  /// only closes.
  final VoidCallback? onFinish;

  /// How long one pass of a demo scene takes.
  static const scenePass = Duration(milliseconds: 3600);

  /// How long a card of the quick tour stays.
  static const tourCard = Duration(milliseconds: 5000);

  /// How long a controls card stays at least when nobody takes over: two
  /// passes of its scene.
  static const controlsCard = Duration(milliseconds: 7200);

  /// How long [step] stays by itself: its least time, longer for a long
  /// text. Testers found the cards moving on before they had read them.
  static Duration cardTime(TutorialStep step) {
    final least = step.quick ? tourCard : controlsCard;
    final words = step.text.trim().split(RegExp(r'\s+')).length;
    final reading = Duration(milliseconds: 3000 + 320 * words);
    return reading > least ? reading : least;
  }

  /// Marks the card, for tests.
  static const cardKey = ValueKey('tutorial-card');

  @override
  State<TutorialOverlay> createState() => _TutorialOverlayState();
}

class _TutorialOverlayState extends State<TutorialOverlay>
    with TickerProviderStateMixin {
  bool get _touch => widget.touch;
  var _index = 0;
  var _playing = true;
  final _cardKey = GlobalKey();
  final _focus = FocusNode(debugLabel: 'tutorial');
  double _cardBottom = 200;
  Size _stageSize = Size.zero;

  /// The player's own tank once they took over this card, else null.
  TutorialPractice? _practice;
  var _input = TouchInput();
  final _special = ValueNotifier<(SpecialWeapon, int)?>(null);

  /// The demonstration on the game's own touch controls.
  final _pose = ValueNotifier<StickPose?>(null);
  EdgeInsets _insets = EdgeInsets.zero;
  late final _ticker = createTicker(_tick);
  var _lastTick = Duration.zero;

  late final _scene =
      AnimationController(vsync: this, duration: TutorialOverlay.scenePass)
        ..addListener(_showPose)
        ..repeat();

  late final _auto =
      AnimationController(vsync: this, duration: TutorialOverlay.tourCard)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            _autoAt = DateTime.now();
            _next();
          }
        });

  List<TutorialStep> get _steps => tutorialSteps(touch: _touch);
  TutorialStep get _step => _steps[_index];
  bool get _last => _index == _steps.length - 1;

  /// Only the controls cards can be tried out.
  bool get _canPractice => _index < controlSteps(touch: _touch);

  /// Whether the game's touch controls lie over the stage from the start
  /// and act the scene out: the sticks, the assist and the special button
  /// the player takes over are the ones the card showed, in the same place.
  /// The defense scene keeps the stage for its build bar.
  bool get _liveControls =>
      _touch && _canPractice && _step.scene != DemoScene.defense;

  /// On a television the practice tank takes the remote or controller, as
  /// the touch sticks drive it on a phone.
  bool get _padPractice => onTv && _canPractice;

  /// How long this card stays by itself, null when it waits for WEITER.
  Duration? get _autoTime => _practice != null || _step.scene == DemoScene.ready
      ? null
      : TutorialOverlay.cardTime(_step);

  @override
  void initState() {
    super.initState();
    _enter();
    // The game holds the keyboard, autofocus alone would not take it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focus.requestFocus();
      }
    });
  }

  /// The first touch on a laptop switches to the touch controls. Inside the
  /// controls chapter the tutorial starts over, in the tour it stays on the
  /// same card.
  @override
  void didUpdateWidget(TutorialOverlay old) {
    super.didUpdateWidget(old);
    if (old.touch == widget.touch) {
      return;
    }
    final before = controlSteps(touch: old.touch);
    final after = controlSteps(touch: widget.touch);
    _index = _index < before ? 0 : _index - before + after;
    _enter();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _practice?.dispose();
    _special.dispose();
    _pose.dispose();
    _scene.dispose();
    _auto.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Starts the scene of the current step over, and its timer. A new card
  /// starts as a demonstration again.
  void _enter() {
    _endPractice();
    _scene
      ..reset()
      ..repeat();
    _auto.reset();
    final time = _autoTime;
    if (time != null) {
      _auto.duration = time;
      if (_playing) {
        _auto.forward();
      }
    }
    // The remote has no touch to take over with: the ticker watches it and
    // hands over the tank once a thumb or stick moves.
    if (_padPractice) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  /// The player takes over: their own tank on the stage, and the card no
  /// longer moves on by itself.
  void _takeOver() {
    if (!_canPractice || _practice != null || _stageSize.isEmpty) {
      return;
    }
    _auto
      ..stop()
      ..reset();
    setState(() {
      // It carries on from where the demonstration stood, so the tank,
      // the enemies and the sticks stay put when the thumb lands.
      final demo = _painter(_step);
      _practice = TutorialPractice(
        touch: _touch || onTv,
        bounds: _practiceBounds,
        grenades: _step.scene == DemoScene.special,
        goal: _step.scene == DemoScene.drive
            ? PracticeGoal.reach
            : PracticeGoal.hit,
        input: _input,
        start: demo.handover(_stageSize),
        avoid: _touch ? demo.controlAreas(_stageSize) : const [],
      );
      _pose.value = null;
    });
    if (!_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _endPractice() {
    _ticker.stop();
    _practice?.dispose();
    _practice = null;
    _special.value = null;
    _pose.value = null;
    // Fresh sticks for the next card, nothing still held from this one.
    _input = TouchInput();
  }

  DemoPainter _painter(TutorialStep step, {bool fingers = false}) =>
      DemoPainter(
        scene: step.scene,
        touch: _touch,
        pad: onTv ? tvPadForTutorial : null,
        clock: _scene,
        top: _cardBottom,
        practice: _practice,
        invite: _canPractice && _practice == null,
        insets: _insets,
        liveControls: _liveControls && _practice == null,
        fingers: fingers,
      );

  /// Moves the touch controls with the demonstration, frame by frame.
  void _showPose() {
    if (!_liveControls || _practice != null || _stageSize.isEmpty) {
      return;
    }
    final demo = _painter(_step);
    _pose.value = demo.stickPose(_stageSize);
    _special.value = _step.scene == DemoScene.special
        ? (SpecialWeapon.grenades, demo.specialCharges(_stageSize))
        : null;
  }

  Rect get _practiceBounds =>
      Rect.fromLTRB(0, _cardBottom, _stageSize.width, _stageSize.height);

  void _tick(Duration elapsed) {
    if (_padPractice) {
      _steerWithPad();
    }
    final practice = _practice;
    if (practice == null) {
      return;
    }
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    final before = practice.done;
    practice
      ..bounds = _practiceBounds
      ..tick(dt, pressed: HardwareKeyboard.instance.logicalKeysPressed);
    if (practice.done && !before) {
      // The task is done: the card says so and WEITER lights up, but the
      // player goes on when they like. Moving on by itself came while the
      // thumb was still trying the stick; the aim assist hits in a second.
      setState(() {});
    }
    if (practice.grenades) {
      final loadout = (SpecialWeapon.grenades, practice.charges);
      if (_special.value != loadout) {
        _special.value = loadout;
      }
    }
  }

  /// Feeds the remote or controller into the practice tank, as
  /// `TvSteering` does in a round: the thumb or left stick drives, the right
  /// stick aims, the click, A or R2 fire, play/pause or L2 the special
  /// weapon. Without a stick the aim assist turns the turret.
  void _steerWithPad() {
    final state = TvInput.instance.state;
    final practice = _practice;
    if (practice == null) {
      if (state.busy) {
        _takeOver();
      }
      return;
    }
    final gamepad = state.kind == TvPadKind.gamepad;
    final aim = gamepad ? TvSteering.stick(state.rx, state.ry, 0.35) : null;
    final fire = state['a'] || (gamepad && state['r2']);
    _input
      ..drive = TvSteering.stick(state.lx, state.ly, 0.2)
      ..assist = true
      // A held fire button aims where the turret points if no stick does.
      ..aimHeld = aim != null || fire
      ..aim = aim != null ? atan2(aim.$1, -aim.$2) : practice.turret
      ..aimFire = fire
      ..special = gamepad ? state['l2'] : state['x'];
  }

  /// The scene plays below the card, so it needs to know where it ends.
  void _measureCard() {
    final card = _cardKey.currentContext?.findRenderObject() as RenderBox?;
    final stage = context.findRenderObject() as RenderBox?;
    if (!mounted || card == null || stage == null || !card.hasSize) {
      return;
    }
    final bottom =
        stage.globalToLocal(card.localToGlobal(Offset.zero)).dy +
        card.size.height;
    if ((bottom - _cardBottom).abs() > 1) {
      setState(() => _cardBottom = bottom);
    }
  }

  void _go(int index) {
    if (index < 0) {
      return;
    }
    if (index >= _steps.length) {
      (widget.onFinish ?? widget.onClose)();
      return;
    }
    setState(() => _index = index);
    _enter();
  }

  void _next() => _go(_index + 1);

  /// When the card last moved on by itself.
  DateTime? _autoAt;

  /// NEXT by hand. A tap that lands just as the card moved on by itself
  /// was meant for the card before: in the simulator it skipped one, the
  /// last time the final card with LET'S GO.
  void _nextByHand() {
    final auto = _autoAt;
    if (auto != null &&
        DateTime.now().difference(auto) < const Duration(milliseconds: 600)) {
      return;
    }
    _next();
  }

  void _back() => _go(_index - 1);

  void _togglePlay() {
    setState(() => _playing = !_playing);
    if (_playing && _autoTime != null) {
      _auto.forward();
    } else {
      _auto.stop();
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final select =
        key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space;
    if (onTv) {
      // The engine turns swipes on the remote's touch surface into arrow
      // keys: sideways they steer the practice tank, never turn the card.
      // Up and down still walk the buttons.
      if (key == LogicalKeyboardKey.arrowLeft ||
          key == LogicalKeyboardKey.arrowRight) {
        return KeyEventResult.handled;
      }
      // While practising the click fires; once the task is done it presses
      // the button in focus again.
      if (_practice case final practice? when select && !practice.done) {
        return KeyEventResult.handled;
      }
    }
    // A focused button takes its own click. On the Apple TV the click
    // arrives as enter, and ZURÜCK moved on to the next card.
    if (select && !_focus.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    // The game's keys take over the card. While practising, the arrow keys
    // and space drive and fire as in the game, ENTER moves on.
    if (_canPractice && !_touch && !onTv && _gameKeys.contains(key)) {
      _takeOver();
      return KeyEventResult.handled;
    }
    if (_practice != null && _practiceKeys.contains(key)) {
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.space) {
      _next();
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      _back();
    } else if (key == LogicalKeyboardKey.escape) {
      widget.onClose();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  static final _gameKeys = {
    LogicalKeyboardKey.keyW,
    LogicalKeyboardKey.keyA,
    LogicalKeyboardKey.keyS,
    LogicalKeyboardKey.keyD,
    LogicalKeyboardKey.keyQ,
    LogicalKeyboardKey.keyE,
    LogicalKeyboardKey.keyF,
  };

  static final _practiceKeys = {
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.space,
  };

  @override
  Widget build(BuildContext context) {
    final step = _step;
    // A scope of its own: a remote walks its buttons and never the page
    // below it.
    return FocusScope(child: _keys(step));
  }

  Widget _keys(TutorialStep step) {
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Material(
        color: GameColors.bg,
        child: LayoutBuilder(
          builder: (context, constraints) {
            _stageSize = constraints.biggest;
            // A new size can move the card's lower edge.
            WidgetsBinding.instance.addPostFrameCallback((_) => _measureCard());
            return _stage(step);
          },
        ),
      ),
    );
  }

  Widget _stage(TutorialStep step) {
    _insets = MediaQuery.paddingOf(context);
    return Stack(
      children: [
        Positioned.fill(
          child: _mouse(
            RepaintBoundary(child: CustomPaint(painter: _painter(step))),
          ),
        ),
        // The game's own sticks lie over the stage, unseen until a thumb
        // lands on one: that touch already steers, and the scene turns into
        // the training ground.
        if (_touch && _canPractice)
          Positioned.fill(
            child: Listener(
              onPointerDown: (_) => _takeOver(),
              child: Opacity(
                opacity: _practice == null && !_liveControls ? 0 : 1,
                child: TouchControls(
                  key: ValueKey(_index),
                  input: _input,
                  special: _special,
                  pose: _pose,
                ),
              ),
            ),
          ),
        // The thumb of the demonstration, over the controls it works.
        if (_liveControls && _practice == null)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _painter(step, fingers: true)),
            ),
          ),
        SafeArea(
          minimum: const EdgeInsets.all(HzSpace.s8),
          child: Column(
            children: [
              _header(),
              const SizedBox(height: HzSpace.s8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).height < 500 ? 680 : 520,
                ),
                child: _card(step),
              ),
              if (step.chips.isNotEmpty)
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: SingleChildScrollView(
                        child: _Chips(
                          key: ValueKey(step.title),
                          chips: step.chips,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// The mouse on the stage: a click takes over, then it aims and fires.
  Widget _mouse(Widget child) {
    if (_touch || onTv || !_canPractice) {
      return child;
    }
    return MouseRegion(
      onHover: (e) => _practice?.mouse = e.localPosition,
      child: Listener(
        onPointerDown: (e) {
          if (e.kind != PointerDeviceKind.mouse) {
            return;
          }
          _takeOver();
          _practice
            ?..mouse = e.localPosition
            ..mouseDown = true;
        },
        onPointerMove: (e) => _practice?.mouse = e.localPosition,
        onPointerUp: (_) => _practice?.mouseDown = false,
        onPointerCancel: (_) => _practice?.mouseDown = false,
        child: child,
      ),
    );
  }

  /// [child] when [shown], else an empty space of its size.
  /// Hidden it also takes no focus, or a remote would land on nothing.
  static Widget _keep(bool shown, Widget child) => ExcludeFocus(
    excluding: !shown,
    child: Visibility(
      visible: shown,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: child,
    ),
  );

  Widget _header() {
    return Row(
      children: [
        Icon(
          HorizontSymbols.school,
          color: GameColors.textMuted,
          size: HzIconSize.bar,
        ),
        const SizedBox(width: HzSpace.s8),
        Expanded(
          child: Text(
            tr('Einweisung', 'Briefing'),
            overflow: TextOverflow.ellipsis,
            style: GameType.title,
          ),
        ),
        TextButton.icon(
          onPressed: widget.onClose,
          icon: const Icon(HorizontSymbols.close, size: HzIconSize.row),
          label: Text(tr('Überspringen', 'Skip')),
        ),
      ],
    );
  }

  Widget _card(TutorialStep step) {
    final controls = controlSteps(touch: _touch);
    final kicker = _index < controls
        ? '${tr('Steuerung', 'Controls')} '
              '${onTv
                  ? (tvPadForTutorial == TvPadKind.gamepad ? 'Controller' : remoteName)
                  : _touch
                  ? 'Touch'
                  : tr('Tastatur & Maus', 'Keyboard & mouse')} · '
              '${_index + 1}/$controls'
        : step.quick
        ? '${tr('Schnelldurchlauf', 'Quick tour')} · '
              '${_index - controls + 1}/${_steps.length - controls - 1}'
        : tr('Abgeschlossen', 'Complete');
    // The stage says GESCHAFFT under the card; WEITER lights up with it.
    final done = _practice?.done ?? false;
    final heading = _practice == null
        ? kicker
        : '$kicker · ${tr('Du steuerst', 'Your turn')}';
    final auto = _autoTime != null;
    // Phones in landscape: title and buttons share a line, so the scene
    // keeps room below the card.
    final compact = MediaQuery.sizeOf(context).height < 500;
    final title = Row(
      children: [
        Icon(
          step.icon,
          color: GameColors.textMuted,
          size: compact ? HzIconSize.row : HzIconSize.bar,
        ),
        const SizedBox(width: HzSpace.s8),
        Expanded(
          child: Text(
            step.title,
            overflow: TextOverflow.ellipsis,
            style: GameType.title,
          ),
        ),
      ],
    );
    // While the player still tries the task, WEITER stands back as a quiet
    // button; it lights up as the one primary action once the task is done.
    final waiting = _practice != null && !done;
    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Hidden buttons keep their place, so WEITER never moves.
        _keep(
          auto,
          IconButton(
            tooltip: _playing
                ? tr('Anhalten', 'Pause')
                : tr('Weiterlaufen', 'Resume'),
            visualDensity: VisualDensity.compact,
            onPressed: _togglePlay,
            icon: Icon(
              _playing ? HorizontSymbols.pause : HorizontSymbols.playArrow,
            ),
          ),
        ),
        _keep(
          _index > 0,
          TextButton(onPressed: _back, child: Text(tr('Zurück', 'Back'))),
        ),
        const SizedBox(width: HzSpace.s4),
        FilledButton.icon(
          onPressed: _nextByHand,
          style: FilledButton.styleFrom(
            backgroundColor: waiting ? GameColors.surface : null,
            foregroundColor: waiting ? GameColors.text : null,
            side: waiting ? hairline : null,
            padding: EdgeInsets.symmetric(
              horizontal: HzSpace.s16,
              vertical: compact ? HzSpace.s4 : HzSpace.s8,
            ),
          ),
          icon: Icon(
            _last ? HorizontSymbols.check : HorizontSymbols.chevronRight,
          ),
          // As wide for both labels, so the button stays put on the last card.
          label: Stack(
            alignment: Alignment.center,
            children: [
              _keep(!_last, Text(tr('Weiter', 'Next'))),
              _keep(_last, Text(tr("Los geht's", "Let's go"))),
            ],
          ),
        ),
      ],
    );
    return KeyedSubtree(
      key: TutorialOverlay.cardKey,
      child: DecoratedBox(
        key: _cardKey,
        decoration: ShapeDecoration(
          color: GameColors.panel,
          shape: GameShapes.card(),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            HzSpace.s16,
            compact ? HzSpace.s8 : HzSpace.s12,
            HzSpace.s16,
            HzSpace.s8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // The player's own turn is theirs: then in the accent.
                  Expanded(
                    child: SectionMark(
                      heading,
                      color: _practice == null ? null : GameColors.accentText,
                    ),
                  ),
                  if (compact) ...[
                    const SizedBox(width: HzSpace.s12),
                    _Dots(count: _steps.length, index: _index),
                  ],
                ],
              ),
              const SizedBox(height: HzSpace.s4),
              if (compact)
                Row(
                  children: [
                    Expanded(child: title),
                    buttons,
                  ],
                )
              else
                title,
              // The text stays while the player drives. It once folded away
              // at the first touch, and testers read the smaller card as the
              // next step before they had tried anything. A phone in
              // landscape still folds it: with the text the stage under the
              // card shrank to a strip too thin for the ring.
              if (_practice == null || !compact) ...[
                SizedBox(height: compact ? HzSpace.s2 : HzSpace.s8),
                // Every text of the tutorial is laid out, only this step's
                // shows: the card is as tall as for the longest text and keeps
                // its height from step to step.
                Stack(
                  children: [
                    for (final (i, other) in _steps.indexed)
                      _keep(
                        i == _index,
                        Text(
                          other.text,
                          style: compact ? GameType.callout : GameType.body,
                        ),
                      ),
                  ],
                ),
                SizedBox(height: compact ? HzSpace.s4 : HzSpace.s8),
                _keep(
                  auto,
                  AnimatedBuilder(
                    animation: _auto,
                    builder: (context, _) => LinearProgressIndicator(
                      value: _auto.value,
                      minHeight: HzLine.selection,
                    ),
                  ),
                ),
              ] else
                const SizedBox(height: HzSpace.s2),
              if (!compact) ...[
                const SizedBox(height: HzSpace.s8),
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _Dots(count: _steps.length, index: _index),
                      ),
                    ),
                    const SizedBox(width: HzSpace.s12),
                    buttons,
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Where in the tutorial the player is.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    // Always one line: on a narrow card the row shrinks instead of wrapping.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: resolveMotion(context, HzMotion.base),
              curve: HzMotion.standard,
              margin: EdgeInsets.only(left: i == 0 ? 0 : HzSpace.s4),
              width: i == index ? HzSpace.s16 : HzSpace.s8,
              height: HzSpace.s4,
              decoration: BoxDecoration(
                // The card in view is the selection; the ones read and the
                // ones ahead differ by their line, not by a hue.
                color: i == index
                    ? GameColors.accentText
                    : i < index
                    ? GameColors.lineStrong
                    : GameColors.line,
                borderRadius: BorderRadius.circular(HzRadius.r2),
              ),
            ),
        ],
      ),
    );
  }
}

/// The chips of a tour card, fading in one after the other.
class _Chips extends StatefulWidget {
  const _Chips({required this.chips, super.key});

  final List<TutorialChip> chips;

  @override
  State<_Chips> createState() => _ChipsState();
}

class _ChipsState extends State<_Chips> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // One quick step per chip; nothing to wait for when the platform asks
    // for reduced motion.
    if (_controller.duration == null) {
      _controller
        ..duration = resolveMotion(
          context,
          HzMotion.slow + HzMotion.fast * widget.chips.length,
        )
        ..forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.chips.length;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: HzSpace.s8,
      runSpacing: HzSpace.s8,
      children: [
        for (final (i, chip) in widget.chips.indexed)
          FadeTransition(
            opacity: CurvedAnimation(
              parent: _controller,
              curve: Interval(
                i / (n + 1),
                (i + 2) / (n + 1),
                curve: HzMotion.standard,
              ),
            ),
            child: _Chip(chip: chip),
          ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.chip});

  final TutorialChip chip;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      // Sunken and a little see-through over the moving scene.
      decoration: ShapeDecoration(
        color: GameColors.sunken.withValues(alpha: 0.8),
        shape: GameShapes.chip(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: HzSpace.s12,
          vertical: HzSpace.s8,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The sign keeps the colour the thing has in the field.
            Icon(chip.icon, size: HzIconSize.row, color: chip.color),
            const SizedBox(width: HzSpace.s8),
            Text(chip.label, style: GameType.label),
          ],
        ),
      ),
    );
  }
}
