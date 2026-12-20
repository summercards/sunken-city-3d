#!/usr/bin/env python3
"""Stage a versioned coffehouse in an external generation candidate.

The Blender plan and measured walkable.json own geometry, support heights, ramp
interfaces and seat locations. This writer never overwrites the live Main or a
hand-edited facility: review the candidate before transferring its resources.
Blender (x, y, z) -> Godot (x, z, -y); the assembly origin is its waterline.
"""
import argparse
import hashlib
import json
import math
import os
import pathlib
import re
import shutil

ROOT = pathlib.Path(__file__).resolve().parents[1]
WORK = pathlib.Path(os.environ.get('SEA_WORK_ROOT') or ROOT.parent / 'sea-work').resolve()
ARCH = {
    'keel', 'hull_shell', 'deck_floor', 'boarding_platform', 'back_wall', 'bar_counter',
    'cabin_shell', 'cabin_front', 'cabin_door', 'cabin_window', 'roof_slab',
    'awning', 'awning_pole', 'flag', 'bow_rail', 'roof_rail', 'pergola_frame',
    'pergola_canopy', 'rope_ladder', 'fender', 'water_outlet', 'menu_board',
    'life_ring', 'net_bag', 'roof_planter_box', 'roof_crate', 'bean_sack', 'watering_can',
}
PLANTS = {'coffee_bush', 'vine_plant', 'potted_plant'}
MODEL_DIR = 'assets/models/facilities/coffehouse'
PREFAB_DIR = 'scenes/components/facilities/coffehouse'
COLLISION_DIR = 'scenes/components/surface_collision'


def godot(x, y, z):
    return x, z, -y


def fmt(v):
    return '0' if abs(v) < 1e-9 else ('%.6f' % v).rstrip('0').rstrip('.')


def vec3(p):
    return 'Vector3(%s)' % ', '.join(fmt(v) for v in p)


