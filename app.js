// Nightstand: giant clock, screen kept awake, red after 22:00 until 07:00.
let wakeLock;
async function openStand() {
  $('stand').hidden = false; chimed = new Date().getHours(); drawStand(new Date());
  try { wakeLock = await navigator.wakeLock?.request('screen'); } catch {}
  try { await document.documentElement.requestFullscreen?.(); } catch {}
}
function closeStand() {
  $('stand').hidden = true; wakeLock?.release?.(); wakeLock = null;
  if (document.fullscreenElement) document.exitFullscreen?.().catch(() => {});
}
// Four faces like StandBy (Digits, Analog, Sun Dial, World), a dim slider, and a slow drift so a screen left on all night does not burn in.
ticksInto($('standTicks'));
function drawStand(now) {
  if ($('stand').hidden) return;
  if (store.get('standChime', false) && now.getMinutes() === 0 && chimed !== now.getHours()) { chimed = now.getHours(); play('Chimes', 0.12); }
  const h = now.getHours(), face = store.get('standFace', 'digits'), [dx, dy] = drift(Math.floor(now / 60000));
  $('stand').classList.toggle('night', h >= 22 || h < 7);
  $('stand').dataset.face = face;
  $('standFace').style.transform = `translate(${dx}px, ${dy}px)`;
  $('standFace').style.opacity = store.get('standDim', 100) / 100;
  $('standAnalog').toggleAttribute('hidden', face !== 'analog'); $('standSun').toggleAttribute('hidden', face !== 'sun');   // SVG has no .hidden property
  $('standWorld').toggleAttribute('hidden', face !== 'world');
  if (face === 'world') {
    // World: every city as a dot, bright where the sun is up, and you.
    if (!$('standDots').children.length) $('standDots').innerHTML = $('standLit').innerHTML = $('mapDots').innerHTML;
    $('standDayPath').setAttribute('d', dayPath(now));
    if (HERE) { $('standHere').setAttribute('cx', (HERE[1] + 180).toFixed(1)); $('standHere').setAttribute('cy', (90 - HERE[0]).toFixed(1)); }
  }
  document.querySelectorAll('[data-face]').forEach(b => b.setAttribute('aria-checked', b.dataset.face === face));
  $('standTime').textContent = hm.format(now).replace(/\s?[AP]M$/i, '');
  if (face === 'flip') {
    const cards = $('standTime').textContent.split(/[:.]/), el = $('standFlip');
    if (el.children.length !== cards.length) el.innerHTML = cards.map(() => '<span class="card"></span>').join('');
    cards.forEach((c, i) => { const k = el.children[i]; if (k.textContent !== c) { k.textContent = c; k.classList.remove('turn'); void k.offsetWidth; k.classList.add('turn'); } });
  }
  $('standH').setAttribute('transform', `rotate(${(h % 12 + now.getMinutes() / 60) * 30})`);
  $('standM').setAttribute('transform', `rotate(${now.getMinutes() * 6})`);
  const p = dialPoint(now, HERE?.[0], HERE?.[1]);
  $('standDot').setAttribute('cx', p.x.toFixed(1)); $('standDot').setAttribute('cy', p.y.toFixed(1)); $('standDot').classList.toggle('moon', !p.day);
  const next = nextAlarm(now);
  $('standWhat').textContent = `${shortDate.format(now)}${next ? ` · Alarm ${hm.format(next.at)}` : ''}`;
}
$('standOpen').onclick = openStand;
$('stand').onclick = (e) => { if (!e.target.closest('#standBar')) closeStand(); };
$('standBar').onclick = (e) => { const f = e.target.closest('[data-face]'); if (f) { store.set('standFace', f.dataset.face); drawStand(new Date()); } };
// Hourly chime, like Flip Clock: a soft Chimes on the hour while the nightstand is up. Off until you turn it on.
let chimed = -1;
const showChime = () => $('standChime').setAttribute('aria-pressed', store.get('standChime', false));
showChime();
$('standChime').onclick = () => { store.set('standChime', !store.get('standChime', false)); showChime(); };
$('standDim').value = store.get('standDim', 100);
$('standDim').oninput = () => { store.set('standDim', +$('standDim').value); drawStand(new Date()); };
addEventListener('keydown', (e) => { if (e.key === 'Escape' && !$('stand').hidden) closeStand(); });
document.addEventListener('visibilitychange', async () => { if (!$('stand').hidden && document.visibilityState === 'visible') try { wakeLock = await navigator.wakeLock?.request('screen'); } catch {} });

