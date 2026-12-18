"""Body maps: standing front and back views of a figure plus one mask per muscle group.

  tools/exercise-figure/fig.sh maps --sex male|female|both

For each sex and view writes into build/maps/:
  musclemap-<sex>-<view>.png           grey base, 600 x 1200 RGBA, transparent background
  musclemap-<sex>-<view>-<group>.png   white RGBA, alpha = that muscle group's mask
and writes review/bodymaps.jpg: for each sex and view the base next to the base
with all ten masks tinted in ten colours on top (multiply).
"""
import sys, os, json, math, argparse
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy
from mathutils import Vector
import scene, shading, posing, masks

BUILD = os.path.join(HERE, 'build')
MAPS = os.path.join(BUILD, 'maps')
REVIEW = os.path.join(HERE, 'review')
RES_X, RES_Y = 600, 1200
GROUPS = masks.GROUPS

# Every group that must show pixels on a view (2.15).
VISIBLE = {
    'front': {'chest', 'core', 'quads', 'biceps', 'shoulders', 'calves'},
    'back': {'back', 'glutes', 'hamstrings', 'triceps', 'shoulders', 'calves'},
}
MASK_COLORS = {
    'chest': (0.95, 0.25, 0.25),
    'shoulders': (1.00, 0.60, 0.10),
    'back': (0.25, 0.75, 0.35),
    'biceps': (0.15, 0.55, 0.95),
    'triceps': (0.55, 0.30, 0.90),
    'core': (0.95, 0.85, 0.15),
    'glutes': (0.85, 0.35, 0.65),
    'quads': (0.20, 0.80, 0.80),
    'hamstrings': (0.60, 0.45, 0.20),
    'calves': (0.20, 0.30, 0.70),
}


def heights():
    return json.load(open(os.path.join(BUILD, 'heights.json')))


def stand_spec(poser):
    """Relaxed standing pose: root at stand, arms about 20 degrees out, open
    hands with palms turned forward slightly. Coordinates fit both figures."""
    R = poser.R
    arm = R.length('upperarm01.L', 'upperarm02.L', 'lowerarm01.L', 'lowerarm02.L') + poser.hand_rest['L'][1]
    arm *= 0.97  # a hair short so the arm is not locked perfectly straight
    S = poser.S
    a = math.radians(20)
    # "off" is in male reference metres and scaled by S inside Poser.P
    ox, oz = arm * math.sin(a) / S, -arm * math.cos(a) / S
    hands = {}
    for side, sx in (('L', 1.0), ('R', -1.0)):
        hands[side] = {
            'at': {'rel': 'shoulder_' + side, 'off': [ox * sx, 0.0, oz]},
            'grip': 'open',
            'dir': [math.sin(a) * sx, 0.0, -math.cos(a)],
            'palm': [-0.3 * sx, -1.0, 0.0],
            'pole': [0.35 * sx, 0.9, -0.15],
        }
    return {'root': {'rel': 'stand'}, 'hands': hands}


def build_scene(sex, S):
    bpy.ops.wm.open_mainfile(filepath=os.path.join(BUILD, sex + '.blend'))
    s = scene.setup()
    target = Vector((0.0, 0.0, 0.85 * S))
    cam = bpy.data.cameras.new('cam')
    cam.lens = scene.CAM_LENS
    cam.sensor_width = 36
    ob = bpy.data.objects.new('cam', cam)
    s.collection.objects.link(ob)
    ob.location = target + Vector((0.0, -scene.CAM_DIST, 0.0))
    ob.rotation_euler = Vector((0.0, 1.0, 0.0)).to_track_quat('-Z', 'Y').to_euler()
    s.camera = ob
    scene.lights(s)
    rig = s.objects['rig']
    pivot = bpy.data.objects.new('pivot', None)
    s.collection.objects.link(pivot)
    rig.parent = pivot
    poser = posing.Poser(rig, S)
    poser.pose(stand_spec(poser), None)
    for w in poser.warnings:
        print('pose warning %s: %s' % (sex, w))
    bpy.context.view_layer.update()
    for o in s.objects:
        if o.name.startswith('cloth_'):
            o.hide_render = True
    return s, pivot


