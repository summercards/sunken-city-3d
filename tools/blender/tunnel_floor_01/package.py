import json
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree


sys.path.insert(0,str(Path(__file__).resolve().parent))
from plan import LEDGER, PALETTE, ROOT, SOURCE, WORK, digest, write_json

if '--' in sys.argv:
    version_args=sys.argv[sys.argv.index('--')+1:]
    if version_args in (['v002'],['v003'],['v004'],['v005'],['v006']):
        SOURCE=SOURCE.with_name(version_args[0])
        WORK=WORK.with_name(version_args[0])
VERSION=SOURCE.name
LAYOUT=json.loads((SOURCE/'component_instances.json').read_text())
MAIN=SOURCE/f'tunnel_floor_01_{VERSION}.blend'
PACKAGES=[row for row in LAYOUT['components'] if row.get('source_version', 'v001')==VERSION]
GAME_EXPORT=VERSION in ('v005','v006')
EXPORTS=LAYOUT['components'] if GAME_EXPORT else PACKAGES
OUT=WORK/'exchange'
DERIVED=OUT/'tunnel_floor_01_optimized.blend'
ROLES={'SEA_Matte','SEA_Metal','SEA_Gloss','SEA_Emission'}
COLLISION_PREFIXES={
    'viaduct': ('concrete_underdeck','walkway'),
    'quayside': ('paved_quay',), 'bridge': ('bridge_crossing','bridge_paving'),
    'dock': ('long_plank','mooring_bollard'), 'pier': ('pile','portal_cap'),
    'post': ('column',), 'guard': ('rail_upright','rail_cap'),
    'fence': ('rail_upright','rail_cap','rail_lattice'),
    'balcony': ('cantilever_slab','front_','return_'),
    'partition': ('panel','lintel','door_trim'),
    'tank': ('tank','brace'), 'roof_service': ('service_steel_body',),
    'west_deck': ('concrete',), 'west_roof': ('concrete','coping'),
    'west_terrace': ('concrete_terrace','deck_strip'),
    'bank_foundation': ('foundation_core','waterline_course'), 'rail_foundation': ('foundation_core',),
    'street_deck': ('walking_slab',), 'rail_crossing': ('crossing_deck','crossing_plank'),
    'ground_road': ('paved_ground',), 'ground_square': ('paved_ground',), 'street_lamp': ('plinth','pole'),
}


def collision_meshes(row, coll):
    key,role=row['key'],row['role']
    if role in ('visual','object'):
        return []
    prefixes=COLLISION_PREFIXES.get(key)
    if key in ('west_plinth','west_shop','west_upper'):
        return [o.name for o in coll.objects if any(s in o.name for s in ('_jamb_', '_last_jamb',
                    '_header_', '_spandrel_', '_window_', '_entry_', '.column_', '.concrete_', '.quay_beam'))
                and not o.name.endswith('_leaf')]
    if prefixes is None:
        if key.startswith(('deck','roof_')):
            prefixes=('concrete','coping')
        elif key.startswith(('wall_','rear_wall')):
            prefixes=('jamb_masonry','spandrel','header_masonry','last_jamb','window_','door_')
        elif key.startswith('arch'):
            prefixes=('masonry','arch_','voussoir')
        elif key.startswith('stair'):
            prefixes=('tread','half_landing','bannister')
    return [obj.name for obj in coll.objects if obj.name.split('.',1)[1].startswith(prefixes)]


def isolate(scene, collections):
    bpy.context.window.scene=scene
    for old in list(bpy.data.scenes):
        if old != scene:
            bpy.data.scenes.remove(old)
    for coll in collections:
        scene.collection.children.link(coll)
    bpy.context.view_layer.update()


