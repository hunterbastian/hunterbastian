// Writes painterly_cliffs.glb from the same terrain and boulder code the browser version runs.
//   cd painterly-unreal/tools && npm install three@0.170.0 && node make_glb.mjs
// Two meshes, in metres, Y up: PC_Land (terrain + boulders) and PC_Sea (UV0.x = shore value / 16 m, for foam).
import * as THREE from 'three';
import { readFileSync, writeFileSync } from 'node:fs';

const web = readFileSync(new URL('../../painterly-web/index.html', import.meta.url), 'utf8');
const cut = (from, to) => { const a = web.indexOf(from), b = web.indexOf(to, a); if (a < 0 || b < 0) throw new Error('Not found in painterly-web: ' + from); return web.slice(a, b); };
const code = cut('const clamp', '// ---------- renderer and scene') + cut('// Faceted boulders', '// Sea: swells');
const { rawHeight, heights, N, HALF, SPAWN, STACKS, meshes } = new Function('THREE', `
  const meshes = [], scene = { add: m => meshes.push(m) }, groundMat = null;
  ${code}
  return { rawHeight, heights, N, HALF, SPAWN, STACKS, meshes };`)(THREE);

// ---------- land ----------
const pos = [], nrm = [], idx = [];
{
  const geo = new THREE.PlaneGeometry(HALF * 2, HALF * 2, N - 1, N - 1).rotateX(-Math.PI / 2), p = geo.attributes.position;
  for (let k = 0; k < p.count; k++) p.setY(k, heights[k]);
  geo.computeVertexNormals();
  const map = new Map(), src = geo.index.array;
  for (let t = 0; t < src.length; t += 3) {
    const tri = [src[t], src[t + 1], src[t + 2]];
    if (tri.every(k => heights[k] < -6)) continue; // deep seabed is never visible
    for (const k of tri) {
      if (!map.has(k)) { map.set(k, pos.length / 3); pos.push(p.getX(k), p.getY(k), p.getZ(k)); nrm.push(geo.attributes.normal.getX(k), geo.attributes.normal.getY(k), geo.attributes.normal.getZ(k)); }
      idx.push(map.get(k));
    }
  }
}
for (const m of meshes) {
  m.updateMatrix();
  const g = m.geometry.clone().applyMatrix4(m.matrix); g.computeVertexNormals(); // flat facets: the geometry is non-indexed
  const base = pos.length / 3;
  for (let k = 0; k < g.attributes.position.count; k++) idx.push(base + k);
  for (const v of g.attributes.position.array) pos.push(v);
  for (const v of g.attributes.normal.array) nrm.push(v);
}

// ---------- sea ----------
// Shore value: the smaller of water depth and distance to land. Depth alone gives almost no foam, because the cliffs drop so steeply.
function shore(x, z, h) {
  if (h >= 0) return 0;
  let best = Math.min(-h, 16);
  for (let dz = -16; dz <= 16; dz++) for (let dx = -16; dx <= 16; dx++) {
    const i = Math.round(x + dx + HALF), j = Math.round(z + dz + HALF);
    if (i >= 0 && j >= 0 && i < N && j < N && heights[j * N + i] >= 0) best = Math.min(best, Math.hypot(dx, dz));
  }
  return best;
}
const sPos = [], sNrm = [], sUv = [], sIdx = [];
{
  const ax = [-4000, -1200, -400, -HALF - 1];
  for (let c = -HALF; c <= HALF; c += 2) ax.push(c);
  ax.push(HALF + 1, 400, 1200, 4000);
  const M = ax.length, h = new Float32Array(M * M);
  for (let j = 0; j < M; j++) for (let i = 0; i < M; i++) {
    const x = ax[i], z = ax[j], inside = Math.abs(x) <= HALF && Math.abs(z) <= HALF;
    h[j * M + i] = inside ? rawHeight(x, z) : -16;
    sPos.push(x, 0, z); sNrm.push(0, 1, 0); sUv.push(inside ? shore(x, z, h[j * M + i]) / 16 : 1, 0);
  }
  for (let j = 0; j < M - 1; j++) for (let i = 0; i < M - 1; i++) {
    const a = j * M + i, b = a + 1, c = a + M, d = c + 1;
    if ([a, b, c, d].every(k => h[k] > 4)) continue; // buried under land
    sIdx.push(a, c, b, b, c, d);
  }
}

