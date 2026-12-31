// The other cars: ten everyday bodies without brands, and drivers who keep their distance, change lanes and give way.
import { Mold, PAT, linear, stuff, bend, slope, LENGTH } from './mold.js';
import { lane, lane2, LANES, toCross } from './street.js';

const PAINTS = ['#b9bcbf', '#e9e9e6', '#1b1c1f', '#6f7579', '#8c1b1f', '#1f3a66', '#2f5a45', '#b7a27c', '#4b1f2a', '#24465a', '#c9c6bd', '#7d2f1c'];
const GLASS = ['#0e1214', { rough: .05 }], DARK = ['#17181a', { rough: .7 }], BODY = ['#ffffff', { rough: .22, tint: 1 }], CHROME = ['#c9cdd0', { rough: .15, metal: .9 }];

// lower body: slices across the car, x forward; each slice is [x, height of the edge, half width, bottom]
function hull(m, slices, dark = 0) {
  const ring = ([x, top, w, bot]) => { const h = top - bot, half = [[0, bot], [.84 * w, bot], [.965 * w, bot + .22 * h], [w, bot + .45 * h], [.992 * w, bot + .70 * h], [.965 * w, top - .055], [.90 * w, top - .012], [.62 * w, top + .010], [0, top + .018]]; return [...half.map(([z, y]) => [x, y, z]), ...half.slice(1, -1).reverse().map(([z, y]) => [x, y, -z])]; };
  const rows = slices.map(ring), mids = slices.map(([x, t, , b]) => [x, (t + b) / 2, 0]);
  m.skin(rows, mids, true, (i, j) => { const low = j < 2 || j > 13; low ? m.use(...DARK) : m.use(...BODY); });
  m.use(...BODY); for (const [k, e] of [[0, 1], [rows.length - 1, -1]]) { const c = [slices[k][0], (slices[k][1] + slices[k][3]) / 2, 0]; rows[k].forEach((p, j) => m.tri(c, p, rows[k][(j + 1) % rows[k].length], [c[0] - e, c[1], 0])); }
}
// cabin: rings one above the other; [height, rear end, front end, half width]
function house(m, rings, r = .13, split = [], glass = true, rearGlass = true) {
  const ring = ([y, a, b, w]) => { const p = []; for (const [cx, cz, t0] of [[b - r, w - r, 0], [a + r, w - r, 1], [a + r, -w + r, 2], [b - r, -w + r, 3]]) for (let k = 0; k <= 3; k++) { const t = (t0 + k / 3) * Math.PI / 2; p.push([cx + r * Math.cos(t), y, cz + r * Math.sin(t)]); } return p; };
  const rows = rings.map(ring), mids = rings.map(([y, a, b]) => [(a + b) / 2, y, 0]); m.use(...BODY).skin(rows, mids, true);
  const T = rings.at(-1), top = rows.at(-1), c = [(T[1] + T[2]) / 2, T[0] + .035, 0], in_ = top.map(p => [c[0] + (p[0] - c[0]) * .72, T[0] + .028, p[2] * .72]); m.skin([top, in_], [[c[0], T[0] - 1, 0], [c[0], T[0] - 1, 0]], true); in_.forEach((p, j) => m.tri(c, p, in_[(j + 1) % in_.length], [c[0], 0, 0]));
  if (!glass) return;
  // panes follow the bend of the side, ring by ring
  const at = y => { let i = 0; while (i < rings.length - 2 && y > rings[i + 1][0]) i++; const A = rings[i], B = rings[i + 1], k = (y - A[0]) / (B[0] - A[0]); return A.map((v, q) => v + (B[q] - v) * k); }, y0 = rings[0][0] + .05, y1 = T[0] - .065, o = .007, mid = [c[0], (y0 + y1) / 2, 0], lo = at(y0);
  const ys = [y0, ...rings.map(q => q[0]).filter(y => y > y0 + .03 && y < y1 - .03), y1], cuts = [0, ...split, 1]; m.use(...GLASS); const zf = q => q[3] - r * .75;
  for (let i = 0; i + 1 < ys.length; i++) {
    const a = at(ys[i]), b = at(ys[i + 1]), ya = ys[i], yb = ys[i + 1];
    m.quad([a[2] + o, ya, -zf(a)], [a[2] + o, ya, zf(a)], [b[2] + o, yb, zf(b)], [b[2] + o, yb, -zf(b)], mid); if (rearGlass) m.quad([a[1] - o, ya, -zf(a)], [a[1] - o, ya, zf(a)], [b[1] - o, yb, zf(b)], [b[1] - o, yb, -zf(b)], mid);
    const X = (q, e, k) => { const L = q[1] + .16, F = q[2] - .15, d = k && e === cuts[k] ? .035 : e === cuts[k + 1] && k + 2 < cuts.length ? -.035 : 0; return L + (F - L) * e + d; };
    for (let k = 0; k + 1 < cuts.length; k++) for (const s of [-1, 1]) m.quad([X(a, cuts[k], k), ya, s * (a[3] + o)], [X(a, cuts[k + 1], k), ya, s * (a[3] + o)], [X(b, cuts[k + 1], k), yb, s * (b[3] + o)], [X(b, cuts[k], k), yb, s * (b[3] + o)], mid);
  }
  // wipers
  m.use(...DARK); for (const z of [-.35, .15]) m.rod([lo[2] + .03, y0 - .02, z], [at(y0 + .12)[2] + .02, y0 + .12, z + .42], .008, .006, 4, false);
}
function wheels(m, xs, r, w, hub = '#8d9195', wide = .20) {
  for (const x of xs) for (const s of [-1, 1]) {
    m.use('#08080a', { rough: 1 }); const c = [x, r + .02, s * (w + .004)], R = r + .065; for (let k = 0; k < 12; k++) { const a = (k / 12 * 1.24 - .12) * Math.PI, b = ((k + 1) / 12 * 1.24 - .12) * Math.PI; m.tri(c, [x + R * Math.cos(a), Math.max(.12, c[1] + R * Math.sin(a)), c[2]], [x + R * Math.cos(b), Math.max(.12, c[1] + R * Math.sin(b)), c[2]], [x, c[1], 0]); }
    m.use('#1b1b1d', { rough: .9 }).rod([x, r, s * (w - wide)], [x, r, s * (w + .012)], r, r, 18, false); const rim = [r, r * .97, r * .68, r * .64, r * .2, 0].map((q, i) => [q, [.012, .024, .026, .006, .016, .016][i]]);
    for (let i = 0; i + 1 < rim.length; i++) { i < 2 ? m.use('#1f1f21', { rough: .9 }) : m.use(hub, { rough: .35, metal: .6 }); for (let k = 0; k < 18; k++) { const P = ([q, d], a) => [x + q * Math.cos(a), r + q * Math.sin(a), s * (w + d)], a = k / 18 * 6.2832, b = (k + 1) / 18 * 6.2832; if (i === 3 && k % 3 === 0) m.use('#1a1b1c', { rough: .8 }); else if (i === 3) m.use(hub, { rough: .35, metal: .6 }); m.quad(P(rim[i], a), P(rim[i], b), P(rim[i + 1], b), P(rim[i + 1], a), [x, r, 0]); } }
  }
}
const lampRear = (m, x, y, z, h, w, d = .05) => { for (const s of [-1, 1]) { m.use('#7d0a0c', { rough: .15, pat: PAT.brake }).box(x, y, s * z, d, h, w, 'X'); m.use('#a8520c', { rough: .15, pat: s < 0 ? PAT.turnL : PAT.turnR }).box(x - .004, y + h * .28, s * (z + w * .12), d, h * .36, w * .7, 'X'); m.use('#b9b7b0', { rough: .15 }).box(x - .004, y - h * .3, s * (z - w * .18), d, h * .26, w * .34, 'X'); } };
const lampFront = (m, x, y, z, h, w) => { for (const s of [-1, 1]) { m.use('#dfe4e6', { rough: .08, metal: .3 }).box(x, y, s * z, .06, h, w, 'x'); m.use('#c96a14', { rough: .2, pat: s < 0 ? PAT.turnL : PAT.turnR }).box(x - .02, y, s * (z + w * .5 + .05), .07, h * .92, .09, 'x'); } };
const plates = (m, xr, yr, xf, yf) => { for (const [x, y, e] of [[xr, yr, -1], [xf, yf, 1]]) { m.use('#e9e9e4', { rough: .4 }).box(x, y, 0, .014, .112, .52); m.use('#1a1a1c', { rough: .5 }); [-.19, -.125, -.075, -.025, .04, .09, .19].forEach((z, i) => m.box(x + e * .009, y - .004, z, .003, i % 3 ? .062 : .05, .03)); } };
const doors = (m, w, y0, y1, xs) => { m.use('#0b0b0c', { rough: 1 }); for (const s of [-1, 1]) { for (const x of xs) m.box(x, (y0 + y1) / 2, s * (w + .001), .009, y1 - y0, .006); m.use(...DARK); for (const x of xs.slice(1)) m.box(x + .13, y1 - .13, s * (w + .012), .15, .026, .03); m.use('#0b0b0c', { rough: 1 }); } };
const mirrors = (m, x, y, w) => { m.use(...BODY); for (const s of [-1, 1]) m.box(x, y, s * (w + .09), .10, .13, .19).use('#8f9aa0', { rough: .05, metal: .9 }).box(x - .052, y, s * (w + .09), .004, .10, .155).use(...BODY); };

