// 3D character showcase used by menus (roster, collection, gacha reveals): turntable on a petal dais.
import { buildRig, drawRig } from '../engine/rig.js';
import { m4, m4compose } from '../engine/math.js';

export class Viewer {
  constructor(renderer) { this.r = renderer; this.rigs = new Map(); this.list = []; this.t = 0; this.spin = 0; this.cam = { dist: 4.2, h: 1.5, look: 1.0, x: 0 }; this.mat = m4(); this.anim = 'idle'; }
  show(entries, opts = {}) { // entries: [{key, look, x, face, anim}]
    this.list = entries.map((e, i) => { if (!this.rigs.has(e.key)) this.rigs.set(e.key, buildRig(e.look)); const rig = this.rigs.get(e.key);
      return { rig, u: { id: i, x: e.x || 0, y: 0, z: e.z || 0, face: e.face ?? 0, anim: e.anim || 'idle', atkP: 0, walkPh: 0, speed2D: 0, move: null, flash: 0, scaleMul: 1, downT: 0, glow: e.glow || 0, tint: e.tint || null, id: i } }; });
    Object.assign(this.cam, opts.cam || {}); this.env = opts.env;
    if (opts.env) this.r.setEnv(opts.env);
  }
  pose(anim) { this.anim = anim; this.t2 = 0; for (const e of this.list) { e.u.anim = anim; e.u.move = anim === 'atk' ? { anim: 'slash', s0: 0.3, s1: 0.55 } : null; } }
  update(dt) {
    this.t += dt; this.spin += dt * 0.45; this.t2 = (this.t2 || 0) + dt;
    for (const e of this.list) { const u = e.u; if (u.anim === 'atk') { u.atkP = (this.t2 % 1.1) / 1.1; } if (u.anim === 'run') { u.speed2D = 7; u.walkPh += dt * 10; } }
  }
  draw() {
    const r = this.r; r.time = this.t; const c = this.cam;
    const one = this.list.length === 1; const yaw = one ? this.spin : 0;
    const cx = c.x, eye = [cx + Math.sin(yaw) * c.dist, c.h, Math.cos(yaw) * c.dist];
    r.setCamera(eye, [cx, c.look, 0]);
    // dais
    m4compose(this.mat, cx, -0.05, 0, 0, 0, 0, 3.2 * Math.max(1, this.list.length * 0.8), 1, 3.2); r.draw('disk', this.mat, [0.22, 0.14, 0.26], 0.1, 0, 0);
    m4compose(this.mat, cx, 0.01, 0, 0, this.t * 0.3, 0, 3.4, 3.4, 3.4); r.draw('ring', this.mat, [0.5, 0.22, 0.4], 0.5, 0, 0);
    for (const e of this.list) { drawRig(r, e.rig, e.u, this.t, 0); r.fx(e.u.x, 0.02, e.u.z, 0.9 * (e.rig.scale || 1), 0, 0, 0, 0.5, 0, 3, 1, 1, 'alpha'); }
    for (let i = 0; i < 3; i++) { const a = this.t * 0.6 + i * 2.1; r.fx(cx + Math.cos(a) * 1.6, 0.4 + ((this.t * 0.5 + i * 0.33) % 1) * 2.4, Math.sin(a) * 1.6, 0.08, 1, 0.6, 0.85, 0.9, this.t + i, 1); }
    r.render();
  }
}
