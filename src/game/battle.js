// Battle: the live battlefield simulation — units, player control, squads, bases, scripted mission events,
// camera, rendering and HUD. Created by the game layer from a mission definition (data/missions.js).
import { Unit, Grid, rigFor } from './unit.js';
import { World } from './world.js';
import { HUD } from './hud.js';
import { updateAI } from './ai.js';
import { initBoss, updateBoss } from './boss.js';
import { startMove, updateMove, updateProjs, updateZones, spawnProj, addZone, healUnit, damageRaw } from './combat.js';
import { MUSOU, ARTS, startMusou, updateMusou, useArt } from './specials.js';
import { ScriptRunner } from './objectives.js';
import { CHARACTERS, PETS } from '../../data/characters.js';
import { TROOPS, OFFICERS, FACTIONS } from '../../data/enemies.js';
import { BOSSES } from '../../data/bosses.js';
import { MOVESETS } from '../../data/movesets.js';
import { drawRig } from '../engine/rig.js';
import { clamp, lerp, angDiff, hexToRgb } from '../engine/math.js';
import { Particles } from '../engine/particles.js';

const LOW = () => !!window.__lowSpec;

export class Battle {
  constructor(game, mission, opts) {
    this.g = game; this.r = game.renderer; this.input = game.input; this.audio = game.audio; this.voice = game.voice;
    this.mission = mission; this.opts = opts; this.rng = opts.rng || Math.random;
    this.units = []; this.grid = new Grid(6); this.projs = []; this.zones = []; this.pickups = []; this.sched = [];
    this.parts = new Particles(); this.parts.lowSpec = LOW();
    this.world = new World(this.r, mission, this.rng);
    this.hud = new HUD(game.ui.hud);
    this.time = 0; this.hitstop = 0; this.shakeA = 0; this.tokens = 0; this.flags = {}; this.stats = { kos: 0, officers: 0, maxCombo: 0, dmgTaken: 0, time: 0, bases: 0, itemsFound: [] };
    this.comboN = 0; this.comboT = 0; this.morale = 0.5; this.targetStill = 0; this.still = 0; this.ended = false; this.paused = false;
    this.cam = { yaw: mission.camYaw ?? 0, x: 0, y: 10, z: 0, dist: 8.6, h: 4.4, zoom: 1 };
    this.difficulty = opts.difficulty || 1; this.enemyDmgMul = 2.2 * this.difficulty * (opts.mods?.enemyDmg || 1);
    this.enemyHpMul = (mission.enemyHp || 1) * this.difficulty * (opts.mods?.enemyHp || 1);
    this.maxSoldiers = LOW() ? 150 : 300;
    this.objectives = []; this.timer = null; this.activeBoss = null; this.focusOfficer = null; this.tags = {};
    // party
    this.party = opts.party.map((p) => ({ ...p, hpPct: 1, hp: 1, musou: 0, art: 0 }));
    this.active = 0; this.switchCd = 0;
    const st = mission.start || [0, 0];
    this.player = this._makeHero(this.party[0], st[0], st[1], 'player');
    this.player.face = mission.startFace ?? 0; this.cam.yaw = this.player.face;
    this.units.push(this.player);
    this._applyCharToPlayer(0, true);
    this._spawnPet(this.player);
    // bases
    for (const b of this.world.bases) this._initBase(b);
    // script
    this.script = new ScriptRunner(this, mission.script || []);
    this.hud.objectives(this);
    this.audio.startMusic({ ...(this.world.biome.music || {}), ...(mission.music || {}) });
    this.audio.intensity = 0.3;
    this.musouMul = opts.mods?.musouGain || 1;
  }

  // ---------- factions
  hostileF(fa, fb) { if (fa === fb) return false; const F = FACTIONS[fa]; return F ? F.hostile.includes(fb) : false; }
  hostile(a, b) { return this.hostileF(a.faction, b.faction); }

  // ---------- spawning
  _statsFor(p) {
    const c = CHARACTERS[p.id]; const lv = p.level || 1; const g = p.gear || {};
    const k = 1 + (lv - 1) * 0.065;
    return { hp: Math.round((c.stats.hp * k + (g.hp || 0)) * (1 + (g.hpPct || 0))), atk: Math.round((c.stats.atk * k + (g.atk || 0)) * (1 + (g.atkPct || 0))), def: Math.round(c.stats.def * (1 + (lv - 1) * 0.03) + (g.def || 0)),
      spd: c.stats.spd * (1 + (g.spdPct || 0)), musou: c.stats.musou, crit: 0.05 + (g.crit || 0) + (c.passive?.id === 'petalOath' ? 0.1 : 0) };
  }
  _makeHero(p, x, z, kind) {
    const c = CHARACTERS[p.id]; const s = this._statsFor(p);
    const u = new Unit({ kind, faction: 'compact', name: c.name, title: c.title, x, z, hp: s.hp, atk: s.atk, def: s.def, spd: s.spd, musou: s.musou, rig: rigFor('char:' + p.id, c.look), color: c.color, fxCol: c.fxCol, charId: p.id, artCD: ARTS[c.art]?.cd || 14 });
    u.data = { crit: s.crit, moveset: c.moves, superArmor: c.passive?.id === 'direPact', unbreakableGuard: c.passive?.id === 'honestJoinery', oathStrip: c.passive?.id === 'petalOath', luck: (p.gear?.luck || 0) + (c.passive?.id === 'lucky' ? 0.35 : 0) + (c.passive?.id === 'mossbit' ? 0.2 : 0), turretLife: c.passive?.id === 'honestJoinery' ? 30 : 20 };
    u.y = this.world.heightAt(x, z); u.radius = 0.6 * (u.rig.scale || 1);
    return u;
  }
  _applyCharToPlayer(i, first = false) {
    const pm = this.party[i]; const u = this.player; const c = CHARACTERS[pm.id]; const s = this._statsFor(pm);
    if (!first) { const prev = this.party[this.active]; prev.hpPct = u.hp / u.maxHp; prev.musou = u.musou; prev.art = u.art; if (this.pet) { this.pet.dead = true; this.pet = null; } }
    this.active = i; u.charId = pm.id; u.name = c.name; u.title = c.title; u.rig = rigFor('char:' + pm.id, c.look); u.maxHp = s.hp; u.hp = Math.max(1, s.hp * (first ? 1 : pm.hpPct)); u.atk = s.atk; u.def = s.def; u.spd = s.spd; u.musouMax = s.musou; u.musou = first ? 0 : pm.musou;
    u.artMax = ARTS[c.art]?.cd || 14; u.art = first ? 0 : pm.art; u.fxCol = hexToRgb(c.fxCol); u.radius = 0.6 * (u.rig.scale || 1);
    u.data = { ...u.data, crit: s.crit, moveset: c.moves, superArmor: c.passive?.id === 'direPact', unbreakableGuard: c.passive?.id === 'honestJoinery', oathStrip: c.passive?.id === 'petalOath', luck: (pm.gear?.luck || 0) + (c.passive?.id === 'lucky' ? 0.35 : 0) + (c.passive?.id === 'mossbit' ? 0.2 : 0) };
    this.charDef = c; this.artName = ARTS[c.art]?.name; this.hud.setHero(u, c, pm.level || 1); this.hud.setParty(this.party.map((p, k) => ({ ...p, hpPct: k === i ? u.hp / u.maxHp : p.hpPct })), i, CHARACTERS);
    if (!first) { this._spawnPet(u); }
  }
  _spawnPet(u) { const c = CHARACTERS[u.charId]; if (!c.pet) return; this.pet = this.spawnSummon(u, c.pet, 1e9, c.pet === 'choirboy'); this.pet.kind = 'pet'; this.pet.inv = 1e9; }

