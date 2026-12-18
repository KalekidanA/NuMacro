"""Muscle atlas: sculpts muscle definition into the body and writes the
muscle-group masks used for the orange highlights.

Every muscle is an ellipsoid placed on the body surface from rig landmarks.
Inside it the skin is pushed out (a soft bump), and a thin groove is cut
along its edge, which gives the separated, illustrated anatomy look. The same
ellipsoid gives the highlight mask, so colour always follows the muscle shape.
Groups match exercises.json: chest shoulders back biceps triceps core glutes
quads hamstrings calves.
"""
import math
import numpy as np
import bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

FRONT, BACK, LEFT, UP = Vector((0, -1, 0)), Vector((0, 1, 0)), Vector((1, 0, 0)), Vector((0, 0, 1))
GROUPS = ['chest', 'shoulders', 'back', 'biceps', 'triceps', 'core', 'glutes', 'quads', 'hamstrings', 'calves']


def atlas(L):
    """Muscles for the left side (mirrored for the right). L = landmark helper.
    Each muscle: (group or None, [parts], height mm). A part is
    (surface hit, long-axis direction, half-length, half-width); the parts of
    one muscle merge into one shape with a single outline."""
    M = []
    P = lambda p, d, ax, ru, rv: (L.hit(L.T(p), d), Vector(ax), ru, rv)
    bone = L.bone
    # ---------- chest: one fan-shaped pectoral
    M.append(('chest', [P((0.07, 0.03, 1.455), FRONT, (1, 0, 0.25), 0.075, 0.035),
                        P((0.075, 0.03, 1.405), FRONT, (1, 0, 0.12), 0.085, 0.05),
                        P((0.07, 0.03, 1.36), FRONT, (1, 0, 0.35), 0.075, 0.04),
                        P((0.15, 0.0, 1.45), FRONT + LEFT * 0.5, (1, 0, 0.6), 0.05, 0.03)], 12))
    # ---------- core
    for z in (1.285, 1.225, 1.165):
        M.append(('core', [P((0.032, 0.02, z), FRONT, UP, 0.03, 0.026)], 6))
    M.append(('core', [P((0.034, 0.02, 1.09), FRONT, UP, 0.055, 0.027)], 5))
    M.append(('core', [P((0.105, 0.02, 1.17), FRONT + LEFT * 1.4, (-0.3, 0, 1), 0.085, 0.04),
                       P((0.10, 0.02, 1.25), FRONT + LEFT * 1.6, (-0.3, 0, 1), 0.05, 0.03)], 6))  # obliques
    for z in (1.295, 1.335):
        M.append((None, [P((0.08, 0.03, z), FRONT * 0.5 + LEFT, (-1, 0, -0.35), 0.033, 0.013)], 4))  # serratus
    # ---------- shoulders: three deltoid heads
    a0, a1 = bone('upperarm01', 0.0), bone('upperarm02', 0.45)
    ax = (a1 - a0).normalized()
    c = a0.lerp(a1, 0.3)
    for d, h in ((FRONT + LEFT * 0.2, 11), (LEFT + UP * 0.4, 12), (BACK + LEFT * 0.2, 10)):
        M.append(('shoulders', [(L.hit(c, L.perp(d, ax)), ax, 0.09, 0.05)], h))
    # ---------- back
    M.append(('back', [P((0.09, 0.0, 1.57), UP + BACK * 0.7, (1, 0, -0.3), 0.08, 0.035),
                       P((0.045, 0.0, 1.50), BACK, (0.3, 0, -1), 0.07, 0.045),
                       P((0.035, 0.0, 1.40), BACK, (-0.3, 0, -1), 0.08, 0.035)], 8))        # trapezius
    M.append(('back', [P((0.12, 0.02, 1.36), BACK + LEFT * 0.9, (-0.3, 0, -1), 0.10, 0.06),
                       P((0.09, 0.02, 1.24), BACK + LEFT * 0.4, (-0.5, 0, -1), 0.10, 0.045)], 10))  # latissimus
    M.append(('back', [P((0.105, 0.02, 1.455), BACK, (1, 0, -0.4), 0.055, 0.04)], 7))       # infraspinatus/teres
    M.append(('back', [P((0.033, 0.0, 1.17), BACK, UP, 0.10, 0.025)], 6))                 # erectors
    # ---------- arms
    u0, u1 = bone('upperarm02', 0.0), bone('upperarm02', 1.0)
    ua = (u1 - u0).normalized()
    M.append(('biceps', [(L.hit(u0.lerp(u1, 0.55), L.perp(FRONT, ua)), ua, 0.105, 0.036)], 11))
    M.append(('triceps', [(L.hit(u0.lerp(u1, 0.42), L.perp(BACK + LEFT * 0.7, ua)), ua, 0.10, 0.032)], 9))
    M.append(('triceps', [(L.hit(u0.lerp(u1, 0.50), L.perp(BACK - LEFT * 0.6, ua)), ua, 0.115, 0.03)], 8))
    f0, f1 = bone('lowerarm01', 0.0), bone('lowerarm02', 1.0)
    fa = (f1 - f0).normalized()
    for d in (LEFT + UP, -LEFT + UP * 0.2, -UP):
        M.append((None, [(L.hit(f0.lerp(f1, 0.3), L.perp(d, fa)), fa, 0.125, 0.026)], 4))
    # ---------- hips and legs
    M.append(('glutes', [P((0.08, 0.0, 0.95), BACK, (0.5, 0, -1), 0.11, 0.08),
                         P((0.115, 0.0, 1.02), BACK * 0.5 + LEFT, (0.3, 0, -1), 0.07, 0.05)], 12))
    t0, t1 = bone('upperleg02', 0.0), bone('upperleg02', 1.0)
    ta = (t1 - t0).normalized()
    H = lambda t, d: L.hit(t0.lerp(t1, t), L.perp(d, ta))
    M.append(('quads', [(H(0.45, FRONT), ta, 0.2, 0.042)], 11))                  # rectus femoris
    M.append(('quads', [(H(0.55, FRONT * 0.5 + LEFT), ta, 0.19, 0.046)], 11))     # vastus lateralis
    M.append(('quads', [(H(0.80, FRONT * 0.8 - LEFT), ta, 0.09, 0.042)], 13))     # vastus medialis
    M.append((None, [(H(0.25, -LEFT + FRONT * 0.3), ta, 0.13, 0.04)], 6))         # adductors
    M.append(('hamstrings', [(H(0.55, BACK + LEFT * 0.5), ta, 0.18, 0.037)], 9))
    M.append(('hamstrings', [(H(0.55, BACK - LEFT * 0.5), ta, 0.18, 0.035)], 9))
    s0, s1 = bone('lowerleg01', 0.0), bone('lowerleg02', 1.0)
    sa = (s1 - s0).normalized()
    S = lambda t, d: L.hit(s0.lerp(s1, t), L.perp(d, sa))
    M.append(('calves', [(S(0.28, BACK - LEFT * 0.5), sa, 0.115, 0.036)], 12))
    M.append(('calves', [(S(0.25, BACK + LEFT * 0.5), sa, 0.10, 0.033)], 11))
    M.append(('calves', [(S(0.55, LEFT), sa, 0.10, 0.022)], 5))
    M.append((None, [(S(0.35, FRONT + LEFT * 0.6), sa, 0.15, 0.024)], 4))          # tibialis
    return M


