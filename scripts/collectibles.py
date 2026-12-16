#!/usr/bin/env python3
"""收藏品制作入口。只读正式总表和资产账本；制作输出始终在工程外。"""

import argparse
from collections import defaultdict
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
CATALOG = 'godot/assets/data/collectibles.json'
ITEMS = 'godot/assets/data/items.json'
LEDGER = 'assets/registry/ledgers/items.json'
PALETTE = 'art_source/shared/palettes/sea_cozy_8x8_512.png'
IMPORT_SCRIPT = 'res://assets/models/items/keepsakes/v001/keepsake_palette_import.gd'
ACTION_HOST = 'godot/src/bootstrap/main.gd'
HOME_LAYOUT = 'godot/scenes/underwater/sunroom_region/keepsake_layout.tscn'
DIVE_ATLAS = 'docs/features/dive/atlas/v01/index.json'
HOME_POOL = 'dive_home_seabed'
CONDITION_LABELS = {'intact': '完好', 'worn': '老旧', 'broken': '破损', 'repaired': '已修复'}
CONDITION_PRICE = {'intact': 1.0, 'worn': 0.62, 'broken': 0.28, 'repaired': 1.0}
MODEL_MEDIA_ROOT = 'outputs/collectibles/model'
LOCATION_MEDIA_ROOT = 'outputs/collectibles/locations'
HOME_MIN_SPAN_M = 1.70
BOUNDS_TOLERANCE_M = 1e-6
TRIANGLE_BUDGET = 3200
BOUNDS_SWEEP_TOLERANCE_M = .001
ROLES = {'SEA_Matte', 'SEA_Metal', 'SEA_Gloss'}
# 首次把既有整件拆出可转球体时的迁移值：对象名取自 v001 源，球心由该网格顶点包围盒求得，
# 轴向取自生成脚本里球的 .32 rad 倾角。登记进 manifest 之后一律以 manifest 为准。
ROTOR_MIGRATIONS = {
    'globe': {'object': '海洋与大陆拼格', 'node': 'globe_Rotor_Matte',
              'center_m': [0.0121901, 0.228, 0.0],
              'axis_m': [math.sin(.32), math.cos(.32), 0.0]},
}
CONDITIONS = {'intact', 'worn', 'broken'}
SLUG = re.compile(r'[a-z][a-z0-9]*(?:_[a-z0-9]+)*')
VERSION = re.compile(r'v(?!000)[0-9]{3}')
ASSET_ID = re.compile(r'SEA-ITEM-[A-Z0-9]+(?:-[A-Z0-9]+)*')
SHA = re.compile(r'[0-9a-f]{64}')
TRACKED = {'source': 'source_sha256', 'runtime_path': 'runtime_sha256', 'prefab': 'prefab_sha256'}
SCHEMA = {'id', 'label', 'asset_id', 'model', 'family', 'brief', 'prefab', 'icon', 'color', 'sell',
          'mass', 'stack', 'capabilities', 'dive', 'electronic', 'repair'}
ROTOR_METADATA = ('metadata/rotor_node', 'metadata/rotor_center_m', 'metadata/rotor_axis')


class Error(Exception):
    pass


def require(ok, message):
    if not ok:
        raise Error(message)


def matches(pattern, value):
    return isinstance(value, str) and re.fullmatch(pattern, value) is not None


def text(value):
    return isinstance(value, str) and bool(value.strip())


def number(value):
    return type(value) in (int, float) and math.isfinite(value)


def integer(value, minimum=0):
    return type(value) is int and minimum <= value <= 2**31 - 1


def vector(value, positive=False):
    return (isinstance(value, list) and len(value) == 3
            and all(number(part) and (not positive or part > 0) for part in value))


def bounds_match(a, b):
    return (isinstance(a, list) and len(a) == 2 and all(vector(point) for point in a)
            and all(math.isclose(x, y, rel_tol=0, abs_tol=BOUNDS_TOLERANCE_M)
                    for left, right in zip(a, b) for x, y in zip(left, right)))


def model_size_m(bounds):
    return [hi - lo for lo, hi in zip(*bounds)]


def home_marker_ids():
    return {row['base_id'] for row in home_markers()}


def grid_label(x, z):
    column = math.floor((x + 150.0) / 50.0)
    row = math.floor((z + 150.0) / 50.0)
    return f'{chr(65 + column)}{row + 1}' if 0 <= column < 26 and row >= 0 else '格外'


def home_markers():
    layout = (ROOT / HOME_LAYOUT).read_text(encoding='utf-8')
    pattern = re.compile(
        r'^\[node name="(?P<marker>[^"]+)" type="Marker3D" parent="(?P<group>[^"]+)"\]\n'
        r'position = Vector3\((?P<x>[^,]+), (?P<y>[^,]+), (?P<z>[^)]+)\)\n'
        r'(?:rotation = Vector3\([^\n]+\)\n)?metadata/item_id = "(?P<item>keepsake_[a-z0-9_]+)"$', re.M)
    groups = {'StreetCorner': '东侧街角', 'Neighborhood': '生活街边', 'LowerPlaza': '低位小广场'}
    rows = []
    for match in pattern.finditer(layout):
        item_id = match.group('item')
        require(not item_id.endswith('_repaired'), '已修复件不能在海底自然生成')
        base_id = item_id.removesuffix('_worn').removesuffix('_broken')
        x, y, z = (float(match.group(axis)) for axis in ('x', 'y', 'z'))
        condition = 'intact' if item_id == base_id else ('worn' if item_id.endswith('_worn') else 'broken')
        rows.append({'base_id': base_id, 'item_id': item_id, 'condition': condition,
                     'marker': match.group('marker'), 'group': match.group('group'),
                     'group_label': groups.get(match.group('group'), match.group('group')),
                     'position_m': [x, y, z], 'grid': grid_label(x, z),
                     'map_id': HOME_POOL, 'map_label': '家园海底'})
    require(len(rows) == 20, f'家园收藏品固定点位应为20件，实际 {len(rows)}')
    return rows


def atlas_maps():
    data = read_object(ROOT / DIVE_ATLAS)
    return {str(row['id']): row for row in data.get('maps', [])}


def file_uri(path):
    return path.resolve().as_uri() if path.is_file() else None


def collectible_media(row):
    model_path = work_root() / MODEL_MEDIA_ROOT / f"{row['id']}.png"
    fixed = [marker for marker in home_markers() if marker['base_id'] == row['id']]
    group_images = {
        'StreetCorner': 'home-seabed-keepsakes-street-corner.png',
        'Neighborhood': 'home-seabed-keepsakes-neighborhood.png',
        'LowerPlaza': 'home-seabed-keepsakes-lower-plaza.png',
    }
    location_images = []
    for marker in fixed:
        path = work_root() / LOCATION_MEDIA_ROOT / group_images.get(marker['group'], '')
        if path.is_file() and file_uri(path) not in location_images:
            location_images.append(file_uri(path))
    atlas = atlas_maps()
    weights = row.get('dive', {}).get('weights', {})
    natural = []
    for map_id, weight in weights.items():
        if not isinstance(weight, int) or weight <= 0:
            continue
        source_id = map_id.removeprefix('dive_')
        map_row = atlas.get(source_id, {})
        atlas_path = ROOT / 'docs/features/dive/atlas/v01' / f'{source_id}.jpg'
        natural.append({'map_id': map_id, 'map_label': map_row.get('label', map_id),
                        'weight': weight, 'scope': map_row.get('scope', 'catalog_only'),
                        'source_label': map_row.get('source_label', ''),
                        'atlas_image': file_uri(atlas_path)})
    return {'model_image': file_uri(model_path), 'fixed': fixed,
            'location_images': location_images, 'natural': natural}


