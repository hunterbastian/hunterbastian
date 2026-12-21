// The horse (also the unicorn), its rider, and the Hollow Men that hunt them.
const HORSE_JOINTS = { // name: [parent, x, y, z]
  body: [null, 0, 1.28, 0], neck: ['body', 0, 1.42, 0.66], head: ['neck', 0, 2.0, 1.16],
  ...Object.fromEntries([['L', 1], ['R', -1]].flatMap(([n, s]) => [
    ['f1' + n, ['body', s * 0.17, 1.2, 0.52]], ['f2' + n, ['f1' + n, s * 0.16, 0.56, 0.54]], ['f3' + n, ['f2' + n, s * 0.16, 0.18, 0.53]],
    ['h1' + n, ['body', s * 0.17, 1.2, -0.6]], ['h2' + n, ['h1' + n, s * 0.18, 0.88, -0.48]], ['h3' + n, ['h2' + n, s * 0.16, 0.57, -0.78]]]))
};
const JN = Object.keys(HORSE_JOINTS), JI = Object.fromEntries(JN.map((n, i) => [n, i]));

function horseGeometry(coat, dark, pale) {
  const S = [], b = JI, mid = mix3(coat, dark, 0.45);
  S.push(cap([0, 1.25, 0.5], [0, 1.2, 0.02], 0.31, 0.335, b.body, coat, { sx: 0.88 }), cap([0, 1.2, 0.02], [0, 1.3, -0.56], 0.33, 0.33, b.body, coat, { sx: 0.88 }),
    cap([0, 1.42, 0.45], [0, 1.46, -0.45], 0.17, 0.16, b.body, coat), cap([0, 1.16, 0.7], [0, 1.3, 0.66], 0.2, 0.2, b.body, coat),
    cap([0, 1.36, 0.62], [0, 1.72, 0.94], 0.235, 0.155, b.neck, coat, { sx: 0.72 }), cap([0, 1.72, 0.94], [0, 2.02, 1.15], 0.155, 0.115, b.neck, coat, { sx: 0.8 }),
    cap([0, 2.04, 1.19], [0, 1.74, 1.55], 0.115, 0.068, b.head, coat, { sx: 0.85 }), cap([0, 1.94, 1.2], [0, 1.8, 1.4], 0.105, 0.06, b.head, coat, { sx: 0.8 }), cap([0, 1.73, 1.56], [0, 1.69, 1.6], 0.075, 0.066, b.head, dark));
  for (const [n, s] of [['L', 1], ['R', -1]]) {
    S.push(cap([s * 0.065, 2.1, 1.12], [s * 0.085, 2.27, 1.13], 0.034, 0.01, b.head, mid),
      cap([s * 0.17, 1.26, 0.5], [s * 0.17, 0.95, 0.47], 0.17, 0.105, b['f1' + n], coat), cap([s * 0.17, 0.95, 0.47], [s * 0.16, 0.56, 0.54], 0.1, 0.06, b['f1' + n], mid),
      cap([s * 0.16, 0.56, 0.54], [s * 0.16, 0.18, 0.53], 0.056, 0.042, b['f2' + n], dark), cap([s * 0.16, 0.18, 0.53], [s * 0.16, 0.07, 0.58], 0.047, 0.06, b['f3' + n], pale),
      cap([s * 0.15, 1.22, -0.6], [s * 0.18, 0.92, -0.5], 0.225, 0.15, b['h1' + n], coat), cap([s * 0.18, 0.92, -0.5], [s * 0.16, 0.57, -0.78], 0.14, 0.062, b['h2' + n], mid),
      cap([s * 0.16, 0.57, -0.78], [s * 0.16, 0.18, -0.73], 0.058, 0.044, b['h3' + n], dark), cap([s * 0.16, 0.18, -0.73], [s * 0.16, 0.07, -0.68], 0.049, 0.062, b['h3' + n], pale));
  }
  return sculpt(S, 0.036, 0.07, 0, true);
}

