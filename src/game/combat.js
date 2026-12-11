// Combat core: move execution, hit detection, damage, reactions, projectiles and telegraphed zones.
import { clamp, angDiff, hexToRgb } from '../engine/math.js';

const tmp = [];
const FXCOL = { petal: '#ff8ac4', wolf: '#6ac8ff', ice: '#bfe8ff', fire: '#ff7a2a', forge: '#ffb35a', steel: '#f2e2a8', light: '#fff1b8', luck: '#ffd75a', blast: '#ffb04a', stew: '#ffe0a0', hex: '#c79aff', time: '#cfe2ff', silk: '#e6c8ff', tide: '#9aa8ff' };

export function startMove(B, u, move) {
  u.anim = 'atk'; u.move = move; u.atkP = 0; u.moveT = 0; u.hitsDone = 0; u.struck = false;
  if (move.telegraph && B.parts) B.parts.telegraph(u.x, u.z, u.y, move.aoe || move.range, [1, 0.3, 0.2], move.dur * move.s0);
}

export function updateMove(B, u, dt) {
  const m = u.move; if (!m) { u.anim = 'idle'; return; }
  u.moveT += dt; u.atkP = u.moveT / m.dur;
  const s0 = m.s0 ?? 0.3, s1 = m.s1 ?? 0.55;
  // lunge during active frames
  if (m.lunge && u.atkP >= s0 * 0.7 && u.atkP <= s1 && !u.rooted) { const sp = m.lunge / (m.dur * (s1 - s0 * 0.7)); u.x += Math.sin(u.face) * sp * dt; u.z += Math.cos(u.face) * sp * dt; }
  const hits = m.hits || 1;
  while (u.hitsDone < hits) { const tick = s0 + (s1 - s0) * (hits > 1 ? u.hitsDone / (hits - 1) : 0); if (u.atkP >= tick) { strike(B, u, m, u.hitsDone); u.hitsDone++; } else break; }
  if (u.atkP >= 1) { u.anim = 'idle'; u.move = null; }
}

export function forward(u, d) { return [u.x + Math.sin(u.face) * d, u.z + Math.cos(u.face) * d]; }

function strike(B, u, m, idx) {
  const col = u.fxCol || [1, 1, 1];
  if (idx === 0) { B.sfx(m.sfx || 'swing', u.kind === 'player' ? 1 : 0.4, u); moveFx(B, u, m, col); }
  if (m.heal && idx === 0) { for (const a of B.alliesNear(u, m.aoe || 6)) healUnit(B, a, a.maxHp * m.heal); }
  if (m.proj) { spawnProj(B, u, m); return; }
  if (m.line) { lineHit(B, u, m); return; }
  const aoeAll = (m.arc || 0) >= 6.2;
  let cx = u.x, cz = u.z, R = m.range;
  if (m.aoe && !aoeAll) { [cx, cz] = forward(u, m.range - m.aoe * 0.5); R = m.aoe; }
  else if (m.aoe && aoeAll && m.range > m.aoe + 1) { [cx, cz] = forward(u, m.range - m.aoe); R = m.aoe; }
  const r2 = (R + 1.2) * (R + 1.2);
  B.grid.query(cx, cz, R + 2, tmp);
  for (const t of tmp) {
    if (t.dead || t === u || !B.hostile(u, t)) continue;
    const dx = t.x - cx, dz = t.z - cz; const d2 = dx * dx + dz * dz; const tr = (t.radius || 0.5);
    if (d2 > (R + tr) * (R + tr) && d2 > r2) continue;
    if (!aoeAll && !m.aoe) { const ang = Math.atan2(t.x - u.x, t.z - u.z); if (Math.abs(angDiff(u.face, ang)) > (m.arc || 2) / 2 + 0.25 && d2 > 1.5) continue; }
    if (Math.abs((t.y || 0) - (u.y || 0)) > 4 + R * 0.3) continue;
    applyHit(B, u, t, m, 1 / Math.max(1, (m.hits || 1) * 0.55));
  }
}