def collectible_prices(row):
    return [{'condition': key, 'label': CONDITION_LABELS[key],
             'id': row['id'] if key == 'intact' else f"{row['id']}_{key}",
             'price': max(1, math.floor(float(row['sell']) * factor + 0.5))}
            for key, factor in CONDITION_PRICE.items()]


def item_dimensions(row, bounds, home_markers):
    size = model_size_m(bounds)
    dive = row.get('dive', {})
    require(isinstance(dive, dict) and isinstance(dive.get('weights', {}), dict), 'dive 或其权重配置无效')
    home_weight = dive.get('weights', {}).get(HOME_POOL)
    home_size = None
    if row['id'] in home_markers or integer(home_weight, 1):
        span = dive.get('home_span_m', HOME_MIN_SPAN_M)
        require(number(span) and span > 0, 'dive.home_span_m 必须是正的有限数值')
        # 与 DiveKeepsakes._make_find 一致；只改变家园展示实例，不改变资产。
        factor = max(HOME_MIN_SPAN_M, span) / max(size)
        home_size = [edge * factor for edge in size]
    return {'model_size_m': size, 'home_size_m': home_size}


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, f'JSON 键重复：{key}')
        result[key] = value
    return result


def read_object(path):
    try:
        value = json.loads(path.read_text(encoding='utf-8'), object_pairs_hook=unique_object)
        require(isinstance(value, dict), '顶层必须是对象')
        return value
    except (OSError, ValueError, Error) as exc:
        raise Error(f'{path}: {exc}') from exc


def objects(doc, field):
    values = doc.get(field)
    require(isinstance(values, list) and all(isinstance(row, dict) for row in values),
            f'{field} 必须是对象数组')
    return values


def write_object(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2, allow_nan=False) + '\n', encoding='utf-8')


def digest(path):
    result = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            result.update(block)
    return result.hexdigest()


def contained(parent, value):
    require(text(value), '缺少文件路径')
    relative = Path(value)
    require(not relative.is_absolute() and relative.as_posix() == value and '..' not in relative.parts,
            f'必须使用规范相对路径：{value}')
    path = parent / relative
    require(path.resolve() == path, f'路径不能经过符号链接：{path}')
    return path


def paths(model, version):
    require(matches(SLUG, model), f'无效 model：{model!r}')
    require(matches(VERSION, version), f'无效版本：{version!r}（使用 v001–v999）')
    base = f'art_source/items/seabed_keepsakes/{version}/{model}'
    return {'source': base + '.blend', 'manifest': base + '.manifest.json',
            'runtime_path': f'godot/assets/models/items/keepsakes/{version}/{model}.glb',
            'prefab': f'godot/scenes/components/items/keepsakes/{version}/{model}.tscn'}


def res(path):
    return 'res://' + path.removeprefix('godot/')


def asset_id(model):
    return 'SEA-ITEM-KEEPSAKE-' + model.replace('_', '-').upper()


def variants(base):
    return base, base + '_worn', base + '_broken', base + '_repaired'


def load_tables():
    catalog = read_object(ROOT / CATALOG)
    require(type(catalog.get('version')) is int and catalog['version'] == 1, '收藏品总表 version 必须为 1')
    return objects(catalog, 'collectibles'), objects(read_object(ROOT / LEDGER), 'assets')


def keys(row):
    return (row.get('id'), row.get('model'), row.get('asset_id'))


def index_rows(rows):
    index = defaultdict(set)
    for i, row in enumerate(rows):
        for key in keys(row):
            if text(key):
                index[key.casefold()].add(i)
    return index


def lookup(rows, item):
    indices = index_rows(rows).get(item.casefold(), set())
    require(len(indices) <= 1, f'查询键有冲突：{item}')
    return rows[next(iter(indices))] if indices else None


def ordinary_ids():
    return [row['id'] for row in objects(read_object(ROOT / ITEMS), 'items') if text(row.get('id'))]


def registered_actions():
    text = (ROOT / ACTION_HOST).read_text(encoding='utf-8')
    return set(re.findall(r'^\s*keepsakes\.register_use_action\("([a-z][a-z0-9_]*)",\s*_\w+\)', text, re.M))


def action_errors(caps, registered=None):
    if not isinstance(caps, dict):
        return ['capabilities 必须是对象']
    errors = [f'未知能力：{key}' for key in sorted(caps.keys() - {'place_room', 'supports_place', 'mount', 'throw', 'room_use', 'held_use'})]
    for flag in ('place_room', 'supports_place', 'throw'):
        if flag in caps and type(caps[flag]) is not bool:
            errors.append(f'capabilities.{flag} 必须是布尔值')
    if caps.get('supports_place') is True and caps.get('place_room') is not True:
        errors.append('supports_place 依赖 place_room=true')
    if 'mount' in caps and caps['mount'] != 'right_hand':
        errors.append('capabilities.mount 只接受 right_hand（不挂载时省略）')
    if (caps.get('throw') is True or 'held_use' in caps) and caps.get('mount') != 'right_hand':
        errors.append('throw / held_use 依赖 mount=right_hand')
    if 'room_use' in caps and caps.get('place_room') is not True:
        errors.append('room_use 依赖 place_room=true')
    for field in ('room_use', 'held_use'):
        if field not in caps:
            continue
        action = caps[field]
        if not isinstance(action, dict) or set(action) != {'id', 'label', 'conditions'}:
            errors.append(f'{field} 必须声明 id、label、conditions')
            continue
        if not matches(SLUG, action['id']) or not text(action['label']):
            errors.append(f'{field} 的 id 或 label 无效')
        elif registered is not None and action['id'] not in registered:
            errors.append(f'{field}：未登记可执行动作 {action["id"]}；先在 Main 装配处理器')
        conditions = action['conditions']
        if (not isinstance(conditions, list) or not conditions
                or any(not isinstance(value, str) or value not in CONDITIONS for value in conditions)
                or len(set(conditions)) != len(conditions)):
            errors.append(f'{field}.conditions 应为不重复的 intact/worn/broken 子集')
        if action['id'] == 'read_clock' and isinstance(conditions, list) and 'broken' in conditions:
            errors.append('read_clock 不支持 broken')
    return errors


