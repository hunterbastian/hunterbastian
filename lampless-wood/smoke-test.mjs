// Plays the whole game headlessly through the real riding code: follows the roads,
// lights all five lamps, falls once on purpose, and reads the last page.
// Needs Playwright with Chromium. Set THREE_JS to a local three.min.js to run offline.
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { extname, join } from 'node:path';
const { chromium } = createRequire(import.meta.url)('playwright');

const root = new URL('.', import.meta.url).pathname, types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css' };
const server = createServer(async (q, r) => { try { const p = q.url.split('?')[0]; const b = await readFile(join(root, p === '/' ? 'index.html' : p.replaceAll('..', ''))); r.writeHead(200, { 'content-type': types[extname(p)] || 'text/html' }); r.end(b); } catch { r.writeHead(404); r.end(); } });
await new Promise(r => server.listen(0, r));
const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] }), page = await browser.newPage({ viewport: { width: 320, height: 200 } }), errors = [];
page.on('pageerror', e => errors.push(e.message)); page.on('console', m => { if (/Shader Error/.test(m.text())) errors.push(m.text().slice(0, 400)); });
if (process.env.THREE_JS) await page.route('**/three.min.js', async r => r.fulfill({ contentType: 'text/javascript', body: await readFile(process.env.THREE_JS) }));
await page.goto(`http://localhost:${server.address().port}/`); await page.evaluate(() => { window.HOLD = true; }); // stop the game's own loop
await page.waitForFunction(() => typeof G !== 'undefined' && G.ready, null, { timeout: 60000 });

const out = await page.evaluate(() => {
  const DT = 1 / 30, pages = [], o = { hits: 0, falls: 0, stuckAt: null }; let still = 0; act.start(); tick(DT); draw();
  for (let i = 0; i < 30 * 60 * 20; i++) {
    G.t += DT; if (G.mode === 'page') { pages.push($('pageTitle').textContent); if (pages.length === 6) break; turn(); if (pages.length === 2) G.oil = 0.01; continue; }
    if (G.near >= 0) tryKindle(); const g = goal(); keys.KeyW = g >= 0;
    if (g >= 0) { const D = G.routes[g]; let n = nearestNode(G.x, G.z); n = down(D, down(D, n)); const near = D[n] < 8, l = world.lampAt[g]; G.camYaw = Math.atan2((near ? l.x - 4 : NODES[n].x) - G.x, (near ? l.z : NODES[n].z) - G.z); G.look = 1; keys.ShiftLeft = G.danger > 0.3; if (wraiths.some(w => w.on && !w.dying && Math.hypot(w.x - G.x, w.z - G.z) < 9)) flare(); }
    const fell = G.falling; if (pages.length === 2 && !o.falls) { G.x += 60; G.oil = 0; } ride(DT); leadUnicorn(DT); G.flareCd -= DT; if (G.hurt === 1) o.hits++; G.hurt = 0; if (!fell && G.falling) o.falls++;
    still = g >= 0 && G.speed < 1.5 && G.kindling < 0 && !G.falling ? still + 1 : 0; if (still > 240) { o.stuckAt = [G.x, G.z]; break; } if (i % 8 === 0) world.stream(G.x, G.z, 3);
  }
  return { ...o, pages, lit: G.lit.length, dawn: G.dawn, minutes: +(G.t / 60).toFixed(1) };
});
await browser.close(); server.close(); console.log(out); if (errors.length) console.log(errors.join('\n'));
const ok = !errors.length && out.pages.length === 6 && out.pages[5] === 'Morning' && out.lit === 5 && out.falls === 1 && !out.stuckAt; console.log(ok ? 'PASS' : 'FAIL'); process.exit(ok ? 0 : 1);