def audit_collection(coll):
    assert len(coll.objects)>0 and coll.instance_offset.length<1e-6,coll.name
    assert len(bpy.data.collections)==1 and len(bpy.data.objects)==len(coll.objects),coll.name
    verts=[v.co for o in coll.objects for v in o.data.vertices]
    for i in range(3):
        low,high=min(v[i] for v in verts),max(v[i] for v in verts)
        assert abs(low if i==2 else low+high)<1e-4, (coll.name,low,high)
    faces=0
    for obj in coll.objects:
        assert obj.type=='MESH' and obj.parent is None and obj.matrix_basis==Matrix.Identity(4),obj.name
        mesh=obj.data
        uv=mesh.uv_layers.active
        assert uv.name=='PaletteUV' and uv.active_render,obj.name
        assert set(item.name for item in mesh.materials)<=ROLES,obj.name
        for mod in obj.modifiers:
            if mod.type=='BEVEL':
                assert mod.segments==3 and mod.width>0,obj.name
        for polygon in mesh.polygons:
            points=[uv.data[i].uv for i in polygon.loop_indices]
            a,b=(int(p*8) for p in points[0])
            assert polygon.area>1e-9, (obj.name,polygon.index)
            assert all(a+.125<=u*8<=a+.875 and b+.125<=v*8<=b+.875 for u,v in points),obj.name
            area=sum(p.x*q.y-p.y*q.x for p,q in zip(points,points[1:]+points[:1]))
            assert abs(area)>1e-7,obj.name
            faces+=1
    images=[image for image in bpy.data.images if image.source=='FILE']
    assert len(images)==1 and not images[0].packed_file,coll.name
    assert Path(bpy.path.abspath(images[0].filepath)).resolve()==PALETTE,images[0].filepath
    for mat in {mat for o in coll.objects for mat in o.data.materials}:
        texture=next(n for n in mat.node_tree.nodes if n.type=='TEX_IMAGE')
        assert texture.interpolation=='Closest' and texture.inputs['Vector'].links[0].from_node.uv_map=='PaletteUV'
    return faces


def assembly_audit():
    scene=bpy.context.scene
    assert scene.frame_end==205 and scene.render.fps==24
    by_name={row['name']:row for row in LAYOUT['instances']}
    actual={o.name:o for o in scene.objects if o.instance_type=='COLLECTION'}
    assert actual.keys()==by_name.keys()
    for frame in (1,41,82,123,165,205):
        scene.frame_set(frame)
        for name,row in by_name.items():
            obj=actual[name]
            assert obj.instance_collection['asset_id']==row['asset_id']
            assert abs(obj.location.x-row['location'][0])+abs(obj.location.y-row['location'][1])<1e-4
            assert abs(obj.rotation_euler.z-row['rotation_euler_deg'][2]*3.141592653589793/180)<1e-5
            assert obj.location.z>=row['location'][2]-1e-5
            if frame==1:
                assert obj.location.z-row['location'][2]>=4.19 and obj.scale.length<.005
            if frame>=row['frame_keys'][2]:
                assert abs(obj.location.z-row['location'][2])<1e-5 and (obj.scale-Vector(row['scale'])).length<1e-5
    section=next(s for s in bpy.data.scenes if s.name.startswith('02 '))
    assert sum(obj.instance_type=='COLLECTION' for obj in section.objects)==sum(row['section_visible'] for row in by_name.values())
    assert not any(obj.type=='LIGHT' for coll in bpy.data.collections if coll.get('asset_id') for obj in coll.objects)
    return len(actual)


