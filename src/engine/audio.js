// Procedural WebAudio: synthesized combat SFX + an adaptive battle score (no asset files needed).
// Real tracks can be mapped per mission via data/missions.js -> music: 'assets/music/x.ogg'.
export class Audio {
  constructor() { this.ctx = null; this.vol = { master: 0.8, sfx: 0.9, music: 0.45, voice: 1 }; this.intensity = 0; this.musicOn = false; this.lastHit = 0; }
  init() {
    if (this.ctx) { if (this.ctx.state === 'suspended') this.ctx.resume(); return; }
    const C = window.AudioContext || window.webkitAudioContext; if (!C) return;
    this.ctx = new C(); const c = this.ctx;
    this.master = c.createGain(); this.master.gain.value = this.vol.master; this.master.connect(c.destination);
    this.comp = c.createDynamicsCompressor(); this.comp.connect(this.master);
    this.sfxBus = c.createGain(); this.sfxBus.gain.value = this.vol.sfx; this.sfxBus.connect(this.comp);
    this.musBus = c.createGain(); this.musBus.gain.value = this.vol.music; this.musBus.connect(this.comp);
    const len = c.sampleRate * 1.0; this.noise = c.createBuffer(1, len, c.sampleRate); const d = this.noise.getChannelData(0); for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1;
  }
  setVolume(k, v) { this.vol[k] = v; if (!this.ctx) return; if (k === 'master') this.master.gain.value = v; if (k === 'sfx') this.sfxBus.gain.value = v; if (k === 'music') this.musBus.gain.value = v; }

  _env(g, t, a, peak, dec) { g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(peak, t + a); g.gain.exponentialRampToValueAtTime(0.0001, t + a + dec); }
  _noise(t, dur, f0, f1, q, peak, type = 'bandpass', bus) {
    const c = this.ctx, s = c.createBufferSource(); s.buffer = this.noise; const f = c.createBiquadFilter(); f.type = type; f.Q.value = q;
    f.frequency.setValueAtTime(f0, t); f.frequency.exponentialRampToValueAtTime(Math.max(f1, 20), t + dur);
    const g = c.createGain(); this._env(g, t, 0.005, peak, dur); s.connect(f); f.connect(g); g.connect(bus || this.sfxBus); s.start(t); s.stop(t + dur + 0.05);
  }
  _tone(t, dur, f0, f1, type, peak, bus, a = 0.005) {
    const c = this.ctx, o = c.createOscillator(); o.type = type; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(Math.max(f1, 20), t + dur);
    const g = c.createGain(); this._env(g, t, a, peak, dur); o.connect(g); g.connect(bus || this.sfxBus); o.start(t); o.stop(t + dur + 0.05);
  }
  sfx(name, vol = 1) {
    if (!this.ctx) return; const t = this.ctx.currentTime; const v = vol;
    switch (name) {
      case 'swing': this._noise(t, 0.12, 3000, 900, 1.2, 0.25 * v); break;
      case 'heavy': this._noise(t, 0.25, 1600, 300, 0.8, 0.35 * v); this._tone(t, 0.2, 140, 60, 'sine', 0.3 * v); break;
      case 'hit': if (t - this.lastHit < 0.025) return; this.lastHit = t; this._noise(t, 0.08, 2400, 600, 0.9, 0.35 * v); this._tone(t, 0.09, 220, 80, 'square', 0.12 * v); break;
      case 'crit': this._noise(t, 0.18, 5000, 400, 0.7, 0.45 * v); this._tone(t, 0.25, 300, 50, 'sawtooth', 0.2 * v); break;
      case 'clang': this._tone(t, 0.3, 1800, 1500, 'triangle', 0.18 * v); this._tone(t, 0.25, 2600, 2300, 'sine', 0.1 * v); break;
      case 'dodge': this._noise(t, 0.18, 800, 3000, 1, 0.15 * v); break;
      case 'musou': this._tone(t, 1.0, 120, 600, 'sawtooth', 0.15 * v, undefined, 0.05); this._noise(t, 1.0, 400, 5000, 0.6, 0.25 * v); break;
      case 'boom': this._noise(t, 0.7, 900, 60, 0.6, 0.6 * v, 'lowpass'); this._tone(t, 0.5, 90, 30, 'sine', 0.5 * v); break;
      case 'fire': this._noise(t, 0.4, 900, 2500, 0.5, 0.25 * v); break;
      case 'ice': this._tone(t, 0.25, 2400, 3200, 'sine', 0.12 * v); this._noise(t, 0.2, 6000, 4000, 2, 0.15 * v); break;
      case 'arrow': this._noise(t, 0.15, 4000, 1500, 3, 0.15 * v); break;
      case 'petal': this._tone(t, 0.35, 900, 1400, 'sine', 0.08 * v); this._tone(t + 0.05, 0.3, 1300, 1800, 'sine', 0.06 * v); break;
      case 'howl': this._tone(t, 0.9, 300, 520, 'sawtooth', 0.08 * v, undefined, 0.2); break;
      case 'capture': [523, 659, 784, 1046].forEach((f, i) => this._tone(t + i * 0.09, 0.35, f, f, 'triangle', 0.15 * v)); break;
      case 'alert': [880, 660, 880, 660].forEach((f, i) => this._tone(t + i * 0.12, 0.1, f, f, 'square', 0.07 * v)); break;
      case 'ko': this._tone(t, 0.12, 600, 1200, 'triangle', 0.08 * v); break;
      case 'loot': [784, 988, 1318].forEach((f, i) => this._tone(t + i * 0.06, 0.25, f, f, 'sine', 0.12 * v)); break;
      case 'rare': [523, 784, 1046, 1568, 2093].forEach((f, i) => this._tone(t + i * 0.08, 0.5, f, f, 'triangle', 0.13 * v)); break;
      case 'ui': this._tone(t, 0.06, 1200, 900, 'sine', 0.06 * v); break;
      case 'bell': [220, 440, 660, 1100].forEach((f, i) => this._tone(t, 2.5 - i * 0.4, f, f * 0.995, 'sine', 0.18 / (i + 1) * v, undefined, 0.01)); break;
      case 'still': this._tone(t, 1.5, 880, 440, 'sine', 0.1 * v, undefined, 0.3); break;
      case 'victory': [392, 523, 659, 784, 1046].forEach((f, i) => this._tone(t + i * 0.14, 0.6, f, f, 'triangle', 0.15 * v)); break;
      case 'defeat': [392, 349, 311, 262].forEach((f, i) => this._tone(t + i * 0.25, 0.7, f, f, 'sawtooth', 0.07 * v)); break;
    }
  }

