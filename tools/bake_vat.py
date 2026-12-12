#!/usr/bin/env python3
"""Bake a rigged GLB's animations into vertex animation textures (VAT) for crowd rendering.

Usage: bake_vat.py <in.glb> <out_dir> [--fps 20] [--weapon sword|none]

Writes to out_dir:
  vat_pos.bin   float16 RGB, width = vertex count, height = total frames (row = frame)
  vat_nrm.bin   uint8 RGB normals (0..255 -> -1..1), same layout
  mesh.bin      rest mesh: uv (f32x2), indices (u32), per surface
  vat.json      sizes, clip table {name: [start_row, frames, fps, loop]}, surfaces, bounds
  albedo.png    the body texture (copied out of the GLB)

The game loads these with FileAccess (no import step) and draws every soldier with one
MultiMesh; the shader reads the vertex's position for the unit's current frame.
Horizontal hip motion is removed, same as CharModel does for heroes.
"""
import json, struct, sys, os
import numpy as np


def load_glb(p):
    b = open(p, 'rb').read()
    off = 12; j = None; binc = b''
    while off < len(b):
        ln, typ = struct.unpack('<II', b[off:off + 8]); c = b[off + 8:off + 8 + ln]
        if typ == 0x4E4F534A: j = json.loads(c)
        elif typ == 0x004E4942: binc = c
        off += 8 + ln
    return j, binc


CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}


def acc(j, b, i):
    a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
    dt = np.dtype(CT[a['componentType']]); n = NC[a['type']]
    start = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    stride = bv.get('byteStride', 0)
    if stride and stride != dt.itemsize * n:
        raw = np.frombuffer(b, np.uint8, count=stride * a['count'], offset=start).reshape(a['count'], stride)
        arr = raw[:, :dt.itemsize * n].copy().view(dt).reshape(a['count'], n)
    else:
        arr = np.frombuffer(b, dt, count=a['count'] * n, offset=start).reshape(a['count'], n).copy()
    if a.get('normalized'):
        arr = arr.astype(np.float32) / np.iinfo(dt).max
    return arr


def quat_mat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def trs(t, r, s):
    m = np.eye(4); m[:3, :3] = quat_mat(r) * np.array(s)[None, :]; m[:3, 3] = t
    return m


def slerp(a, b, t):
    d = np.dot(a, b)
    if d < 0: b = -b; d = -d
    if d > 0.9995:
        r = a + t * (b - a); return r / np.linalg.norm(r)
    th = np.arccos(d); s = np.sin(th)
    return (np.sin((1 - t) * th) * a + np.sin(t * th) * b) / s


def sample(times, vals, t, rot):
    if t <= times[0]: return vals[0]
    if t >= times[-1]: return vals[-1]
    i = np.searchsorted(times, t) - 1
    k = (t - times[i]) / max(1e-6, times[i + 1] - times[i])
    return slerp(vals[i], vals[i + 1], k) if rot else vals[i] * (1 - k) + vals[i + 1] * k


def sword_mesh():
    """A short arming sword built along +Y (grip at origin), metres."""
    v = []; f = []
    def box(cx, cy, cz, sx, sy, sz, taper=1.0):
        base = len(v)
        for dy in (-0.5, 0.5):
            w = 1.0 if dy < 0 else taper
            for dx in (-0.5, 0.5):
                for dz in (-0.5, 0.5):
                    v.append((cx + dx * sx * w, cy + dy * sy, cz + dz * sz * w))
        for a, b2, c, d in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            f.append((base + a, base + b2, base + c)); f.append((base + a, base + c, base + d))
    box(0, 0.02, 0, 0.035, 0.16, 0.035)          # grip
    box(0, 0.11, 0, 0.2, 0.03, 0.05)             # crossguard
    box(0, 0.47, 0, 0.06, 0.7, 0.012, 0.25)      # blade, tapering to a point
    return np.array(v, np.float32), np.array(f, np.uint32)


def _boxes(parts):
    v = []; f = []
    for (cx, cy, cz, sx, sy, sz) in parts:
        base = len(v)
        for dy in (-0.5, 0.5):
            for dx in (-0.5, 0.5):
                for dz in (-0.5, 0.5):
                    v.append((cx + dx * sx, cy + dy * sy, cz + dz * sz))
        for a, b2, c, d in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            f.append((base + a, base + b2, base + c)); f.append((base + a, base + c, base + d))
    return np.array(v, np.float32), np.array(f, np.uint32)


