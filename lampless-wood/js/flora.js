// Every plant, stone and ruin, modelled in code. KINDS[name] = { parts: [{ geo, far, mat, shadow }], max }
const V3 = (x, y, z) => new THREE.Vector3(x, y, z);
const BARK = rgb(0x6f6656), BARK_D = rgb(0x2f2a24), MOSS = rgb(0x5d6f3c), STONE = rgb(0x77796f), BONE = rgb(0xb9b09a), IRON = rgb(0x24262a);
const WHITE = [1, 1, 1];

function makeLeafTexture() {
  // Four stencils: a spray of leaves, a fern frond, hanging moss, a tattered veil.
  const c = document.createElement('canvas'); c.width = c.height = 512;
  const g = c.getContext('2d'), r = rng(9);
  const leaf = (x, y, len, w, a, tone) => {
    g.save(); g.translate(x, y); g.rotate(a); g.fillStyle = `rgb(${tone},${tone},${tone})`;
    g.beginPath(); g.moveTo(0, 0); g.quadraticCurveTo(w, -len * 0.45, 0, -len); g.quadraticCurveTo(-w, -len * 0.45, 0, 0); g.fill();
    g.strokeStyle = 'rgba(0,0,0,.45)'; g.lineWidth = 1.2; g.beginPath(); g.moveTo(0, 0); g.lineTo(0, -len); g.stroke(); g.restore();
  };
  for (let i = 0; i < 74; i++) { const a = r() * TAU, d = Math.sqrt(r()) * 84; leaf(128 + Math.cos(a) * d, 128 + Math.sin(a) * d, r.range(26, 44), r.range(9, 15), a + 1.57 + r.range(-0.8, 0.8), Math.floor(r.range(120, 255))); }
  for (let i = 0; i < 30; i++) { const t = i / 30, y = 250 - t * 236, l = 92 * Math.sin(Math.pow(1 - t, 0.7) * 2.7) + 8; for (const s of [-1, 1]) leaf(384, y, l, 9 * (1 - t * 0.5), s * (1.15 - t * 0.5), 150 + r() * 100); }
  for (let i = 0; i < 46; i++) { let x = r.range(24, 232), y = 256; const L = r.range(90, 236); g.strokeStyle = `rgb(${120 + r() * 120 | 0},${120 + r() * 120 | 0},120)`; g.lineWidth = r.range(2, 5); g.beginPath(); g.moveTo(x, y); while (y < 256 + L) { y += 12; x += r.range(-4, 4); g.lineTo(x, y); } g.stroke(); }
  const t = new THREE.CanvasTexture(c); t.anisotropy = 4;
  // Bleed colour into the clear areas so mipmaps do not darken the edges.
  const im = g.getImageData(0, 0, 512, 512); for (let i = 0; i < im.data.length; i += 4) if (!im.data[i + 3]) im.data[i] = im.data[i + 1] = im.data[i + 2] = 150;
  const d = new THREE.DataTexture(new Uint8Array(im.data.buffer), 512, 512, THREE.RGBAFormat);
  d.flipY = true; d.generateMipmaps = true; d.minFilter = THREE.LinearMipmapLinearFilter; d.magFilter = THREE.LinearFilter; d.anisotropy = 4; d.needsUpdate = true;
  // DataTexture ignores flipY for typed arrays in some drivers, so flip by hand.
  d.flipY = false; const src = new Uint8Array(im.data.buffer), out = new Uint8Array(src.length);
  for (let y = 0; y < 512; y++) out.set(src.subarray(y * 2048, y * 2048 + 2048), (511 - y) * 2048);
  d.image.data = out; return d;
}
const CELL = { leaf: [0, 0.5], fern: [0.5, 0.5], moss: [0, 0] };

// A bent card carrying one stencil. up and out are its axes.
function card(g, N, o, up, out, w, h, cell, col, sway, bend = 0, segs = 1, tint = 1) {
  const [cu, cv] = CELL[cell], s = g.n, n = V3().crossVectors(out, up).normalize();
  for (let j = 0; j <= segs; j++) for (let i = 0; i < 2; i++) {
    const t = j / segs, p = o.clone().addScaledVector(up, h * t).addScaledVector(out, (i - 0.5) * w); p.y -= bend * t * t * h;
    g.v(p.x, p.y, p.z, mul3(col, 0.75 + t * 0.35), cu + 0.01 + i * 0.48, cv + 0.01 + t * 0.48, sway * t + sway * 0.2, tint);
    N && N(p, n);
  }
  for (let j = 0; j < segs; j++) g.quad(s + j * 2, s + j * 2 + 1, s + j * 2 + 3, s + j * 2 + 2);
}

