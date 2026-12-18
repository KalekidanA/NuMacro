"""Clothing and hair shells cut from the body itself, so they deform with the
same skin weights: black fitted shorts (both), black sports top (female),
short dark hair (male) or hair with a bun (female), simple eyes."""
import numpy as np
import bpy, bmesh
from mathutils import Vector

ARM_BONES = ('clavicle', 'shoulder01', 'upperarm', 'lowerarm', 'wrist', 'finger', 'metacarpal')


def _weights(body, prefixes):
    """Max weight per vertex over vertex groups whose name starts with a prefix."""
    n = len(body.data.vertices)
    w = np.zeros(n)
    idx = {vg.index for vg in body.vertex_groups if vg.name.startswith(prefixes)}
    for v in body.data.vertices:
        for g in v.groups:
            if g.group in idx and g.weight > w[v.index]:
                w[v.index] = g.weight
    return w


def shell(body, rig, name, keep, offset, thick=0.0, cuts=()):
    """Copy the faces touching `keep`, cut cleanly by planes, pushed out by offset.
    cuts: (point, normal) pairs; geometry on the normal side is kept."""
    ob = body.copy()
    ob.data = body.data.copy()
    ob.name = ob.data.name = name
    bpy.context.scene.collection.objects.link(ob)
    for m in list(ob.modifiers):
        if m.type != 'ARMATURE':
            ob.modifiers.remove(m)
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bm.verts.ensure_lookup_table()
    dead = [f for f in bm.faces if not any(keep[v.index] for v in f.verts)]
    bmesh.ops.delete(bm, geom=dead, context='FACES')
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context='VERTS')
    for p, nrm in cuts:
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=Vector(p), plane_no=-Vector(nrm), clear_outer=True)
    _transfer_weights(bm, ob)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * offset
    bm.to_mesh(ob.data); bm.free()
    for a in [a.name for a in ob.data.attributes if a.name.startswith('m_')]:
        ob.data.attributes.remove(ob.data.attributes[a])
    if thick:
        s = ob.modifiers.new('thick', 'SOLIDIFY'); s.thickness = thick; s.offset = 1
    sub = ob.modifiers.new('subd', 'SUBSURF'); sub.levels, sub.render_levels = 0, 1
    ob.parent = rig
    return ob


def _transfer_weights(bm, ob):
    """bisect makes new vertices on cut edges; bmesh interpolates deform weights."""
    pass


def make(body, rig, sex, joint):
    me = body.data
    n = len(me.vertices)
    co = np.empty(n * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    B = rig.data.bones
    arm = _weights(body, ARM_BONES) > 0.05
    headw = _weights(body, ('head', 'jaw', 'eye', 'oculi', 'orbicularis', 'oris', 'levator', 'temporalis', 'risorius', 'special', 'tongue'))
    root_z = B['root'].head_local.z
    knee_z = B['lowerleg01.L'].head_local.z
    hip_z = B['upperleg02.L'].head_local.z
    limb = _weights(body, ('upperarm', 'lowerarm', 'wrist', 'finger', 'metacarpal')) > 0.3
    torso = ~arm & (co[:, 2] > knee_z)

    # ---- shorts: waist to mid thigh
    hem = hip_z - (hip_z - knee_z) * (0.42 if sex == 'male' else 0.28)
    waist = root_z + (0.035 if sex == 'male' else 0.02)
    shell(body, rig, 'cloth_shorts', torso & (co[:, 2] < waist + 0.03) & (co[:, 2] > hem - 0.03), 0.0045, 0.002,
          cuts=[((0, 0, waist), (0, 0.18, -1)), ((0, 0, hem), (0, 0, 1))])

    # ---- waistband
    shell(body, rig, 'cloth_band', torso & (co[:, 2] < waist + 0.03) & (co[:, 2] > waist - 0.05), 0.0075, 0.002,
          cuts=[((0, 0, waist), (0, 0.18, -1)), ((0, 0, waist - 0.032), (0, 0.18, 1))])

    # ---- female sports top
    if sex == 'female':
        sh_z = B['shoulder01.L'].head_local.z
        br = B['breast.L'].tail_local
        lo = br.z - 0.07
        hi = br.z + 0.115
        band = ~limb & (headw < 0.05) & (co[:, 2] > lo - 0.02) & (co[:, 2] < hi + 0.05)
        shell(body, rig, 'cloth_top', band, 0.004, 0.002,
              cuts=[((0, 0, lo), (0, 0, 1)), ((0, 0, hi), (0, 0.35, -1))])
        sx = B['clavicle.L'].tail_local.x * 0.72
        for side in (1, -1):
            x = sx * side
            strap = ~limb & (headw < 0.05) & (co[:, 2] > hi - 0.06) & (np.abs(co[:, 0] - x) < 0.05)
            shell(body, rig, 'cloth_strap', strap, 0.0042, 0.002,
                  cuts=[((x - 0.014, 0, 0), (1, 0, 0)), ((x + 0.014, 0, 0), (-1, 0, 0)), ((0, 0, hi - 0.05), (0, 0, 1)),
                        ((0, 0, sh_z + 0.025), (0, 0, -1))])

    # ---- hair cap
    eye = B['eye.L'].head_local
    up = co[:, 2] - eye.z
    back = co[:, 1] - eye.y
    side = np.abs(co[:, 0])
    cap = (headw > 0.3) & (up > -0.09)
    hl = Vector((0, eye.y, eye.z + 0.05))   # hairline plane through the forehead, sloping back
    hair = shell(body, rig, 'hair_cap', cap, 0.004 if sex == 'male' else 0.008, 0.002,
                 cuts=[(hl, (0, 0.62, 0.78)), ((0, eye.y, eye.z - 0.065), (0, 0, 1)),
                       ((0.0, eye.y + 0.065, eye.z + 0.01), (0, 0.5, 0.86))])
    if sex == 'female':
        top = B['head'].tail_local
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.042, location=(0, top.y + 0.055, top.z - 0.03), segments=24, ring_count=12)
        bun = bpy.context.active_object; bun.name = 'hair_bun'
        bun.scale = (1, 0.9, 0.85)
        _bone_parent(bun, rig, 'head')

    # ---- eyes
    for s in ('L', 'R'):
        e = B['eye.' + s]
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.0135, location=e.head_local + Vector((0, -0.003, 0)), segments=20, ring_count=10)
        ob = bpy.context.active_object; ob.name = 'eye_' + s
        bpy.ops.object.shade_smooth()
        _bone_parent(ob, rig, 'head')
        # eyebrow: thin dark bar above the eye
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.01, location=e.head_local + Vector((0.002 * (1 if s == 'L' else -1), -0.0245, 0.0255)), segments=16, ring_count=8)
        br = bpy.context.active_object; br.name = 'hair_brow_' + s
        br.scale = (1.9, 0.3, 0.32)
        br.rotation_euler[1] = 0.12 * (1 if s == 'L' else -1)
        bpy.ops.object.shade_smooth()
        _bone_parent(br, rig, 'head')


def _bone_parent(ob, rig, bone):
    mw = ob.matrix_world.copy()
    ob.parent = rig
    ob.parent_type = 'BONE'
    ob.parent_bone = bone
    bpy.context.view_layer.update()
    ob.matrix_world = mw
