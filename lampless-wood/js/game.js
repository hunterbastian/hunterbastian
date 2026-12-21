// Input, riding, the hunt, the lamps, and the story.
const $ = id => document.getElementById(id), KEY = 'lampless-wood';
const TOUCH = matchMedia('(pointer: coarse)').matches, CALM = matchMedia('(prefers-reduced-motion: reduce)').matches;
const STORY = [
  ['The First Lamp', 'It caught as if it had only been waiting to be asked. Red light ran up the great caps, and for the first time in a year the hollow had a ceiling. Under the nearest one sat the old lamplighter, turned to moss where he had stopped to rest. In his lap was a map, and on the map were four more lamps, and beside each one he had written the same word: tomorrow.'],
  ['The Lamp in the Water', 'The giants of the fen did not drown all at once. They walked in slowly, holding the sun above their heads to keep it dry, and when the water closed over the last of them the hands stayed up. The hands are empty now. When the lamp took flame every stone finger bent a little, the way yours do when someone gives back a thing you lent.'],
  ['The Lamp among the Bones', 'Here lies the one who ate the sun. It was not wicked, only cold, and it swallowed the light the way a child swallows a sweet it has been told to share. It died of being warm. The Hollow Men are what was left of its shadow, and they have gone looking for another light to stand behind.'],
  ['The Lamp of the Golden Wood', 'No one has ever been unhappy in the Thicket, which is why no one has ever left it. The columns were people who came to look at the leaves. You are allowed to look, but keep your heels down and your reins short. When the lamp was lit the gold went out of the air for a moment, and you could see how late it was.'],
  ['The Lamp below the Keep', 'The thorns were planted to keep the dark out. They were very well tended, and grew very high, and in the end there was nowhere for the dark to go but in. No one lives in the keep. But when the lamp was lit there was a sound from every window at once, like a house full of sleepers turning over.'],
  ['Morning', 'The five lamps burned, and could see one another. That was all it had ever needed. Something turned over behind the hills, and put one gold hand on the edge of the world, and climbed. The Hollow Men stood where they were in the long grass and became, one by one, only the shadows of trees. The road is still there. You may ride as far as you like.']
];
const G = {
  mode: 'title', t: 0, lit: [], oil: 100, breath: 100, x: 0, z: 0, y: 0, vy: 0, air: 0, h: Math.PI, speed: 0, camYaw: Math.PI, camPitch: 0.16, look: 0, dist: 6.4, region: -1, regionT: 0,
  seen: new Uint8Array(1600), taken: {}, next: 14, kindling: -1, kt: 0, dawn: 0, hurt: 0, dark: 0, flare: 0, flareCd: 0, danger: 0, hints: {}, steer: 0
};
const keys = {}, stick = { x: 0, y: 0, id: null }, drag = { id: null, x: 0, y: 0 };
let R, scene, cam, press, world, horse, rider, uni, wraiths = [], sun, hemi, lamp, lampLight, wisps, flames, beams, motes, embers, burst, snd = new Sound(), last = 0, scale = 1, frames = [], uniS;

// ---- Save: only on this device, a convenience between visits.
const state = () => ({ v: 1, lit: G.lit, x: G.x, z: G.z, h: G.h, oil: G.oil, seen: btoa(String.fromCharCode(...G.seen)) });
const save = () => { try { localStorage.setItem(KEY, JSON.stringify(state())); } catch { } };
const load = () => { try { return JSON.parse(localStorage.getItem(KEY)); } catch { return null; } };
function restore(s) {
  if (!s || !Array.isArray(s.lit)) return false; G.lit = s.lit.filter(i => i >= 0 && i < 5); if (Number.isFinite(s.x + s.z + s.h)) Object.assign(G, { x: s.x, z: s.z, h: s.h, camYaw: s.h }); G.oil = clamp(s.oil || 70, 40, 100);
  try { G.seen.set(Uint8Array.from(atob(s.seen), c => c.charCodeAt(0)).subarray(0, 1600)); } catch { } if (G.lit.length === 5) G.dawn = 1; return true;
}
function fresh() { const p = ROADS[0]; Object.assign(G, { x: p[1][0], z: p[1][1], lit: [], oil: 100, breath: 100, dawn: 0, speed: 0 }); G.h = G.camYaw = Math.atan2(p[3][0] - p[1][0], p[3][1] - p[1][1]); G.seen.fill(0); G.taken = {}; G.hints = {}; }

const say = (el, text, ms) => { el.textContent = text; el.classList.add('show'); clearTimeout(el._t); el._t = setTimeout(() => el.classList.remove('show'), ms); };
const hint = (id, text, ms = 6500) => { if (G.hints[id]) return; G.hints[id] = 1; say($('hint'), text, ms); };
function setMode(m) { G.mode = m; document.body.dataset.mode = m; $('page').hidden = m !== 'page'; $('map').hidden = m !== 'map'; for (const k in keys) keys[k] = false; }

