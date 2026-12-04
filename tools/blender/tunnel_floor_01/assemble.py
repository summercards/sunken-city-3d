import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Euler, Matrix, Vector


HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from plan import LEDGER, PALETTE, ROOT, SOURCE, WORK, asset_id, digest, write_json
sys.path.insert(1, str(HERE.parent / 'rooftop_restoration'))
from geometry import make_materials
from forms import Kit, STONE
from structure import arch, balcony, facade, marine, railing, slab, stair
from furnish import interior, street, tram, vegetation


COMPLETE = '01 隧道楼层区01 · 完工与组装'
SECTION = '02 隧道楼层区01 · 室内剖面'
FPS = 24
END = 205
FINAL = SOURCE / 'tunnel_floor_01_v001.blend'
PLAN = json.loads((SOURCE / 'component_plan.json').read_text())
PARTS = {row['key']: row for row in PLAN['components']}


def group(name, parent=None):
    coll = bpy.data.collections.new(name)
    if parent is not None:
        parent.children.link(coll)
    return coll


def component(model, key):
    if key.startswith(('deck','roof_')) and key!='roof_service':
        slab(model,key)
    elif key=='post':
        model.box('column',(0,0,2.445),(.50,.50,4.89),STONE,bevel=.095)
    elif key.startswith(('wall_','rear_wall')):
        facade(model,key)
    elif key.startswith('arch'):
        arch(model,key)
    elif key in {'bridge','viaduct','pier','quayside','dock','fender'}:
        marine(model,key)
    elif key.startswith('stair'):
        stair(model,key)
    elif key in ('guard','fence'):
        railing(model,mesh=key=='fence')
    elif key=='balcony':
        balcony(model)
    elif key in ('partition','cafe_counter','shelf','living','kitchen','bedroom','workbench','study'):
        interior(model,key)
    elif key in ('vine','flowers'):
        vegetation(model,key)
    elif key=='tram':
        tram(model)
    else:
        street(model,key)


