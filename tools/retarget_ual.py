#!/usr/bin/env python3
"""Retarget Quaternius' Universal Animation Library (CC0) onto our Meshy/Mixamo-rigged characters.

Usage: retarget_ual.py <ual1.glb> <ual2.glb> <character.glb> <out_prefix>

Both rigs rest in a T-pose, so each mapped bone takes the source bone's rotation *relative to its
rest* in world space and applies it on top of the target bone's own rest:
    W_target(t) = W_source(t) * W_source_rest^-1 * W_target_rest
then converts back to a local rotation under the target parent. Hips height is scaled by leg length;
horizontal hip drift is dropped (the game moves units itself).

Writes <out_prefix>.json (bone names, clip table) and <out_prefix>.bin (float32: per clip, per frame,
per bone a quaternion xyzw, then hips position xyz). Godot builds Animation resources from these
at load (see CharModel._load_ual).
"""
import json, struct, sys
import numpy as np
sys.path.insert(0, __file__.rsplit('/', 1)[0])
from bake_vat import load_glb, acc, sample, quat_mat

FPS = 30

# our Mixamo names (after "mixamorig:") -> (UAL1 Rigify name, UAL2 Unreal name)
MAP = {
    'Hips': ('DEF-hips', 'pelvis'),
    'Spine': ('DEF-spine.001', 'spine_01'),
    'Spine1': ('DEF-spine.002', 'spine_02'),
    'Spine2': ('DEF-spine.003', 'spine_03'),
    'Neck': ('DEF-neck', 'neck_01'),
    'Head': ('DEF-head', 'Head'),
    'LeftShoulder': ('DEF-shoulder.L', 'clavicle_l'),
    'LeftArm': ('DEF-upper_arm.L', 'upperarm_l'),
    'LeftForeArm': ('DEF-forearm.L', 'lowerarm_l'),
    'LeftHand': ('DEF-hand.L', 'hand_l'),
    'RightShoulder': ('DEF-shoulder.R', 'clavicle_r'),
    'RightArm': ('DEF-upper_arm.R', 'upperarm_r'),
    'RightForeArm': ('DEF-forearm.R', 'lowerarm_r'),
    'RightHand': ('DEF-hand.R', 'hand_r'),
    'LeftUpLeg': ('DEF-thigh.L', 'thigh_l'),
    'LeftLeg': ('DEF-shin.L', 'calf_l'),
    'LeftFoot': ('DEF-foot.L', 'foot_l'),
    'LeftToeBase': ('DEF-toe.L', 'ball_l'),
    'RightUpLeg': ('DEF-thigh.R', 'thigh_r'),
    'RightLeg': ('DEF-shin.R', 'calf_r'),
    'RightFoot': ('DEF-foot.R', 'foot_r'),
    'RightToeBase': ('DEF-toe.R', 'ball_r'),
}

# clips worth having, and the short names the game uses for them
WANT = {
    # library 1
    'Idle_Talking_Loop': 'talk', 'Sitting_Idle_Loop': 'sit', 'Sitting_Talking_Loop': 'sit_talk',
    'Sitting_Enter': 'sit_down', 'Sitting_Exit': 'stand_up', 'Walk_Formal_Loop': 'walk_formal',
    'Walk_Loop': 'walk_calm', 'Jog_Fwd_Loop': 'jog', 'Sprint_Loop': 'sprint', 'Crouch_Idle_Loop': 'crouch',
    'Crouch_Fwd_Loop': 'sneak', 'Fixing_Kneeling': 'kneel', 'Interact': 'interact', 'PickUp_Table': 'pickup',
    'Hit_Chest': 'hurt', 'Hit_Head': 'hurt_head', 'Death01': 'die', 'Spell_Simple_Enter': 'cast_start',
    'Spell_Simple_Idle_Loop': 'cast_hold', 'Spell_Simple_Shoot': 'cast', 'Sword_Attack': 'sword_cut',
    'Sword_Idle': 'sword_ready', 'Punch_Cross': 'punch', 'Punch_Jab': 'jab', 'Roll': 'roll',
    'Jump_Start': 'jump_start', 'Jump_Loop': 'jump_air', 'Jump_Land': 'jump_land', 'Dance_Loop': 'dance',
    'Idle_Torch_Loop': 'hold_torch', 'Push_Loop': 'push', 'Pistol_Shoot': 'shoot',
    # library 2
    'Idle_FoldArms_Loop': 'arms_folded', 'Idle_No_Loop': 'no', 'Yes': 'yes', 'Idle_Lantern_Loop': 'hold_lantern',
    'LayToIdle': 'get_up', 'Hit_Knockback': 'knocked_back', 'Sword_Block': 'block', 'Sword_Regular_A': 'sword_a',
    'Sword_Regular_B': 'sword_b', 'Sword_Regular_C': 'sword_c', 'Sword_Regular_Combo': 'sword_combo',
    'Melee_Hook': 'hook', 'OverhandThrow': 'throw', 'Shield_OneShot': 'shield_bash', 'Consume': 'drink',
    'Chest_Open': 'open_chest', 'Walk_Carry_Loop': 'carry', 'Idle_Shield_Loop': 'guard_idle',
    'NinjaJump_Start': 'leap_start', 'NinjaJump_Land': 'leap_land', 'Zombie_Idle_Loop': 'shamble_idle',
    'Zombie_Walk_Fwd_Loop': 'shamble', 'Zombie_Scratch': 'claw', 'Idle_Rail_Call': 'call_out',
    'TreeChopping_Loop': 'chop', 'Sword_Dash_RM': 'sword_dash', 'Shield_Dash_RM': 'shield_dash',
}


