// All sound is synthesised: wind, hooves, a low drone and a slow music box.
class Sound {
  constructor() { this.on = true; this.ctx = null; }
  start() {
    if (this.ctx) { this.ctx.resume(); return; }
    const A = window.AudioContext || window.webkitAudioContext; if (!A) return; const c = this.ctx = new A();
    this.out = c.createGain(); this.out.gain.value = this.on ? 0.8 : 0; const comp = c.createDynamicsCompressor(); this.out.connect(comp).connect(c.destination);
    const n = this.noise = c.createBuffer(1, c.sampleRate * 3, c.sampleRate), d = n.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    const ir = c.createBuffer(2, c.sampleRate * 3.2, c.sampleRate); for (let k = 0; k < 2; k++) { const e = ir.getChannelData(k); for (let i = 0; i < e.length; i++) e[i] = (Math.random() * 2 - 1) * (1 - i / e.length) ** 3.2; }
    this.rev = c.createConvolver(); this.rev.buffer = ir; const rg = c.createGain(); rg.gain.value = 0.5; this.rev.connect(rg).connect(this.out);
    const loop = (type, f, q, g) => { const s = c.createBufferSource(); s.buffer = n; s.loop = true; const b = c.createBiquadFilter(); b.type = type; b.frequency.value = f; b.Q.value = q; const v = c.createGain(); v.gain.value = g; s.connect(b).connect(v).connect(this.out); s.start(); return { b, v }; };
    this.wind = loop('bandpass', 340, 0.8, 0.05); this.rush = loop('highpass', 1600, 0.3, 0); this.breath = loop('bandpass', 900, 5, 0);
    const lfo = c.createOscillator(), lg = c.createGain(); lfo.frequency.value = 0.09; lg.gain.value = 170; lfo.connect(lg).connect(this.wind.b.frequency); lfo.start();
    this.drone = c.createGain(); this.drone.gain.value = 0.05; const lp = c.createBiquadFilter(); lp.frequency.value = 320; this.drone.connect(lp).connect(this.out); lp.connect(this.rev);
    for (const f of [73.4, 73.9, 110, 146.6]) { const o = c.createOscillator(); o.type = 'sawtooth'; o.frequency.value = f; o.connect(this.drone); o.start(); }
    this.next = c.currentTime + 1.5; this.step = 0;
  }
  tone(f, t, len, g, type = 'sine', wet = 0.7) { const c = this.ctx, o = c.createOscillator(), v = c.createGain(); o.type = type; o.frequency.value = f; v.gain.setValueAtTime(0, t); v.gain.linearRampToValueAtTime(g, t + 0.008); v.gain.exponentialRampToValueAtTime(0.0001, t + len); o.connect(v); v.connect(this.out); const w = c.createGain(); w.gain.value = wet; v.connect(w).connect(this.rev); o.start(t); o.stop(t + len + 0.05); }
  burst(f, len, g, q = 1, type = 'bandpass', to) { if (!this.ctx) return; const c = this.ctx, t = c.currentTime, s = c.createBufferSource(), b = c.createBiquadFilter(), v = c.createGain(); s.buffer = this.noise; b.type = type; b.frequency.setValueAtTime(f, t); if (to) b.frequency.exponentialRampToValueAtTime(to, t + len); b.Q.value = q; v.gain.setValueAtTime(g, t); v.gain.exponentialRampToValueAtTime(0.0001, t + len); s.connect(b).connect(v); v.connect(this.out); v.connect(this.rev); s.start(t, Math.random() * 2); s.stop(t + len); }
  hoof(speed, wet) { if (!this.ctx) return; const g = 0.12 + clamp(speed / 17) * 0.22; wet ? this.burst(900, 0.16, g * 0.7, 0.7) : (this.burst(150 + Math.random() * 60, 0.09, g * 2.4, 1.4), this.burst(1500, 0.035, g * 0.25, 1)); }
  chime() { if (!this.ctx) return; const t = this.ctx.currentTime; [587, 880, 1175].forEach((f, i) => this.tone(f, t + i * 0.07, 1.6, 0.07)); }
  flare() { if (!this.ctx) return; this.burst(300, 0.9, 0.5, 0.6, 'bandpass', 3200); this.tone(220, this.ctx.currentTime, 1.6, 0.12, 'triangle'); }
  hurt() { if (!this.ctx) return; this.burst(500, 0.5, 0.5, 2, 'bandpass', 90); this.tone(69, this.ctx.currentTime, 1.4, 0.3, 'triangle'); }
  die() { this.burst(2400, 1.3, 0.16, 3, 'bandpass', 300); }
  kindle() { if (!this.ctx) return; const t = this.ctx.currentTime; [146.8, 220, 293.7, 349.2, 440, 587.3, 880].forEach((f, i) => { this.tone(f, t + i * 0.16, 5, 0.09, 'triangle', 1); this.tone(f * 1.003, t + i * 0.16, 5, 0.05, 'sine', 1); }); this.burst(200, 2.4, 0.3, 0.5, 'bandpass', 2400); }
  toggle() { this.on = !this.on; if (this.ctx) this.out.gain.setTargetAtTime(this.on ? 0.8 : 0, this.ctx.currentTime, 0.1); return this.on; }
  update(speed, danger, dawn) {
    const c = this.ctx; if (!c || c.state !== 'running') return; const t = c.currentTime;
    this.rush.v.gain.setTargetAtTime(0.028 * (speed / 17) ** 2, t, 0.2); this.breath.v.gain.setTargetAtTime(danger * 0.16, t, 0.3); this.breath.b.frequency.setTargetAtTime(500 + 500 * Math.sin(t * 2.3) ** 2, t, 0.1); this.drone.gain.setTargetAtTime(dawn ? 0.02 : 0.04 + danger * 0.06, t, 0.6);
    // A wandering tune in D minor; it turns to D major when the sun returns.
    const S = dawn ? [293.7, 370, 440, 587.3, 554.4, 440, 740, 880] : [293.7, 349.2, 440, 587.3, 523.3, 440, 698.5, 659.3];
    while (this.next < t + 0.3) { const k = this.step++; if (danger < 0.5 && (k % 16) < 11 && Math.random() < 0.72) { const f = S[(k * 5 + Math.floor(k / 16) * 3) % 8]; this.tone(f, this.next, 2.6, 0.035, 'sine', 1); this.tone(f * 2.01, this.next, 0.9, 0.012, 'sine', 1); } if (k % 16 === 0) this.tone(S[0] / 2, this.next, 5, 0.07, 'triangle', 1); this.next += 0.46 + Math.random() * 0.03; }
  }
}
