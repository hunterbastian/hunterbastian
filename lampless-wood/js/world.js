// The country itself: five regions, the roads between them, terrain, and what grows where.
const EDGE = 540, WATER = 0, CELL_SIZE = 32;
const REGIONS = [
  { id: 'red', name: 'The Red Hollow', x: 0, z: -20, lamp: [34, -112], ground: 0x4c5430, moss: 0x66743a, fogA: 0x121a16, fogB: 0x7d9582, cap: [0xc8322c, 0xa92424, 0xd9513a], leaf: [0x5c6b3c, 0x6d7344, 0x4d5c3a], bush: 0xc02a2e, grass: 0x77804a, stone: 0xb4bba6, mote: 0xc9c79a, fall: -0.25, light: 0xdfe8cf, sky: 0x8fa796, tree: 0.75, dead: 0.1, caps: 1.5, rock: 1, fern: 1, fog: 0.0092 },
  { id: 'fen', name: 'The Drowned Fen', x: -345, z: 45, lamp: [-338, 40], ground: 0x3f4c42, moss: 0x55705c, fogA: 0x0f1b1f, fogB: 0x7fa6a8, cap: [0xb9d8d2, 0x8fc0c4, 0xd6e2cf], leaf: [0x4e6b5c, 0x5d7a6a, 0x466054], bush: 0x6d8f86, grass: 0x6d8a74, stone: 0x9db3ae, mote: 0x7fd8d0, fall: 0.18, light: 0xcfe6e6, sky: 0x86aab0, tree: 0.6, dead: 0.4, caps: 0.55, rock: 0.45, fern: 0.7, fog: 0.0125 },
  { id: 'bone', name: 'The Bone Barrow', x: 40, z: -370, lamp: [52, -372], ground: 0x77705e, moss: 0x857f68, fogA: 0x1a1a1c, fogB: 0xa8a596, cap: [0xd8cbb0, 0xb3a387, 0x8f7f6c], leaf: [0x7a7460, 0x857d64, 0x6b6654], bush: 0x7d6a5a, grass: 0x9c9272, stone: 0xd2cab4, mote: 0xb9b5a8, fall: -0.7, light: 0xece6d6, sky: 0xaaa89c, tree: 0.05, dead: 0.55, caps: 0.3, rock: 1.5, fern: 0.15, fog: 0.0088 },
  { id: 'gild', name: 'The Gilded Thicket', x: 350, z: -40, lamp: [345, -46], ground: 0x6c5a2c, moss: 0x877335, fogA: 0x1f190e, fogB: 0xc79f58, cap: [0xd98f2a, 0xc26a22, 0xe0b04a], leaf: [0xd09a34, 0xb87a28, 0xddb452], bush: 0xc98a2c, grass: 0xb0923f, stone: 0xc2b48e, mote: 0xffcf6a, fall: -0.35, light: 0xffe6b0, sky: 0xc4a468, tree: 1, dead: 0.03, caps: 0.4, rock: 0.7, fern: 0.8, fog: 0.0098 },
  { id: 'thorn', name: 'The Thorn March', x: -20, z: 360, lamp: [-26, 352], ground: 0x40363a, moss: 0x51444a, fogA: 0x1b1115, fogB: 0xa8626a, cap: [0x5d2a3a, 0x7a2f3c, 0x43283a], leaf: [0x4a3038, 0x5c343c, 0x3e3036], bush: 0x8a2836, grass: 0x6f5a58, stone: 0x9a8e92, mote: 0xff6a48, fall: 0.5, light: 0xf0d0cc, sky: 0xa0747c, tree: 0.12, dead: 0.85, caps: 0.35, rock: 0.9, fern: 0.2, fog: 0.0102 }
];
for (const r of REGIONS) for (const k of ['ground', 'moss', 'fogA', 'fogB', 'leaf', 'cap', 'bush', 'grass', 'stone', 'mote', 'light', 'sky']) r[k] = Array.isArray(r[k]) ? r[k].map(rgb) : rgb(r[k]);

