// Maths, noise and mesh-building helpers shared by every other file.
const TAU = Math.PI * 2;
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const lerp = (a, b, t) => a + (b - a) * t;
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); };
const angDiff = (a, b) => ((a - b + Math.PI) % TAU + TAU) % TAU - Math.PI;
const rgb = h => { const c = new THREE.Color(h); return [c.r, c.g, c.b]; };
const mix3 = (a, b, t) => [lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t)];
const mul3 = (a, k) => [a[0] * k, a[1] * k, a[2] * k];

function rng(seed) {
  let a = seed >>> 0;
  const r = () => {
    a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  r.range = (lo, hi) => lo + (hi - lo) * r();
  r.pick = list => list[Math.floor(r() * list.length)];
  return r;
}
const hash2 = (x, y) => (Math.imul(x | 0, 374761393) + Math.imul(y | 0, 668265263)) ^ 0x5bd1e995;

// Gradient noise, roughly -1..1.
const PERM = (() => {
  const r = rng(1862), p = [...Array(256).keys()];
  for (let i = 255; i > 0; i--) { const j = Math.floor(r() * (i + 1)); [p[i], p[j]] = [p[j], p[i]]; }
  return new Uint8Array([...p, ...p]);
})();
const fade = t => t * t * t * (t * (t * 6 - 15) + 10);
function noise3(x, y, z) {
  const X = Math.floor(x), Y = Math.floor(y), Z = Math.floor(z);
  x -= X; y -= Y; z -= Z;
  const u = fade(x), v = fade(y), w = fade(z);
  const g = (h, a, b, c) => { h &= 15; const p = h < 8 ? a : b, q = h < 4 ? b : h === 12 || h === 14 ? a : c; return (h & 1 ? -p : p) + (h & 2 ? -q : q); };
  const xi = X & 255, yi = Y & 255, zi = Z & 255;
  const A = PERM[xi] + yi, AA = PERM[A & 255] + zi, AB = PERM[(A + 1) & 255] + zi;
  const B = PERM[xi + 1] + yi, BA = PERM[B & 255] + zi, BB = PERM[(B + 1) & 255] + zi;
  return lerp(
    lerp(lerp(g(PERM[AA & 255], x, y, z), g(PERM[BA & 255], x - 1, y, z), u),
         lerp(g(PERM[AB & 255], x, y - 1, z), g(PERM[BB & 255], x - 1, y - 1, z), u), v),
    lerp(lerp(g(PERM[(AA + 1) & 255], x, y, z - 1), g(PERM[(BA + 1) & 255], x - 1, y, z - 1), u),
         lerp(g(PERM[(AB + 1) & 255], x, y - 1, z - 1), g(PERM[(BB + 1) & 255], x - 1, y - 1, z - 1), u), v), w);
}
const noise2 = (x, y) => noise3(x, y, 7.31);
function fbm2(x, y, oct = 4) {
  let s = 0, a = 0.5;
  for (let i = 0; i < oct; i++) { s += a * noise2(x, y); x = x * 2.03 + 11.7; y = y * 2.03 - 4.1; a *= 0.5; }
  return s;
}

/* Mesh builder. Besides position and colour each vertex carries:
   uv   the direction engraved strokes run (they follow v)
   aux  x = how far wind moves it, y = how much the per-instance colour tints it */
class Geo {
  constructor() { this.p = []; this.c = []; this.u = []; this.a = []; this.i = []; this.seams = []; }
  get n() { return this.p.length / 3; }
  v(x, y, z, col, u = 0, v = 0, sway = 0, tint = 0) {
    this.p.push(x, y, z); this.c.push(col[0], col[1], col[2]); this.u.push(u, v); this.a.push(sway, tint);
    return this.p.length / 3 - 1;
  }
  tri(a, b, c) { this.i.push(a, b, c); }
  quad(a, b, c, d) { this.i.push(a, b, c, a, c, d); }

  // Sweep a circle along pts. rad and col may be functions of (t, theta).
  tube(pts, rad, col, o = {}) {
    const S = o.seg || 8, n = pts.length, sway = o.sway || (() => 0), tint = o.tint || 0;
    const R = typeof rad === 'function' ? rad : t => { const q = t * (rad.length - 1), j = Math.min(rad.length - 2, Math.floor(q)); return lerp(rad[j], rad[j + 1], q - j); };
    const C = typeof col === 'function' ? col : () => col;
    let N = null, len = 0; const start = this.n, T = new THREE.Vector3(), B = new THREE.Vector3();
    for (let j = 0; j < n; j++) {
      T.subVectors(pts[Math.min(n - 1, j + 1)], pts[Math.max(0, j - 1)]).normalize();
      if (!N) { N = new THREE.Vector3(Math.abs(T.x) > 0.8 ? 0 : 1, 0, Math.abs(T.x) > 0.8 ? 1 : 0); }
      N.addScaledVector(T, -N.dot(T)).normalize(); B.crossVectors(T, N);
      if (j) len += pts[j].distanceTo(pts[j - 1]);
      const t = j / (n - 1);
      for (let k = 0; k <= S; k++) {
        const th = (k % S) / S * TAU, r = R(t, th), x = Math.cos(th) * r, y = Math.sin(th) * r;
        this.v(pts[j].x + N.x * x + B.x * y, pts[j].y + N.y * x + B.y * y, pts[j].z + N.z * x + B.z * y,
          C(t, th), k / S * TAU * R(0.4, 0) * (o.us || 1), len, sway(t), tint);
      }
      this.seams.push([start + j * (S + 1), start + j * (S + 1) + S]);
    }
    for (let j = 0; j < n - 1; j++) for (let k = 0; k < S; k++) {
      const a = start + j * (S + 1) + k, b = a + S + 1;
      this.i.push(a, a + 1, b, a + 1, b + 1, b);
    }
    return this;
  }

  // Revolve profile [[r, y], ...]; warp(theta, t) returns {r, y} offsets.
  lathe(profile, S, colFn, o = {}) {
    const start = this.n, n = profile.length; let len = 0;
    for (let j = 0; j < n; j++) {
      if (j) len += Math.hypot(profile[j][0] - profile[j - 1][0], profile[j][1] - profile[j - 1][1]);
      for (let k = 0; k <= S; k++) {
        const th = (k % S) / S * TAU, t = j / (n - 1), w = o.warp ? o.warp(th, t) : { r: 1, y: 0 };
        const r = profile[j][0] * w.r;
        this.v((o.x || 0) + Math.cos(th) * r, (o.y || 0) + profile[j][1] + w.y, (o.z || 0) + Math.sin(th) * r,
          colFn(t, th), k / S * (o.us || 6), len, 0, o.tint ? (typeof o.tint === 'function' ? o.tint(t) : o.tint) : 0);
      }
      this.seams.push([start + j * (S + 1), start + j * (S + 1) + S]);
    }
    // Wound for a profile that runs outward and downward from the top.
    for (let j = 0; j < n - 1; j++) for (let k = 0; k < S; k++) {
      const a = start + j * (S + 1) + k, b = a + S + 1;
      this.i.push(a, a + 1, b, a + 1, b + 1, b);
    }
    return this;
  }

  // A weathered stone block.
  block(cx, cy, cz, sx, sy, sz, col, ry = 0, tilt = 0, seed = 0, rough = 0.05) {
    const m = new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(tilt, ry, tilt * 0.6)), q = new THREE.Vector3();
    const F = [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]], D = 3;
    for (const f of F) {
      const n = new THREE.Vector3(...f), a = new THREE.Vector3(f[1], f[2], f[0]), b = new THREE.Vector3().crossVectors(n, a), s = this.n;
      for (let i = 0; i <= D; i++) for (let j = 0; j <= D; j++) {
        q.copy(n).addScaledVector(a, i / D * 2 - 1).addScaledVector(b, j / D * 2 - 1).multiply(new THREE.Vector3(sx / 2, sy / 2, sz / 2));
        const k = 1 + noise3(q.x * 1.7 + seed, q.y * 1.7, q.z * 1.7 + cx) * rough * 4;
        q.multiplyScalar(k);
        const shade = 0.8 + 0.4 * noise3(q.x * 2 + seed, q.y * 2, q.z * 2) + (f[1] > 0 ? 0.15 : 0);
        const u = (f[0] ? q.z : q.x) * 1.3, v = f[1] ? q.z : q.y;
        q.applyMatrix4(m); this.v(q.x + cx, q.y + cy, q.z + cz, mul3(col, shade), u, v);
      }
      for (let i = 0; i < D; i++) for (let j = 0; j < D; j++) { const o = s + i * (D + 1) + j; this.quad(o, o + D + 1, o + D + 2, o + 1); }
    }
    return this;
  }

  // Turn a THREE geometry or another Geo into part of this one.
  add(g, x = 0, y = 0, z = 0, s = 1, ry = 0) {
    const o = this.n, c = Math.cos(ry), d = Math.sin(ry);
    for (let i = 0; i < g.p.length; i += 3) {
      const px = g.p[i] * s, pz = g.p[i + 2] * s;
      this.p.push(x + px * c + pz * d, y + g.p[i + 1] * s, z - px * d + pz * c);
    }
    for (const k of g.c) this.c.push(k); for (const k of g.a) this.a.push(k);
    for (const k of g.u) this.u.push(k * s); for (const k of g.i) this.i.push(k + o);
    for (const [a, b] of g.seams) this.seams.push([a + o, b + o]);
    return this;
  }

  build(normals) {
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(this.p, 3));
    g.setAttribute('color', new THREE.Float32BufferAttribute(this.c, 3));
    g.setAttribute('uv', new THREE.Float32BufferAttribute(this.u, 2));
    g.setAttribute('aux', new THREE.Float32BufferAttribute(this.a, 2));
    g.setIndex(this.i);
    if (normals) g.setAttribute('normal', new THREE.Float32BufferAttribute(normals, 3));
    else {
      g.computeVertexNormals();
      const N = g.attributes.normal.array;
      for (const [a, b] of this.seams) {
        let x = N[a * 3] + N[b * 3], y = N[a * 3 + 1] + N[b * 3 + 1], z = N[a * 3 + 2] + N[b * 3 + 2];
        const l = Math.hypot(x, y, z) || 1; x /= l; y /= l; z /= l;
        N[a * 3] = N[b * 3] = x; N[a * 3 + 1] = N[b * 3 + 1] = y; N[a * 3 + 2] = N[b * 3 + 2] = z;
      }
    }
    return g;
  }
}