function makeTree(seed, o = {}) {
  const r = rng(seed), H = o.h || 21, R = o.r || 0.95, wood = new Geo(), far = new Geo(), leaves = new Geo(), nor = [];
  const lean = r.range(-1.6, 1.6), lean2 = r.range(-1.6, 1.6), ph = r() * TAU, K = 5 + Math.floor(r() * 3);
  const trunk = []; for (let i = 0; i <= 15; i++) { const t = i / 15, y = H * Math.pow(t, 1.25) - 0.7; trunk.push(V3(Math.sin(t * 3.2 + ph) * 0.9 * t + lean * t * t, y, Math.cos(t * 2.6 + ph) * 0.9 * t + lean2 * t * t)); }
  const rad = (t, th) => {
    const h = Math.pow(t, 1.25) * H, flare = Math.exp(-h / 1.15), tw = th * K + h * 0.32 + ph;
    return R * (1 - t * 0.78) * (1 + flare * (0.75 + 0.95 * Math.pow(0.5 + 0.5 * Math.cos(tw), 1.6)) + 0.13 * Math.cos(tw) + 0.06 * Math.cos(th * 11 - h * 0.7)) + 0.03;
  };
  const bark = (t, th) => { const h = Math.pow(t, 1.25) * H, k = 0.72 + 0.38 * Math.cos(th * K + h * 0.32 + ph) + 0.25 * noise2(th * 2, h * 0.7 + seed); return mix3(mix3(BARK_D, BARK, clamp(k)), MOSS, clamp((0.55 + noise2(th * 1.5 + seed, h * 0.4)) * Math.exp(-h / 4.5) * 1.1)); };
  wood.tube(trunk, rad, bark, { seg: 22, tint: 0.6, us: 1 }); far.tube(trunk.filter((_, i) => i % 2 === 0 || i === 15), rad, bark, { seg: 9, tint: 0.6 });
  for (let i = 0; i < 6; i++) {
    let a = i / 6 * TAU + r.range(-0.3, 0.3), x = Math.cos(a) * R, z = Math.sin(a) * R; const p = [V3(x * 0.7, 1.1, z * 0.7)], L = 6;
    for (let j = 1; j <= L; j++) { a += r.range(-0.45, 0.45); const s = r.range(0.45, 0.75) * R; x += Math.cos(a) * s; z += Math.sin(a) * s; p.push(V3(x, 0.55 * Math.exp(-j * 0.7) + 0.12 * Math.sin(j * 1.9) - (j / L) * 0.32, z)); }
    const c = new THREE.CatmullRomCurve3(p).getPoints(12);
    wood.tube(c, t => R * lerp(0.36, 0.06, Math.sqrt(t)), t => mix3(BARK, MOSS, 0.35 + 0.4 * noise2(t * 6, i)), { seg: 7, tint: 0.6 });
  }
  const tips = [];
  const limb = (o, dir, len, r0, depth) => {
    const p = [o.clone()], d = dir.clone(), n = [7, 6, 4][depth];
    for (let i = 0; i < n; i++) { d.x += r.range(-0.4, 0.4); d.z += r.range(-0.4, 0.4); d.y += r.range(-0.34, 0.3) - (depth ? 0.05 : 0); d.normalize(); p.push(p[i].clone().addScaledVector(d, len / n)); }
    wood.tube(p, t => r0 * (1 - t * 0.86) * (1 + 0.12 * Math.sin(t * 24)), t => mix3(BARK, BARK_D, 0.25 + t * 0.4), { seg: [8, 4, 3][depth], tint: 0.6, sway: t => t * 0.05 * (depth + 1) });
    if (!depth) far.tube(p.filter((_, i) => i % 2 === 0), t => r0 * (1 - t * 0.86), BARK_D, { seg: 4, tint: 0.6 });
    tips.push([p[n], depth], [p[n - 2], depth]);
    if (depth < 2) for (let i = 0; i < 2 + (depth ? 0 : 1); i++) { const q = p[2 + Math.floor(r() * (n - 2))]; limb(q, V3(r.range(-1, 1), r.range(-0.2, 0.7), r.range(-1, 1)).add(d).normalize(), len * 0.55, r0 * 0.42, depth + 1); }
  };
  const nl = o.limbs || 6;
  for (let i = 0; i < nl; i++) { const t = lerp(0.42, 0.98, i / (nl - 1)), a = i * 2.4 + ph, q = trunk[Math.round(t * 15)]; limb(q, V3(Math.cos(a), r.range(0.05, 0.6), Math.sin(a)).normalize(), lerp(7.5, 4, t) * (o.reach || 1), R * 0.36 * (1.2 - t * 0.5), 0); }
  if (!o.bare) {
    const push = c => (p, n) => { const q = p.clone().sub(c).multiplyScalar(0.5); q.y += 0.6; q.normalize(); nor.push(q.x, q.y, q.z); };
    for (const [p, d] of tips) if (p.y > 5) for (let i = 0; i < (o.dense || 4); i++) {
      const c = p.clone().add(V3(r.range(-1.3, 1.3), r.range(-0.6, 0.9), r.range(-1.3, 1.3))), a = r() * TAU, e = r.range(-0.5, 0.9), s = r.range(1.7, 3);
      card(leaves, push(p), c, V3(Math.cos(a) * Math.cos(e), Math.sin(e), Math.sin(a) * Math.cos(e)), V3(-Math.sin(a), r.range(-0.4, 0.4), Math.cos(a)), s, s, 'leaf', mul3(WHITE, r.range(0.55, 1.1)), 0.09);
    }
    for (let i = 0; i < tips.length; i += 3) { const [p] = tips[i]; if (p.y < 6) continue; const a = r() * TAU, L = r.range(2, 5); card(leaves, push(p), p.clone().add(V3(0, -L, 0)), V3(0, 1, 0), V3(Math.cos(a), 0, Math.sin(a)), r.range(0.8, 1.5), L, 'moss', mul3(rgb(0x8d9270), 0.8), -0.12, 0, 2, 0.35); }
  }
  return { wood: wood.build(), far: far.build(), leaves: leaves.n ? leaves.build(nor) : null, r: R * 1.5 };
}