function weights(x, z) {
  const wx = x + noise2(x / 90, z / 90) * 55, wz = z + noise2(x / 90 + 40, z / 90) * 55, w = []; let s = 0;
  for (const r of REGIONS) { const d = (wx - r.x) ** 2 + (wz - r.z) ** 2, e = Math.exp(-d / 13000); w.push(e + 1e-9); s += e + 1e-9; }
  let q = 0; for (let i = 0; i < 5; i++) { w[i] = (w[i] / s) ** 2; q += w[i]; } return w.map(v => v / q);
}
const blend = (w, key) => { const o = [0, 0, 0]; for (let i = 0; i < 5; i++) for (let k = 0; k < 3; k++) o[k] += REGIONS[i][key][k] * w[i]; return o; };
const mixN = (w, key) => w.reduce((s, v, i) => s + v * REGIONS[i][key], 0);

// ---- Roads: a graph of sampled points, used for terrain, the map and the unicorn's route finding.
const ROADS = [], NODES = [];
const roadGrid = { n: 600, cell: 2, d: new Float32Array(360000).fill(60) };
(() => {
  const junction = {};
  const at = (name, x, z) => junction[name] ??= (NODES.push({ x, z, adj: [] }), NODES.length - 1);
  const L = Object.fromEntries(REGIONS.map(r => [r.id, [r.lamp[0], r.lamp[1]]])), P = { hub: [0, 20], start: [-4, 78], ...L };
  const road = (a, b, wob, seed) => {
    const A = P[a], B = P[b], dx = B[0] - A[0], dz = B[1] - A[1], len = Math.hypot(dx, dz), n = Math.ceil(len / 3), pts = []; let prev = at(a, ...A);
    for (let i = 0; i <= n; i++) {
      const t = i / n, w = Math.sin(t * Math.PI) ** 0.7 * (wob * Math.sin(t * Math.PI * 1.5 + seed) + 17 * noise2(t * len / 55, seed * 9.1) + 5 * noise2(t * len / 17, seed * 3.3));
      const x = A[0] + dx * t - dz / len * w, z = A[1] + dz * t + dx / len * w; pts.push([x, z]);
      const id = i === n ? at(b, ...B) : i === 0 ? prev : (NODES.push({ x, z, adj: [] }), NODES.length - 1);
      if (id !== prev) { NODES[id].adj.push(prev); NODES[prev].adj.push(id); } prev = id;
    }
    ROADS.push(pts);
  };
  road('start', 'hub', 5, 1); road('hub', 'red', 14, 2); road('red', 'bone', 34, 3); road('hub', 'fen', 38, 4); road('hub', 'gild', -36, 5); road('start', 'thorn', 30, 6);
  road('fen', 'bone', -74, 7); road('bone', 'gild', -70, 8); road('gild', 'thorn', -80, 9); road('thorn', 'fen', -78, 10);
  const { n, cell, d } = roadGrid;
  for (const pts of ROADS) for (const [x, z] of pts) {
    const ci = x / cell + n / 2, cj = z / cell + n / 2;
    for (let j = Math.floor(cj) - 10; j <= cj + 11; j++) for (let i = Math.floor(ci) - 10; i <= ci + 11; i++) if (i >= 0 && j >= 0 && i < n && j < n) { const e = Math.hypot(i - ci, j - cj) * cell; if (e < d[j * n + i]) d[j * n + i] = e; }
  }
})();
function roadDist(x, z) {
  const { n, cell, d } = roadGrid, u = clamp(x / cell + n / 2, 0, n - 1.01), v = clamp(z / cell + n / 2, 0, n - 1.01), i = Math.floor(u), j = Math.floor(v), a = u - i, b = v - j, o = j * n + i;
  return lerp(lerp(d[o], d[o + 1], a), lerp(d[o + n], d[o + n + 1], a), b);
}
// Distance along the roads from every node to a lamp.
function routeTo(region) {
  const D = new Float32Array(NODES.length).fill(1e9), start = NODES.findIndex(p => p.x === region.lamp[0] && p.z === region.lamp[1]); D[start] = 0; const open = [start];
  while (open.length) { let b = 0; for (let i = 1; i < open.length; i++) if (D[open[i]] < D[open[b]]) b = i; const u = open.splice(b, 1)[0]; for (const v of NODES[u].adj) { const e = D[u] + Math.hypot(NODES[u].x - NODES[v].x, NODES[u].z - NODES[v].z); if (e < D[v] - 1e-3) { D[v] = e; open.push(v); } } }
  return D;
}
function nearestNode(x, z) { let b = 0, bd = 1e12; NODES.forEach((p, i) => { const d = (p.x - x) ** 2 + (p.z - z) ** 2; if (d < bd) { bd = d; b = i; } }); return b; }

