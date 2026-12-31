// Studio light, materials and floor shadow for the car model.
// Model space: metres, y up, nose towards -x, the car's right side towards -z.

const FLOOR = { x0: -3.4, x1: 3.4, z0: -2.2, z1: 2.2 };

import { ACROSS } from './mold.js';

// chip = what the button shows, color = what the shader needs
export const PAINTS = [
  { id: 'red',    name: 'Красный',     chip: '#b5121b', color: '#9c0b12', metal: 0,   rough: .50 },
  { id: 'blue',   name: 'Синий',       chip: '#1f3f78', color: '#12284f', metal: .55, rough: .40 },
  { id: 'green',  name: 'Зелёный',     chip: '#1b564f', color: '#0f3a36', metal: .55, rough: .40 },
  { id: 'silver', name: 'Серебристый', chip: '#b4b8bc', color: '#aeb3b8', metal: .80, rough: .36 },
  { id: 'white',  name: 'Белый',       chip: '#f2f2ee', color: '#e4e4df', metal: 0,   rough: .50 },
  { id: 'black',  name: 'Чёрный',      chip: '#1a1b1d', color: '#08090a', metal: 0,   rough: .45 },
];

// ---------- studio: soft light panels drawn into an environment map ----------
export function studio(T, renderer, scene) {
  renderer.outputColorSpace = T.SRGBColorSpace;
  renderer.toneMapping = T.NeutralToneMapping;
  renderer.toneMappingExposure = 1.0;
  const room = new T.Scene();
  room.add(new T.Mesh(new T.SphereGeometry(10, 64, 32), new T.ShaderMaterial({
    side: T.BackSide,
    vertexShader: 'varying vec3 d; void main(){ d = position; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.); }',
    fragmentShader: `
      varying vec3 d;
      float panel(vec2 p, vec2 half_, float soft){ vec2 q = smoothstep(half_ + soft, half_ - soft, abs(p)); return q.x * q.y; }
      void main(){
        vec3 n = normalize(d);
        float up = n.y;
        vec3 c = mix(vec3(.20,.205,.215), vec3(.10,.105,.115), smoothstep(.05, .75, up));     // walls to ceiling
        c = mix(c, vec3(.34,.335,.33), smoothstep(.02, -.10, up));                            // bright floor
        c = mix(c, vec3(.20), smoothstep(-.35, -.95, up));
        if (up > .02) {
          vec2 p = n.xz / up;                                                                 // ceiling plane at unit height
          c += vec3(1.,.99,.97) * 6.2 * panel(p - vec2(-.05, 0.), vec2(1.05, .36), .16);
          c += vec3(.92,.96,1.) * 1.3 * panel(p - vec2(-1.9, 0.), vec2(.42, .70), .25);
          c += vec3(1.,.97,.92) * 1.1 * panel(p - vec2(2.1, 0.), vec2(.42, .70), .25);
        }
        if (abs(n.z) > .05) {                                                                 // long side strips
          vec2 p = vec2(n.x, n.y) / abs(n.z);
          c += vec3(.95,.98,1.) * 2.7 * panel(p - vec2(-.1, .52), vec2(1.55, .13), .10);
        }
        if (abs(n.x) > .05) {                                                                 // front and rear panels
          vec2 p = vec2(n.z, n.y) / abs(n.x);
          c += vec3(1.) * 1.7 * panel(p - vec2(0., .50), vec2(.62, .15), .12);
        }
        gl_FragColor = vec4(c, 1.);
      }`,
  })));
  const pmrem = new T.PMREMGenerator(renderer);
  scene.environment = pmrem.fromScene(room, 0, .1, 50).texture;
  scene.environmentIntensity = 1.0;
  pmrem.dispose();
}

// ---------- backdrop: a seamless studio, lit floor running into the wall ----------
export function stage(T) {
  const m = new T.ShaderMaterial({
    side: T.BackSide, depthWrite: false, depthTest: false,
    vertexShader: 'varying vec3 d; void main(){ vec4 w = modelMatrix * vec4(position, 1.); d = w.xyz - cameraPosition; gl_Position = projectionMatrix * viewMatrix * w; }',
    fragmentShader: `
      varying vec3 d;
      float hash(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
      void main(){
        vec3 n = normalize(d);
        vec3 far_ = vec3(.780,.772,.752), near_ = vec3(.905,.900,.885), top = vec3(.560,.552,.535);
        float r = n.y < -.0005 ? length((cameraPosition + n * (cameraPosition.y / -n.y)).xz) : 1e4;
        vec3 c = mix(near_, far_, smoothstep(1.5, 13., r));
        c = mix(c, top, smoothstep(.02, .85, n.y));
        c += (hash(gl_FragCoord.xy) - .5) / 200.;
        gl_FragColor = vec4(c, 1.);
      }`,
  });
  const s = new T.Mesh(new T.SphereGeometry(50, 32, 16), m); s.renderOrder = -2; s.frustumCulled = false; return s;
}