def emission_mat(name, color=(0.0, 0.0, 0.0), strength=1.0, attr=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new('ShaderNodeOutputMaterial')
    em = nt.nodes.new('ShaderNodeEmission')
    em.inputs['Color'].default_value = (*color, 1.0)
    em.inputs['Strength'].default_value = strength
    if attr:
        a = nt.nodes.new('ShaderNodeAttribute')
        a.attribute_type = 'GEOMETRY'
        a.attribute_name = attr
        nt.links.new(a.outputs['Fac'], em.inputs['Strength'])
    nt.links.new(em.outputs['Emission'], out.inputs['Surface'])
    return m


def render_base(s, path):
    s.render.resolution_x, s.render.resolution_y = RES_X, RES_Y
    s.render.resolution_percentage = 100
    s.render.film_transparent = True
    s.render.image_settings.file_format = 'PNG'
    s.render.image_settings.color_mode = 'RGBA'
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)


def mask_settings(s):
    s.render.resolution_x, s.render.resolution_y = RES_X, RES_Y
    s.render.resolution_percentage = 100
    s.render.film_transparent = True
    s.render.image_settings.file_format = 'PNG'
    s.render.image_settings.color_mode = 'RGBA'
    s.cycles.samples = 8
    s.cycles.use_adaptive_sampling = False
    s.cycles.use_denoising = False
    # Linear output so the red channel equals the mask strength exactly.
    try:
        s.view_settings.view_transform = 'Raw'
    except Exception:
        s.view_settings.view_transform = 'Standard'
    s.view_settings.look = 'None'
    s.view_settings.exposure = 0.0
    s.view_settings.gamma = 1.0


def save_mask(src, dst):
    from PIL import Image
    import numpy as np
    im = Image.open(src).convert('RGBA')
    r = im.getchannel('R')
    n = int((np.asarray(r) > 20).sum())
    white = Image.new('L', im.size, 255)
    Image.merge('RGBA', (white, white, white, r)).save(dst)
    return n


def render_sex(sex, H):
    from PIL import Image  # noqa: F401  (check early that Pillow is there)
    S = H[sex] / H['male']
    os.makedirs(MAPS, exist_ok=True)
    s, pivot = build_scene(sex, S)
    body = s.objects['body']

    # base: grey skin, no highlights, exercise lighting and samples
    shading.apply(s)
    s.cycles.samples = 64
    for view, deg in (('front', 0.0), ('back', 180.0)):
        pivot.rotation_euler[2] = math.radians(deg)
        bpy.context.view_layer.update()
        path = os.path.join(MAPS, 'musclemap-%s-%s.png' % (sex, view))
        render_base(s, path)
        print('wrote %s' % os.path.relpath(path, HERE))

    # masks: skin emits m_<group>, everything else black, 8 samples
    black = emission_mat('map_black')
    for o in s.objects:
        if o.type != 'MESH' or o is body or o.name.startswith('cloth_'):
            continue
        o.data.materials.clear()
        o.data.materials.append(black)
    group_mats = {g: emission_mat('map_' + g, (1.0, 1.0, 1.0), attr='m_' + g) for g in GROUPS}
    mask_settings(s)
    tmp = os.path.join(MAPS, '_mask_tmp.png')
    counts, ok = {}, True
    for view, deg in (('front', 0.0), ('back', 180.0)):
        pivot.rotation_euler[2] = math.radians(deg)
        bpy.context.view_layer.update()
        counts[view] = {}
        for g in GROUPS:
            body.data.materials.clear()
            body.data.materials.append(group_mats[g])
            s.render.filepath = tmp
            bpy.ops.render.render(write_still=True)
            path = os.path.join(MAPS, 'musclemap-%s-%s-%s.png' % (sex, view, g))
            counts[view][g] = save_mask(tmp, path)
    if os.path.exists(tmp):
        os.remove(tmp)

    for view in ('front', 'back'):
        for g in GROUPS:
            n = counts[view][g]
            want = g in VISIBLE[view]
            state = 'ok' if (n >= 200) == want or (want and n >= 200) else 'FAIL'
            if want and n < 200:
                state = 'FAIL'
                ok = False
            elif not want:
                state = 'empty' if n < 200 else 'note'
            print('mask %s %s %-10s %6d px  %s' % (sex, view, g, n, state))
    if not ok:
        raise SystemExit('some masks are empty on a view where the muscle is visible')
    print('masks %s done' % sex)