// Parasol mushrooms: broad tented caps on leaning stems, gilled beneath.
function makeMushroom(seed, o = {}) {
  const r = rng(seed), near = new Geo(), far = new Geo(), mini = new Geo(), H = 5, lean = o.lean ?? r.range(0.2, 0.9), la = r() * TAU, CR = o.cap || 3.3, dome = o.dome || 1;
  const stem = []; for (let i = 0; i <= 9; i++) { const t = i / 9; stem.push(V3(Math.cos(la) * lean * t * t + Math.sin(t * 4 + seed) * 0.13, t * H - 0.3, Math.sin(la) * lean * t * t)); }
  const top = stem[9], sc = rgb(0xa99a84), sr = t => 0.23 + 0.3 * Math.pow(1 - t, 3.2) + 0.1 * Math.pow(t, 6);
  const scol = (t, th) => mix3(mul3(sc, 0.6 + 0.5 * noise2(th * 3, t * 9 + seed) + 0.15 * t), rgb(0x5a2a22), 0.35 + 0.3 * Math.sin(t * 9 + seed));
  const wob = r() * TAU;
  const warp = (th, t) => ({ r: 1 + t * (0.07 * Math.sin(th * 3 + wob) + 0.045 * Math.sin(th * 7 + wob * 2) + 0.02 * Math.sin(th * 19)), y: t * t * (0.26 * Math.sin(th * 2 + wob) - 0.13 * Math.sin(th * 5 + wob) - 0.05 * Math.abs(Math.sin(th * 10))) });
  const capP = [], gill = [];
  for (let i = 0; i <= 11; i++) { const t = i / 11; capP.push([CR * (t * 0.96 + 0.04 * Math.sin(t * 3.14)), dome * (1.32 * Math.exp(-t * t * 9) * 0.42 + 0.95 * (1 - Math.pow(t, 2.3)) - 0.16 * Math.pow(t, 7))]); }
  for (let i = 0; i <= 6; i++) { const t = i / 6; gill.push([lerp(CR, 0.2, t), lerp(capP[11][1], dome * 0.42, Math.pow(t, 0.65)) - 0.03]); }
  const topCol = (t, th) => { const k = 0.72 + 0.35 * noise2(Math.cos(th) * 3 + seed, Math.sin(th) * 3 + t * 5) + 0.12 * Math.cos(th * 24) * t; return mix3([k, k, k], [0.36, 0.3, 0.3], Math.pow(t, 6) * 0.7); };
  const gillCol = (t, th) => { const k = 0.34 + 0.24 * (Math.floor(th * 21) % 2); return [k * 1.15, k * 0.86, k * 0.8]; };
  for (const [g, S, sg] of [[near, 44, 12], [far, 18, 6], [mini, 11, 5]]) {
    g.tube(g === near ? stem : stem.filter((_, i) => i % 3 === 0), sr, scol, { seg: sg, tint: 0.35, us: 2 });
    const pos = { x: top.x, y: top.y - 0.35, z: top.z };
    g.lathe(g === near ? capP : g === far ? capP.filter((_, i) => i % 2 || i === 0) : [0, 3, 7, 11].map(i => capP[i]), S, topCol, { ...pos, warp, us: CR * 4, tint: 1 });
    // The underside follows the same wavering rim.
    g.lathe(g === near ? gill : g === far ? [gill[0], gill[3], gill[6]] : [gill[0], gill[6]], S, gillCol, { ...pos, warp: (th, t) => warp(th, 1 - t), us: CR * 9, tint: 0.85 });
  }
  if (o.ring !== false) near.lathe([[0.26, H * 0.72], [0.62, H * 0.64], [0.58, H * 0.61]], 14, () => mul3(sc, 0.7), { x: top.x * 0.5, z: top.z * 0.5, tint: 0.4, warp: (th, t) => ({ r: 1 + 0.12 * Math.sin(th * 5) * t, y: 0.09 * Math.sin(th * 4) * t }) });
  return { near: near.build(), far: far.build(), mini: mini.build() };
}

