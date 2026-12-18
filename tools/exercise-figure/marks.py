"""Print rest landmarks and limb lengths: fig.sh marks [male|female]"""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, posing
a = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
for sex in (a or ['male', 'female']):
    bpy.ops.wm.open_mainfile(filepath=os.path.join(os.path.dirname(os.path.abspath(__file__)), 'build', sex + '.blend'))
    print(sex, json.dumps(posing.info(bpy.data.objects['rig'])))
