"""Materials: grey anatomy skin with muscle-group highlight, near-black cloth."""
import bpy

SKIN = (0.62, 0.62, 0.62)          # light neutral grey
PRIMARY = (1.0, 0.102, 0.0137)     # #FF5A1F
SECONDARY = (1.0, 0.50, 0.30)      # pale peach of the accent (#FFBB95 approx in sRGB)
CLOTH = (0.012, 0.012, 0.013)
GROUPS = ['chest', 'shoulders', 'back', 'biceps', 'triceps', 'core', 'glutes', 'quads', 'hamstrings', 'calves']


def skin_mat(primary, secondary):
    m = bpy.data.materials.new('skin')
    m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    bsdf = N['Principled BSDF']
    bsdf.inputs['Roughness'].default_value = 0.6
    bsdf.inputs['Specular IOR Level'].default_value = 0.22
    bsdf.inputs['Subsurface Weight'].default_value = 0.14
    bsdf.inputs['Subsurface Radius'].default_value = (0.012, 0.006, 0.004)
    col = N.new('ShaderNodeRGB'); col.outputs[0].default_value = (*SKIN, 1)
    # faint large-scale tone variation (keeps it light grey)
    tn = N.new('ShaderNodeTexNoise'); tn.inputs['Scale'].default_value = 7; tn.inputs['Detail'].default_value = 2
    tr = N.new('ShaderNodeMapRange'); tr.inputs['To Min'].default_value = 0.9; tr.inputs['To Max'].default_value = 1.05
    L.new(tn.outputs['Fac'], tr.inputs['Value'])
    tm = N.new('ShaderNodeMix'); tm.data_type = 'RGBA'; tm.blend_type = 'MULTIPLY'; tm.inputs['Factor'].default_value = 1.0
    L.new(col.outputs[0], tm.inputs[6]); L.new(tr.outputs[0], tm.inputs[7])
    out = tm.outputs[2]

    def mask_of(groups):
        acc = None
        for g in groups:
            a = N.new('ShaderNodeAttribute'); a.attribute_name = 'm_' + g; a.attribute_type = 'GEOMETRY'
            f = a.outputs['Fac']
            if acc is None:
                acc = f
            else:
                mx = N.new('ShaderNodeMath'); mx.operation = 'MAXIMUM'
                L.new(acc, mx.inputs[0]); L.new(f, mx.inputs[1]); acc = mx.outputs[0]
        return acc

    for groups, c in ((secondary, SECONDARY), (primary, PRIMARY)):
        if not groups:
            continue
        mk = mask_of(groups)
        mix = N.new('ShaderNodeMix'); mix.data_type = 'RGBA'
        L.new(mk, mix.inputs['Factor'])
        mix.blend_type = 'MULTIPLY'
        L.new(out, mix.inputs[6]); mix.inputs[7].default_value = (c[0] / SKIN[0], c[1] / SKIN[0], c[2] / SKIN[0], 1)
        out = mix.outputs[2]
    # cavity darkening for the illustrated look
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.samples = 8; ao.inputs['Distance'].default_value = 0.03
    L.new(out, ao.inputs['Color'])
    ramp = N.new('ShaderNodeMapRange')
    ramp.inputs['From Min'].default_value = 0.0; ramp.inputs['To Min'].default_value = 0.3
    L.new(ao.outputs['AO'], ramp.inputs['Value'])
    mul = N.new('ShaderNodeMix'); mul.data_type = 'RGBA'; mul.blend_type = 'MULTIPLY'
    mul.inputs['Factor'].default_value = 1.0
    L.new(out, mul.inputs[6]); L.new(ramp.outputs[0], mul.inputs[7])
    L.new(mul.outputs[2], bsdf.inputs['Base Color'])
    # fibre lines along each muscle + fine pore noise
    fa = N.new('ShaderNodeAttribute'); fa.attribute_name = 'fibre'; fa.attribute_type = 'GEOMETRY'
    fm = N.new('ShaderNodeAttribute'); fm.attribute_name = 'fmask'; fm.attribute_type = 'GEOMETRY'
    sc = N.new('ShaderNodeMath'); sc.operation = 'MULTIPLY'; sc.inputs[1].default_value = 6.2832
    L.new(fa.outputs['Fac'], sc.inputs[0])
    sn = N.new('ShaderNodeMath'); sn.operation = 'SINE'; L.new(sc.outputs[0], sn.inputs[0])
    wt = N.new('ShaderNodeMath'); wt.operation = 'MULTIPLY'
    L.new(sn.outputs[0], wt.inputs[0]); L.new(fm.outputs['Fac'], wt.inputs[1])
    b1 = N.new('ShaderNodeBump'); b1.inputs['Strength'].default_value = 0.12; b1.inputs['Distance'].default_value = 0.0015
    L.new(wt.outputs[0], b1.inputs['Height'])
    nz = N.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 1400; nz.inputs['Detail'].default_value = 3
    b2 = N.new('ShaderNodeBump'); b2.inputs['Strength'].default_value = 0.08; b2.inputs['Distance'].default_value = 0.0004
    L.new(nz.outputs['Fac'], b2.inputs['Height']); L.new(b1.outputs['Normal'], b2.inputs['Normal'])
    L.new(b2.outputs['Normal'], bsdf.inputs['Normal'])
    return m


def flat_mat(name, color, rough=0.6, sheen=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*color, 1)
    b.inputs['Roughness'].default_value = rough
    if sheen:
        b.inputs['Sheen Weight'].default_value = sheen
    return m


