// Spiritveil WebGL2 renderer: everything is instanced. Gameplay code only calls
// renderer.draw(meshName, matrix, rgb, extras) and renderer.fx(...).
import { LIT_VS, LIT_FS, SKY_VS, SKY_FS, FX_VS, FX_FS } from './shaders.js';
import { m4, m4mul, m4persp, m4lookAt, hexToRgb } from './math.js';

const STRIDE = 24; // floats per lit instance
const FX_STRIDE = 12;

function compile(gl, vs, fs) {
  const mk = (t, s) => { const sh = gl.createShader(t); gl.shaderSource(sh, s); gl.compileShader(sh);
    if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(sh) + '\n' + s); return sh; };
  const p = gl.createProgram(); gl.attachShader(p, mk(gl.VERTEX_SHADER, vs)); gl.attachShader(p, mk(gl.FRAGMENT_SHADER, fs));
  gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p));
  const u = {}; const n = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS);
  for (let i = 0; i < n; i++) { const info = gl.getActiveUniform(p, i); u[info.name] = gl.getUniformLocation(p, info.name); }
  return { p, u };
}

export class Renderer {
  constructor(canvas) {
    this.canvas = canvas;
    const gl = canvas.getContext('webgl2', { antialias: true, powerPreference: 'high-performance', preserveDrawingBuffer: false });
    if (!gl) throw new Error('WebGL2 is not available on this device/browser.');
    this.gl = gl;
    this.lit = compile(gl, LIT_VS, LIT_FS);
    this.sky = compile(gl, SKY_VS, SKY_FS);
    this.fxp = compile(gl, FX_VS, FX_FS);
    this.meshes = new Map();
    this.view = m4(); this.proj = m4(); this.vp = m4(); this.invVP = m4();
    this.eye = [0, 10, 10]; this.target = [0, 0, 0];
    this.env = {
      sun: [0.4, 0.8, 0.35], sunCol: [1, 0.95, 0.85], sky: [0.55, 0.62, 0.85], ground: [0.25, 0.22, 0.25],
      fog: [0.45, 0.47, 0.6], fogRange: [60, 210], zenith: [0.16, 0.2, 0.42], horizon: [0.62, 0.58, 0.72],
      veil: [0.8, 0.4, 0.9], outline: [0.06, 0.04, 0.09], still: 0,
    };
    this.time = 0; this.fov = 0.9; this.dpr = 1;
    this.emptyVao = gl.createVertexArray();
    this._initFx();
    this.resize();
  }

  setEnv(e) { for (const k in e) this.env[k] = Array.isArray(e[k]) || typeof e[k] === 'number' ? e[k] : hexToRgb(e[k]); }

  resize() {
    const maxDpr = window.__lowSpec ? 1 : 1.75;
    this.dpr = Math.min(window.devicePixelRatio || 1, maxDpr);
    const w = Math.floor(this.canvas.clientWidth * this.dpr), h = Math.floor(this.canvas.clientHeight * this.dpr);
    if (this.canvas.width !== w || this.canvas.height !== h) { this.canvas.width = w; this.canvas.height = h; }
    this.w = w; this.h = h;
  }