// ---------- floor: only the baked soft shadow of the car ----------
export function floor(T, map) {
  map.colorSpace = T.NoColorSpace; map.minFilter = map.magFilter = T.LinearFilter; map.generateMipmaps = false;
  const g = new T.PlaneGeometry(FLOOR.x1 - FLOOR.x0, FLOOR.z1 - FLOOR.z0);
  g.rotateX(-Math.PI / 2);
  const m = new T.ShaderMaterial({
    transparent: true, depthWrite: false, uniforms: { map: { value: map }, k: { value: .94 } },
    vertexShader: 'varying vec2 v; void main(){ v = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.); }',
    fragmentShader: 'uniform sampler2D map; uniform float k; varying vec2 v; void main(){ float a = 1. - texture2D(map, v).r; vec2 e = smoothstep(vec2(0.), vec2(.10), v) * smoothstep(vec2(1.), vec2(.90), v); gl_FragColor = vec4(.060, .057, .055, clamp(a * k, 0., 1.) * e.x * e.y); }',
  });
  const p = new T.Mesh(g, m); p.renderOrder = -1; return p;
}

// ---------- materials ----------
const SPEC = {
  paint:     { roughness: .5, specularIntensity: .45, clearcoat: 1, clearcoatRoughness: .025 },
  gap:       { color: '#050506', roughness: 1 },
  under:     { color: '#0c0c0d', roughness: 1 },
  black:     { color: '#222326', roughness: .56 },
  chrome:    { color: '#e9ebed', metalness: 1, roughness: .07 },
  mirror:    { color: '#dfe5ea', metalness: 1, roughness: .02 },
  steel:     { color: '#26282b', metalness: .4, roughness: .55 },
  exhaust:   { color: '#4c4d4f', metalness: 1, roughness: .46 },
  hubcap:    { color: '#a9adb2', metalness: .55, roughness: .36, clearcoat: .5, clearcoatRoughness: .25 },
  tyre:      { color: '#2b2b2d', roughness: .82 },
  glass:     { color: '#18231f', roughness: .02, glass: .34 },
  glassrear: { color: '#141d1a', roughness: .02, glass: .46 },
  glassblk:  { color: '#040404', roughness: .05 },
  lens:      { color: '#c9d0d4', roughness: .05, glass: .12, flutes: .42 },
  lensred:   { color: '#a3040c', roughness: .45, clearcoat: 1, clearcoatRoughness: .04, lamp: 'tail' },
  smoke:     { color: '#6d6c69', roughness: .45, clearcoat: 1, clearcoatRoughness: .04, lamp: 'smoke' },
  lensamber: { color: '#e0620a', roughness: .30, clearcoat: 1, clearcoatRoughness: .06 },
  amberbulb: { color: '#f08a14', roughness: .25, clearcoat: 1 },
  reflector: { color: '#e2e6e9', metalness: 1, roughness: .14, flutes: .30 },
  plate:     { color: '#ecece8', roughness: .38 },
  ink:       { color: '#0b0b0c', roughness: .5 },
  // cabin; inside = share of the light that finds its way into corners, weave and grain = surface drawn by the shader
  seat:      { color: '#494b50', roughness: .96, inside: 1, weave: 1 },
  cloth:     { color: '#5b5e64', roughness: 1, inside: 1, weave: 2 },
  dash:      { color: '#393a3d', roughness: .72, specularIntensity: .7, inside: 1, grain: 1 },
  button:    { color: '#1f2022', roughness: .50, inside: 1 },
  strip:     { color: '#2c2d30', roughness: .32, inside: 1 },
  handle:    { color: '#1b1c1e', roughness: .38, inside: 1 },
  face:      { color: '#141517', roughness: .70, inside: 1 },
  mark:      { color: '#f0efe9', roughness: .60, inside: 1 },
  lcd:       { color: '#7a3508', roughness: .60, inside: 1, emissive: '#ff7a1e', emissiveIntensity: .55 },
  cold:      { color: '#4f8fe0', roughness: .60, inside: 1 },
  belt:      { color: '#1d1e20', roughness: .90, inside: 1 },
  mat:       { color: '#2b2d31', roughness: 1, inside: 1, weave: 1 },
  wheelrim:  { color: '#242527', roughness: .58, inside: 1, grain: 1 },
  carpet:    { color: '#303236', roughness: 1, inside: 1, weave: 1 },
  headliner: { color: '#bdbab1', roughness: 1, inside: 1, weave: 1 },
  wood:      { color: '#5a2f16', roughness: .30, inside: 1, burl: 1, clearcoat: .8, clearcoatRoughness: .08 },
  screen:    { color: '#1a0d06', roughness: .2, inside: 1 },
  needle:    { color: '#ff3b14', roughness: .6, inside: 1 },
};

