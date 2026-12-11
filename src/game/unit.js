// Unit model shared by heroes, officers, soldiers, beasts, pets and bosses.
import { buildRig } from '../engine/rig.js';
import { hexToRgb } from '../engine/math.js';

const rigCache = new Map();
export function rigFor(key, look) { if (!rigCache.has(key)) rigCache.set(key, buildRig(look)); return rigCache.get(key); }

let NEXT_ID = 1;
export class Unit {
  constructor(o) {
    this.id = NEXT_ID++;
    this.kind = o.kind;               // player | hero | officer | soldier | beast | boss | civ | pet | summon
    this.faction = o.faction; this.name = o.name || ''; this.title = o.title || '';
    this.x = o.x; this.z = o.z; this.y = 0; this.vy = 0; this.vx = 0; this.vz = 0; this.face = o.face || 0;
    this.maxHp = o.hp; this.hp = o.hp; this.atk = o.atk; this.def = o.def || 0; this.spd = o.spd || 5.5;
    this.rig = o.rig; this.radius = o.radius || 0.55 * (o.rig?.scale || 1); this.scaleMul = 1;
    this.anim = 'idle'; this.atkP = 0; this.move = null; this.moveT = 0; this.hitsDone = 0; this.walkPh = Math.random() * 6; this.speed2D = 0;
    this.combo = 0; this.comboT = 0; this.queued = null; this.chargeIdx = -1;
    this.stun = 0; this.inv = 0; this.flash = 0; this.dead = false; this.downT = 0; this.downed = 0; this.air = false;
    this.guarding = false; this.guardHp = o.guardHp || 100; this.guardRate = o.guard || 0;
    this.musou = 0; this.musouMax = o.musou || 100; this.art = 0; this.artMax = o.artCD || 14;
    this.buffs = {}; this.frozen = 0; this.burn = 0; this.hex = 0; this.stilled = 0; this.webbed = 0;
    this.squad = o.squad || null; this.leader = o.leader || null; this.home = o.home || null; this.base = o.base || null;
    this.ai = { t: Math.random(), target: null, state: 'idle', cd: 1 + Math.random() * 2, token: false, strafe: Math.random() < 0.5 ? 1 : -1, ...o.ai };
    this.data = o.data || {}; this.charId = o.charId || null; this.troopId = o.troopId || null; this.officerId = o.officerId || null; this.bossId = o.bossId || null;
    this.moves = o.moves || []; this.tint = null; this.glow = 0; this.bladeGlow = 0;
    this.superArmor = o.superArmor || 0; this.rooted = !!o.rooted; this.invulnShield = false;
    this.lastHitBy = null; this.koCount = 0; this.dmgTaken = 0; this.lifetime = o.lifetime || 0;
    this.color = o.color ? hexToRgb(o.color) : null; this.fxCol = o.fxCol ? hexToRgb(o.fxCol) : [1, 1, 1];
    this.holdForward = 0; this.far = false; this.flags = o.flags || {};
  }
  get alive() { return !this.dead; }
  get busy() { return this.anim === 'atk' || this.anim === 'musou' || this.anim === 'hit' || this.anim === 'down' || this.anim === 'dodge' || this.anim === 'cast' || this.stun > 0 || this.frozen > 0; }
  hpPct() { return this.hp / this.maxHp; }
}

// Spatial hash for crowd queries/separation
export class Grid {
  constructor(cell = 6) { this.cell = cell; this.map = new Map(); }
  clear() { this.map.clear(); }
  key(x, z) { return ((Math.floor(x / this.cell) + 512) << 10) | (Math.floor(z / this.cell) + 512); }
  insert(u) { const k = this.key(u.x, u.z); let a = this.map.get(k); if (!a) { a = []; this.map.set(k, a); } a.push(u); }
  query(x, z, r, out = []) {
    out.length = 0; const c = this.cell; const x0 = Math.floor((x - r) / c), x1 = Math.floor((x + r) / c), z0 = Math.floor((z - r) / c), z1 = Math.floor((z + r) / c);
    for (let i = x0; i <= x1; i++) for (let j = z0; j <= z1; j++) { const a = this.map.get(((i + 512) << 10) | (j + 512)); if (a) for (const u of a) out.push(u); }
    return out;
  }
}
