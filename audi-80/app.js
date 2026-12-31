import { PAINTS, studio, stage, floor, dress } from './look.js';
import { CARS } from './cars.js';

const $ = id => document.getElementById(id);
const canvas = $('view'), still = matchMedia('(prefers-reduced-motion: reduce)');
const store = { get: k => { try { return localStorage.getItem(k); } catch { return null; } }, set: (k, v) => { try { localStorage.setItem(k, v); } catch { /* private window */ } } };

// The car on show. Car space in metres: nose towards -x, up +y, driver's side (left) towards +z.
let car = CARS.find(c => c.id === location.hash.slice(1)) || CARS.find(c => c.id === store.get('audi-car')) || CARS[0];
const VIEWS = {
  start: { az: -47, el: 9 },
  front: { name: 'Спереди', az: -76, el: 7 },
  side: { name: 'Сбоку', az: 0, el: 3 },
  rear: { name: 'Сзади', az: 74, el: 9 },
  // the cabin: eye = where the head is, look = what it turns to, fov = opening of the picture up and down, across = the least from side to side
  cabin: { seat: 'Руль', inside: true, fov: 60, across: 64 },
  dials: { seat: 'Приборы', inside: true, fov: 46, across: 72 },
  console: { seat: 'Консоль', inside: true, fov: 50, across: 44 },
  seats: { seat: 'Сиденья', inside: true, fov: 64, across: 70 },
  top: { seat: 'Сверху', open: true, az: -38, el: 48, near: .74 },
};
const rad = d => d * Math.PI / 180, clamp = (v, a, b) => Math.min(b, Math.max(a, v));

const stop = new AbortController();        // a failure ends the download, so that its counter cannot overwrite the explanation
function fail(text, again) {
  stop.abort();
  $('load').hidden = false; $('bar').hidden = true; $('loadtext').textContent = text; $('retry').hidden = !again;
}
$('retry').onclick = () => location.reload();

async function download(url, scale, bytes) {      // scale: bytes of the car per byte received; bytes: size of the car, for the progress bar
  const r = await fetch(url, { signal: stop.signal });
  if (!r.ok) throw new Error('HTTP ' + r.status);
  const show = n => {
    if (stop.signal.aborted) return;
    $('fill').style.width = clamp(n / bytes * 100, 0, 100) + '%';
    const mb = v => (v / 1e6).toLocaleString('ru', { minimumFractionDigits: 1, maximumFractionDigits: 1 });
    $('loadtext').textContent = `Загружаю машину: ${mb(Math.min(n, bytes))} из ${mb(bytes)} МБ`;
  };
  if (!r.body) return new Uint8Array(await r.arrayBuffer());
  const parts = [], rd = r.body.getReader(); let got = 0;
  for (;;) { const { done, value } = await rd.read(); if (done) break; parts.push(value); got += value.length; show(got * scale); }
  const all = new Uint8Array(got); let at = 0; for (const p of parts) { all.set(p, at); at += p.length; }
  return all;
}
async function fetchModel({ file, bytes }) {
  try {
    const b = await download(file + '.glb', 1, bytes);
    if (new TextDecoder().decode(b.subarray(0, 4)) === 'glTF') return b.buffer;
  } catch (e) { if (stop.signal.aborted) throw e; }
  // some hosts do not hand .glb files to every visitor: there the same car lies beside the page as text, in base64 rows
  const rows = JSON.parse(new TextDecoder().decode(await download(file + '.json', .75, bytes))), out = new Uint8Array(bytes); let at = 0;
  for (const row of rows) { const s = atob(row); for (let i = 0; i < s.length; i++) out[at++] = s.charCodeAt(i); }
  return out.buffer;
}