  spawnSummon(owner, look, life, big = 0, x, z) {
    const L = PETS[look]?.look || PETS.shadowWolf.look; const px = x ?? owner.x + (Math.random() - 0.5) * 4, pz = z ?? owner.z + (Math.random() - 0.5) * 4;
    const u = new Unit({ kind: 'summon', faction: owner.faction, x: px, z: pz, hp: 600, atk: owner.atk * (big ? 0.9 : 0.45), def: 20, spd: 9.5, rig: rigFor('pet:' + look, L), fxCol: owner.fxCol ? undefined : '#ffffff', lifetime: life, flags: { big, turret: look === 'turret' } });
    u.fxCol = owner.fxCol; u.y = this.world.heightAt(px, pz); if (look === 'turret') { u.rooted = true; u.spd = 0; u.hp = u.maxHp = 900; }
    this.units.push(u); this.parts.burst(px, u.y + 0.5, pz, 12, u.fxCol, 5, 0.5, 0.5, 0, 0); return u;
  }

  spawnTroop(id, x, z, faction, o = {}) {
    if (this.countSoldiers() >= this.maxSoldiers && !o.force) return null;
    const T = TROOPS[id]; if (!T) return null;
    const isBeast = T.role === 'beast';
    const hpMul = (faction === 'compact' ? 1 : this.enemyHpMul) * (o.elite ? 1.6 : 1);
    const u = new Unit({ kind: T.role === 'civilian' ? 'civ' : (T.role === 'elite' ? 'soldier' : (isBeast ? 'beast' : 'soldier')), faction: faction || T.faction, name: T.name, x, z, hp: Math.round(T.hp * hpMul), atk: T.atk, def: T.role === 'elite' ? 12 : 0, spd: T.spd,
      rig: rigFor('troop:' + id, T.look), moves: T.moves, troopId: id, guard: T.guard || 0, lifetime: o.lifetime || 0 });
    u.data.role = T.role; u.data.drops = T.drops; u.leader = o.leader || null; u.home = o.home || null; u.y = this.world.heightAt(x, z);
    if (o.route) { u.ai.route = o.route.map((p) => [...p]); u.ai.goal = u.ai.route.shift(); }
    if (o.goal) u.ai.goal = o.goal;
    if (o.tag) this._tag(o.tag, u);
    if (T.role === 'civilian') { u.ai.needEscort = o.needEscort !== false; }
    if (T.role === 'elite' || o.elite) { u.scaleMul = 1.12; u.data.elite = true; }
    this.units.push(u); return u;
  }
  spawnCrystal(x, z, faction) {
    const u = new Unit({ kind: 'soldier', faction, name: 'Anchor Crystal', x, z, hp: Math.round(900 * this.enemyHpMul), atk: 0, def: 10, spd: 0, rig: rigFor('crystalAdd', { kind: 'crystal', body: '#eaf4ff', body2: '#ffe9a8', glow: 1, scale: 0.35 }) });
    u.rooted = true; u.data.crystal = true; u.y = this.world.heightAt(x, z); this.units.push(u); return u;
  }
  spawnOfficer(id, x, z, o = {}) {
    const O = OFFICERS[id]; if (!O) return null; const faction = o.faction || O.faction;
    let look = O.look, moves = null, kind = 'officer', moveset = null;
    if (O.charRef) { const c = CHARACTERS[O.charRef]; look = c.look; moveset = c.moves; kind = 'hero'; }
    const hpMul = faction === 'compact' ? 1 : this.enemyHpMul;
    const u = new Unit({ kind, faction, name: O.name, title: O.title, x, z, hp: Math.round(O.hp * hpMul * (o.hpMul || 1)), atk: O.atk * (faction === 'compact' ? 3.2 : 1), def: 14, spd: 6.6, rig: rigFor('off:' + id, look), officerId: id, guard: 0.25, musou: 100, fxCol: O.charRef ? CHARACTERS[O.charRef].fxCol : (faction === 'compact' ? '#ff8ac4' : '#ffe28a') });
    u.data.moveset = moveset; u.data.drops = O.drops || 'officer'; u.data.charRef = O.charRef; u.y = this.world.heightAt(x, z);
    if (o.post) u.ai.post = o.post; if (o.route) { u.ai.route = o.route.map((p) => [...p]); u.ai.goal = u.ai.route.shift(); } if (o.goal) u.ai.goal = o.goal;
    u.ai.aggro = o.aggro || 24;
    if (o.tag) this._tag(o.tag, u); this._tag('officer:' + id, u);
    this.units.push(u);
    const troop = o.troop || O.troop; const n = o.troops ?? (troop ? 8 : 0);
    for (let i = 0; i < n; i++) { const a = (i / n) * 6.28; this.spawnTroop(troop, x + Math.cos(a) * 4, z + Math.sin(a) * 4, faction, { leader: u, tag: o.tag ? o.tag + ':squad' : null }); }
    if (o.announce !== false && faction !== 'compact') this.hud.toast(`<b>${O.name}</b> has appeared!`, 'enemy');
    return u;
  }
  spawnBoss(id, x, z, o = {}) {
    const D = BOSSES[id]; const look = D.look;
    const u = new Unit({ kind: 'boss', faction: D.faction, name: D.name, title: D.title, x, z, hp: Math.round(D.hp * this.enemyHpMul * (o.hpMul || 1)), atk: D.atk, def: D.def, spd: D.spd, rig: rigFor('boss:' + id, { ...look, scale: (look.scale || 1) * D.scale }), bossId: id, guard: D.guard || 0, fxCol: look.weapon?.color || look.body2 || '#ffffff' });
    u.rooted = !!D.rooted; u.radius = 0.7 * D.scale * (look.kind === 'crystal' ? 2.5 : 1); u.y = this.world.heightAt(x, z); u.data.drops = 'boss:' + id;
    initBoss(this, u, id); this.units.push(u); this.activeBoss = u; if (o.tag) this._tag(o.tag, u); this._tag('boss:' + id, u);
    this.banner(D.name, D.title, 3.5); this.audio.startMusic({ ...(this.world.biome.music || {}), ...(D.music || {}) }); this.audio.intensity = 1; this.sfx('alert', 1);
    return u;
  }
  _tag(t, u) { (this.tags[t] = this.tags[t] || []).push(u); u.tagName = t; }
  tagged(t) { return (this.tags[t] || []); }
  countSoldiers() { let n = 0; for (const u of this.units) if (!u.dead && (u.kind === 'soldier' || u.kind === 'beast')) n++; return n; }

