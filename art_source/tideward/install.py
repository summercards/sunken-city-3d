"""Bind new home lots only. Keep the original world and all manual poses."""
import json,re
from pathlib import Path
src=Path(__file__).parent
bound=json.loads((src/'bounds.json').read_text())
report=json.loads((src/'lots.json').read_text())
dest=Path('godot/scenes/underwater/tideward')
dest.mkdir(exist_ok=True)
layout=dest.parent/'sunroom_region/sunken_city_layout.tscn'
s=layout.read_text()
bound['quay']=dict(key='quay',count=1)
for id,m in bound.items():
    entry=report[id]['entry']
    key=m['key']
    theme=report[id]['theme']
    door=('metadata/door = Vector3(%s, %s, %s)'%tuple(entry) if theme not in ('street','fixture','quay','sealed') and id!='c46' else 'metadata/sealed_interior = '+str(theme=='sealed').lower())
    (dest/(id+'.tscn')).write_text(f'''[gd_scene format=3]

[ext_resource type="PackedScene" path="res://assets/models/tideward/{id}.glb" id="mesh"]
[ext_resource type="Material" path="res://assets/models/tideward/enamel.tres" id="paint"]

[node name="{key}" type="Node3D"]
metadata/key = "{key}"
metadata/asset_id = "SEA-TIDEWARD-{id.upper()}"
metadata/building_class = "underwater"
metadata/water_layer = "submerged"
metadata/theme = "{report[id]['theme']}"
{door}

[node name="Visual" parent="." instance=ExtResource("mesh")]

[node name="{id}" parent="Visual" index="0"]
surface_material_override/0 = ExtResource("paint")

[editable path="Visual"]
''')
    s=re.sub('path="res://scenes/components/scenery/sunken_city(?:_tall)?/'+key+'.tscn" id="'+id+'"','path="res://scenes/underwater/tideward/'+id+'.tscn" id="'+id+'"',s)
layout.write_text(s)
print(sum(m['count']*report[id]['tri'] for id,m in bound.items()))

base=layout.with_name('solar_cabin_submerged_base_layout.tscn')
base.write_text('''[gd_scene format=3]

[ext_resource type="PackedScene" path="res://scenes/underwater/tideward/quay.tscn" id="quay"]

[node name="旧码头基座" type="Node3D"]
metadata/local_layout = true
metadata/water_layer = "submerged"
metadata/blocks_water = false

[node name="Quay" parent="." instance=ExtResource("quay")]
''')

import sys
sys.path.insert(0, str(Path('art_source/tideward')))
from variants import VARIANT_BOUNDS
for vid, vmeta in VARIANT_BOUNDS.items():
    vkey = vmeta['key']
    (dest / (vid + '.tscn')).write_text(f"""[gd_scene format=3]

[ext_resource type="PackedScene" path="res://assets/models/tideward/{vid}.glb" id="mesh"]
[ext_resource type="Material" path="res://assets/models/tideward/enamel.tres" id="paint"]

[node name="{vkey}" type="Node3D"]
metadata/key = "{vkey}"
metadata/asset_id = "SEA-TIDEWARD-{vid.upper()}"
metadata/building_class = "underwater"
metadata/water_layer = "submerged"
metadata/theme = "{report[vid]['theme']}"
metadata/sealed_interior = true

[node name="Visual" parent="." instance=ExtResource("mesh")]

[node name="{vid}" parent="Visual" index="0"]
surface_material_override/0 = ExtResource("paint")

[editable path="Visual"]
""")
print("Installed", len(VARIANT_BOUNDS), "variant wrappers (v0..v11)")