// One loop drives everything; the stopwatch needs frames, the rest only seconds.
let lastSec = -1;
function everySecond(now) { drawClock(now); drawStand(now); tickTimers(); checkAlarms(now); if (now.getSeconds() === 0 && !worldEditing) drawZones(); }
function frame() {
  const now = new Date();
  if (!$('world').hidden) drawSweep(now);
  if (!$('stopwatch').hidden) drawSw();
  if (now.getSeconds() !== lastSec) { lastSec = now.getSeconds(); everySecond(now); }
  requestAnimationFrame(frame);
}
// rAF stalls in background tabs; this keeps alarms and timers firing there.
setInterval(() => { const now = new Date(); tickTimers(); checkAlarms(now); }, 1000);
$('ver').textContent = VERSION;
$('langPick').innerHTML = Object.entries(LANG_NAMES).map(([k, n]) => `<option value="${k}"${k === LANG ? ' selected' : ''}>${n}</option>`).join('');
$('langPick').onchange = () => { store.set('lang', $('langPick').value); location.reload(); };
$('settingsOpen').onclick = () => $('settingsSheet').showModal();

// Any colour as the accent; Reset goes back to the brand blue in tokens.css.
function drawAccent() {
  const hex = store.get('accent', null), t = tint(hex), root = document.documentElement;
  root.classList.toggle('tinted', !!t);
  if (t) for (const [k, v] of Object.entries(t)) root.style.setProperty(`--tint-${k}`, v);
  $('accentPick').value = t ? hex : '#0a5fd6'; $('accentReset').hidden = !t;
}
$('accentPick').oninput = () => { store.set('accent', $('accentPick').value); drawAccent(); };
$('accentReset').onclick = () => { store.set('accent', null); drawAccent(); };
drawAccent();

// Hide switches: everything marked data-f in app.html goes with its feature.
const FEATURES = { world: 'World Clock', stopwatch: 'Stopwatch', timer: 'Timers', nightstand: 'Nightstand', plan: 'Plan across cities', sleep: 'Sleep | Wake Up', sounds: 'Sleep Sounds', check: 'Wake Up Check', intervals: 'Intervals', speak: 'Speak', recents: 'Recents', routines: 'Routines', countdowns: 'Countdowns' };
$('features').innerHTML = Object.entries(FEATURES).map(([f, name]) => `<label class="row"><span class="grow label">${tr(name)}</span><input type="checkbox" class="switch" data-show="${f}"${hides(f) ? '' : ' checked'}></label>`).join('');
function drawHidden() {
  document.querySelectorAll('[data-f]').forEach(el => el.classList.toggle('gone', hides(el.dataset.f)));
  $('alarmOther').hidden = hides('sleep') && hides('sounds');
  $(hides('world') ? 'alarms' : 'world').querySelector('.tools').append($('settingsOpen'));   // Settings lives on World Clock; with that tab hidden, on Alarms
}
$('features').onchange = (e) => {
  const f = e.target.dataset.show, off = !e.target.checked;
  store.set('hidden', Object.keys(FEATURES).filter(k => k === f ? off : hides(k)));
  // Nothing hidden keeps running: the sleep alarm goes off, noise stops, timers go quiet.
  if (off && f === 'sleep') { sleep.on = false; store.set('sleep', sleep); drawAlarms(); }
  if (off && f === 'sounds') nzStop();
  if (off && f === 'speak') { store.set('tmSpeak', false); $('tmSpeak').checked = false; }
  if (off && f === 'plan') { $('scrub').value = 0; drawZones(); }
  drawHidden(); show(tabNow());
};
drawHidden();

