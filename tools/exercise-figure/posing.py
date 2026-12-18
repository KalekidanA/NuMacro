"""Pose engine: turns a pose spec into bone rotations on the MakeHuman rig.

Coordinates are metres in the figure's own frame: Z up, the figure faces -Y,
its left is +X, the floor is z = 0. Poses are written for the male figure;
the female figure uses the same spec scaled by `S` (height ratio).

Pose spec (one per phase, start or end):
  root    [x, y, z]  pelvis centre (rest: [0, 0.06, 1.04] standing)
  pelvis  [pitch, yaw, roll] degrees. pitch > 0 tips forward, yaw > 0 turns
          toward the figure's left, roll > 0 leans to the figure's left.
  chest   [pitch, yaw, roll] spine bend on top of the pelvis
  head    [pitch, yaw, roll] neck bend on top of the chest
  hands   {"L": hand, "R": hand}; omitted hand hangs relaxed
  feet    {"L": foot, "R": foot}; omitted foot stands under the hip
hand:  at    point (see "Points") of the palm centre / centre of the fist
       grip  "fist" | "flat" | "open" | "hook" (default "fist")
       dir   wrist-to-fingers direction (default: away from the shoulder)
       palm  palm-facing direction (default: chosen from dir)
       pole  direction the elbow points (default: out and back)
foot:  at    ankle point, or "floor": [x, y] for a foot planted flat
       dir   heel-to-toe direction (default: forward, turned out 8 degrees)
       up    sole normal (default: up)
       pole  direction the knee points (default: along dir)
Root: usually {"rel": "stand", "off": [dx, dy, dz]}; "stand" is where the
pelvis is when this figure stands straight, so poses fit both figures.
Points: [x, y, z]  or  {"rel": "<landmark or prop name>", "off": [dx, dy, dz]}.
Landmarks: root, neck_base, head, head_top, upper_back, chest_front, navel,
shoulder_L/R, hip_L/R, floor, plus every prop name and prop anchor
("<prop>.<anchor>", see props.py).
"""
import math
from mathutils import Vector, Matrix, Quaternion

SPINE = [('spine05', .12), ('spine04', .18), ('spine03', .22), ('spine02', .26), ('spine01', .22)]
NECK = [('neck01', .2), ('neck02', .25), ('neck03', .25), ('head', .3)]
FINGERS = ['finger%d-%d' % (f, k) for f in range(2, 6) for k in (1, 2, 3)]
THUMB = ['finger1-1', 'finger1-2', 'finger1-3']


def rot(e):
    p, y, r = (math.radians(v) for v in e)
    return (Matrix.Rotation(y, 3, 'Z') @ Matrix.Rotation(p, 3, 'X') @ Matrix.Rotation(r, 3, 'Y'))


def frac(e, f):
    return rot([v * f for v in e])


class Rig:
    """Computes posed armature-space matrices for a chain of bones."""

    def __init__(self, ob):
        self.ob = ob
        self.bones = ob.data.bones
        self.posed = {}
        for pb in ob.pose.bones:
            pb.rotation_mode = 'QUATERNION'
            pb.matrix_basis = Matrix.Identity(4)

    def rest(self, n):
        return self.bones[n].matrix_local

    def default(self, n):
        """Posed matrix of n if its own basis were identity."""
        b = self.bones[n]
        if b.parent is None:
            return self.rest(n).copy()
        return self.get(b.parent.name) @ (self.rest(b.parent.name).inverted() @ self.rest(n))

    def get(self, n):
        if n not in self.posed:
            self.posed[n] = self.default(n)
        return self.posed[n]

    def set_rot(self, n, R3, head=None):
        d = self.default(n)
        m = R3.to_4x4()
        m.translation = head if head is not None else d.translation
        self.posed[n] = m
        for c in self.bones[n].children_recursive:
            self.posed.pop(c.name, None)

    def head(self, n):
        return self.get(n).translation.copy()

    def axis(self, n):
        return self.get(n).to_3x3().col[1].normalized()

    def aim(self, n, target, twist=0.0):
        """Rotate bone n (minimal swing) so its axis points at target."""
        d = self.default(n)
        h = d.translation
        q = d.to_3x3().col[1].normalized().rotation_difference((Vector(target) - h).normalized())
        R = q.to_matrix() @ d.to_3x3()
        if twist:
            R = Matrix.Rotation(twist, 3, (Vector(target) - h).normalized()) @ R
        self.set_rot(n, R, h)

    def apply(self):
        # parents first so each basis is computed against final parent poses
        for b in self.bones:
            n = b.name
            if n not in self.posed:
                continue
            if b.parent:
                parent_rest = self.get(b.parent.name) @ (self.rest(b.parent.name).inverted() @ self.rest(n))
            else:
                parent_rest = self.rest(n)
            self.ob.pose.bones[n].matrix_basis = parent_rest.inverted() @ self.posed[n]

    def length(self, *names):
        return sum(self.bones[n].length for n in names)


