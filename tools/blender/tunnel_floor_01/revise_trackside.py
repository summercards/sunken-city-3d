import json
import sys
from pathlib import Path

import bpy
from mathutils import Vector


HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(1, str(HERE.parent/'rooftop_restoration'))
from plan import PALETTE, ROOT, SOURCE, WORK, digest, write_json
from forms import Kit
from west_geometry import facade


BASE = SOURCE.with_name('v002')
SOURCE = SOURCE.with_name('v003')
WORK = WORK.with_name('v003')
PARENT = BASE/'tunnel_floor_01_v002.blend'
FINAL = SOURCE/'tunnel_floor_01_v003.blend'
SHIFT = Vector((8.06, -12.10, 0.0))
WALLS = {'west_plinth', 'west_shop', 'west_upper'}


def camera(collection, name, at, target, scale):
    data = bpy.data.cameras.new(name)
    obj = bpy.data.objects.new(name, data)
    collection.objects.link(obj)
    obj.location = at
    obj.rotation_euler = (Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()
    data.type, data.ortho_scale = 'ORTHO', scale
    return obj


def revise():
    assert Path(bpy.data.filepath)==PARENT, bpy.data.filepath
    WORK.mkdir(parents=True, exist_ok=True)
    if bpy.data.is_dirty:
        bpy.ops.wm.save_as_mainfile(filepath=str(WORK/'before_trackside.blend'), copy=True, compress=True)
    main, section = [next(s for s in bpy.data.scenes if s.name.startswith(prefix)) for prefix in ('01 ','02 ')]
    wing = next(c for c in main.collection.children if c.name.startswith('06 '))
    section_wing = next(c for c in section.collection.children if c.name.startswith('03 '))
    layout = json.loads((BASE/'component_instances.json').read_text())
    plan = json.loads((BASE/'component_plan.json').read_text())
    parts = {r['key']:r for r in layout['components']}
    colors = {c['name']:(c['column'],c['row']) for c in json.loads(PALETTE.with_suffix('.json').read_text())['cells']}
    materials = {m.name.removeprefix('SEA_'):m for m in bpy.data.materials if m.name.startswith('SEA_')}
    mounts = {}
    old_collections = []
    form = plan['stylized_form']
    form['components'] = [r for r in form['components'] if r['id'].split('.')[0] not in WALLS]
    new_relief=0
    for key, part in parts.items():
        if key not in WALLS:
            continue
        old_collections.append(bpy.data.collections[part['collection']])
        coll = bpy.data.collections.new('母版 | '+key+' | 临轨 v003')
        coll['asset_id'] = part['asset_id']
        model = Kit(coll,materials,colors,key)
        facade(model,key,trackside=True)
        origin,bounds = model.recenter()
        mounts[key] = (coll, origin-Vector(part['datum_to_pivot']))
        path = SOURCE/'component_packages'/key
        path.mkdir(parents=True, exist_ok=True)
        part.update(collection=coll.name, bounds_m=list(bounds), datum_to_pivot=list(origin),
                    source=str((path/(key+'.blend')).relative_to(ROOT)),
                    manifest=str((path/'asset_manifest.json').relative_to(ROOT)),
                    source_version='v003', triangle_budget=51000)
        form['components'].extend(model.form)
        new_relief+=model.relief
    original_plan=json.loads((BASE.with_name('v001')/'component_plan.json').read_text())
    form['relief']['brick_blocks']=original_plan['stylized_form']['relief']['brick_blocks']+new_relief

    cut = bpy.data.collections.new('剖面母版 | 临轨仓储')
    for obj in mounts['west_plinth'][0].objects:
        if obj.name.split('.',1)[1].startswith(('back_','column_','concrete_','quay_beam')):
            cut.objects.link(obj)

    # The former apron guard crosses the new rear doorway. Shorten its two
    # panels around that opening and move the low quay strip out of the foundation.
    apron = {'126':((-10.29,-9.24,5.40),.55), '127':((-4.40,-9.24,5.40),.45)}
    moved = []
    interfaces = []
    for row in layout['instances']:
        obj=main.objects[row['name']]
        key,prefix=row['key'],row['name'][:3]
        if obj.name in wing.objects or key=='sign_cafe':
            offset=SHIFT.copy()
            if key in mounts:
                coll,delta=mounts[key]
                offset+=delta
                obj.instance_collection=coll
            moved.append(obj.name)
        elif prefix in apron and key=='guard':
            pos,scale=apron[prefix]
            offset=Vector(pos)-Vector(row['location'])
            obj.scale.x=scale
            for curve in obj.animation_data.action.layers[0].strips[0].channelbag(obj.animation_data.action_slot).fcurves:
                if curve.data_path=='scale' and curve.array_index==0:
                    for point in curve.keyframe_points:
                        point.co_ui.y*=scale/row['scale'][0]
            row['scale'][0]=scale
            interfaces.append(obj.name)
        elif prefix=='118' and key=='quayside':
            offset=Vector((-10.38,-11.73,.10))-Vector(row['location'])
            scale=.245
            for curve in obj.animation_data.action.layers[0].strips[0].channelbag(obj.animation_data.action_slot).fcurves:
                if curve.data_path=='scale' and curve.array_index==0:
                    for point in curve.keyframe_points:
                        point.co_ui.y*=scale
            row['scale'][0]=scale
            interfaces.append(obj.name)
        else:
            continue
        obj.location+=offset
        for curve in obj.animation_data.action.layers[0].strips[0].channelbag(obj.animation_data.action_slot).fcurves:
            if curve.data_path=='location' and curve.array_index==2:
                for point in curve.keyframe_points:
                    point.co_ui.y+=offset.z
        row['location']=[a+b for a,b in zip(row['location'],offset)]
        twin=section_wing.objects.get('剖面 | '+obj.name) or section.objects.get('剖面 | '+obj.name)
        if twin:
            twin.location=row['location']
            twin.scale=row['scale']
            if key=='west_plinth':
                twin.instance_collection=cut

    for coll in old_collections:
        if not coll.users:
            bpy.data.collections.remove(coll)
    # Fill the shallow part of the stair opening immediately inside the new door.
    landing_master=bpy.data.collections[parts['bridge']['collection']]
    deck_row=next(row for row in layout['instances'] if row['key']=='west_deck')
    landing=main.objects[deck_row['name']].copy()
    landing.name='临轨翼楼入口承台'
    landing.instance_collection=landing_master
    landing['asset_id']=parts['bridge']['asset_id']
    landing.animation_data.action=landing.animation_data.action.copy()
    landing.animation_data.action.name='construction | '+landing.name
    wing.objects.link(landing)
    landing.location=(-6.66,-10.055,5.20)
    scale=(.260,.211,1.0)
    for curve in landing.animation_data.action.layers[0].strips[0].channelbag(landing.animation_data.action_slot).fcurves:
        if curve.data_path=='scale':
            for point in curve.keyframe_points:
                point.co_ui.y*=scale[curve.array_index]
    landing.scale=scale
    twin=landing.copy()
    twin.name='剖面 | '+landing.name
    twin.animation_data_clear()
    section_wing.objects.link(twin)
    layout['instances'].append(dict(deck_row,name=landing.name,key='bridge',asset_id=parts['bridge']['asset_id'],
                                    location=list(landing.location),scale=list(scale)))
    parts['bridge']['instances']+=1
    layout['version']='v003'
    layout['revision']={'parent_sha256':digest(PARENT),'translated_instances':moved,'apron_interfaces':interfaces,
                        'revised_parts':sorted(WALLS),'horizontal_translation_m':list(SHIFT),
                        'new_landing':landing.name}
    plan.update(version='v003', inherits='v002', trackside_layout={
        'orientation':'railway -Y, west side of rail', 'placement':'ahead of the original blue street canopy',
        'scene_local_only':True, 'rear_door':'faces the retained blue canopy terrace',
        'revised_parts':sorted(WALLS), 'apron_interfaces':interfaces})
    plan['components']=layout['components']
    write_json(SOURCE/'component_plan.json',plan)
    write_json(SOURCE/'component_instances.json',layout)

    review=next(c for c in main.collection.children if c.name.startswith('04 '))
    main.camera=camera(review,'临轨翼楼全景',(39,-53,33),(-.7,-4.5,10.9),51.0)
    camera(review,'临轨翼楼俯视',(0,-.9,67),(0,-.9,0),62.0)
    camera(review,'棚前及临轨侧',(22,-35,18),(-3,-10,8.0),30.0)
    cut_review=next(c for c in section.collection.children if c.name.startswith('02 '))
    section.camera=camera(cut_review,'临轨翼楼剖面',(17,-58,23),(-1.4,-4,10.6),45.0)
    main.frame_set(205)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                region=area.spaces.active.region_3d
                region.view_rotation=main.camera.rotation_euler.to_quaternion()
                region.view_location=(-.7,-4.5,10.9)
                region.view_distance=49
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(FINAL), relative_remap=True, compress=True)
    print(f'Moved {len(moved)} wing instances and adjusted {len(interfaces)} apron interfaces. Saved {FINAL}')


revise()
