"""Check and render exercise poses.

  ./fig.sh render --sex male --ids barbell-back-squat,push-up [--check] [--samples 64] [--res 720]
  ./fig.sh render --sex both --batch 3          (ids of batch 3 in batches.json)

--check poses the figure and runs the checks without rendering (a few
seconds per exercise). Without it, renders <id>-start, <id>-end and <id>-icon
into build/renders/<sex>/ and writes build/reports/<sex>/<id>.json.
Exit code 1 if any exercise has an error.
"""
import sys, os, json, math, argparse, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import numpy as np
import bpy
from mathutils import Vector, Matrix
from bpy_extras.object_utils import world_to_camera_view
import scene, shading, posing, props as propmod

BUILD = os.path.join(HERE, 'build')
POSES = os.path.join(HERE, 'poses')
EXERCISES = os.path.join(HERE, '..', '..', 'NuMacroKit', 'Sources', 'NuMacroKit', 'Resources', 'exercises.json')


def heights():
    return json.load(open(os.path.join(BUILD, 'heights.json')))


def merge(a, b):
    """Deep merge b into a copy of a (dicts merge, everything else replaces)."""
    out = dict(a)
    for k, v in b.items():
        out[k] = merge(out[k], v) if isinstance(v, dict) and isinstance(out.get(k), dict) else v
    return out


def load_spec(eid, sex='male'):
    """Pose file, with the optional "female" (or "male") block of overrides
    merged in, e.g. "female": {"start": {"root": [0, 0.05, 0.42]}}."""
    p = os.path.join(POSES, eid + '.json')
    if not os.path.exists(p):
        raise FileNotFoundError('no pose file poses/%s.json' % eid)
    d = json.load(open(p))
    return merge(d, d.get(sex, {}))


def exercise_meta():
    return {e['id']: e for e in json.load(open(EXERCISES))}


def setup_scene(sex, spec, S):
    bpy.ops.wm.open_mainfile(filepath=os.path.join(BUILD, sex + '.blend'))
    s = scene.studio(target=(0, 0, spec.get('frame_z', 1.0) * S))
    rig = s.objects['rig']
    pivot = bpy.data.objects.new('pivot', None)
    s.collection.objects.link(pivot)
    rig.parent = pivot
    return s, rig, pivot


def pose_phase(sex, spec, phase, S):
    s, rig, pivot = setup_scene(sex, spec, S)
    coll = bpy.data.collections.new('props')
    s.collection.children.link(coll)
    P = propmod.Props(spec.get('props', []), phase, S, coll)
    poser = posing.Poser(rig, S)
    hands = poser.pose(spec[phase], P)
    bpy.context.view_layer.update()
    # held props need the final hand positions
    res = {}
    for side in 'LR':
        g = poser.R.get('wrist.' + side)
        res[side] = hands[side]
    P.attach(poser, res)
    for ob in P.objects:
        ob.parent = pivot
    pivot.rotation_euler[2] = math.radians(spec.get('facing', 0))
    bpy.context.view_layer.update()
    return s, rig, pivot, poser, P


def body_verts(s):
    dg = bpy.context.evaluated_depsgraph_get()
    ob = s.objects['body'].evaluated_get(dg)
    me = ob.to_mesh()
    n = len(me.vertices)
    co = np.empty(n * 3, np.float32)
    me.vertices.foreach_get('co', co)
    co = co.reshape(-1, 3)
    M = np.array(ob.matrix_world)
    co = co @ M[:3, :3].T + M[:3, 3]
    ob.to_mesh_clear()
    return co


def foot_mask(s):
    body = s.objects['body']
    idx = {vg.index for vg in body.vertex_groups if vg.name.startswith(('foot', 'toe'))}
    m = np.zeros(len(body.data.vertices), bool)
    for v in body.data.vertices:
        for g in v.groups:
            if g.group in idx and g.weight > 0.5:
                m[v.index] = True
                break
    return m


_PART = None


def part_names(s):
    """Body part (strongest bone) for every vertex, in plain words."""
    global _PART
    if _PART is None:
        body = s.objects['body']
        names = [vg.name for vg in body.vertex_groups]
        best = []
        for v in body.data.vertices:
            g = max(v.groups, key=lambda g: g.weight, default=None)
            best.append(names[g.group] if g else 'body')
        _PART = np.array([plain(n) for n in best])
    return _PART


def plain(bone):
    side = {'L': 'left ', 'R': 'right '}.get(bone[-1], '') if bone[-2:-1] == '.' else ''
    b = bone.split('.')[0]
    for key, word in (('finger', 'fingers'), ('metacarpal', 'hand'), ('wrist', 'hand'), ('lowerarm', 'forearm'),
                      ('upperarm', 'upper arm'), ('shoulder', 'shoulder'), ('clavicle', 'shoulder'), ('toe', 'toes'),
                      ('foot', 'foot'), ('lowerleg', 'shin'), ('upperleg', 'thigh'), ('pelvis', 'hip'), ('root', 'hip'),
                      ('spine0', 'torso'), ('breast', 'chest'), ('neck', 'neck')):
        if b.startswith(key):
            return side + word
    return 'head'


def where(parts, mask):
    u, c = np.unique(parts[mask], return_counts=True)
    order = np.argsort(-c)[:3]
    return ', '.join(u[order])