def two_bone(a, t, l1, l2, pole):
    a, t = Vector(a), Vector(t)
    dv = t - a
    d = dv.length
    miss = max(0.0, d - (l1 + l2 - 1e-4))
    d = min(max(d, abs(l1 - l2) + 1e-3), l1 + l2 - 1e-4)
    u = dv.normalized()
    x = (l1 * l1 + d * d - l2 * l2) / (2 * d)
    h = math.sqrt(max(l1 * l1 - x * x, 0.0))
    p = Vector(pole)
    p = p - u * p.dot(u)
    if p.length < 1e-6:
        p = u.orthogonal()
    p.normalize()
    return a + u * x + p * h, a + u * d, miss


def frame(d, n):
    d = Vector(d).normalized()
    n = Vector(n)
    n = (n - d * n.dot(d))
    if n.length < 1e-6:
        n = d.orthogonal()
    n.normalize()
    return Matrix((d, n, d.cross(n))).transposed()


def swing_twist(q, axis):
    """Split rotation q into twist about axis and the remaining swing."""
    a = Vector(axis).normalized()
    p = a * Vector(q[1:]).dot(a)
    tw = Quaternion((q.w, p.x, p.y, p.z))
    if tw.magnitude < 1e-8:
        return Quaternion()
    tw.normalize()
    return tw