// ---- Terrain
function rawHeight(x, z, w) {
  const pd = roadDist(x, z), bank = smooth(2.6, 15, pd), low = 7.5 + 6 * noise2(x / 150, z / 150);
  let h = Math.max(1, low + bank * (1.5 + 5 * fbm2(x / 44, z / 44, 3) + 1.1 * (1 - Math.abs(noise2(x / 12, z / 12)) * 2)) + 0.16 * noise2(x / 3.3, z / 3.3) * bank);
  const fen = smooth(0.3, 0.75, w[1]);
  if (fen > 0) h = lerp(h, lerp(0.6, -0.65 + 1.7 * noise2(x / 21, z / 21) + 0.5 * noise2(x / 6, z / 6), bank), fen);
  const r = Math.hypot(x, z); if (r > EDGE - 40) h += ((r - EDGE + 40) / 42) ** 2 * 15; return h;
}
const LAMP_Y = REGIONS.map(r => rawHeight(r.lamp[0], r.lamp[1], weights(...r.lamp)));
function heightW(x, z, w) {
  let h = rawHeight(x, z, w);
  for (let i = 0; i < 5; i++) { const d = Math.hypot(x - REGIONS[i].lamp[0], z - REGIONS[i].lamp[1]); if (d < 22) h = lerp(LAMP_Y[i], h, smooth(9, 22, d)); } return h;
}
const height = (x, z) => heightW(x, z, weights(x, z));

class World {
  constructor(scene, quality) {
    this.scene = scene; this.q = quality; this.view = quality ? 175 : 125; this.cells = new Map(); this.tiles = new Map(); this.queue = [];
    this.lampAt = REGIONS.map((r, i) => { const x = r.lamp[0] + 7, z = r.lamp[1] + 1; return { x, z, y: LAMP_Y[i], fx: x + 1.55, fy: LAMP_Y[i] + 5.35 }; });
    buildKinds(quality); this.mesh = {};
    for (const [n, k] of Object.entries(KINDS)) {
      this.mesh[n] = k.parts.map((p, i) => {
        const make = geo => { const m = new THREE.InstancedMesh(geo, p.mat, k.max); m.count = 0; m.frustumCulled = false; m.castShadow = !!p.shadow; m.receiveShadow = true; m.instanceMatrix.setUsage(THREE.DynamicDrawUsage); m.instanceColor = new THREE.InstancedBufferAttribute(new Float32Array(k.max * 3), 3).setUsage(THREE.DynamicDrawUsage); if (p.order) m.renderOrder = p.order; scene.add(m); return m; };
        const near = make(p.geo), far = p.far ? make(p.far) : i ? make(p.geo) : null; if (far) far.castShadow = false; return { near, far };
      });
    }
    this.groundMat = inkMaterial({ ground: true, world: true, rim: 0, gain: 0.5 }); this.water = makeWater(); this.water.position.y = WATER; scene.add(this.water);
    this.fr = new THREE.Frustum(); this.pm = new THREE.Matrix4(); this.last = { x: 1e9, z: 0, yaw: 9 }; this.setPieces();
  }

