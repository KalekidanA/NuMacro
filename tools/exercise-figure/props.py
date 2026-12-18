"""Equipment, built from simple solids at real sizes.

A pose file lists props once; each phase (start, end) can move them with
"start"/"end" overrides, e.g. {"name": "bar", "end": {"at": [...]}}.

Types (sizes are metres, all optional):
  barbell   at, axis (default [1,0,0]), plates (true), length 2.2
  ezbar     at, axis
  dumbbell  hand "L"/"R" (sits in that fist) or at + axis; size "light"|"medium"|"heavy"
  bench     at [x, y] (centre of the seat on the floor), yaw, incline (deg, back pad),
            decline (deg), length 1.2, height 0.45. Anchors: .top .head .foot .back_top
  box       at (centre of the top face), size [sx, sy, sz], yaw, mat ("pad"|"frame"|"wood"|"floor")
  cyl       a, b (end points), r, mat ("bar"|"frame"|"iron"|"pad")
  plate     at, axis, r (0.225)
  cable     a (pulley), b (point or "hand_L"/"hand_R"/"handles"), attachment: "handle"|"rope"|"bar"|"none"
  tower     at [x, y] (cable column on the floor), height 2.1, yaw
  band      a, b (points or "hand_L"/"hand_R"), r 0.006
  bar       a, b, r 0.016 (pull-up bar, dowel, smith bar)
  wall      at [x, y], yaw (a wall segment facing -Y before yaw)
  towel     a, b (points or hands)
  abwheel   at, axis
Every prop has a "name" (unique in the file) so poses can use it as a point:
{"rel": "bench.top", "off": [0, 0, 0.1]}.
"""
import math
import bmesh
import bpy
from mathutils import Vector, Matrix

MATS = {
    'iron': ((0.018, 0.018, 0.02), 0.45, 0.2),
    'bar': ((0.30, 0.30, 0.31), 0.32, 1.0),
    'pad': ((0.012, 0.012, 0.013), 0.5, 0.0),
    'frame': ((0.035, 0.036, 0.04), 0.38, 0.7),
    'wood': ((0.30, 0.20, 0.12), 0.6, 0.0),
    'rubber': ((0.02, 0.02, 0.02), 0.8, 0.0),
    'band': ((0.02, 0.02, 0.022), 0.6, 0.0),
    'cable': ((0.05, 0.05, 0.05), 0.4, 0.6),
    'floor': ((0.5, 0.5, 0.5), 0.9, 0.0),
    'wall': ((0.30, 0.30, 0.30), 0.9, 0.0),    # mid grey in the render, stays visible on white
    'mat': ((0.10, 0.10, 0.11), 0.9, 0.0),     # dark grey floor mat
    'cloth': ((0.6, 0.6, 0.6), 0.9, 0.0),
}


def mat(name):
    m = bpy.data.materials.get('prop_' + name)
    if m:
        return m
    c, r, met = MATS[name]
    m = bpy.data.materials.new('prop_' + name)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*c, 1)
    b.inputs['Roughness'].default_value = r
    b.inputs['Metallic'].default_value = met
    return m


class Builder:
    def __init__(self, name):
        self.bm = bmesh.new()
        self.name = name
        self.mats = []
        self.solids = []   # (matrix, half sizes) boxes used by the pose checker

    def _mat_index(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def _tag(self, faces, m):
        i = self._mat_index(m)
        for f in faces:
            f.material_index = i
            f.smooth = False

    def box(self, M, size, m='frame', bevel=0.0, solid=True):
        """Box of full size `size` with local frame M (4x4, centre at translation)."""
        ret = bmesh.ops.create_cube(self.bm, size=1.0, matrix=M @ Matrix.Diagonal((*size, 1)))
        faces = list({f for v in ret['verts'] for f in v.link_faces})
        self._tag(faces, m)
        if solid:
            self.solids.append((M.copy(), Vector(size) / 2))

    def cyl(self, a, b, r, m='bar', seg=24, r2=None, smooth=True):
        a, b = Vector(a), Vector(b)
        d = b - a
        if d.length < 1e-6:
            return
        q = Vector((0, 0, 1)).rotation_difference(d.normalized())
        M = Matrix.Translation((a + b) / 2) @ q.to_matrix().to_4x4()
        ret = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=seg, radius1=r, radius2=r2 if r2 else r,
                                    depth=d.length, matrix=M)
        faces = list({f for v in ret['verts'] for f in v.link_faces})
        self._tag(faces, m)
        if smooth and seg > 8:
            for f in faces:
                if len(f.verts) == 4:
                    f.smooth = True

    def finish(self, coll, scale=1.0):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(mat(m))
        ob = bpy.data.objects.new('prop_' + self.name, me)
        coll.objects.link(ob)
        bev = ob.modifiers.new('bevel', 'BEVEL')
        bev.width = 0.004 * scale
        bev.segments = 2
        bev.limit_method = 'ANGLE'
        return ob


