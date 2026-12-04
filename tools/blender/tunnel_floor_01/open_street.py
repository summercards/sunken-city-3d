import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(1, str(HERE.parent / 'rooftop_restoration'))
from plan import ROOT, SOURCE as FIRST, WORK as FIRST_WORK, PALETTE, asset_id, digest, write_json


BASE = FIRST.with_name('v003')
SOURCE = FIRST.with_name('v005')
WORK = FIRST_WORK.with_name('v005')
PARENT = BASE / 'tunnel_floor_01_v003.blend'
FINAL = SOURCE / 'tunnel_floor_01_v005.blend'
NEW = {
    'ground_road': ('一楼马路与缘石', 'walk'),
    'ground_square': ('一楼人行铺面', 'walk'),
    'street_lamp': ('一楼街灯', 'solid'),
    'street_stop': ('候车长椅与站牌', 'object'),
    'street_service': ('街角信箱和服务柜', 'object'),
    'deep_street': ('沉没石板街段', 'visual'),
    'deep_facade': ('沉没街墙与残柱', 'visual'),
    'deep_relics': ('沉没站牌与散落陈设', 'visual'),
}


def part_specs():
    return {k:dict(key=k,name=n,asset_id=asset_id(k),role=r,
                   building_class='underwater' if k.startswith('deep_') else 'above_water',
                   family='submerged_streetscape' if k.startswith('deep_') else 'open_ground_floor',
                   origin='bottom_center',front_axis='-Y',triangle_budget=22000,source_version='v005')
            for k,(n,r) in NEW.items()}


def plan():
    data=json.loads((BASE/'component_plan.json').read_text())
    data.update(version='v005',inherits='v003',waterline_z_m=0.0,
                open_ground_floor={'scope':'open first floor and submerged streetscape',
                                   'ground_z_m':.30, 'rail_base_z_m':5.069,
                                   'preview_water_z_m':0.0,'new_components':list(part_specs().values())})
    write_json(SOURCE/'component_plan.json',data)


if __name__=='__main__':
    plan()
