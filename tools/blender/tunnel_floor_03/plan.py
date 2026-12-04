"""Component plan and shared paths for the small town's third building."""
import hashlib
import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / 'art_source/scenes/tunnel_floor_03/v001'
WORK = Path(os.environ.get('SEA_WORK_ROOT', ROOT.parent / 'sea-work')) / 'tunnel_floor_03/v001'
PALETTE = ROOT / 'art_source/shared/palettes/sea_cabin_timber_8x8_512.png'
LEDGER = json.loads((ROOT/'assets/registry/ledger_index.json').read_text())['domains']['scenes']['ledger']
NAME = '隧道楼层区03'
VERSION = 'v001'
MAIN = SOURCE / 'tunnel_floor_03_v001.blend'
FPS, END = 24, 217

PARTS = [
    ('foundation_block', '临水错缝承托砌块', 'foundation', 'solid'),
    ('paving_tile', '临水石板', 'paving', 'walk'),
    ('floor_panel', '室内及屋顶厚楼板', 'floor', 'walk'),
    ('column', '方截面承重柱', 'framing', 'solid'),
    ('wall_solid', '奶油灰砖墙跨', 'opaque_wall', 'solid'),
    ('wall_window', '绿百叶开窗墙', 'opening_wall', 'solid'),
    ('wall_door', '开口入口墙', 'opening_wall', 'solid'),
    ('wall_shop', '开放商铺开间', 'shopfront', 'solid'),
    ('wall_bay', '外挑窗与木格栏', 'opening_wall', 'solid'),
    ('upper_wall', '屋顶小间窗墙', 'headhouse_wall', 'solid'),
    ('roof_tile', '陶红起伏屋面板', 'roof', 'visual'),
    ('awning', '珊瑚奶油条纹篷', 'awning', 'visual'),
    ('awning_teal', '鼠尾草奶油条纹篷', 'awning', 'visual'),
    ('rail', '露台方柱栏杆', 'guard', 'solid'),
    ('stair_flight', '青绿外梯梯段', 'stair', 'walk'),
    ('stair_landing', '青绿外梯承台', 'stair', 'walk'),
    ('dock', '独立木码头与护舷', 'berth', 'berth'),
    ('counter', '沿街木柜台', 'retail', 'object'),
    ('shelf', '分层货架及瓶罐', 'retail', 'object'),
    ('vending', '饮料售货柜', 'retail', 'object'),
    ('table', '餐桌与杯碟', 'seating', 'object'),
    ('chair', '木框餐椅', 'seating', 'object'),
    ('bed', '珊瑚格纹床', 'bedroom', 'object'),
    ('dresser', '木斗柜与日常物件', 'bedroom', 'object'),
    ('rug', '青绿边织毯', 'textile', 'visual'),
    ('bath', '卫浴洁具', 'bath', 'object'),
    ('vanity', '卫浴台盆柜', 'bath', 'object'),
    ('kitchenette', '独立餐厨备餐柜', 'kitchen', 'object'),
    ('water_tank', '银灰屋顶圆罐与进水管', 'tank', 'object'),
    ('tank_stand', '水罐方柱木托架', 'tank', 'solid'),
    ('sail', '屋顶张拉遮阳布', 'shade', 'visual'),
    ('umbrella', '临水户外遮阳伞', 'shade', 'visual'),
    ('laundry', '屋顶晾衣杆与布巾', 'laundry', 'visual'),
    ('planter', '独立木框花箱', 'plant_container', 'object'),
    ('flowerpot', '独立陶盆', 'plant_container', 'object'),
    ('aircon', '墙挂空调外机', 'equipment', 'object'),
    ('vine', '垂沿宽叶藤', 'vegetation', 'visual'),
    ('potted_bloom', '盆栽宽叶和花簇', 'vegetation', 'visual'),
    ('partition', '有门洞的卫浴隔墙', 'partition', 'solid'),
    ('parapet', '浅米色屋顶女儿墙段', 'parapet', 'solid'),
    ('quarter_wall', '屋顶小间无窗山墙', 'headhouse_wall', 'solid'),
    ('masonry_band', '层间砖边和压梁', 'framing', 'solid'),
    ('side_display', '独立临街菜单牌及货箱', 'sign', 'visual'),
]
WATERLINE = 0.0
LEVELS = {'street': .30, 'home': 5.40, 'roof': 10.50, 'headhouse': 13.60}
MARKERS = {
    'Dock/LandingPoint': [3.8, -8.95, .30],
    'Dock/BoatPark': [3.8, -12.76, 0],
    'Dock/DockingArea': [3.8, -12.16, 0],
    'Street/StoreEntry': [-1.50, -4.60, .30],
    'Street/CounterApproach': [1.55, -2.27, .30],
    'West/StairStart': [-7.36, -7.60, .30],
    'West/StairEnd': [-7.36, 3.95, 5.40],
    'West/HomeEntry': [-5.96, 2.53, 5.40],
    'East/RoofStairStart': [6.70, 3.08, 5.40],
    'East/RoofStairEnd': [7.20, 2.98, 10.50],
    'Home/BathEntry': [3.55, 1.66, 5.40],
    'Roof/WorkingTerrace': [0.2, 1.1, 10.50],
    'Sea/Waterline': [0, 0, 0],
}


def asset_id(key):
    return 'SEA-SCENE-TFL3-' + key.upper().replace('_', '-')


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n')


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def plan(reference):
    return {
        'name': NAME, 'asset_id': asset_id('assembly'), 'version': VERSION,
        'sources': [{'filename': reference.name, 'sha256': digest(reference),
                     'purpose': '用户提供的建筑外观、四立面、楼层平面和房间剖视设计稿'}],
        'building_class': 'above_water', 'form_style': 'SF-B', 'front_axis': '-Y',
        'waterline_z_m': WATERLINE, 'dock_board_bottom_m': .10, 'dock_deck_m': .30,
        'levels_m': LEVELS,
        'scale_m': {'footprint': [12, 9], 'floor_pitch': 5.1, 'clear_ground_level': 4.9,
                    'floor': .2, 'column': .5, 'door_frame_reference': [1.8, 3.1],
                    'headhouse_room': [3.5, 3.2, 3.1]},
        'states': {'default': 'complete', 'animation': 'construction',
                   'frames': [1, END], 'fps': FPS, 'activation': 'Blender timeline'},
        'scope': {'includes': ['错缝实体砌石', '临水码头与护舷', '商铺与备餐区',
                               '住宅与卫浴', '室内外独立陈设', '屋顶遮阳与水塔', '盆花和垂藤'],
                  'omits': ['海水网格', '游戏散布草', '室内灯具', '玩法触发']},
        'components': [
            dict(key=key, name=name, asset_id=asset_id(key), family=family, role=role,
                 building_class=None if family == 'vegetation' else 'above_water',
                 origin='bottom_center', front_axis='-Y',
                 triangle_budget=22000 if family not in ('retail', 'vegetation') else 30000)
            for key, name, family, role in PARTS
        ],
    }


if __name__ == '__main__':
    write_json(SOURCE / 'component_plan.json', plan(Path(sys.argv[1])))
