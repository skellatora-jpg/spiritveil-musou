#!/usr/bin/env python3
"""Cut a heavy static Meshy GLB down to game size: fewer triangles, smaller textures, feet on the ground.

Usage: shrink_glb.py <in.glb> <out.glb> [--tris 40000] [--tex 2048]
Needs: pip install pyfqmr scipy pillow numpy
"""
import json, struct, sys, io
import numpy as np, pyfqmr
from scipy.spatial import cKDTree
from PIL import Image

src, out = sys.argv[1:3]
tris = int(sys.argv[sys.argv.index('--tris') + 1]) if '--tris' in sys.argv else 40000
tex = int(sys.argv[sys.argv.index('--tex') + 1]) if '--tex' in sys.argv else 2048
b = open(src, 'rb').read(); ln = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + ln]); B = b[28 + ln:]
CT = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}; NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
def read(i):
    a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]; n = NC[a['type']]; dt = np.dtype(CT[a['componentType']])
    st = v.get('byteOffset', 0) + a.get('byteOffset', 0); stride = v.get('byteStride') or dt.itemsize * n
    raw = np.frombuffer(B, np.uint8, stride * (a['count'] - 1) + dt.itemsize * n, st)
    if stride == dt.itemsize * n: return raw.view(dt).reshape(a['count'], n).copy()
    return np.lib.stride_tricks.as_strided(raw, (a['count'], dt.itemsize * n), (stride, 1)).copy().view(dt).reshape(a['count'], n)
prim = J['meshes'][0]['primitives'][0]
P = read(prim['attributes']['POSITION']).astype(np.float64); UV = read(prim['attributes']['TEXCOORD_0']).astype(np.float32); F = read(prim['indices']).reshape(-1, 3).astype(np.int64)
if len(F) <= tris:
    V = P.copy(); UV2 = UV; F2 = F.astype(np.uint32)            # already light enough: leave the mesh alone
else:
    # weld the UV-split vertices so the mesh is one skin, simplify that, then put UVs back per corner
    key = np.round(P * 20000).astype(np.int64); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    PW = P[first]; FW = inv.reshape(-1)[F]; FW = FW[(FW[:, 0] != FW[:, 1]) & (FW[:, 1] != FW[:, 2]) & (FW[:, 0] != FW[:, 2])]
    s = pyfqmr.Simplify(); s.setMesh(PW, FW); s.simplify_mesh(target_count=tris, aggressiveness=5, preserve_border=False, verbose=False)
    VS, FS, _ = s.getMesh(); VS = np.asarray(VS); FS = np.asarray(FS, np.int64)
    tree = cKDTree(P)
    cen = VS[FS].mean(1); _, cn = tree.query(cen); uvc = UV[cn]                       # which UV island each face sits in
    corners = VS[FS.reshape(-1)]; dd, nn = tree.query(corners, k=8)
    ok = dd <= dd[:, :1] * 1.5 + 1e-5
    du = np.linalg.norm(UV[nn] - np.repeat(uvc, 3, 0)[:, None, :], axis=2); du[~ok] = 1e9
    pick = nn[np.arange(len(nn)), du.argmin(1)]; cuv = UV[pick]
    # a triangle whose corners landed on different UV islands would smear a streak of the atlas across itself:
    # give it one flat colour from its own middle instead
    c3 = cuv.reshape(-1, 3, 2); spread = np.maximum(np.linalg.norm(c3[:, 0] - c3[:, 1], axis=1), np.maximum(np.linalg.norm(c3[:, 1] - c3[:, 2], axis=1), np.linalg.norm(c3[:, 0] - c3[:, 2], axis=1)))
    bad = spread > 0.04; c3[bad] = uvc[bad][:, None, :]; cuv = c3.reshape(-1, 2)
    print('flat-coloured', int(bad.sum()), 'of', len(bad), 'triangles that straddled a seam')
    ck = np.concatenate([FS.reshape(-1, 1), np.round(cuv * 8192).astype(np.int64)], 1)
    _, uf, uinv = np.unique(ck, axis=0, return_index=True, return_inverse=True)
    V = VS[FS.reshape(-1)[uf]].copy(); UV2 = cuv[uf].astype(np.float32); F2 = uinv.reshape(-1, 3).astype(np.uint32)
V[:, 1] -= V[:, 1].min()                       # stand it on the ground
fn = np.cross(V[F2[:, 1]] - V[F2[:, 0]], V[F2[:, 2]] - V[F2[:, 0]]); N = np.zeros_like(V)
for k in range(3): np.add.at(N, F2[:, k], fn)
N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
chunks = []; views = []; accs = []
def add(arr, typ, comp, target=None, mm=False):
    raw = arr.tobytes(); off = sum(len(c) for c in chunks); chunks.append(raw + b'\0' * (-len(raw) % 4))
    v = {'buffer': 0, 'byteOffset': off, 'byteLength': len(raw)}
    if target: v['target'] = target
    views.append(v); a = {'bufferView': len(views) - 1, 'componentType': comp, 'count': len(arr) if arr.ndim > 1 else arr.size, 'type': typ}
    if mm: a['min'] = arr.min(0).tolist(); a['max'] = arr.max(0).tolist()
    accs.append(a); return len(accs) - 1
ip = add(V.astype(np.float32), 'VEC3', 5126, 34962, True); inn = add(N.astype(np.float32), 'VEC3', 5126, 34962); iu = add(UV2, 'VEC2', 5126, 34962)
ii = add(F2.reshape(-1), 'SCALAR', 5125, 34963)
images = []
for im in J['images']:
    v = J['bufferViews'][im['bufferView']]; pic = Image.open(io.BytesIO(B[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]))
    if max(pic.size) > tex: pic = pic.resize((tex, tex), Image.LANCZOS)
    buf = io.BytesIO(); pic.convert('RGB').save(buf, 'JPEG', quality=90); raw = buf.getvalue()
    off = sum(len(c) for c in chunks); chunks.append(raw + b'\0' * (-len(raw) % 4)); views.append({'buffer': 0, 'byteOffset': off, 'byteLength': len(raw)})
    images.append({'bufferView': len(views) - 1, 'mimeType': 'image/jpeg'})
bn = b''.join(chunks)
G = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'mesh': 0, 'name': 'model'}],
     'meshes': [{'primitives': [{'attributes': {'POSITION': ip, 'NORMAL': inn, 'TEXCOORD_0': iu}, 'indices': ii, 'material': 0}]}],
     'materials': J['materials'], 'textures': J['textures'], 'images': images, 'samplers': J.get('samplers', []),
     'accessors': accs, 'bufferViews': views, 'buffers': [{'byteLength': len(bn)}]}
js = json.dumps(G, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
with open(out, 'wb') as f:
    f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(bn))); f.write(struct.pack('<II', len(js), 0x4E4F534A)); f.write(js)
    f.write(struct.pack('<II', len(bn), 0x004E4942)); f.write(bn)
print('wrote', out, len(V), 'verts', len(F2), 'tris', (28 + len(js) + len(bn)) // 1024, 'KB', 'size', (V.max(0) - V.min(0)).round(2).tolist())
