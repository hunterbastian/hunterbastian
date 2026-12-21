// The engraving look: stroke texture, inked surface material, sky, water, light shafts and the final print pass.
const MOON = new THREE.Vector3(-0.42, 0.46, -0.78).normalize();
const U = {
  uInk: { value: null }, uT: { value: 0 }, uMoon: { value: MOON },
  uFogA: { value: new THREE.Color(0x141c18) }, uFogB: { value: new THREE.Color(0x7d9484) },
  uFogD: { value: 0.0095 }, uDawn: { value: 0 }, uFade: { value: 46 }
};

function makeInkTexture() {
  const S = 512, a = new Float32Array(S * S), rnd = rng(77);
  // Value noise that repeats at the edges, stretched along y so it reads as strokes.
  const grid = (fx, fy) => {
    const g = Float32Array.from({ length: fx * fy }, rnd);
    return (x, y) => {
      x *= fx; y *= fy; const i = Math.floor(x), j = Math.floor(y), u = fade(x - i), v = fade(y - j);
      const q = (p, r) => g[((p % fx) + fx) % fx + fx * (((r % fy) + fy) % fy)];
      return lerp(lerp(q(i, j), q(i + 1, j), u), lerp(q(i, j + 1), q(i + 1, j + 1), u), v);
    };
  };
  const w1 = grid(5, 5), w2 = grid(11, 9), s1 = grid(96, 7), s2 = grid(150, 15), s3 = grid(44, 5), c1 = grid(6, 6), c2 = grid(17, 17), c3 = grid(40, 40), f = grid(256, 256);
  for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
    const u = x / S, v = y / S, wx = u + (w1(u, v) - 0.5) * 0.09 + (w2(u, v) - 0.5) * 0.022;
    const line = Math.abs(((wx * 58) % 1 + 1) % 1 - 0.5) * 2;
    a[y * S + x] = line * 0.42 + s1(wx, v) * 0.5 + s2(wx, v) * 0.34 + s3(wx, v) * 0.3;
  }
  // Spread values evenly so a threshold at t leaves exactly t of the paper bare.
  const order = Uint32Array.from(a.keys()).sort((p, q) => a[p] - a[q]), d = new Uint8Array(S * S * 4);
  order.forEach((p, i) => d[p * 4] = i / order.length * 255);
  for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
    const o = (y * S + x) * 4, u = x / S, v = y / S;
    d[o + 1] = 255 * clamp((c1(u, v) * 0.5 + c2(u, v) * 0.32 + c3(u, v) * 0.18 - 0.5) * 1.7 + 0.5);
    d[o + 2] = 255 * f(u, v); d[o + 3] = 255;
  }
  const t = new THREE.DataTexture(d, S, S, THREE.RGBAFormat);
  t.wrapS = t.wrapT = THREE.RepeatWrapping; t.magFilter = THREE.LinearFilter; t.minFilter = THREE.LinearMipmapLinearFilter;
  t.generateMipmaps = true; t.anisotropy = 4; t.needsUpdate = true;
  return t;
}

const FOG_GLSL = `
uniform sampler2D uInk; uniform float uT, uFogD, uDawn, uFade; uniform vec3 uMoon, uFogA, uFogB;
vec3 fogCol(vec3 rd){
  float m = max(dot(rd, uMoon) * .5 + .5, 0.);
  return mix(uFogA, uFogB, pow(m, 3.5) * .85 + .15 * smoothstep(-.1, .35, rd.y));
}
float fogAmt(float d, float y){ return 1. - exp(-pow(d * uFogD * (1. + .8 * exp(-max(y, 0.) * .11)), 1.7)); }
`;
const INK_GLSL = `
vec3 engrave(vec3 col, vec2 s, float d, float gain){
  float lod = log2(max(d, 1.6) * .19), f = floor(lod), e = exp2(-f);
  float h = mix(texture2D(uInk, s * e).r, texture2D(uInk, s * e * .5).r, lod - f);
  float cr = texture2D(uInk, vec2(s.y, -s.x) * e * .8 + .31).r;
  float n = texture2D(uInk, s * .09).g;
  float L = dot(col, vec3(.3, .59, .11));
  float t = clamp(1. - exp(-pow(L * 7., .72)), 0., 1.) + (n - .5) * .22;
  float ink = smoothstep(t - .2, t + .2, h), dark = smoothstep(t * 2., t * 2. + .35, cr);
  col /= 1. + max(max(col.r, max(col.g, col.b)) - .22, 0.) * 1.5;
  col *= mix(1. + gain, .2, ink) * mix(1., .55, dark);
  return col + vec3(.0035, .006, .005) * (1. - ink);
}
`;

