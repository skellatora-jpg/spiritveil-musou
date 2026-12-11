// Data-driven procedural character rigs + procedural animation.
// An appearance block from /data becomes a list of parts bound to bones; poses are computed per frame.
import { m4, m4compose, m4mul, hexToRgb, clamp, lerp } from './math.js';

const B = { root: 0, hips: 1, chest: 2, head: 3, armL: 4, armR: 5, legL: 6, legR: 7, hand: 8, tail: 9, legL2: 10, legR2: 11 };
export const BONES = B;

function P(bone, mesh, col, off = [0, 0, 0], rot = [0, 0, 0], scl = [1, 1, 1], opt = {}) {
  const local = m4compose(m4(), off[0], off[1], off[2], rot[0], rot[1], rot[2], scl[0], scl[1], scl[2]);
  return { bone, mesh, col: typeof col === 'string' ? hexToRgb(col) : col, local, emissive: opt.em || 0, detail: !!opt.detail, outline: opt.ol ?? 1, tag: opt.tag };
}

// ---------- Humanoid builder ----------
export function buildRig(a) {
  if (a.kind && a.kind !== 'humanoid') return buildBeast(a);
  const h = a.height || 1.75; const g = a.girth || 1; const sh = (a.shoulder || 1) * g;
  const leg = h * 0.47, torsoH = h * 0.3, headS = h * 0.17 * (a.headScale || 1);
  const skin = a.skin || '#f1d2bd', hair = a.hair || '#2a1d24', o1 = a.outfit || '#444', o2 = a.outfit2 || '#777', acc = a.accent || '#ff7eb6';
  const parts = [];
  // legs
  const legW = 0.14 * g, armW = 0.095 * g;
  for (const [bn, side] of [[B.legL, -1], [B.legR, 1]]) {
    parts.push(P(bn, 'limb', a.legs || o1, [0, 0, 0], [0, 0, 0], [legW * 1.9, leg * 0.98, legW * 1.9]));
    parts.push(P(bn, 'cube', a.boots || '#2b2228', [0, -leg * 0.93, 0.05], [0, 0, 0], [legW * 2, 0.14, 0.32], { detail: true }));
  }
  // hips/skirt/coat tail
  parts.push(P(B.hips, 'cube', o1, [0, 0.02, 0], [0, 0, 0], [0.34 * sh, 0.18, 0.22 * g]));
  if (a.skirt) parts.push(P(B.hips, 'skirt', a.skirt === true ? o2 : a.skirt, [0, 0.12, 0], [0, 0, 0], [0.62 * g, a.skirtLen || 0.5, 0.5 * g]));
  // torso
  parts.push(P(B.chest, 'torso', o1, [0, 0, 0], [0, 0, 0], [0.62 * sh, torsoH, 0.42 * g]));
  parts.push(P(B.chest, 'cube', o2, [0, torsoH * 0.55, 0.11 * g], [0, 0, 0], [0.42 * sh, torsoH * 0.6, 0.06], { detail: true })); // chest plate / tunic
  if (a.belt !== false) parts.push(P(B.chest, 'cube', a.belt || acc, [0, 0.03, 0], [0, 0, 0], [0.5 * sh, 0.07, 0.36 * g], { detail: true }));
  if (a.pauldrons) for (const s of [-1, 1]) parts.push(P(B.chest, 'ball', a.pauldrons, [s * 0.3 * sh, torsoH * 0.95, 0], [0, 0, s * 0.3], [0.26 * g, 0.18, 0.28 * g]));
  if (a.fur) parts.push(P(B.chest, 'torso', a.fur, [0, torsoH * 0.82, 0], [0, 0, 0], [0.75 * sh, 0.18, 0.52 * g], { detail: true }));
  if (a.cloak) parts.push(P(B.chest, 'skirt', a.cloak, [0, torsoH * 0.98, -0.12 * g], [0.08, 0, 0], [0.7 * sh, (a.cloakLen || 1.0) * h * 0.5, 0.35 * g], { tag: 'cloak' }));
  // arms
  for (const [bn, side] of [[B.armL, -1], [B.armR, 1]]) {
    parts.push(P(bn, 'limb', a.sleeves || o1, [0, 0, 0], [0, 0, 0], [armW * 1.9, h * 0.36, armW * 1.9]));
    parts.push(P(bn, 'ball', a.gloves || skin, [0, -h * 0.37, 0], [0, 0, 0], [armW * 1.6, armW * 1.6, armW * 1.6], { detail: true }));
    if (a.ribbons) parts.push(P(bn, 'cube', a.ribbons, [0, -h * 0.28, 0], [0, 0, 0], [armW * 2.1, 0.04, armW * 2.1], { em: 0.35, detail: true }));
  }
  // neck/head
  parts.push(P(B.head, 'cylinder', skin, [0, -0.06, 0], [0, 0, 0], [0.11, 0.1, 0.11], { detail: true }));
  parts.push(P(B.head, 'head', skin, [0, headS * 0.55, 0], [0, 0, 0], [headS * 1.0, headS * 1.12, headS * 1.0]));
  // anime eyes (dark slabs) with iris colour
  const eye = a.eyes || '#3a2a4a';
  for (const s of [-1, 1]) parts.push(P(B.head, 'cube', eye, [s * headS * 0.2, headS * 0.52, headS * 0.47], [0, 0, 0], [headS * 0.13, headS * 0.2, 0.02], { em: a.eyeGlow || 0, ol: 0, detail: true }));
  addHair(parts, a, headS, hair, acc);
  if (a.beard) parts.push(P(B.head, 'cone', a.beard, [0, headS * 0.32, headS * 0.28], [Math.PI - 0.25, 0, 0], [headS * 0.85, headS * 1.1, headS * 0.6]));
  if (a.mask) parts.push(P(B.head, 'cube', a.mask, [0, headS * 0.55, headS * 0.45], [0, 0, 0], [headS * 0.95, headS * 0.9, 0.06], { em: 0.25 }));
  if (a.hat) { // wide witch hat
    parts.push(P(B.head, 'disk', a.hat, [0, headS * 1.05, 0], [-0.08, 0, 0], [headS * 3.2, 1, headS * 3.2]));
    parts.push(P(B.head, 'coneS', a.hat, [0, headS * 1.05, -0.02], [-0.35, 0, 0], [headS * 1.3, headS * 1.9, headS * 1.3]));
  }
  if (a.antlers) for (const s of [-1, 1]) {
    parts.push(P(B.head, 'cone', a.antlers, [s * headS * 0.35, headS * 1.0, 0], [0, 0, s * -0.5], [0.06, headS * 1.5, 0.06], { em: 0.3 }));
    parts.push(P(B.head, 'cone', a.antlers, [s * headS * 0.62, headS * 1.35, 0], [0, 0, s * -1.1], [0.04, headS * 0.8, 0.04], { em: 0.3, detail: true }));
    parts.push(P(B.head, 'cone', a.antlers, [s * headS * 0.4, headS * 1.5, 0.04], [0.3, 0, s * 0.2], [0.04, headS * 0.7, 0.04], { em: 0.3, detail: true }));
  }
  if (a.crown) parts.push(P(B.head, 'cylinder', a.crown, [0, headS * 1.05, 0], [0, 0, 0], [headS * 1.05, headS * 0.3, headS * 1.05], { em: 0.5 }));
  if (a.halo) parts.push(P(B.head, 'ring', a.halo, [0, headS * 1.5, -0.1], [0.3, 0, 0], [headS * 2.4, headS * 2.4, headS * 2.4], { em: 1.4, ol: 0 }));
  if (a.ears) for (const s of [-1, 1]) parts.push(P(B.head, 'cone', skin, [s * headS * 0.55, headS * 0.62, 0], [0, 0, s * -1.25], [0.12, headS * (a.ears === 'goblin' ? 1.1 : 0.55), 0.06]));
  if (a.wings) for (const s of [-1, 1]) parts.push(P(B.chest, 'wing', a.wings, [s * 0.15, torsoH * 0.8, -0.2], [0, s > 0 ? 0.35 : Math.PI - 0.35, 0], [h * 0.75, h * 0.75, 1], { em: 1.0, ol: 0, tag: 'wing' }));
  if (a.tail) parts.push(P(B.hips, 'cone', a.tail, [0, 0, -0.2], [-1.9, 0, 0], [0.24, h * 0.5, 0.18]));
  if (a.pack) parts.push(P(B.chest, 'cube', a.pack, [0, torsoH * 0.5, -0.28 * g], [0, 0, 0], [0.36, 0.38, 0.2], { detail: true }));
  if (a.lantern) parts.push(P(B.armL, 'ball', a.lantern, [0, -h * 0.5, 0.05], [0, 0, 0], [0.2, 0.26, 0.2], { em: 1.6, tag: 'lantern' }));
  // weapon on hand bone
  addWeapon(parts, a.weapon || { type: 'none' }, h);
  const hold = { sabre: 0.3, sword: 0.3, greatsword: 0.6, hammer: 0.6, mace: 0.5, spear: 0.3, staff: 0.3, claws: 0.3 }[a.weapon?.type] || 0;
  if (a.offhand) addWeapon(parts, { ...a.offhand, left: true }, h);
  return { kind: 'humanoid', parts, h, leg, torsoH, headS, sh, scale: a.scale || 1, a, hold };
}