// one ordinary car, bent into different shapes by its numbers
function car(p) {
  return m => {
    const { L, W, roof, belt, hood, deck, xw, xr, tf, tr, wb, r = .30, two = false, grey = false } = p, f = L / 2, w = W / 2, top = roof - .035;
    const s = [[f, hood - .20, w * .86, .34], [f - .03, hood - .13, w * .93, .25], [f - .13, hood - .085, w * .975, .20], [f - .45, hood - .045, w * .99, .19], [xw + .35, hood, w, .19], [xw - .02, belt, w, .19], [xr + .05, belt + .01, w, .19]];
    if (two) s.push([-f + .32, belt + .01, w * .995, .20], [-f + .10, belt - .02, w * .965, .22], [-f + .015, belt - .10, w * .92, .27], [-f, belt - .22, w * .88, .36]); else s.push([xr - .15, deck, w * .998, .20], [-f + .40, deck - .005, w * .99, .20], [-f + .09, deck - .03, w * .955, .23], [-f + .015, deck - .10, w * .92, .28], [-f, deck - .22, w * .88, .36]);
    hull(m, s); house(m, [[belt - .02, xr, xw, w * .93], [belt + (top - belt) * .5, xr + (tr - xr) * .52, xw + (tf - xw) * .52, w * .865], [top - .05, tr - .02, tf + .03, w * .765], [top, tr + .05, tf - .05, w * .72]], .12, p.split || [.52]);
    wheels(m, [wb / 2 + (p.axle || .10), -wb / 2 + (p.axle || .10)], r, w, p.hub);
    // bumpers, grille, lamps
    grey ? m.use(...DARK) : m.use(...BODY); m.box(f - .01, .44, 0, .11, .17, w * 1.80, 'x').box(-f + .01, .46, 0, .11, .18, w * 1.80, 'X'); for (const q of [-1, 1]) m.box(f - .22, .44, q * (w * .945), .40, .16, .07).box(-f + .22, .46, q * (w * .945), .40, .17, .07);
    m.use(...DARK).box(f - .02, hood - .19, 0, .05, .12, w * .78, 'x').box(f + .03, .33, 0, .04, .09, w * 1.1, 'x'); m.use(...CHROME).box(f + .008, hood - .19, 0, .02, .02, w * .74); lampFront(m, f - .03, hood - .19, w * .66, .14, w * .42);
    two ? lampRear(m, -f + .02, belt - .12, w * .74, .30, w * .30) : lampRear(m, -f + .012, deck - .16, w * .64, .15, w * .48);
    plates(m, -f - .05 + (two ? .0 : .035), two ? .46 : deck - .17, f + .055, .44); doors(m, w, .30, belt - .03, two ? [xw - .10, (xw + xr) / 2 + .03, -wb / 2 + .55] : [xw - .10, (xw + xr) / 2 + .05, xr + .22]); mirrors(m, xw - .32, belt + .05, w * .94);
    m.use('#0b0b0c', { rough: 1 }); if (!two) m.box(-f + .30, deck + .012, 0, .008, .004, w * 1.7).box(xr - .10, deck + .012, 0, .008, .006, w * 1.6); m.box(xw + .26, hood + .02, 0, .010, .006, w * 1.7); m.use(...DARK); for (const q of [-1, 1]) { const a = Math.max(xr - .5, -f + .45), b = xw + .45; m.box((a + b) / 2, .50, q * (w + .004), b - a, .05, .02); }
    m.use('#5b5d60', { rough: .4, metal: .8 }).rod([-f - .03, .27, -w * .55], [-f + .3, .27, -w * .55], .026, .026, 8); if (p.rack) { m.use(...DARK); for (const q of [-1, 1]) m.box((tf + tr) / 2, roof + .03, q * w * .66, tf - tr - .1, .03, .035); }
    if (p.taxi) { m.use('#f0b41a', { rough: .4 }).box((tf + tr) / 2 + .1, roof + .10, 0, .16, .13, .62).use('#1b1b1c', { rough: .5 }); for (const e of [-1, 1]) for (let k = -3; k < 4; k++) m.box((tf + tr) / 2 + .1 + e * .082, roof + .10, k * .08, .004, .05, .04); for (const q of [-1, 1]) for (let k = 0; k < 10; k++) for (const j of [0, 1]) m.box(-.75 + k * .16 + j * .08, .66 + j * .05, q * (w + .003), .08, .05, .006); }
  };
}
// a box on wheels: van, minibus, lorry, bus
function box(p) {
  return m => {
    const { L, W, H, r = .34, floor = .34, nose = .55, wb } = p, f = L / 2, w = W / 2, b = p.belt || 1.15;
    const cabBack = p.cargo ? f - 2.0 : -f; hull(m, [[f, b - .28, w * .90, .42], [f - .04, b - .16, w * .96, .32], [f - .16, b - .05, w * .99, .27], [f - nose, b + .05, w, .26], [f - nose - .4, b + .06, w, .26], [cabBack + .12, b + .06, w, .28], [cabBack + .01, b + .02, w * .97, .34]]);
    house(m, [[b, cabBack + .01, f - nose + .10, w * .985], [b + (H - b) * .6, cabBack + .02, f - nose - .30, w * .955], [H - .10, cabBack + .04, f - nose - .58, w * .92], [H, cabBack + .14, f - nose - .80, w * .84]], .10, p.split || [.5], !p.bus, !p.cargo);
    if (p.bus) { // long rows of windows with thin posts
      const y0 = b + .02, y1 = H - .42, n = p.bus; m.use(...GLASS); for (const s of [-1, 1]) for (let k = 0; k < n; k++) { const x0 = -f + .25 + k * (L - .75) / n, x1 = x0 + (L - .75) / n - .09; m.quad([x0, y0, s * (w * .985 + .012)], [x1, y0, s * (w * .985 + .012)], [x1, y1, s * (w * .95 + .012)], [x0, y1, s * (w * .95 + .012)], [x0, 1, 0]); }
      m.quad([-f - .005, y0 + .1, -w * .85], [-f - .005, y0 + .1, w * .85], [-f + .01, y1, w * .82], [-f + .01, y1, -w * .82], [0, 2, 0]); m.quad([f - nose + .115, b + .06, -w * .88], [f - nose + .115, b + .06, w * .88], [f - nose - .28, y1 - .02, w * .84], [f - nose - .28, y1 - .02, -w * .84], [0, 2, 0]);
      m.use('#c9d23a', { rough: .5 }).box(-f + .03, H - .24, 0, .03, .2, 1.1).use('#141516', { rough: .4 }).box(-f + .012, H - .24, 0, .03, .24, 1.2); m.use(...DARK); for (const x of [f - 1.0, -.4, -f + 1.6]) m.box(x, 1.45, w + .004, 1.15, 2.2, .02).use(...GLASS).box(x - .28, 1.6, w + .012, .46, 1.6, .012).box(x + .28, 1.6, w + .012, .46, 1.6, .012).use(...DARK);
      m.use('#a9adaf', { rough: .5, metal: .3 }).box(-1, H + .12, 0, 2.2, .24, 1.5).box(2.2, H + .08, 0, 1.0, .16, 1.0); m.use(...DARK); for (let k = 0; k < 6; k++) m.box(-f - .004, .62 + k * .07, .3, .01, .03, 1.0);
    }
    if (p.cargo) {
      const x0 = -f, x1 = f - 2.12, c = (x0 + x1) / 2, l = x1 - x0, y = .95, h = p.cargo; m.use('#ffffff', { rough: .55, tint: .55 }).box(c, y + h / 2, 0, l, h, W * 1.06); m.use('#8b9094', { rough: .45, metal: .6 }); for (const e of [-1, 1]) { m.box(c, y + .04, e * w * 1.06, l + .04, .10, .05).box(c, y + h - .02, e * w * 1.06, l + .04, .08, .05).box(x0, y + h / 2, e * w * 1.04, .06, h, .07).box(x1, y + h / 2, e * w * 1.04, .06, h, .07).box(x0 - .02, y + h / 2, e * .22, .03, h - .2, .035).box(x0 - .03, y + .75, e * .22, .04, .05, .26); }
      m.box(x0 - .012, y + h / 2, 0, .012, h, .02); m.use('#2b2d30', { rough: .8 }).box(c, .74, 0, l, .26, .9).box(x0 + .1, .50, 0, .08, .10, W * .95).box(c - .2, .55, w * .8, 1.1, .42, .45); for (let k = 0; k < 8; k++) m.use(k % 2 ? '#e8e6df' : '#b3191c', { rough: .4 }).box(x0 + .05, .51, -W * .42 + k * W * .12, .012, .09, W * .12);
      m.use('#c4161c', { rough: .4 }); for (const e of [-1, 1]) m.box(x0 - .012, y + .14, e * w * .82, .01, .1, .3);
    }
    wheels(m, p.axles, r, w, p.hub || '#a7abae', p.cargo ? .3 : .24);
    m.use(...DARK).box(f, .47, 0, .10, .22, W * .94, 'x').box(f - .02, b - .30, 0, .06, .16, W * .5, 'x'); lampFront(m, f - .02, b - .32, w * .68, .20, w * .34);
    if (!p.cargo) { m.use(...DARK).box(-f, .48, 0, .10, .2, W * .94, 'X'); lampRear(m, -f + .0, p.bus ? 1.05 : 1.12, w * .84, p.bus ? .5 : .52, .16); if (!p.bus) m.use('#0b0b0c', { rough: 1 }).box(-f - .001, 1.2, 0, .006, 1.5, .012).use(...DARK).box(-f - .01, 1.05, .16, .03, .04, .16); } else lampRear(m, -f + .06, .68, w * .72, .13, .42);
    plates(m, p.cargo ? -f + .04 : -f - .055, p.cargo ? .56 : .66, f + .052, .47); doors(m, w, .42, b, p.bus ? [] : p.cargo ? [f - nose - .05, f - 1.75] : [f - nose - .05, f - nose - 1.1, f - nose - 2.2]); mirrors(m, f - nose - .15, b + .22, w * .99);
  };
}