// Lambert lighting from three.js, then redrawn as ink strokes and sunk into fog.
function inkMaterial(o = {}) {
  const m = new THREE.MeshLambertMaterial({ vertexColors: true, side: o.side ?? THREE.FrontSide, map: o.map || null, alphaTest: o.map ? 0.38 : 0 });
  m.onBeforeCompile = sh => {
    Object.assign(sh.uniforms, U, { uGlow: { value: o.glow || 0 }, uSelf: o.self || { value: 1 } });
    sh.vertexShader = sh.vertexShader
      .replace('#include <common>', `#include <common>
        attribute vec2 aux; varying vec2 vS; varying vec3 vW; varying float vTint; uniform float uT, uFade;`)
      .replace('#include <color_vertex>', `vColor = color; vTint = aux.y;
        #ifdef USE_INSTANCING_COLOR
          vColor *= mix(vec3(1.), instanceColor, aux.y);
        #endif`)
      .replace('#include <project_vertex>', `
        vec4 wp = vec4(transformed, 1.);
        #ifdef USE_INSTANCING
          ${o.shrink ? `float far = distance((modelMatrix * instanceMatrix[3]).xyz, cameraPosition); wp.xyz *= smoothstep(uFade, uFade * .62, far);` : ''}
          wp = instanceMatrix * wp;
        #endif
        wp = modelMatrix * wp;
        float gust = sin(uT * 1.1 + wp.x * .13 + wp.z * .09) * .6 + sin(uT * 2.7 + wp.x * .5 + wp.y * .8) * .4;
        wp.xz += vec2(.8, .5) * gust * aux.x;
        vW = wp.xyz; vS = uv;
        vec4 mvPosition = viewMatrix * wp; gl_Position = projectionMatrix * mvPosition;`);
    sh.fragmentShader = sh.fragmentShader
      .replace('#include <common>', `#include <common>
        varying vec2 vS; varying vec3 vW; varying float vTint; uniform float uGlow, uSelf; ${FOG_GLSL} ${INK_GLSL}`)
      .replace('#include <normal_fragment_begin>', o.soft
        ? 'float faceDirection = 1.; vec3 normal = normalize(vNormal); vec3 nonPerturbedNormal = normal;' : '#include <normal_fragment_begin>')
      .replace('#include <fog_fragment>', `{
        if (uSelf < .99 && texture2D(uInk, vS * 1.7).g * .6 + texture2D(uInk, vS * 5.).b * .4 > uSelf * 1.1) discard;
        vec3 rd = vW - cameraPosition; float d = length(rd); rd /= d; vec3 col = gl_FragColor.rgb;
        ${o.ground ? `
        float pn = texture2D(uInk, vW.xz * .043).g + (texture2D(uInk, vW.xz * .21).g - .5) * .7;
        float path = smoothstep(.42, .62, vTint * .95 + (pn - .5) * .75);
        float rut = texture2D(uInk, vW.xz * .11 + 3.).g;
        vec3 dirt = vec3(.25, .135, .062) * (.35 + rut * 1.0);
        col = mix(col * (.55 + pn * .9), dirt * dot(gl_FragColor.rgb, vec3(3.4)), path * .85);` : ''}
        ${o.soft ? 'col += diffuseColor.rgb * uFogB * pow(max(dot(rd, uMoon), 0.), 4.) * .55;' : ''}
        float rim = pow(1. - abs(dot(normal, normalize(vViewPosition))), 3.);
        col += diffuseColor.rgb * uGlow + rim * uFogB * ${(o.rim ?? 0.1).toFixed(3)};
        col = engrave(col, ${o.world ? 'vW.xz * 1.1 + (texture2D(uInk, vW.xz * .012).g - .5) * 3.' : 'vS'}, d, ${(o.gain ?? 0.5).toFixed(2)});
        gl_FragColor.rgb = mix(col, fogCol(rd), fogAmt(d, vW.y));
      }`);
  };
  m.customProgramCacheKey = () => JSON.stringify([o.shrink, o.ground, o.soft, o.rim, o.world, o.gain, !!o.map]);
  return m;
}

