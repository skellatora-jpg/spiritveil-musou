// CAMPAIGN MISSIONS — adapted from the three Spiritveil volumes.
// Each mission is pure data: map (biome, paths, bases, walls, setpieces), roster, and a script of
// triggers -> actions run by src/game/objectives.js.
//  Triggers: start, time, kos, signal, all, any, after(+wait), reach[x,z,r], tagDead, tagCount[tag,op,n], civArrived{tag,n,at},
//            bossHp[id,pct], basesOwned, baseOwner[id,faction], unitHp[tag,pct], playerHp
//  Actions:  say[charOrName,text,mood], objective{id,text,main,target,prog}, complete, fail, spawnOfficer{}, spawnTroops{},
//            spawnBoss{}, openGate, closeGate, setBase[id,owner], basePush[id,x,z], banner[t,s], hint, timer{t,label,fail},
//            still, env, music, joinParty, cutscene, signal, heal, killTag, retreatTag, victory, defeat
// Signals fired by the engine: officerDefeated:<id>, bossDefeated:<id>, bossRetreat:<id>, baseCaptured:<id>,
//            baseOwner:<id>:<faction>, gateOpened:<id>, died:<tag>, civLost, event:<eventId>, objectiveDone:<id>, timer:<id>
export const MISSIONS = [];
const add = (m) => { MISSIONS.push(m); return m; };