  _initBase(b) {
    const O = this.mission.baseKeepers || {}; b.spawnT = 2 + Math.random() * 4; b.alive = 0;
    if (b.owner !== 'neutral') this._spawnKeeper(b);
  }
  _spawnKeeper(b) {
    const T = b.keeper || (b.owner === 'compact' ? 'compactMilitia' : (this.mission.defaultTroop?.[b.owner] || 'havenFootman'));
    const k = this.spawnTroop(T, b.x, b.z, b.owner, { home: b, force: true });
    if (k) { k.kind = 'officer'; k.name = (b.owner === 'compact' ? 'Allied ' : '') + 'Base Captain'; k.title = b.name; k.maxHp = k.hp = Math.round((b.owner === 'compact' ? 900 : 650) * (b.owner === 'compact' ? 1 : this.enemyHpMul)); k.atk *= 1.3; k.scaleMul = 1.15; k.isKeeper = b; k.ai.aggro = 14; k.data.drops = 'keeper'; k.data.moves = null; }
    b.keeperU = k;
  }

  // ---------- queries
  nearestHostile(u, r, self, preferOfficers = false) {
    let best = null, bd = r * r; const list = this.grid.query(u.x, u.z, r, []);
    for (const t of list) { if (t.dead || t === self || t.kind === 'pet' || !this.hostileF(u.faction, t.faction)) continue;
      let d = (t.x - u.x) ** 2 + (t.z - u.z) ** 2; if (preferOfficers && (t.kind === 'officer' || t.kind === 'boss')) d *= 0.4; if (d < bd) { bd = d; best = t; } }
    return best;
  }
  autoTarget(u, r, cone = 1.2) {
    let best = null, bs = 1e9; for (const t of this.grid.query(u.x, u.z, r, [])) { if (t.dead || !this.hostile(u, t) || t.kind === 'pet') continue; const d = Math.hypot(t.x - u.x, t.z - u.z); if (d > r) continue;
      const a = Math.abs(angDiff(u.face, Math.atan2(t.x - u.x, t.z - u.z))); if (a > cone) continue; const s = d + a * 6 - (t.kind === 'boss' || t.kind === 'officer' ? 3 : 0); if (s < bs) { bs = s; best = t; } }
    return best;
  }
  alliesNear(u, r) { return this.units.filter((a) => !a.dead && !this.hostileF(u.faction, a.faction) && a.faction === u.faction && (a.kind === 'player' || a.kind === 'hero' || a.kind === 'soldier' || a.kind === 'civ' || a.kind === 'officer') && Math.hypot(a.x - u.x, a.z - u.z) < r); }
  heroUnits() { return this.units.filter((u) => !u.dead && (u.kind === 'player' || u.kind === 'hero')); }
  projBurst(u, m) { spawnProj(this, u, { anim: 'cast', s0: 0, s1: 0, dur: 0.1, knock: 3, ...m }); }
  schedule(t, fn) { this.sched.push({ t: this.time + t, fn }); }
  breach(x, z, r) { for (const w of this.world.walls) if (w.gate && !w.open && w.breachable !== false && Math.hypot(w.x - x, w.z - z) < r + Math.max(w.w, w.d) / 2) this.openGate(w.id, true); }
  openGate(id, byForce) { const w = this.world.walls.find((x) => x.id === id); if (!w || w.open) return; w.open = true; this.parts.dust(w.x, this.world.heightAt(w.x, w.z), w.z, 30); this.sfx('boom', 0.8); this.hud.toast(`${w.name || 'Gate'} ${byForce ? 'breached' : 'opened'}!`, 'good'); this.script.fire('gateOpened:' + id); }