function makeSky() {
  const m = new THREE.ShaderMaterial({
    side: THREE.BackSide, depthWrite: false, uniforms: U,
    vertexShader: 'varying vec3 vD; void main(){ vD = position; vec4 p = projectionMatrix * mat4(mat3(viewMatrix)) * vec4(position, 1.); gl_Position = p.xyww; }',
    fragmentShader: `varying vec3 vD; ${FOG_GLSL}
    void main(){
      vec3 rd = normalize(vD); vec3 col = fogCol(rd);
      vec3 mx = normalize(cross(uMoon, vec3(0., 1., 0.))), my = cross(mx, uMoon);
      float mu = dot(rd, uMoon), r = acos(clamp(mu, -1., 1.)); float an = atan(dot(rd, my), dot(rd, mx));
      col = mix(col, uFogA * .55, smoothstep(.05, .75, rd.y) * (1. - pow(max(mu, 0.), 3.)));
      // Rays cut outward from the disc, the way an engraver draws glory.
      float ray = texture2D(uInk, vec2(an / 6.2831853 * 5., r * .7)).r, ray2 = texture2D(uInk, vec2(an / 6.2831853 * 2., r * .2)).g;
      float glow = exp(-r * 2.6);
      col += uFogB * glow * (.35 + .75 * smoothstep(.75 - glow * .6, .95 - glow * .4, ray2 * .6 + ray * .5));
      vec2 q = rd.xz / max(rd.y + .18, .05);
      float c = texture2D(uInk, q * .06 + uT * .0006).g * .65 + texture2D(uInk, q * .17 - uT * .001).g * .35;
      float cl = smoothstep(.45, .7, c) * smoothstep(.02, .25, rd.y), ln = texture2D(uInk, vec2(rd.y * 3.2 + c * .5, an * .12)).r;
      col = mix(col, uFogA * .5 + uFogB * .5 * pow(max(mu, 0.), 6.), cl * .7);
      col *= mix(1., .72 + .5 * step(ln, .35 + glow), smoothstep(-.05, .2, rd.y));
      float disc = smoothstep(.092, .087, r), cr = texture2D(uInk, vec2(dot(rd, mx), dot(rd, my)) * 2.1 + .2).g;
      vec3 moon = mix(vec3(1.05, 1.1, .92), vec3(1.7, 1.15, .6), uDawn) * (.62 + cr * .75);
      col = mix(col, moon * (1. - cl * .55), disc);
      // Two ranges of far hills.
      float az = atan(rd.x, rd.z) / 6.2831853;
      float h1 = texture2D(uInk, vec2(az * 3., .3)).g * .2 + texture2D(uInk, vec2(az * 9., .7)).g * .05 - .02;
      float h2 = texture2D(uInk, vec2(az * 5., .1)).g * .12 + texture2D(uInk, vec2(az * 21., .5)).g * .03 - .03;
      col = mix(col, mix(uFogA * .7, fogCol(rd), .62), smoothstep(h1 + .004, h1 - .004, rd.y));
      col = mix(col, mix(uFogA * .6, fogCol(rd), .4), smoothstep(h2 + .004, h2 - .004, rd.y));
      gl_FragColor = vec4(col, 1.);
    }`
  });
  const s = new THREE.Mesh(new THREE.SphereGeometry(10, 48, 32), m);
  s.frustumCulled = false; s.renderOrder = 5; return s;
}

