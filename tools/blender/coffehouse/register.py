"""Register the verified coffehouse source; never change runtime hashes."""
import hashlib
import importlib.util
import json
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
VERSION = os.environ.get('SEA_CFH_VERSION', 'v002')
FOLDER = ROOT / 'art_source/scenes/coffehouse' / VERSION
WORK = Path(os.environ.get('SEA_WORK_ROOT') or ROOT.parent / 'sea-work') / ('coffehouse_' + VERSION)
AID = 'SEA-SCENE-CFH'
NAMES = ['条纹顶棚','顶棚立柱','承重背墙','L 形吧台','吧凳','磨豆机','咖啡豆罐','屋顶豆袋','卧室床铺','床头灯','登船踏台','船头长凳','船头护栏','舱门','舱体正面墙','卧室舱外壳','圆角舱窗','蛋糕台','咖啡豆袋','咖啡树','条纹抹布','甲板铺板','意式咖啡机','护舷浮球','咖啡豆旗','吊杯架','船壳','水下龙骨','船头提灯','救生圈','菜单黑板','网兜','吊灯','布幔','屋顶木架','盆栽','手冲壶','莓果木箱','屋顶种植箱','屋顶绳栏','屋顶板','绳梯','背墙货架','圆边桌','吸管杯','垂挂藤蔓','挂画','船尾排水管','净水设备','喷壶']


def read(path):
    return json.loads(path.read_text(encoding='utf-8'))


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def rel(path):
    return path.relative_to(ROOT).as_posix()


def write(path, data):
    text = json.dumps(data, ensure_ascii=False, indent=2) + '\n'
    if path.is_file() and b'\r\n' in path.read_bytes():
        text = text.replace('\n', '\r\n')
    if not path.is_file() or path.read_bytes() != text.encode('utf-8'):
        path.write_bytes(text.encode('utf-8'))


def replace_registry_rows(path, key, rows):
    raw = path.read_bytes().decode('utf-8')
    previous = json.loads(raw)
    old = previous[key]
    if old == rows:
        return
    prefix = 0
    while prefix < min(len(old), len(rows)) and old[prefix] == rows[prefix]:
        prefix += 1
    suffix = 0
    while suffix < min(len(old), len(rows)) - prefix and old[-1-suffix] == rows[-1-suffix]:
        suffix += 1
    assert old and len(rows) - suffix > prefix, 'This registration only inserts or replaces rows.'
    decoder = json.JSONDecoder()
    cursor = raw.index('[', raw.index(json.dumps(key))) + 1
    spans = []
    for expected in old:
        cursor += len(raw[cursor:]) - len(raw[cursor:].lstrip())
        value, end = decoder.raw_decode(raw, cursor)
        assert value == expected
        spans.append((cursor, end))
        cursor = end + 1
    nl = '\r\n' if '\r\n' in raw else '\n'

    def render(row):
        return json.dumps(row, ensure_ascii=False, indent=2).replace('\n', nl + '    ')

    # 同一批 AssetID 原位更新时，不重排或重新序列化夹在其间的主记录。
    if all(isinstance(a, dict) and 'asset_id' in a for a in old + rows) and (
            [a['asset_id'] for a in old] == [a['asset_id'] for a in rows]):
        updated = raw
        for (start, stop), previous_row, row in reversed(list(zip(spans, old, rows))):
            if previous_row != row:
                updated = updated[:start] + render(row) + updated[stop:]
        assert json.loads(updated) == {**previous, key: rows}
        path.write_bytes(updated.encode('utf-8'))
        return
    sep = ',' + nl + '    '
    payload = sep.join(render(a) for a in rows[prefix:len(rows)-suffix])
    if prefix == len(old):
        start = stop = spans[-1][1]
        payload = sep + payload
    elif len(old) - suffix == prefix:
        start = stop = spans[prefix][0]
        payload += sep
    else:
        start, stop = spans[prefix][0], spans[len(old)-suffix-1][1]
    updated = raw[:start] + payload + raw[stop:]
    assert json.loads(updated) == {**previous, key: rows}
    path.write_bytes(updated.encode('utf-8'))