// ---------- GLB ----------
const bin = [], views = [], accs = []; let off = 0;
function acc(arr, type, target, minmax) {
  const n = { VEC3: 3, VEC2: 2, SCALAR: 1 }[type], buf = Buffer.from(arr.buffer);
  views.push({ buffer: 0, byteOffset: off, byteLength: buf.length, target }); bin.push(buf); off += buf.length;
  const a = { bufferView: views.length - 1, componentType: arr instanceof Uint32Array ? 5125 : 5126, count: arr.length / n, type };
  if (minmax) { a.min = Array(n).fill(Infinity); a.max = Array(n).fill(-Infinity); arr.forEach((v, i) => { a.min[i % n] = Math.min(a.min[i % n], v); a.max[i % n] = Math.max(a.max[i % n], v); }); }
  accs.push(a); return accs.length - 1;
}
const V = 34962, E = 34963, F = a => new Float32Array(a), U = a => new Uint32Array(a);
const land = { attributes: { POSITION: acc(F(pos), 'VEC3', V, true), NORMAL: acc(F(nrm), 'VEC3', V) }, indices: acc(U(idx), 'SCALAR', E), material: 0 };
const sea = { attributes: { POSITION: acc(F(sPos), 'VEC3', V, true), NORMAL: acc(F(sNrm), 'VEC3', V), TEXCOORD_0: acc(F(sUv), 'VEC2', V) }, indices: acc(U(sIdx), 'SCALAR', E), material: 1 };
const mat = (name, c, r) => ({ name, pbrMetallicRoughness: { baseColorFactor: [...c, 1], metallicFactor: 0, roughnessFactor: r } });
const json = {
  asset: { version: '2.0', generator: 'painterly-unreal/tools/make_glb.mjs' }, scene: 0, scenes: [{ nodes: [0, 1] }],
  nodes: [{ name: 'PC_Land', mesh: 0 }, { name: 'PC_Sea', mesh: 1 }],
  meshes: [{ name: 'PC_Land', primitives: [land] }, { name: 'PC_Sea', primitives: [sea] }],
  materials: [mat('PC_LandPreview', [0.3, 0.35, 0.14], 0.9), mat('PC_SeaPreview', [0.03, 0.22, 0.25], 0.15)],
  buffers: [{ byteLength: off }], bufferViews: views, accessors: accs,
};
let js = Buffer.from(JSON.stringify(json)); js = Buffer.concat([js, Buffer.alloc((4 - js.length % 4) % 4, 32)]);
const chunk = (type, b) => { const h = Buffer.alloc(8); h.writeUInt32LE(b.length, 0); h.writeUInt32LE(type, 4); return Buffer.concat([h, b]); };
const body = Buffer.concat([chunk(0x4E4F534A, js), chunk(0x004E4942, Buffer.concat(bin))]);
const head = Buffer.alloc(12); head.writeUInt32LE(0x46546C67, 0); head.writeUInt32LE(2, 4); head.writeUInt32LE(12 + body.length, 8);
writeFileSync(new URL('../painterly_cliffs.glb', import.meta.url), Buffer.concat([head, body]));

// Values the Unreal script needs. glTF (x, y, z) metres becomes Unreal (x, z, y) centimetres.
const deg = r => +(r * 180 / Math.PI).toFixed(1), g = rawHeight(SPAWN.x, SPAWN.z);
console.log({ landTris: idx.length / 3, seaTris: sIdx.length / 3, mb: +((12 + body.length) / 1e6).toFixed(2),
  spawnUnreal: [SPAWN.x * 100, SPAWN.z * 100, g * 100].map(Math.round), spawnYaw: deg(Math.atan2(STACKS[0][1] - SPAWN.z, STACKS[0][0] - SPAWN.x)),
  landTopCm: Math.round(accs[0].max[1] * 100) });
