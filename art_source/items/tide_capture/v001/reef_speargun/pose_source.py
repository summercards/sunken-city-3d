"""Create only a new flying fish overlay, from a copy of SEA's six existing controls."""
from pathlib import Path
import json
import sys
import bpy

here = Path(__file__).resolve().parent
plan = json.loads((here / 'animation_transfer.json').read_text())
destination = Path(sys.argv[sys.argv.index('--')+1]).resolve()/Path(plan['source']).name
assert not destination.exists()
bpy.ops.wm.open_mainfile(filepath=str(here.parent/'capture_actions.blend'))
bpy.context.preferences.filepaths.save_version = 0
rig = bpy.data.objects[plan['control_rig']]
assert list(rig.data.bones.keys()) == plan['controls'] and rig.matrix_world.is_identity
rig.animation_data_clear()
for old in list(bpy.data.actions):
    bpy.data.actions.remove(old)
anim = rig.animation_data_create()
# Right upper and lower arm, free arm, look, bank, enamel pitch and roll.
low = (-1.02,1.08, -.63,.08, .04,-.06, .015,-.015, -.32,.26)
ready = (-1.41,1.13, -.79,.10, -.09,-.10, -.02,-.025, -.15,.33)
reach = (-2.24,1.18, -.45,.045, -.43,-.28, -.10,-.13, .005,.39)
float_back = (-1.89,1.21, -.82,.14, -.27,-.21, -.045,-.055, .095,.35)
clips = {
    'hold': [(0,low), (15,(-1.12,1.02, -.57,.04, .13,-.11, .005,.02, -.26,.20)), (30,low)],
    'aim': [(0,ready), (18,(-1.48,1.14, -.75,.09, -.18,-.11, -.03,-.045, -.12,.29)), (36,ready)],
    'cast': [(0,ready), (3,(-1.88,1.24, -.9,.10, -.23,-.17, -.09,-.09, -.04,.36)),
             (5,reach), (7,(-2.31,1.17, -.36,.02, -.5,-.27, -.11,-.15, 0,.4)),
             (10,float_back), (12,float_back)],
    'reel': [(0,float_back), (3,(-1.76,1.19, -.9,.16, -.04,-.24, -.015,.02, .04,.28)),
             (9,(-1.16,1.05, -.91,.10, .23,-.12, .065,.07, -.24,.19)), (15,ready)]
}
assert {k:v[-1][0] for k,v in clips.items()} == plan['clip_end_frame']
for key,frames in clips.items():
    action = bpy.data.actions.new(key)
    action.use_fake_user = True
    anim.action = action
    for f,(a,b,c,d,e,g,h,i,j,k) in frames:
        for bone_name,(x,z) in zip(plan['controls'], [(a,b),(c,d),(e,g),(h,0),(0,i),(j,k)]):
            bone = rig.pose.bones[bone_name]
            bone.rotation_mode = 'YXZ'
            bone.rotation_euler = (x,0,z)
            bone.keyframe_insert(data_path='rotation_euler',frame=f,group=bone_name)
anim.action = bpy.data.actions['cast']
anim.action_slot = anim.action.slots[0]
bpy.context.scene.frame_set(5)
bpy.ops.wm.save_as_mainfile(filepath=str(destination))
