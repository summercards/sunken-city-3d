import bpy, os, sys
from pathlib import Path
R=Path(__file__).resolve().parents[3]; W=Path(os.environ.get('SEA_WORK_ROOT',R.parent/'sea-work'))/'ocean_market_courtyard/v001'; W.mkdir(parents=True,exist_ok=True)
s=bpy.context.scene
s.render.image_settings.file_format='PNG'
if '--animation' in sys.argv:
 s.camera=bpy.data.objects['08 Assembly']; s.render.resolution_percentage=54; s.eevee.taa_render_samples=12
 s.render.filepath=str(W/'frames/drop_'); s.frame_step=2; s.frame_end=149
 (W/'frames').mkdir(exist_ok=True)
 bpy.ops.render.render(animation=True)
else:
 s.frame_set(150)
 for n,label in [('01 Hero','hero'),('02 Front','front'),('03 Roof plan','top'),('04 Rear','rear'),('05 Shop cutaway','shop'),('06 Home cutaway','home'),('07 Detail','detail'),('01 Hero','structure')]:
  s.camera=bpy.data.objects[n]
  hidden=[]
  for o in s.objects:
   k=o.get('component_key'); l=o.get('cut_layer')
   if not k:continue
   tags={
    'shop':l in ('L2','roof') or k in ('awning','umbrella','stairs','pontoon','vine'),
    'home':l!='L2' or k in ('stairs','side_awning','landing','ac'),
    'structure':o.users_collection[0].name.startswith(('02','03','04'))
   }
   if tags.get(label,False): o.hide_render=True; hidden.append(o)
  s.render.filepath=str(W/(label+'.png')); bpy.ops.render.render(write_still=True)
  for o in hidden:o.hide_render=False
