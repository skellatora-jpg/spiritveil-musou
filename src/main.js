// SPIRITVEIL: MUSOU OF THE OPEN SKY — boot + top-level game state machine.
import { Renderer } from './engine/gl.js';
import { registerLibrary } from './engine/meshes.js';
import { Input } from './engine/input.js';
import { Audio } from './engine/audio.js';
import { Voice } from './story/voice.js';
import { Battle } from './game/battle.js';
import { MISSIONS } from '../data/missions.js';
import { CHARACTERS } from '../data/characters.js';

const qs = new URLSearchParams(location.search);
window.__lowSpec = qs.has('low') || (/Android|iPhone|iPad|Mobile/i.test(navigator.userAgent) && !qs.has('high'));

class Game {
  constructor() {
    const canvas = document.getElementById('gl');
    this.renderer = new Renderer(canvas); this.renderer.lowSpec = window.__lowSpec; registerLibrary(this.renderer);
    this.input = new Input(canvas); this.audio = new Audio(); this.voice = new Voice(this.audio);
    this.ui = { hud: document.getElementById('hud'), menu: document.getElementById('menu'), story: document.getElementById('story'), touch: document.getElementById('touch') };
    this.settings = { shake: 1, dmgNumbers: true, autoCam: true, camDist: 1, voice: true, touch: 'auto' };
    this.state = null; this.battle = null; this.last = performance.now();
    addEventListener('resize', () => this.renderer.resize());
    const wake = () => { this.audio.init(); }; addEventListener('pointerdown', wake); addEventListener('keydown', wake);
    if ('ontouchstart' in window) { this.input.buildTouch(this.ui.touch); }
    requestAnimationFrame((t) => this.loop(t));
  }
  partyMember(id, lv = 1) { return { id, level: lv, gear: {} }; }
  startMission(id, partyIds) {
    const m = MISSIONS.find((x) => x.id === id);
    if (this.battle) this.battle.destroy();
    const party = (partyIds || m.party.required).map((pid) => this.partyMember(pid, 1));
    this.battle = new Battle(this, m, { party, difficulty: 1 });
    this.state = 'battle'; this.ui.touch.classList.toggle('on', 'ontouchstart' in window);
  }
  onBattleEnd(b, victory, reason) { console.log('battle end', victory, reason, b.stats); }
  playCutsceneMidBattle() {}
  loop(t) {
    const dt = Math.min(0.1, (t - this.last) / 1000); this.last = t;
    this.renderer.resize();
    if (this.state === 'battle' && this.battle) { this.battle.update(dt); this.battle.draw(); }
    if (!window.__manualStep) requestAnimationFrame((tt) => this.loop(tt));
  }
}

const game = new Game(); window.game = game;
document.getElementById('boot').classList.add('hide');
if (qs.get('test')) game.startMission(qs.get('test'), qs.get('party')?.split(','));