class Landmarks:
    def __init__(self, body, rig):
        self.bvh = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
        self.bones = rig.data.bones
        self.mw = body.matrix_world

    def T(self, p):
        """Map a point given in male reference coordinates onto this body."""
        root = self.bones['root'].head_local.z
        neck = self.bones['neck01'].head_local.z
        sx = self.bones['clavicle.L'].tail_local.x / 0.129
        sz = (neck - root) / (1.64 - 1.041)
        return Vector((p[0] * sx, p[1] * sx, root + (p[2] - 1.041) * sz))

    def bone(self, name, t):
        b = self.bones[name + '.L'] if name + '.L' in self.bones else self.bones[name]
        return b.head_local.lerp(b.tail_local, t)

    @staticmethod
    def perp(d, axis):
        d = Vector(d)
        return (d - axis * d.dot(axis)).normalized()

    def hit(self, p, d):
        d = Vector(d).normalized()
        p = Vector(p)
        for k in (1.0, 0.6, 0.3, 0.0):
            loc, nrm, i, dist = self.bvh.ray_cast(Vector((p.x * k, p.y * k, p.z)), d)
            if loc is not None:
                break
        if loc is None:
            raise RuntimeError('landmark ray missed body from %s toward %s' % (tuple(p), tuple(d)))
        return loc, nrm