  setPieces() {
    const S = this.pieces = new Map(), red = REGIONS[0].cap;
    const put = (kind, x, z, s, ry, col = [1, 1, 1], r = 0, dy = 0, tilt = 0) => { const k = `${Math.floor(x / CELL_SIZE)},${Math.floor(z / CELL_SIZE)}`; if (!S.has(k)) S.set(k, []); S.get(k).push({ kind, x, z, s, ry, col, r, dy, tilt }); };
    const along = (road, i, side) => { const p = ROADS[road], a = p[Math.min(i, p.length - 2)], b = p[Math.min(i + 1, p.length - 1)], dx = b[0] - a[0], dz = b[1] - a[1], l = Math.hypot(dx, dz) || 1; return [a[0] - dz / l * side, a[1] + dx / l * side, Math.atan2(dx, dz)]; };
    // The first bend of the road, composed like a frontispiece. Negative side is the rider's left.
    const f = (kind, i, side, s, ry, col, r, dy, tilt) => { const [x, z] = along(0, i, -side); put(kind, x, z, s, ry, col, r, dy, tilt); };
    f('cap2', 6, -8.5, 1.55, 1, red[0], 0.8); f('cap1', 9, 6.8, 1.05, 2, red[2], 0.6); f('cap0', 12, 5.2, 0.66, 4, red[0], 0.4); f('oak2', 4, 11, 1.15, 0.6, [0.95, 0.9, 0.8], 2.1); f('oak0', 9, -14, 1.2, 2.2, [0.9, 0.9, 0.8], 2);
    f('rock0', 2, -6.8, 2.2, 0.4, REGIONS[0].stone, 2.1); f('rock1', 4, -5.6, 1.1, 2, REGIONS[0].stone, 1.1); f('rock2', 5, 6.2, 1.9, 1.2, REGIONS[0].stone, 1.8); f('cap0', 3, -3.4, 0.17, 1, red[0]); f('cap1', 3.0, 3.2, 0.22, 2, red[0]); f('cap2', 5, -3.6, 0.24, 3, red[2]); f('cap0', 7, 3.3, 0.2, 3, red[0]); f('cap1', 7, -4.2, 0.3, 5, red[0]); f('shrub', 11, -7, 1.7, 1, REGIONS[0].bush); f('shaft', 13, -2, 1, 0);
    REGIONS.forEach((R, i) => { const l = this.lampAt[i]; put('lamp', l.x, l.z, 1, 0, R.stone, 3.4, 0); for (let k = 0; k < 9; k++) { const a = k / 9 * TAU + 0.35, x = l.x + Math.cos(a) * 13.5, z = l.z + Math.sin(a) * 13.5; if (roadDist(x, z) > 3.6) put('menhir', x, z, 0.7 + (k * 37 % 5) * 0.09, a + 1.57, R.stone, 0.9); } });
    const [rx, rz] = REGIONS[0].lamp; put('cap2', rx + 20, rz - 11, 4.6, 0.4, red[0], 2.6, 0); put('cap0', rx - 15, rz - 13, 2.9, 2, red[1], 1.6); put('cap1', rx + 25, rz + 13, 2.6, 3, red[2], 1.5);
    const fen = REGIONS[1], stone = [0.95, 1, 0.98]; [[24, -20, 1.5, 0.6], [-22, -26, 2, 2.4], [-30, 20, 1.2, 4], [38, 24, 1.7, 5.2], [64, -36, 1.4, 1], [-14, 46, 1.6, 3.3]].forEach(([x, z, s, a]) => { if (roadDist(fen.lamp[0] + x, fen.lamp[1] + z) > 5) put('hand', fen.lamp[0] + x, fen.lamp[1] + z, s, a, stone, 1.7 * s, -0.8, 0.16); });
    const bo = REGIONS[2]; put('skull', bo.lamp[0] - 2, bo.lamp[1] - 25, 1.75, 0.1, bo.stone, 6.4, -0.9, -0.1); put('skull', bo.lamp[0] + 44, bo.lamp[1] + 36, 0.9, 2.2, bo.stone, 3.2, -0.6, 0.3); [[30, 8, 1.15, 0.5], [-34, 12, 1.4, 2.4], [-20, 52, 1, 1.4], [22, 66, 1.2, 0.2], [-58, -18, 1.3, 3]].forEach(([x, z, s, a]) => put('ribs', bo.lamp[0] + x, bo.lamp[1] + z, s, a, bo.stone));
    const gi = REGIONS[3]; for (let k = 0; k < 11; k++) { const a = k / 11 * TAU, x = gi.lamp[0] + 7 + Math.cos(a) * 20, z = gi.lamp[1] + Math.sin(a) * 20; if (roadDist(x, z) > 3.4) put(k % 3 ? 'col1' : 'col0', x, z, 1, a, gi.stone, 0.95); }
    // Arches stand over the roads into the Thicket and the March.
    for (const [road, t] of [[4, 0.62], [4, 0.84], [7, 0.8], [5, 0.7], [8, 0.35], [1, 0.72], [3, 0.55]]) { const i = Math.floor(ROADS[road].length * t), [x, z, a] = along(road, i, 0); put('arch', x, z, 1.12, a, blend(weights(x, z), 'stone')); for (const s of [-1, 1]) this.posts = [...(this.posts || []), { x: x + Math.cos(a) * 4.05 * s, z: z - Math.sin(a) * 4.05 * s, r: 0.95 }]; }
    const th = REGIONS[4]; put('castle', th.lamp[0] - 22, th.lamp[1] + 88, 1.05, Math.PI, [1, 1, 1], 0, 6); this.extra = new Map(); for (const p of this.posts) { const k = `${Math.floor(p.x / CELL_SIZE)},${Math.floor(p.z / CELL_SIZE)}`; this.extra.set(k, [...(this.extra.get(k) || []), p]); }
  }