def repair_errors(recipe):
    if not isinstance(recipe, dict) or set(recipe) != {'worn', 'broken', 'inspect', 'reply'}:
        return ['repair 必须声明 worn、broken、inspect、reply']
    materials = {item['id'] for item in objects(read_object(ROOT / ITEMS), 'items')
                 if item.get('category') == 'material'}
    errors = [f'repair.{key} 必须是非空文本' for key in ('inspect', 'reply') if not text(recipe[key])]
    for grade in ('worn', 'broken'):
        cost = recipe[grade]
        if not isinstance(cost, dict) or not cost or any(
                key not in materials or not integer(amount, 1) or amount > 999 for key, amount in cost.items()):
            errors.append(f'repair.{grade} 只能用已登记材料，数量须为 1–999 的整数')
    return errors


def row_errors(row, map_ids, registered=None):
    errors = []
    for key in sorted(row.keys() - SCHEMA):
        errors.append(f'未知总表字段：{key}')
    for key in ('label', 'family', 'brief', 'prefab', 'icon'):
        if not text(row.get(key)):
            errors.append(f'{key} 必须是非空文本')
    model = row.get('model')
    if not matches(SLUG, model) or row.get('id') != f'keepsake_{model}':
        errors.append('model 必须是小写标识，id 必须是 keepsake_<model>')
    elif model.endswith(('_worn', '_broken', '_repaired')):
        errors.append('model 不能以品相后缀 _worn、_broken 或 _repaired 结尾')
    if not matches(ASSET_ID, row.get('asset_id')):
        errors.append('asset_id 格式无效')
    if not matches(r'#[a-fA-F0-9]{6}', row.get('color')):
        errors.append('color 必须是 #RRGGBB')
    if not integer(row.get('sell')) or not integer(row.get('stack'), 1) or row['stack'] != 1:
        errors.append('sell 必须是非负整数，stack 必须为 1')
    if not number(row.get('mass')) or row['mass'] <= 0:
        errors.append('mass 必须是正的有限数值')
    if type(row.get('electronic')) is not bool:
        errors.append('electronic 必须是布尔值')
    errors.extend(action_errors(row.get('capabilities'), registered))
    if 'repair' in row:
        errors.extend(repair_errors(row['repair']))
    if 'dive' not in row:
        return errors
    dive = row['dive']
    if not isinstance(dive, dict) or set(dive) != {'rank', 'weights', 'home_span_m'}:
        return errors + ['dive 必须声明 rank、weights、home_span_m']
    if not integer(dive['rank']):
        errors.append('dive.rank 必须是非负整数')
    weights = dive['weights']
    if not isinstance(weights, dict) or not weights:
        errors.append('dive.weights 必须是非空对象')
    else:
        for pool, weight in weights.items():
            if pool not in map_ids or not integer(weight):
                errors.append(f'非法池或权重：{pool}={weight!r}')
        if not any(pool in map_ids and integer(weight, 1) for pool, weight in weights.items()):
            errors.append('dive.weights 至少需要一个已知池的正权重')
    span = dive['home_span_m']
    if not number(span) or span <= 0:
        errors.append('dive.home_span_m 必须是正的有限数值')
    elif isinstance(weights, dict) and integer(weights.get(HOME_POOL), 1) and span < HOME_MIN_SPAN_M:
        errors.append('家园海底参与抽取的收藏品最长边至少 1.70 米')
    return errors


def join(row, assets, *, hash_files=False, home_markers=None):
    aid, model = row.get('asset_id'), row.get('model')
    found = [asset for asset in assets if asset.get('asset_id') == aid]
    require(len(found) == 1, f'{aid}: items 资产分账本必须且只能登记一次')
    asset = found[0]
    require(asset.get('domain') == 'items' and asset.get('category') == 'keepsake'
            and asset.get('asset_key') == model, f'{aid}: 账本的域、类别或 asset_key 不匹配')
    expected = paths(model, asset.get('version'))
    for key, value in expected.items():
        require(asset.get(key) == value, f'{aid}: 账本 {key} 应为 {value}')
        require(contained(ROOT, value).is_file(), f'{aid}: 文件不存在：{value}')
    require(row.get('prefab') == res(expected['prefab']), f'{aid}: 总表 prefab 与正式包装不匹配')
    manifest = read_object(contained(ROOT, expected['manifest']))
    for key in (*expected, *TRACKED.values(), 'asset_id', 'asset_key', 'version', 'domain', 'category'):
        require(manifest.get(key) == asset.get(key), f'{aid}: manifest 与账本的 {key} 不一致')
    require(manifest.get('asset_ledger') == f'{LEDGER}#{aid}' and manifest.get('godot_scene') == row['prefab'],
            f'{aid}: manifest 账本反链或 Godot 场景不匹配')
    palette_path(ROOT, manifest.get('source_palette'))
    require(manifest.get('runtime_palette') == 'res://assets/textures/shared/sea_cozy_8x8_512.png',
            f'{aid}: manifest 运行色板不匹配')
    for field, hash_field in TRACKED.items():
        require(matches(SHA, asset.get(hash_field)), f'{aid}: 无效 {hash_field}')
        if hash_files:
            actual = digest(contained(ROOT, expected[field]))
            require(actual == asset[hash_field],
                    f'{aid}: {field} SHA-256 漂移：登记 {asset[hash_field]}，实际 {actual}')
    rotor = manifest.get('rotor')
    errors = rotor_errors(rotor, model)
    require(not errors, f'{aid}: ' + '；'.join(errors))
    geometry = glb_contract(contained(ROOT, expected['runtime_path']), model, rotor)
    require(manifest.get('triangles') == geometry['triangles'], f'{aid}: 三角面数与正式 manifest 不符')
    require(bounds_match(manifest.get('godot_bounds'), geometry['godot_bounds']),
            f'{aid}: manifest.godot_bounds 与正式 GLB 可见几何不符')
    dimensions = item_dimensions(row, geometry['godot_bounds'],
                                 home_marker_ids() if home_markers is None else home_markers)
    return {**row, 'asset': asset, 'manifest': manifest, 'dimensions': dimensions,
            'prices': collectible_prices(row), 'media': collectible_media(row)}


def palette_path(root, value):
    path = contained(root, value)
    require(path.parent == root / 'art_source/shared/palettes' and path.suffix == '.png' and path.is_file(),
            f'找不到可用的共享源色板：{value}')
    return path