function makeRock(seed, flat = 0.75, moss = 1) {
  const build = det => {
    const b = new THREE.IcosahedronGeometry(1, det), P = b.attributes.position, g = new Geo(), map = new Map();
    const sx = 1 + noise2(seed, 1) * 0.5, sz = 1 - noise2(seed, 2) * 0.4;
    for (let i = 0; i < P.count; i++) {
      let x = P.getX(i), y = P.getY(i), z = P.getZ(i); const key = `${x.toFixed(4)},${y.toFixed(4)},${z.toFixed(4)}`;
      if (!map.has(key)) {
        const big = noise3(x * 1.1 + seed, y * 1.1, z * 1.1), rid = 1 - Math.abs(noise3(x * 2.3, y * 1.2 + seed, z * 2.3)) * 2, fine = noise3(x * 6 + seed, y * 2.2, z * 6);
        const k = 1 + big * 0.55 + rid * 0.2 + fine * 0.09, th = Math.atan2(z, x);
        const up = clamp((y + big * 0.7 + 0.1) * 1.5 + noise3(x * 4, y * 4, z * 4 + seed) * 0.8);
        const shade = 0.6 + rid * 0.38 + fine * 0.5;
        map.set(key, g.v(x * k * sx, y * k * flat, z * k * sz, mix3(mul3(STONE, shade), mul3(MOSS, 0.75 + fine), up * 0.85 * moss), th * 1.4 + big, y * 1.4 + noise3(x * 2, y * 2, z * 2) * 0.5, 0, 0.75));
      }
      g.i.push(map.get(key));
    }
    return g.build();
  };
  return { near: build(6), far: build(2) };
}

