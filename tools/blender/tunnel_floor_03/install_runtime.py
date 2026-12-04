"""Stage verified visual components and assemble their Godot-side scene."""
from collections import defaultdict
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
import struct

from plan import END, FPS, ROOT, SOURCE, WORK, write_json

GODOT = ROOT / 'godot'
MODEL_ROOT = GODOT / 'assets/models/facilities/tunnel_floor_03/v001'
PIECE_ROOT = GODOT / 'scenes/components/facilities/tunnel_floor_03/v001'
ASSEMBLY = GODOT / 'scenes/facilities/tunnel_floor_03.tscn'
ZONE = 'tunnel_floor_03'
STAIR_RUN, STAIR_RISE = 4.85, 2.55
WALK, HULL = 8192, 4096

COLLISION_PARTS = {
    'wall_solid': ('plaster',), 'wall_door': ('left_jamb', 'right_jamb', 'header', 'wood_jamb', 'opening_cap'),
    'wall_shop': ('left_jamb', 'right_jamb', 'header', 'wood_jamb', 'opening_cap'),
    'wall_window': ('left_jamb', 'right_jamb', 'header', 'sill_wall', 'blue_glass'),
    'wall_bay': ('left_jamb', 'right_jamb', 'header', 'sill_wall', 'blue_glass', 'bay_return'),
    'upper_wall': ('left_jamb', 'right_jamb', 'header', 'sill_wall', 'blue_glass'),
    'quarter_wall': ('plaster_masonry',), 'partition': ('partition_', 'door_jamb', 'door_top_jamb'),
    'column': ('square_shaft', 'column_collar'),
    'counter': ('case', 'cap'), 'shelf': ('back', 'shelf_side', 'shelf_0', 'shelf_1', 'shelf_2', 'shelf_3'),
    'vending': ('machine_body',), 'dresser': ('case', 'cap'), 'kitchenette': ('case', 'cap'),
    'vanity': ('case', 'cap'), 'bath': ('bath_plinth', 'bath_side', 'bath_end', 'bath_inside'),
    'bed': ('bedframe', 'headboard', 'mattress'), 'table': ('top', 'leg_'),
    'chair': ('top', 'leg_', 'back_post', 'back'), 'tank_stand': ('post_', 'cross_', 'stand_deck'),
    'sail': ('wood_pole',), 'umbrella': ('umbrella_post',), 'laundry': ('laundry_post',),
    'planter': ('box_floor', 'plank_wall', 'end_wall'), 'flowerpot': ('terracotta_body',),
    'side_display': ('menu_plate', 'menu_foot'),
}


def uri(path):
    return 'res://' + path.relative_to(GODOT).as_posix()


def num(value):
    return f'{value:.7f}'.rstrip('0').rstrip('.') if abs(value) > 1e-7 else '0'


def values(items):
    return ', '.join(map(num, items))


def vec(items):
    return f'Vector3({values(items)})'


def point(xyz):
    x, y, z = xyz
    return x, z, -y


def dimensions(xyz):
    x, y, z = xyz
    return x, z, y


def save(path, lines):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text('\n'.join(lines) + '\n')


def model(key, info):
    source = WORK / 'exchange' / info['glb_filename']
    data = source.read_bytes()
    assert hashlib.sha256(data).hexdigest() == info['glb_sha256'], key
    target = MODEL_ROOT / f'{key}.glb'
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, target)
    source_uri = uri(target)
    cache = 'res://.godot/imported/' + target.name + '-' + hashlib.md5(source_uri.encode()).hexdigest() + '.scn'
    template = (GODOT / 'assets/models/facilities/rooftop_ranch/v010/rail_pier.glb.import').read_text()
    config = re.sub(r'^uid=.*\n', '', template, flags=re.M)
    for k, val in [('path', f'"{cache}"'), ('source_file', f'"{source_uri}"'), ('dest_files', f'["{cache}"]')]:
        config = re.sub(rf'^{k}=.*$', f'{k}={val}', config, flags=re.M)
    target.with_suffix('.glb.import').write_text(config)
    gltf = json.loads(data[20:20+struct.unpack_from('<I', data, 12)[0]])
    envelopes = {}
    for node in gltf['nodes']:
        if 'mesh' not in node:
            continue
        assert not any(t in node for t in ('matrix','translation','rotation','scale')), node['name']
        vertices = [gltf['accessors'][part['attributes']['POSITION']]
                    for part in gltf['meshes'][node['mesh']]['primitives']]
        low = tuple(min(v['min'][i] for v in vertices) for i in range(3))
        high = tuple(max(v['max'][i] for v in vertices) for i in range(3))
        envelopes[node['name'].removeprefix(key+'.')] = (low, high)
    return target, envelopes