def q_from_m(m):
    m = m[:3, :3]
    t = np.trace(m)
    if t > 0:
        s = np.sqrt(t + 1.0) * 2; w = 0.25 * s
        x = (m[2, 1] - m[1, 2]) / s; y = (m[0, 2] - m[2, 0]) / s; z = (m[1, 0] - m[0, 1]) / s
    elif m[0, 0] > m[1, 1] and m[0, 0] > m[2, 2]:
        s = np.sqrt(1.0 + m[0, 0] - m[1, 1] - m[2, 2]) * 2; w = (m[2, 1] - m[1, 2]) / s
        x = 0.25 * s; y = (m[0, 1] + m[1, 0]) / s; z = (m[0, 2] + m[2, 0]) / s
    elif m[1, 1] > m[2, 2]:
        s = np.sqrt(1.0 + m[1, 1] - m[0, 0] - m[2, 2]) * 2; w = (m[0, 2] - m[2, 0]) / s
        x = (m[0, 1] + m[1, 0]) / s; y = 0.25 * s; z = (m[1, 2] + m[2, 1]) / s
    else:
        s = np.sqrt(1.0 + m[2, 2] - m[0, 0] - m[1, 1]) * 2; w = (m[1, 0] - m[0, 1]) / s
        x = (m[0, 2] + m[2, 0]) / s; y = (m[1, 2] + m[2, 1]) / s; z = 0.25 * s
    q = np.array([x, y, z, w]); return q / np.linalg.norm(q)


def ortho(m):
    """Rotation part of a matrix with scale removed."""
    r = m[:3, :3].copy()
    for i in range(3):
        r[:, i] /= max(1e-9, np.linalg.norm(r[:, i]))
    return r


class Rig:
    def __init__(self, path):
        self.j, self.b = load_glb(path)
        self.nodes = self.j['nodes']
        self.parent = {}
        for i, n in enumerate(self.nodes):
            for c in n.get('children', []):
                self.parent[c] = i
        self.by_name = {n.get('name', ''): i for i, n in enumerate(self.nodes)}
        self.rest = [(np.array(n.get('translation', [0, 0, 0]), float), np.array(n.get('rotation', [0, 0, 0, 1]), float),
                      np.array(n.get('scale', [1, 1, 1]), float)) for n in self.nodes]

    def find(self, name):
        for k, i in self.by_name.items():
            if k == name or k.endswith(':' + name) or k.endswith('_' + name) and k.startswith('mixamorig'):
                return i
        return None

    def world(self, pose):
        cache = {}
        def wm(i):
            if i in cache: return cache[i]
            t, r, s = pose[i]
            m = np.eye(4); m[:3, :3] = quat_mat(r) * s[None, :]; m[:3, 3] = t
            p = self.parent.get(i)
            res = wm(p) @ m if p is not None else m
            cache[i] = res; return res
        return wm

    def clips(self):
        out = {}
        for an in self.j.get('animations', []):
            ch = []; length = 0.0
            for c in an['channels']:
                s = an['samplers'][c['sampler']]
                t = acc(self.j, self.b, s['input']).reshape(-1).astype(float)
                v = acc(self.j, self.b, s['output']).astype(float)
                ch.append((c['target']['node'], c['target']['path'], t, v)); length = max(length, t[-1])
            out[an['name']] = (ch, length)
        return out

    def pose_at(self, ch, tt):
        pose = list(self.rest)
        pose = [list(p) for p in pose]
        for node, path, t, v in ch:
            val = sample(t, v, tt, path == 'rotation')
            k = {'translation': 0, 'rotation': 1, 'scale': 2}[path]
            pose[node][k] = np.array(val, float)
        return pose