// ---- Setup, in slices so the page stays responsive.
async function boot() {
  const step = async f => { $('bar').firstChild.style.width = f * 100 + '%'; await new Promise(r => setTimeout(r, 16)); };
  if (!window.THREE) { $('status').textContent = 'The drawing library did not load. Check your connection and reload the page.'; return; }
  await step(0.05);
  try { R = new THREE.WebGLRenderer({ canvas: $('view'), antialias: false, powerPreference: 'high-performance' }); if (!R.capabilities.isWebGL2) throw 0; } catch { $('status').textContent = 'This game needs WebGL 2, which this browser has switched off.'; return; }
  R.shadowMap.enabled = true; R.shadowMap.type = THREE.PCFShadowMap; R.toneMapping = THREE.NoToneMapping; R.outputColorSpace = THREE.LinearSRGBColorSpace;
  U.uInk.value = makeInkTexture(); U.uFade.value = TOUCH ? 34 : 48; press = new Press(R, TOUCH ? 2 : 4); scene = new THREE.Scene(); cam = new THREE.PerspectiveCamera(56, 1, 0.15, 600); await step(0.15);
  hemi = new THREE.HemisphereLight(0x8fa796, 0x1c1a14, 1.2); sun = new THREE.DirectionalLight(0xdfe8cf, 3.4); sun.castShadow = true; const sc = sun.shadow.camera; Object.assign(sc, { left: -40, right: 40, top: 40, bottom: -40, near: 1, far: 170 }); sun.shadow.mapSize.setScalar(TOUCH ? 1024 : 2048); sun.shadow.bias = -0.0012; sun.shadow.normalBias = 0.09;
  lamp = new THREE.PointLight(0xffa24c, 50, 26, 1.6); lampLight = new THREE.PointLight(0xffb45e, 0, 60, 1.5); scene.add(hemi, sun, sun.target, lamp, lampLight, makeSky()); motes = makeMotes(TOUCH ? 350 : 800); scene.add(motes);
  horse = new Horse({ coat: rgb(0x7d4a2a), dark: rgb(0x2a1a12), pale: rgb(0x5a4a3c), hair: rgb(0x33211a) }); rider = new Rider(horse); horse.group.rotation.order = 'YXZ'; scene.add(horse.group); await step(0.35);
  uniS = { value: 0 }; uni = new Horse({ coat: rgb(0xe9efe6), dark: rgb(0xc9d2cc), pale: rgb(0xffffff), hair: rgb(0xffffff), glow: 0.1, rim: 0.5, horn: true, self: uniS }); uni.group.visible = false; uni.group.rotation.order = 'YXZ'; scene.add(uni.group); Object.assign(uni, { x: 0, z: 0, h: 0, speed: 0, life: 0, node: 0 }); await step(0.5);
  for (let i = 0; i < 4; i++) { const w = new Wraith(); wraiths.push(w); scene.add(w.group); }
  const quad = new THREE.PlaneGeometry(2, 2), inst = (n, m) => { const o = new THREE.InstancedMesh(quad, m, n); o.frustumCulled = false; o.count = 0; o.renderOrder = 22; scene.add(o); return o; };
  wisps = inst(60, glowMaterial(0xffc46a)); flames = inst(5, glowMaterial(0xffa347, true)); embers = inst(90, glowMaterial(0xff7a35)); embers.p = []; burst = new THREE.Mesh(quad, glowMaterial(0xffb868)); burst.visible = false; scene.add(burst);
  beams = REGIONS.map((r, i) => { const m = new THREE.Mesh(new THREE.CylinderGeometry(0.5, 0.9, 150, 16, 1, true).translate(0, 75, 0), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending, uniforms: { ...U, uA: { value: 0 } }, vertexShader: 'varying vec2 vU; varying vec3 vN, vV; void main(){ vU = uv; vec4 w = modelMatrix * vec4(position, 1.); vN = normal; vV = w.xyz - cameraPosition; gl_Position = projectionMatrix * viewMatrix * w; }', fragmentShader: 'uniform sampler2D uInk; uniform float uA, uT; varying vec2 vU; varying vec3 vN, vV; void main(){ float f = pow(abs(dot(normalize(vN.xz), normalize(vV.xz))), 2.); float l = texture2D(uInk, vec2(vU.x * 2., vU.y * 3. - uT * .02)).r; gl_FragColor = vec4(vec3(1., .62, .26) * f * (.35 + .65 * l) * pow(1. - vU.y, 1.5) * uA, 1.); }' })); m.renderOrder = 21; m.visible = false; scene.add(m); return m; });
  world = new World(scene, TOUCH ? 0 : 1); await step(0.7);
  beams.forEach((b, i) => { const l = world.lampAt[i]; b.position.set(l.fx, l.fy, l.z); });
  const hot = window.claude?.hot, had = restore(hot?.data?.lit ? hot.data : load()); if (!had) fresh(); hot?.snapshot?.(state);
  const total = world.stream(G.x, G.z, 0) || 1; for (let left = total; left > 0;) { left = world.stream(G.x, G.z, 6); await step(0.7 + 0.3 * (1 - left / total)); }
  G.y = height(G.x, G.z); resize(); $('status').hidden = true; $('ride').hidden = false; $('ride').textContent = had ? 'Ride on' : 'Ride out'; $('anew').hidden = !had; if (!TOUCH) $('ride').focus({ preventScroll: true, focusVisible: false });
  $('lamps').innerHTML = '<i></i>'.repeat(5); showLamps(); G.ready = true; last = performance.now(); requestAnimationFrame(loop);
}
function resize() {
  const w = innerWidth, h = innerHeight, pr = Math.min(devicePixelRatio || 1, TOUCH ? 1.6 : 1.5) * scale; R.setPixelRatio(1); R.setSize(Math.round(w * pr), Math.round(h * pr), false); press.size(Math.round(w * pr), Math.round(h * pr));
  cam.aspect = w / h; cam.fov = cam.aspect < 0.8 ? 70 : cam.aspect < 1.2 ? 62 : 54; cam.updateProjectionMatrix(); motes.material.uniforms.uPx.value = h * pr / 520; if (world) world.last.x = 1e9;
}
const showLamps = () => { [...$('lamps').children].forEach((e, i) => e.classList.toggle('lit', G.lit.includes(i))); $('lamps').setAttribute('aria-label', `${G.lit.length} of 5 lamps lit`); };