  // ---------- feedback hooks
  sfx(n, v = 1, at) { if (at && this.player && at !== this.player) { const d = Math.hypot(at.x - this.player.x, at.z - this.player.z); v *= clamp(1 - d / 60, 0, 1); if (v < 0.03) return; } this.audio.sfx(n, v); }
  shake(a) { this.shakeA = Math.max(this.shakeA, a * (this.g.settings.shake ?? 1)); }
  flash(c) { this.hud.flash(c); }
  combo(dmg) { this.comboN++; this.comboT = 2.2; this.hud.combo(); if (this.comboN > this.stats.maxCombo) this.stats.maxCombo = this.comboN; }
  dmgNumber(u, n, crit, mine, hurt) { if (!this.g.settings.dmgNumbers && !hurt) return; this.hud.dmg(u, n, crit, mine, hurt); }
  popText(u, s, c) { this.hud.text(u, s, c); }
  banner(t, s, d) { this.hud.banner(t, s, d); }
  hint(t) { this.hud.hint(t); }
  bark(name, text, portrait, voice, mood = 'battle') { const c = Object.values(CHARACTERS).find((c) => c.name === name || c.voice === voice); this.hud.bark({ name, text, portrait: portrait ?? c?.portrait, color: c?.color, voice: voice || c?.voice, mood }); }
  musouCutIn(u, d) { const c = CHARACTERS[u.charId] || { name: u.name, color: '#fff' }; if (u.kind === 'player') { this.hud.cutin(c, d.name, d.line); this.voice?.speak(c.voice, d.line, 'shout'); } }
  onPlayerHurt(d) { this.stats.dmgTaken += d; this.comboN = 0; }
  heroMusou(u) { const c = CHARACTERS[u.data.charRef]; if (c) { startMusou(this, u, c.musou); this.popText(u, MUSOU[c.musou].name, c.color); } else u.musou = 0; }
  bossRetreat(u) { u.inv = 99; u.invulnShield = true; this.parts.burst(u.x, u.y + 1, u.z, 40, u.fxCol, 10, 0.6, 0.8, 0, 0); this.schedule(1.2, () => { u.dead = true; u.downT = 2; this.parts.pillar(u.x, u.y, u.z, 12, u.fxCol, 40); }); this.script.fire('bossRetreat:' + u.bossId); this.activeBoss = null; this.audio.intensity = 0.5; }
  choirBelow() { // Final boss phase: the dead fight beside you
    this.banner('THE CHOIR BELOW', 'The remembered dead rise to fight beside you', 4);
    const p = this.player; for (let i = 0; i < 18; i++) { const a = (i / 18) * 6.28; const s = this.spawnTroop(['compactMilitia', 'mothknife', 'highlander', 'karthanGuard'][i % 4], p.x + Math.cos(a) * 16, p.z + Math.sin(a) * 16, 'compact', { force: true }); if (s) { s.tint = [0.85, 0.95, 1, 0.55]; s.glow = 0.5; s.maxHp = s.hp = 600; s.atk *= 3; } }
  }

  dmgMul(att, t, m) {
    let k = 1; const pm = this.opts.mods || {};
    if (att.kind === 'player') { k *= pm.playerDmg || 1; if (att.buffs.ember > 0) k *= 1.5; if (att.charId === 'rhyza' && att.hp / att.maxHp < 0.5) k *= 1.3; if (t.kind === 'boss') k *= pm.bossDmg || 1;
      if (this.charDef?.passive?.id === 'demolition' && (t.kind === 'boss' || t.data.crystal)) k *= 1.4; k *= 1 + (this.opts.relicDmg || 0); if (this.opts.relicFx) k *= this.opts.relicFx(att, t, m, this) || 1; }
    if ((t.kind === 'player') && t.buffs.vuln > 0) k *= 1.3;
    if ((t.kind === 'player' || t.kind === 'hero') && t.buffs.defUp > 0) k *= 0.75;
    if (att.faction === 'compact' && att.kind === 'soldier' && this.charDef?.passive?.id === 'contract' && Math.hypot(att.x - this.player.x, att.z - this.player.z) < 15) k *= 1.25;
    if (att.kind === 'soldier' && att.faction !== 'compact' && t.faction === 'compact' && t.kind === 'soldier') k *= 0.8;
    if (t.kind === 'player' && pm.takenMul) k *= pm.takenMul;
    return k;
  }

  kill(t, att) {
    if (t.dead) return; t.dead = true; t.hp = 0; t.downT = 0; t.anim = 'dead'; t.move = null; if (t.ai.token) { t.ai.token = false; this.tokens--; }
    if (t === this.player) { this._playerDown(); return; }
    const heroSide = att && (att.faction === 'compact');
    if (heroSide && t.faction !== 'compact') {
      this.stats.kos++; if (att.kind === 'player') att.koCount++;
      if (att.kind === 'player' && att.charId === 'elias') for (const a of this.alliesNear(att, 8)) healUnit(this, a, a.maxHp * 0.005);
      this.g.onKill?.(this, t, att);
      if (this.stats.kos % 100 === 0) { this.banner(`${this.stats.kos} K.O.!`, '', 1.6); this.sfx('capture', 0.7); }
    }
    if (t.kind === 'officer' || t.kind === 'hero') {
      if (t.faction !== 'compact') { this.stats.officers++; this.hud.toast(`<b>${t.name}</b> defeated!`, 'good'); this.sfx('capture', 0.8); this._rout(t); }
      else this.hud.toast(`Ally <b>${t.name}</b> has fallen!`, 'bad');
      if (t.isKeeper) this._captureBase(t.isKeeper, att?.faction || 'neutral');
      if (t.officerId) this.script.fire('officerDefeated:' + t.officerId);
    }
    if (t.kind === 'boss') { this.script.fire('bossDefeated:' + t.bossId); this.activeBoss = null; this.audio.intensity = 0.4; this.banner(`${t.name} DEFEATED`, t.title, 3); this.sfx('victory', 0.8); this.hitstop = 0.35; this.shake(1); this.parts.pillar(t.x, t.y, t.z, 20, t.fxCol, 80, 1.5); this.g.onBossKill?.(this, t); }
    if (t.tagName) this.script.fire('died:' + t.tagName);
    if (t.kind === 'civ') { this.stats.civLost = (this.stats.civLost || 0) + 1; this.script.fire('civLost'); }
    // pickups: heal buns & musou orbs
    if (heroSide && (t.kind === 'officer' || (Math.random() < 0.025))) this.dropPickup(t.x, t.z, Math.random() < 0.6 ? 'bun' : 'orb');
  }
  _rout(off) { for (const u of this.units) if (u.leader === off && !u.dead) { u.leader = null; u.ai.cd += 2.5; u.atk *= 0.7; u.spd *= 0.85; if (Math.random() < 0.3) this.popText(u, '!?', '#aaf'); } }
  _captureBase(b, byFaction) {
    if (byFaction === 'neutral' || !byFaction) return;
    const old = b.owner; b.owner = byFaction === 'compact' ? 'compact' : byFaction; b.keeperU = null;
    if (old !== b.owner) {
      if (b.owner === 'compact') { this.stats.bases++; this.hud.toast(`<b>${b.name}</b> captured!`, 'good'); this.sfx('capture', 1); this.banner('BASE CAPTURED', b.name, 2); }
      else { this.hud.toast(`<b>${b.name}</b> has fallen to the enemy!`, 'bad'); this.sfx('alert', 0.8); }
      this.script.fire('baseCaptured:' + b.id); this.script.fire('baseOwner:' + b.id + ':' + b.owner);
      this.schedule(18, () => { if (!b.keeperU && b.owner !== 'neutral') this._spawnKeeper(b); });
    }
  }
  _playerDown() {
    const alive = this.party.findIndex((p, i) => i !== this.active && p.hpPct > 0);
    this.party[this.active].hpPct = 0;
    if (alive >= 0 && !this.mission.noSwitch) { const u = this.player; this.hud.toast(`${u.name} is down! Switching…`, 'bad'); u.dead = false; this._applyCharToPlayer(alive); u.inv = 2; u.anim = 'idle'; u.hp = Math.max(u.hp, u.maxHp * 0.25); this.hud.setParty(this.party, this.active, CHARACTERS); return; }
    this.end(false, `${this.player.name} has fallen.`);
  }
  dropPickup(x, z, type, item) { this.pickups.push({ x, z, y: this.world.heightAt(x, z) + 0.6, type, item, t: 0, vy: 5 }); }

