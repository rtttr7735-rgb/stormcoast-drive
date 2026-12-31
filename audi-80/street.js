// One street, 1.5 km long and closed in a ring: every window, paving slab, lamp and bush is a separate copy placed here.
// Street space: x = metres along the road, y = up, z = metres to the right of the kerb of the middle strip.
import { Mold, PAT, dice, linear, stuff, bend, slope, LENGTH, CHUNK } from './mold.js';

export const LANES = { first: .5, width: 3.4, own: 4, other: 3 };
export const EDGE = { left: .30, right: 14.1, kerb: 16.4, wall: 22.4, midL: -5, otherKerb: -18, otherWall: -24 };
export const CROSS = { first: 190, every: 375, half: 8.5 };           // side streets with a zebra
export const lane = i => LANES.first + LANES.width * (i + .5), lane2 = i => -5.5 - LANES.width * (i + .5);
const N = LENGTH / CHUNK, turn = s => -Math.atan(slope(s));
export const toCross = s => { const d = (s - CROSS.first) % CROSS.every, e = (d + CROSS.every) % CROSS.every; return Math.min(e, CROSS.every - e); };

const SHOPS = ['ПРОДУКТЫ', 'АПТЕКА', 'ХЛЕБ', 'КНИГИ', 'ЦВЕТЫ', 'ОПТИКА', 'ПЕКАРНЯ', 'КОФЕЙНЯ', 'ОБУВЬ', 'ЧАСЫ', 'МЕБЕЛЬ', 'ТКАНИ', 'СТОЛОВАЯ', 'ПОЧТА', 'ГАСТРОНОМ', 'ФОТО', 'ИГРУШКИ', 'МОЛОКО', 'РЕМОНТ ЧАСОВ', 'АВТОЗАПЧАСТИ', 'КИНО', 'СПОРТТОВАРЫ', 'ПОСУДА', 'ОВОЩИ ФРУКТЫ'];
const INK = [['#1d5c3a', '#f3efe2'], ['#a3202a', '#fff6e8'], ['#f0e9d8', '#7a1c1c'], ['#22406e', '#f4f1e6'], ['#e3b43a', '#2a2114'], ['#2c2c2e', '#f0d9a0'], ['#e9e6df', '#1f4b7a'], ['#6b3d1f', '#f6e6c8']];

// ---------- pictures: shop signs, road signs and a bunch of leaves ----------
function signs(T) {
  const c = document.createElement('canvas'); c.width = c.height = 1024; const x = c.getContext('2d'); x.textAlign = 'center'; x.textBaseline = 'middle';
  SHOPS.forEach((t, i) => {
    const [bg, ink] = INK[i % INK.length], X = i % 3 * 341, Y = (i / 3 | 0) * 85; x.fillStyle = bg; x.fillRect(X, Y, 341, 85); x.fillStyle = ink;
    x.font = `${i % 3 === 1 ? 'italic ' : ''}700 ${t.length > 9 ? 38 : 50}px ${i % 2 ? 'Georgia, "Times New Roman", serif' : 'Arial, "Segoe UI", sans-serif'}`; x.fillText(t, X + 170, Y + 45, 315); x.strokeStyle = ink; x.globalAlpha = .55; x.lineWidth = 3; x.strokeRect(X + 7, Y + 7, 327, 71); x.globalAlpha = 1;
  });
  const at = i => { x.setTransform(1, 0, 0, 1, (i % 8) * 128 + 64, 768 + (i / 8 | 0) * 128 + 64); }, disc = (r, f) => { x.fillStyle = f; x.beginPath(); x.arc(0, 0, r, 0, 7); x.fill(); };
  x.fillStyle = '#8d9094'; x.fillRect(0, 768, 1024, 256);
  at(0); disc(62, '#c4161c'); disc(47, '#f6f5f0'); x.fillStyle = '#111'; x.font = '800 56px Arial, sans-serif'; x.fillText('60', 0, 4);
  at(1); x.fillStyle = '#14509a'; x.fillRect(-62, -62, 124, 124); x.fillStyle = '#fff'; x.beginPath(); x.moveTo(0, -50); x.lineTo(52, 44); x.lineTo(-52, 44); x.fill(); x.fillStyle = '#111'; disc(8, '#111'); x.lineWidth = 9; x.strokeStyle = '#111'; x.beginPath(); x.moveTo(0, 6); x.lineTo(-2, 22); x.lineTo(-18, 40); x.moveTo(-2, 22); x.lineTo(16, 40); x.moveTo(-16, 16); x.lineTo(16, 14); x.stroke();
  at(2); disc(62, '#c4161c'); disc(50, '#14509a'); x.strokeStyle = '#c4161c'; x.lineWidth = 13; x.beginPath(); x.moveTo(-38, -38); x.lineTo(38, 38); x.stroke();
  at(3); x.fillStyle = '#f2f1ec'; x.fillRect(-62, -62, 124, 124); x.save(); x.rotate(Math.PI / 4); x.fillStyle = '#e9b514'; x.fillRect(-30, -30, 60, 60); x.restore();
  at(4); x.fillStyle = '#14509a'; x.fillRect(-62, -62, 124, 124); x.fillStyle = '#fff'; x.font = '800 92px Arial, sans-serif'; x.fillText('P', 0, 6);
  at(5); x.fillStyle = '#14509a'; x.fillRect(-62, -62, 124, 124); x.fillStyle = '#fff'; x.fillRect(-34, -40, 68, 66); x.fillStyle = '#14509a'; x.fillRect(-26, -32, 52, 26); x.fillStyle = '#fff'; x.fillRect(-28, 26, 14, 14); x.fillRect(14, 26, 14, 14);
  ['#b8342f', '#2f6f8f', '#d9a23a'].slice(0, 2).forEach((f, i) => { at(6 + i); x.fillStyle = f; x.fillRect(-64, -64, 128, 128); x.fillStyle = 'rgba(255,255,255,.85)'; for (let k = 0; k < 3; k++) x.fillRect(-40, -34 + k * 26, 80 - k * 18, 10); });
  ['ГОРОДСКОЙ ПРАЗДНИК', 'ЛЕТО В ГОРОДЕ', 'МУЗЕЙ АВТОМОБИЛЕЙ', 'КОНЦЕРТ В ПАРКЕ'].forEach((t, i) => { at(8 + i); const f = ['#c2412d', '#2b7a78', '#26365c', '#d49a2a'][i]; x.fillStyle = f; x.fillRect(-64, -64, 128, 128); x.fillStyle = '#fff'; disc(26, 'rgba(255,255,255,.9)'); x.fillStyle = '#fff'; x.font = '700 15px Arial, sans-serif'; const w = t.split(' '); x.fillText(w.slice(0, -1).join(' ') || w[0], 0, -46, 120); x.fillText(w.at(-1), 0, 48, 120); });
  x.setTransform(1, 0, 0, 1, 0, 0);
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.anisotropy = 8; return t;
}
function leaves(T) {
  const c = document.createElement('canvas'), r = dice(3); c.width = c.height = 256; const x = c.getContext('2d');
  x.fillStyle = 'rgba(74,98,36,.02)'; x.fillRect(0, 0, 256, 256);
  for (let i = 0; i < 190; i++) {
    const a = r() * 6.28, d = Math.sqrt(r()) * 108, l = .5 + r() * .5; x.save(); x.translate(128 + Math.cos(a) * d, 128 + Math.sin(a) * d); x.rotate(r() * 6.28); x.scale(l, l);
    x.fillStyle = `rgb(${72 + r() * 40 | 0},${92 + r() * 38 | 0},${38 + r() * 22 | 0})`; x.beginPath(); x.moveTo(0, -17); x.bezierCurveTo(15, -11, 12, 9, 0, 17); x.bezierCurveTo(-12, 9, -15, -11, 0, -17); x.fill();
    x.strokeStyle = 'rgba(30,50,12,.35)'; x.lineWidth = 1.2; x.beginPath(); x.moveTo(0, -15); x.lineTo(0, 16); x.stroke(); x.restore();
  }
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.anisotropy = 4; return t;
}

