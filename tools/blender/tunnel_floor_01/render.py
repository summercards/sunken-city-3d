import sys
from pathlib import Path

import bpy


sys.path.insert(0,str(Path(__file__).resolve().parent))
from plan import WORK

WORK.mkdir(parents=True,exist_ok=True)
main=next(scene for scene in bpy.data.scenes if scene.name.startswith('01 '))
section=next(scene for scene in bpy.data.scenes if scene.name.startswith('02 '))
shots={
    '01_exterior':(main,'斜前全景',205),
    '02_section':(section,'室内正剖',1),
    '03_tunnel':(main,'隧道及外梯',205),
    '04_roof':(main,'屋顶及通行关系',205),
    '05_drop':(main,'落装全景',112),
}
choices=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else list(shots)
if choices==['animation']:
    frames=WORK/'animation_frames'
    frames.mkdir(exist_ok=True)
    main.cycles.samples=3
    main.render.resolution_percentage=35
    main.render.resolution_x,main.render.resolution_y=1440,1040
    main.frame_step=3
    main.render.filepath=str(frames/'frame_')
    bpy.ops.render.render(scene=main.name,animation=True)
    choices=[]
for key in choices:
    scene,camera,frame=shots[key]
    if bpy.context.window:
        bpy.context.window.scene=scene
    scene.camera=scene.objects.get(camera) or next(o for o in scene.objects if o.name.startswith(camera))
    scene.frame_set(frame)
    scene.render.resolution_percentage=80
    scene.render.filepath=str(WORK/(key+'.png'))
    bpy.ops.render.render(scene=scene.name,write_still=True)