function addHair(parts, a, hs, hair, acc) {
  const st = a.hairStyle || 'short';
  if (st === 'bald') return;
  parts.push(P(B.head, 'head', hair, [0, hs * 0.72, -hs * 0.06], [0, 0, 0], [hs * 1.08, hs * 0.95, hs * 1.1])); // cap
  parts.push(P(B.head, 'cube', hair, [0, hs * 0.88, hs * 0.42], [0.35, 0, 0], [hs * 0.95, hs * 0.25, 0.12])); // fringe
  if (st === 'braid') {
    for (let i = 0; i < 4; i++) parts.push(P(B.head, 'ball', hair, [0, hs * (0.3 - i * 0.45), -hs * (0.55 + i * 0.05)], [0, 0, 0], [hs * 0.42, hs * 0.5, hs * 0.42], { detail: i > 1 }));
    parts.push(P(B.head, 'cube', acc, [0, hs * 0.5, -hs * 0.55], [0.3, 0, 0], [hs * 0.6, hs * 0.18, 0.1], { em: 0.6 })); // ribbon
  } else if (st === 'long') {
    parts.push(P(B.head, 'cube', hair, [0, hs * 0.0, -hs * 0.42], [0.08, 0, 0], [hs * 1.1, hs * 2.4, hs * 0.35]));
    for (const s of [-1, 1]) parts.push(P(B.head, 'cube', hair, [s * hs * 0.48, hs * 0.25, hs * 0.1], [0, 0, 0], [hs * 0.18, hs * 1.3, hs * 0.5], { detail: true }));
  } else if (st === 'wild') {
    parts.push(P(B.head, 'cube', hair, [0, -hs * 0.2, -hs * 0.4], [0.15, 0, 0], [hs * 1.4, hs * 2.6, hs * 0.45]));
    for (let i = 0; i < 6; i++) { const ang = (i / 6) * Math.PI * 2; parts.push(P(B.head, 'cone', hair, [Math.cos(ang) * hs * 0.5, hs * 0.6, Math.sin(ang) * hs * 0.4 - hs * 0.15], [Math.sin(ang) * 1.3, 0, -Math.cos(ang) * 1.3], [hs * 0.32, hs * 0.8, hs * 0.32], { detail: true })); }
  } else if (st === 'spiky') {
    for (let i = 0; i < 7; i++) { const ang = (i / 7) * Math.PI * 2; parts.push(P(B.head, 'cone', hair, [Math.cos(ang) * hs * 0.35, hs * 0.95, Math.sin(ang) * hs * 0.35 - 0.05], [Math.sin(ang) * 0.9 - 0.4, 0, -Math.cos(ang) * 0.9], [hs * 0.35, hs * 0.85, hs * 0.35], { detail: i > 3 })); }
  } else if (st === 'hood') {
    parts.push(P(B.head, 'coneS', a.hood || hair, [0, hs * 0.3, -hs * 0.1], [-0.25, 0, 0], [hs * 1.35, hs * 1.6, hs * 1.4]));
  }
}

