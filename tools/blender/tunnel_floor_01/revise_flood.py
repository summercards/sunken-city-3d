import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector


HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
sys.path.insert(1,str(HERE.parent/'rooftop_restoration'))
from plan import PALETTE
from flood_plan import BASE, FINAL, PARENT, ROOT, SOURCE, WORK, digest, write_json
from flood_geometry import MODELS, STREET, TRACK_BASE, WATER
from forms import Kit


def action_curves(obj):
    action=obj.animation_data.action
    return action.layers[0].strips[0].channelbag(obj.animation_data.action_slot).fcurves


def shift_pose(obj, row, offset, stretch=None):
    obj.location+=offset
    row['location']=[a+b for a,b in zip(row['location'],offset)]
    for curve in action_curves(obj):
        if curve.data_path=='location' and curve.array_index==2:
            for point in curve.keyframe_points:
                point.co_ui.y+=offset.z
        if stretch and curve.data_path=='scale' and curve.array_index==0:
            for point in curve.keyframe_points:
                point.co_ui.y*=stretch
    if stretch:
        obj.scale.x*=stretch
        row['scale'][0]*=stretch


def add_drop(obj, pose, scale, start, hit, end):
    for frame,dz,mul in [(1,5.0,.001),(start-1,5.0,.001),(start,5.0,.68),
                         (hit,0,1.035),(hit+4,.23,.980),(end,0,1.0)]:
        obj.location=pose+Vector((0,0,dz))
        obj.scale=Vector(scale)*mul
        obj.keyframe_insert(data_path='location',index=2,frame=frame,group='construction')
        obj.keyframe_insert(data_path='scale',frame=frame,group='construction')
    obj.animation_data.action.name='construction | '+obj.name
    for curve in action_curves(obj):
        for point in curve.keyframe_points:
            point.handle_left_type=point.handle_right_type='AUTO_CLAMPED'


def view_camera(collection, name, at, look, size):
    data=bpy.data.cameras.new(name)
    cam=bpy.data.objects.new(name,data)
    collection.objects.link(cam)
    cam.location=at
    cam.rotation_euler=(Vector(look)-cam.location).to_track_quat('-Z','Y').to_euler()
    data.type='ORTHO'
    data.ortho_scale=size
    return cam


def add_water_review(main):
    coll=bpy.data.collections.new('07 水线预览（仅审阅）')
    main.collection.children.link(coll)
    mesh=bpy.data.meshes.new('海面审阅平面')
    size=105
    mesh.from_pydata([(-size,-size,WATER),(size,-size,WATER),(size,size,WATER),(-size,size,WATER)],[],[(0,1,2,3)])
    obj=bpy.data.objects.new(mesh.name,mesh)
    obj['preview_only']=True
    coll.objects.link(obj)
    mat=bpy.data.materials.new('审阅海面 · 浅青波纹')
    mat.diffuse_color=(.075,.42,.49,.40)
    mat.use_nodes=True
    mesh.materials.append(mat)
    nt=mat.node_tree
    nt.nodes.clear()
    out=nt.nodes.new('ShaderNodeOutputMaterial')
    glass=nt.nodes.new('ShaderNodeBsdfPrincipled')
    glass.inputs['Base Color'].default_value=(.19,.66,.72,1)
    glass.inputs['Roughness'].default_value=.205
    glass.inputs['Transmission Weight'].default_value=.86
    glass.inputs['IOR'].default_value=1.333
    tex=nt.nodes.new('ShaderNodeTexNoise')
    tex.inputs['Scale'].default_value=1.12
    tex.inputs['Detail'].default_value=2.8
    coord=nt.nodes.new('ShaderNodeTexCoord')
    bump=nt.nodes.new('ShaderNodeBump')
    bump.inputs['Strength'].default_value=.11
    bump.inputs['Distance'].default_value=.09
    nt.links.new(coord.outputs['Object'],tex.inputs['Vector'])
    nt.links.new(tex.outputs['Fac'],bump.inputs['Height'])
    nt.links.new(bump.outputs['Normal'],glass.inputs['Normal'])
    nt.links.new(glass.outputs[0],out.inputs[0])
    return obj