def layout(put):
    # Locations here are construction datums. Published transforms include the
    # rotated offset from these datums to each master's bottom-center origin.
    def guard_line(a,b,z,num, *, fence=False):
        dx,dy=b[0]-a[0],b[1]-a[1]
        length=math.hypot(dx,dy)/num
        heading=math.degrees(math.atan2(dy,dx))
        for j in range(num):
            t=(j+.5)/num
            put('fence' if fence else 'guard',(a[0]+t*dx,a[1]+t*dy,z),heading,
                scale=(length/4.28,1,1))

    for x,y,top,side in [(-7.30,0,15.60,'left'),(7.30,.73,20.70,'right')]:
        level_count=3 if side=='left' else 4
        cut_sign=1 if side=='left' else -1
        for i in range(level_count):
            z=.30+i*5.1
            put('deck_plain' if i==0 else f'deck_core_{side}',(x,y,z-.20))
            front=('wall_utility','wall_shop','wall_mint') if side=='left' else ('wall_stucco','wall_shop','wall_sand','wall_sand')
            put(front[i],(x,y-4.16,z),cutaway=True)
            inner='wall_stucco' if side=='right' and i==3 else 'wall_side'
            put(inner,(x+4.16*cut_sign,y,z),90*cut_sign,cutaway=True)
            outer='wall_utility' if i<2 else 'wall_side'
            put(outer,(x-4.16*cut_sign,y,z),-90*cut_sign,cutaway=True)
            put('wall_stucco',(x,y+4.16,z),180)
            for a,b in [(-1,-1),(-1,1),(1,-1),(1,1)]:
                put('post',(x+a*4.16,y+b*4.16,z))
            put('stair_core',(x+2.07*cut_sign,y+1.57,z))
        put(f'roof_{side}',(x,y,top-.20),cutaway=True)
        for side_x in (-1,1):
            if side=='left' and side_x==1:
                continue
            if side=='right' and side_x==-1:
                guard_line((x-4.07,y-4.03),(x-4.07,y+2.65),top+.075,2)
                continue
            guard_line((x+side_x*4.07,y-4.03),(x+side_x*4.07,y+4.03),top+.075,2)
        rear_start=x-2.25 if side=='right' else x-4.07
        guard_line((rear_start,y+4.03),(x+4.07,y+4.03),top+.075,2)
        guard_line((x-4.07,y-4.04),(x+4.07,y-4.04),top+.075,2)
        shaft=(x+.45*cut_sign,x+3.70*cut_sign)
        guard_line((min(shaft),y+3.80),(max(shaft),y+3.80),top+.075,1)
        guard_line((x+3.70*cut_sign,y-.31),(x+3.70*cut_sign,y+3.79),top+.075,1)

    # Open tower doorway toward the bridge on the east tower's top occupied floor.
    put('arch_portal',(0,-3.63,5.405))
    put('arch_portal',(0,10.36,5.405),180)
    for y in (-1.94,.57,3.08,5.59,8.10):
        put('arch_vault',(0,y,5.405))
    for y in (-1.88,2.46,6.80):
        put('bridge',(0,y,15.398))
    guard_line((-3.10,-3.96),(3.10,-3.96),15.64,2)
    guard_line((-3.10,8.83),(3.10,8.83),15.64,2)
    for y in (-19.4,-13.4,-7.4,-1.4,4.6,10.6):
        put('viaduct',(0,y,5.069),cutaway=y < -4)
    for y in (-19.35,-13.38,-7.42,10.67):
        put('pier',(0,y,.083),cutaway=y<0)
    for x,y in [(-7.3,-6.73),(7.30,-5.98),(7.30,-10.97),(-7.30,-11.73)]:
        put('quayside',(x,y,.10))
    put('dock',(8.,-16.43,.10))
    for x in (5.66,7.76,9.86):
        put('fender',(x,-19.41,.015))
    put('stair_outer',(8.7,-8.50,.30))
    # A landing slab extends the top tread to the east street doorway.
    put('quayside',(7.30,-4.18,5.10),scale=(1,.211,1))
    put('quayside',(-7.30,-6.86,5.10),scale=(1,.98,1))
    guard_line((-11.46,-9.24),(-3.22,-9.24),5.40,2)
    guard_line((-11.46,-9.24),(-11.46,-4.32),5.40,1)
    guard_line((3.25,-4.65),(7.71,-4.65),5.40,1)
    guard_line((9.67,-4.65),(11.43,-4.65),5.40,1)
    guard_line((3.19,-7.80),(3.19,-3.66),5.40,1,fence=True)
    guard_line((3.19,-11.97),(3.19,-7.82),5.40,1,fence=True)
    guard_line((-3.22,-15.36),(-3.22,-9.39),5.40,2)

    put('deck_plain',(0,9.4,15.408))
    put('roof_rear',(0,9.4,20.50),cutaway=True)
    put('rear_wall_front',(0,5.24,15.608),cutaway=True)
    put('rear_wall_bay',(4.16,9.4,15.608),90)
    put('rear_wall_bay',(-4.16,9.4,15.608),-90,cutaway=True)
    put('rear_wall_back',(0,13.56,15.608),180)
    for x in (-4.16,4.16):
        for y in (5.24,13.56):
            put('post',(x,y,15.608))
            for z in (.3,5.4,10.5):
                put('post',(x,y,z),cutaway=y<6)
    put('viaduct',(0,16.6,5.069),cutaway=True)
    put('pier',(0,16.53,.083),cutaway=True)
    # Rear and east roof plates meet at this span. Below, the shorter stair
    # follows the west bank toward the roof-level crossing.
    put('bridge',(3.80,5.20,20.50),scale=(.32,.22,1))
    put('stair_link',(-5.15,7.805,15.60),cutaway=True)
    put('bridge',(-4.60,11.92,20.50),scale=(.32,.32,1),cutaway=True)
    put('bridge',(-5.15,4.36,15.40),scale=(.4,.115,1),cutaway=True)

    put('awning_blue',(-7.56,-6.92,5.40),cutaway=True)
    put('awning_rose',(11.96,-.79,10.50),90,cutaway=True)
    put('balcony',(11.91,-.69,10.50),90)
    put('balcony',(9.08,-4.24,10.50),cutaway=True)
    put('balcony',(5.04,-4.29,15.60),cutaway=True)
    put('balcony',(-4.96,8.12,15.61),-90)
    put('tank',(-8.0,2.31,15.68))
    put('tank',(8.57,2.51,20.78),cutaway=True)
    put('roof_service',(-9.96,1.24,15.68),-8)
    put('roof_service',(-.75,9.99,20.78),cutaway=True)
    put('sign_roof',(7.82,-2.82,20.78),cutaway=True)
    put('sign_cafe',(-11.9,-4.56,8.94),-9,cutaway=True)
    for p,a in [((3.63,-3.82,10.66),0),((8.3,-3.85,15.89),0),((-9.32,-4.47,10.79),0),
                ((-3.88,5.58,16.03),-85),((11.67,1.21,10.99),90)]:
        put('sign_blade',p,a,cutaway=True)
    for x,y,z,a in [(-9.6,-4.44,12.19,0),(-4.75,-4.45,11.72,0),(-10.9,-4.45,6.79,0),
                    (5.31,-3.76,17.16,0),(9.36,-3.78,17.0,0),(11.7,-1.51,12.45,90),
                    (-4.43,8.85,17.0,-90),(4.43,6.8,16.33,90),(9.37,-3.76,11.55,0)]:
        put('aircon',(x,y,z),a,cutaway=True)
    put('tram',(0,-6.89,5.605),cutaway=True)

    for key,xyz,a in [
        ('shelf',(-9.73,-1.28,.30),-10),('workbench',(-8.93,2.93,.30),180),
        ('shelf',(9.80,3.33,.30),0),('workbench',(9.89,-1.14,.30),0),
        ('cafe_counter',(-7.98,-1.78,5.40),0),('cafe_counter',(-7.67,-7.97,5.40),0),
        ('shelf',(-9.68,3.18,5.40),0),('workbench',(9.59,2.57,5.40),6),
        ('shelf',(9.64,-1.82,5.40),85),('living',(-8.67,-1.47,10.50),0),
        ('kitchen',(-8.46,2.41,10.50),0),('kitchen',(9.26,2.47,10.50),0),
        ('living',(9.28,-1.55,10.50),0),('bedroom',(9.92,-1.38,15.60),-7),
        ('study',(9.61,2.82,15.60),0),('bedroom',(-2.,8.76,15.61),14),
        ('study',(2.14,11.53,15.61),0),('partition',(1.27,9.37,15.61),90),
        ('partition',(8.90,.55,15.6),0),('planter',(-9.76,-8.70,5.40),0),
    ]:
        put(key,xyz,a)
    for x,y,z,a in [(-10.05,-4.53,12.04,0),(-7.36,-8.66,5.40,0),(-10.70,2.91,15.67,0),
                    (-6.04,-3.72,15.67,0),(-4.47,-3.72,15.67,0),(-1.76,-3.43,15.64,0),
                    (10.62,-4.62,10.71,0),(8.97,-4.62,10.71,0),(6.29,-2.94,20.77,0),
                    (10.96,2.77,20.77,90),(12.46,.04,10.71,90),(-4.81,7.44,15.80,-90),
                    (3.18,6.36,20.77,0),(10.16,-11.67,.30,0),(4.54,-6.72,5.4,0)]:
        put('planter',(x,y,z),a,cutaway=True)
        put('flowers',(x,y-.006,z+.59),a,cutaway=True)
    for x,y,z,a in [(-11.42,-4.36,13.48,-12),(-10.76,-4.44,13.50,0),(-4.03,-4.29,8.59,15),
                    (-5.80,-4.39,13.62,0),(-3.70,-4.36,13.72,8),(3.83,-3.76,13.90,-13),
                    (10.35,-3.75,18.76,-8),(11.68,-2.49,15.77,90),(11.64,2.01,11.02,90),
                    (11.51,-3.17,7.98,60),(6.73,-3.73,18.8,0),(-2.15,-4.24,13.73,0),
                    (3.63,7.86,17.97,90),(-11.46,-8.94,3.88,0),(-5.49,6.02,18.45,-90),
                    (10.87,-3.77,19.05,0),(11.21,-3.70,18.44,34),(11.52,-3.20,18.39,88),
                    (10.98,-4.35,9.40,0),(11.54,-2.87,8.21,90),(11.61,1.82,6.68,90),
                    (10.88,-.26,13.81,85),(3.52,-4.18,13.77,-8),(2.79,-4.13,13.82,7),
                    (-4.65,-4.40,13.73,12),(-10.41,-4.49,12.90,-15),(-11.62,-8.40,3.50,90)]:
        put('vine',(x,y,z),a,cutaway=True)