function addWeapon(parts0, w, h) {
  const parts = [];
  const bn = w.left ? B.armL : B.armR; const hy = -h * 0.38; const c = w.color || '#c9ccd8'; const em = w.glow || 0;
  const L = (w.len || 1) * h;
  switch (w.type) {
    case 'sabre': parts.push(P(bn, 'cube', '#2a2028', [0, hy, 0], [Math.PI / 2, 0, 0], [0.06, 0.24, 0.06]));
      parts.push(P(bn, 'cube', w.guard || '#d8b46a', [0, hy, 0.12], [0, 0, 0], [0.22, 0.04, 0.05], { detail: true }));
      parts.push(P(bn, 'sabre', c, [0, hy, 0.12], [Math.PI / 2, 0, 0], [1, L * 0.62, 1], { em, tag: 'blade' })); break;
    case 'greatsword': parts.push(P(bn, 'cube', '#1b1a20', [0, hy, 0], [Math.PI / 2, 0, 0], [0.08, 0.4, 0.08]));
      parts.push(P(bn, 'cube', '#3a3a48', [0, hy, 0.18], [0, 0, 0], [0.36, 0.08, 0.08]));
      parts.push(P(bn, 'great', c, [0, hy, 0.2], [Math.PI / 2, 0, 0], [1.4, L * 0.95, 1.4], { em, tag: 'blade' })); break;
    case 'spear': case 'staff': parts.push(P(bn, 'cylinder', w.shaft || '#7a5a3a', [0, hy, -L * 0.3], [Math.PI / 2, 0, 0], [0.06, L * 1.25, 0.06]));
      if (w.type === 'spear') parts.push(P(bn, 'blade', c, [0, hy, L * 0.95], [Math.PI / 2, 0, 0], [1.2, L * 0.32, 1.2], { em, tag: 'blade' }));
      else parts.push(P(bn, 'crystal', c, [0, hy, L * 0.98], [0, 0, 0], [0.14, 0.14, 0.14], { em: em || 1.2, tag: 'blade' })); break;
    case 'bow': parts.push(P(bn, 'ring', c, [0, hy, 0.05], [0, Math.PI / 2, Math.PI / 2], [0.12, L * 0.72, L * 0.72], { em })); break;
    case 'hammer': parts.push(P(bn, 'cylinder', '#5a4030', [0, hy, 0.25], [Math.PI / 2, 0, 0], [0.07, L * 0.6, 0.07]));
      parts.push(P(bn, 'cube', c, [0, hy, L * 0.58 + 0.25], [0, 0, 0], [0.42, 0.28, 0.3], { em, tag: 'blade' })); break;
    case 'mace': parts.push(P(bn, 'cylinder', '#4a3a2a', [0, hy, 0.15], [Math.PI / 2, 0, 0], [0.06, L * 0.45, 0.06]));
      parts.push(P(bn, 'ball', c, [0, hy, L * 0.45 + 0.15], [0, 0, 0], [0.26, 0.26, 0.26], { em, tag: 'blade' })); break;
    case 'sword': parts.push(P(bn, 'blade', c, [0, hy, 0.1], [Math.PI / 2, 0, 0], [1, L * 0.45, 1], { em, tag: 'blade' })); break;
    case 'crossbow': parts.push(P(bn, 'cube', '#4a3428', [0, hy, 0.2], [0, 0, 0], [0.08, 0.08, 0.45]));
      parts.push(P(bn, 'cube', c, [0, hy, 0.38], [0, 0, 0], [0.55, 0.04, 0.05])); break;
    case 'bomb': parts.push(P(bn, 'ball', c, [0, hy, 0.05], [0, 0, 0], [0.24, 0.24, 0.24], { em: 0.4 })); break;
    case 'claws': for (const s of [-1, 0, 1]) parts.push(P(bn, 'cone', c, [s * 0.05, hy - 0.05, 0.15], [Math.PI / 2, 0, 0], [0.04, 0.35, 0.04], { em })); break;
    case 'orb': parts.push(P(bn, 'ball', c, [0, hy, 0.15], [0, 0, 0], [0.26, 0.26, 0.26], { em: em || 1.0, tag: 'blade' })); break;
    case 'pot': parts.push(P(bn, 'cylinder', c, [0, hy - 0.1, 0.1], [0, 0, 0], [0.4, 0.3, 0.4])); break;
    case 'rifle': parts.push(P(bn, 'cube', c, [0, hy, 0.35], [0, 0, 0], [0.06, 0.08, 0.9])); break;
    default: break;
  }
  // weapon parts pivot about the grip each frame (rest vs. attack orientation, see drawRig)
  const G = { sabre: [0.5, 1.4], sword: [0.5, 1.4], greatsword: [0.7, 1.35], hammer: [0.7, 1.35], mace: [0.6, 1.35], spear: [-1.15, 1.5], staff: [-1.15, 1.45], claws: [0.4, 0.5] }[w.type] || [0, 0];
  for (const p of parts) { p.wep = true; p.hy = hy; p.grip = G; parts0.push(p); }
}

