import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from plan import ROOT, SOURCE as FIRST, WORK as FIRST_WORK, digest, write_json

BASE, STREETS = FIRST.with_name('v004'), FIRST.with_name('v005')
SOURCE, WORK = FIRST.with_name('v006'), FIRST_WORK.with_name('v006')
PARENT = BASE/'tunnel_floor_01_v004.blend'
DONOR = STREETS/'tunnel_floor_01_v005.blend'
FINAL = SOURCE/'tunnel_floor_01_v006.blend'
WATER = 5.59
STREET = 5.89
INFILL = {'bank_foundation','rail_foundation'}


def read(path):
    return json.loads(path.read_text())


def build():
    import bpy
    from mathutils import Vector

    assert Path(bpy.data.filepath)==PARENT
    WORK.mkdir(parents=True,exist_ok=True)
    main = next(s for s in bpy.data.scenes if s.name.startswith('01 '))
    section = next(s for s in bpy.data.scenes if s.name.startswith('02 '))
    main.frame_set(205)
    data=read(BASE/'component_instances.json')
    street_data=read(STREETS/'component_instances.json')
    plan=read(BASE/'component_plan.json')
    new_components=[r for r in street_data['components'] if r.get('source_version')=='v005']
    names={r['collection'] for r in new_components}
    materials={m.name:m for m in bpy.data.materials if m.name.startswith('SEA_')}
    with bpy.data.libraries.load(str(DONOR)) as (library, selected):
        selected.collections=[name for name in library.collections if name in names]
    for coll in selected.collections:
        for obj in coll.objects:
            for slot in obj.material_slots:
                if slot.material is not None:
                    name=slot.material.name.split('.')[0]
                    if name in materials:
                        slot.material=materials[name]
                    elif name=='SEA_Emission':
                        slot.material.name=name
                        materials[name]=slot.material
    images=list(bpy.data.images)
    palette=next(img for img in images if img.name=='sea_cabin_timber_8x8_512.png')
    for img in images:
        if img!=palette and img.name.startswith('sea_cabin_timber_8x8_512.png'):
            img.user_remap(palette)

    for r in data['instances']:
        if r['key'] not in INFILL:
            continue
        for scene, name in ((main,r['name']),(section,'剖面 | '+r['name'])):
            obj=scene.objects.get(name)
            if obj is not None:
                bpy.data.objects.remove(obj,do_unlink=True)
    data['instances']=[r for r in data['instances'] if r['key'] not in INFILL]
    data['components']=[r for r in data['components'] if r['key'] not in INFILL]
    for row in new_components:
        key=row['key']
        package=SOURCE/'component_packages'/key
        package.mkdir(parents=True,exist_ok=True)
        row.update(building_class='underwater', role='visual', source_version='v006',
                   source=str((package/(key+'.blend')).relative_to(ROOT)),
                   manifest=str((package/'asset_manifest.json').relative_to(ROOT)))
    data['components'].extend(new_components)
    by_key={r['key']:r for r in data['components']}
    added=bpy.data.collections.new('09 沉水一楼和深处街景')
    main.collection.children.link(added)
    added_cut=bpy.data.collections.new('06 水下街道剖面')
    section.collection.children.link(added_cut)

    for r in street_data['instances']:
        if r['key'] not in {p['key'] for p in new_components}:
            continue
        part=by_key[r['key']]
        if r['key'].startswith('deep_'):
            r['location'][2]+=WATER
        obj=bpy.data.objects.new(r['name'],None)
        added.objects.link(obj)
        obj.instance_type='COLLECTION'
        obj.instance_collection=bpy.data.collections[part['collection']]
        obj['asset_id']=part['asset_id']
        obj.empty_display_size=.18
        obj.rotation_euler.z=math.radians(r['rotation_euler_deg'][2])
        at,scale=Vector(r['location']),Vector(r['scale'])
        obj.location,obj.scale=at,scale
        twin=obj.copy()
        twin.name='剖面 | '+r['name']
        added_cut.objects.link(twin)
        start,hit,end=r['frame_keys']
        for frame,dz,mul in [(1,4.9,.001),(start-1,4.9,.001),(start,4.9,.68),(hit,0,1.035),(hit+4,.22,.98),(end,0,1)]:
            obj.location=at+Vector((0,0,dz))
            obj.scale=scale*mul
            obj.keyframe_insert(data_path='location',index=2,frame=frame)
            obj.keyframe_insert(data_path='scale',frame=frame)
        action=obj.animation_data.action
        action.name='construction | '+obj.name
        for curve in action.layers[0].strips[0].channelbag(obj.animation_data.action_slot).fcurves:
            for point in curve.keyframe_points:
                point.handle_left_type=point.handle_right_type='AUTO_CLAMPED'
        r['section_visible']=True
        data['instances'].append(r)

    dock=main.objects[data['dock_interface']['owner']]
    for name,pos in {'Dock/LandingPoint':(8.0,-18.579,STREET),
                     'Dock/BoatPark':(8.0,-22.699,WATER),
                     'Dock/DockingArea':(8.0,-22.199,WATER)}.items():
        data['markers'][name]=list(pos)
        marker=main.objects[name]
        marker.location=dock.matrix_world.inverted()@Vector(pos)
        data['dock_interface']['local_markers'][name]=list(marker.location)
    data['dock_interface']['boat_yaw_local_deg']=90
    data['ground_floor']={'street_z_m':.30,'waterline_z_m':WATER,'walk_z_m':STREET,
                          'depth_m':5.29,'deep_street_depths_m':[5.1,10.3,15.0]}
    data.update(version='v006',revision={'parent_sha256':digest(PARENT),'streets_sha256':digest(DONOR),
                                        'removed_infill_components':sorted(INFILL)})
    for part in data['components']:
        part['instances']=sum(row['key']==part['key'] for row in data['instances'])
    plan.update(version='v006',inherits='v004 and v005 placement', ground_floor=data['ground_floor'],components=data['components'])
    plan['flood_revision']['new_components']=[r for r in plan['flood_revision']['new_components'] if r['key'] not in INFILL]
    form=plan['stylized_form']
    form['components']=[p for p in form['components'] if p['id'].split('.')[0] not in INFILL]
    form['components'] += [p for p in read(STREETS/'component_plan.json')['stylized_form']['components']
                          if p['id'].split('.')[0] in {r['key'] for r in new_components}]
    write_json(SOURCE/'component_instances.json',data)
    write_json(SOURCE/'component_plan.json',plan)
    bpy.data.orphans_purge(do_recursive=True)
    main.frame_set(205)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(FINAL),relative_remap=True,compress=True)
    print(f'{len(data["instances"])} instances, {len(data["components"])} components, waterline {WATER}')


build()