def check(rows, assets):
    errors = []
    owners = defaultdict(set)
    ranks = {}
    totals = defaultdict(int)
    maps_text = (ROOT / 'godot/src/diving/dive_map_catalog.gd').read_text(encoding='utf-8')
    map_ids = set(re.findall(r'"map_id"\s*:\s*"(dive_[a-z0-9_]+)"', maps_text))
    registered = registered_actions()
    home_markers = home_marker_ids()
    require(map_ids, '无法从 DiveMapCatalog 读取地图 ID')
    for i, key in enumerate(ordinary_ids()):
        owners[key.casefold()].add(f'items.json#{i + 1}:{key}')
    for i, row in enumerate(rows):
        owner = f'collectibles[{i}]/{row.get("id", "?")}'
        for key in keys(row):
            if text(key):
                owners[key.casefold()].add(owner)
        if text(row.get('id')):
            for variant in variants(row['id'])[1:]:
                owners[variant.casefold()].add(owner)
        if 'repair' not in row:
            errors.append(f'{owner}: 正式件须声明 repair')
        errors.extend(f'{owner}: {error}' for error in row_errors(row, map_ids, registered))
        dive = row.get('dive')
        if isinstance(dive, dict) and integer(dive.get('rank')):
            rank = dive['rank']
            if rank in ranks:
                errors.append(f'{owner}: dive.rank {rank} 与 {ranks[rank]} 重复')
            ranks[rank] = owner
        if isinstance(dive, dict) and isinstance(dive.get('weights'), dict):
            for pool, weight in dive['weights'].items():
                if pool in map_ids and integer(weight):
                    totals[pool] += weight
        try:
            entry = join(row, assets, hash_files=True, home_markers=home_markers)
            validate_wrapper(row['model'], entry['asset'], entry['manifest'], row.get('capabilities'), ROOT)
            glb = contained(ROOT, entry['asset']['runtime_path'])
            settings = contained(ROOT, glb.relative_to(ROOT).as_posix() + '.import').read_text(encoding='utf-8')
            required = {f'import_script/path="{IMPORT_SCRIPT}"', 'gltf/embedded_image_handling=0'}
            require(required <= set(settings.splitlines()), '正式 GLB 缺少共享调色板导入约定')
        except (Error, OSError, ValueError, KeyError, IndexError, TypeError, OverflowError) as exc:
            errors.append(f'{owner}: {exc}')
    for pool, total in sorted(totals.items()):
        if not integer(total, 1):
            errors.append(f'{pool}: 池总权重必须在 1–{2**31 - 1} 内，实际 {total}')
    linked = defaultdict(set)
    for i, row in enumerate(rows):
        if text(row.get('asset_id')):
            linked[row['asset_id']].add(f'collectibles[{i}]/{row.get("id", "?")}')
    asset_keys = defaultdict(set)
    for i, asset in enumerate(assets):
        aid = asset.get('asset_id')
        registered = linked.get(aid) if text(aid) and asset.get('category') == 'keepsake' else None
        if asset.get('category') == 'keepsake' and not registered:
            errors.append(f'资产账本存在无总表链接的收藏品：{aid}')
        for key in (aid, asset.get('asset_key'), asset.get('id')):
            if text(key):
                key = key.casefold()
                asset_keys[key].add(i)
                if not registered and any(owner.startswith('collectibles[') for owner in owners[key]):
                    owners[key].add(f'资产账本[{i}]/{aid}')
    for key, entries in sorted(asset_keys.items()):
        if len(entries) > 1:
            errors.append(f'资产账本键冲突 {key}: {sorted(entries)}')
    for key, entries in sorted(owners.items()):
        if len(entries) > 1:
            errors.append(f'键冲突 {key}: {", ".join(sorted(entries))}')
    return errors


def contract_errors(contract, needs_hold):
    hold = contract.get('hold_position_m')
    collision = contract.get('collision')
    if needs_hold or hold is not None:
        require(vector(hold), '请在资源契约中填写有效的 hold_position_m（Godot 米制 XYZ）')
    require(isinstance(collision, dict) and vector(collision.get('position_m')), '碰撞中心 position_m 无效')
    if collision.get('type') == 'BoxShape3D':
        require(vector(collision.get('size_m'), positive=True), '盒碰撞 size_m 必须为三个正数')
    elif collision.get('type') == 'CylinderShape3D':
        require(all(number(collision.get(key)) and collision[key] > 0 for key in ('height_m', 'radius_m')),
                '柱碰撞 height_m / radius_m 必须为正数')
    else:
        raise Error('资源契约只支持 BoxShape3D 和 CylinderShape3D')
    # 旋转件字段由 rotor_errors 统一校验，这里不重复一套规则。


def vec(value):
    return 'Vector3(' + ', '.join(format(part, '.12g') for part in value) + ')'


def rotor_errors(rotor, model=None):
    if rotor is None:
        return []
    if not isinstance(rotor, dict) or set(rotor) != {'object', 'node', 'center_m', 'axis_m', 'base_bounds_m'}:
        return ['rotor 必须声明 object、node、center_m、axis_m、base_bounds_m']
    errors = []
    if not text(rotor.get('object')):
        errors.append('rotor.object 必须是非空 Blender 对象名')
    if not matches(SLUG, model or 'globe') or rotor.get('node') != f'{model or "globe"}_Rotor_Matte':
        errors.append('rotor.node 必须是 <model>_Rotor_Matte')
    if not vector(rotor.get('center_m')) or not vector(rotor.get('axis_m')):
        errors.append('rotor.center_m / axis_m 必须是三维数值')
    elif math.isclose(sum(part * part for part in rotor['axis_m']), 0, abs_tol=1e-12):
        errors.append('rotor.axis_m 不能为零向量')
    if not (isinstance(rotor.get('base_bounds_m'), list) and bounds_match(rotor['base_bounds_m'], rotor['base_bounds_m'])):
        errors.append('rotor.base_bounds_m 必须是有效原始包络')
    return errors


def wrapper(asset, contract):
    collision = contract['collision']
    shape_type = collision['type']
    shape = ('size = ' + vec(collision['size_m']) if shape_type == 'BoxShape3D' else
             f'height = {collision["height_m"]:.12g}\nradius = {collision["radius_m"]:.12g}')
    hold = contract.get('hold_position_m')
    anchor = ('[node name="HoldAnchor" type="Marker3D" parent="."]\n'
              f'position = {vec(hold)}\n\n' if hold is not None else '')
    rotor = contract.get('rotor')
    metadata = '' if rotor is None else (
        f'metadata/rotor_node = "{rotor["node"]}"\n'
        f'metadata/rotor_center_m = {vec(rotor["center_m"])}\n'
        f'metadata/rotor_axis = {vec(rotor["axis_m"])}\n\n')
    return (f'[gd_scene load_steps=3 format=3]\n\n'
            f'[ext_resource type="PackedScene" path="{res(asset["runtime_path"])}" id="1_visual"]\n\n'
            f'[sub_resource type="{shape_type}" id="Shape_item"]\n{shape}\n\n'
            '[node name="ItemRoot" type="Node3D"]\n'
            f'{metadata}\n'
            '[node name="Visual" parent="." instance=ExtResource("1_visual")]\n\n'
            f'{anchor}[node name="PhysicsCollision" type="CollisionShape3D" parent="."]\n'
            f'position = {vec(collision["position_m"])}\nshape = SubResource("Shape_item")\n')