// ---------- Beasts / monsters ----------
function buildBeast(a) {
  const parts = []; const c = a.body || '#555', c2 = a.body2 || '#333', em = a.glow || 0; const s = 1;
  if (a.kind === 'quad') { // hound / wolf / elk / croc
    const L = a.len || 1.4, H = a.legH || 0.55;
    parts.push(P(B.chest, 'ball', c, [0, 0, 0], [0, 0, 0], [0.55 * (a.girth || 1), 0.5 * (a.girth || 1), L], { em }));
    parts.push(P(B.head, 'ball', c, [0, 0.05, 0.25], [0, 0, 0], [0.42, 0.38, a.snout || 0.6], { em }));
    parts.push(P(B.head, 'cube', a.eyeCol || '#ffef9a', [0, 0.14, 0.45], [0, 0, 0], [0.3, 0.05, 0.05], { em: 2, ol: 0 }));
    if (a.ears) for (const sd of [-1, 1]) parts.push(P(B.head, 'cone', c2, [sd * 0.14, 0.22, 0.1], [0, 0, sd * -0.3], [0.12, 0.28, 0.1]));
    if (a.antlers) for (const sd of [-1, 1]) { parts.push(P(B.head, 'cone', a.antlers, [sd * 0.15, 0.25, 0.05], [-0.3, 0, sd * -0.6], [0.07, 1.1, 0.07], { em: 1.2 })); parts.push(P(B.head, 'cone', a.antlers, [sd * 0.45, 0.75, 0], [0.2, 0, sd * -1.3], [0.05, 0.6, 0.05], { em: 1.2 })); }
    for (const [bn, x, z] of [[B.legL, -0.22, L * 0.32], [B.legR, 0.22, L * 0.32], [B.legL2, -0.22, -L * 0.32], [B.legR2, 0.22, -L * 0.32]])
      parts.push(P(bn, 'limb', c2, [0, 0, 0], [0, 0, 0], [0.18, H, 0.18]));
    parts.push(P(B.tail, 'cone', c2, [0, 0, 0], [-1.9, 0, 0], [0.16, a.tailLen || 0.7, 0.16]));
    return { kind: 'quad', parts, h: H + 0.6, leg: H, L, scale: a.scale || 1, a };
  }
  if (a.kind === 'slime') {
    parts.push(P(B.chest, 'ball', c, [0, 0.5, 0], [0, 0, 0], [1.1, 0.95, 1.1], { em: em || 0.25 }));
    parts.push(P(B.chest, 'ball', c2, [0, 0.45, 0], [0, 0, 0], [0.55, 0.5, 0.55], { em: 0.8 }));
    for (const sd of [-1, 1]) parts.push(P(B.head, 'ball', '#10101a', [sd * 0.18, 0.72, 0.44], [0, 0, 0], [0.12, 0.18, 0.06], { ol: 0 }));
    if (a.crown) parts.push(P(B.head, 'cylinder', a.crown, [0, 1.0, 0], [0, 0, 0], [0.5, 0.22, 0.5], { em: 0.8 }));
    return { kind: 'slime', parts, h: 1.1, leg: 0, scale: a.scale || 1, a };
  }
  if (a.kind === 'plant') { // bloom-wight / Vilebloom bulb
    parts.push(P(B.chest, 'cylinder', c2, [0, 0, 0], [0, 0, 0], [0.35, 1.3, 0.35]));
    parts.push(P(B.head, 'ball', c, [0, 0.2, 0], [0, 0, 0], [1.1, 0.9, 1.1], { em }));
    for (let i = 0; i < 6; i++) { const an = (i / 6) * Math.PI * 2; parts.push(P(B.head, 'ball', a.petal || '#b0204a', [Math.cos(an) * 0.6, 0.15, Math.sin(an) * 0.6], [0, -an, 0.6], [0.6, 0.12, 0.9], { em: 0.2 })); }
    parts.push(P(B.head, 'ball', a.maw || '#c4ff4a', [0, 0.25, 0.5], [0, 0, 0], [0.5, 0.35, 0.2], { em: 1.5, ol: 0 }));
    for (const [bn, sd] of [[B.armL, -1], [B.armR, 1]]) parts.push(P(bn, 'limb', c2, [0, 0, 0], [0, 0, 0], [0.16, 1.4, 0.16]));
    return { kind: 'plant', parts, h: 1.8, leg: 0, scale: a.scale || 1, a };
  }
  if (a.kind === 'spider') {
    parts.push(P(B.chest, 'ball', c, [0, 0, -0.4], [0, 0, 0], [1.1, 0.8, 1.3], { em }));
    parts.push(P(B.head, 'ball', c2, [0, 0.05, 0.35], [0, 0, 0], [0.6, 0.5, 0.6]));
    for (let i = 0; i < 4; i++) parts.push(P(B.head, 'ball', a.eyeCol || '#e6b8ff', [(i % 2 ? 1 : -1) * (0.08 + (i > 1) * 0.12), 0.2 + (i > 1) * 0.06, 0.6], [0, 0, 0], [0.08, 0.08, 0.05], { em: 2, ol: 0 }));
    for (const [bn, sd] of [[B.legL, -1], [B.legR, 1], [B.legL2, -1], [B.legR2, 1]]) for (const k of [0, 1]) parts.push(P(bn, 'limb', c2, [0, 0, (k - 0.5) * 0.4], [0, 0, sd * 1.0], [0.08, 1.1, 0.08]));
    return { kind: 'spider', parts, h: 1, leg: 0.6, scale: a.scale || 1, a };
  }
  if (a.kind === 'crystal') { // Archive Anchor
    parts.push(P(B.chest, 'crystal', c, [0, 2.5, 0], [0, 0, 0], [1.6, 2.4, 1.6], { em: em || 0.8 }));
    for (let i = 0; i < 5; i++) { const an = (i / 5) * Math.PI * 2; parts.push(P(B.head, 'crystal', c2, [Math.cos(an) * 2.2, 1.2, Math.sin(an) * 2.2], [0.3, an, 0], [0.45, 0.9, 0.45], { em: 1.2 })); }
    parts.push(P(B.hips, 'ring', c2, [0, 0.4, 0], [0, 0, 0], [5, 5, 5], { em: 1.5, ol: 0 }));
    return { kind: 'crystal', parts, h: 5, leg: 0, scale: a.scale || 1, a };
  }
  return buildRig({ ...a, kind: 'humanoid' });
}