def check(s, pivot, poser, P, spec, phase):
    errors, notes = list(poser.warnings), []
    co = body_verts(s)
    parts = part_names(s)
    zmin = float(co[:, 2].min())
    if zmin < -0.015:
        errors.append('%s: %s goes %.0f mm below the floor' % (phase, where(parts, co[:, 2] < -0.015), -zmin * 1000))
    # planted feet touch the floor
    fm = foot_mask(s)
    for side, sel in (('L', co[:, 0]), ('R', co[:, 0])):
        f = spec[phase].get('feet', {}).get(side, {})
        if 'floor' in f:
            pass
    feet_z = co[fm][:, 2].min() if fm.any() else 0
    planted = [f for f in spec[phase].get('feet', {}).values() if 'floor' in f]
    if planted and feet_z > 0.02:
        errors.append('%s: planted feet float %.0f mm above the floor' % (phase, feet_z * 1000))
    # props: body must not sink into solid equipment
    Minv = np.array(pivot.matrix_world.inverted())
    loc = co[::7] @ Minv[:3, :3].T + Minv[:3, 3]
    sub = parts[::7]
    for M, half in P.solids:
        Mi = np.array(M.inverted())
        l = loc @ Mi[:3, :3].T + Mi[:3, 3]
        h = np.array(half) - 0.025
        if (h <= 0).any():
            continue
        inside = (np.abs(l) < h).all(axis=1)
        if inside.sum() > 30:
            errors.append('%s: %s sinks into equipment at %s (%d points)' % (
                phase, where(sub, inside), tuple(round(float(x), 2) for x in np.array(M.translation)), inside.sum()))
    # framing
    cam = s.camera
    pts = [Vector(p) for p in co[::40]]
    for ob in P.objects:
        pts += [ob.matrix_world @ Vector(c) for c in ob.bound_box]
    uv = np.array([tuple(world_to_camera_view(s, cam, p))[:2] for p in pts])
    lo, hi = uv.min(axis=0), uv.max(axis=0)
    if lo.min() < 0.02 or hi.max() > 0.98:
        errors.append('%s: out of frame (x %.2f..%.2f, y %.2f..%.2f); change frame_z or facing' % (phase, lo[0], hi[0], lo[1], hi[1]))
    return errors, co


def render_to(s, path, samples, res):
    s.render.resolution_x = s.render.resolution_y = res
    s.cycles.samples = samples
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)


def icon_camera(s, png, res):
    """Zoom the same camera onto the figure's bounding box for the icon."""
    from PIL import Image
    a = np.array(Image.open(png))[..., 3]
    ys, xs = np.nonzero(a > 40)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    size = max(x1 - x0, y1 - y0) * 1.1 + 8
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    cam = s.camera.data
    k = res / size
    cam.lens *= k
    cam.shift_x = (cx - res / 2) / size
    cam.shift_y = (res / 2 - cy) / size


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--sex', default='male')
    ap.add_argument('--ids', default='')
    ap.add_argument('--batch', type=int)
    ap.add_argument('--check', action='store_true')
    ap.add_argument('--samples', type=int, default=int(os.environ.get('SAMPLES', 64)))
    ap.add_argument('--res', type=int, default=720)
    ap.add_argument('--force', action='store_true', help='render even when checks fail (for looking at a problem)')
    ap.add_argument('--skip-done', action='store_true', help='skip ids whose renders are newer than the pose file')
    a = ap.parse_args(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])
    ids = [i for i in a.ids.split(',') if i]
    if a.batch is not None:
        ids += json.load(open(os.path.join(HERE, 'batches.json')))[str(a.batch)]
    sexes = ['male', 'female'] if a.sex == 'both' else [a.sex]
    H = heights()
    failed = 0
    for sex in sexes:
        S = H[sex] / H['male']
        rdir = os.path.join(BUILD, 'renders', sex); os.makedirs(rdir, exist_ok=True)
        pdir = os.path.join(BUILD, 'reports', sex); os.makedirs(pdir, exist_ok=True)
        for eid in ids:
            t0 = time.time()
            try:
                spec = load_spec(eid, sex)
                if a.skip_done and not a.check:
                    out = os.path.join(rdir, eid + '-icon.png')
                    if os.path.exists(out) and os.path.getmtime(out) > os.path.getmtime(os.path.join(POSES, eid + '.json')):
                        print('SKIP %s %s (already rendered)' % (sex, eid)); continue
                errors, cos = [], {}
                for phase in ('start', 'end'):
                    s, rig, pivot, poser, P = pose_phase(sex, spec, phase, S)
                    e, co = check(s, pivot, poser, P, spec, phase)
                    errors += e
                    cos[phase] = co
                    if not a.check and (a.force or not e):
                        shading.apply(s, *highlight(eid))
                        out = os.path.join(rdir, '%s-%s.png' % (eid, phase))
                        render_to(s, out, a.samples, a.res)
                        if phase == spec.get('icon', 'end'):
                            icon_camera(s, out, a.res)
                            render_to(s, os.path.join(rdir, eid + '-icon.png'), a.samples, a.res)
                move = float(np.linalg.norm(cos['start'][::50] - cos['end'][::50], axis=1).mean())
                if move < 0.02:
                    errors.append('start and end look the same (mean move %.0f mm)' % (move * 1000))
            except Exception as ex:  # report, keep going
                errors = ['crashed: %s: %s' % (type(ex).__name__, ex)]
            json.dump({'id': eid, 'sex': sex, 'errors': errors, 'seconds': round(time.time() - t0, 1)},
                      open(os.path.join(pdir, eid + '.json'), 'w'), indent=1)
            if errors:
                failed += 1
                print('FAIL %s %s' % (sex, eid))
                for e in errors:
                    print('   - ' + e)
            else:
                print('OK   %s %s (%.0fs)' % (sex, eid, time.time() - t0))
    print('%d failed' % failed)
    sys.exit(1 if failed else 0)


_META = None


def highlight(eid):
    """Primary and secondary muscle groups from exercises.json."""
    global _META
    _META = _META or exercise_meta()
    e = _META.get(eid)
    if not e:
        return [], []
    return [e['primary']], list(e['secondary'])


if __name__ == '__main__':
    main()