  // ---------- main update
  update(dtRaw) {
    if (this.paused || this.ended) { this.hud.update(this, 0); return; }
    let dt = Math.min(dtRaw, 1 / 20);
    if (this.hitstop > 0) { this.hitstop -= dt; dt *= 0.08; }
    this.time += dt; this.stats.time += dt; this.r.time = this.time;
    this.still = lerp(this.still, this.targetStill, Math.min(1, dt)); this.r.env.still = this.still;
    // scheduled
    for (let i = this.sched.length - 1; i >= 0; i--) if (this.time >= this.sched[i].t) { const s = this.sched[i]; this.sched.splice(i, 1); s.fn(); }
    this.input.update();
    this._playerControl(dt);
    // grid
    this.grid.clear(); for (const u of this.units) if (!u.dead) this.grid.insert(u);
    // AI + bosses
    const p = this.player; let frame = (this._f = (this._f || 0) + 1);
    for (const u of this.units) {
      if (u.dead || u === p) continue;
      u.far = Math.abs(u.x - p.x) + Math.abs(u.z - p.z) > 90;
      if (u.kind === 'boss') updateBoss(this, u, dt);
      else if (!u.far || (u.id + frame) % 3 === 0) updateAI(this, u, u.far ? dt * 3 : dt);
    }
    // per-unit sim
    for (let i = this.units.length - 1; i >= 0; i--) {
      const u = this.units[i];
      if (u.dead) { u.downT += dt; if (u.downT > (u.kind === 'boss' ? 3.5 : 1.6)) { this.units.splice(i, 1); } else if (u.downT < 0.6) this._physics(u, dt, true); continue; }
      if (u.lifetime) { u.lifetime -= dt; if (u.lifetime <= 0) { u.dead = true; this.parts.burst(u.x, u.y + 1, u.z, 10, u.fxCol || [1, 1, 1], 4, 0.4, 0.5, 0, 0); continue; } }
      this._tickStatus(u, dt);
      if (u.anim === 'atk') updateMove(this, u, dt);
      else if (u.anim === 'musou') updateMusou(this, u, dt);
      else if (u.anim === 'dodge') { u.dodgeT -= dt; if (u.dodgeT <= 0) u.anim = 'idle'; }
      this._physics(u, dt, false);
      if (!u.busy && u.anim !== 'guard' && u.anim !== 'raise' && u.anim !== 'cast') u.anim = u.speed2D > 0.6 ? 'run' : (u.guarding ? 'guard' : 'idle');
      if ((u.anim === 'raise' || u.anim === 'cast') && u.kind !== 'boss' && !u.move) u.anim = 'idle';
      if (u.kind === 'civ' && u.flags.cower > 0 && u.speed2D < 0.5) u.anim = 'guard';
    }
    this._separate();
    updateProjs(this, dt); updateZones(this, dt);
    this._bases(dt); this._pickups(dt);
    this.parts.update(dt);
    this.script.update(dt);
    if (this.timer) { this.timer.t -= dt; if (this.timer.t <= 0) { const tm = this.timer; this.timer = null; if (tm.fail) this.end(false, tm.fail); else this.script.fire('timer:' + (tm.id || 'main')); } }
    this.comboT -= dt; if (this.comboT <= 0) this.comboN = 0;
    this._moraleCalc(dt);
    this.audio.intensity = lerp(this.audio.intensity, this.activeBoss ? 1 : clamp(this.tokens / 4 + 0.25, 0.25, 0.8), dt * 0.5);
    // party bench regen
    for (let k = 0; k < this.party.length; k++) if (k !== this.active && this.party[k].hpPct > 0) { this.party[k].hpPct = Math.min(1, this.party[k].hpPct + dt * 0.006); this.party[k].art = Math.max(0, (this.party[k].art || 0) - dt); }
    this.switchCd -= dt;
    this._camera(dt);
    this.hud.update(this, dt);
    if (frame % 30 === 0) this.hud.setParty(this.party.map((q, k) => ({ ...q, hpPct: k === this.active ? p.hp / p.maxHp : q.hpPct })), this.active, CHARACTERS);
  }

  _tickStatus(u, dt) {
    if (u.flash > 0) u.flash = Math.max(0, u.flash - dt * 6);
    if (u.inv > 0) u.inv -= dt; if (u.stun > 0) { u.stun -= dt; if (u.stun <= 0 && (u.anim === 'hit' || u.anim === 'down')) u.anim = 'idle'; }
    if (u.anim === 'down') u.downT += dt;
    if (u.frozen > 0) { u.frozen -= dt; u.tint = [0.75, 0.9, 1, 0.6]; if (u.frozen <= 0) u.tint = null; }
    if (u.burn > 0) { u.burn -= dt; u._bt = (u._bt || 0) - dt; if (u._bt <= 0) { u._bt = 0.5; damageRaw(this, u, 6 + u.maxHp * 0.01, this.player); this.parts.embers(u.x, u.y + 1, u.z, 3); } }
    if (u.hex > 0) { u.hex -= dt; if (Math.random() < 0.05) this.parts.add(u.x, u.y + 2.2 * (u.rig?.scale || 1), u.z, 0, 0.6, 0, 0.6, 0.25, [0.75, 0.55, 1], 1, 6); }
    if (u.stilled > 0) u.stilled -= dt; if (u.webbed > 0) u.webbed -= dt;
    for (const k in u.buffs) { u.buffs[k] -= dt; if (u.buffs[k] <= 0) delete u.buffs[k]; }
    if (u.buffs.ember > 0 && Math.random() < 0.4) this.parts.embers(u.x, u.y + 0.5, u.z, 1);
    if (u.kind === 'player' || u.kind === 'hero') { if (u.art > 0) u.art -= dt; if (!u.guarding && u.guardHp < 100) u.guardHp = Math.min(100, u.guardHp + dt * 25);
      if (this.charDef?.passive?.id === 'stew' && u.kind === 'player') { this._stewT = (this._stewT || 0) - dt; if (this._stewT <= 0) { this._stewT = 1; for (const a of this.alliesNear(u, 8)) healUnit(this, a, a.maxHp * 0.01); } } }
  }

