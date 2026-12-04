"""water_building_005 v001 导出计划：路径、集合名、材质角色、层高契约。"""
import hashlib
import json
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
SRC = ROOT / "art_source/scenes/water_building_005/v001"
WORK = Path(os.environ.get("SEA_WORK_ROOT", ROOT.parent / "sea-work")) / "water_building_005/v001"
EXPORT = SRC / "export/v001"
GLB_DIR = ROOT / "godot/assets/models/facilities/water_building_005"
PALETTE = ROOT / "art_source/shared/palettes/sea_town_waterbuilding_8x8_512.png"
PALETTE_META = PALETTE.with_suffix(".json")
ASSET_ID = "SEA-SCENE-WATER-BUILDING-005"
VERSION = "v001"

# Blender → Godot：Z 上 → Y 上，正面 -Y → -Z。glTF 导出默认 Y 上，此处只做断言。
UP = "Z"
FRONT = "-Y"

# 每件只有一个 GLB：水上建筑 + 水下底座。显示用剖视集合不进导出。
PARTS = {
    "above_water": {
        "asset_id": ASSET_ID + "-ABOVE",
        "blend": SRC / "component_packages/above_water/water_building_005_above_water.blend",
        "collections": ["A · 水上商住楼与平台"],
        "glb": GLB_DIR / "water_building_005_above_water.glb",
        "building_class": "above_water",
        "water_layer": "surface",
        "name": "小镇建筑05·水上建筑",
    },
    "underwater": {
        "asset_id": ASSET_ID + "-UNDERWATER",
        "blend": SRC / "component_packages/underwater/water_building_005_underwater.blend",
        "collections": ["B · 水下整体基座 004"],
        "glb": GLB_DIR / "water_building_005_underwater.glb",
        "building_class": "underwater",
        "water_layer": "submerged",
        "name": "小镇建筑05·水下底座",
    },
}

# 源材质名 → 项目材质角色（四档共用 sunny_palette 系列着色器）
ROLE_BY_MATERIAL = {
    "SEA_Matte": "matte",
    "SEA_Metal": "metal",
    "SEA_Glaze": "gloss",
    "SEA_Glow": "emission",
}

# 从源文件实测得到的层高契约（米），用于验收"比例正确"。
EXPECTED = {
    "above_water": {
        "world_bounds_min": [-9.5862, -6.699, 0.0],
        "world_bounds_max": [8.6864, 6.149, 15.7585],
        "floor_pitch_m": 5.1,
        "ground_deck_z_m": 2.008,
        "second_floor_z_m": 7.1,
        "roof_z_m": 11.315,
        "top_z_m": 15.7585,
        "meshes": 82,
    },
    "underwater": {
        "world_bounds_min": [-9.28, -8.035, -47.24],
        "world_bounds_max": [8.96, 5.19, 0.0],
        "storey_heights_m": [9.3, 9.3, 9.3, 9.3, 9.3],
        "meshes": 2,
    },
}
# 上下两件以 Z=0 水线对接；水上水面线、水下基座顶面都落在 0。
INTERFACE_Z_M = 0.0
# 项目水面标高（main.tscn World/Water 的 Y）
WATER_Y = 1.12


def digest(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def write_json(path: Path, value) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
