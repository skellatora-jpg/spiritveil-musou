// Weapon-class movesets in the Dynasty Warriors tradition.
// normal[]: Light string. charge[i]: Heavy pressed after normal hit i (C1 = Heavy from neutral).
// Fields: anim, dmg, range, arc, dur, s0, s1, knock, launch, lunge, fx, sfx, hits, proj{}, aoe, super (armor), stagger
const N = (anim, dmg, range, arc, dur, o = {}) => ({ anim, dmg, range, arc, dur, s0: 0.28, s1: 0.5, knock: 3, launch: 0, lunge: 0.8, fx: 'slash', sfx: 'swing', ...o });

export const MOVESETS = {
  sabre: {
    normal: [N('slash', 1.0, 3.0, 2.2, 0.32), N('slashR', 1.0, 3.0, 2.2, 0.3), N('thrust', 1.1, 3.6, 0.8, 0.34, { lunge: 2.2 }),
      N('slash', 1.1, 3.2, 2.6, 0.32), N('spin', 1.4, 3.4, 6.3, 0.45, { hits: 2, fx: 'petals' }), N('overhead', 1.9, 3.6, 1.6, 0.55, { knock: 9, fx: 'petalBurst', sfx: 'heavy' })],
    charge: [N('upper', 1.6, 3.2, 1.6, 0.55, { launch: 11, knock: 1, fx: 'petals', sfx: 'heavy' }),          // C1 launcher
      N('upper', 1.5, 3.0, 2.0, 0.5, { launch: 13, knock: 0.5, fx: 'petals' }),                                   // C2
      N('spin', 1.2, 4.2, 6.3, 0.7, { hits: 4, knock: 2, fx: 'petals', sfx: 'heavy' }),                          // C3 petal cyclone
      N('thrust', 2.6, 7.5, 0.6, 0.6, { lunge: 6, knock: 8, fx: 'petalLine', sfx: 'heavy', stagger: 1 }),       // C4 Oath-dash
      N('slam', 3.2, 5.5, 6.3, 0.85, { knock: 12, launch: 6, fx: 'petalBurst', sfx: 'boom', aoe: 5 }),           // C5
      N('spin', 1.5, 5.2, 6.3, 1.0, { hits: 6, knock: 3, fx: 'petals', sfx: 'heavy' })],                         // C6
  },
  greatsword: {
    normal: [N('slash', 1.5, 4.0, 2.6, 0.5, { knock: 5, super: 1 }), N('slashR', 1.5, 4.0, 2.6, 0.48, { knock: 5, super: 1 }), N('overhead', 2.0, 4.4, 1.2, 0.6, { knock: 7, super: 1, sfx: 'heavy' }),
      N('spin', 1.6, 4.4, 6.3, 0.62, { super: 1 }), N('slam', 2.6, 5.0, 6.3, 0.8, { knock: 10, launch: 4, aoe: 4.5, sfx: 'boom', fx: 'quake', super: 1 })],
    charge: [N('upper', 2.2, 4.0, 1.8, 0.7, { launch: 12, super: 1, sfx: 'heavy' }),
      N('slam', 2.4, 4.6, 6.3, 0.85, { knock: 4, launch: 7, aoe: 4.6, fx: 'quake', sfx: 'boom', super: 1 }),
      N('spin', 1.4, 5.0, 6.3, 1.0, { hits: 5, knock: 3, fx: 'wolfSpin', super: 1, sfx: 'heavy' }),
      N('thrust', 3.0, 8, 0.7, 0.8, { lunge: 5, knock: 10, fx: 'wolfLine', super: 1, sfx: 'howl' }),
      N('slam', 4.0, 7.0, 6.3, 1.1, { knock: 14, launch: 8, aoe: 7, fx: 'quake', sfx: 'boom', super: 1 })],
  },
  bow: {
    normal: [N('shoot', 0.8, 22, 0.3, 0.28, { proj: { speed: 42, count: 1, kind: 'arrow' }, sfx: 'arrow', lunge: 0 }), N('shoot', 0.8, 22, 0.3, 0.26, { proj: { speed: 42, count: 1, kind: 'arrow' }, sfx: 'arrow', lunge: 0 }),
      N('slash', 1.1, 3.0, 2.4, 0.34, { fx: 'frost' }), N('shoot', 0.7, 22, 0.6, 0.32, { proj: { speed: 40, count: 3, spread: 0.18, kind: 'arrow' }, sfx: 'arrow', lunge: 0 }),
      N('spin', 1.2, 3.4, 6.3, 0.45, { fx: 'frost', hits: 2 }), N('shoot', 1.5, 26, 0.3, 0.5, { proj: { speed: 55, count: 1, kind: 'iceArrow', pierce: 1, size: 1.6 }, sfx: 'ice', lunge: -1.5 })],
    charge: [N('upper', 1.4, 3.0, 2.0, 0.5, { launch: 11, fx: 'frost' }),
      N('shoot', 0.9, 24, 1.2, 0.55, { proj: { speed: 40, count: 5, spread: 0.22, kind: 'arrow' }, sfx: 'arrow', lunge: 0 }),
      N('cast', 1.2, 6, 6.3, 0.7, { aoe: 5.5, fx: 'iceBloom', sfx: 'ice', freeze: 1.8, lunge: 0 }),
      N('shoot', 2.4, 30, 0.2, 0.7, { proj: { speed: 60, count: 1, kind: 'iceArrow', pierce: 1, size: 2.4 }, sfx: 'ice', lunge: -2, knock: 9 }),
      N('cast', 1.0, 14, 6.3, 1.0, { aoe: 9, hits: 3, fx: 'iceRain', sfx: 'ice', freeze: 2.5, lunge: 0 })],
  },
  flame: {
    normal: [N('cast', 0.9, 16, 0.3, 0.3, { proj: { speed: 26, count: 1, kind: 'fireball', size: 1 }, sfx: 'fire', lunge: 0 }), N('slash', 1.0, 3.0, 2.4, 0.3, { fx: 'flameArc', sfx: 'fire' }),
      N('cast', 0.9, 16, 0.5, 0.32, { proj: { speed: 26, count: 2, spread: 0.2, kind: 'fireball' }, sfx: 'fire', lunge: 0 }), N('spin', 1.2, 3.6, 6.3, 0.45, { fx: 'flameRing', sfx: 'fire', hits: 2 }),
      N('cast', 1.6, 6, 6.3, 0.6, { aoe: 4.5, fx: 'eruption', sfx: 'boom', knock: 8, launch: 5, lunge: 0 })],
    charge: [N('upper', 1.5, 3.2, 2.0, 0.5, { launch: 11, fx: 'flameArc', sfx: 'fire' }),
      N('cast', 1.1, 18, 0.9, 0.6, { proj: { speed: 22, count: 5, spread: 0.25, kind: 'fireball' }, sfx: 'fire', lunge: 0 }),
      N('cast', 0.6, 5.5, 6.3, 1.0, { aoe: 5.5, hits: 6, fx: 'flameRing', sfx: 'fire', burn: 3, lunge: 0 }),
      N('cast', 2.2, 20, 0.3, 0.75, { proj: { speed: 30, count: 1, kind: 'bigFire', size: 2.2, pierce: 1, explode: 4 }, sfx: 'fire', lunge: -1 }),
      N('slam', 2.8, 7, 6.3, 1.0, { aoe: 7.5, fx: 'eruption', sfx: 'boom', knock: 12, launch: 9, burn: 4 })],
  },
  hammer: {
    normal: [N('slash', 1.4, 3.4, 2.4, 0.46, { knock: 5 }), N('slashR', 1.4, 3.4, 2.4, 0.44, { knock: 5 }), N('overhead', 2.0, 3.6, 1.4, 0.58, { knock: 6, fx: 'quake', aoe: 3, sfx: 'boom' }),
      N('spin', 1.6, 4.0, 6.3, 0.6, { knock: 6 }), N('slam', 2.6, 5.5, 6.3, 0.8, { aoe: 5.5, knock: 9, launch: 6, fx: 'quake', sfx: 'boom' })],
    charge: [N('upper', 2.0, 3.4, 2.0, 0.65, { launch: 12, sfx: 'heavy' }),
      N('slam', 2.2, 5.0, 6.3, 0.8, { aoe: 5, launch: 8, fx: 'quake', sfx: 'boom' }),
      N('spin', 1.3, 4.6, 6.3, 1.1, { hits: 6, knock: 4, fx: 'sparks', sfx: 'heavy' }),
      N('slam', 1.8, 12, 0.5, 0.9, { aoe: 3, line: 12, fx: 'fissure', sfx: 'boom', launch: 7 }),
      N('slam', 4.2, 8, 6.3, 1.2, { aoe: 8, knock: 14, launch: 10, fx: 'quake', sfx: 'boom' })],
  },
  captain: {
    normal: [N('slash', 1.0, 3.0, 2.2, 0.3), N('slashR', 1.0, 3.0, 2.2, 0.3), N('shoot', 0.9, 20, 0.3, 0.3, { proj: { speed: 45, count: 1, kind: 'bolt' }, sfx: 'arrow', lunge: 0 }),
      N('thrust', 1.2, 3.6, 0.9, 0.34, { lunge: 2 }), N('spin', 1.3, 3.4, 6.3, 0.45, { hits: 2 }), N('shoot', 0.8, 20, 0.9, 0.5, { proj: { speed: 45, count: 4, spread: 0.2, kind: 'bolt' }, sfx: 'arrow', lunge: -1 })],
    charge: [N('upper', 1.5, 3.0, 2.0, 0.5, { launch: 11 }),
      N('shoot', 0.9, 22, 1.0, 0.6, { proj: { speed: 45, count: 6, spread: 0.18, kind: 'bolt' }, sfx: 'arrow', lunge: 0 }),
      N('spin', 1.1, 4.0, 6.3, 0.8, { hits: 4 }),
      N('thrust', 2.4, 7, 0.6, 0.6, { lunge: 6, knock: 8 }),
      N('cast', 1.0, 10, 6.3, 0.9, { aoe: 8, hits: 3, fx: 'boltRain', sfx: 'arrow' }),
      N('slam', 2.8, 5, 6.3, 0.9, { aoe: 5, knock: 10, launch: 6, sfx: 'boom', fx: 'quake' })],
  },
  spear: {
    normal: [N('thrust', 1.0, 4.0, 0.7, 0.3, { lunge: 1.5 }), N('slash', 1.0, 4.0, 2.4, 0.32), N('thrust', 1.1, 4.4, 0.7, 0.3, { lunge: 1.8, hits: 2 }),
      N('slashR', 1.2, 4.2, 2.6, 0.34), N('spin', 1.4, 4.4, 6.3, 0.5, { hits: 2, fx: 'light' }), N('thrust', 2.0, 6, 0.6, 0.55, { lunge: 4, knock: 9, fx: 'lightLine', sfx: 'heavy' })],
    charge: [N('upper', 1.6, 4.0, 1.8, 0.55, { launch: 12, fx: 'light' }),
      N('thrust', 0.6, 5, 0.6, 0.8, { hits: 6, lunge: 1, fx: 'light' }),
      N('spin', 1.2, 5.0, 6.3, 0.8, { hits: 4, fx: 'light' }),
      N('cast', 1.0, 6, 6.3, 0.7, { aoe: 6, fx: 'sealField', sfx: 'still', stagger: 1, heal: 0.06 }),
      N('slam', 3.0, 6.5, 6.3, 1.0, { aoe: 6.5, knock: 12, launch: 8, fx: 'lightPillar', sfx: 'boom' }),
      N('thrust', 3.2, 10, 0.5, 0.8, { lunge: 8, knock: 12, fx: 'lightLine', sfx: 'heavy' })],
  },
  dagger: {
    normal: [N('slash', 0.75, 2.6, 2.2, 0.22), N('slashR', 0.75, 2.6, 2.2, 0.22), N('thrust', 0.8, 2.8, 0.9, 0.22, { lunge: 1.6 }),
      N('slash', 0.8, 2.6, 2.4, 0.22), N('spin', 0.9, 3.0, 6.3, 0.35, { hits: 3 }), N('cast', 0.7, 14, 1.2, 0.4, { proj: { speed: 32, count: 5, spread: 0.3, kind: 'button' }, sfx: 'ko', lunge: 0 }),
      N('pounce', 1.6, 3.4, 6.3, 0.5, { knock: 7, aoe: 3.4, fx: 'sparks' })],
    charge: [N('upper', 1.3, 2.8, 2.0, 0.42, { launch: 12 }),
      N('cast', 0.6, 14, 6.3, 0.6, { proj: { speed: 28, count: 12, spread: 0.52, kind: 'button' }, sfx: 'ko', lunge: 0 }),
      N('spin', 0.7, 3.4, 6.3, 0.9, { hits: 6 }),
      N('thrust', 1.9, 8, 0.6, 0.45, { lunge: 7, knock: 6 }),
      N('pounce', 2.4, 5, 6.3, 0.7, { aoe: 5, knock: 10, launch: 6, fx: 'sparks', sfx: 'boom' }),
      N('cast', 0.5, 9, 6.3, 0.9, { aoe: 9, hits: 4, fx: 'buttonRain', sfx: 'loot', luck: 1 })],
  },
  bomber: {
    normal: [N('slash', 0.9, 2.8, 2.2, 0.3), N('cast', 1.0, 14, 0.3, 0.4, { proj: { speed: 18, count: 1, kind: 'bomb', explode: 3.5, arc: 1 }, sfx: 'swing', lunge: 0 }),
      N('slashR', 0.9, 2.8, 2.2, 0.3), N('cast', 0.9, 14, 0.6, 0.45, { proj: { speed: 18, count: 2, spread: 0.3, kind: 'bomb', explode: 3.5, arc: 1 }, sfx: 'swing', lunge: 0 }),
      N('slam', 2.0, 4.5, 6.3, 0.6, { aoe: 4.5, fx: 'explosion', sfx: 'boom', knock: 9, launch: 5 })],
    charge: [N('upper', 1.4, 3.0, 2.0, 0.5, { launch: 11 }),
      N('cast', 1.0, 16, 1.0, 0.6, { proj: { speed: 17, count: 4, spread: 0.35, kind: 'bomb', explode: 3.5, arc: 1 }, sfx: 'swing', lunge: 0 }),
      N('cast', 0.8, 6, 6.3, 0.9, { aoe: 6, hits: 4, fx: 'explosion', sfx: 'boom' }),
      N('cast', 2.6, 18, 0.3, 0.7, { proj: { speed: 22, count: 1, kind: 'bomb', explode: 6, size: 2, arc: 1 }, sfx: 'swing', lunge: -1 }),
      N('slam', 3.6, 8, 6.3, 1.1, { aoe: 8, fx: 'explosion', sfx: 'boom', knock: 14, launch: 10 })],
  },
  brawler: {
    normal: [N('slash', 1.2, 3.0, 2.4, 0.42, { super: 1 }), N('slashR', 1.2, 3.0, 2.4, 0.42, { super: 1 }), N('overhead', 1.6, 3.2, 1.4, 0.55, { super: 1, sfx: 'heavy' }),
      N('slam', 2.2, 4.8, 6.3, 0.75, { aoe: 4.8, knock: 8, launch: 5, fx: 'quake', sfx: 'boom', super: 1 })],
    charge: [N('upper', 1.8, 3.2, 2.0, 0.6, { launch: 12, super: 1 }),
      N('cast', 0.2, 7, 6.3, 0.8, { aoe: 7, heal: 0.12, fx: 'stew', sfx: 'loot', super: 1 }),
      N('spin', 1.3, 4.4, 6.3, 1.0, { hits: 5, super: 1 }),
      N('slam', 3.4, 7, 6.3, 1.0, { aoe: 7, knock: 12, launch: 8, fx: 'quake', sfx: 'boom', super: 1 })],
  },
  lantern: {
    normal: [N('slash', 1.0, 3.6, 2.4, 0.34, { fx: 'hex' }), N('cast', 0.9, 16, 0.3, 0.34, { proj: { speed: 24, count: 1, kind: 'hexbolt', homing: 1 }, sfx: 'still', lunge: 0 }),
      N('slashR', 1.0, 3.6, 2.4, 0.34, { fx: 'hex' }), N('cast', 0.8, 16, 0.6, 0.4, { proj: { speed: 22, count: 3, spread: 0.3, kind: 'hexbolt', homing: 1 }, sfx: 'still', lunge: 0 }),
      N('cast', 1.6, 6, 6.3, 0.6, { aoe: 5, fx: 'hexBurst', sfx: 'boom', hex: 6, knock: 7 })],
    charge: [N('upper', 1.4, 3.6, 2.0, 0.55, { launch: 11, fx: 'hex' }),
      N('cast', 0.6, 6, 6.3, 0.9, { aoe: 6, hits: 4, fx: 'hexBurst', hex: 8 }),
      N('cast', 0.9, 18, 1.2, 0.7, { proj: { speed: 20, count: 6, spread: 0.3, kind: 'hexbolt', homing: 1 }, sfx: 'still', lunge: 0 }),
      N('pounce', 2.8, 7, 1.2, 0.9, { lunge: 4, knock: 10, fx: 'croc', sfx: 'heavy', aoe: 4 }),
      N('cast', 2.4, 9, 6.3, 1.1, { aoe: 9, fx: 'hexBurst', sfx: 'boom', hex: 10, knock: 12, launch: 7 })],
  },
  slime: {
    normal: [N('slam', 1.2, 3.4, 6.3, 0.42, { aoe: 3, fx: 'splash' }), N('slam', 1.2, 3.4, 6.3, 0.42, { aoe: 3, fx: 'splash' }), N('cast', 1.0, 16, 0.5, 0.4, { proj: { speed: 22, count: 3, spread: 0.25, kind: 'glob' }, lunge: 0 }),
      N('pounce', 2.0, 4.5, 6.3, 0.7, { aoe: 4.5, fx: 'splash', knock: 9, launch: 6, sfx: 'boom' })],
    charge: [N('upper', 1.6, 3.6, 6.3, 0.55, { launch: 12, aoe: 3.6, fx: 'splash' }),
      N('spin', 1.1, 5, 6.3, 0.9, { hits: 5, fx: 'splash' }),
      N('cast', 1.0, 20, 6.3, 0.8, { proj: { speed: 20, count: 10, spread: 0.63, kind: 'glob' }, lunge: 0 }),
      N('pounce', 3.6, 8, 6.3, 1.1, { aoe: 8, fx: 'splash', knock: 14, launch: 9, sfx: 'boom' })],
  },
};

