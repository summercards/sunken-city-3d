"""Freeze design inputs before building the v002 mesh library."""
import json, hashlib
from pathlib import Path
here = Path(__file__).resolve().parent
root = here.parents[3]
src = json.loads((here.parent/'v001/component_plan.json').read_text())
refs = sorted((root/'sea-work/city-underwater-20261227').glob('??-?.png'))
assert len(refs)==20
plan = dict(schema='sea.scene.component_plan', version='v002',feature_id='SEA-ASSET',
    status='frozen_before_geometry', source_policy='v001 都市组件与四区街网。保留各入口、路线与原始尺寸，深化公共和专属建筑，鱼类复用潜水鱼库。',
    references=[dict(path=str(p.relative_to(root)),sha256=hashlib.sha256(p.read_bytes()).hexdigest(),license='pending') for p in refs],
    reference_license='pending', dimensions_assumption=dict(units='m',front='-Y',floor_depths=[69,54,64,59],slab=[.16,.22],wall=[.12,.18],glazing=[.03,.05],
    note='壳体、承重、道路及箱体沿用 v001 截面。幕墙体块含背衬，画线与发光贴条为非承重饰件。'),
    visual_priorities=['现代海滨市区，邻近青蓝、暖木、低饱和混凝土','W1 雕塑公园、美术馆、社区球场','S1 钟楼换乘站与图书馆','E1 声学实验室、双塔与下穿车道','N1 码头箱阵与渡轮','远档保留通行孔洞、轮廓、路标和鱼群'],
    origin='bottom_center',front_axis='-Y (Blender), +Z (Godot)',material_roles=['SEA_Matte','SEA_Metal','SEA_Gloss','SEA_Emission'],
    palette=src['palette'], component_limit=50, limit_scope='shared / W1 / S1 / E1 / N1, one shared kit per zone',
    scene_triangle_limit=None, layout_revision=dict(assembly_scale_over_previous=1,scale_pivot_blender=[0,0,0],note='统一底中心，实例和碰撞反向补偿，建筑整体不缩放'),
    components=[])
for old in src['components']:
    k=old['key']
    family=k.split('_')[0] if k[1:3]=='1_' else 'shared'
    category='plant' if k in ('kelp','meadow','garden') else 'fixture' if k in ('lamp','car') or k.startswith('n1_stay') else 'deck' if k.endswith(('street','streets','quay','avenue')) else 'structure'
    record={a:old[a] for a in ['key','name','asset_id']}
    record.update(family=family,category=category,scope='scene_local',origin='bottom_center',front_axis='-Y',triangle_budget=old['triangles']*5+6000,
        bevel=dict(tier='L0',radius_m=.04,segments=3),thickness_m=.18 if category in ('structure','deck') else None,
        lod_range=[22,50] if category in ('plant','fixture') else [42,94])
    plan['components'].append(record)
for zone in ('w1','s1','e1','n1'):
    assert sum(x['family'] in ('shared',zone) for x in plan['components'])<=plan['component_limit']
for name in ('production_plan','component_plan'):
    (here/(name+'.json')).write_text(json.dumps(plan,ensure_ascii=False,indent=2)+'\n')
