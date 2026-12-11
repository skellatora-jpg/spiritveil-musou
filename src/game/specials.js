// Musou (screen-clearing specials) and Veil Arts (character skills), keyed by ids in data/characters.js.
import { addZone, applyHit, healUnit, forward } from './combat.js';

const M = (o) => ({ dur: 2.6, hits: 8, radius: 7, dmg: 1.4, fin: { radius: 9, dmg: 4, launch: 10, knock: 12 }, anim: 'spin', ...o });
export const MUSOU = {
  petalStorm: M({ name: 'Petal Oath: Thousand Cuts', fx: 'petal', lunge: 6, line: 'Every vow has an edge!' }),
  howlingPack: M({ name: 'Dire Pact: Howling Pack', fx: 'wolf', anim: 'slam', radius: 8, summon: { look: 'shadowWolf', n: 4, life: 10 }, line: 'Hunt with me!' }),
  winterWitness: M({ name: 'Winter Witness', fx: 'ice', anim: 'cast', radius: 10, freeze: 4, hits: 6, line: 'Remember this. All of it.' }),
  purgation: M({ name: 'Purgation Pyre', fx: 'fire', anim: 'cast', radius: 9, burn: 6, hits: 10, line: "I'll name what burns!" }),
  earthshaker: M({ name: 'Load-Bearing Truth', fx: 'quake', anim: 'slam', radius: 10, hits: 5, dmg: 2.0, line: 'Honest joinery holds!' }),
  mothknifeVolley: M({ name: 'Mothknife Terms', fx: 'bolts', anim: 'shoot', radius: 11, hits: 10, dmg: 1.1, line: 'Clause one: we win!' }),
  measuredHand: M({ name: 'The Measured Hand, Opened', fx: 'light', anim: 'raise', radius: 9, heal: 0.35, line: 'Triage complete. Now let it go.' }),
  buttonBonanza: M({ name: 'Lucky Button Bonanza', fx: 'luck', anim: 'spin', radius: 8, hits: 12, dmg: 0.9, luck: 1, line: "Every button's lucky!" }),
  bigBoom: M({ name: 'Load-Breaker Charge', fx: 'blast', anim: 'cast', radius: 11, hits: 3, dmg: 3.0, line: 'Cover your ears. Or don\'t.' }),
  milt: M({ name: 'Everybody Eats', fx: 'stew', anim: 'slam', radius: 9, heal: 0.5, hits: 4, line: 'Sit. Eat. Then we fight.' }),
  choirboy: M({ name: 'Choirboy Sings', fx: 'hex', anim: 'cast', radius: 10, hex: 10, summon: { look: 'choirboy', n: 1, life: 14, big: 1 }, line: 'Choirboy. Supper.' }),
  unmooredTomorrow: M({ name: 'Unscripted Tomorrow', fx: 'time', anim: 'spin', radius: 9, hits: 12, dmg: 1.2, lunge: 8, line: 'Not bad, Bloomblade. Watch this.' }),
  silkLens: M({ name: 'Eightfold Sight', fx: 'silk', anim: 'cast', radius: 12, hits: 8, line: 'Eight futures. You lose in all of them.' }),
  crownReef: M({ name: 'Crown of the Mirror Tide', fx: 'tide', anim: 'slam', radius: 11, hits: 6, heal: 0.25, line: 'Behold! A very large, very wet entrance!' }),
};

const COL = { petal: [1, 0.55, 0.78], wolf: [0.4, 0.8, 1], ice: [0.75, 0.92, 1], fire: [1, 0.5, 0.15], quake: [1, 0.75, 0.4], bolts: [1, 0.9, 0.6], light: [1, 0.95, 0.7], luck: [1, 0.85, 0.3], blast: [1, 0.6, 0.2], stew: [1, 0.9, 0.6], hex: [0.75, 0.55, 1], time: [0.8, 0.9, 1], silk: [0.9, 0.8, 1], tide: [0.55, 0.6, 1] };