  _physics(u, dt, dead) {
    const W = this.world;
    let vx = u.vx, vz = u.vz;
    if (!dead && !u.busy && !u.rooted) { const k = Math.min(1, dt * 12); u.mvx = lerp(u.mvx || 0, u.desX || 0, k); u.mvz = lerp(u.mvz || 0, u.desZ || 0, k); vx += u.mvx; vz += u.mvz;
      if (u.faceTo != null) u.face += angDiff(u.face, u.faceTo) * Math.min(1, dt * 10); else if (Math.hypot(u.mvx, u.mvz) > 0.5) u.face += angDiff(u.face, Math.atan2(u.mvx, u.mvz)) * Math.min(1, dt * 10); }
    else { u.mvx = 0; u.mvz = 0; }
    if (u.frozen > 0) { vx = u.vx; vz = u.vz; }
    u.x += vx * dt; u.z += vz * dt;
    const fr = Math.min(1, dt * (u.air ? 1.5 : 7)); u.vx -= u.vx * fr; u.vz -= u.vz * fr;
    const gy = W.heightAt(u.x, u.z);
    if (u.air || u.y > gy + 0.05 || u.vy > 0) { u.vy -= 30 * dt; u.y += u.vy * dt; if (u.y <= gy) { u.y = gy; if (u.air && u.vy < -6) { this.parts.dust(u.x, gy, u.z, 4); if (u.kind === 'soldier' || u.kind === 'beast') { u.anim = 'down'; u.stun = Math.max(u.stun, 0.7); } } u.vy = 0; u.air = false; } }
    else u.y = lerp(u.y, gy, Math.min(1, dt * 20));
    u.speed2D = Math.hypot(u.mvx || 0, u.mvz || 0); u.walkPh += u.speed2D * dt * 1.6 * (u.kind === 'beast' || u.rig?.kind === 'quad' ? 1.4 : 1) / (u.rig?.scale || 1);
    if (!dead) W.resolve(u);
  }

  _separate() {
    const tmp = [];
    for (const u of this.units) {
      if (u.dead || u.rooted || u.far) continue; const r = u.radius;
      this.grid.query(u.x, u.z, 2.5, tmp);
      for (const o of tmp) { if (o === u || o.dead) continue; const dx = u.x - o.x, dz = u.z - o.z; const rr = r + o.radius; const d2 = dx * dx + dz * dz; if (d2 >= rr * rr || d2 < 1e-6) continue;
        const d = Math.sqrt(d2), push = (rr - d) * (o.rooted || o.kind === 'boss' ? 1 : 0.5); u.x += dx / d * push; u.z += dz / d * push; }
    }
  }

  _bases(dt) {
    for (const b of this.world.bases) {
      if (b.owner === 'neutral' || b.noSpawn) continue;
      b.spawnT -= dt; if (b.spawnT > 0) continue; b.spawnT = (b.rate || 9) * (b.owner === 'compact' ? 1.2 : 1);
      const alive = this.units.reduce((n, u) => n + (!u.dead && u.home === b ? 1 : 0), 0);
      const max = b.max ?? 8; if (alive >= max) continue;
      const list = b.owner === 'compact' ? (b.allyTroops || ['compactMilitia', 'compactMilitia', 'mothknifeXbow']) : (b.troops || this.mission.defaultTroops?.[b.owner] || ['havenFootman', 'havenFootman', 'havenArcher']);
      const n = Math.min(3, max - alive);
      for (let i = 0; i < n; i++) { const a = Math.random() * 6.28; const s = this.spawnTroop(list[(Math.random() * list.length) | 0], b.x + Math.cos(a) * 3, b.z + Math.sin(a) * 3, b.owner, { home: b });
        if (s) { const goal = b.push || this._frontline(b); if (goal) s.ai.goal = [goal[0] + (Math.random() - 0.5) * 10, goal[1] + (Math.random() - 0.5) * 10]; } }
    }
  }

  _frontline(b) { // troops march on the nearest base held by a hostile faction (creates DW-style front lines)
    let best = null, bd = 170; for (const o of this.world.bases) { if (o === b || !this.hostileF(b.owner, o.owner)) continue; const d = Math.hypot(o.x - b.x, o.z - b.z); if (d < bd) { bd = d; best = [o.x, o.z]; } }
    if (!best && b.owner !== 'compact' && Math.random() < 0.5) return [this.player.x, this.player.z];
    return best;
  }
  _pickups(dt) {
    const p = this.player; const rad = 2.4 + (p.data.luck ? 2 : 0);
    for (let i = this.pickups.length - 1; i >= 0; i--) {
      const k = this.pickups[i]; k.t += dt; k.vy -= 14 * dt; k.y += k.vy * dt; const gy = this.world.heightAt(k.x, k.z) + 0.6; if (k.y < gy) { k.y = gy; k.vy = 0; }
      const d = Math.hypot(p.x - k.x, p.z - k.z);
      if (d < rad * 3 && k.t > 0.4) { k.x += (p.x - k.x) * dt * 6; k.z += (p.z - k.z) * dt * 6; }
      if (d < rad && k.t > 0.4) {
        if (k.type === 'bun') { healUnit(this, p, p.maxHp * 0.25); this.sfx('loot', 0.6); }
        else if (k.type === 'orb') { p.musou = Math.min(p.musouMax, p.musou + p.musouMax * 0.5); this.sfx('loot', 0.6); }
        else if (k.type === 'item') { this.g.onPickup?.(this, k.item); }
        this.pickups.splice(i, 1); continue;
      }
      if (k.t > 40) { this.pickups.splice(i, 1); continue; }
      const c = k.type === 'bun' ? [1, 0.85, 0.6] : k.type === 'orb' ? [0.6, 0.8, 1] : hexToRgb(k.item?.rarityCol || '#fff');
      this.r.fx(k.x, k.y + Math.sin(k.t * 4) * 0.15, k.z, k.type === 'item' ? 0.55 : 0.45, c[0], c[1], c[2], 1, k.t * 2, k.type === 'item' ? 6 : 0);
      if (k.type === 'item' && (k.item?.rarity || 0) >= 2) this.r.fx(k.x, k.y + 4, k.z, 0.5, c[0], c[1], c[2], 0.5, 0, 0, 0, 14);
    }
  }