def hair_mat(sex='male', eye_z=1.6):
    """Dark hair with fine strand texture; fades into the skin at the hairline and,
    for the male, shortens toward the sides (object coordinates = rest pose)."""
    m = bpy.data.materials.get('hair') or bpy.data.materials.new('hair')
    m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    b = N['Principled BSDF']
    b.inputs['Roughness'].default_value = 0.5
    b.inputs['Sheen Weight'].default_value = 0.3
    tc = N.new('ShaderNodeTexCoord')
    # strand texture: stretched noise gives fine, dark/light strands
    mp = N.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (260, 260, 60)
    L.new(tc.outputs['Object'], mp.inputs['Vector'])
    nz = N.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 1.0; nz.inputs['Detail'].default_value = 4
    L.new(mp.outputs[0], nz.inputs['Vector'])
    cr = N.new('ShaderNodeValToRGB')
    cr.color_ramp.elements[0].color = (0.004, 0.004, 0.004, 1)
    cr.color_ramp.elements[1].color = (0.11, 0.09, 0.08, 1)
    L.new(nz.outputs['Fac'], cr.color_ramp.inputs[0] if False else cr.inputs['Fac'])
    L.new(cr.outputs['Color'], b.inputs['Base Color'])
    bump = N.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = 1.0; bump.inputs['Distance'].default_value = 0.002
    L.new(nz.outputs['Fac'], bump.inputs['Height']); L.new(bump.outputs['Normal'], b.inputs['Normal'])
    # fade: height above the hairline, minus a side term for the male
    sep = N.new('ShaderNodeSeparateXYZ'); L.new(tc.outputs['Object'], sep.inputs[0])
    ab = N.new('ShaderNodeMath'); ab.operation = 'ABSOLUTE'; L.new(sep.outputs['X'], ab.inputs[0])
    side = N.new('ShaderNodeMath'); side.operation = 'MULTIPLY'
    side.inputs[1].default_value = 0.9 if sex == 'male' else 0.25
    L.new(ab.outputs[0], side.inputs[0])
    hz = N.new('ShaderNodeMath'); hz.operation = 'SUBTRACT'; L.new(sep.outputs['Z'], hz.inputs[0])
    hz.inputs[1].default_value = eye_z + 0.012
    hs = N.new('ShaderNodeMath'); hs.operation = 'SUBTRACT'; L.new(hz.outputs[0], hs.inputs[0]); L.new(side.outputs[0], hs.inputs[1])
    fade = N.new('ShaderNodeMapRange'); fade.clamp = True
    fade.inputs['From Min'].default_value = 0.0; fade.inputs['From Max'].default_value = 0.035
    L.new(hs.outputs[0], fade.inputs['Value'])
    tr = N.new('ShaderNodeBsdfTransparent')
    mx = N.new('ShaderNodeMixShader')
    L.new(fade.outputs[0], mx.inputs['Fac']); L.new(tr.outputs[0], mx.inputs[1]); L.new(b.outputs[0], mx.inputs[2])
    out = N['Material Output']; L.new(mx.outputs[0], out.inputs['Surface'])
    return m


def eye_mat():
    m = bpy.data.materials.get('eye') or bpy.data.materials.new('eye')
    m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    b = N['Principled BSDF']
    b.inputs['Roughness'].default_value = 0.15
    tc = N.new('ShaderNodeTexCoord')
    nm = N.new('ShaderNodeVectorMath'); nm.operation = 'NORMALIZE'; L.new(tc.outputs['Object'], nm.inputs[0])
    sep = N.new('ShaderNodeSeparateXYZ'); L.new(nm.outputs[0], sep.inputs[0])
    fw = N.new('ShaderNodeMath'); fw.operation = 'MULTIPLY'; fw.inputs[1].default_value = -1.0   # forward is -Y
    L.new(sep.outputs['Y'], fw.inputs[0])
    cr = N.new('ShaderNodeValToRGB')
    e = cr.color_ramp.elements
    e[0].position = 0.86; e[0].color = (0.82, 0.80, 0.78, 1)
    e[1].position = 0.97; e[1].color = (0.0, 0.0, 0.0, 1)
    mid = e.new(0.88); mid.color = (0.06, 0.035, 0.02, 1)      # iris rim
    cr.color_ramp.interpolation = 'LINEAR'
    L.new(fw.outputs[0], cr.inputs['Fac'])
    L.new(cr.outputs['Color'], b.inputs['Base Color'])
    return m


def apply(s, primary=(), secondary=()):
    sk = skin_mat(primary, secondary)
    cloth = flat_mat('cloth', CLOTH, 0.7, 0.5)
    sex = s.objects['rig'].get('sex', 'male') if 'rig' in s.objects else 'male'
    hair = hair_mat(sex, s.objects['rig'].data.bones['eye.L'].head_local.z)
    eyem = eye_mat()
    for ob in s.objects:
        if ob.type != 'MESH' or ob.name == 'Plane' or ob.name.startswith('prop_'):
            continue  # equipment keeps its own black materials
        ob.data.materials.clear()
        if ob.name.startswith('body'):
            ob.data.materials.append(sk)
        elif ob.name.startswith('eye'):
            ob.data.materials.append(eyem)
        elif ob.name == 'hair_cap':
            ob.data.materials.append(hair)
        elif ob.name.startswith('hair'):   # brows, bun: plain dark hair
            ob.data.materials.append(flat_mat('hairflat', (0.012, 0.011, 0.011), 0.5, 0.3))
        elif ob.name.startswith('cloth'):
            ob.data.materials.append(cloth)