function makeFern(seed) {
  const r = rng(seed), g = new Geo(), nor = [], n = 9;
  for (let i = 0; i < n; i++) { const a = i / n * TAU + r.range(-0.3, 0.3), e = r.range(0.6, 1.05), L = r.range(0.8, 1.25); card(g, () => nor.push(Math.cos(a) * 0.4, 0.9, Math.sin(a) * 0.4), V3(0, -0.03, 0), V3(Math.cos(a) * Math.cos(e), Math.sin(e), Math.sin(a) * Math.cos(e)), V3(-Math.sin(a), 0, Math.cos(a)), 0.46, L, 'fern', mul3(WHITE, r.range(0.7, 1.05)), 0.04, 0.55, 4); }
  return g.build(nor);
}
function makeShrub(seed) {
  const r = rng(seed), g = new Geo(), w = new Geo(), nor = [];
  for (let i = 0; i < 7; i++) { const a = r() * TAU, e = V3(Math.cos(a) * 0.6, r.range(0.9, 1.7), Math.sin(a) * 0.6); w.tube([V3(0, -0.1, 0), e.clone().multiplyScalar(0.5).add(V3(r.range(-0.15, 0.15), 0, 0)), e], [0.045, 0.028, 0.01], BARK_D, { seg: 4 }); for (let j = 0; j < 5; j++) { const c = e.clone().add(V3(r.range(-0.4, 0.4), r.range(-0.5, 0.3), r.range(-0.4, 0.4))), b = r() * TAU, q = r.range(-0.3, 1); card(g, p => nor.push(...p.clone().sub(V3(0, 0.6, 0)).normalize().toArray()), c, V3(Math.cos(b) * Math.cos(q), Math.sin(q), Math.sin(b) * Math.cos(q)), V3(-Math.sin(b), 0, Math.cos(b)), 0.75, 0.75, 'leaf', mul3(WHITE, r.range(0.6, 1.1)), 0.06); } }
  return { wood: w.build(), leaves: g.build(nor) };
}
function makeGrass(seed) {
  const r = rng(seed), g = new Geo(), nor = [];
  for (let i = 0; i < 17; i++) {
    const a = r() * TAU, d = Math.sqrt(r()) * 0.52, x = Math.cos(a) * d, z = Math.sin(a) * d, h = r.range(0.22, 0.62), b = r() * TAU, l = r.range(0.08, 0.32), w = 0.022, c = r.range(0.6, 1.1), f = r() * TAU, fx = Math.cos(f) * w, fz = Math.sin(f) * w, s = g.n;
    g.v(x - fx, -0.05, z - fz, mul3(WHITE, c * 0.35), 0, 0, 0, 1); g.v(x + fx, -0.05, z + fz, mul3(WHITE, c * 0.35), 0.1, 0, 0, 1);
    g.v(x - fx * 0.8 + Math.cos(b) * l * 0.35, h * 0.62, z - fz * 0.8 + Math.sin(b) * l * 0.35, mul3(WHITE, c * 0.8), 0, h, 0.02, 1); g.v(x + fx * 0.8 + Math.cos(b) * l * 0.35, h * 0.62, z + fz * 0.8 + Math.sin(b) * l * 0.35, mul3(WHITE, c * 0.8), 0.1, h, 0.02, 1);
    g.v(x + Math.cos(b) * l, h, z + Math.sin(b) * l, mul3(WHITE, c * 1.15), 0.05, h * 1.3, 0.05, 1);
    g.tri(s, s + 1, s + 3); g.tri(s, s + 3, s + 2); g.tri(s + 2, s + 3, s + 4); for (let k = 0; k < 5; k++) nor.push(Math.cos(b) * 0.25, 1, Math.sin(b) * 0.25);
  }
  return g.build(nor);
}
function makeBramble(seed, bare) {
  const r = rng(seed), g = new Geo(), c0 = rgb(0x3a2c30);
  for (let i = 0; i < 6; i++) {
    const a = r() * TAU, L = r.range(2.2, 4.4), h = r.range(1.4, 3.2), ox = r.range(-0.6, 0.6), oz = r.range(-0.6, 0.6), p = [];
    for (let j = 0; j <= 12; j++) { const t = j / 12; p.push(V3(ox + Math.cos(a) * L * t + Math.sin(t * 9 + i) * 0.22, Math.sin(t * Math.PI) * h - 0.25, oz + Math.sin(a) * L * t + Math.cos(t * 8 + i) * 0.22)); }
    const rr = r.range(0.07, 0.14); g.tube(p, t => rr * (1.2 - t * 0.8), t => mul3(c0, 0.7 + 0.6 * noise2(t * 9, i)), { seg: bare ? 3 : 5, tint: 0.5 });
    if (!bare) for (let j = 1; j < 12; j++) for (let k = 0; k < 2; k++) { const q = p[j], d = V3(r.range(-1, 1), r.range(-1, 1), r.range(-1, 1)).normalize().multiplyScalar(r.range(0.18, 0.34)); g.tube([q, q.clone().add(d)], [0.05, 0.002], rgb(0x6b4a45), { seg: 3, tint: 0.3 }); }
  }
  return g.build();
}