def incremental_registration(plan, m, existing, route):
    from make_runtime_manifest import build_manifest

    runtime_path = FOLDER / 'export' / VERSION / 'runtime_export_manifest.json'
    runtime = read(runtime_path)
    assert runtime == build_manifest(), f'运行清单已过期，请先重新生成：{runtime_path}'
    base_version = plan['base_version']
    changed = plan['palette_revision']['component']
    assert (VERSION, base_version, changed) == ('v003', 'v002', 'hull_shell')
    assert runtime['layout_version'] == 'v002'
    hull_id = AID + '-HULL-SHELL'
    components = {c['asset_key']: c for c in m['components']}
    rows = {row['asset_key']: row for row in runtime['components']}
    hull = rows[changed]
    assert hull['asset_id'] == hull_id and hull['version'] == VERSION
    for key, row in rows.items():
        part = components[key]
        aid = row['asset_id']
        assert aid == part['asset_id'] and existing[aid]['suite'] == plan['suite'], aid
        assert row['version'] == part['package_version'] and row['component_blend'] == part['component_blend'], aid
        if key == changed:
            continue
        old = existing[aid]
        assert old['version'] == old['runtime_version'] == row['version'] == base_version, aid
        assert (old['source'], old['source_sha256']) == (row['component_blend']['path'], row['component_blend']['sha256']), aid
        assert (old['runtime_path'], old['runtime_sha256']) == (row['runtime_path'], row['glb_sha256']), aid
        assert (old['prefab'], old['prefab_sha256']) == (row['prefab'], row['prefab_sha256']), aid

    entries, manifests = {}, {}
    for aid, path, source, scene in (
        (AID, FOLDER / 'asset_manifest.json', m['source'], runtime['runtime_scene']),
        (hull_id, FOLDER / 'components/hull_shell.manifest.json', hull['component_blend'],
         {'path': hull['runtime_path'], 'sha256': hull['glb_sha256']}),
    ):
        old = existing[aid]
        assert old['suite'] == plan['suite'] and old['version'] in (base_version, VERSION), aid
        if old['version'] == VERSION:
            previous = old['previous_source']
        else:
            previous = {k: old[k] for k in ('version', 'source', 'source_sha256', 'manifest')}
        base_manifest_path = FOLDER.with_name(base_version) / path.relative_to(FOLDER)
        assert previous['version'] == base_version and previous['manifest'] == rel(base_manifest_path), aid
        assert digest(ROOT / previous['source']) == previous['source_sha256'], aid
        base_manifest = read(base_manifest_path)
        asset = {**old, 'previous_source': previous, 'version': VERSION, 'runtime_version': VERSION,
                 'source': source['path'], 'source_sha256': source['sha256'], 'manifest': rel(path),
                 'palette': m['palette']['path'], 'palette_sha256': m['palette']['sha256'],
                 'runtime_path': scene['path'], 'runtime_sha256': scene['sha256']}
        if aid == AID:
            asset.update(prefab=scene['path'], prefab_sha256=scene['sha256'],
                         optimization_manifest=rel(runtime_path), layout_version=runtime['layout_version'],
                         consumer_features=list(dict.fromkeys([*old['consumer_features'], 'SEA-AMBIENT'])))
        else:
            part = components[changed]
            asset.update(prefab=hull['prefab'], prefab_sha256=hull['prefab_sha256'],
                         material_roles=part['materials'], bounds=part['bounds'])
        entries[aid] = asset
        package = m if aid == AID else (read(path) if path.is_file() else {})
        manifest = {**base_manifest, **package, **asset, 'asset_ledger': route['ledger'] + '#' + aid,
                    'visual_acceptance': 'user_review_pending', 'saved_package_reopen': 'passed',
                    'source_verification': 'palette_uv_and_saved_source_reopen_passed'}
        if aid == AID:
            # 总成清单保留文件记录；主账和独立组件清单仍使用路径字符串。
            manifest.update(source=m['source'], palette=m['palette'])
        manifests[path] = manifest
    return entries, manifests