function lineHit(B, u, m) {
  const len = m.line, w = m.aoe || 2.5; const fx = Math.sin(u.face), fz = Math.cos(u.face);
  B.grid.query(u.x + fx * len / 2, u.z + fz * len / 2, len / 2 + w, tmp);
  for (const t of tmp) { if (t.dead || !B.hostile(u, t)) continue; const dx = t.x - u.x, dz = t.z - u.z; const along = dx * fx + dz * fz, side = Math.abs(dx * fz - dz * fx);
    if (along > -1 && along < len && side < w) applyHit(B, u, t, m, 1); }
  for (let i = 2; i < len; i += 1.5) B.parts.burst(u.x + fx * i, B.world.heightAt(u.x + fx * i, u.z + fz * i) + 0.3, u.z + fz * i, 3, u.fxCol, 6, 0.5, 0.5, 6, 12);
}

function moveFx(B, u, m, col) {
  const P = B.parts; if (!P) return; const y = u.y + 1.1 * (u.rig?.scale || 1); const [fx, fz] = forward(u, m.range * 0.45);
  switch (m.fx) {
    case 'slash': P.slash(u.x, y, u.z, u.face, m.range * 0.8, col, Math.min(m.arc || 2, 3), m.anim === 'slashR' ? -1 : 1); break;
    case 'petals': P.slash(u.x, y, u.z, u.face, m.range * 0.85, col, Math.min(m.arc, 6.2)); P.petals(u.x, y, u.z, 18, m.range); break;
    case 'petalBurst': P.petals(fx, y, fz, 40, 3); P.ring(fx, u.y, fz, m.aoe || 4, col); break;
    case 'petalLine': for (let i = 0; i < 8; i++) { const [px, pz] = forward(u, i); P.petals(px, y, pz, 4, 1); } break;
    case 'quake': { const [qx, qz] = (m.arc || 0) >= 6.2 ? [u.x, u.z] : forward(u, m.range * 0.6); P.ring(qx, B.world.heightAt(qx, qz), qz, m.aoe || 5, [1, 0.85, 0.6]); P.dust(qx, B.world.heightAt(qx, qz), qz, 14); B.shake(0.35); break; }
    case 'wolfSpin': case 'wolfLine': P.slash(u.x, y, u.z, u.face, m.range * 0.9, [0.4, 0.8, 1], 6.2); P.burst(u.x, y, u.z, 14, [0.4, 0.8, 1], 9, 0.5, 0.6, 0, 0); break;
    case 'frost': P.slash(u.x, y, u.z, u.face, m.range * 0.8, [0.75, 0.92, 1], m.arc); P.shards(u.x, y, u.z, 6); break;
    case 'iceBloom': case 'iceRain': { const [ix, iz] = m.range > 7 ? forward(u, m.range * 0.6) : [u.x, u.z]; P.ring(ix, u.y, iz, m.aoe, [0.75, 0.92, 1]); P.shards(ix, u.y + 1, iz, 20); break; }
    case 'flameArc': P.slash(u.x, y, u.z, u.face, m.range * 0.8, [1, 0.5, 0.15], m.arc); P.embers(fx, y, fz, 10); break;
    case 'flameRing': P.ring(u.x, u.y, u.z, m.aoe || m.range, [1, 0.45, 0.1]); P.embers(u.x, u.y + 0.5, u.z, 20); break;
    case 'eruption': case 'explosion': { const [ex, ez] = (m.arc || 0) >= 6.2 && m.range <= (m.aoe || 0) + 1 ? [u.x, u.z] : forward(u, Math.max(0, m.range - (m.aoe || 0))); P.burst(ex, u.y + 0.5, ez, 40, [1, 0.55, 0.15], 12, 0.9, 0.7, 0, 10); P.ring(ex, u.y, ez, m.aoe || 4, [1, 0.6, 0.2]); B.shake(0.45); B.sfx('boom', 0.6); break; }
    case 'sparks': P.burst(u.x, y, u.z, 16, [1, 0.8, 0.4], 10, 0.25, 0.4, 0, 14); break;
    case 'fissure': break;
    case 'light': P.slash(u.x, y, u.z, u.face, m.range * 0.85, [1, 0.95, 0.7], m.arc); break;
    case 'lightLine': for (let i = 0; i < 10; i++) { const [px, pz] = forward(u, i * 0.8); P.add(px, y, pz, 0, 0.5, 0, 0.4, 0.8, [1, 0.95, 0.7], 0.9, 0); } break;
    case 'lightPillar': P.pillar(u.x, u.y, u.z, 8, [1, 0.95, 0.7], 30); P.ring(u.x, u.y, u.z, m.aoe, [1, 0.95, 0.7]); B.shake(0.3); break;
    case 'sealField': P.ring(u.x, u.y, u.z, m.aoe, [1, 0.95, 0.7]); P.ring(u.x, u.y, u.z, m.aoe * 0.6, [1, 0.95, 0.7]); break;
    case 'boltRain': { const [bx, bz] = forward(u, 6); for (let i = 0; i < 24; i++) P.add(bx + (Math.random() - 0.5) * m.aoe * 1.6, u.y + 10, bz + (Math.random() - 0.5) * m.aoe * 1.6, 0, -30, 0, 0.35, 0.3, [1, 0.9, 0.6], 1, 4, 0, 0, 0, 0, 3); break; }
    case 'buttonRain': for (let i = 0; i < 30; i++) P.add(u.x + (Math.random() - 0.5) * m.aoe * 2, u.y + 8 + Math.random() * 4, u.z + (Math.random() - 0.5) * m.aoe * 2, 0, -18, 0, 0.6, 0.25, [1, 0.85, 0.3], 1, 6, 10, 8); break;
    case 'stew': P.ring(u.x, u.y, u.z, m.aoe, [1, 0.9, 0.6]); P.burst(u.x, u.y + 1, u.z, 20, [1, 0.9, 0.6], 4, 0.4, 1, 0, -2); break;
    case 'hex': P.slash(u.x, y, u.z, u.face, m.range * 0.85, [0.75, 0.55, 1], m.arc); break;
    case 'hexBurst': P.ring(u.x, u.y, u.z, m.aoe, [0.75, 0.55, 1]); P.burst(u.x, u.y + 1, u.z, 26, [0.75, 0.55, 1], 10, 0.5, 0.6, 0, 0); break;
    case 'croc': P.dust(fx, u.y, fz, 10); P.ring(fx, u.y, fz, m.aoe || 4, [0.5, 0.7, 0.3]); break;
    case 'splash': P.ring(u.x, u.y, u.z, m.aoe || m.range, [0.55, 0.6, 1]); P.burst(u.x, u.y + 0.5, u.z, 18, [0.55, 0.6, 1], 8, 0.5, 0.6, 0, 14); break;
  }
}

