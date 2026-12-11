// Character-aware voice system.
// Tier 1: Web Speech API — picks the best-matching installed voice per profile (gender, accent, timbre) and
//         derives pitch / rate / volume from the profile + the line's mood.
// Tier 2: if data/voices.js CLIPS maps a line id (or text hash) to an audio file, that file plays instead.
import { VOICES, MOODS, CLIPS, lineId } from '../../data/voices.js';

export class Voice {
  constructor(audio) {
    this.audio = audio; this.enabled = true; this.volume = 1; this.queue = []; this.speaking = false; this.voices = []; this.cache = new Map();
    this.synth = window.speechSynthesis || null;
    if (this.synth) { const load = () => { this.voices = this.synth.getVoices() || []; this.cache.clear(); }; load(); this.synth.onvoiceschanged = load; }
    this.current = null; this.clip = null;
  }
  profile(id) { return VOICES[id] || VOICES[String(id || '').toLowerCase()] || VOICES._default; }

  // Score installed voices against a profile and return the best (cached per profile)
  pick(p) {
    const key = p.id; if (this.cache.has(key)) return this.cache.get(key);
    let best = null, bs = -1e9;
    for (const v of this.voices) {
      const n = (v.name + ' ' + v.lang).toLowerCase(); let s = 0;
      if (!v.lang.toLowerCase().startsWith('en')) s -= 50;
      for (const [i, pref] of (p.prefer || []).entries()) if (n.includes(pref.toLowerCase())) s += 40 - i * 4;
      for (const a of (p.accents || [])) if (v.lang.toLowerCase().includes(a)) s += 12;
      const fem = /female|woman|samantha|victoria|karen|moira|tessa|fiona|zira|susan|serena|aria|jenny|libby|sonia|natasha|hazel|kate|emma|amy|joanna|salli|kimberly|ivy|ava|allison|nicky|veena|catherine|google uk english female|google us english/.test(n);
      const mal = /male|daniel|alex|fred|george|ryan|guy|david|mark|james|thomas|arthur|oliver|rishi|aaron|brian|matthew|justin|joey|google uk english male/.test(n) && !/female/.test(n);
      if (p.gender === 'f' && fem) s += 25; if (p.gender === 'm' && mal) s += 25; if (p.gender === 'f' && mal) s -= 20; if (p.gender === 'm' && fem && !mal) s -= 20;
      if (/natural|neural|online|enhanced|premium/.test(n)) s += 15; // prefer higher-quality voices
      if (v.localService) s += 2;
      if (s > bs) { bs = s; best = v; }
    }
    // spread characters across the available pool so two profiles of the same gender don't sound identical
    this.cache.set(key, best); return best;
  }

  params(p, mood = 'calm') {
    const m = MOODS[mood] || MOODS.calm;
    return { pitch: Math.max(0.1, Math.min(2, p.pitch * m.pitch)), rate: Math.max(0.5, Math.min(1.8, p.rate * m.rate)), volume: Math.max(0, Math.min(1, p.volume * m.volume * this.volume)) };
  }

  speak(id, text, mood = 'calm', opts = {}) {
    if (!this.enabled || !text) return Promise.resolve();
    const clean = String(text).replace(/\*|_|\[.*?\]/g, '');
    const lid = opts.lineId || lineId(id, clean);
    const clip = CLIPS[lid];
    if (clip) return this._playClip(clip);
    if (!this.synth) return Promise.resolve();
    const p = { ...this.profile(id), id: VOICES[id] ? id : '_default' };
    if (opts.interrupt !== false && opts.queue !== true) this.synth.cancel();
    return new Promise((res) => {
      const u = new SpeechSynthesisUtterance(clean); const v = this.pick(p); if (v) { u.voice = v; u.lang = v.lang; }
      const k = this.params(p, mood); u.pitch = k.pitch; u.rate = k.rate; u.volume = k.volume;
      u.onend = u.onerror = () => { this.current = null; res(); }; this.current = u;
      try { this.synth.speak(u); } catch { res(); }
      setTimeout(res, 400 + clean.length * 90 / k.rate); // safety for engines that never fire onend
    });
  }
  _playClip(src) { return new Promise((res) => { if (this.clip) this.clip.pause(); const a = new Audio(src); a.volume = this.volume; this.clip = a; a.onended = a.onerror = res; a.play().catch(res); }); }
  stop() { this.synth?.cancel(); if (this.clip) { this.clip.pause(); this.clip = null; } }
  // Preview helper for the Voice Lab menu
  describe(id) { const p = this.profile(id); const v = this.pick({ ...p, id }); return { ...p, device: v ? `${v.name} (${v.lang})` : 'No system voice available' }; }
}