// ---------- the parts ----------
const WHITE = '#ffffff', T1 = { tint: 1 };
function parts(T) {
  const K = {}, far = {}, add = (name, reach, make, crease) => { const m = new Mold(); make(m); K[name] = m.finish(T, crease); far[name] = reach; };
  // blocks that take any size
  for (const [n, pat, rough] of [['plaster', PAT.plaster, .93], ['brick', PAT.brick, .92], ['panel', PAT.concrete, .93], ['stone', PAT.stone, .9], ['flat', PAT.plain, .75]]) add(n, 600, m => m.use(WHITE, { rough, tint: 1, pat }).box(0, .5, 0, 1, 1, 1, 'y'));
  add('roof', 600, m => { m.use(WHITE, { rough: .5, metal: .25, tint: 1, pat: PAT.seams }); const a = [-.5, 0, .5], b = [.5, 0, .5], c = [.5, 0, -.5], d = [-.5, 0, -.5], e = [-.5, 1, .12], f = [.5, 1, .12], g = [.5, 1, -.12], h = [-.5, 1, -.12]; m.quad(a, b, f, e).quad(c, d, h, g).quad(e, f, g, h); m.quad(b, c, g, f).quad(d, a, e, h); });

  // windows: back at z = 0, 1.5 wide and 1.75 high; real frames, one pane for each leaf
  const pane = (m, x, y, w, h, z, pat = PAT.window) => { m.use(WHITE, { rough: pat === PAT.shop ? .07 : .05, metal: 0, pat }); m.quad([x - w / 2, y - h / 2, z], [x + w / 2, y - h / 2, z], [x + w / 2, y + h / 2, z], [x - w / 2, y + h / 2, z]); };
  const frame = (m, w, h, t, z, d) => { m.box(0, t / 2, z, w, t, d).box(0, h - t / 2, z, w, t, d).box(-w / 2 + t / 2, h / 2, z, t, h - 2 * t, d, 'yY').box(w / 2 - t / 2, h / 2, z, t, h - 2 * t, d, 'yY'); };
  add('winOld', 460, m => { pane(m, 0, .875, 1.42, 1.67, .03); m.use('#d9d5c8', { rough: .6 }); frame(m, 1.5, 1.75, .075, .05, .07); m.box(0, .875, .05, .09, 1.62, .08, 'yY').box(0, 1.22, .05, 1.36, .07, .075, 'xX'); m.box(.375, .62, .045, .60, .035, .05, 'xX'); });
  add('winNew', 460, m => { pane(m, 0, .875, 1.42, 1.67, .03); m.use('#eeeeea', { rough: .35 }); frame(m, 1.5, 1.75, .095, .05, .09); m.box(.12, .875, .05, .11, 1.58, .09, 'yY'); m.use('#8c8c88', { rough: .3, metal: .6 }).box(.18, .85, .105, .03, .14, .03, 'z'); });
  add('winDark', 460, m => { pane(m, 0, .875, 1.42, 1.67, .03); m.use('#3b2a1f', { rough: .45 }); frame(m, 1.5, 1.75, .08, .05, .08); m.box(-.25, .875, .05, .09, 1.6, .08, 'yY'); });
  add('winWide', 460, m => { pane(m, 0, .8, 2.02, 1.52, .03); m.use('#dedbd2', { rough: .55 }); frame(m, 2.1, 1.6, .075, .05, .07); m.box(-.35, .8, .05, .08, 1.46, .075, 'yY').box(.35, .8, .05, .08, 1.46, .075, 'yY'); });
  add('balDoor', 460, m => { pane(m, .3, 1.15, .82, 1.1, .03); pane(m, -.45, 1.3, .6, 1.4, .03); m.use('#dcd8cc', { rough: .55 }).box(.3, .32, .04, .8, .5, .06).box(-.45, .3, .03, .7, .6, .05); frame(m, 1.5, 2.1, .07, .05, .08); m.box(-.12, 1.05, .05, .1, 2, .08, 'yY').box(.3, .60, .05, .8, .07, .075); });
  add('glassWall', 600, m => { pane(m, 0, 1.55, 1, 3.1, .02); });
  add('mullion', 330, m => m.use('#4a4d51', { rough: .4, metal: .7 }).box(0, .5, 0, .07, 1, .14, 'yYz'));
  add('spandrel', 600, m => m.use(WHITE, { rough: .25, tint: 1 }).box(0, .5, 0, 1, 1, .06, 'z'));

  // window dressings
  add('sill', 170, m => m.use(WHITE, { rough: .5, metal: .3, tint: 1 }).box(0, -.02, .09, 1.66, .035, .26, 'z').box(0, -.055, .205, 1.66, .05, .02, 'z'));
  add('ledge', 230, m => m.use(WHITE, { rough: .9, tint: 1 }).box(0, -.06, .08, 1.9, .12, .22, 'z').box(-.7, -.2, .06, .14, .17, .14, 'zY').box(.7, -.2, .06, .14, .17, .14, 'zY'));
  add('surround', 260, m => { m.use(WHITE, { rough: .9, tint: 1 }); for (const s of [-1, 1]) m.box(s * .86, .875, .04, .20, 1.76, .10, 'zyY').box(s * .86, .06, .055, .24, .12, .13, 'zy').box(s * .86, 1.71, .055, .24, .10, .13, 'z'); m.box(0, 1.87, .05, 1.98, .19, .12, 'z').box(0, 1.985, .09, 2.12, .05, .20, 'z'); });
  add('keystone', 200, m => { m.use(WHITE, { rough: .9, tint: 1 }); for (const [z, k] of [[.14, 1], [0, 1.0]]) if (z) m.quad([-.11, 1.72, z], [.11, 1.72, z], [.17, 2.05, z], [-.17, 2.05, z]).quad([.11, 1.72, 0], [.17, 2.05, 0], [.17, 2.05, z], [.11, 1.72, z], [0, 1.9, .07]).quad([-.11, 1.72, 0], [-.17, 2.05, 0], [-.17, 2.05, z], [-.11, 1.72, z], [0, 1.9, .07]); });
  add('pediment', 260, m => { m.use(WHITE, { rough: .9, tint: 1 }); const z = .24; m.box(0, 2.03, z / 2, 2.2, .07, z, 'z'); for (const s of [-1, 1]) { const a = [s * 1.12, 2.06, 0], b = [0, 2.50, 0], c = [s * 1.12, 2.15, 0], d = [0, 2.60, 0], F = p => [p[0], p[1], z]; m.quad(F(a), F(b), F(d), F(c), [0, 2.2, 0]).quad(c, d, F(d), F(c), [0, 2, .1]).quad(a, b, F(b), F(a), [0, 2.8, .1]).tri([0, 2.06, .06], [s * 1.0, 2.06, .06], [0, 2.46, .06], [0, 2.1, -1]); } });
  add('cornice', 420, m => { m.use(WHITE, { rough: .9, tint: 1 }); m.box(0, .10, .08, 1, .20, .16, 'zxX').box(0, .42, .26, 1, .12, .52, 'zxX').box(0, .53, .32, 1, .10, .64, 'zxX'); for (const x of [-.25, .25]) m.box(x, .28, .19, .20, .16, .34, 'zY'); });
  add('band', 330, m => m.use(WHITE, { rough: .9, tint: 1 }).box(0, .08, .06, 1, .16, .12, 'zxX').box(0, .185, .09, 1, .05, .18, 'zxX'));
  add('pilaster', 330, m => m.use(WHITE, { rough: .9, tint: 1 }).box(0, .5, .06, .42, 1, .12, 'zyY'));

  // balconies
  const rail = (m, w, d, h, step) => { for (let x = -w / 2; x <= w / 2 + .01; x += step) m.box(x, h / 2 + .1, d, .022, h - .1, .022, 'yY'); for (const s of [-1, 1]) for (let z = d - step; z > .06; z -= step) m.box(s * w / 2, h / 2 + .1, z, .022, h - .1, .022, 'yY'); m.box(0, h + .06, d, w + .06, .05, .06).box(-w / 2, h + .06, d / 2, .06, .05, d).box(w / 2, h + .06, d / 2, .06, .05, d).box(0, .13, d, w, .035, .03); };
  add('balcony', 260, m => { m.use(WHITE, { rough: .92, tint: 1 }).box(0, .0, .48, 2.3, .15, .96, 'z'); for (const s of [-1, 1]) m.box(s * .85, -.2, .2, .16, .28, .4, 'zY').box(s * .85, -.38, .1, .16, .12, .2, 'zY'); m.use('#26282b', { rough: .5, metal: .5 }); rail(m, 2.2, .92, .95, .125); m.rod([-.4, .5, .925], [.4, .5, .925], .11, .11, 4, false); });
  add('loggia', 330, m => { m.use(WHITE, { rough: .9, tint: 1, pat: PAT.concrete }).box(0, 0, .5, 2.7, .14, 1.0, 'z').box(0, .55, .97, 2.7, .95, .07); m.box(-1.32, .55, .5, .06, .95, .9).box(1.32, .55, .5, .06, .95, .9); });
  add('glazing', 330, m => { m.use('#e4e2da', { rough: .5 }); for (const x of [-1.32, -.66, 0, .66, 1.32]) m.box(x, 1.72, .97, .06, 1.42, .06, 'yY'); m.box(0, 1.05, .97, 2.7, .06, .07).box(0, 2.45, .97, 2.7, .08, .07); for (const s of [-1, 1]) m.box(s * 1.32, 1.72, .5, .04, 1.42, .9); for (let k = 0; k < 4; k++) pane(m, -.99 + .66 * k, 1.74, .6, 1.36, .965); });
  add('plants', 90, m => { m.use('#8a4a2c', { rough: .9 }).box(0, .62, .86, 1.3, .16, .17); for (let k = 0; k < 13; k++) { const x = -.6 + k * .1; m.use(['#4b6b2c', '#5d7f33', '#3f5c28'][k % 3], { rough: .9 }).tri([x - .09, .70, .84], [x + .09, .70, .9], [x + .04 * (k % 3 - 1), .92 + .05 * (k % 2), .9]).tri([x + .09, .70, .84], [x - .09, .70, .9], [x, .9, .82]); m.use(['#c23a3a', '#d9608a', '#e8c34a'][k % 3], { rough: .8 }).box(x, .90, .9, .05, .05, .05); } });
  add('washing', 110, m => { m.use('#55585c', { rough: .6 }).box(0, 1.0, 1.22, 2, .012, .012).box(0, 1.0, 1.06, 2, .012, .012); [['#dcdcd6', -.75, .3, .5], ['#8fa7bd', -.35, .32, .62], ['#c58a7d', .05, .28, .42], ['#e7e2d2', .5, .45, .7]].forEach(([c, x, w, h], i) => m.use(c, { rough: 1 }).box(x, 1.0 - h / 2, i % 2 ? 1.22 : 1.06, w, h, .012)); });

  // things on walls and roofs
  add('ac', 150, m => { m.use('#d8d8d2', { rough: .6 }).box(0, .3, .22, .82, .56, .32, 'z'); m.use('#5c5f61', { rough: .7 }).rod([-.12, .3, .38], [-.12, .3, .392], .22, .22, 14); m.use('#2f3133', { rough: .8 }); for (let k = -2; k < 3; k++) m.box(-.12, .3 + k * .08, .396, .42, .012, .01, 'z'); m.box(-.3, .0, .2, .04, .05, .42).box(.3, .0, .2, .04, .05, .42).rod([.36, .1, .1], [.36, -.9, .02], .018, .018, 4, false); });
  add('dish', 150, m => { m.use('#c9c9c4', { rough: .5 }); const rows = [0, .5, 1].map(k => Array.from({ length: 12 }, (_, j) => { const a = j / 12 * 6.283; return [.38 * k * Math.cos(a), .38 * k * Math.sin(a) + .2, .42 + .12 * k * k]; })); m.skin(rows, rows.map(() => [0, .2, -5]), true).skin(rows, rows.map(() => [0, .2, 9]), true); m.use('#6b6e70', { rough: .5 }).rod([0, .2, .42], [0, 0, .02], .02, .02, 4).rod([0, -.1, .5], [0, .2, .78], .012, .012, 4).box(0, .2, .79, .06, .06, .1); });
  add('pipe', 230, m => { m.use(WHITE, { rough: .5, metal: .4, tint: 1 }).rod([0, 0, .14], [0, 1, .14], .06, .06, 8, false); });
  add('pipeEnd', 90, m => { m.use('#8d9092', { rough: .5, metal: .4 }).rod([0, .45, .14], [0, .22, .30], .062, .066, 8, false).box(0, 1.2, .1, .18, .04, .14).box(0, .7, .1, .18, .04, .14); });
  add('hopper', 150, m => m.use('#8d9092', { rough: .5, metal: .4 }).rod([0, 0, .16], [0, .34, .16], .06, .17, 8));
  add('chimney', 420, m => { m.use('#ffffff', { rough: .92, tint: 1, pat: PAT.brick }).box(0, .8, 0, .95, 1.6, .7, 'y'); m.use('#8c8a84', { rough: .9 }).box(0, 1.64, 0, 1.1, .1, .85); m.use('#3a3a3a', { rough: .9 }); for (const x of [-.25, .25]) m.rod([x, 1.69, 0], [x, 1.95, 0], .1, .1, 8); });
  add('antenna', 260, m => { m.use('#3c3e41', { rough: .5, metal: .5 }).rod([0, 0, 0], [0, 3.4, 0], .025, .018, 5, false); [[2.6, .9], [2.8, .8], [3.0, .7], [3.2, .55], [3.35, .4]].forEach(([y, w], i) => m.box((i - 2) * .16, y > 3 ? 3.2 : 3.2, 0, .012, .012, w)); m.box(0, 3.2, 0, .9, .018, .018).box(0, 2.3, 0, .02, .02, .8); });
  add('vent', 300, m => { m.use('#9b9fa2', { rough: .45, metal: .6 }).box(0, .45, 0, 1.2, .9, 1.0, 'y').rod([.9, 0, 0], [.9, 1.3, 0], .13, .13, 10, false).rod([.9, 1.4, 0], [.9, 1.62, 0], .24, .03, 10); m.use('#54575a', { rough: .6 }); for (let k = 0; k < 5; k++) m.box(0, .2 + k * .13, .505, .95, .03, .02, 'z'); });
  add('dormer', 420, m => { m.use(WHITE, { rough: .9, tint: 1 }).box(0, .75, .0, 1.5, 1.5, 1.6, 'y'); m.use('#5d4a40', { rough: .5, metal: .3 }); for (const s of [-1, 1]) m.quad([0, 2.1, .95], [s * .95, 1.42, .95], [s * .95, 1.42, -.9], [0, 2.1, -.9], [0, 0, 0]); m.use(WHITE, { rough: .9, tint: 1 }).tri([-.75, 1.5, .8], [.75, 1.5, .8], [0, 2.05, .8], [0, 1, -9]); m.use('#e6e2d6', { rough: .6 }).box(0, .75, .81, .95, 1.15, .05, 'z').use('#ffffff', { rough: .05, pat: PAT.window }).quad([-.4, .25, .84], [.4, .25, .84], [.4, 1.25, .84], [-.4, 1.25, .84]); m.use('#e6e2d6', { rough: .6 }).box(0, .75, .85, .06, 1.0, .03, 'z'); });
  add('parapet', 330, m => m.use(WHITE, { rough: .85, tint: 1 }).box(0, .3, -.12, 1, .6, .24, 'yxX').use('#8b8e90', { rough: .45, metal: .5 }).box(0, .62, -.12, 1.0, .05, .36, 'xX'));

  // ground floor
  add('shopWin', 330, m => { pane(m, 0, 1.55, 2.4, 2.35, .04, PAT.shop); m.use(WHITE, { rough: .45, metal: .3, tint: 1 }); frame(m, 2.52, 2.5, .08, .07, .12); m.box(0, 2.0, .07, 2.4, .06, .1, 'xX').box(-.4, 1.0, .07, .05, 1.95, .1, 'yY'); m.box(0, .2, .06, 2.52, .42, .12, 'z'); });
  add('shopDoor', 330, m => { pane(m, 0, 1.35, .86, 1.9, .05, PAT.shop); m.use(WHITE, { rough: .45, metal: .3, tint: 1 }); frame(m, 1.1, 2.75, .1, .07, .12); m.box(0, .25, .07, .9, .4, .08).box(0, 2.34, .07, .95, .07, .1); m.use('#d8d4c6', { rough: .25, metal: .9 }).rod([.32, .95, .16], [.32, 1.45, .16], .018, .018, 6); m.use('#8f8b82', { rough: .95 }).box(0, .07, .45, 1.6, .15, .9, 'y'); });
  add('entry', 300, m => { m.use('#4d3324', { rough: .55 }).box(-.4, 1.15, .06, .76, 2.2, .1, 'z').box(.4, 1.15, .06, .76, 2.2, .1, 'z'); m.use('#6a4a34', { rough: .55 }); for (const s of [-1, 1]) for (const y of [.6, 1.6]) m.box(s * .4, y, .12, .5, .75, .03, 'z'); m.use('#d9c27a', { rough: .3, metal: .9 }).box(-.08, 1.1, .16, .04, .2, .05); m.use(WHITE, { rough: .9, tint: 1 }).box(-.95, 1.35, .08, .22, 2.7, .22, 'z').box(.95, 1.35, .08, .22, 2.7, .22, 'z').box(0, 2.62, .5, 2.4, .13, 1.15).box(0, 2.45, .08, 1.7, .2, .2, 'z'); m.use('#97938a', { rough: .95 }).box(0, .06, .8, 2.2, .13, 1.6, 'y').box(0, .17, .55, 1.9, .12, 1.1, 'y'); });
  add('awning', 300, m => { for (let k = 0; k < 8; k++) { const x = -1.3 + k * .325, w = .325; m.use(k % 2 ? '#efe9da' : WHITE, { rough: .95, tint: k % 2 ? 0 : 1 }); const a = [x, 2.95, .02], b = [x + w, 2.95, .02], c = [x + w, 2.5, 1.15], d = [x, 2.5, 1.15]; m.quad(a, b, c, d, [x, 1, -1]).quad(a, b, c, d, [x, 9, 5]); m.quad(d, c, [x + w, 2.32, 1.15], [x + w * .5, 2.27, 1.15], [x, 2, 0]).quad(d, c, [x + w, 2.32, 1.15], [x + w * .5, 2.27, 1.15], [x, 2, 5]); } });
  add('wallLamp', 90, m => m.use('#2c2e31', { rough: .5, metal: .5 }).rod([0, .1, 0], [0, .2, .3], .018, .018, 5).rod([0, .0, .3], [0, .2, .3], .11, .03, 8).use('#f3e6c4', { rough: .4 }).ball(0, -.03, .3, .07, .07, .07, 8, 4));
  add('plaque', 50, m => m.use('#1f3e74', { rough: .3 }).box(0, 0, .02, .62, .22, .025, 'z').use('#f4f3ee', { rough: .4 }).box(-.05, 0, .035, .40, .07, .004, 'z').box(.22, 0, .035, .07, .1, .004, 'z'));

  // pavement and road furniture
  add('slab', 95, m => { m.use(WHITE, { rough: .92, tint: 1, pat: PAT.slab }); const h = .485, k = .47; m.quad([-k, .012, -k], [-k, .012, k], [k, .012, k], [k, .012, -k]); m.use('#7d7a73', { rough: .95 }); for (const [a, b] of [[[-1, -1], [-1, 1]], [[-1, 1], [1, 1]], [[1, 1], [1, -1]], [[1, -1], [-1, -1]]]) m.quad([a[0] * h, -.004, a[1] * h], [b[0] * h, -.004, b[1] * h], [b[0] * k, .012, b[1] * k], [a[0] * k, .012, a[1] * k], [0, -.5, 0]); });
  add('kerb', 200, m => { m.use(WHITE, { rough: .9, tint: 1, pat: PAT.concrete }); const w = .09; m.quad([-.494, 0, -w], [.494, 0, -w], [.494, .13, -w], [-.494, .13, -w], [0, .05, 5]).quad([-.494, .13, -w], [.494, .13, -w], [.494, .162, -w + .03], [-.494, .162, -w + .03], [0, 0, 5]).quad([-.494, .162, -w + .03], [.494, .162, -w + .03], [.494, .162, w], [-.494, .162, w], [0, 0, 0]).quad([-.494, .162, w], [.494, .162, w], [.494, .0, w], [-.494, .0, w], [0, .05, -5]).tri([-.494, 0, -w], [-.494, .15, -w], [-.494, .15, w], [5, 0, 0]).tri([.494, 0, -w], [.494, .15, -w], [.494, .15, w], [-5, 0, 0]); });
  add('manhole', 80, m => { m.use('#4a4a4b', { rough: .6, metal: .5 }).rod([0, -.02, 0], [0, .012, 0], .34, .33, 20); m.use('#5d5d5e', { rough: .5, metal: .5 }); for (let k = -3; k < 4; k++) for (let j = -3; j < 4; j++) if (k * k + j * j < 11) m.box(k * .085, .014, j * .085, .045, .008, .045, 'y'); });
  add('drain', 70, m => { m.use('#2a2a2b', { rough: .8, metal: .3 }).box(0, .002, 0, .62, .01, .36, 'y'); m.use('#58595b', { rough: .6, metal: .5 }); for (let k = -4; k < 5; k++) m.box(k * .065, .012, 0, .03, .014, .34, 'y'); });
  add('lamp', 460, m => { m.use('#3d4448', { rough: .5, metal: .4 }).rod([0, 0, 0], [0, .9, 0], .15, .13, 10).rod([0, .9, 0], [0, 8.6, 0], .09, .055, 10, false).box(0, .45, .14, .16, .4, .02); for (const s of [-1, 1]) { m.rod([0, 8.5, 0], [0, 9.2, s * .9], .045, .04, 6, false).rod([0, 9.2, s * .9], [0, 9.32, s * 2.3], .04, .035, 6, false); m.use('#4b5257', { rough: .45, metal: .4 }).box(0, 9.34, s * 2.6, .26, .12, .8); m.use('#e9e4d2', { rough: .3 }).box(0, 9.265, s * 2.62, .2, .04, .62, 'Y'); m.use('#3d4448', { rough: .5, metal: .4 }); } });
  add('lantern', 330, m => { m.use('#23262a', { rough: .5, metal: .5 }).rod([0, 0, 0], [0, .5, 0], .13, .09, 8).rod([0, .5, 0], [0, 3.6, 0], .05, .04, 8, false).rod([0, 3.6, 0], [0, 3.72, 0], .04, .17, 6).rod([0, 4.2, 0], [0, 4.42, 0], .25, .03, 6); for (let k = 0; k < 6; k++) { const a = (k + .5) / 6 * 6.283; m.rod([.16 * Math.cos(a), 3.72, .16 * Math.sin(a)], [.22 * Math.cos(a), 4.2, .22 * Math.sin(a)], .012, .012, 4, false); } m.use('#efe9d4', { rough: .25 }).rod([0, 3.74, 0], [0, 4.18, 0], .13, .18, 6, false); });
  add('bollard', 130, m => m.use('#2b2e31', { rough: .5, metal: .4 }).rod([0, 0, 0], [0, .72, 0], .075, .06, 8, false).rod([0, .72, 0], [0, .80, 0], .085, .085, 8).ball(0, .86, 0, .07, .07, .07, 8, 4).use('#d8d5cc', { rough: .4 }).rod([0, .56, 0], [0, .63, 0], .069, .068, 8, false));
  add('fence', 190, m => { m.use(WHITE, { rough: .5, metal: .4, tint: 1 }); m.box(0, .82, 0, 1.98, .05, .04).box(0, .2, 0, 1.98, .04, .03).box(-.98, .45, 0, .06, .92, .06); for (let k = 0; k < 11; k++) m.box(-.82 + k * .165, .5, 0, .02, .6, .02, 'yY'); m.box(0, .5, 0, .28, .28, .025); });
  add('bench', 160, m => { m.use('#7c5632', { rough: .7 }); for (let k = 0; k < 4; k++) m.box(0, .45, -.18 + k * .12, 1.8, .04, .10); for (let k = 0; k < 3; k++) m.box(0, .60 + k * .13, -.27 - k * .035, 1.8, .10, .035); m.use('#2a2c2f', { rough: .5, metal: .4 }); for (const s of [-.75, .75]) m.box(s, .22, .15, .05, .44, .05, 'y').box(s, .45, -.28, .05, .9, .05, 'y').box(s, .41, -.05, .05, .04, .5).box(s, .66, .02, .05, .04, .45); });
  add('bin', 150, m => { m.use('#33402f', { rough: .55, metal: .2 }).rod([0, .1, 0], [0, .78, 0], .17, .21, 12).use('#22261f', { rough: .6 }).rod([0, .78, 0], [0, .83, 0], .225, .225, 12).box(0, .4, .24, .06, .8, .05, 'y'); });
  add('grate', 90, m => { m.use('#4a3a2c', { rough: 1 }).box(0, .001, 0, 1.3, .012, 1.3, 'y'); m.use('#54565a', { rough: .6, metal: .5 }); for (let k = -5; k < 6; k++) if (Math.abs(k) > 1) m.box(k * .115, .016, 0, .06, .014, 1.3, 'y'); for (const s of [-1, 1]) m.box(0, .02, s * .62, 1.34, .02, .07, 'y').box(0, .02, s * .30, 1.34, .02, .05, 'y'); });
  add('trunk', 330, m => { m.use('#5d5145', { rough: .98 }); m.rod([0, -.05, 0], [.02, .5, 0], .20, .14, 9, false).rod([.02, .5, 0], [.05, 2.3, .03], .14, .115, 9, false).rod([.05, 2.3, .03], [0, 4.0, 0], .115, .08, 8, false).rod([0, 4.0, 0], [.05, 5.6, .02], .08, .03, 6, false); m.use('#e4e2da', { rough: .95 }).rod([.004, .02, 0], [.03, .95, .01], .200, .139, 9, false); });
  add('branch', 230, m => m.use('#5a4e42', { rough: .98 }).rod([0, 0, 0], [0, .9, .12], .055, .035, 5, false).rod([0, .9, .12], [.1, 1.7, .05], .035, .012, 4, false).rod([0, .9, .12], [-.22, 1.35, .3], .022, .008, 3, false));
  add('tyreStop', 100, m => m.use('#8d8a83', { rough: .95 }).box(0, .06, 0, .12, .12, 1.4, 'y'));
  add('roadSign', 260, m => m.use('#8b8f93', { rough: .45, metal: .6 }).rod([0, 0, 0], [0, 3.0, 0], .034, .034, 8));
  add('light', 330, m => { m.use('#3a3f43', { rough: .5, metal: .4 }).rod([0, 0, 0], [0, 6.0, 0], .10, .075, 10, false).rod([0, 5.8, 0], [0, 6.25, -4.6], .05, .04, 8, false); for (const [y, z] of [[3.1, -.26], [6.0, -4.6]]) { m.use('#16181a', { rough: .6 }).box(0, y, z, .22, .98, .34); for (const [k, c, on] of [[1, '#3a0806', 0], [0, '#3a2806', 0], [-1, '#23f08a', 1]]) m.use(c, { rough: .3 }).rod([-.11, y + k * .3, z], [-.125, y + k * .3, z], .11, .11, 12).use('#16181a', { rough: .6 }).box(-.19, y + k * .3 + .125, z, .17, .02, .26); } });
  add('stop', 330, m => { m.use('#3c4246', { rough: .45, metal: .5 }); for (const x of [-1.9, 1.9]) for (const z of [-.6, .6]) m.box(x, 1.25, z, .07, 2.5, .07, 'yY'); m.box(0, 2.53, 0, 4.3, .10, 1.7); m.use('#7b5a38', { rough: .7 }).box(0, .48, .35, 2.6, .05, .4); m.use('#3c4246', { rough: .45, metal: .5 }).box(-1, .24, .35, .06, .48, .3).box(1, .24, .35, .06, .48, .3); m.use('#9fb0b4', { rough: .06 }).box(0, 1.3, .62, 3.7, 1.8, .02); for (const x of [-.95, 0, .95]) m.use('#3c4246', { rough: .45, metal: .5 }).box(x, 1.3, .62, .04, 1.8, .035); });
  add('kiosk', 330, m => { m.use(WHITE, { rough: .5, tint: 1 }).box(0, .5, 0, 2.6, 1.0, 2.0, 'y').box(0, 2.45, 0, 2.9, .28, 2.3); m.use('#ffffff', { rough: .07, pat: PAT.shop }); for (const s of [-1, 1]) m.quad([-1.25, 1, s * .98], [1.25, 1, s * .98], [1.25, 2.31, s * .98], [-1.25, 2.31, s * .98], [0, 1.6, 0]).quad([s * 1.28, 1, -.95], [s * 1.28, 1, .95], [s * 1.28, 2.31, .95], [s * 1.28, 2.31, -.95], [0, 1.6, 0]); m.use('#e7e4da', { rough: .5 }); for (const x of [-1.27, -.42, .42, 1.27]) for (const z of [-.99, .99]) m.box(x, 1.65, z, .06, 1.32, .05, 'yY'); m.box(0, 1.02, -1.12, 1.6, .05, .3); });
  add('hatch', 60, m => m.use('#6d6d6c', { rough: .7, metal: .3 }).box(0, .006, 0, .5, .016, .5, 'y'));
  add('post', 230, m => m.use('#2c4a7c', { rough: .5 }).box(0, 1.0, .02, .5, .62, .26).use('#dcd8cc', { rough: .5 }).box(0, 1.12, .155, .34, .05, .02, 'z').use('#55585b', { rough: .5, metal: .4 }).box(0, .35, 0, .07, .7, .07, 'y'));
  add('advert', 330, m => m.use('#404549', { rough: .4, metal: .5 }).box(0, .18, 0, 1.0, .36, .2, 'y').box(0, 1.5, 0, 1.36, 2.3, .16));
  add('wire', 260, m => m.use('#26282a', { rough: .7 }).box(0, 0, 0, 1, .022, .022, 'xX'));
  add('litter', 45, m => { m.use(WHITE, { rough: .95, tint: 1 }).quad([-.05, .004, 0], [0, .012, .035], [.055, .004, 0], [0, .010, -.035], [0, -1, 0]); });
  add('tuft', 60, m => { for (let k = 0; k < 7; k++) { const a = k * 2.4, r = .05 + .012 * k, x = r * Math.cos(a), z = r * Math.sin(a), h = .10 + .02 * (k % 3); m.use(['#5f7a2e', '#6f8a38', '#4e6a27'][k % 3], { rough: .95 }); m.tri([x - .012, 0, z], [x + .012, 0, z + .01], [x * 2.1, h, z * 2.1], [0, -1, 0]); } });
  add('flower', 75, m => { m.use('#4d6a2a', { rough: .9 }).ball(0, .08, 0, .13, .10, .13, 6, 3); m.use(WHITE, { rough: .85, tint: 1 }); for (let k = 0; k < 6; k++) { const a = k * 1.05; m.ball(.09 * Math.cos(a), .17 + .02 * (k % 2), .09 * Math.sin(a), .035, .02, .035, 5, 2); } });

  // people: a few soft shapes; the shader swings what has limb set (1, -1 legs; 2, -2 arms)
  add('person', 170, m => {
    const oval = (y, rx, rz, x = 0, z = 0, n = 10) => Array.from({ length: n }, (_, i) => { const a = i / n * 6.283; return [x + rx * Math.cos(a), y, z + rz * Math.sin(a)]; });
    const body = rows => { m.skin(rows.map(r => oval(...r)), rows.map(r => [r[3] || 0, r[0], r[4] || 0]), true); };
    m.use(WHITE, { rough: .95, tint: 1 }); body([[.86, .115, .165], [1.0, .12, .17], [1.2, .125, .185], [1.36, .115, .20], [1.44, .08, .15], [1.47, .03, .05]]);
    m.use('#c99a7c', { rough: .7 }); body([[1.44, .05, .05], [1.53, .05, .05], [1.56, .075, .065], [1.64, .10, .078], [1.72, .10, .08], [1.77, .03, .03]]); m.use('#c99a7c', { rough: .7 }).box(.105, 1.64, 0, .03, .04, .025);
    m.use('#3a2a1e', { rough: .9 }); body([[1.63, .06, .088, -.045], [1.70, .10, .092, -.02], [1.77, .105, .085, -.012], [1.805, .06, .05, -.01], [1.81, .01, .01]]);
    for (const s of [-1, 1]) {
      m.limb = s; m.use('#26324a', { rough: .95, pat: PAT.trousers }); body([[.92, .10, .085, 0, s * .085], [.5, .07, .065, 0, s * .09], [.09, .055, .055, -.01, s * .09]]); m.use('#1d1a18', { rough: .6 }).box(.035, .045, s * .09, .27, .09, .10);
      m.limb = -2 * s; m.use(WHITE, { rough: .95, tint: 1 }); body([[1.40, .055, .05, 0, s * .215], [1.1, .045, .042, .0, s * .245], [.88, .036, .034, .03, s * .25]]); m.use('#c99a7c', { rough: .7 }).ball(.035, .84, s * .25, .035, .055, .03, 6, 4);
    }
    m.limb = 0;
  }, 60);
  return { K, far };
}

