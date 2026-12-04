import hashlib
import json
import math
from pathlib import Path
import re
import shutil

from plan import ROOT, SOURCE as FIRST, WORK as FIRST_WORK, write_json


VERSION = 'v006'
SOURCE = FIRST.with_name(VERSION)
WORK = FIRST_WORK.with_name(VERSION)
GODOT = ROOT / 'godot'
MODEL_DIR = GODOT / 'assets/models/facilities/tunnel_floor_01' / VERSION
PIECE_DIR = GODOT / 'scenes/components/facilities/tunnel_floor_01' / VERSION
ASSEMBLY = GODOT / 'scenes/facilities/tunnel_floor_01.tscn'


def read(path):
    return json.loads(path.read_text())


def godot(path):
    return 'res://' + path.relative_to(GODOT).as_posix()


def num(value):
    return f'{value:.7f}'.rstrip('0').rstrip('.') or '0'


def vec(values):
    return 'Vector3(' + ', '.join(map(num, values)) + ')'


def axis(xyz):
    x,y,z = xyz
    return x,z,-y


def scaled(xyz, scale):
    return [a*b for a,b in zip(xyz,scale)]


def write(path, lines):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text('\n'.join(lines)+'\n')


def stage_asset(key, info):
    source=WORK/'exchange'/info['glb_filename']
    assert hashlib.sha256(source.read_bytes()).hexdigest()==info['glb_sha256']
    target=MODEL_DIR/(key+'.glb')
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source,target)
    source_uri=godot(target)
    cache='res://.godot/imported/'+target.name+'-'+hashlib.md5(source_uri.encode()).hexdigest()+'.scn'
    template=(GODOT/'assets/models/facilities/rooftop_ranch/v010/rail_pier.glb.import').read_text()
    template=re.sub(r'^uid=.*\n','',template,flags=re.M)
    template=re.sub(r'^path=.*$',f'path="{cache}"',template,flags=re.M)
    template=re.sub(r'^source_file=.*$',f'source_file="{source_uri}"',template,flags=re.M)
    template=re.sub(r'^dest_files=.*$',f'dest_files=["{cache}"]',template,flags=re.M)
    target.with_suffix('.glb.import').write_text(template)
    return target


def solid_boxes(key, info):
    boxes=[]
    excluded=('rail_upright','return_upright','front_upright','tread','bannister')
    for row in info['local_solids']:
        name=row['part']
        if name.startswith(excluded):
            continue
        if key in ('arch_portal','arch_vault') and ('masonry' in name or 'voussoir' in name):
            continue
        if key in ('ground_road','ground_square') and name=='paved_ground':
            top=.215 if key=='ground_road' else .214
            boxes.append(((0,0,top-.10),(6,6,.20),0))
            continue
        low,high=row['low'],row['high']
        if key=='viaduct' and name=='concrete_underdeck':
            boxes.append(((0,0,.10),(6.46,6.01,.20),0))
            continue
        if key=='viaduct' and name.startswith('walkway_'):
            boxes.append((tuple((a+b)/2 for a,b in zip(low,high)), (1.46,6.01,high[2]-low[2]), 0))
            continue
        if key=='dock' and name.startswith('long_plank'):
            continue
        boxes.append((tuple((a+b)/2 for a,b in zip(low,high)),tuple(b-a for a,b in zip(low,high)),0))
    if key in ('guard','fence'):
        boxes=[((0,0,.59),(4.23,.15,1.18),0)]
    if key=='dock':
        boxes.append(((0,0,.10),(6.34,5.96,.20),0))
    if key=='stair_core':
        for x,sign,z in [(-.82,1,0),(.82,-1,2.55)]:
            angle=math.atan2(sign*2.55,3.28)
            boxes.append(((x,-.324,z+1.38),(1.45,math.hypot(2.55,3.28),.14),angle))
    if key in ('stair_outer','stair_link'):
        run=7.60 if key=='stair_outer' else 6.85
        boxes.append(((0,0,2.72),(1.78,math.hypot(5.10,run),.14),math.atan2(5.10,run)))
    return boxes


