// Building blocks of the street: a small modelling kit and the one material almost everything outside is made of.
// Street space: x = metres along the road, y = up, z = metres to the right.

export const linear = hex => [1, 3, 5].map(i => { const v = parseInt(hex.slice(i, i + 2), 16) / 255; return v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4; });
export function dice(seed) { let a = seed >>> 0; return () => { a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }

// surface patterns drawn by the shader
export const PAT = { plain: 0, plaster: 1, brick: 2, concrete: 3, stone: 4, window: 5, shop: 6, seams: 7, slab: 8, grass: 9, trousers: 10, screen: 11, brake: 12, turnL: 13, turnR: 14 };

const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]], dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const unit = a => { const l = Math.hypot(...a) || 1; return [a[0] / l, a[1] / l, a[2] / l]; };

export class Mold {
  constructor() { this.t = []; this.use('#888888'); this.limb = 0; }
  // tint: how much of the colour given to each copy is mixed in
  use(color, { rough = .8, metal = 0, tint = 0, pat = 0 } = {}) { this.c = linear(color); this.s = [rough, metal, tint, pat * 12 / 255]; return this; }
  // mid: a point behind the surface, the triangle turns its face away from it
  tri(a, b, c, mid) {
    let n = cross(sub(b, a), sub(c, a)); const l = Math.hypot(...n); if (l < 1e-9) return this;
    if (mid && dot(n, sub(a, mid)) < 0) { [b, c] = [c, b]; n = [-n[0], -n[1], -n[2]]; }
    this.t.push({ v: [a, b, c], n: unit(n), c: this.c, s: this.s, limb: this.limb }); return this;
  }
  quad(a, b, c, d, mid) { return this.tri(a, b, c, mid).tri(a, c, d, mid); }
  // skip: faces nobody sees, of x X y Y z Z (small letter = the lower side)
  box(x, y, z, sx, sy, sz, skip = '') {
    const X = [x - sx / 2, x + sx / 2], Y = [y - sy / 2, y + sy / 2], Z = [z - sz / 2, z + sz / 2], p = (i, j, k) => [X[i], Y[j], Z[k]];
    if (!skip.includes('x')) this.quad(p(0, 0, 0), p(0, 0, 1), p(0, 1, 1), p(0, 1, 0));
    if (!skip.includes('X')) this.quad(p(1, 0, 1), p(1, 0, 0), p(1, 1, 0), p(1, 1, 1));
    if (!skip.includes('y')) this.quad(p(0, 0, 0), p(1, 0, 0), p(1, 0, 1), p(0, 0, 1));
    if (!skip.includes('Y')) this.quad(p(0, 1, 1), p(1, 1, 1), p(1, 1, 0), p(0, 1, 0));
    if (!skip.includes('z')) this.quad(p(1, 0, 0), p(0, 0, 0), p(0, 1, 0), p(1, 1, 0));
    if (!skip.includes('Z')) this.quad(p(0, 0, 1), p(1, 0, 1), p(1, 1, 1), p(0, 1, 1));
    return this;
  }
  // bar between two points; square when n = 4
  rod(a, b, r0, r1 = r0, n = 6, caps = true) {
    const d = unit(sub(b, a)), e = unit(cross(d, Math.abs(d[1]) > .9 ? [1, 0, 0] : [0, 1, 0])), f = cross(d, e), mid = a.map((v, i) => (v + b[i]) / 2);
    const ring = (p, r) => Array.from({ length: n }, (_, i) => { const t = (i + .5) / n * 2 * Math.PI, c = Math.cos(t) * r, s = Math.sin(t) * r; return p.map((v, k) => v + e[k] * c + f[k] * s); });
    const A = ring(a, r0), B = ring(b, r1);
    for (let i = 0; i < n; i++) { const j = (i + 1) % n; this.quad(A[i], A[j], B[j], B[i], mid); if (caps) { this.tri(a, A[i], A[j], mid); this.tri(b, B[i], B[j], mid); } }
    return this;
  }
  // rows of points joined into a skin; mids: a point inside for each row
  skin(rows, mids, closed = false, paint) {
    for (let i = 0; i + 1 < rows.length; i++) {
      const A = rows[i], B = rows[i + 1], n = A.length, m = mids[i].map((v, k) => (v + mids[i + 1][k]) / 2);
      for (let j = 0; j < (closed ? n : n - 1); j++) { const k = (j + 1) % n; if (paint) paint(i, j); this.quad(A[j], A[k], B[k], B[j], m); }
    }
    return this;
  }
  ball(x, y, z, rx, ry, rz, n = 8, m = 5) {
    const rows = []; for (let i = 0; i <= m; i++) { const a = i / m * Math.PI, r = Math.sin(a); rows.push(Array.from({ length: n }, (_, j) => { const t = j / n * 2 * Math.PI; return [x + rx * r * Math.cos(t), y + ry * Math.cos(a), z + rz * r * Math.sin(t)]; })); }
    return this.skin(rows, rows.map(() => [x, y, z]), true);
  }
  // corners closer than the crease angle share a soft normal; equal corners are stored once
  finish(T, crease = 38) {
    const lim = Math.cos(crease * Math.PI / 180), at = new Map(), key = p => p.map(v => Math.round(v * 2e4)).join();
    for (const t of this.t) for (const p of t.v) { const k = key(p); if (!at.has(k)) at.set(k, []); at.get(k).push(t); }
    const P = [], N = [], C = [], S = [], L = [], I = [], seen = new Map();
    for (const t of this.t) for (const p of t.v) {
      let n = [0, 0, 0]; for (const o of at.get(key(p))) if (dot(o.n, t.n) >= lim) n = n.map((v, i) => v + o.n[i]);
      n = unit(n); const k = key(p) + '|' + n.map(v => Math.round(v * 100)) + '|' + t.c + '|' + t.s + '|' + t.limb;
      let i = seen.get(k); if (i === undefined) { seen.set(k, i = P.length / 3); P.push(...p); N.push(...n); C.push(...t.c); S.push(...t.s); L.push(t.limb); }
      I.push(i);
    }
    const g = new T.BufferGeometry(), set = (name, a, size) => g.setAttribute(name, new T.BufferAttribute(new Float32Array(a), size));
    set('position', P, 3); set('normal', N, 3); set('color', C, 3); set('surf', S, 4); if (L.some(Boolean)) set('limb', L, 1);
    g.setIndex(I); g.computeBoundingSphere(); return g;
  }
}

