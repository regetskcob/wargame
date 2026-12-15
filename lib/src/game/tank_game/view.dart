part of '../tank_game.dart';

/// What the player sees: screen shake, hit numbers, notices, the weather layer and the camera.
extension TankGameView on TankGame {
  /// Distance from the middle of the screen, to fade out far away sounds.
  double _distanceToView(Vector2 point) =>
      point.distanceTo(camera.viewfinder.position);

  /// How far [point] is from the camera, for the volume of a sound there.
  double soundDistance(Vector2 point) => _distanceToView(point);

  /// Rattles the screen. Strengths add up and fade out within a fraction of
  /// a second. On an Apple Vision Pro the window stays still: a window
  /// shaking in the room makes people feel sick, the red edge of a hit is
  /// enough there.
  void shake(double strength, {bool field = false}) {
    if (!onVision) {
      _shake = min(14.0, _shake + strength);
    }
    Haptics.shake(strength, field: field);
  }

  /// Shakes by [strength], weaker the further [at] is from the middle of the
  /// screen, so far away explosions barely register.
  void shakeAt(Vector2 at, double strength) {
    final distance = _distanceToView(at);
    shake(strength * (1 - (distance / 700).clamp(0.0, 1.0)), field: true);
  }

  /// Leaves a scorched hole in the ground until the round ends.
  void addCrater(Vector2 at, double radius) => _tracks?.addCrater(at, radius);

  /// A tank at [at] took [amount] damage from a shell. [mine] marks hits the
  /// local player dealt or took.
  void showHit(Vector2 at, double amount, {required bool mine, Color? color}) {
    world.add(
      DamageNumber(
        position: at + Vector2(0, -GameConfig.tankRadius),
        amount: amount,
        color: color ?? const Color(0xFFFFE08A),
        mine: mine,
      ),
    );
  }

  /// The local tank was hit.
  void onLocalDamage(Vector2 at, double amount) {
    // On the overview of a duel the whole screen is both players'.
    if (!overview.value) {
      _damageFlash = min(1.0, _damageFlash + 0.35 + amount / 60);
    }
    shake(3 + amount / 4);
    showHit(at, amount, mine: true, color: const Color(0xFFFF6B5A));
  }

  /// Draws one weather layer. render() calls this per layer instead of
  /// looping over [?_passingWeather, ?_weather]: that list crashed the
  /// Android release build with SIGSEGV on the first frame of a round,
  /// while debug builds ran fine.
  void _renderWeather(
    Canvas canvas,
    WeatherLayer layer,
    bool playing,
    PlayerTank? tank,
  ) {
    layer.render(
      canvas,
      Size(canvasSize.x, canvasSize.y),
      camera: camera.viewfinder.position.toOffset(),
      scale: viewScale,
      heading: playing ? tank!.angle : null,
      focus: playing
          ? ((tank!.position - camera.viewfinder.position) * viewScale +
                    canvasSize / 2)
                .toOffset()
          : null,
      // Spectators and the fallen see the whole field, and so does the
      // overview of a duel, which shows both players.
      veil: playing && !overview.value,
    );
  }

  /// Flashes [text] in the middle of the HUD for two seconds.
  void showNotice(String text) {
    _noticeTimer?.cancel();
    notice.value = text;
    _noticeTimer = async.Timer(
      const Duration(seconds: 2),
      () => notice.value = null,
    );
  }

  /// Pixels per world unit. The shorter side of the window always shows the
  /// same stretch of the world, the longer side simply shows more, so the map
  /// fills the whole window without black bars. A defense round looks from
  /// further up, to keep the road and the guns in view.
  ///
  /// The defense field is wider than tall. On an upright phone the short
  /// side alone would show the whole field small with empty space above and
  /// below, so there the field's height fills the screen instead and the
  /// camera follows the tank sideways.
  /// The camera holds still over the whole field: the overview of a duel,
  /// or a replay watched from above.
  bool get wholeMap => overview.value || (replaying.value && replayMap.value);

  double get viewScale {
    final short = min(canvasSize.x, canvasSize.y);
    // An upright phone shows the tank only about 25 points wide, too small
    // to read at arm's length: it looks a bit closer, a tablet does not.
    final uprightPhone =
        canvasSize.y > canvasSize.x && short < GameConfig.phoneShortSide;
    final zoom = onWatch
        ? GameConfig.watchZoom
        : uprightPhone
        ? GameConfig.uprightPhoneZoom
        : 1.0;
    if (defenseMap == null) {
      if (wholeMap) {
        // The round arena with a little of the ground around it.
        return short / ((GameConfig.worldRadius + 60) * 2);
      }
      return zoom * short / GameConfig.viewShortSide;
    }
    if (wholeMap) {
      // The whole field fits, with its border.
      const margin = TankGame._defenseMargin;
      return min(
        canvasSize.x / (DefenseMap.halfWidth * 2 + margin * 2),
        canvasSize.y / (DefenseMap.halfHeight * 2 + margin * 2),
      );
    }
    // The defense field already fills an upright phone from top to bottom.
    return (onWatch ? GameConfig.watchZoom : 1.0) *
        max(
          short / GameConfig.defenseViewShortSide,
          canvasSize.y /
              (DefenseMap.halfHeight * 2 + TankGame._defenseMargin * 2),
        );
  }

