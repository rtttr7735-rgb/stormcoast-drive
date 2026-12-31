import { PAINTS, studio, stage, floor, dress } from './look.js';

const MODEL = 'audi-80.glb', MODEL_TEXT = 'audi-80.json', MODEL_BYTES = 6548704;          // size is only used for the progress bar
const $ = id => document.getElementById(id);
const canvas = $('view'), still = matchMedia('(prefers-reduced-motion: reduce)');
const store = { get: k => { try { return localStorage.getItem(k); } catch { return null; } }, set: (k, v) => { try { localStorage.setItem(k, v); } catch { /* private window */ } } };

// Car space in metres: nose towards -x, up +y, driver's side (left) towards +z.
const BOX = { x: 2.245, y: 1.406, z: .93 };
const CENTRE = [0, .60, 0];
// outermost points of the car, used to fit it into the window
const HULL = [[-2.23,0.41,-0.25], [-2.23,0.41,0.26], [-2.23,0.51,-0.26], [-2.18,0.7,0.03], [-2.15,0.53,0.59], [-2.14,0.44,-0.61], [-2.12,0.21,0.24], [-2.12,0.25,0.51], [-2.12,0.73,-0.39], [-2.12,0.74,0.38], [-2.11,0.24,-0.49], [-2.11,0.55,-0.66], [-2.11,0.76,-0.32], [-2.1,0.36,0.64], [-2.08,0.27,-0.62], [-2.08,0.51,0.72], [-2.07,0.48,-0.73], [-2.05,0.23,0.61], [-2.04,0.32,0.7], [-2.03,0.7,0.7], [-2.02,0.23,-0.63], [-2.01,0.38,-0.75], [-2,0.44,0.78], [-2,0.67,0.75], [-2,0.69,-0.74], [-2,0.72,-0.7], [-1.99,0.63,-0.77], [-1.98,0.73,0.72], [-1.95,0.71,0.75], [-1.92,0.52,0.82], [-1.92,0.72,-0.76], [-1.9,0.44,-0.82], [-1.42,0.03,-0.81], [-1.42,0.03,0.81], [-1.4,0,-0.79], [-1.4,0.03,0.82], [-1.39,0,0.8], [-1.37,0,-0.81], [-1.32,0.02,-0.83], [-1.31,0,0.82], [-0.49,1.05,-0.92], [-0.47,1.05,0.92], [-0.23,1.32,-0.48], [-0.21,1.34,0.4], [-0.08,1.34,0.48], [0.43,1.36,-0.49], [0.67,1.38,-0.39], [1,1.29,0.52], [1.36,0,0.82], [1.36,0.01,-0.83], [1.37,0,-0.81], [1.4,0.03,0.84], [1.43,0.01,-0.79], [1.44,0.02,-0.81], [1.44,0.02,0.8], [1.45,0.03,0.82], [1.55,0.18,0.84], [1.64,0.54,-0.84], [2.01,0.93,-0.72], [2.02,0.44,-0.77], [2.03,0.88,0.74], [2.05,0.34,-0.71], [2.06,0.49,0.76], [2.06,0.88,-0.73], [2.07,0.93,0.7], [2.08,0.95,-0.68], [2.08,0.96,0.66], [2.1,0.92,-0.68], [2.1,0.96,-0.64], [2.11,0.56,0.74], [2.11,0.92,0.68], [2.12,0.41,0.7], [2.12,0.51,-0.73], [2.12,0.95,0.63], [2.12,0.96,0.56], [2.13,0.94,-0.62], [2.14,0.35,-0.62], [2.15,0.41,-0.67], [2.17,0.9,0.58], [2.17,0.92,-0.56], [2.17,0.93,0.55], [2.17,0.96,-0.25], [2.18,0.49,0.66], [2.18,0.57,-0.66], [2.21,0.39,-0.43], [2.21,0.49,-0.59], [2.22,0.29,0.49], [2.23,0.3,0.51], [2.24,0.32,0.5], [2.27,0.54,0.08]];
// az: 0 looks at the left side, -90 at the nose, 90 at the tail; el: degrees above the horizon
const VIEWS = {
  start: { az: -47, el: 9 },
  front: { name: 'Спереди', az: -76, el: 7 },
  side: { name: 'Сбоку', az: 0, el: 3 },
  rear: { name: 'Сзади', az: 74, el: 9 },
  // the cabin: eye = where the head is, look = what it turns to, fov = opening of the picture up and down, across = the least from side to side
  cabin: { seat: 'Руль', inside: true, eye: [.32, 1.12, .35], look: [-.55, .80, .24], fov: 60, across: 64 },
  dials: { seat: 'Приборы', inside: true, eye: [-.04, .965, .365], look: [-.377, .897, .365], fov: 46, across: 72 },
  console: { seat: 'Консоль', inside: true, eye: [.10, 1.0, .08], look: [-.35, .69, -.04], fov: 50, across: 44 },
  seats: { seat: 'Сиденья', inside: true, eye: [-.42, 1.14, 0], look: [1, .70, 0], fov: 64, across: 70 },
  top: { seat: 'Сверху', open: true, az: -38, el: 48, near: .74, aim: [.16, .66, 0] },
};
const rad = d => d * Math.PI / 180, clamp = (v, a, b) => Math.min(b, Math.max(a, v));

