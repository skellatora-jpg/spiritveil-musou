// Battlefield world: terrain, paths, water, props, bases, walls/gates and collision.
import { BIOMES } from '../../data/biomes.js';
import { terrain } from '../engine/meshes.js';
import { m4, m4compose, fbm, hexToRgb, lerp, clamp } from '../engine/math.js';
import { FACTIONS } from '../../data/enemies.js';

function segDist(px, pz, ax, az, bx, bz) {
  const dx = bx - ax, dz = bz - az; const l2 = dx * dx + dz * dz || 1; let t = ((px - ax) * dx + (pz - az) * dz) / l2; t = clamp(t, 0, 1);
  const x = ax + dx * t, z = az + dz * t; return Math.hypot(px - x, pz - z);
}

export class World {
  constructor(renderer, mission, rng) {
    this.r = renderer; this.m = mission; this.rng = rng;
    this.biome = BIOMES[mission.biome] || BIOMES.thornward;
    this.size = mission.size || 360; this.half = this.size / 2;
    this.paths = mission.paths || [];
    this.bases = (mission.bases || []).map((b) => ({ r: 10, ...b, capture: 0, alive: 0, spawnT: 0, keeperDead: false }));
    this.walls = (mission.walls || []).map((w) => ({ ...w, open: !!w.open, openT: w.open ? 1 : 0 }));
    this.water = this.biome.water ?? -99;
    this._buildHeight();
    this._buildTerrain();
    this._buildProps();
    this.r.setEnv({ outline: '#120c18', still: 0, ...this.biome.env });
  }

  _flatInfluence(x, z) { // 0..1 where 1 means fully flattened (paths/bases)
    let f = 0;
    for (const p of this.paths) for (let i = 0; i < p.length - 1; i++) { const d = segDist(x, z, p[i][0], p[i][1], p[i + 1][0], p[i + 1][1]); if (d < 9) f = Math.max(f, 1 - Math.max(0, d - 4) / 5); }
    for (const b of this.bases) { const d = Math.hypot(x - b.x, z - b.z); if (d < b.r + 8) f = Math.max(f, 1 - Math.max(0, d - b.r - 2) / 6); }
    for (const a of this.m.arenas || []) { const d = Math.hypot(x - a.x, z - a.z); if (d < a.r + 6) f = Math.max(f, 1 - Math.max(0, d - a.r) / 6); }
    return f;
  }
  _pathAmt(x, z) { let f = 0; for (const p of this.paths) for (let i = 0; i < p.length - 1; i++) { const d = segDist(x, z, p[i][0], p[i][1], p[i + 1][0], p[i + 1][1]); if (d < 5) f = Math.max(f, 1 - d / 5); } return f; }

  _rawHeight(x, z) {
    const H = this.biome.hills; let h = (fbm(x * 0.012 + 3.1, z * 0.012 + 7.7, 4) - 0.45) * H * 2;
    h += (fbm(x * 0.05, z * 0.05, 2) - 0.5) * H * 0.15;
    const edge = Math.max(Math.abs(x), Math.abs(z)) / this.half; if (edge > 0.82) h += (edge - 0.82) * 120; // ridge walls at map edge
    const f = this._flatInfluence(x, z);
    return lerp(h, Math.max(h * 0.15, this.water > -50 ? this.water + 0.5 : 0), f);
  }
  _buildHeight() {
    const res = 180; this.hres = res; this.hstep = this.size / res; this.hgrid = new Float32Array((res + 1) * (res + 1));
    for (let j = 0; j <= res; j++) for (let i = 0; i <= res; i++) this.hgrid[j * (res + 1) + i] = this._rawHeight(-this.half + i * this.hstep, -this.half + j * this.hstep);
  }
  heightAt(x, z) {
    const fx = (x + this.half) / this.hstep, fz = (z + this.half) / this.hstep; const res = this.hres;
    const i = clamp(Math.floor(fx), 0, res - 1), j = clamp(Math.floor(fz), 0, res - 1); const tx = clamp(fx - i, 0, 1), tz = clamp(fz - j, 0, 1);
    const g = this.hgrid, w = res + 1; const a = g[j * w + i], b = g[j * w + i + 1], c = g[(j + 1) * w + i], d = g[(j + 1) * w + i + 1];
    return Math.max(lerp(lerp(a, b, tx), lerp(c, d, tx), tz), this.water > -50 ? this.water - 0.25 : -99);
  }

