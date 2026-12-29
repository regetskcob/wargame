// The battlefield in the opening of the landing page (layouts/home.html) and the
// row of vehicles below it. Without this script the page shows the first tank.
(function () {
  var find = function (sel, from) { return (from || document).querySelector(sel); };
  var all = function (sel, from) { return Array.prototype.slice.call((from || document).querySelectorAll(sel)); };

  // The vehicles in a row: say what the picked one is like.
  var row = find('[data-reihe]');
  if (row) {
    var things = all('.figuren button', row);
    things.forEach(function (b) {
      b.addEventListener('click', function () {
        things.forEach(function (o) { o.setAttribute('aria-pressed', String(o === b)); });
        find('.sagt strong', row).textContent = b.dataset.name;
        find('.sagt span', row).textContent = b.dataset.text;
      });
    });
  }

  // The battlefield: the tank drives to the pointer and leaves
  // its tracks, a click fires. Nothing runs while it stands still.
  var field = find('[data-feld]');
  if (field) {
    var tank = find('.panzer', field), canvas = find('canvas', field), ink = canvas.getContext('2d');
    var W, H, x, y0, angle = -0.42, goal = null, speed = 1.5, trail = [], shells = [], puffs = [], running = false, last = 0;
    var size = function () {
      var d = Math.min(2, devicePixelRatio || 1); W = field.clientWidth; H = field.clientHeight;
      canvas.width = W * d; canvas.height = H * d; ink.setTransform(d, 0, 0, d, 0, 0);
      if (x === undefined) { x = W * (W < 700 ? 0.6 : 0.72); y0 = H * (W < 700 ? 0.82 : 0.6); }
      x = Math.min(x, W - 40); y0 = Math.min(y0, H - 40);
      place(); paint();
    };
    var place = function () { tank.style.transform = 'translate(' + (x - tank.offsetWidth / 2) + 'px,' + (y0 - tank.offsetHeight / 2) + 'px) rotate(' + angle + 'rad)'; };
    var paint = function () {
      ink.clearRect(0, 0, W, H);
      ink.strokeStyle = 'rgba(255, 179, 0, .9)'; ink.lineWidth = 5;
      ink.beginPath(); ink.arc(W * 0.6, H * 0.55, Math.max(W, H) * 0.56, 0, 7); ink.stroke();
      ink.fillStyle = 'rgba(80, 52, 14, .26)';
      trail.forEach(function (t) { ink.save(); ink.translate(t[0], t[1]); ink.rotate(t[2]); var s = tank.offsetWidth / 190; ink.fillRect(-2, -36 * s, 5, 15 * s); ink.fillRect(-2, 21 * s, 5, 15 * s); ink.restore(); });
      ink.fillStyle = '#231804';
      shells.forEach(function (s) { ink.beginPath(); ink.arc(s.x, s.y, 5, 0, 7); ink.fill(); });
      puffs.forEach(function (p) { ink.fillStyle = 'rgba(255, 179, 0, ' + (1 - p.t) + ')'; ink.beginPath(); ink.arc(p.x, p.y, 10 + 46 * p.t, 0, 7); ink.fill(); });
    };
    var tick = function (now) {
      var dt = Math.min(0.05, (now - last) / 1000); last = now;
      var busy = false;
      if (goal) {
        var dx = goal[0] - x, dy = goal[1] - y0, far = Math.hypot(dx, dy);
        if (far > 70) {
          var turn = Math.atan2(dy, dx) - angle; turn = Math.atan2(Math.sin(turn), Math.cos(turn));
          angle += Math.max(-3 * dt, Math.min(3 * dt, turn));
          var go = 210 * speed * dt * Math.max(0, Math.cos(turn));
          x += Math.cos(angle) * go; y0 += Math.sin(angle) * go; busy = true;
          var end = trail[trail.length - 1];
          if (!end || Math.hypot(end[0] - x, end[1] - y0) > 11) { trail.push([x, y0, angle]); if (trail.length > 260) trail.shift(); }
          place();
        }
      }
      shells = shells.filter(function (s) {
        s.x += Math.cos(s.a) * 900 * dt; s.y += Math.sin(s.a) * 900 * dt; s.left -= 900 * dt;
        if (s.left <= 0) puffs.push({ x: s.x, y: s.y, t: 0 });
        return s.left > 0;
      });
      puffs = puffs.filter(function (p) { p.t += dt * 2.2; return p.t < 1; });
      busy = busy || shells.length > 0 || puffs.length > 0;
      paint();
      running = busy;
      if (busy) requestAnimationFrame(tick);
    };
    var wake = function () { if (!running) { running = true; last = performance.now(); requestAnimationFrame(tick); } };
    var spot = function (e) { var b = field.getBoundingClientRect(); return [e.clientX - b.left, e.clientY - b.top]; };
    var calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
    field.addEventListener('pointermove', function (e) { if (e.pointerType === 'mouse' && !calm) { goal = spot(e); wake(); } });
    field.addEventListener('click', function (e) {
      if (e.target.closest('a, button')) return;
      var p = spot(e), a = Math.atan2(p[1] - y0, p[0] - x);
      if (e.pointerType !== 'mouse') goal = p; else angle = a;
      shells.push({ x: x + Math.cos(a) * 60, y: y0 + Math.sin(a) * 60, a: a, left: Math.max(30, Math.hypot(p[0] - x, p[1] - y0) - 60) });
      place(); wake();
    });
    all('.garage button').forEach(function (b) {
      b.addEventListener('click', function () { tank.src = find('img', b).src; speed = Number(b.dataset.tempo); });
    });
    tank.complete ? size() : tank.addEventListener('load', size, { once: true });
    addEventListener('resize', size);
  }
})();