const stop = new AbortController();        // a failure ends the download, so that its counter cannot overwrite the explanation
function fail(text, again) {
  stop.abort();
  $('load').hidden = false; $('bar').hidden = true; $('loadtext').textContent = text; $('retry').hidden = !again;
}
$('retry').onclick = () => location.reload();

async function download(url, scale) {      // scale: bytes of the car per byte received
  const r = await fetch(url, { signal: stop.signal });
  if (!r.ok) throw new Error('HTTP ' + r.status);
  const show = n => {
    if (stop.signal.aborted) return;
    $('fill').style.width = clamp(n / MODEL_BYTES * 100, 0, 100) + '%';
    const mb = v => (v / 1e6).toLocaleString('ru', { minimumFractionDigits: 1, maximumFractionDigits: 1 });
    $('loadtext').textContent = `Загружаю машину: ${mb(Math.min(n, MODEL_BYTES))} из ${mb(MODEL_BYTES)} МБ`;
  };
  if (!r.body) return new Uint8Array(await r.arrayBuffer());
  const parts = [], rd = r.body.getReader(); let got = 0;
  for (;;) { const { done, value } = await rd.read(); if (done) break; parts.push(value); got += value.length; show(got * scale); }
  const all = new Uint8Array(got); let at = 0; for (const p of parts) { all.set(p, at); at += p.length; }
  return all;
}
async function fetchModel() {
  try {
    const b = await download(MODEL, 1);
    if (new TextDecoder().decode(b.subarray(0, 4)) === 'glTF') return b.buffer;
  } catch (e) { if (stop.signal.aborted) throw e; }
  // some hosts do not hand .glb files to every visitor: there the same car lies beside the page as text, in base64 rows
  const rows = JSON.parse(new TextDecoder().decode(await download(MODEL_TEXT, .75))), out = new Uint8Array(MODEL_BYTES); let at = 0;
  for (const row of rows) { const s = atob(row); for (let i = 0; i < s.length; i++) out[at++] = s.charCodeAt(i); }
  return out.buffer;
}