  _buildTerrain() {
    const B = this.biome; const cols = B.ground.map(hexToRgb), pathC = hexToRgb(B.path), snow = [0.92, 0.94, 0.98];
    const geo = terrain(this.size, this.r.lowSpec ? 110 : 150, (x, z) => this.heightAt(x, z), (x, z, h) => {
      const n = fbm(x * 0.03, z * 0.03, 3); const k = clamp(n * 1.6 - 0.3, 0, 1);
      let c = n < 0.5 ? cols[0].map((v, i) => lerp(v, cols[1][i], k)) : cols[1].map((v, i) => lerp(v, cols[2][i], clamp((n - 0.5) * 3, 0, 1)));
      const p = this._pathAmt(x, z); if (p > 0) c = c.map((v, i) => lerp(v, pathC[i], p * 0.85));
      if (B.snowLine && h > B.snowLine) c = c.map((v, i) => lerp(v, snow[i], clamp((h - B.snowLine) / 4, 0, 1)));
      const jit = 0.94 + Math.random() * 0.1; return c.map((v) => v * jit);
    });
    if (this.r.meshes.has('terrain')) { const old = this.r.meshes.get('terrain'); this.r.gl.deleteVertexArray(old.vao); }
    this.r.addMesh('terrain', geo, { cap: 2, outline: false });
    this.ident = m4();
    if (this.water > -50) this.waterMat = m4compose(m4(), 0, this.water, 0, 0, 0, 0, this.size, 1, this.size);
  }