def wrapper(part, model, info, scale, path, visual_only):
    key=part['key']
    boxes=[] if visual_only else solid_boxes(key,info)
    hull={'quayside','pier','dock','viaduct','street_deck'}
    lines=['[gd_scene format=3]','',f'[ext_resource type="PackedScene" path="{godot(model)}" id="model"]']
    if key=='dock':
        lines.extend(['[ext_resource type="Script" path="res://src/navigation/walk_area.gd" id="walk"]',
                      '[ext_resource type="Script" path="res://src/navigation/landing_point.gd" id="landing"]',
                      '', '[sub_resource type="BoxShape3D" id="BerthArea"]','size = Vector3(6.2, 1.4, 3.1)'])
    for i,(_,size,angle) in enumerate(boxes):
        if angle:
            length=math.hypot(size[1]*math.cos(angle)*scale[1],size[1]*math.sin(angle)*scale[2])
            dims=(size[0]*scale[0],size[2]*scale[2],length)
        else:
            dims=axis(scaled(size,scale))
            dims=(dims[0],dims[1],abs(dims[2]))
        lines.extend(['',f'[sub_resource type="BoxShape3D" id="Shape{i}"]',f'size = {vec(dims)}'])
    lines.extend(['','[node name="Piece" type="Node3D"]',f'metadata/asset_id = "{part["asset_id"]}"',
                  f'metadata/building_class = {json.dumps(part["building_class"] or "visual_only")}','',
                  '[node name="Visual" parent="." instance=ExtResource("model")]',
                  f'scale = {vec((scale[0],scale[2],scale[1]))}'])
    if boxes:
        lines.extend(['','[node name="Solid" type="StaticBody3D" parent="."]',
                      f'collision_layer = {12288 if key in hull else 8192}','collision_mask = 0'])
    for i,(center,_,angle) in enumerate(boxes):
        lines.extend(['',f'[node name="Piece{i}" type="CollisionShape3D" parent="Solid"]',
                      f'position = {vec(axis(scaled(center,scale)))}',f'shape = SubResource("Shape{i}")'])
        if angle:
            lines.append(f'rotation = Vector3({num(math.atan2(math.sin(angle)*scale[2],math.cos(angle)*scale[1]))}, 0, 0)')
    if key=='dock':
        lines.extend(['','[node name="WalkArea" type="Node3D" parent="."]','script = ExtResource("walk")',
                      'area_id = "tunnel_floor_dock"','zone_id = "tunnel_floor_01"','surface_y = 0.2',
                      'local_surface_height = true','span_min = 0.08','span_max = 0.4','scene_collision = true',
                      'rects = [Rect2(-3.17, -2.98, 6.34, 5.96)]',
                      '', '[node name="Landing_trackside" type="Marker3D" parent="WalkArea"]',
                      'position = Vector3(0, 0.2, 2.16)','script = ExtResource("landing")',
                      'landing_id = "tunnel_floor_01"','landing_label = "隧道楼层区01码头"',
                      'metadata/check_park_clearance = true','metadata/require_standing_on_dock = true',
                      '', '[node name="BoatPark" type="Marker3D" parent="WalkArea/Landing_trackside"]',
                      'position = Vector3(0, -0.3, 4.12)', 'rotation = Vector3(0, 1.5707963, 0)',
                      '', '[node name="DockEdge" type="Marker3D" parent="WalkArea/Landing_trackside"]',
                      'position = Vector3(0, -0.3, 3.62)',
                      '', '[node name="DockingArea" type="Area3D" parent="WalkArea/Landing_trackside/DockEdge"]',
                      'collision_layer = 0','collision_mask = 2048','monitoring = true',
                      '', '[node name="Shape" type="CollisionShape3D" parent="WalkArea/Landing_trackside/DockEdge/DockingArea"]',
                      'shape = SubResource("BerthArea")'])
    write(path,lines)


def animation(lines, rows):
    lines.extend(['','[sub_resource type="Animation" id="Construction"]',
                  'resource_name = "construction"', 'length = 8.5'])
    for i,(row,node_path) in enumerate(rows):
        start,hit,end=row['frame_keys']
        keys=[1,start,hit,hit+4,end]
        seconds=', '.join(num((frame-1)/24) for frame in keys)
        x,y,z=axis(row['location'])
        poses=[(x,y+4.9,z),(x,y+4.9,z),(x,y,z),(x,y+.23,z),(x,y,z)]
        lines.extend([f'tracks/{i}/type = "value"',f'tracks/{i}/path = NodePath("{node_path}:position")',
                      f'tracks/{i}/enabled = true', f'tracks/{i}/interp = 1',
                      f'tracks/{i}/keys = {{"times": PackedFloat32Array({seconds}), "transitions": PackedFloat32Array(1, 1, 1, 1, 1),'
                      f'"update": 0, "values": [{", ".join(vec(v) for v in poses)}]}}'])
    lines.extend(['','[sub_resource type="AnimationLibrary" id="Clips"]', '_data = {&"construction": SubResource("Construction")}'])