export function hostileTo(B, a, b) { return B.hostile(a, b); }

// ---- Damage
export function applyHit(B, att, t, m, mult = 1) {
  if (t.dead || t.inv > 0) return false;
  if (t.invulnShield) { if (att.kind === 'player') { B.parts.ring(t.x, t.y + 1, t.z, 2.5, [1, 1, 1], 0.2); B.sfx('clang', 0.3); } return false; }
  const isHeroAtt = att.kind === 'player' || att.kind === 'hero' || att.kind === 'summon' || att.kind === 'pet';
  // Guard: frontal block
  if (t.guarding || (t.guardRate && t.anim !== 'atk' && !t.stun && Math.random() < t.guardRate * (t.kind === 'boss' ? 0.5 : 1))) {
    const ang = Math.atan2(att.x - t.x, att.z - t.z);
    if (Math.abs(angDiff(t.face, ang)) < 1.2 && !m.unblockable) {
      const gd = att.atk * (m.dmg || 1) * mult * (m.super ? 1.6 : 1);
      t.guardHp -= gd * (t.kind === 'player' ? 0.6 : 0.35);
      B.parts.burst(t.x + Math.sin(t.face) * 0.6, t.y + 1.2, t.z + Math.cos(t.face) * 0.6, 6, [1, 0.95, 0.7], 6, 0.2, 0.25, 0, 10);
      B.sfx('clang', isHeroAtt || t.kind === 'player' ? 0.8 : 0.3);
      if (t.guardHp <= 0 && !(t.kind === 'player' && t.data.unbreakableGuard)) { t.guardHp = 100; t.guarding = false; t.stun = 1.1; t.anim = 'hit'; B.popText(t, 'GUARD BREAK', '#ffd060'); }
      else { t.vx += Math.sin(att.face) * 2; t.vz += Math.cos(att.face) * 2; return false; }
    }
  }
  let dmg = att.atk * (m.dmg || 1) * mult * (0.92 + Math.random() * 0.16);
  // modifiers
  dmg *= B.dmgMul(att, t, m);
  let crit = false; const critCh = (att.data.crit || 0.05) + (t.frozen > 0 ? 0.25 : 0);
  if (isHeroAtt && Math.random() < critCh) { crit = true; dmg *= 1.75; }
  if (t.hex > 0) dmg *= 1.25;
  dmg *= 60 / (60 + (t.def || 0));
  if (!isHeroAtt && (t.kind === 'player' || t.kind === 'hero')) dmg *= B.enemyDmgMul;
  dmg = Math.max(1, Math.round(dmg));
  t.hp -= dmg; t.dmgTaken += dmg; t.flash = 1; t.lastHitBy = att;
  if (m.freeze) t.frozen = Math.max(t.frozen, t.kind === 'boss' ? m.freeze * 0.3 : m.freeze);
  if (m.burn) t.burn = Math.max(t.burn, m.burn);
  if (m.hex) t.hex = Math.max(t.hex, m.hex);
  if (m.stagger && t.kind !== 'boss') t.stun = Math.max(t.stun, 0.5);
  if (att.kind === 'player' && att.data.oathStrip && (t.stilled || t.invulnShield)) { t.stilled = 0; }
  // reactions
  const heavy = (m.knock || 0) >= 7 || (m.launch || 0) > 0;
  const armored = t.superArmor > 0 || (t.kind === 'boss') || (t.kind === 'player' && t.anim === 'atk' && t.data.superArmor && !heavy);
  if (!armored && t.hp > 0) {
    const kb = (m.knock || 2) * (t.kind === 'officer' || t.kind === 'hero' ? 0.5 : 1) * (t.rooted ? 0 : 1);
    t.vx = Math.sin(att.face) * kb * 1.5; t.vz = Math.cos(att.face) * kb * 1.5;
    if (m.launch && t.kind !== 'officer' && !t.rooted) { t.vy = m.launch; t.air = true; }
    else if (m.launch && t.kind === 'officer') { t.vy = m.launch * 0.45; t.air = true; }
    if (t.anim === 'atk' && t.kind !== 'soldier' && t.kind !== 'beast') { t.poise = (t.poise || 0) + dmg; if (t.poise < t.maxHp * 0.04) { /* keep attacking */ } else { t.poise = 0; t.move = null; t.anim = 'hit'; t.stun = 0.35; } }
    else { t.move = null; t.anim = (heavy && (t.kind === 'soldier' || t.kind === 'beast' || t.kind === 'civ')) ? 'down' : 'hit'; t.stun = heavy ? 0.9 : 0.32; t.downT = 0; }
  } else if (t.kind === 'boss') {
    t.poise = (t.poise || 0) + dmg; if (t.poise > t.maxHp * 0.05 && !t.rooted) { t.poise = 0; t.move = null; t.anim = 'hit'; t.stun = 0.7; t.bossAct = null; B.popText(t, 'STAGGER', '#fff'); }
  }
  // feedback
  const hy = t.y + 1.2 * (t.rig?.scale || 1);
  if (isHeroAtt) {
    B.parts.burst(t.x, hy, t.z, crit ? 10 : 5, crit ? [1, 0.9, 0.5] : att.fxCol, crit ? 9 : 6, 0.3, 0.35, 0, 10);
    if (att.kind === 'player') { B.combo(dmg); att.musou = Math.min(att.musouMax, att.musou + (m.musouGain ?? 1.2) * (B.musouMul || 1)); B.hitstop = Math.max(B.hitstop, crit ? 0.06 : 0.025); if (crit) B.shake(0.15); }
    if (att.kind === 'player' || t.kind !== 'soldier') B.dmgNumber(t, dmg, crit, att.kind === 'player');
    B.sfx(crit ? 'crit' : 'hit', att.kind === 'player' ? 0.9 : 0.25, t);
  } else if (t.kind === 'player') {
    t.musou = Math.min(t.musouMax, t.musou + dmg * 0.04);
    B.dmgNumber(t, dmg, false, false, true); B.shake(Math.min(0.4, dmg / 150)); B.sfx('hit', 0.8); B.onPlayerHurt(dmg);
  }
  if (t.hp <= 0) B.kill(t, att);
  return true;
}

