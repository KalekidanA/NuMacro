"""Build the NuMacro male and female figures from MakeHuman CC0 data.

Run once per sex (or after changing a body setting):
    python3 mh.py -- male|female <makehuman/data dir> <out .blend>
The result holds: armature 'rig', mesh 'body' (with muscle-group masks as
float attributes m_<group>), clothing shells and hair, all skinned to 'rig'.
MakeHuman assets are CC0 (see LICENSE-MAKEHUMAN-ASSETS.md in this folder).
"""
import sys, os, json, math
import numpy as np
import bpy, bmesh
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

BODY = {
    #            gender muscle weight height proportions
    'male':   dict(g=1.0, m=1.0, w=0.2, h=0.45, p=1.0),
    'female': dict(g=0.0, m=0.85, w=0.3, h=0.52, p=1.0),
}


def load_obj(path):
    V, F, G = [], [], []
    g = None
    for line in open(path):
        if line.startswith('v '):
            V.append([float(x) for x in line.split()[1:4]])
        elif line.startswith('g '):
            g = line.split()[1]
        elif line.startswith('f '):
            F.append([int(t.split('/')[0]) - 1 for t in line.split()[1:]])
            G.append(g)
    return np.array(V), F, G


def load_target(path):
    idx, d = [], []
    for line in open(path):
        if line[0].isdigit():
            p = line.split()
            idx.append(int(p[0])); d.append([float(x) for x in p[1:4]])
    return np.array(idx, dtype=int), np.array(d).reshape(-1, 3)


def tri(v):
    """MakeHuman three-way split of a 0..1 slider into min/average/max weights."""
    if v < 0.5:
        return {'min': 1 - 2 * v, 'average': 2 * v, 'max': 0.0}
    return {'min': 0.0, 'average': 2 - 2 * v, 'max': 2 * v - 1}


EXTRA = {
    'male': {'torso/torso-vshape-incr': 0.5, 'torso/torso-muscle-pectoral-incr': 1.0,
             'torso/torso-muscle-dorsi-incr': 1.0, 'measure/measure-shoulder-dist-incr': 0.4,
             'stomach/stomach-tone-incr': 0.6, 'measure/measure-waist-circ-decr': 0.3,
             'measure/measure-neck-circ-incr': 1.0, 'neck/neck-scale-horiz-incr': 0.5, 'neck/neck-scale-depth-incr': 0.5,
             'armslegs/%s-lowerarm-scale-depth-incr': 0.4, 'armslegs/%s-lowerarm-scale-horiz-incr': 0.4,
             'armslegs/%s-lowerleg-scale-depth-incr': 0.4, 'armslegs/%s-lowerleg-scale-horiz-incr': 0.4, 'armslegs/%s-upperarm-shoulder-muscle-incr': 1.0,
             'armslegs/%s-upperarm-muscle-incr': 1.0, 'armslegs/%s-lowerarm-muscle-incr': 1.0,
             'armslegs/%s-upperleg-muscle-incr': 1.0, 'armslegs/%s-lowerleg-muscle-incr': 1.0},
    'female': {'torso/torso-vshape-incr': 0.25, 'stomach/stomach-tone-incr': 0.6,
               'measure/measure-waist-circ-decr': 0.35, 'buttocks/buttocks-volume-incr': 0.5,
               'hip/hip-scale-horiz-incr': 0.3, 'measure/measure-neck-circ-incr': 0.4,
               'armslegs/%s-lowerarm-scale-depth-incr': 0.2, 'armslegs/%s-lowerleg-scale-depth-incr': 0.2, 'armslegs/%s-lowerleg-scale-horiz-incr': 0.2,
               'armslegs/%s-upperarm-shoulder-muscle-incr': 0.8, 'armslegs/%s-upperarm-muscle-incr': 0.6,
               'armslegs/%s-lowerarm-muscle-incr': 0.4,
               'armslegs/%s-upperleg-muscle-incr': 0.8, 'armslegs/%s-lowerleg-muscle-incr': 0.8},
}


