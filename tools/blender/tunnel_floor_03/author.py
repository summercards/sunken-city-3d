"""Create the building in the active Blender session via Blender MCP."""
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent/'tunnel_floor_01'), str(HERE.parent/'rooftop_restoration')]

from plan import END, FPS, MAIN, MARKERS, NAME, PALETTE, ROOT, SOURCE, WORK, asset_id, write_json

from forms import Kit as BaseKit
from layout import layout
import details
import exterior
import furniture
import plants

PLAN_PATH = SOURCE/'component_plan.json'
PLAN = json.loads(PLAN_PATH.read_text())


def make_materials(path):
    image = bpy.data.images.load(str(path), check_existing=True)
    palette = json.loads(path.with_suffix('.json').read_text())
    colors = {cell['name']:(cell['column'],cell['row']) for cell in palette['cells']}
    materials = {}
    for role, roughness, metallic in [('Matte',.74,0),('Metal',.42,.30),('Gloss',.26,.035)]:
        material = bpy.data.materials.new('SEA_'+role)
        material.use_nodes = True
        nodes, links = material.node_tree.nodes, material.node_tree.links
        nodes.clear()
        shader = nodes.new('ShaderNodeBsdfPrincipled')
        shader.inputs['Roughness'].default_value = roughness
        shader.inputs['Metallic'].default_value = metallic
        uv = nodes.new('ShaderNodeUVMap')
        uv.uv_map = 'PaletteUV'
        texture = nodes.new('ShaderNodeTexImage')
        texture.image, texture.interpolation = image, 'Closest'
        output = nodes.new('ShaderNodeOutputMaterial')
        links.new(uv.outputs['UV'],texture.inputs['Vector'])
        links.new(texture.outputs['Color'],shader.inputs['Base Color'])
        links.new(shader.outputs[0],output.inputs['Surface'])
        materials[role] = material
    return materials, colors


def group(name, parent=None):
    coll = bpy.data.collections.new(name)
    if parent is not None:
        parent.children.link(coll)
    return coll