  _moraleCalc(dt) {
    let a = 0, e = 0; for (const u of this.units) { if (u.dead) continue; const w = u.kind === 'soldier' || u.kind === 'beast' ? 1 : u.kind === 'boss' ? 25 : 8; if (u.faction === 'compact') a += w; else e += w; }
    for (const b of this.world.bases) { if (b.owner === 'compact') a += 15; else if (b.owner !== 'neutral') e += 15; }
    this.morale = lerp(this.morale, a / Math.max(1, a + e), Math.min(1, dt));
  }

  // ---------- player control
  _playerControl(dt) {
    const u = this.player, I = this.input; if (u.dead) return;
    const yaw = this.cam.yaw; const mx = I.moveX, my = I.moveY;
    const wx = -Math.cos(yaw) * mx + Math.sin(yaw) * -my, wz = Math.sin(yaw) * mx + Math.cos(yaw) * -my;
    const mag = Math.hypot(wx, wz);
    const ms = this.charDef.moves;
    const canAct = !(u.anim === 'musou' || u.anim === 'hit' || u.anim === 'down' || u.stun > 0 || u.frozen > 0);
    // dodge (cancels recovery)
    if (I.pressed('dodge') && canAct && u.anim !== 'dodge' && (u.anim !== 'atk' || u.atkP > (u.move?.s1 ?? 0.5))) {
      u.anim = 'dodge'; u.move = null; u.dodgeT = 0.38; u.inv = 0.32; const a = mag > 0.2 ? Math.atan2(wx, wz) : u.face + Math.PI; u.face = mag > 0.2 ? a : u.face;
      u.vx = Math.sin(a) * 19; u.vz = Math.cos(a) * 19; this.sfx('dodge', 0.8); this.parts.dust(u.x, u.y, u.z, 5);
      if (this.charDef.passive?.id === 'unmoored') { const near = this.nearestHostile(u, 3.5, u); if (near && near.anim === 'atk') { u.art = Math.max(0, u.art - 2); this.popText(u, 'PERFECT', '#cfe2ff'); } }
      u.combo = 0; return;
    }
    // musou (also usable as escape while staggered, DW style)
    if (I.pressed('musou') && u.musou >= u.musouMax && u.anim !== 'musou' && u.anim !== 'down') { const full = u.hp / u.maxHp < 0.2; startMusou(this, u, this.charDef.musou, full); u.stun = 0; return; }
    // Veil Art
    if (I.pressed('art') && canAct && u.art <= 0 && u.anim !== 'atk') { useArt(this, u, this.charDef.art); u.art = u.artMax * (this.opts.mods?.artCd || 1); u.anim = 'cast'; u.move = { anim: 'cast', dur: 0.35 }; u.atkP = 0; u.moveT = 0; this.schedule(0.35, () => { if (u.anim === 'cast') { u.anim = 'idle'; u.move = null; } }); return; }
    if (u.anim === 'cast') { u.moveT += dt; u.atkP = u.moveT / 0.35; }
    // switch
    if (I.pressed('switch') && canAct && this.switchCd <= 0 && this.party.length > 1 && u.anim !== 'atk') {
      let n = this.active; for (let k = 1; k <= this.party.length; k++) { const j = (this.active + k) % this.party.length; if (this.party[j].hpPct > 0) { n = j; break; } }
      if (n !== this.active) { this._applyCharToPlayer(n); this.switchCd = 3; this.parts.ring(u.x, u.y, u.z, 3, u.fxCol); this.parts.burst(u.x, u.y + 1, u.z, 30, u.fxCol, 8, 0.5, 0.6, 0, 0); this.sfx('petal', 0.8);
        const c = CHARACTERS[u.charId]; this.voice?.speak(c.voice, (c.switchLines || ['My turn.'])[0], 'battle'); startMove(this, u, this.charDef.moves.charge[2] || this.charDef.moves.charge[0]); u.inv = 0.6; return; }
    }
    // attacks: buffered input
    if (I.pressed('attack')) u.queued = 'n'; if (I.pressed('charge')) u.queued = 'c';
    if (u.queuedT === undefined) u.queuedT = 0; if (u.queued) { u.queuedT += dt; if (u.queuedT > 0.45) { u.queued = null; u.queuedT = 0; } }
    const inWindow = u.anim === 'atk' && u.atkP > Math.max(0.45, (u.move?.s1 ?? 0.5) - 0.05);
    if (u.queued && canAct && (u.anim !== 'atk' || inWindow) && u.anim !== 'dodge') {
      const tg = this.autoTarget(u, 7, 1.4); const aimA = mag > 0.3 ? Math.atan2(wx, wz) : (tg ? Math.atan2(tg.x - u.x, tg.z - u.z) : u.face); u.face = aimA;
      if (u.anim !== 'atk') u.combo = u.comboT > 0 ? u.combo : 0;
      let mv;
      if (u.queued === 'n') { mv = ms.normal[u.combo % ms.normal.length]; u.chargeIdx = u.combo; u.combo = (u.combo + 1) % ms.normal.length; if (u.combo === 0) u.comboT = 0; }
      else { const ci = Math.min(u.combo, ms.charge.length - 1); mv = ms.charge[ci]; u.combo = 0; }
      if (tg && Math.hypot(tg.x - u.x, tg.z - u.z) > 2.5 && !mv.proj) mv = { ...mv, lunge: (mv.lunge || 0) + Math.min(3, Math.hypot(tg.x - u.x, tg.z - u.z) - 2.2) };
      startMove(this, u, mv); u.queued = null; u.queuedT = 0; u.guarding = false; u.comboT = 0.7;
      return;
    }
    if (u.anim === 'atk') { u.comboT = 0.7; return; }
    u.comboT -= dt; if (u.comboT <= 0) u.combo = 0;
    // guard & move
    u.guarding = I.held('guard') && canAct && u.anim !== 'dodge';
    if (!canAct || u.anim === 'dodge') { u.desX = 0; u.desZ = 0; return; }
    const sp = u.spd * (u.guarding ? 0.35 : 1) * (u.stilled > 0 ? 0.55 : 1) * (u.webbed > 0 ? 0.35 : 1) * (this.opts.mods?.speed || 1);
    u.desX = wx * sp; u.desZ = wz * sp; u.faceTo = u.guarding && this.autoTarget(u, 12, 3.2) ? (() => { const t = this.autoTarget(u, 12, 3.2); return Math.atan2(t.x - u.x, t.z - u.z); })() : null;
    if (mag > 0.15 && !u.guarding) u.face += angDiff(u.face, Math.atan2(wx, wz)) * Math.min(1, dt * 14);
    // camera recenter behind player when moving forward-ish
    if (I.held('lock')) this.cam.yaw += angDiff(this.cam.yaw, u.face) * Math.min(1, dt * 8);
  }