def revise():
    assert Path(bpy.data.filepath)==PARENT,bpy.data.filepath
    WORK.mkdir(parents=True,exist_ok=True)
    if bpy.data.is_dirty:
        bpy.ops.wm.save_as_mainfile(filepath=str(WORK/'before_flood.blend'),copy=True,compress=True)
    layout=json.loads((BASE/'component_instances.json').read_text())
    plan=json.loads((SOURCE/'component_plan.json').read_text())
    parts={part['key']:part for part in layout['components']}
    specs={part['key']:part for part in plan['flood_revision']['new_components']}
    specs['viaduct']=parts['viaduct'].copy()
    main, section=[next(s for s in bpy.data.scenes if s.name.startswith(p)) for p in ('01 ','02 ')]
    main.frame_set(205)
    new_group=bpy.data.collections.new('08 砌石基座与二楼通路')
    main.collection.children.link(new_group)
    section_group=bpy.data.collections.new('04 二楼通路剖面')
    section.collection.children.link(section_group)
    materials={m.name.removeprefix('SEA_'):m for m in bpy.data.materials if m.name.startswith('SEA_')}
    colors={c['name']:(c['column'],c['row']) for c in json.loads(PALETTE.with_suffix('.json').read_text())['cells']}
    old_viaduct=bpy.data.collections[parts['viaduct']['collection']]
    old_origin=Vector(parts['viaduct']['datum_to_pivot'])
    form=plan['stylized_form']
    form['components']=[r for r in form['components'] if not r['id'].startswith('viaduct.')]
    for key,part in specs.items():
        coll=bpy.data.collections.new('母版 | '+key+' | 二楼水线 v004')
        coll['asset_id']=part['asset_id']
        model=Kit(coll,materials,colors,key)
        MODELS[key](model)
        origin,bounds=model.recenter()
        path=SOURCE/'component_packages'/key
        path.mkdir(parents=True,exist_ok=True)
        part.update(collection=coll.name, bounds_m=list(bounds),datum_to_pivot=list(origin),source_version='v004',
                    source=(path/(key+'.blend')).relative_to(ROOT).as_posix(),
                    manifest=(path/'asset_manifest.json').relative_to(ROOT).as_posix())
        parts[key]=part
        form['components'].extend(model.form)

    dry_lift=STREET-5.4
    row_by_name={row['name']:row for row in layout['instances']}
    low_stairs={'010','049','275'}
    removed=[]
    altered=[]
    # Open the two bank rails where the second floor crossing meets the paths.
    guard_edits={'132':(-9.54,.79),'133':(-14.43,.65),'134':(-10.12,.67)}
    for name,row in row_by_name.items():
        obj=main.objects[name]
        twin=section.objects.get('剖面 | '+name)
        key,number=row['key'],name[:3]
        if key=='stair_outer' or (key=='stair_core' and number in low_stairs):
            if twin:
                bpy.data.objects.remove(twin,do_unlink=True)
            bpy.data.objects.remove(obj,do_unlink=True)
            removed.append(name)
            continue
        offset=Vector()
        stretch=None
        if key=='viaduct':
            obj.instance_collection=bpy.data.collections[parts[key]['collection']]
            offset=Vector(parts[key]['datum_to_pivot'])-old_origin
            if twin:
                twin.instance_collection=obj.instance_collection
        elif key=='dock' or key=='fender':
            offset.z=WATER
        elif key!='tram' and row['location'][2]>=4.88:
            offset.z=dry_lift
        if number in guard_edits:
            y,target_scale=guard_edits[number]
            offset.y=y-row['location'][1]
            stretch=target_scale/row['scale'][0]
        if number in ('129','130'):
            # Run these short rails along the dock side edges. The former
            # stair gap becomes a full-width connection on the raised bank.
            target=(4.66 if number=='129' else 11.26,-11.18,STREET)
            offset=Vector(target)-Vector(row['location'])
            obj.rotation_euler.z=math.pi/2
            row['rotation_euler_deg'][2]=90
            stretch=.64/row['scale'][0]
        if offset.length>1e-6 or stretch or key=='viaduct':
            shift_pose(obj,row,offset,stretch)
            if twin:
                twin.location=row['location']
                twin.rotation_euler=obj.rotation_euler
                twin.scale=row['scale']
            altered.append(name)

    layout['instances']=[row for row in layout['instances'] if row['name'] not in removed]
    if not old_viaduct.users:
        bpy.data.collections.remove(old_viaduct)

    added=[]
    def put(key,name,datum,scale=(1,1,1),*,stage=0,section_visible=False):
        part=parts[key]
        coll=bpy.data.collections[part['collection']]
        pose=Vector(datum)+Vector(tuple(a*b for a,b in zip(part['datum_to_pivot'],scale)))
        obj=bpy.data.objects.new(name,None)
        new_group.objects.link(obj)
        obj.instance_type,obj.instance_collection='COLLECTION',coll
        obj.empty_display_type,obj.empty_display_size='PLAIN_AXES',.19
        obj.location,obj.scale=pose,scale
        obj['asset_id']=part['asset_id']
        if section_visible:
            twin=obj.copy()
            twin.name='剖面 | '+name
            section_group.objects.link(twin)
        start=5+stage*18+(len(added)%8)
        keys=[start,start+20,start+29]
        add_drop(obj,pose,scale,*keys)
        layout['instances'].append(dict(name=name,key=key,asset_id=part['asset_id'],location=list(pose),
            scale=list(scale),rotation_euler_deg=[0,0,0],frame_keys=keys,section_visible=section_visible))
        added.append(name)

    # The bank infill sits against the track slab. Separate placement families
    # preserve the visible flooded rail slot and the street elevation.
    banks=[('西岸',-11.49,-3.24,-21.33,-4.16,3),('东岸',3.24,11.51,-13.46,-3.43,2)]
    for label,x0,x1,y0,y1,count in banks:
        length=(y1-y0)/count
        for i in range(count):
            x,y=(x0+x1)/2,y0+length*(i+.5)
            put('bank_foundation',f'{label}砌石地基 {i+1}',(x,y,0),((x1-x0)/6,(length-.006)/6,1))
            put('street_deck',f'{label}二楼步道 {i+1}',(x,y,STREET-.20),((x1-x0+.028)/6,(length+.018)/6,1),
                stage=1,section_visible=True)
    for i,row in enumerate(r for r in layout['instances'] if r['key']=='viaduct'):
        put('rail_foundation',f'铁轨下连续路基 {i+1}',(0,row['location'][1],0),(1.075,.999,1))
    for side,x0,x1,y0,y1 in [('西主楼',-11.49,-3.24,-4.16,4.16),('东主楼',3.24,11.51,-3.43,4.89),
                              ('后塔',-4.39,4.39,10.05,13.82)]:
        for i in range(2):
            x=x0+(x1-x0)*(.25+i*.5)
            put('bank_foundation',f'{side}楼底填实 {i+1}',(x,(y0+y1)/2,0),((x1-x0)/12,(y1-y0)/6,.972))
    put('rail_crossing','跨轨木踏板', (0,-12.28,STREET-.20),(1.0,1.0,1),stage=2,section_visible=True)
    # The dock rear edge reaches this landing over the original quay gap.
    put('street_deck','码头同层接板',(8.0,-13.38,STREET-.20),(1.075,.118,1),stage=2,section_visible=True)
    put('street_deck','东门同层门槛',(4.6,-3.52,STREET-.20),(.330,.085,1),stage=2,section_visible=True)

    markers={
        'Dock/LandingPoint':(8.0,-16.24,STREET), 'Dock/BoatPark':(7.98,-21.27,WATER),
        'Dock/DockingArea':(7.98,-20.48,WATER),'East/StreetEntry':(4.56,-4.05,STREET),
        'East/BankEntry':(7.75,-12.62,STREET),'Street/Crossing':(0,-12.28,STREET+.226-.20),
        'West/StreetEntry':(-10.04,-5.10,STREET),'Cafe/CounterApproach':(-8.15,-3.27,STREET),
        'Rear/BridgeEntry':(0,4.74,15.60+dry_lift), 'Sea/Waterline':(0,0,WATER),
    }
    interfaces=next(c for c in main.collection.children if c.name.startswith('05 '))
    dock=main.objects[next(row['name'] for row in layout['instances'] if row['key']=='dock')]
    main.frame_set(205)
    bpy.context.view_layer.update()
    for obj in list(interfaces.objects):
        if obj.name not in markers:
            bpy.data.objects.remove(obj,do_unlink=True)
    for name,position in markers.items():
        obj=interfaces.objects.get(name)
        if obj is None:
            obj=bpy.data.objects.new(name,None)
            interfaces.objects.link(obj)
        if name.startswith('Dock/'):
            obj.parent=dock
            obj.matrix_parent_inverse=Matrix.Identity(4)
            obj.location=dock.matrix_world.inverted()@Vector(position)
        else:
            obj.location=position
        obj.empty_display_type,obj.empty_display_size='CIRCLE',.24
    for part in parts.values():
        part['instances']=sum(row['key']==part['key'] for row in layout['instances'])
    parts.pop('stair_outer')
    form['components']=[r for r in form['components'] if not r['id'].startswith('stair_outer.')]
    layout.update(version='v004',waterline_z_m=WATER,markers=markers,components=list(parts.values()),
                  revision={'parent_sha256':digest(PARENT),'added_instances':added,'adjusted_instances':altered,
                            'removed_instances':removed,'dry_lift_m':dry_lift,
                            'new_and_revised_components':list(specs)})
    layout['dock_interface']={'owner':dock.name,'landing_deck_z_m':STREET,'boat_reference_z_m':WATER,
                              'local_markers':{n:list(interfaces.objects[n].location) for n in markers if n.startswith('Dock/')}}
    plan['components']=layout['components']
    write_json(SOURCE/'component_plan.json',plan)
    write_json(SOURCE/'component_instances.json',layout)
    water=add_water_review(main)
    water.hide_set(True)
    review=next(c for c in main.collection.children if c.name.startswith('04 '))
    main.camera=view_camera(review,'二楼岸线全景',(34,-56,35),(0,-3.9,12.9),50.5)
    view_camera(review,'二楼码头与浅淹铁轨',(22,-36,18),(1,-12.4,7.8),31.0)
    view_camera(review,'二楼步行俯视',(0,-.9,69),(0,-.9,0),62.0)
    main.frame_set(205)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                region=area.spaces.active.region_3d
                region.view_rotation=main.camera.rotation_euler.to_quaternion()
                region.view_location=(0,-3.9,12.9)
                region.view_distance=50.5
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(FINAL),relative_remap=True,compress=True)
    print(f'Saved {FINAL}: {len(layout["instances"])} instances, {len(specs)} component changes')


revise()
