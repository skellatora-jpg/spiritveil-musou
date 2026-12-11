// AI for soldiers, archers, beasts, officers, allied heroes, summons and civilians.
// DW crowd feel: soldiers surround the player but only a few hold an "attack token" at once.
import { ENEMY_MOVES, MOVESETS } from '../../data/movesets.js';
import { startMove } from './combat.js';
import { angDiff, clamp } from '../engine/math.js';

const MAX_TOKENS = 4;

export function steer(u, tx, tz, mul = 1, stopDist = 0.6) {
  const dx = tx - u.x, dz = tz - u.z; const d = Math.hypot(dx, dz);
  if (d < stopDist) { u.desX = 0; u.desZ = 0; return d; }
  const s = u.spd * mul * (u.stilled > 0 ? 0.55 : 1) * (u.webbed > 0 ? 0.35 : 1);
  u.desX = dx / d * s; u.desZ = dz / d * s; u.faceTo = Math.atan2(dx, dz); return d;
}
function faceTarget(u, t) { u.face = Math.atan2(t.x - u.x, t.z - u.z); }

function pickTarget(B, u, range) {
  const ai = u.ai;
  const p = B.player;
  if (p && !p.dead && B.hostile(u, p) && Math.hypot(p.x - u.x, p.z - u.z) < Math.min(range, 16)) return p;
  return B.nearestHostile(u, range, u);
}

export function updateAI(B, u, dt) {
  u.desX = 0; u.desZ = 0; u.faceTo = null;
  if (u.busy || u.dead) { releaseToken(B, u); return; }
  const ai = u.ai; ai.t -= dt; ai.cd -= dt;
  switch (u.kind) {
    case 'soldier': case 'beast': return soldier(B, u, dt);
    case 'officer': return officer(B, u, dt);
    case 'hero': return hero(B, u, dt);
    case 'summon': case 'pet': return summon(B, u, dt);
    case 'civ': return civilian(B, u, dt);
  }
}

function releaseToken(B, u) { if (u.ai.token) { u.ai.token = false; B.tokens--; } }

function soldier(B, u, dt) {
  const ai = u.ai; const archer = u.data.role === 'archer';
  if (ai.t <= 0) { ai.t = 0.4 + Math.random() * 0.4; ai.target = pickTarget(B, u, archer ? 28 : (u.far ? 14 : 20)); }
  const t = ai.target;
  if (!t || t.dead) { releaseToken(B, u); return idleMarch(B, u); }
  const d = Math.hypot(t.x - u.x, t.z - u.z);
  const mv = ENEMY_MOVES[u.moves[ai.mi || 0]] || ENEMY_MOVES.soldierSlash;
  if (archer) {
    if (d > 22) steer(u, t.x, t.z, 0.9);
    else if (d < 9) steer(u, u.x - (t.x - u.x), u.z - (t.z - u.z), 0.7);
    else { faceTarget(u, t); if (ai.cd <= 0) { ai.cd = 2.6 + Math.random() * 2.2; startMove(B, u, mv); } }
    return;
  }
  const vsPlayer = t.kind === 'player';
  if (vsPlayer && !ai.token) {
    if (B.tokens < MAX_TOKENS && ai.cd <= 0 && d < 9) { ai.token = true; B.tokens++; ai.tokenT = 3 + Math.random() * 2; }
    else { // circle at a respectful distance (the musou crowd ring)
      const ring = 4.5 + (u.id % 5) * 0.6; const ang = Math.atan2(u.x - t.x, u.z - t.z) + ai.strafe * 0.6 * dt * 3;
      const gx = t.x + Math.sin(ang) * ring, gz = t.z + Math.cos(ang) * ring; steer(u, gx, gz, 0.55, 0.4); u.faceTo = Math.atan2(t.x - u.x, t.z - u.z); return;
    }
  }
  if (ai.token) { ai.tokenT -= dt; if (ai.tokenT <= 0) { releaseToken(B, u); ai.cd = 1.5 + Math.random() * 2; } }
  if (d > mv.range * 0.85) { steer(u, t.x, t.z, 1); return; }
  faceTarget(u, t);
  if (ai.cd <= 0) { ai.cd = (vsPlayer ? 1.4 : 1.8) + Math.random() * 1.8; startMove(B, u, mv); ai.mi = (ai.mi + 1 || 1) % u.moves.length; }
}

function idleMarch(B, u) {
  const ai = u.ai;
  if (u.leader && !u.leader.dead) { const L = u.leader; const k = u.id % 12; const a = (k / 12) * Math.PI * 2; steer(u, L.x + Math.sin(a) * (3 + (k % 3) * 1.5), L.z + Math.cos(a) * (3 + (k % 3) * 1.5), 0.9, 1.0); return; }
  if (ai.goal) { const d = steer(u, ai.goal[0], ai.goal[1], 0.75, 3); if (d < 4 && ai.route && ai.route.length) ai.goal = ai.route.shift(); return; }
  if (u.home) { const h = u.home; const k = u.id % 9; steer(u, h.x + Math.sin(k) * h.r * 0.6, h.z + Math.cos(k) * h.r * 0.6, 0.5, 1.5); }
}