async function main() {
  const model = fetchModel(); model.catch(() => {});
  let T;
  try { T = await import('./three.bundle.min.js'); } catch { return fail('Не удалось загрузить страницу целиком. Проверьте интернет.', true); }
  let renderer;
  try { renderer = new T.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' }); }
  catch { return fail('Этот браузер не показывает 3D: в нём выключен или не поддерживается WebGL.'); }

  const scene = new T.Scene(), camera = new T.PerspectiveCamera(27, 1, .05, 120);
  studio(T, renderer, scene);
  scene.add(stage(T));
  let root, mats;
  try {
    const [buf, shade] = await Promise.all([model, new T.TextureLoader().loadAsync('floor.png')]);
    root = (await new T.GLTFLoader().parseAsync(buf, '')).scene;
    mats = dress(T, root, shade); scene.add(floor(T, shade), root);
  } catch { return fail('Не удалось загрузить машину. Проверьте интернет.', true); }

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
    return HULL.map(q => { p.set(q[0] - CENTRE[0], q[1] - CENTRE[1], q[2] - CENTRE[2]); return [p.dot(d), p.dot(r), p.dot(u)]; });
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
    const light = mats.setInside(!!inside || open); renderer.toneMappingExposure = open ? 1.2 : light; mats.setCut(open ? .951 : 9);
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
  const goal = v => { const p = polar(v); return { ...p, r: fit(p.th, p.ph) * (v.near || 1), aim: v.aim || CENTRE }; };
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
    place(w.a.th + w.turn * k, mix(w.a.ph, w.ph), mix(w.a.r, w.r) + bulge, w.from.map((v, i) => mix(v, CENTRE[i])));
    if (w.t >= 1) { tween = null; orbit.enabled = true; orbit.update(); }
  }
  // stay outside the bodywork, above the floor, and near the car
  function keepOut() {
    const t = orbit.target; t.set(clamp(t.x, -2.2, 2.2), clamp(t.y, .15, 1.35), clamp(t.z, -.85, .85));
    const { th, ph, r } = where(), d = dirOf(th, ph), pad = .28;
    const out = (o, v, lo, hi) => v > 1e-5 ? (hi - o) / v : v < -1e-5 ? (lo - o) / v : 1e9;
    const near = Math.min(out(t.x, d.x, -BOX.x - pad, BOX.x + pad), out(t.y, d.y, -9, BOX.y + pad), out(t.z, d.z, -BOX.z - pad, BOX.z + pad));
    orbit.minDistance = near; orbit.maxDistance = far;
    orbit.maxPolarAngle = Math.acos(clamp((.14 - t.y) / Math.max(r, .3), -.98, .98));
    if (r < near - 1e-4 || r > far + 1e-4) place(th, ph, clamp(r, near, far), t.toArray());
  }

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
  function paint(p) { mats.setPaint(p); store.set('audi80-paint', p.id); for (const q of PAINTS) $('paint-' + q.id).setAttribute('aria-pressed', q === p); dirty = true; }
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
    if (!turn && !zoom || tween) return;
    e.preventDefault(); touched = true; setSpin(false); hideTip();
    const c = where(), s = inside ? -1 : 1;
    if (!inside) { view = ''; mark(); }
    place(c.th + (turn?.[0] || 0) * s * rad(6), clamp(c.ph + (turn?.[1] || 0) * s * rad(4), orbit.minPolarAngle, orbit.maxPolarAngle), clamp(c.r * (zoom || 1), orbit.minDistance, orbit.maxDistance), orbit.target.toArray());
  });

  // ---------- size and drawing ----------
  function resize() {
    const w = innerWidth, h = innerHeight; if (!w || !h) return;
    W = w; H = h; renderer.setPixelRatio(ratio); renderer.setSize(W, H, false); lens();
    if (!inside && !tween && (view || !touched)) { const c = where(), v = view ? goal(VIEWS[view]) : { ...c, r: fit(c.th, c.ph), aim: CENTRE }; place(v.th, v.ph, v.r, v.aim); }
    dirty = true;
  }
  addEventListener('resize', resize);
  canvas.addEventListener('webglcontextlost', e => { e.preventDefault(); fail('Видеокарта прервала показ. Обновите страницу.', true); });

  let last = 0, turned = 0, quiet = 0, busy = 0, frames = 0, cost = 0, sharp = false;
  const full = ratio, detail = r => { if (renderer.getPixelRatio() !== r) renderer.setPixelRatio(r); };      // changing it empties the canvas: draw right after
  function draw() {
    if (!inside) centre();
    else {      // in the cabin the wheel or two fingers work like binoculars
      const k = clamp(where().r / .12, .3, 1.25); orbit.rotateSpeed = -.42 * Math.min(1, k); camera.fov = Math.min(95, sight * k); camera.updateProjectionMatrix();
    }
    mats.glow.face(camera.position); renderer.render(scene, camera);
  }
  function frame(now) {
    requestAnimationFrame(frame);
    const gone = (now - last) / 1000 || 0, dt = Math.min(.1, gone); last = now;
    if (tween) step(Math.min(.34, gone));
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
      cost = busy / frames; busy = frames = 0; const crawl = cost > .12, least = crawl ? .6 : 1;      // crawling: most likely no graphics card at all
      if (cost > .036 && ratio > least) ratio = Math.max(least, ratio * (crawl ? .55 : .75));
      if (crawl) setSpin(false);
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
  window.viewer = { hull: HULL, go, orbit, camera, enter, renderer, draw: () => { dirty = true; }, get ratio() { return ratio; } };
}
main();