  // ---- Mesh registration: geometry = {pos:Float32Array, nrm, col?, idx?:Uint16/32Array}
  addMesh(name, geo, opts = {}) {
    const gl = this.gl;
    const vao = gl.createVertexArray(); gl.bindVertexArray(vao);
    const buf = (data, loc, size) => { const b = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, b); gl.bufferData(gl.ARRAY_BUFFER, data, gl.STATIC_DRAW);
      gl.enableVertexAttribArray(loc); gl.vertexAttribPointer(loc, size, gl.FLOAT, false, 0, 0); };
    buf(geo.pos, 0, 3); buf(geo.nrm, 1, 3);
    if (geo.col) buf(geo.col, 2, 3); else { gl.disableVertexAttribArray(2); gl.vertexAttrib3f(2, 1, 1, 1); }
    let count = geo.pos.length / 3, idxType = 0;
    if (geo.idx) { const ib = gl.createBuffer(); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, ib); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, geo.idx, gl.STATIC_DRAW);
      count = geo.idx.length; idxType = geo.idx instanceof Uint32Array ? gl.UNSIGNED_INT : gl.UNSIGNED_SHORT; }
    const inst = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, inst);
    const cap = opts.cap || 256;
    gl.bufferData(gl.ARRAY_BUFFER, cap * STRIDE * 4, gl.DYNAMIC_DRAW);
    for (let i = 0; i < 6; i++) { gl.enableVertexAttribArray(3 + i); gl.vertexAttribPointer(3 + i, 4, gl.FLOAT, false, STRIDE * 4, i * 16); gl.vertexAttribDivisor(3 + i, 1); }
    gl.bindVertexArray(null);
    const m = { name, vao, count, idxType, inst, cap, data: new Float32Array(cap * STRIDE), n: 0, outline: opts.outline !== false, cull: opts.cull !== false };
    this.meshes.set(name, m);
    return m;
  }

  _grow(m) {
    const gl = this.gl; const cap = m.cap * 2; const d = new Float32Array(cap * STRIDE); d.set(m.data); m.data = d; m.cap = cap;
    gl.bindBuffer(gl.ARRAY_BUFFER, m.inst); gl.bufferData(gl.ARRAY_BUFFER, cap * STRIDE * 4, gl.DYNAMIC_DRAW);
  }

  // Queue an instance. col = [r,g,b]; emissive, flash, outlineScale
  draw(name, mat, col, emissive = 0, flash = 0, outline = 1) {
    const m = this.meshes.get(name); if (!m) return;
    if (m.n >= m.cap) this._grow(m);
    const o = m.n * STRIDE, d = m.data;
    for (let i = 0; i < 16; i++) d[o + i] = mat[i];
    d[o + 16] = col[0]; d[o + 17] = col[1]; d[o + 18] = col[2]; d[o + 19] = 1;
    d[o + 20] = emissive; d[o + 21] = flash; d[o + 22] = outline; d[o + 23] = 0;
    m.n++;
  }

  // ---- FX (additive or alpha billboards)
  _initFx() {
    const gl = this.gl;
    this.fxBuckets = { add: this._mkFx(4096), alpha: this._mkFx(2048) };
  }
  _mkFx(cap) {
    const gl = this.gl; const vao = gl.createVertexArray(); gl.bindVertexArray(vao);
    const q = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, q);
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, 1, 1, -1, -1, 1, 1, -1, 1]), gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
    const inst = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, inst); gl.bufferData(gl.ARRAY_BUFFER, cap * FX_STRIDE * 4, gl.DYNAMIC_DRAW);
    for (let i = 0; i < 3; i++) { gl.enableVertexAttribArray(1 + i); gl.vertexAttribPointer(1 + i, 4, gl.FLOAT, false, FX_STRIDE * 4, i * 16); gl.vertexAttribDivisor(1 + i, 1); }
    gl.bindVertexArray(null);
    return { vao, inst, cap, data: new Float32Array(cap * FX_STRIDE), n: 0 };
  }
  // kind: 0 glow 1 petal 2 ring 3 shadow 4 streak 5 telegraph 6 shard
  fx(x, y, z, size, r, g, b, a, rot = 0, kind = 0, flat = 0, stretch = 1, blend = 'add') {
    const B = this.fxBuckets[blend]; if (B.n >= B.cap) return;
    const o = B.n * FX_STRIDE, d = B.data;
    d[o] = x; d[o + 1] = y; d[o + 2] = z; d[o + 3] = size; d[o + 4] = r; d[o + 5] = g; d[o + 6] = b; d[o + 7] = a;
    d[o + 8] = rot; d[o + 9] = kind; d[o + 10] = flat; d[o + 11] = stretch; B.n++;
  }

  setCamera(eye, target) {
    this.eye = eye; this.target = target;
    m4lookAt(this.view, eye[0], eye[1], eye[2], target[0], target[1], target[2]);
    m4persp(this.proj, this.fov, this.w / this.h, 0.3, 600);
    m4mul(this.vp, this.proj, this.view);
    invert(this.invVP, this.vp);
  }

  render() {
    const gl = this.gl, e = this.env;
    gl.viewport(0, 0, this.w, this.h);
    gl.clearColor(e.fog[0], e.fog[1], e.fog[2], 1); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    // Sky
    gl.disable(gl.DEPTH_TEST); gl.depthMask(false);
    gl.useProgram(this.sky.p); const su = this.sky.u;
    gl.uniformMatrix4fv(su.uInvVP, false, this.invVP); gl.uniform3fv(su.uZenith, e.zenith); gl.uniform3fv(su.uHorizon, e.horizon);
    gl.uniform3fv(su.uSun, e.sun); gl.uniform1f(su.uTime, this.time); gl.uniform3fv(su.uVeil, e.veil); gl.uniform1f(su.uStill, e.still);
    gl.bindVertexArray(this.emptyVao); gl.drawArrays(gl.TRIANGLES, 0, 3);
    // Lit geometry
    gl.enable(gl.DEPTH_TEST); gl.depthMask(true); gl.depthFunc(gl.LEQUAL);
    gl.useProgram(this.lit.p); const u = this.lit.u;
    gl.uniformMatrix4fv(u.uVP, false, this.vp); gl.uniform3fv(u.uEye, this.eye);
    gl.uniform3fv(u.uSun, e.sun); gl.uniform3fv(u.uSunCol, e.sunCol); gl.uniform3fv(u.uSky, e.sky); gl.uniform3fv(u.uGround, e.ground);
    gl.uniform3fv(u.uFogCol, e.fog); gl.uniform2fv(u.uFog, e.fogRange); gl.uniform3fv(u.uOutlineCol, e.outline);
    gl.uniform1f(u.uTime, this.time); gl.uniform1f(u.uStill, e.still);
    this.drawCalls = 0; this.instances = 0;
    for (const m of this.meshes.values()) {
      if (!m.n) continue;
      gl.bindBuffer(gl.ARRAY_BUFFER, m.inst); gl.bufferSubData(gl.ARRAY_BUFFER, 0, m.data, 0, m.n * STRIDE);
    }
    gl.enable(gl.CULL_FACE);
    for (const pass of [0, 1]) {
      gl.uniform1f(u.uOutline, pass ? 0.028 : 0);
      gl.cullFace(pass ? gl.FRONT : gl.BACK);
      for (const m of this.meshes.values()) {
        if (!m.n || (pass && !m.outline)) continue;
        if (!m.cull) gl.disable(gl.CULL_FACE); else gl.enable(gl.CULL_FACE);
        gl.bindVertexArray(m.vao);
        if (m.idxType) gl.drawElementsInstanced(gl.TRIANGLES, m.count, m.idxType, 0, m.n);
        else gl.drawArraysInstanced(gl.TRIANGLES, 0, m.count, m.n);
        this.drawCalls++; if (!pass) this.instances += m.n;
      }
    }
    gl.cullFace(gl.BACK);
    for (const m of this.meshes.values()) m.n = 0;
    // FX
    gl.disable(gl.CULL_FACE); gl.depthMask(false); gl.enable(gl.BLEND);
    gl.useProgram(this.fxp.p); const fu = this.fxp.u;
    gl.uniformMatrix4fv(fu.uVP, false, this.vp);
    const v = this.view; gl.uniform3f(fu.uRight, v[0], v[4], v[8]); gl.uniform3f(fu.uUp, v[1], v[5], v[9]);
    for (const [k, B] of Object.entries(this.fxBuckets)) {
      if (!B.n) continue;
      if (k === 'add') gl.blendFunc(gl.SRC_ALPHA, gl.ONE); else gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);
      gl.bindBuffer(gl.ARRAY_BUFFER, B.inst); gl.bufferSubData(gl.ARRAY_BUFFER, 0, B.data, 0, B.n * FX_STRIDE);
      gl.bindVertexArray(B.vao); gl.drawArraysInstanced(gl.TRIANGLES, 0, 6, B.n); B.n = 0; this.drawCalls++;
    }
    gl.disable(gl.BLEND); gl.depthMask(true); gl.bindVertexArray(null);
  }

  project(x, y, z) { // world -> CSS pixels
    const m = this.vp; const cx = m[0] * x + m[4] * y + m[8] * z + m[12], cy = m[1] * x + m[5] * y + m[9] * z + m[13], cw = m[3] * x + m[7] * y + m[11] * z + m[15];
    if (cw <= 0.1) return null;
    return [(cx / cw * 0.5 + 0.5) * this.canvas.clientWidth, (0.5 - cy / cw * 0.5) * this.canvas.clientHeight, cw];
  }
}

