import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector


HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(1, str(HERE.parent/'rooftop_restoration'))
from plan import PALETTE
from west_wing import BASE, FINAL, ORIGINAL, ROOT, SIGNS, SOURCE, WORK, digest, write_json
from forms import Kit
from west_geometry import facade, floor, sign, terrace


def animate(obj, keys, height, pose, scale):
    start,hit,end=keys
    for frame,dz,s in [(1,height,.001),(start-1,height,.001),(start,height,.68),
                        (hit,0,1.035),(hit+4,.28,.979),(end,0,1)]:
        obj.location=pose+Vector((0,0,dz))
        obj.scale=scale*s
        obj.keyframe_insert(data_path='location',index=2,frame=frame,group='construction')
        obj.keyframe_insert(data_path='scale',frame=frame,group='construction')
    action=obj.animation_data.action
    action.name='construction | '+obj.name
    for curve in action.layers[0].strips[0].channelbag(obj.animation_data.action_slot).fcurves:
        for point in curve.keyframe_points:
            point.handle_left_type=point.handle_right_type='AUTO_CLAMPED'


def camera(collection, name, at, target, scale):
    data=bpy.data.cameras.new(name)
    obj=bpy.data.objects.new(name,data)
    collection.objects.link(obj)
    obj.location=at
    obj.rotation_euler=(Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()
    data.type,data.ortho_scale='ORTHO',scale
    return obj


def run():
    if Path(bpy.data.filepath)!=ORIGINAL:
        raise RuntimeError('Start from the original v001 scene in Blender')
    WORK.mkdir(parents=True,exist_ok=True)
    if bpy.data.is_dirty:
        backup=WORK/'before_west_wing.blend'
        if not backup.exists():
            bpy.ops.wm.save_as_mainfile(filepath=str(backup),copy=True,relative_remap=True,compress=True)
    plan=json.loads((SOURCE/'component_plan.json').read_text())
    layout=json.loads((BASE/'component_instances.json').read_text())
    original={r['key']:r for r in layout['components']}
    retrofit=plan['retrofit_plan']
    part_specs={r['key']:dict(r) for r in retrofit['new_component_set']}
    part_specs.update({key:dict(original[key]) for key in SIGNS})
    scene=next(s for s in bpy.data.scenes if s.name.startswith('01 '))
    section=next(s for s in bpy.data.scenes if s.name.startswith('02 '))
    bpy.context.window.scene=scene
    scene.frame_set(205)
    colors={c['name']:(c['column'],c['row']) for c in json.loads(PALETTE.with_suffix('.json').read_text())['cells']}
    materials={m.name.removeprefix('SEA_'):m for m in bpy.data.materials if m.name.startswith('SEA_')}
    group=bpy.data.collections.new('06 左前翼楼与临街露台')
    scene.collection.children.link(group)
    section_group=bpy.data.collections.new('03 左前翼楼剖面')
    section.collection.children.link(section_group)
    registered={r['key']:r for r in layout['components']}
    changed_form=[]
    models={}
    relief=0
    for key,row in part_specs.items():
        coll=bpy.data.collections.new('母版 | '+key+' | '+row['name']+' v002')
        coll['asset_id']=row['asset_id']
        model=Kit(coll,materials,colors,key)
        if key in SIGNS:
            sign(model,key)
        elif key in ('west_deck','west_roof'):
            floor(model,key)
        elif key=='west_terrace':
            terrace(model)
        else:
            facade(model,key)
        origin,bounds=model.recenter()
        models[key]=(coll,origin)
        changed_form.extend(model.form)
        relief+=model.relief
        path=SOURCE/'component_packages'/key
        path.mkdir(parents=True,exist_ok=True)
        row.update(collection=coll.name,bounds_m=list(bounds),datum_to_pivot=list(origin),
                   source=(path/(key+'.blend')).relative_to(ROOT).as_posix(),
                   manifest=(path/'asset_manifest.json').relative_to(ROOT).as_posix(),
                   source_version='v002')
        registered[key]=row

    old_signs=[bpy.data.collections[original[key]['collection']] for key in SIGNS]

    for row in layout['instances']:
        key=row['key']
        if key not in SIGNS:
            continue
        obj=scene.objects[row['name']]
        coll,pivot=models[key]
        offset=Matrix.Rotation(obj.rotation_euler.z,3,'Z')@(pivot-Vector(original[key]['datum_to_pivot']))
        if key=='sign_cafe':
            offset+=Vector((-5.78,-.35,0))
        obj.instance_collection=coll
        obj.location+=offset
        action=obj.animation_data.action
        for curve in action.layers[0].strips[0].channelbag(obj.animation_data.action_slot).fcurves:
            if curve.data_path=='location' and curve.array_index==2:
                for p in curve.keyframe_points:
                    p.co_ui.y+=offset.z
        row['location']=[a+b for a,b in zip(row['location'],offset)]

    plinth_cut=bpy.data.collections.new('剖面母版 | 临水仓储')
    for obj in models['west_plinth'][0].objects:
        if not obj.name.startswith(('west_plinth.front_', 'west_plinth.side_')):
            plinth_cut.objects.link(obj)

    def put(key, datum, yaw=0, *, scale=(1,1,1), visible=True, stage=0):
        part=registered[key]
        coll=bpy.data.collections[part['collection']]
        scale=Vector(scale)
        local=Vector(tuple(a*b for a,b in zip(part['datum_to_pivot'],scale)))
        origin=Vector(datum)+Matrix.Rotation(math.radians(yaw),3,'Z')@local
        index=len(layout['instances'])
        obj=bpy.data.objects.new(f'{index+1:03d} | '+part['name'],None)
        group.objects.link(obj)
        obj.instance_type,obj.instance_collection='COLLECTION',coll
        obj.empty_display_type,obj.empty_display_size='PLAIN_AXES',.19
        obj.location,obj.rotation_euler,obj.scale=origin,(0,0,math.radians(yaw)),scale
        obj['asset_id']=part['asset_id']
        if visible:
            copy=obj.copy()
            copy.name='剖面 | '+obj.name
            section_group.objects.link(copy)
            if key=='west_plinth':
                copy.instance_collection=plinth_cut
        start=(18,53,83,118,151)[stage]+index%10
        keys=[start,start+20,start+29]
        animate(obj,keys,5.3+stage*.52,origin,scale)
        layout['instances'].append(dict(name=obj.name,key=key,asset_id=part['asset_id'],location=list(origin),
               rotation_euler_deg=[0,0,yaw],scale=list(scale),frame_keys=keys,section_visible=visible))

    for key,z,stage in [('west_plinth',.30,0),('west_deck',5.20,1),('west_terrace',5.20,1),
                        ('west_shop',5.40,2),('west_deck',10.30,2),('west_upper',10.50,3),('west_roof',15.40,3)]:
        put(key,(0,0,z),stage=stage,visible=key not in ('west_shop','west_upper'))
    put('quayside',(-14.44,-6.94,.10),scale=(.70,.92,1),stage=0)
    for z in (.30,5.40,10.50):
        put('stair_core',(-13.96,.42,z),scale=(1,.94,1),stage=min(3,int(z/5.1)+1))
    for x,y,z,a,s in [(-14.46,-9.16,5.45,0,1.36),(-17.38,-7.02,5.45,90,1.03),
                      (-14.46,-4.70,15.77,0,1.35),(-17.30,-.88,15.77,90,1.65),
                      (-14.46,2.73,15.77,0,1.35),(-13.95,2.50,15.67,0,.77),
                      (-12.31,.46,15.67,90,.90)]:
        put('guard',(x,y,z),a,scale=(s,1,1),stage=4)
    put('awning_blue',(-14.43,-6.55,5.45),scale=(.94,1,1),visible=False,stage=4)
    put('cafe_counter',(-14.15,-6.76,5.46),0,scale=(.89,.85,1),stage=4)
    put('workbench',(-16.0,1.65,.30),90,scale=(.79,.70,1),stage=4)
    put('shelf',(-15.93,-3.89,.30),180,scale=(.79,.70,1),stage=4)
    put('living',(-15.86,-3.08,10.50),180,scale=(.8,.8,1),stage=4)
    put('bedroom',(-16.06,.66,10.50),90,scale=(.70,.72,1),stage=4)
    put('tank',(-15.84,.68,15.67),scale=(.88,.88,.92),visible=False,stage=4)
    put('roof_service',(-16.02,-2.88,15.67),-6,scale=(.77,.77,.81),visible=False,stage=4)
    for pos,a in [((-15.8,-5.06,12.01),0),((-17.60,-2.23,7.34),-90),((-13.48,-5.01,7.21),0)]:
        put('aircon',pos,a,visible=False,stage=4)
    for x,y,z,a in [(-15.9,-5.06,11.12,0),(-13.02,-5.06,11.26,0),(-17.67,-1.73,11.25,-90),
                    (-13.29,-8.82,5.45,0),(-16.44,-8.82,5.45,0),(-13.08,-4.21,15.67,0)]:
        put('planter',(x,y,z),a,visible=False,stage=4)
        put('flowers',(x,y,z+.59),a,visible=False,stage=4)
    for x,y,z,a in [(-16.96,-4.92,13.83,0),(-17.50,-4.59,13.42,-45),(-17.50,-3.65,13.82,-90),
                    (-12.28,-4.96,13.82,0),(-17.49,.95,13.80,-90),(-16.88,-9.15,3.55,0),
                    (-12.88,-4.95,8.62,0),(-16.32,-4.94,8.64,0)]:
        put('vine',(x,y,z),a,visible=False,stage=4)
    for key,row in registered.items():
        row['instances']=sum(r['key']==key for r in layout['instances'])
    layout['components']=list(registered.values())
    layout['version']='v002'
    plan['components']=layout['components']
    form=plan['stylized_form']
    form['components']=[r for r in form['components'] if not r['id'].startswith(('sign_roof.','sign_cafe.'))]+changed_form
    form['relief']['brick_blocks']+=relief
    layout['revision']={'parent_sha256':digest(ORIGINAL),'new_instances':len(layout['instances'])-266,
                        'revised_signs':list(SIGNS),'new_parts':sorted(part_specs.keys()-set(SIGNS))}
    for coll in old_signs:
        if not coll.users:
            bpy.data.collections.remove(coll)
    write_json(SOURCE/'component_plan.json',plan)
    write_json(SOURCE/'component_instances.json',layout)
    review=next(c for c in scene.collection.children if c.name.startswith('04 '))
    scene.camera=camera(review,'左前翼楼全景',(-34,-60,30),(-2.9,-1.5,11.4),51.5)
    camera(review,'左前翼楼近景',(-29,-24,17),(-13.6,-3.4,8.75),19.4)
    camera(review,'红色屋顶广告牌',(10,-20,28),(7.8,-2.82,23.14),6.3)
    cut_review=next(c for c in section.collection.children if c.name.startswith('02 '))
    section.camera=camera(cut_review,'左前翼楼剖面',(-2,-66,22),(-3.1,-1.7,11.3),46.8)
    scene.frame_set(205)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                space=area.spaces.active
                space.region_3d.view_rotation=scene.camera.rotation_euler.to_quaternion()
                space.region_3d.view_location=(-2.9,-1.5,11.4)
                space.region_3d.view_distance=49
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(FINAL),relative_remap=True,compress=True)
    print(f'{FINAL}\n{len(layout["instances"])} instances, {len(part_specs)} source revisions')


run()