def paint(body, sex, rig=None):
    rig = rig or bpy.data.objects['rig']
    # subdivide for sculpt detail (weights are interpolated by Blender)
    bpy.context.view_layer.objects.active = body
    sub = body.modifiers.new('pre', 'SUBSURF')
    sub.levels = 3
    bpy.ops.object.modifier_move_to_index(modifier='pre', index=0)
    bpy.ops.object.modifier_apply(modifier='pre')
    me = body.data
    n = len(me.vertices)
    co = np.empty(n * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    nr = np.empty(n * 3); me.vertices.foreach_get('normal', nr); nr = nr.reshape(-1, 3)

    L = Landmarks(body, rig)
    musc = atlas(L)
    gain = 0.9 if sex == 'male' else 0.47   # P40d: 40% lower than P40b
    disp = np.zeros(n)
    masks = {g: np.zeros(n) for g in GROUPS}
    fibre = np.zeros(n); fcov_r = np.full(n, 9.0)
    for side in (1, -1):
        mir = np.array([side, 1, 1])
        for g, parts, h in musc:
            r = np.full(n, 9.0)
            fac = np.zeros(n)
            fb = np.zeros(n)
            for (c, cn), axis, ru, rv in parts:
                c = np.array(c) * mir; cn = np.array(cn) * mir; u = np.array(axis, float) * mir
                u = u - cn * u.dot(cn); u /= np.linalg.norm(u)
                v = np.cross(cn, u)
                rn = max(rv * 1.7, 0.05)
                d = co - c
                rp = np.sqrt((d @ u / ru) ** 2 + (d @ v / rv) ** 2 + (d @ cn / rn) ** 2)
                f = np.clip((nr @ cn - 0.05) / 0.4, 0, 1)
                better = rp < r
                fac = np.where(better, f, fac)
                fb = np.where(better, d @ v / 0.003, fb)
                r = np.minimum(r, rp)
            r2 = np.minimum(r * r, 1)
            sm = np.clip((1 - r) / 0.5, 0, 1)
            bump = sm * sm * (3 - 2 * sm) * fac          # flat top, soft fall-off
            groove = np.exp(-((r - 1.0) / 0.035) ** 2) * fac
            g_gain = gain * (0.25 if (sex == 'female' and g == 'chest') else 1.0) * (0.55 if g == 'core' else 1.0)
            disp += g_gain * (h * 0.001 * bump - 0.0007 * groove)
            inside = (r < 0.97) & (fac > 0.3)
            fibre = np.where(inside & (r < fcov_r), fb, fibre)
            fcov_r = np.where(inside & (r < fcov_r), r, fcov_r)
            if g:
                mk = np.clip((1.0 - r) / 0.3, 0, 1) * (fac > 0.3)
                masks[g] = np.maximum(masks[g], mk)
    co += nr * disp[:, None]
    me.vertices.foreach_set('co', co.ravel())
    for g, mk in masks.items():
        at = me.attributes.new('m_' + g, 'FLOAT', 'POINT')
        at.data.foreach_set('value', mk.astype(np.float32))
    for name, vals in (('fibre', fibre), ('fmask', np.clip((1.0 - fcov_r) / 0.25, 0, 1))):
        at = me.attributes.new(name, 'FLOAT', 'POINT')
        at.data.foreach_set('value', vals.astype(np.float32))
    me.update()