else:
    import bpy
    from mathutils import Vector
    from forms import AQUA, BLUE, DARK, IRON, IVORY, RED, STEEL, STONE, WOOD, Kit

    def geometry(m,key):
        if key in ('ground_road','ground_square','deep_street'):
            road=key=='ground_road'
            deep=key=='deep_street'
            m.box('paved_ground',(0,0,.10),(6,6,.20),STONE,bevel=.044,one_axis=True,kind='horizontal_cover')
            if road:
                m.box('asphalt',(0,0,.205),(4.16,5.998,.012),('gray','slate','steel'),bevel=.003,one_axis=True)
                for j in (-1.5,1.5):
                    m.box(f'lane_mark_{j}',(0,j,.216),(.10,1.06,.008),IVORY,bevel=.002,one_axis=True)
                for side in (-1,1):
                    m.box(f'kerb_{side}',(side*2.16,0,.226),(.13,5.99,.08),IVORY,bevel=.022,one_axis=True)
                    for j in range(6):
                        m.box(f'pavement_{side}_{j}',(side*2.59,-2.50+j,.212),(.76,.967,.019),
                              STONE[j%4:]+STONE[:j%4],bevel=.007,one_axis=True)
            else:
                tint=AQUA if deep else STONE
                for i in range(6):
                    for j in range(4):
                        x=-2.48+i*.99
                        y=-2.23+j*1.49
                        if deep and (i*3+j*5)%7 in (1,3):
                            continue
                        m.box(f'stone_{i}_{j}',(x,y,.208 if not deep else .237),(.95,1.44,.012 if not deep else .07),
                              tint[(i+j)%3:]+tint[:(i+j)%3],bevel=.004 if not deep else .021,one_axis=True)
        elif key=='street_lamp':
            m.box('plinth',(0,0,.09),(.43,.44,.18),STONE,bevel=.045)
            m.box('pole',(0,0,1.42),(.135,.135,2.65),IRON,bevel=.027,role='Metal')
            m.beam('arm',(0,0,2.54),(.53,0,2.97),.089,IRON,role='Metal')
            m.box('lantern',(.53,0,2.85),(.29,.29,.34),IVORY,bevel=.038,role='Emission',kind='freestanding',rho=-.06)
            m.box('lantern_cap',(.53,0,3.06),(.38,.38,.13),IRON,bevel=.04,role='Metal')
        elif key=='street_stop':
            m.box('seat',(0,0,.48),(1.72,.46,.13),WOOD,bevel=.047,one_axis=True)
            for x in (-.66,.66):
                m.box(f'foot_{x}',(x,0,.22),(.14,.32,.44),IRON,bevel=.029)
                m.box(f'back_post_{x}',(x,.20,.59),(.08,.08,.79),IRON,bevel=.02)
            m.box('backrest',(0,.21,.80),(1.72,.105,.31),WOOD,bevel=.028,one_axis=True)
            m.box('stop_post',(.98,.22,1.09),(.079,.079,2.14),IRON,bevel=.017)
            m.box('stop_plate',(.98,.21,1.96),(.45,.093,.35),BLUE,bevel=.022,kind='flat_attached',tilt=5)
        elif key=='street_service':
            m.box('mailbox',(-.37,0,.65),(.51,.44,1.30),RED,bevel=.075)
            m.box('mail_slot',(-.37,-.23,.92),(.31,.032,.069),IRON,bevel=.01)
            m.box('service_case',(.53,.09,.48),(.89,.63,.96),AQUA,bevel=.067)
            for z in (.31,.52,.73):
                m.box(f'vent_{z}',(.53,-.24,z),(.55,.037,.061),STEEL,bevel=.012)
        elif key=='deep_facade':
            tint=('steel','sage_gray','gray','teal','stone','slate')
            for i,x in enumerate((-2.72,-.92,.94,2.64)):
                h=(3.45,2.28,3.12,1.63)[i]
                m.box(f'fractured_post_{i}',(x,.58,h/2),(.43,.48,h),tint,bevel=.082)
                for j in range(i%3+1):
                    m.box(f'pier_patch_{i}_{j}',(x-.50,.61,.16+j*.32),(.54,.39,.31),tint[j:]+tint[:j],bevel=.038)
            m.beam('slipped_lintel',(-2.70,.58,3.27),(-.65,.59,2.34),.31,tint,depth=.46,bevel=.064)
            m.beam('bent_sill',(.92,.58,1.26),(2.61,.59,.74),.21,tint,depth=.37,bevel=.041)
            for i,(x,y,z) in enumerate(((-2.12,-.17,.22),(-.43,-.36,.19),(1.26,-.85,.28),(2.42,-.22,.36))):
                m.box(f'rubble_{i}',(x,y,z),(.89,.53,.37),tint[i:]+tint[:i],bevel=.066)
        else:
            geometry(m,'street_stop')
            for i,xy in enumerate(((-1.4,-.6),(-.86,-.83),(.72,.7),(1.67,.54))):
                m.box(f'drift_crate_{i}',(*xy,.25),(.66,.52,.50),AQUA,bevel=.067,rho=-.08,kind='freestanding')

    def run():
        if Path(bpy.data.filepath)!=PARENT:
            WORK.mkdir(parents=True,exist_ok=True)
            if bpy.data.is_dirty:
                bpy.ops.wm.save_as_mainfile(filepath=str(WORK/'before_open_street.blend'),copy=True,compress=True)
            bpy.ops.wm.open_mainfile(filepath=str(PARENT))
        main,cut=[next(s for s in bpy.data.scenes if s.name.startswith(p)) for p in ('01 ','02 ')]
        bpy.context.window.scene=main
        main.frame_set(205)
        data=json.loads((BASE/'component_instances.json').read_text())
        plan_data=json.loads((SOURCE/'component_plan.json').read_text())
        parts={row['key']:row for row in data['components']}
        form=plan_data['stylized_form']
        mats={m.name.removeprefix('SEA_'):m for m in bpy.data.materials if m.name.startswith('SEA_')}
        if 'Emission' not in mats:
            emission=mats['Matte'].copy()
            emission.name='SEA_Emission'
            tree=emission.node_tree
            shader=next(n for n in tree.nodes if n.type=='BSDF_PRINCIPLED')
            texture=next(n for n in tree.nodes if n.type=='TEX_IMAGE')
            tree.links.new(texture.outputs['Color'],shader.inputs['Emission Color'])
            shader.inputs['Emission Strength'].default_value=.85
            mats['Emission']=emission
        colors={c['name']:(c['column'],c['row']) for c in json.loads(PALETTE.with_suffix('.json').read_text())['cells']}
        groups={name:bpy.data.collections.new(name) for name in ('08 一楼开放街道','09 水下十五米街景')}
        for coll in groups.values():
            main.collection.children.link(coll)
        for key,row in part_specs().items():
            coll=bpy.data.collections.new('母版 | '+key+' | v005')
            coll['asset_id']=row['asset_id']
            model=Kit(coll,mats,colors,key)
            geometry(model,key)
            origin,bounds=model.recenter()
            path=SOURCE/'component_packages'/key
            path.mkdir(parents=True,exist_ok=True)
            row.update(collection=coll.name, datum_to_pivot=list(origin),bounds_m=list(bounds),
                       source=str((path/(key+'.blend')).relative_to(ROOT)),
                       manifest=str((path/'asset_manifest.json').relative_to(ROOT)))
            parts[key]=row
            form['components'].extend(model.form)

        # Side fringes sit beyond the original walls and preserve a clear road under the railway.
        added=[]
        def put(key,xyz,scale=(1,1,1),yaw=0):
            row=parts[key]
            coll=bpy.data.collections[row['collection']]
            name=f'街区{len(added)+1:03d} | '+row['name']
            obj=bpy.data.objects.new(name,None)
            list(groups.values())[int(key.startswith('deep_'))].objects.link(obj)
            obj.instance_type,obj.instance_collection='COLLECTION',coll
            obj['asset_id']=row['asset_id']
            obj.empty_display_size=.18
            obj.rotation_euler.z=math.radians(yaw)
            point=Vector(xyz)+obj.rotation_euler.to_matrix()@Vector(tuple(a*b for a,b in zip(row['datum_to_pivot'],scale)))
            start=15+len(added)%17+(20 if row['role'] in ('object','solid') else 0)
            hit=start+22
            for frame,dz,ratio in [(1,4.9,.001),(start-1,4.9,.001),(start,4.9,.68),
                                   (hit,0,1.035),(hit+4,.22,.98),(hit+9,0,1)]:
                obj.location=point+Vector((0,0,dz))
                obj.scale=Vector(scale)*ratio
                obj.keyframe_insert(data_path='location',index=2,frame=frame)
                obj.keyframe_insert(data_path='scale',frame=frame)
            action=obj.animation_data.action
            action.name='construction | '+name
            for curve in action.layers[0].strips[0].channelbag(obj.animation_data.action_slot).fcurves:
                for kp in curve.keyframe_points:
                    kp.handle_left_type=kp.handle_right_type='AUTO_CLAMPED'
            data['instances'].append(dict(name=name,key=key,asset_id=row['asset_id'],location=list(point),
                 scale=list(scale),rotation_euler_deg=[0,0,yaw],frame_keys=[start,hit,hit+9],section_visible=False))
            added.append(name)

        for y in (-20.7,-14.7,-8.7,-2.7,3.3,9.3,15.3):
            put('ground_road',(0,y,.10))
        for x,y,sx,sy in [(-6.2,-17.7,1.07,2),(-6.2,-7.2,1.07,1.50),(6.45,-8.1,1.15,1.83),
                           (6.45,-13.95,1.15,.12),(-13.1,-14.5,1.25,2.95),(-13.1,-2.4,1.25,1.08),
                           (13.15,-8.1,1.10,1.83),(13.15,.3,1.10,.97),(-8.7,-23.65,1.58,.68),
                           (-4.9,13,1.55,1.8),(5.0,13,1.55,1.8)]:
            put('ground_square',(x,y,.10),(sx,sy,1))
        for x,y in [(-1.38,-21.3),(1.43,-15.2),(-1.38,-9.8),(1.44,-2.7),(-1.44,6.0),
                    (-14.5,-20.4),(-15.4,-9.2),(13.4,-11.1),(13.4,1.8)]:
            put('street_lamp',(x,y,.30),yaw=180 if x>0 else 0)
        for x,y,a in [(-13.1,-20.0,0),(-14.1,-13.7,90),(14.3,-8.1,-90),(-6.2,-23.7,0)]:
            put('street_stop',(x,y,.30),yaw=a)
        for x,y,a in [(-13.9,-17.6,90),(12.35,-4.8,-90),(-10.3,-22.8,0),(3.85,-11.17,0)]:
            put('street_service',(x,y,.30),yaw=a)
        for z,spread in [(-5.1,12),(-10.3,16),(-15.0,20)]:
            for i in range(6):
                y=-22+i*7.1
                x=(-1 if i%2 else 1)*(spread+(i%3)*1.15)
                put('deep_street',(x,y,z),(1.26,1.18,1),yaw=5 if i%2 else -7)
                put('deep_facade',(x+(1.1 if x>0 else -1.2),y+1.6,z+.20),yaw=19*i)
                if i%3!=1:
                    put('deep_relics',(x-.48,y-1.6,z+.21),(.75,.75,.81),yaw=27*i)
            for i in range(4):
                put('deep_street',(-10.1+i*6.65,-26.2+1.2*(i%2),z),(1.09,1,1))

        for part in parts.values():
            part['instances']=sum(row['key']==part['key'] for row in data['instances'])
        data.update(version='v005',components=list(parts.values()),waterline_z_m=0,
                    revision={'parent_sha256':digest(PARENT),'added_instances':added, 'superseded':'v004'})
        data['ground_floor']={'height':.30,'upper_track_slab_base':5.069,'underwater_depths_m':[5.1,10.3,15],
                             'dock_stand':[8,-18.48,.30],'dock_park':[7.98,-22.01,0],
                             'dock_edge':[7.98,-20.92,0]}
        data['markers'].update({'Dock/LandingPoint':data['ground_floor']['dock_stand'],
                                'Dock/BoatPark':data['ground_floor']['dock_park'],
                                'Dock/DockingArea':data['ground_floor']['dock_edge']})
        for name,xyz in data['markers'].items():
            if main.objects.get(name):
                main.objects[name].location=xyz
        plan_data['components']=data['components']
        write_json(SOURCE/'component_plan.json',plan_data)
        write_json(SOURCE/'component_instances.json',data)
        review=next(c for c in main.collection.children if c.name.startswith('04 '))
        for name,at,target,scale in [('开放街区全景',(37,-57,30),(0,-3,8),58),
                                     ('一楼街道及高架',(21,-40,12),(0,-12,4.2),36),
                                     ('水下街景全貌',(38,-52,22),(0,-4,-1.4),68)]:
            cam_data=bpy.data.cameras.new(name)
            cam=bpy.data.objects.new(name,cam_data)
            review.objects.link(cam)
            cam.location=at
            cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler()
            cam_data.type,cam_data.ortho_scale='ORTHO',scale
        main.camera=main.objects['开放街区全景']
        for screen in bpy.data.screens:
            for area in screen.areas:
                if area.type=='VIEW_3D':
                    view=area.spaces.active.region_3d
                    view.view_location=(0,-3,8)
                    view.view_distance=57
                    view.view_rotation=main.camera.rotation_euler.to_quaternion()
        main.frame_set(205)
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=str(FINAL),relative_remap=True,compress=True)
        print(f'{len(data["instances"])} instances, {len(parts)} masters, saved {FINAL}')

    run()