  // ---- Adaptive procedural battle music (drums + bass ostinato + pentatonic lead, intensity layers)
  startMusic(theme = {}) {
    if (!this.ctx) return; this.stopMusic(); this.musicOn = true; this.theme = { bpm: 132, root: 110, scale: [0, 3, 5, 7, 10], ...theme };
    this.step = 0; this.nextT = this.ctx.currentTime + 0.1; this._sched = setInterval(() => this._tick(), 50);
  }
  stopMusic() { this.musicOn = false; clearInterval(this._sched); }
  _tick() {
    const c = this.ctx; if (!c || !this.musicOn) return; const th = this.theme; const spb = 60 / th.bpm / 4;
    while (this.nextT < c.currentTime + 0.2) {
      const s = this.step % 64, t = this.nextT, I = this.intensity; const bar = Math.floor(this.step / 16) % 4;
      const prog = th.prog || [0, 5, 3, 4]; const rootN = th.root * Math.pow(2, th.scale[prog[bar] % th.scale.length] / 12);
      if (s % 4 === 0) this._tone(t, 0.18, 120, 45, 'sine', 0.5, this.musBus);                     // kick
      if (s % 8 === 4) this._noise(t, 0.12, 2200, 800, 0.8, 0.22 + I * 0.1, 'bandpass', this.musBus); // snare
      if (I > 0.3 && s % 2 === 1) this._noise(t, 0.03, 9000, 7000, 1, 0.05, 'highpass', this.musBus); // hats
      if (I > 0.6 && s % 16 === 14) this._tone(t, 0.25, 90, 40, 'sine', 0.4, this.musBus);           // taiko fill
      if (s % 2 === 0) { const pat = [0, 0, 7, 0, 10, 0, 7, 5]; const f = rootN * Math.pow(2, pat[(s / 2) % 8] / 12) / 2; this._tone(t, spb * 1.8, f, f, 'sawtooth', 0.06 + I * 0.03, this.musBus); }
      if (I > 0.15 && (th.leadMask || 0x9249).toString(2).padStart(16, '0')[s % 16] === '1') {
        const deg = th.scale[(Math.floor(Math.sin(this.step * 1.7 + bar) * 3 + 3 + bar)) % th.scale.length];
        const f = rootN * 2 * Math.pow(2, deg / 12); this._tone(t, spb * 3, f, f, th.lead || 'triangle', 0.05 + I * 0.04, this.musBus, 0.01);
      }
      this.step++; this.nextT += spb;
    }
  }
}
