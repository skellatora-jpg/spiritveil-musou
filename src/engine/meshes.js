// Procedural, flat-shaded (anime/cel friendly) geometry generators.
// Every generator returns non-indexed triangles {pos, nrm} so faces stay crisp under the toon ramp.

function pushTri(P, N, a, b, c) {
  const ux = b[0] - a[0], uy = b[1] - a[1], uz = b[2] - a[2], vx = c[0] - a[0], vy = c[1] - a[1], vz = c[2] - a[2];
  let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx; const l = Math.hypot(nx, ny, nz) || 1; nx /= l; ny /= l; nz /= l;
  P.push(...a, ...b, ...c); N.push(nx, ny, nz, nx, ny, nz, nx, ny, nz);
}
function smoothTri(P, N, a, b, c, na, nb, nc) { P.push(...a, ...b, ...c); N.push(...na, ...nb, ...nc); }
const out = (P, N) => ({ pos: new Float32Array(P), nrm: new Float32Array(N) });

export function box(w = 1, h = 1, d = 1, oy = 0) {
  const x = w / 2, z = d / 2, y0 = oy - h / 2, y1 = oy + h / 2; const P = [], N = [];
  const v = [[-x, y0, -z], [x, y0, -z], [x, y1, -z], [-x, y1, -z], [-x, y0, z], [x, y0, z], [x, y1, z], [-x, y1, z]];
  const f = [[4, 5, 6, 7], [1, 0, 3, 2], [0, 4, 7, 3], [5, 1, 2, 6], [7, 6, 2, 3], [0, 1, 5, 4]];
  for (const q of f) { pushTri(P, N, v[q[0]], v[q[1]], v[q[2]]); pushTri(P, N, v[q[0]], v[q[2]], v[q[3]]); }
  return out(P, N);
}

// Cylinder / cone / frustum along +Y from y=0..h (oy shifts)
export function cyl(r0 = 0.5, r1 = 0.5, h = 1, seg = 8, oy = 0, caps = true, smooth = false) {
  const P = [], N = [];
  for (let i = 0; i < seg; i++) {
    const a0 = (i / seg) * Math.PI * 2, a1 = ((i + 1) / seg) * Math.PI * 2;
    const c0 = Math.cos(a0), s0 = Math.sin(a0), c1 = Math.cos(a1), s1 = Math.sin(a1);
    const b0 = [c0 * r0, oy, s0 * r0], b1 = [c1 * r0, oy, s1 * r0], t0 = [c0 * r1, oy + h, s0 * r1], t1 = [c1 * r1, oy + h, s1 * r1];
    if (smooth) { const sl = (r0 - r1) / h; const n0 = norm([c0, sl, s0]), n1 = norm([c1, sl, s1]);
      smoothTri(P, N, b0, t0, t1, n0, n0, n1); smoothTri(P, N, b0, t1, b1, n0, n1, n1);
    } else { pushTri(P, N, b0, t0, t1); pushTri(P, N, b0, t1, b1); }
    if (caps) { if (r1 > 0) pushTri(P, N, [0, oy + h, 0], t1, t0); if (r0 > 0) pushTri(P, N, [0, oy, 0], b0, b1); }
  }
  return out(P, N);
}
const norm = (v) => { const l = Math.hypot(...v) || 1; return [v[0] / l, v[1] / l, v[2] / l]; };

export function sphere(r = 0.5, seg = 10, rings = 7, oy = 0, smooth = true, squashY = 1) {
  const P = [], N = []; const pt = (i, j) => { const th = (j / rings) * Math.PI, ph = (i / seg) * Math.PI * 2;
    return [Math.sin(th) * Math.cos(ph) * r, Math.cos(th) * r * squashY + oy, Math.sin(th) * Math.sin(ph) * r]; };
  const nn = (p) => norm([p[0], (p[1] - oy) / (squashY * squashY), p[2]]);
  for (let j = 0; j < rings; j++) for (let i = 0; i < seg; i++) {
    const a = pt(i, j), b = pt(i + 1, j), c = pt(i + 1, j + 1), d = pt(i, j + 1);
    if (smooth) { if (j) smoothTri(P, N, a, b, c, nn(a), nn(b), nn(c)); if (j < rings - 1) smoothTri(P, N, a, c, d, nn(a), nn(c), nn(d)); }
    else { if (j) pushTri(P, N, a, b, c); if (j < rings - 1) pushTri(P, N, a, c, d); }
  }
  return out(P, N);
}

export function octa(r = 0.5, h = 1.2) { // crystal / shard
  const P = [], N = []; const t = [0, h, 0], b = [0, -h, 0]; const m = [[r, 0, 0], [0, 0, r], [-r, 0, 0], [0, 0, -r]];
  for (let i = 0; i < 4; i++) { const a = m[i], c = m[(i + 1) % 4]; pushTri(P, N, t, c, a); pushTri(P, N, b, a, c); }
  return out(P, N);
}

export function blade(len = 1, w = 0.1, th = 0.03, curve = 0) { // tapering blade along +Y, slight curve along +Z
  const P = [], N = []; const seg = 6;
  for (let i = 0; i < seg; i++) {
    const y0 = (i / seg) * len, y1 = ((i + 1) / seg) * len; const w0 = w * (1 - (i / seg) * 0.55), w1 = i === seg - 1 ? 0 : w * (1 - ((i + 1) / seg) * 0.55);
    const z0 = curve * (i / seg) ** 2, z1 = curve * ((i + 1) / seg) ** 2;
    const A = [-th, y0, z0], B = [th, y0, z0], C = [th, y1, z1], D = [-th, y1, z1], E = [0, y0, z0 + w0], F = [0, y1, z1 + w1];
    pushTri(P, N, A, E, F); pushTri(P, N, A, F, D); pushTri(P, N, E, B, C); pushTri(P, N, E, C, F); pushTri(P, N, B, A, D); pushTri(P, N, B, D, C);
  }
  return out(P, N);
}