// ---------- Pose / animation ----------
const tmp = Array.from({ length: 12 }, () => m4());
const L = m4(), W = m4(), GR = m4(), GT = m4(), GT2 = m4();

// Attack animation library: returns arm/chest rotations for a phase p in [0,1] where strike happens around s0..s1
function attackPose(type, p, s0, s1, pose) {
  const wind = clamp(p / Math.max(s0, 0.01), 0, 1), swing = clamp((p - s0) / Math.max(s1 - s0, 0.01), 0, 1), rec = clamp((p - s1) / Math.max(1 - s1, 0.01), 0, 1);
  const e = (k) => lerp(k[0], lerp(k[1], k[2], swing), 1 - (swing <= 0 ? 1 - wind : 0)) ;
  switch (type) {
    case 'slash': { const a = lerp(lerp(-1.8, -1.6, wind), 1.6, swing * swing * (3 - 2 * swing)); pose.armR = [-1.45, a * (1 - rec * 0.6), 0.2]; pose.twist = -a * 0.35 * (1 - rec); pose.lean = 0.15; break; }
    case 'slashR': { const a = lerp(1.4, -1.7, swing); pose.armR = [-1.4, a * (1 - rec * 0.6), -0.2]; pose.twist = -a * 0.35 * (1 - rec); pose.lean = 0.15; break; }
    case 'thrust': { const k = swing > 0 ? 1 - rec : wind * -0.4; pose.armR = [-1.55, 0.1, 0]; pose.armRz = k; pose.lean = 0.3 * k; pose.reach = k * 0.45; break; }
    case 'overhead': { const a = lerp(lerp(-1.2, -3.0, wind), -0.6, swing); pose.armR = [a, 0, 0]; pose.armL = [a, 0, 0]; pose.lean = swing * 0.45 * (1 - rec); break; }
    case 'upper': { const a = lerp(lerp(-0.2, 0.3, wind), -2.9, swing); pose.armR = [a, 0.2, 0]; pose.lean = -0.2 * swing; pose.hop = swing * (1 - rec) * 0.5; break; }
    case 'spin': { pose.armR = [-1.5, 1.2, 0]; pose.armL = [-1.4, -1.2, 0]; pose.spin = (swing + rec) * Math.PI * 2; break; }
    case 'slam': { const a = lerp(lerp(-1.0, -3.0, wind), -0.3, swing); pose.armR = [a, 0, 0]; pose.armL = [a, 0, 0]; pose.hop = Math.sin(clamp(p / s1, 0, 1) * Math.PI) * 0.9 * (1 - rec); pose.lean = swing * 0.6 * (1 - rec); break; }
    case 'shoot': { pose.armL = [-1.55, 0.25, 0]; pose.armR = [-1.5, -0.45 + swing * 0.2, 0]; pose.twist = 0.5; break; }
    case 'cast': { const k = swing > 0 ? 1 - rec * 0.7 : wind; pose.armR = [-1.3 * k - 0.2, 0.3, 0]; pose.armL = [-1.3 * k - 0.2, -0.3, 0]; pose.lean = -0.1; break; }
    case 'raise': { pose.armR = [-2.9, 0, 0.2]; pose.armL = [-2.9, 0, -0.2]; pose.lean = -0.25; break; }
    case 'pounce': { pose.lean = 0.5 * (1 - rec); pose.hop = Math.sin(swing * Math.PI) * 0.8; break; }
    default: { pose.armR = [-1.2 * (1 - rec), 0, 0]; }
  }
}