class Horse {
  constructor(o) {
    this.group = new THREE.Group(); this.bones = {}; this.phase = 0; this.steps = [0, 0, 0, 0];
    const list = JN.map(n => { const [p, x, y, z] = HORSE_JOINTS[n], b = new THREE.Bone(), q = p ? HORSE_JOINTS[p] : [0, 0, 0, 0]; b.position.set(x - q[1], y - q[2], z - q[3]); this.bones[n] = b; if (p) this.bones[p].add(b); return b; });
    const mat = inkMaterial({ rim: o.rim ?? 0.22, glow: o.glow || 0, gain: 0.6, self: o.self }), geo = horseGeometry(o.coat, o.dark, o.pale);
    const m = this.mesh = new THREE.SkinnedMesh(geo, mat); m.add(this.bones.body); m.bind(new THREE.Skeleton(list)); m.frustumCulled = false; m.castShadow = !o.glow; m.receiveShadow = true; this.group.add(m);
    const r = rng(2), hair = new Geo(), mane = new Geo(), hc = o.hair;
    // Tail: overlapping locks that spread, then gather.
    for (let i = 0; i < 15; i++) { const a = r() * TAU, s = r.range(0.02, 0.1), L = r.range(0.8, 1.12), p = []; for (let j = 0; j <= 8; j++) { const t = j / 8, w = Math.sin(t * 2.6); p.push(V3(Math.cos(a) * s * w * 1.5 + Math.sin(t * 5 + i) * 0.02, 0.17 + 0.06 * Math.sin(t * 5) - t * L + Math.exp(-t * 9) * 0.02, -0.84 - 0.24 * Math.sin(Math.min(t * 2.4, 1.57)) + Math.sin(a) * s * w)); } hair.tube(p, t => 0.052 * Math.sin(Math.pow(1 - t, 0.75) * 2.7 + 0.35) + 0.004, t => mul3(hc, r.range(0.6, 1.25)), { seg: 5, sway: t => t * t * 0.13, us: 3 }); }
    for (let i = 0; i < 30; i++) { const t = i / 29, y = lerp(1.62, 2.13, t), z = lerp(0.5, 1.06, t), s = r() < 0.72 ? 1 : -1, L = r.range(0.24, 0.42) * (1 - t * 0.3), p = [V3(0, y, z), V3(s * 0.09, y + 0.015, z - 0.05), V3(s * 0.155, y - L * 0.5, z - 0.08), V3(s * 0.15, y - L, z - 0.11 + r.range(-0.05, 0.05))].map(q => q.sub(V3(0, 1.42, 0.66))); mane.tube(p, [0.035, 0.036, 0.026, 0.003], mul3(hc, r.range(0.6, 1.25)), { seg: 5, sway: t => t * t * 0.07, us: 3 }); }
    const hm = inkMaterial({ rim: 0.25, glow: o.glow || 0, gain: 0.8, self: o.self }), t = new THREE.Mesh(hair.build(), hm), n = new THREE.Mesh(mane.build(), hm); t.castShadow = n.castShadow = !o.glow;
    this.bones.body.add(t); this.bones.neck.add(n);
    if (o.horn) { const h = new Geo(); h.tube([V3(0, 0.09, 0.08), V3(0, 0.36, 0.24), V3(0, 0.66, 0.42)], (q, th) => 0.032 * (1 - q) * (1 + 0.2 * Math.sin(q * 40 + th)) + 0.002, rgb(0xfff4d8), { seg: 8 }); this.bones.head.add(new THREE.Mesh(h.build(), inkMaterial({ glow: 1.6, gain: 0.2, self: o.self }))); }
  }
  // speed in m/s; returns how many hooves landed this frame.
  pose(dt, speed, t, air = 0) {
    const B = this.bones, G = smooth(9.5, 13.5, speed), amp = smooth(0.1, 3, speed) * lerp(0.44, 0.74, G) * (1 - air * 0.4), walk = 1 - smooth(3, 5, speed);
    this.phase = (this.phase + dt * speed / lerp(lerp(1.5, 2.9, smooth(1, 6, speed)), 6.1, G)) % 1; let hits = 0;
    const off = { fL: lerp(0, 0.5, G) + walk * 0.25, fR: lerp(0.5, 0.63, G) + walk * 0.25, hL: lerp(0.5, 1, G), hR: lerp(0, 0.12, G) };
    Object.keys(off).forEach((k, i) => {
      const n = k[1], p = (this.phase + off[k]) % 1, a = p * TAU, sw = Math.sin(a), fl = Math.max(0, Math.cos(a)) * amp, front = k[0] === 'f';
      if (speed > 0.6 && this.steps[i] < 0.28 && p >= 0.28) hits++; this.steps[i] = p;
      if (front) { B['f1' + n].rotation.x = -amp * sw * 0.92 - fl * 0.35 - air * 0.6; B['f2' + n].rotation.x = fl * 1.9 + air * 1.2; B['f3' + n].rotation.x = fl * 1.1 + Math.max(0, -sw) * amp * 0.3; }
      else { B['h1' + n].rotation.x = -amp * sw * 0.82 - fl * 0.45 + air * 0.5; B['h2' + n].rotation.x = fl * 1.15 + amp * 0.1; B['h3' + n].rotation.x = -fl * 0.95 + Math.max(0, -sw) * amp * 0.25; }
    });
    const c = this.phase * TAU, idle = 1 - smooth(0, 2, speed);
    B.body.position.y = 1.28 + amp * lerp(0.045 * Math.sin(c * 2), 0.11 * Math.sin(c + 0.6), G) + idle * Math.sin(t * 1.4) * 0.006;
    B.body.rotation.x = G * 0.085 * Math.sin(c + 2.2) - air * 0.12; B.body.rotation.z = (1 - G) * amp * 0.05 * Math.sin(c);
    B.neck.rotation.x = 0.1 + lerp(0.05 * Math.sin(c * 2 + 1) * amp, -0.13 * Math.sin(c + 2.2), G) + G * 0.22 + idle * (0.05 * Math.sin(t * 0.5) + 0.12 * smooth(0.6, 1, Math.sin(t * 0.23)));
    B.neck.rotation.y = idle * 0.16 * Math.sin(t * 0.37); B.head.rotation.x = -0.05 - G * 0.24 + idle * 0.06 * Math.sin(t * 0.8);
    return hits;
  }
}