const KINDS = [
  { name: 'sedan', l: 4.45, w: 1.70, h: 1.42, share: 5, make: car({ L: 4.45, W: 1.70, roof: 1.42, belt: .93, hood: .86, deck: .95, xw: .86, xr: -1.34, tf: .12, tr: -.86, wb: 2.6 }) },
  { name: 'boxy', l: 4.30, w: 1.66, h: 1.43, share: 5, make: car({ L: 4.30, W: 1.66, roof: 1.43, belt: .92, hood: .89, deck: .93, xw: .76, xr: -1.16, tf: .24, tr: -.80, wb: 2.45, grey: true, hub: '#5f6366' }) },
  { name: 'long', l: 4.85, w: 1.83, h: 1.45, share: 3, make: car({ L: 4.85, W: 1.83, roof: 1.45, belt: .97, hood: .88, deck: 1.02, xw: .98, xr: -1.62, tf: .10, tr: -.98, wb: 2.85, r: .33 }) },
  { name: 'hatch', l: 3.95, w: 1.68, h: 1.45, share: 5, make: car({ L: 3.95, W: 1.68, roof: 1.45, belt: .95, hood: .91, xw: .82, xr: -1.86, tf: .16, tr: -1.38, wb: 2.5, two: true, split: [.5] }) },
  { name: 'estate', l: 4.60, w: 1.75, h: 1.50, share: 3, make: car({ L: 4.60, W: 1.75, roof: 1.49, belt: .95, hood: .88, xw: .88, xr: -2.20, tf: .14, tr: -1.82, wb: 2.7, two: true, split: [.36, .70], rack: true }) },
  { name: 'suv', l: 4.65, w: 1.90, h: 1.74, share: 3, make: car({ L: 4.65, W: 1.90, roof: 1.73, belt: 1.13, hood: 1.08, xw: .86, xr: -2.18, tf: .20, tr: -1.80, wb: 2.75, r: .37, two: true, split: [.38, .74], rack: true }) },
  { name: 'taxi', l: 4.55, w: 1.75, h: 1.45, share: 2, colour: '#d9a21b', make: car({ L: 4.55, W: 1.75, roof: 1.45, belt: .95, hood: .87, deck: .97, xw: .90, xr: -1.40, tf: .12, tr: -.88, wb: 2.65, taxi: true }) },
  { name: 'van', l: 5.0, w: 1.95, h: 2.15, share: 2, slow: .92, make: box({ L: 5.0, W: 1.95, H: 2.15, nose: .75, axles: [1.65, -1.45], split: [.62] }) },
  { name: 'lorry', l: 6.9, w: 2.2, h: 3.25, share: 1.4, slow: .85, make: box({ L: 6.9, W: 2.1, H: 2.25, nose: .45, belt: 1.25, axles: [2.45, -1.9], r: .40, cargo: 2.3, split: [] }) },
  { name: 'bus', l: 11.2, w: 2.5, h: 2.95, share: .8, slow: .82, make: box({ L: 11.2, W: 2.5, H: 2.95, nose: .12, belt: 1.10, axles: [3.3, -2.9], r: .48, floor: .3, bus: 7 }), colours: ['#2c6b8f', '#b5342c', '#3c7a52'] },
];