def yaw_m(deg):
    return Matrix.Rotation(math.radians(deg), 4, 'Z')


def axis_m(axis):
    """4x4 rotation taking local X to axis."""
    return Vector((1, 0, 0)).rotation_difference(Vector(axis).normalized()).to_matrix().to_4x4()


# ---------------------------------------------------------------- shapes
def barbell(B, c, axis, S, plates=True, length=2.2, ez=False):
    u = Vector(axis).normalized()
    B.cyl(c - u * length / 2 * S, c + u * length / 2 * S, 0.0145 * S, 'bar')
    for s in (1, -1):
        B.cyl(c + u * s * 0.64 * S, c + u * s * (length / 2) * S, 0.025 * S, 'bar')
        B.cyl(c + u * s * 0.625 * S, c + u * s * 0.645 * S, 0.035 * S, 'bar')
        if plates:
            for k, (r, t) in enumerate(((0.225, 0.05), (0.225, 0.05))):
                o = 0.655 + k * 0.055
                B.cyl(c + u * s * o * S, c + u * s * (o + t) * S, r * S, 'iron', seg=48)
    if ez:  # small bends shown as a slightly thicker middle
        B.cyl(c - u * 0.13 * S, c + u * 0.13 * S, 0.016 * S, 'bar')


def dumbbell(B, c, axis, S, size='medium'):
    u = Vector(axis).normalized()
    r, l = {'light': (0.05, 0.075), 'medium': (0.064, 0.09), 'heavy': (0.075, 0.11)}[size]
    B.cyl(c - u * 0.075 * S, c + u * 0.075 * S, 0.016 * S, 'bar')
    for s in (1, -1):
        a = c + u * s * 0.068 * S
        b = c + u * s * (0.068 + l) * S
        B.cyl(a, b, r * S, 'iron', seg=6, smooth=False)


def bench(B, at, S, yaw=0.0, incline=0.0, decline=0.0, length=1.2, height=0.45):
    """Seat runs along local Y (head end at -Y). Returns anchors in world."""
    Y = yaw_m(yaw)
    o = Matrix.Translation(Vector((at[0], at[1], 0)) * S) @ Y
    h, L, w, t = height * S, length * S, 0.28 * S, 0.065 * S
    anchors = {}
    if incline > 0:
        seat_l = 0.42 * S
        B.box(o @ Matrix.Translation((0, 0.2 * S, h - t / 2)), (w, seat_l, t), 'pad')
        back_l = 0.82 * S
        a = math.radians(incline)
        hinge = Vector((0, 0.2 * S - seat_l / 2, h))
        mid = hinge + Vector((0, -math.cos(a), math.sin(a))) * back_l / 2
        R = Matrix.Rotation(-a, 4, 'X')
        B.box(o @ Matrix.Translation(mid + Vector((0, 0, -t / 2)).copy()) @ R, (w, back_l, t), 'pad')
        top = hinge + Vector((0, -math.cos(a), math.sin(a))) * back_l
        B.box(o @ Matrix.Translation((0, 0.05 * S, h / 2)), (0.06 * S, 0.06 * S, h - t), 'frame')
        B.box(o @ Matrix.Translation((top.y + 0.18 * S) * Vector((0, 1, 0)) + Vector((0, 0, top.z / 2))),
              (0.05 * S, 0.05 * S, top.z), 'frame')
        anchors['back_top'] = o @ (top + Vector((0, 0, 0)))
        anchors['top'] = o @ Vector((0, 0.2 * S, h))
        anchors['head'] = o @ top
        anchors['foot'] = o @ Vector((0, 0.2 * S + seat_l / 2, h))
        feet = (0.2 * S + 0.3 * S, top.y + 0.1 * S)
    else:
        a = math.radians(-decline)
        R = Matrix.Rotation(a, 4, 'X')
        B.box(o @ Matrix.Translation((0, 0, h - t / 2)) @ R, (w, L, t), 'pad')
        for yy in (-L / 2 + 0.16 * S, L / 2 - 0.16 * S):
            B.box(o @ Matrix.Translation((0, yy, (h - t) / 2)), (0.055 * S, 0.055 * S, h - t), 'frame')
        B.box(o @ Matrix.Translation((0, 0, 0.09 * S)), (0.05 * S, L - 0.32 * S, 0.05 * S), 'frame')
        anchors['top'] = o @ Vector((0, 0, h))
        anchors['head'] = o @ (Vector((0, -L / 2, h)) + Vector((0, 0, -math.sin(a) * L / 2)))
        anchors['foot'] = o @ (Vector((0, L / 2, h)) + Vector((0, 0, math.sin(a) * L / 2)))
        feet = (-L / 2 + 0.16 * S, L / 2 - 0.16 * S)
    for yy in feet:  # T-shaped feet like a standard flat bench
        B.box(o @ Matrix.Translation((0, yy, 0.025 * S)), (0.42 * S, 0.06 * S, 0.05 * S), 'frame')
        for sx in (1, -1):
            B.box(o @ Matrix.Translation((sx * 0.2 * S, yy, 0.012 * S)), (0.05 * S, 0.07 * S, 0.024 * S), 'rubber',
                  solid=False)
    return anchors