// Lamp glass seen in the photos, drawn in the car's own coordinates:
// a = distance from the centre line, h = height, x = length (nose is negative).
const LAMP = {
  tail: `
    { float a = abs(vWP.z), h = vWP.y, x = vWP.x, b, bars = 0., g = 1.; vec2 q;
      if (a > .5895) {
        if (a < .672) { q = vec2(a * .885 - x * .46, h); b = .80 + .22 * exp(-pow((h - .765) / .05, 2.)); bars = 1.; }
        else if (x > 2.073) { q = vec2(a * .69 - x * .72, h); vec2 d = vec2((a - .706) / .030, (h - .740) / .045); b = .46 + 1.25 * exp(-dot(d, d)); }
        else { q = vec2(x, h); g = 0.; vec2 d = vec2((x - 2.031) / .021, (h - .812) / .030); b = .60 - .24 * smoothstep(1.15, .85, length(d)); }
        b *= .72 + .28 * smoothstep(.0016, .0034, abs(a - .672));
      } else {
        q = vec2(a, h);
        vec2 d1 = vec2((a - .540) / .045, (h - .760) / .060), d2 = vec2((a - .424) / .026, (h - .752) / .036);
        b = a > .4865 ? .74 + .42 * exp(-dot(d1, d1)) : .52 + 1.25 * exp(-dot(d2, d2));
      }
      q *= 6.2832 / vec2(.0036, .0043);
      float px = max(fwidth(q.x), fwidth(q.y)), soft = clamp(1.35 - px * .42, 0., 1.);
      float dots = .55 + 1.8 * pow(.5 + .5 * cos(q.x), 1.5) * pow(.5 + .5 * cos(q.y), 1.5);
      float lines = .62 + .76 * smoothstep(-.3, .3, cos(q.y));
      b *= mix(1., mix(dots, lines, bars), soft * g * .75);
      lampGlow = b;
      diffuseColor.rgb = mix(vec3(.62, .004, .008), vec3(1., .16, .05), smoothstep(.9, 1.9, b)) * b; }`,
  smoke: `
    { float a = abs(vWP.z), h = vWP.y; vec2 q = vec2(a, h) * 6.2832 / vec2(.0036, .0043);
      vec2 d = vec2((a - .3616) / .026, (h - .741) / .022);
      float b = h > .799 ? .30 + .62 * exp(-pow((h - .816) / .011, 2.)) : .30 + 1.9 * exp(-dot(d, d));
      b *= .55 + .45 * smoothstep(.0008, .0030, abs(h - .799));
      float px = max(fwidth(q.x), fwidth(q.y)), soft = clamp(1.35 - px * .42, 0., 1.);
      b *= mix(1., .55 + 1.8 * pow(.5 + .5 * cos(q.x), 1.5) * pow(.5 + .5 * cos(q.y), 1.5), soft * .75);
      lampGlow = 0.; diffuseColor.rgb = vec3(.47, .455, .42) * b; }`,
};

