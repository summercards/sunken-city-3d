import json
import math
import sys
from pathlib import Path


HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from plan import ROOT, SOURCE as BASE, WORK as BASE_WORK, asset_id, digest, write_json

SOURCE = BASE.with_name('v002')
WORK = BASE_WORK.with_name('v002')
ORIGINAL = BASE / 'tunnel_floor_01_v001.blend'
FINAL = SOURCE / 'tunnel_floor_01_v002.blend'
NEW_PARTS = [
    ('west_plinth', '左前翼楼临水砖基', 'solid', 38000),
    ('west_deck', '左前翼楼楼板', 'walk', 3000),
    ('west_terrace', '左前翼楼临街露台', 'walk', 14000),
    ('west_shop', '左前翼楼灰绿商铺层', 'solid', 36000),
    ('west_upper', '左前翼楼奶油住宅层', 'solid', 36000),
    ('west_roof', '左前翼楼屋顶平台', 'walk', 12000),
]
SIGNS = ('sign_roof', 'sign_cafe')


def plan(reference):
    base = json.loads((BASE/'component_plan.json').read_text())
    components = [dict(key=k, name=n, asset_id=asset_id(k), family='west_wing', role=r,
                       building_class='above_water', origin='bottom_center', front_axis='-Y', triangle_budget=b)
                  for k,n,r,b in NEW_PARTS]
    base.update(version='v002', inherits='v001', retrofit_plan={
        'reference': {'filename':reference.name, 'sha256':digest(reference)},
        'scope': 'additive west wing and existing sign artwork revision',
        'local_bounds_m': [-17.37,-11.51,-4.78,2.82],
        'levels_m': [.30,5.40,10.50,15.60],
        'sign_art': 'hand-authored raised typography and pictograms in PaletteUV',
        'image_generation': {'requested_model':'gpt-image-2','result':'access denied'},
        'new_component_set': components, 'revised_masters': list(SIGNS),
    })
    write_json(SOURCE/'component_plan.json',base)


if __name__ == '__main__':
    plan(Path(sys.argv[1]))