  // ---- Props: static parts precomputed into matrices, drawn every frame with distance culling
  _buildProps() {
    const rng = this.rng; this.props = []; this.circles = [];
    const add = (x, z, parts, col = 0) => { const y = this.heightAt(x, z); const list = parts.map((p) => ({ mesh: p[0], col: hexToRgb(p[1]), em: p[3] || 0,
      mat: m4compose(m4(), x + p[2][0], y + p[2][1], z + p[2][2], p[4]?.[0] || 0, p[4]?.[1] || 0, p[4]?.[2] || 0, p[5][0], p[5][1], p[5][2]) }));
      this.props.push({ x, z, list }); if (col) this.circles.push({ x, z, r: col }); };
    const B = this.biome; const rock = B.rock;
    const free = (x, z, pad = 4) => { if (Math.max(Math.abs(x), Math.abs(z)) > this.half * 0.86) return false; if (this._pathAmt(x, z) > 0.05) return false;
      for (const b of this.bases) if (Math.hypot(x - b.x, z - b.z) < b.r + pad + 3) return false;
      for (const a of this.m.arenas || []) if (Math.hypot(x - a.x, z - a.z) < a.r + pad) return false;
      for (const w of this.walls) if (Math.abs(x - w.x) < w.w / 2 + pad && Math.abs(z - w.z) < w.d / 2 + pad) return false; return true; };
    const R = (a, b) => a + rng() * (b - a);
    const kinds = B.props || {}; const density = this.r.lowSpec ? 0.55 : 1;
    for (const [k, n0] of Object.entries(kinds)) {
      const n = Math.floor(n0 * density * (this.size / 360) ** 2);
      for (let i = 0; i < n; i++) {
        const x = R(-this.half, this.half), z = R(-this.half, this.half); if (!free(x, z)) continue;
        if (this.water > -50 && this.heightAt(x, z) < this.water + 0.1 && !['reed', 'cypress', 'coral', 'jelly', 'stilt'].includes(k)) continue;
        const s = R(0.8, 1.4), ry = R(0, 6.28);
        switch (k) {
          case 'tree': add(x, z, [['cylinder', '#4a3a2a', [0, 0, 0], 0, 0, [0.5 * s, 3 * s, 0.5 * s]], ['coneS', '#3a5a3a', [0, 2 * s, 0], 0, 0, [3.2 * s, 4.5 * s, 3.2 * s]], ['coneS', '#4a6a40', [0, 4 * s, 0], 0, 0, [2.3 * s, 3.2 * s, 2.3 * s]]], 0.8); break;
          case 'pine': add(x, z, [['cylinder', '#3a2a22', [0, 0, 0], 0, 0, [0.4 * s, 2 * s, 0.4 * s]], ['cone', '#2a3a3a', [0, 1.2 * s, 0], 0, 0, [3 * s, 4 * s, 3 * s]], ['cone', '#e8eef4', [0, 3.6 * s, 0], 0, 0, [1.8 * s, 2.6 * s, 1.8 * s]]], 0.7); break;
          case 'deadTree': add(x, z, [['cylinder', '#3a3036', [0, 0, 0], 0, [0, ry, 0.1], [0.45 * s, 4 * s, 0.45 * s]], ['cylinder', '#3a3036', [0, 2.5 * s, 0], 0, [0, ry, 0.9], [0.22 * s, 2 * s, 0.22 * s]], ['cylinder', '#3a3036', [0, 3 * s, 0], 0, [0, ry + 2, -0.8], [0.18 * s, 1.6 * s, 0.18 * s]]], 0.6); break;
          case 'ironTree': add(x, z, [['cone', '#2a2026', [0, 0, 0], 0, 0, [0.9 * s, 9 * s, 0.9 * s]], ['cone', '#b87333', [0, 4 * s, 0], 0.4, [0.3, ry, 0], [0.25, 2.5 * s, 0.25]]], 0.6); break;
          case 'cypress': add(x, z, [['cylinder', '#2a2a22', [0, -0.5, 0], 0, 0, [1.4 * s, 1.2, 1.4 * s]], ['cylinder', '#3a3a2a', [0, 0, 0], 0, 0, [0.6 * s, 7 * s, 0.6 * s]], ['ball', '#2a3a2a', [0, 7 * s, 0], 0, 0, [5 * s, 2.5 * s, 5 * s]], ['cube', '#5a6a4a', [1, 5 * s, 0], 0, [0, ry, 0], [0.1, 3 * s, 0.6]]], 0.9); break;
          case 'reed': add(x, z, [['cone', '#4a5a3a', [0, 0, 0], 0, 0, [0.2, 1.8 * s, 0.2]], ['cone', '#5a6a3a', [0.3, 0, 0.2], 0, 0, [0.2, 1.4 * s, 0.2]], ['cone', '#4a5a3a', [-0.2, 0, 0.3], 0, 0, [0.2, 1.6 * s, 0.2]]]); break;
          case 'lantern': add(x, z, [['cylinder', '#2a2a22', [0, 0, 0], 0, 0, [0.12, 2.6, 0.12]], ['ball', '#b07aff', [0, 2.7, 0], 2.0, 0, [0.4, 0.5, 0.4]]]); break;
          case 'stilt': add(x, z, [['cylinder', '#3a3028', [-1.5, -1, -1.5], 0, 0, [0.3, 4, 0.3]], ['cylinder', '#3a3028', [1.5, -1, 1.5], 0, 0, [0.3, 4, 0.3]], ['cylinder', '#3a3028', [1.5, -1, -1.5], 0, 0, [0.3, 4, 0.3]], ['box', '#4a3a2a', [0, 3, 0], 0, [0, ry, 0], [4.5, 2.5, 4]], ['cone', '#3a4a2a', [0, 5.5, 0], 0, [0, ry + 0.78, 0], [7, 2.4, 7]], ['cube', '#ffb05a', [0, 4.2, 2.01], 1.2, [0, ry, 0], [0.8, 0.8, 0.05]]], 2.5); break;
          case 'rock': add(x, z, [['crystal', rock, [0, 0, 0], 0, [R(-0.3, 0.3), ry, R(-0.3, 0.3)], [2 * s, 1.1 * s, 1.6 * s]], ['crystal', rock, [1.2 * s, 0, 0.4], 0, [0, ry + 1, 0.4], [1 * s, 0.7 * s, 1 * s]]], 1.6 * s); break;
          case 'grave': add(x, z, [['box', '#6a6670', [0, 0, 0], 0, [R(-0.15, 0.15), ry, R(-0.15, 0.15)], [0.7, 1.1, 0.2]]]); break;
          case 'ruin': add(x, z, [['box', '#7a7480', [0, 0, 0], 0, [0, ry, 0], [1.2, 5 * s, 1.2]], ['box', '#7a7480', [3, 0, 0], 0, [0, ry, 0.2], [1.2, 3 * s, 1.2]], ['box', '#6a6470', [1.5, 4.2 * s, 0], 0, [0, ry, 0], [4.5, 0.8, 1.2]]], 2.2); break;
          case 'vine': add(x, z, [['ring', '#3a5a2a', [0, 0.6, 0], 0, [1.2, ry, 0], [3 * s, 3 * s, 3 * s]], ['cone', '#5a2a3a', [0.8, 0, 0.3], 0, [0.4, ry, 0], [0.25, 2.5 * s, 0.25]], ['cone', '#5a2a3a', [-0.6, 0, -0.4], 0, [-0.3, ry, 0], [0.2, 2 * s, 0.2]]]); break;
          case 'bloom': add(x, z, [['cylinder', '#2a4a1a', [0, 0, 0], 0, 0, [0.2, 1.4 * s, 0.2]], ['ball', '#a0183a', [0, 1.6 * s, 0], 0.25, 0, [1.4 * s, 0.6 * s, 1.4 * s]], ['ball', '#c4ff4a', [0, 1.75 * s, 0], 1.6, 0, [0.4, 0.3, 0.4]]]); break;
          case 'house': add(x, z, [['box', '#b8a48a', [0, 0, 0], 0, [0, ry, 0], [6 * s, 4 * s, 5 * s]], ['cone', '#8a3a2a', [0, 4 * s, 0], 0, [0, ry + 0.785, 0], [8.5 * s, 3 * s, 8.5 * s]], ['cube', '#ffd890', [0, 2 * s, 2.51 * s], 0.9, [0, ry, 0], [1, 1, 0.05]]], 3.6 * s); break;
          case 'crate': add(x, z, [['box', '#7a5a3a', [0, 0, 0], 0, [0, ry, 0], [1.2, 1.2, 1.2]], ['box', '#6a4a2a', [0.5, 1.2, 0], 0, [0, ry + 0.4, 0], [1, 1, 1]]], 1); break;
          case 'chimney': add(x, z, [['cylinder', '#3a2a26', [0, 0, 0], 0, 0, [2.2, 14 * s, 2.2]], ['cylinder', '#ff7a2a', [0, 14 * s, 0], 1.8, 0, [1.6, 0.4, 1.6]]], 1.4); break;
          case 'forge': add(x, z, [['box', '#2a2226', [0, 0, 0], 0, [0, ry, 0], [5, 3, 5]], ['box', '#ff8a3a', [0, 0.6, 0], 1.6, [0, ry, 0], [3, 1.4, 5.1]]], 3.2); break;
          case 'cairn': add(x, z, [['ball', '#5a5e6a', [0, 0.4, 0], 0, 0, [1.6, 1, 1.6]], ['ball', '#6a6e7a', [0, 1.2, 0], 0, 0, [1.1, 0.8, 1.1]], ['ball', '#7a7e8a', [0, 1.9, 0], 0, 0, [0.7, 0.6, 0.7]], ['cube', '#6ac8ff', [0, 2.5, 0], 1.0, [0, ry, 0.785], [0.3, 0.3, 0.3]]], 1.2); break;
          case 'coral': add(x, z, [['cone', '#c86aff', [0, 0, 0], 0.4, [0.2, ry, 0.1], [0.6, 3 * s, 0.6]], ['cone', '#6ac8ff', [0.6, 0, 0.3], 0.5, [-0.3, ry, 0.2], [0.5, 2.2 * s, 0.5]], ['ball', '#ff8ad8', [0, 3 * s, 0], 0.8, 0, [0.6, 0.6, 0.6]]], 0.8); break;
          case 'jelly': add(x, z, [['ball', '#7a8cff', [0, 0.6 * s, 0], 0.5, 0, [2 * s, 1.4 * s, 2 * s]], ['ball', '#c8a8ff', [0, 0.7 * s, 0], 1.0, 0, [0.8, 0.6, 0.8]]], 1.2 * s); break;
          case 'crystal': add(x, z, [['crystal', '#dfe6ff', [0, 1 * s, 0], 0.6, [0.2, ry, 0.1], [0.8 * s, 2.2 * s, 0.8 * s]], ['crystal', '#b8a0ff', [0.9, 0.5, 0.3], 0.7, [-0.4, ry, 0.3], [0.5, 1.2, 0.5]]], 1.2); break;
          case 'salt': add(x, z, [['crystal', '#ffffff', [0, 0.2, 0], 0.2, [0, ry, 0], [1.5 * s, 0.5 * s, 1.5 * s]]]); break;
          case 'radio': add(x, z, [['cylinder', '#5a5a5a', [0, 0, 0], 0, [0.1, 0, 0.05], [0.25, 10, 0.25]], ['ring', '#c0c4cc', [0, 9.5, 0], 0, [1.57, ry, 0], [2, 2, 2]], ['ball', '#ff4a4a', [0, 10.2, 0], 2.0, 0, [0.3, 0.3, 0.3]]], 0.6); break;
          case 'wheat': add(x, z, [['cone', '#e8c85a', [0, 0, 0], 0, 0, [0.5, 1.4, 0.5]], ['cone', '#d8b84a', [0.5, 0, 0.3], 0, 0, [0.4, 1.2, 0.4]], ['cone', '#e8c85a', [-0.4, 0, 0.4], 0, 0, [0.45, 1.3, 0.45]]]); break;
          case 'spire': add(x, z, [['cylinder', '#f4f0e6', [0, 0, 0], 0, 0, [2.2, 16 * s, 2.2]], ['cone', '#e8c35a', [0, 16 * s, 0], 0.8, 0, [2.8, 5 * s, 2.8]], ['ring', '#ffe9a8', [0, 12 * s, 0], 1.2, [1.57, 0, 0], [5, 5, 5]]], 1.6); break;
          case 'shelf': add(x, z, [['box', '#f0ecf4', [0, 0, 0], 0.15, [0, ry, 0], [5, 8 * s, 1.4]], ['box', '#ffe9a8', [0, 3, 0], 1.2, [0, ry, 0], [4.6, 0.2, 1.45]], ['box', '#cfe8ff', [0, 5.5, 0], 1.2, [0, ry, 0], [4.6, 0.2, 1.45]]], 2.4); break;
        }
      }
    }
    // Mission-specific set pieces
    for (const sp of this.m.setpieces || []) this._setpiece(sp, add);
  }

