"""Key the SEA node-driven overlay, then sample the editable Blender actions for the runtime."""
from pathlib import Path
import bpy,json
source=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene;scene.render.fps=30
# Right humerus pitch/spread, elbow pitch/spread, additive left pitch/spread,
# head and shoulder, then pitch/roll of the hand grip.
neutral=(-1.22,.90,-.71,.05,0,0,0,0,-.13,-.28)
ready=(-2.37,.91,-.66,.01,-.16,-.13,-.068,-.042,0,-.17)
back=(-1.48,1.1,-1.16,.13,-.44,-.13,.07,-.14,-.32,-.61)
forward=(-2.70,.96,-.29,-.06,.18,-.28,-.14,.18,.08,-.12)
pull=(-1.22,.92,-1.38,.13,-.67,-.23,.11,-.17,-.24,-.57)
keys={
 'hold':[(0,neutral),(15,(-1.31,.98,-.76,.08,.11,-.088,-.019,-.038,-.07,-.37)),(30,neutral)],
 'aim':[(0,ready),(18,(-2.40,.94,-.63,.04,-.22,-.17,-.056,-.064,.0,-.20)),(36,ready)],
 'switch':[(0,neutral),(4,(-.60,1.02,-.57,.10,-.14,-.10,.03,.07,-.58,-.94)),(9,neutral)],
 'cast':[(0,ready),(3,back),(8,forward),(11,forward),(17,ready)],
 'reel':[(0,forward),(7,pull),(10,pull),(17,neutral)],
 'caught':[(0,pull),(6,(-2.35,1.14,-.42,-.12,-.78,-.24,-.21,.11,.43,-.35)),(11,(-2.19,1.08,-.53,-.07,-.65,-.16,-.08,.09,.33,-.27)),(19,neutral)],
 'hit':[(0,neutral),(3,(-.50,1.28,-1.36,.40,-.86,-.48,.26,.33,-.39,-1.09)),(6,(-.86,1.02,-1.25,.29,-.62,-.25,-.12,-.17,-.24,-.75)),(13,neutral)]}
bones=['arm.R.upper','arm.R.lower','arm.L.upper','HeadLook','BodyPivot','ItemSocket']
arm=bpy.data.armatures.new('TideCaptureControls')
rig=bpy.data.objects.new('TideCaptureControls',arm);scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active=rig;rig.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
for i,name in enumerate(bones):
 b=arm.edit_bones.new(name);b.head=(i*.24,0,0);b.tail=(i*.24,.205,0)
bpy.ops.object.mode_set(mode='OBJECT')
anim=rig.animation_data_create()
for name,frames in keys.items():
 a=bpy.data.actions.new(name=name);a.use_fake_user=True;anim.action=a
 for frame,values in frames:
  for i,(x,z) in enumerate([(values[0],values[1]),(values[2],values[3]),(values[4],values[5]),(values[6],0),(0,values[7]),(values[8],values[9])]):
   bone=rig.pose.bones[bones[i]];bone.rotation_mode='YXZ';bone.rotation_euler=(x,0,z)
   bone.keyframe_insert(data_path='rotation_euler',frame=frame,group=bones[i])
scene.frame_start=0;scene.frame_end=36
bpy.ops.wm.save_as_mainfile(filepath=str(source/'capture_actions.blend'))
bpy.ops.wm.open_mainfile(filepath=str(source/'capture_actions.blend'))
rig=bpy.data.objects['TideCaptureControls'];anim=rig.animation_data
out=Path('godot/src/diving/capture_motion.gd')
lines=['extends RefCounted','## 30 Hz Blender pose controls. Regenerate via build_actions.py.','const TRACKS := {']
for key,seq in keys.items():
 a=bpy.data.actions[key];anim.action=a;anim.action_slot=a.slots[0]
 lines.append('\t"'+key+'": [')
 for f in range(seq[-1][0]+1):
  bpy.context.scene.frame_set(f)
  r=[rig.pose.bones[k].rotation_euler for k in bones]
  sample=[r[0].x,r[0].z,r[1].x,r[1].z,r[2].x,r[2].z,r[3].x,r[4].z,r[5].x,r[5].z]
  if f==0: assert max(abs(a-b) for a,b in zip(sample,seq[0][1]))<.001
  lines.append('\t\t'+json.dumps([round(x,5) for x in sample])+',')
 lines.append('\t],')
lines.append('}')
out.write_text('\n'.join(lines)+'\n')
