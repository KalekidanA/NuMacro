"""Quick test render of a built figure: python3 look.py -- fig.blend out.png yaw res"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, scene, shading
a = sys.argv[sys.argv.index('--') + 1:]
bpy.ops.wm.open_mainfile(filepath=a[0])
s = scene.studio(target=(0, 0, float(os.environ.get('TZ_', 0.92))))
s.objects['cam'].data.lens = float(os.environ.get('LENS', 85))
s.view_settings.exposure = float(os.environ.get('EXP', -1.2))
s.render.resolution_x = s.render.resolution_y = int(a[3]) if len(a) > 3 else 480
s.cycles.samples = 48
shading.apply(s, primary=a[4].split(',') if len(a) > 4 and a[4] else [], secondary=a[5].split(',') if len(a) > 5 and a[5] else [])
s.objects['rig'].rotation_euler[2] = math.radians(float(a[2]) if len(a) > 2 else 0)
scene.render(a[1])
