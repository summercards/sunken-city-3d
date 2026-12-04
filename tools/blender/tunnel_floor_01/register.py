import json
import sys

from plan import LEDGER, PALETTE, ROOT, SOURCE, WORK, asset_id, digest, write_json

if len(sys.argv)>1 and sys.argv[1] in ('v002','v003','v004','v006'):
    SOURCE=SOURCE.with_name(sys.argv[1])
    WORK=WORK.with_name(sys.argv[1])
VERSION=SOURCE.name

sys.path.insert(0,str(ROOT/'tools'))
from apply_water_layer import building_views, classify, classify_building


def read(path):
    return json.loads(path.read_text())


registry=ROOT/'assets/registry'
routes=read(registry/'ledger_index.json')['domains']
route=routes['scenes']
assert route['ledger']==LEDGER
book=read(ROOT/LEDGER)
rows=book[route['asset_key']]
layout=read(SOURCE/'component_instances.json')
plan=read(SOURCE/'component_plan.json')
report=read(WORK/'blender_validation.json')
source=SOURCE/f'tunnel_floor_01_{VERSION}.blend'
assert report['passed'] and report['assembly_source_sha256']==digest(source)
status='source_verified_exported'
pending='pending_godot_assembly'
runtime=None
if VERSION=='v006':
    proven=read(WORK/'runtime_layout.json')
    evidence=read(WORK.parent.parent/'verification'/sys.argv[2]/'report.json')
    assert evidence['asset_import']['exit_code']==0
    for name in ('town-tunnel','visual-town-tunnel','formal-facility-berths','water-layer'):
        assert evidence['results'][name]['passed']
    runtime=proven
    status=pending='runtime_integrated_verified'
suffix={'v001':'','v002':'_west_wing','v003':'_trackside','v004':'_flooded_street','v006':'_submerged_ground'}[VERSION]
verification='docs/development/2026-11-24_tunnel_floor_01'+suffix+'.md'
if runtime:
    verification='docs/development/2026-11-24_tunnel_floor_01_independent.md'
assembly={
    'asset_id':asset_id('assembly'),'name':plan['name'],'version':VERSION,'stage':status,
    'source':str(source.relative_to(ROOT)), 'source_sha256':digest(source),
    'asset_ledger':LEDGER+'#'+asset_id('assembly'),'building_class':plan['building_class'],
    'front_axis':'-Y','origin':'local_waterline_datum','waterline_z_m':0,
    'palette':str(PALETTE.relative_to(ROOT)), 'reference_sources':plan['sources'],
    'reference_license':'user_reference; commercial clearance pending',
    'component_count':report['components'],'instance_count':report['placements'],
    'evaluated_triangles_at_completion':report['evaluated_triangles_at_completion'],
    'component_plan':'component_plan.json','component_instances':'component_instances.json',
    'runtime_status':pending,'verification':verification,'optimized_sha256':report['optimized_sha256'],
    'construction_animation':{'clip':'construction','frames':[1,205],'fps':24,'duration_seconds':8.5,
                              'trigger':'Blender timeline','default_frame':205},
    'section_scene':'02 隧道楼层区01 · 室内剖面',
    'berth':{'owner':'dock','landing_deck_m':.30,'waterline_m':0,'approach_axis':'-Y',
             'docking_area_candidate_size_m':[6.7,3.2,1.2],'scope':'source interface'},
    'runtime_scope':{'town_placement':'pending', 'repairs':'unspecified', 'train_behavior':'static_display'},
}
if VERSION!='v001':
    assembly['revision']=layout['revision']
    assembly['reference_sources']=plan['sources']+[plan['retrofit_plan']['reference']]
    assembly['sign_art']=plan['retrofit_plan']['sign_art']
if VERSION in ('v003','v004','v006'):
    assembly['trackside_layout']=plan['trackside_layout']
if VERSION in ('v004','v006'):
    assembly['waterline_z_m']=layout['waterline_z_m']
    assembly['origin']='persistent_v001_origin'
    assembly['berth'].update(landing_deck_m=layout['dock_interface']['landing_deck_z_m'],
                             waterline_m=layout['waterline_z_m'],local_markers=layout['dock_interface']['local_markers'])
    assembly['flood_revision']=plan['flood_revision']
if runtime:
    assembly.update(ground_floor=layout['ground_floor'],prefab=runtime['assembly'])
    assembly['runtime_scope'].update(town_placement='planning_area',
                                     scene_binding='World/SeaStructures/tunnel_floor_01')
main_manifest=SOURCE/'asset_manifest.json'
write_json(main_manifest,assembly)

entries=[]
active_packages=[r for r in layout['components'] if r.get('source_version','v001')==VERSION]
if runtime:
    active_packages=layout['components']