  /// [rect] (screen pixels) of a menu or card lies over the field, or
  /// no longer does when null. See [CoverReport].
  void setCover(Object key, Rect? rect) {
    if (rect == null) {
      _covers.remove(key);
    } else {
      _covers[key] = rect;
    }
  }

  /// Where on the screen, from 0 at the top to 1 at the bottom, the camera
  /// holds what it follows: the middle of the largest stretch of the middle
  /// column that no menu or card covers. Menus over the middle hid the
  /// tank: the build panel the very spot it builds on, the countdown the
  /// tank at the start. On a touch screen the sticks keep the bottom.
  double sightLine() {
    final height = size.y;
    if (height <= 0 || _covers.isEmpty) {
      return 0.5;
    }
    final middle = size.x / 2;
    final bottom = touchMode.value ? height - 220 : height;
    final blocked = [
      for (final rect in _covers.values)
        if (rect.left < middle + 40 && rect.right > middle - 40)
          (max(0.0, rect.top - 24), min(bottom, rect.bottom + 24)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    if (blocked.isEmpty) {
      return 0.5;
    }
    var best = (0.0, 0.0);
    var from = 0.0;
    for (final (top, end) in blocked) {
      if (top - from > best.$2 - best.$1) {
        best = (from, top);
      }
      from = max(from, end);
    }
    if (bottom - from > best.$2 - best.$1) {
      best = (from, bottom);
    }
    // Nowhere free enough to matter: stay in the middle.
    if (best.$2 - best.$1 < 80) {
      return 0.5;
    }
    return ((best.$1 + best.$2) / 2 / height).clamp(0.2, 0.8);
  }

  /// Eases the camera towards [sightLine], so a menu opening moves the
  /// field along instead of making it jump.
  void _keepInSight(double dt) {
    final target = sightLine();
    // The bounds hold the point the camera follows; with that point lower
    // on the screen they must give way at the top, or a tank by the upper
    // edge stayed under the menu the line should move it out of.
    if ((target - _fittedSight).abs() > 0.01) {
      _fittedSight = target;
      _fitCamera();
    }
    final now = camera.viewfinder.anchor.y;
    if ((target - now).abs() < 0.002) {
      return;
    }
    final next = now + (target - now) * min(1.0, dt * 8);
    camera.viewfinder.anchor = Anchor(0.5, next);
  }

  /// Zooms for the current round. In a defense round the camera also stays
  /// over the field, instead of showing the dark beyond the border when the
  /// player stands at the base near the edge.
  void _fitCamera() {
    final scale = viewScale;
    camera.viewfinder.zoom = scale;
    if (wholeMap) {
      // Held still over the middle of the field.
      camera
        ..stop()
        ..setBounds(null);
      camera.viewfinder.position = Vector2.zero();
      return;
    }
    if (defenseMap == null || scale <= 0) {
      camera.setBounds(null);
      return;
    }
    const margin = TankGame._defenseMargin;
    // On a desktop the mini map fills the lower right corner, right where
    // the base stands at the end of the road. The camera may go that far
    // past the edge, so the base and the tank by it come out from under it.
    final hud = touchMode.value ? 0.0 : TankGame._hudReserve / scale;
    final dx = max(
      1.0,
      DefenseMap.halfWidth + margin + hud - canvasSize.x / 2 / scale,
    );
    final dy = max(
      1.0,
      DefenseMap.halfHeight + margin - canvasSize.y / 2 / scale,
    );
    // The defense panel sits in the top right on phones and tablets and in
    // the lower left on a desktop, next to the mini map. A tank at that edge
    // of the field drove under it, hiding the way and the crates there, so
    // the camera may go past the edge by the panel's height.
    final context = buildContext;
    final safeTop = context == null ? 0.0 : MediaQuery.paddingOf(context).top;
    final top = touchMode.value
        ? (safeTop + TankGame._topHudReserve) / scale
        : 0.0;
    final bottom = touchMode.value ? 0.0 : TankGame._hudReserve / scale;
    // Off the middle by the sight line ([sightLine]).
    final lift = (_fittedSight - 0.5) * canvasSize.y / scale;
    camera.setBounds(
      Rectangle.fromLTRB(
        -dx,
        -dy - top - max(0.0, lift),
        dx,
        dy + bottom + max(0.0, -lift),
      ),
    );
  }

  /// Vision Pro: the spot the player looked at when pinching, in global
  /// pixels, aims the turret like the mouse does. The game fills the window
  /// there, so global and widget pixels agree.
  void lookAt(Offset at) => pointer = Vector2(at.dx, at.dy);

  /// World position the mouse points at.
  Vector2? pointerWorld() {
    final screen = pointer;
    final canvas = canvasSize;
    if (screen == null || canvas.x <= 0 || canvas.y <= 0) {
      return null;
    }
    return camera.viewfinder.position + (screen - canvas / 2) / viewScale;
  }
}
