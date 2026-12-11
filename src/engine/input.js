// Unified input: keyboard + mouse, gamepad (standard mapping), and touch (virtual stick + buttons).
// Gameplay reads abstract actions: move vector, and pressed/held/released states of named buttons.
const KEYMAP = {
  attack: ['KeyJ', 'Mouse0'], charge: ['KeyK', 'Mouse2'], musou: ['KeyL', 'KeyF'], dodge: ['Space'], guard: ['ShiftLeft', 'ShiftRight'],
  art: ['KeyU', 'KeyE'], switch: ['KeyQ', 'Tab'], map: ['KeyM'], pause: ['Escape', 'KeyP'], confirm: ['Enter', 'KeyJ'], back: ['Backspace'],
  camL: ['ArrowLeft'], camR: ['ArrowRight'], lock: ['KeyR'],
};
const PADMAP = { attack: 2, charge: 3, musou: 1, dodge: 0, guard: 4, art: 5, switch: 7, map: 8, pause: 9, lock: 11 };

export class Input {
  constructor(el) {
    this.keys = new Set(); this.prev = {}; this.state = {}; this.moveX = 0; this.moveY = 0; this.camX = 0;
    this.touch = { stick: null, buttons: new Set() }; this.usingTouch = false; this.mouseDX = 0;
    addEventListener('keydown', (e) => { if (e.code === 'Tab') e.preventDefault(); this.keys.add(e.code); this.usingTouch = false; });
    addEventListener('keyup', (e) => this.keys.delete(e.code));
    addEventListener('blur', () => this.keys.clear());
    el.addEventListener('mousedown', (e) => { this.keys.add('Mouse' + e.button); });
    addEventListener('mouseup', (e) => this.keys.delete('Mouse' + e.button));
    el.addEventListener('contextmenu', (e) => e.preventDefault());
    el.addEventListener('mousemove', (e) => { if (document.pointerLockElement === el || e.buttons & 4) this.mouseDX += e.movementX; });
  }

  // Build the on-screen touch controls inside a container
  buildTouch(container) {
    container.innerHTML = `
      <div class="t-stick" id="tStick"><div class="t-knob" id="tKnob"></div></div>
      <div class="t-btns">
        <button data-a="switch" class="tb sm">⇄</button>
        <button data-a="art" class="tb sm">✦</button>
        <button data-a="guard" class="tb sm">⛨</button>
        <button data-a="musou" class="tb mu">無</button>
        <button data-a="charge" class="tb ch">◆</button>
        <button data-a="attack" class="tb at">⚔</button>
        <button data-a="dodge" class="tb dg">↯</button>
      </div>`;
    const stick = container.querySelector('#tStick'), knob = container.querySelector('#tKnob');
    let sid = null, cx = 0, cy = 0;
    const setKnob = (dx, dy) => { knob.style.transform = `translate(${dx}px,${dy}px)`; };
    stick.addEventListener('touchstart', (e) => { const t = e.changedTouches[0]; sid = t.identifier; const r = stick.getBoundingClientRect(); cx = r.left + r.width / 2; cy = r.top + r.height / 2; this.usingTouch = true; e.preventDefault(); }, { passive: false });
    stick.addEventListener('touchmove', (e) => { for (const t of e.changedTouches) if (t.identifier === sid) { let dx = t.clientX - cx, dy = t.clientY - cy; const l = Math.hypot(dx, dy), m = 55; if (l > m) { dx *= m / l; dy *= m / l; } setKnob(dx, dy); this.touch.stick = [dx / m, dy / m]; } e.preventDefault(); }, { passive: false });
    const end = (e) => { for (const t of e.changedTouches) if (t.identifier === sid) { sid = null; setKnob(0, 0); this.touch.stick = null; } };
    stick.addEventListener('touchend', end); stick.addEventListener('touchcancel', end);
    for (const b of container.querySelectorAll('.tb')) {
      const a = b.dataset.a;
      b.addEventListener('touchstart', (e) => { this.touch.buttons.add(a); this.usingTouch = true; b.classList.add('on'); e.preventDefault(); }, { passive: false });
      const up = (e) => { this.touch.buttons.delete(a); b.classList.remove('on'); e.preventDefault(); };
      b.addEventListener('touchend', up, { passive: false }); b.addEventListener('touchcancel', up, { passive: false });
    }
  }

  update() {
    const pads = navigator.getGamepads ? [...navigator.getGamepads()].filter(Boolean) : [];
    const gp = pads[0];
    let mx = 0, my = 0;
    if (this.keys.has('KeyA')) mx -= 1; if (this.keys.has('KeyD')) mx += 1; if (this.keys.has('KeyW')) my -= 1; if (this.keys.has('KeyS')) my += 1;
    if (this.keys.has('ArrowUp')) my -= 1; if (this.keys.has('ArrowDown')) my += 1;
    this.camX = (this.keys.has('ArrowLeft') ? -1 : 0) + (this.keys.has('ArrowRight') ? 1 : 0) + this.mouseDX * 0.02; this.mouseDX = 0;
    if (gp) { const ax = gp.axes[0] || 0, ay = gp.axes[1] || 0; if (Math.hypot(ax, ay) > 0.18) { mx = ax; my = ay; } const rx = gp.axes[2] || 0; if (Math.abs(rx) > 0.2) this.camX += rx; }
    if (this.touch.stick) { mx = this.touch.stick[0]; my = this.touch.stick[1]; }
    const l = Math.hypot(mx, my); if (l > 1) { mx /= l; my /= l; }
    this.moveX = mx; this.moveY = my;
    for (const a of Object.keys(KEYMAP)) {
      let down = KEYMAP[a].some((k) => this.keys.has(k)) || this.touch.buttons.has(a);
      if (gp && PADMAP[a] !== undefined && gp.buttons[PADMAP[a]]?.pressed) down = true;
      if (gp && a === 'confirm' && gp.buttons[0]?.pressed) down = true;
      if (gp && a === 'back' && gp.buttons[1]?.pressed) down = true;
      const was = this.state[a]?.held || false;
      this.state[a] = { held: down, pressed: down && !was, released: !down && was };
    }
  }
  pressed(a) { return this.state[a]?.pressed; }
  held(a) { return this.state[a]?.held; }
  released(a) { return this.state[a]?.released; }
  consume(a) { if (this.state[a]) this.state[a].pressed = false; }
}