def check_revision():
    baseline_version='v002' if VERSION=='v003' else 'v001'
    baseline_dir=SOURCE.with_name(baseline_version)
    baseline=json.loads((baseline_dir/'component_instances.json').read_text())
    revised={r['name']:r for r in LAYOUT['instances']}
    revision=LAYOUT['revision']
    assert digest(baseline_dir/f'tunnel_floor_01_{baseline_version}.blend')==revision['parent_sha256']
    if VERSION=='v002':
        assert all(revised[r['name']]==r for r in baseline['instances'] if r['key'] not in ('sign_roof','sign_cafe'))
        return {}
    translated=set(revision['translated_instances'])
    changed=translated|set(revision['apron_interfaces'])
    fixed=[r for r in baseline['instances'] if r['name'] not in changed]
    assert all(revised[r['name']]==r for r in fixed)
    assert set(revised)=={r['name'] for r in baseline['instances']}|{revision['new_landing']}
    assert all(revised[r['name']]['frame_keys']==r['frame_keys'] for r in baseline['instances'])
    scene=bpy.context.scene
    rightmost=max((scene.objects[name].matrix_world @ vertex.co).x for name in translated
                  for obj in scene.objects[name].instance_collection.objects for vertex in obj.data.vertices)
    west_rail=min((obj.matrix_world @ vertex.co).x for obj in next(
        o for o in scene.objects if o.name.startswith('106 |')).instance_collection.objects
        if 'rail_flange' in obj.name for vertex in obj.data.vertices)
    assert rightmost<west_rail-1.5,(rightmost,west_rail)
    support_solids=[]
    for row in LAYOUT['instances']:
        if row['key'] not in ('west_deck','quayside','bridge') or not 5.0<=row['location'][2]<=5.3:
            continue
        instance=scene.objects[row['name']]
        for mesh in instance.instance_collection.objects:
            if mesh.name.split('.',1)[1].startswith(('concrete_','paved_quay','bridge_crossing')):
                transform=instance.matrix_world @ mesh.matrix_basis
                support_solids.append(BVHTree.FromPolygons([transform @ v.co for v in mesh.data.vertices],
                                                           [p.vertices[:] for p in mesh.data.polygons]))
    points=[(-6.54,-8.82),(-6.54,-9.15),(-6.54,-9.29),(-6.54,-9.45),(-6.54,-10.0)]
    levels=[]
    for x,y in points:
        hits=[at.z for solid in support_solids
              if (at:=solid.ray_cast(Vector((x,y,5.63)),Vector((0,0,-1)),.36)[0]) is not None]
        assert hits and 5.29<=max(hits)<=5.60,(x,y,hits)
        levels.append(round(max(hits),3))
    return {'fixed_instances':len(fixed),'translated_wing_instances':len(translated),
            'apron_interfaces':len(changed-translated),'clearance_to_nearest_rail_flange_m':round(west_rail-rightmost,3),
            'threshold_support_sample_levels_m':levels}


def audit_flood():
    scene=bpy.context.scene
    old_dir=SOURCE.with_name('v003')
    assert digest(old_dir/'tunnel_floor_01_v003.blend')==LAYOUT['revision']['parent_sha256']
    baseline=json.loads((old_dir/'component_instances.json').read_text())
    old={row['name']:row for row in baseline['instances']}
    actual={row['name']:row for row in LAYOUT['instances']}
    revision=LAYOUT['revision']
    assert set(actual)==(set(old)-set(revision['removed_instances']))|set(revision['added_instances'])
    assert all(row==actual[name] for name,row in old.items()
               if name not in set(revision['removed_instances'])|set(revision['adjusted_instances']))
    assert all(actual[name]['frame_keys']==old[name]['frame_keys'] for name in set(old)&set(actual))
    water=LAYOUT['waterline_z_m']
    street=LAYOUT['dock_interface']['landing_deck_z_m']
    assert abs(street-water-.30)<1e-5
    dock=scene.objects[LAYOUT['dock_interface']['owner']]
    for name,local in LAYOUT['dock_interface']['local_markers'].items():
        marker=scene.objects[name]
        assert marker.parent==dock and (marker.location-Vector(local)).length<1e-5
        assert (marker.matrix_world.translation-Vector(LAYOUT['markers'][name])).length<1e-5
    assert not any(row['key']=='stair_outer' for row in actual.values())
    assert len([row for row in actual.values() if row['key']=='rail_foundation'])==len(
        [row for row in actual.values() if row['key']=='viaduct'])

    support=[]
    rail_top=[]
    ties_top=[]
    floor_parts={'street_deck':('walking_slab',),'dock':('long_plank',),
                 'rail_crossing':('crossing_deck','crossing_plank'),'viaduct':('walkway_',)}
    for row in actual.values():
        if row['key'] not in floor_parts:
            continue
        instance=scene.objects[row['name']]
        for obj in instance.instance_collection.objects:
            name=obj.name.split('.',1)[1]
            points=[instance.matrix_world@obj.matrix_basis@v.co for v in obj.data.vertices]
            if name.startswith(floor_parts[row['key']]):
                support.append(BVHTree.FromPolygons(points,[p.vertices[:] for p in obj.data.polygons]))
            if row['key']=='viaduct':
                if name.startswith('rail_head'):
                    rail_top.append(max(v.z for v in points))
                if name.startswith('rail_tie'):
                    ties_top.append(max(v.z for v in points))
    assert water>max(ties_top) and max(rail_top)>water and max(rail_top)-water<.05
    route=[(8,-16.24),(8,-15.4),(8,-14.68),(8,-13.54),(8,-13.27),(8,-12.28),
           (6.2,-12.28),(4.25,-12.28),(2.55,-12.28),(1.77,-12.28),(.85,-12.28),(0,-12.28),
           (-.85,-12.28),(-1.77,-12.28),(-2.55,-12.28),(-3.24,-12.28),(-4.2,-12.28),
           (-4.2,-10.8),(-4.2,-9.6),(-4.2,-8.3),(-6.54,-8.82),(-6.54,-9.38),(4.60,-3.60)]
    levels=[]
    for x,y in route:
        hits=[p.z for solid in support if (p:=solid.ray_cast(Vector((x,y,street+.10)),Vector((0,0,-1)),.20)[0]) is not None]
        assert hits and street-.01<=max(hits)<=street+.04,(x,y,hits)
        levels.append(round(max(hits),3))
    water_object=next(o for o in scene.objects if o.get('preview_only'))
    assert water_object.instance_type=='NONE' and all(abs(v.co.z-water)<1e-5 for v in water_object.data.vertices)
    assert all(water_object.name not in bpy.data.collections[row['collection']].objects for row in LAYOUT['components'])
    return {'dry_route_samples':len(route),'support_levels_m':[min(levels),max(levels)],
            'deck_freeboard_m':.30,'waterline_m':water,'rail_head_top_m':round(max(rail_top),3),
            'sleeper_top_m':round(max(ties_top),3),'boat_markers_parented':3}