// a tile of soft noise in four channels, shared by walls, road and leaves
export function noise(T) {
  const n = 256, r = dice(7), out = new Uint8Array(n * n * 4);
  for (let ch = 0; ch < 4; ch++) {
    const sum = new Float32Array(n * n);
    for (const [cells, k] of [[[8, 16, 64, 32][ch], .5], [[16, 32, 128, 128][ch], .3], [[64, 128, 256, 256][ch], .2]]) {
      const g = Float32Array.from({ length: cells * cells }, r), w = cells / n;
      for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
        const X = x * w, Y = y * w, i = X | 0, j = Y | 0, a = X - i, b = Y - j, u = a * a * (3 - 2 * a), v = b * b * (3 - 2 * b), q = (p, o) => g[(o % cells) * cells + p % cells];
        sum[y * n + x] += k * ((q(i, j) * (1 - u) + q(i + 1, j) * u) * (1 - v) + (q(i, j + 1) * (1 - u) + q(i + 1, j + 1) * u) * v);
      }
    }
    for (let i = 0; i < n * n; i++) out[i * 4 + ch] = Math.max(0, Math.min(255, (sum[i] - .5) * 1.7 * 255 + 127));
  }
  const t = new T.DataTexture(out, n, n, T.RGBAFormat); t.wrapS = t.wrapT = T.RepeatWrapping; t.magFilter = T.LinearFilter; t.minFilter = T.LinearMipmapLinearFilter; t.generateMipmaps = true; t.anisotropy = 4; t.needsUpdate = true;
  return t;
}