async function main() {
  const model = fetchModel(car); model.catch(() => {});
  let T;
  try { T = await import('./three.bundle.min.js'); } catch { return fail('Не удалось загрузить страницу целиком. Проверьте интернет.', true); }
  let renderer;
  try { renderer = new T.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' }); }
  catch { return fail('Этот браузер не показывает 3D: в нём выключен или не поддерживается WebGL.'); }

  const scene = new T.Scene(), camera = new T.PerspectiveCamera(27, 1, .05, 120);
  studio(T, renderer, scene);
  scene.add(stage(T));
  let root, mats; const garage = new Map();      // cars that have been loaded, ready to be shown again
  async function load(c, download) {
    if (garage.has(c)) return; const [buf, shade] = await Promise.all([download, new T.TextureLoader().loadAsync(c.floor)]), root = (await new T.GLTFLoader().parseAsync(buf, '')).scene;
    garage.set(c, { car: c, root, mats: dress(T, root, shade, c), ground: floor(T, shade) });
  }
  function bring(c) {                   // put this car into the studio
    if (root) scene.remove(root, garage.get(car).ground); car = c; const g = garage.get(c); ({ root, mats } = g); scene.add(g.ground, root);
    for (const id in c.views) Object.assign(VIEWS[id], c.views[id]);
    $('line').textContent = c.line; $('facts').textContent = c.about; $('inside').textContent = c.inside; document.title = c.name + ' в 3D'; canvas.setAttribute('aria-label', `Трёхмерная модель ${c.name}. Стрелки поворачивают машину, плюс и минус приближают и отдаляют.`);
    for (const o of CARS) $('car-' + o.id).setAttribute('aria-pressed', o === c);
  }
  $('cars').append(...CARS.map(c => { const b = document.createElement('button'); b.type = 'button'; b.id = 'car-' + c.id; b.textContent = c.id; b.setAttribute('aria-label', c.name); b.onclick = () => choose(c); return b; }));
  try { await load(car, model); bring(car); } catch { return fail('Не удалось загрузить машину. Проверьте интернет.', true); }

  // ---------- camera ----------
  const orbit = new T.OrbitControls(camera, canvas);
  Object.assign(orbit, { enableDamping: true, dampingFactor: .09, zoomToCursor: true, rotateSpeed: .8, zoomSpeed: .9, autoRotateSpeed: 1.1 });
  let W = 1, H = 1, view = 'start', inside = null, open = false, sight = 60, touched = false, dirty = true, far = 20, tween = null, ratio = clamp(devicePixelRatio || 1, 1.5, 2);
  const polar = v => ({ th: rad(v === VIEWS.start && W / H < .8 ? -60 : v.az), ph: rad(90 - v.el) });      // a narrow window gets a slightly more frontal view
  const dirOf = (th, ph) => new T.Vector3(Math.sin(ph) * Math.sin(th), Math.cos(ph), Math.sin(ph) * Math.cos(th));

  // free strip of the window between the title and the keys
  const margins = () => { const p = $('panel').offsetHeight; return H < 460 ? { top: 8, bottom: p } : W < 700 ? { top: 128, bottom: p + 44 } : { top: 44, bottom: p + 40 }; };
  function lens() {
    const a = W / H, wide = inside ? inside.fov : 27, across = inside ? inside.across : 32;
    camera.fov = a > 1.2 ? wide : clamp(2 * Math.atan(Math.tan(rad(across) / 2) / a) * 180 / Math.PI, wide, inside ? 88 : 75);
    sight = camera.fov; camera.aspect = a;
    const m = margins();
    camera.setViewOffset(W, H, 0, Math.round(inside ? $('panel').offsetHeight / 2 : (m.bottom - m.top) / 2), W, H);
    camera.updateProjectionMatrix();
    if (!inside) far = Math.max(fit(rad(-47), rad(81)), fit(0, rad(87))) * 1.6;
  }
  // the outline as seen from a direction: [towards the eye, to the right, up] for every point
  function seen(th, ph) {
    const d = dirOf(th, ph), r = new T.Vector3(Math.cos(th), 0, -Math.sin(th)), u = new T.Vector3().crossVectors(d, r), p = new T.Vector3();
    return car.hull.map(q => { p.set(q[0] - car.centre[0], q[1] - car.centre[1], q[2] - car.centre[2]); return [p.dot(d), p.dot(r), p.dot(u)]; });
  }
  function span(pts, dist) {           // left and right ends and the half height, as tangents
    let lo = 1e9, hi = -1e9, up = 0;
    for (const [n, x, y] of pts) { const z = Math.max(.05, dist - n); lo = Math.min(lo, x / z); hi = Math.max(hi, x / z); up = Math.max(up, Math.abs(y) / z); }
    return { lo, hi, up };
  }
  // nearest distance from which the whole car fits
  function fit(th, ph) {
    const pts = seen(th, ph), m = margins(), tv = Math.tan(rad(camera.fov) / 2), wide = tv * camera.aspect * (W < 700 ? .92 : .80), high = tv * Math.max(.3, (H - m.top - m.bottom) / H);
    let a = 2.4, b = 60;
    for (let i = 0; i < 16; i++) { const c = (a + b) / 2, s = span(pts, c); if ((s.hi - s.lo) / 2 <= wide && s.up <= high) b = c; else a = c; }
    return b;
  }
  // the near end looks bigger than the far one: shift the picture so that the car stays in the middle, until the viewer comes close
  function centre() {
    const { th, ph, r } = where(), s = span(seen(th, ph), r), m = margins(), whole = clamp((r / fit(th, ph) - .7) / .3, 0, 1);
    const x = (s.lo + s.hi) / 2 / (Math.tan(rad(camera.fov) / 2) * camera.aspect) / 2 * W * whole;
    camera.setViewOffset(W, H, x, (m.bottom - m.top) / 2, W, H);
  }
  function place(th, ph, dist, target) { orbit.target.fromArray(target); camera.position.copy(orbit.target).addScaledVector(dirOf(th, ph), dist); camera.lookAt(orbit.target); dirty = true; }
  function where() { const o = camera.position.clone().sub(orbit.target), r = o.length(); return { th: Math.atan2(o.x, o.z), ph: Math.acos(clamp(o.y / r, -1, 1)), r }; }

  // drop what is left of a spin or a flick, or the car would drift past the chosen view
  function settle() {
    const c = camera.position.clone(), t = orbit.target.clone();
    orbit.enableDamping = false; orbit.update(); orbit.enableDamping = true;
    orbit.target.copy(t); camera.position.copy(c); camera.lookAt(t);
  }

  function enter(name) {               // jump straight to a view
    settle();
    const v = VIEWS[name]; inside = v.inside ? v : null; open = !!v.open; document.body.classList.toggle('inside', !!inside);
    $('seats').hidden = !inside && !open; $('paints').hidden = !!inside || open;
    const light = mats.setInside(!!inside || open); renderer.toneMappingExposure = open ? 1.2 : light; mats.setCut(open ? car.open.y : 9);
    lens();
    if (inside) {
      const e = new T.Vector3(...v.eye), d = new T.Vector3(...v.look).sub(e).normalize(), t = e.clone().addScaledVector(d, .12);
      Object.assign(orbit, { minDistance: .035, maxDistance: .15, minPolarAngle: .75, maxPolarAngle: 2.2, enablePan: false, rotateSpeed: -.42, zoomToCursor: false });
      orbit.target.copy(t); camera.position.copy(e); camera.lookAt(t);
    } else {
      const { th, ph, r, aim } = goal(v);
      Object.assign(orbit, { minPolarAngle: .12, maxPolarAngle: Math.PI / 2, enablePan: true, rotateSpeed: .8, zoomToCursor: true });
      orbit.maxDistance = 60; orbit.minDistance = .1; place(th, ph, r, aim);
    }
    orbit.update(); dirty = true;
  }
  // a view from outside: direction, distance and the point in the middle
  const goal = v => { const p = polar(v); return { ...p, r: fit(p.th, p.ph) * (v.near || 1), aim: v.aim || car.centre }; };
  const pause = ms => new Promise(r => setTimeout(r, ms));
  async function go(name) {
    touched = true; setSpin(false); hideTip();
    const v = VIEWS[name], cut = inside || v.inside || open || v.open; view = name; mark();
    if (still.matches || cut) {
      tween = null;
      if (!still.matches) { canvas.classList.remove('on'); await pause(330); if (view !== name) return; }
      enter(name); mark(); canvas.classList.add('on'); if (v.inside) tip('Осмотритесь: ведите пальцем или мышью'); else if (v.open) tip('Крышу убрали, машину можно крутить');
      return;
    }
    settle(); const a = where(), b = polar(v); let turn = (b.th - a.th) % (2 * Math.PI); if (turn > Math.PI) turn -= 2 * Math.PI; if (turn < -Math.PI) turn += 2 * Math.PI;
    tween = { t: 0, a, turn, ph: b.ph, r: fit(b.th, b.ph), from: orbit.target.toArray() }; orbit.enabled = false;
  }
  function step(dt) {
    const w = tween; w.t = Math.min(1, w.t + dt / 1.0); const k = w.t < .5 ? 4 * w.t ** 3 : 1 - (-2 * w.t + 2) ** 3 / 2, mix = (a, b) => a + (b - a) * k;
    const bulge = Math.sin(Math.PI * k) * Math.min(1.2, Math.abs(w.turn) * .5);            // swing out a little when going round the car
    place(w.a.th + w.turn * k, mix(w.a.ph, w.ph), mix(w.a.r, w.r) + bulge, w.from.map((v, i) => mix(v, car.centre[i])));
    if (w.t >= 1) { tween = null; orbit.enabled = true; orbit.update(); }
  }
  // stay outside the bodywork, above the floor, and near the car
  function keepOut() {
    const t = orbit.target; t.set(clamp(t.x, .045 - car.box.x, car.box.x - .045), clamp(t.y, .15, 1.35), clamp(t.z, -.85, .85));
    const { th, ph, r } = where(), d = dirOf(th, ph), pad = .28;
    const out = (o, v, lo, hi) => v > 1e-5 ? (hi - o) / v : v < -1e-5 ? (lo - o) / v : 1e9;
    const near = Math.min(out(t.x, d.x, -car.box.x - pad, car.box.x + pad), out(t.y, d.y, -9, car.box.y + pad), out(t.z, d.z, -car.box.z - pad, car.box.z + pad));
    orbit.minDistance = near; orbit.maxDistance = far;
    orbit.maxPolarAngle = Math.acos(clamp((.14 - t.y) / Math.max(r, .3), -.98, .98));
    if (r < near - 1e-4 || r > far + 1e-4) place(th, ph, clamp(r, near, far), t.toArray());
  }

  // ---------- on the street ----------
  let drive = null, driving = false, coming = false, callTimer; const thousands = n => Math.round(n).toLocaleString('ru'), record = () => +store.get('audi80-record') || 0;
  const touchy = matchMedia('(pointer: coarse)').matches; document.body.classList.toggle('touch', touchy);
  async function ride() {
    if (coming || driving || changing) return; coming = true; touched = true; setSpin(false); $('go').disabled = true; $('go').textContent = 'Строю улицу…'; const breath = () => pause(20); await pause(60);
    try {
      if (!drive) {
        const { createDrive } = await import('./drive.js'); settle(); tween = null; const back = renderer.toneMappingExposure;
        drive = await createDrive(T, { renderer, root, mats, car, settle: breath }); renderer.toneMappingExposure = back;
      }
      drive.mount({ root, mats, car });
      canvas.classList.remove('on'); await pause(still.matches ? 0 : 330); tween = null; orbit.enabled = false; mats.setCut(9); drive.resize(W, H); drive.enter(); renderer.toneMappingExposure = drive.exposure; await renderer.compileAsync(drive.scene, drive.camera).catch(() => {});
    } catch (e) { console.error(e); coming = false; $('go').disabled = false; $('go').textContent = 'Поехали'; tip('Не удалось построить улицу. Попробуйте ещё раз.'); canvas.classList.add('on'); return; }
    driving = true; coming = false; document.body.classList.remove('inside'); document.body.classList.add('driving'); $('drive').hidden = $('camera').hidden = $('leave').hidden = false; $('result').hidden = true; $('go').disabled = false; $('go').textContent = 'Поехали'; $('record').textContent = 'Рекорд ' + thousands(record()); last = performance.now(); busy = frames = 0; drive.frame(0); canvas.classList.add('on'); canvas.focus({ preventScroll: true });
    tip(touchy ? 'Обгоняйте впритирку и меняйте стороны: так очков больше' : 'Стрелки или WASD: газ, тормоз, руль. C: камера. Esc: выход');
  }
  // ---------- another car ----------
  let changing = false;
  async function choose(c) {
    if (c === car || changing || coming || driving) return; changing = true; const was = car, away = pause(still.matches ? 0 : 330); hideTip(); canvas.classList.remove('on'); document.body.classList.add('changing');
    let failed = false;
    if (!garage.has(c)) { $('fill').style.width = '0'; $('loadtext').textContent = 'Загружаю машину…'; $('load').hidden = false; }
    try { await load(c, garage.has(c) ? null : fetchModel(c)); await away; } catch { failed = true; }
    tween = null; orbit.enabled = true;
    if (!failed) { const old = where(); bring(c); mats.setPaint(colour); mats.setLights(lit); if (view) enter(view); else { lens(); place(old.th, old.ph, fit(old.th, old.ph), c.centre); } await renderer.compileAsync(scene, camera).catch(() => {}); store.set('audi-car', c.id); }
    $('load').hidden = true; document.body.classList.remove('changing'); changing = false; dirty = true; draw(); canvas.classList.add('on'); if (failed) tip(`Не удалось загрузить ${c.name}. Проверьте интернет и попробуйте ещё раз.`); else if (c !== was) $('car-' + c.id).focus({ preventScroll: true });
  }
  async function leaveStreet() {
    if (!driving) return; release(); canvas.classList.remove('on'); await pause(still.matches ? 0 : 330); if (!driving) return;
    driving = false; drive.leave(); scene.add(root); document.body.classList.remove('driving'); $('drive').hidden = $('camera').hidden = $('leave').hidden = true; $('call').classList.remove('on'); hideTip(); orbit.enabled = true; view = 'start'; enter('start'); mark(); canvas.classList.add('on');
  }
  function again() { $('result').hidden = true; release(); drive.restart(); canvas.focus({ preventScroll: true }); }
  function call(n) { const e = $('call'), many = drive.run.streak; e.textContent = n.text + (n.points ? ' +' + n.points : '') + (n.points && many > 1 ? ' ×' + Math.min(10, many) : ''); e.className = 'on ' + n.kind; clearTimeout(callTimer); callTimer = setTimeout(() => e.classList.remove('on'), n.kind === 'pass' ? 700 : 1300); }
  function street(dt) {          // one moment of driving, and what the numbers on the glass say
    drive.frame(dt); const r = drive.run; $('kmh').textContent = Math.round(drive.me.v * 3.6); $('points').textContent = thousands(r.points);
    for (const n of r.news.splice(0)) if (n.kind !== 'crash') call(n);
    if (r.over && $('result').hidden && drive.me.v < .5) {
      const best = Math.max(record(), r.points), fresh = r.points > record(); store.set('audi80-record', best); $('record').textContent = 'Рекорд ' + thousands(best); $('crash').textContent = fresh ? 'Авария, зато рекорд' : 'Авария';
      $('r-points').textContent = thousands(r.points); $('r-best').textContent = thousands(best); $('r-passed').textContent = r.passed; $('r-streak').textContent = r.best; $('r-way').textContent = ((drive.me.s - r.from) / 1000).toLocaleString('ru', { maximumFractionDigits: 1 }) + ' км'; $('r-top').textContent = Math.round(r.top * 3.6) + ' км/ч'; $('call').classList.remove('on'); $('result').hidden = false; $('again').focus({ preventScroll: true });
    }
  }
  const HOLD = { ArrowLeft: 'left', KeyA: 'left', ArrowRight: 'right', KeyD: 'right', ArrowUp: 'gas', KeyW: 'gas', ArrowDown: 'brake', KeyS: 'brake', Space: 'brake' };
  const press = (what, on) => { if (drive) drive.input[what] = on ? 1 : 0; document.querySelector(`[data-do=${what}]`).classList.toggle('on', !!on); }, release = () => ['left', 'right', 'gas', 'brake'].forEach(k => press(k, 0));
  addEventListener('keydown', e => {
    if (!driving || e.ctrlKey || e.metaKey || e.altKey) return; const what = HOLD[e.code]; if (e.code === 'Escape') return leaveStreet(); if (!$('result').hidden) return;
    if (what && !(e.code === 'Space' && e.target.closest?.('button'))) { e.preventDefault(); press(what, 1); hideTip(); } else if (e.code === 'KeyC' && !e.repeat) $('camera').click();
  });
  addEventListener('keyup', e => { if (driving && HOLD[e.code]) press(HOLD[e.code], 0); }); addEventListener('blur', () => driving && release()); document.addEventListener('visibilitychange', () => driving && release());
  for (const b of document.querySelectorAll('[data-do]')) {
    b.onpointerdown = e => { e.preventDefault(); b.setPointerCapture?.(e.pointerId); press(b.dataset.do, 1); hideTip(); }; b.onpointerup = b.onpointercancel = b.onlostpointercapture = () => press(b.dataset.do, 0); b.oncontextmenu = e => e.preventDefault();
  }
  $('go').onclick = ride; $('leave').onclick = $('home').onclick = leaveStreet; $('again').onclick = again;
  $('camera').onclick = () => { const c = drive.nextCamera(); tip(c.name); canvas.focus({ preventScroll: true }); };

  // ---------- keys ----------
  const key = (id, text, to) => { const b = document.createElement('button'); b.type = 'button'; b.className = 'key'; b.id = id; b.textContent = text; b.onclick = () => go(to); return b; };
  $('views').append(...Object.entries(VIEWS).filter(([, v]) => v.name).map(([id, v]) => key('view-' + id, v.name, id)), key('view-cabin', 'Салон', 'cabin'));
  $('seats').append(...Object.entries(VIEWS).filter(([, v]) => v.seat).map(([id, v]) => key('seat-' + id, v.seat, id)));
  const mark = () => {
    for (const id in VIEWS) { $('view-' + id)?.setAttribute('aria-pressed', view === id); $('seat-' + id)?.setAttribute('aria-pressed', view === id); }
    $('view-cabin').setAttribute('aria-pressed', !!(VIEWS[view]?.seat || inside || open));
  };
  $('paints').append(...PAINTS.map(p => {
    const b = document.createElement('button'), i = document.createElement('i'); b.type = 'button'; b.id = 'paint-' + p.id; b.title = p.name; b.setAttribute('aria-label', p.name); i.style.setProperty('--c', p.chip); b.append(i);
    b.onclick = () => paint(p); return b;
  }));
  let colour; function paint(p) { colour = p; mats.setPaint(p); store.set('audi80-paint', p.id); for (const q of PAINTS) $('paint-' + q.id).setAttribute('aria-pressed', q === p); dirty = true; }
  let lit = false;
  $('lights').onclick = () => { lit = !lit; mats.setLights(lit); $('lights').setAttribute('aria-pressed', lit); dirty = true; };
  function setSpin(on) { orbit.autoRotate = on; $('spin').setAttribute('aria-pressed', on); }
  $('spin').onclick = async () => { const on = !orbit.autoRotate; if (on && (inside || open)) { await go('start'); } setSpin(on); if (on) { view = ''; mark(); } };
  if (document.fullscreenEnabled) {
    $('full').hidden = false;
    $('full').onclick = () => { const p = document.fullscreenElement ? document.exitFullscreen() : document.documentElement.requestFullscreen(); p?.catch(() => { $('full').hidden = true; }); };
    document.addEventListener('fullscreenchange', () => $('full').setAttribute('aria-pressed', !!document.fullscreenElement));
  }
  let tipTimer; const hideTip = () => $('tip').classList.add('off');
  function tip(text) { $('tip').textContent = text; $('tip').hidden = false; $('tip').classList.remove('off'); clearTimeout(tipTimer); tipTimer = setTimeout(hideTip, 7000); }

  orbit.addEventListener('change', () => { dirty = true; });
  orbit.addEventListener('start', () => { touched = true; setSpin(false); hideTip(); if (!inside && view) { view = ''; mark(); } });
  canvas.addEventListener('keydown', e => {
    const turn = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[e.key], zoom = { '+': .9, '=': .9, '-': 1.11 }[e.key];
    if (!turn && !zoom || tween || driving) return;
    e.preventDefault(); touched = true; setSpin(false); hideTip();
    const c = where(), s = inside ? -1 : 1;
    if (!inside) { view = ''; mark(); }
    place(c.th + (turn?.[0] || 0) * s * rad(6), clamp(c.ph + (turn?.[1] || 0) * s * rad(4), orbit.minPolarAngle, orbit.maxPolarAngle), clamp(c.r * (zoom || 1), orbit.minDistance, orbit.maxDistance), orbit.target.toArray());
  });

  // ---------- size and drawing ----------
  function resize() {
    const w = innerWidth, h = innerHeight; if (!w || !h) return;
    W = w; H = h; renderer.setPixelRatio(ratio); renderer.setSize(W, H, false); if (driving) { drive.resize(W, H); return; } lens();
    if (!inside && !tween && (view || !touched)) { const c = where(), v = view ? goal(VIEWS[view]) : { ...c, r: fit(c.th, c.ph), aim: car.centre }; place(v.th, v.ph, v.r, v.aim); }
    dirty = true;
  }
  addEventListener('resize', resize);
  canvas.addEventListener('webglcontextlost', e => { e.preventDefault(); fail('Видеокарта прервала показ. Обновите страницу.', true); });

  let last = 0, turned = 0, quiet = 0, busy = 0, frames = 0, cost = 0, sharp = false;
  const full = ratio, detail = r => { if (renderer.getPixelRatio() !== r) renderer.setPixelRatio(r); };      // changing it empties the canvas: draw right after
  function draw() {
    if (driving) return renderer.render(drive.scene, drive.camera);
    if (!inside) centre();
    else {      // in the cabin the wheel or two fingers work like binoculars
      const k = clamp(where().r / .12, .3, 1.25); orbit.rotateSpeed = -.42 * Math.min(1, k); camera.fov = Math.min(95, sight * k); camera.updateProjectionMatrix();
    }
    mats.glow.face(camera.position); renderer.render(scene, camera);
  }
  function frame(now) {
    requestAnimationFrame(frame);
    const gone = (now - last) / 1000 || 0, dt = Math.min(.1, gone); last = now;
    if (driving) { street(Math.min(.25, gone)); dirty = true; }
    else if (tween) step(Math.min(.34, gone));
    else {
      if (orbit.update(dt)) dirty = true;
      if (!inside) keepOut();
      if (orbit.autoRotate) { turned += dt; if (turned > 60) { turned = 0; setSpin(false); } } else turned = 0;     // one slow turn, then rest
    }
    if (!dirty) {
      busy = frames = 0; quiet += gone;
      const best = Math.min(cost > .12 ? 1 : full, ratio * Math.sqrt(.4 / Math.max(cost, .001)));      // what a moment can draw
      if (!sharp && best > ratio * 1.1 && quiet > .15) { sharp = true; detail(best); draw(); }      // at rest: one picture in finer detail
      return;
    }
    dirty = sharp = false; quiet = 0; detail(ratio); draw();
    // if the device cannot keep up, draw fewer pixels while the car is moving
    if (gone < 3) { busy += gone; frames++; }
    if (busy > 1 && frames > 2) {
      cost = busy / frames; busy = frames = 0; const crawl = cost > .12, least = crawl ? .6 : driving ? .8 : 1;      // crawling: most likely no graphics card at all
      if (cost > .036 && ratio > least) ratio = Math.max(least, ratio * (crawl ? .55 : .75));
      if (crawl) setSpin(false); if (driving && cost > .030) drive.setReach(.6);
    }
  }

  // ---------- start ----------
  $('panel').hidden = $('tools').hidden = false; $('panel').style.visibility = $('tools').style.visibility = 'hidden';      // sized, but shown together with the car
  paint(PAINTS.find(p => p.id === store.get('audi80-paint')) || PAINTS[0]);
  W = innerWidth; H = innerHeight; enter('start'); resize(); mark();
  await renderer.compileAsync(scene, camera).catch(() => {});      // let the driver build shaders without freezing the page
  setSpin(!still.matches);
  draw();
  $('load').hidden = true; canvas.classList.add('on'); $('panel').style.visibility = $('tools').style.visibility = '';
  tip(matchMedia('(pointer: coarse)').matches ? 'Крутите пальцем, приближайте двумя' : 'Крутите машину мышью, приближайте колёсиком');
  requestAnimationFrame(frame);
  window.viewer = { get drive() { return drive; }, ride, leaveStreet, get driving() { return driving; }, scene, get hull() { return car.hull; }, get car() { return car; }, choose, go, orbit, camera, enter, renderer, draw: () => { dirty = true; }, get ratio() { return ratio; } };
}
main();