  cell(cx, cz) {
    const key = `${cx},${cz}`; let c = this.cells.get(key); if (c) return c;
    const r = rng(hash2(cx, cz)), x0 = cx * CELL_SIZE, z0 = cz * CELL_SIZE, w0 = weights(x0 + 16, z0 + 16), items = [], solid = [...(this.extra.get(key) || [])], wisps = [];
    const put = (kind, x, z, s, ry, col, R = 0, dy = 0, tilt = 0, sy = 1) => { items.push({ kind, x, y: height(x, z) + dy, z, s, ry, col, tilt, sy }); if (R) solid.push({ x, z, r: R, h: s }); };
    const lampFar = (x, z) => Math.min(...this.lampAt.map(l => Math.hypot(x - l.x, z - l.z)));
    const clear = (x, z, R) => solid.every(s => Math.hypot(s.x - x, s.z - z) > s.r + R);
    const reg = () => { let q = r(); for (let i = 0; i < 5; i++) if ((q -= w0[i]) < 0) return REGIONS[i]; return REGIONS[0]; };
    const spot = () => [x0 + r() * CELL_SIZE, z0 + r() * CELL_SIZE], jit = (c, a = 0.16) => c.map(v => v * (1 + (r() - 0.5) * 2 * a));
    for (const p of this.pieces.get(key) || []) p.kind === 'shaft' ? items.push({ ...p, y: height(p.x, p.z) - 2, s: 5, sy: 7 }) : put(p.kind, p.x, p.z, p.s, p.ry, p.col, p.r, p.dy, p.tilt);
    const rim = smooth(EDGE - 70, EDGE - 10, Math.hypot(x0 + 16, z0 + 16)), out = Math.hypot(x0 + 16, z0 + 16) > EDGE + 110;
    if (!out) {
      for (let i = 0; i < 17; i++) { // trees, thickest just back from the road so they frame it
        const [x, z] = spot(), R = reg(), pd = roadDist(x, z), q = r(); if (pd < 5.4 || lampFar(x, z) < 19) continue; const near = 0.35 + 0.35 * smooth(20, 7, pd) + rim * 0.5;
        if (q < R.tree * near) { const s = r.range(0.8, 1.35); if (clear(x, z, 2.4 * s)) put(r.pick(['oak0', 'oak1', 'oak2']), x, z, s, r() * TAU, jit(mix3(r.pick(R.leaf), [0.8, 0.75, 0.62], 0.12), 0.2), 1.45 * s, -0.1, r.range(-0.05, 0.05)); }
        else if (q < (R.tree + R.dead) * near) { const s = r.range(0.75, 1.4); if (clear(x, z, 2 * s)) put(r.pick(['dead0', 'dead1']), x, z, s, r() * TAU, jit(R.stone), 1.1 * s, -0.1, r.range(-0.1, 0.1)); }
      }
      for (let i = 0; i < 7; i++) { // giant caps
        const [x, z] = spot(), R = reg(), pd = roadDist(x, z), s = 0.55 + r() ** 2.2 * 1.9; if (r() > R.caps * 0.36 || pd < 2.6 + s * 1.9 || lampFar(x, z) < 15 || !clear(x, z, 0.9 * s)) continue; const y = height(x, z); if (y < -0.4) continue; put('cap' + Math.floor(r() * 3), x, z, s, r() * TAU, jit(r.pick(R.cap)), 0.5 * s, 0, r.range(-0.12, 0.12));
      }
      for (let i = 0; i < 8; i++) { // little caps in rings and rows
        const [x, z] = spot(), R = reg(); if (r() > R.caps * 0.55 + 0.1) continue; const n = 2 + Math.floor(r() * 5), c = r.pick(R.cap);
        for (let j = 0; j < n; j++) { const a = r() * TAU, d = r.range(0.4, 2.4), px = x + Math.cos(a) * d, pz = z + Math.sin(a) * d, s = 0.07 + r() ** 2 * 0.28; if (roadDist(px, pz) > 1.9 + s && lampFar(px, pz) > 4.6 && height(px, pz) > 0.1) put('mini' + Math.floor(r() * 3), px, pz, s, r() * TAU, jit(c), 0, 0, r.range(-0.2, 0.2), r.range(0.7, 1.2)); }
      }
      for (let i = 0; i < 10; i++) { const [x, z] = spot(), R = reg(), s = 0.3 + r() ** 2.4 * 3.6 * (1 + rim); if (r() > R.rock * 0.5 + rim || roadDist(x, z) < 2.3 + s * 1.15 || lampFar(x, z) < 7 + s) continue; put(s < 0.75 ? 'pebble' : 'rock' + Math.floor(r() * 3), x, z, s, r() * TAU, jit(R.stone, 0.1), s > 0.7 ? s * 0.95 : 0, -s * 0.15, r.range(-0.25, 0.25), r.range(0.8, 1.4)); }
      for (let i = 0; i < 24; i++) { const [x, z] = spot(), R = reg(); if (r() > R.fern * 0.75 || roadDist(x, z) < 2.1 || height(x, z) < 0.12) continue; put('fern', x, z, r.range(0.6, 1.4), r() * TAU, jit(mix3(R.grass, R.leaf[0], 0.6), 0.25)); }
      for (let i = 0; i < 4; i++) { const [x, z] = spot(), R = reg(); if (r() > 0.45 || roadDist(x, z) < 3 || height(x, z) < 0.2) continue; put('shrub', x, z, r.range(0.7, 1.6), r() * TAU, jit(R.bush)); }
      for (let i = 0; i < 9; i++) { const [x, z] = spot(); if (r() > w0[4] * 0.8 || roadDist(x, z) < 4.6 || lampFar(x, z) < 15) continue; const s = r.range(0.7, 1.7); put('bramble', x, z, s, r() * TAU, jit([1, 0.9, 0.9]), 0.9 * s); }
      for (let i = 0; i < (this.q ? 230 : 130); i++) { const [x, z] = spot(), R = reg(), pd = roadDist(x, z); if (pd < 1.5 + r() * 1.4) continue; const y = height(x, z); if (y < 0.05) continue; items.push({ kind: 'grass', x, y, z, s: r.range(0.75, 1.7), ry: r() * TAU, col: jit(R.grass, 0.25), tilt: 0, sy: r.range(0.7, 1.4) }); }
      if (r() < 0.05 + w0[3] * 0.8 + w0[0] * 0.34) { const [x, z] = spot(); items.push({ kind: 'shaft', x, y: height(x, z) - 2, z, s: r.range(3, 7), sy: r.range(5, 8), ry: 0, col: [1, 1, 1], tilt: 0 }); }
      if (r() < 0.62) { let [x, z] = spot(); const d = roadDist(x, z); if (d < 34) { const y = height(x, z); if (y > -0.3) wisps.push({ x, z, y: Math.max(y, 0) + 1.5, id: key, seed: r() * 9 }); } }
    }
    const by = {}; for (const it of items) (by[it.kind] ||= []).push(it);
    const M = new THREE.Matrix4(), E = new THREE.Euler(), Q = new THREE.Quaternion(), S = V3(), P = V3(), batches = {};
    for (const [k, list] of Object.entries(by)) { const m = new Float32Array(list.length * 16), cl = new Float32Array(list.length * 3); list.forEach((it, i) => { E.set(it.tilt, it.ry, it.tilt * 0.7, 'YXZ'); M.compose(P.set(it.x, it.y, it.z), Q.setFromEuler(E), k === 'shaft' ? S.set(it.s, it.s * it.sy, 1) : S.set(it.s, it.s * it.sy, it.s)); M.toArray(m, i * 16); cl.set(it.col, i * 3); }); batches[k] = { m, c: cl, n: list.length }; }
    c = { key, x: x0 + 16, z: z0 + 16, y: height(x0 + 16, z0 + 16), batches, solid, wisps, big: !!by.castle }; this.cells.set(key, c); return c;
  }