def bounds_box(low, high):
    return tuple((a+b)*.5 for a,b in zip(low,high)), tuple(b-a for a,b in zip(low,high)), 0


def union_bounds(data):
    entries = list(data)
    return tuple(min(low[i] for low, _ in entries) for i in range(3)), tuple(max(high[i] for _, high in entries) for i in range(3))


def support_box(width, depth, y, center_z=0., thickness=.20):
    return ((0, y-thickness*.5, center_z), (width, thickness, depth), 0)


def shape_boxes(part, envelopes):
    key = part['key']
    width, height, depth = dimensions(part['bounds_m'])
    if key == 'foundation_block':
        return []
    if key == 'paving_tile':
        return [support_box(1, 1, .20)]
    if key == 'floor_panel':
        return [support_box(4, 3, .20)]
    if key == 'stair_landing':
        return [support_box(width, depth, .20)]
    if key in ('parapet', 'rail'):
        return [((0,height*.5,0),(width,height,min(.20,depth)),0)]
    if key == 'dock':
        low, high = union_bounds(bounds for name, bounds in envelopes.items() if name.startswith('berth_plank'))
        boxes = [support_box(high[0]-low[0], high[2]-low[2]+.012, high[1], (low[2]+high[2])*.5)]
        boxes += [bounds_box(*bounds) for name, bounds in envelopes.items() if name.startswith(('buffer','mooring_bollard'))]
        return boxes
    if key == 'stair_flight':
        # Bridge two flat landings with a continuous walking face over the treads.
        # Match the vertical step datum baked into the exported lower pivot.
        x, y, z = point(part['datum_to_pivot'])
        angle = math.atan2(STAIR_RISE, STAIR_RUN)
        ramp_y = STAIR_RISE*.5-y
        ramp = ((-x, ramp_y-.065/math.cos(angle), -z),
                (1.56, .13, math.hypot(STAIR_RUN, STAIR_RISE)+.05), angle)
        # Make each sloped guard a thin solid without sealing the side exits at landings.
        guards = [((side*.743,ramp_y+.43,-z),(.091,.86,math.hypot(STAIR_RUN,STAIR_RISE)-.18),angle) for side in (-1,1)]
        return [ramp] + guards
    return [bounds_box(*b) for name,b in envelopes.items() if name.startswith(COLLISION_PARTS.get(key,()))]


def walk_area(lines, name, parent, surface, rects=(), triangles=()):
    lines += ['', f'[node name="{name}" type="Node3D" parent="{parent}"]',
              'script = ExtResource("walk")', f'area_id = "{ZONE}_{name.lower()}"', f'zone_id = "{ZONE}"',
              f'surface_y = {num(surface)}', 'local_surface_height = true',
              f'span_min = {num(surface-.20)}', f'span_max = {num(surface+.32)}', 'scene_collision = true']
    if rects:
        lines.append('rects = [' + ', '.join(f'Rect2({values(rect)})' for rect in rects) + ']')
    if triangles:
        lines.append('surface_triangles = PackedVector3Array(' + ', '.join(values(p) for p in triangles) + ')')


