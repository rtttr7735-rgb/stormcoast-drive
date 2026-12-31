// Driving: the sky and the sun over the street, the car on it, three cameras, and points for weaving through traffic.
import { noise, stuff, bend, slope, linear, LENGTH } from './mold.js';
import { buildStreet, EDGE, lane } from './street.js';
import { vehicles, traffic } from './traffic.js';

const SUN = [.45, .74, .52], SKYLINE = '#cfd8de';           // towards the sun, in the car's space: behind, up, left
const START = 236;
const clamp = (v, a, b) => Math.min(b, Math.max(a, v)), ease = (k, dt) => 1 - Math.exp(-k * dt);
export const CAMERAS = [{ id: 'chase', name: 'Сзади' }, { id: 'cabin', name: 'Из салона' }, { id: 'nose', name: 'С капота' }];

// ---------- sky: painted once into a picture ----------
function sky(T, renderer) {
  const rt = new T.WebGLRenderTarget(2048, 1024, { type: T.HalfFloatType, depthBuffer: false }), scene = new T.Scene(), l = Math.hypot(...SUN);
  rt.texture.mapping = T.EquirectangularReflectionMapping; rt.texture.wrapS = T.RepeatWrapping; rt.texture.generateMipmaps = false;
  const mesh = new T.Mesh(new T.PlaneGeometry(2, 2), new T.ShaderMaterial({
    depthTest: false, toneMapped: false, uniforms: { sun: { value: new T.Vector3(...SUN.map(v => v / l)) }, haze: { value: new T.Vector3(...linear(SKYLINE)) } },
    vertexShader: 'varying vec2 v; void main(){ v = uv; gl_Position = vec4(position.xy, 0., 1.); }',
    fragmentShader: `varying vec2 v; uniform vec3 sun, haze;
      float h(vec3 p){ p = fract(p * .3183 + .1); p *= 17.; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
      float n(vec3 x){ vec3 i = floor(x), f = fract(x); f = f * f * (3. - 2. * f); return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y), mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
      float fbm(vec3 p){ float a = .5, s = 0.; for (int i = 0; i < 6; i++) { s += a * n(p); p = p * 2.03 + 7.1; a *= .5; } return s; }
      void main(){ float az = (v.x - .5) * 6.2831853, el = (v.y - .5) * 3.14159265; vec3 d = vec3(cos(el) * cos(az), sin(el), cos(el) * sin(az)); float up = d.y, s = max(dot(d, sun), 0.);
        vec3 c = mix(vec3(.30, .47, .74), vec3(.10, .23, .52), smoothstep(.10, .95, up)) * 1.12; c = mix(haze, c, smoothstep(.0, .34, up)); c += vec3(1., .86, .62) * (.30 * pow(s, 8.) + .9 * pow(s, 90.));
        if (up > .015) { vec3 p = vec3(d.xz / (up + .16) * 1.15, 3.); float f = fbm(p + .6 * fbm(p * 1.7)), cover = smoothstep(.50, .72, f) * smoothstep(.02, .20, up), thick = smoothstep(.55, .95, f + .18 * n(p * 3.)); vec3 cl = mix(vec3(1.28, 1.24, 1.17), vec3(.72, .77, .86), thick) + .5 * pow(s, 6.); c = mix(c, cl, cover * .88); }
        vec3 ground = vec3(.20, .195, .185); c = mix(c, ground, smoothstep(.0, -.05, up)); gl_FragColor = vec4(c, 1.); }`,
  })); mesh.frustumCulled = false; scene.add(mesh);
  const cam = new T.OrthographicCamera(-1, 1, 1, -1, 0, 1), old = renderer.getRenderTarget(); renderer.setRenderTarget(rt); renderer.render(scene, cam); renderer.setRenderTarget(old);
  const p = new T.PMREMGenerator(renderer), env = p.fromEquirectangular(rt.texture).texture; p.dispose(); return { picture: rt.texture, env };
}

