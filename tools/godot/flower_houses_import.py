"""生成三套花屋的 Godot 包装场景（waterside facility）。

    python3 tools/godot/flower_houses_import.py


结构对齐 water_building_005：根 sea_structure.gd + Visual/body 网格 + Blockers + Hull。
三套都是纯水上漂浮，没有水下件，所以只有 Above 一层。
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MAN = json.loads((ROOT / "sea-work/tmp/flower_house_export.json").read_text())

# key -> (节点名, 中文标签, 分类子类, 结构说明)
META = {
    "solar_flower_house": (
        "SolarFlowerHouse", "太阳能花屋参考装配", "building/floating_flower_cabin",
        "双层太阳能水上小屋，含六块太阳能板、条纹棚、栈桥与泊位小船",
    ),
    "tropical_flower_house": (
        "TropicalFlowerHouse", "饱满卡通热带花屋", "building/floating_flower_cabin",
        "双层奶白水上花屋，软布棚与双列栈桥",
    ),
    "pastel_flower_harbor": (
        "PastelFlowerHarbor", "清新错层花屋码头", "building/floating_flower_cabin",
        "L 形错层奶油花屋加高花架与太阳能前廊",
    ),
}

MAT_NAME = {"matte": "m_matte", "gloss": "m_gloss", "metal": "m_metal", "emission": "m_emission"}

for key, m in MAN.items():
    node_name, label, cls, desc = META[key]
    roles = [(i, s["role"]) for i, s in enumerate(m["material_slots"])]
    lo = m["bounds_min"]
    hi = m["bounds_max"]
    # Blender(x, y, z) → Godot(x, z, -y)：水平宽取 x，进深取 y，进深中心取 -y 中心
    sx = hi[0] - lo[0]
    sz = hi[1] - lo[1]
    cx = (hi[0] + lo[0]) / 2
    cz = -(hi[1] + lo[1]) / 2

    ext = []
    ext.append('[ext_resource type="Script" path="res://src/world/sea_structure.gd" id="structure"]')
    ext.append('[ext_resource type="Script" path="res://src/world/blocker_set.gd" id="blocker"]')
    ext.append(
        f'[ext_resource type="PackedScene" path="res://assets/models/facilities/{key}/{key}.glb" id="visual"]'
    )
    for _, role in roles:
        ext.append(
            f'[ext_resource type="Material" path="res://assets/materials/{key}/{role}.tres" id="{MAT_NAME[role]}"]'
        )

    overrides = "\n".join(
        f'surface_material_override/{idx} = ExtResource("{MAT_NAME[role]}")' for idx, role in roles
    )

    # 船壳碰撞盒：按水上平台足迹的 0.95 倍，垂直方向盖住水线上下各 1 米
    hull = [round(sx * 0.95, 3), 2.0, round(sz * 0.95, 3)]
    hcx = round(cx, 3)
    hcz = round(cz, 3)

    text = f'''[gd_scene load_steps={len(ext) + 2} format=3]

{chr(10).join(ext)}

[sub_resource type="BoxShape3D" id="hull_box"]
size = Vector3({hull[0]}, {hull[1]}, {hull[2]})

[node name="{node_name}" type="Node3D"]
script = ExtResource("structure")
asset_id = "{m["asset_id"]}"
role = "ordinary_building"
metadata/asset_id = "{m["asset_id"]}"
metadata/label = "{label}"
metadata/asset_version = "{m["version"]}"
metadata/building_class = "above_water"
metadata/water_layer = "surface"
metadata/water_layer_role = "entity"
metadata/classification = "{cls}"
metadata/role = "visual_and_water_blocker_only"
metadata/activity_role = "navigation_only"
metadata/description = "{desc}"
metadata/triangles = {m["triangles"]}
metadata/instances = {m["instances"]}
metadata/interface_z_m = 0.0
metadata/palette = "res://assets/textures/shared/sea_cozy_8x8_512.png"
metadata/license = "pending_user_reference_rights_review"

[node name="Visual" type="Node3D" parent="."]

[node name="{key}" parent="Visual" instance=ExtResource("visual")]

[node name="body" parent="Visual/{key}" index="0"]
{overrides}

[node name="Blockers" type="Node3D" parent="."]
script = ExtResource("blocker")
mode = "auto"
target_path = NodePath("../Visual")
blocks_water = true
cell = 0.4

[node name="Hull" type="StaticBody3D" parent="."]
collision_layer = 4096
collision_mask = 0

[node name="Platform" type="CollisionShape3D" parent="Hull"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {hcx}, 0, {hcz})
shape = SubResource("hull_box")
'''
    out = ROOT / "godot/scenes/facilities" / f"{key}.tscn"
    out.write_text(text, encoding="utf-8")
    print(f"{key:24s} -> {out.relative_to(ROOT)}  hull {hull} @ ({hcx},0,{hcz})")