function officer(B, u, dt) {
  const ai = u.ai;
  if (ai.t <= 0) { ai.t = 0.5; ai.target = pickTarget(B, u, ai.aggro || 24); }
  const t = ai.target; if (!t || t.dead) return idleMarch(B, u);
  const d = Math.hypot(t.x - u.x, t.z - u.z);
  ai.spT = (ai.spT ?? 6 + Math.random() * 4) - dt;
  if (ai.spT <= 0 && d < 7) { ai.spT = 8 + Math.random() * 5; faceTarget(u, t); startMove(B, u, ENEMY_MOVES.officerSpecial); B.popText(u, '!', '#ff6a4a'); return; }
  const combo = u.data.moves || ENEMY_MOVES.officerCombo;
  if (ai.chain > 0 && ai.chain < combo.length && d < 5) { faceTarget(u, t); startMove(B, u, combo[ai.chain]); ai.chain++; return; }
  ai.chain = 0;
  if (d > 3.2) { steer(u, t.x, t.z, 1); if (Math.random() < 0.002) u.guarding = true; return; }
  faceTarget(u, t);
  if (ai.cd <= 0) { ai.cd = 1.0 + Math.random() * 1.4; ai.chain = 1; startMove(B, u, combo[0]); u.guarding = false; }
  else { u.guarding = Math.random() < 0.6 && t.anim === 'atk'; }
}

// Allied named heroes use real character movesets and Musou
function hero(B, u, dt) {
  const ai = u.ai; const ms = u.data.moveset || MOVESETS.sabre;
  if (ai.t <= 0) { ai.t = 0.5; ai.target = B.nearestHostile(u, ai.post ? 26 : 30, u, true); }
  u.musou = Math.min(u.musouMax, u.musou + dt * 2.5);
  const p = B.player; const t = ai.target;
  const anchor = ai.post ? { x: ai.post[0], z: ai.post[1] } : (p && !p.dead ? p : null);
  if (anchor && (!t || t.dead || Math.hypot(t.x - anchor.x, t.z - anchor.z) > 30)) { const d = Math.hypot(anchor.x - u.x, anchor.z - u.z); if (d > 9) steer(u, anchor.x, anchor.z, 1.1, 6); return; }
  if (!t || t.dead) return;
  const d = Math.hypot(t.x - u.x, t.z - u.z);
  if (u.musou >= u.musouMax && d < 6 && B.heroMusou) { B.heroMusou(u); return; }
  const ranged = ms.normal[0].proj;
  if (ranged ? d > 16 : d > 3.0) { steer(u, t.x, t.z, 1); return; }
  faceTarget(u, t);
  if (ai.cd <= 0) {
    const n = ai.combo || 0;
    if (n >= 3 && Math.random() < 0.5) { const c = ms.charge[Math.min(n, ms.charge.length - 1)]; startMove(B, u, c); ai.combo = 0; ai.cd = 0.9 + Math.random(); }
    else { startMove(B, u, ms.normal[n % ms.normal.length]); ai.combo = n + 1; ai.cd = 0.05; if (ai.combo >= ms.normal.length) { ai.combo = 0; ai.cd = 1.0; } }
  }
}

function summon(B, u, dt) {
  const ai = u.ai;
  if (u.flags.turret) { if (ai.t <= 0) { ai.t = 0.3; ai.target = B.nearestHostile(u, 22, u); } const t = ai.target; if (t && !t.dead) { faceTarget(u, t); if (ai.cd <= 0) { ai.cd = 0.55; B.projBurst(u, { dmg: 0.9, range: 22, proj: { speed: 45, count: 1, kind: 'bolt' } }); } } return; }
  if (ai.t <= 0) { ai.t = 0.4; ai.target = B.nearestHostile(u, 20, u); }
  const t = ai.target; const p = B.player;
  if (!t || t.dead) { if (p) { const d = Math.hypot(p.x - u.x, p.z - u.z); if (d > 4) steer(u, p.x + Math.sin(u.id) * 2.5, p.z + Math.cos(u.id) * 2.5, 1.2, 1.5); } return; }
  const d = Math.hypot(t.x - u.x, t.z - u.z);
  if (d > 2.6) { steer(u, t.x, t.z, 1.3); return; }
  faceTarget(u, t);
  if (ai.cd <= 0) { ai.cd = 0.7 + Math.random() * 0.5; startMove(B, u, { ...ENEMY_MOVES.bite, dur: 0.5, dmg: u.flags.big ? 2.2 : 1.0, aoe: u.flags.big ? 3.5 : 0, arc: u.flags.big ? 6.3 : 1.2, knock: u.flags.big ? 8 : 3, launch: u.flags.big ? 6 : 0 }); }
}

function civilian(B, u, dt) {
  const ai = u.ai; const p = B.player;
  if (u.flags.cower && u.flags.cower > 0) { u.flags.cower -= dt; return; }
  const threat = B.nearestHostile(u, 6, u);
  if (threat) { u.flags.cower = 0.8; u.anim = 'guard'; return; }
  if (ai.route && ai.route.length) {
    const near = !ai.needEscort || (p && Math.hypot(p.x - u.x, p.z - u.z) < 26);
    if (!near) return;
    const g = ai.route[0]; const d = steer(u, g[0] + (u.id % 5 - 2) * 1.2, g[1] + (u.id % 3 - 1) * 1.2, 1, 2);
    if (d < 3) ai.route.shift();
  } else if (ai.goal) steer(u, ai.goal[0], ai.goal[1], 0.6, 3);
}
