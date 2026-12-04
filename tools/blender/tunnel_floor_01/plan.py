import hashlib
import json
import os
from pathlib import Path
import sys


ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / 'art_source/scenes/tunnel_floor_01/v001'
WORK = Path(os.environ.get('SEA_WORK_ROOT', ROOT.parent / 'sea-work')) / 'tunnel_floor_01/v001'
PALETTE = ROOT / 'art_source/shared/palettes/sea_cabin_timber_8x8_512.png'
PREFIX = 'SEA-SCENE-TFL1-'
LEDGER = 'assets/registry/ledgers/scenes.json'

# key, name, family, responsibility, broad component triangle budget
PARTS = [
    ('deck_plain', '整跨楼板', 'deck', 'walk', 12000),
    ('deck_core_left', '左楼梯井楼板', 'deck', 'walk', 12000),
    ('deck_core_right', '右楼梯井楼板', 'deck', 'walk', 12000),
    ('roof_left', '左塔露台与梯口', 'roof', 'walk', 18000),
    ('roof_right', '右塔露台与梯口', 'roof', 'walk', 18000),
    ('roof_rear', '后塔屋面', 'roof', 'walk', 16000),
    ('post', '方截面承重柱', 'post', 'solid', 1500),
    ('wall_mint', '灰绿格窗立面', 'front_facade', 'solid', 23000),
    ('wall_sand', '奶油外开窗立面', 'front_facade', 'solid', 23000),
    ('wall_shop', '街层商铺立面', 'front_facade', 'solid', 23000),
    ('wall_side', '侧墙窗跨', 'side_facade', 'solid', 16000),
    ('wall_utility', '格栅与检修门侧墙', 'side_facade', 'solid', 16000),
    ('wall_stucco', '后墙与侧房联络门', 'side_facade', 'solid', 16000),
    ('rear_wall_bay', '后塔陶红凸窗立面', 'rear_facade', 'solid', 21000),
    ('rear_wall_back', '后塔背面窗墙', 'rear_facade', 'solid', 18000),
    ('rear_wall_front', '后塔陶红联络门立面', 'rear_facade', 'solid', 21000),
    ('arch_portal', '错色券砖隧道门脸', 'tunnel', 'solid', 20000),
    ('arch_vault', '隧道中段拱顶', 'tunnel', 'solid', 13000),
    ('bridge', '拱顶步行连廊', 'bridge', 'walk', 14000),
    ('viaduct', '有枕木和外沿步道的高架', 'viaduct', 'walk', 20000),
    ('pier', '高架方墩横梁', 'marine_framing', 'solid', 3500),
    ('quayside', '临水砖基与下层平台', 'marine_framing', 'walk', 20000),
    ('dock', '木泊位及护舷', 'marine_framing', 'berth', 10000),
    ('fender', '码头吊绳护舷', 'berth_detail', 'visual', 7000),
    ('stair_core', '室内双跑折返梯', 'stair', 'walk', 18000),
    ('stair_outer', '临水外梯', 'stair', 'walk', 15000),
    ('stair_link', '室内上层联络梯', 'stair', 'walk', 14000),
    ('guard', '方截面铁栏杆', 'guard', 'solid', 9000),
    ('fence', '轨道格栅隔离', 'guard', 'solid', 12000),
    ('balcony', '悬挑临街阳台', 'balcony', 'walk', 12000),
    ('awning_blue', '蓝白布篷露台', 'awning', 'visual', 12000),
    ('awning_rose', '粉色临街布篷', 'awning', 'visual', 12000),
    ('tank', '方形水箱及维护架', 'roof_service', 'solid', 14000),
    ('roof_service', '楼顶检修舱与天线', 'roof_service', 'solid', 12000),
    ('aircon', '空调外机与壁挂托架', 'roof_service', 'visual', 7500),
    ('sign_cafe', '蓝色侧悬站牌', 'sign', 'visual', 7000),
    ('sign_roof', '珊瑚色屋顶广告牌', 'sign', 'visual', 6500),
    ('sign_blade', '狭长陶色街牌', 'sign', 'visual', 6000),
    ('tram', '橘黄有轨电车陈设', 'rail_display', 'visual', 24000),
    ('partition', '带门洞木隔墙', 'partition', 'solid', 9000),
    ('cafe_counter', '咖啡柜台和面包陈列', 'retail', 'object', 16000),
    ('shelf', '开放储物架与周转箱', 'retail', 'object', 16000),
    ('living', '起居沙发茶几与书柜', 'living', 'object', 17000),
    ('kitchen', '厨房橱柜与餐桌', 'living', 'object', 18000),
    ('bedroom', '床与床头柜', 'living', 'object', 14000),
    ('workbench', '手作工作台与工具架', 'work', 'object', 15000),
    ('study', '书桌和档案柜', 'work', 'object', 14000),
    ('planter', '独立陶盆与窗槽', 'plant_container', 'visual', 9000),
    ('vine', '沿檐攀藤装饰', 'vegetation', 'visual', 11000),
    ('flowers', '窗箱团簇花叶', 'vegetation', 'visual', 11000),
]


def asset_id(key):
    return PREFIX + key.upper().replace('_', '-')


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n')


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


if __name__ == '__main__':
    exterior, interior = map(Path, sys.argv[1:])
    write_json(SOURCE / 'component_plan.json', {
        'name': '隧道楼层区01', 'asset_id': asset_id('assembly'), 'version': 'v001',
        'sources': [
            {'filename': exterior.name, 'sha256': digest(exterior), 'purpose': '外部主视参考'},
            {'filename': interior.name, 'sha256': digest(interior), 'purpose': '室内结构和陈设辅助参考'},
        ],
        'building_class': 'above_water', 'form_style': 'SF-B', 'front_axis': '-Y',
        'waterline_z_m': 0, 'dock_board_bottom_m': .10, 'dock_deck_m': .30,
        'levels_m': {'quay_and_storage': .30, 'track_and_shops': 5.40, 'living': 10.50,
                     'bedroom_and_terraces': 15.60, 'high_roof': 20.70},
        'scale_m': {'wall': .34, 'floor': .20, 'column': .50, 'clear_ground_level': 4.90,
                    'floor_pitch': 5.10, 'entry_frame': [1.80, 3.10]},
        'layout': {'west_tower': [-7.30, 0], 'east_tower': [7.30, .73],
                   'rear_tower': [0, 9.40], 'rail_center_x': 0,
                   'east_outer_stair_low': [8.7, -12.3, .30],
                   'east_outer_stair_high': [8.7, -4.7, 5.40]},
        'states': {'default': 'complete', 'animation': 'construction', 'repairs': [],
                   'activation': 'preview_only; no repair gameplay specified'},
        'scope': ['exterior first reference', 'interior second reference', 'no water geometry',
                  'no grass assets', 'no interior light fixtures', 'static streetcar'],
        'components': [dict(key=key, name=name, asset_id=asset_id(key), family=family,
                            role=role, building_class=None if family in ('vegetation', 'rail_display') else 'above_water',
                            origin='bottom_center', front_axis='-Y', triangle_budget=budget)
                       for key, name, family, role, budget in PARTS],
    })