// what the other side of the street takes away from the sky in a reflection; town: road position, left and right house fronts, on/off
export const ACROSS = `
  uniform vec4 town;
  vec3 across(vec3 p, vec3 r) {
    if (town.w < .5 || abs(r.z) < .001) return vec3(1.);
    float t = ((r.z > 0. ? town.y : town.z) - p.z) / r.z; if (t <= 0.) return vec3(1.);
    vec3 h = p + r * t; float X = town.x - h.x, H = 15. + 10. * fract(sin(floor(X / 23.) * 127.1) * 43758.5);
    vec2 w = fract(vec2(X / 2.9, h.y / 3.1)); float win = step(.28, w.x) * step(w.x, .74) * step(.30, w.y) * step(w.y, .82) * smoothstep(60., 16., t);
    return mix(vec3(1.), mix(vec3(.56, .51, .45), vec3(.36, .36, .37), win), smoothstep(H + .3, H - .3, h.y) * smoothstep(-.6, .4, h.y));
  }`;

const PATTERNS = `
  { int pat = int(vSurf.w * 255. / 12. + .5); vec3 an = abs(vN); vec2 q = an.y > .7 ? vT.xz : an.x > an.z ? vT.zy : vT.xy; vec3 c = diffuseColor.rgb;
    if (pat == 1) { vec4 n = texture2D(noiseMap, q * .021), f = texture2D(noiseMap, q * .9); float drip = texture2D(noiseMap, vec2(q.x * .37, q.y * .011)).b;
      c *= .84 + .22 * n.r + .10 * (f.b - .5); c *= 1. - .16 * smoothstep(.55, .95, drip) * smoothstep(.2, .7, n.g); c *= mix(.80, 1., smoothstep(0., 1.6, vT.y)); }
    else if (pat == 2) { vec2 b = q / vec2(.26, .077); b.x += .5 * mod(floor(b.y), 2.); vec2 e = abs(fract(b) - .5), w = fwidth(b); float near = clamp(1.5 - max(w.x, w.y) * 1.6, 0., 1.);
      float joint = max(smoothstep(.465 - w.x, .475, e.x), smoothstep(.40 - w.y, .43, e.y)); float id = fract(sin(dot(floor(b), vec2(41.3, 289.1))) * 43758.5);
      c *= mix(1., mix(.70 + .52 * id, 1., .0), near); c = mix(c, vec3(.42, .39, .35), joint * near * .8 + (1. - near) * .16); c *= .86 + .24 * texture2D(noiseMap, q * .017).r; }
    else if (pat == 3) { c *= .84 + .20 * texture2D(noiseMap, q * .023).r + .16 * (texture2D(noiseMap, q * 1.7).a - .5); c *= 1. - .18 * smoothstep(.5, .9, texture2D(noiseMap, vec2(q.x * .29, q.y * .013)).b); }
    else if (pat == 4) { vec2 b = q / vec2(.94, .46); b.x += .5 * mod(floor(b.y), 2.); vec2 e = abs(fract(b) - .5), w = fwidth(b); float joint = max(smoothstep(.485 - w.x, .492, e.x), smoothstep(.465 - w.y, .48, e.y)); c *= .88 + .2 * fract(sin(dot(floor(b), vec2(17.3, 91.7))) * 43758.5) - .45 * joint * clamp(1.4 - w.y * 2., .3, 1.); c *= .9 + .2 * texture2D(noiseMap, q * .5).b; }
    else if (pat == 5) { // a room behind the pane: curtains, blinds or dusk
      float h2 = fract(vH * 57.3), side = .10 + .26 * h2, x = abs(vL.x), fold = .82 + .18 * sin(vL.x * 58. + vH * 40.);
      vec3 room = mix(vec3(.018, .020, .023), vec3(.055, .045, .034), smoothstep(-.7, .8, vL.y)) * (.5 + vH), cloth = mix(vec3(.62, .60, .55), mix(vec3(.50, .36, .24), vec3(.30, .38, .40), step(.6, h2)), step(.62, vH)) * fold;
      float on = vH < .12 ? 0. : vH > .86 ? step(-.2 + h2, vL.y) : smoothstep(side + .02, side + .035, x); if (vH > .86) cloth = vec3(.66, .65, .60) * (.75 + .25 * smoothstep(.2, .6, fract(vL.y * 22.)));
      c = mix(room, cloth * .55, on); if (vH > .30 && vH < .36) { c = vec3(.34, .22, .10) * (.5 + .5 * smoothstep(1., -.2, x)); } }
    else if (pat == 6) { // shop window: a lit room with shelves
      vec2 g = vec2(vL.x * 1.7 + vH * 9., vL.y * 2.4); float id = fract(sin(dot(floor(g * vec2(3., 1.)), vec2(12.7, 78.2))) * 43758.5), shelf = smoothstep(.10, .16, fract(g.y));
      vec3 goods = .5 + .5 * cos(6.28 * (id + vec3(0., .33, .67))); c = mix(vec3(.05, .042, .034), goods * vec3(.26, .22, .18), shelf * step(.25, id) * step(fract(g.x * 3.), .82) * step(vL.y, .45)); c += vec3(.20, .155, .095) * smoothstep(.2, 1.3, vL.y); }
    else if (pat == 7) { float b = q.x / .52, w = fwidth(b); c *= .88 + .2 * texture2D(noiseMap, q * .05).r - .35 * smoothstep(.46 - w, .48, abs(fract(b) - .5)) * clamp(1.5 - w * 3., 0., 1.); }
    else if (pat == 8) { vec4 f = texture2D(noiseMap, vT.xz * 1.3); c *= .82 + .22 * texture2D(noiseMap, vT.xz * .045).g + .22 * (f.b - .5) * clamp(1.4 - fwidth(vT.x) * 20., 0., 1.) + .10 * (vH - .5); }
    else if (pat == 9) { vec4 f = texture2D(noiseMap, vT.xz * .16), g = texture2D(noiseMap, vT.xz * 1.9); c *= .62 + .5 * f.r + .5 * (g.b - .4); }
    else if (pat == 10) { float h = fract(vH * 91.7); c = h < .4 ? vec3(.020, .030, .055) : h < .7 ? vec3(.030) : h < .85 ? vec3(.16, .12, .07) : vec3(.09, .10, .11); }
    diffuseColor.rgb = c; }`;

