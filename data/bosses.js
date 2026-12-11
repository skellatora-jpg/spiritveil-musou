// BOSSES — every antagonist from the novel gets a multi-phase encounter.
// Pattern primitives (implemented in src/game/boss.js):
//  combo{hits,dmg,range}  dash{dmg,dist,width}  slam{dmg,radius,delay}  circles{n,radius,dmg,delay,spread,col,fx}
//  line{dmg,len,width,delay,fx}  fan{n,spread,speed,kind,dmg}  summon{troop,n}  still{radius,dur}  teleport{}
//  beam{dmg,len,width,dur,turn}  pull{radius,force,dur}  shield{until:'adds'|'crystals',n,troop}  echoes{n}
//  web{n,radius,dur}  ring{dmg,speed,maxR}  nova{dmg,radius,delay}
export const BOSSES = {
  revenantAlpha: {
    name: 'Revenant Alpha', title: 'Hound of the White Splinter', faction: 'veil', hp: 6000, atk: 16, def: 10, spd: 9.5, scale: 1.9,
    look: { kind: 'quad', body: '#6a7a8a', body2: '#3a4450', len: 1.5, legH: 0.55, ears: true, glow: 0.7, eyeCol: '#ffffff' }, portrait: null, voice: 'beast', music: { bpm: 140 },
    phases: [
      { at: 1.0, patterns: { combo: { w: 3, hits: 2, dmg: 1.0, range: 3.4, anim: 'pounce' }, dash: { w: 2, dmg: 1.4, dist: 18, width: 2.4 }, summon: { w: 1, troop: 'revenantHound', n: 4 } } },
      { at: 0.5, bark: 'The hound howls, and the white splinters answer.', patterns: { dash: { w: 3, dmg: 1.4, dist: 22, width: 2.6, chain: 2 }, circles: { w: 2, n: 5, radius: 2.6, dmg: 1.6, delay: 1.0, col: '#e8f4ff', fx: 'splinter' }, summon: { w: 1, troop: 'revenantHound', n: 6 } } },
    ],
  },
  valerius: {
    name: 'Captain Valerius', title: 'Vigilant Deacon of the Synod', faction: 'haven', hp: 11000, atk: 18, def: 18, spd: 6.4, scale: 1.25, guard: 0.35,
    look: { height: 1.9, girth: 1.3, skin: '#efd6c4', hairStyle: 'bald', outfit: '#e8e4da', outfit2: '#b04a2a', pauldrons: '#e8c35a', cloak: '#b04a2a', belt: '#e8c35a', boots: '#b8b0a0', weapon: { type: 'mace', color: '#e8c35a', glow: 0.7, len: 1.15 } },
    voice: 'valerius', music: { bpm: 128 },
    phases: [
      { at: 1.0, patterns: { combo: { w: 4, hits: 3, dmg: 1.0, range: 3.6 }, slam: { w: 2, dmg: 1.6, radius: 6, delay: 0.9 }, summon: { w: 1, troop: 'purgationInfantry', n: 6 } } },
      { at: 0.5, bark: 'Kill them! And kill the beast!', patterns: { combo: { w: 3, hits: 4, dmg: 1.1, range: 3.6 }, line: { w: 2, dmg: 1.6, len: 16, width: 2.5, delay: 0.8, fx: 'light' }, slam: { w: 2, dmg: 1.8, radius: 7.5, delay: 0.9 }, summon: { w: 1, troop: 'sunKnight', n: 2 } } },
    ],
  },
  saintElian: {
    name: 'Saint Elian', title: 'the Measured Hand', faction: 'haven', hp: 14000, atk: 18, def: 16, spd: 7.5, scale: 1.15, guard: 0.3, retreatAt: 0.5,
    look: { height: 1.82, hair: '#5a4030', hairStyle: 'short', skin: '#e9c9b0', outfit: '#f2efe6', outfit2: '#e8c35a', cloak: '#f6f3ea', cloakLen: 1.3, mask: '#d8dce4', boots: '#c9c2b0', belt: '#e8c35a', weapon: { type: 'staff', color: '#fff4c8', glow: 1.4, len: 1.1 } },
    voice: 'elias', music: { bpm: 120, root: 98 },
    phases: [
      { at: 1.0, patterns: { combo: { w: 3, hits: 3, dmg: 0.9, range: 4.2 }, still: { w: 2, radius: 7, dur: 6 }, fan: { w: 2, n: 5, spread: 0.6, speed: 40, kind: 'bullet', dmg: 0.8 }, teleport: { w: 1 } } },
      { at: 0.75, bark: 'Resistance will be met with terminal force.', patterns: { still: { w: 2, radius: 9, dur: 7 }, circles: { w: 3, n: 6, radius: 2.4, dmg: 1.4, delay: 1.1, col: '#fff4c8', fx: 'lightPillar' }, fan: { w: 2, n: 7, spread: 0.8, speed: 44, kind: 'bullet', dmg: 0.8 }, summon: { w: 1, troop: 'measuredRifle', n: 5 } } },
    ],
  },
  seraphTwin: {
    name: 'Seraphim Knight', title: 'Wing of the Archive', faction: 'haven', hp: 7000, atk: 17, def: 14, spd: 9, scale: 1.2, guard: 0.4,
    look: { height: 1.95, skin: '#efd6c4', hairStyle: 'short', hair: '#e8d8a8', outfit: '#ffffff', outfit2: '#cfe8ff', mask: '#e6eef8', wings: '#fff6d8', boots: '#d8dce4', belt: '#cfe8ff', weapon: { type: 'spear', color: '#fff6d8', glow: 1.2, len: 1.25 } },
    voice: 'seraph', music: { bpm: 136 },
    phases: [
      { at: 1.0, patterns: { dash: { w: 3, dmg: 1.3, dist: 20, width: 2.2 }, combo: { w: 2, hits: 3, dmg: 0.9, range: 4.4 }, line: { w: 2, dmg: 1.3, len: 18, width: 2.0, delay: 0.7, fx: 'light' } } },
      { at: 0.4, bark: 'Aureon is merciful. We are not.', patterns: { dash: { w: 3, dmg: 1.4, dist: 24, width: 2.4, chain: 3 }, circles: { w: 2, n: 4, radius: 3, dmg: 1.5, delay: 1.0, col: '#fff6d8', fx: 'lightPillar' } } },
    ],
  },
  nymra: {
    name: 'Queen Nymra Vesper', title: 'Trial of the Web-Court', faction: 'web', hp: 16000, atk: 18, def: 16, spd: 7.0, scale: 1.3,
    look: { height: 1.9, hair: '#d8d8e8', hairStyle: 'long', skin: '#d8c8d8', eyes: '#e6b8ff', eyeGlow: 1.5, outfit: '#2a1a3a', outfit2: '#8a6a2a', skirt: '#2a1a3a', skirtLen: 1.0, crown: '#c9a84a', belt: '#c9a84a', weapon: { type: 'orb', color: '#e6d8ff', glow: 1.5 } },
    portrait: 'assets/art/nymra.jpg', voice: 'nymra', music: { bpm: 112, root: 92, scale: [0, 1, 5, 7, 8] },
    phases: [
      { at: 1.0, patterns: { web: { w: 2, n: 4, radius: 3.5, dur: 8 }, fan: { w: 3, n: 8, spread: 1.4, speed: 20, kind: 'silk', dmg: 0.8 }, summon: { w: 2, troop: 'spiderling', n: 8 }, teleport: { w: 1 } } },
      { at: 0.66, bark: 'I see eight of you. Seven of you lose.', patterns: { echoes: { w: 2, n: 3 }, circles: { w: 3, n: 8, radius: 2.2, dmg: 1.3, delay: 1.2, col: '#e6b8ff', fx: 'silk' }, web: { w: 1, n: 6, radius: 3.5, dur: 8 } } },
      { at: 0.33, bark: 'Bloom, little blade. Bloom until there is nothing left to cut.', patterns: { pull: { w: 2, radius: 16, force: 9, dur: 2.2 }, nova: { w: 2, dmg: 2.0, radius: 8, delay: 1.4 }, fan: { w: 2, n: 16, spread: 6.28, speed: 18, kind: 'silk', dmg: 0.8 }, summon: { w: 1, troop: 'spiderling', n: 10 } } },
    ],
  },
  vilebloom: {
    name: 'Vilebloom', title: 'the Thorned Saint', faction: 'rot', hp: 28000, atk: 20, def: 16, spd: 3.0, scale: 3.4, rooted: true,
    look: { kind: 'plant', body: '#7a1a3a', body2: '#2a3a1a', petal: '#a0183a', maw: '#c4ff4a', glow: 0.35 },
    portrait: 'assets/art/vilebloom.jpg', voice: 'vilebloom', music: { bpm: 104, root: 82, scale: [0, 1, 3, 6, 7], lead: 'sawtooth' },
    phases: [
      { at: 1.0, patterns: { line: { w: 3, dmg: 1.4, len: 26, width: 2.6, delay: 0.9, fx: 'thorn', count: 3 }, circles: { w: 2, n: 6, radius: 2.8, dmg: 1.5, delay: 1.2, col: '#8aff5a', fx: 'root' }, summon: { w: 2, troop: 'bloomWight', n: 6 } } },
      { at: 0.66, bark: 'You came to cure me? I was the cure. Look how I bloomed.', patterns: { circles: { w: 3, n: 10, radius: 3, dmg: 1.6, delay: 1.1, col: '#8aff5a', fx: 'root' }, ring: { w: 2, dmg: 1.4, speed: 12, maxR: 30 }, summon: { w: 2, troop: 'bloomspawn', n: 8 }, shield: { w: 1, until: 'adds', n: 4, troop: 'thornCaster' } } },
      { at: 0.33, bark: 'Pain taught to grow roots never forgets the way home.', patterns: { still: { w: 1, radius: 12, dur: 6, kind: 'pollen' }, ring: { w: 2, dmg: 1.6, speed: 14, maxR: 34, count: 2 }, line: { w: 2, dmg: 1.6, len: 30, width: 3, delay: 0.8, fx: 'thorn', count: 5 }, circles: { w: 2, n: 14, radius: 2.6, dmg: 1.6, delay: 1.0, col: '#c4ff4a', fx: 'root' } } },
    ],
  },
  forgeWarden: {
    name: 'Engine Warden', title: 'Soul-Engine of Gravenchant', faction: 'haven', hp: 20000, atk: 18, def: 22, spd: 0, scale: 1.0, rooted: true,
    look: { kind: 'crystal', body: '#b87333', body2: '#ffb35a', glow: 0.9 }, voice: 'machine', music: { bpm: 120, root: 73, lead: 'square' },
    phases: [
      { at: 1.0, patterns: { beam: { w: 3, dmg: 0.5, len: 26, width: 2.2, dur: 4, turn: 0.9 }, circles: { w: 2, n: 8, radius: 2.6, dmg: 1.4, delay: 1.0, col: '#ffb35a', fx: 'steam' }, summon: { w: 1, troop: 'measuredRifle', n: 6 } } },
      { at: 0.5, bark: 'LOAD EXCEEDS DESIGN. COMPENSATING WITH VOICES.', patterns: { shield: { w: 2, until: 'crystals', n: 4 }, beam: { w: 3, dmg: 0.6, len: 30, width: 2.6, dur: 5, turn: 1.2, count: 2 }, ring: { w: 2, dmg: 1.2, speed: 11, maxR: 28 } } },
    ],
  },
  vornen: {
    name: 'Vornen Direfang', title: 'Who Sold the Highlands', faction: 'traitor', hp: 22000, atk: 21, def: 18, spd: 8.0, scale: 1.25, guard: 0.35,
    look: { height: 2.0, girth: 1.25, hair: '#3a1a10', hairStyle: 'wild', skin: '#d9b9a4', eyes: '#ff4a4a', eyeGlow: 1.2, outfit: '#3a2a22', outfit2: '#c9a84a', pauldrons: '#c9a84a', fur: '#5a3a2a', cloak: '#5a1a1a', belt: '#c9a84a', weapon: { type: 'greatsword', color: '#8a2a2a', glow: 0.6, len: 1.0 } },
    voice: 'vornen', music: { bpm: 144, root: 98 },
    phases: [
      { at: 1.0, patterns: { combo: { w: 4, hits: 4, dmg: 1.0, range: 4.4 }, dash: { w: 2, dmg: 1.5, dist: 18, width: 2.6 }, summon: { w: 1, troop: 'corruptWolf', n: 5 } } },
      { at: 0.5, bark: 'Our father sold the history. I only collected the interest.', patterns: { combo: { w: 3, hits: 5, dmg: 1.1, range: 4.6 }, dash: { w: 3, dmg: 1.6, dist: 22, width: 2.8, chain: 2 }, nova: { w: 2, dmg: 1.8, radius: 7, delay: 1.0 }, summon: { w: 1, troop: 'corruptWolf', n: 6 } } },
    ],
  },
  archiveAnchor: {
    name: 'Archive Anchor', title: 'Harvester of Communal Memory', faction: 'haven', hp: 24000, atk: 18, def: 20, spd: 0, scale: 1.2, rooted: true,
    look: { kind: 'crystal', body: '#eaf4ff', body2: '#ffe9a8', glow: 1.1 }, voice: 'archive', music: { bpm: 116, root: 110, scale: [0, 2, 4, 7, 9] },
    phases: [
      { at: 1.0, patterns: { beam: { w: 3, dmg: 0.5, len: 30, width: 2.4, dur: 4.5, turn: 0.8 }, circles: { w: 2, n: 8, radius: 2.8, dmg: 1.4, delay: 1.2, col: '#ffffff', fx: 'lightPillar' }, summon: { w: 1, troop: 'archiveWarden', n: 4 } } },
      { at: 0.6, bark: 'REMEMBERING IS A WOUND. WE ARE THE BANDAGE.', patterns: { shield: { w: 2, until: 'adds', n: 5, troop: 'archiveWarden' }, still: { w: 2, radius: 14, dur: 6 }, beam: { w: 2, dmg: 0.6, len: 34, width: 2.6, dur: 5, turn: 1.1, count: 3 } } },
      { at: 0.25, bark: 'STILLNESS. STILLNESS. STILLNESS.', patterns: { ring: { w: 3, dmg: 1.3, speed: 12, maxR: 34, count: 2 }, circles: { w: 2, n: 12, radius: 3, dmg: 1.5, delay: 1.0, col: '#ffffff', fx: 'lightPillar' }, pull: { w: 1, radius: 20, force: 8, dur: 2 } } },
    ],
  },
  zephyrion: {
    name: 'Zephyrion', title: 'the Unmoored', faction: 'unmoored', hp: 20000, atk: 20, def: 14, spd: 11, scale: 1.15,
    look: { height: 1.82, hair: '#f0f0ff', hairStyle: 'spiky', skin: '#f2e2da', eyes: '#8ac8ff', eyeGlow: 1.2, outfit: '#2a2a3a', outfit2: '#cfd8ff', cloak: '#e8ecff', cloakLen: 1.4, boots: '#1a1a2a', belt: '#8ac8ff', weapon: { type: 'sabre', color: '#dfe6ff', glow: 1.2, len: 1.05 } },
    portrait: 'assets/art/zephyrion.jpg', voice: 'zephyrion', music: { bpm: 150, root: 123, scale: [0, 2, 3, 7, 10] },
    phases: [
      { at: 1.0, patterns: { teleport: { w: 2 }, combo: { w: 3, hits: 4, dmg: 0.9, range: 3.8 }, echoes: { w: 2, n: 3 }, fan: { w: 1, n: 6, spread: 0.9, speed: 30, kind: 'windblade', dmg: 0.9 } } },
      { at: 0.5, bark: 'You want tomorrow? I sold it twice. The second buyer is very cross.', patterns: { echoes: { w: 3, n: 5 }, dash: { w: 2, dmg: 1.4, dist: 24, width: 2.2, chain: 3 }, teleport: { w: 2 }, nova: { w: 1, dmg: 1.8, radius: 8, delay: 1.1 } } },
    ],
  },
  lensPrime: {
    name: 'Earthfall Lens Anchor', title: 'Prime Harvester', faction: 'haven', hp: 36000, atk: 20, def: 22, spd: 0, scale: 1.6, rooted: true,
    look: { kind: 'crystal', body: '#dff0ff', body2: '#ffd75a', glow: 1.3 }, voice: 'archive', music: { bpm: 124, root: 104, scale: [0, 2, 4, 7, 9] },
    phases: [
      { at: 1.0, patterns: { beam: { w: 3, dmg: 0.55, len: 36, width: 2.8, dur: 5, turn: 0.9, count: 2 }, circles: { w: 2, n: 10, radius: 3, dmg: 1.5, delay: 1.1, col: '#ffffff', fx: 'lightPillar' }, summon: { w: 2, troop: 'seraphKnight', n: 2 } } },
      { at: 0.66, bark: 'EARTH SIGNAL ACQUIRED. HARVEST RADIUS EXPANDING.', patterns: { shield: { w: 2, until: 'crystals', n: 5 }, ring: { w: 2, dmg: 1.4, speed: 13, maxR: 40, count: 2 }, still: { w: 1, radius: 16, dur: 6 } } },
      { at: 0.33, bark: 'YOU CANNOT REFUSE WHAT YOU WILL NOT REMEMBER.', patterns: { beam: { w: 3, dmg: 0.65, len: 40, width: 3, dur: 6, turn: 1.3, count: 4 }, circles: { w: 2, n: 16, radius: 2.8, dmg: 1.6, delay: 1.0, col: '#ffe9a8', fx: 'lightPillar' }, pull: { w: 1, radius: 24, force: 10, dur: 2.4 } } },
    ],
  },
  paragon: {
    name: 'Sun-knight Paragon', title: 'Gatekeeper of the Sunspire', faction: 'haven', hp: 12000, atk: 19, def: 20, spd: 7, scale: 1.4, guard: 0.5,
    look: { height: 2.0, girth: 1.3, skin: '#efd6c4', hair: '#e8d8a8', hairStyle: 'short', outfit: '#f0e6c8', outfit2: '#e8c35a', pauldrons: '#e8c35a', cloak: '#fff4d0', halo: '#ffe9a8', belt: '#e8c35a', boots: '#d8d0b8', weapon: { type: 'greatsword', color: '#fff4c8', glow: 0.9 } },
    voice: 'seraph', music: { bpm: 132 },
    phases: [
      { at: 1.0, patterns: { combo: { w: 4, hits: 3, dmg: 1.1, range: 4.6 }, slam: { w: 2, dmg: 1.8, radius: 7, delay: 1.0 }, line: { w: 2, dmg: 1.5, len: 20, width: 2.6, delay: 0.8, fx: 'light' } } },
      { at: 0.5, bark: 'The sun does not negotiate.', patterns: { combo: { w: 3, hits: 4, dmg: 1.2, range: 4.6 }, circles: { w: 3, n: 8, radius: 2.8, dmg: 1.5, delay: 1.0, col: '#fff4c8', fx: 'lightPillar' }, summon: { w: 1, troop: 'sunKnight', n: 3 } } },
    ],
  },
  aureon: {
    name: 'Aureon', title: 'the Unblinking Saint', faction: 'haven', hp: 60000, atk: 22, def: 24, spd: 6.0, scale: 3.0, final: true,
    look: { height: 2.0, hair: '#f6f2ea', hairStyle: 'long', skin: '#f6eee6', eyes: '#ffffff', eyeGlow: 2.0, outfit: '#f8f6f0', outfit2: '#e8d6a8', skirt: '#f8f6f0', skirtLen: 1.15, cloak: '#fffaf0', cloakLen: 1.5,
      halo: '#ffe9a8', wings: '#fff6e0', belt: '#e8d6a8', boots: '#f0ead8', weapon: { type: 'staff', color: '#ffffff', glow: 2.0, len: 1.3 } },
    portrait: 'assets/art/aureon.jpg', voice: 'aureon', music: { bpm: 96, root: 110, scale: [0, 2, 4, 7, 11], lead: 'sine' },
    phases: [
      { at: 1.0, name: 'Wings of Unchanging Light', patterns: { beam: { w: 3, dmg: 0.6, len: 40, width: 3, dur: 5, turn: 0.8, count: 2 }, circles: { w: 3, n: 10, radius: 3, dmg: 1.5, delay: 1.1, col: '#ffffff', fx: 'lightPillar' }, fan: { w: 2, n: 12, spread: 2.0, speed: 26, kind: 'feather', dmg: 0.9 }, summon: { w: 1, troop: 'seraphKnight', n: 2 } } },
      { at: 0.66, name: 'The Great Stillness', bark: 'Be still. Grief is only a wound that refuses to close. I am the closing.', stillWorld: 0.75, patterns: { still: { w: 3, radius: 18, dur: 7 }, pull: { w: 2, radius: 26, force: 9, dur: 2.5 }, ring: { w: 2, dmg: 1.5, speed: 12, maxR: 40, count: 3 }, shield: { w: 1, until: 'adds', n: 6, troop: 'archiveWarden' } } },
      { at: 0.3, name: 'The Choir Below', bark: 'Why will you not be still? I gave you peace!', choir: true, stillWorld: 0.2, patterns: { beam: { w: 3, dmg: 0.7, len: 44, width: 3.4, dur: 6, turn: 1.4, count: 4 }, nova: { w: 2, dmg: 2.4, radius: 11, delay: 1.5 }, circles: { w: 3, n: 18, radius: 3, dmg: 1.6, delay: 1.0, col: '#ffe9a8', fx: 'lightPillar' }, fan: { w: 2, n: 24, spread: 6.28, speed: 22, kind: 'feather', dmg: 0.9 } } },
    ],
  },
};
