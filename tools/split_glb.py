#!/usr/bin/env python3
"""Turn a (shrunken) Meshy GLB into a game prop set: one mesh node per separate object, each standing on
its own origin, with a plain matte material. A sheet of 24 trees becomes 24 variants in one file.

Usage: split_glb.py <in.glb> <out.glb> [--gap 0.02] [--min 0.02] [--single]
  --gap     objects closer than this fraction of the sheet's size count as one object
  --min     drop fragments smaller than this fraction of the sheet's size
  --single  keep everything as one object (just recentre and fix the material)
"""
import json, struct, sys
import numpy as np
src, out = sys.argv[1:3]
arg = lambda k, d: float(sys.argv[sys.argv.index(k) + 1]) if k in sys.argv else d
gap, minsz, single = arg('--gap', 0.004), arg('--min', 0.02), '--single' in sys.argv
foot = arg('--foot', 0.12)
b = open(src, 'rb').read(); ln = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + ln]); B = b[28 + ln:]
def read(i, dt, n):
    a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]
    return np.frombuffer(B, dt, a['count'] * n, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(a['count'], n).copy()
pr = J['meshes'][0]['primitives'][0]
P = read(pr['attributes']['POSITION'], np.float32, 3); N = read(pr['attributes']['NORMAL'], np.float32, 3)
UV = read(pr['attributes']['TEXCOORD_0'], np.float32, 2); F = read(pr['indices'], np.uint32, 1).reshape(-1, 3)
size = float((P.max(0) - P.min(0)).max())
if single:
    groups = [np.arange(len(F))]
else:
    # connected pieces, joined through vertices that share a position
    key = np.round(P * 20000).astype(np.int64); _, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.reshape(-1)
    parent = np.arange(inv.max() + 1)
    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]; x = parent[x]
        return x
    for a, c in ((0, 1), (1, 2)):
        for u, v in zip(inv[F[:, a]], inv[F[:, c]]):
            ru, rv = find(u), find(v)
            if ru != rv: parent[ru] = rv
    root = np.array([find(x) for x in inv[F[:, 0]]])
    comps = {}
    for fi, r in enumerate(root): comps.setdefault(r, []).append(fi)
    # Canopies overlap but trunks and feet do not: find the separate footprints near the ground, then give
    # every connected piece to the footprint nearest its own lowest point.
    from scipy import ndimage
    from scipy.spatial import cKDTree
    ax = [0, 1] if '--xy' in sys.argv else [0, 2]          # --xy: the objects are laid out like a picture, up the Y axis
    lo = P.min(0); H = P[:, 1].max() - lo[1]; R = 320
    low = P if '--xy' in sys.argv else P[P[:, 1] < lo[1] + foot * H]
    ij = np.clip(((low[:, ax] - lo[ax]) / size * (R - 1)).astype(int), 0, R - 1)
    img = np.zeros((R, R), bool); img[ij[:, 0], ij[:, 1]] = True
    it = int(round(gap * R))
    if it > 0:
        img = ndimage.binary_dilation(img, iterations=it)
    lab, nlab = ndimage.label(img, structure=np.ones((3, 3)))
    px = np.argwhere(lab > 0); tree = cKDTree(px); labs = lab[px[:, 0], px[:, 1]]
    groups_d = {}
    for r, fl in comps.items():
        pts = P[np.unique(F[fl].reshape(-1))]
        base = pts.mean(0) if '--xy' in sys.argv else pts[pts[:, 1] <= pts[:, 1].min() + 0.02 * H].mean(0)
        q = np.clip((base[ax] - lo[ax]) / size * (R - 1), 0, R - 1)
        _, k = tree.query(q); groups_d.setdefault(int(labs[k]), []).extend(fl)
    boxes = []
    for l, fl in groups_d.items():
        pts = P[F[fl].reshape(-1)]
        if (pts.max(0) - pts.min(0)).max() >= minsz * size:
            boxes.append([pts[:, ax].min(0), pts[:, ax].max(0), fl])
    boxes.sort(key=lambda t: (round(float((t[0][1] + t[1][1]) * 0.5) / (size * 0.1)), float(t[0][0])))
    groups = [np.array(t[2]) for t in boxes]
chunks = []; views = []; accs = []
def add(arr, typ, comp, target=None, mm=False):
    raw = arr.tobytes(); off = sum(len(c) for c in chunks); chunks.append(raw + b'\0' * (-len(raw) % 4))
    v = {'buffer': 0, 'byteOffset': off, 'byteLength': len(raw)}
    if target: v['target'] = target
    views.append(v); a = {'bufferView': len(views) - 1, 'componentType': comp, 'count': len(arr) if arr.ndim > 1 else arr.size, 'type': typ}
    if mm: a['min'] = arr.min(0).tolist(); a['max'] = arr.max(0).tolist()
    accs.append(a); return len(accs) - 1
meshes = []; nodes = []
for gi, fl in enumerate(groups):
    f = F[fl]; used, re = np.unique(f.reshape(-1), return_inverse=True)
    p = P[used].copy(); c = (p.min(0) + p.max(0)) * 0.5; p[:, 0] -= c[0]; p[:, 2] -= c[2]; p[:, 1] -= p[:, 1].min()
    meshes.append({'primitives': [{'attributes': {'POSITION': add(p, 'VEC3', 5126, 34962, True), 'NORMAL': add(N[used], 'VEC3', 5126, 34962),
                   'TEXCOORD_0': add(UV[used], 'VEC2', 5126, 34962)}, 'indices': add(re.astype(np.uint32), 'SCALAR', 5125, 34963), 'material': 0}]})
    nodes.append({'mesh': gi, 'name': 'piece%02d' % gi})
# colour texture only; matte
ti = J['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']; im = J['images'][J['textures'][ti]['source']]
v = J['bufferViews'][im['bufferView']]; raw = B[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]
off = sum(len(c) for c in chunks); chunks.append(raw + b'\0' * (-len(raw) % 4)); views.append({'buffer': 0, 'byteOffset': off, 'byteLength': len(raw)})
bn = b''.join(chunks)
G = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': list(range(len(nodes)))}], 'nodes': nodes, 'meshes': meshes,
     'materials': [{'pbrMetallicRoughness': {'baseColorTexture': {'index': 0}, 'metallicFactor': 0.0, 'roughnessFactor': 0.9}, 'doubleSided': True}],
     'textures': [{'source': 0}], 'images': [{'bufferView': len(views) - 1, 'mimeType': im.get('mimeType', 'image/jpeg')}],
     'accessors': accs, 'bufferViews': views, 'buffers': [{'byteLength': len(bn)}]}
js = json.dumps(G, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
with open(out, 'wb') as fh:
    fh.write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(bn))); fh.write(struct.pack('<II', len(js), 0x4E4F534A)); fh.write(js)
    fh.write(struct.pack('<II', len(bn), 0x004E4942)); fh.write(bn)
print(out.split('/')[-1], len(groups), 'pieces', (28 + len(js) + len(bn)) // 1024, 'KB')