function makeWater() {
  const m = new THREE.ShaderMaterial({
    uniforms: { ...U, uLamp: { value: new THREE.Vector4() } },
    vertexShader: 'varying vec3 vW; void main(){ vec4 w = modelMatrix * vec4(position, 1.); vW = w.xyz; gl_Position = projectionMatrix * viewMatrix * w; }',
    fragmentShader: `varying vec3 vW; uniform vec4 uLamp; ${FOG_GLSL}
    void main(){
      vec3 rd = vW - cameraPosition; float d = length(rd); rd /= d;
      float r1 = texture2D(uInk, vW.xz * .05 + uT * .008).g, r2 = texture2D(uInk, vW.zx * .13 - uT * .012).g;
      vec3 n = normalize(vec3((r1 - .5) * .22, 1., (r2 - .5) * .22)); vec3 rf = reflect(rd, n);
      float fr = .06 + .94 * pow(1. - max(dot(-rd, n), 0.), 4.);
      vec3 col = mix(uFogA * .25, fogCol(rf) * .8, fr) + uFogB * pow(max(dot(rf, uMoon), 0.), 90.) * 2.;
      float s = max(d, 3.) * .06, f = exp2(-floor(log2(s)));
      float ln = texture2D(uInk, vec2(vW.z * .9, vW.x * .22) * f * .6 + r1 * .08).r;
      float li = smoothstep(.5 + fr * .6, .1 + fr * .6, ln); col *= .7 + .75 * li;
      vec2 l = vW.xz - uLamp.xz; col += vec3(1., .5, .16) * uLamp.w * .35 / (1. + dot(l, l) * .12) * (.15 + .5 * li);
      gl_FragColor = vec4(mix(col, fogCol(rd), fogAmt(d, 0.)), 1.);
    }`
  });
  const w = new THREE.Mesh(new THREE.PlaneGeometry(700, 700, 1, 1).rotateX(-Math.PI / 2), m);
  w.frustumCulled = false; return w;
}

// Slanting shafts of moonlight, drawn as soft cards that turn to face the rider.
function makeShaftMaterial() {
  return new THREE.ShaderMaterial({
    transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide, uniforms: U,
    vertexShader: `varying vec2 vU; varying float vD, vSeed; uniform vec3 uMoon;
    void main(){
      vec3 o = (modelMatrix * instanceMatrix[3]).xyz; float w = length(instanceMatrix[0].xyz), h = length(instanceMatrix[1].xyz);
      vec3 to = normalize(cameraPosition - o), side = normalize(cross(uMoon, to));
      vec3 p = o + side * position.x * w * (1. - uv.y * .25) + uMoon * (position.y + .5) * h;
      vU = uv; vD = distance(o.xz, cameraPosition.xz); vSeed = fract(o.x * .37 + o.z * .71);
      gl_Position = projectionMatrix * viewMatrix * vec4(p, 1.);
    }`,
    fragmentShader: `varying vec2 vU; varying float vD, vSeed; ${FOG_GLSL}
    void main(){
      float x = vU.x * 2. - 1., e = pow(max(1. - x * x, 0.), 2.);
      float s = texture2D(uInk, vec2(vU.x * .16 + vSeed, vU.y * .04 + uT * .003)).g, l = texture2D(uInk, vec2(vU.x * .55 + vSeed, vU.y * .5)).r;
      float a = e * smoothstep(0., .12, vU.y) * smoothstep(1., .5, vU.y) * smoothstep(.3, .75, s) * (.65 + .35 * l);
      a *= smoothstep(4., 16., vD) * smoothstep(130., 60., vD);
      gl_FragColor = vec4((uFogB * .55 + mix(vec3(.05, .06, .04), vec3(.35, .2, .06), uDawn)) * a * .75, 1.);
    }`
  });
}