def tinted_base(sex, view):
    """Base with all available group masks tinted and multiplied over it."""
    import numpy as np
    from PIL import Image
    base = Image.open(os.path.join(MAPS, 'musclemap-%s-%s.png' % (sex, view))).convert('RGBA')
    arr = np.asarray(base, dtype=np.float32) / 255.0
    col = arr[..., :3].copy()
    alpha = arr[..., 3:4]
    for g in GROUPS:
        mp = os.path.join(MAPS, 'musclemap-%s-%s-%s.png' % (sex, view, g))
        if not os.path.exists(mp):
            continue
        m = np.asarray(Image.open(mp).convert('RGBA'))[..., 3].astype(np.float32) / 255.0
        c = np.array(MASK_COLORS[g], dtype=np.float32)
        a = np.clip(m, 0.0, 1.0)[..., None]
        col = col * (1.0 - a * (1.0 - c))
    out = np.concatenate([np.clip(col, 0.0, 1.0), alpha], axis=2)
    return Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), 'RGBA')


def _font(size):
    from PIL import ImageFont
    for path in ('/System/Library/Fonts/Helvetica.ttc',
                 '/System/Library/Fonts/Supplemental/Arial.ttf'):
        try:
            return ImageFont.truetype(path, size)
        except Exception:
            pass
    return ImageFont.load_default()


def make_sheet():
    """review/bodymaps.jpg: per sex (male, female when present) and view, the
    base next to the base with all ten masks tinted, side by side."""
    from PIL import Image, ImageDraw
    sexes = [s for s in ('male', 'female')
             if os.path.exists(os.path.join(MAPS, 'musclemap-%s-front.png' % s))]
    if not sexes:
        return None
    PW, PH, GAP, LABEL_H = 300, 600, 12, 24
    WHITE = (255, 255, 255)
    TEXT = (0x44, 0x44, 0x44)
    font = _font(16)
    width = GAP + 4 * (PW + GAP)
    height = GAP + len(sexes) * (PH + LABEL_H + GAP)
    out = Image.new('RGB', (width, height), WHITE)
    d = ImageDraw.Draw(out)
    y = GAP
    for sex in sexes:
        panels = []
        for view in ('front', 'back'):
            base = Image.open(os.path.join(MAPS, 'musclemap-%s-%s.png' % (sex, view))).convert('RGBA')
            panels.append((base, '%s %s base' % (sex, view)))
            panels.append((tinted_base(sex, view), '%s %s all muscles' % (sex, view)))
        for k, (im, label) in enumerate(panels):
            x = GAP + k * (PW + GAP)
            im = im.resize((PW, PH), Image.LANCZOS)
            tile = Image.new('RGB', (PW, PH), WHITE)
            tile.paste(im, (0, 0), im)
            out.paste(tile, (x, y))
            d.text((x + PW / 2, y + PH + LABEL_H / 2), label, fill=TEXT, font=font, anchor='mm')
        y += PH + LABEL_H + GAP
    os.makedirs(REVIEW, exist_ok=True)
    path = os.path.join(REVIEW, 'bodymaps.jpg')
    out.save(path, 'JPEG', quality=85, optimize=True)
    print('wrote %s (%.2f MB)' % (os.path.relpath(path, HERE), os.path.getsize(path) / 1e6))
    return path


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--sex', choices=('male', 'female', 'both'), default='male')
    a = ap.parse_args(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:])
    sexes = ['male', 'female'] if a.sex == 'both' else [a.sex]
    H = heights()
    for sex in sexes:
        render_sex(sex, H)
    make_sheet()


if __name__ == '__main__':
    main()