// ---- Input
const act = {
  start() { if (!G.ready) return; snd.start(); setMode('ride'); G.t0 = G.t; G.region = -1; hint('go', TOUCH ? 'Follow the road through the red caps.' : 'Follow the road through the red caps. Hold Shift to gallop.'); if (!G.lit.length) setTimeout(() => call(true), 5000); },
  map() { if (G.mode === 'ride') { setMode('map'); drawMap(); $('closeMap').focus({ focusVisible: false }); } else if (G.mode === 'map') setMode('ride'); },
  sound() { snd.start(); $('bSound').setAttribute('aria-pressed', snd.toggle()); },
  flare, call: () => call(), jump() { if (G.mode === 'ride' && !G.air && G.speed > 1) { G.vy = 6.6; G.air = 1; } }, kindle: tryKindle
};
addEventListener('keydown', e => {
  if (e.repeat || e.metaKey || e.ctrlKey) return; keys[e.code] = true;
  if (G.mode === 'ride') { if (e.code === 'Space') { e.preventDefault(); act.jump(); } if (e.code === 'KeyF') flare(); if (e.code === 'KeyC') call(); if (e.code === 'KeyE' || e.code === 'Enter') tryKindle(); }
  if (e.code === 'KeyM' || (e.code === 'Escape' && G.mode === 'map')) act.map(); if (e.code === 'KeyN' && G.mode !== 'title') act.sound(); if (e.code === 'Escape' && G.mode === 'page') turn();
  if (/^Arrow/.test(e.code) && G.mode === 'ride') e.preventDefault();
});
addEventListener('keyup', e => keys[e.code] = false); addEventListener('blur', () => { for (const k in keys) keys[k] = false; });
const tap = (id, f) => $(id).addEventListener('click', f), press1 = (id, f) => $(id).addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); f(); });
tap('ride', act.start); tap('anew', async () => { fresh(); try { localStorage.removeItem(KEY); } catch { } beams.forEach(b => b.visible = false); showLamps(); $('anew').hidden = true; $('ride').textContent = 'Ride out'; while (world.stream(G.x, G.z, 8)) await new Promise(r => setTimeout(r)); G.y = height(G.x, G.z); world.last.x = 1e9; });
tap('bMap', act.map); tap('closeMap', act.map); tap('bSound', act.sound); tap('turn', turn); tap('prompt', tryKindle); press1('pFlare', flare); press1('pJump', act.jump); press1('pCall', () => call());
const view = $('view');
view.addEventListener('pointerdown', e => {
  if (G.mode !== 'ride') return; try { view.setPointerCapture(e.pointerId); } catch { }
  if (e.pointerType === 'touch' && e.clientX < innerWidth * 0.45 && stick.id === null) { stick.id = e.pointerId; const b = $('stick'), w = 58; stick.cx = clamp(e.clientX, w + 8, innerWidth); stick.cy = clamp(e.clientY, 0, innerHeight - w - 8); Object.assign(b.style, { left: stick.cx - w + 'px', top: stick.cy - w + 'px', bottom: 'auto' }); }
  else if (drag.id === null) { drag.id = e.pointerId; drag.x = e.clientX; drag.y = e.clientY; }
});
view.addEventListener('pointermove', e => {
  if (e.pointerId === stick.id) { let x = (e.clientX - stick.cx) / 46, y = (e.clientY - stick.cy) / 46; const l = Math.hypot(x, y); if (l > 1) { x /= l; y /= l; } stick.x = x; stick.y = -y; $('stick').firstChild.style.transform = `translate(${x * 40}px, ${y * 40}px)`; }
  else if (e.pointerId === drag.id) { const k = e.pointerType === 'touch' ? 0.0062 : 0.0042; G.camYaw -= (e.clientX - drag.x) * k; G.camPitch = clamp(G.camPitch + (e.clientY - drag.y) * k * 0.7, -0.12, 0.85); drag.x = e.clientX; drag.y = e.clientY; G.look = 1.6; }
});
const drop = e => { if (e.pointerId === stick.id) { stick.id = null; stick.x = stick.y = 0; const b = $('stick'); b.removeAttribute('style'); b.firstChild.style.transform = ''; } if (e.pointerId === drag.id) drag.id = null; };
view.addEventListener('pointerup', drop); view.addEventListener('pointercancel', drop); view.addEventListener('wheel', e => { G.dist = clamp(G.dist + e.deltaY * 0.004, 4.6, 11); }, { passive: true });
addEventListener('resize', () => G.ready && resize()); addEventListener('visibilitychange', () => { if (document.hidden) { save(); snd.ctx?.suspend(); } else if (G.mode !== 'title') snd.ctx?.resume(); last = performance.now(); });
let padB = {};
function readInput() {
  let x = (keys.KeyD || keys.ArrowRight ? 1 : 0) - (keys.KeyA || keys.ArrowLeft ? 1 : 0), y = (keys.KeyW || keys.ArrowUp ? 1 : 0) - (keys.KeyS || keys.ArrowDown ? 1 : 0), run = keys.ShiftLeft || keys.ShiftRight; let m = Math.min(1, Math.hypot(x, y)) * 0.8;
  if (stick.id !== null) { x = stick.x; y = stick.y; const l = Math.hypot(x, y); m = l < 0.12 ? 0 : Math.min(l, 0.8); run = l > 0.96; }
  const p = navigator.getGamepads?.()[0]; if (p) { const [a, b, c, d] = p.axes; if (Math.hypot(a, b) > 0.2) { x = a; y = -b; m = Math.min(0.8, Math.hypot(a, b)); } if (Math.abs(c) > 0.15 || Math.abs(d) > 0.15) { G.camYaw -= c * 0.045; G.camPitch = clamp(G.camPitch + d * 0.025, -0.12, 0.85); G.look = 1.6; } run = run || p.buttons[7]?.pressed || p.buttons[5]?.pressed; [[0, act.jump], [2, flare], [3, () => call()], [1, tryKindle]].forEach(([i, f]) => { const v = p.buttons[i]?.pressed; if (v && !padB[i]) f(); padB[i] = v; }); }
  return { x, y, m, run };
}