def validate_wrapper(model, asset, contract, caps, root):
    needs_hold = isinstance(caps, dict) and caps.get('mount') == 'right_hand'
    contract_errors(contract, needs_hold)
    path = contained(root, asset['prefab'])
    scene = path.read_text(encoding='utf-8')
    # 既有包装的数值精度与空行不一；按节属性和数值对比。
    def sections(value):
        result = {}
        for line in value.splitlines():
            line = line.strip()
            if line.startswith('['):
                require(line not in result, f'{model}: 包装节重复：{line}')
                result[line] = current = []
            elif line and not line.startswith(';') and result:
                n = r'(?<![\w\"])[+-]?(?:\d+\.\d*|\.\d+|\d+)(?:[eE][+-]?\d+)?(?![\w\"])'
                if line.startswith(('position =', 'size =', 'height =', 'radius =')):
                    line = re.sub(n, lambda match: format(float(match[0]), '.6f'), line)
                    line = re.sub(r'-0\.000000\b', '0.000000', line)
                    line = line.replace(', ', ',')
                current.append(line)
        return result
    require(sections(scene) == sections(wrapper(asset, contract)),
            f'{model}: 场景包装不符合资源契约（GLB 引用、ItemRoot、Visual、HoldAnchor 或碰撞）')


def work_root():
    path = Path(os.environ.get('SEA_WORK_ROOT', str(ROOT.parent / 'sea-work'))).expanduser().resolve()
    require(not path.is_relative_to(ROOT), f'SEA_WORK_ROOT 必须在仓库外：{path}')
    return path


def output_root():
    return contained(work_root(), 'outputs/collectibles')


def new_plan(item, version, name, family, rows, assets):
    require(text(name) and text(family), f'未注册收藏品 {item!r}：草稿须同时提供 --name 与 --family')
    proposed = paths(item, version)
    require(not item.endswith(('_worn', '_broken', '_repaired')), '新件 model 不能以品相后缀 _worn、_broken 或 _repaired 结尾')
    aid = asset_id(item)
    aliases = {item, aid.casefold(), *variants(f'keepsake_{item}')}
    used = {key.casefold() for row in rows for key in keys(row) if text(key)}
    used.update(key.casefold() for row in rows if text(row.get('id')) for key in variants(row['id']))
    used.update(key.casefold() for row in assets for key in (row.get('asset_id'), row.get('asset_key'), row.get('id')) if text(key))
    used.update(key.casefold() for key in ordinary_ids())
    require(not aliases & used, f'新件键冲突：{", ".join(sorted(aliases & used))}')
    return {'id': f'keepsake_{item}', 'model': item, 'asset_id': aid, 'label': name.strip(),
            'family': family.strip(), 'brief': '', 'version': version, 'registered': False,
            'official_paths': proposed, 'base': None, 'source_palette': PALETTE,
            'capabilities': {}, 'hold_position_m': None,
            'collision': {'type': 'BoxShape3D', 'position_m': None, 'size_m': None}}


def make_plan(item, version, rows, assets, *, name=None, family=None, draft=False):
    row = lookup(rows, item)
    if row is None:
        require(draft, f'未注册收藏品：{item}')
        result = new_plan(item, version, name, family, rows, assets)
    else:
        require(name is None and family is None, '已登记收藏品的名称和类别由总表维护，不接受草稿参数')
        joined = join(row, assets, hash_files=True)
        asset, manifest = joined['asset'], joined['manifest']
        model = row['model']
        proposed = paths(model, version)
        require(version > asset['version'], f'候选版本必须高于正式版本 {asset["version"]}')
        caps = row.get('capabilities')
        errors = action_errors(caps, registered_actions())
        require(not errors, '；'.join(errors))
        validate_wrapper(model, asset, manifest, caps, ROOT)
        result = {key: row[key] for key in ('id', 'model', 'asset_id', 'label', 'family', 'brief', 'capabilities')}
        if 'repair' in row:
            result['repair'] = row['repair']
        if 'dive' in row:
            result['dive'] = row['dive']
        result.update(version=version, registered=True, official_paths=proposed,
                      base={**{key: asset[key] for key in ('version', *TRACKED, *TRACKED.values(), 'manifest')},
                            'dimensions': joined['dimensions']},
                      source_palette=manifest['source_palette'], hold_position_m=manifest.get('hold_position_m'),
                      collision=manifest['collision'])
        existing = manifest.get('rotor')
        if isinstance(existing, dict):
            # 已拆过旋转件：沿用登记过的球心与轴向，只换成当前包络。
            result['rotor'] = {**existing, 'base_bounds_m': manifest['godot_bounds']}
        elif model in ROTOR_MIGRATIONS:
            result['rotor'] = {**ROTOR_MIGRATIONS[model], 'base_bounds_m': manifest['godot_bounds']}
    planned = result['official_paths']
    for value in (*planned.values(), planned['runtime_path'] + '.import'):
        require(not contained(ROOT, value).exists(), f'正式目标已存在：{value}')
    result.update(schema_version=1, palette_import_script=IMPORT_SCRIPT, triangle_budget=TRIANGLE_BUDGET,
                  promotion='本工具不发布。正式晋升需人工确认造型、色板、碰撞、挂点和适用玩法的隔离实测；'
                            f'通过后定点登记 {CATALOG}、{LEDGER} 与相应索引，保留旧版本。')
    errors = rotor_errors(result.get('rotor'), result['model'])
    require(not errors, '旋转件配置无效：' + '；'.join(errors))
    return result


def prepare(order):
    base = order['base']
    if base is not None:
        source = contained(ROOT, base['source'])
    palette = palette_path(ROOT, order['source_palette'])
    target = contained(output_root(), 'candidates')
    target.mkdir(parents=True, exist_ok=True)
    candidate = Path(tempfile.mkdtemp(prefix=f'{order["model"]}-{order["version"]}-', dir=target))
    out_palette = contained(candidate, order['source_palette'])
    out_palette.parent.mkdir(parents=True)
    shutil.copyfile(palette, out_palette)
    out_source = contained(candidate, order['official_paths']['source'])
    out_source.parent.mkdir(parents=True)
    order['source_palette_sha256'] = digest(out_palette)
    if base is not None:
        shutil.copyfile(source, out_source)
        require(digest(out_source) == base['source_sha256'], '复制过程中正式源发生变化，候选不可用')
        order['source_instructions'] = f'在 Blender 编辑候选目录内的 {out_source.relative_to(candidate)}。'
    else:
        order['source_instructions'] = (f'新建独立 Blender 文件 {out_source.relative_to(candidate)}；'
                                        f'使用名为 {order["asset_id"]} 的网格集合和 PaletteUV；'
                                        '先填写造型 brief、碰撞参数；选用右手时还要填写握点，才运行 build。')
    write_object(candidate / 'work_order.json', order)
    return candidate


