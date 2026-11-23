// Hero: one giant Tocks dial behind the copy, on your local time. The sweep hand glides every frame like the app's;
// under reduced motion it ticks once a second. One surface, never a card wall.
(function () {
  var svg = document.getElementById('dial'); if (!svg) return;
  var NS = 'http://www.w3.org/2000/svg', still = matchMedia('(prefers-reduced-motion: reduce)').matches;
  var sv = function (t, a) { var e = svg.appendChild(document.createElementNS(NS, t)); for (var k in a) e.setAttribute(k, a[k]); return e; };
  sv('circle', { class: 'face', cx: 500, cy: 500, r: 480 });
  for (var i = 0; i < 60; i++) {
    var a = i * Math.PI / 30, big = i % 5 === 0, r0 = big ? 410 : 440;
    sv('line', { class: big ? 'tick big' : 'tick', x1: 500 + Math.sin(a) * r0, y1: 500 - Math.cos(a) * r0, x2: 500 + Math.sin(a) * 460, y2: 500 - Math.cos(a) * 460 });
  }
  var h = sv('line', { class: 'h', x1: 500, y1: 500, x2: 500, y2: 250 }), m = sv('line', { class: 'm', x1: 500, y1: 500, x2: 500, y2: 120 }),
      s = sv('line', { class: 's', x1: 500, y1: 570, x2: 500, y2: 70 });
  sv('circle', { class: 'hub', cx: 500, cy: 500, r: 14 });
  var rot = function (el, deg) { el.setAttribute('transform', 'rotate(' + deg.toFixed(2) + ' 500 500)'); };
  function draw() {
    var d = new Date(), sec = d.getSeconds() + (still ? 0 : d.getMilliseconds() / 1000), min = d.getMinutes() + sec / 60;
    rot(s, sec * 6); rot(m, min * 6); rot(h, (d.getHours() % 12) * 30 + min / 2);
  }
  draw();
  if (still) setInterval(draw, 1000);
  else (function loop() { draw(); requestAnimationFrame(loop); })();
})();

// Hero parallax: the dial drifts at 0.45, the copy lifts at 0.2 and fades. Off under reduced motion.
(function () {
  var bg = document.querySelector('.hero-bg'), copy = document.querySelector('.hero-copy');
  if (!bg || matchMedia('(prefers-reduced-motion: reduce)').matches) return;
  var t = 0;
  addEventListener('scroll', function () {
    if (t) return;
    t = requestAnimationFrame(function () {
      t = 0; var y = scrollY, h = innerHeight; if (y > h * 1.2) return;
      bg.style.setProperty('--py', (y * .45) + 'px');
      copy.style.transform = 'translate3d(0,' + (y * .2) + 'px,0)'; copy.style.opacity = Math.max(0, 1 - y / (h * .7));
    });
  }, { passive: true });
})();
