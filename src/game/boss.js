// Boss pattern runner: phases, weighted patterns, telegraphs, shields and barks (data in data/bosses.js).
import { addZone, startMove } from './combat.js';
import { steer } from './ai.js';
import { BOSSES } from '../../data/bosses.js';

export function initBoss(B, u, id) {
  u.bossDef = BOSSES[id]; u.phase = 0; u.bossAct = null; u.bossCd = 2.0; u.adds = [];
}

function target(B, u) { const p = B.player; if (p && !p.dead) return p; return B.nearestHostile(u, 80, u); }
function pickPattern(u, d) {
  const pats = u.bossDef.phases[u.phase].patterns; const opts = [];
  for (const [k, v] of Object.entries(pats)) {
    if (k === 'shield' && (u.invulnShield || u.shieldUsed === u.phase)) continue;
    if (k === 'combo' && d > 14 && !u.rooted) continue;
    if (k === 'summon' && u.adds.filter((a) => !a.dead).length > 12) continue;
    if ((k === 'still' || k === 'pull') && u.lastPat === k) continue;
    opts.push([k, v, v.w || 1]);
  }
  let tot = opts.reduce((s, o) => s + o[2], 0), r = Math.random() * tot;
  for (const o of opts) { r -= o[2]; if (r <= 0) return o; } return opts[0];
}

export function updateBoss(B, u, dt) {
  if (u.dead) return;
  const def = u.bossDef; const t = target(B, u);
  // phase transitions
  const nextP = def.phases[u.phase + 1];
  if (nextP && u.hp / u.maxHp <= nextP.at) {
    u.phase++; u.bossAct = null; u.move = null; u.anim = 'raise'; u.stun = 1.4; u.inv = 1.6; u.bossCd = 1.5;
    if (nextP.bark) B.bark(def.name, nextP.bark, def.portrait, def.voice || u.bossId, 'angry');
    if (nextP.name) B.banner(nextP.name, def.name);
    if (nextP.stillWorld !== undefined) B.targetStill = nextP.stillWorld;
    if (nextP.choir) B.choirBelow();
    B.parts.ring(u.x, u.y, u.z, 14, u.fxCol); B.shake(0.8); B.sfx('boom', 1);
    addZone(B, { kind: 'ring', x: u.x, z: u.z, delay: 0.6, speed: 16, maxR: 26, dmg: 1.0, faction: u.faction, owner: u, col: u.fxCol });
  }
  if (def.retreatAt && !u.retreated && u.hp / u.maxHp <= def.retreatAt) { u.retreated = true; B.bossRetreat(u); return; }
  // shield upkeep
  if (u.invulnShield && u.adds.length && u.shieldAdds && u.shieldAdds.every((a) => a.dead)) { u.invulnShield = false; B.popText(u, 'SHIELD BROKEN', '#fff'); B.parts.shards(u.x, u.y + 2, u.z, 40, [1, 1, 1]); B.sfx('ice', 1); u.stun = 2.5; u.anim = 'hit'; }
  if (u.invulnShield) B.r.fx(u.x, u.y + 2 * u.rig.scale, u.z, 3.2 * u.rig.scale, 1, 0.95, 0.8, 0.25 + Math.sin(B.time * 6) * 0.08, 0, 0);
  if (u.stun > 0 || u.frozen > 0 || u.anim === 'hit') return;
  if (u.anim === 'atk') return;
  if (u.bossAct) { runAct(B, u, dt, t); return; }
  u.bossCd -= dt;
  if (!t) return;
  const d = Math.hypot(t.x - u.x, t.z - u.z);
  if (!u.rooted) { // reposition between patterns
    if (d > 7) steer(u, t.x, t.z, 0.9, 5); else { const a = Math.atan2(u.x - t.x, u.z - t.z) + 0.6; steer(u, t.x + Math.sin(a) * 6, t.z + Math.cos(a) * 6, 0.6, 1); }
    u.faceTo = Math.atan2(t.x - u.x, t.z - u.z);
  } else u.face = Math.atan2(t.x - u.x, t.z - u.z);
  if (u.bossCd <= 0) { const [k, v] = pickPattern(u, d); u.lastPat = k; u.bossAct = { k, v, t: 0, step: 0 }; }
}