class Poser:
    def __init__(self, rig_ob, S=1.0):
        self.ob = rig_ob
        self.S = S
        self.R = Rig(rig_ob)
        B = rig_ob.data.bones
        self.hand_rest = {}
        for s in 'LR':
            w = B['wrist.' + s].head_local
            f3 = B['finger3-1.' + s].head_local
            ix, pk = B['finger2-1.' + s].head_local, B['finger5-1.' + s].head_local
            d0 = (f3 - w).normalized()
            p0 = d0.cross(ix - pk).normalized() * (1 if s == 'L' else -1)
            self.hand_rest[s] = (frame(d0, p0), (f3 - w).length * 0.62)
        self.foot_rest = {}
        for s in 'LR':
            a = B['foot.' + s].head_local
            t = B['toe3-1.' + s].head_local
            self.foot_rest[s] = (frame(t - a, Vector((0, 0, 1))), a.z)
        self.base_marks = {'stand': B['root'].head_local.copy(), 'floor': Vector((0, 0, 0))}
        self.marks = dict(self.base_marks)
        self.warnings = []

    # ---------------- points
    def P(self, v, extra=None):
        if v is None:
            return None
        if isinstance(v, dict):
            name = v['rel']
            table = dict(self.marks, **(extra or {}))
            if name not in table:
                raise KeyError('unknown landmark "%s" (have: %s)' % (name, ', '.join(sorted(table))))
            return table[name] + Vector(v.get('off', (0, 0, 0))) * self.S
        return Vector(v) * self.S

    # ---------------- torso
    def torso(self, spec):
        R = self.R
        Rp = rot(spec.get('pelvis', (0, 0, 0)))
        chest = spec.get('chest', (0, 0, 0))
        headr = spec.get('head', (0, 0, 0))
        root_rest = R.rest('root')
        self.marks = dict(self.base_marks)
        root_at = self.P(spec['root']) if 'root' in spec else root_rest.translation
        R.set_rot('root', Rp @ root_rest.to_3x3(), root_at)
        # pelvis.L/R and legs follow root; spine bends progressively
        acc = 0.0
        for n, f in SPINE:
            acc += f
            R.set_rot(n, Rp @ frac(chest, acc) @ R.rest(n).to_3x3())
        Rc = Rp @ rot(chest)
        acc = 0.0
        for n, f in NECK:
            acc += f
            R.set_rot(n, Rc @ frac(headr, acc) @ R.rest(n).to_3x3())
        self.Rp, self.Rc = Rp, Rc
        S = self.S
        sp1 = R.head('spine01')
        self.marks = {
            'root': R.head('root'), 'floor': Vector((0, 0, 0)), 'stand': self.base_marks['stand'],
            'neck_base': R.head('neck01'), 'head': R.head('head'),
            'head_top': R.get('head').translation + R.axis('head') * R.bones['head'].length,
            'upper_back': R.head('neck01') + Rc @ Vector((0, 0.075, -0.05)) * S,
            'chest_front': sp1 + Rc @ Vector((0, -0.13, 0.03)) * S,
            'navel': R.head('spine04') + Rc @ Vector((0, -0.11, -0.02)) * S,
            'shoulder_L': R.head('upperarm01.L'), 'shoulder_R': R.head('upperarm01.R'),
            'hip_L': R.head('upperleg01.L'), 'hip_R': R.head('upperleg01.R'),
        }

    # ---------------- arms
    def arm(self, s, h, props):
        R = self.R
        sh = R.head('upperarm01.' + s)
        sx = 1 if s == 'L' else -1
        F0, palm_off = self.hand_rest[s]
        grip_kind = h.get('grip', 'fist') if h else 'open'
        if h and 'at' in h:
            g = self.P(h['at'], props)
        else:
            g = sh + self.Rp @ Vector((0.05 * sx, -0.02, -0.66)) * self.S
        d = Vector(h['dir']) if h and 'dir' in h else (g - sh)
        d.normalize()
        palm = Vector(h['palm']) if h and 'palm' in h else self.Rc @ Vector((-sx, 0, 0))
        wrist_t = g - d * palm_off
        pole = Vector(h['pole']) if h and 'pole' in h else self.Rc @ Vector((0.6 * sx, 0.8, -0.2))
        l1 = R.length('upperarm01.' + s, 'upperarm02.' + s)
        l2 = R.length('lowerarm01.' + s, 'lowerarm02.' + s)
        el, wr, miss = two_bone(sh, wrist_t, l1, l2, pole)
        if miss > 0.01:
            self.warnings.append('hand %s is %.0f mm out of reach' % (s, miss * 1000))
        R.aim('upperarm01.' + s, el)
        R.aim('upperarm02.' + s, el)
        R.aim('lowerarm01.' + s, wr)
        R.aim('lowerarm02.' + s, wr)
        # hand orientation, with forearm twist taking a share
        F1 = frame(d, palm)
        want = F1 @ F0.inverted() @ R.rest('wrist.' + s).to_3x3()
        cur = R.default('wrist.' + s).to_3x3()
        qrel = (want @ cur.inverted()).to_quaternion()
        fa = (wr - el).normalized()
        tw = swing_twist(qrel, fa)
        ang = tw.angle if tw.axis.dot(fa) >= 0 else -tw.angle
        if ang > math.pi:
            ang -= 2 * math.pi
        R.aim('lowerarm01.' + s, wr, ang * 0.3)
        R.aim('lowerarm02.' + s, wr, ang * 0.65)
        R.set_rot('wrist.' + s, want)
        self.curl(s, grip_kind)
        return wr + d * palm_off, d, F1

    def curl(self, s, kind):
        ang = {'fist': 72, 'hook': 55, 'open': 14, 'flat': -12}.get(kind, 14)
        th = {'fist': 30, 'hook': 10, 'open': 8, 'flat': 0}.get(kind, 8)
        for n in FINGERS:
            k = int(n[-1])
            self._curl(n + '.' + s, ang * (0.9 if k == 1 else 1.0))
        for n in THUMB:
            self._curl(n + '.' + s, th)

    def _curl(self, n, deg):
        R = self.R
        d = R.default(n).to_3x3()
        R.set_rot(n, d @ Matrix.Rotation(math.radians(deg), 3, 'X'))

    # ---------------- legs
    def leg(self, s, f, props):
        R = self.R
        hip = R.head('upperleg01.' + s)
        sx = 1 if s == 'L' else -1
        F0, ank_h = self.foot_rest[s]
        f = f or {}
        d = Vector(f.get('dir', (0.14 * sx, -1, 0)))
        d.normalize()
        up = Vector(f.get('up', (0, 0, 1)))
        if 'floor' in f:
            x, y = f['floor']
            ank = Vector((x, y, 0)) * self.S + Vector((0, 0, ank_h))
        elif 'at' in f:
            ank = self.P(f['at'], props)
        else:
            ank = Vector((hip.x + 0.02 * sx * self.S, hip.y, ank_h))
        pole = Vector(f.get('pole', (d.x, d.y, 0) if abs(d.z) < 0.9 else self.Rp @ Vector((0, -1, 0))))
        l1 = R.length('upperleg01.' + s, 'upperleg02.' + s)
        l2 = R.length('lowerleg01.' + s, 'lowerleg02.' + s)
        kn, an, miss = two_bone(hip, ank, l1, l2, pole)
        if miss > 0.01:
            self.warnings.append('foot %s is %.0f mm out of reach' % (s, miss * 1000))
        R.aim('upperleg01.' + s, kn)
        R.aim('upperleg02.' + s, kn)
        R.aim('lowerleg01.' + s, an)
        R.aim('lowerleg02.' + s, an)
        R.set_rot('foot.' + s, frame(d, up) @ F0.inverted() @ R.rest('foot.' + s).to_3x3())
        if f.get('toes') == 'bent':  # toes flexed for push-ups and kneeling
            for t in ('toe%d-1' % i for i in range(1, 6)):
                dd = R.default(t + '.' + s).to_3x3()
                R.set_rot(t + '.' + s, dd @ Matrix.Rotation(math.radians(45), 3, 'X'))

    # ---------------- whole pose
    def pose(self, spec, props=None):
        """props: object with .marks (anchors) and .attach(hand results)."""
        self.warnings = []
        self.torso(spec)
        anchors = props.resolve(self) if props else {}
        hands = spec.get('hands', {})
        res = {}
        for s in 'LR':
            res[s] = self.arm(s, hands.get(s), anchors)
        for s in 'LR':
            self.leg(s, spec.get('feet', {}).get(s), anchors)
        self.R.apply()
        return res


def info(rig_ob):
    """Rest landmarks and limb lengths, for writing poses (fig.sh marks)."""
    p = Poser(rig_ob)
    p.torso({})
    R = p.R
    out = {k: [round(c, 3) for c in v] for k, v in p.marks.items()}
    out['arm_length_shoulder_to_palm'] = round(R.length('upperarm01.L', 'upperarm02.L', 'lowerarm01.L', 'lowerarm02.L') + p.hand_rest['L'][1], 3)
    out['leg_length_hip_to_ankle'] = round(R.length('upperleg01.L', 'upperleg02.L', 'lowerleg01.L', 'lowerleg02.L'), 3)
    out['ankle_height'] = round(p.foot_rest['L'][1], 3)
    return out
