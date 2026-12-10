// The battlefield behind the landing page, the same world as behind the
// start page of the app (lib/src/ui/widgets/start_backdrop.dart): the
// forest ground from above with patches and trees, and a few vehicles on
// patrol. The vehicles are the game's own, drawn into a sheet by
// tool/site/backdrop_sprites.sh; this script only moves them.
//
// The patrols keep to the ground the page leaves open: it measures the
// name, the plate and the devices at the foot and lays one round into each
// open stretch (the sides on a wide screen, the strips above and below on a
// phone). With reduced motion the scene stands still.
(function () {
  var canvas = document.querySelector('.pz-field');
  if (!canvas || !canvas.getContext) return;
  var ctx = canvas.getContext('2d');

  // MapTheme.forest and GameConfig.tankColors of the game.
  var GROUND = '#424F29';
  var PATCHES = ['#4A5A2E', '#3A4724', '#5C5436', '#2B3320'];
  var RING = 'rgba(92, 75, 50, 0.13)';
  var TREE_OUTER = '#1F3318';
  var TREE_INNER = '#2E4A22';

  // The sheet of backdrop_sprites_test.dart: a row per vehicle, a column
  // per turret angle from -SWEEP to +SWEEP, the vehicle's square of TANK
  // pixels in the middle of each CELL.
  var CELL = 192, TANK = 104, FRAMES = 9, SWEEP = 0.6;

  // One round of the slowest patrol, in milliseconds; laps per round and
  // where on its round each vehicle starts, as on the start page.
  var ROUND = 90000;
  var KINDS = [
    { row: 0, laps: 2, start: 0.1 },
    { row: 1, laps: -1, start: 0.55 },
    { row: 2, laps: 3, start: 0.8 }
  ];

  var quiet = window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)');
  var sheet = new Image();
  var ground = document.createElement('canvas');
  var patrols = [];
  var width = 0, height = 0, ratio = 1, tank = 40;

  // The same patches and trees on every visit: a small seeded generator.
  function seeded(seed) {
    return function () {
      seed |= 0; seed = (seed + 0x6D2B79F5) | 0;
      var t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  function rect(el) {
    if (!el) return null;
    var r = el.getBoundingClientRect();
    return r.width && r.height ? r : null;
  }

  // The open stretches between what the page shows: left and right of the
  // name and the plate, above them and between them and the devices.
  function openGround() {
    var nav = rect(document.querySelector('.hz-horizon'));
    var head = rect(document.querySelector('.pz-head'));
    var plate = rect(document.querySelector('.pz-plate'));
    var devices = rect(document.querySelector('.pz-devices img'));
    var top = nav && nav.top < height / 2 ? nav.bottom : 0;
    var bottom = devices ? devices.top + devices.height * 0.25 : height;
    if (nav && nav.top >= height / 2) bottom = Math.min(bottom, nav.top);
    var blocks = [head, plate].filter(Boolean);
    var left = Math.min.apply(null, blocks.map(function (b) { return b.left; }).concat(width));
    var right = Math.max.apply(null, blocks.map(function (b) { return b.right; }).concat(0));
    var upper = Math.min.apply(null, blocks.map(function (b) { return b.top; }).concat(bottom));
    var lower = Math.max.apply(null, blocks.map(function (b) { return b.bottom; }).concat(top));
    var gap = tank * 0.4;
    return [
      { x: 0, y: top, w: left - gap, h: bottom - top },
      { x: right + gap, y: top, w: width - right - gap, h: bottom - top },
      { x: 0, y: top, w: width, h: upper - top - gap },
      { x: 0, y: lower + gap, w: width, h: bottom - lower - gap }
    ].filter(function (r) {
      return r.w >= tank * 3 && r.h >= tank * 1.2;
    }).sort(function (a, b) { return b.w * b.h - a.w * a.h; });
  }

  // Fewer open stretches than vehicles: the largest is cut along its
  // longer side, one piece for itself and one for each vehicle left over.
  function share(free) {
    if (!free.length || free.length >= KINDS.length) return free;
    var big = free[0], n = KINDS.length - free.length + 1, parts = [];
    for (var i = 0; i < n; i++) {
      parts.push(big.w >= big.h
        ? { x: big.x + big.w * i / n, y: big.y, w: big.w / n, h: big.h }
        : { x: big.x, y: big.y + big.h * i / n, w: big.w, h: big.h / n });
    }
    return parts.concat(free.slice(1));
  }

  function layOut() {
    var free = share(openGround());
    var margin = tank * 0.7;
    patrols = [];
    KINDS.forEach(function (kind, i) {
      var area = free[i];
      if (!area) return;
      patrols.push({
        kind: kind,
        x: area.x + area.w / 2,
        y: area.y + area.h / 2,
        rx: Math.max(tank * 0.5, area.w / 2 - margin),
        ry: Math.max(tank * 0.15, area.h / 2 - margin)
      });
    });
  }

  function paintGround() {
    ground.width = Math.round(width * ratio);
    ground.height = Math.round(height * ratio);
    var g = ground.getContext('2d');
    g.setTransform(ratio, 0, 0, ratio, 0, 0);
    g.fillStyle = GROUND;
    g.fillRect(0, 0, width, height);
    var random = seeded(1916);
    g.globalAlpha = 0.55;
    for (var i = 0; i < 26; i++) {
      var x = random() * width, y = random() * height;
      g.fillStyle = PATCHES[i % PATCHES.length];
      g.beginPath();
      g.ellipse(x, y, (80 + random() * 180) / 2, (50 + random() * 110) / 2, 0, 0, Math.PI * 2);
      g.fill();
    }
    g.globalAlpha = 1;
    // The worn track of each patrol, under the trees and the vehicles.
    g.strokeStyle = RING;
    g.lineWidth = tank * 0.62;
    patrols.forEach(function (p) {
      g.beginPath();
      g.ellipse(p.x, p.y, p.rx, p.ry, 0, 0, Math.PI * 2);
      g.stroke();
    });
    // Trees, clear of the patrols' band, so no vehicle drives through a
    // crown. The more ground, the more trees.
    var trees = Math.round(34 * Math.max(1, width * height / (1280 * 800)));
    for (var j = 0; j < trees; j++) {
      var tx = random() * width, ty = random() * height, r = 12 + random() * 16;
      var margin = tank * 0.5 + r;
      var inBand = patrols.some(function (p) {
        return Math.abs(tx - p.x) < p.rx + margin && Math.abs(ty - p.y) < p.ry + margin;
      });
      if (inBand) continue;
      g.fillStyle = TREE_OUTER;
      g.beginPath(); g.arc(tx, ty, r, 0, Math.PI * 2); g.fill();
      g.fillStyle = TREE_INNER;
      g.beginPath(); g.arc(tx, ty, r * 0.6, 0, Math.PI * 2); g.fill();
    }
  }

  function draw(now) {
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.drawImage(ground, 0, 0);
    if (!sheet.complete || !sheet.naturalWidth) return;
    ctx.setTransform(ratio, 0, 0, ratio, 0, 0);
    var clock = (now % ROUND) / ROUND;
    var scale = tank / TANK;
    patrols.forEach(function (p) {
      var k = p.kind;
      var angle = (clock * k.laps + k.start) * Math.PI * 2;
      var x = p.x + Math.cos(angle) * p.rx;
      var y = p.y + Math.sin(angle) * p.ry;
      // The way it drives: the tangent, turned around for the other way.
      var way = k.laps < 0 ? -1 : 1;
      var dx = -Math.sin(angle) * p.rx * way;
      var dy = Math.cos(angle) * p.ry * way;
      var turret = Math.sin(angle * 3 + k.start * 7) * SWEEP;
      var frame = Math.round((turret + SWEEP) / (2 * SWEEP) * (FRAMES - 1));
      ctx.save();
      ctx.translate(x, y);
      // The game's angles: 0 points up, positive turns clockwise.
      ctx.rotate(Math.atan2(dx, -dy));
      ctx.drawImage(sheet, frame * CELL, k.row * CELL, CELL, CELL,
        -CELL * scale / 2, -CELL * scale / 2, CELL * scale, CELL * scale);
      ctx.restore();
    });
  }

  var running = false;
  function tick(now) {
    draw(now);
    if (running) requestAnimationFrame(tick);
  }

  function start() {
    var still = quiet && quiet.matches;
    if (still) {
      running = false;
      draw(0);
    } else if (!running) {
      running = true;
      requestAnimationFrame(tick);
    }
  }

  function resize() {
    width = window.innerWidth;
    height = window.innerHeight;
    ratio = Math.min(window.devicePixelRatio || 1, 2);
    canvas.width = Math.round(width * ratio);
    canvas.height = Math.round(height * ratio);
    tank = Math.max(34, Math.min(58, Math.min(width, height) * 0.1));
    layOut();
    paintGround();
    draw(performance.now());
  }

  var pending = 0;
  function later() {
    cancelAnimationFrame(pending);
    pending = requestAnimationFrame(resize);
  }

  sheet.onload = function () { draw(performance.now()); };
  sheet.src = canvas.getAttribute('data-tanks');
  resize();
  start();
  addEventListener('resize', later);
  // Fonts and the name's picture move the plate once they arrive.
  if (window.ResizeObserver) {
    var watched = document.querySelector('.pz-front');
    if (watched) new ResizeObserver(later).observe(watched);
  }
  if (quiet && quiet.addEventListener) quiet.addEventListener('change', start);
})();