function makeArch() {
  const g = new Geo(), W = 3.6, r = rng(31);
  for (const s of [-1, 1]) for (let i = 0; i < 8; i++) g.block(s * W, i * 0.78 + 0.2, 0, r.range(1.15, 1.35), 0.78, r.range(1.2, 1.4), STONE, r.range(-0.06, 0.06), 0, i + s * 9);
  for (const s of [-1, 1]) for (let i = 0; i < (s < 0 ? 9 : 6); i++) { const t = (i + 0.5) / 9 * 1.12, R = W * 1.75, x = s * (W - R + Math.cos(t) * R), y = 6.2 + Math.sin(t) * R * 0.95; const m = new Geo().block(0, 0, 0, 1.05, 0.86, 1.15, STONE, 0, 0, i * 3 + s); const k = s * t; for (let q = 0; q < m.p.length; q += 3) { const a = m.p[q], b = m.p[q + 1]; m.p[q] = a * Math.cos(k) - b * Math.sin(k); m.p[q + 1] = a * Math.sin(k) + b * Math.cos(k); } g.add(m, x, y, 0); }
  g.block(4.6, 0.3, 2.1, 1.3, 0.8, 1.1, STONE, 0.6, 0.2, 4); g.block(-5.1, 0.2, -1.8, 1, 0.8, 1.2, STONE, 1.1, 0.3, 6); g.block(2.7, 0.15, 2.8, 0.9, 0.6, 0.8, STONE, 0.2, 0.4, 8);
  return g.build();
}
function makeColumn(seed, h) {
  const g = new Geo(), r = rng(seed); g.block(0, 0.25, 0, 2, 0.6, 2, STONE, 0.1, 0, seed);
  g.tube([V3(0, 0.4, 0), V3(0.02, h * 0.4, 0), V3(0.05, h * 0.75, 0.04), V3(0.12, h, 0.05)], (t, th) => 0.66 * (1 - t * 0.14) * (1 + 0.06 * Math.cos(th * 12)) * (t > 0.99 ? 0.2 : 1), (t, th) => mul3(STONE, 0.75 + 0.25 * Math.cos(th * 12) + 0.3 * noise2(th, t * 6 + seed)), { seg: 24 });
  if (seed % 2) g.block(0.1, h + 0.2, 0, 1.9, 0.55, 1.9, STONE, 0.2, 0.05, seed + 2); else g.block(1.9, 0.2, 1.2, 1.3, 1.1, 1.2, STONE, 0.7, 0.5, seed + 3);
  return g.build();
}
function makeMenhir(seed) { const g = new Geo(); g.block(0, 1.5, 0, 1.25, 4.2, 0.75, STONE, 0, 0.07, seed, 0.09); return g.build(); }
function makeRibs() {
  const g = new Geo(), n = 7;
  const sp = []; for (let i = 0; i <= 16; i++) sp.push(V3(Math.sin(i * 0.4) * 0.3, 0.35 + Math.sin(i / 16 * 3.1) * 0.5, i * 1.15 - 8)); g.tube(sp, t => 0.42 * (1 + 0.4 * Math.sin(t * 150)) * (1.1 - t * 0.5), t => mul3(BONE, 0.8), { seg: 8 });
  for (let i = 0; i < n; i++) for (const s of [-1, 1]) { const z = i * 2 - 7, k = Math.sin((i + 1.4) / (n + 1.4) * 3.0) * 1.05, p = []; if (i === 4 && s > 0) continue; for (let j = 0; j <= 11; j++) { const t = j / 11 * (i === 2 && s < 0 ? 0.6 : 1); p.push(V3(s * Math.sin(t * 2.75) * 4 * k + s * 0.2, 0.4 + (1 - Math.cos(t * 2.75)) * 3.5 * k, z + t * 1.1)); } g.tube(p, t => 0.29 * (1 - t * 0.72) * (1 + 0.1 * Math.sin(t * 17)), (t, th) => mix3(mul3(BONE, 0.75 + 0.3 * noise2(th * 2, t * 8 + i)), MOSS, clamp(0.4 - t * 1.4)), { seg: 8 }); }
  return g.build();
}
function makeSkull() {
  const c = BONE, d = mul3(BONE, 0.8), S = [];
  S.push(cap([0, 4.1, -1], [0, 4.4, -2.4], 2.7, 2.5, 0, c, { sx: 0.94 }), cap([-1.3, 2.7, 1.1], [1.3, 2.7, 1.1], 1, 1, 0, c), cap([0, 2.6, 1.5], [0, 1.1, 1.9], 1.05, 0.95, 0, c), cap([-1.5, 3.9, 1.25], [1.5, 3.9, 1.25], 0.55, 0.55, 0, d));
  for (const s of [-1, 1]) S.push(cap([s * 1.9, 2.6, 0.6], [s * 1.7, 0.1, 1], 0.5, 0.45, 0, d), cap([s * 1.7, 0.1, 1], [0, -0.35, 2.4], 0.5, 0.5, 0, d));
  for (let i = -3; i <= 3; i++) S.push(cap([i * 0.34, 0.75, 2.75 - i * i * 0.05], [i * 0.33, 0.3, 2.8 - i * i * 0.05], 0.19, 0.15, 0, mul3(c, 1.1)));
  for (const s of [-1, 1]) S.push(cap([s * 1.1, 3.1, 2], [s * 1.0, 3.05, 0.4], 0.78, 0.6, 0, c, { carve: true }), cap([s * 0.24, 2.1, 2.9], [s * 0.2, 2.5, 1.6], 0.27, 0.2, 0, c, { carve: true }));
  return sculpt(S, 0.2, 0.35, 0.05);
}
function makeHand() {
  const c = rgb(0x7f8478), S = [cap([0, -2, 0], [0, 2.4, 0], 1.05, 0.95, 0, c), cap([-0.7, 3.4, 0], [0.7, 3.4, 0], 1, 1, 0, c, {}), cap([0, 2.6, 0], [0, 4.2, 0.1], 1.1, 1.15, 0, c)];
  const F = [[-1.15, 5, 0.2, 0.0], [-0.42, 5.3, 0.1, 0.35], [0.36, 5.25, 0.1, 0.15], [1.05, 4.8, 0.2, 0.5]];
  F.forEach(([x, y, z, b], i) => { const a = [x * 1.25, y + 1.25 - b * 0.3, z + 0.5 + b], e = [x * 1.4, y + 2 - b * 0.9, z + 1.4 + b * 1.2]; S.push(cap([x * 0.9, 4, 0], [x, y, z], 0.46, 0.4, 0, c), cap([x, y, z], a, 0.4, 0.34, 0, c), cap(a, e, 0.33, 0.24, 0, c)); });
  S.push(cap([1, 2.8, 0.2], [2.1, 3.9, 0.6], 0.55, 0.42, 0, c), cap([2.1, 3.9, 0.6], [2.3, 5, 1.3], 0.4, 0.27, 0, c));
  return sculpt(S, 0.19, 0.3, 0.05);
}
function makeCastle() {
  const g = new Geo(), c = rgb(0x3a3a3c), r = rng(4);
  const tower = (x, z, R, h, sp) => { g.tube([V3(x, -6, z), V3(x, h * 0.5, z), V3(x, h - 0.1, z)], (t, th) => R * (1.12 - t * 0.12 + 0.03 * Math.cos(th * 6)), (t, th) => mul3(c, 0.8 + 0.35 * noise2(th * 3, t * 20)), { seg: 12 }); g.lathe([[0.01, h + sp], [R * 0.42, h + sp * 0.45], [R * 1.35, h - 0.6], [R * 0.9, h - 1.6]], 12, () => mul3(c, 0.55), { x, z }); };
  tower(0, 0, 6, 52, 26); tower(-13, 4, 4, 36, 17); tower(12, 3, 4.6, 41, 20); tower(-22, 10, 3.2, 24, 13); tower(22, 11, 3.4, 28, 15); tower(6, -9, 3, 62, 18); tower(-7, -8, 2.4, 47, 15);
  for (const [a, b, h] of [[-22, -13, 14], [-13, 0, 22], [0, 12, 24], [12, 22, 16]]) { const n = 5; for (let i = 0; i <= n; i++) g.block(lerp(a, b, i / n), h / 2 - 2 + (i % 2) * 0.9, 5, Math.abs(b - a) / n + 0.4, h, 3.4, c, 0, 0, i + a, 0.01); }
  return g.build();
}
// The crook that each great lamp hangs from, on its stepped plinth.
function makeLampPost() {
  const g = new Geo(), r = rng(12);
  for (let k = 0; k < 3; k++) { const n = 14 - k * 3, R = 3.5 - k * 0.95; for (let i = 0; i < n; i++) { const a = i / n * TAU + k; g.block(Math.cos(a) * R, 0.05 + k * 0.32, Math.sin(a) * R, 1.25, 0.42, TAU * R / n * 0.96, STONE, -a, 0, i + k * 20, 0.04); } }
  g.block(0, 0.9, 0, 1.5, 0.9, 1.5, STONE, 0.4, 0, 3);
  const p = [V3(0, 0.6, 0), V3(0.1, 2.4, 0), V3(-0.12, 4.4, 0), V3(-0.1, 6.2, 0), V3(0.3, 7.4, 0), V3(1.1, 7.8, 0), V3(1.7, 7.2, 0), V3(1.55, 6.7, 0)];
  g.tube(new THREE.CatmullRomCurve3(p).getPoints(40), (t, th) => 0.19 * (1.2 - t * 0.65) * (1 + 0.16 * Math.cos(th * 3 + t * 26)), t => mul3(IRON, 1.4 + 0.4 * Math.sin(t * 60)), { seg: 10 });
  const L = [1.55, 5.35];
  for (let i = 0; i < 6; i++) { const a = i / 6 * TAU, x = L[0] + Math.cos(a) * 0.46, z = Math.sin(a) * 0.46; g.tube([V3(x, L[1] - 0.6, z), V3(L[0] + Math.cos(a) * 0.54, L[1], z * 1.17), V3(x, L[1] + 0.6, z)], [0.035, 0.03, 0.035], IRON, { seg: 5 }); }
  g.lathe([[0.02, L[1] + 1.35], [0.12, L[1] + 1.0], [0.68, L[1] + 0.62], [0.5, L[1] + 0.56]], 12, () => mul3(IRON, 1.5), { x: L[0] }); g.lathe([[0.02, L[1] - 0.55], [0.56, L[1] - 0.58], [0.4, L[1] - 0.78], [0.02, L[1] - 0.95]], 12, () => mul3(IRON, 1.5), { x: L[0] });
  return g.build();
}