export function startMusou(B, u, id, full = false) {
  const d = MUSOU[id]; if (!d) return;
  u.musou = 0; u.anim = 'musou'; u.move = { anim: d.anim, dur: d.dur }; u.atkP = 0; u.moveT = 0; u.inv = d.dur + 0.4; u.musouDef = d; u.musouTicks = 0; u.musouFin = false;
  u.musouMul = full ? 1.35 : 1;
  B.musouCutIn(u, d); B.sfx('musou', 1); B.shake(0.3);
  if (d.summon) for (let i = 0; i < d.summon.n; i++) B.spawnSummon(u, d.summon.look, d.summon.life, d.summon.big);
  if (d.heal) for (const a of B.alliesNear(u, 30)) healUnit(B, a, a.maxHp * d.heal);
}

export function updateMusou(B, u, dt) {
  const d = u.musouDef; u.moveT += dt; u.atkP = u.moveT / d.dur; const c = COL[d.fx] || u.fxCol; const P = B.parts;
  if (d.lunge && u.atkP < 0.8) { const [fx, fz] = forward(u, 1); u.x += (fx - u.x) * d.lunge * dt; u.z += (fz - u.z) * d.lunge * dt; }
  if (d.anim === 'spin') u.face += dt * 9;
  const tickEvery = 0.8 / d.hits;
  while (u.musouTicks < d.hits && u.atkP >= 0.1 + u.musouTicks * tickEvery) {
    u.musouTicks++;
    const R = d.radius; const cx = u.x, cz = u.z, y = u.y;
    aoe(B, u, cx, cz, R, { dmg: d.dmg * u.musouMul, knock: 4, launch: u.musouTicks % 3 === 0 ? 6 : 2, freeze: d.freeze, burn: d.burn, hex: d.hex, musouGain: 0 });
    switch (d.fx) {
      case 'petal': P.petals(cx, y + 1, cz, 40, R); P.slash(cx, y + 1.2, cz, u.face + u.musouTicks, R * 0.8, c, 6.2); break;
      case 'wolf': P.ring(cx, y, cz, R, c); P.burst(cx, y + 1, cz, 20, c, 12, 0.6, 0.6, 0, 2); if (u.musouTicks === 1) B.sfx('howl', 1); break;
      case 'ice': P.shards(cx + (Math.random() - 0.5) * R * 2, y + 6, cz + (Math.random() - 0.5) * R * 2, 14, c); P.ring(cx, y, cz, R, c); break;
      case 'fire': for (let k = 0; k < 3; k++) { const a = Math.random() * 6.28, r = Math.random() * R; P.burst(cx + Math.cos(a) * r, y + 0.5, cz + Math.sin(a) * r, 18, c, 9, 0.8, 0.7, 0, 6); } P.embers(cx, y, cz, 20); break;
      case 'quake': P.ring(cx, y, cz, R * (0.4 + u.musouTicks * 0.15), c); P.dust(cx, y, cz, 20); B.shake(0.5); B.sfx('boom', 0.7); break;
      case 'bolts': for (let k = 0; k < 20; k++) P.add(cx + (Math.random() - 0.5) * R * 2, y + 12, cz + (Math.random() - 0.5) * R * 2, 0, -40, 0, 0.3, 0.3, c, 1, 4, 0, 0, 0, 0, 3); break;
      case 'light': P.pillar(cx, y, cz, 14, c, 30); P.ring(cx, y, cz, R, c); break;
      case 'luck': for (let k = 0; k < 16; k++) P.add(cx, y + 1, cz, (Math.random() - 0.5) * 20, 8 + Math.random() * 6, (Math.random() - 0.5) * 20, 1, 0.3, c, 1, 6, 16, 10); break;
      case 'blast': P.burst(cx, y + 1, cz, 60, c, 18, 1.2, 0.9, 0, 6); P.ring(cx, y, cz, R, c); B.shake(0.7); B.sfx('boom', 1); break;
      case 'stew': P.burst(cx, y + 1, cz, 30, c, 6, 0.6, 1.2, 0, -3); P.ring(cx, y, cz, R, c); break;
      case 'hex': P.ring(cx, y, cz, R, c); P.burst(cx, y + 1, cz, 30, c, 12, 0.5, 0.7, 0, 0); break;
      case 'time': P.slash(cx, y + 1.2, cz, u.face, R * 0.7, c, 6.2); P.add(cx, y + 1, cz, 0, 0, 0, 0.4, R, c, 0.5, 2, 0, 0, 0, 1); break;
      case 'silk': P.ring(cx, y + 0.2, cz, R, c); for (let k = 0; k < 8; k++) { const a = k / 8 * 6.28; P.add(cx + Math.cos(a) * R * 0.6, y + 1, cz + Math.sin(a) * R * 0.6, 0, 0, 0, 0.6, 0.6, c, 1, 6); } break;
      case 'tide': P.ring(cx, y, cz, R, c); P.burst(cx, y + 0.5, cz, 40, c, 12, 0.6, 0.8, 0, 12); break;
    }
  }
  if (!u.musouFin && u.atkP >= 0.9) {
    u.musouFin = true; const f = d.fin; aoe(B, u, u.x, u.z, f.radius, { dmg: f.dmg * u.musouMul, knock: f.knock, launch: f.launch, musouGain: 0, freeze: d.freeze, burn: d.burn, hex: d.hex });
    P.ring(u.x, u.y, u.z, f.radius, c); P.ring(u.x, u.y, u.z, f.radius * 0.6, c); P.burst(u.x, u.y + 1, u.z, 50, c, 16, 0.8, 0.8, 0, 6); B.shake(0.6); B.sfx('boom', 1); B.flash(c);
    if (d.fx === 'petal') P.petals(u.x, u.y + 2, u.z, 120, f.radius);
  }
  if (u.atkP >= 1) { u.anim = 'idle'; u.move = null; u.musouDef = null; }
}

