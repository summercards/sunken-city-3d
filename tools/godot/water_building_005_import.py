"""water_building_005 运行时接入：色板、材质、预制体、Main 摆位。

    python3 tools/godot/water_building_005_import.py [--place]

遵循项目既有教训：
  * 颜色写成预制体里序列化的 surface_material_override，不靠 @tool 脚本运行期上色；
  * 材质角色按 GLB 自带的 glTF 材质名读，不按手写顺序猜；
  * 水面阻挡用 Blockers（blocker_set auto），船壳实体用独立 StaticBody3D；
  * 水下部分只给视觉，不给碰撞、不投影。
"""
import argparse
import hashlib
import json
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GLB_DIR = ROOT / "godot/assets/models/facilities/water_building_005"
MAT_DIR = ROOT / "godot/assets/materials/water_building_005"
PALETTE_SRC = ROOT / "art_source/shared/palettes/sea_town_waterbuilding_8x8_512.png"
PALETTE_DST = ROOT / "godot/assets/textures/shared/sea_town_waterbuilding_8x8_512.png"
PALETTE_RES = "res://assets/textures/shared/sea_town_waterbuilding_8x8_512.png"
PREFAB = ROOT / "godot/scenes/facilities/water_building_005.tscn"
MAIN = ROOT / "godot/scenes/main.tscn"
MANIFEST = ROOT / "art_source/scenes/water_building_005/v002/export/v002/export_manifest.json"

ASSET_ID = "SEA-SCENE-WATER-BUILDING-005"
WATER_Y = 1.12
# 参考位：小镇东侧开阔水域，海床实测 -61.99（水下基座 47.24 米全在深水内）。
PLACE = (210.0, WATER_Y, 178.0)
NODE_NAME = "water_building_005"

ROLE_MATERIAL = {
    "matte": ("matte", "sunny_palette.gdshader", 0.74, 0.0, 0.0),
    "metal": ("metal", "sunny_palette.gdshader", 0.40, 0.55, 0.0),
    "gloss": ("gloss", "sunny_palette_gloss.gdshader", 0.24, 0.0, 0.0),
    "emission": ("emission", "sunny_palette.gdshader", 0.46, 0.0, 2.0),
}
ROLE_BY_GLTF = {"SEA_Matte": "matte", "SEA_Metal": "metal",
                "SEA_Glaze": "gloss", "SEA_Glow": "emission"}


def write(path: Path, text: str):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")
    print("  ->", path.relative_to(ROOT))


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def install_palette():
    PALETTE_DST.parent.mkdir(parents=True, exist_ok=True)
    PALETTE_DST.write_bytes(PALETTE_SRC.read_bytes())
    digest = hashlib.md5(("res://" + str(PALETTE_DST.relative_to(ROOT / "godot"))).encode()).hexdigest()
    ctex = "res://.godot/imported/%s-%s.ctex" % (PALETTE_DST.name, digest)
    body = "\n".join([
        "[remap]", "",
        'importer="texture"',
        'type="CompressedTexture2D"',
        'path="%s"' % ctex,
        "metadata={",
        '"vram_texture": false',
        "}", "",
        "[deps]", "",
        'source_file="%s"' % PALETTE_RES,
        'dest_files=["%s"]' % ctex, "",
        "[params]", "",
        "compress/mode=0",
        "compress/high_quality=false",
        "compress/lossy_quality=0.7",
        "compress/uastc_level=0",
        "compress/rdo_quality_loss=0.0",
        "compress/hdr_compression=1",
        "compress/normal_map=0",
        "compress/channel_pack=0",
        "mipmaps/generate=false",
        "mipmaps/limit=-1",
        "roughness/mode=0",
        'roughness/src_normal=""',
        "process/channel_remap/red=0",
        "process/channel_remap/green=1",
        "process/channel_remap/blue=2",
        "process/channel_remap/alpha=3",
        "process/fix_alpha_border=true",
        "process/premult_alpha=false",
        "process/normal_map_invert_y=false",
        "process/hdr_as_srgb=false",
        "process/hdr_clamp_exposure=false",
        "process/size_limit=0",
        "detect_3d/compress_to=0",
        "",
    ])
    write(Path(str(PALETTE_DST) + ".import"), body)
    print("  palette sha256", sha256(PALETTE_DST))