def publish(books, route_table, policy, manifests):
    route = route_table['scenes']
    key = route['asset_key']
    for file, content in manifests.items():
        write(file, content)
    replace_registry_rows(ROOT / route['ledger'], key, books['scenes'][key])
    projected = [{k:a[k] for k in ('asset_id','source','source_sha256','manifest')} for d,b in books.items() for a in b[route_table[d]['asset_key']]]
    replace_registry_rows(ROOT / 'assets/registry/current_source_index.json', 'sources', projected)
    for cls, view in policy.building_views(books['scenes'][key],route['ledger']).items():
        replace_registry_rows(ROOT / route['building_views'][cls], 'asset_ids', view['asset_ids'])


def main():
    plan = read(FOLDER / 'component_plan.json')
    path = FOLDER / 'asset_manifest.json'
    m = read(path)
    route_table = read(ROOT / 'assets/registry/ledger_index.json')['domains']
    route = route_table['scenes']
    books = {k: read(ROOT / r['ledger']) for k, r in route_table.items()}
    prior = [a for k, b in books.items() for a in b[route_table[k]['asset_key']]]
    assert len({a['asset_id'] for a in prior}) == len(prior)
    existing = {a['asset_id']: a for a in prior}
    spec = importlib.util.spec_from_file_location('scene_water', ROOT / 'tools/apply_water_layer.py')
    policy = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(policy)
    key = route['asset_key']
    if VERSION == 'v003':
        entries, manifests = incremental_registration(plan, m, {a['asset_id']: a for a in books['scenes'][key]}, route)
        books['scenes'][key] = [entries.get(a['asset_id'], a) for a in books['scenes'][key]]
        publish(books, route_table, policy, manifests)
        print(f'CFH: {len(entries)} source rows; inherited components and runtime files unchanged')
        return

    report = read(WORK / 'verification.json')
    palette_check = read(WORK / 'validate.json')
    assert report['passed'] and palette_check['passed'] and report['source']['sha256'] == m['source_sha256']
    for name in ('hero','front','right','back','top','bar','cabin','plan','dollhouse','roof'):
        assert (WORK / (name+'.png')).is_file()
    roles = sorted({mat for c in m['components'] for mat in c['materials']})
    assert len(NAMES) == len(m['components']) == 50
    labels = dict(zip(sorted(c['asset_key'] for c in m['components']), NAMES))
    # Runtime fields. Every hash is computed from the file on disk right now --
    # never typed in -- a stale manifest must not be able to claim a hash the
    # file no longer has. Both runtime_path and prefab point at the same shipped
    # wrapper scene, so both hashes are that file's hash.
    runtime_rel = 'godot/scenes/facilities/coffehouse.tscn'
    runtime_file = ROOT / runtime_rel
    assert runtime_file.is_file(), runtime_file
    runtime_sha = digest(runtime_file)
    opt_manifest_rel = rel(FOLDER / 'export' / VERSION / 'runtime_export_manifest.json')
    runtime_manifest = read(ROOT / opt_manifest_rel)
    assert runtime_manifest['runtime_scene']['sha256'] == runtime_sha
    assert f'metadata/asset_version = "{VERSION}"' in runtime_file.read_text(encoding='utf-8')
    runtime_components = {row['asset_key']: row for row in runtime_manifest['components']}
    assert len(runtime_components) == 50 and plan['version'] == m['version'] == VERSION
    entries = []
    manifests = {}
    for aid, name, category, saved, props, manifest_path in [
        (AID, plan['display_name'], 'building_assembly', m['source'], {'material_roles': roles, 'component_count': 50, 'instance_count': m['assembly']['static_instance_count']}, path),
        *((c['asset_id'], labels[c['asset_key']], ('structure' if c['asset_key'] in plan['components']['architecture'] else
                                                              'plant' if c['asset_key'] in plan['components']['plants'] else 'furnishing'), c['component_blend'], {'material_roles': c['materials'], 'bounds': c['bounds'], 'asset_key': c['asset_key']}, FOLDER / 'components' / (c['asset_key']+'.manifest.json')) for c in m['components']),
    ]:
        assert aid not in existing or existing[aid].get('suite') == plan['suite']
        assert digest(ROOT / saved['path']) == saved['sha256']
        layer, role = policy.classify(aid)
        asset = {'asset_id':aid, 'name':name, 'suite':plan['suite'], 'domain':'scenes', 'category':category, 'category_label':{'building_assembly':'建筑总成','structure':'建筑结构','furnishing':'固定设施','plant':'花草'}[category], 'scope':'scene_local', 'classification':{'category':'building','subcategory':category}, 'building_class':policy.classify_building(aid), 'water_layer':layer, 'water_layer_role':role, 'version':plan['version'], 'source':saved['path'], 'source_sha256':saved['sha256'], 'manifest':rel(manifest_path), 'palette':plan['palette'], 'palette_sha256':report['palette']['sha256'], 'front_axis':'-Y', 'origin':'bottom_center', 'runtime_path':None, 'prefab':None, 'license_status':'pending', 'consumer_features':['SEA-ASSET'], 'stage':'source_verified_runtime_pending', **props}
        if aid in existing and existing[aid].get('version') != VERSION:
            previous = existing[aid]
            asset['previous_source'] = {k: previous[k] for k in ('version', 'source', 'source_sha256', 'manifest')}
        elif aid in existing and 'previous_source' in existing[aid]:
            asset['previous_source'] = existing[aid]['previous_source']
        if aid == AID:
            interactive = VERSION == 'v002'
            asset.update(runtime_path=runtime_rel, prefab=runtime_rel,
                         runtime_sha256=runtime_sha, prefab_sha256=runtime_sha,
                         runtime_integration='integrated', runtime_version=VERSION,
                         optimization_manifest=opt_manifest_rel,
                         collision={'walkable_deck': True, 'water_blocker': 'hull_and_structure_geometry'},
                         interactive=interactive,
                         consumer_features=['SEA-ASSET', 'SEA-WORLD'] + (['SEA-MOVE', 'SEA-INTERACT', 'SEA-RESIDENT'] if interactive else []),
                         stage='source_runtime_verified_provenance_pending')
        elif VERSION == 'v002':
            row = runtime_components[props['asset_key']]
            assert row['asset_id'] == aid
            assert digest(ROOT / row['runtime_path']) == row['glb_sha256']
            assert digest(ROOT / row['prefab']) == row['prefab_sha256']
            asset.update(runtime_path=row['runtime_path'], prefab=row['prefab'],
                         runtime_sha256=row['glb_sha256'], prefab_sha256=row['prefab_sha256'],
                         runtime_version=VERSION, stage='source_runtime_verified_provenance_pending')
            if props['asset_key'] == 'bar_stool':
                asset.update(interactive=True, consumer_features=['SEA-ASSET', 'SEA-WORLD', 'SEA-MOVE', 'SEA-INTERACT'])
        # 总成为 above_water；水下龙骨为 underwater，屋顶植物不承担建筑空间职责故为 None。
        expected = 'above_water' if aid == AID else policy.classify_building(aid)
        assert asset['building_class'] == expected, (aid, asset['building_class'], expected)
        entries.append(asset)
        manifests[manifest_path] = {**(m if aid==AID else {}), **asset, 'asset_ledger':route['ledger']+'#'+aid, 'visual_acceptance':'user_review_pending', 'saved_package_reopen':'passed', 'source_verification':'palette_uv_and_saved_source_reopen_passed'}
        if aid==AID:
            # The detailed asset manifest uses rich file records; retain both.
            manifests[manifest_path]['source'] = m['source']
            manifests[manifest_path]['palette'] = report['palette']
    target_ids = {a['asset_id'] for a in entries}
    books['scenes'][key] = [a for a in books['scenes'][key] if a['asset_id'] not in target_ids] + entries
    publish(books, route_table, policy, manifests)
    print(f'CFH: {len(entries)} source rows; runtime unchanged')


if __name__ == '__main__':
    main()
