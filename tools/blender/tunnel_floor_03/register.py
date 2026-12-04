"""Register the verified Blender source set without accepting unrelated hash drift."""
import json
import sys

from plan import END, FPS, LEDGER, MAIN, NAME, PALETTE, ROOT, SOURCE, VERSION, WORK, asset_id, digest, write_json

sys.path.insert(0, str(ROOT/'tools'))
from apply_water_layer import building_views, classify, classify_building

REGISTRY = ROOT/'assets/registry'
NOTE = 'docs/development/2026-11-27_tunnel_floor_03.md'
STATUS = 'source_verified_exported'
RUNTIME = 'pending_godot_import'
ASSEMBLY_MANIFEST = SOURCE/'asset_manifest.json'


def read(path):
    return json.loads(path.read_bytes())


def relative(path):
    return path.relative_to(ROOT).as_posix()


def append_json_rows(path, key, rows):
    # Preserve the existing serialized records, including local edits.
    original = path.read_bytes()
    suffix = original.rfind(b']')
    assert json.loads(original)[key] and suffix > original.index(b'"'+key.encode()+b'"')
    cursor = suffix
    while original[cursor-1:cursor] in (b' ', b'\n', b'\r', b'\t'):
        cursor -= 1
    newline = b'\r\n' if b'\r\n' in original else b'\n'
    block = json.dumps(rows,ensure_ascii=False,indent=2).splitlines()[1:-1]
    block = newline.join(('  '+line).encode() for line in block)
    path.write_bytes(original[:cursor]+b','+newline+block+original[cursor:])


def main():
    report_path = WORK/'blender_validation.json'
    report = read(report_path if report_path.exists() else WORK/'exchange/exchange_manifest.json')
    assert report['passed'] and report['assembly_source_sha256'] == digest(MAIN)
    plan = read(SOURCE/'component_plan.json')
    layout = read(SOURCE/'component_instances.json')
    aid = asset_id('assembly')
    clip = {'clip':'construction','frames':[1,END],'fps':FPS,'duration_seconds':(END-1)/FPS,
            'trigger':'Blender timeline','default_frame':END}
    assembly = {'asset_id':aid,'name':NAME,'key':'assembly','category':'building_assembly',
                'version':VERSION,'stage':STATUS,'source':relative(MAIN),'source_sha256':digest(MAIN),
                'asset_ledger':LEDGER+'#'+aid,'building_class':'above_water',
                'front_axis':'-Y','origin':'local_waterline_datum','waterline_z_m':0,
                'palette':relative(PALETTE),'reference_sources':plan['sources'],
                'reference_license':'user reference; commercial clearance pending',
                'component_count':report['components'],'instance_count':report['placements'],
                'evaluated_triangles_at_completion':report['evaluated_triangles_at_completion'],
                'component_plan':'component_plan.json','component_instances':'component_instances.json',
                'construction_animation':clip,'runtime_status':RUNTIME,'verification':NOTE,
                'berth':layout['dock_interface']}
    routes = read(REGISTRY/'ledger_index.json')['domains']
    collected_ids = [row['asset_id'] for route in routes.values()
                     for row in read(ROOT/route['ledger'])[route['asset_key']]]
    assert len(collected_ids)==len(set(collected_ids))
    assert not set(collected_ids)&{aid,*(row['asset_id'] for row in layout['components'])}
    entries = []
    for meta, path in [(assembly,ASSEMBLY_MANIFEST)]+[(read(ROOT/row['manifest']),ROOT/row['manifest'])
                                                    for row in layout['components']]:
        aid = meta['asset_id']
        assert classify_building(aid)==meta['building_class']
        assert digest(ROOT/meta['source'])==meta['source_sha256']
        layer, role = classify(aid)
        if path==ASSEMBLY_MANIFEST:
            category, label = 'building_assembly','建筑总成'
        elif meta['family']=='vegetation':
            category, label = 'flora','植物'
        elif meta['role'] in ('walk','solid','berth'):
            category, label = 'structure','建筑结构'
        else:
            category, label = 'furnishing','室内外陈设'
        row = {field:meta[field] for field in ('asset_id','name','source','source_sha256','building_class',
                                              'origin','front_axis')}
        row.update(domain='scenes',category=category,category_label=label,asset_key=meta['key'],
                   version=VERSION,stage=STATUS,manifest=relative(path),runtime_status=RUNTIME,
                   verification=NOTE,water_layer=layer,water_layer_role=role,
                   license='project-authored geometry; commercial reference clearance pending',
                   consumer_features=['SEA-ASSET','SEA-WORLD'])
        if path==ASSEMBLY_MANIFEST:
            row.update(component_count=report['components'],instance_count=report['placements'],
                       construction_animation=clip)
        else:
            row.update(reuse_scope='scene_local',triangles=meta['triangles'])
        entries.append(row)
    write_json(ASSEMBLY_MANIFEST,assembly)
    ledger = ROOT/LEDGER
    route = routes['scenes']
    original_rows = read(ledger)[route['asset_key']]
    update_views = building_views(original_rows+entries,LEDGER)
    append_json_rows(ledger, route['asset_key'], entries)
    view_path = ROOT/route['building_views']['above_water']
    # Preserve all old entries in the derived classification view.
    append_json_rows(view_path,'asset_ids',
                     [row['asset_id'] for row in entries if row['building_class']=='above_water'])
    for key, view in update_views.items():
        assert read(ROOT/route['building_views'][key]) == view
    source_index = REGISTRY/'current_source_index.json'
    fields = ('asset_id','source','source_sha256','manifest')
    raw = source_index.read_bytes()
    old_index = read(source_index)['sources']
    assert old_index[len(original_rows)-1]['asset_id']==original_rows[-1]['asset_id']
    old_asset = old_index[len(original_rows)-1]
    lines = json.dumps([{k:row[k] for k in fields} for row in entries],ensure_ascii=False,indent=2).splitlines()[1:-1]
    newline = b'\r\n' if b'\r\n' in raw else b'\n'
    pos = raw.index(old_asset['asset_id'].encode())
    pos = raw.index(b'\n    },',pos) if newline == b'\n' else raw.index(b'\r\n    },',pos)
    pos += len(newline)+5
    block = newline.join(('  '+line).encode() for line in lines)
    new_index = raw[:pos]+b','+newline+block+raw[pos:]
    rows = [{k:item[k] for k in fields} for route in routes.values()
            for item in read(ROOT/route['ledger'])[route['asset_key']]]
    assert json.loads(new_index)['sources']==rows
    source_index.write_bytes(new_index)
    print(f'Registered and checked {len(entries)} unique asset sources.')


if __name__=='__main__':
    main()
