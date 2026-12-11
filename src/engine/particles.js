// Pooled particle system feeding the renderer's instanced FX buckets.
import { hexToRgb } from './math.js';

const MAX = 3500;
export class Particles {
  constructor() {
    this.p = new Float32Array(MAX * 16); this.n = 0; // x y z vx vy vz life max size r g b a kind grav/flags spin
    this.lowSpec = false;
  }
  add(x, y, z, vx, vy, vz, life, size, col, a = 1, kind = 0, grav = 0, spin = 0, blend = 0, flat = 0, stretch = 1) {
    if (this.n >= MAX) return; if (this.lowSpec && this.n > MAX * 0.4 && Math.random() < 0.5) return;
    const o = this.n++ * 16, d = this.p, c = typeof col === 'string' ? hexToRgb(col) : col;
    d[o] = x; d[o + 1] = y; d[o + 2] = z; d[o + 3] = vx; d[o + 4] = vy; d[o + 5] = vz; d[o + 6] = life; d[o + 7] = life; d[o + 8] = size;
    d[o + 9] = c[0]; d[o + 10] = c[1]; d[o + 11] = c[2]; d[o + 12] = a; d[o + 13] = kind + blend * 10 + flat * 100; d[o + 14] = grav; d[o + 15] = spin + stretch * 1000;
  }
  update(dt) {
    const d = this.p; let i = 0;
    while (i < this.n) {
      const o = i * 16; d[o + 6] -= dt;
      if (d[o + 6] <= 0) { const last = (this.n - 1) * 16; for (let k = 0; k < 16; k++) d[o + k] = d[last + k]; this.n--; continue; }
      d[o + 4] -= d[o + 14] * dt; d[o] += d[o + 3] * dt; d[o + 1] += d[o + 4] * dt; d[o + 2] += d[o + 5] * dt;
      const drag = 1 - Math.min(dt * 1.5, 0.5); d[o + 3] *= drag; d[o + 5] *= drag;
      i++;
    }
  }
  draw(r, time) {
    const d = this.p;
    for (let i = 0; i < this.n; i++) {
      const o = i * 16, life = d[o + 6] / d[o + 7]; const fl = d[o + 13]; const flat = fl >= 100 ? 1 : 0; const rest = fl - flat * 100; const blend = rest >= 10 ? 'alpha' : 'add'; const kind = rest % 10;
      const spinStretch = d[o + 15]; const stretch = Math.round(spinStretch / 1000) || 1; const spin = spinStretch - stretch * 1000;
      const fade = Math.min(1, life * 3);
      r.fx(d[o], d[o + 1], d[o + 2], d[o + 8] * (kind === 2 || kind === 5 ? 1 + (1 - life) * 1.5 : 0.6 + life * 0.4), d[o + 9], d[o + 10], d[o + 11], d[o + 12] * fade, spin * time + i, kind, flat, stretch, blend);
    }
  }
  // ---- Emitters
  burst(x, y, z, n, col, speed = 6, size = 0.35, life = 0.5, kind = 0, grav = 6) {
    for (let i = 0; i < n; i++) { const a = Math.random() * 6.283, e = Math.random() * 1.2 - 0.2, s = speed * (0.4 + Math.random() * 0.6);
      this.add(x, y, z, Math.cos(a) * Math.cos(e) * s, Math.sin(e) * s + speed * 0.3, Math.sin(a) * Math.cos(e) * s, life * (0.6 + Math.random() * 0.6), size * (0.6 + Math.random() * 0.8), col, 1, kind, grav, (Math.random() - 0.5) * 8); }
  }
  ring(x, y, z, radius, col, life = 0.4, a = 0.9) { this.add(x, y + 0.08, z, 0, 0, 0, life, radius, col, a, 2, 0, 0, 0, 1); }
  telegraph(x, z, y, radius, col, life) { this.add(x, y + 0.06, z, 0, 0, 0, life, radius, col, 0.6, 5, 0, 0, 1, 1); }
  slash(x, y, z, face, radius, col, arc = 2.4, dir = 1) {
    const n = 14;
    for (let i = 0; i < n; i++) { const t = i / (n - 1); const a = face - arc / 2 * dir + arc * t * dir; const px = x + Math.sin(a) * radius, pz = z + Math.cos(a) * radius;
      this.add(px, y, pz, Math.sin(a) * 2, 0.3, Math.cos(a) * 2, 0.14 + t * 0.08, 0.4, col, 0.8, 4, 0, -a, 0, 0, 2); }
  }
  petals(x, y, z, n, radius = 3, col = '#ff8ac4') {
    for (let i = 0; i < n; i++) { const a = Math.random() * 6.283, r = Math.random() * radius;
      this.add(x + Math.cos(a) * r, y + Math.random() * 2, z + Math.sin(a) * r, Math.cos(a + 1.57) * 4, 1 + Math.random() * 2, Math.sin(a + 1.57) * 4, 0.9 + Math.random() * 0.8, 0.15, col, 0.9, 1, 1.5, 6); }
  }
  embers(x, y, z, n, col = '#ff7a2a') { for (let i = 0; i < n; i++) this.add(x + (Math.random() - 0.5), y + Math.random(), z + (Math.random() - 0.5), (Math.random() - 0.5) * 3, 2 + Math.random() * 4, (Math.random() - 0.5) * 3, 0.7 + Math.random() * 0.6, 0.18 + Math.random() * 0.25, col, 1, 0, -1); }
  shards(x, y, z, n, col = '#bfe8ff') { for (let i = 0; i < n; i++) { const a = Math.random() * 6.283; this.add(x, y, z, Math.cos(a) * 7, 3 + Math.random() * 5, Math.sin(a) * 7, 0.6, 0.3, col, 1, 6, 14, 10); } }
  dust(x, y, z, n = 6) { for (let i = 0; i < n; i++) { const a = Math.random() * 6.283; this.add(x, y + 0.2, z, Math.cos(a) * 2.5, 0.6, Math.sin(a) * 2.5, 0.5, 0.6, [0.55, 0.5, 0.48], 0.35, 0, 0, 0, 1); } }
  pillar(x, y, z, h, col, n = 20, life = 0.8) { for (let i = 0; i < n; i++) this.add(x + (Math.random() - 0.5) * 0.6, y + Math.random() * h, z + (Math.random() - 0.5) * 0.6, 0, 3, 0, life, 0.5, col, 0.9, 0); }
}