def camera(coll,name,at,look,scale):
    data=bpy.data.cameras.new(name)
    camera=bpy.data.objects.new(name,data)
    coll.objects.link(camera)
    camera.location=at
    camera.rotation_euler=(Vector(look)-camera.location).to_track_quat('-Z','Y').to_euler()
    data.type='ORTHO'
    data.ortho_scale=scale
    return camera


def setup_scene(scene, review, *, section=False):
    scene.render.engine='CYCLES'
    scene.cycles.samples=12
    scene.cycles.use_denoising=True
    scene.render.resolution_x=1450
    scene.render.resolution_y=1050
    scene.render.image_settings.file_format='PNG'
    scene.render.fps=FPS
    scene.frame_start,scene.frame_end=1,END if not section else 1
    scene.unit_settings.system='METRIC'
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    world=bpy.data.worlds.new('海上白昼 · 审阅环境')
    world.use_nodes=True
    nodes=world.node_tree.nodes
    links=world.node_tree.links
    nodes['Background'].inputs[0].default_value=(.57,.69,.84,1)
    nodes['Background'].inputs[1].default_value=.64
    sky=nodes.new('ShaderNodeBackground')
    sky.inputs[0].default_value=(.20,.49,.87,1)
    sky.inputs[1].default_value=.95
    ray=nodes.new('ShaderNodeLightPath')
    mix=nodes.new('ShaderNodeMixShader')
    links.new(ray.outputs['Is Camera Ray'],mix.inputs[0])
    links.new(nodes['Background'].outputs[0],mix.inputs[1])
    links.new(sky.outputs[0],mix.inputs[2])
    links.new(mix.outputs[0],nodes['World Output'].inputs[0])
    scene.world=world
    sun_data=bpy.data.lights.new('审阅日光','SUN')
    sun_data.energy=2.75
    sun_data.angle=math.radians(13)
    sun_data.color=(1,.88,.74)
    sun=bpy.data.objects.new(sun_data.name,sun_data)
    review.objects.link(sun)
    sun.rotation_euler=Vector((-24,42,-61)).to_track_quat('-Z','Y').to_euler()
    fill_data=bpy.data.lights.new('审阅天空补光','AREA')
    fill_data.energy=4200
    fill_data.shape='DISK'
    fill_data.size=22
    fill=bpy.data.objects.new(fill_data.name,fill_data)
    review.objects.link(fill)
    fill.location=(-18,-25,23)
    fill.rotation_euler=(Vector((0,0,11))-fill.location).to_track_quat('-Z','Y').to_euler()
    cameras={
        'hero': camera(review,'斜前全景',(35,-57,32),(0,-1.35,11.15),50.5),
        'detail': camera(review,'隧道及外梯',(21,-35,17),(1,-5.7,9.0),25.8),
        'roof': camera(review,'屋顶及通行关系',(-27,-30,59),(0,-1,10.0),45.0),
        'front': camera(review,'正面结构',(0,-55,19.8),(0,-1.1,11.50),32.8),
        'drop': camera(review,'落装全景',(35,-57,32),(0,-1.35,11.15),50.5),
    }
    if section:
        cameras['section']=camera(review,'室内正剖',(-3,-64,21),(0,-1.3,11.0),40.5)
    scene.camera=cameras['section' if section else 'hero']
    return cameras