def berth(lines, deck, marker_data):
    center, size, _ = deck
    walk_area(lines,'WalkArea','.',center[1]+size[1]*.5,
              [(-size[0]*.5, center[2]-size[2]*.5,size[0],size[2])])
    park = point(marker_data['local_markers']['Dock/BoatPark'])
    edge = point(marker_data['local_markers']['Dock/DockingArea'])
    source = point(marker_data['local_markers']['Dock/LandingPoint'])
    # The outer end of this short dock gives the landed player access to a
    # moored hull while retaining room for the character capsule at the edge.
    landing = (source[0], source[1], center[2]+size[2]*.5-.57)
    local = lambda p: tuple(a-b for a,b in zip(p,landing))
    lines += ['', '[node name="Landing_main" type="Marker3D" parent="WalkArea"]',
              'script = ExtResource("landing")', f'position = {vec(landing)}',
              f'landing_id = "{ZONE}"', 'landing_label = "隧道楼层区03码头"',
              'metadata/check_park_clearance = true', 'metadata/require_standing_on_dock = true',
              '', '[node name="BoatPark" type="Marker3D" parent="WalkArea/Landing_main"]',
              f'position = {vec(local(park))}', 'rotation = Vector3(0, 1.5707963, 0)',
              '', '[node name="DockEdge" type="Marker3D" parent="WalkArea/Landing_main"]',
              f'position = {vec(local(edge))}',
              '', '[node name="DockingArea" type="Area3D" parent="WalkArea/Landing_main/DockEdge"]',
              'collision_layer = 0', 'collision_mask = 2048', 'monitoring = true',
              '', '[node name="Shape" type="CollisionShape3D" parent="WalkArea/Landing_main/DockEdge/DockingArea"]',
              'shape = SubResource("BerthArea")']


def wrapper(part, model_path, envelopes, scale, sea_level, path, marker_data):
    key = part['key']
    boxes = shape_boxes(part,envelopes)
    is_dock = key == 'dock'
    lines = ['[gd_scene format=3]', '', f'[ext_resource type="PackedScene" path="{uri(model_path)}" id="model"]']
    if is_dock:
        lines += ['[ext_resource type="Script" path="res://src/navigation/walk_area.gd" id="walk"]',
                  '[ext_resource type="Script" path="res://src/navigation/landing_point.gd" id="landing"]',
                  '', '[sub_resource type="BoxShape3D" id="BerthArea"]', 'size = Vector3(4, 1.2, 3.2)']
    for i, (_,size,_) in enumerate(boxes):
        lines += ['', f'[sub_resource type="BoxShape3D" id="Shape{i}"]', f'size = {vec(tuple(a*b for a,b in zip(size,scale)))}']
    classification = part['building_class']
    layer = 'surface' if classification else 'none'
    lines += ['', '[node name="Piece" type="Node3D"]', f'metadata/asset_id = "{part["asset_id"]}"',
              f'metadata/building_class = "{classification or "visual_only"}"', f'metadata/water_layer = "{layer}"',
              f'metadata/water_layer_role = "{"part" if classification else "none"}"',
              '', '[node name="Visual" parent="." instance=ExtResource("model")]']
    if scale != (1.,1.,1.):
        lines.append(f'scale = {vec(scale)}')
    if boxes:
        layers = (WALK|HULL) if sea_level else WALK
        lines += ['', '[node name="Solid" type="StaticBody3D" parent="."]',
                  f'collision_layer = {layers}', 'collision_mask = 0']
    for i,(center,_,angle) in enumerate(boxes):
        lines += ['', f'[node name="Shape{i}" type="CollisionShape3D" parent="Solid"]',
                  f'position = {vec(tuple(a*b for a,b in zip(center,scale)))}', f'shape = SubResource("Shape{i}")']
        if angle:
            assert scale == (1.,1.,1.), key
            lines.append(f'rotation = Vector3({num(angle)}, 0, 0)')
    if is_dock:
        berth(lines,boxes[0],marker_data)
    save(path,lines)


