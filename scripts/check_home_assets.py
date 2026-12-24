"""Project the home asset view from routed ledgers. Never write hashes or master rows."""
import argparse
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VIEW = ROOT / 'docs/generated/home_assets.md'


def read(path):
    return json.loads((ROOT / path).read_text(encoding='utf-8'))


def require(ok, message):
    if not ok:
        raise ValueError(message)


def project():
    index = read('assets/registry/ledger_index.json')
    assets = {}
    for domain, route in index['domains'].items():
        for row in read(route['ledger'])[route['asset_key']]:
            aid = row['asset_id']
            require(aid not in assets and row['domain'] == domain, aid)
            assets[aid] = row

    inventory = read(index['runtime_inventory'])['resources']
    runtime = {r['path']: r for r in inventory}
    require(len(runtime) == len(inventory), 'Duplicate runtime path')
    home = {p.relative_to(ROOT).as_posix() for p in (ROOT / 'assets/registry/manifests/home').glob('*.json')}
    require(home == {a['manifest'] for a in assets.values() if a['manifest'].startswith('assets/registry/manifests/home/')},
            'Home manifests and primary records disagree')
    kits = []
    for book in ('building_kit', 'building_kit_5m', 'cottage_kit'):
        for part in read('godot/assets/data/' + book + '.json')['modules']:
            aid = part['asset_id']
            require(assets[aid]['prefab'] == part['prefab'].replace('res://', 'godot/'), aid + ' kit prefab')
            kits.append(aid)
    crops = []
    for crop in read('godot/assets/data/crops.json')['crops']:
        aid = 'SEA-CROP-' + crop['id'].upper().replace('_', '-')
        require(assets[aid]['prefab'] == crop['model'].replace('res://', 'godot/'), aid + ' crop prefab')
        crops.append(aid)
    groups = {
        '木屋、打捞台与种植地格': ['SEA-REF-FACILITY-SOLAR-CABIN', 'SEA-SCENE-SBR-ASSEMBLY',
            'SEA-REF-FACILITY-SALVAGE-STATION', 'SEA-FARM-SOIL-CELL', 'SEA-FARM-CULTIVATION-DECK'],
        '作物与花': crops,
        '拼接建造与旧档构件': kits,
        '潮汐小筑的门窗与茅顶': [k for k in assets if k.startswith('SEA-SCENE-COAST-')],
        '渔场': [k for k in assets if k.startswith('SEA-FISHERY-')],
        '楼体与修缮组件': [k for k, a in assets.items() if k.startswith('SEA-SCENE-ORF7-') and a['manifest'] not in home],
        '复用的鸟屋与楼顶环境鸟群': ['SEA-SCENE-ORF2-COOP', 'SEA-DECO-RANCH-GULLS'],
    }
    for title, domain in [('家园生长与节庆表现', 'scenes'), ('角色与海虫', 'characters'), ('家书、插画和经营', 'ui')]:
        groups[title] = [k for k, a in assets.items() if a['manifest'] in home and a['domain'] == domain]
    selected = [k for group in groups.values() for k in group]
    require(len(selected) == len(set(selected)), 'Duplicate home asset')
    lines = ['# 家园资产逐件索引', '',
             '[家园设计](../systems/ranch.md) · [资产规范与范围](../../assets/registry/HOME.md) · [路由](../../assets/registry/ledger_index.json)', '',
             f'由 `python3 scripts/check_home_assets.py --sync` 生成，共 {len(selected)} 条主记录。请在域账本维护。编号链接到来源清单，运行列优先打开场景。授权沿用主记录原文，接入状态不代表授权完成。']
    paths = set()
    for title, ids in groups.items():
        require(ids, title + ' empty')
        lines += ['', f'## {title}（{len(ids)}）', '', '| 名称 | AssetID | 源 | 运行 | 接入阶段 | 授权 |', '|---|---|---|---|---|---|']
        for aid in ids:
            a = assets[aid]
            require(all(a.get(k) for k in ('category', 'category_label', 'stage', 'license')), aid + ' incomplete')
            m = read(a['manifest'])
            require(m['asset_ledger'] == index['domains'][a['domain']]['ledger'] + '#' + aid, aid + ' backlink')
            require(hashlib.sha256((ROOT / a['source']).read_bytes()).hexdigest() == a['source_sha256'], aid + ' source')
            if a['manifest'] in home:
                require(all(m.get(k) == v for k, v in a.items()), aid + ' manifest differs')
                for dep in m['dependencies']:
                    require((ROOT / dep).is_file(), aid + ' missing ' + dep)
                for other in a.get('uses_asset_ids', []):
                    require(other in assets, aid + ' missing ' + other)
            if aid == 'SEA-SCENE-ORF2-COOP':
                require(m['runtime_status'] == a['stage'], aid + ' status')
                for key, digest in [('runtime_path', 'runtime_sha256'), ('prefab', 'prefab_sha256'), ('optimized', 'optimized_sha256')]:
                    require(hashlib.sha256((ROOT / a[key]).read_bytes()).hexdigest() == a[digest], aid + ' ' + key)
            entry = a.get('prefab') or a['runtime_path']
            for path in {entry, a.get('runtime_path'), *a.get('stage_models', [])} - {None}:
                row = runtime.get(path, {})
                require(aid in [row.get('asset_id'), *row.get('shared_asset_ids', [])], aid + ' missing binding ' + path)
                require(hashlib.sha256((ROOT / path).read_bytes()).hexdigest() == row['sha256'], aid + ' drift ' + path)
                paths.add(path)
            lines.append(f"| {a['name']} | [{aid}](../../{a['manifest']}) | [{a.get('version', '源')}](../../{a['source']}) | [打开](../../{entry}) | {a['stage']} | {a['license']} |")
    return '\n'.join(lines) + '\n', len(selected), len(paths)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--sync', action='store_true', help='only regenerate the home Markdown view')
    args = parser.parse_args()
    try:
        view, total, count = project()
        if args.sync:
            VIEW.write_text(view, encoding='utf-8')
        require(VIEW.read_text(encoding='utf-8') == view, 'Home view stale. Use --sync')
    except (KeyError, OSError, ValueError) as exc:
        parser.exit(1, 'FAIL: ' + str(exc) + '\n')
    print(f'PASS: {total} home assets, {count} distinct runtime paths')


if __name__ == '__main__':
    main()