def read_candidate(argument):
    base = contained(output_root(), 'candidates')
    argument = Path(argument).expanduser()
    if not argument.is_absolute() and argument.parent == Path('.'):
        argument = base / argument
    candidate = argument.absolute()
    require(candidate.parent == base and candidate.is_dir() and candidate.resolve() == candidate,
            f'候选必须是 {base} 的直接子目录，不接受链接：{candidate}')
    order_path = contained(candidate, 'work_order.json')
    order = read_object(order_path)
    require(text(order.get('brief')), '请先在工作单填写造型 brief')
    model, version = order.get('model'), order.get('version')
    proposed = paths(model, version)
    require(order.get('schema_version') == 1 and order.get('official_paths') == proposed and
            order.get('id') == f'keepsake_{model}' and matches(ASSET_ID, order.get('asset_id')) and
            order.get('palette_import_script') == IMPORT_SCRIPT and
            candidate.name.startswith(f'{model}-{version}-'), '候选工作单标识或目标路径无效')
    caps = order.get('capabilities')
    # A candidate may plan an action; only official registration requires a working handler.
    errors = action_errors(caps)
    require(not errors, '候选能力配置无效：' + '；'.join(errors))
    contract_errors(order, caps.get('mount') == 'right_hand')
    errors = rotor_errors(order.get('rotor'), model)
    require(not errors, '候选旋转件配置无效：' + '；'.join(errors))
    palette = palette_path(candidate, order.get('source_palette'))
    require(digest(palette) == order.get('source_palette_sha256'), '候选的共享色板与准备时不一致')
    source = contained(candidate, proposed['source'])
    require(source.is_file() and source.stat().st_nlink == 1, f'缺少独立候选 Blender 源或源是硬链接：{source}')
    return candidate, order, proposed, source, palette


def glb_contract(path, model, rotor=None):
    with path.open('rb') as stream:
        header = stream.read(20)
        require(len(header) == 20, 'GLB 文件头不完整')
        magic, version, length, json_len, chunk = struct.unpack('<4sIII4s', header)
        require(magic == b'glTF' and version == 2 and chunk == b'JSON' and length == path.stat().st_size
                and 0 < json_len < length - 20, 'GLB 文件头或长度无效')
        doc = json.loads(stream.read(json_len))
        bin_header = stream.read(8)
        require(len(bin_header) == 8, 'GLB 缺少二进制块')
        bin_len, bin_type = struct.unpack('<I4s', bin_header)
        require(bin_type == b'BIN\x00' and 28 + json_len + bin_len == length, 'GLB 二进制块长度无效')
        binary = stream.read(bin_len)
    require(not any(doc.get(key) for key in ('images', 'textures', 'animations', 'cameras', 'skins', 'extensionsUsed')),
            'GLB 仅能含静态视觉，不得含贴图、动画、相机、蒙皮或扩展')
    for buffer in doc['buffers']:
        require('uri' not in buffer and integer(buffer.get('byteLength'), 1) and buffer['byteLength'] <= bin_len,
                'GLB 缓冲必须内置')
    nodes, meshes, materials, accessors = (doc[name] for name in ('nodes', 'meshes', 'materials', 'accessors'))
    require(nodes and len(nodes) == len(meshes) and doc.get('scene', 0) == 0 and len(doc['scenes']) == 1
            and sorted(doc['scenes'][0].get('nodes', [])) == list(range(len(nodes))), 'GLB 应为单件平坦视觉场景')
    used_roles, used_nodes, used_meshes = set(), set(), set()
    minimum, maximum = [math.inf] * 3, [-math.inf] * 3
    rotor_positions = []
    triangles = 0

    def values(index, kind, formats, attribute):
        entry = accessors[index]
        fmt = formats.get(entry['componentType'])
        count = entry['count']
        require(fmt and entry['type'] == kind and 'sparse' not in entry
                and integer(count, 1) and count <= TRIANGLE_BUDGET * 3, f'GLB {attribute} 数据格式无效')
        view = doc['bufferViews'][entry['bufferView']]
        decoder = struct.Struct('<' + fmt)
        start, size = view.get('byteOffset', 0), view['byteLength']
        offset, stride = entry.get('byteOffset', 0), view.get('byteStride', decoder.size)
        require(view['buffer'] == 0 and start >= 0 and size > 0 and start + size <= len(binary)
                and offset >= 0 and stride >= decoder.size and offset + (count - 1) * stride + decoder.size <= size,
                'GLB 数据越出缓冲区')
        return [decoder.unpack_from(binary, start + offset + i * stride) for i in range(count)]
    for node in nodes:
        mesh_index = node.get('mesh')
        require(integer(mesh_index) and mesh_index < len(meshes) and mesh_index not in used_meshes
                and not any(key in node for key in ('children', 'matrix', 'translation', 'rotation', 'scale')),
                'GLB 节点必须是已烘焙的单件网格')
        used_meshes.add(mesh_index)
        mesh = meshes[mesh_index]
        require(len(mesh['primitives']) == 1, 'GLB 每个材质角色应为单个表面')
        primitive = mesh['primitives'][0]
        role = materials[primitive['material']]['name']
        expected = f'{model}_{role.removeprefix("SEA_")}'
        rotor_expected = rotor is not None and role == 'SEA_Matte' and node.get('name') == rotor.get('node')
        require(role in ROLES and (role not in used_roles or rotor_expected)
                and node.get('name') == (rotor.get('node') if rotor_expected else expected)
                and mesh.get('name') == (rotor.get('node') if rotor_expected else expected),
                f'GLB 节点、网格或材质角色名不符合契约：{node.get("name")} / {role}')
        if node.get('name') in used_nodes:
            raise Error(f'GLB 节点名重复：{node.get("name")}')
        used_nodes.add(node.get('name'))
        used_roles.add(role)
        attrs = primitive['attributes']
        require({'POSITION', 'NORMAL', 'TEXCOORD_0'} <= attrs.keys() and 'TEXCOORD_1' not in attrs,
                'GLB 需要 POSITION、NORMAL 和唯一的 PaletteUV')
        require(primitive.get('mode', 4) == 4, 'GLB 必须以三角形导出')
        indices = values(primitive['indices'], 'SCALAR', {5121: 'B', 5123: 'H', 5125: 'I'}, '三角面索引')
        uvs = values(attrs['TEXCOORD_0'], 'VEC2', {5126: '2f'}, 'PaletteUV')
        positions = values(attrs['POSITION'], 'VEC3', {5126: '3f'}, 'POSITION')
        if rotor_expected:
            # 导出即为 Godot Y-up，顶点已是 metadata 用的同一坐标系，不再做轴向换算。
            rotor_positions.extend(positions)
        triangles += len(indices) // 3
        require(len(indices) % 3 == 0 and triangles <= TRIANGLE_BUDGET,
                f'收藏品超过单件 {TRIANGLE_BUDGET} 三角面预算或索引不完整')
        require(len(uvs) == len(positions) and all(i < len(uvs) for i, in indices),
                'GLB 的 PaletteUV 与模型顶点数量不匹配')
        for start in range(0, len(indices), 3):
            points = [uvs[i] for i, in indices[start:start + 3]]
            require(all(math.isfinite(v) and 0.0 <= v < 1.0 and .125 <= (v * 8) % 1 <= .875
                        for uv in points for v in uv)
                    and len({(int(u * 8), int(v * 8)) for u, v in points}) == 1,
                    'PaletteUV 有跨格或超出安全边距的三角面')
            (ax, ay), (bx, by), (cx, cy) = points
            require(abs((bx - ax) * (cy - ay) - (by - ay) * (cx - ax)) > 1e-8,
                    'PaletteUV 有零面积三角面')
        require(all(math.isfinite(part) for position in positions for part in position), 'GLB 顶点坐标无效')
        axes = tuple(zip(*positions))
        lo, hi = [min(axis) for axis in axes], [max(axis) for axis in axes]
        bounds = accessors[attrs['POSITION']]
        require(bounds_match([bounds.get('min'), bounds.get('max')], [lo, hi]),
                'GLB POSITION 声明的包围盒与实际顶点不符')
        minimum = [min(a, b) for a, b in zip(minimum, lo)]
        maximum = [max(a, b) for a, b in zip(maximum, hi)]
    require(all(b > a for a, b in zip(minimum, maximum)) and abs(minimum[1]) <= .002
            and all(abs(minimum[k] + maximum[k]) <= .004 for k in (0, 2)),
            'GLB 必须有三维体积且原点位于底面中心（2 mm 容差）')
    if rotor is not None:
        require(rotor_positions and rotor['node'] in used_nodes, 'GLB 缺少独立旋转网格')
        # Blender 源坐标经 GLB Y-up 导出为 [x, z, -y]；metadata 使用 Godot XYZ。
        center = rotor['center_m']
        axis = rotor['axis_m']
        length = math.sqrt(sum(part * part for part in axis))
        axis = [part / length for part in axis]
        for step in range(72):
            angle = 2 * math.pi * step / 72
            c, s = math.cos(angle), math.sin(angle)
            for point in rotor_positions:
                rel = [point[i] - center[i] for i in range(3)]
                cross = [axis[1] * rel[2] - axis[2] * rel[1],
                         axis[2] * rel[0] - axis[0] * rel[2],
                         axis[0] * rel[1] - axis[1] * rel[0]]
                dot = sum(axis[i] * rel[i] for i in range(3))
                swept = [center[i] + rel[i] * c + cross[i] * s + axis[i] * dot * (1 - c)
                         for i in range(3)]
                require(all(minimum[i] - BOUNDS_SWEEP_TOLERANCE_M <= swept[i] <= maximum[i] + BOUNDS_SWEEP_TOLERANCE_M
                            for i in range(3)), '旋转球体扫掠超出整体原包络（允许 1 mm）')
    return {'roles': sorted({materials[meshes[index]['primitives'][0]['material']]['name'] for index in used_meshes}),
            'godot_bounds': [minimum, maximum], 'triangles': triangles}