export function aoe(B, u, x, z, r, m) {
  const tmp = B.grid.query(x, z, r + 1, []);
  const of = u.face;
  for (const t of tmp) { if (t.dead || !B.hostile(u, t)) continue; if ((t.x - x) ** 2 + (t.z - z) ** 2 > (r + t.radius) ** 2) continue; u.face = Math.atan2(t.x - x, t.z - z); applyHit(B, u, t, m, 1); }
  u.face = of;
}

// ---- Veil Arts
export const ARTS = {
  oathCut: { name: 'Oath Cut', cd: 12, desc: 'Dash 12m cutting everything; shatters Stillness fields and wards.' },
  wolfShadows: { name: 'Wolf Shadows', cd: 18, desc: 'Summon 3 shadow-wolves for 14s.' },
  truthIce: { name: 'Truth-ice', cd: 15, desc: 'Freeze all enemies within 9m for 3.5s.' },
  emberDebt: { name: 'Ember Debt', cd: 16, desc: 'Burn 15% HP: +50% damage and fire aura for 10s.' },
  forgeTurret: { name: 'Forge Turret', cd: 16, desc: 'Deploy an auto-crossbow turret for 20s.' },
  volley: { name: 'Mothknife Volley', cd: 13, desc: 'Call a bolt barrage on the area ahead.' },
  triage: { name: 'Triage', cd: 18, desc: 'Heal 30% HP to you and allies; cleanse Stillness.' },
  buttonStorm: { name: 'Button Storm', cd: 12, desc: 'Fling 16 lucky buttons; +Luck for 12s.' },
  breachCharge: { name: 'Breach Charge', cd: 18, desc: 'Plant a charge that detonates after 1.5s. Opens gates.' },
  stewBlessing: { name: 'Stew Blessing', cd: 20, desc: 'Heal 35% HP and grant +25% defense to allies for 12s.' },
  lanternHex: { name: 'Lantern Hex', cd: 14, desc: 'Hex all enemies within 12m (+25% damage taken).' },
  sellTomorrow: { name: 'Sell a Tomorrow', cd: 25, desc: 'Gain a full Musou gauge. Take +30% damage for 8s.' },
  eightfoldWeb: { name: 'Eightfold Web', cd: 16, desc: 'Weave a web that roots enemies and pulls them in.' },
  mirrorTide: { name: 'Mirror Tide', cd: 15, desc: 'Wave that knocks enemies back and heals allies.' },
};

