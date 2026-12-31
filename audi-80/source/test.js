// Checks of the page in a real browser: node test.js [group ...]
// Needs Playwright with Chromium. Without a graphics card one run takes about half a minute.
const { chromium } = require('playwright'), http = require('http'), fs = require('fs'), path = require('path');
const ROOT = process.env.ROOT || path.join(__dirname, '..');
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.glb': 'model/gltf-binary', '.png': 'image/png', '.woff2': 'font/woff2' };
const chosen = process.argv.slice(2);
let bad = 0, browser, address;
const ok = (name, good, note = '') => { console.log((good ? 'ok   ' : 'FAIL ') + name, note); if (!good) bad++; };

// a plain file server; with the header x-slow the car comes in small pieces
const server = http.createServer((q, r) => {
  let u = decodeURIComponent(q.url.split('?')[0]); if (u.endsWith('/')) u += 'index.html';
  fs.readFile(path.join(ROOT, u), (e, b) => {
    r.writeHead(e ? 404 : 200, { 'content-type': TYPES[path.extname(u)] || 'application/octet-stream' });
    if (e || !q.headers['x-slow'] || !u.endsWith('.glb')) return r.end(e ? '' : b);
    let i = 0; const step = Math.ceil(b.length / 40), t = setInterval(() => { if (i >= b.length || r.destroyed) { clearInterval(t); r.end(); } else r.write(b.subarray(i, i += step)); }, 150);
  });
});

async function open(options = {}, before) {
  const c = await browser.newContext({ viewport: { width: 360, height: 320 }, reducedMotion: 'reduce', ...options }), p = await c.newPage();
  p.errs = []; p.on('pageerror', e => p.errs.push(e.message));
  if (before) await before(p);
  await p.goto(address); return p;
}
const ready = p => p.waitForFunction('window.viewer', null, { timeout: 30000 });
const wait = (p, ms) => p.waitForTimeout(ms);
const pressed = async (p, id) => await p.getAttribute(id, 'aria-pressed') === 'true';
const clean = (p, group) => ok(`no page errors (${group})`, !p.errs.length, p.errs.join('|'));
const cam = p => p.evaluate(() => {
  const c = viewer.camera.position, t = viewer.orbit.target;
  return { c: c.toArray(), d: c.distanceTo(t), az: Math.atan2(c.x - t.x, c.z - t.z) * 57.2958, fov: viewer.camera.fov, outside: Math.max(Math.abs(c.x) - 2.245, Math.abs(c.z) - .93, c.y - 1.406) };
});
const turned = (a, b) => `${a.az.toFixed(0)} -> ${b.az.toFixed(0)}`;
async function drag(p, from, to) { await p.mouse.move(...from); await p.mouse.down(); await p.mouse.move(...to, { steps: 5 }); await p.mouse.up(); await wait(p, 900); }