const KINDS = {};
function buildKinds(quality) {
  const map = makeLeafTexture(), bark = inkMaterial({ rim: 0.12 }), leaf = inkMaterial({ map, side: THREE.DoubleSide, soft: true, gain: 0.35, rim: 0 }), small = inkMaterial({ map, side: THREE.DoubleSide, soft: true, gain: 0.35, rim: 0, shrink: true });
  const capM = inkMaterial({ side: THREE.DoubleSide, glow: 0.035, rim: 0.12, gain: 0.7 }), stone = inkMaterial({ rim: 0.12, gain: 0.7 }), grass = inkMaterial({ side: THREE.DoubleSide, soft: true, shrink: true, rim: 0, gain: 0.3 });
  const q = quality;
  const add = (n, max, ...parts) => { KINDS[n] = { max, parts }; };
  const tree = (n, seed, o) => { const t = makeTree(seed, o); add(n, 130, { geo: t.wood, far: t.far, mat: bark, shadow: 1 }, ...(t.leaves ? [{ geo: t.leaves, mat: leaf, shadow: 1 }] : [])); };
  tree('oak0', 3, { r: 1.05 }); tree('oak1', 14, { r: 0.8, h: 24, limbs: 7 }); tree('oak2', 27, { r: 1.3, h: 18, reach: 1.25 });
  tree('dead0', 41, { r: 0.75, h: 16, bare: true, limbs: 8 }); tree('dead1', 52, { r: 0.95, h: 13, bare: true, limbs: 7, reach: 1.3 });
  [[1, { cap: 3.5 }], [2, { cap: 2.9, dome: 1.35 }], [3, { cap: 4.1, dome: 0.8, lean: 0.2 }]].forEach(([s, o], i) => { const m = makeMushroom(s * 13, o); add('cap' + i, 160, { geo: m.near, far: m.far, mat: capM, shadow: 1 }); add('mini' + i, 700, { geo: m.mini, mat: capM, shadow: 1 }); });
  [[5, 0.75], [17, 1.05], [33, 0.6]].forEach(([s, f], i) => { const m = makeRock(s, f); add('rock' + i, 260, { geo: m.near, far: m.far, mat: stone, shadow: 1 }); });
  add('pebble', 300, { geo: makeRock(21, 0.7).far, mat: stone, shadow: 1 });
  add('fern', 900, { geo: makeFern(3), mat: small }); add('grass', q ? 5200 : 2600, { geo: makeGrass(8), mat: grass });
  const sh = makeShrub(6); add('shrub', 260, { geo: sh.wood, mat: bark }, { geo: sh.leaves, mat: leaf, shadow: 1 });
  add('bramble', 240, { geo: makeBramble(2), far: makeBramble(2, true), mat: bark, shadow: 1 });
  add('arch', 12, { geo: makeArch(), mat: stone, shadow: 1 }); add('col0', 40, { geo: makeColumn(2, 4.2), mat: stone, shadow: 1 }); add('col1', 40, { geo: makeColumn(5, 8), mat: stone, shadow: 1 });
  add('menhir', 60, { geo: makeMenhir(3), mat: stone, shadow: 1 }); add('ribs', 10, { geo: makeRibs(), mat: stone, shadow: 1 }); add('skull', 4, { geo: makeSkull(), mat: stone, shadow: 1 });
  add('hand', 10, { geo: makeHand(), mat: stone, shadow: 1 }); add('castle', 2, { geo: makeCastle(), mat: stone }); add('lamp', 5, { geo: makeLampPost(), mat: stone, shadow: 1 });
  add('shaft', 60, { geo: new THREE.PlaneGeometry(1, 1), mat: makeShaftMaterial(), order: 20 });
}