  _setpiece(sp, add) {
    const s = sp.s || 1;
    switch (sp.type) {
      case 'bell': add(sp.x, sp.z, [['box', '#5a5560', [0, 0, 0], 0, 0, [5 * s, 14 * s, 5 * s]], ['box', '#4a4550', [0, 14 * s, 0], 0, 0, [6.5 * s, 1, 6.5 * s]], ['coneS', '#b88a3a', [0, 15.5 * s, 0], 0.3, 0, [3 * s, 3.4 * s, 3 * s]], ['cone', '#3a3540', [0, 19 * s, 0], 0, [0, 0.785, 0], [7 * s, 5 * s, 7 * s]]], 3.6 * s); break;
      case 'tower': add(sp.x, sp.z, [['cylinder', sp.col || '#6a6670', [0, 0, 0], 0, 0, [6 * s, 18 * s, 6 * s]], ['cone', sp.roof || '#3a3540', [0, 18 * s, 0], 0, 0, [8 * s, 7 * s, 8 * s]]], 3.2 * s); break;
      case 'sunspire': add(sp.x, sp.z, [['cylinder', '#f6f2e8', [0, 0, 0], 0.1, 0, [14, 60, 14]], ['cylinder', '#f0e8d0', [0, 0, 0], 0.1, 0, [26, 14, 26]], ['cone', '#e8c35a', [0, 60, 0], 1.0, 0, [16, 24, 16]], ['ring', '#ffe9a8', [0, 46, 0], 1.6, [1.57, 0, 0], [30, 30, 30]], ['ring', '#ffe9a8', [0, 30, 0], 1.6, [1.3, 0.6, 0], [40, 40, 40]]], 13); break;
      case 'lens': add(sp.x, sp.z, [['ring', '#dff0ff', [0, 0.5, 0], 1.0, 0, [36, 36, 36]], ['ring', '#ffe9a8', [0, 0.3, 0], 1.2, 0, [44, 44, 44]], ['disk', '#cfe8ff', [0, -0.2, 0], 0.6, 0, [34, 1, 34]]]); break;
      case 'archiveRing': add(sp.x, sp.z, [['ring', '#ffe9a8', [0, 22, 0], 1.6, [1.4, 0, 0], [70, 70, 70]], ['ring', '#ffffff', [0, 30, 0], 1.8, [1.2, 1, 0], [90, 90, 90]], ['crystal', '#ffffff', [0, 40, 0], 2.0, 0, [6, 14, 6]]]); break;
      case 'caravan': for (let i = 0; i < (sp.n || 4); i++) add(sp.x + i * 6, sp.z + (i % 2) * 2, [['box', '#6a4a2a', [0, 0.6, 0], 0, [0, sp.ry || 0, 0], [2.6, 1.4, 4.2]], ['cylinder', '#3a2a1a', [1.4, 0.5, 1.4], 0, [0, 0, 1.57], [1, 0.2, 1]], ['cylinder', '#3a2a1a', [-1.4, 0.5, -1.4], 0, [0, 0, 1.57], [1, 0.2, 1]], ['box', '#4a4a52', [0, 2, 0], 0.15, [0, sp.ry || 0, 0], [2.2, 1, 3.6]]], 2.4); break;
      case 'web': add(sp.x, sp.z, [['ring', '#d8c8f0', [0, 6, 0], 0.8, [0.2, 0, 0], [30, 30, 30]], ['ring', '#d8c8f0', [0, 6, 0], 0.8, [0.2, 0, 0], [20, 20, 20]], ['ring', '#d8c8f0', [0, 6, 0], 0.8, [0.2, 0, 0], [10, 10, 10]]]); break;
      case 'engine': add(sp.x, sp.z, [['cylinder', '#4a3a32', [0, 0, 0], 0.1, 0, [18, 6, 18]], ['cylinder', '#b87333', [0, 6, 0], 0.4, 0, [10, 14, 10]], ['ring', '#ffb35a', [0, 12, 0], 1.6, [1.57, 0, 0], [16, 16, 16]], ['cylinder', '#2a2226', [12, 0, 0], 0, 0, [3, 22, 3]], ['cylinder', '#2a2226', [-12, 0, 0], 0, 0, [3, 22, 3]]], 0); break;
      case 'reefThrone': add(sp.x, sp.z, [['ball', '#7a6cff', [0, 2, 0], 0.6, 0, [14, 6, 14]], ['coneS', '#c8a8ff', [0, 4, 0], 0.9, 0, [6, 10, 6]], ['ring', '#ffd75a', [0, 14, 0], 1.6, 0, [5, 5, 5]]]); break;
    }
  }

