#!/usr/bin/env python3
"""Clean up a Meshy weapon GLB for use as a hand prop.

Usage: prep_weapon.py <in.glb> <out.glb> <grip> <grip_frac> <length_m> [copies]
  grip:      near_widest  (swords: the grip sits next to the crossguard, the widest slice)
             far_widest   (spears, hammers: the grip is at the far end from the head)
             center       (bows)
  grip_frac: how far along the length from that end the hand goes (0..1)
  length_m:  final length in metres

copies: how many crossed duplicates Meshy put in the file (only one is kept). The result points along +Y with the grip at the origin, untextured.
"""
import json, struct, sys
import numpy as np

sys.path.insert(0, __file__.rsplit('/', 1)[0])
from bake_vat import load_glb, acc


def components(nv, tris, pos):
    # weld by position first so a seam doesn't split a piece
    key = np.round(pos / 1e-4).astype(np.int64)
    _, weld = np.unique(key, axis=0, return_inverse=True)
    weld = weld.reshape(-1)
    parent = np.arange(weld.max() + 1)
    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]; a = parent[a]
        return a
    for t in tris:
        a, b, c = find(weld[t[0]]), find(weld[t[1]]), find(weld[t[2]])
        parent[b] = a; parent[find(c)] = a
    roots = np.array([find(weld[i]) for i in range(nv)])
    return roots


def write_glb(path, P, N, I):
    P = P.astype(np.float32); N = N.astype(np.float32); I = I.astype(np.uint32).reshape(-1)
    blob = P.tobytes() + N.tobytes() + I.tobytes()
    j = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'mesh': 0, 'name': 'weapon'}],
         'meshes': [{'primitives': [{'attributes': {'POSITION': 0, 'NORMAL': 1}, 'indices': 2}]}],
         'buffers': [{'byteLength': len(blob)}],
         'bufferViews': [{'buffer': 0, 'byteOffset': 0, 'byteLength': P.nbytes},
                         {'buffer': 0, 'byteOffset': P.nbytes, 'byteLength': N.nbytes},
                         {'buffer': 0, 'byteOffset': P.nbytes + N.nbytes, 'byteLength': I.nbytes}],
         'accessors': [{'bufferView': 0, 'componentType': 5126, 'count': len(P), 'type': 'VEC3', 'min': P.min(0).tolist(), 'max': P.max(0).tolist()},
                       {'bufferView': 1, 'componentType': 5126, 'count': len(N), 'type': 'VEC3'},
                       {'bufferView': 2, 'componentType': 5125, 'count': len(I), 'type': 'SCALAR'}]}
    js = json.dumps(j).encode()
    js += b' ' * (-len(js) % 4); blob += b'\0' * (-len(blob) % 4)
    with open(path, 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob)))
        f.write(struct.pack('<II', len(js), 0x4E4F534A)); f.write(js)
        f.write(struct.pack('<II', len(blob), 0x004E4942)); f.write(blob)


def main():
    src, dst, grip, frac, length = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4]), float(sys.argv[5])
    copies = int(sys.argv[6]) if len(sys.argv) > 6 else 1
    j, b = load_glb(src)
    prim = j['meshes'][0]['primitives'][0]
    P = acc(j, b, prim['attributes']['POSITION']).astype(np.float64)
    N = acc(j, b, prim['attributes']['NORMAL']).astype(np.float64) if 'NORMAL' in prim['attributes'] else np.zeros_like(P)
    I = acc(j, b, prim['indices']).reshape(-1, 3).astype(np.int64)
    roots = components(len(P), I, P)
    # describe every piece: centroid, main direction, length
    pieces = []
    for r in np.unique(roots):
        vs = np.where(roots == r)[0]
        if len(vs) < 3: continue
        q = P[vs] - P[vs].mean(0)
        d = np.linalg.svd(q, full_matrices=False)[2][0] if len(vs) > 3 else np.array([0, 1, 0.0])
        pieces.append((r, P[vs].mean(0), d, np.ptp(q @ d), vs))
    # Meshy may return several crossed copies "for display": find one line per copy (the longest
    # pieces with distinct directions), give every piece to its nearest line, keep the first group.
    seeds = []
    for pc in sorted(pieces, key=lambda x: -x[3]):
        if all(abs(np.dot(pc[2], sd[2])) < 0.95 for sd in seeds):
            seeds.append(pc)
        if len(seeds) == copies:
            break
    keep = np.zeros(len(P), bool)
    for r, c, d, ext, vs in pieces:
        def dist(sd):
            rel = c - sd[1]
            return np.linalg.norm(rel - np.dot(rel, sd[2]) * sd[2])
        if min(range(len(seeds)), key=lambda k: dist(seeds[k])) == 0:
            keep[vs] = True
    remap = -np.ones(len(P), np.int64); remap[keep] = np.arange(keep.sum())
    tri = I[keep[I].all(1)]
    P = P[keep]; N = N[keep]; tri = remap[tri]
    # long axis -> +Y
    c = P.mean(0); q = P - c
    axes = np.linalg.svd(q, full_matrices=False)[2]
    R = np.stack([axes[1], axes[0], np.cross(axes[1], axes[0])])   # rows: new X, Y, Z
    q = q @ R.T; N = N @ R.T
    y = q[:, 1]; lo, hi = y.min(), y.max()
    bins = np.linspace(lo, hi, 25); widths = []
    for k in range(24):
        m = (y >= bins[k]) & (y <= bins[k + 1])
        widths.append(np.ptp(q[m][:, [0, 2]], axis=0).max() if m.sum() > 2 else 0)
    wi = int(np.argmax(widths)); wide_y = (bins[wi] + bins[wi + 1]) / 2
    if grip == 'center':
        end = lo; sign = 1.0
    else:
        near_lo = abs(wide_y - lo) < abs(hi - wide_y)
        start_lo = near_lo if grip == 'near_widest' else not near_lo
        end, sign = (lo, 1.0) if start_lo else (hi, -1.0)
    if sign < 0:   # flip so the grip end is at the bottom
        q[:, 1] *= -1; q[:, 2] *= -1; N[:, 1] *= -1; N[:, 2] *= -1; end = -end
    s = length / (hi - lo)
    q *= s
    gy = (end * s) + frac * length
    q[:, 1] -= gy
    q[:, 0] -= q[:, 0].mean(); q[:, 2] -= q[:, 2].mean()
    if sign < 0: tri = tri[:, ::-1]
    write_glb(dst, q, N, tri)
    print(f'{dst}: kept {keep.sum()} of {len(keep)} verts, length {length} m, y {q[:,1].min():.2f}..{q[:,1].max():.2f}')


if __name__ == '__main__':
    main()