// ---------- shadows of cars: each car's outline, thrown to the ground by the sun, is drawn once into a small picture ----------
function shades(T, renderer) {
  const flat = new T.ShaderMaterial({ side: T.DoubleSide, uniforms: { lean: { value: new T.Vector2() } }, vertexShader: 'uniform vec2 lean; void main(){ vec4 p = modelMatrix * vec4(position, 1.); p.xz -= lean * p.y; p.y = 0.; gl_Position = projectionMatrix * viewMatrix * p; }', fragmentShader: 'void main(){ gl_FragColor = vec4(1.); }' });
  // sun: in the space of the object; l, w, h: its size
  function bake(object, sun, l, w, h) {
    const lean = [sun[0] / sun[1], sun[2] / sun[1]], m = .5, a = [-lean[0] * h, -lean[1] * h], x0 = Math.min(0, a[0]) - l / 2 - m, x1 = Math.max(0, a[0]) + l / 2 + m, z0 = Math.min(0, a[1]) - w / 2 - m, z1 = Math.max(0, a[1]) + w / 2 + m;
    const rt = new T.WebGLRenderTarget(256, 128, { depthBuffer: false, generateMipmaps: true, minFilter: T.LinearMipmapLinearFilter }), scene = new T.Scene(), cam = new T.OrthographicCamera(x0, x1, -z0, -z1, -5, 5), parent = object.parent;
    cam.up.set(0, 0, -1); cam.position.set(0, 1, 0); cam.lookAt(0, 0, 0); flat.uniforms.lean.value.fromArray(lean); scene.overrideMaterial = flat; scene.add(object);
    const old = renderer.getRenderTarget(), c = new T.Color(), al = renderer.getClearAlpha(); renderer.getClearColor(c); renderer.setClearColor(0, 0); renderer.setRenderTarget(rt); renderer.clear(); renderer.render(scene, cam); renderer.setRenderTarget(old); renderer.setClearColor(c, al); scene.remove(object); if (parent) parent.add(object);
    const g = new T.PlaneGeometry(x1 - x0, z1 - z0); g.rotateX(-Math.PI / 2); g.translate((x0 + x1) / 2, 0, (z0 + z1) / 2);
    const mat = new T.ShadowMaterial({ transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -2 }); mat.color.set('#07080b'); mat.customProgramCacheKey = () => 'shade';
    mat.onBeforeCompile = s => {
      s.uniforms.shape = { value: rt.texture }; s.uniforms.half_ = { value: new T.Vector2(l / 2 - .10, w / 2 - .06) };
      s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec2 vU, vL; varying float vSun;').replace('#include <begin_vertex>', `#include <begin_vertex>\nvU = uv; vL = position.xz; vSun = 1.;
        #ifdef USE_INSTANCING
          vSun = step(.5, length(instanceMatrix[1].xyz));
        #endif`);
      s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec2 vU, vL; varying float vSun; uniform sampler2D shape; uniform vec2 half_;')
        .replace('gl_FragColor = vec4( color, opacity * ( 1.0 - getShadowMask() ) );', `float k = 0.; for (int i = -1; i < 2; i++) for (int j = -1; j < 2; j++) k += texture2D(shape, vU + vec2(float(i), float(j)) * vec2(.0045, .009), 1.).a / 9.;
          vec2 q = abs(vL) - half_; float d = length(max(q, 0.)) + min(max(q.x, q.y), 0.), near = .82 * (d < 0. ? 1. : exp(-d / .16)); float sun = .66 * k * getShadowMask() * vSun;
          gl_FragColor = vec4(color, 1. - (1. - near) * (1. - sun));`);
    };
    return { geometry: g, material: mat };
  }
  return bake;
}