def construction(lines, rows):
    lines += ['', '[sub_resource type="Animation" id="Construction"]',
              'resource_name = "construction"', f'length = {num((END-1)/FPS)}']
    for row_index,(row,name,_) in enumerate(rows):
        start,hit,rest = row['frame_keys']
        timings = (1,max(1,start-1),start,hit,hit+4,rest)
        offsets = (row['drop_height_m'],)*3+(0,min(row['drop_height_m']*.06,.21),0)
        scale = dimensions(row['scale'])
        bounce = (.001,.001,.73,1.025,.987,1.)
        for offset,(property_name, poses) in enumerate((
            ('position', [(0,dz,0) for dz in offsets]),
            ('scale', [tuple(v*s for v in scale) for s in bounce]),
        )):
            i = 2*row_index+offset
            lines += [f'tracks/{i}/type = "value"', f'tracks/{i}/path = NodePath("Upper/{name}/Visual:{property_name}")',
                      f'tracks/{i}/interp = 2',
                      f'tracks/{i}/keys = {{"times": PackedFloat32Array({values([(frame-1)/FPS for frame in timings])}), '
                      f'"transitions": PackedFloat32Array(1, 1, 1, 1, 1, 1), "update": 0, "values": [{", ".join(map(vec, poses))}]}}']
    lines += ['', '[sub_resource type="AnimationLibrary" id="Clips"]', '_data = {&"construction": SubResource("Construction")}']


def terraces(lines, rows, parts):
    levels = defaultdict(list)
    for row,name,_ in rows:
        x,y,z = point(row['location'])
        w,h,d = dimensions(parts[row['key']]['bounds_m'])
        sx,_,sz = dimensions(row['scale'])
        if row['key'] == 'paving_tile':
            levels[.3].append((x-.5,z-.5,1.,1.))
        if row['key'] == 'floor_panel':
            levels[round(y+.2,2)].append((x-2,z-1.5,4.,3.))
        if row['key'] == 'stair_landing':
            levels[round(y+.2,2)].append((x-w*sx*.5,z-d*sz*.5,w*sx,d*sz))
        if row['key'] == 'stair_flight':
            yaw = math.radians(row['rotation_euler_deg'][2])
            _, datum_y, datum_z = point(parts[row['key']]['datum_to_pivot'])
            low, high = (STAIR_RUN*.5-datum_z, -STAIR_RUN*.5-datum_z)
            foot, top = y-datum_y, y-datum_y+STAIR_RISE
            project = lambda u,v,w: (x+u*math.cos(yaw)+w*math.sin(yaw),v,z-u*math.sin(yaw)+w*math.cos(yaw))
            a,b,c,d = (project(u,v,w) for u,v,w in [(-.76,foot,low),(.76,foot,low),
                                                     (.76,top,high),(-.76,top,high)])
            walk_area(lines,name+'Access','.',foot,triangles=[a,b,c,a,c,d])
    for y, rects in sorted(levels.items()):
        name = 'Floor' + str(round(y*100))
        walk_area(lines,name,'.',y,rects=rects)