for meta,path in [(assembly,main_manifest)]+[(read(ROOT/r['manifest']),ROOT/r['manifest']) for r in active_packages]:
    aid=meta['asset_id']
    assert classify_building(aid)==meta['building_class']
    assert digest(ROOT/meta['source'])==meta['source_sha256']
    layer,role=classify(aid)
    category='structure' if meta.get('role') in ('walk','solid','berth') else 'furnishing'
    if meta.get('family')=='vegetation':
        category='flora'
    if aid==assembly['asset_id']:
        category='building_assembly'
    entry={key:meta[key] for key in ('asset_id','name','source','source_sha256','building_class','front_axis','origin')}
    entry.update(asset_key=meta.get('key','assembly'),domain='scenes',category=category,version=VERSION,stage=status,
                 manifest=str(path.relative_to(ROOT)),water_layer=layer,water_layer_role=role,
                 runtime_status=pending,license='original_meshes; commercial reference clearance pending',
                 consumer_features=['SEA-ASSET','SEA-WORLD'],verification=verification)
    if category=='building_assembly':
        entry.update(component_count=report['components'],instance_count=report['placements'],
                     construction_animation=assembly['construction_animation'])
    else:
        entry.update(reuse_scope='scene_local',triangles=meta['triangles'])
    if runtime:
        if category=='building_assembly':
            entry['prefab']=runtime['assembly']
            entry['scene_binding']=assembly['runtime_scope']['scene_binding']
        else:
            component=runtime['components'][meta['key']]
            model=component['model']
            assert digest(ROOT/model)==report['component_exports'][meta['key']]['glb_sha256']
            entry.update(runtime_path=model, runtime_sha256=digest(ROOT/model), prefab=component['prefab'])
            entry['source_version']=meta['version']
    entries.append(entry)

incoming={row['asset_id']:row for row in entries}
assert len(incoming)==len(entries)==len(active_packages)+1
for domain,other in routes.items():
    if domain!='scenes':
        assert not set(incoming)&{row['asset_id'] for row in read(ROOT/other['ledger'])[other['asset_key']]}
book[route['asset_key']]=[incoming.pop(row['asset_id'],row) for row in rows]+list(incoming.values())

index_path=registry/'current_source_index.json'
index=read(index_path)
new_ids={entry['asset_id'] for entry in entries}
unchanged=[r for r in index['sources'] if r['asset_id'] not in new_ids]
old_scene_ids={r['asset_id'] for r in rows}-new_ids
cut=max(i+1 for i,r in enumerate(unchanged) if r['asset_id'] in old_scene_ids)
keys=('asset_id','source','source_sha256','manifest')
active={entry['asset_id']:{key:entry[key] for key in keys} for entry in entries}
existing_scenes={r['asset_id']:r for r in unchanged[:cut]}
existing_scenes.update(active)
index['sources']=[existing_scenes[r['asset_id']] for r in book[route['asset_key']]
                  if r['asset_id'] in existing_scenes]+unchanged[cut:]
write_json(ROOT/LEDGER,book)
for name,view in building_views(book[route['asset_key']],LEDGER).items():
    path=ROOT/route['building_views'][name]
    if read(path)!=view:
        write_json(path,view)
write_json(index_path,index)

if VERSION!='v004':
    inventory_path=registry/'runtime_resource_inventory.json'
    inventory=read(inventory_path)
    classifier=ROOT/'tools/apply_water_layer.py'
    row=next(r for r in inventory['resources'] if r['path']=='tools/apply_water_layer.py')
    row.update(sha256=digest(classifier),bytes=classifier.stat().st_size)
    if runtime:
        current={record['path']:record for record in inventory['resources']}
        verified_paths={runtime['assembly']:assembly['asset_id'],
                        'godot/scenes/main.tscn':None,'scripts/run_verification.py':None,
                        'godot/tests/test_town_tunnel.gd':None}
        model_ids={entry.get('runtime_path'):entry['asset_id'] for entry in entries}
        wrapper_ids={entry.get('prefab'):entry['asset_id'] for entry in entries}
        for item in runtime['components'].values():
            model=item['model']
            verified_paths.update({model:model_ids[model],model+'.import':model_ids[model]})
        for prefab in runtime['wrappers']:
            verified_paths[prefab]=wrapper_ids.get(prefab,assembly['asset_id'])
        for path,aid in verified_paths.items():
            file=ROOT/path
            if path not in current:
                current[path]={'path':path,'asset_id':aid,'owner':'SEA-ASSET'}
                inventory['resources'].append(current[path])
            current[path].update(sha256=digest(file),bytes=file.stat().st_size,
                                 status=status,runtime_verification=verification)
    write_json(inventory_path,inventory)
print(f'Registered {len(entries)} source assets with {pending} runtime status')