def tower(B, at, S, yaw=0.0, height=2.1):
    o = Matrix.Translation(Vector((at[0], at[1], 0)) * S) @ yaw_m(yaw)
    for sx in (1, -1):
        B.box(o @ Matrix.Translation((sx * 0.12 * S, 0, height * S / 2)), (0.06 * S, 0.08 * S, height * S), 'frame')
    B.box(o @ Matrix.Translation((0, 0, height * S - 0.03 * S)), (0.3 * S, 0.1 * S, 0.06 * S), 'frame')
    B.box(o @ Matrix.Translation((0, 0.1 * S, 0.03 * S)), (0.5 * S, 0.6 * S, 0.06 * S), 'frame')
    B.box(o @ Matrix.Translation((0, 0.06 * S, 0.45 * S)), (0.16 * S, 0.06 * S, 0.5 * S), 'iron')   # weight stack


def handle(B, p, d, S):
    d = Vector(d).normalized()
    side = d.orthogonal().normalized()
    B.cyl(p - side * 0.06 * S, p + side * 0.06 * S, 0.016 * S, 'rubber')


# ---------------------------------------------------------------- scene
class Props:
    def __init__(self, items, phase, S, coll):
        self.items = []
        for it in items:
            it = dict(it)
            it.update(it.pop('start', {}) if phase == 'start' else {})
            ov = it.pop('end', {}) if 'end' in it else {}
            if phase == 'end':
                it.update(ov)
            self.items.append(it)
        self.S = S
        self.coll = coll
        self.solids = []
        self.objects = []

    def _pt(self, poser, v, anchors):
        return poser.P(v, anchors)

    def resolve(self, poser):
        """Build props that do not depend on the hands. Returns anchors."""
        S = self.S
        anchors = {}
        for it in self.items:
            t, n = it['type'], it['name']
            if it.get('hand') or any(isinstance(it.get(k), str) and it.get(k, '').startswith('hand') for k in ('a', 'b')):
                continue
            B = Builder(n)
            if t in ('barbell', 'ezbar'):
                c = self._pt(poser, it['at'], anchors)
                barbell(B, c, it.get('axis', (1, 0, 0)), S, it.get('plates', True), it.get('length', 2.2 if t == 'barbell' else 1.2),
                        ez=t == 'ezbar')
                anchors[n] = c
            elif t == 'dumbbell':
                c = self._pt(poser, it['at'], anchors)
                dumbbell(B, c, it.get('axis', (1, 0, 0)), S, it.get('size', 'medium'))
                anchors[n] = c
            elif t == 'bench':
                a = bench(B, it['at'], S, it.get('yaw', 0), it.get('incline', 0), it.get('decline', 0),
                          it.get('length', 1.2), it.get('height', 0.45))
                for k, v in a.items():
                    anchors[n + '.' + k] = v
                anchors[n] = a['top']
            elif t == 'box':
                c = self._pt(poser, it['at'], anchors)
                sz = Vector(it.get('size', (0.4, 0.4, 0.3))) * S
                M = Matrix.Translation(c - Vector((0, 0, sz.z / 2))) @ yaw_m(it.get('yaw', 0))
                B.box(M, sz, it.get('mat', 'frame'))
                anchors[n] = c
            elif t == 'cyl' or t == 'bar':
                a, b = self._pt(poser, it['a'], anchors), self._pt(poser, it['b'], anchors)
                B.cyl(a, b, it.get('r', 0.016) * S, it.get('mat', 'bar'))
                anchors[n] = (a + b) / 2
            elif t == 'plate':
                c = self._pt(poser, it['at'], anchors)
                u = Vector(it.get('axis', (0, 0, 1))).normalized()
                B.cyl(c - u * 0.025 * S, c + u * 0.025 * S, it.get('r', 0.225) * S, 'iron', seg=48)
                anchors[n] = c
            elif t == 'tower':
                tower(B, it['at'], S, it.get('yaw', 0), it.get('height', 2.1))
                o = Matrix.Translation(Vector((it['at'][0], it['at'][1], 0)) * S) @ yaw_m(it.get('yaw', 0))
                anchors[n + '.high'] = o @ Vector((0, -0.08 * S, (it.get('height', 2.1) - 0.08) * S))
                anchors[n + '.mid'] = o @ Vector((0, -0.08 * S, 1.1 * S))
                anchors[n + '.low'] = o @ Vector((0, -0.08 * S, 0.12 * S))
            elif t == 'wall':
                o = Matrix.Translation(Vector((it['at'][0], it['at'][1], 0)) * S) @ yaw_m(it.get('yaw', 0))
                B.box(o @ Matrix.Translation((0, 0.05 * S, 1.2 * S)), (1.6 * S, 0.1 * S, 2.4 * S), 'floor')
                anchors[n] = o @ Vector((0, 0, 1.0 * S))
            elif t == 'abwheel':
                c = self._pt(poser, it['at'], anchors)
                u = Vector(it.get('axis', (1, 0, 0))).normalized()
                B.cyl(c - u * 0.035 * S, c + u * 0.035 * S, 0.09 * S, 'rubber', seg=40)
                B.cyl(c - u * 0.14 * S, c + u * 0.14 * S, 0.014 * S, 'bar')
                anchors[n] = c
            else:
                continue
            self.objects.append(B.finish(self.coll, S))
            self.solids += B.solids
        self.anchors = anchors
        return anchors

    def attach(self, poser, hands):
        """Build props held in the hands, after the arms are posed.
        hands[s] = (grip point, finger direction, hand frame)."""
        S = self.S
        hp = {'hand_L': hands['L'][0], 'hand_R': hands['R'][0],
              'handles': (hands['L'][0] + hands['R'][0]) / 2}
        for it in self.items:
            t, n = it['type'], it['name']
            if not (it.get('hand') or any(isinstance(it.get(k), str) and it.get(k, '').startswith('hand') for k in ('a', 'b'))):
                continue
            B = Builder(n)
            pt = lambda v: hp[v] if isinstance(v, str) and v in hp else poser.P(v, self.anchors)
            if t == 'dumbbell':
                g, d, F = hands[it['hand']]
                axis = F.col[2] if it.get('neutral') is None else Vector(it['axis'])
                dumbbell(B, g, axis, S, it.get('size', 'medium'))
            elif t == 'cable':
                a, b = pt(it['a']), pt(it['b'])
                B.cyl(a, b, 0.003 * S, 'cable', seg=8)
                B.cyl(a + Vector((0, 0, 0.03 * S)), a - Vector((0, 0, 0.03 * S)), 0.04 * S, 'frame')
                att = it.get('attachment', 'handle')
                if att == 'handle':
                    handle(B, b, b - a, S)
                elif att == 'rope':
                    for s in 'LR':
                        B.cyl(b, hands[s][0], 0.012 * S, 'rubber', seg=12)
                elif att == 'bar':
                    u = (hands['L'][0] - hands['R'][0]).normalized()
                    B.cyl(b - u * 0.3 * S, b + u * 0.3 * S, 0.014 * S, 'bar')
            elif t in ('band', 'towel'):
                a, b = pt(it['a']), pt(it['b'])
                B.cyl(a, b, it.get('r', 0.006 if t == 'band' else 0.02) * S, 'band' if t == 'band' else 'cloth', seg=12)
            elif t in ('barbell', 'ezbar'):
                c = hp['handles']
                barbell(B, c, (hands['L'][0] - hands['R'][0]).normalized(), S, it.get('plates', True),
                        it.get('length', 2.2 if t == 'barbell' else 1.2), ez=t == 'ezbar')
            elif t == 'bar':
                c = hp['handles']
                u = (hands['L'][0] - hands['R'][0]).normalized()
                B.cyl(c - u * it.get('half', 0.5) * S, c + u * it.get('half', 0.5) * S, it.get('r', 0.016) * S, 'bar')
            else:
                continue
            self.objects.append(B.finish(self.coll, S))