// ---- Things the rider can do
function flare() {
  if (G.mode !== 'ride' || G.flareCd > 0) return; if (G.oil < 12) { say($('hint'), 'Too little oil. Gather wisps along the road.', 3000); return; }
  if (G.dawn < 0.5) G.oil -= 10; G.flare = 1; G.flareCd = 1.5; snd.flare(); for (const w of wraiths) if (w.on && !w.dying && Math.hypot(w.x - G.x, w.z - G.z) < 15) { w.dying = 0.01; snd.die(); spray(w.x, w.group.position.y + 1.4, w.z, 16); }
}
function spray(x, y, z, n) { for (let i = 0; i < n; i++) embers.p.push({ x: x + (Math.random() - 0.5), y: y + (Math.random() - 0.5) * 1.8, z: z + (Math.random() - 0.5), vx: (Math.random() - 0.5) * 4, vy: 1 + Math.random() * 3, vz: (Math.random() - 0.5) * 4, a: 1, k: 0.5 + Math.random() }); if (embers.p.length > 90) embers.p.splice(0, embers.p.length - 90); }
function goal() { let b = -1, bd = 1e9; const n = nearestNode(G.x, G.z); G.routes ||= REGIONS.map(routeTo); for (let i = 0; i < 5; i++) if (!G.lit.includes(i) && G.routes[i][n] < bd) { bd = G.routes[i][n]; b = i; } return b; }
const down = (D, n) => NODES[n].adj.reduce((b, v) => D[v] < D[b] ? v : b, n);
function call(quiet) {
  if (G.mode !== 'ride' || uni.life > 0) return; const g = goal(); if (g < 0) { if (!quiet) say($('hint'), 'She is grazing somewhere in the sun.', 3500); return; }
  let n = nearestNode(G.x, G.z); const D = G.routes[g]; for (let i = 0; i < 9; i++) n = down(D, n); uni.D = D; uni.node = n; uni.x = NODES[n].x; uni.z = NODES[n].z; const m = NODES[down(D, n)]; uni.h = Math.atan2(m.x - uni.x, m.z - uni.z) || 0; uni.life = 26; uni.speed = 0; uni.group.visible = true; snd.chime(); hint('uni', 'The unicorn knows the way. Follow her.');
}
function tryKindle() { if (G.mode !== 'ride' || G.near < 0 || G.kindling >= 0) return; G.kindling = G.near; G.kt = 0; snd.kindle(); $('prompt').hidden = true; if ($('prompt') === document.activeElement) $('prompt').blur(); }
function openPage(i) {
  const [t, s] = STORY[i]; $('pageTitle').textContent = t; $('pageText').textContent = s; draw(); const c = $('plate'), g = c.getContext('2d'), V = R.domElement, a = c.width / c.height, w = Math.min(V.width, V.height * a), h = w / a;
  g.globalCompositeOperation = 'source-over'; g.fillStyle = '#e6dcc2'; g.fillRect(0, 0, c.width, c.height); g.drawImage(V, (V.width - w) / 2, (V.height - h) / 2.6, w, h, 0, 0, c.width, c.height);
  const im = g.getImageData(0, 0, c.width, c.height), d = im.data; for (let k = 0; k < d.length; k += 4) { const L = (d[k] * 0.45 + d[k + 1] * 0.45 + d[k + 2] * 0.1) / 255, v = clamp((L - 0.06) * 1.75); d[k] = lerp(34, 232, v); d[k + 1] = lerp(30, 222, v); d[k + 2] = lerp(24, 196, v); } g.putImageData(im, 0, 0);
  G.pageI = i; setMode('page'); $('turn').focus({ preventScroll: true, focusVisible: false });
}
function turn() { if (G.mode !== 'page') return; setMode('ride'); G.kindling = -1; if (G.pageI < 5 && G.lit.length === 5) { G.rising = true; } else if (G.lit.length < 5) say($('hint'), `${['', 'Four lamps are', 'Three lamps are', 'Two lamps are', 'One lamp is'][G.lit.length]} still dark.${TOUCH ? '' : ' Press M for the map, or C to call the unicorn.'}`, 7000); }
function fall() { G.falling = 0.001; snd.hurt(); }