export function damageRaw(B, t, dmg, att, col) {
  if (t.dead || t.inv > 0 || t.invulnShield) return;
  if (att && !(att.kind === 'player' || att.kind === 'hero') && (t.kind === 'player' || t.kind === 'hero')) dmg *= B.enemyDmgMul;
  dmg = Math.max(1, Math.round(dmg * 60 / (60 + (t.def || 0))));
  t.hp -= dmg; t.flash = 0.6; if (t.kind === 'player') { B.dmgNumber(t, dmg, false, false, true); B.onPlayerHurt(dmg); } else if (t.kind !== 'soldier') B.dmgNumber(t, dmg, false, false);
  if (t.hp <= 0) B.kill(t, att);
}

export function healUnit(B, u, amt) { if (u.dead) return; const h = Math.min(u.maxHp - u.hp, amt); if (h <= 0) return; u.hp += h; if (u.kind === 'player' || u.kind === 'hero') B.popText(u, '+' + Math.round(h), '#8aff9a'); }

// ---- Projectiles
export function spawnProj(B, u, m) {
  const p = m.proj; const n = p.count || 1; const spread = p.spread || 0;
  let aim = u.face;
  if (u.kind === 'player' && !p.noAim) { const tg = B.autoTarget(u, m.range, 0.7); if (tg) aim = Math.atan2(tg.x - u.x, tg.z - u.z); }
  for (let i = 0; i < n; i++) {
    const a = aim + (n > 1 ? (i / (n - 1) - 0.5) * spread * 2 : 0) + (u.kind !== 'player' && u.kind !== 'hero' ? (Math.random() - 0.5) * 0.08 : 0);
    const y = u.y + 1.2 * (u.rig?.scale || 1);
    B.projs.push({ x: u.x + Math.sin(a) * 0.8, y, z: u.z + Math.cos(a) * 0.8, vx: Math.sin(a) * p.speed, vz: Math.cos(a) * p.speed, vy: p.arc ? 7 : 0, grav: p.arc ? 16 : 0,
      owner: u, faction: u.faction, m, kind: p.kind, life: (m.range / p.speed) * 1.15 + (p.arc ? 0.6 : 0), size: p.size || 1, pierce: p.pierce || 0, hit: new Set(), explode: p.explode || 0, homing: p.homing || 0 });
  }
}