export function vehicles(T, shared) {
  const kinds = KINDS.map(k => { const m = new Mold(); k.make(m); return { ...k, geometry: m.finish(T, 34) }; }), sum = kinds.reduce((a, k) => a + k.share, 0);
  return {
    kinds, material: stuff(T, shared, 'car'),
    pick(r, small = true) { for (;;) { let x = r() * sum; for (const k of kinds) { x -= k.share; if (x < 0) { if (small && k.l > 5.2) break; return k; } } } },
    colour: (k, r) => linear(k.colour || (k.colours || PAINTS)[r() * (k.colours || PAINTS).length | 0]),
  };
}

const OWN = 36, OTHER = 13, AHEAD = 390, BEHIND = -100;
// traffic: s = metres along the road (counted on, not folded back), u = metres to the right
export function traffic(T, cars, group, shadeOf, rnd = Math.random) {
  const list = [], sets = {};
  for (const k of cars.kinds) {
    const g = k.geometry.clone(), cap = 40, m = new T.InstancedMesh(g, cars.material, cap), lamp = new T.InstancedBufferAttribute(new Float32Array(cap * 3), 3), sh = shadeOf(k, cap);
    lamp.setUsage(T.DynamicDrawUsage); g.setAttribute('lamp', lamp); m.instanceMatrix.setUsage(T.DynamicDrawUsage); m.instanceColor = new T.InstancedBufferAttribute(new Float32Array(cap * 3), 3); m.instanceColor.setUsage(T.DynamicDrawUsage); m.frustumCulled = sh.frustumCulled = false; m.receiveShadow = sh.receiveShadow = true; m.count = sh.count = 0; group.add(m, sh); sets[k.name] = { m, lamp, sh };
  }
  const M = new T.Matrix4(), Q = new T.Quaternion(), P = new T.Vector3(), S = new T.Vector3(1, 1, 1), E = new T.Euler();
  const width = c => c.kind.w / 2;
  const clear = (s, l, half, me) => list.every(o => o === me || o.dir < 0 || Math.abs(o.u - lane(l)) > 2.2 && o.to !== l || Math.abs(o.s - s) > half + o.kind.l / 2);

  function put(c, s, dir, l) { c.kind = cars.pick(rnd, false); if (c.kind.name === 'bus' && dir > 0 && l < 2) c.kind = cars.kinds[0]; c.colour = cars.colour(c.kind, rnd); Object.assign(c, { s, dir, lane: l, to: l, u: dir > 0 ? lane(l) : lane2(l), psi: 0, push: 0, brake: 0, sign: 0, wait: 2 + rnd() * 9, seen: null, near: 9, hit: 0, shake: 0 }); c.v0 = (dir > 0 ? [17.5, 15.5, 13.5, 12][l] : 15) * (.88 + rnd() * .24) * (c.kind.slow || 1); c.v = c.v0; }
  // a free place far ahead; four cars side by side would shut the road, so the last gap is kept
  function place(c, from, to) {
    for (let k = 0; k < 40; k++) {
      const s = from + rnd() * (to - from), l = rnd() * 4 | 0; if (!clear(s, l, 10 + rnd() * 5, c)) continue;
      const row = new Set(list.filter(o => o !== c && o.dir > 0 && Math.abs(o.s - s) < 11).map(o => o.lane)); row.add(l); if (row.size >= 4) continue; put(c, s, 1, l); return true;
    }
    return false;
  }
  function reset(s0) {
    list.length = 0; for (let k = 0; k < OWN; k++) { const c = { s: -1e9, dir: 1, u: 99, lane: 9, to: 9, kind: cars.kinds[0] }; if (place(c, s0 + 32, s0 + AHEAD)) list.push(c); }
    for (let k = 0; k < OTHER; k++) { const c = {}; put(c, s0 + BEHIND + (k + rnd() * .6) / OTHER * (AHEAD - BEHIND), -1, k % 3); list.push(c); }
  }
  function step(dt, me) {
    for (const c of list) {
      if (c.dir < 0) { c.s -= c.v * dt; if (c.s < me.s + BEHIND) c.s += AHEAD - BEHIND; continue; }
      // who is in front, in my lane or in the one I am moving to
      let gap = 1e3, vf = 99; const look = (s, v, l, u, w) => { const d = s - c.s; if (d > 0 && Math.abs(u - c.u) < (w + c.kind.w) / 2 + .25) { const g = d - (l + c.kind.l) / 2; if (g < gap) { gap = g; vf = v; } } };
      for (const o of list) if (o !== c && o.dir > 0) look(o.s, o.v, o.kind.l, o.u, o.kind.w); look(me.s, me.v, me.l, me.u, me.w);
      const want = 5 + c.v * .9; let a = 1.6 * (1 - (c.v / c.v0) ** 2); if (gap < want * 2) a = Math.min(a, 2.2 * (1 - (want / Math.max(gap, .5)) ** 2) + (vf - c.v) * .9); if (c.hit > 0) { c.hit -= dt; a = -4; }
      a = Math.max(-9, Math.min(2.2, a)); c.v = Math.max(0, c.v + a * dt); c.brake += ((a < -1.1 ? 1 : 0) - c.brake) * Math.min(1, dt * 12); c.s += c.v * dt;
      // lanes: signal first, then go
      c.wait -= dt; if (c.to === c.lane && c.wait < 0 && c.hit <= 0) {
        c.wait = 5 + rnd() * 10; const behind = c.s - me.s, stuck = gap < want * 1.8 && vf < c.v0 - 1;
        const row = list.filter(o => o.dir > 0 && Math.abs(o.s - c.s) < 11); if (new Set(row.map(o => o.lane)).size >= 4 && behind > 0) { c.v0 *= 1.25; c.wait = 3; }      // a closed wall opens again
        else if ((stuck || rnd() < .25) && c.kind.l < 6) { const l = c.lane + (rnd() < .5 ? -1 : 1); if (l >= 0 && l < 4 && clear(c.s, l, 11, c) && !(Math.abs(me.u - lane(l)) < 2.4 && me.s > c.s - 9 - Math.max(0, me.v - c.v) * 2.6 && me.s < c.s + 9)) { c.to = l; c.lead = 1.1; c.sign = l > c.lane ? 1 : -1; } }
      }
      let du = 0; if (c.to !== c.lane) { c.lead -= dt; if (c.lead <= 0) { const d = lane(c.to) - c.u; du = Math.sign(d) * Math.min(1.9, Math.abs(d) * 1.6 + .15); if (Math.abs(d) < .06) { c.lane = c.to; c.sign = 0; du = 0; } } } else if (c.u !== lane(c.lane)) du = (lane(c.lane) - c.u) * .9;
      c.push *= Math.exp(-dt * 2.4); du += c.push; c.u = Math.max(LANES.first + .4 + width(c), Math.min(14.3 - width(c) + .6, c.u + du * dt)); c.psi += (Math.atan2(du, Math.max(6, c.v)) - c.psi) * Math.min(1, dt * 6); c.shake = Math.max(0, c.shake - dt * 1.6);
      if (c.s < me.s + BEHIND || c.s > me.s + AHEAD + 120) place(c, me.s + AHEAD - 60, me.s + AHEAD + 60) || (c.s = me.s + BEHIND - 200);
    }
  }
  // S = where the player is on the ring; blink: time for the indicators
  function draw(me, time) {
    for (const k in sets) sets[k].m.count = sets[k].sh.count = 0;
    const blink = time * 1.5 % 1 < .55 ? 1 : 0, far = -98;
    for (const c of list) {
      const x = c.s - me.s, set = sets[c.kind.name], i = set.m.count; if (x < far || i >= 40) continue;
      const psi = c.dir > 0 ? c.psi : Math.PI, a = -Math.atan(slope(c.s)) - psi; P.set(x, 0, bend(c.s) + c.u); Q.setFromEuler(E.set(c.shake ? Math.sin(time * 26) * .03 * c.shake : 0, a, 0)); set.m.setMatrixAt(i, M.compose(P, Q, S)); set.m.instanceColor.setXYZ(i, ...c.colour); set.lamp.setXYZ(i, c.brake, c.sign < 0 ? blink : 0, c.sign > 0 ? blink : 0);
      P.y = .012; Q.setFromEuler(E.set(0, a, 0)); S.y = c.dir > 0 ? 1 : .01; set.sh.setMatrixAt(i, M.compose(P, Q, S)); S.y = 1; set.m.count = set.sh.count = i + 1;
    }
    for (const k in sets) { const q = sets[k]; q.m.instanceMatrix.needsUpdate = q.m.instanceColor.needsUpdate = q.lamp.needsUpdate = q.sh.instanceMatrix.needsUpdate = true; }
  }
  return { list, reset, step, draw };
}