export async function createDrive(T, { renderer, root, mats, car, settle }) {
  const scene = new T.Scene(), camera = new T.PerspectiveCamera(60, 1, .2, 1100), town = { value: new T.Vector4(0, 24, -22, 1) }, time = { value: 0 }, shared = { town, time, noiseMap: { value: noise(T) } };
  const { picture, env } = sky(T, renderer); scene.background = picture; scene.environment = env; scene.environmentIntensity = .92; scene.fog = new T.FogExp2(SKYLINE, .0021);
  await settle();
  const cars = vehicles(T, shared); await settle(); const street = buildStreet(T, shared, cars), ground = new T.Group(); ground.rotation.y = Math.PI; ground.add(street.group); scene.add(ground); await settle();

  // ---------- one big picture of the street's own shadows, taken once ----------
  const sun = new T.DirectionalLight('#ffe9c9', 3.9), dir = new T.Vector3(...SUN).normalize(); sun.castShadow = true; scene.add(sun, sun.target);
  const ex = new T.Vector3(1, 0, 0).addScaledVector(dir, -dir.x).normalize(), ey = new T.Vector3().crossVectors(dir, ex), lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9], p = new T.Vector3();
  for (const x of [-street.size.to, -street.size.from]) for (const y of [0, 34]) for (const z of [-55, 55]) { p.set(x, y, z); [ex, ey, dir].forEach((a, i) => { const v = p.dot(a); lo[i] = Math.min(lo[i], v); hi[i] = Math.max(hi[i], v); }); }
  const middle = new T.Vector3().addScaledVector(ex, (lo[0] + hi[0]) / 2).addScaledVector(ey, (lo[1] + hi[1]) / 2).addScaledVector(dir, (lo[2] + hi[2]) / 2), depth = (hi[2] - lo[2]) / 2 + 5;
  const c = sun.shadow.camera; Object.assign(c, { left: (lo[0] - hi[0]) / 2, right: (hi[0] - lo[0]) / 2, top: (hi[1] - lo[1]) / 2, bottom: (lo[1] - hi[1]) / 2, near: 1, far: depth * 2 }); c.up.copy(ey); c.updateProjectionMatrix();
  sun.target.position.copy(middle); sun.position.copy(middle).addScaledVector(dir, depth); sun.shadow.mapSize.set(Math.min(8192, renderer.capabilities.maxTextureSize), 1024); sun.shadow.bias = -.0006; sun.shadow.normalBias = .10; sun.shadow.radius = 1.6;
  renderer.shadowMap.enabled = true; renderer.shadowMap.type = T.PCFShadowMap; renderer.shadowMap.autoUpdate = false;
  { street.show(0); street.all(true); ground.position.x = 0; const eye = new T.PerspectiveCamera(1, 1, .1, .2), tiny = new T.WebGLRenderTarget(4, 4), old = renderer.getRenderTarget(); eye.position.y = 900; eye.lookAt(0, 2000, 1); eye.position.y = 900; renderer.shadowMap.needsUpdate = true; renderer.setRenderTarget(tiny); renderer.render(scene, eye); renderer.setRenderTarget(old); tiny.dispose(); street.all(false); }
  const shadowAt0 = sun.shadow.matrix.clone(), slide = new T.Matrix4(); await settle();

  // ---------- the car: body on springs, wheels that roll and steer ----------
  const rigs = new Map(), bake = shades(T, renderer), p_ = p; let CAR, home, body, wheels, fine, rim, rev, dial, shade;
  const about = (o, at, axis) => { const A = new T.Vector3(...at), X = new T.Vector3(...axis).normalize(), q = new T.Quaternion(); return a => { q.setFromAxisAngle(X, a); o.quaternion.copy(q); o.position.copy(A).sub(p_.copy(A).applyQuaternion(q)); }; };
  function rig() {
    const body = new T.Group(), node = n => root.getObjectByName(n), home = root.parent;
    for (const n of ['body', 'left', 'right', 'steer', 'rev', 'speed']) body.add(node(n)); body.add(mats.glow); root.add(body);
    const wheels = ['wheelFL', 'wheelFR', 'wheelRL', 'wheelRR'].map(n => { const w = node(n), pivot = new T.Group(), spin = new T.Group(); pivot.position.copy(w.position); w.position.set(0, 0, 0); root.add(pivot); pivot.add(spin); spin.add(w); return { pivot, spin, front: n[5] === 'F' }; });
    const fine = []; root.traverse(o => { if (o.isMesh && ['mark', 'cold', 'lcd', 'face', 'button', 'strip', 'screen', 'handle', 'needle', 'gap_', 'wood'].includes(o.material.name)) fine.push(o); });      // too small to be seen from outside
    const FACE = [.9678, -.2516, 0], rim = about(node('steer'), car.wheel, [.900, .436, 0]), rev = about(node('rev'), car.revs, FACE), dial = about(node('speed'), car.speed, FACE), { l, w, h } = car.size;
    const cast = bake(root, SUN, l, w, h), shade = new T.Mesh(cast.geometry, cast.material); shade.receiveShadow = true; shade.position.y = .012; shade.visible = false; root.add(shade);
    return { CAR: car.size, home, body, wheels, fine, rim, rev, dial, shade };
  }
  // choose the car to drive; each one is prepared once
  function mount(next) { ({ root, mats, car } = next); if (!rigs.has(root)) rigs.set(root, rig()); ({ CAR, home, body, wheels, fine, rim, rev, dial, shade } = rigs.get(root)); if (me) { me.l = CAR.l; me.w = CAR.w; } }
  let me = null; mount({ root, mats, car });
  const others = traffic(T, cars, street.group, (k, cap) => { const holder = new T.Mesh(k.geometry), b = bake(holder, [-SUN[0], SUN[1], -SUN[2]], k.l, k.w, k.h); return new T.InstancedMesh(b.geometry, b.material, cap); });

  // ---------- state ----------
  me = { s: START, u: lane(1), v: 0, psi: 0, steer: 0, l: CAR.l, w: CAR.w }; const input = { left: 0, right: 0, gas: 0, brake: 0 };
  const run = { points: 0, passed: 0, streak: 0, best: 0, from: START, top: 0, over: false, last: 0, side: 0, news: [], calm: 0 };
  let cam = 0, follow = me.u, look = 0, roll = 0, pitch = 0, shake = 0, lat = 0, along = 0, turnWheel = 0, revs = 900, on = false, since = 0, wide = 1, reach = 1;
  const tell = (kind, text, points = 0) => run.news.push({ kind, text, points });

  function restart() {
    Object.assign(me, { s: START, u: lane(1), v: 13.9, psi: 0, steer: 0 }); Object.assign(run, { points: 0, passed: 0, streak: 0, best: 0, from: START, top: 0, over: false, last: -9, side: 0, news: [], calm: 1.2 }); follow = me.u; look = roll = pitch = shake = lat = along = since = 0; others.reset(START); for (const c of others.list) c.seen = c.s > me.s;
  }

  function hit(c, ds, du, ox, oz) {
    const dv = me.v - c.v; run.streak = 0; run.side = 0; shake = Math.min(1, .35 + Math.abs(dv) * .04);
    if (oz < ox * .5 && oz < .7) { const k = Math.sign(du) || 1; me.u -= k * (oz + .03); me.psi = -k * .07; me.v *= .95; if (c.dir) { c.push = k * 2.6; c.shake = 1; c.wait = 3; } if (run.calm <= 0) tell('bad', 'Задел бок'); run.calm = 1; return; }
    if (ds > 0) { me.s -= ox + .05; if (dv > 11) { run.over = true; me.v = Math.max(0, c.v * .5); c.v += dv * .35; c.hit = 9; c.shake = 1; shake = 1.5; tell('crash', 'Авария'); } else { me.v = Math.max(0, c.v - 1.5); c.v += dv * .4; c.shake = .6; if (run.calm <= 0) tell('bad', 'Толкнул впереди'); run.calm = 1; } }
    else { c.v = Math.max(0, me.v - 2); c.hit = 1; me.s += ox + .05; me.v += 1.5; }
  }

  function physics(dt) {
    const v = me.v, want = run.over ? 0 : clamp(input.right - input.left, -1, 1); since += dt; run.calm -= dt; me.steer += (want - me.steer) * ease(want ? 8 : 10, dt);
    const side = clamp(v * .34, 0, 7.6), aim = me.steer * Math.asin(clamp(side / Math.max(v, 7), 0, .55)), before = me.psi; me.psi += (aim - me.psi) * ease(6.5, dt);
    let a = -(.35 + v * .018); if (run.over) a = v > .1 ? -13 : 0; else if (input.brake) a = -10.5; else if (input.gas) a = 6.4 * Math.max(0, 1 - (v / 59) ** 1.6) - .1;
    me.v = Math.max(0, v + a * dt); me.s += me.v * Math.cos(me.psi) * dt; me.u += me.v * Math.sin(me.psi) * dt; run.top = Math.max(run.top, me.v);
    const l = EDGE.left + CAR.w / 2, r = EDGE.kerb - .12 - CAR.w / 2; if (me.u < l || me.u > r) { me.u = clamp(me.u, l, r); me.psi *= .2; me.v *= Math.exp(-dt * 1.1); if (me.v > 6) { shake = Math.max(shake, .35); if (run.streak > 1) tell('bad', 'Бордюр'); run.streak = 0; } }
    const g = me.v * (me.psi - before) / Math.max(dt, .001); lat += (g - lat) * ease(9, dt); along += (a * (me.v > .1 ? 1 : 0) - along) * ease(6, dt);

    for (const c of others.list) {
      if (c.dir < 0) continue; const ds = c.s - me.s, du = c.u - me.u, ox = (c.kind.l + CAR.l) / 2 - Math.abs(ds), oz = (c.kind.w + CAR.w) / 2 - .06 - Math.abs(du);
      if (ox > 0 && oz > 0) { hit(c, ds, du, ox, oz); if (run.over) return; }
      if (Math.abs(ds) < 9) c.near = Math.min(c.near ?? 9, -oz); const ahead = ds > 0;
      if (c.seen && !ahead && ds < -1.5 && ds > -30) { // overtaken
        c.seen = false; const gap = c.near; c.near = 9; if (me.v > c.v && me.v > 11 && gap < 4.4) {
          const s = Math.sign(du) || 1, fresh = since - run.last < 5, close = gap < .95; run.passed++; const weave = fresh && s !== run.side; run.streak = fresh ? run.streak + (weave || close ? 1 : 0) : 1; run.side = s; run.last = since; run.best = Math.max(run.best, run.streak);
          const n = Math.max(1, Math.min(10, run.streak)), pts = Math.round((10 + (close ? 30 + 40 * (1 - gap / .95) : 0) + (weave ? 25 : 0)) * n * (me.v > 27 ? 1.5 : 1) / 5) * 5; run.points += pts; tell(weave ? 'weave' : close ? 'close' : 'pass', weave ? 'Шашка' : close ? 'Впритирку' : 'Обгон', pts);
        }
      } else if (ahead && ds > 3) { c.seen = true; if (ds > 9) c.near = 9; }
    }
    if (since - run.last > 5) run.streak = 0;
    const S = me.s % LENGTH; for (const c of street.parked) { let ds = c.s - S; if (ds < -LENGTH / 2) ds += LENGTH; if (Math.abs(ds) > 8) continue; const du = c.u - me.u, ox = (c.l + CAR.l) / 2 - Math.abs(ds), oz = (c.w + CAR.w) / 2 - .06 - Math.abs(du); if (ox > 0 && oz > 0) { hit({ v: 0, kind: c }, ds, du, ox, oz); if (run.over) return; } }
  }

  // ---------- picture ----------
  const eye = new T.Vector3(), at = new T.Vector3(), jig = () => (Math.sin(since * 47) + Math.sin(since * 31.7)) * .5;
  function pose(dt) {
    const S = ((me.s % LENGTH) + LENGTH) % LENGTH, z = -(bend(S) + me.u), yaw = -Math.atan(slope(S)) - me.psi, kmh = me.v * 3.6;
    street.show(S, reach, CAMERAS[cam].id === 'cabin' ? 90 : 5); street.group.position.x = 0; others.draw(me, since); town.value.set(S, -(bend(S) + EDGE.otherWall), -(bend(S) + EDGE.wall), 1); time.value += dt;
    sun.shadow.matrix.copy(shadowAt0).multiply(slide.makeTranslation(-S, 0, 0));
    root.position.set(0, 0, z); root.rotation.set(0, yaw, 0); shake = Math.max(0, shake - dt * 1.5);
    const bump = me.v > 1 ? .0022 * Math.sin(me.s * 1.9) + .0016 * Math.sin(me.s * 3.7) : 0; roll += (clamp(lat * .0052, -.05, .05) - roll) * ease(8, dt); pitch += (clamp(-along * .0026, -.02, .03) - pitch) * ease(7, dt);
    body.rotation.set(roll + shake * .02 * jig(), 0, pitch); body.position.y = bump + shake * .02 * jig();
    const goal = me.steer * lerp(.42, .055, clamp(me.v / 30, 0, 1)); turnWheel += (goal - turnWheel) * ease(12, dt); for (const w of wheels) { w.spin.rotation.z += me.v * dt / .302; if (w.front) w.pivot.rotation.y = -turnWheel; }
    rim(-clamp(me.steer * lerp(2.2, .55, clamp(me.v / 30, 0, 1)), -2.4, 2.4));
    const gear = [0, 32, 62, 98, 140, 400].findIndex(t => kmh < t), low = [0, 0, 20, 42, 66, 96][gear], top = [1, 38, 72, 110, 155, 235][gear], target = run.over ? 0 : clamp(1100 + (kmh - low) / (top - low) * 5100 + (input.gas ? 250 : -200), 850, 6700); revs += (target - revs) * ease(9, dt);
    const sweep = 264 * Math.PI / 180; rev(-sweep * revs / 7000); dial(-sweep * clamp(kmh / car.scale, 0, 1)); mats.setBrake(input.brake && !run.over ? 1 : 0);
    root.updateMatrixWorld(true); mats.setHome(body.matrixWorld);

    const id = CAMERAS[cam].id, tight = camera.aspect < .8; mats.setInside(id === 'cabin'); for (const o of fine) o.visible = id === 'cabin'; mats.setGain(id === 'cabin' ? 1.55 : 1); follow += (me.u - follow) * ease(id === 'chase' ? 4.2 : 99, dt); look += (me.psi - look) * ease(3.5, dt);
    let fov = 58 + 13 * clamp(me.v / 50, 0, 1);
    if (id === 'chase') {
      const back = (tight ? 6.9 : 5.7) + me.v * .012 - along * .035, h = (tight ? 2.15 : 1.78); const s = S - back, t = -Math.atan(slope(S)); eye.set(back * Math.cos(t), h + shake * .06 * jig(), -(bend(S) + follow) - back * Math.sin(t) * -1);
      eye.z = -(bend(s) + follow); at.set(-14, tight ? 1.0 : .95, -(bend(S + 14) + follow + (me.u - follow) * .5 + Math.sin(look) * 5)); camera.near = .3;
    } else if (id === 'cabin') { body.localToWorld(eye.set(...car.eye)); body.localToWorld(at.set(...car.ahead)); eye.y += shake * .01 * jig(); fov = tight ? 74 : 62 + 6 * clamp(me.v / 50, 0, 1); camera.near = .06; }
    else { body.localToWorld(eye.set(...car.bonnet)); body.localToWorld(at.set(-12, .72, 0)); eye.y += shake * .02 * jig(); fov += 6; camera.near = .15; }
    camera.position.copy(eye); camera.up.set(0, Math.cos(roll * .3), Math.sin(roll * .3)); camera.lookAt(at); wide += (fov - wide) * (dt ? ease(5, dt) : 1); camera.fov = camera.aspect < 1.1 && id !== 'cabin' ? clamp(2 * Math.atan(Math.tan(wide * Math.PI / 360) * 1.02 / Math.max(camera.aspect, .55)) * 57.296, wide, 82) : wide; camera.updateProjectionMatrix(); mats.glow.face(p.copy(eye).sub(root.position));
  }
  const lerp = (a, b, k) => a + (b - a) * k;
  // the road behind, for the mirrors: only needed when sitting inside
  const back = new T.PerspectiveCamera(46, 3, .5, 400), glass = new T.WebGLRenderTarget(768, 256, { type: T.HalfFloatType, samples: 2 }), way = new T.Matrix4(); let turnOf = 0;
  function mirrors() {
    if (CAMERAS[cam].id !== 'cabin') return mats.setRear(null);
    if (turnOf++ % 2 && glass.used) return; glass.used = true; body.localToWorld(back.position.set(...car.behind)); body.localToWorld(at.set(9, .85, 0)); back.up.set(0, 1, 0); back.lookAt(at); back.updateMatrixWorld(); way.copy(back.matrixWorldInverse).setPosition(0, 0, 0).premultiply(back.projectionMatrix);
    mats.setRear(null); root.visible = false; const old = renderer.getRenderTarget(); renderer.setRenderTarget(glass); renderer.render(scene, back); renderer.setRenderTarget(old); root.visible = true; mats.setRear(glass.texture, way);
  }
  function step(dt) { let left = Math.min(dt, .25); while (left > 1e-5) { const h = Math.min(left, 1 / 60); if (!run.over || me.v > 0) physics(h); else since += h; others.step(h, me); left -= h; } }

  // ---------- in and out ----------
  function enter() { on = true; scene.add(root); shade.visible = true; root.traverse(o => { if (o.isMesh) o.receiveShadow = true; }); mats.setCut(9); mats.setTown(town.value); restart(); wide = 0; pose(0); wide = camera.fov; }
  function leave() { on = false; for (const o of fine) o.visible = true; mats.setRear(null); shade.visible = false; home.add(root); root.position.set(0, 0, 0); root.rotation.set(0, 0, 0); body.rotation.set(0, 0, 0); body.position.set(0, 0, 0); for (const w of wheels) { w.pivot.rotation.y = 0; w.spin.rotation.z = 0; } rim(0); rev(0); dial(0); mats.setBrake(0); mats.setGain(1); mats.setInside(false); root.updateMatrixWorld(true); mats.setHome(null); mats.setTown(null); }
  return {
    scene, camera, input, run, me, count: street.count, traffic: others, enter, leave, restart, mount, exposure: 1.0,
    get camera_() { return CAMERAS[cam]; }, nextCamera() { cam = (cam + 1) % CAMERAS.length; wide = 0; pose(0); return CAMERAS[cam]; }, setReach(k) { reach = k; },
    resize(w, h) { camera.aspect = w / h; wide = 0; if (on) pose(0); }, step, frame(dt) { step(dt); pose(dt); mirrors(); },
  };
}