/* Bodies are modelled as capsules melted together, then skinned with surface nets.
   A capsule: { a, b, ra, rb, bone, col, sx } ; carve: true cuts instead of adds. */
const cap = (a, b, ra, rb, bone, col, o = {}) => ({ a, b, ra, rb, bone, col, ...o });
function capDist(c, x, y, z) {
  const bx = c.b[0] - c.a[0], by = c.b[1] - c.a[1], bz = c.b[2] - c.a[2];
  const px = x - c.a[0], py = y - c.a[1], pz = z - c.a[2];
  const L = bx * bx + by * by + bz * bz;
  const t = L ? clamp((px * bx + py * by + pz * bz) / L) : 0;
  const dx = (px - bx * t) / (c.sx || 1), dy = (py - by * t) / (c.sy || 1), dz = pz - bz * t;
  return [Math.hypot(dx, dy, dz) - lerp(c.ra, c.rb, t), t];
}
function sculpt(caps, cell, k = 0.06, rough = 0, skin = false) {
  const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9];
  for (const c of caps) if (!c.carve) for (let i = 0; i < 3; i++) {
    const s = Math.max(c.ra, c.rb) * Math.max(1, i === 0 ? c.sx || 1 : i === 1 ? c.sy || 1 : 1) + cell * 2.5 + rough;
    lo[i] = Math.min(lo[i], c.a[i] - s, c.b[i] - s); hi[i] = Math.max(hi[i], c.a[i] + s, c.b[i] + s);
  }
  const N = hi.map((h, i) => Math.ceil((h - lo[i]) / cell) + 1);
  const at = (i, j, l) => i + N[0] * (j + N[1] * l), F = new Float32Array(N[0] * N[1] * N[2]).fill(9);
  const field = (x, y, z) => {
    let d = 9;
    for (const c of caps) if (!c.carve) {
      const e = capDist(c, x, y, z)[0], h = Math.max(k - Math.abs(d - e), 0) / k;
      d = Math.min(d, e) - h * h * k * 0.25;
    }
    for (const c of caps) if (c.carve) { const e = -capDist(c, x, y, z)[0], h = Math.max(k - Math.abs(d - e), 0) / k; d = Math.max(d, e) + h * h * k * 0.25; }
    return rough ? d + noise3(x / rough / 6, y / rough / 6, z / rough / 6) * rough : d;
  };
  for (let l = 0; l < N[2]; l++) for (let j = 0; j < N[1]; j++) for (let i = 0; i < N[0]; i++)
    F[at(i, j, l)] = field(lo[0] + i * cell, lo[1] + j * cell, lo[2] + l * cell);
  const id = new Int32Array(F.length).fill(-1), g = new Geo(), sk = [], sw = [];
  const E = [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]];
  for (let l = 0; l < N[2] - 1; l++) for (let j = 0; j < N[1] - 1; j++) for (let i = 0; i < N[0] - 1; i++) {
    const c = []; let m = 0;
    for (let q = 0; q < 8; q++) { c[q] = F[at(i + (q & 1), j + (q >> 1 & 1), l + (q >> 2))]; if (c[q] < 0) m++; }
    if (!m || m === 8) continue;
    let x = 0, y = 0, z = 0, n = 0;
    for (const [a, b] of E) if (c[a] < 0 !== c[b] < 0) {
      const t = c[a] / (c[a] - c[b]); n++;
      x += lerp(a & 1, b & 1, t); y += lerp(a >> 1 & 1, b >> 1 & 1, t); z += lerp(a >> 2, b >> 2, t);
    }
    x = lo[0] + (i + x / n) * cell; y = lo[1] + (j + y / n) * cell; z = lo[2] + (l + z / n) * cell;
    let best = null, bd = 1e9, w = {}, col = [0, 0, 0], cw = 0, bt = 0;
    for (const q of caps) if (!q.carve) {
      const [d, t] = capDist(q, x, y, z);
      if (d < bd) { bd = d; best = q; bt = t; }
      const e = Math.exp(-Math.max(d, 0) * 38);
      if (skin) w[q.bone] = Math.max(w[q.bone] || 0, e);
      const ce = e * e; cw += ce; for (let r = 0; r < 3; r++) col[r] += q.col[r] * ce;
    }
    const ax = new THREE.Vector3(...best.b).sub(new THREE.Vector3(...best.a)), al = ax.length() || 1; ax.divideScalar(al);
    const side = Math.abs(ax.y) > 0.8 ? new THREE.Vector3(0, 0, 1) : new THREE.Vector3(0, 1, 0);
    side.addScaledVector(ax, -side.dot(ax)).normalize(); const oth = new THREE.Vector3().crossVectors(ax, side);
    const p = new THREE.Vector3(x - best.a[0], y - best.a[1], z - best.a[2]);
    id[at(i, j, l)] = g.v(x, y, z, col.map(q => q / cw), Math.atan2(p.dot(oth), p.dot(side)) * Math.max(best.ra, 0.05), bt * al);
    if (skin) {
      const top = Object.entries(w).sort((a, b) => b[1] - a[1]).slice(0, 4), s = top.reduce((a, b) => a + b[1], 0);
      for (let q = 0; q < 4; q++) { sk.push(top[q] ? +top[q][0] : 0); sw.push(top[q] ? top[q][1] / s : 0); }
    }
  }
  const D = [1, N[0], N[0] * N[1]];
  for (let l = 1; l < N[2] - 1; l++) for (let j = 1; j < N[1] - 1; j++) for (let i = 1; i < N[0] - 1; i++) {
    const o = at(i, j, l), s = F[o] < 0;
    for (let ax = 0; ax < 3; ax++) {
      if (s === F[o + D[ax]] < 0) continue;
      const u = D[(ax + 1) % 3], v = D[(ax + 2) % 3], a = id[o], b = id[o - u], c = id[o - u - v], d = id[o - v];
      if (a < 0 || b < 0 || c < 0 || d < 0) continue;
      s ? g.quad(a, b, c, d) : g.quad(a, d, c, b);
    }
  }
  const geo = g.build();
  if (skin) {
    geo.setAttribute('skinIndex', new THREE.Uint16BufferAttribute(sk, 4));
    geo.setAttribute('skinWeight', new THREE.Float32BufferAttribute(sw, 4));
  }
  geo.userData.geo = g;
  return geo;
}