  tile(tx, tz) {
    const T = 40, N = this.q ? 26 : 20, g = new THREE.BufferGeometry(), n1 = N + 1, H = new Float32Array((n1 + 2) ** 2), W = [];
    const at = (i, j) => (j + 1) * (n1 + 2) + i + 1, st = T / N;
    for (let j = -1; j <= n1; j++) for (let i = -1; i <= n1; i++) { const x = tx * T + i * st, z = tz * T + j * st, w = weights(x, z); H[at(i, j)] = heightW(x, z, w); W[at(i, j)] = w; }
    const p = [], n = [], c = [], a = [], uv = [], ix = [];
    for (let j = 0; j < n1; j++) for (let i = 0; i < n1; i++) {
      const x = tx * T + i * st, z = tz * T + j * st, h = H[at(i, j)], w = W[at(i, j)]; p.push(x, h, z);
      const nx = H[at(i - 1, j)] - H[at(i + 1, j)], nz = H[at(i, j - 1)] - H[at(i, j + 1)], l = Math.hypot(nx, 2 * st, nz); n.push(nx / l, 2 * st / l, nz / l);
      const k = clamp(0.5 + noise2(x / 9, z / 9) * 0.9); let col = mix3(blend(w, 'ground'), blend(w, 'moss'), k); const steep = 1 - 2 * st / l; col = mix3(col, blend(w, 'stone'), clamp(steep * 2.6) * 0.45); if (h < 0.3) col = mul3(col, lerp(0.35, 1, clamp((h + 0.8) / 1.1)));
      c.push(...col); a.push(0, smooth(4.2, 1.2, roadDist(x, z))); uv.push(x, z);
      if (i < N && j < N) { const o = j * n1 + i; ix.push(o, o + n1, o + 1, o + 1, o + n1, o + n1 + 1); }
    }
    const F = (d, s) => new THREE.Float32BufferAttribute(d, s); g.setAttribute('position', F(p, 3)); g.setAttribute('normal', F(n, 3)); g.setAttribute('color', F(c, 3)); g.setAttribute('aux', F(a, 2)); g.setAttribute('uv', F(uv, 2)); g.setIndex(ix);
    const m = new THREE.Mesh(g, this.groundMat); m.receiveShadow = true; this.scene.add(m); return m;
  }