// ---- One step of the ride
function ride(dt) {
  const I = G.falling || G.kindling >= 0 ? { x: 0, y: 0, m: 0 } : readInput(); const galloping = I.run && I.m > 0.3 && G.breath > 1 && !G.blown; let want = I.m * 11; if (galloping) want = 17;
  G.breath = clamp(G.breath + (galloping && G.speed > 10 ? -9 : 15) * dt, 0, 100); if (G.breath < 2) G.blown = true; if (G.breath > 30) G.blown = false;
  const wade = G.y < -0.25; if (wade) want = Math.min(want, 5); G.steer = 0;
  if (I.m > 0.05) { const dir = G.camYaw + Math.atan2(-I.x, I.y), d = angDiff(dir, G.h), turnMax = lerp(3.3, 1.75, clamp(G.speed / 17)); G.steer = clamp(d * 3, -turnMax, turnMax); G.h += G.steer * dt; if (Math.abs(d) > 1.2) want *= 0.45; }
  G.speed += clamp(want - G.speed, -16 * dt, 8.5 * dt);
  const s0 = height(G.x, G.z), px = G.x, pz = G.z; G.x += Math.sin(G.h) * G.speed * dt; G.z += Math.cos(G.h) * G.speed * dt;
  for (const s of world.solids(G.x, G.z)) { const dx = G.x - s.x, dz = G.z - s.z, d = Math.hypot(dx, dz), r = s.r + 0.62; if (d < r && !(G.air && s.h < 1.1 && G.y - s0 > 0.7)) { const k = (r - d) / (d || 1); G.x += dx * k; G.z += dz * k; const into = -(dx * Math.sin(G.h) + dz * Math.cos(G.h)) / (d || 1); if (into > 0) { G.speed = Math.max(Math.min(G.speed, 3), G.speed * (1 - Math.min(1, into * 7 * dt))); const side = dx * Math.cos(G.h) - dz * Math.sin(G.h) < 0 ? -1 : 1; G.x += Math.cos(G.h) * side * into * G.speed * 0.8 * dt; G.z -= Math.sin(G.h) * side * into * G.speed * 0.8 * dt; } } }
  let gy = height(G.x, G.z); const run = Math.hypot(G.x - px, G.z - pz); if (run > 0.001 && (gy - s0) / run > 1.25 && !G.air) { G.x = px; G.z = pz; G.speed *= 0.6; gy = s0; } const r = Math.hypot(G.x, G.z); if (r > EDGE) { G.x *= EDGE / r; G.z *= EDGE / r; }
  gy = Math.max(gy, -0.8); if (G.air) { G.vy -= 16 * dt; G.y += G.vy * dt; if (G.y <= gy && G.vy < 0) { G.y = gy; G.air = 0; snd.hoof(17, wade); } } else G.y = lerp(G.y, gy, 1 - Math.exp(-dt * 18));
  const hits = horse.pose(dt, G.air ? G.speed * 0.4 : G.speed, G.t, G.air ? clamp(0.5 + G.vy * 0.1, 0.15, 1) : 0); for (let i = 0; i < hits && !G.air; i++) snd.hoof(G.speed, wade); rider.pose(dt, G.speed, G.t, horse.phase);
  // Lantern oil
  const lampD = REGIONS.map((_, i) => Math.hypot(G.x - world.lampAt[i].x, G.z - world.lampAt[i].z)), safe = G.lit.some(i => lampD[i] < 26); if (G.dawn < 0.5) G.oil = clamp(G.oil + (safe ? 14 : -0.7) * dt, 0, 100); if (G.oil <= 0 && !G.falling) fall(); if (G.oil < 25) hint('oil', 'The lantern is guttering. Gather wisps, or shelter by a lit lamp.');
  if (G.falling) { G.falling += dt; if (G.falling > 2 && !G.moved) { G.moved = true; const i = G.lit.length ? G.lit.reduce((a, b) => lampD[b] < lampD[a] ? b : a) : -1; if (i >= 0) { G.x = world.lampAt[i].x - 8; G.z = world.lampAt[i].z + 8; } else { G.x = ROADS[0][1][0]; G.z = ROADS[0][1][1]; } G.speed = 0; G.oil = 70; G.y = height(G.x, G.z); for (const w of wraiths) { w.on = false; w.group.visible = false; } while (world.stream(G.x, G.z, 40)); world.last.x = 1e9; say($('hint'), i >= 0 ? 'The lamp kept a place for you.' : 'You wake where the road begins.', 5000); } if (G.falling > 3.6) { G.falling = 0; G.moved = false; } }
  // Wisps
  for (const c of world.active) if (Math.hypot(c.x - G.x, c.z - G.z) < 45) for (const w of c.wisps) if (!G.taken[w.id] && Math.hypot(w.x - G.x, w.z - G.z) < 2.7) { G.taken[w.id] = G.t; G.oil = Math.min(100, G.oil + 13); snd.chime(); spray(w.x, w.y, w.z, 7); hint('wisp', 'A wisp. It feeds the lantern.', 3500); }
  // Lamps
  G.near = -1; lampD.forEach((d, i) => { if (d < 7.5 && !G.lit.includes(i) && G.kindling < 0) G.near = i; }); $('prompt').hidden = G.near < 0; if (G.near >= 0) uni.life = Math.min(uni.life, 1);
  if (G.kindling >= 0) { G.kt += dt; const i = G.kindling; if (G.kt > 0.9 && !G.lit.includes(i)) { G.lit.push(i); showLamps(); const l = world.lampAt[i]; spray(l.fx, l.fy, l.z, 40); for (const w of wraiths) if (w.on && !w.dying) w.dying = 0.01; } if (G.kt > 4.2) { save(); openPage(i); } }
  if (G.rising && G.dawn < 1) { G.dawn = Math.min(1, G.dawn + dt / 9); if (G.dawn >= 1) { G.rising = false; save(); openPage(5); } }
  // Regions
  const w = weights(G.x, G.z), b = w.indexOf(Math.max(...w)); if (b !== G.region && w[b] > 0.6) { G.regionT += dt; if (G.regionT > 0.4) { G.region = b; G.regionT = 0; say($('caption'), REGIONS[b].name, 4200); } } const gi = Math.floor((G.x + 600) / 30), gj = Math.floor((G.z + 600) / 30); for (let j = -2; j <= 2; j++) for (let i = -2; i <= 2; i++) if (i * i + j * j < 6) G.seen[clamp(gj + j, 0, 39) * 40 + clamp(gi + i, 0, 39)] = 1;
  hunt(dt, safe); G.saveT = (G.saveT || 0) + dt; if (G.saveT > 8) { G.saveT = 0; if (!G.falling) save(); }
}
function hunt(dt, safe) {
  let near = 1e9; G.next -= dt * (safe || G.dawn > 0.05 ? 0 : 1); const on = wraiths.filter(w => w.on).length;
  if (G.next < 0 && on < Math.min(4, 1 + G.lit.length)) { G.next = lerp(22, 10, G.lit.length / 5) * (0.7 + Math.random() * 0.6); const w = wraiths.find(w => !w.on), a = G.h + (Math.random() < 0.7 ? (Math.random() - 0.5) * 2.4 : Math.PI + Math.random() - 0.5), d = 34 + Math.random() * 14; if (w) { Object.assign(w, { on: true, x: G.x + Math.sin(a) * d, z: G.z + Math.cos(a) * d, age: 0, dying: 0, cool: 0, v: 0 }); w.group.visible = true; hint('wraith', TOUCH ? 'A Hollow Man. Outride him, or raise the lantern when he is close.' : 'A Hollow Man. Outride him, or press F when he is close.', 6500); } }
  for (const w of wraiths) if (w.on) {
    w.age += dt; const dx = G.x - w.x, dz = G.z - w.z, d = Math.hypot(dx, dz) || 1; near = Math.min(near, w.dying ? 99 : d); const shy = REGIONS.some((_, i) => G.lit.includes(i) && Math.hypot(w.x - world.lampAt[i].x, w.z - world.lampAt[i].z) < 26);
    if (w.dying) { w.dying += dt; w.self = clamp(1 - w.dying / 1.1); if (w.dying > 1.1) { w.on = false; w.group.visible = false; } } else { w.self = clamp(w.age / 1.8); if (d > 85 || shy || G.dawn > 0.05) w.dying = 0.01; w.cool -= dt; const v = w.cool > 0 ? -4 : (9.2 + G.lit.length * 0.5) * (d < 9 ? 1.15 : 1); w.v = lerp(w.v, v, 1 - Math.exp(-dt * 2)); w.x += dx / d * w.v * dt + Math.cos(w.age * 1.3) * dt; w.z += dz / d * w.v * dt; if (d < 1.9 && w.cool <= 0 && !G.falling) { G.oil = Math.max(0, G.oil - 24); G.hurt = 1; G.speed *= 0.5; w.cool = 2.6; snd.hurt(); } }
    const g = w.group; g.position.set(w.x, Math.max(0, height(w.x, w.z)) + 0.25 + Math.sin(w.age * 2) * 0.12, w.z); g.rotation.y = Math.atan2(dx, dz); g.rotation.x = 0.16; g.children[0].material && (w.selfU.value = w.self); w.eyes.forEach(e => e.material.uniforms.uA.value = w.self * 1.5);
  }
  G.danger = lerp(G.danger, clamp(1 - (near - 4) / 30), 1 - Math.exp(-dt * 3));
}
function leadUnicorn(dt) {
  if (uni.life <= 0) { uniS.value = Math.max(0, uniS.value - dt * 1.4); if (uniS.value <= 0) uni.group.visible = false; return; } uni.life -= dt; uniS.value = Math.min(1, uniS.value + dt * 0.9);
  const d = Math.hypot(uni.x - G.x, uni.z - G.z), n = down(uni.D, uni.node), t = NODES[n]; if (n === uni.node || uni.D[n] < 16) { uni.speed = lerp(uni.speed, 0, dt * 2); if (d < 14) uni.life = Math.min(uni.life, 0.5); } else { const want = d > 34 ? 0 : d > 24 ? 6 : 18; uni.speed = lerp(uni.speed, want, 1 - Math.exp(-dt * 1.6)); if (d < 60) uni.life = Math.max(uni.life, d < 40 ? 6 : 0); const a = Math.atan2(t.x - uni.x, t.z - uni.z); uni.h += clamp(angDiff(a, uni.h) * 5, -4, 4) * dt; if (uni.speed > 0.1) { uni.x += Math.sin(a) * uni.speed * dt; uni.z += Math.cos(a) * uni.speed * dt; } if (Math.hypot(t.x - uni.x, t.z - uni.z) < 1.6) uni.node = n; }
  if (d > 95) uni.life = 0; uni.pose(dt, uni.speed, G.t + 5); seat(uni.group, uni.x, Math.max(height(uni.x, uni.z), -0.3), uni.z, uni.h);
}
function seat(g, x, y, z, h, lean = 0, air = 0) { const s = Math.sin(h), c = Math.cos(h), p = air ? 0 : Math.atan2(height(x + s * 0.8, z + c * 0.8) - height(x - s * 0.8, z - c * 0.8), 1.6); g.position.set(x, y, z); g.rotation.y = h; g.rotation.x = lerp(g.rotation.x, -clamp(p, -0.5, 0.5), 0.18); g.rotation.z = lerp(g.rotation.z, lean, 0.1); }