// flat pictures and leaves have their own shapes, because they need texture coordinates
function board(T, w, h, d) {
  const g = new T.BufferGeometry(), a = w / 2, b = h / 2, P = [-a, -b, d, a, -b, d, a, b, d, -a, b, d, a, -b, -d, -a, -b, -d, -a, b, -d, a, b, -d], U = [0, 0, 1, 0, 1, 1, 0, 1, 0, 0, 1, 0, 1, 1, 0, 1];
  g.setAttribute('position', new T.BufferAttribute(new Float32Array(P), 3)); g.setAttribute('normal', new T.BufferAttribute(new Float32Array([0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, -1, 0, 0, -1, 0, 0, -1, 0, 0, -1]), 3)); g.setAttribute('uv', new T.BufferAttribute(new Float32Array(U), 2));
  g.setIndex([0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7]); g.computeBoundingSphere(); return g;
}
function spray(T, count, size, seed, flat = 1) {       // crossed squares full of leaves; +y of the bunch points out of the crown
  const r = dice(seed), P = [], Nn = [], U = [], C = [], S = [], I = [], v = new T.Vector3(), q = new T.Quaternion(), e = new T.Euler();
  for (let k = 0; k < count; k++) {
    e.set((r() - .5) * 2.6, r() * 6.28, (r() - .5) * 2.6); q.setFromEuler(e); const o = [(r() - .5) * size * .9, (r() - .5) * size * .6 * flat, (r() - .5) * size * .9], b = P.length / 3;
    for (const [x, y, u, w] of [[-1, -1, 0, 0], [1, -1, 1, 0], [1, 1, 1, 1], [-1, 1, 0, 1]]) {
      v.set(x * size / 2, 0, y * size / 2).applyQuaternion(q); const p = [v.x + o[0], v.y * flat + o[1], v.z + o[2]]; P.push(...p); const n = [p[0] * .7, .55 + p[1] * .8, p[2] * .7], l = Math.hypot(...n); Nn.push(...n.map(c => c / l)); U.push(u, w); C.push(1, 1, 1); S.push(.85, 0, 1, 0);
    }
    I.push(b, b + 1, b + 2, b, b + 2, b + 3);
  }
  const g = new T.BufferGeometry(), set = (n, a, s) => g.setAttribute(n, new T.BufferAttribute(new Float32Array(a), s)); set('position', P, 3); set('normal', Nn, 3); set('uv', U, 2); set('color', C, 3); set('surf', S, 4); g.setIndex(I); g.computeBoundingSphere(); return g;
}

