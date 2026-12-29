// Footer scene: a clock in one ink, in square dots, after Joshua Tree's footer. It tells the real time, the dots lean
// away from the pointer, and a tap on the dial starts a timer there, like a kitchen timer.
// Every dot is wholly ink or wholly paper (ordered dither). 30 pictures a second, only on screen; one a second under reduced motion.
(function () {
  var box = document.querySelector('.foot-scene'), canvas = box && box.querySelector('canvas');
  var ctx = canvas && canvas.getContext('2d');
  if (!ctx) return;
  var out = document.getElementById('footLeft'), say = document.getElementById('footSay'), idle = say.textContent;
  var still = matchMedia('(prefers-reduced-motion: reduce)'), W, H, R, img, px, ink, raf, last = 0;
  var T = Math.PI * 2, BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  var mx = -1e4, my = -1e4, ripples = [];      // the pointer and the taps, in dots
  var end = 0, rang = 0, beeps = 0, tick, ac;  // the timer: when it is up and when it rang

  function size() {
    W = canvas.width = Math.ceil(box.clientWidth / 3); H = canvas.height = Math.ceil(box.clientHeight / 3);
    canvas.style.width = W * 3 + 'px'; canvas.style.height = H * 3 + 'px';   // exactly 3px a dot, or the grid cuts through them
    R = Math.min(H * 0.4, W * 0.36);
    img = ctx.createImageData(W, H); px = new Uint32Array(img.data.buffer);
    var c = getComputedStyle(box).color.match(/\d+/g);
    ink = (255 << 24 | c[2] << 16 | c[1] << 8 | c[0]) >>> 0;   // little endian: ABGR
    draw();
  }
  // distance from x,y to the hand: a line from the middle, `len` long at angle a (0 is twelve)
  function hand(x, y, a, len) {
    var dx = Math.sin(a), dy = -Math.cos(a), t = Math.max(0, Math.min(len, x * dx + y * dy));
    return Math.hypot(x - dx * t, y - dy * t);
  }
  function draw() {
    var now = Date.now(), d = new Date(now), calm = still.matches, time = calm ? 0 : now / 1000 % 1000;
    var s = d.getSeconds() + (calm ? 0 : d.getMilliseconds() / 1000), m = d.getMinutes() + s / 60, h = d.getHours() % 12 + m / 60;
    var wedge = rang ? T : end ? Math.min(1, (end - now) / 36e5) * T : 0;   // the time left, out of an hour
    var flash = rang && (calm || now % 1000 < 500), loud = rang && !calm;
    ripples = ripples.filter(function (p) { return now - p.at < 1200; });
    for (var j = 0; j < H; j++) for (var i = 0; i < W; i++) {
      var ax = i + 0.5 - mx, ay = j + 0.5 - my, md = calm ? 1e4 : Math.hypot(ax, ay), push = md < 40 ? Math.exp(-md * md / 260) * 7 / (md + 1) : 0;
      var x = (i + 0.5 - ax * push - W / 2) / R, y = (j + 0.5 - ay * push - H / 2) / R, r = Math.hypot(x, y), v;
      if (r > 1) {   // rings going out like ticks, gone before the edges; louder when the timer rings
        v = Math.pow(0.5 + 0.5 * Math.cos((r * 2.2 - time * (loud ? 2 : 0.36)) * T), 5) * Math.exp(-(r - 1) * (loud ? 0.4 : 1.2)) * (loud ? 1 : 0.5);
        v *= Math.min(1, j / H * 5, (H - j) / H * 5);
      } else if (r > 0.9) v = 0.72 + 0.28 * Math.sin(Math.atan2(y, x) - time * 0.9);   // rim, a light going round
      else {
        var a = Math.atan2(x, -y), tock = Math.abs(a / T * 12 - Math.round(a / T * 12)) * T / 12 * r;
        v = r > 0.72 && r < 0.84 && tock < 0.028 ? 1 : 0;
        if (r < 0.68 && (a + T) % T < wedge) v = flash ? 0.8 : 0.4;
        if ((!end && (hand(x, y, h / 12 * T, 0.46) < 0.055 || hand(x, y, m / 60 * T, 0.7) < 0.038)) || hand(x, y, s / 60 * T, 0.8) < 0.016 || r < 0.08) v = 1;
      }
      if (md < 40) v += Math.exp(-md * 0.09) * Math.pow(0.5 + 0.5 * Math.cos(md * 0.45 - time * 7), 3) * 0.5;
      for (var k = 0; k < ripples.length; k++) {
        var p = ripples[k], age = (now - p.at) / 1200, off = Math.abs(Math.hypot(i - p.x, j - p.y) - age * 110);
        if (off < 5) v += (1 - off / 5) * (1 - age);
      }
      px[j * W + i] = v > (BAYER[(j & 3) * 4 + (i & 3)] + 0.5) / 16 ? ink : 0;
    }
    ctx.putImageData(img, 0, 0);
  }

  function beep() {
    beeps++;
    if (!ac) return;
    [0, 0.18, 0.36].forEach(function (t) {
      var o = ac.createOscillator(), g = ac.createGain();
      o.frequency.value = 880; g.gain.value = 0.12; o.connect(g); g.connect(ac.destination);
      o.start(ac.currentTime + t); o.stop(ac.currentTime + t + 0.1);
    });
  }
  function stop() {
    clearInterval(tick); end = rang = beeps = 0;
    if (navigator.audioSession) navigator.audioSession.type = 'auto';
    out.textContent = '00:00'; say.textContent = idle; draw();
  }
  function start(min) {
    stop();
    if (navigator.audioSession) navigator.audioSession.type = 'playback';   // or the iPhone silent switch mutes the beep
    var Audio = window.AudioContext || window.webkitAudioContext;
    if (Audio) { ac = ac || new Audio(); ac.resume(); }   // made inside the tap, so it may sound later
    end = Date.now() + min * 60000;
    say.textContent = min + ' minute timer running.';
    tick = setInterval(step, 250); step(); draw();
  }
  function step() {
    var now = Date.now();
    if (!rang) {
      out.textContent = fmtTm(end - now);   // lib.js
      if (now >= end) { rang = now; say.textContent = 'Time\u2019s up.'; beep(); }
    } else if (now - rang > 8000) stop();
    else if (now - rang >= beeps * 1000) beep();
  }

  document.querySelectorAll('.foot-timer button').forEach(function (b) {
    b.addEventListener('click', function () { if (+b.dataset.min) start(+b.dataset.min); else stop(); });
  });
  function spot(e) { var b = canvas.getBoundingClientRect(); return { x: (e.clientX - b.left) / 3, y: (e.clientY - b.top) / 3, at: Date.now() }; }
  function away() { mx = my = -1e4; }
  box.addEventListener('pointermove', function (e) { var p = spot(e); mx = p.x; my = p.y; });
  box.addEventListener('pointerleave', away);
  box.addEventListener('pointercancel', away);
  box.addEventListener('click', function (e) {
    var p = spot(e), dx = p.x - W / 2, dy = p.y - H / 2, r = Math.hypot(dx, dy) / R;
    if (!still.matches) ripples.push(p);
    if (rang) stop();
    else if (r > 0.15 && r <= 1) start(Math.round((Math.atan2(dx, -dy) / T + 1) % 1 * 60) || 60);
  });

  function loop(now) {
    raf = requestAnimationFrame(loop);
    if (now - last < (still.matches ? 1000 : 33)) return;
    last = now; draw();
  }
  size();
  new IntersectionObserver(function (e) { cancelAnimationFrame(raf); if (e[0].isIntersecting) raf = requestAnimationFrame(loop); }).observe(box);
  var w = box.clientWidth;
  addEventListener('resize', function () { if (box.clientWidth !== w) { w = box.clientWidth; size(); } });
  matchMedia('(prefers-color-scheme: dark)').addEventListener('change', size);
})();
