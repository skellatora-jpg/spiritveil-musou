#!/usr/bin/env python3
"""Bring a freshly rigged Meshy soldier into the game.

Usage: adopt_rig.py <new_rig.glb> <donor.glb or -> <out.glb> [--tex 1024]
(pass - as the donor to only tidy a rig up, e.g. a quadruped that keeps its own clips)

- converts a centimetre armature (Armature scale 0.01) to metres
- renames Meshy's Running / Walking clips to run_loop / walk_loop
- copies every other clip from the donor (same Mixamo bone names): rotations as they are,
  hip travel scaled to the new hip height
- shrinks the embedded textures so the file stays small
"""
import json, struct, sys, io
import numpy as np
from PIL import Image

def load(p):
    b = open(p, 'rb').read(); off = 12; j = None; bn = b''
    while off < len(b):
        ln, typ = struct.unpack('<II', b[off:off + 8]); c = b[off + 8:off + 8 + ln]
        if typ == 0x4E4F534A: j = json.loads(c)
        elif typ == 0x004E4942: bn = c
        off += 8 + ln
    return j, bn

CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
def read(j, b, i):
    a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
    st = bv.get('byteOffset', 0) + a.get('byteOffset', 0); n = NC[a['type']]
    assert not bv.get('byteStride') or bv['byteStride'] == np.dtype(CT[a['componentType']]).itemsize * n
    return np.frombuffer(b, CT[a['componentType']], a['count'] * n, st).reshape(a['count'], n).copy()

new_p, donor_p, out_p = sys.argv[1:4]
tex = int(sys.argv[sys.argv.index('--tex') + 1]) if '--tex' in sys.argv else 1024
J, B = load(new_p); D, DB = load(donor_p) if donor_p != '-' else ({'nodes': [], 'animations': []}, b'')
views = [bytearray(B[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]) for v in J['bufferViews']]

def write(i, arr):
    a = J['accessors'][i]; v = views[a['bufferView']]; o = a.get('byteOffset', 0); raw = arr.astype(CT[a['componentType']]).tobytes()
    v[o:o + len(raw)] = raw
    if 'min' in a and a['type'] == 'VEC3':
        a['min'] = arr.min(0).tolist(); a['max'] = arr.max(0).tolist()

def add_accessor(arr, typ, minmax=False):
    views.append(bytearray(arr.astype(np.float32).tobytes())); J['bufferViews'].append({'buffer': 0, 'byteLength': len(views[-1])})
    a = {'bufferView': len(views) - 1, 'componentType': 5126, 'count': len(arr), 'type': typ}
    if minmax: a['min'] = [float(arr.min())]; a['max'] = [float(arr.max())]
    J['accessors'].append(a); return len(J['accessors']) - 1

# ---- centimetres to metres
names = {n.get('name'): i for i, n in enumerate(J['nodes'])}
root = next(n for n in J['nodes'] if n.get('scale') and abs(n['scale'][0] - 0.01) < 1e-6) if any(n.get('scale') for n in J['nodes']) else None
if root is not None:
    s = root['scale'][0]; root.pop('scale')
    joints = set(J['skins'][0]['joints'])
    for i in joints:
        n = J['nodes'][i]
        if 'translation' in n: n['translation'] = [x * s for x in n['translation']]
    ibm = read(J, B, J['skins'][0]['inverseBindMatrices']).reshape(-1, 4, 4)      # column-major
    ibm[:, :, :3] *= s                                                              # scale the top three rows
    write(J['skins'][0]['inverseBindMatrices'], ibm.reshape(-1, 16))
    for an in J.get('animations', []):
        for ch in an['channels']:
            if ch['target']['path'] == 'translation':
                acc_i = an['samplers'][ch['sampler']]['output']; write(acc_i, read(J, B, acc_i) * s)
    print('converted centimetre armature to metres')

for an in J.get('animations', []):
    an['name'] = {'Running': 'run_loop', 'Walking': 'walk_loop'}.get(an.get('name'), an.get('name'))
have = {a['name'] for a in J.get('animations', [])}

# ---- clips from the donor
dn = D['nodes']
hip_new = hip_old = 1.0
if D['animations']:
    hip_new = J['nodes'][names['mixamorig:Hips']]['translation'][1]
    hip_old = next(n for n in dn if n.get('name') == 'mixamorig:Hips')['translation'][1]
for an in D.get('animations', []):
    if an['name'] in have: continue
    out = {'name': an['name'], 'channels': [], 'samplers': []}
    for ch in an['channels']:
        nm = dn[ch['target']['node']].get('name'); path = ch['target']['path']
        if nm not in names or (path == 'translation' and nm != 'mixamorig:Hips') or path == 'scale': continue
        sm = an['samplers'][ch['sampler']]
        t = read(D, DB, sm['input']); v = read(D, DB, sm['output'])
        if path == 'translation': v = v * (hip_new / hip_old)
        out['samplers'].append({'input': add_accessor(t, 'SCALAR', True), 'output': add_accessor(v, 'VEC4' if path == 'rotation' else 'VEC3'),
                                'interpolation': sm.get('interpolation', 'LINEAR')})
        out['channels'].append({'sampler': len(out['samplers']) - 1, 'target': {'node': names[nm], 'path': path}})
    J.setdefault('animations', []).append(out)
    print('copied clip', an['name'], len(out['channels']), 'tracks')

# ---- smaller textures
for im in J.get('images', []):
    v = im['bufferView']; pic = Image.open(io.BytesIO(bytes(views[v])))
    if max(pic.size) > tex:
        pic = pic.resize((tex, tex), Image.LANCZOS)
    buf = io.BytesIO(); pic.save(buf, 'PNG'); views[v] = bytearray(buf.getvalue()); im['mimeType'] = 'image/png'

# ---- repack
bn = bytearray()
for v, data in zip(J['bufferViews'], views):
    while len(bn) % 4: bn.append(0)
    v['byteOffset'] = len(bn); v['byteLength'] = len(data); bn += data
while len(bn) % 4: bn.append(0)
J['buffers'] = [{'byteLength': len(bn)}]
js = json.dumps(J, separators=(',', ':')).encode()
while len(js) % 4: js += b' '
with open(out_p, 'wb') as f:
    f.write(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(bn)))
    f.write(struct.pack('<II', len(js), 0x4E4F534A)); f.write(js)
    f.write(struct.pack('<II', len(bn), 0x004E4942)); f.write(bn)
print('wrote', out_p, len(bn) // 1024, 'KB')