const PCOL = { arrow: [1, 0.95, 0.85], iceArrow: [0.7, 0.9, 1], fireball: [1, 0.5, 0.15], bigFire: [1, 0.45, 0.1], bolt: [1, 0.9, 0.6], button: [1, 0.85, 0.3], bomb: [0.3, 0.3, 0.3], hexbolt: [0.75, 0.5, 1],
  glob: [0.5, 0.55, 1], bullet: [1, 1, 0.8], lightOrb: [1, 0.95, 0.7], silk: [0.9, 0.8, 1], feather: [1, 0.97, 0.85], windblade: [0.8, 0.9, 1], thorn: [0.6, 1, 0.3] };

export function updateProjs(B, dt) {
  const P = B.parts; const arr = B.projs;
  for (let i = arr.length - 1; i >= 0; i--) {
    const p = arr[i]; p.life -= dt;
    if (p.homing) { const tg = B.nearestHostile(p, 14, p.owner); if (tg) { const a = Math.atan2(tg.x - p.x, tg.z - p.z), cur = Math.atan2(p.vx, p.vz); const na = cur + clamp(angDiff(cur, a), -3 * dt, 3 * dt); const sp = Math.hypot(p.vx, p.vz); p.vx = Math.sin(na) * sp; p.vz = Math.cos(na) * sp; } }
    p.vy -= p.grav * dt; p.x += p.vx * dt; p.z += p.vz * dt; p.y += p.vy * dt;
    const gy = B.world.heightAt(p.x, p.z); let done = p.life <= 0 || (p.grav && p.y < gy + 0.2);
    if (!done && !p.grav) {
      B.grid.query(p.x, p.z, 2.5, tmp);
      for (const t of tmp) {
        if (t.dead || p.hit.has(t) || !B.hostileF(p.faction, t.faction)) continue;
        const rr = (t.radius || 0.5) + 0.4 * p.size; if ((t.x - p.x) ** 2 + (t.z - p.z) ** 2 > rr * rr || Math.abs(p.y - t.y - 1) > 2.2 * (t.rig?.scale || 1)) continue;
        p.hit.add(t); const fakeAtt = p.owner.dead ? { ...p.owner, face: Math.atan2(p.vx, p.vz) } : p.owner; const of = fakeAtt.face; fakeAtt.face = Math.atan2(p.vx, p.vz);
        applyHit(B, fakeAtt, t, p.m, 1); fakeAtt.face = of;
        if (p.explode) { done = true; break; }
        if (p.pierce <= 0) { done = true; break; }
      }
    }
    const c = PCOL[p.kind] || [1, 1, 1];
    if (done) {
      if (p.explode) explode(B, p, p.explode);
      else P.burst(p.x, p.y, p.z, 4, c, 4, 0.25, 0.25, 0, 6);
      arr.splice(i, 1); continue;
    }
    // draw
    const ang = Math.atan2(p.vx, p.vz);
    if (p.kind === 'bomb') P.add(p.x, p.y, p.z, 0, 0, 0, 0.02, 0.35 * p.size, [0.2, 0.2, 0.2], 1, 0, 0, 0, 1);
    if (p.kind === 'fireball' || p.kind === 'bigFire') { P.add(p.x, p.y, p.z, 0, 0, 0, 0.05, 0.6 * p.size, c, 1, 0); if (Math.random() < 0.6) P.embers(p.x, p.y, p.z, 1); }
    else B.r.fx(p.x, p.y, p.z, 0.35 * p.size, c[0], c[1], c[2], 1, 0, p.kind === 'button' ? 6 : 0);
    if (p.kind !== 'bomb') B.r.fx(p.x - p.vx * 0.02, p.y, p.z - p.vz * 0.02, 0.18 * p.size, c[0], c[1], c[2], 0.8, Math.PI / 2 - ang + Math.PI / 2, 4, 0, 4);
  }
}