// ---------- the plan of the street ----------
const PAINT = ['#d8b06a', '#e4d6b2', '#b4c39d', '#d3a08c', '#c9c3b4', '#d9c391', '#a9b9bd', '#cfa267', '#e0cdb8'], BRICK = ['#93503a', '#a35f45', '#b98f5e', '#874838'], CONCRETE = ['#b9b4a8', '#c4bfb2', '#aeb0ab', '#c9bda6'], ROOF = ['#5b3a30', '#4d5c50', '#5a5f63', '#6e4335'], TRIM = '#efe8d8';

export function buildStreet(T, shared, cars) {
  const { K, far } = parts(T), r = dice(80), pick = a => a[r() * a.length | 0], bins = {}, tones = {}, tone = h => tones[h] || (tones[h] = linear(h));
  const V = new T.Vector3(), Q = new T.Quaternion(), Up = new T.Vector3(0, 1, 0), M = new T.Matrix4(), S3 = new T.Vector3(), P3 = new T.Vector3(), Q2 = new T.Quaternion();
  const parkedCars = [];
  let count = 0;
  // a copy of a part: place in street space, turn about the vertical, size, colour
  function set(kind, x, y, z, yaw = 0, sx = 1, sy = 1, sz = 1, col = null, counts = 1) {
    const k = Math.floor(x / CHUNK), c = Math.cos(yaw), s = Math.sin(yaw), b = (bins[kind] ??= {})[(k % N + N) % N] ??= { m: [], c: [] };
    b.m.push(c * sx, 0, -s * sx, 0, 0, sy, 0, 0, s * sz, 0, c * sz, 0, x - k * CHUNK, y, z, 1); if (col) b.c.push(...(typeof col === 'string' ? tone(col) : col)); else b.c.push(1, 1, 1); count += counts;
  }
  const shade = (hex, k) => tone(hex).map(v => v * k);
  const put = (kind, s, y, u, yaw = 0, ...rest) => set(kind, s, y, bend(s) + u, turn(s) + yaw, ...rest);
  const free = (s, half = CROSS.half + 1) => toCross(s) > half;

  // ----- houses -----
  // side: 1 right, -1 left; s = middle, w = width; the house stands on the line u
  function house(style, side, s, w, u, floors, back = 0) {
    const yaw = turn(s) + (side > 0 ? Math.PI : 0), cy = Math.cos(yaw), sy = Math.sin(yaw), X = s, Z = bend(s) + u;
    const on = (kind, x, y, z, sx = 1, ys = 1, sz = 1, col = null, extra = 0) => set(kind, X + x * cy + z * sy, y, Z - x * sy + z * cy, yaw + extra, sx, ys, sz, col);
    const wall = { old: 'plaster', brick: 'brick', panel: 'panel', glass: 'plaster', low: 'plaster' }[style], tint = pick(style === 'brick' ? BRICK : style === 'panel' ? CONCRETE : style === 'glass' ? ['#8f9498'] : PAINT), trim = style === 'brick' ? pick([TRIM, '#d9d2c2']) : style === 'panel' ? '#d6d2c8' : TRIM, deep = 13;
    const g = style === 'panel' ? .9 : 4.1, fh = style === 'old' ? 3.45 : style === 'glass' ? 3.3 : 3.0, n = Math.max(3, Math.round(w / (style === 'panel' ? 3.2 : 3.0))), bay = w / n, H = g + fh * floors, ww = style === 'panel' ? 2.1 : 1.5, wh = style === 'panel' ? 1.6 : 1.75, low = style === 'old' ? .85 : .82, rec = .24;
    on(wall, 0, 0, -rec - deep / 2, w - .02, H, deep, tint);
    if (style === 'glass') {
      on('stone', 0, 0, -rec / 2, w, .5, rec, '#77797b');
      for (let i = 0; i < n; i++) { const x = (i + .5) * bay - w / 2; on(i === (n >> 1) ? 'shopDoor' : 'shopWin', x, .3, -rec + .02, i === (n >> 1) ? 1.3 : bay / 2.55, 1.2, 1, '#3c4043'); for (let f = 0; f < floors; f++) { on('glassWall', x, g + f * fh, -.10, bay, fh / 3.1, 1); on('spandrel', x, g + f * fh - .35, -.05, bay, .75, 1, pick(['#39505c', '#3f5866', '#34474f'])); } }
      for (let i = 0; i <= n; i++) for (let f = 0; f < floors; f++) on('mullion', i * bay - w / 2, g + f * fh, .02, 1, fh, 1);
      for (let i = 0; i < n * 2; i++) on('parapet', (i + .5) * bay / 2 - w / 2, H, .1, bay / 2, 1.2, 1, '#6d7276');
      on('spandrel', 0, g - .5, .0, w, .5, 1, '#2f3a40');
      for (let i = 0; i < 4; i++) on('vent', (r() - .5) * w * .8, H, -3 - r() * 6);
    } else {
      // piers between the windows and strips of wall between the floors stand proud of the panes: the windows really are set back
      const base = style === 'old' ? 'stone' : wall, bt = style === 'old' ? shade(tint, .88) : tint, first = g + low;
      for (let i = 0; i <= n; i++) { const e = i === 0 || i === n, pw = e ? (bay - ww) / 2 : bay - ww, x = i * bay - w / 2 + (i === 0 ? pw / 2 : i === n ? -pw / 2 : 0); on(wall, x, g, -rec / 2, pw, H - g, rec, tint); }
      for (let f = 0; f <= floors; f++) { const y0 = f ? g + (f - 1) * fh + low + wh : g, y1 = f < floors ? g + f * fh + low : H; for (let i = 0; i < n; i++) on(wall, (i + .5) * bay - w / 2, y0, -rec / 2, ww + .01, y1 - y0, rec, tint); }
      const loggia = style === 'panel' ? new Set(Array.from({ length: n }, (_, i) => i).filter(i => i % 4 === 1 || i % 4 === 2)) : new Set(), balcony = style === 'old' ? i => (i === 1 || i === n - 2) : style === 'brick' ? i => i % 3 === 1 : () => false, win = { old: 'winOld', brick: 'winNew', panel: 'winWide', low: 'winNew' }[style];
      for (let f = 0; f < floors; f++) for (let i = 0; i < n; i++) {
        const x = (i + .5) * bay - w / 2, y = g + f * fh + low, out = balcony(i) && f > 0;
        if (loggia.has(i)) { on('loggia', x, y - low + .05, 0, bay / 2.72, 1, 1, pick(CONCRETE)); if (r() < .62) on('glazing', x, y - low + .05, 0, bay / 2.72, 1, 1); else if (r() < .4) on('washing', x, y - low, 0); }
        if (out) { on('balDoor', x, y - .36, -rec + .02); on('balcony', x, y - .78, 0, 1, 1, 1, trim); if (r() < .4) on('plants', x, y - .7, 0); if (r() < .15) on('washing', x, y - .5, -.05); }
        else on(r() < .16 && style !== 'panel' ? pick(['winNew', 'winDark']) : win, x, y, -rec + .02);
        if (style === 'old') { if (!out) on('ledge', x, y, 0, 1, 1, 1, trim); on('surround', x, y, 0, 1, 1, 1, trim); on(f === 1 ? 'pediment' : 'keystone', x, y, 0, 1, 1, 1, trim); } else if (!out && !loggia.has(i)) on('sill', x, y, 0, ww / 1.5, 1, 1, '#a9adaf');
        if (style === 'brick' && !out) on('keystone', x, y, -.06, 1, 1, 1, trim);
        if (!out && !loggia.has(i)) { const q = r(); if (q < .10) on('ac', x + bay / 2, y - .1, 0); else if (q < .15) on('dish', x + bay / 2, y + .2, 0); else if (q < .22) on('plants', x, y - .60, -.62); }
      }
      // ground floor
      if (style === 'panel') { on('stone', 0, 0, .02, w, .85, .1, '#8b877d'); for (let i = 0; i < n; i++) if (i % 4 === 0) { on('entry', (i + .5) * bay - w / 2, 0, .06, 1, 1, 1, '#b9b4a8'); on('wallLamp', (i + .5) * bay - w / 2 + .9, 2.4, .1); } }
      else {
        const shop = style === 'low' || r() < .8, tn = pick(['#2d3134', '#5a3a26', '#28483a', '#ddd9ce', '#6e1f22']), door = 1 + (r() * (n - 2) | 0), hall = shop ? -1 : n >> 1;
        for (let i = 0; i <= n; i++) { const e = i === 0 || i === n, pw = e ? .24 : .48; on(base, i * bay - w / 2 + (i === 0 ? .12 : i === n ? -.12 : 0), 0, .03 - rec / 2, pw, g, rec + .06, bt); }
        on(base, 0, 2.85, .03 - rec / 2, w, g - 2.85, rec + .06, bt);
        for (let i = 0; i < n; i++) {
          const x = (i + .5) * bay - w / 2;
          if (i === hall || shop && i === n - 1 && n > 5) { on(base, x, 0, .02 - rec / 2, bay - .46, 2.86, rec, bt); on('entry', x, 0, .04, 1, 1, 1, trim); on('plaque', x + 1.25, 2.5, .05); on('wallLamp', x - 1.25, 2.3, .05); }
          else if (shop) { if (i === door) { on('shopDoor', x, .02, -rec + .02, 1.0, 1, 1, tn); for (const q of [-1, 1]) on(base, x + q * (bay / 4 + .14), 0, .02 - rec / 2, bay / 2 - .75, 2.86, rec, bt); } else on('shopWin', x, .16, -rec + .02, (bay - .44) / 2.52, 1.06, 1, tn); }
          else { on(base, x, 0, .02 - rec / 2, bay - .46, 1.0, rec, bt); for (const q of [-1, 1]) on(base, x + q * (bay / 2 - .24 - (bay - .48 - ww) / 4), 1, .02 - rec / 2, (bay - .48 - ww) / 2, 1.86, rec, bt); on(win, x, 1.0, -rec + .02, 1, 1.06, 1); on('sill', x, 1.0, .02, 1, 1, 1, '#a9adaf'); }
        }
        if (shop) { const names = Math.max(1, Math.round(w / 13)); for (let k = 0; k < names; k++) { const x = (k + .5) * w / names - w / 2, id = r() * SHOPS.length | 0; on('sign', x, 3.42, .16, 1, 1, 1, [id, 0, 0]); for (const q of [-1.6, 1.6]) on('wallLamp', x + q, 3.95, .06); } const aw = pick(['#a5302c', '#2f6a4c', '#2c4f86', '#b8862c']); if (r() < .75) for (let i = 0; i < n; i++) if (i !== n - 1 && r() < .85) on('awning', (i + .5) * bay - w / 2, .02, .06, bay / 2.75, 1, 1, aw); }
      }
      // cornices, bands, pipes
      const m = Math.round(w), step = w / m;
      if (style !== 'panel') for (let k = 0; k < m; k++) { on('band', (k + .5) * step - w / 2, g - .1, .06, step, 1, 1, trim); on('cornice', (k + .5) * step - w / 2, H - .35, 0, step, 1, 1, trim); if (style === 'old' && floors > 4) on('band', (k + .5) * step - w / 2, g + fh * 2 + .1, 0, step, .9, .9, trim); }
      else for (let k = 0; k < m; k++) on('parapet', (k + .5) * step - w / 2, H, .02, step, 1, 1, tint);
      if (style === 'old') for (const i of [0, n]) on('pilaster', i * bay - w / 2 + (i ? -.25 : .25), g, 0, 1.1, H - g - .3, 1, trim);
      for (const x of w > 24 ? [-w / 2 + .3, 0, w / 2 - .3] : [-w / 2 + .3, w / 2 - .3]) { const px = x === 0 ? bay * (n % 2 ? .5 : 0) : x; for (let y = .45; y < H - .7; y += 3) on('pipe', px, y, .02, 1, Math.min(3, H - .7 - y), 1, '#8f9597'); on('pipeEnd', px, 0, .02); on('hopper', px, H - .9, .02); }
      // roof
      if (style === 'old' || style === 'brick' || style === 'low') { const rh = style === 'low' ? 1.8 : 3.1; on('roof', 0, H + .18, -deep / 2 + .1, w + .3, rh, deep + .9, pick(ROOF)); if (style !== 'low') for (let i = 0; i < n; i += 2) if (r() < .6) on('dormer', (i + .5) * bay - w / 2, H + .3, -1.5, 1, 1, 1, tint); for (let i = 0; i < w / 9; i++) on('chimney', (r() - .5) * w * .85, H + rh - 1.0, -deep / 2 + (r() - .5) * 4, 1, 1, 1, pick(BRICK)); }
      else for (let i = 0; i < w / 7; i++) on('vent', (r() - .5) * w * .85, H, -2 - r() * 8);
      for (let i = 0; i < w / 8; i++) on('antenna', (r() - .5) * w * .85, H + (style === 'panel' ? 0 : 1.6), -3 - r() * 3, 1, 1, 1, null, r() * 6);
    }
  }
  for (const side of [1, -1]) {
    const u = side > 0 ? EDGE.wall : EDGE.otherWall;
    for (let q = 0; q < LENGTH / CROSS.every; q++) {
      const a = CROSS.first + q * CROSS.every + CROSS.half + 1.5, b = a + CROSS.every - 2 * CROSS.half - 3; let s = a, last = '';
      while (s < b - .1) {
        let w = 17 + Math.round(r() * 7) * 3; if (b - s - w < 17) w = b - s; if (w > 41) w /= 2;
        let style; do style = pick(['old', 'old', 'old', 'brick', 'brick', 'panel', 'glass', 'low']); while (style === last || style === 'low' && w > 26); last = style;
        house(style, side, s + w / 2, w, u, style === 'low' ? 1 : style === 'panel' ? 8 + (r() * 2 | 0) : style === 'glass' ? 5 + (r() * 4 | 0) : style === 'old' ? 4 + (r() * 3 | 0) : 4 + (r() * 2 | 0)); s += w;
      }
      // the far end of the side street
      const c = CROSS.first + q * CROSS.every; house(pick(['old', 'brick', 'panel']), side, c, 40, u + side * 46, 6);
      for (let k = 0; k < 4; k++) for (const e of [-1, 1]) tree(c + e * 6.6, u + side * (6 + k * 9), .85);
      for (let k = 0; k < 7; k++) { if (r() < .8) parked(c - 4.2, u + side * (4 + k * 6), Math.PI / 2 * (r() < .5 ? 1 : -1)); }
    }
  }
  function parked(s, u, yaw = 0, solid = false) { const kind = cars.pick(r), c = cars.colour(kind, r); set('car-' + kind.name, s, 0, bend(s) + u, turn(s) + yaw, 1, 1, 1, c); if (solid) parkedCars.push({ s, u, l: kind.l, w: kind.w }); }

  // ----- trees -----
  function tree(s, u, size = 1, y = .15) {
    const x = s, z = bend(s) + u, k = size * (.88 + r() * .28), hue = [.86 + r() * .3, .92 + r() * .2, .8 + r() * .3]; set('trunk', x, y, z, r() * 6.28, k, k, k);
    for (let i = 0; i < 6; i++) { const a = i * 1.05 + r(), h = 2.5 + i * .38; tilt('branch', x, y + h * k, z, a, .75 + r() * .3, k * (1.15 - i * .08)); }
    const total = 25; for (let i = 0; i < total; i++) { // spread evenly over an egg-shaped crown
      const t = (i + .5) / total, up = 1 - 1.86 * t, a = i * 2.39996 + r() * .5, q = Math.sqrt(Math.max(0, 1 - up * up)), R = 1.55 * (up < 0 ? 1.05 : 1), px = Math.cos(a) * q * R, py = up * 1.95, pz = Math.sin(a) * q * R; crown(x + px * k, y + (5.15 + py) * k, z + pz * k, px, py * .8 + .35, pz, k * (.92 + r() * .3), hue);
    }
  }
  function free3(kind, x, y, z, q, k, col, counts = 1) { const c = Math.floor(x / CHUNK), b = (bins[kind] ??= {})[(c % N + N) % N] ??= { m: [], c: [] }; M.compose(P3.set(x - c * CHUNK, y, z), q, S3.setScalar(k)); b.m.push(...M.elements); b.c.push(...col); count += counts; }
  function crown(x, y, z, nx, ny, nz, k, col) { Q.setFromUnitVectors(Up, V.set(nx, ny, nz).normalize()).multiply(Q2.setFromAxisAngle(Up, r() * 6.28)); free3('leaves', x, y, z, Q, k, col); }
  function tilt(kind, x, y, z, a, lean, k) { Q.setFromUnitVectors(Up, V.set(Math.cos(a) * Math.sin(lean), Math.cos(lean), Math.sin(a) * Math.sin(lean))); free3(kind, x, y, z, Q, k, [1, 1, 1]); }
  for (let s = 6; s < LENGTH; s += 11) { if (free(s, 14)) { tree(s, 17.45, .95); put('grate', s, .155, 17.45); } if (free(s + 4, 14)) { tree(s + 4, -19.05, .95); put('grate', s + 4, .155, -19.05); } }
  for (let s = 12; s < LENGTH; s += 12.5) if (free(s, 15)) tree(s, -2.5, .82, .2);

  // ----- pavements: slab by slab -----
  const STONE = ['#a8a49a', '#b1ada3', '#9d9a92', '#aba698', '#b6b0a2'].map(tone), KERB = ['#b7b3a9', '#aaa79e', '#c0bcb1'].map(tone);
  for (let s = .5; s < LENGTH; s++) for (const [u0, n] of [[16.99, 5], [-23.5, 5]]) { if (!free(s, 8)) continue; for (let k = 0; k < n; k++) { if (r() < .012) continue; const c = pick(STONE), t = .92 + r() * .16; put('slab', s, .155 + (r() - .5) * .006, u0 + k * 1.0 + .5 - .0, 0, 1, 1, 1, c.map(v => v * t)); } }
  for (let s = .5; s < LENGTH; s++) { const c = pick(KERB); if (free(s, 8)) { put('kerb', s, 0, 16.49, 0, 1, 1, 1, c); put('kerb', s, 0, -18.09, Math.PI, 1, 1, 1, c); } if (free(s, 9)) { put('kerb', s, 0, -.09, Math.PI, 1, 1, 1, c); put('kerb', s, 0, -4.91, 0, 1, 1, 1, c); } }

  // ----- the middle strip: grass, bushes, flowers, lamps, fence -----
  for (let s = .2; s < LENGTH; s += .42) if (free(s, 10)) for (let k = 0; k < 2; k++) put('tuft', s + r() * .4, .19, -.45 - r() * 4.1, r() * 6.28, 1 + r() * .7, .8 + r() * .9, 1 + r() * .7);
  for (let s = .5; s < LENGTH; s += .78) if (free(s, 13)) for (const u of [-1.15, -3.85]) free3('bush', s, .48, bend(s) + u, Q.setFromAxisAngle(Up, r() * 6.28), .85 + r() * .3, [.62 + r() * .2, .80 + r() * .15, .60 + r() * .2]);
  const BLOOM = ['#d23f3f', '#e58a2c', '#e8d04a', '#b04a9c', '#f0ece2'].map(tone);
  for (let q = 0; q < 34; q++) { const s0 = q * 44 + 20; if (!free(s0, 16)) continue; const c = pick(BLOOM), c2 = pick(BLOOM); for (let k = 0; k < 40; k++) put('flower', s0 + (k % 10) * .34, .19, -2.05 - (k / 10 | 0) * .32 - r() * .06, r() * 6, 1, 1, 1, k % 3 ? c : c2); }
  for (let s = 5; s < LENGTH; s += 25) {
    if (!free(s, 6)) continue; put('lamp', s, .15, -2.5);
    if (free(s, 11) && r() < .6) for (const q of [-1, 1]) put('banner', s, 5.6, -2.5 + q * .62, Math.PI / 2, 1, 1, 1, [32 + (r() * 4 | 0), 1, 0]);
    for (const [u, w] of [[8.8, 13.5], [-13.3, 10.7]]) for (let k = 0; k < 4; k++) set('wire', s, 7.2, bend(s) + u + (k - 1.5) * w * 2 / 4.0 * .62, turn(s) + Math.PI / 2, w * .32, 1, 1);
    for (const u of [11.8, 12.4, -13.6, -14.2]) for (let k = 0; k < 5; k++) { const x = s + 2.5 + k * 5; put('wire', x, 6.9, u, 0, 5.02, 1, 1); }
  }
  for (let s = 1; s < LENGTH; s += 2) { if (free(s, 11)) put('fence', s, .15, -.42, 0, 1, 1, 1, '#2f4a3c'); }

  // ----- on the pavement -----
  for (const [side, uk, uw] of [[1, 16.4, 22.4], [-1, -18, -24]]) {
    const at = d => uk + side * d, face = side > 0 ? Math.PI : 0;       // d = metres from the kerb
    for (let s = 2; s < LENGTH; s += 2.2) if (free(s, 8) && toCross(s) < 22) put('bollard', s, .15, at(.35));
    for (let s = 8; s < LENGTH; s += 22) if (free(s, 12)) { put('lantern', s + 3.4, .15, at(.55)); if (r() < .8) put('bench', s + 5.6, .15, at(1.5), side > 0 ? 0 : Math.PI); put('bin', s + 7.1, .15, at(1.4), face); }
    for (let s = 15; s < LENGTH; s += 31) if (free(s, 12)) { const id = pick([0, 2, 4, 4, 3]); put('roadSign', s, .15, at(.3)); put('signSquare', s - (side > 0 ? .05 : -.05), 2.75, at(.3), side > 0 ? -Math.PI / 2 : Math.PI / 2, 1, 1, 1, [24 + id, 1, 0]); }
    for (let s = 33; s < LENGTH; s += 74) if (free(s, 12)) { put('advert', s, .15, at(.9), Math.PI / 2); put('poster', s, 1.68, at(.9), Math.PI / 2, 1, 1, 1, [32 + (r() * 4 | 0), 1, 0]); }
    for (let s = 58; s < LENGTH; s += 130) if (free(s, 16)) { put('stop', s, .15, at(1.7), side > 0 ? 0 : Math.PI); put('roadSign', s - side * 3.1, .15, at(.5)); put('signSquare', s - side * 3.15, 2.75, at(.5), side > 0 ? -Math.PI / 2 : Math.PI / 2, 1, 1, 1, [29, 1, 0]); }
    for (let s = 101; s < LENGTH; s += 170) if (free(s, 16)) { put('kiosk', s, .15, at(3.7), side > 0 ? 0 : Math.PI, 1, 1, 1, pick(['#2c6a56', '#8a2c2c', '#2b4c7e'])); put('sign', s, 2.60, at(3.7) - side * 1.17, side > 0 ? Math.PI : 0, .62, .42, 1, [pick([3, 4, 6]), 0, 0]); }
    for (let s = 47; s < LENGTH; s += 210) if (free(s)) put('post', s, .15, uw - side * .28, face);
    for (let s = 1; s < LENGTH; s += 13) if (free(s)) { put('drain', s, .005, uk - side * .34); if (r() < .6) put('hatch', s + 4, .165, at(2.4 + r() * 2)); }
    for (let s = 0; s < LENGTH; s += .34) if (free(s, 7)) { const d = r() < .7 ? -r() * .6 : r() * 2.6; put('litter', s + r(), d < 0 ? .002 : .168, uk + side * d, r() * 6.28, .8 + r() * .6, 1, .8 + r() * .6, pick(['#a98436', '#8c6a2c', '#7f8a3c', '#b58d3a'])); }
    for (const [d, dir] of [[-1.15, 1]]) for (let s = 4; s < LENGTH; s += 6.4) if (free(s, 13) && toCross(s) > 13 && r() < .74) parked(s + (r() - .5) * .6, uk + side * d, side > 0 ? 0 : Math.PI, side > 0);
  }
  for (let s = 9; s < LENGTH; s += 17) { put('manhole', s, .001, lane(r() * 4 | 0) + (r() - .5)); put('manhole', s + 7, .001, lane2(r() * 3 | 0) + (r() - .5)); }
  for (let q = 0; q < LENGTH / CROSS.every; q++) { const c = CROSS.first + q * CROSS.every; put('light', c + 11, .15, 16.75); put('light', c - 11, .15, -18.35, Math.PI); for (const [s, u, y] of [[c - 9, 16.8, -Math.PI / 2], [c + 9, -18.4, Math.PI / 2]]) { put('roadSign', s, .15, u); put('signSquare', s + Math.sign(y) * .05, 2.75, u, y, 1, 1, 1, [25, 1, 0]); } }

  // ----- people: the same company in every stretch, so that walking from one into the next goes unnoticed -----
  const people = [], CLOTH = ['#8d2f2f', '#2f4c7a', '#c9c2b2', '#3b3f3c', '#5f7a4a', '#c79a4a', '#e3e0d8', '#6a4b7a', '#1f2a33'];
  for (let k = 0; k < 15; k++) people.push([r() * CHUNK, k % 5 < 3 ? 18.6 + r() * 3.2 : -20.2 - r() * 3.1, r() < .5 ? 0 : Math.PI, .92 + r() * .14, tone(pick(CLOTH))]);
  for (let c = 0; c < N; c++) for (const [x, u, yaw, k, col] of people) { const b = (bins.person ??= {})[c] ??= { m: [], c: [] }, C = Math.cos(yaw); b.m.push(C * k, 0, 0, 0, 0, k, 0, 0, 0, 0, C * k, 0, x, .165, u, 1); b.c.push(...col); count++; }

  // ---------- from lists to things that can be drawn ----------
  const solid = stuff(T, shared), walkers = [], leafMat = stuff(T, shared, 'leaf', { map: leaves(T), alphaTest: .42, side: T.DoubleSide }), carMat = cars.material, picture = signs(T);
  leafMat.alphaToCoverage = true;
  const boards = new T.MeshStandardMaterial({ map: picture, roughness: .45 }); boards.customProgramCacheKey = () => 'boards';
  boards.onBeforeCompile = s => { s.vertexShader = s.vertexShader.replace('#include <uv_vertex>', `#include <uv_vertex>
      { float id = instanceColor.r; vec4 cell = instanceColor.g < .5 ? vec4(mod(id, 3.) * 341., floor(id / 3.) * 85., 341., 85.) : vec4(mod(id - 24., 8.) * 128., 768. + floor((id - 24.) / 8.) * 128., 128., 128.); vMapUv = vec2(cell.x + 2. + uv.x * (cell.z - 4.), 1024. - cell.y - cell.w + 2. + uv.y * (cell.w - 4.)) / 1024.; }`).replace('#include <color_vertex>', 'vColor = vec4(1.);'); };
  Object.assign(K, { leaves: spray(T, 8, 1.62, 5), bush: spray(T, 7, .82, 9, .85), sign: board(T, 3.9, .95, .05), signSquare: board(T, .72, .72, .012), banner: board(T, .82, 1.9, .012), poster: board(T, 1.2, 1.8, .09) });
  Object.assign(far, { leaves: 460, bush: 230, sign: 300, signSquare: 260, banner: 330, poster: 300 }); for (const k of cars.kinds) { K['car-' + k.name] = k.geometry; far['car-' + k.name] = 300; }
  const matOf = kind => kind === 'leaves' || kind === 'bush' ? leafMat : ['sign', 'signSquare', 'banner', 'poster'].includes(kind) ? boards : kind.startsWith('car-') ? carMat : solid;
  const NOCAST = new Set(['slab', 'manhole', 'drain', 'hatch', 'litter', 'tuft', 'flower', 'wire', 'person', 'plaque', 'grate', 'sill', 'winOld', 'winNew', 'winDark', 'winWide', 'kerb', 'glassWall', 'hopper', 'pipeEnd']);

  const group = new T.Group(), chunks = Array.from({ length: N }, () => { const g = new T.Group(); g.matrixAutoUpdate = true; group.add(g); return { g, items: [] }; });
  for (const kind in bins) for (const c in bins[kind]) {
    const b = bins[kind][c], n = b.m.length / 16; let mat = matOf(kind);
    if (kind === 'person') { mat = walkers[c] = stuff(T, { ...shared, chunkAt: { value: c * CHUNK } }, 'walk'); }
    const m = new T.InstancedMesh(K[kind], mat, n); m.instanceMatrix = new T.InstancedBufferAttribute(new Float32Array(b.m), 16); m.instanceColor = new T.InstancedBufferAttribute(new Float32Array(b.c), 3);
    m.castShadow = !NOCAST.has(kind); m.receiveShadow = true; m.computeBoundingSphere(); if (kind === 'person') m.boundingSphere.radius += 40; chunks[c].g.add(m); chunks[c].items.push({ m, far: far[kind] }); m.name = kind;
  }
  // the ground itself: road, pavement beds, lawn
  const road = roadStuff(T, shared);
  for (let c = 0; c < N; c++) {
    const P = [], I = [], seg = 10, us = [-18.05, -15.7, -5.2, .2, 14.1, 16.45]; for (let i = 0; i <= seg; i++) for (const u of us) { const x = i * CHUNK / seg; P.push(x, 0, bend(c * CHUNK + x) + u); }
    const U = []; for (let i = 0; i <= seg; i++) for (const u of us) U.push(c * CHUNK + i * CHUNK / seg, u); const w = us.length; for (let i = 0; i < seg; i++) for (let j = 0; j + 1 < w; j++) { const a = i * w + j; I.push(a, a + 1, a + w, a + 1, a + w + 1, a + w); }
    for (let q = 0; q < LENGTH / CROSS.every; q++) { const s = CROSS.first + q * CROSS.every; if (Math.floor(s / CHUNK) !== c) continue; for (const [u0, u1] of [[16.4, 72], [-74, -18]]) { const b = P.length / 3; for (const [x, u] of [[-7.5, u0], [7.5, u0], [7.5, u1], [-7.5, u1]]) { P.push(s + x - c * CHUNK, -.004, bend(s) + u); U.push(s + x, u); } I.push(b, b + 2, b + 1, b, b + 3, b + 2); } }
    const g = new T.BufferGeometry(); g.setAttribute('position', new T.BufferAttribute(new Float32Array(P), 3)); g.setAttribute('normal', new T.BufferAttribute(new Float32Array(P.map((_, i) => i % 3 === 1 ? 1 : 0)), 3)); g.setAttribute('plan', new T.BufferAttribute(new Float32Array(U), 2)); g.setIndex(I); g.computeBoundingSphere();
    const r1 = new T.Mesh(g, road); r1.receiveShadow = true; chunks[c].g.add(r1); chunks[c].items.push({ m: r1, far: 900 });
    const m = new Mold(); for (let i = 0; i < 50; i++) {
      const x0 = i, x1 = i + 1, s0 = c * CHUNK + x0, s1 = s0 + 1, strip = (u0, u1, y) => m.quad([x0, y, bend(s0) + u0], [x0, y, bend(s0) + u1], [x1, y, bend(s1) + u1], [x1, y, bend(s1) + u0], [x0, y - 1, bend(s0) + u0]);
      if (free(s0 + .5, 8)) { m.use('#a09c92', { rough: .93, pat: PAT.slab }); strip(16.4, 23, .15); strip(-24.6, -18, .15); } if (free(s0 + .5, 9)) { m.use('#5f7434', { rough: .97, pat: PAT.grass }); strip(-4.9, -.1, .185); }
    }
    const b = new T.Mesh(m.finish(T), solid); b.receiveShadow = true; chunks[c].g.add(b); chunks[c].items.push({ m: b, far: 900 });
  }

  // which stretches are drawn, and which small things in them
  function show(S, reach = 1, back = 45) {
    for (let c = 0; c < N; c++) {
      let x = c * CHUNK - S; if (x < -LENGTH / 2) x += LENGTH; if (x > LENGTH / 2) x -= LENGTH;
      const g = chunks[c].g, near = x > 0 ? x : x < -CHUNK ? -x - CHUNK : 0; g.position.x = x; g.visible = x > -CHUNK - back && x < 620;
      if (g.visible) for (const i of chunks[c].items) i.m.visible = near < i.far * reach;
    }
  }
  // everything at once, and the first stretches a second time behind the last ones: for the single picture of the shadows
  function all(on) {
    if (!on) { for (const g of all.extra || []) group.remove(g); all.extra = null; return; }
    all.extra = []; chunks.forEach((c, i) => { c.g.position.x = i * CHUNK; c.g.visible = true; for (const q of c.items) q.m.visible = true; });
    for (const [i, at] of [...Array(12).keys()].map(i => [i, LENGTH + i * CHUNK]).concat([[N - 1, -CHUNK], [N - 2, -2 * CHUNK]])) { const g = new T.Group(); g.position.x = at; for (const { m } of chunks[i].items) { if (!m.castShadow) continue; const k = new T.InstancedMesh(m.geometry, m.material, m.count); k.instanceMatrix = m.instanceMatrix; k.castShadow = true; g.add(k); } group.add(g); all.extra.push(g); }
  }
  return { group, count, show, all, parked: parkedCars, size: { from: -2 * CHUNK, to: LENGTH + 12 * CHUNK } };
}