function runAct(B, u, dt, tg) {
  const a = u.bossAct; const v = a.v; a.t += dt; const S = u.rig.scale; const done = (cd = 1.2) => { u.bossAct = null; u.bossCd = cd * (u.phase > 0 ? 0.8 : 1); };
  const col = v.col || u.fxCol; const base = { faction: u.faction, owner: u, atk: u.atk };
  if (!tg) return done();
  switch (a.k) {
    case 'combo': {
      const d = Math.hypot(tg.x - u.x, tg.z - u.z);
      if (d > v.range * 0.9 && !u.rooted && a.step === 0 && a.t < 3) { steer(u, tg.x, tg.z, 1.25, v.range * 0.8); u.faceTo = Math.atan2(tg.x - u.x, tg.z - u.z); return; }
      if (a.step >= v.hits) return done(1.0);
      u.face = Math.atan2(tg.x - u.x, tg.z - u.z);
      const anims = v.anim ? [v.anim] : ['slash', 'slashR', 'thrust', 'overhead', 'spin'];
      startMove(B, u, { anim: anims[a.step % anims.length], dmg: v.dmg, range: v.range * S * 0.8, arc: 2.4, dur: 0.55, s0: 0.45, s1: 0.65, knock: 6, lunge: 1.5 * S, sfx: 'heavy', fx: 'slash' });
      a.step++; return;
    }
    case 'dash': {
      if (a.step === 0) { u.face = Math.atan2(tg.x - u.x, tg.z - u.z); a.ang = u.face; a.sx = u.x; a.sz = u.z; addZone(B, { ...base, kind: 'line', x: u.x, z: u.z, ang: a.ang, len: v.dist, w: v.width, delay: 0.75, dmg: v.dmg, col: '#ff5a3a', knock: 10, launch: 6 }); a.step = 1; u.anim = 'raise'; return; }
      if (a.step === 1 && a.t >= 0.75) { a.step = 2; a.t0 = a.t; B.sfx('dodge', 1); }
      if (a.step === 2) { const k = Math.min(1, (a.t - a.t0) / 0.28); u.x = a.sx + Math.sin(a.ang) * v.dist * k; u.z = a.sz + Math.cos(a.ang) * v.dist * k; u.anim = 'run'; B.parts.add(u.x, u.y + 1, u.z, 0, 0, 0, 0.3, 1.2 * S, u.fxCol, 0.6, 0);
        if (k >= 1) { B.world.resolve(u); a.chain = (a.chain || 1); if (a.chain < (v.chain || 1)) { a.chain++; a.step = 0; a.t = 0; } else done(1.4); } }
      return;
    }
    case 'slam': if (a.step === 0) { addZone(B, { ...base, kind: 'circle', x: u.x, z: u.z, r: v.radius * Math.max(1, S * 0.7), delay: v.delay, dmg: v.dmg, col: '#ff5a3a', knock: 12, launch: 8 }); u.anim = 'raise'; a.step = 1; }
      if (a.t > v.delay) { u.anim = 'idle'; done(1.2); } return;
    case 'circles': if (a.step === 0) { a.step = 1; u.anim = 'raise';
        for (let i = 0; i < v.n; i++) { const r = i === 0 ? 0 : 3 + Math.random() * (v.spread || 11); const an = Math.random() * 6.28;
          B.schedule(i * 0.08, () => addZone(B, { ...base, kind: 'circle', x: tg.x + Math.cos(an) * r, z: tg.z + Math.sin(an) * r, r: v.radius, delay: v.delay, dmg: v.dmg, col, fx: v.fx, knock: 5, launch: 9 })); } }
      if (a.t > v.delay * 0.6) { u.anim = 'idle'; done(1.0); } return;
    case 'line': if (a.step === 0) { a.step = 1; const n = v.count || 1; const base0 = Math.atan2(tg.x - u.x, tg.z - u.z);
        for (let i = 0; i < n; i++) { const ang = base0 + (n > 1 ? (i / (n - 1) - 0.5) * 0.9 : 0); addZone(B, { ...base, kind: 'line', x: u.x, z: u.z, ang, len: v.len, w: v.width, delay: v.delay, dmg: v.dmg, col: v.fx === 'thorn' ? '#8aff5a' : '#fff1b8', fx: v.fx, knock: 6, launch: 8 }); }
        u.anim = 'cast'; u.atkP = 0.5; }
      if (a.t > v.delay) { u.anim = 'idle'; done(1.0); } return;
    case 'fan': if (a.step === 0) { a.step = 1; u.face = Math.atan2(tg.x - u.x, tg.z - u.z); u.anim = 'cast'; a.fireT = 0.45; }
      if (a.step === 1 && a.t >= a.fireT) { a.step = 2; B.projBurst(u, { dmg: v.dmg, range: 40, proj: { speed: v.speed, count: v.n, spread: v.spread / 2, kind: v.kind, noAim: 1, size: 1.4 } }); B.sfx('arrow', 0.8); }
      if (a.t > 0.9) { u.anim = 'idle'; done(0.9); } return;
    case 'summon': { u.anim = 'raise'; if (a.step === 0) { a.step = 1; for (let i = 0; i < v.n; i++) { const an = (i / v.n) * 6.28; const s = B.spawnTroop(v.troop, u.x + Math.cos(an) * 6, u.z + Math.sin(an) * 6, u.faction, { leader: null, aggro: true }); if (s) u.adds.push(s); }
        B.parts.ring(u.x, u.y, u.z, 7, u.fxCol); B.sfx('alert', 0.6); }
      if (a.t > 1.0) { u.anim = 'idle'; done(1.2); } return; }
    case 'still': if (a.step === 0) { a.step = 1; addZone(B, { ...base, kind: v.kind || 'still', x: tg.x, z: tg.z, r: v.radius, delay: 0.8, dur: v.dur, dmg: u.atk * 0.6, col: v.kind === 'pollen' ? '#c4ff4a' : '#eef2ff' }); B.sfx('still', 1); u.anim = 'cast'; u.atkP = 0.5;
        if (B.player?.charId === 'kaede' && !B.flags.stillHint) { B.flags.stillHint = 1; B.hint('Stillness fields drain Musou and slow you. Kaede\'s Oath Cut (Art) shatters them.'); } }
      if (a.t > 0.9) { u.anim = 'idle'; done(1.0); } return;
    case 'teleport': if (a.step === 0) { a.step = 1; B.parts.burst(u.x, u.y + 1, u.z, 30, u.fxCol, 8, 0.5, 0.5, 0, 0); const an = Math.random() * 6.28, r = 8 + Math.random() * 5; u.x = tg.x + Math.cos(an) * r; u.z = tg.z + Math.sin(an) * r; B.world.resolve(u); B.parts.burst(u.x, u.y + 1, u.z, 30, u.fxCol, 8, 0.5, 0.5, 0, 0); B.sfx('dodge', 1); }
      if (a.t > 0.4) done(0.6); return;
    case 'beam': if (a.step === 0) { a.step = 1; const n = v.count || 1; const b0 = Math.atan2(tg.x - u.x, tg.z - u.z) - 0.6 * Math.sign(v.turn);
        for (let i = 0; i < n; i++) addZone(B, { ...base, kind: 'beam', x: u.x, z: u.z, ang: b0 + (i / n) * 6.283, len: v.len * Math.max(1, S * 0.5), w: v.width, delay: 1.0, dur: v.dur, turn: v.turn * (Math.random() < 0.5 ? 1 : -1), dmg: v.dmg, col: '#fff4d8', knock: 5, launch: 3 });
        u.anim = 'raise'; B.sfx('still', 1); }
      if (a.t > 1.0 + v.dur) { u.anim = 'idle'; done(1.0); } return;
    case 'pull': if (a.step === 0) { a.step = 1; addZone(B, { ...base, kind: 'pull', x: u.x, z: u.z, r: v.radius, delay: 0.2, dur: v.dur, force: v.force, col: '#d8d0ff' }); addZone(B, { ...base, kind: 'nova', x: u.x, z: u.z, r: 6 * Math.max(1, S * 0.6), delay: v.dur + 0.2, dmg: 1.8, col: '#ff5a3a', knock: 14, launch: 8 }); u.anim = 'raise'; }
      if (a.t > v.dur + 0.4) { u.anim = 'idle'; done(1.2); } return;
    case 'nova': if (a.step === 0) { a.step = 1; addZone(B, { ...base, kind: 'nova', x: u.x, z: u.z, r: v.radius * Math.max(1, S * 0.55), delay: v.delay, dmg: v.dmg, col: '#ff5a3a', knock: 14, launch: 9 }); u.anim = 'raise'; }
      if (a.t > v.delay + 0.2) { u.anim = 'idle'; done(1.2); } return;
    case 'ring': if (a.step === 0) { a.step = 1; for (let i = 0; i < (v.count || 1); i++) B.schedule(i * 0.9, () => addZone(B, { ...base, kind: 'ring', x: u.x, z: u.z, delay: 0.5, speed: v.speed, maxR: v.maxR, dmg: v.dmg, col: u.fxCol, knock: 8, launch: 6 })); u.anim = 'raise';
        if (!B.flags.ringHint) { B.flags.ringHint = 1; B.hint('Shockwave rings: Dodge through them or get launched.'); } }
      if (a.t > 1.0) { u.anim = 'idle'; done(1.0); } return;
    case 'shield': if (a.step === 0) { a.step = 1; u.shieldUsed = u.phase; u.invulnShield = true; u.shieldAdds = [];
        for (let i = 0; i < v.n; i++) { const an = (i / v.n) * 6.28; const R = 14 + (u.rig.scale) * 2; const s = v.until === 'crystals' ? B.spawnCrystal(u.x + Math.cos(an) * R, u.z + Math.sin(an) * R, u.faction) : B.spawnTroop(v.troop, u.x + Math.cos(an) * R, u.z + Math.sin(an) * R, u.faction, { elite: true });
          if (s) { u.shieldAdds.push(s); u.adds.push(s); } }
        B.banner('WARDED', v.until === 'crystals' ? 'Shatter the anchor crystals!' : 'Defeat the ward-bearers!'); B.sfx('still', 1); u.anim = 'raise'; }
      if (a.t > 1.2) { u.anim = 'idle'; done(1.0); } return;
    case 'echoes': if (a.step === 0) { a.step = 1; for (let i = 0; i < v.n; i++) { const an = (i / v.n) * 6.28; const e = B.spawnTroop('echo', tg.x + Math.cos(an) * 7, tg.z + Math.sin(an) * 7, u.faction, { lifetime: 14, aggro: true }); if (e) { e.tint = [0.8, 0.88, 1, 0.5]; e.glow = 0.4; u.adds.push(e); } }
        B.sfx('still', 1); u.anim = 'cast'; u.atkP = 0.5; }
      if (a.t > 0.8) { u.anim = 'idle'; done(1.0); } return;
    case 'web': if (a.step === 0) { a.step = 1; for (let i = 0; i < v.n; i++) { const an = Math.random() * 6.28, r = i === 0 ? 0 : 4 + Math.random() * 9; addZone(B, { ...base, kind: 'web', x: tg.x + Math.cos(an) * r, z: tg.z + Math.sin(an) * r, r: v.radius, delay: 0.4, dur: v.dur, col: '#e6c8ff' }); } u.anim = 'cast'; u.atkP = 0.5; }
      if (a.t > 0.7) { u.anim = 'idle'; done(0.8); } return;
    default: done(0.5);
  }
}