export function explode(B, p, r) {
  const P = B.parts; P.burst(p.x, p.y + 0.3, p.z, 34, [1, 0.6, 0.2], 11, 0.8, 0.6, 0, 8); P.ring(p.x, B.world.heightAt(p.x, p.z), p.z, r, [1, 0.6, 0.2]); B.shake(0.3); B.sfx('boom', 0.6, p);
  B.grid.query(p.x, p.z, r + 1, tmp);
  const att = p.owner; const of = att.face;
  for (const t of tmp) { if (t.dead || !B.hostileF(p.faction, t.faction)) continue; if ((t.x - p.x) ** 2 + (t.z - p.z) ** 2 > (r + t.radius) ** 2) continue; att.face = Math.atan2(t.x - p.x, t.z - p.z); applyHit(B, att, t, { ...p.m, knock: 7, launch: 6 }, 1); }
  att.face = of;
}

// ---- Zones (telegraphs, persistent fields)
export function addZone(B, z) { z.t = 0; z.col = z.col ? (typeof z.col === 'string' ? hexToRgb(z.col) : z.col) : [1, 0.35, 0.25]; B.zones.push(z); return z; }

export function updateZones(B, dt) {
  const P = B.parts;
  for (let i = B.zones.length - 1; i >= 0; i--) {
    const z = B.zones[i]; z.t += dt; const y = B.world.heightAt(z.x, z.z);
    const armed = z.t >= (z.delay || 0);
    if (z.kind === 'circle' || z.kind === 'nova') {
      if (!armed) { B.r.fx(z.x, y + 0.08, z.z, z.r, z.col[0], z.col[1], z.col[2], 0.35 + 0.4 * (z.t / z.delay), 0, 5, 1, 1, 'alpha'); B.r.fx(z.x, y + 0.1, z.z, z.r * (z.t / z.delay), z.col[0], z.col[1], z.col[2], 0.5, 0, 0, 1, 1, 'alpha'); }
      else if (!z.done) { z.done = true; zoneHit(B, z, (t) => (t.x - z.x) ** 2 + (t.z - z.z) ** 2 < (z.r + t.radius) ** 2); zoneFx(B, z, y); }
      if (z.done && z.t > z.delay + 0.1) B.zones.splice(i, 1);
    } else if (z.kind === 'line') {
      const fx = Math.sin(z.ang), fz = Math.cos(z.ang);
      if (!armed) { for (let k = 1; k < z.len; k += 2.2) B.r.fx(z.x + fx * k, B.world.heightAt(z.x + fx * k, z.z + fz * k) + 0.1, z.z + fz * k, z.w, z.col[0], z.col[1], z.col[2], 0.35 + 0.3 * z.t / z.delay, 0, 5, 1, 1, 'alpha'); }
      else if (!z.done) { z.done = true; zoneHit(B, z, (t) => { const dx = t.x - z.x, dz = t.z - z.z; const al = dx * fx + dz * fz; return al > -1 && al < z.len && Math.abs(dx * fz - dz * fx) < z.w + t.radius; });
        for (let k = 1; k < z.len; k += 1.6) { const px = z.x + fx * k, pz = z.z + fz * k; const py = B.world.heightAt(px, pz); if (z.fx === 'thorn') P.add(px, py + 0.5, pz, 0, 6, 0, 0.6, 0.8, z.col, 1, 6, 10); else P.pillar(px, py, pz, 3, z.col, 3, 0.5); } B.shake(0.2); }
      if (z.done && z.t > z.delay + 0.1) B.zones.splice(i, 1);
    } else if (z.kind === 'ring') { // expanding shockwave ring; jump/dodge through it
      const R = (z.t - (z.delay || 0)) * z.speed; if (!armed) { B.r.fx(z.x, y + 0.1, z.z, 3, z.col[0], z.col[1], z.col[2], 0.8, 0, 2, 1); continue; }
      B.r.fx(z.x, y + 0.2, z.z, R, z.col[0], z.col[1], z.col[2], 0.9, 0, 2, 1, 1, 'add');
      zoneHit(B, z, (t) => { const d = Math.hypot(t.x - z.x, t.z - z.z); return Math.abs(d - R) < 1.0 && t.y < 0.9 + B.world.heightAt(t.x, t.z); }, true);
      if (R > z.maxR) B.zones.splice(i, 1);
    } else if (z.kind === 'beam') { // rotating beam from owner
      if (z.owner?.dead) { B.zones.splice(i, 1); continue; }
      if (z.owner) { z.x = z.owner.x; z.z = z.owner.z; }
      if (!armed) { const fx = Math.sin(z.ang), fz = Math.cos(z.ang); for (let k = 2; k < z.len; k += 3) B.r.fx(z.x + fx * k, y + 0.1, z.z + fz * k, z.w * 0.8, 1, 0.4, 0.3, 0.4, 0, 5, 1, 1, 'alpha'); continue; }
      z.ang += z.turn * dt; const fx = Math.sin(z.ang), fz = Math.cos(z.ang);
      for (let k = 2; k < z.len; k += 1.5) { const px = z.x + fx * k, pz = z.z + fz * k; B.r.fx(px, B.world.heightAt(px, pz) + 1.4, pz, z.w * 0.9, z.col[0], z.col[1], z.col[2], 0.85, 0, 0); }
      z.tick = (z.tick || 0) - dt; if (z.tick <= 0) { z.tick = 0.25; zoneHit(B, z, (t) => { const dx = t.x - z.x, dz = t.z - z.z; const al = dx * fx + dz * fz; return al > 0 && al < z.len && Math.abs(dx * fz - dz * fx) < z.w + t.radius; }, true); }
      if (z.t > z.delay + z.dur) B.zones.splice(i, 1);
    } else if (z.kind === 'still' || z.kind === 'web' || z.kind === 'pollen' || z.kind === 'pull') {
      const a = armed ? 0.32 : 0.15; B.r.fx(z.x, y + 0.08, z.z, z.r, z.col[0], z.col[1], z.col[2], a, 0, 5, 1, 1, 'alpha');
      if (armed) { if (Math.random() < 0.5) P.add(z.x + (Math.random() - 0.5) * z.r * 1.5, y + 0.3, z.z + (Math.random() - 0.5) * z.r * 1.5, 0, 1, 0, 1, 0.3, z.col, 0.6, 0);
        for (const t of B.heroUnits()) { if ((t.x - z.x) ** 2 + (t.z - z.z) ** 2 > z.r * z.r) continue;
          if (z.kind === 'still') { t.stilled = 0.3; t.musou = Math.max(0, t.musou - 6 * dt); }
          if (z.kind === 'web') t.webbed = 0.3;
          if (z.kind === 'pollen') { t.stilled = 0.3; z.tick2 = (z.tick2 || 0) - dt; if (z.tick2 <= 0) { z.tick2 = 0.5; damageRaw(B, t, z.dmg || 10, z.owner); } }
          if (z.kind === 'pull') { const d = Math.hypot(t.x - z.x, t.z - z.z) || 1; t.vx -= (t.x - z.x) / d * z.force * dt * 4; t.vz -= (t.z - z.z) / d * z.force * dt * 4; }
        } }
      if (z.dispel) { B.zones.splice(i, 1); P.petals(z.x, y + 1, z.z, 30, z.r); continue; }
      if (z.t > (z.delay || 0) + z.dur) B.zones.splice(i, 1);
    }
  }
}