def import_settings(model_path):
    model = res(model_path)
    imported = 'res://.godot/imported/' + Path(model_path).name + '-' + hashlib.md5(model.encode()).hexdigest() + '.scn'
    return (f'[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\npath="{imported}"\n\n'
            f'[deps]\n\nsource_file="{model}"\ndest_files=["{imported}"]\n\n[params]\n\n'
            'nodes/root_type="Node3D"\nmeshes/generate_lods=false\nmeshes/create_shadow_meshes=false\n'
            'meshes/force_disable_compression=true\nanimation/import=false\n'
            f'import_script/path="{IMPORT_SCRIPT}"\ngltf/embedded_image_handling=0\n')


def fingerprint(candidate, proposed, source, palette, output):
    return {'work_order': digest(candidate / 'work_order.json'), 'source': digest(source), 'palette': digest(palette),
            'runtime': digest(contained(output, proposed['runtime_path'])),
            'import': digest(contained(output, proposed['runtime_path'] + '.import')),
            'prefab': digest(contained(output, proposed['prefab'])),
            'manifest': digest(contained(output, proposed['manifest']))}


def candidate_manifest(order, proposed, source, stage, geometry):
    base = read_object(ROOT / order['base']['manifest']) if order.get('base') else {}
    value = {**base, **proposed, 'asset_id': order['asset_id'], 'asset_key': order['model'],
             'version': order['version'], 'source_sha256': digest(source),
             'runtime_sha256': digest(contained(stage, proposed['runtime_path'])),
             'prefab_sha256': digest(contained(stage, proposed['prefab'])),
             'stage': 'candidate_static_verified', 'godot_scene': res(proposed['prefab']),
             'asset_ledger': f'{LEDGER}#{order["asset_id"]}',
             'triangles': geometry['triangles'], 'godot_bounds': geometry['godot_bounds'],
             'roles': geometry['roles'], 'rotor': order.get('rotor')}
    value['geometry_sha256'] = digest(contained(stage, proposed['runtime_path']))
    return value


def blender_path(value):
    choice = value or os.environ.get('BLENDER') or shutil.which('blender')
    path = '/Applications/Blender.app/Contents/MacOS/Blender'
    choice = choice or (path if Path(path).is_file() else None)
    require(choice, '找不到 Blender；设置 BLENDER 或使用 --blender')
    executable = shutil.which(choice)
    require(executable, f'Blender 不可执行：{choice}')
    return Path(executable).resolve()


def build(argument, executable):
    candidate, order, proposed, source, palette = read_candidate(argument)
    outputs = {key: proposed[key] for key in ('manifest', 'runtime_path', 'prefab')}
    outputs['import'] = proposed['runtime_path'] + '.import'
    final = {key: contained(candidate, value) for key, value in outputs.items()}
    evidence = contained(candidate, 'build.json')
    inputs = (digest(source), digest(candidate / 'work_order.json'), digest(palette))
    with tempfile.TemporaryDirectory(prefix='.build-', dir=candidate) as directory:
        stage = Path(directory)
        staged = {key: contained(stage, value) for key, value in outputs.items()}
        for path in staged.values():
            path.parent.mkdir(parents=True, exist_ok=True)
        helper = ROOT / 'tools/blender/export_collectible.py'
        cmd = [str(blender_path(executable)), '--background', '--factory-startup', '--disable-autoexec',
               str(source), '--python-exit-code', '1', '--python', str(helper), '--',
               str(candidate), order['model'], order['asset_id'], str(staged['runtime_path'])]
        env = dict(os.environ, BLENDER_USER_RESOURCES=str(stage), BLENDER_USER_CONFIG=str(stage), TMPDIR=str(stage))
        try:
            result = subprocess.run(cmd, cwd=candidate, env=env, capture_output=True, text=True, timeout=300)
        except subprocess.TimeoutExpired as exc:
            raise Error('Blender 单件导出超时；未替换候选产物') from exc
        require(result.returncode == 0 and staged['runtime_path'].is_file(),
                f'Blender 导出失败（{result.returncode}）：\n{result.stdout}\n{result.stderr}')
        require(inputs == (digest(source), digest(candidate / 'work_order.json'), digest(palette)),
                '构建期间源文件、色板或工作单发生变化；请重试')
        staged['prefab'].write_text(wrapper(proposed, order), encoding='utf-8')
        staged['import'].write_text(import_settings(proposed['runtime_path']), encoding='utf-8')
        validate_wrapper(order['model'], proposed, order, order['capabilities'], stage)
        geometry = glb_contract(staged['runtime_path'], order['model'], order.get('rotor'))
        staged['manifest'].write_text(json.dumps(candidate_manifest(order, proposed, source, stage, geometry),
                                            ensure_ascii=False, indent=2, allow_nan=False) + '\n', encoding='utf-8')
        record = {'schema_version': 1, 'model': order['model'], 'asset_id': order['asset_id'],
                  'version': order['version'], 'sha256': fingerprint(candidate, proposed, source, palette, stage),
                  'geometry': geometry, 'model_size_m': model_size_m(geometry['godot_bounds'])}
        write_object(stage / 'build.json', record)
        for key, path in final.items():
            path.parent.mkdir(parents=True, exist_ok=True)
            staged[key].replace(path)
        (stage / 'build.json').replace(evidence)
    return evidence