class Rider {
  constructor(horse) {
    const g = this.group = new THREE.Group(); horse.bones.body.add(g); // origin at the horse's back
    const cloth = this.cloth = rgb(0x4d6152), skin = rgb(0xa58468), leather = rgb(0x5b3a24), boot = rgb(0x2c211a), S = [], mat = inkMaterial({ rim: 0.24, gain: 0.6 });
    const tack = new Geo(), blanket = rgb(0x7c1f22), trim = rgb(0xb08a45);
    // Saddle cloth, curved over the barrel.
    const s0 = tack.n, A = 14, L = 6; for (let j = 0; j <= L; j++) for (let i = 0; i <= A; i++) { const a = lerp(-1.95, 1.95, i / A), e = j === 0 || j === L || i < 1 || i > A - 1, z = lerp(0.24, -0.42, j / L); tack.v(Math.sin(a) * 0.325, -0.06 + Math.cos(a) * 0.40 + 0.0, z, e ? trim : mul3(blanket, 0.85 + 0.25 * ((i + j) % 2)), a * 0.4, z); }
    for (let j = 0; j < L; j++) for (let i = 0; i < A; i++) { const o = s0 + j * (A + 1) + i; tack.quad(o, o + A + 1, o + A + 2, o + 1); }
    tack.tube([V3(0, 0.37, 0.22), V3(0, 0.35, 0.05), V3(0, 0.36, -0.18), V3(0, 0.45, -0.3)], [0.1, 0.13, 0.15, 0.07], leather, { seg: 10 });
    for (const s of [-1, 1]) { tack.tube([V3(s * 0.33, 0.2, -0.32), V3(s * 0.4, 0.05, -0.33), V3(s * 0.36, -0.12, -0.33)], [0.08, 0.13, 0.07], mul3(leather, 0.8), { seg: 8 }); tack.tube([V3(0, 0.3, 0.44), V3(s * 0.2, 0.2, 0.62), V3(s * 0.12, -0.05, 0.84), V3(0, -0.1, 0.88)], 0 || [0.014, 0.014, 0.014, 0.014], leather, { seg: 5 }); }
    const tm = new THREE.Mesh(tack.build(), inkMaterial({ side: THREE.DoubleSide, rim: 0.2 })); tm.castShadow = true; g.add(tm);
    const top = this.top = new THREE.Group(); top.position.y = 0.42; g.add(top);
    S.push(cap([0, 0.06, -0.06], [0, 0.42, -0.02], 0.17, 0.2, 0, cloth, { sx: 1.1 }), cap([-0.17, 0.5, -0.02], [0.17, 0.5, -0.02], 0.11, 0.11, 0, cloth), cap([0, 0.55, 0], [0, 0.74, 0.02], 0.1, 0.145, 0, cloth), cap([0, 0.79, 0.0], [0, 0.86, -0.07], 0.15, 0.1, 0, cloth), cap([0, 0.84, -0.09], [0, 0.72, -0.22], 0.08, 0.035, 0, cloth),
      cap([0, 0.72, 0.13], [0, 0.76, 0.12], 0.075, 0.07, 0, skin),
      cap([0.19, 0.48, 0], [0.27, 0.22, 0.12], 0.075, 0.06, 0, cloth), cap([0.27, 0.22, 0.12], [0.1, 0.12, 0.36], 0.06, 0.045, 0, cloth), cap([0.1, 0.12, 0.36], [0.07, 0.12, 0.41], 0.05, 0.045, 0, leather),
      cap([-0.19, 0.48, 0], [-0.36, 0.4, 0.12], 0.075, 0.06, 0, cloth), cap([-0.36, 0.4, 0.12], [-0.47, 0.6, 0.3], 0.06, 0.045, 0, cloth), cap([-0.47, 0.6, 0.3], [-0.49, 0.65, 0.33], 0.05, 0.045, 0, leather));
    for (const s of [-1, 1]) S.push(cap([s * 0.12, 0.02, -0.04], [s * 0.36, -0.12, 0.26], 0.12, 0.085, 0, mul3(cloth, 0.7)), cap([s * 0.36, -0.12, 0.26], [s * 0.39, -0.52, 0.12], 0.08, 0.06, 0, boot), cap([s * 0.39, -0.55, 0.12], [s * 0.39, -0.59, 0.28], 0.055, 0.045, 0, boot));
    const b = new THREE.Mesh(sculpt(S, 0.032, 0.05), mat); b.castShadow = true; b.receiveShadow = true; top.add(b);
    // Lantern on a short staff, held out to the side.
    const st = new Geo(); st.tube([V3(-0.46, 0.2, 0.22), V3(-0.49, 0.66, 0.33), V3(-0.53, 1.12, 0.45), V3(-0.55, 1.22, 0.56), V3(-0.55, 1.17, 0.66)], [0.018, 0.018, 0.016, 0.014, 0.01], leather, { seg: 6 }); const sm = new THREE.Mesh(st.build(), mat); sm.castShadow = true; top.add(sm);
    const l = this.lamp = new THREE.Group(); l.position.set(-0.55, 1.17, 0.66); top.add(l);
    const lg = new Geo(); lg.lathe([[0.01, 0], [0.03, -0.05], [0.1, -0.1], [0.075, -0.115]], 8, () => mul3(IRON, 2)); lg.lathe([[0.01, -0.3], [0.09, -0.3], [0.07, -0.34], [0.01, -0.35]], 8, () => mul3(IRON, 2));
    for (let i = 0; i < 4; i++) { const a = i / 4 * TAU + 0.6; lg.tube([V3(Math.cos(a) * 0.07, -0.1, Math.sin(a) * 0.07), V3(Math.cos(a) * 0.078, -0.31, Math.sin(a) * 0.078)], [0.007, 0.007], IRON, { seg: 4 }); } l.add(new THREE.Mesh(lg.build(), mat));
    this.flame = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), glowMaterial(0xffa040, true)); this.flame.position.y = -0.2; this.flame.scale.setScalar(0.42); l.add(this.flame);
    // Cloak, reshaped every frame.
    this.W = 12; this.H = 13; const cg = new Geo(); for (let j = 0; j <= this.H; j++) for (let i = 0; i <= this.W; i++) cg.v(0, 0, 0, mul3(cloth, (0.8 + 0.35 * Math.pow(Math.sin(i / this.W * Math.PI * 4), 2)) * (j === this.H ? 0.6 : 1)), i / this.W * 1.1, j / this.H * 1.2);
    for (let j = 0; j < this.H; j++) for (let i = 0; i < this.W; i++) { const o = j * (this.W + 1) + i; cg.quad(o, o + 1, o + this.W + 2, o + this.W + 1); }
    this.cape = new THREE.Mesh(cg.build(), inkMaterial({ side: THREE.DoubleSide, rim: 0.24, gain: 0.7 })); this.cape.castShadow = true; this.cape.frustumCulled = false; top.add(this.cape); this.lift = 0;
  }
  pose(dt, speed, t, phase) {
    const f = clamp(speed / 17), P = this.cape.geometry.attributes.position; this.lift = lerp(this.lift, f, 1 - Math.exp(-dt * 3)); const l = this.lift;
    this.top.rotation.x = 0.03 + l * 0.32 + Math.sin(phase * TAU + 1) * 0.03 * f; this.top.position.y = 0.42 + Math.abs(Math.sin(phase * TAU)) * 0.035 * f;
    this.lamp.rotation.z = Math.sin(t * 2.1) * 0.06 + Math.sin(phase * TAU) * 0.25 * f; this.lamp.rotation.x = -this.top.rotation.x - l * 0.35 + Math.sin(phase * TAU * 2) * 0.12 * f;
    for (let j = 0; j <= this.H; j++) for (let i = 0; i <= this.W; i++) {
      const v = j / this.H, u = i / this.W * 2 - 1, neck = Math.exp(-v * 16), w = (0.245 + v * lerp(0.26, 0.3, l)) * (1 - neck * 0.55), a = u * lerp(1.75, 1.25, v * (0.4 + l * 0.6));
      const wave = Math.sin(v * 7 - t * (3 + l * 9) + u * 1.6) * v * (0.025 + l * 0.1) + Math.sin(u * 9 + v * 2) * 0.022 * v;
      const back = (0.15 + v * lerp(0.36, 1.1, l)) * (1 - neck * 0.35) + wave, y = 0.6 + neck * 0.09 - v * lerp(0.84, 0.62, l) - Math.abs(u) * v * lerp(0.3, 0.05, l) + l * wave * 1.4 - Math.pow(Math.abs(u), 3) * 0.06;
      P.setXYZ(j * (this.W + 1) + i, Math.sin(a) * w, y, -Math.cos(a) * back + (1 - Math.cos(a)) * 0.04);
    }
    P.needsUpdate = true; this.cape.geometry.computeVertexNormals();
  }
}