function zoneHit(B, z, test, once) {
  z.hitSet = z.hitSet || new Set();
  B.grid.query(z.x, z.z, (z.r || z.len || 10) + 4, tmp);
  for (const t of tmp) {
    if (t.dead || !B.hostileF(z.faction, t.faction) || t.inv > 0) continue; if (once && z.hitSet.has(t)) continue;
    if (!test(t)) continue; z.hitSet.add(t);
    const att = z.owner && !z.owner.dead ? z.owner : { atk: z.atk || 15, face: 0, fxCol: z.col, kind: 'zone', data: {}, x: z.x, z: z.z, y: 0 };
    const of = att.face; att.face = Math.atan2(t.x - z.x, t.z - z.z);
    applyHit(B, att, t, { dmg: z.dmg || 1, knock: z.knock ?? 6, launch: z.launch ?? 5, unblockable: z.unblockable }, 1);
    att.face = of;
  }
}

function zoneFx(B, z, y) {
  const P = B.parts;
  if (z.fx === 'root' || z.fx === 'thorn') { for (let k = 0; k < 5; k++) P.add(z.x + (Math.random() - 0.5) * z.r, y + 0.5, z.z + (Math.random() - 0.5) * z.r, 0, 7, 0, 0.7, 0.9, z.col, 1, 6, 12); P.ring(z.x, y, z.z, z.r, z.col); }
  else if (z.fx === 'lightPillar') { P.pillar(z.x, y, z.z, 12, z.col, 24, 0.7); P.ring(z.x, y, z.z, z.r, z.col); }
  else if (z.fx === 'splinter' || z.fx === 'silk') { P.shards(z.x, y + 0.5, z.z, 10, z.col); P.ring(z.x, y, z.z, z.r, z.col); }
  else if (z.fx === 'steam') { P.burst(z.x, y, z.z, 20, [0.9, 0.85, 0.8], 5, 1.0, 0.9, 0, -3); }
  else { P.burst(z.x, y + 0.3, z.z, 24, z.col, 10, 0.7, 0.6, 0, 8); P.ring(z.x, y, z.z, z.r, z.col); }
  B.shake(0.18); B.sfx(z.kind === 'nova' ? 'boom' : 'heavy', 0.5, z);
}