// the same for the Audi 100: one red band over the whole lid
LAMP.tail100 = `
    { float a = abs(vWP.z) * .9737, h = vWP.y + .0168, b, dot_ = 0., white = 0.; vec2 q = vec2(a, h);
      if (a > .5905) {
        float x = vWP.x; q = a < .72 ? vec2(a * .885 - x * .46, h) : vec2(x, h); vec2 d = vec2((a - .676) / .030, (h - .785) / .075);
        b = .50 + .85 * exp(-dot(d, d)) + .20 * step(a, .652); dot_ = step(a, .652) + .35;
        b *= .74 + .26 * smoothstep(.0014, .0032, abs(a - .652));
      } else if (a > .386) {
        vec2 d = vec2((a - .437) / .020, (h - .790) / .062), e = vec2((a - .532) / .032, (h - .790) / .082); b = .50 + 1.05 * exp(-dot(d, d)) + .62 * exp(-dot(e, e)); dot_ = .8;
        b *= .72 + .28 * smoothstep(.0014, .0032, a - .386);
      } else {
        b = .40; vec2 r = smoothstep(vec2(.0012), vec2(-.0012), abs(vec2(a - .3435, h - .756)) - vec2(.0405, .0455)); white = r.x * r.y;
      }
      vec2 w = q * 6.2832 / vec2(.0036, .0043); float px = max(fwidth(w.x), fwidth(w.y)), soft = clamp(1.35 - px * .42, 0., 1.);
      b *= mix(1., .55 + 1.8 * pow(.5 + .5 * cos(w.x), 1.5) * pow(.5 + .5 * cos(w.y), 1.5), soft * dot_ * .7);
      float ribs = mix(.42, smoothstep(-.25, .35, cos((h - .756) * 6.2832 / .0076)), clamp(1.6 - fwidth(h) * 330., 0., 1.));
      lampGlow = b * (1. - white * .6);
      diffuseColor.rgb = mix(mix(vec3(.60, .004, .008), vec3(1., .15, .05), smoothstep(.85, 1.8, b)) * b, vec3(.62, .30, .27), white * ribs * .8); }`;
// its turn signals: fine level ribs and the bulb behind them
LAMP.amber = `
    if (vWP.x < -1.7) { float h = vWP.y, x = vWP.x, w = h * 6.2832 / .0052, soft = clamp(1.7 - fwidth(w) * .55, 0., 1.); vec2 d = vec2((abs(vWP.z) - .765) / .030, (h - .700) / .036);
      float b = .62 + .75 * exp(-dot(d, d)) + .18 * exp(-pow((h - .765) / .012, 2.)); b *= 1. + .20 * sin(w) * soft;
      diffuseColor.rgb = mix(diffuseColor.rgb, vec3(1., .42, .05), smoothstep(.9, 1.4, b) * .7) * b; }`;

// soft halo in front of each headlamp, visible only from ahead
function glow(T, [lx, ly, lz]) {
  const c = document.createElement('canvas'); c.width = c.height = 128;
  const x = c.getContext('2d'), g = x.createRadialGradient(64, 64, 0, 64, 64, 64);
  for (const [at, a] of [[0, 1], [.12, .62], [.3, .22], [.6, .05], [1, 0]]) g.addColorStop(at, `rgba(255,244,222,${a})`);
  x.fillStyle = g; x.fillRect(0, 0, 128, 128);
  const map = new T.CanvasTexture(c), both = new T.Group(); map.colorSpace = T.SRGBColorSpace; both.visible = false;
  for (const z of [-lz, lz]) {
    const s = new T.Sprite(new T.SpriteMaterial({ map, transparent: true, blending: T.AdditiveBlending, depthTest: false, depthWrite: false, toneMapped: false }));
    s.position.set(lx, ly, z); s.scale.setScalar(.80); s.renderOrder = 5; both.add(s);
  }
  both.face = eye => { for (const s of both.children) { const d = eye.clone().sub(s.position).normalize(); s.material.opacity = Math.max(0, Math.min(1, (-d.x - .12) / .75)) ** 1.4; } };
  return both;
}

const num = v => (+v).toFixed(4), vec = v => `vec3(${v.map(num).join()})`;