def bake(obj,depsgraph):
    mesh=bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph),preserve_all_data_layers=True,depsgraph=depsgraph)
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.dissolve_degenerate(bm,dist=.000001,edges=list(bm.edges))
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    obj.modifiers.clear()
    obj.data=mesh
    mesh.calc_loop_triangles()
    return len(mesh.loop_triangles)


def merge_by_role(coll):
    groups={}
    for obj in coll.objects:
        groups.setdefault(obj.data.materials[0].name,[]).append(obj)
    for role, objects in groups.items():
        bpy.ops.object.select_all(action='DESELECT')
        for obj in objects:
            obj.select_set(True)
        active=objects[0]
        bpy.context.view_layer.objects.active=active
        if len(objects)>1:
            bpy.ops.object.join()
        active.name=role+' | '+coll.name.split(' | ')[1]


def solids_for(row,coll):
    names=collision_meshes(row,coll)
    result=[]
    for name in names:
        obj=coll.objects[name]
        part=name.split('.',1)[1]
        if part.startswith(('window_','door_')) and ('glass' not in part and 'jamb' not in part and 'shutter' not in part):
            continue
        if 'open_glass' in part or 'leaf' in part or 'bannister_post' in part:
            continue
        low=[min(v.co[i] for v in obj.data.vertices) for i in range(3)]
        high=[max(v.co[i] for v in obj.data.vertices) for i in range(3)]
        result.append({'part':part,'low':low,'high':high})
    return result


