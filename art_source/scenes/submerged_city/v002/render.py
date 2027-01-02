"""Blender Cycles source review. Does not save or edit the .blend on disk.
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_source/scenes/submerged_city/v002/render.py
Optional arguments after -- : --zones w1 s1 --preview
"""
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import sys

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
OUT = Path(os.environ.get('SEA_WORK_ROOT', ROOT/'sea-work')).resolve()/'city-levels-v2/blender'
HERO = {'w1': 'w1_gallery', 's1': 's1_library', 'e1': 'e1_lab', 'n1': 'n1_terminal'}
# Composition test points in Godot's Y-up coordinate system.
DETAIL = {
    'w1': ((4., 18., 40.), (-15., 8.7, 3.)),
    's1': ((-28., 4.5, 14.), (-24.65, 4., .5)),
    'e1': ((.5, 4., 20.), (1., 5., -6.)),
    'n1': ((30., 24., 43.), (15., 10., -10.)),
}
WIDTH, HEIGHT, LENS = 1920, 1200, 50


def obj(scene, name, data):
    ob = bpy.data.objects.new(name, data)
    scene.collection.objects.link(ob)
    return ob


def stage(scene, preview, ground=-.09):
    # In-memory neutral floor below the city datum, no modifications to source
    # materials, models, instance transforms or the Godot lighting.
    bpy.context.window.scene = scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 2 if preview else 8
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 2
    scene.cycles.diffuse_bounces = 1
    scene.cycles.glossy_bounces = 1
    scene.cycles.seed = 42
    scene.render.resolution_x, scene.render.resolution_y = WIDTH, HEIGHT
    scene.render.resolution_percentage = 25 if preview else 100
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGB'
    scene.render.film_transparent = False
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'AgX - Medium High Contrast'
    scene.world = bpy.data.worlds.new('Waterlight')
    scene.world.use_nodes = True
    sky = scene.world.node_tree.nodes.get('Background')
    sky.inputs['Color'].default_value = (.27, .65, .95, 1)
    sky.inputs['Strength'].default_value = .88
    for name, axis, color, energy, softness in [
        ('Key', (-.7, -1, 1.65), (1., .93, .78), 3.6, 7),
        ('Rim', (.3, .9, .75), (.38, .84, 1.), 1.65, 18)
    ]:
        sun = obj(scene, name, bpy.data.lights.new(name, 'SUN'))
        sun.rotation_euler = Vector(axis).to_track_quat('Z', 'Y').to_euler()
        sun.data.color, sun.data.energy, sun.data.angle = color, energy, math.radians(softness)
    mesh = bpy.data.meshes.new('Review ground')
    mesh.from_pydata([(x*1500, y*1500, ground) for x,y in [(-1,-1),(1,-1),(1,1),(-1,1)]],
                     [], [(0,1,2,3)])
    obj(scene, 'Review ground', mesh)
    mat = bpy.data.materials.new('Review ground')
    mat.use_nodes = True
    mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.22,.37,.38,1.)
    mat.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = .9
    mesh.materials.append(mat)
    scene.camera = obj(scene, 'Review', bpy.data.cameras.new('Review'))
    scene.camera.data.lens = LENS
    scene.camera.data.sensor_width = 36
    scene.camera.data.clip_end = 3000
    bpy.context.view_layer.update()


def shoot(scene, path, eye, target, ortho=None):
    cam = scene.camera
    cam.location = eye
    if ortho:
        cam.data.type = 'ORTHO'
        cam.data.ortho_scale = ortho
        cam.rotation_euler = (0, 0, 0)
    else:
        cam.data.type = 'PERSP'
        cam.rotation_euler = (Vector(target)-Vector(eye)).to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = str(path)
    bpy.context.view_layer.update()
    if bpy.ops.render.render(scene=scene.name, write_still=True) != {'FINISHED'}:
        raise RuntimeError(f'Render failed for {path}')
    print('SHOT', path.name, flush=True)
    return dict(file=path.name, sha256=hashlib.sha256(path.read_bytes()).hexdigest(),
                eye=list(eye), target=list(target), ortho_width_m=ortho,
                lens_mm=None if ortho else LENS)


def solo(coll, path, preview):
    # Fit the oriented building in a 50 mm 3/4 shot with room for the shadow.
    scene = bpy.data.scenes.new('Study')
    inst = obj(scene, 'Study', None)
    inst.instance_type = 'COLLECTION'
    inst.instance_collection = coll
    corners = [o.matrix_local @ Vector(v) for o in coll.all_objects for v in o.bound_box]
    low, high = [Vector(tuple(f(axis) for axis in zip(*corners))) for f in (min,max)]
    stage(scene, preview, low.z-.02)
    center = (low+high)*.5
    toward_eye = Vector((.54, -1., .48)).normalized()
    view = (-toward_eye).to_track_quat('-Z', 'Y').inverted()
    dx = .86*18/LENS
    dy = dx*HEIGHT/WIDTH
    dist = max(z+max(abs(x)/dx,abs(y)/dy) for x,y,z in (view @ (p-center) for p in corners))
    return shoot(scene, path, center+toward_eye*dist, center)


def run():
    parser = argparse.ArgumentParser()
    parser.add_argument('--zones', nargs='+', choices=HERO, default=list(HERO))
    parser.add_argument('--preview', action='store_true')
    parser.add_argument('--source', choices=['v001','v002'], default=HERE.name)
    args = parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    if args.source != HERE.name and not args.preview:
        parser.error('Legacy source is for camera previews only')
    src = HERE.parent/args.source
    output = OUT/('pilot-'+args.source) if args.preview else OUT
    output.mkdir(parents=True, exist_ok=True)
    assets = {r['key']: r for r in json.loads((src/'component_plan.json').read_text())['components']}
    master = src/'submerged_city.blend'
    source_hash = hashlib.sha256(master.read_bytes()).hexdigest()
    bpy.ops.wm.open_mainfile(filepath=str(master), load_ui=False, use_scripts=False)
    for zone in args.zones:
        scene = bpy.data.scenes[zone.upper()]
        stage(scene, args.preview)
        detail = DETAIL[zone]
        key = HERO[zone]
        coll_name = assets[key]['asset_id'] if args.source != 'v001' else key
        frames = [
            shoot(scene, output/f'{zone}-wide.png', (96,-220,6+math.hypot(96,228)), (0,8,6)),
            shoot(scene, output/f'{zone}-detail.png', *((x,-z,y) for x,y,z in detail)),
            shoot(scene, output/f'{zone}-top.png', (0,0,700), (0,0,0), 1040),
            solo(bpy.data.collections[coll_name], output/f'{zone}-asset.png', args.preview)
        ]
        report = dict(source_sha256=source_hash, hero=key, renderer=scene.render.engine,
                      samples=scene.cycles.samples, blender=bpy.app.version_string,
                      preview=args.preview, frames=frames)
        (output/f'{zone}-shots.json').write_text(json.dumps(report, indent=2)+'\n')


if __name__ == '__main__':
    run()