def verify(argument):
    candidate, order, proposed, source, palette = read_candidate(argument)
    record = read_object(contained(candidate, 'build.json'))
    for key in ('model', 'asset_id', 'version'):
        require(record.get(key) == order[key], f'构建记录 {key} 与工作单不符')
    hashes = fingerprint(candidate, proposed, source, palette, candidate)
    for key, value in hashes.items():
        recorded = record.get('sha256')
        require(isinstance(recorded, dict) and value == recorded.get(key), f'{key} SHA-256 已变化；请审查并重建候选')
    require(contained(candidate, proposed['runtime_path'] + '.import').read_text(encoding='utf-8') == import_settings(proposed['runtime_path']),
            '候选 GLB 导入设置不符合共享色板约定')
    geometry = glb_contract(contained(candidate, proposed['runtime_path']), order['model'], order.get('rotor'))
    require(geometry == record.get('geometry'), 'GLB 几何与构建记录不符')
    size = model_size_m(geometry['godot_bounds'])
    require(record.get('model_size_m', size) == size, 'GLB 实测尺寸与构建记录不符')
    validate_wrapper(order['model'], proposed, order, order['capabilities'], candidate)
    return {'candidate': str(candidate), 'status': 'verified_static_only', **record, 'model_size_m': size}


def print_json(value):
    print(json.dumps(value, ensure_ascii=False, indent=2, allow_nan=False))


def parser():
    cli = argparse.ArgumentParser(description=__doc__, epilog='无参数只显示帮助；正式登记和晋升必须人工完成。')
    subs = cli.add_subparsers(dest='command')
    listing = subs.add_parser('list', help='列出已登记收藏品')
    listing.add_argument('--dimensions', action='store_true', help='附上模型（cm）和家园海底（m）宽×高×深')
    inspect = subs.add_parser('inspect', help='查询总表、三轴尺寸、资产分账本和 manifest（JSON）')
    inspect.add_argument('item', help='收藏品 ID、model 或 AssetID')
    subs.add_parser('check', help='检查总表、池、变体、正式资产链接和 SHA-256')
    for name, help_text in (('plan', '只读生成已登记单件升级方案'), ('prepare', '创建工程外唯一候选工作单')):
        sub = subs.add_parser(name, help=help_text)
        sub.add_argument('item', help='收藏品 ID、model 或 AssetID；草稿用新 model')
        sub.add_argument('--version', required=True, help='单件目标版本，例如 v002')
        if name == 'prepare':
            sub.add_argument('--name', help='新件名称')
            sub.add_argument('--family', help='新件家族')
    for name, help_text in (('build', '从候选 Blender 源导出单件 GLB 和包装'), ('verify', '只读校验候选产物、包装和哈希')):
        sub = subs.add_parser(name, help=help_text)
        sub.add_argument('candidate', help='候选的绝对目录或工作区候选目录名')
        if name == 'build':
            sub.add_argument('--blender', help='Blender 可执行文件（也可配置 BLENDER）')
    report = subs.add_parser('report', help='输出离线 HTML 收藏品报表')
    report.add_argument('--output', type=Path, help='工程外 HTML 路径（默认工作根下 outputs/collectibles/collectibles.html）')
    return cli


def main(argv=None):
    cli = parser()
    args = cli.parse_args(argv)
    command = args.command
    if command is None:
        cli.print_help()
        return 0
    try:
        if command == 'build':
            print(build(args.candidate, args.blender))
            return 0
        if command == 'verify':
            print_json(verify(args.candidate))
            return 0
        rows, assets = load_tables()
        if command == 'list':
            home_markers = home_marker_ids() if args.dimensions else None
            for row in rows:
                fields = [str(row.get(key, '')) for key in ('id', 'model', 'asset_id', 'label', 'family')]
                if args.dimensions:
                    sizes = join(row, assets, home_markers=home_markers)['dimensions']
                    fields.append(' × '.join(f'{axis * 100:.1f}' for axis in sizes['model_size_m']) + ' cm')
                    home = sizes['home_size_m']
                    fields.append(' × '.join(f'{axis:.2f}' for axis in home) + ' m' if home is not None else '未配置')
                print('\t'.join(fields))
        elif command == 'inspect':
            row = lookup(rows, args.item)
            require(row is not None, f'未注册收藏品：{args.item}')
            print_json(join(row, assets))
        elif command == 'check':
            errors = check(rows, assets)
            if errors:
                raise Error(f'检查失败：{len(errors)} 项\n' + '\n'.join(f'- {err}' for err in errors))
            print(f'通过：{len(rows)} 件收藏品；总表、变体、池、包装、实测尺寸、资产链接和 SHA-256 均已检查。')
        elif command in ('plan', 'prepare'):
            draft = command == 'prepare'
            order = make_plan(args.item, args.version, rows, assets, draft=draft,
                              name=args.name if draft else None, family=args.family if draft else None)
            if draft:
                print(prepare(order))
            else:
                print_json(order)
        elif command == 'report':
            output = (args.output or output_root() / 'collectibles.html').expanduser().absolute()
            require(output.resolve() == output and not output.is_relative_to(ROOT) and output.suffix == '.html'
                    and not output.is_relative_to(contained(output_root(), 'candidates')),
                    f'报表输出必须是工程外非候选目录的 .html 文件，不接受链接：{output}')
            errors = check(rows, assets)
            require(not errors, '总表未通过检查，先运行 check：\n' + '\n'.join(errors))
            home_markers = home_marker_ids()
            joined = [join(row, assets, home_markers=home_markers) for row in rows]
            sys.dont_write_bytecode = True
            from collectible_dashboard import write_dashboard
            require(not output.exists() or (output.is_file() and output.stat().st_nlink == 1),
                    f'报表输出不能是目录或硬链接：{output}')
            output.parent.mkdir(parents=True, exist_ok=True)
            write_dashboard(ROOT, joined, output)
            print(output)
        return 0
    except (Error, OSError, ValueError, ImportError, KeyError, IndexError, TypeError, OverflowError) as exc:
        print(f'错误：{exc}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    raise SystemExit(main())