  // Bring in ground and cells round (x, z). budget is how many tiles may be built now.
  stream(x, z, budget = 1) {
    const T = 40, R = Math.ceil(this.view / T) , tx = Math.floor(x / T), tz = Math.floor(z / T), need = [];
    for (let j = -R; j <= R; j++) for (let i = -R; i <= R; i++) { const d = Math.hypot(i, j) * T; if (d > this.view + 25) continue; const k = `${tx + i},${tz + j}`; if (!this.tiles.has(k)) need.push([d, tx + i, tz + j, k]); }
    need.sort((a, b) => a[0] - b[0]); for (const [, i, j, k] of need.slice(0, budget)) this.tiles.set(k, this.tile(i, j));
    for (const [k, m] of this.tiles) if (Math.hypot(m.geometry.attributes.position.getX(0) + 20 - x, m.geometry.attributes.position.getZ(0) + 20 - z) > this.view + 110) { this.scene.remove(m); m.geometry.dispose(); this.tiles.delete(k); }
    const C = Math.ceil(this.view / CELL_SIZE), cx = Math.floor(x / CELL_SIZE), cz = Math.floor(z / CELL_SIZE), miss = []; this.active = [];
    for (let j = -C; j <= C; j++) for (let i = -C; i <= C; i++) { const d = Math.hypot(i, j) * CELL_SIZE; if (d > this.view) continue; const c = this.cells.get(`${cx + i},${cz + j}`); c ? this.active.push(c) : miss.push([d, cx + i, cz + j]); }
    miss.sort((a, b) => a[0] - b[0]); for (const [, i, j] of miss.slice(0, budget)) { this.active.push(this.cell(i, j)); this.last.x = 1e9; }
    const far = REGIONS[4], castle = this.cell(Math.floor((far.lamp[0] - 22) / CELL_SIZE), Math.floor((far.lamp[1] + 88) / CELL_SIZE)); this.castle = castle;
    if (this.cells.size > 700) for (const [k, c] of this.cells) if (Math.hypot(c.x - x, c.z - z) > this.view * 2 && c !== castle) this.cells.delete(k);
    return need.length + miss.length;
  }

