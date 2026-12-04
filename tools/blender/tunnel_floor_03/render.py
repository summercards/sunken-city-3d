"""Render completed and cutaway review views from the saved Blender source."""
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from plan import END, WORK

main = next(scene for scene in bpy.data.scenes if scene.name.startswith('01 '))
street = next(scene for scene in bpy.data.scenes if scene.name.startswith('02 '))
home = next(scene for scene in bpy.data.scenes if scene.name.startswith('03 '))

shots = {
    '01_exterior': (main, 'Hero', END),
    '02_shop_cutaway': (street, 'Interior', 1),
    '03_home_cutaway': (home, 'Interior', 1),
    '04_rooftop': (main, 'Top', END),
    '05_facade_detail': (main, 'Detail', END),
    '06_construction': (main, 'Construction', 107),
}

def choose(scene, name):
    scene.camera = next(obj for obj in scene.objects if obj.type=='CAMERA' and obj.name.split('.')[0]==name)


targets = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else list(shots)
for target in targets:
    if target == 'animation':
        output = WORK/'animation_frames'
        output.mkdir(parents=True, exist_ok=True)
        choose(main, 'Construction')
        main.frame_step = 3
        main.cycles.samples = 2
        main.render.resolution_percentage = 36
        main.render.filepath = str(output/'frame_')
        bpy.ops.render.render(scene=main.name, animation=True)
        continue
    scene, name, frame = shots[target]
    choose(scene, name)
    scene.frame_set(frame)
    scene.render.filepath = str(WORK/(target+'.png'))
    bpy.ops.render.render(scene=scene.name, write_still=True)