def main():
    source = json.loads((SOURCE/'component_instances.json').read_text())
    report = json.loads((WORK/'blender_validation.json').read_text())
    assert report['passed'] and report['assembly_source_sha256'] == hashlib.sha256(
        (SOURCE/'tunnel_floor_03_v001.blend').read_bytes()).hexdigest()
    parts = {row['key']:row for row in source['components']}
    models = {key:model(key,report['component_exports'][key]) for key in parts}
    wrappers = {}
    lines = ['[gd_scene format=3]', '',
             '[ext_resource type="Script" path="res://src/world/zone_scene.gd" id="zone"]',
             '[ext_resource type="Script" path="res://src/world/blocker_set.gd" id="blocker"]',
             '[ext_resource type="Script" path="res://src/navigation/walk_area.gd" id="walk"]',
             ]
    def use(key, scale, hull):
        signature = key,scale,hull
        if signature not in wrappers:
            base_hull = key in ('paving_tile','dock')
            suffix = '' if scale==(1.,1.,1.) and hull==base_hull else f'_{len(wrappers):03d}'
            folder = PIECE_ROOT/'variants' if suffix else PIECE_ROOT
            path = folder/(key+suffix+'.tscn')
            wrapper(parts[key],*models[key],scale,hull,path,source['dock_interface'])
            ext = f'p{len(wrappers)+1:03d}'
            wrappers[signature] = (path,ext)
            lines.append(f'[ext_resource type="PackedScene" path="{uri(path)}" id="{ext}"]')
        return wrappers[signature][1]

    for key in parts:
        use(key,(1.,1.,1.),key in ('paving_tile','dock'))
    rows = []
    for row in source['instances']:
        # Keep the finished platform behind the uppermost west tread so its
        # front edge cannot hit the capsule midway up the second flight.
        if row['placement_id'] == 'TFL3-375':
            row = dict(row, location=[-7.20,4.43,5.20], scale=[1.08,1.38/1.65,1.])
        if row['placement_id'] == 'TFL3-376':
            row = dict(row, location=[-6.18,2.94,5.20], scale=[.72,2.12/1.65,1.])
        key = row['key']
        scale = dimensions(tuple(round(s,6) for s in row['scale']))
        hull = key in ('paving_tile','dock') or key=='floor_panel' and row['location'][2]<1.0
        name = key + '_' + row['placement_id'].split('-')[-1]
        rows.append((row,name,use(key,scale,hull)))
    # Extend the forward paving band around the western stair's entrance.
    # This tile matches the adjacent modular stones and bridges to the first tread.
    access_tile = {
        'key':'paving_tile', 'location':[-7.5,-7.5,.10], 'scale':[1,1,1],
        'rotation_euler_deg':[0,0,0], 'frame_keys':[25,44,53], 'drop_height_m':4.07,
    }
    rows.append((access_tile,'WestApproachPaver',use('paving_tile',(1.,1.,1.),True)))
    construction(lines,rows)
    lines += ['', '[node name="TunnelFloor03" type="Node3D"]', 'script = ExtResource("zone")',
              f'zone_id = "{ZONE}"', 'zone_label = "隧道楼层区03"', 'water_layer = "amphibious"',
              'metadata/asset_id = "SEA-SCENE-TFL3-ASSEMBLY"', 'metadata/building_class = "above_water"',
              'metadata/local_waterline = 0.0', '',
              '[node name="Upper" type="Node3D" parent="."]', '',
              '[node name="Models" type="Node3D" parent="."]', '',
              '[node name="UpperFootprint" type="Node3D" parent="Models"]',
              'script = ExtResource("blocker")', 'target_path = NodePath("../../Upper")', '',
              '[node name="AnimationPlayer" type="AnimationPlayer" parent="."]',
              'libraries = {&"": SubResource("Clips")}']
    for row,name,ext in rows:
        yaw = math.radians(row['rotation_euler_deg'][2])
        lines += ['', f'[node name="{name}" parent="Upper" instance=ExtResource("{ext}")]', f'position = {vec(point(row["location"]))}']
        if yaw:
            lines.append(f'rotation = Vector3(0, {num(yaw)}, 0)')
    terraces(lines,rows,parts)
    save(ASSEMBLY,lines)
    asset_paths = {key:{'model':path.relative_to(ROOT).as_posix(),
                        'prefab':(PIECE_ROOT/(key+'.tscn')).relative_to(ROOT).as_posix()}
                   for key,(path,_) in models.items()}
    write_json(WORK/'runtime_layout.json', {'components':asset_paths, 'assembly':ASSEMBLY.relative_to(ROOT).as_posix(),
               'wrappers':[path.relative_to(ROOT).as_posix() for path,_ in wrappers.values()],
               'available_clips':['construction'], 'world_water_level':1.12, 'local_water_level':0.})
    print(f'{len(models)} models, {len(wrappers)} wrappers, {len(rows)} upper instances')


if __name__ == '__main__':
    main()