const groups = {
  async mouse() {
    const p = await open(); await ready(p);
    const a = await cam(p); await drag(p, [180, 150], [255, 150]); const b = await cam(p);
    ok('drag turns the car', Math.abs(b.az - a.az) > 15, turned(a, b)); ok('drag keeps the distance', Math.abs(b.d - a.d) < .3);
    await p.mouse.move(112, 165); for (let i = 0; i < 25; i++) { await p.mouse.wheel(0, -240); await wait(p, 30); }
    await wait(p, 900); const near = await cam(p);
    ok('wheel zooms in', near.d < b.d * .7, `${b.d.toFixed(2)} -> ${near.d.toFixed(2)}`); ok('camera stays outside the body', near.outside > .2, near.outside.toFixed(2));
    for (let i = 0; i < 60; i++) await p.mouse.wheel(0, 400);
    await wait(p, 1200); const far = await cam(p); ok('zoom out is limited', far.d < 40 && far.d > near.d, far.d.toFixed(1));
    await drag(p, [180, 150], [180, -150]); const low = await cam(p); ok('camera stays above the floor', low.c[1] > .1, low.c[1].toFixed(2));
    clean(p, 'mouse');
  },
  async keys() {
    const p = await open(); await ready(p); await p.focus('#view');
    const a = await cam(p); await p.keyboard.press('ArrowRight'); await p.keyboard.press('ArrowRight'); await wait(p, 400);
    const b = await cam(p); ok('arrow keys turn', Math.abs(b.az - a.az) > 8, turned(a, b));
    await p.keyboard.press('+'); await p.keyboard.press('+'); await wait(p, 400); ok('plus zooms', (await cam(p)).d < b.d * .95);
    for (const v of ['front', 'side', 'rear', 'cabin', 'side']) {
      await p.click('#view-' + v); await wait(p, 700); const c = await cam(p);
      ok('view ' + v, await pressed(p, '#view-' + v), `az ${c.az.toFixed(0)} d ${c.d.toFixed(2)} fov ${c.fov.toFixed(0)}`);
    }
    await p.click('#lights'); ok('lights key', await pressed(p, '#lights')); await p.click('#paint-blue'); ok('paint key', await pressed(p, '#paint-blue'));
    await p.reload(); await ready(p); ok('paint is remembered', await pressed(p, '#paint-blue')); clean(p, 'keys');
  },
  async motion() {
    // the state is noted at the very moment the page is ready: a crawling machine may stop the turn a few frames later
    const p = await open({ reducedMotion: 'no-preference' }, p => p.addInitScript(() => {
      let v; Object.defineProperty(window, 'viewer', { get: () => v, set: x => { v = x; window.atStart = { spin: document.getElementById('spin').getAttribute('aria-pressed'), az: Math.atan2(x.camera.position.x, x.camera.position.z) * 57.2958 }; } });
    }));
    await ready(p); const a = await p.evaluate(() => window.atStart); ok('slow turn is on at start', a.spin === 'true');
    await wait(p, 2000); const b = await cam(p); ok('car turns by itself', Math.abs(b.az - a.az) > 1, `${a.az.toFixed(1)} -> ${b.az.toFixed(1)}`);
    await p.click('#view-rear'); await wait(p, 4500); const r = await cam(p); ok('animated move arrives', Math.abs(r.az - 74) < .2, r.az.toFixed(1)); ok('turn stops after a click', !await pressed(p, '#spin'));
    await p.click('#view-cabin'); await wait(p, 2500); const c = await cam(p); ok('cabin with fade', c.fov > 55 && await p.evaluate(() => document.getElementById('view').classList.contains('on')));
    await drag(p, [180, 150], [90, 150]); const e = await cam(p); ok('look round in the cabin', Math.abs(e.az - c.az) > 5 && Math.hypot(e.c[0] - c.c[0], e.c[2] - c.c[2]) < .35, turned(c, e));
    await p.click('#spin'); await wait(p, 1500); ok('turning leaves the cabin', (await cam(p)).d > 3); clean(p, 'motion');
  },
  async failures() {
    const text = p => p.textContent('#loadtext');
    let p = await open({}, p => p.route('**/audi-80.*', r => r.fulfill({ status: 404 }))); await wait(p, 3000);
    ok('missing model is explained', (await text(p)).includes('Не удалось загрузить машину') && await p.isVisible('#retry')); await p.context().close();
    p = await open({ extraHTTPHeaders: { 'x-slow': '1' } }, p => p.addInitScript(() => { const g = HTMLCanvasElement.prototype.getContext; HTMLCanvasElement.prototype.getContext = function (t, ...a) { return /webgl/.test(t) ? null : g.call(this, t, ...a); }; }));
    await wait(p, 4000); ok('no WebGL is explained', (await text(p)).includes('WebGL'), await text(p)); await p.context().close();
    p = await open({ extraHTTPHeaders: { 'x-slow': '1' } }); await wait(p, 2500); const half = await text(p); ok('progress is shown on a slow line', /Загружаю машину: \d,\d из \d,\d МБ/.test(half), half);
    await ready(p); ok('car appears after a slow load', await p.isHidden('#load')); await p.context().close();
    const glb = fs.readFileSync(path.join(ROOT, 'audi-80.glb')), rows = []; for (let i = 0; i < glb.length; i += 48 * 1024) rows.push(glb.subarray(i, i + 48 * 1024).toString('base64'));
    for (const [name, answer] of [['refused', { status: 403 }], ['replaced by a page', { contentType: 'text/html', body: '<!DOCTYPE html><p>no' }]]) {
      p = await open({}, async p => { await p.route('**/audi-80.glb', r => r.fulfill(answer)); await p.route('**/audi-80.json', r => r.fulfill({ contentType: 'application/json', body: JSON.stringify(rows) })); });
      await ready(p); ok(`glb ${name}: the car comes as text`, await p.evaluate(() => viewer.renderer.info.render.triangles > 2e5)); await p.context().close();
    }
  },
  async layout() {
    for (const width of [360, 400, 720]) {
      const p = await open({ viewport: { width, height: 740 } }); await ready(p); await p.click('summary');
      const s = await p.evaluate(() => [document.documentElement.scrollWidth <= innerWidth, [...document.querySelectorAll('button:not([hidden])')].filter(b => b.offsetParent).map(b => [b.id, b.getBoundingClientRect()]).filter(([, r]) => r.width < 44 || r.height < 44 || r.right > innerWidth + .5 || r.left < -.5).map(([id]) => id)]);
      ok('no sideways scroll at ' + width, s[0]); ok('keys are large enough at ' + width, !s[1].length, s[1].join());
      await p.click('summary'); await p.click('#view-cabin'); await wait(p, 600); ok('cabin keys fit at ' + width, await p.evaluate(() => [...document.querySelectorAll('#seats button')].every(b => { const r = b.getBoundingClientRect(); return r.width >= 44 && r.height >= 44 && r.right <= innerWidth && b.scrollWidth <= b.clientWidth; }))); clean(p, 'layout ' + width); await p.context().close();
    }
  },
  async cabin() {
    const p = await open({ viewport: { width: 400, height: 500 } }); await ready(p); await p.click('#view-cabin'); await wait(p, 700);
    ok('views of the cabin appear', await p.isVisible('#seats') && !await p.isVisible('#paints') && await p.locator('#seats button').count() === 5);
    for (const v of ['dials', 'console', 'seats', 'cabin']) {
      await p.click('#seat-' + v); await wait(p, 600); const c = await cam(p);
      ok('cabin view ' + v, await pressed(p, '#seat-' + v) && await pressed(p, '#view-cabin') && c.d < .2 && Math.abs(c.c[2]) < .6, `fov ${c.fov.toFixed(0)}`);
    }
    const a = await cam(p); await p.mouse.move(200, 200); for (let i = 0; i < 8; i++) { await p.mouse.wheel(0, -240); await wait(p, 40); } await wait(p, 900);
    const b = await cam(p); ok('wheel looks closer in the cabin', b.fov < a.fov * .7 && Math.hypot(...b.c.map((v, i) => v - a.c[i])) < .12, `${a.fov.toFixed(0)} -> ${b.fov.toFixed(0)}`);
    await p.click('#seat-top'); await wait(p, 700); const t = await cam(p); ok('view from above, open top', t.c[1] > 2 && t.fov < 76, t.d.toFixed(1));
    await drag(p, [200, 200], [260, 200]); const u = await cam(p); ok('open car can be turned', Math.abs(u.az - t.az) > 10 && await pressed(p, '#view-cabin') && await p.isVisible('#seats'), turned(t, u));
    await p.click('#view-side'); await wait(p, 700); ok('back outside', await p.isVisible('#paints') && !await p.isVisible('#seats') && (await cam(p)).c[1] < 2); clean(p, 'cabin');
  },
  async touch() {
    const p = await open({ viewport: { width: 360, height: 640 }, hasTouch: true, isMobile: true }); await ready(p);
    const cdp = await p.context().newCDPSession(p), touch = (type, ...q) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: q.map(([x, y], id) => ({ x, y, id })) });
    const pinch = async () => { await touch('touchStart', [170, 300], [190, 300]); for (let d = 20; d <= 150; d += 26) await touch('touchMove', [180 - d, 300], [180 + d, 300]); await touch('touchEnd'); };
    ok('no turning by itself on touch', !await pressed(p, '#spin')); ok('tip for fingers, in one line', (await p.textContent('#tip')).includes('пальцем') && (await p.locator('#tip').boundingBox()).height < 44);
    const a = await cam(p); await touch('touchStart', [120, 300]); for (let x = 130; x <= 230; x += 20) await touch('touchMove', [x, 300]); await touch('touchEnd'); await wait(p, 900);
    const b = await cam(p); ok('one finger turns', Math.abs(b.az - a.az) > 10, turned(a, b));
    await pinch(); await wait(p, 900); const z = await cam(p); ok('two fingers zoom in', z.d < b.d * .8, `${b.d.toFixed(2)} -> ${z.d.toFixed(2)}`);
    for (let i = 0; i < 3; i++) await pinch(); await wait(p, 900); const c = await cam(p); ok('pinch stops outside the body', c.outside > .2, c.outside.toFixed(2));
    ok('page did not zoom or scroll', await p.evaluate(() => visualViewport.scale === 1 && scrollX === 0 && scrollY === 0));
    await p.tap('#view-cabin'); await wait(p, 900); ok('cabin by tap', (await cam(p)).fov > 55); clean(p, 'touch');
  },
  async framing() {
    for (const [width, height] of [[390, 844], [844, 390], [720, 900], [1280, 800]]) {
      const p = await open({ viewport: { width, height } }); await ready(p);
      for (const v of ['start', 'front', 'side', 'rear']) {
        if (v !== 'start') await p.click('#view-' + v); await wait(p, 450);
        const b = await p.evaluate(() => {      // the car's outline on the screen
          const c = viewer.camera; c.updateMatrixWorld(); const q = viewer.hull.map(h => viewer.orbit.target.clone().fromArray(h).project(c)), xs = q.map(v => v.x), ys = q.map(v => v.y), panel = document.getElementById('panel').getBoundingClientRect().top;
          return { left: (1 + Math.min(...xs)) / 2 * innerWidth, right: (1 - Math.max(...xs)) / 2 * innerWidth, top: (1 - Math.max(...ys)) / 2 * innerHeight, keys: panel - (1 - Math.min(...ys)) / 2 * innerHeight };
        });
        ok(`${width}x${height} ${v}: car in the middle, above the keys`, Math.abs(b.left - b.right) < 3 && b.left > 4 && b.top > 0 && b.keys > -14, Object.entries(b).map(([k, n]) => `${k} ${n.toFixed(0)}`).join(', '));
      }
      clean(p, 'framing ' + width); await p.context().close();
    }
  },
  async drive() {
    const p = await open(); await ready(p); await wait(p, 800); const shot = () => p.evaluate(() => { viewer.renderer.render(viewer.scene, viewer.camera); const s = document.createElement('canvas'); s.width = 90; s.height = 80; const x = s.getContext('2d'); x.drawImage(document.getElementById('view'), 0, 0, 90, 80); return [...x.getImageData(0, 0, 90, 80).data]; });
    const before = await shot(); await p.click('#go'); await p.waitForFunction('viewer.driving', null, { timeout: 60000 });
    ok('the street has more than 50 000 details', await p.evaluate(() => viewer.drive.count) > 50000, await p.evaluate(() => viewer.drive.count)); ok('numbers of the drive are shown', await p.isVisible('#speed') && await p.isVisible('#score') && !await p.isVisible('#panel') && !await p.isVisible('#pedals'));
    const me = () => p.evaluate(() => ({ ...viewer.drive.me, over: viewer.drive.run.over, points: viewer.drive.run.points })), clear = () => p.evaluate(() => { for (const c of viewer.drive.traffic.list) c.s += 5000; });
    await clear(); const a = await me(); await p.keyboard.down('ArrowUp'); await wait(p, 2500); const b = await me(); ok('up arrow speeds up', b.v > a.v + 1 && b.s > a.s + 5, `${(a.v * 3.6).toFixed(0)} -> ${(b.v * 3.6).toFixed(0)} km/h`);
    await p.keyboard.down('ArrowRight'); await wait(p, 1200); await p.keyboard.up('ArrowRight'); const c = await me(); ok('right arrow steers to the right', c.u > b.u + .3, `${b.u.toFixed(1)} -> ${c.u.toFixed(1)}`);
    await p.keyboard.up('ArrowUp'); await p.keyboard.down('KeyS'); await wait(p, 2000); await p.keyboard.up('KeyS'); ok('S brakes', (await me()).v < c.v - 2);
    ok('kerb holds', await p.evaluate(() => { const d = viewer.drive; for (const c of d.traffic.list) c.s += 5000; d.input.left = 1; for (let i = 0; i < 400; i++) d.step(1 / 60); d.input.left = 0; return d.me.u > 1 && d.me.u < 1.4; }));
    // two slower cars, one on each side: between them, close by
    const r = await p.evaluate(() => { const d = viewer.drive, L = d.traffic.list.filter(c => c.dir > 0); d.restart(); d.run.news.length = 0; d.me.v = 25; L.length = 0; const own = d.traffic.list.filter(c => c.dir > 0); own.forEach((c, i) => { c.s = d.me.s + 5000 + i * 40; }); own.slice(0, 2).forEach((c, i) => { c.kind = own[0].kind.l < 5 ? own[0].kind : c.kind; Object.assign(c, { s: d.me.s + 14 + i * 12, u: d.me.u + (i ? -2.2 : 2.2) * (1.72 + c.kind.w) / 3.44, lane: 9, to: 9, v: 12, v0: 12, wait: 99, seen: true, near: 9 }); c.lane = c.to = i ? 0 : 2; }); const texts = []; for (let i = 0; i < 170; i++) { own.slice(0, 2).forEach((c, k) => { c.u = d.me.u + (k ? -1 : 1) * ((1.72 + c.kind.w) / 2 + .5); }); d.step(1 / 60); texts.push(...d.run.news.splice(0).map(n => n.text + n.points)); } return [texts, d.run.points, d.run.best]; });
    ok('passing close by and changing sides gives points', r[1] > 100 && r[0].some(t => t.startsWith('Впритирку')) && r[0].some(t => t.startsWith('Шашка')), r[0].join(', '));
    for (const name of ['Из салона', 'С капота', 'Сзади']) { await p.keyboard.press('KeyC'); await wait(p, 700); ok('camera: ' + name, await p.textContent('#tip') === name); }
    await p.evaluate(() => { const d = viewer.drive, c = d.traffic.list.find(c => c.dir > 0); d.me.v = 35; Object.assign(c, { s: d.me.s + 12, u: d.me.u, lane: 1, to: 1, v: 0, v0: .1 }); }); await p.waitForSelector('#result:not([hidden])', { timeout: 20000 });
    ok('a hard crash ends the ride', (await me()).over && await p.textContent('#r-points') === String(r[1]) && await p.evaluate(() => document.activeElement.id === 'again'), await p.innerText('#result dl')); await p.click('#again'); await wait(p, 500); const n = await me(); ok('once more', !n.over && n.points === 0 && await p.isHidden('#result') && (await p.textContent('#record')).includes(String(r[1])));
    await p.keyboard.press('Escape'); await wait(p, 1200); const after = await shot(); ok('Esc leads back to the car', await p.isVisible('#panel') && await p.isVisible('#paints') && !await p.isVisible('#drive') && !await p.evaluate(() => viewer.driving)); const off = before.reduce((s, v, i) => s + Math.abs(v - after[i]), 0) / before.length; ok('the studio looks as before', off < 1.5, off.toFixed(2));
    await p.click('#view-cabin'); await wait(p, 600); ok('cabin after the ride', (await cam(p)).fov > 55); await p.click('#go'); await wait(p, 2500); ok('second ride starts at once', await p.evaluate(() => viewer.driving)); clean(p, 'drive');
  },
  async pedals() {
    for (const [width, height] of [[360, 640], [740, 360]]) {
      const p = await open({ viewport: { width, height }, hasTouch: true, isMobile: true }); await ready(p); await p.tap('#go'); await p.waitForFunction('viewer.driving', null, { timeout: 60000 }); await wait(p, 300);
      const boxes = await p.evaluate(() => [...document.querySelectorAll('#pedals button, #tools button:not([hidden]), #speed, #score')].filter(b => b.offsetParent || getComputedStyle(b).position === 'fixed').filter(b => b.getClientRects().length).map(b => { const r = b.getBoundingClientRect(); return [b.id || b.dataset.do, r.left, r.top, r.right, r.bottom]; }));
      const over = boxes.flatMap((a, i) => boxes.slice(i + 1).filter(b => a[1] < b[3] - .5 && b[1] < a[3] - .5 && a[2] < b[4] - .5 && b[2] < a[4] - .5).map(b => a[0] + '/' + b[0])), out = boxes.filter(b => b[1] < 0 || b[2] < 0 || b[3] > width || b[4] > height).map(b => b[0]);
      ok(`pedals fit at ${width}x${height}`, boxes.length >= 10 && !over.length && !out.length, [...over, ...out].join());
      const cdp = await p.context().newCDPSession(p), mid = async id => { const b = await p.locator(`[data-do=${id}]`).boundingBox(); return { x: b.x + b.width / 2, y: b.y + b.height / 2 }; }, g = { ...await mid('gas'), id: 0 }, l = { ...await mid('left'), id: 1 };
      await p.evaluate(() => { for (const c of viewer.drive.traffic.list) c.s += 5000; }); const a = await p.evaluate(() => ({ ...viewer.drive.me })); await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [g] }); await wait(p, 1200); await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [g, l] }); await wait(p, 1500);
      const b = await p.evaluate(() => ({ ...viewer.drive.me, i: { ...viewer.drive.input } })); await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] }); await wait(p, 200); ok('gas and steering with two thumbs', b.v > a.v && b.u < a.u && b.i.gas && b.i.left && await p.evaluate(() => !viewer.drive.input.gas && !viewer.drive.input.left), `${(a.v * 3.6).toFixed(0)} -> ${(b.v * 3.6).toFixed(0)} km/h`);
      await p.evaluate(() => { const d = viewer.drive; d.run.over = true; d.me.v = 0; }); await p.waitForSelector('#result:not([hidden])'); const q = await p.locator('#result').boundingBox(); ok('result fits', q.x >= 0 && q.y >= 0 && q.x + q.width <= width && q.y + q.height <= height); await p.tap('#home'); await wait(p, 900); ok('back to the car by tap', await p.isVisible('#panel')); clean(p, 'pedals ' + width); await p.context().close();
    }
  },
  async cars() {      // two cars on one page
    let p = await open({ viewport: { width: 1100, height: 700 } }); await ready(p); const name = () => p.evaluate(() => [viewer.car.id, document.title, document.getElementById('line').textContent].join(' | ')), change = async id => { await p.click('#car-' + id); await p.waitForFunction(id => viewer.car.id === id && !document.body.classList.contains('changing'), id, { timeout: 30000 }); };
    ok('the Audi 80 comes first', (await name()).startsWith('80 | Audi 80'), await name());
    await p.click('#paint-green'); await p.click('#lights'); await p.click('#view-rear'); await wait(p, 500); await change('100');
    ok('the Audi 100 replaces it', (await name()).startsWith('100 | Audi 100') && await pressed(p, '#car-100') && !await pressed(p, '#car-80'), await name());
    ok('view, paint and lights stay', await pressed(p, '#view-rear') && await pressed(p, '#paint-green') && await pressed(p, '#lights'));
    const scene = () => p.evaluate(() => { let wood = 0, paint = '', cars = 0; viewer.scene.traverse(o => { if (o.name === 'wheelFR') cars++; if (o.isMesh && o.material.name === 'wood') wood++; if (o.isMesh && o.material.name === 'paint') paint = o.material.color.getHexString(); }); return { wood, paint, cars }; });
    const a = await scene(); ok('one car in the studio, in green', a.cars === 1 && a.wood > 0 && a.paint === '0f3a36', JSON.stringify(a));
    let loads = 0; p.on('request', r => { if (r.url().endsWith('.glb')) loads++; }); await p.click('#view-cabin'); await wait(p, 600); await p.click('#seat-top'); await wait(p, 600); await change('80'); const b = await scene(); await change('100');
    ok('going back and forth loads nothing again', loads === 0 && b.cars === 1 && b.wood === 0, `${loads} ${JSON.stringify(b)}`); ok('roof stays off', await pressed(p, '#seat-top')); await p.click('#seat-cabin'); await wait(p, 600); const e = await cam(p); ok('sitting in the Audi 100', Math.abs(e.c[1] - 1.137) < .06 && await pressed(p, '#seat-cabin'), e.c.map(v => v.toFixed(2)).join());
    for (const id of ['100', '80']) {
      if (id === '80') await change(id);
      await p.evaluate(() => viewer.ride()); await p.waitForFunction(() => viewer.driving, null, { timeout: 30000 }); await p.keyboard.down('ArrowUp'); await wait(p, 2500); await p.keyboard.up('ArrowUp');
      const r = await p.evaluate(() => { let n = 0; viewer.drive.scene.traverse(o => { if (o.name === 'wheelFR') n++; }); return { v: viewer.drive.me.v, l: viewer.drive.me.l, n }; }); ok('the Audi ' + id + ' drives', r.v > 5 && r.n === 1 && r.l === (id === '80' ? 4.48 : 4.79), JSON.stringify(r));
      await p.keyboard.press('Escape'); await p.waitForFunction(() => !viewer.driving); await wait(p, 300);
    }
    await change('100'); await p.reload(); await ready(p); ok('the car is remembered', (await name()).startsWith('100')); clean(p, 'cars'); await p.context().close();
    p = await open({}, p => p.route('**/audi-100.*', r => r.fulfill({ status: 404 }))); await ready(p); await p.click('#car-100'); await p.waitForFunction(() => /Audi 100/.test(document.getElementById('tip').textContent), null, { timeout: 30000 });
    ok('if the Audi 100 does not load, the Audi 80 stays', (await p.evaluate(() => viewer.car.id)) === '80' && await p.isHidden('#load') && !await p.evaluate(() => document.body.classList.contains('changing'))); await p.click('#view-side'); await wait(p, 500); ok('and still works', await pressed(p, '#view-side')); clean(p, 'cars, failure');
    const at = address; address += '#100'; p = await open(); address = at; await ready(p); ok('a link with #100 opens the Audi 100', (await p.evaluate(() => viewer.car.id)) === '100');
  },
  async slow() {      // three frames a second, as without a graphics card
    const p = await open({ reducedMotion: 'no-preference', deviceScaleFactor: 2 }, p => p.addInitScript(() => { window.requestAnimationFrame = f => setTimeout(() => f(performance.now()), 320); }));
    await ready(p); await wait(p, 4500); const r = await p.evaluate(() => viewer.ratio); ok('fewer pixels, and the turn stops', r <= .61 && !await pressed(p, '#spin'), 'ratio ' + r);
    await p.click('#view-side'); await wait(p, 3000); const c = await cam(p); ok('views still arrive', Math.abs(c.az) < .2, c.az.toFixed(1)); clean(p, 'slow');
  },
};

(async () => {
  await new Promise(r => server.listen(0, r)); address = `http://localhost:${server.address().port}/`;
  browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  await Promise.all((chosen.length ? chosen : Object.keys(groups)).map(async g => { try { await groups[g](); } catch (e) { ok(g + ' ran to the end', false, e.message.split('\n')[0]); } }));
  await browser.close(); server.close(); console.log(bad ? bad + ' FAILED' : 'all passed'); process.exit(bad ? 1 : 0);
})();