  // Copy the instances the camera can see into the draw buffers.
  cull(cam, x, z) {
    const yaw = Math.atan2(cam.matrixWorld.elements[8], cam.matrixWorld.elements[10]), L = this.last; if (Math.hypot(x - L.x, z - L.z) < 2.5 && Math.abs(angDiff(yaw, L.yaw)) < 0.07) return; this.last = { x, z, yaw };
    this.fr.setFromProjectionMatrix(this.pm.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse)); const cnt = {}, sp = new THREE.Sphere();
    const push = (mesh, b, key) => { const n = cnt[key] || 0, m = Math.min(b.n, mesh.instanceMatrix.count - n); if (m <= 0) return; mesh.instanceMatrix.array.set(m === b.n ? b.m : b.m.subarray(0, m * 16), n * 16); mesh.instanceColor.array.set(m === b.n ? b.c : b.c.subarray(0, m * 3), n * 3); cnt[key] = n + m; };
    const list = this.active.map(c => [Math.hypot(c.x - x, c.z - z), c]).sort((a, b) => a[0] - b[0]);
    for (const [d, c] of list) {
      sp.center.set(c.x, c.y + 8, c.z); sp.radius = 40; const vis = this.fr.intersectsSphere(sp); if (!vis && d > 42) continue;
      for (const k in c.batches) { if (k === 'castle' || (k === 'grass' && d > U.uFade.value + 18) || (k === 'fern' && d > U.uFade.value + 18) || (d > 95 && k.startsWith('mini')) || (!vis && (k === 'grass' || k === 'fern' || k === 'shaft'))) continue; this.mesh[k].forEach((p, i) => { const f = p.far && d > (this.q ? 48 : 34); push(f ? p.far : p.near, c.batches[k], k + i + (f ? 'f' : '')); }); }
    }
    if (this.castle.batches.castle) push(this.mesh.castle[0].near, this.castle.batches.castle, 'castle0');
    for (const k in this.mesh) this.mesh[k].forEach((p, i) => { for (const [m, s] of [[p.near, ''], [p.far, 'f']]) if (m) { const n = cnt[k + i + s] || 0; m.count = n; m.visible = n > 0; for (const [a, w] of [[m.instanceMatrix, 16], [m.instanceColor, 3]]) { a.clearUpdateRanges(); a.addUpdateRange(0, n * w); if (n) a.needsUpdate = true; } } });
  }

  solids(x, z) { const cx = Math.floor(x / CELL_SIZE), cz = Math.floor(z / CELL_SIZE), o = []; for (let j = -1; j <= 1; j++) for (let i = -1; i <= 1; i++) { const c = this.cells.get(`${cx + i},${cz + j}`); if (c) o.push(...c.solid); } return o; }
}