// The Hollow Men: empty robes with coals for eyes.
class Wraith {
  constructor() {
    const g = this.group = new THREE.Group(), geo = new Geo(), c = rgb(0x23262a), r = rng(8);
    geo.lathe([[0.02, 2.75], [0.17, 2.68], [0.27, 2.45], [0.24, 2.2], [0.46, 2.02], [0.5, 1.6], [0.52, 1], [0.7, 0.4], [0.95, 0.02]], 28, (t, th) => mul3(c, 0.7 + 0.6 * Math.pow(Math.sin(th * 7), 2)), { us: 5, warp: (th, t) => ({ r: 1 + 0.16 * t * Math.sin(th * 7) + 0.05 * Math.sin(th * 13), y: t > 0.95 ? 0.32 * Math.sin(th * 5) + 0.2 * Math.sin(th * 11) : 0 }) });
    for (const s of [-1, 1]) geo.tube([V3(s * 0.4, 1.95, 0), V3(s * 0.66, 1.6, 0.3), V3(s * 0.5, 1.5, 0.85), V3(s * 0.46, 1.42, 1.05)], (t, th) => 0.13 + 0.1 * Math.sin(t * 2.6) * (Math.sin(th) < 0 ? 1.8 : 1), c, { seg: 9 });
    for (const s of [-1, 1]) for (let i = 0; i < 4; i++) { const x = s * 0.46 + (i - 1.5) * 0.055; geo.tube([V3(x, 1.44, 1), V3(x * 1.05, 1.47, 1.18), V3(x * 1.08, 1.34, 1.36)], [0.02, 0.016, 0.003], BONE, { seg: 4 }); }
    this.selfU = { value: 1 }; const m = new THREE.Mesh(geo.build(), inkMaterial({ side: THREE.DoubleSide, rim: 0.5, gain: 0.8, self: this.selfU })); m.castShadow = true; g.add(m);
    const hollow = new THREE.Mesh(new THREE.SphereGeometry(0.2, 12, 10), new THREE.MeshBasicMaterial({ color: 0x020302 })); hollow.position.set(0, 2.42, 0.13); hollow.scale.set(0.9, 1.1, 0.8); g.add(hollow);
    this.eyes = [-1, 1].map(s => { const e = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), glowMaterial(0xff3a1c)); e.position.set(s * 0.078, 2.45, 0.36); e.scale.setScalar(0.1); g.add(e); return e; });
    this.on = false; g.visible = false; this.age = 0; this.dying = 0;
  }
}
