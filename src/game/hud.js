// Battle HUD: hero panel, party, Musou/Art gauges, KO + combo, objectives, minimap, boss/officer bars,
// banners, portrait barks, damage numbers (pooled DOM), hints and loot toasts.
import { FACTIONS } from '../../data/enemies.js';

const $ = (s, r = document) => r.querySelector(s);
const esc = (s) => String(s).replace(/[&<>]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' }[c]));

export class HUD {
  constructor(root) {
    this.root = root;
    root.innerHTML = `
    <div class="hud-hero">
      <div class="hud-port" id="hPort"></div>
      <div class="hud-bars">
        <div class="hud-name" id="hName"></div>
        <div class="bar hp"><i id="hHp"></i><b id="hHpT"></b></div>
        <div class="bar mu"><i id="hMu"></i><span id="hMuT">MUSOU</span></div>
        <div class="hud-art"><div class="art-ring" id="hArt"></div><span id="hArtN"></span><span class="lv" id="hLv"></span></div>
      </div>
    </div>
    <div class="hud-party" id="hParty"></div>
    <div class="hud-ko"><div class="ko-n" id="hKo">0</div><div class="ko-l">K.O.</div></div>
    <div class="hud-combo" id="hCombo"><b id="hComboN">0</b><span>HITS</span></div>
    <div class="hud-obj" id="hObj"><div class="obj-t" id="hMis"></div><ul id="hObjL"></ul><div class="hud-timer" id="hTimer"></div></div>
    <canvas class="hud-map" id="hMap" width="220" height="220"></canvas>
    <div class="hud-morale"><i id="hMorA"></i><i id="hMorE"></i></div>
    <div class="hud-boss" id="hBoss"><div class="boss-name" id="hBossN"></div><div class="bar boss"><i id="hBossHp"></i><i class="ghost" id="hBossG"></i></div><div class="boss-phase" id="hBossP"></div></div>
    <div class="hud-officer" id="hOff"><span id="hOffN"></span><div class="bar off"><i id="hOffHp"></i></div></div>
    <div class="hud-banner" id="hBanner"><div class="bn-t" id="hBnT"></div><div class="bn-s" id="hBnS"></div></div>
    <div class="hud-bark" id="hBark"><div class="bark-port" id="hBarkP"></div><div class="bark-body"><div class="bark-n" id="hBarkN"></div><div class="bark-t" id="hBarkT"></div></div></div>
    <div class="hud-hint" id="hHint"></div>
    <div class="hud-toasts" id="hToasts"></div>
    <div class="hud-cutin" id="hCutin"><div class="cutin-port" id="hCutP"></div><div class="cutin-name" id="hCutN"></div><div class="cutin-line" id="hCutL"></div></div>
    <div class="hud-flash" id="hFlash"></div>
    <div class="dmg-layer" id="hDmg"></div>
    <div class="hud-arrow" id="hArrow">➤</div>`;
    this.el = {}; for (const id of ['hPort', 'hName', 'hHp', 'hHpT', 'hMu', 'hMuT', 'hArt', 'hArtN', 'hLv', 'hParty', 'hKo', 'hCombo', 'hComboN', 'hMis', 'hObjL', 'hTimer', 'hMap', 'hBoss', 'hBossN', 'hBossHp', 'hBossG', 'hBossP', 'hOff', 'hOffN', 'hOffHp', 'hBanner', 'hBnT', 'hBnS', 'hBark', 'hBarkP', 'hBarkN', 'hBarkT', 'hHint', 'hToasts', 'hCutin', 'hCutP', 'hCutN', 'hCutL', 'hFlash', 'hDmg', 'hMorA', 'hMorE', 'hArrow']) this.el[id] = $('#' + id, root);
    this.map = this.el.hMap.getContext('2d');
    this.dmgPool = []; for (let i = 0; i < 48; i++) { const d = document.createElement('div'); d.className = 'dmg'; this.el.hDmg.appendChild(d); this.dmgPool.push({ el: d, t: 0 }); }
    this.dmgIdx = 0; this.barks = []; this.barkT = 0; this.bannerT = 0; this.hintT = 0; this.comboT = 0; this.cutT = 0; this.bossGhost = 1; this.offT = 0; this.lastPort = null;
  }

  setHero(u, char, lv) {
    if (this.lastPort !== char.name) { this.lastPort = char.name; this.el.hPort.style.backgroundImage = char.portrait ? `url(${char.portrait})` : ''; this.el.hPort.dataset.ini = char.name[0]; this.el.hPort.style.setProperty('--c', char.color); this.el.hName.textContent = `${char.name}`; }
    this.el.hLv.textContent = 'Lv ' + lv;
  }
  setParty(party, active, chars) {
    this.el.hParty.innerHTML = party.map((p, i) => { const c = chars[p.id]; return `<div class="pm ${i === active ? 'on' : ''} ${p.hp <= 0 ? 'ko' : ''}" style="--c:${c.color};${c.portrait ? `background-image:url(${c.portrait})` : ''}" data-ini="${c.name[0]}"><i style="width:${Math.max(0, p.hpPct * 100)}%"></i></div>`; }).join('');
  }
  update(B, dt) {
    const u = B.player; if (!u) return; const e = this.el;
    e.hHp.style.width = Math.max(0, u.hp / u.maxHp * 100) + '%'; e.hHpT.textContent = `${Math.max(0, Math.ceil(u.hp))} / ${u.maxHp}`;
    e.hHp.classList.toggle('low', u.hp / u.maxHp < 0.25);
    const mu = u.musou / u.musouMax; e.hMu.style.width = mu * 100 + '%'; e.hMu.parentNode.classList.toggle('full', mu >= 1); e.hMuT.textContent = mu >= 1 ? (u.hp / u.maxHp < 0.2 ? 'TRUE MUSOU READY' : 'MUSOU READY') : 'MUSOU';
    const ar = 1 - Math.max(0, u.art) / u.artMax; e.hArt.style.setProperty('--p', ar * 360 + 'deg'); e.hArt.classList.toggle('ready', u.art <= 0); e.hArtN.textContent = B.artName || '';
    e.hKo.textContent = B.stats.kos;
    this.comboT -= dt; e.hCombo.style.opacity = this.comboT > 0 && B.comboN > 2 ? 1 : 0; e.hComboN.textContent = B.comboN;
    // boss
    const boss = B.activeBoss;
    if (boss && !boss.dead && !boss.retreated) { e.hBoss.classList.add('on'); e.hBossN.textContent = `${boss.name} — ${boss.title}`; const p = boss.hp / boss.maxHp; e.hBossHp.style.width = p * 100 + '%'; this.bossGhost += (p - this.bossGhost) * Math.min(1, dt * 2); e.hBossG.style.width = this.bossGhost * 100 + '%';
      e.hBossP.textContent = boss.bossDef?.phases?.[boss.phase]?.name || `Phase ${boss.phase + 1}/${boss.bossDef?.phases?.length || 1}`; e.hBoss.classList.toggle('shield', !!boss.invulnShield); }
    else e.hBoss.classList.remove('on');
    // officer focus
    this.offT -= dt; const o = B.focusOfficer;
    if (o && !o.dead && this.offT > 0 && o !== boss) { e.hOff.classList.add('on'); e.hOffN.textContent = `${o.name}${o.title ? ' · ' + o.title : ''}`; e.hOffHp.style.width = o.hp / o.maxHp * 100 + '%'; } else e.hOff.classList.remove('on');
    // banners/barks/hints
    this.bannerT -= dt; e.hBanner.classList.toggle('on', this.bannerT > 0);
    this.hintT -= dt; e.hHint.classList.toggle('on', this.hintT > 0);
    this.cutT -= dt; e.hCutin.classList.toggle('on', this.cutT > 0);
    this.barkT -= dt; if (this.barkT <= 0 && this.barks.length) { const b = this.barks.shift(); this._showBark(b); B.voice?.speak(b.voice, b.text, b.mood); }
    e.hBark.classList.toggle('on', this.barkT > 0);
    // timer
    if (B.timer) { e.hTimer.style.display = 'block'; const s = Math.max(0, Math.ceil(B.timer.t)); e.hTimer.textContent = `${B.timer.label || 'TIME'} ${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; e.hTimer.classList.toggle('warn', s < 30); } else e.hTimer.style.display = 'none';
    // morale
    const m = B.morale; e.hMorA.style.width = m * 100 + '%'; e.hMorE.style.width = (1 - m) * 100 + '%';
    // damage numbers
    for (const d of this.dmgPool) { if (d.t <= 0) continue; d.t -= dt; const s = B.r.project(d.x, d.y + (0.9 - d.t) * 1.2, d.z); if (!s || d.t <= 0) { d.el.style.opacity = 0; d.t = 0; continue; } d.el.style.transform = `translate(${s[0]}px,${s[1]}px) translate(-50%,-50%) scale(${d.sc * (1 + Math.max(0, d.t - 0.7) * 2)})`; d.el.style.opacity = Math.min(1, d.t * 2.5); }
    // objective arrow
    this._arrow(B);
    this.mapT = (this.mapT || 0) - dt; if (this.mapT <= 0) { this.mapT = 0.1; this.drawMap(B); }
  }
  _arrow(B) {
    const tg = B.objectiveTarget?.(); const a = this.el.hArrow; if (!tg) { a.style.opacity = 0; return; }
    const p = B.player; const d = Math.hypot(tg[0] - p.x, tg[1] - p.z); if (d < 14) { a.style.opacity = 0; return; }
    const y = B.cam.yaw, dx = tg[0] - p.x, dz = tg[1] - p.z; const r = dz * Math.sin(y) - dx * Math.cos(y), f = dx * Math.sin(y) + dz * Math.cos(y);
    const ang = Math.atan2(-f, r); a.style.opacity = 0.9; a.style.transform = `translate(-50%,-50%) rotate(${ang}rad) translateX(${Math.min(window.innerWidth, window.innerHeight) * 0.3}px)`;
  }
  objectives(B) {
    this.el.hMis.textContent = B.mission.title;
    this.el.hObjL.innerHTML = B.objectives.map((o) => `<li class="${o.done ? 'done' : o.failed ? 'fail' : ''} ${o.main ? 'main' : ''}">${o.done ? '✔' : o.main ? '◆' : '◇'} ${esc(o.text)}${o.prog ? ` <em>${o.prog()}</em>` : ''}</li>`).join('');
  }
  dmg(u, n, crit, mine, hurt) {
    const d = this.dmgPool[this.dmgIdx++ % this.dmgPool.length]; d.t = 0.9; d.x = u.x + (Math.random() - 0.5); d.y = u.y + 2.2 * (u.rig?.scale || 1); d.z = u.z;
    d.sc = crit ? 1.5 : mine ? 1 : 0.75; d.el.textContent = typeof n === 'number' ? n : n; d.el.className = 'dmg ' + (hurt ? 'hurt' : crit ? 'crit' : mine ? 'mine' : 'other');
  }
  text(u, s, col) { const d = this.dmgPool[this.dmgIdx++ % this.dmgPool.length]; d.t = 1.2; d.x = u.x; d.y = u.y + 2.8 * (u.rig?.scale || 1); d.z = u.z; d.sc = 1; d.el.textContent = s; d.el.className = 'dmg txt'; d.el.style.color = col; }
  combo() { this.comboT = 1.6; }
  banner(t, s, dur = 3) { this.el.hBnT.textContent = t; this.el.hBnS.textContent = s || ''; this.bannerT = dur; this.el.hBanner.classList.remove('pop'); void this.el.hBanner.offsetWidth; this.el.hBanner.classList.add('pop'); }
  hint(t, dur = 6) { this.el.hHint.textContent = t; this.hintT = dur; }
  bark(b) { this.barks.push(b); if (this.barks.length > 4) this.barks.shift(); }
  _showBark(b) { const e = this.el; e.hBarkP.style.backgroundImage = b.portrait ? `url(${b.portrait})` : ''; e.hBarkP.dataset.ini = (b.name || '?')[0]; e.hBarkP.style.setProperty('--c', b.color || '#fff'); e.hBarkN.textContent = b.name; e.hBarkT.textContent = b.text; this.barkT = Math.max(3.2, b.text.length * 0.065); }
  toast(html, cls = '') { const d = document.createElement('div'); d.className = 'toast ' + cls; d.innerHTML = html; this.el.hToasts.appendChild(d); setTimeout(() => d.remove(), 3600); while (this.el.hToasts.children.length > 5) this.el.hToasts.firstChild.remove(); }
  cutin(char, name, line) { const e = this.el; e.hCutP.style.backgroundImage = char.portrait ? `url(${char.portrait})` : ''; e.hCutP.dataset.ini = char.name[0]; e.hCutin.style.setProperty('--c', char.color); e.hCutN.textContent = name; e.hCutL.textContent = line || ''; this.cutT = 1.5; e.hCutin.classList.remove('anim'); void e.hCutin.offsetWidth; e.hCutin.classList.add('anim'); }
  flash(col) { const f = this.el.hFlash; f.style.background = `rgb(${col.map((c) => c * 255).join(',')})`; f.classList.remove('go'); void f.offsetWidth; f.classList.add('go'); }

  drawMap(B) {
    const g = this.map, W = 220, R = 110; const p = B.player; const scale = R / 75; const yaw = B.cam.yaw;
    g.clearRect(0, 0, W, W); g.save(); g.beginPath(); g.arc(R, R, R - 2, 0, 6.283); g.clip();
    g.fillStyle = 'rgba(10,8,20,0.62)'; g.fillRect(0, 0, W, W);
    const tr = (x, z) => { const dx = x - p.x, dz = z - p.z; const c = Math.cos(yaw), s = Math.sin(yaw); const rx = dz * s - dx * c, rz = dx * s + dz * c; return [R + rx * scale, R - rz * scale]; };
    // paths & walls
    g.strokeStyle = 'rgba(255,240,220,0.15)'; g.lineWidth = 6 * scale; g.lineCap = 'round';
    for (const path of B.world.paths) { g.beginPath(); path.forEach((pt, i) => { const [x, y] = tr(pt[0], pt[1]); i ? g.lineTo(x, y) : g.moveTo(x, y); }); g.stroke(); }
    g.fillStyle = 'rgba(200,190,210,0.6)';
    for (const w of B.world.walls) { if (w.gate && w.open) continue; const [x, y] = tr(w.x, w.z); g.save(); g.translate(x, y); g.rotate(-yaw); g.fillStyle = w.gate ? '#d89a4a' : 'rgba(200,190,210,0.7)'; g.fillRect(-w.w / 2 * scale, -w.d / 2 * scale, w.w * scale, w.d * scale); g.restore(); }
    // bases
    for (const b of B.world.bases) { const [x, y] = tr(b.x, b.z); g.fillStyle = FACTIONS[b.owner]?.minimap || '#888'; g.globalAlpha = 0.8; g.fillRect(x - 7, y - 7, 14, 14); g.globalAlpha = 1; g.strokeStyle = '#fff'; g.lineWidth = 1.5; g.strokeRect(x - 7, y - 7, 14, 14); }
    // units
    for (const u of B.units) {
      if (u.dead || u.kind === 'pet') continue; const [x, y] = tr(u.x, u.z); if (x < -5 || y < -5 || x > W + 5 || y > W + 5) continue;
      const col = u.kind === 'civ' ? '#8aff9a' : (FACTIONS[u.faction]?.minimap || '#fff');
      if (u.kind === 'soldier' || u.kind === 'beast' || u.kind === 'summon') { g.fillStyle = col; g.fillRect(x - 1.2, y - 1.2, 2.4, 2.4); }
      else if (u.kind === 'boss') { g.fillStyle = '#ff2a2a'; g.beginPath(); g.arc(x, y, 7, 0, 6.28); g.fill(); g.strokeStyle = '#fff'; g.stroke(); }
      else if (u.kind !== 'player') { g.fillStyle = col; g.beginPath(); g.arc(x, y, 4.2, 0, 6.28); g.fill(); g.strokeStyle = '#000'; g.lineWidth = 1; g.stroke(); }
    }
    // objective marker
    const tg = B.objectiveTarget?.(); if (tg) { let [x, y] = tr(tg[0], tg[1]); const dx = x - R, dy = y - R, d = Math.hypot(dx, dy); if (d > R - 10) { x = R + dx / d * (R - 10); y = R + dy / d * (R - 10); } g.fillStyle = '#ffd75a'; g.font = 'bold 16px sans-serif'; g.textAlign = 'center'; g.fillText('★', x, y + 5); }
    g.restore();
    // player arrow
    { const fr = Math.cos(p.face) * Math.sin(yaw) - Math.sin(p.face) * Math.cos(yaw), ff = Math.sin(p.face) * Math.sin(yaw) + Math.cos(p.face) * Math.cos(yaw); g.save(); g.translate(R, R); g.rotate(Math.atan2(fr, ff)); }
    g.fillStyle = '#fff'; g.beginPath(); g.moveTo(0, -8); g.lineTo(5, 6); g.lineTo(-5, 6); g.closePath(); g.fill(); g.restore();
    g.strokeStyle = 'rgba(255,220,240,0.6)'; g.lineWidth = 2; g.beginPath(); g.arc(R, R, R - 2, 0, 6.283); g.stroke();
    g.fillStyle = '#fff'; g.font = 'bold 12px sans-serif'; g.textAlign = 'center'; g.fillText('N', R + Math.sin(yaw) * (R - 12), R - Math.cos(yaw) * (R - 12) + 4);
  }
}