  _camera(dt) {
    const u = this.player, c = this.cam; c.yaw += this.input.camX * dt * 2.4;
    if (this.g.settings.autoCam !== false && Math.abs(this.input.camX) < 0.05 && u.speed2D > 2 && this.input.moveY < 0.3) c.yaw += angDiff(c.yaw, u.face) * Math.min(1, dt * 0.9);
    const boss = this.activeBoss; let dist = c.dist * (u.anim === 'musou' ? 0.8 : 1) * (boss && boss.rig.scale > 2 ? 1.35 : 1), h = c.h * (boss && boss.rig.scale > 2 ? 1.3 : 1);
    if (this.g.settings.camDist) { dist *= this.g.settings.camDist; h *= this.g.settings.camDist; }
    const tx = u.x - Math.sin(c.yaw) * dist, tz = u.z - Math.cos(c.yaw) * dist; const k = Math.min(1, dt * 6);
    c.x = lerp(c.x || tx, tx, k); c.z = lerp(c.z || tz, tz, k);
    const gy = Math.max(this.world.heightAt(c.x, c.z) + 1.5, u.y + h); c.y = lerp(c.y || gy, gy, k);
    this.shakeA = Math.max(0, this.shakeA - dt * 2.2); const s = this.shakeA * this.shakeA * 0.8;
    const sx = (Math.random() - 0.5) * s, sy = (Math.random() - 0.5) * s;
    this.r.setCamera([c.x + sx, c.y + sy, c.z], [u.x, u.y + 1.6, u.z]);
  }

  // ---------- rendering
  draw() {
    const r = this.r; const cam = r.eye; const p = this.player;
    this.world.draw(this.time, cam, (o) => FACTIONS[o]?.col || '#888888');
    const fogEnd = r.env.fogRange[1] + 10; const fe2 = fogEnd * fogEnd;
    let drawn = 0; const maxDetailed = LOW() ? 60 : 140;
    for (const u of this.units) {
      const dx = u.x - cam[0], dz = u.z - cam[2]; const d2 = dx * dx + dz * dz; if (d2 > fe2) continue;
      // frustum-ish cull: behind camera
      const fx = p.x - cam[0], fz = p.z - cam[2]; if (dx * fx + dz * fz < -40) continue;
      const lod = d2 > 75 * 75 ? 2 : (d2 > 38 * 38 || drawn > maxDetailed) ? 1 : 0; drawn++;
      if (u.dead) { if (u.downT > 1.0) { u.y -= 0.02; } }
      drawRig(r, u.rig, u, this.time, lod);
      if (lod < 2 && !u.dead) r.fx(u.x, u.y + 0.06, u.z, 0.8 * u.radius / 0.55 * (u.rig.scale || 1) * (u.rig.kind === 'crystal' ? 0.5 : 1), 0, 0, 0, 0.45, 0, 3, 1, 1, 'alpha');
      if (u.kind === 'officer' || u.kind === 'hero') { const y = u.y + 2.6 * (u.rig.scale || 1) * (u.scaleMul || 1); const c = u.faction === 'compact' ? [0.3, 0.8, 1] : [1, 0.3, 0.25]; r.fx(u.x, y, u.z, 0.22, c[0], c[1], c[2], 0.9, 0, 6); }
      if (u === p && u.anim !== 'musou') r.fx(u.x, u.y + 0.08, u.z, 1.3, u.fxCol[0], u.fxCol[1], u.fxCol[2], 0.35, this.time, 2, 1);
      if (u.guarding && !u.dead) r.fx(u.x + Math.sin(u.face) * 0.8, u.y + 1.2, u.z + Math.cos(u.face) * 0.8, 0.9, 1, 0.95, 0.7, 0.25, 0, 2);
    }
    this.parts.draw(r, this.time);
    r.render();
  }

  // ---------- objective helpers for HUD arrow
  objectiveTarget() {
    const o = this.objectives.find((o) => !o.done && !o.failed && o.main && o.target) || this.objectives.find((o) => !o.done && !o.failed && o.target);
    if (!o) return null; const t = o.target;
    if (Array.isArray(t)) return t;
    if (typeof t === 'string') { if (t.startsWith('base:')) { const b = this.world.bases.find((b) => b.id === t.slice(5)); return b ? [b.x, b.z] : null; }
      const us = this.tagged(t).filter((u) => !u.dead); if (us.length) { let sx = 0, sz = 0; for (const u of us) { sx += u.x; sz += u.z; } return [sx / us.length, sz / us.length]; } }
    return null;
  }

  end(victory, reason) {
    if (this.ended) return; this.ended = true; this.audio.stopMusic(); this.audio.sfx(victory ? 'victory' : 'defeat', 1);
    this.party[this.active].hpPct = this.player.hp / this.player.maxHp;
    this.banner(victory ? 'VICTORY' : 'DEFEAT', reason || '', 4);
    setTimeout(() => this.g.onBattleEnd(this, victory, reason), 2600);
  }
  destroy() { this.audio.stopMusic(); this.g.ui.hud.innerHTML = ''; }
}