def bow_mesh():
    """A recurve-ish bow held at the middle: limbs curve back along -Z, string in front. Grip at origin, +Y up the limb."""
    parts = [(0, 0, 0, 0.04, 0.14, 0.045)]
    n = 7
    for side in (-1, 1):
        for i in range(n):
            t0 = (i + 0.5) / n
            y = side * (0.07 + t0 * 0.6)
            z = -0.16 * (t0 ** 1.6)
            parts.append((0, y, z, 0.03, 0.6 / n + 0.02, 0.035 * (1.0 - 0.5 * t0)))
    parts.append((0, 0, 0.05, 0.006, 1.34, 0.006))   # the string
    return _boxes(parts)


def sack_mesh():
    """A cloth bundle hanging from the fist, gripped at the knot."""
    return _boxes([(0, -0.02, 0, 0.05, 0.08, 0.05), (0, -0.2, 0, 0.26, 0.26, 0.2), (0, -0.33, 0, 0.2, 0.06, 0.16)])


def main():
    src, out = sys.argv[1], sys.argv[2]
    fps = 20.0
    weapon = 'sword'
    a = sys.argv[3:]
    if '--fps' in a: fps = float(a[a.index('--fps') + 1])
    if '--weapon' in a: weapon = a[a.index('--weapon') + 1]
    os.makedirs(out, exist_ok=True)
    j, b = load_glb(src)
    nodes = j['nodes']
    parent = {}
    for i, n in enumerate(nodes):
        for c in n.get('children', []): parent[c] = i
    rest = [(np.array(n.get('translation', [0, 0, 0]), float), np.array(n.get('rotation', [0, 0, 0, 1]), float),
             np.array(n.get('scale', [1, 1, 1]), float)) for n in nodes]
    skin = j['skins'][0]; joints = skin['joints']
    ibm = acc(j, b, skin['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1)
    mesh_node = next(i for i, n in enumerate(nodes) if 'mesh' in n)
    prim = j['meshes'][nodes[mesh_node]['mesh']]['primitives'][0]
    P = acc(j, b, prim['attributes']['POSITION']).astype(np.float64)
    N = acc(j, b, prim['attributes']['NORMAL']).astype(np.float64)
    UV = acc(j, b, prim['attributes']['TEXCOORD_0']).astype(np.float32)
    JN = acc(j, b, prim['attributes']['JOINTS_0']).astype(np.int64)
    W = acc(j, b, prim['attributes']['WEIGHTS_0']).astype(np.float64)
    W /= np.maximum(1e-8, W.sum(1, keepdims=True))
    IDX = acc(j, b, prim['indices']).astype(np.uint32).reshape(-1)
    # Meshy splits vertices wherever the shading normal breaks. The animation texture is one column per
    # vertex and a texture can be 16384 wide at most, so merge vertices that share a position and a UV.
    key = np.concatenate([np.round(P * 1e5), np.round(UV * 1e5)], 1).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.reshape(-1)
    if len(first) < len(P):
        Nsum = np.zeros((len(first), 3)); np.add.at(Nsum, inv, N)
        Nsum /= np.maximum(1e-9, np.linalg.norm(Nsum, axis=1, keepdims=True))
        print('merged', len(P), 'vertices down to', len(first))
        P, UV, JN, W, N = P[first], UV[first], JN[first], W[first], Nsum
        IDX = inv[IDX].astype(np.uint32)
    assert len(P) < 16300, 'too many vertices for an animation texture: %d' % len(P)
    hips = next(i for i, n in enumerate(nodes) if n.get('name', '').endswith('Hips'))
    hand = next(i for i, n in enumerate(nodes) if n.get('name', '').endswith('RightHand'))

    # weapon geometry, rigid on the right hand
    wv, wf = {'sword': sword_mesh, 'bow': bow_mesh, 'sack': sack_mesh}.get(weapon, lambda: (np.zeros((0, 3), np.float32), np.zeros((0, 3), np.uint32)))()

    def world_mats(pose):
        cache = {}
        def wm(i):
            if i in cache: return cache[i]
            m = trs(*pose[i]); p = parent.get(i)
            r = wm(p) @ m if p is not None else m
            cache[i] = r; return r
        return wm

    clips = {}; frames_p = []; frames_n = []; row = 0
    # weapon offset in the hand's space, found at rest: grip in the palm, blade along the forearm's outward axis
    rest_wm = world_mats(rest)
    hand_rest = rest_wm(hand)
    hand_scale = np.linalg.norm(hand_rest[:3, 0])
    # rotate the sword so +Y (blade) points along the hand's local +Z-ish thumb direction, then scale out the armature
    rot = np.array([[1, 0, 0, 0], [0, 0, -1, 0], [0, 1, 0, 0], [0, 0, 0, 1]], float)
    woff = np.eye(4); woff[:3, :3] = rot[:3, :3] / hand_scale; woff[:3, 3] = np.array([0.0, 0.08, 0.02]) / hand_scale
    for an in j.get('animations', []):
        name = an['name'].replace('_loop', '')
        loop = an['name'].endswith('_loop')
        ch = []
        length = 0.0
        for c in an['channels']:
            s = an['samplers'][c['sampler']]
            t = acc(j, b, s['input']).reshape(-1).astype(np.float64)
            v = acc(j, b, s['output']).astype(np.float64)
            ch.append((c['target']['node'], c['target']['path'], t, v)); length = max(length, t[-1])
        nf = max(2, int(round(length * fps)) + (0 if loop else 1))
        hip0 = None
        for fi in range(nf):
            tt = min(length, fi / fps)
            pose = [list(x) for x in rest]
            for node, path, t, v in ch:
                val = sample(t, v, tt, path == 'rotation')
                k = {'translation': 0, 'rotation': 1, 'scale': 2}[path]
                pose[node][k] = val
            if hip0 is None: hip0 = np.array(pose[hips][0])
            pose[hips][0] = np.array([hip0[0], pose[hips][0][1], hip0[2]])
            wm = world_mats(pose)
            M = np.stack([wm(jn) @ ibm[k] for k, jn in enumerate(joints)])      # (J,4,4)
            Mv = np.einsum('vk,vkij->vij', W, M[JN])                             # (V,4,4)
            pp = np.einsum('vij,vj->vi', Mv[:, :3, :3], P) + Mv[:, :3, 3]
            nn = np.einsum('vij,vj->vi', Mv[:, :3, :3], N)
            nn /= np.maximum(1e-8, np.linalg.norm(nn, axis=1, keepdims=True))
            if len(wv):
                HM = wm(hand) @ woff
                wp = wv @ HM[:3, :3].T + HM[:3, 3]
                pp = np.vstack([pp, wp]); nn = np.vstack([nn, np.tile([0, 1, 0], (len(wv), 1))])
            frames_p.append(pp.astype(np.float16)); frames_n.append(((nn * 0.5 + 0.5) * 255).clip(0, 255).astype(np.uint8))
        clips[name] = [row, nf, fps, loop]
        row += nf
        print(f'{name}: {nf} frames')
    pos = np.stack(frames_p); nrm = np.stack(frames_n)
    pos.tofile(os.path.join(out, 'vat_pos.bin')); nrm.tofile(os.path.join(out, 'vat_nrm.bin'))
    # mesh: body surface then weapon surface; vertex ids are implied by order
    nb = len(P)
    with open(os.path.join(out, 'mesh.bin'), 'wb') as fh:
        fh.write(UV.astype(np.float32).tobytes())
        fh.write(IDX.tobytes())
        fh.write((wf.reshape(-1) + nb).astype(np.uint32).tobytes())
    lo = pos.reshape(-1, 3).astype(np.float32).min(0); hi = pos.reshape(-1, 3).astype(np.float32).max(0)
    meta = {'verts': int(pos.shape[1]), 'body_verts': int(nb), 'frames': int(row), 'clips': clips,
            'body_indices': int(len(IDX)), 'weapon_indices': int(wf.size), 'weapon_kind': weapon, 'aabb': [lo.tolist(), hi.tolist()],
            'source': os.path.basename(src), 'fps': fps}
    json.dump(meta, open(os.path.join(out, 'vat.json'), 'w'), indent=1)
    # body texture
    img = j['images'][j['textures'][j['materials'][prim['material']]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]
    bv = j['bufferViews'][img['bufferView']]
    ext = 'png' if img.get('mimeType', 'image/png').endswith('png') else 'jpg'
    open(os.path.join(out, 'albedo.' + ext), 'wb').write(b[bv.get('byteOffset', 0):bv.get('byteOffset', 0) + bv['byteLength']])
    print('verts', pos.shape[1], 'frames', row, 'pos MB', pos.nbytes // 1048576, 'height', round(float(hi[1] - lo[1]), 2))


if __name__ == '__main__':
    main()