// ---- Light, camera and drawing
const cA = [0, 0, 0], T0 = V3(), T1 = V3(), M4 = new THREE.Matrix4(), DAWN = { fogA: rgb(0x4a4232), fogB: rgb(0xf0bf7e), light: rgb(0xffd9a0), sky: rgb(0xc9b48e) }; let mood = null;
function light(dt) {
  const w = weights(G.x, G.z), k = mood ? 1 - Math.exp(-dt * 0.9) : 1, d = smooth(0, 1, G.dawn), M = { fogD: mixN(w, 'fog') * lerp(1, 0.72, d) * (TOUCH ? 1.25 : 1), fall: mixN(w, 'fall') }; for (const q of ['fogA', 'fogB', 'light', 'sky', 'mote']) M[q] = q === 'mote' ? blend(w, q) : mix3(blend(w, q), mix3(DAWN[q], blend(w, q), 0.22), d);
  if (!mood) mood = M; else for (const q in M) mood[q] = Array.isArray(M[q]) ? mix3(mood[q], M[q], k) : lerp(mood[q], M[q], k);
  U.uFogA.value.setRGB(...mood.fogA); U.uFogB.value.setRGB(...mood.fogB); U.uFogD.value = mood.fogD; U.uDawn.value = d; sun.color.setRGB(...mood.light); sun.intensity = lerp(3.6, 6.2, d); hemi.color.setRGB(...mood.sky); hemi.groundColor.setRGB(...mul3(mood.fogA, 1.6)); hemi.intensity = lerp(1.5, 2.3, d); motes.material.uniforms.uCol.value.setRGB(...mul3(mood.mote, 0.5)); motes.material.uniforms.uFall.value = mood.fall;
  const st = 80 / sun.shadow.mapSize.x, tx = G.x + Math.sin(G.camYaw) * 16, tz = G.z + Math.cos(G.camYaw) * 16; sun.target.position.set(Math.round(tx / st) * st, G.y, Math.round(tz / st) * st); sun.position.copy(sun.target.position).addScaledVector(MOON, 85);
  G.flare = Math.max(0, G.flare - dt * 1.1); G.flareCd -= dt; G.hurt = Math.max(0, G.hurt - dt * 0.9); const o = Math.sqrt(G.oil / 100), fl = 1 + 0.07 * Math.sin(G.t * 11) + 0.05 * Math.sin(G.t * 23); rider.lamp.getWorldPosition(lamp.position); lamp.position.y -= 0.1; lamp.intensity = (6 + 17 * o) * fl * (1 - d * 0.75) + G.flare ** 2 * 420; lamp.distance = 20 + 10 * o + G.flare * 22; rider.flame.scale.setScalar((0.2 + 0.26 * o) * fl + G.flare * 0.8);
  burst.visible = G.flare > 0.01; burst.position.copy(lamp.position); burst.scale.setScalar(2 + (1 - G.flare) * 15); burst.material.uniforms.uA.value = G.flare ** 2 * 0.5; world.water.material.uniforms.uLamp.value.set(lamp.position.x, 0, lamp.position.z, o + G.flare * 4); world.water.position.x = G.x; world.water.position.z = G.z;
  let best = -1, bd = 1e9; flames.count = 0; world.lampAt.forEach((l, i) => { const on = G.lit.includes(i), grow = on ? (G.kindling === i ? smooth(0.9, 2.4, G.kt) : 1) : 0, D = Math.hypot(l.x - G.x, l.z - G.z); beams[i].visible = on; if (!on) return; beams[i].material.uniforms.uA.value = grow * 0.5 * smooth(6, 40, D + (G.kindling === i ? 20 : 0)) * (1 - d * 0.7); M4.makeScale(1.7 * grow, 1.9 * grow, 1).setPosition(l.fx, l.fy + 0.25, l.z); flames.setMatrixAt(flames.count++, M4); if (D < bd) { bd = D; best = i; lampLight.position.set(l.fx, l.fy, l.z); lampLight.intensity = grow * 150 * fl; } }); flames.instanceMatrix.needsUpdate = true; if (best < 0) lampLight.intensity = 0;
  let n = 0; for (const c of world.active) if (Math.hypot(c.x - G.x, c.z - G.z) < 110) for (const w of c.wisps) { if (G.taken[w.id] && G.t - G.taken[w.id] > 240) delete G.taken[w.id]; if (G.taken[w.id] || n >= 60) continue; M4.makeScale(0.75, 0.75, 1).setPosition(w.x + Math.sin(G.t * 0.7 + w.seed) * 0.4, w.y + Math.sin(G.t * 1.3 + w.seed) * 0.25, w.z + Math.cos(G.t * 0.6 + w.seed) * 0.4); wisps.setMatrixAt(n++, M4); } wisps.count = n; wisps.instanceMatrix.needsUpdate = true;
  embers.p = embers.p.filter(e => (e.a -= dt * e.k) > 0); embers.p.forEach((e, i) => { e.x += e.vx * dt; e.y += e.vy * dt; e.z += e.vz * dt; e.vy += dt * 1.2; M4.makeScale(e.a * 0.3, e.a * 0.3, 1).setPosition(e.x, e.y, e.z); embers.setMatrixAt(i, M4); }); embers.count = embers.p.length; embers.instanceMatrix.needsUpdate = true;
  const u = press.out.uniforms; u.uHurt.value = Math.max(G.hurt, G.danger * 0.35); G.dark = lerp(G.dark, G.falling ? (G.falling < 2.4 ? 1.3 : 0) : (1 - smooth(0, 45, G.oil)) * 0.55 * (1 - d), 1 - Math.exp(-dt * 2.5)); u.uDark.value = G.dark;
}
function camera(dt) {
  G.look -= dt; if (G.mode === 'ride' && G.look <= 0 && G.speed > 1) { const d = angDiff(G.h, G.camYaw); if (Math.abs(d) < 2.5) G.camYaw += d * (1 - Math.exp(-dt * 1.5)); G.camPitch = lerp(G.camPitch, 0.15, 1 - Math.exp(-dt * 0.6)); }
  let yaw = G.camYaw, pitch = G.camPitch, dist = G.dist + clamp(G.speed / 17) * 1.5, up = 1.95, side = 0; if (G.mode === 'title') { yaw += CALM ? 0.05 : Math.sin(G.t * 0.12) * 0.16; pitch = 0.1; dist = 8.2; up = cam.aspect < 0.8 ? 0.6 : 1.1; }
  if (G.kindling >= 0) { const l = world.lampAt[G.kindling], k = smooth(0, 1.6, G.kt), a = Math.atan2(l.fx - G.x, l.z - G.z); yaw += angDiff(a, yaw) * k; dist = lerp(dist, 11.5, k); up += 1.4 * k; pitch = lerp(pitch, 0.02, k); }
  T0.set(G.x, G.y + up, G.z); const sx = Math.sin(yaw), cz = Math.cos(yaw); let f = dist; const sol = world.solids(G.x, G.z); for (let q = 1.6; q <= dist; q += 0.4) { const x = T0.x - sx * q, z = T0.z - cz * q; if (sol.some(s => s.r > 0.7 && Math.hypot(s.x - x, s.z - z) < s.r + 0.25)) { f = Math.max(2.6, q - 0.4); break; } }
  G.cd = G.cd ? lerp(G.cd, f, 1 - Math.exp(-dt * (f < G.cd ? 14 : 2.5))) : f; const cp = Math.cos(pitch); T1.set(T0.x - sx * G.cd * cp, T0.y + Math.sin(pitch) * G.cd + 0.35, T0.z - cz * G.cd * cp); T1.y = Math.max(T1.y, Math.max(height(T1.x, T1.z), 0) + 0.7);
  const e = G.camP ? 1 - Math.exp(-dt * 16) : 1; G.camP ||= T1.clone(); if (G.camP.distanceTo(T1) > 30) G.camP.copy(T1); G.camP.lerp(T1, e); cam.position.copy(G.camP); if (!CALM && G.speed > 12) cam.position.y += Math.sin(horse.phase * TAU) * 0.035;
  cam.lookAt(T0.x + sx * 5, T0.y + 0.15 - (G.mode === 'title' && cam.aspect < 0.8 ? 1.2 : 0), T0.z + cz * 5); cam.updateMatrixWorld(); cam.matrixWorldInverse.copy(cam.matrixWorld).invert();
}
function draw() { press.render(scene, cam); }
function tick(dt) {
  G.t += dt; U.uT.value = G.t;
  if (G.mode === 'ride') { ride(dt); leadUnicorn(dt); } else if (G.mode === 'title') { horse.pose(dt, 0, G.t); rider.pose(dt, 0, G.t, 0); }
  seat(horse.group, G.x, G.y, G.z, G.h, -G.steer * 0.05 * clamp(G.speed / 12), G.air); scene.updateMatrixWorld(); light(dt); camera(dt); world.stream(G.x, G.z, 1); world.cull(cam, G.x, G.z);
  $('oilRect').setAttribute('y', 12 + 28 * (1 - G.oil / 100)); $('breath').firstChild.style.transform = `scaleX(${G.breath / 100})`; $('breath').style.opacity = G.breath > 99 ? 0 : 1; snd.update(G.speed, G.mode === 'ride' ? G.danger : 0, G.dawn > 0.5);
}
function loop(now) {
  requestAnimationFrame(loop); if (window.HOLD || document.hidden) return; const ms = now - last; last = now; if (G.mode === 'page' || G.mode === 'map') return;
  tick(Math.min(ms / 1000, 0.05)); draw();
  // Trade resolution for smoothness when the machine is struggling.
  frames.push(ms); if (frames.length >= 50) { const m = frames.sort((a, b) => a - b)[25]; frames = []; const s = clamp(m > 24 ? scale * 0.86 : m < 17.2 && scale < 1 ? scale * 1.06 : scale, 0.5, 1); if (Math.abs(s - scale) > 0.02) { scale = s; resize(); } }
}