def install_materials():
    names = {}
    for role, (stem, shader, roughness, metallic, emission) in ROLE_MATERIAL.items():
        body = "\n".join([
            '[gd_resource type="ShaderMaterial" load_steps=3 format=3]',
            "",
            '[ext_resource type="Shader" path="res://shaders/%s" id="1"]' % shader,
            '[ext_resource type="Texture2D" path="%s" id="2"]' % PALETTE_RES,
            "",
            "[resource]",
            'resource_name = "SEA_%s"' % role.capitalize(),
            'shader = ExtResource("1")',
            'shader_parameter/palette = ExtResource("2")',
            "shader_parameter/roughness_value = %.2f" % roughness,
            "shader_parameter/metallic_value = %.2f" % metallic,
            "shader_parameter/emission_value = %.1f" % emission,
            "shader_parameter/grid_role = false",
            "",
        ])
        path = MAT_DIR / (stem + ".tres")
        write(path, body)
        names[role] = "res://assets/materials/water_building_005/%s.tres" % stem
    return names


def glb_surfaces(path: Path):
    """从 Godot 侧导出的真实节点树读 [(相对路径, [角色...])]。

    节点名不能从 GLB 猜：Godot 导入时会把重名节点改成 `_001` 后缀，
    并把 glTF 场景名建成一层根节点。用 `godot/tools/dump_glb_surfaces.gd`
    的实测结果，保证预制体里的覆盖路径与导入后的树完全一致。
    """
    dump = ROOT / "sea-work/tmp" / ("wb005_%s.json" % path.stem.replace("water_building_005_", ""))
    assert dump.is_file(), "先跑 dump_glb_surfaces.gd 生成 %s" % dump
    nodes = json.loads(dump.read_text(encoding="utf-8"))["nodes"]
    rows = []
    for node in nodes:
        roles = []
        for name in node["surfaces"]:
            base = name.split(".")[0]
            assert base in ROLE_BY_GLTF, (path.name, node["path"], name)
            roles.append(ROLE_BY_GLTF[base])
        rows.append((node["path"], roles))
    return rows


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--prepare", action="store_true", help="只装色板与材质，供 GLB 首次导入")
    args = parser.parse_args()
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    print("[1/3] 色板与材质")
    install_palette()
    mats = install_materials()
    if args.prepare:
        return

    print("[2/3] 预制体")
    above = GLB_DIR / "water_building_005_above_water.glb"
    under = GLB_DIR / "water_building_005_underwater.glb"
    above_rows = glb_surfaces(above)
    under_rows = glb_surfaces(under)
    parts = manifest["parts"]

    used = []
    for rows in (above_rows, under_rows):
        for _, roles in rows:
            for role in roles:
                if role not in used:
                    used.append(role)
    lines = ["[gd_scene load_steps=%d format=3]" % (6 + len(used)), ""]
    lines.append('[ext_resource type="Script" path="res://src/world/sea_structure.gd" id="structure"]')
    lines.append('[ext_resource type="Script" path="res://src/world/blocker_set.gd" id="blocker"]')
    lines.append('[ext_resource type="PackedScene" path="res://assets/models/facilities/water_building_005/%s" id="above"]' % above.name)
    lines.append('[ext_resource type="PackedScene" path="res://assets/models/facilities/water_building_005/%s" id="under"]' % under.name)
    for role in used:
        lines.append('[ext_resource type="Material" path="%s" id="m_%s"]' % (mats[role], role))
    lines.append("")
    # 船壳碰撞盒按源 manifest 的水上件水平包围盒推导，换版本不用手改数值。
    # Blender(x, y, z) → Godot(x, z, -y)：宽取 x，进深取 y，进深中心取 -y 中心。
    a_lo, a_hi = parts["above_water"]["world_bounds_m"]
    hull_w = round(a_hi[0] - a_lo[0], 3)
    hull_d = round(a_hi[1] - a_lo[1], 3)
    hull_x = round((a_lo[0] + a_hi[0]) / 2, 3)
    hull_z = round(-(a_lo[1] + a_hi[1]) / 2, 3)
    lines.append('[sub_resource type="BoxShape3D" id="hull_box"]')
    lines.append("size = Vector3(%s, 2.0, %s)" % (hull_w, hull_d))
    lines.append("")
    lines.append('[node name="WaterBuilding005" type="Node3D"]')
    lines.append('script = ExtResource("structure")')
    lines.append('asset_id = "%s"' % ASSET_ID)
    lines.append('role = "ordinary_building"')
    lines.append('metadata/asset_id = "%s"' % ASSET_ID)
    lines.append('metadata/display_number = "005"')
    lines.append('metadata/label = "小镇建筑05"')
    lines.append('metadata/asset_version = "%s"' % manifest["version"])
    lines.append('metadata/building_class = "above_water"')
    lines.append('metadata/water_layer = "amphibious"')
    lines.append('metadata/water_layer_role = "entity"')
    lines.append('metadata/classification = "building/coastal_town_building"')
    lines.append('metadata/role = "visual_and_water_blocker_only"')
    lines.append('metadata/activity_role = "navigation_only"')
    lines.append('metadata/triangles = %d' % (parts["above_water"]["triangles"] + parts["underwater"]["triangles"]))
    lines.append('metadata/instances = %d' % (parts["above_water"]["meshes"] + parts["underwater"]["meshes"]))
    lines.append('metadata/interface_z_m = 0.0')
    lines.append('metadata/storey_pitch_above_m = 5.1')
    lines.append('metadata/storey_heights_below_m = "[9.3, 9.3, 9.3, 9.3, 9.3]"')
    lines.append('metadata/palette = "%s"' % PALETTE_RES)
    lines.append('metadata/license = "pending_user_reference_rights_review"')
    lines.append("")
    lines.append('[node name="Visual" type="Node3D" parent="."]')
    lines.append("")
    lines.append('[node name="Above" parent="Visual" instance=ExtResource("above")]')
    lines.append('metadata/asset_id = "%s-ABOVE"' % ASSET_ID)
    lines.append("")
    for name, roles in above_rows:
        if not roles:
            continue
        parent, _, leaf = name.rpartition("/")
        owner = "Visual/Above" + ("/" + parent if parent else "")
        lines.append('[node name="%s" parent="%s" index="0"]' % (leaf, owner))
        for surface, role in enumerate(roles):
            lines.append('surface_material_override/%d = ExtResource("m_%s")' % (surface, role))
        lines.append("cast_shadow = 1")
        lines.append("")
    lines.append('[node name="Underwater" parent="Visual" instance=ExtResource("under")]')
    lines.append('metadata/asset_id = "%s-UNDERWATER"' % ASSET_ID)
    lines.append("metadata/visual_only = true")
    lines.append("")
    for name, roles in under_rows:
        if not roles:
            continue
        parent, _, leaf = name.rpartition("/")
        owner = "Visual/Underwater" + ("/" + parent if parent else "")
        lines.append('[node name="%s" parent="%s" index="0"]' % (leaf, owner))
        for surface, role in enumerate(roles):
            lines.append('surface_material_override/%d = ExtResource("m_%s")' % (surface, role))
        lines.append("cast_shadow = 0")
        lines.append("")
    lines.append('[node name="Blockers" type="Node3D" parent="."]')
    lines.append('script = ExtResource("blocker")')
    lines.append('mode = "auto"')
    lines.append('target_path = NodePath("../Visual/Above")')
    lines.append("blocks_water = true")
    lines.append("cell = 0.4")
    lines.append("")
    lines.append('[node name="Hull" type="StaticBody3D" parent="."]')
    lines.append("collision_layer = 4096")
    lines.append("collision_mask = 0")
    lines.append("")
    lines.append('[node name="Platform" type="CollisionShape3D" parent="Hull"]')
    lines.append("transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, 1.0, %s)" % (hull_x, hull_z))
    lines.append('shape = SubResource("hull_box")')
    lines.append("")
    write(PREFAB, "\n".join(lines))

    print("[3/3] Main 摆位")
    text = MAIN.read_text(encoding="utf-8")
    if NODE_NAME in text:
        print("  已存在，跳过")
    else:
        anchor = '[node name="Interior" parent="World"'
        assert anchor in text, "找不到插入锚点"
        block = (
            '[node name="%s" parent="World/SeaStructures" instance=ExtResource("%s")]\n'
            'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)\n\n'
        ) % (NODE_NAME, "water_building_005", PLACE[0], PLACE[1], PLACE[2])
        ext = '[ext_resource type="PackedScene" path="res://scenes/facilities/water_building_005.tscn" id="water_building_005"]\n'
        # ext_resource 必须排在所有 [sub_resource]/[node] 之前
        first = re.search(r'^\[(sub_resource|node)', text, re.M)
        text = text[:first.start()] + ext + "\n" + text[first.start():]
        text = text.replace(anchor, block + anchor, 1)
        MAIN.write_text(text, encoding="utf-8")
        print("  -> main.tscn 已插入 %s @ %s" % (NODE_NAME, PLACE))
    print("完成")


if __name__ == "__main__":
    main()