// =====================================================================================================
// VOLUME I — PETALS AT THE BROKEN GATE
// =====================================================================================================
add({
  id: 'm1', vol: 1, num: 1, title: 'White Splinter', chapter: 'Vol. I · Ch. 1–2', biome: 'thornward', size: 380,
  art: 'assets/art/cover_vol1.jpg', intro: 'c_m1_intro', outro: 'c_m1_outro',
  desc: 'A Veilstorm curdles over the Thornward March. Ring the Bell of Sere, evacuate the lower town, and cut out the heart of the White Splinter.',
  party: { required: ['kaede'], max: 1 }, unlocks: ['rovan'], recLv: 1,
  start: [8, 84], startFace: Math.PI, defaultTroops: { veil: ['revenant', 'revenant', 'revenantArcher', 'revenantHound'] },
  paths: [[[0, 120], [0, 60], [0, -20], [0, -120]], [[0, 40], [70, 30], [120, -20]], [[0, 30], [-80, 20], [-130, -40]], [[0, -20], [60, -70], [90, -120]]],
  walls: [ // Bellfort Sere curtain wall with the south gate
    { id: 'wallW', x: -28, z: 72, w: 36, d: 3, h: 9, col: '#5a5560' }, { id: 'wallE', x: 28, z: 72, w: 36, d: 3, h: 9, col: '#5a5560' },
    { id: 'southGate', name: 'Sere South Gate', x: 0, z: 72, w: 20, d: 3, h: 8, gate: true, open: false },
    { id: 'wallSW', x: -46, z: 98, w: 3, d: 52, h: 9, col: '#5a5560' }, { id: 'wallSE', x: 46, z: 98, w: 3, d: 52, h: 9, col: '#5a5560' },
  ],
  setpieces: [{ type: 'bell', x: -22, z: 112 }, { type: 'tower', x: 30, z: 118, s: 1 }, { type: 'tower', x: -42, z: 74, s: 0.6 }, { type: 'tower', x: 42, z: 74, s: 0.6 }],
  bases: [
    { id: 'keep', name: 'Bellfort Keep', x: 0, z: 100, owner: 'compact', max: 6 },
    { id: 'lowerTown', name: 'Lower Sere', x: 0, z: 35, owner: 'compact', max: 6 },
    { id: 'graveE', name: 'Eastern Grave-hills', x: 95, z: -25, owner: 'veil', max: 10, rate: 8, troops: ['revenant', 'revenant', 'revenantHound', 'revenantArcher'] },
    { id: 'graveW', name: 'Western Grave-hills', x: -100, z: -15, owner: 'veil', max: 10, rate: 8, troops: ['revenant', 'revenant', 'revenantHound', 'revenantArcher'] },
    { id: 'blackbriar', name: 'Blackbriar Ruin', x: 65, z: -95, owner: 'veil', max: 10, rate: 9, troops: ['revenant', 'revenantArcher', 'revenant'] },
    { id: 'pilgrim', name: 'Pilgrim Waystone', x: -55, z: -95, owner: 'neutral' },
  ],
  arenas: [{ x: 0, z: -110, r: 24 }],
  escortGoal: [0, 100, 16],
  script: [
    { id: 'open', when: { start: true }, do: [
      { banner: ['WHITE SPLINTER', 'Bellfort Sere · Thornward March'] },
      { say: ['Gerrick', "It's coming in fast, Ward-Guard. The crows have stopped flying.", 'worried'] },
      { say: ['kaede', 'Get the bells ringing. I want the lower town evacuated to the keep. Now.', 'calm'] },
      { objective: { id: 'bell', text: 'Ring the Bell of Sere', main: true, target: [-22, 112] } },
      { spawnOfficer: { id: 'gerrick', x: -14, z: 108, faction: 'compact', troops: 0, post: [-14, 108], announce: false } },
      { hint: 'Move: WASD / stick · Attack: J / LMB · Charge: K / RMB · Dodge: Space · Guard: Shift · Musou: L · Art: E' } ] },
    { id: 'bell', when: { reach: [-22, 112, 9] }, do: [
      { complete: 'bell' }, { banner: ['THE BELL OF SERE', 'Its toll shivers the stones'] }, { signal: 'bellRung' },
      { say: ['kaede', 'The rain is clicking. That isn\'t rain. Those are splinters.', 'tense'] },
      { openGate: 'southGate' },
      { say: ['Halen', 'Militia, form on the Bloomblade! Get the families moving!', 'shout'] },
      { spawnOfficer: { id: 'halen', x: 6, z: 40, faction: 'compact', troops: 8, troop: 'compactMilitia', post: [0, 40], announce: false } },
      { objective: { id: 'evac', text: 'Evacuate the lower town to the keep', main: true, target: 'refugees', prog: 'arrived:refugees:18' } },
      { spawnTroops: { troop: 'refugee', n: 6, x: 70, z: 28, faction: 'compact', tag: 'refugees', route: [[40, 38], [0, 45], [0, 78], [0, 100]] } },
      { spawnTroops: { troop: 'refugee', n: 6, x: -78, z: 18, faction: 'compact', tag: 'refugees', route: [[-40, 28], [0, 45], [0, 78], [0, 100]] } },
      { spawnTroops: { troop: 'refugee', n: 6, x: 8, z: -18, faction: 'compact', tag: 'refugees', route: [[0, 10], [0, 45], [0, 78], [0, 100]] } },
      { spawnTroops: { troop: ['revenant', 'revenantHound'], n: 12, x: 70, z: 0, faction: 'veil', goal: [70, 28] } },
      { spawnTroops: { troop: ['revenant', 'revenantHound'], n: 12, x: -78, z: -10, faction: 'veil', goal: [-78, 18] } },
      { spawnTroops: { troop: ['revenant', 'revenantArcher'], n: 10, x: 8, z: -45, faction: 'veil', goal: [8, -18] } },
      { music: { bpm: 140 } } ] },
    { id: 'hint2', when: { after: 'bell', wait: 12 }, do: [{ hint: 'Refugees only move when you are near (26m). Stay with them and keep them safe!' }] },
    { id: 'off1', when: { after: 'bell', wait: 40 }, do: [
      { spawnOfficer: { id: 'hollowCaptain', x: 95, z: -10, troops: 10, tag: 'hc1', goal: [40, 30] } },
      { say: ['kaede', 'A Hollow Bell-knight. Blackbriar\'s dead don\'t stay buried.', 'tense'] },
      { objective: { id: 'hc1', text: 'Defeat the Hollow Bell-knight', target: 'hc1' } } ] },
    { id: 'off1d', when: { signal: 'officerDefeated:hollowCaptain' }, do: [{ complete: 'hc1' }] },
    { id: 'capHint', when: { after: 'bell', wait: 70 }, do: [{ hint: 'Defeat a Base Captain inside an enemy base to capture it and stop its reinforcements.' },
      { objective: { id: 'graves', text: 'Optional: Capture both Grave-hill camps', target: 'base:graveE' } }] },
    { id: 'gravesDone', when: { all: ['baseOwner:graveE:compact', 'baseOwner:graveW:compact'] }, do: [{ complete: 'graves' }, { say: ['kaede', 'The hills are quiet. For now.', 'calm'] }] },
    { id: 'evacDone', when: { civArrived: { tag: 'refugees', n: 12, at: [0, 100, 18] } }, do: [
      { complete: 'evac' }, { say: ['Gerrick', 'They\'re inside! The keep is full of screaming people and they\'re alive!', 'relieved'] },
      { say: ['kaede', 'Then I\'m going to the heart of it. Keep the gate.', 'calm'] },
      { objective: { id: 'heart', text: 'Reach the heart of the Veilstorm', main: true, target: [0, -105] } }, { env: { veil: '#ffffff' } } ] },
    { id: 'evacFail', when: { civLost: 7 }, do: [{ defeat: 'Too many of Sere\'s families were lost to the storm.' }] },
    { id: 'heart', when: { after: 'evacDone', reach: [0, -100, 30] }, do: [
      { complete: 'heart' }, { say: ['kaede', 'There. The splinter is wearing a shape. Something with teeth.', 'tense'] },
      { spawnBoss: { id: 'revenantAlpha', x: 0, z: -120, troops: [{ troop: 'revenantHound', n: 6, x: 0, z: -112, faction: 'veil' }] } },
      { objective: { id: 'alpha', text: 'Defeat the Revenant Alpha', main: true, target: 'boss:revenantAlpha' } } ] },
    { id: 'alphaHalf', when: { bossHp: ['revenantAlpha', 0.5] }, do: [{ say: ['kaede', 'Petal Oath, wake up. Cut the binding.', 'battle'] }] },
    { id: 'win', when: { signal: 'bossDefeated:revenantAlpha' }, do: [{ complete: 'alpha' }, { say: ['kaede', 'The storm\'s breaking. And something just fell out of the sky.', 'calm'] }, { victory: 'The White Splinter is broken' }], delay: 2.5 },
  ],
});