// ---- The map, inked on paper as the country is seen
let chartBase = null;
function drawMap() {
  const c = $('chart'), g = c.getContext('2d'), S = c.width, m = v => (v + 600) / 1200 * S, ink = '#2a231b';
  if (!chartBase) {
    chartBase = document.createElement('canvas'); chartBase.width = chartBase.height = S; const b = chartBase.getContext('2d'), r = rng(3); b.fillStyle = '#e2d6b8'; b.fillRect(0, 0, S, S);
    const tint = ['#c8483c', '#6f9a98', '#a79c84', '#cf9a3c', '#8c4a58']; for (let j = 0; j < 100; j++) for (let i = 0; i < 100; i++) { const x = i * 12 - 594, z = j * 12 - 594; if (Math.hypot(x, z) > EDGE) continue; const w = weights(x, z), k = w.indexOf(Math.max(...w)); b.globalAlpha = 0.13 + r() * 0.07; b.fillStyle = tint[k]; b.beginPath(); b.arc(m(x), m(z), 13, 0, TAU); b.fill(); }
    b.globalAlpha = 1; b.strokeStyle = ink; b.lineCap = 'round';
    for (let i = 0; i < 1500; i++) { // little trees, caps, ribs and waves, by region
      const a = r() * TAU, d = Math.sqrt(r()) * (EDGE + 30), x = Math.cos(a) * d, z = Math.sin(a) * d; if (roadDist(x, z) < 11 || REGIONS.some(q => Math.hypot(q.lamp[0] - x, q.lamp[1] - z) < 36)) continue; const w = weights(x, z), k = w.indexOf(Math.max(...w)), X = m(x), Y = m(z), s = r.range(5, 9); b.lineWidth = 1.1; b.fillStyle = '#e2d6b8'; b.beginPath();
      if (d > EDGE - 25) { b.moveTo(X - s * 1.6, Y); b.lineTo(X, Y - s * 2.6); b.lineTo(X + s * 1.6, Y); b.fill(); for (let q = 1; q < 4; q++) { b.moveTo(X + q * s * 0.3, Y - s * 2.6 + q * s * 0.55); b.lineTo(X + q * s * 0.3 - 2, Y - 2); } }
      else if (k === 0) { b.moveTo(X, Y); b.lineTo(X, Y - s); b.moveTo(X - s, Y - s); b.quadraticCurveTo(X, Y - s * 2.3, X + s, Y - s); b.closePath(); b.fillStyle = '#c8483c'; b.fill(); } else if (k === 1) { for (let q = 0; q < 2; q++) { b.moveTo(X - s, Y + q * 4); b.quadraticCurveTo(X - s / 2, Y - 4 + q * 4, X, Y + q * 4); b.quadraticCurveTo(X + s / 2, Y + 4 + q * 4, X + s, Y + q * 4); } }
      else if (k === 2) { b.moveTo(X, Y); b.quadraticCurveTo(X - s, Y - s, X + 2, Y - s * 1.7); b.moveTo(X + 6, Y); b.quadraticCurveTo(X - s + 6, Y - s, X + 8, Y - s * 1.7); } else if (k === 3) { b.moveTo(X, Y); b.lineTo(X, Y - s); b.moveTo(X + s * 0.8, Y - s * 1.5); b.arc(X, Y - s * 1.5, s * 0.8, 0, TAU); } else { b.moveTo(X - s, Y); b.quadraticCurveTo(X, Y - s * 2, X + s, Y); b.moveTo(X - 2, Y - s); b.lineTo(X - 4, Y - s - 5); b.moveTo(X + 3, Y - s); b.lineTo(X + 6, Y - s - 4); } b.stroke();
    }
    b.lineWidth = 7; b.strokeStyle = '#e2d6b8'; const path = () => { for (const p of ROADS) { b.beginPath(); p.forEach(([x, z], i) => i ? b.lineTo(m(x), m(z)) : b.moveTo(m(x), m(z))); b.stroke(); } }; path(); b.lineWidth = 2.2; b.strokeStyle = ink; b.setLineDash([7, 5]); path(); b.setLineDash([]);
  }
  g.globalCompositeOperation = 'source-over'; g.drawImage(chartBase, 0, 0); const veil = document.createElement('canvas'); veil.width = veil.height = S; const v = veil.getContext('2d'); v.fillStyle = '#cdbf9c'; v.fillRect(0, 0, S, S); v.strokeStyle = 'rgba(42,35,27,.33)'; v.lineWidth = 1; v.beginPath(); for (let i = -S; i < S; i += 9) { v.moveTo(i, 0); v.lineTo(i + S, S); } v.stroke();
  v.globalCompositeOperation = 'destination-out'; const cell = S / 40; for (let j = 0; j < 40; j++) for (let i = 0; i < 40; i++) if (G.seen[j * 40 + i]) { const X = (i + 0.5) * cell, Y = (j + 0.5) * cell, q = v.createRadialGradient(X, Y, cell * 0.4, X, Y, cell * 1.35); q.addColorStop(0, '#000'); q.addColorStop(1, 'transparent'); v.fillStyle = q; v.fillRect(X - cell * 1.4, Y - cell * 1.4, cell * 2.8, cell * 2.8); } g.drawImage(veil, 0, 0);
  g.textAlign = 'center'; REGIONS.forEach((q, i) => { const X = m(q.lamp[0]), Y = m(q.lamp[1]), on = G.lit.includes(i); g.fillStyle = on ? '#ffae4a' : '#e2d6b8'; g.strokeStyle = ink; g.lineWidth = 2.5; if (on) for (let k = 0; k < 12; k++) { const a = k / 12 * TAU; g.beginPath(); g.moveTo(X + Math.cos(a) * 17, Y + Math.sin(a) * 17); g.lineTo(X + Math.cos(a) * 25, Y + Math.sin(a) * 25); g.stroke(); } g.beginPath(); g.arc(X, Y, 12, 0, TAU); g.fill(); g.stroke(); g.font = "600 38px 'Grenze Gotisch', Georgia, serif"; g.lineWidth = 8; g.strokeStyle = '#e2d6b8'; g.lineJoin = 'round'; g.strokeText(q.name, X, Y + 58); g.fillStyle = ink; g.fillText(q.name, X, Y + 58); });
  g.save(); g.translate(m(G.x), m(G.z)); g.rotate(-G.h); g.fillStyle = '#c5332d'; g.strokeStyle = '#fff6e6'; g.lineWidth = 3; g.beginPath(); g.moveTo(0, 21); g.lineTo(12, -13); g.lineTo(0, -6); g.lineTo(-12, -13); g.closePath(); g.stroke(); g.fill(); g.restore();
  g.strokeStyle = ink; g.lineWidth = 2; g.strokeRect(16, 16, S - 32, S - 32); g.lineWidth = 6; g.strokeRect(26, 26, S - 52, S - 52);
}
boot();