export function dress(T, root, floorMap, car) {
  const { open } = car, big = car.id === '100', eye = vec(car.eye), inner = vec(car.mirrors.inner), [ox, oy, oz] = car.mirrors.outer;
  const made = {}, shared = { floorMap: { value: floorMap }, lift: { value: 0 }, cut: { value: 9 }, gain: { value: 1 }, home: { value: new T.Matrix4() }, rear: { value: null }, rearWay: { value: new T.Matrix4() }, rearOn: { value: 0 }, town: { value: new T.Vector4() } };
  const make = name => {
    const { glass, lamp: lamp_, flutes, inside, weave, grain, burl, ...props } = { ...(SPEC[name] || { color: '#ff00ff' }) }, lamp = big && lamp_ === 'tail' ? 'tail100' : big && name === 'lensamber' ? 'amber' : lamp_;
    if (car.cabin[name]) props.color = car.cabin[name];
    const m = new T.MeshPhysicalMaterial(props); m.name = name;
    if (glass !== undefined) { m.transparent = true; m.opacity = glass; m.depthWrite = false; }
    if (name === 'under' || name === 'paint' || name === 'black' || name === 'headliner') m.side = T.DoubleSide;   // these are seen from inside too
    const foot = open.keep && name === 'black', kind = [foot && 'foot', name === 'paint' && 'paint', name === 'mirror' && 'mirror', lamp, flutes && 'flutes', glass !== undefined && 'glass', weave && 'weave', grain && 'grain', burl && 'burl'].filter(Boolean).join() || 'plain';
    m.customProgramCacheKey = () => kind + car.id;                 // materials with the same edits share one program
    m.onBeforeCompile = s => {
      Object.assign(s.uniforms, shared, { inside: { value: inside || 0 }, weave: { value: weave || 0 }, stays: { value: name === 'seat' || name === 'cloth' ? 9 : inside && name !== 'headliner' && name !== 'belt' ? open.trim : 0 }, rib: { value: flutes || 0 } });
      s.vertexShader = s.vertexShader
        .replace('#include <common>', '#include <common>\nattribute vec3 color; varying float vAO; varying vec3 vWP, vGP; uniform mat4 home;')
        .replace('#include <project_vertex>', '#include <project_vertex>\nvAO = color.r; vGP = (modelMatrix * vec4(transformed, 1.)).xyz; vWP = (home * vec4(vGP, 1.)).xyz;');      // on the street the car moves: home leads back to its own coordinates
      let f = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying float vAO; varying vec3 vWP, vGP; uniform mat4 home; uniform sampler2D floorMap; uniform float lift, gain, inside, rib, weave, cut, stays; float lampGlow = 1.;' + ACROSS);
      // open top: everything above the window line is left out, except the seats, the wheel, the outside mirrors and the wipers
      f = f.replace('#include <clipping_planes_fragment>', `#include <clipping_planes_fragment>\nfloat cutAt = cut + ${num(open.slope)} * (vWP.x + .22); if (vWP.y > max(cutAt - (inside > 0. ? .035 : 0.), cut < 1.2 ? stays : 0.) && abs(vWP.z) < ${num(open.half)} - (vWP.y - ${num(open.y + .004)}) * .45 && vWP.x > ${num(open.x)}${foot ? ` && !(abs(vWP.z) > ${num(open.keep[2])} && vWP.x > ${num(open.keep[0])} && vWP.x < ${num(open.keep[1])} && vWP.y < 1.08)` : ''}) discard;`);
      // woven cloth and grained plastic, fading out before they can shimmer
      if (weave || grain || burl) f = f.replace('#include <common>', `#include <common>
        float h3(vec3 p){ p = fract(p * .3183099 + .1); p *= 17.; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
        float n3(vec3 x){ vec3 i = floor(x), f = fract(x); f = f * f * (3. - 2. * f);
          return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y), mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }`);
      if (grain) f = f.replace('#include <normal_fragment_maps>', `#include <normal_fragment_maps>
        { vec3 q = vWP * 1000.; float w = clamp(1.4 - length(fwidth(q)) * .9, 0., 1.);
          if (w > 0.) { float a = n3(q); vec3 g = vec3(n3(q + vec3(.35,0,0)), n3(q + vec3(0,.35,0)), n3(q + vec3(0,0,.35))) - a; normal = normalize(normal - (viewMatrix * vec4(g, 0.)).xyz * .38 * w); } }`);
      if (burl) f = f.replace('#include <color_fragment>', `#include <color_fragment>
        { vec3 q = vWP * vec3(20., 60., 20.); float k = n3(q) * .6 + n3(q * 2.7) * .4, l = .5 + .5 * sin(k * 34. + n3(q * 7.) * 3.); diffuseColor.rgb *= mix(.45, 1.55, l * .55 + k * .45); }`);      // walnut
      if (weave) f = f.replace('#include <color_fragment>', `#include <color_fragment>
        { // along the cloth: across the car, and up or back, whichever lies in the surface
          vec3 n = abs(normalize(cross(dFdx(vWP), dFdy(vWP)))); vec2 q = abs(vWP.z) > .68 ? vWP.xy : vec2(vWP.z, n.y > .75 ? vWP.x : vWP.y);
          vec2 t = q * 6.2832 / .0022; float w = clamp(1.5 - max(fwidth(t.x), fwidth(t.y)) * .5, 0., 1.);
          float thread = 1. + .16 * w * sin(t.x) * sin(t.y) + .10 * (n3(vWP * 300.) - .5) * clamp(1.5 - length(fwidth(vWP)) * 300., 0., 1.);
          diffuseColor.rgb *= thread;
          if (weave > 1.5) { // short slanted dashes in two tones
            vec2 c = q / vec2(.017, .017); c.x += .5 * mod(floor(c.y), 2.); vec2 e = fract(c) - .5; e.x -= e.y * .45; vec2 a = fwidth(c) + .02; float far_ = clamp(1.6 - max(a.x, a.y) * 2.2, 0., 1.);
            float d = smoothstep(.10 + a.x, .10 - a.x, abs(e.x)) * smoothstep(.34 + a.y, .34 - a.y, abs(e.y)); float odd = mod(floor(c.x) + floor(c.y * .5), 2.);
            diffuseColor.rgb = mix(diffuseColor.rgb, diffuseColor.rgb * mix(vec3(.42, .45, .52), vec3(1.55, 1.50, 1.45), odd), d * far_ * .85); } }`);
      // vertical ribs of the headlamp glass: they bend both the reflection on the glass and the view of the mirror behind it
      if (flutes) f = f.replace('#include <normal_fragment_maps>', `#include <normal_fragment_maps>
        { float w = vWP.z * 6.2832 / .0090, soft = clamp(1.7 - fwidth(w) * .55, 0., 1.);
          normal = normalize(normal + (viewMatrix * vec4(0., 0., 1., 0.)).xyz * sin(w) * rib * soft);
          // when switched on, the light sits round the bulb of the main lamp and fades towards its edges
          float a = abs(vWP.z); vec2 e = vec2((a - ${num(car.lamp[2])}) / .115, (vWP.y - ${num(car.lamp[1])}) / .062);
          lampGlow = a < ${num(car.split)} ? (.10 + 1.25 * exp(-1.7 * dot(e, e))) * (1. + .42 * sin(w) * soft) : .015; }`)
        .replace('#include <emissivemap_fragment>', 'totalEmissiveRadiance *= lampGlow;');
      if (lamp) f = f.replace('#include <color_fragment>', '#include <color_fragment>' + LAMP[lamp])
                     .replace('#include <emissivemap_fragment>', 'totalEmissiveRadiance *= lampGlow;');
      // the inner side of the body panels is trim, not paint
      if (name === 'paint') f = f.replace('#include <lights_physical_fragment>', `
        if (!gl_FrontFacing) { diffuseColor.rgb = vWP.y > .99 ? vec3(.36, .355, .335) : vec3(.012); metalnessFactor = 0.; roughnessFactor = 1.; }
        #include <lights_physical_fragment>
        if (!gl_FrontFacing) material.clearcoat = 0.;`);
      // baked occlusion for ambient light, plus the car's own shadow in the floor it reflects
      f = f.replace('#include <aomap_fragment>', `
        float ao = inside > 0. ? mix(pow(vAO, mix(1., .72, lift)), 1., .06 + .05 * lift) : vAO;
        vec3 Rw = inverseTransformDirection(reflect(-geometryViewDir, geometryNormal), viewMatrix);
        vec3 town_ = across(vGP, Rw); Rw = mat3(home) * Rw; float fl = 1.;
        if (Rw.y < -.02) { vec3 h = vWP + Rw * (-vWP.y / Rw.y); vec2 u = vec2((h.x + 3.4) / 6.8, (2.2 - h.z) / 4.4);
          vec2 e = smoothstep(vec2(-.02), vec2(.06), u) * smoothstep(vec2(1.02), vec2(.94), u);
          fl = mix(1., texture2D(floorMap, clamp(u, 0., 1.)).r, e.x * e.y * smoothstep(-.02, -.12, Rw.y)); }
        float nv = saturate(dot(geometryNormal, geometryViewDir));
        float so = saturate(pow(nv + ao, exp2(-16. * material.roughness - 1.)) - 1. + ao);
        reflectedLight.indirectDiffuse *= ao;
        reflectedLight.indirectSpecular *= so * fl * town_; reflectedLight.directDiffuse *= inside > 0. ? .55 * smoothstep(.40, .85, vAO) : smoothstep(.02, .40, vAO);
        #ifdef USE_CLEARCOAT
          clearcoatSpecularIndirect *= saturate(ao * 1.6) * fl * town_;
        #endif`);
      // the film curve swallows dark tones: undo that in the cabin, or grey plastic turns black and blue
      if (inside) f = f.replace('#include <opaque_fragment>', `#include <opaque_fragment>
        if (lift > 0.) { vec3 c = gl_FragColor.rgb * gain * toneMappingExposure; float m = min(c.r, min(c.g, c.b)); gl_FragColor.rgb = (c + (m < .04 ? .4 * sqrt(max(m, 0.)) - m : .04)) / toneMappingExposure; }`);
      // mirrors show the road behind: a picture taken by a camera that looks back
      if (name === 'mirror') f = f.replace('#include <common>', '#include <common>\nuniform sampler2D rear; uniform mat4 rearWay; uniform float rearOn;').replace('#include <opaque_fragment>', `#include <opaque_fragment>
        if (rearOn > .5) { vec3 C = abs(vWP.z) < .3 ? ${inner} : vec3(${num(ox)}, ${num(oy)}, sign(vWP.z) * ${num(oz)}), E = ${eye};      // each one is set for the driver's eyes, slightly domed
          vec3 way = normalize(vec3(1., -.045, abs(vWP.z) < .3 ? 0. : sign(vWP.z) * .13)), n = normalize(normalize(E - C) + way + (vWP - C) * .9), r = reflect(normalize(vWP - E), n); vec4 q = rearWay * vec4(transpose(mat3(home)) * r, 0.); vec2 u = clamp(q.xy / max(q.w, .001) * .5 + .5, .002, .998); gl_FragColor.rgb = texture2D(rear, vec2(u.x, u.y)).rgb * .88; }`);
      // glass: reflections stay bright although the pane itself is see-through
      if (glass !== undefined) f = f.replace('#include <opaque_fragment>', `
        vec3 spec = totalSpecular; float sa = clamp(max(max(spec.r, spec.g), spec.b), 0., 1.);
        float al = opacity + (1. - opacity) * sa;
        gl_FragColor = vec4((totalDiffuse * opacity + spec + totalEmissiveRadiance) / max(al, .001), al);`);
      s.fragmentShader = f;
    };
    return m;
  };
  root.traverse(o => { if (o.isMesh) { const n = o.material.name; o.material = made[n] || (made[n] = make(n)); if (made[n].transparent) o.renderOrder = 2; } });
  made.setPaint = p => { made.paint.color.set(p.color); made.paint.metalness = p.metal; made.paint.roughness = p.rough; };
  let lit = false, braking = false; const tail = () => { made.lensred.emissive.set(lit || braking ? '#ff0a10' : '#000'); made.lensred.emissiveIntensity = braking ? 2.4 : .75; };
  made.setBrake = on => { if (!!on !== braking) { braking = !!on; tail(); } };
  made.setLights = on => {
    lit = on; tail();
    const set = (n, c, i) => { if (made[n]) { made[n].emissive.set(on ? c : '#000'); made[n].emissiveIntensity = i; } };
    set('reflector', '#ffeccb', 1.1); set('lens', '#fff3dc', .7);
    set('mark', '#ffb070', .55); set('needle', '#ff3010', .9); set('cold', '#4f8fe0', .5); made.lcd.emissiveIntensity = on ? 1.1 : .55; made.glow.visible = on;
  };
  made.glow = glow(T, car.lamp); root.add(made.glow);
  made.setInside = on => { shared.lift.value = on ? 1 : 0; return on ? 2 : 1; };   // returns the exposure to use
  made.setRear = (picture, way) => { shared.rearOn.value = picture ? 1 : 0; shared.rear.value = picture; if (way) shared.rearWay.value.copy(way); };
  made.setGain = k => { shared.gain.value = k; };
  made.setHome = m => { m ? shared.home.value.copy(m).invert() : shared.home.value.identity(); };
  made.setTown = v => { shared.town.value = v || new T.Vector4(); };
  made.setCut = y => { shared.cut.value = y; };
  made.setPaint(PAINTS[0]);
  return made;
}
