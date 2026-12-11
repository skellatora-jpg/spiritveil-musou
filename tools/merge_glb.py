"""Merge Meshy per-clip GLBs into the rig GLB as named animations.
Usage: merge_glb.py <rawdir> <out.glb>"""
import json, struct, sys, os

def load(p):
    b = open(p, 'rb').read()
    assert b[:4] == b'glTF'
    off = 12; j = None; bin_ = b''
    while off < len(b):
        ln, typ = struct.unpack('<II', b[off:off+8]); chunk = b[off+8:off+8+ln]
        if typ == 0x4E4F534A: j = json.loads(chunk)
        elif typ == 0x004E4942: bin_ = chunk
        off += 8 + ln
    return j, bytearray(bin_)

def save(p, j, bin_):
    while len(bin_) % 4: bin_.append(0)
    js = json.dumps(j, separators=(',', ':')).encode()
    while len(js) % 4: js += b' '
    j['buffers'][0]['byteLength'] = len(bin_)
    js = json.dumps(j, separators=(',', ':')).encode()
    while len(js) % 4: js += b' '
    total = 12 + 8 + len(js) + 8 + len(bin_)
    with open(p, 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, total))
        f.write(struct.pack('<II', len(js), 0x4E4F534A)); f.write(js)
        f.write(struct.pack('<II', len(bin_), 0x004E4942)); f.write(bin_)

raw, out = sys.argv[1], sys.argv[2]
J, B = load(os.path.join(raw, 'rig.glb'))
name_to_node = {n.get('name'): i for i, n in enumerate(J['nodes'])}
J.setdefault('animations', [])
LOOP = {'idle', 'walk', 'run'}
for f in sorted(os.listdir(raw)):
    clip = f[:-4]
    if clip == 'rig' or not f.endswith('.glb'): continue
    j, b = load(os.path.join(raw, f))
    for a in j.get('animations', []):
        acc_map = {}
        def copy_acc(ai):
            if ai in acc_map: return acc_map[ai]
            acc = dict(j['accessors'][ai]); bv = j['bufferViews'][acc['bufferView']]
            start = bv.get('byteOffset', 0); data = b[start:start + bv['byteLength']]
            while len(B) % 4: B.append(0)
            nbv = {'buffer': 0, 'byteOffset': len(B), 'byteLength': len(data)}
            B.extend(data); J['bufferViews'].append(nbv)
            acc['bufferView'] = len(J['bufferViews']) - 1
            J['accessors'].append(acc); acc_map[ai] = len(J['accessors']) - 1
            return acc_map[ai]
        samplers, channels = [], []
        for ch in a['channels']:
            src_node = j['nodes'][ch['target']['node']].get('name')
            if src_node not in name_to_node: continue
            s = a['samplers'][ch['sampler']]
            samplers.append({'input': copy_acc(s['input']), 'output': copy_acc(s['output']),
                             'interpolation': s.get('interpolation', 'LINEAR')})
            channels.append({'sampler': len(samplers) - 1,
                             'target': {'node': name_to_node[src_node], 'path': ch['target']['path']}})
        nm = clip + ('_loop' if clip in LOOP else '')
        J['animations'].append({'name': nm, 'samplers': samplers, 'channels': channels})
        break
save(out, J, B)
print(out, os.path.getsize(out) // 1024, 'KB', [a['name'] for a in J['animations']])