def godot_basis(quat, scale):
    w,x,y,z = quat
    r = [(1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)),
         (2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)),
         (2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y))]
    m = ((1,0,0),(0,0,1),(0,-1,0))
    mt = tuple(zip(*m))
    tmp = [[sum(m[i][k]*r[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    g = [[sum(tmp[i][k]*mt[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    # Blender scale is in Blender axes. Godot's text Variant uses the
    # Basis nine-float constructor (row-major); the three local axes are
    # columns of that matrix. Transposing here reverses every +/-90 degree
    # attachment, even though its position and AABB size look correct.
    scales = (scale[0],scale[2],scale[1])
    return [g[i][j]*scales[j] for i in range(3) for j in range(3)]


def group_of(k):
    return 'UnderwaterVisual' if k == 'keel' else 'Plants' if k in PLANTS else 'Structure' if k in ARCH else 'Furnishings'


def rects_text(rects):
    return ', '.join('Rect2(%s)' % ', '.join(fmt(v) for v in r) for r in rects)


def ramp_triangles(r, deck, low):
    tx0,tx1=r['top_x']; fx0,fx1=r['foot_x']
    z0,z1,z2=r['z_top'],r['z_flat'],r['z_foot']
    t=(z1-z0)/(z2-z0)
    mx0,mx1=tx0+(fx0-tx0)*t,tx1+(fx1-tx1)*t
    a,b=(tx0,deck,z0),(tx1,deck,z0)
    d,c=(mx0,deck,z1),(mx1,deck,z1)
    e,f=(fx0,low,z2),(fx1,low,z2)
    return ', '.join(fmt(v) for p in (a,d,c,a,c,b,d,e,f,d,f,c) for v in p)


def stage_component(candidate, version, row):
    key=row['asset_key']
    old=f'{MODEL_DIR}/{key}/{key}.glb'
    model=old if version == 'v001' else f'{MODEL_DIR}/{key}/{version}/{key}.glb'
    src=ROOT/row['staging_glb']['path']
    assert hashlib.sha256(src.read_bytes()).hexdigest()==row['staging_glb']['sha256'], src
    dest=candidate/model
    dest.parent.mkdir(parents=True,exist_ok=True)
    shutil.copy2(src,dest)
    if version!='v001':
        # Preserve the verified scene import policy, but give the new file its
        # own generated UID. Never copy an old resource's identity into v002.
        template=(candidate/(old+'.import')).read_text()
        cache='res://.godot/imported/'+key+'.glb-'+hashlib.md5(('res://'+model).encode()).hexdigest()+'.scn'
        template=re.sub(r'^uid=.*\n','',template,flags=re.M)
        template=re.sub(r'^path=.*$',f'path="{cache}"',template,flags=re.M)
        template=re.sub(r'^source_file=.*$',f'source_file="res://{model}"',template,flags=re.M)
        template=re.sub(r'^dest_files=.*$',f'dest_files=["{cache}"]',template,flags=re.M)
        template=template.replace('meshes/create_shadow_meshes=true','meshes/create_shadow_meshes=false')
        template=template.replace('meshes/force_disable_compression=false','meshes/force_disable_compression=true')
        sidecar=dest.with_suffix('.glb.import')
        if not sidecar.exists(): sidecar.write_text(template)
    prefab=candidate/f'{PREFAB_DIR}/{key}.tscn'
    # Existing component wrappers keep their stable path, script and any
    # water-layer metadata. Only the explicit visual resource and version move.
    text=prefab.read_text()
    text=re.sub(r'path="res://assets/models/facilities/coffehouse/[^\"]+\.glb"',f'path="res://{model}"',text)
    text=re.sub(r'metadata/asset_version = "v\d+"',f'metadata/asset_version = "{version}"',text)
    prefab.write_text(text)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--candidate',type=pathlib.Path,required=True)
    parser.add_argument('--version',default='v002',choices=('v001','v002'))
    parser.add_argument('--walkable',type=pathlib.Path)
    args=parser.parse_args()
    candidate=args.candidate.resolve()
    assert ROOT not in candidate.parents and candidate!=ROOT and (candidate/'.sea-generation-candidate').is_file(), 'Use scripts/create_generation_candidate.py first'
    version=args.version
    src=ROOT/'art_source/scenes/coffehouse'/version
    cat=json.loads((src/'component_instances.json').read_text())
    manifest=json.loads((src/'asset_manifest.json').read_text())
    plan=json.loads((src/'component_plan.json').read_text())
    walk=json.loads((args.walkable or WORK/f'coffehouse_{version}/walkable.json').read_text())
    instances=cat['instances']; keys=sorted(c['asset_key'] for c in manifest['components'])
    assert cat['version']==manifest['version']==plan['version']==version
    assert len(instances)==64 and len(keys)==50 and cat['coordinate_mapping']=='(x,y,z)->(x,z,-y)'
    removed_instances=['%s_%03d'%(row['asset_key'],int(row['instance_index'])) for row in instances
                       if '%s_%03d'%(row['asset_key'],int(row['instance_index'])) in set(plan.get('runtime_revision',{}).get('removed_instances',[]))]
    runtime_instances=[row for row in instances if '%s_%03d'%(row['asset_key'],int(row['instance_index'])) not in set(removed_instances)]
    deck,low=walk['deck_top'],walk['platform_top']
    assert abs(walk['body_radius']-.22)<1e-6
    rw=walk['ramp']
    r={'top_x':rw['top_x'],'foot_x':rw['foot_x'],'z_top':-rw['y_top'],
       'z_flat':-rw['y_flat'],'z_foot':-rw['y_foot'],'thickness':rw.get('thickness',.20)}
    if 'physical_x' in rw:
        r.update(physical_x=rw['physical_x'],nav_x=rw['top_x'],step_noses=rw['step_noses'])
    deck_rects,platform_rects=walk['deck_rects_godot'],walk['platform_rects_godot']
    assert deck_rects and platform_rects
    assert abs(max(rect[1]+rect[3] for rect in deck_rects)-r['z_top'])<1e-6
    assert abs(min(rect[1] for rect in platform_rects)-r['z_foot'])<1e-6
    assert r['z_flat']<r['z_foot'] and math.degrees(math.atan2(deck-low,r['z_foot']-r['z_flat']))<48.0
    seats={int(row['index']):row for row in walk.get('seats',[])}
    barista=walk.get('barista_local_godot')
    collision_suffix='' if version=='v001' else '_'+version
    layout={'schema_version':walk['schema_version'],'suite':'coffehouse','version':version,
            'coordinate_mapping':cat['coordinate_mapping'],'deck_top':deck,'platform_top':low,
            'roof_top':plan['dimensions']['roof_top_m'],'body_radius':walk['body_radius'],
            'ramp':r,'seats':list(seats.values()),'barista_local_godot':barista,
            'dock_center_x':walk.get('dock_center_x',1.35),'dock_outer_z':walk.get('dock_outer_z',3.44),
            'collision_suffix':collision_suffix,'instances':[]}
    for c in manifest['components']: stage_component(candidate,version,c)
    for inst in runtime_instances:
        key=inst['asset_key']
        layout['instances'].append({'node':'%s_%03d'%(key,inst['instance_index']),
            'asset_key':key,'group':group_of(key),'basis':godot_basis(inst['rotation_quaternion_wxyz'],inst['scale']),
            'origin':list(godot(*inst['position_m']))})
    if removed_instances:
        layout['runtime_removed_instances']=removed_instances
    # When authoring, the previous collision scenes are placeholders until the
    # geometry author replaces them inside the candidate. Preserve v001 files.
    for label in ('coffehouse_actor_collision','coffehouse_hull_collision'):
        new=candidate/f'{COLLISION_DIR}/{label}{collision_suffix}.scn'
        if not new.exists(): shutil.copy2(candidate/f'{COLLISION_DIR}/{label}.scn',new)
    out_layout=candidate/COLLISION_DIR/'coffehouse_layout.json'
    out_layout.write_text(json.dumps(layout,ensure_ascii=False,indent=2)+'\n')
    ext=[('Script','src/world/sea_supply_zone.gd','zone'),('Script','src/world/blocker_set.gd','blocker'),
         ('Script','src/navigation/walk_area.gd','walk'),('Script','src/navigation/landing_point.gd','landing'),
         ('PackedScene','scenes/components/docking_area.tscn','dock_area'),
         ('PackedScene',f'{COLLISION_DIR}/coffehouse_actor_collision{collision_suffix}.scn','actor_collision'),
         ('PackedScene',f'{COLLISION_DIR}/coffehouse_hull_collision{collision_suffix}.scn','hull_collision')]
    ext += [('PackedScene',f'{PREFAB_DIR}/{k}.tscn',k) for k in keys]
    lines=['[gd_scene format=3]','']+[f'[ext_resource type="{kind}" path="res://{path}" id="{id}"]' for kind,path,id in ext]+['']
    lines += ['[node name="coffehouse" type="Node3D"]','script = ExtResource("zone")',
        'zone_id = "coffehouse"','zone_label = "海上咖啡屋"','asset_id = "SEA-SCENE-CFH"',
        'role = "landmark"','water_layer = "amphibious"','water_layer_role = "entity"',
        'metadata/asset_id = "SEA-SCENE-CFH"',f'metadata/asset_version = "{version}"',
        'metadata/building_class = "above_water"',f'metadata/source_version = "{version}"',
        'metadata/component_count = 50','metadata/instance_count = %d'%len(runtime_instances),
        'metadata/deck_top_local = '+fmt(deck),'metadata/deck_reachable_area_m2 = '+fmt(walk['deck_reachable_area_m2']),
        'metadata/deck_unreachable_area_m2 = '+fmt(walk['deck_unreachable_area_m2']),'']
    lines += ['[node name="Visual" type="Node3D" parent="."]','']
    for g in ('Structure','Furnishings','Plants','UnderwaterVisual'):
        lines.append(f'[node name="{g}" type="Node3D" parent="Visual"]')
        if g=='UnderwaterVisual': lines+=['metadata/visual_only = true','metadata/building_class = "underwater"','metadata/water_layer = "submerged"','metadata/water_layer_role = "part"']
        lines.append('')
    for entry in layout['instances']:
        key=entry['asset_key']; name=entry['node']; parent='Visual/'+entry['group']
        lines += [f'[node name="{name}" parent="{parent}" instance=ExtResource("{key}")]',
                  'transform = Transform3D(%s)'%', '.join(fmt(v) for v in entry['basis']+entry['origin']),'']
        if key=='bar_stool' and seats:
            index=int(name.rsplit('_',1)[1]); row=seats[index]
            assert all(abs(a-b)<1e-5 for a,b in zip(entry['basis'],[1,0,0,0,1,0,0,0,1]))
            for marker,k in (('Seat','seat_local'),('Stand','stand_local')):
                local=[a-b for a,b in zip(row[k],entry['origin'])]
                lines += [f'[node name="{marker}" type="Marker3D" parent="{parent}/{name}"]','position = '+vec3(local)]
                if marker=='Seat': lines.append('rotation = Vector3(0, 3.141592654, 0)')
                lines.append('')
    if barista:
        lines += ['[node name="BaristaStand" type="Marker3D" parent="."]','position = '+vec3(barista),'']
    lines += ['[node name="WalkAreas" type="Node3D" parent="."]','']
    for name,height,rects in (('deck',deck,deck_rects),('platform',low,platform_rects)):
        lines += [f'[node name="Walk_coffehouse_{name}" type="Node3D" parent="WalkAreas"]','script = ExtResource("walk")',
                  f'area_id = "coffehouse_{name}"','scene_collision = true','zone_id = "coffehouse"','local_surface_height = true',
                  'surface_y = '+fmt(height),'span_min = '+fmt(height-.30),'span_max = '+fmt(height+.30),
                  'body_radius = 0.0',f'rects = [{rects_text(rects)}]','']
    lines += ['[node name="Walk_coffehouse_ramp" type="Node3D" parent="WalkAreas"]','script = ExtResource("walk")',
              'area_id = "coffehouse_ramp"','scene_collision = true','zone_id = "coffehouse"','local_surface_height = true',
              'surface_y = '+fmt(low),'span_min = '+fmt(low-.05),'span_max = '+fmt(deck+.05),'body_radius = 0.0',
              f'surface_triangles = PackedVector3Array({ramp_triangles(r,deck,low)})','']
    center=layout['dock_center_x']; outer=layout['dock_outer_z']
    # Park the unchanged player boat parallel to the outer dock edge, 1.9m
    # outboard (its half beam is 1.57m). The berth stands on the low dock.
    stand_z=outer-.52
    assert any(a<=center<=a+w and b<=stand_z<=b+d for a,b,w,d in platform_rects), 'Dock stand outside supported centre domain'
    p='WalkAreas/Walk_coffehouse_platform/Landing_main'
    lines += ['[node name="Landing_main" type="Marker3D" parent="WalkAreas/Walk_coffehouse_platform"]',
              'position = '+vec3((center,low,stand_z)),'script = ExtResource("landing")','landing_label = "海上咖啡屋"',
              'metadata/check_park_clearance = true','metadata/require_standing_on_dock = true','',
              f'[node name="BoatPark" type="Marker3D" parent="{p}"]','position = '+vec3((0,-low,outer+1.9-stand_z)),
              'rotation = Vector3(0, 1.570796327, 0)','',
              f'[node name="DockEdge" type="Marker3D" parent="{p}"]','position = '+vec3((0,0,outer-stand_z)),'',
              f'[node name="DockingArea" parent="{p}/DockEdge" instance=ExtResource("dock_area")]','position = '+vec3((0,-low,.9)),
              'rotation = Vector3(0, 1.570796327, 0)','',
              '[node name="ActorCollision" parent="." instance=ExtResource("actor_collision")]','',
              '[node name="HullContact" parent="." instance=ExtResource("hull_collision")]','',
              '[node name="Blockers" type="Node3D" parent="."]','script = ExtResource("blocker")',
              'target_path = NodePath("../Visual/Structure")','cell = 0.2','']
    if version!='v001':
        lines += ['[node name="SternEquipmentBlockers" type="Node3D" parent="."]','script = ExtResource("blocker")',
                  'target_path = NodePath("../Visual/Furnishings/water_purifier_047")','cell = 0.2','']
    out=candidate/'scenes/facilities/coffehouse.tscn'
    out.write_text('\n'.join(lines)+'\n')
    print('Candidate:',out,'\nLayout:',out_layout)
    print(f'{len(runtime_instances)} components placed of {len(instances)} source instances (runtime removed: {removed_instances}); {len(deck_rects)} deck rectangles, {walk["deck_reachable_area_m2"]:.3f} m² reachable; {len(seats)} seats; dock ({center:.2f}, {low:.2f}, {stand_z:.2f})')


if __name__=='__main__': main()