def run():
    bpy.context.preferences.filepaths.save_version=0
    OUT.mkdir(parents=True,exist_ok=True)
    instances=assembly_audit()
    info={}
    revision_checks={}
    if VERSION!='v001':
        if VERSION=='v004':
            revision_checks=audit_flood()
        elif not GAME_EXPORT:
            revision_checks=check_revision()
        for row in LAYOUT['components']:
            if row not in PACKAGES:
                manifest=json.loads((ROOT/row['manifest']).read_text())
                assert manifest['source_sha256']==digest(ROOT/row['source'])
                info[row['key']]=manifest
    for row in PACKAGES:
        path=ROOT/row['source']
        coll=bpy.data.collections[row['collection']]
        scene=bpy.data.scenes.new('组件 | '+row['name'])
        isolate(scene,[coll])
        bpy.data.orphans_purge(do_recursive=True)
        scene.unit_settings.system='METRIC'
        for screen in bpy.data.screens:
            for area in screen.areas:
                if area.type=='VIEW_3D':
                    area.spaces.active.region_3d.view_location=(0,0,row['bounds_m'][2]/2)
                    area.spaces.active.region_3d.view_distance=max(row['bounds_m'])*1.75
        bpy.ops.wm.save_as_mainfile(filepath=str(path),compress=True,relative_remap=True)
        bpy.ops.wm.open_mainfile(filepath=str(path))
        bpy.context.preferences.filepaths.save_version=0
        coll=bpy.context.scene.collection.children[0]
        faces=audit_collection(coll)
        solids=collision_meshes(row,coll)
        if row['role'] not in ('visual','object'):
            assert solids,row['key']
        info[row['key']]={'source_sha256':digest(path),'source_faces':faces,
                          'collision_mesh_candidates':solids,'mesh_objects':len(coll.objects)}
        bpy.ops.wm.open_mainfile(filepath=str(MAIN))
        bpy.context.preferences.filepaths.save_version=0

    scene=bpy.data.scenes.new('独立交换组件')
    collections=[bpy.data.collections[row['collection']] for row in EXPORTS]
    isolate(scene,collections)
    depsgraph=bpy.context.evaluated_depsgraph_get()
    for row in EXPORTS:
        coll=bpy.data.collections[row['collection']]
        if GAME_EXPORT:
            info[row['key']]['local_solids']=solids_for(row,coll)
        count=sum(bake(obj,depsgraph) for obj in coll.objects)
        assert count<=row['triangle_budget'],(row['key'],count,row['triangle_budget'])
        info[row['key']]['triangles']=count
        if GAME_EXPORT:
            merge_by_role(coll)
            depsgraph=bpy.context.evaluated_depsgraph_get()
    for mat in bpy.data.materials:
        mat.use_nodes=False
    for image in list(bpy.data.images):
        bpy.data.images.remove(image,do_unlink=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(DERIVED),compress=True)
    bpy.ops.wm.open_mainfile(filepath=str(DERIVED))
    for row in EXPORTS:
        key=row['key']
        bpy.ops.object.select_all(action='DESELECT')
        for obj in bpy.data.collections[row['collection']].objects:
            obj.select_set(True)
        path=OUT/(key+'.glb')
        bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,
                                 export_yup=True,export_animations=False,export_cameras=False,
                                 export_lights=False,export_texcoords=True,export_apply=False)
        data=path.read_bytes()
        payload=json.loads(data[20:20+int.from_bytes(data[12:16],'little')])
        assert not payload.get('images') and not payload.get('textures'),key
        assert all('TEXCOORD_0' in primitive['attributes'] for mesh in payload['meshes']
                   for primitive in mesh['primitives']),key
        info[key]['glb_sha256']=digest(path)
        info[key]['glb_filename']=path.name

    for row in PACKAGES:
        manifest={**row,**info[row['key']],'version':VERSION,'stage':'source_verified_exported',
                  'runtime_status':'pending_godot_assembly','palette':str(PALETTE.relative_to(ROOT)),
                  'asset_ledger':LEDGER+'#'+row['asset_id']}
        write_json(ROOT/row['manifest'],manifest)
    triangles=sum(info[row['key']]['triangles'] for row in LAYOUT['instances'])
    report={'passed':True,'blender_version':bpy.app.version_string,'components':len(info),'packaged':len(PACKAGES),
            'placements':instances,'evaluated_triangles_at_completion':triangles,
            'source_faces_checked':sum(row['source_faces'] for row in info.values()),
            'optimized_sha256':digest(DERIVED),'assembly_source_sha256':digest(MAIN),
            'component_exports':{r['key']:info[r['key']] for r in EXPORTS},
            'animation_frames_audited':[1,41,82,123,165,205],
            'revision_checks':revision_checks,
            'runtime_status':'pending_godot_assembly'}
    write_json(OUT/'exchange_manifest.json',report)
    write_json(WORK/'blender_validation.json',report)
    print(f'Passed {len(PACKAGES)} blend reopen and GLB checks, {triangles} assembled triangles, {instances} placements')


run()