  // Colliders: walls are axis-aligned boxes (gates block while closed)
  resolve(u) {
    const rad = (u.radius || 0.5);
    const lim = this.half * 0.86; u.x = clamp(u.x, -lim, lim); u.z = clamp(u.z, -lim, lim);
    for (const w of this.walls) {
      if (w.open && w.gate) continue;
      const hx = w.w / 2 + rad, hz = w.d / 2 + rad; const dx = u.x - w.x, dz = u.z - w.z;
      if (Math.abs(dx) < hx && Math.abs(dz) < hz) { const px = hx - Math.abs(dx), pz = hz - Math.abs(dz); if (px < pz) u.x += Math.sign(dx || 1) * px; else u.z += Math.sign(dz || 1) * pz; }
    }
    if (u.kind === 'soldier' && u.far) return; // skip prop collision for far crowd
    for (const c of this.circles) { const dx = u.x - c.x, dz = u.z - c.z; const rr = c.r + rad; const d2 = dx * dx + dz * dz; if (d2 < rr * rr && d2 > 0.0001) { const d = Math.sqrt(d2); u.x = c.x + dx / d * rr; u.z = c.z + dz / d * rr; } }
  }

  draw(t, cam, baseOwnerCol) {
    const r = this.r;
    r.draw('terrain', this.ident, [1, 1, 1], this.biome.glowGround || 0, 0, 0);
    if (this.waterMat) r.draw('plane', this.waterMat, hexToRgb(this.biome.waterCol || '#2a3a4a'), 0.15 + Math.sin(t) * 0.03, 0, 0);
    const far = r.env.fogRange[1] + 20, f2 = far * far; const cx = cam[0], cz = cam[2];
    for (const p of this.props) { const dx = p.x - cx, dz = p.z - cz; if (dx * dx + dz * dz > f2) continue; for (const q of p.list) r.draw(q.mesh, q.mat, q.col, q.em); }
    // walls & gates
    const M = this._wm || (this._wm = m4());
    for (const w of this.walls) {
      const y = this.heightAt(w.x, w.z); const hgt = (w.h || 6) * (w.gate ? 1 - w.openT * 0.95 : 1);
      m4compose(M, w.x, y - 1, w.z, 0, 0, 0, w.w, hgt + 1, w.d);
      r.draw('box', M, hexToRgb(w.gate ? (w.col || '#5a3a2a') : (w.col || '#6a6470')), w.gate && !w.open ? 0.08 : 0);
      if (!w.gate) { const n = Math.max(1, Math.floor(Math.max(w.w, w.d) / 3)); for (let i = 0; i < n; i++) { const t2 = (i + 0.5) / n - 0.5;
        m4compose(M, w.x + (w.w > w.d ? t2 * w.w : 0), y + hgt, w.z + (w.d >= w.w ? t2 * w.d : 0), 0, 0, 0, w.w > w.d ? 1.2 : w.w + 0.2, 1, w.d >= w.w ? 1.2 : w.d + 0.2); r.draw('box', M, hexToRgb(w.col || '#6a6470')); } }
    }
    // bases: palisade ring + banner
    for (const b of this.bases) {
      const y = this.heightAt(b.x, b.z); const col = hexToRgb(baseOwnerCol(b.owner)); const R = b.r;
      for (let i = 0; i < 16; i++) { if (i % 4 === 0) continue; const a = (i / 16) * Math.PI * 2; m4compose(M, b.x + Math.cos(a) * R, y - 0.3, b.z + Math.sin(a) * R, 0, -a, 0, 0.45, 2.1, R * 0.4); r.draw('box', M, [0.42, 0.33, 0.26]); m4compose(M, b.x + Math.cos(a) * R, y + 1.8, b.z + Math.sin(a) * R, 0, -a, 0, 0.6, 0.25, R * 0.42); r.draw('box', M, col, 0.2); }
      m4compose(M, b.x, y, b.z, 0, 0, 0, 0.25, 9, 0.25); r.draw('cylinder', M, [0.3, 0.25, 0.2]);
      const wave = Math.sin(t * 3 + b.x) * 0.15; m4compose(M, b.x + 1.4, y + 7.6, b.z, 0, wave, 0, 2.8, 1.8, 0.08); r.draw('cube', M, col, 0.35);
      if (b.capture > 0 && b.capture < 1) r.fx(b.x, y + 0.2, b.z, R * b.capture, 1, 1, 1, 0.5, 0, 2, 1);
    }
  }
}
