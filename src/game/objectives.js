// Mission script runner: data-driven triggers -> actions (see data/missions.js for the vocabulary).
import { CHARACTERS } from '../../data/characters.js';

export class ScriptRunner {
  constructor(B, events) {
    this.B = B; this.events = events.map((e, i) => ({ id: e.id || 'e' + i, once: true, ...e, fired: false, firedAt: 0 })); this.signals = new Set(); this.t = 0; this.acc = 0;
    this.fired = new Map();
  }
  fire(sig) { this.signals.add(sig); }
  update(dt) {
    this.t += dt; this.acc += dt; if (this.acc < 0.2) return; this.acc = 0;
    for (const e of this.events) {
      if (e.fired && e.once) continue;
      if (e.pendingAt) { if (this.t >= e.pendingAt) { e.pendingAt = 0; this._run(e); } continue; }
      if (!e.once && e.cool && this.t < e.cool) continue;
      if (this.check(e.when)) { if (e.delay) e.pendingAt = this.t + e.delay; else this._run(e); if (e.once) e.fired = true; else e.cool = this.t + (e.every || 10); }
    }
  }
  _run(e) { this.fired.set(e.id, this.t); this.signals.add('event:' + e.id); for (const a of e.do || []) this.exec(a); this.B.hud.objectives(this.B); }
  check(w) {
    if (!w) return false; const B = this.B;
    if (w.start) return true;
    if (w.time !== undefined && this.t < w.time) return false;
    if (w.kos !== undefined && B.stats.kos < w.kos) return false;
    if (w.signal && !this.signals.has(w.signal)) return false;
    if (w.all && !w.all.every((s) => this.signals.has(s))) return false;
    if (w.any && !w.any.some((s) => this.signals.has(s))) return false;
    if (w.after) { const t = this.fired.get(w.after); if (t === undefined || this.t < t + (w.wait || 0)) return false; }
    if (w.reach) { const [x, z, r] = w.reach; const p = B.player; if (Math.hypot(p.x - x, p.z - z) > r) return false; }
    if (w.tagDead) { const us = B.tagged(w.tagDead); if (!us.length || us.some((u) => !u.dead)) return false; }
    if (w.tagCount) { const [tag, op, n] = w.tagCount; const c = B.tagged(tag).filter((u) => !u.dead).length; if (op === '<=' ? c > n : c < n) return false; }
    if (w.civArrived) { const { tag, n, at } = w.civArrived; const c = B.tagged(tag).filter((u) => !u.dead && Math.hypot(u.x - at[0], u.z - at[1]) < at[2]).length; if (c < n) return false; }
    if (w.civLost !== undefined && (B.stats.civLost || 0) < w.civLost) return false;
    if (w.bossHp) { const [id, pct] = w.bossHp; const b = B.tagged('boss:' + id)[0]; if (!b || b.hp / b.maxHp > pct) return false; }
    if (w.basesOwned !== undefined && B.world.bases.filter((b) => b.owner === 'compact').length < w.basesOwned) return false;
    if (w.baseOwner) { const [id, f] = w.baseOwner; const b = B.world.bases.find((b) => b.id === id); if (!b || b.owner !== f) return false; }
    if (w.unitHp) { const [tag, pct] = w.unitHp; const u = B.tagged(tag)[0]; if (!u || u.dead || u.hp / u.maxHp > pct) return false; }
    if (w.playerHp !== undefined && B.player.hp / B.player.maxHp > w.playerHp) return false;
    return true;
  }
  exec(a) {
    const B = this.B;
    if (a.say) { const [who, text, mood] = a.say; const c = CHARACTERS[who]; B.hud.bark({ name: c ? c.name : who, text, portrait: c?.portrait ?? a.portrait, color: c?.color || a.color, voice: c?.voice || a.voice || who, mood: mood || 'battle' }); }
    if (a.objective) { const o = { ...a.objective }; if (o.prog) o.prog = this._prog(o.prog); B.objectives.push(o); B.sfx('ui', 1); if (o.main) B.hud.toast(`New objective: <b>${o.text}</b>`, 'obj'); }
    if (a.complete) { const o = B.objectives.find((o) => o.id === a.complete); if (o && !o.done) { o.done = true; B.hud.toast(`Objective complete: <b>${o.text}</b>`, 'good'); B.sfx('capture', 0.8); this.signals.add('objectiveDone:' + o.id); } }
    if (a.fail) { const o = B.objectives.find((o) => o.id === a.fail); if (o) o.failed = true; }
    if (a.spawnOfficer) { const s = a.spawnOfficer; B.spawnOfficer(s.id, s.x, s.z, s); }
    if (a.spawnTroops) { const s = a.spawnTroops; const fac = s.faction; for (let i = 0; i < s.n; i++) { const ang = (i / s.n) * 6.28, r = Math.sqrt(i / s.n) * (s.spread || 6); B.spawnTroop(Array.isArray(s.troop) ? s.troop[i % s.troop.length] : s.troop, s.x + Math.cos(ang) * r, s.z + Math.sin(ang) * r, fac, { route: s.route, goal: s.goal, tag: s.tag, force: s.force, needEscort: s.needEscort, elite: s.elite }); } }
    if (a.spawnBoss) { const s = a.spawnBoss; B.spawnBoss(s.id, s.x, s.z, s); if (s.troops) for (const t of s.troops) this.exec({ spawnTroops: t }); }
    if (a.openGate) B.openGate(a.openGate); if (a.closeGate) { const w = B.world.walls.find((w) => w.id === a.closeGate); if (w) w.open = false; }
    if (a.setBase) { const [id, owner] = a.setBase; const b = B.world.bases.find((b) => b.id === id); if (b) { b.owner = owner; if (owner !== 'neutral' && (!b.keeperU || b.keeperU.dead)) B._spawnKeeper(b); } }
    if (a.basePush) { const [id, x, z] = a.basePush; const b = B.world.bases.find((b) => b.id === id); if (b) b.push = [x, z]; }
    if (a.banner) B.banner(a.banner[0], a.banner[1], a.banner[2] || 3);
    if (a.hint) B.hint(a.hint);
    if (a.timer) B.timer = { ...a.timer };
    if (a.clearTimer) B.timer = null;
    if (a.still !== undefined) B.targetStill = a.still;
    if (a.env) B.r.setEnv(a.env);
    if (a.music) B.audio.startMusic({ ...(B.world.biome.music || {}), ...a.music });
    if (a.joinParty) { const id = a.joinParty; if (!B.party.find((p) => p.id === id)) { const pd = B.g.partyMember(id); B.party.push({ ...pd, hpPct: 1, musou: 0, art: 0 }); B.hud.toast(`<b>${CHARACTERS[id].name}</b> joins the party! (Switch: Q / ⇄)`, 'good'); B.hud.setParty(B.party, B.active, CHARACTERS); } }
    if (a.cutscene) B.g.playCutsceneMidBattle(a.cutscene);
    if (a.signal) this.signals.add(a.signal);
    if (a.heal) for (const u of B.heroUnits()) u.hp = Math.min(u.maxHp, u.hp + u.maxHp * a.heal);
    if (a.killTag) for (const u of B.tagged(a.killTag)) if (!u.dead) { u.dead = true; u.downT = 0; }
    if (a.retreatTag) for (const u of B.tagged(a.retreatTag)) if (!u.dead) { u.dead = true; u.downT = 1.2; B.parts.burst(u.x, u.y + 1, u.z, 12, [1, 1, 1], 6, 0.5, 0.6, 0, 0); }
    if (a.victory) B.end(true, a.victory === true ? 'Mission complete' : a.victory);
    if (a.defeat) B.end(false, a.defeat);
    if (a.teleportPlayer) { B.player.x = a.teleportPlayer[0]; B.player.z = a.teleportPlayer[1]; }
  }
  _prog(spec) {
    const B = this.B; const [k, v, n] = spec.split(':');
    if (k === 'kos') return () => `${Math.min(B.stats.kos, +v)}/${v}`;
    if (k === 'tag') return () => { const us = B.tagged(v); return `${us.filter((u) => u.dead).length}/${us.length}`; };
    if (k === 'alive') return () => `${B.tagged(v).filter((u) => !u.dead).length} alive`;
    if (k === 'arrived') return () => { const at = B.mission.escortGoal; return `${B.tagged(v).filter((u) => !u.dead && at && Math.hypot(u.x - at[0], u.z - at[1]) < at[2]).length}/${n}`; };
    if (k === 'bases') return () => `${B.world.bases.filter((b) => b.owner === 'compact').length}/${v}`;
    return null;
  }
}