export function computePose(u, t) {
  const pose = { hipY: 0, lean: 0, twist: 0, spin: 0, hop: 0, armL: [0.1, 0, -0.12], armR: [0.1, 0, 0.12], legL: 0, legR: 0, head: 0, reach: 0, armRz: 0, squash: 1, down: 0 };
  const st = u.anim; const sp = Math.min(u.speed2D || 0, 12);
  const ph = u.walkPh;
  if (st === 'run' || st === 'walk') {
    const k = clamp(sp / 7, 0.3, 1.2);
    pose.legL = Math.sin(ph) * 0.9 * k; pose.legR = -Math.sin(ph) * 0.9 * k;
    pose.armL = [-Math.sin(ph) * 0.8 * k, 0, -0.15]; pose.armR = [Math.sin(ph) * 0.8 * k - (u.holdForward || 0), 0, 0.15];
    pose.hipY = Math.abs(Math.cos(ph)) * 0.07 * k; pose.lean = 0.18 * k;
  } else {
    const br = Math.sin(t * 2.2 + u.id) * 0.02; pose.hipY = br; pose.armR = [0.15 - (u.holdForward || 0), 0, 0.18]; pose.armL = [0.15, 0, -0.18];
  }
  if (st === 'atk' && u.move) attackPose(u.move.anim || 'slash', u.atkP, u.move.s0 ?? 0.3, u.move.s1 ?? 0.55, pose);
  if (st === 'guard') { pose.armR = [-1.3, -0.8, 0]; pose.armL = [-1.3, 0.8, 0]; pose.lean = -0.05; pose.hipY = -0.08; }
  if (st === 'hit') { pose.lean = -0.4; pose.armL = [0.6, 0, -0.5]; pose.armR = [0.6, 0, 0.5]; pose.head = -0.3; }
  if (st === 'down' || st === 'dead') { pose.down = clamp(u.downT * 4, 0, 1); }
  if (st === 'dodge') { pose.spin = 0; pose.lean = 0.9; pose.hipY = -0.35; pose.legL = -1; pose.legR = 1.2; }
  if (st === 'musou') { attackPose(u.move ? u.move.anim : 'spin', u.atkP, 0.2, 0.8, pose); }
  if (st === 'cast') attackPose('cast', u.atkP, 0.3, 0.6, pose);
  if (st === 'raise') attackPose('raise', 0.5, 0.2, 0.6, pose);
  if (st === 'cheer') { pose.armR = [-2.8, 0, 0.3]; pose.hop = Math.abs(Math.sin(t * 6)) * 0.15; }
  return pose;
}

