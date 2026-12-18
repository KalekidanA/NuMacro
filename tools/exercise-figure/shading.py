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
    bsdf.inputs['Roughness'].default_value = 0.55
    bsdf.inputs['Specular IOR Level'].default_value = 0.35
    bsdf.inputs['Subsurface Weight'].default_value = 0.08
    bsdf.inputs['Subsurface Radius'].default_value = (0.012, 0.006, 0.004)
    col = N.new('ShaderNodeRGB'); col.outputs[0].default_value = (*SKIN, 1)
    out = col.outputs[0]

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
        L.new(out, mix.inputs[6]); mix.inputs[7].default_value = (*c, 1)
        out = mix.outputs[2]
    # cavity darkening for the illustrated look
    ao = N.new('ShaderNodeAmbientOcclusion'); ao.samples = 8; ao.inputs['Distance'].default_value = 0.04
    L.new(out, ao.inputs['Color'])
    ramp = N.new('ShaderNodeMapRange')
    ramp.inputs['From Min'].default_value = 0.0; ramp.inputs['To Min'].default_value = 0.22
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


def hair_mat():
    m = bpy.data.materials.get('hair') or bpy.data.materials.new('hair')
    m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    b = N['Principled BSDF']
    b.inputs['Base Color'].default_value = (0.025, 0.024, 0.024, 1)
    b.inputs['Roughness'].default_value = 0.65
    b.inputs['Sheen Weight'].default_value = 0.4
    nz = N.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 900; nz.inputs['Detail'].default_value = 4
    bump = N.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = 0.6; bump.inputs['Distance'].default_value = 0.002
    L.new(nz.outputs['Fac'], bump.inputs['Height']); L.new(bump.outputs['Normal'], b.inputs['Normal'])
    return m


def apply(s, primary=(), secondary=()):
    sk = skin_mat(primary, secondary)
    cloth = flat_mat('cloth', CLOTH, 0.7, 0.5)
    hair = hair_mat()
    for ob in s.objects:
        if ob.type != 'MESH' or ob.name == 'Plane' or ob.name.startswith('prop_'):
            continue  # equipment keeps its own black materials
        ob.data.materials.clear()
        if ob.name.startswith('body') or ob.name.startswith('eye'):
            ob.data.materials.append(sk)
        elif ob.name.startswith('hair'):
            ob.data.materials.append(hair)
        elif ob.name.startswith('cloth'):
            ob.data.materials.append(cloth)