// Drifting specks (pollen, ash, spores) that wrap round the camera.
function makeMotes(count) {
  const g = new THREE.BufferGeometry(), r = rng(5), p = new Float32Array(count * 3), s = new Float32Array(count);
  for (let i = 0; i < count; i++) { p[i * 3] = r(); p[i * 3 + 1] = r(); p[i * 3 + 2] = r(); s[i] = r(); }
  g.setAttribute('position', new THREE.BufferAttribute(p, 3)); g.setAttribute('seed', new THREE.BufferAttribute(s, 1));
  const m = new THREE.ShaderMaterial({
    transparent: true, depthWrite: false, blending: THREE.AdditiveBlending,
    uniforms: { uT: U.uT, uCol: { value: new THREE.Color() }, uFall: { value: -0.3 }, uPx: { value: 1 } },
    vertexShader: `attribute float seed; uniform float uT, uFall, uPx; varying float vA;
    void main(){
      vec3 box = vec3(44., 16., 44.), q = position * box;
      q += vec3(sin(uT * .3 + seed * 40.) * 1.6 + uT * .35, uT * uFall * (.5 + seed), cos(uT * .23 + seed * 70.) * 1.6);
      vec3 w = mod(q - cameraPosition, box) - box * .5; float d = length(w);
      vA = smoothstep(22., 12., d) * smoothstep(.8, 3., d) * (.35 + .65 * pow(sin(uT * (.6 + seed) + seed * 90.) * .5 + .5, 2.));
      gl_Position = projectionMatrix * viewMatrix * vec4(w + cameraPosition, 1.);
      gl_PointSize = uPx * (1.4 + 3. * seed * seed) * 9. / max(d, 1.) + 1.;
    }`,
    fragmentShader: 'uniform vec3 uCol; varying float vA; void main(){ float r = length(gl_PointCoord - .5); gl_FragColor = vec4(uCol * vA * smoothstep(.5, .05, r), 1.); }'
  });
  const o = new THREE.Points(g, m); o.frustumCulled = false; return o;
}

// Additive glow card used for flames, wisps and eyes.
function glowMaterial(hex, flame) {
  return new THREE.ShaderMaterial({
    transparent: true, depthWrite: false, blending: THREE.AdditiveBlending,
    uniforms: { uT: U.uT, uC: { value: new THREE.Color(hex) }, uA: { value: 1 } },
    vertexShader: `varying vec2 vU; varying float vS;
    void main(){
      vU = uv * 2. - 1.; mat4 M = modelMatrix;
      #ifdef USE_INSTANCING
        M = modelMatrix * instanceMatrix;
      #endif
      vec4 c = viewMatrix * M[3]; vS = M[3].x * 3.1 + M[3].z; c.xy += position.xy * vec2(length(M[0].xyz), length(M[1].xyz)); gl_Position = projectionMatrix * c;
    }`,
    fragmentShader: `uniform vec3 uC; uniform float uT, uA; varying vec2 vU; varying float vS;
    void main(){
      vec2 p = vU; float r = length(p), a = pow(max(1. - r, 0.), 2.6) * .55;
      ${flame ? 'p.x += sin(p.y * 5. - uT * 9. + vS) * .06 * (p.y + 1.); p.y += .12; float w = .19 * (1. - smoothstep(-.3, .72, p.y)) + .001; a += 1.6 * smoothstep(w, w * .3, abs(p.x)) * smoothstep(-.36, -.2, p.y) * smoothstep(.7, .5, p.y);' : 'a += smoothstep(.16, .05, r) * 1.2;'}
      gl_FragColor = vec4(uC * a * uA * (.88 + .12 * sin(uT * 13. + vS)), 1.);
    }`
  });
}