export function useArt(B, u, id) {
  const P = B.parts; const c = u.fxCol;
  switch (id) {
    case 'oathCut': {
      const sx = u.x, sz = u.z; const tg = B.autoTarget(u, 14, 0.9); if (tg) u.face = Math.atan2(tg.x - u.x, tg.z - u.z);
      const [ex, ez] = forward(u, 12); u.x = ex; u.z = ez; u.inv = 0.5; B.world.resolve(u);
      const m = { dmg: 3.2, knock: 6, launch: 7, musouGain: 2 }; const fx = Math.sin(u.face), fz = Math.cos(u.face);
      for (const t of B.grid.query((sx + u.x) / 2, (sz + u.z) / 2, 9, [])) { if (t.dead || !B.hostile(u, t)) continue; const dx = t.x - sx, dz = t.z - sz; const al = dx * fx + dz * fz; if (al > -1 && al < 13 && Math.abs(dx * fz - dz * fx) < 2.6) { t.stilled = 0; if (t.invulnShield && t.kind !== 'boss') t.invulnShield = false; applyHit(B, u, t, m, 1); } }
      for (let i = 0; i < 12; i += 0.7) P.petals(sx + fx * i, u.y + 1, sz + fz * i, 4, 1);
      for (const z of B.zones) if ((z.kind === 'still' || z.kind === 'web' || z.kind === 'pollen') && Math.hypot(z.x - u.x, z.z - u.z) < z.r + 6) z.dispel = true;
      u.stilled = 0; B.sfx('petal', 1); B.sfx('heavy', 1); break;
    }
    case 'wolfShadows': for (let i = 0; i < 3; i++) B.spawnSummon(u, 'shadowWolf', 14); B.sfx('howl', 1); P.ring(u.x, u.y, u.z, 5, c); break;
    case 'truthIce': for (const t of B.grid.query(u.x, u.z, 10, [])) if (!t.dead && B.hostile(u, t) && Math.hypot(t.x - u.x, t.z - u.z) < 9) { t.frozen = t.kind === 'boss' ? 1.2 : 3.5; applyHit(B, u, t, { dmg: 1.5, knock: 0, musouGain: 1 }, 1); }
      P.ring(u.x, u.y, u.z, 9, [0.75, 0.92, 1]); P.shards(u.x, u.y + 1, u.z, 40); B.sfx('ice', 1); break;
    case 'emberDebt': u.hp = Math.max(1, u.hp - u.maxHp * 0.15); u.buffs.ember = 10; P.embers(u.x, u.y, u.z, 40); P.ring(u.x, u.y, u.z, 4, [1, 0.5, 0.1]); B.popText(u, 'EMBER DEBT', '#ff7a2a'); B.sfx('fire', 1); break;
    case 'forgeTurret': { const [tx, tz] = forward(u, 2.5); B.spawnSummon(u, 'turret', u.data.turretLife || 20, 0, tx, tz); P.dust(tx, u.y, tz, 10); B.sfx('clang', 1); break; }
    case 'volley': { const [vx, vz] = forward(u, 8); addZone(B, { kind: 'circle', x: vx, z: vz, r: 7, delay: 0.6, dmg: 2.4, faction: u.faction, owner: u, col: '#f2e2a8', fx: 'bolts', knock: 4, launch: 4 });
      for (let k = 0; k < 40; k++) P.add(vx + (Math.random() - 0.5) * 12, u.y + 14 + Math.random() * 5, vz + (Math.random() - 0.5) * 12, 0, -30, 0, 0.6, 0.3, [1, 0.9, 0.6], 1, 4, 0, 0, 0, 0, 3); B.sfx('arrow', 1); break; }
    case 'triage': for (const a of B.alliesNear(u, 14)) { healUnit(B, a, a.maxHp * 0.3); a.stilled = 0; a.webbed = 0; } u.inv = 1.2; P.pillar(u.x, u.y, u.z, 6, [1, 0.95, 0.7], 30); B.sfx('still', 1); break;
    case 'buttonStorm': u.buffs.luck = 12; B.projBurst(u, { dmg: 1.0, range: 16, proj: { speed: 30, count: 16, spread: 3.14, kind: 'button' } }); B.sfx('loot', 1); break;
    case 'breachCharge': { const [bx, bz] = forward(u, 3); B.schedule(1.5, () => { aoe(B, u, bx, bz, 8, { dmg: 6, knock: 14, launch: 10, musouGain: 0 }); P.burst(bx, u.y + 1, bz, 80, [1, 0.6, 0.2], 20, 1.4, 1, 0, 6); P.ring(bx, u.y, bz, 8, [1, 0.6, 0.2]); B.shake(0.8); B.sfx('boom', 1); B.breach(bx, bz, 10); });
      P.add(bx, u.y + 0.3, bz, 0, 0, 0, 1.5, 0.6, [1, 0.3, 0.1], 1, 0); B.sfx('ui', 1); break; }
    case 'stewBlessing': for (const a of B.alliesNear(u, 16)) { healUnit(B, a, a.maxHp * 0.35); a.buffs.defUp = 12; } P.ring(u.x, u.y, u.z, 16, [1, 0.9, 0.6]); B.sfx('loot', 1); break;
    case 'lanternHex': for (const t of B.grid.query(u.x, u.z, 13, [])) if (!t.dead && B.hostile(u, t) && Math.hypot(t.x - u.x, t.z - u.z) < 12) { t.hex = 10; P.add(t.x, t.y + 2.2, t.z, 0, 0.5, 0, 1, 0.4, [0.75, 0.55, 1], 1, 6); }
      P.ring(u.x, u.y, u.z, 12, [0.75, 0.55, 1]); B.sfx('still', 1); break;
    case 'sellTomorrow': u.musou = u.musouMax; u.buffs.vuln = 8; P.ring(u.x, u.y, u.z, 5, [0.8, 0.9, 1]); B.popText(u, 'TOMORROW SOLD', '#cfe2ff'); B.sfx('still', 1); break;
    case 'eightfoldWeb': { const [wx, wz] = forward(u, 6); addZone(B, { kind: 'pull', x: wx, z: wz, r: 9, delay: 0, dur: 5, force: -6, faction: 'web', col: '#e6c8ff' });
      for (const t of B.grid.query(wx, wz, 10, [])) if (!t.dead && B.hostile(u, t) && Math.hypot(t.x - wx, t.z - wz) < 9) { t.stun = Math.max(t.stun, 2.5); t.vx += (wx - t.x) * 0.8; t.vz += (wz - t.z) * 0.8; }
      P.ring(wx, u.y, wz, 9, [0.9, 0.8, 1]); B.sfx('still', 1); break; }
    case 'mirrorTide': aoe(B, u, u.x, u.z, 10, { dmg: 1.8, knock: 14, launch: 4, musouGain: 1 }); for (const a of B.alliesNear(u, 12)) healUnit(B, a, a.maxHp * 0.15); P.ring(u.x, u.y, u.z, 10, [0.55, 0.6, 1]); P.burst(u.x, u.y + 0.5, u.z, 40, [0.55, 0.6, 1], 14, 0.6, 0.8, 0, 12); B.sfx('heavy', 1); break;
  }
}