export function plane(w = 1, d = 1) { const x = w / 2, z = d / 2; const P = [], N = [];
  pushTri(P, N, [-x, 0, z], [x, 0, z], [x, 0, -z]); pushTri(P, N, [-x, 0, z], [x, 0, -z], [-x, 0, -z]); return out(P, N); }

export function torus(R = 0.5, r = 0.08, seg = 16, tseg = 5) {
  const P = [], N = []; const pt = (i, j) => { const u = (i / seg) * Math.PI * 2, v = (j / tseg) * Math.PI * 2;
    return [(R + r * Math.cos(v)) * Math.cos(u), r * Math.sin(v), (R + r * Math.cos(v)) * Math.sin(u)]; };
  for (let i = 0; i < seg; i++) for (let j = 0; j < tseg; j++) { const a = pt(i, j), b = pt(i + 1, j), c = pt(i + 1, j + 1), d = pt(i, j + 1); pushTri(P, N, a, b, c); pushTri(P, N, a, c, d); }
  return out(P, N);
}

export function wing(len = 2, w = 0.8) { // flat feathered wing fan
  const P = [], N = []; const f = 5;
  for (let i = 0; i < f; i++) { const a = -0.2 + i * 0.28; const L = len * (1 - i * 0.12);
    const tip = [Math.cos(a) * L, Math.sin(a) * L, 0]; const b0 = [0, 0, 0.02], b1 = [Math.cos(a + 0.28) * L * 0.4, Math.sin(a + 0.28) * L * 0.4, 0];
    pushTri(P, N, b0, tip, b1); pushTri(P, N, b0, b1, tip); }
  return out(P, N);
}

// Terrain: heightFn(x,z) and colorFn(x,z,h) -> [r,g,b]; flat shaded via faceted triangles + vertex colors
export function terrain(size, res, heightFn, colorFn) {
  const P = [], N = [], C = []; const step = size / res, h0 = -size / 2;
  const H = []; for (let j = 0; j <= res; j++) { H[j] = []; for (let i = 0; i <= res; i++) H[j][i] = heightFn(h0 + i * step, h0 + j * step); }
  for (let j = 0; j < res; j++) for (let i = 0; i < res; i++) {
    const x0 = h0 + i * step, z0 = h0 + j * step, x1 = x0 + step, z1 = z0 + step;
    const a = [x0, H[j][i], z0], b = [x1, H[j][i + 1], z0], c = [x1, H[j + 1][i + 1], z1], d = [x0, H[j + 1][i], z1];
    const tris = (i + j) % 2 ? [[a, d, c], [a, c, b]] : [[a, d, b], [b, d, c]];
    for (const t of tris) { pushTri(P, N, t[0], t[1], t[2]); const cx = (t[0][0] + t[1][0] + t[2][0]) / 3, cz = (t[0][2] + t[1][2] + t[2][2]) / 3, ch = (t[0][1] + t[1][1] + t[2][1]) / 3;
      const col = colorFn(cx, cz, ch); C.push(...col, ...col, ...col); }
  }
  return { pos: new Float32Array(P), nrm: new Float32Array(N), col: new Float32Array(C) };
}

export function merge(...geos) { // merge {pos,nrm} geometries (optionally translated via geo.t)
  const P = [], N = [];
  for (const g of geos) { const t = g.t || [0, 0, 0]; for (let i = 0; i < g.pos.length; i += 3) { P.push(g.pos[i] + t[0], g.pos[i + 1] + t[1], g.pos[i + 2] + t[2]); } N.push(...g.nrm); }
  return out(P, N);
}
export const at = (g, x, y, z) => ({ ...g, t: [x, y, z] });

// Standard mesh library registered on the renderer
export function registerLibrary(r) {
  const L = {
    box: box(1, 1, 1, 0.5),          // unit box sitting on y=0
    cube: box(1, 1, 1, 0),           // centered
    limb: cyl(0.5, 0.42, 1, 7, -1, true, false), // hangs downward from joint (y 0..-1)
    torso: cyl(0.42, 0.5, 1, 8, 0, true, false),
    head: sphere(0.5, 12, 8, 0, true),
    ball: sphere(0.5, 10, 7, 0, true),
    cone: cyl(0.5, 0, 1, 8, 0, true),
    coneS: cyl(0.5, 0, 1, 10, 0, true, true),
    cylinder: cyl(0.5, 0.5, 1, 10, 0, true),
    disk: cyl(0.5, 0.5, 0.05, 16, 0, true),
    skirt: cyl(0.35, 0.62, 1, 10, -1, false),
    crystal: octa(0.5, 1),
    blade: blade(1, 0.12, 0.025, 0),
    sabre: blade(1, 0.1, 0.02, 0.18),
    great: blade(1, 0.22, 0.05, 0),
    ring: torus(0.5, 0.07, 18, 5),
    wing: wing(2, 0.8),
    plane: plane(1, 1),
  };
  for (const [k, g] of Object.entries(L)) r.addMesh(k, g, { cap: 512, cull: !['wing', 'skirt', 'plane', 'ring', 'blade', 'sabre', 'great'].includes(k) });
  for (const m of r.meshes.values()) if (!m.cull) m.outline = false;
}
