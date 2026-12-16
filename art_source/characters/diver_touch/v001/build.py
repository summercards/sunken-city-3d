"""Generate the editable pose-control rig, then bake from the saved .blend at 30 Hz.
Run in the project root with Blender -b -P art_source/characters/diver_touch/v001/build.py
"""
from pathlib import Path
import bpy, hashlib, json
src=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
s=bpy.context.scene
s.render.fps=30
s.frame_start=0;s.frame_end=64
# Body pitch, thigh pitch, knee flexion, ankle, gaze, arm spread.
# Grounded ankle Pitch cancels thigh+knee+body, keeping the sole on the plane.
cushion=(.53,-1.11,1.00,-.45,-.27,.73)
impact=(.71,-1.51,1.49,-.72,-.35,.89)
rest=(.205,-.43,.36,-.15,-.105,.44)
legs={'prepare':[(0,(.93,-1.17,.79,-.31,-.42,.53)),(10,cushion)],
      'land':[(0,cushion),(4,impact),(7,(.63,-1.39,1.34,-.61,-.295,.84)),(15,rest)],
      'rest':[(0,rest),(31,(.228,-.50,.455,-.19,-.135,.515)),(64,rest)],
      'push':[(0,rest),(3,(.43,-1.03,1.10,-.52,-.23,.63)),(8,(.32,-.30,.11,-.16,-.16,.34)),(13,(.71,-.31,.18,.32,-.24,.24))]}
# Blend, extend, lift, draw toward mask, look-down, and elbow spread.
home=(0,.62,0,0,0,.32)
hands={
 'pickup':[(0,home),(4,(.40,.7,.035,0,.10,.36)),(10,(1,.99,0,0,.16,.24)),(13,(1,.97,.065,0,.19,.24)),(20,(.79,.68,.14,.22,.12,.42)),(27,home)],
 'open':[(0,home),(6,(.63,.80,.01,0,.13,.45)),(12,(1,.98,0,0,.16,.36)),(21,(1,.94,.35,0,.02,.52)),(27,(.86,.82,.40,0,-.06,.45)),(35,home)],
 'air':[(0,home),(8,(.8,.80,0,0,.05,.38)),(13,(1,.98,0,0,.07,.26)),(22,(1,.95,.015,.95,-.066,.25)),(36,(1,.92,0,1,-.13,.24)),(46,home)]}
channels=['BodyPivot','Thigh','Knee','Ankle','HeadLook','ArmSpread','ReachBlend','ReachLength','Lift','Mask','Gaze','ElbowPole']
data=bpy.data.armatures.new('HomeDiveControls');obj=bpy.data.objects.new('HomeDiveControls',data)
s.collection.objects.link(obj)
bpy.context.view_layer.objects.active=obj
obj.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
for i,name in enumerate(channels):
 b=data.edit_bones.new(name);b.head=(i*.18,0,0);b.tail=(i*.18,.6,0)
bpy.ops.object.mode_set(mode='OBJECT')
obj.show_name=True;data.show_names=True;ad=obj.animation_data_create()
for clip,keys in {**legs,**hands}.items():
 a=bpy.data.actions.new(clip);a.use_fake_user=True;ad.action=a
 for f,vals in keys:
  for i,val in enumerate(vals):
   name=channels[i if clip in legs else i+6]
   bone=obj.pose.bones[name];bone.rotation_mode='XYZ'
   if clip in legs:
    bone.rotation_euler.x=val;bone.keyframe_insert(data_path='rotation_euler',index=0,frame=f,group=name)
   else:
    bone.location.x=val;bone.keyframe_insert(data_path='location',index=0,frame=f,group=name)
blend=src/'diver_touch.blend'
bpy.ops.wm.save_as_mainfile(filepath=str(blend))
bpy.ops.wm.open_mainfile(filepath=str(blend))
obj=bpy.data.objects['HomeDiveControls'];ad=obj.animation_data
out=Path('godot/src/diving/diver_touch_keys.gd')
rows=['extends RefCounted','## Rebuild from art_source/characters/diver_touch/v001/diver_touch.blend.','const TRACKS := {']
for clip,keys in {**legs,**hands}.items():
 a=bpy.data.actions[clip];ad.action=a;ad.action_slot=a.slots[0]
 rows.append('\t"'+clip+'": [')
 for f in range(keys[-1][0]+1):
  bpy.context.scene.frame_set(f)
  vals=[obj.pose.bones[n].rotation_euler.x for n in channels[:6]] if clip in legs else [obj.pose.bones[n].location.x for n in channels[6:]]
  if f==0: assert max(abs(a-b) for a,b in zip(keys[0][1],vals))<.0001
  rows.append('\t\t'+json.dumps([round(val,6) for val in vals])+',')
 rows.append('\t],')
rows.append('}')
out.write_text('\n'.join(rows)+'\n')
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
manifest=dict(version='v001',source=str(blend.relative_to(Path.cwd())),source_sha256=sha(blend),runtime=str(out),runtime_sha256=sha(out),fps=30,loop=['rest'],channels=channels,end_frames={k:v[-1][0] for k,v in {**legs,**hands}.items()},consumer='godot/src/diving/diver_touch.gd',owns_gameplay=False)
(src/'transfer.json').write_text(json.dumps(manifest,indent=2)+'\n')