// Backup: export everything to one file, import it on another device.
$('exportBtn').onclick = () => {
  const a = document.createElement('a');
  a.href = URL.createObjectURL(new Blob([makeBackup({ alarms, sleep, zones, recents, presets, countdowns, routines })], { type: 'application/json' }));
  a.download = `tocks-backup-${new Date().toISOString().slice(0, 10)}.json`; a.click(); URL.revokeObjectURL(a.href);
  toast(tr('Backup saved'));
};
$('importBtn').onclick = () => $('importFile').click();
$('importFile').onchange = async () => {
  const f = $('importFile').files[0]; $('importFile').value = ''; if (!f) return;
  try {
    const d = parseBackup(await f.text());
    if (d.sleep && hides('sleep')) d.sleep.on = false;   // a hidden alarm must not ring
    Object.entries(d).forEach(([k, v]) => store.set(k, v));
    toast(tr('Restored {0} alarms and {1} cities', d.alarms?.length ?? 0, d.zones?.length ?? 0)); setTimeout(() => location.reload(), 900);
  } catch (err) { toast(err.message); }
};

// Keys, like the Mac app. Plain keys only while nothing is being typed; Command or Control digits in the installed app.
$('keysBtn').onclick = () => $('keysSheet').showModal();
const TABS = ['world', 'alarms', 'stopwatch', 'timer'], tabNow = () => TABS.find(t => !$(t).hidden);
addEventListener('keydown', (e) => {
  if (e.target.closest('input, select, textarea') || document.querySelector('dialog[open]') || !$('ringing').hidden || e.altKey) return;
  const digit = '1234'.indexOf(e.key);
  if (digit >= 0 && (e.metaKey || e.ctrlKey)) { e.preventDefault(); return show(TABS[digit]); }
  if (e.metaKey || e.ctrlKey) return;
  if (digit >= 0) return show(TABS[digit]);
  const k = e.key.toLowerCase(), tab = tabNow();
  if (k === 'n') { e.preventDefault(); tab === 'alarms' ? openAlarm(-1) : tab === 'world' ? $('citySearch').focus() : (show('timer'), $('tmH').focus()); }
  else if (k === 'e') (tab === 'alarms' ? $('alarmEdit') : $('worldEdit')).click();
  else if (k === 's' && $('stand').hidden && !hides('nightstand')) openStand();
  else if (e.key === ',') $('settingsSheet').showModal();
  else if (e.key === '?') $('keysSheet').showModal();
});

// Links that do things: #timer=10m, #alarm=07:30&label=Gym, #tab=alarms. Shortcuts and bookmarks can drive it.
function runHash() {
  const a = parseHash(location.hash); if (!location.hash) return;
  history.replaceState(null, '', location.pathname + location.search);
  if (!a) return toast(tr('That link does not do anything'));
  if (a.tab) show(a.tab);
  if (a.timer) { show('timer'); startTimer(a.timer, a.label, 'Radar'); toast(tr('Timer for {0}', fmtDur(a.timer))); }
  if (a.alarm) {
    show('alarms');
    if (alarms.some(x => x.time === a.alarm && x.on && !x.days.length)) return toast(tr('Alarm at {0} is already set', hmOf(a.alarm)));
    alarms.push({ time: a.alarm, days: [], label: a.label, sound: 'Radar', snooze: true, snoozeMin: 9, on: true, last: '' });
    alarms.sort((x, y) => x.time.localeCompare(y.time)); saveAlarms(); drawAlarms();
    toast(tr('Alarm in {0}', untilText(fireTimes(a.alarm, [], new Date()))));
  }
}
addEventListener('hashchange', runHash);
drawAlarms(); drawZones(); drawTimers(); swButtons(); drawLaps(); runHash(); frame();

if (DEMO) document.documentElement.classList.add('demo');
// Demo autoplay: the planner swings, an alarm flips, laps land, so the landing shows the app working.
if (DEMO === 'world') { let t = 0; setInterval(() => { $('scrub').value = Math.round(Math.sin(t += 0.05) * 32); drawZones(); }, 120); }
if (DEMO === 'alarms') setInterval(() => { const sw = $('alarmList').querySelector('[data-on="2"]'); if (sw) sw.click(); }, 2600);
if (DEMO === 'stopwatch') setInterval(() => { if (sw.laps.length >= 7) { sw.laps = []; sw.start = Date.now(); sw.acc = 0; } else swLapReset(); drawLaps(); }, 3200);
if (!DEMO && 'serviceWorker' in navigator && location.protocol.startsWith('http')) navigator.serviceWorker.register('sw.js').catch(() => {});