// Renders the scene, blooms it, inks silhouettes from depth and prints it with grain.
class Press {
  constructor(renderer, samples) {
    this.r = renderer; this.samples = samples;
    const H = THREE.HalfFloatType, rt = o => new THREE.WebGLRenderTarget(4, 4, { type: H, ...o });
    this.a = rt({ samples, depthTexture: new THREE.DepthTexture(4, 4, THREE.UnsignedIntType) });
    this.b1 = rt({ depthBuffer: false }); this.b2 = rt({ depthBuffer: false });
    this.cam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
    this.q = new THREE.Mesh(new THREE.PlaneGeometry(2, 2)); this.q.frustumCulled = false;
    this.s = new THREE.Scene(); this.s.add(this.q);
    const V = 'varying vec2 vU; void main(){ vU = uv; gl_Position = vec4(position.xy, 0., 1.); }';
    this.blur = new THREE.ShaderMaterial({
      depthTest: false, uniforms: { t: { value: null }, d: { value: new THREE.Vector2() }, k: { value: 0 } }, vertexShader: V,
      fragmentShader: `uniform sampler2D t; uniform vec2 d; uniform float k; varying vec2 vU;
      vec3 g(vec2 u){ vec3 c = min(texture2D(t, u).rgb, vec3(6.)); return k > .5 ? c * smoothstep(.28, 1.1, max(c.r, max(c.g, c.b))) : c; }
      void main(){ gl_FragColor = vec4(g(vU) * .227 + (g(vU + d * 1.385) + g(vU - d * 1.385)) * .316 + (g(vU + d * 3.231) + g(vU - d * 3.231)) * .07, 1.); }`
    });
    this.out = new THREE.ShaderMaterial({
      depthTest: false, vertexShader: V,
      uniforms: { t: { value: this.a.texture }, z: { value: this.a.depthTexture }, b: { value: this.b1.texture }, px: { value: new THREE.Vector2() }, nf: { value: new THREE.Vector2(0.15, 600) }, uInk: U.uInk, uDark: { value: 0 }, uHurt: { value: 0 }, uAsp: { value: 1 }, uT: U.uT, uDawn: U.uDawn },
      fragmentShader: `uniform sampler2D t, z, b, uInk; uniform vec2 px, nf; uniform float uDark, uHurt, uAsp, uT, uDawn; varying vec2 vU;
      float Z(vec2 u){ float d = texture2D(z, u).r; return nf.x * nf.y / (nf.y - d * (nf.y - nf.x)); }
      void main(){
        vec3 c = texture2D(t, vU).rgb; float z0 = Z(vU);
        vec2 o = px * 1.1; float a = Z(vU + vec2(o.x, 0.)), e = Z(vU - vec2(o.x, 0.)), f = Z(vU + vec2(0., o.y)), g = Z(vU - vec2(0., o.y));
        float ed = max(max(a, e), max(f, g)) - z0 - abs(a + e + f + g - 4. * z0) * .0;
        float lap = abs(a + e - 2. * z0) + abs(f + g - 2. * z0);
        float ink = smoothstep(.035, .14, lap / z0) * smoothstep(110., 20., z0);
        c *= 1. - ink * .72;
        c += texture2D(b, vU).rgb * .6;
        // Print: lift the blacks to bottle green, warm the lights, push the reds.
        vec2 p = (vU - .5) * vec2(min(uAsp, 1.4), max(1., .75 / uAsp)); float v = dot(p, p);
        c *= 1. - smoothstep(.1, .85, v) * (.72 + uDark * .28); c *= 1. - uDark * smoothstep(.0, .28, v) * .85;
        c = c * 1.75; c = c * (c * 2.2 + .06) / (c * (c * 2.1 + .75) + .11);
        c = pow(max(c, 0.), vec3(1. / 2.1));
        float L = dot(c, vec3(.3, .59, .11));
        c = mix(vec3(L), c, 1.12 + .25 * smoothstep(.05, .25, c.r - max(c.g, c.b)));
        c = mix(vec3(.062, .078, .068), vec3(.985, .95, .87), c);
        c = mix(c, c * vec3(1.08, .55, .5), uHurt * smoothstep(.02, .4, v));
        vec2 gp = gl_FragCoord.xy / 512.;
        c += (texture2D(uInk, gp * 1.7).b - .5) * .035 + (texture2D(uInk, gp * .6).g - .5) * .03 * L;
        gl_FragColor = vec4(c, 1.);
      }`
    });
  }
  size(w, h) {
    this.a.setSize(w, h); const bw = Math.max(2, w >> 2), bh = Math.max(2, h >> 2);
    this.b1.setSize(bw, bh); this.b2.setSize(bw, bh);
    this.out.uniforms.px.value.set(Math.max(1, h / 800) / w, Math.max(1, h / 800) / h); this.out.uniforms.uAsp.value = w / h;
  }
  pass(m, to) { this.q.material = m; this.r.setRenderTarget(to); this.r.render(this.s, this.cam); }
  render(scene, cam) {
    this.r.setRenderTarget(this.a); this.r.render(scene, cam);
    const u = this.blur.uniforms, w = this.b1.width, h = this.b1.height;
    u.t.value = this.a.texture; u.k.value = 1; u.d.value.set(1 / w, 0); this.pass(this.blur, this.b2); u.k.value = 0;
    u.t.value = this.b2.texture; u.d.value.set(0, 1 / h); this.pass(this.blur, this.b1);
    u.t.value = this.b1.texture; u.d.value.set(2.4 / w, 0); this.pass(this.blur, this.b2);
    u.t.value = this.b2.texture; u.d.value.set(0, 2.4 / h); this.pass(this.blur, this.b1);
    this.pass(this.out, null);
  }
}
