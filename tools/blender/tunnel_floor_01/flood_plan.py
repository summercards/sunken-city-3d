import json

from plan import ROOT, SOURCE as FIRST, WORK as FIRST_WORK, asset_id, digest, write_json


BASE = FIRST.with_name('v003')
SOURCE = FIRST.with_name('v004')
WORK = FIRST_WORK.with_name('v004')
PARENT = BASE/'tunnel_floor_01_v003.blend'
FINAL = SOURCE/'tunnel_floor_01_v004.blend'
PARTS = [
    ('bank_foundation','临水砌石地基','solid',35000),
    ('rail_foundation','沉水铁路路基','solid',33000),
    ('street_deck','二楼石板步道','walk',3000),
    ('rail_crossing','二楼跨轨接板','walk',3000),
]


def make_plan():
    plan=json.loads((BASE/'component_plan.json').read_text())
    new=[dict(key=key,name=name,asset_id=asset_id(key),family='flooded_street',role=role,
              building_class='above_water',origin='bottom_center',front_axis='-Y',triangle_budget=budget)
         for key,name,role,budget in PARTS]
    plan.update(version='v004',inherits='v003',waterline_z_m=5.59,dock_board_bottom_m=5.69,dock_deck_m=5.89,
                local_origin='persistent v001 origin', levels_m={
                    'submerged_ground':.30,'track_and_shops':5.89,'living':10.99,
                    'bedroom_and_terraces':16.09,'high_roof':21.19},
                flood_revision={'parent_sha256':digest(PARENT), 'new_components':new,
                                'street_floor':'二楼', 'waterline_reference':'rail head and ties',
                                'route_roles':['dock','east_street','rail_crossing','west_street'],
                                'water_geometry':'Blender review only, production sea uses local waterline metadata'})
    plan['scope']=[item for item in plan['scope'] if item!='no water geometry']+['no water geometry in asset exports']
    write_json(SOURCE/'component_plan.json',plan)


if __name__=='__main__':
    make_plan()