function invert(out, a) {
  const a00 = a[0], a01 = a[1], a02 = a[2], a03 = a[3], a10 = a[4], a11 = a[5], a12 = a[6], a13 = a[7], a20 = a[8], a21 = a[9], a22 = a[10], a23 = a[11], a30 = a[12], a31 = a[13], a32 = a[14], a33 = a[15];
  const b00 = a00 * a11 - a01 * a10, b01 = a00 * a12 - a02 * a10, b02 = a00 * a13 - a03 * a10, b03 = a01 * a12 - a02 * a11, b04 = a01 * a13 - a03 * a11, b05 = a02 * a13 - a03 * a12,
    b06 = a20 * a31 - a21 * a30, b07 = a20 * a32 - a22 * a30, b08 = a20 * a33 - a23 * a30, b09 = a21 * a32 - a22 * a31, b10 = a21 * a33 - a23 * a31, b11 = a22 * a33 - a23 * a32;
  let det = b00 * b11 - b01 * b10 + b02 * b09 + b03 * b08 - b04 * b07 + b05 * b06; if (!det) return out; det = 1 / det;
  out[0] = (a11 * b11 - a12 * b10 + a13 * b09) * det; out[1] = (a02 * b10 - a01 * b11 - a03 * b09) * det; out[2] = (a31 * b05 - a32 * b04 + a33 * b03) * det; out[3] = (a22 * b04 - a21 * b05 - a23 * b03) * det;
  out[4] = (a12 * b08 - a10 * b11 - a13 * b07) * det; out[5] = (a00 * b11 - a02 * b08 + a03 * b07) * det; out[6] = (a32 * b02 - a30 * b05 - a33 * b01) * det; out[7] = (a20 * b05 - a22 * b02 + a23 * b01) * det;
  out[8] = (a10 * b10 - a11 * b08 + a13 * b06) * det; out[9] = (a01 * b08 - a00 * b10 - a03 * b06) * det; out[10] = (a30 * b04 - a31 * b02 + a33 * b00) * det; out[11] = (a21 * b02 - a20 * b04 - a23 * b00) * det;
  out[12] = (a11 * b07 - a10 * b09 - a12 * b06) * det; out[13] = (a00 * b09 - a01 * b07 + a02 * b06) * det; out[14] = (a31 * b01 - a30 * b03 - a32 * b00) * det; out[15] = (a20 * b03 - a21 * b01 + a22 * b00) * det;
  return out;
}