/* The material. Every corner carries its colour and vec4 surf = (roughness, metal, share of the copy's own colour, pattern).
   kind 'walk': people on the pavement, moved by the shader; kind 'car': carries lamps that can light up. */
export function stuff(T, shared, kind = '', props = {}) {
  const m = new T.MeshStandardMaterial({ vertexColors: true, roughness: 1, metalness: 1, ...props });
  m.customProgramCacheKey = () => 'street-' + kind + (props.map ? '-map' : '');
  m.onBeforeCompile = s => {
    Object.assign(s.uniforms, shared);
    const walk = kind === 'walk', car = kind === 'car', leaf = kind === 'leaf';
    s.vertexShader = s.vertexShader
      .replace('#include <common>', `#include <common>
        attribute vec4 surf; varying vec4 vSurf; varying vec3 vT, vL, vN, vW; varying float vH; uniform float time;
        ${car ? 'attribute vec3 lamp; varying vec3 vLamp;' : ''} ${walk ? 'attribute float limb; uniform float chunkAt; float bend(float s){ return ' + BEND('s') + '; }' : ''}`)
      .replace('#include <color_vertex>', `vColor = vec4(color, 1.);
        #ifdef USE_INSTANCING_COLOR
          vColor.rgb *= mix(vec3(1.), instanceColor.rgb, surf.z);
        #endif`)
      .replace('#include <beginnormal_vertex>', `#include <beginnormal_vertex>
        #ifdef USE_INSTANCING
          mat4 copyM = instanceMatrix;
        #else
          mat4 copyM = mat4(1.);
        #endif
        vec3 is = vec3(dot(copyM[0].xyz, copyM[0].xyz), dot(copyM[1].xyz, copyM[1].xyz), dot(copyM[2].xyz, copyM[2].xyz));
        vN = normalize(mat3(copyM) * (objectNormal / max(is, vec3(1e-6)))); vH = fract(sin(dot(floor(copyM[3].xyz * 8.), vec3(12.9898, 78.233, 37.719))) * 43758.5453); vSurf = surf; vL = position;`)
      .replace('#include <begin_vertex>', `#include <begin_vertex>
        ${car ? 'vLamp = lamp;' : ''}
        ${leaf ? 'transformed += vec3(.030, .012, .030) * sin(time * vec3(1.7, 2.3, 1.3) + copyM[3].xyz * vec3(.7, .9, .8) + position.yzx * 2.) * (.6 + vH);' : ''}
        ${walk ? `{ float pace = (.95 + .5 * vH), ph = (time + vH * 50.) * pace * 5.2 + vH * 9., a = sin(ph) * (abs(limb) > 1.5 ? -.42 : .50) * sign(limb) * step(.5, abs(limb)); float top = abs(limb) > 1.5 ? 1.40 : .92;
          vec3 d = transformed - vec3(0., top, 0.); if (abs(limb) > .5) { transformed.x = d.x * cos(a) - d.y * sin(a); transformed.y = top + d.x * sin(a) + d.y * cos(a); } transformed.y += .025 * abs(cos(ph)); }` : ''}`)
      .replace('#include <project_vertex>', walk ? `
        { float go = copyM[0].x > 0. ? 1. : -1., x0 = copyM[3].x, x1 = mod(x0 + go * (time + vH * 50.) * (.95 + .5 * vH) * 1.15, 50.); copyM[3].x = x1; copyM[3].z += bend(chunkAt + x1); }
        vec4 mvPosition = modelViewMatrix * copyM * vec4(transformed, 1.); gl_Position = projectionMatrix * mvPosition; vT = (copyM * vec4(transformed, 1.)).xyz; vW = (modelMatrix * copyM * vec4(transformed, 1.)).xyz;`
        : '#include <project_vertex>\nvT = (copyM * vec4(transformed, 1.)).xyz; vW = (modelMatrix * vec4(vT, 1.)).xyz;')
      .replace('#include <worldpos_vertex>', walk ? 'vec4 worldPosition = vec4(vW, 1.);' : '#include <worldpos_vertex>');
    s.fragmentShader = s.fragmentShader
      .replace('#include <common>', '#include <common>\nvarying vec4 vSurf; varying vec3 vT, vL, vN, vW; varying float vH; uniform sampler2D noiseMap;' + (car ? 'varying vec3 vLamp;' : '') + ACROSS)
      .replace('#include <color_fragment>', '#include <color_fragment>' + (leaf ? '\ndiffuseColor.rgb *= .70 + .55 * vH;' : PATTERNS))
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = vSurf.x;')
      .replace('#include <metalnessmap_fragment>', 'float metalnessFactor = vSurf.y;')
      .replace('#include <emissivemap_fragment>', car ? `#include <emissivemap_fragment>
        { int pat = int(vSurf.w * 255. / 12. + .5); float on = pat == 12 ? vLamp.x : pat == 13 ? vLamp.y : pat == 14 ? vLamp.z : 0.; totalEmissiveRadiance += (pat == 12 ? vec3(1.9, .05, .03) : vec3(2.2, .72, .03)) * on; }` : '#include <emissivemap_fragment>')
      .replace('#include <aomap_fragment>', `
        { float low = ${car ? 'mix(.45, 1., smoothstep(.05, .75, vL.y))' : 'mix(.62, 1., smoothstep(0., 13., vT.y))'}; vec3 Rw = inverseTransformDirection(reflect(-geometryViewDir, geometryNormal), viewMatrix);
          reflectedLight.indirectDiffuse *= low; reflectedLight.indirectSpecular *= low * across(vW, Rw) * (roughnessFactor < .12 ? 2.6 : roughnessFactor < .3 ? 1.5 : 1.);
          ${leaf ? 'reflectedLight.indirectDiffuse *= 1.25; reflectedLight.directDiffuse = reflectedLight.directDiffuse * .8 + diffuseColor.rgb * vec3(.10, .13, .03);' : ''} }`);
  };
  return m;
}

// the road winds gently; the same formula is used here and in the shader
export const LENGTH = 1500, CHUNK = 50;
const W1 = 2 * Math.PI * 2 / LENGTH, W2 = 2 * Math.PI * 5 / LENGTH;
export const bend = s => 14 * Math.sin(W1 * s) + 3 * Math.sin(W2 * s), slope = s => 14 * W1 * Math.cos(W1 * s) + 3 * W2 * Math.cos(W2 * s);
function BEND(s) { return `14. * sin(${W1.toFixed(9)} * ${s}) + 3. * sin(${W2.toFixed(9)} * ${s})`; }