def animate(obj,index,stage,location):
    start=(2,19,41,65,94,125,151)[stage]+(index%13)
    hit=start+19+(index%6)
    distance=4.2+(index%5)*.41+stage*.35
    initial_scale=obj.scale.copy()
    for frame,dz,s in ((1,distance,.001),(max(1,start-1),distance,.001),(start,distance,.68),(hit,0,1.035),
                       (hit+4,.28,.979),(hit+9,0,1.)):
        obj.location=(location.x,location.y,location.z+dz)
        obj.scale=initial_scale*s
        obj.keyframe_insert(data_path='location',index=2,frame=frame,group='construction')
        obj.keyframe_insert(data_path='scale',frame=frame,group='construction')
    action=obj.animation_data.action
    action.name='construction | '+obj.name
    for channel in action.layers[0].strips[0].channelbag(obj.animation_data.action_slot).fcurves:
        for key in channel.keyframe_points:
            key.handle_left_type=key.handle_right_type='AUTO_CLAMPED'
    return [start,hit,hit+9]


def author():
    WORK.mkdir(parents=True,exist_ok=True)
    if bpy.data.filepath != str(FINAL):
        backup=WORK/'blender_before_tunnel.blend'
        if bpy.data.is_dirty or len(bpy.context.scene.objects):
            if not backup.exists():
                bpy.ops.wm.save_as_mainfile(filepath=str(backup),copy=True,relative_remap=True,compress=True)
    scene=bpy.data.scenes.new(COMPLETE)
    cut=bpy.data.scenes.new(SECTION)
    bpy.context.window.scene=scene
    for old in list(bpy.data.scenes):
        if old not in (scene,cut):
            bpy.data.scenes.remove(old)
    bpy.data.orphans_purge(do_recursive=True)
    mats, swatches, image=make_materials(PALETTE)
    for role in ('Gloss','Matte','Metal'):
        if role=='Gloss':
            shader=mats[role].node_tree.nodes.get('Principled BSDF')
            shader.inputs['Alpha'].default_value=.56
            shader.inputs['Roughness'].default_value=.29
    # Only use sky and sun as presentation lighting. There are no authored fixtures.
    masters={}
    for key,part in PARTS.items():
        coll=group('母版 | '+key+' | '+part['name'])
        model=Kit(coll,mats,swatches,key)
        component(model,key)
        origin,bounds=model.recenter()
        coll['asset_id']=part['asset_id']
        masters[key]=(coll,model,origin,bounds)
    shared=group('01 结构与通行',scene.collection)
    decor=group('02 建筑设施与陈设',scene.collection)
    plants=group('03 花箱花叶和藤蔓',scene.collection)
    review=group('04 摄影机与审阅照明',scene.collection)
    interfaces=group('05 空间接口',scene.collection)
    cut_collection=group('01 剖面组件',cut.collection)
    cut_review=group('02 剖面摄像机与环境',cut.collection)
    setup_scene(scene,review)
    setup_scene(cut,cut_review,section=True)
    placements=[]

    def put(key,datum,yaw=0,*,scale=(1,1,1),cutaway=False):
        coll,model,origin,bounds=masters[key]
        part=PARTS[key]
        rotate=Matrix.Rotation(math.radians(yaw),3,'Z')
        loc=Vector(datum)+rotate@Vector(tuple(a*b for a,b in zip(origin,scale)))
        idx=len(placements)
        name=f'{idx+1:03d} | '+part['name']
        obj=bpy.data.objects.new(name,None)
        collection=plants if part['family']=='vegetation' else (shared if part['role'] in ('solid','walk','berth') else decor)
        collection.objects.link(obj)
        obj.instance_type,obj.instance_collection='COLLECTION',coll
        obj.empty_display_type,obj.empty_display_size='PLAIN_AXES',.19
        obj.location,obj.rotation_euler,obj.scale=loc,(0,0,math.radians(yaw)),scale
        obj['asset_id']=part['asset_id']
        if not cutaway:
            duplicate=obj.copy()
            cut_collection.objects.link(duplicate)
            duplicate.name='剖面 | '+name
        datum_z=datum[2]
        role=part['role']
        stage=0 if key in ('pier','quayside','dock') and datum_z<1 else min(5,int(max(datum_z,0)/5.1)+1)
        if role in ('object','visual'):
            stage=max(stage+1,5)
        if key.startswith(('tank','sign')) or key=='roof_service' or part['family']=='vegetation':
            stage=6
        frame_keys=animate(obj,idx,stage,loc)
        obj.scale=scale
        placements.append(dict(name=obj.name,key=key,asset_id=part['asset_id'],location=list(loc),
                               rotation_euler_deg=[0,0,yaw],scale=list(scale),frame_keys=frame_keys,
                               section_visible=not cutaway))

    layout(put)
    markers={'Dock/LandingPoint':(8,-16.24,.30),'Dock/BoatPark':(7.98,-21.27,0),
             'Dock/DockingArea':(7.98,-20.48,0),'Quay/StairStart':(8.7,-12.3,.30),
             'East/StairEnd':(8.7,-4.7,5.4),'East/StreetEntry':(4.56,-4.38,5.4),
             'West/StreetEntry':(-10.04,-5.10,5.4),'Cafe/CounterApproach':(-8.15,-3.27,5.4),
             'Rear/BridgeEntry':(0,4.74,15.60),'Sea/Waterline':(0,0,0)}
    for name,pos in markers.items():
        obj=bpy.data.objects.new(name,None)
        interfaces.objects.link(obj)
        obj.location=pos
        obj.empty_display_type='CIRCLE'
        obj.empty_display_size=.24
    for name,frame in [('开场',1),('泊位和地基',18),('街层与拱券',55),('逐层组装',95),('陈设与屋顶',150),('完工',END)]:
        scene.timeline_markers.new(name,frame=frame)
    scene['asset_id']=asset_id('assembly')
    scene['construction']='1–205 | 24 fps | vertical landing and rebound'
    scene.frame_set(END)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                space=area.spaces.active
                space.region_3d.view_perspective='ORTHO'
                space.region_3d.view_rotation=scene.camera.rotation_euler.to_quaternion()
                space.region_3d.view_location=(0,-2.10,11.6)
                space.region_3d.view_distance=43
                space.shading.type='SOLID'
                space.shading.color_type='TEXTURE'
                space.overlay.show_overlays=False

    components=[]
    relief=sum(model.relief for coll,model,origin,bounds in masters.values())
    PLAN['stylized_form']={'form_style':'SF-B','wall_thickness':.34,
                           'relief':{'brick_blocks':relief,'brick_protrusion':.065,'layers':2},
                           'components':[item for coll,model,origin,bounds in masters.values() for item in model.form],
                           'contacts':[item for coll,model,origin,bounds in masters.values() for item in model.contacts]}
    write_json(SOURCE/'component_plan.json',PLAN)
    layout_path=SOURCE/'component_instances.json'
    for key,(coll,model,origin,bounds) in masters.items():
        part=PARTS[key]
        component_dir=SOURCE/'component_packages'/key
        component_dir.mkdir(parents=True,exist_ok=True)
        components.append(dict(part, collection=coll.name, bounds_m=list(bounds), datum_to_pivot=list(origin),
                               instances=sum(row['key']==key for row in placements),
                               source=str((component_dir/(key+'.blend')).relative_to(ROOT)),
                               manifest=str((component_dir/'asset_manifest.json').relative_to(ROOT))))
    write_json(layout_path,{'asset_id':asset_id('assembly'),'coordinate_mapping':'Blender (x,y,z) -> Godot (x,z,-y)',
                            'waterline_z_m':0,'placement_scope':'Blender local', 'markers':markers,
                            'components':components,'instances':placements})
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(FINAL),relative_remap=True,compress=True)
    print(f'{bpy.data.filepath}\n{len(components)} masters, {len(placements)} placements, {len(scene.timeline_markers)} markers')


author()