def macro_targets(b):
    gs = {'female': 1 - b['g'], 'male': b['g']}
    ms, ws = tri(b['m']), tri(b['w'])
    out = []
    for g, gw in gs.items():
        if gw <= 0:
            continue
        for race in ('african', 'asian', 'caucasian'):
            out.append(('macrodetails/%s-%s-young.target' % (race, g), gw / 3))
        for m, mw in ms.items():
            for w, ww in ws.items():
                k = gw * mw * ww
                if k <= 0:
                    continue
                stem = '%s-young-%smuscle-%sweight' % (g, m, w)
                out.append(('macrodetails/universal-%s.target' % stem, k))
                h = b['h']
                if h > 0.5:
                    out.append(('macrodetails/height/%s-maxheight.target' % stem, k * (h - 0.5) * 2))
                elif h < 0.5:
                    out.append(('macrodetails/height/%s-minheight.target' % stem, k * (0.5 - h) * 2))
                out.append(('macrodetails/proportions/%s-idealproportions.target' % stem, k * b['p']))
    return out


def to_blender(v):
    # MakeHuman: decimetres, Y up, facing +Z  ->  Blender: metres, Z up, facing -Y
    return np.stack([v[:, 0], -v[:, 2], v[:, 1]], axis=1) * 0.1


def build(sex, data, out):
    b = BODY[sex]
    V, F, G = load_obj(os.path.join(data, '3dobjs/base.obj'))
    extra = []
    for rel, k in EXTRA[sex].items():
        extra += [(rel % s + '.target', k) for s in ('l', 'r')] if '%s' in rel else [(rel + '.target', k)]
    for rel, k in macro_targets(b) + extra:
        idx, d = load_target(os.path.join(data, 'targets', rel))
        V[idx] += d * k
    W = to_blender(V)
    W[:, 2] -= W[:, 2][[i for f, g in zip(F, G) if g == 'body' for i in f]].min()  # soles at z=0

    skel = json.load(open(os.path.join(data, 'rigs/default.mhskel')))
    weights = json.load(open(os.path.join(data, 'rigs/default_weights.mhw')))['weights']
    joint = {k: Vector(W[np.array(v, dtype=int)].mean(axis=0)) for k, v in skel["joints"].items() if len(v)}

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scn = bpy.context.scene

    # ---------------- body mesh (only the 'body' group, re-indexed)
    body_faces = [f for f, g in zip(F, G) if g == 'body']
    used = sorted({i for f in body_faces for i in f})
    remap = {o: n for n, o in enumerate(used)}
    me = bpy.data.meshes.new('body')
    me.from_pydata([tuple(W[i]) for i in used], [], [[remap[i] for i in f] for f in body_faces])
    me.update()
    body = bpy.data.objects.new('body', me)
    scn.collection.objects.link(body)
    for bone, lst in weights.items():
        vg = None
        for vi, w in lst:
            if vi in remap:
                vg = vg or body.vertex_groups.new(name=bone)
                vg.add([remap[vi]], w, 'REPLACE')
    for p in me.polygons:
        p.use_smooth = True

    # ---------------- armature
    arm = bpy.data.armatures.new('rig')
    rig = bpy.data.objects.new('rig', arm)
    scn.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    eb = {}
    for name, bd in skel['bones'].items():
        e = arm.edit_bones.new(name)
        e.head, e.tail = joint[bd['head']], joint[bd['tail']]
        if (e.tail - e.head).length < 1e-4:
            e.tail = e.head + Vector((0, 0, 0.01))
        eb[name] = e
    for name, bd in skel['bones'].items():
        if bd['parent']:
            eb[name].parent = eb[bd['parent']]
            if (eb[name].head - eb[bd['parent']].tail).length < 1e-4:
                eb[name].use_connect = True
        pl = skel['planes'].get(bd['rotation_plane'])
        if pl:
            a, c, d = (joint[x] for x in pl)
            n = (c - a).cross(d - c)
            if n.length > 1e-8:
                eb[name].align_roll(n.normalized())
    bpy.ops.object.mode_set(mode='OBJECT')
    body.parent = rig
    mod = body.modifiers.new('rig', 'ARMATURE')
    mod.object = rig
    import masks, dress
    masks.paint(body, sex, rig)
    sub = body.modifiers.new('subd', 'SUBSURF')
    sub.levels, sub.render_levels = 0, 1
    dress.make(body, rig, sex, joint)
    rig['sex'] = sex
    rig['height'] = float(W[:, 2][used].max())
    bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
    hp = os.path.join(os.path.dirname(os.path.abspath(out)), 'heights.json')
    H = json.load(open(hp)) if os.path.exists(hp) else {}
    H[sex] = round(rig['height'], 4)
    json.dump(H, open(hp, 'w'), indent=1)
    print('saved', out, 'height %.3f m' % rig['height'])


if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--') + 1:]
    build(a[0], a[1], a[2])