// asphalt with its markings, worn tracks, patches and cracks
function roadStuff(T, shared) {
  const m = new T.MeshStandardMaterial({ roughness: .9 }); m.customProgramCacheKey = () => 'road';
  m.onBeforeCompile = s => {
    Object.assign(s.uniforms, shared);
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nattribute vec2 plan; varying vec2 vPlan;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvPlan = plan;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', `#include <common>
      varying vec2 vPlan; uniform sampler2D noiseMap; float shine, painted;
      float bar(float d, float half_, float w){ return smoothstep(half_ + w, half_ - w, abs(d)); }`)
      .replace('#include <color_fragment>', `#include <color_fragment>
      { vec2 p = vPlan; vec4 a = texture2D(noiseMap, p * .019), b = texture2D(noiseMap, p * .31), f = texture2D(noiseMap, p * 3.1); vec2 px = fwidth(p) * .75 + .004;
        float near = clamp(1.3 - max(px.x, px.y) * 12., 0., 1.), other = step(p.y, -5.), u = other > .5 ? -p.y - 5.5 : p.y - .5, lanes = other > .5 ? 3. : 4., inside_ = step(0., u) * step(u, lanes * 3.4), l = fract(u / 3.4) * 3.4;
        vec3 c = vec3(.105, .104, .102) * (.80 + .36 * a.r + .16 * (b.g - .5)); c *= 1. + near * .55 * (f.b - .5);
        float track = max(exp(-pow((l - .92) / .30, 2.)), exp(-pow((l - 2.48) / .30, 2.))) * inside_; c *= 1. - .13 * track; c *= 1. - .16 * exp(-pow((l - 1.7) / .22, 2.)) * inside_ * b.r;          // tyre tracks and the oily middle
        vec2 q = floor(p / vec2(11., 3.4)); float id = fract(sin(dot(q, vec2(12.9, 78.2))) * 43758.5), id2 = fract(id * 91.3); vec2 e = fract(p / vec2(11., 3.4)); float patch_ = step(id, .16) * step(.1 + .3 * id2, e.x) * step(e.x, .55 + .35 * id2) * step(.12, e.y) * step(e.y, .86); c *= 1. - .26 * patch_;
        float crack = abs(texture2D(noiseMap, p * .043 + b.rg * .012).g - .5); c *= 1. - .45 * smoothstep(.012, .002, crack) * step(.52, a.b) * near;
        // markings
        float d = mod(p.x - 190. + 187.5, 375.) - 187.5, ad = abs(d), k = 0.;
        for (int i = 1; i < 4; i++) k = max(k, float(float(i) < lanes) * bar(u - 3.4 * float(i), .06, px.y) * bar(mod(p.x, 7.5) - 1.25, 1.25, px.x));
        k *= step(16., ad); float solid_ = step(ad, 38.) * step(16., ad); for (int i = 1; i < 4; i++) k = max(k, float(float(i) < lanes) * bar(u - 3.4 * float(i), .06, px.y) * solid_);
        k = max(k, bar(u + .12, .06, px.y) * step(9., ad)); k = max(k, bar(u - lanes * 3.4, .05, px.y) * bar(mod(p.x, 2.) - .5, .5, px.x) * step(13., ad));
        float zebra = step(abs(ad - 11.), 2.) * bar(mod(p.y, 1.1) - .55, .28, px.y); k = max(k, zebra * step(-18., p.y) * step(p.y, 16.4)); k = max(k, inside_ * bar((other > .5 ? d : -d) - 14.6, .2, px.x));
        k *= smoothstep(.10, .42, b.a + .55 * a.g - .12 * track) * .86; k *= step(-18.1, p.y) * step(p.y, 16.5); c = mix(c, vec3(.62, .61, .58), k); painted = k;
        float gutter = min(abs(p.y - 16.4), abs(p.y + 18.)); c *= mix(.72, 1., smoothstep(0., .8, gutter)); shine = .80 + .16 * a.g - .10 * track - .14 * k; diffuseColor.rgb = c; }`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = shine;');
  };
  return m;
}
