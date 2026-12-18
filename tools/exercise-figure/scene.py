"""Shared studio: one camera, one light rig, transparent background, soft
contact shadow. Every NuMacro exercise image is rendered with these settings.
"""
import math
import bpy
from mathutils import Vector, Euler

RES = 720
CAM_TARGET = Vector((0, 0, 0.80))
CAM_DIST = 6.2
CAM_ELEV = 8.0       # degrees above the target
CAM_LENS = 85        # mm on a 36 mm sensor
SAMPLES = 80


def setup(s=None):
    s = s or bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.device = 'CPU'
    try:  # Apple GPU on the Mac; falls back to CPU elsewhere
        pr = bpy.context.preferences.addons['cycles'].preferences
        pr.compute_device_type = 'METAL'
        pr.get_devices()
        if any(d.type == 'METAL' for d in pr.devices):
            for d in pr.devices:
                d.use = True
            s.cycles.device = 'GPU'
    except Exception:
        pass
    s.cycles.samples = SAMPLES
    s.cycles.use_adaptive_sampling = True
    s.cycles.adaptive_threshold = 0.02
    s.cycles.use_denoising = True
    s.cycles.max_bounces = 6
    s.render.film_transparent = True
    s.render.resolution_x = s.render.resolution_y = RES
    s.render.resolution_percentage = 100
    s.render.image_settings.file_format = 'PNG'
    s.render.image_settings.color_mode = 'RGBA'
    s.render.image_settings.compression = 15
    s.view_settings.view_transform = 'Standard'
    s.view_settings.look = 'None'
    s.view_settings.exposure = -1.2
    s.view_settings.gamma = 1.0
    world = bpy.data.worlds.new('w')
    world.use_nodes = True
    world.node_tree.nodes['Background'].inputs['Color'].default_value = (0.35, 0.36, 0.38, 1)
    world.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.25
    s.world = world
    return s


def camera(s, target=CAM_TARGET, az=0.0):
    """az: degrees around the figure; 0 = camera in front of a -Y facing figure."""
    cam = bpy.data.cameras.new('cam')
    cam.lens = CAM_LENS
    cam.sensor_width = 36
    ob = bpy.data.objects.new('cam', cam)
    s.collection.objects.link(ob)
    a, e = math.radians(az), math.radians(CAM_ELEV)
    d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    ob.location = Vector(target) + d * CAM_DIST
    ob.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    s.camera = ob
    return ob


def area(s, name, loc, target, size, power, color=(1, 1, 1), shadow=True):
    l = bpy.data.lights.new(name, 'AREA')
    l.shape = 'DISK'
    l.size = size
    l.energy = power
    l.color = color
    l.use_shadow = shadow
    l.use_shadow = shadow
    ob = bpy.data.objects.new(name, l)
    ob.location = loc
    ob.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    s.collection.objects.link(ob)
    return ob


def lights(s):
    t = (0, 0, 0.9)
    area(s, 'key', (-2.6, -3.0, 3.6), t, 1.8, 300, (1.0, 0.98, 0.95))
    area(s, 'fill', (3.2, -2.6, 1.6), t, 3.0, 110, (0.92, 0.95, 1.0), shadow=False)
    area(s, 'rim', (1.6, 3.4, 3.0), t, 1.6, 420, shadow=False)
    area(s, 'rim2', (-2.4, 2.8, 2.2), t, 1.4, 220, shadow=False)


def floor(s):
    bpy.ops.mesh.primitive_plane_add(size=12, location=(0, 0, 0))
    p = bpy.context.active_object
    p.is_shadow_catcher = True
    return p


def studio(az=0.0, target=CAM_TARGET):
    s = setup()
    camera(s, target, az)
    lights(s)
    floor(s)
    return s


def render(path):
    s = bpy.context.scene
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)