def main():
    s1, s2, tgt_path, out = sys.argv[1:5]
    tgt = Rig(tgt_path)
    tw_rest = tgt.world(tgt.rest)
    tbones = []
    for name in MAP:
        i = tgt.find(name)
        if i is None:
            print('target has no', name); continue
        tbones.append((name, i))
    # order bones parent-first so locals can be solved top-down
    depth = lambda i: 0 if tgt.parent.get(i) is None else 1 + depth(tgt.parent[i])
    tbones.sort(key=lambda x: depth(x[1]))
    t_rest_w = {i: ortho(tw_rest(i)) for _, i in tbones}
    hips_i = dict(tbones)['Hips']
    t_hip_h = tw_rest(hips_i)[1, 3]
    clips_meta = []
    blob = bytearray()
    for si, src_path in enumerate([s1, s2]):
        src = Rig(src_path)
        sw_rest = src.world(src.rest)
        smap = {}
        for name, _ in tbones:
            k = MAP[name][si]
            i = src.by_name.get(k)
            if i is not None:
                smap[name] = i
        s_hips = smap['Hips']
        s_hip_rest = sw_rest(s_hips)[:3, 3]
        s_hip_h = s_hip_rest[1]
        s_rest_w = {n: ortho(sw_rest(i)) for n, i in smap.items()}
        for cname, (ch, length) in src.clips().items():
            if cname not in WANT:
                continue
            nf = max(2, int(round(length * FPS)) + 1)
            frames = []
            for fi in range(nf):
                tt = min(length, fi / FPS)
                swm = src.world(src.pose_at(ch, tt))
                tworld = {}
                fr = []
                for name, ti in tbones:
                    p = tgt.parent.get(ti)
                    # parent world rotation: a mapped bone solved this frame, else walk up through rest
                    def parent_world(pi):
                        if pi is None:
                            return np.eye(3)
                        if pi in tworld:
                            return tworld[pi]
                        # unmapped in-between bone: its rest local under its own parent's world
                        _, r, _ = tgt.rest[pi]
                        return parent_world(tgt.parent.get(pi)) @ quat_mat(r)
                    pw = parent_world(p)
                    if name in smap:
                        w = ortho(swm(smap[name])) @ s_rest_w[name].T @ t_rest_w[ti]
                    else:
                        w = pw @ quat_mat(tgt.rest[ti][1])
                    tworld[ti] = w
                    local = pw.T @ w
                    fr.append(q_from_m(local))
                # hips: vertical motion scaled to the target's leg length, horizontal drift removed
                sh = swm(s_hips)[:3, 3]
                dy = (sh[1] - s_hip_h) * (t_hip_h / max(1e-6, s_hip_h))
                rest_t = tgt.rest[hips_i][0].copy()
                hp = rest_t.copy()
                # hips local translation is in the parent's (scaled) space
                pscale = np.linalg.norm(tw_rest(tgt.parent[hips_i])[:3, 1]) if tgt.parent.get(hips_i) is not None else 1.0
                hp[1] = rest_t[1] + dy / max(1e-9, pscale)
                frames.append((fr, hp))
            off = len(blob)
            for fr, hp in frames:
                for q in fr:
                    blob += struct.pack('<4f', *q)
                blob += struct.pack('<3f', *hp)
            clips_meta.append({'name': WANT[cname], 'src': cname, 'frames': nf, 'fps': FPS,
                               'loop': cname.endswith('_Loop'), 'offset': off})
    names = [tgt.nodes[i]['name'].replace(':', '_') for _, i in tbones]
    json.dump({'bones': names, 'hips': tgt.nodes[hips_i]['name'].replace(':', '_'), 'clips': clips_meta},
              open(out + '.json', 'w'), indent=0)
    open(out + '.bin', 'wb').write(bytes(blob))
    print(f'{out}: {len(clips_meta)} clips, {len(names)} bones, {len(blob) / 1e6:.1f} MB')


if __name__ == '__main__':
    main()