def camera(coll, name, position, target, scale):
    data = bpy.data.cameras.new(name)
    data.type, data.ortho_scale = 'ORTHO', scale
    obj = bpy.data.objects.new(name, data)
    coll.objects.link(obj)
    obj.location = position
    obj.rotation_euler = (Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()
    return obj


def setup_scene(scene, review, mode):
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 18
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1350
    scene.render.resolution_y = 1040
    scene.render.image_settings.file_format = 'PNG'
    scene.render.fps = FPS
    scene.frame_start, scene.frame_end = 1, END if mode == 'hero' else 1
    scene.unit_settings.system = 'METRIC'
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'AgX - Medium High Contrast'

    world = bpy.data.worlds.new(f'审阅天空 {mode}')
    world.use_nodes = True
    nodes, links = world.node_tree.nodes, world.node_tree.links
    ambient = next(n for n in nodes if n.type=='BACKGROUND')
    ambient.inputs[0].default_value = (.67,.76,.90,1)
    ambient.inputs[1].default_value = .49
    back = nodes.new('ShaderNodeBackground')
    back.inputs[0].default_value = (.31,.53,.72,1) if mode == 'hero' else (.52,.57,.60,1)
    back.inputs[1].default_value = .85
    ray = nodes.new('ShaderNodeLightPath')
    mix = nodes.new('ShaderNodeMixShader')
    links.new(ray.outputs['Is Camera Ray'],mix.inputs[0])
    links.new(ambient.outputs[0],mix.inputs[1])
    links.new(back.outputs[0],mix.inputs[2])
    links.new(mix.outputs[0],next(n.inputs[0] for n in nodes if n.type=='OUTPUT_WORLD'))
    scene.world = world

    sun = bpy.data.lights.new(f'棚拍日光 {mode}','SUN')
    sun.energy, sun.angle, sun.color = 2.6, math.radians(13), (1,.89,.77)
    obj = bpy.data.objects.new(sun.name, sun)
    review.objects.link(obj)
    obj.rotation_euler = Vector((-.44,.55,-.94)).to_track_quat('-Z','Y').to_euler()
    fill = bpy.data.lights.new(f'棚拍补光 {mode}','AREA')
    fill.energy, fill.size = 2400, 15
    obj = bpy.data.objects.new(fill.name, fill)
    review.objects.link(obj)
    obj.location = (-9,-13,16)
    obj.rotation_euler = (Vector((0,-1,4))-obj.location).to_track_quat('-Z','Y').to_euler()

    if mode == 'hero':
        scene.camera = camera(review,'Hero',(-25,-34,24),(0,-2.55,6.38),30.1)
        camera(review,'Top',(-7,-11,36),(0,-1.65,6.5),25.2)
        camera(review,'Detail',(18,-26,15),(.4,-3.4,4.45),23.9)
        camera(review,'Construction',(-25,-34,25),(0,-2.75,7.25),30.5)
    else:
        z = .3 if mode == 'street' else 5.4
        scene.camera = camera(review,'Interior',(16,-20,z+18),(.08,-.40,z+1.60),21.3 if mode=='street' else 18.6)


def animate(obj, index, stage, final, scale, is_foliage):
    stagger = (index * 11) % 13
    start = 3 + stage * 17 + stagger
    if stage == 9 and is_foliage:
        start += 8
    hit = start + 15 + index % 5
    rest = hit + 9
    drop = 3.8 + (index%7)*.24 + stage*.27
    for frame, dz, factor in [(1,drop,.001),(start-1,drop,.001),(start,drop,.73),
                              (hit,0,1.025),(hit+4,min(drop*.06,.21),.987),(rest,0,1)]:
        obj.location.z = final.z + dz
        obj.scale = tuple(n*factor for n in scale)
        obj.keyframe_insert(data_path='location',index=2,frame=frame,group='construction')
        obj.keyframe_insert(data_path='scale',frame=frame,group='construction')
    action = obj.animation_data.action
    action.name = 'construction | '+obj.name
    bag = action.layers[0].strips[0].channelbag(obj.animation_data.action_slot)
    for curve in bag.fcurves:
        for point in curve.keyframe_points:
            point.handle_left_type = point.handle_right_type = 'AUTO_CLAMPED'
    return [start,hit,rest], drop


class Kit(BaseKit):
    def round(self, name, a, b, r0, r1, color, **kwargs):
        return super().round(name, Vector(a), Vector(b), r0, r1, color, **kwargs)


def build_masters():
    mats, swatches = make_materials(PALETTE)
    shader = next(n for n in mats['Gloss'].node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    shader.inputs['Alpha'].default_value = .56
    shader.inputs['Roughness'].default_value = .26
    masters = {}
    for part in PLAN['components']:
        key = part['key']
        coll = group('母版 | '+key+' | '+part['name'])
        model = Kit(coll,mats,swatches,key)
        if key in ('partition','parapet','quarter_wall','masonry_band','side_display'):
            details.build(model,key)
        elif key in ('vine','potted_bloom'):
            plants.build(model,key)
        elif key in ('foundation_block','paving_tile','floor_panel','column','wall_solid','wall_window',
                     'wall_door','wall_shop','wall_bay','upper_wall','roof_tile','awning','awning_teal',
                     'rail','stair_flight','stair_landing','dock'):
            exterior.build(model,key)
        else:
            furniture.build(model,key)
        origin, bounds = model.recenter()
        coll['asset_id'] = part['asset_id']
        masters[key] = (part, coll, model, origin, bounds)
    return masters


def author():
    WORK.mkdir(parents=True,exist_ok=True)
    backup = WORK/'blender_before_tunnel_floor_03.blend'
    expected = str(MAIN)
    if bpy.data.filepath != expected and not backup.exists():
        bpy.ops.wm.save_as_mainfile(filepath=str(backup), copy=True, relative_remap=True, compress=True)
    if bpy.data.filepath and bpy.data.filepath != expected:
        print('Using a separate project file with the prior session backed up.')
    hero = bpy.data.scenes.new('01 '+NAME+' · 完工与落装')
    street = bpy.data.scenes.new('02 '+NAME+' · 首层商铺剖视')
    home = bpy.data.scenes.new('03 '+NAME+' · 二层住宅剖视')
    bpy.context.window.scene = hero
    for old in list(bpy.data.scenes):
        if old not in (hero,street,home):
            bpy.data.scenes.remove(old)
    bpy.data.orphans_purge(do_recursive=True)
    masters = build_masters()
    structures = group('01 建筑结构及通路', hero.collection)
    decor = group('02 固定设施及独立陈设', hero.collection)
    flora = group('03 独立花卉与垂藤', hero.collection)
    review = group('90 审阅摄影机与环境', hero.collection)
    interfaces = group('91 水线与设施接口', hero.collection)
    sections = {mode:group('01 剖视组件', scene.collection)
                for mode,scene in [('street',street),('home',home)]}
    for mode, scene in [('hero',hero),('street',street),('home',home)]:
        setup_scene(scene,review if mode=='hero' else group('90 审阅摄影机与环境',scene.collection),mode)
    placements = []
    marked = {}

    def put(key, datum, yaw=0, *, stage, scale=(1,1,1), hide=(), label=None):
        part, coll, model, origin, bounds = masters[key]
        idx = len(placements)
        rotation = Matrix.Rotation(math.radians(yaw),3,'Z')
        final = Vector(datum)+rotation@Vector(tuple(a*b for a,b in zip(origin,scale)))
        obj = bpy.data.objects.new(f'{idx+1:03d} | '+part['name'], None)
        is_flora = part['family']=='vegetation'
        target = flora if is_flora else structures if part['role'] in ('solid','walk','berth') else decor
        target.objects.link(obj)
        obj.instance_type, obj.instance_collection = 'COLLECTION', coll
        obj.empty_display_size = .17
        obj.location, obj.rotation_euler, obj.scale = final, (0,0,math.radians(yaw)), scale
        obj['asset_id'], obj['placement_id'] = part['asset_id'], f'TFL3-{idx+1:03d}'
        if label is not None:
            marked[label] = obj
        section_visible = []
        z = datum[2]
        for mode in ('street','home'):
            # Keep just the floor being inspected, its side/rear walls and furnishings.
            low, high = (-.1,5.00) if mode=='street' else (5.199,10.30)
            if mode in hide or not low<=z<high:
                continue
            if mode=='home' and key=='stair_landing':
                continue
            dup = obj.copy()
            sections[mode].objects.link(dup)
            dup.name = ('首层 | ' if mode=='street' else '二层 | ')+obj.name
            section_visible.append(mode)
        keyframes, drop = animate(obj,idx,stage,final,scale,is_flora)
        placements.append(dict(name=obj.name, placement_id=obj['placement_id'], key=key,
                               parent_collection=target.name, asset_id=part['asset_id'],
                               location=list(final), rotation_euler_deg=[0,0,yaw], scale=list(scale),
                               frame_keys=keyframes, drop_height_m=drop, construction_stage=stage,
                               section_visible=section_visible))

    layout(put)
    hero.frame_set(END)
    for name, position in MARKERS.items():
        marker = bpy.data.objects.new(name,None)
        interfaces.objects.link(marker)
        marker.empty_display_type, marker.empty_display_size = 'CIRCLE', .25
        if name.startswith('Dock/'):
            marker.parent = marked['MainDock']
            marker.location = marked['MainDock'].matrix_world.inverted() @ Vector(position)
        else:
            marker.location = position
    for label, frame in [('开场',1),('地基',3),('首层与外梯',35),('住宅层',71),
                         ('屋面与小间',120),('露台及盆花',162),('完工',END)]:
        hero.timeline_markers.new(label,frame=frame)
    hero['asset_id'] = asset_id('assembly')
    hero['construction'] = f'1–{END} | {FPS} fps | vertical drop, rebound, rest'
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == 'VIEW_3D':
                space = area.spaces.active
                space.region_3d.view_perspective = 'ORTHO'
                space.region_3d.view_rotation = hero.camera.rotation_euler.to_quaternion()
                space.region_3d.view_location = (0,-2.6,6.15)
                space.region_3d.view_distance = 29
                space.shading.type, space.shading.color_type = 'SOLID','TEXTURE'
                space.overlay.show_overlays = False

    components = []
    for part,coll,model,origin,bounds in masters.values():
        key = part['key']
        src = SOURCE/'component_packages'/key
        components.append(dict(part,collection=coll.name,bounds_m=list(bounds),datum_to_pivot=list(origin),
                               instances=sum(row['key']==key for row in placements),
                               source=(src/(key+'.blend')).relative_to(ROOT).as_posix(),
                               manifest=(src/'asset_manifest.json').relative_to(ROOT).as_posix()))
    PLAN['stylized_form'] = {'form_style':'SF-B','wall_thickness':.30,
                            'relief':{'brick_blocks':sum(model.relief for _,_,model,_,_ in masters.values()),
                                      'brick_protrusion':.074,'layers':2},
                            'components':[row for _,_,model,_,_ in masters.values() for row in model.form],
                            'contacts':[row for _,_,model,_,_ in masters.values() for row in model.contacts]}
    write_json(PLAN_PATH,PLAN)
    bpy.context.view_layer.update()
    dock = marked['MainDock']
    write_json(SOURCE/'component_instances.json',
               {'asset_id':asset_id('assembly'), 'coordinate_mapping':'Blender (x,y,z) -> Godot (x,z,-y)',
                'waterline_z_m':0, 'placement_scope':'Blender local',
                'dock_interface':{'owner':dock.name,'landing_deck_z_m':.30,
                    'local_markers':{o.name:list(o.location) for o in dock.children},
                    'docking_area_candidate_size_m':[4.0,3.2,1.2]},
                'markers':MARKERS,'components':components,'instances':placements})
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=expected,relative_remap=True,compress=True)
    print(f'Saved {MAIN}, {len(components)} masters and {len(placements)} placements.')


if globals().get('__name__', '__main__') == '__main__':
    author()