// Enemy/officer movesets (simpler)
export const ENEMY_MOVES = {
  soldierSlash: N('slash', 1.0, 2.6, 1.6, 0.7, { s0: 0.55, s1: 0.7, knock: 2, lunge: 0.6 }),
  soldierThrust: N('thrust', 1.0, 3.2, 0.6, 0.75, { s0: 0.6, s1: 0.75, knock: 2, lunge: 1 }),
  soldierShoot: N('shoot', 0.8, 26, 0.2, 1.1, { s0: 0.7, s1: 0.75, proj: { speed: 30, count: 1, kind: 'arrow' }, lunge: 0, sfx: 'arrow' }),
  soldierRifle: N('shoot', 1.2, 30, 0.2, 1.3, { s0: 0.75, s1: 0.8, proj: { speed: 60, count: 1, kind: 'bullet' }, lunge: 0, sfx: 'clang' }),
  soldierCast: N('cast', 0.9, 18, 0.3, 1.1, { s0: 0.65, s1: 0.7, proj: { speed: 18, count: 1, kind: 'lightOrb' }, lunge: 0, sfx: 'still' }),
  bite: N('pounce', 1.0, 2.8, 1.2, 0.7, { s0: 0.45, s1: 0.65, knock: 3, lunge: 2.4 }),
  officerCombo: [N('slash', 1.0, 3.2, 2.0, 0.45, { s0: 0.4, s1: 0.6 }), N('slashR', 1.0, 3.2, 2.0, 0.42), N('overhead', 1.6, 3.6, 1.4, 0.65, { knock: 8, sfx: 'heavy' })],
  officerSpecial: N('slam', 2.0, 6, 6.3, 1.1, { s0: 0.6, s1: 0.75, aoe: 6, knock: 10, launch: 6, fx: 'quake', sfx: 'boom', telegraph: 1 }),
};
