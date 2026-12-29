// Footer scene: a clock in one ink, telling the real time, in square dots. After Joshua Tree's footer.
// Every dot is wholly ink or wholly paper (ordered dither). 30 pictures a second, only on screen; one a second under reduced motion.
(function () {
  var box = document.querySelector('.foot-scene'), canvas = box && box.querySelector('canvas');
  var ctx = canvas && canvas.getContext('2d');
  if (!ctx) return;
  var still = matchMedia('(prefers-reduced-motion: reduce)'), W, H, img, px, ink, on = false, raf, last = 0;
  var BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
  function size() {
    W = canvas.width = Math.ceil(box.clientWidth / 3); H = canvas.height = Math.ceil(box.clientHeight / 3);
    canvas.style.width = W * 3 + 'px'; canvas.style.height = H * 3 + 'px';   // exactly 3px a dot, or the grid cuts through them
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
    var d = new Date(), s = d.getSeconds() + (still.matches ? 0 : d.getMilliseconds() / 1000);
    var m = d.getMinutes() + s / 60, h = d.getHours() % 12 + m / 60, time = still.matches ? 0 : d.getTime() / 1000 % 1000;
    var T = Math.PI * 2, R = Math.min(H * 0.4, W * 0.36);
    for (var j = 0; j < H; j++) for (var i = 0; i < W; i++) {
      var x = (i + 0.5 - W / 2) / R, y = (j + 0.5 - H / 2) / R, r = Math.hypot(x, y), v;
      if (r > 1) {   // rings going out like ticks, gone before the edges
        v = Math.pow(0.5 + 0.5 * Math.cos((r * 2.2 - time * 0.36) * T), 5) * Math.exp(-(r - 1) * 1.2) * 0.5;
        v *= Math.min(1, j / H * 5, (H - j) / H * 5);
      } else if (r > 0.9) v = 0.72 + 0.28 * Math.sin(Math.atan2(y, x) - time * 0.9);   // rim, a light going round
      else {
        var a = Math.atan2(x, -y), tick = Math.abs(a / T * 12 - Math.round(a / T * 12)) * T / 12 * r;
        v = r > 0.72 && r < 0.84 && tick < 0.028 ? 1 : 0;
        if (hand(x, y, h / 12 * T, 0.46) < 0.055 || hand(x, y, m / 60 * T, 0.7) < 0.038 || hand(x, y, s / 60 * T, 0.8) < 0.016 || r < 0.08) v = 1;
      }
      px[j * W + i] = v > (BAYER[(j & 3) * 4 + (i & 3)] + 0.5) / 16 ? ink : 0;
    }
    ctx.putImageData(img, 0, 0);
  }
  function loop(now) {
    raf = requestAnimationFrame(loop);
    if (now - last < (still.matches ? 1000 : 33)) return;
    last = now; draw();
  }
  size();
  new IntersectionObserver(function (e) { on = e[0].isIntersecting; cancelAnimationFrame(raf); if (on) raf = requestAnimationFrame(loop); }).observe(box);
  var w = box.clientWidth;
  addEventListener('resize', function () { if (box.clientWidth !== w) { w = box.clientWidth; size(); } });
  matchMedia('(prefers-color-scheme: dark)').addEventListener('change', size);
})();