def build():
    layout=read(SOURCE/'component_instances.json')
    report=read(WORK/'blender_validation.json')
    assert report['passed']
    parts={row['key']:row for row in layout['components']}
    models={key:stage_asset(key,report['component_exports'][key]) for key in parts}
    piece_paths={}
    ext_ids={}
    def scene_for(key,scale,visual_only):
        token=(key,scale,visual_only)
        if token not in piece_paths:
            base_scale=scale==(1,1,1) and visual_only==(parts[key]['building_class']=='underwater')
            suffix='' if base_scale else f'_{len(piece_paths):03d}'
            path=PIECE_DIR/(key+suffix+'.tscn') if base_scale else PIECE_DIR/'scaled'/(key+suffix+'.tscn')
            wrapper(parts[key],models[key],report['component_exports'][key],scale,path,visual_only)
            piece_paths[token]=path
            ext_ids[token]=f'p{len(ext_ids)+1:03d}'
        return ext_ids[token]
    for key,part in parts.items():
        scene_for(key,(1,1,1),part['building_class']=='underwater')
    instances=[]
    water_level=layout['waterline_z_m']
    for i,row in enumerate(layout['instances'],1):
        key=row['key']
        scale=tuple(round(x,6) for x in row['scale'])
        top=row['location'][2]+parts[key]['bounds_m'][2]*scale[2]
        submerged=parts[key]['building_class']=='underwater' or top<water_level-.25
        path='Submerged' if submerged else 'StreetAndRail'
        name=f'{key}_{i:03d}'
        instances.append((row,path,name,scene_for(key,scale,submerged)))
    lines=['[gd_scene format=3]','', '[ext_resource type="Script" path="res://src/world/blocker_set.gd" id="blocker"]',
           '[ext_resource type="Script" path="res://src/navigation/walk_area.gd" id="walk"]',
           '[ext_resource type="Script" path="res://src/world/zone_scene.gd" id="zone"]']
    for token,path in piece_paths.items():
        lines.append(f'[ext_resource type="PackedScene" path="{godot(path)}" id="{ext_ids[token]}"]')
    animation(lines,[(row,parent+'/'+name) for row,parent,name,_ in instances])
    lines.extend(['','[node name="TunnelFloor01" type="Node3D"]','script = ExtResource("zone")',
                  'zone_id = "tunnel_floor_01"','zone_label = "隧道楼层区01"','water_layer = "amphibious"',
                  'metadata/asset_id = "SEA-SCENE-TFL1-ASSEMBLY"','metadata/building_class = "above_water"',
                  f'metadata/local_waterline = {num(water_level)}',
                  '', '[node name="StreetAndRail" type="Node3D" parent="."]',
                  '', '[node name="Submerged" type="Node3D" parent="."]',
                  'metadata/water_layer = "submerged"','metadata/water_layer_role = "entity"','metadata/visual_only = true',
                  '', '[node name="Blockers" type="Node3D" parent="."]','script = ExtResource("blocker")',
                  'mode = "none"','blocks_water = false',
                  '', '[node name="AnimationPlayer" type="AnimationPlayer" parent="."]',
                  'libraries = {&"": SubResource("Clips")}'])
    for row,parent,name,ext in instances:
        lines.extend(['',f'[node name="{name}" parent="{parent}" instance=ExtResource("{ext}")]',
                      f'position = {vec(axis(row["location"]))}',
                      f'rotation = Vector3(0, {num(math.radians(row["rotation_euler_deg"][2]))}, 0)'])
    for name,height,rects in [
        ('SecondFloor',5.89,[(-11.50,4.15,8.27,17.19),(3.23,3.42,8.29,10.05),
                             (-3.25,-19.59,1.49,41.98),(1.77,-19.59,1.49,41.98),
                             (-1.84,11.33,3.68,1.90),(4.77,13.01,6.46,.86)])]:
        array=', '.join('Rect2('+', '.join(map(num,r))+')' for r in rects)
        lines.extend(['',f'[node name="{name}" type="Node3D" parent="."]','script = ExtResource("walk")',
                      f'area_id = "tunnel_floor_{name.lower()}"','zone_id = "tunnel_floor_01"',f'surface_y = {num(height)}',
                      'local_surface_height = true',f'span_min = {num(height-.22)}',f'span_max = {num(height+.26)}',
                      'scene_collision = true',f'rects = [{array}]'])
    write(ASSEMBLY,lines)
    runtime={key:{'model': str(path.relative_to(ROOT)),
                  'prefab':str(piece_paths[(key,(1,1,1),parts[key]['building_class']=='underwater')].relative_to(ROOT))}
             for key,path in models.items()}
    write_json(WORK/'runtime_layout.json',{'components':runtime,'assembly':str(ASSEMBLY.relative_to(ROOT)),
                    'wrappers':[str(p.relative_to(ROOT)) for p in piece_paths.values()],
                    'available_clips':['construction'],'world_water_level':1.12,'local_water_level':water_level})
    print(f'{len(models)} GLBs, {len(piece_paths)} standalone wrappers, {len(instances)} placements')


if __name__=='__main__':
    build()