// Emit all instances for a rig at unit u. lod: 0 full, 1 drop details, 2 silhouette only
export function drawRig(r, rig, u, t, lod = 0) {
  if (u.holdForward === undefined || u._holdRig !== rig) { u.holdForward = rig.hold || 0; u._holdRig = rig; }
  const pose = computePose(u, t);
  const sc = rig.scale * (u.scaleMul || 1);
  const flash = u.flash || 0; const tint = u.tint;
  const bones = tmp;
  // root: position + facing + knockdown roll
  const downRot = pose.down * -1.45;
  const yaw = u.face + pose.spin;
  m4compose(bones[B.root], u.x, u.y + pose.hop * sc, u.z, 0, yaw, 0, sc, sc * pose.squash, sc);
  if (rig.kind === 'humanoid') {
    const leg = rig.leg, tH = rig.torsoH;
    m4compose(L, 0, leg + pose.hipY - pose.down * (leg - 0.25), 0, pose.lean * 0.5 + downRot, pose.twist * 0.3, 0, 1, 1, 1); m4mul(bones[B.hips], bones[B.root], L);
    m4compose(L, 0, 0.1, 0, pose.lean * 0.5, pose.twist * 0.7, 0, 1, 1, 1); m4mul(bones[B.chest], bones[B.hips], L);
    m4compose(L, 0, tH + 0.08, 0, pose.head, -pose.twist * 0.4, 0, 1, 1, 1); m4mul(bones[B.head], bones[B.chest], L);
    const shY = tH * 0.92, shX = 0.32 * rig.sh;
    m4compose(L, -shX, shY, 0, pose.armL[0], pose.armL[1], pose.armL[2], 1, 1, 1); m4mul(bones[B.armL], bones[B.chest], L);
    m4compose(L, shX, shY, pose.reach, pose.armR[0], pose.armR[1], pose.armR[2], 1, 1, 1); m4mul(bones[B.armR], bones[B.chest], L);
    m4compose(L, -0.11 * rig.sh, 0, 0, pose.legL, 0, 0, 1, 1, 1); m4mul(bones[B.legL], bones[B.hips], L);
    m4compose(L, 0.11 * rig.sh, 0, 0, pose.legR, 0, 0, 1, 1, 1); m4mul(bones[B.legR], bones[B.hips], L);
  } else if (rig.kind === 'quad' || rig.kind === 'spider') {
    const H = rig.leg; const ph = u.walkPh; const run = u.anim === 'run' ? 1 : 0.1;
    m4compose(L, 0, H + 0.35 - pose.down * H * 0.8 + pose.hop * 0.5, 0, -pose.lean * 0.4, 0, pose.down * 1.4, 1, 1, 1); m4mul(bones[B.chest], bones[B.root], L);
    const Lz = rig.L || 1; m4compose(L, 0, 0.25, Lz * 0.55, -pose.lean * 0.3 + (u.anim === 'atk' ? -0.3 : 0), Math.sin(t * 1.3 + u.id) * 0.1, 0, 1, 1, 1); m4mul(bones[B.head], bones[B.chest], L);
    const legs = [[B.legL, -0.22, Lz * 0.32, 0], [B.legR, 0.22, Lz * 0.32, Math.PI], [B.legL2, -0.22, -Lz * 0.32, Math.PI], [B.legR2, 0.22, -Lz * 0.32, 0]];
    for (const [bn, x, z, o] of legs) { m4compose(L, x, -0.1, z, Math.sin(ph + o) * 0.8 * run, 0, 0, 1, 1, 1); m4mul(bones[bn], bones[B.chest], L); }
    m4compose(L, 0, 0.1, -Lz * 0.9, 0.3 + Math.sin(t * 5) * 0.2, Math.sin(t * 3 + u.id) * 0.4, 0, 1, 1, 1); m4mul(bones[B.tail], bones[B.chest], L);
  } else {
    // slime / plant / crystal
    const wob = rig.kind === 'slime' ? 1 + Math.sin(t * 4 + u.id) * 0.06 + (u.anim === 'atk' ? Math.sin(u.atkP * Math.PI) * 0.3 : 0) : 1;
    m4compose(L, 0, rig.kind === 'crystal' ? Math.sin(t) * 0.3 : 0, 0, rig.kind === 'plant' ? pose.lean * 0.3 : 0, rig.kind === 'crystal' ? t * 0.4 : 0, 0, 1 / Math.sqrt(wob), wob, 1 / Math.sqrt(wob)); m4mul(bones[B.chest], bones[B.root], L);
    m4compose(L, 0, rig.kind === 'plant' ? 1.4 : 0, 0, rig.kind === 'plant' ? -0.3 + Math.sin(t * 2) * 0.1 : 0, rig.kind === 'crystal' ? -t * 0.9 : 0, 0, 1, 1, 1); m4mul(bones[B.head], bones[B.chest], L);
    m4compose(L, 0, 0, 0, 0, t * 0.7, 0, 1, 1, 1); m4mul(bones[B.hips], bones[B.root], L);
    for (const [bn, sd] of [[B.armL, -1], [B.armR, 1]]) { m4compose(L, sd * 0.3, 1.3, 0, -1.2 + Math.sin(t * 3 + sd) * 0.4 + (u.anim === 'atk' ? -1.2 * Math.sin(u.atkP * Math.PI) : 0), 0, sd * 0.6, 1, 1, 1); m4mul(bones[bn], bones[B.chest], L); }
  }
  bones[B.hand] = bones[B.armR];
  const attacking = u.anim === 'atk' || u.anim === 'musou' || u.anim === 'cast' || u.anim === 'guard' || u.anim === 'raise';
  for (const p of rig.parts) {
    if (lod > 0 && p.detail) continue;
    if (lod > 1 && p.tag === 'cloak') continue;
    if (p.wep) {
      const tg = attacking ? p.grip[1] : p.grip[0]; u._grip = u._grip === undefined ? tg : u._grip + (tg - u._grip) * 0.35;
      m4compose(GR, 0, p.hy, 0, u._grip, 0, 0, 1, 1, 1); m4mul(GT, bones[p.bone], GR); m4compose(GR, 0, -p.hy, 0, 0, 0, 0, 1, 1, 1); m4mul(GT2, GT, GR); m4mul(W, GT2, p.local);
    } else m4mul(W, bones[p.bone], p.local);
    let col = p.col; if (tint && p.tag !== 'blade') col = [lerp(col[0], tint[0], tint[3]), lerp(col[1], tint[1], tint[3]), lerp(col[2], tint[2], tint[3])];
    const em = p.emissive + (p.tag === 'blade' ? (u.bladeGlow || 0) : 0) + (u.glow || 0);
    r.draw(p.mesh, W, col, em, flash, p.outline);
  }
  return bones;
}
