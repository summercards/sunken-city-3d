"""water_building_005 运行时接入登记：场景账本、源索引、运行资源、派生视图。

    python3 tools/blender/water_building_005/v001/register.py
"""
import hashlib
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
LEDGER = ROOT / "assets/registry/ledgers/scenes.json"
SOURCE_INDEX = ROOT / "assets/registry/current_source_index.json"
INVENTORY = ROOT / "assets/registry/runtime_resource_inventory.json"
VIEWS = ROOT / "assets/registry/views"
MANIFEST = ROOT / "art_source/scenes/water_building_005/v001/export/v001/export_manifest.json"

ASSET = "SEA-SCENE-WATER-BUILDING-005"
PALETTE_SRC = ROOT / "art_source/shared/palettes/sea_town_waterbuilding_8x8_512.png"
PALETTE_DST = ROOT / "godot/assets/textures/shared/sea_town_waterbuilding_8x8_512.png"
PALETTE_META = ROOT / "art_source/shared/palettes/sea_town_waterbuilding_8x8_512.json"
DATE = "2026-11-29"
DOC = "docs/development/2026-11-29_town_building_005_runtime.md"
PLACEMENT = (210.0, 1.12, 178.0)


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def load(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def dump(path: Path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main():
    manifest = load(MANIFEST)
    parts = manifest["parts"]
    above, under = parts["above_water"], parts["underwater"]

    # ---------- 1. 场景账本：三条主记录 ----------
    data = load(LEDGER)
    items = data["assets"]
    common = {
        "domain": "scenes",
        "suite": "water_building_005",
        "scope": "scene_local",
        "classification": {"category": "building", "subcategory": "coastal_town_building",
                           "display_number": "005"},
        "version": "v001",
        "source_revision": "v001",
        "origin": "bottom_center",
        "front_axis": "-Y",
        "material_roles": ["SEA_Glaze", "SEA_Glow", "SEA_Matte", "SEA_Metal"],
        "palette": "art_source/shared/palettes/sea_town_waterbuilding_8x8_512.png",
        "palette_sha256": sha256(PALETTE_SRC),
        "palette_note": "源内嵌色板另存为项目公共色板，未与既有 sea_cozy/timber/muted 混用",
        "license": "pending_user_reference_rights_review",
        "consumer_features": ["SEA-ASSET", "SEA-WORLD"],
        "verification": [DOC, "art_source/scenes/water_building_005/v001/export/v001/export_manifest.json"],
        "commercial_rights": "pending",
        "user_acceptance": "pending",
    }

    assembly = dict(common)
    assembly.update({
        "asset_id": ASSET,
        "name": "小镇建筑05",
        "category": "scene_assembly",
        "classification": {"category": "building", "subcategory": "coastal_town_building",
                           "display_number": "005"},
        "building_class": "above_water",
        "water_layer": "amphibious",
        "water_layer_role": "entity",
        "stage": "runtime_integrated_user_art_review_pending",
        "source": "art_source/scenes/water_building_005/v001/water_building_005_v001.blend",
        "source_sha256": "71c63456e5e5a0c7282a9ae5c94fd0db7e1bcb23e9a4611acd05c476b750c935",
        "manifest": "art_source/scenes/water_building_005/v001/asset_manifest.json",
        "runtime_path": "godot/scenes/facilities/water_building_005.tscn",
        "prefab": "godot/scenes/facilities/water_building_005.tscn",
        "component_count": 2,
        "instance_count": above["meshes"] + under["meshes"],
        "expanded_triangles": above["triangles"] + under["triangles"],
        "storey_pitch_above_m": 5.1,
        "storey_heights_below_m": [9.3, 9.3, 9.3, 9.3, 9.3],
        "interface_z_m": 0.0,
        "total_height_m": round(above["world_bounds_m"][1][2] - under["world_bounds_m"][0][2], 4),
        "world_bounds_m": [[min(above["world_bounds_m"][0][0], under["world_bounds_m"][0][0]),
                            min(above["world_bounds_m"][0][1], under["world_bounds_m"][0][1]),
                            under["world_bounds_m"][0][2]],
                           [max(above["world_bounds_m"][1][0], under["world_bounds_m"][1][0]),
                            max(above["world_bounds_m"][1][1], under["world_bounds_m"][1][1]),
                            above["world_bounds_m"][1][2]]],
        "collision": "no_actor_collision",
        "navigation": "boat_blocking_via_blocker_set_auto",
        "runtime": "passed_import_prefab_load_and_screenshot",
        "verification_pending": ["boat_route_end_to_end", "user_final_art_acceptance",
                                 "commercial_authorization", "performance_playtest"],
        "component_asset_ids": [ASSET + "-ABOVE", ASSET + "-UNDERWATER"],
        "note": "水上商住楼与五层水下基座的 Blender 制作总成。按共用 Z=0 接合，216 帧落装。"
                "运行时只做视觉与水面阻挡，不承担行走地面、泊位与交互。",
    })

    above_row = dict(common)
    above_row.update({
        "asset_id": ASSET + "-ABOVE",
        "name": "小镇建筑05·水上建筑",
        "category": "building",
        "building_class": "above_water",
        "water_layer": "surface",
        "water_layer_role": "part",
        "stage": "runtime_integrated_user_art_review_pending",
        "source": "art_source/scenes/water_building_005/v001/component_packages/above_water/water_building_005_above_water.blend",
        "source_sha256": "1b8cb9054975d1ec41f04f120d0e049df723f9ca924c712dbfe5e34eb26f2628",
        "manifest": "art_source/scenes/water_building_005/v001/component_packages/above_water/asset_manifest.json",
        "source_revision": "v002",
        "runtime_path": above["glb"],
        "runtime_sha256": above["glb_sha256"],
        "prefab": "godot/scenes/facilities/water_building_005.tscn#Visual/Above",
        "mesh_count": above["meshes"],
        "triangles": above["triangles"],
        "bounds_m": above["world_bounds_m"],
        "collision_responsibility": "water_blocker_only",
        "parent_asset_id": ASSET,
        "note": "首层商铺、二层住宅及浴厕、屋顶设施、外梯和临水平台。原始独立源，82 网格。",
    })

    under_row = dict(common)
    under_row.update({
        "asset_id": ASSET + "-UNDERWATER",
        "name": "小镇建筑05·水下底座",
        "category": "building",
        "building_class": "underwater",
        "water_layer": "submerged",
        "water_layer_role": "part",
        "stage": "runtime_integrated_user_art_review_pending",
        "source": "art_source/scenes/water_building_005/v001/component_packages/underwater/water_building_005_underwater.blend",
        "source_sha256": "3c9f5f4c9646250545cbb4151f235bb459fac6eccf28ba1159d8cff2dd0bb2d3",
        "manifest": "art_source/scenes/water_building_005/v001/component_packages/underwater/asset_manifest.json",
        "source_revision": "v004",
        "runtime_path": under["glb"],
        "runtime_sha256": under["glb_sha256"],
        "prefab": "godot/scenes/facilities/water_building_005.tscn#Visual/Underwater",
        "mesh_count": under["meshes"],
        "triangles": under["triangles"],
        "bounds_m": under["world_bounds_m"],
        "storey_heights_m": [9.3, 9.3, 9.3, 9.3, 9.3],
        "collision_responsibility": "visual_only",
        "collision": None,
        "parent_asset_id": ASSET,
        "parent_component_asset_ids": [],
        "child_component_asset_ids": [],
        "visual_only": True,
        "note": "五层各 9.30 米，连续混凝土墙柱楼板，真实门窗洞口及大块斜断面。仅观赏，不投影、不参与空间派生。",
    })

    by_id = {row["asset_id"]: row for row in items}
    for row in (assembly, above_row, under_row):
        by_id[row["asset_id"]] = row
    # 保持原顺序：已有条目原地替换，新条目追加到末尾
    rebuilt, seen = [], set()
    for row in items:
        key = row.get("asset_id")
        rebuilt.append(by_id[key])
        seen.add(key)
    for row in (assembly, above_row, under_row):
        if row["asset_id"] not in seen:
            rebuilt.append(row)
    data["assets"] = rebuilt
    dump(LEDGER, data)
    print("[ledger] 场景账本 %d 条" % len(rebuilt))

    # ---------- 2. 源索引 ----------
    index = load(SOURCE_INDEX)
    sources = [{"asset_id": ASSET,
                "source": "art_source/scenes/water_building_005/v001/water_building_005_v001.blend",
                "source_sha256": "71c63456e5e5a0c7282a9ae5c94fd0db7e1bcb23e9a4611acd05c476b750c935",
                "manifest": "art_source/scenes/water_building_005/v001/asset_manifest.json"},
               {"asset_id": ASSET + "-ABOVE",
                "source": "art_source/scenes/water_building_005/v001/component_packages/above_water/water_building_005_above_water.blend",
                "source_sha256": "1b8cb9054975d1ec41f04f120d0e049df723f9ca924c712dbfe5e34eb26f2628",
                "manifest": "art_source/scenes/water_building_005/v001/component_packages/above_water/asset_manifest.json"},
               {"asset_id": ASSET + "-UNDERWATER",
                "source": "art_source/scenes/water_building_005/v001/component_packages/underwater/water_building_005_underwater.blend",
                "source_sha256": "3c9f5f4c9646250545cbb4151f235bb459fac6eccf28ba1159d8cff2dd0bb2d3",
                "manifest": "art_source/scenes/water_building_005/v001/component_packages/underwater/asset_manifest.json"}]
    existing = {row["asset_id"] for row in index["sources"]}
    for row in sources:
        assert row["asset_id"] in existing, row["asset_id"]
    dump(SOURCE_INDEX, index)
    print("[source] 三条源已在上游索引中，保持不变")

    # ---------- 3. 运行资源清单 ----------
    inventory = load(INVENTORY)
    resources = inventory["resources"]
    paths = {row["path"] for row in resources}
    note = ("2026-11-29 小镇建筑05 运行时接入：色板、四档材质、两件 GLB 与预制体，"
            "水下部分登记为观赏视觉。导入与预制体加载通过；船舶航线与用户美术验收待验。")
    new = []
    targets = [
        ("art_source/shared/palettes/sea_town_waterbuilding_8x8_512.png", "source_media"),
        ("art_source/shared/palettes/sea_town_waterbuilding_8x8_512.json", "source_media"),
        ("godot/assets/textures/shared/sea_town_waterbuilding_8x8_512.png", "runtime_texture"),
        ("godot/assets/textures/shared/sea_town_waterbuilding_8x8_512.png.import", "runtime_import"),
        ("godot/assets/materials/water_building_005/matte.tres", "runtime_material"),
        ("godot/assets/materials/water_building_005/metal.tres", "runtime_material"),
        ("godot/assets/materials/water_building_005/gloss.tres", "runtime_material"),
        ("godot/assets/materials/water_building_005/emission.tres", "runtime_material"),
        (above["glb"], "runtime_model"),
        (above["glb"] + ".import", "runtime_import"),
        (under["glb"], "runtime_model"),
        (under["glb"] + ".import", "runtime_import"),
        ("godot/scenes/facilities/water_building_005.tscn", "runtime_prefab"),
        ("tools/blender/water_building_005/v001/plan.py", "pipeline"),
        ("tools/blender/water_building_005/v001/export.py", "pipeline"),
        ("tools/godot/water_building_005_import.py", "pipeline"),
        ("godot/tools/dump_glb_surfaces.gd", "pipeline"),
        ("art_source/scenes/water_building_005/v001/export/v001/export_manifest.json", "evidence"),
        (above["derived"], "derived_source"),
        (under["derived"], "derived_source"),
    ]
    for rel, role in targets:
        path = ROOT / rel
        assert path.is_file(), rel
        row = {"path": rel,
               "sha256": sha256(path),
               "bytes": path.stat().st_size,
               "asset_id": ASSET if role in ("runtime_model", "runtime_prefab") else None,
               "owner": "SEA-ASSET",
               "status": "runtime_integrated_20261129",
               "audit_note": note,
               "resource_role": role}
        new.append(row)
        paths.add(rel)
    # 已存在同名条目就地替换，其余追加
    clean = [row for row in resources if row["path"] not in {n["path"] for n in new}]
    clean.extend(new)
    inventory["resources"] = clean
    dump(INVENTORY, inventory)
    print("[inventory] 运行资源 %d 条（新增/更新 %d）" % (len(clean), len(new)))

    # ---------- 4. 派生视图 ----------
    for cls, view in (("above_water", "buildings_above_water.json"),
                      ("underwater", "buildings_underwater.json")):
        path = VIEWS / view
        data_view = load(path)
        expected = [row["asset_id"] for row in data["assets"] if row.get("building_class") == cls]
        if data_view["asset_ids"] != expected:
            data_view["asset_ids"] = expected
            dump(path, data_view)
            print("[view] %s 重算 %d 条" % (view, len(expected)))
        else:
            print("[view] %s 已一致 %d 条" % (view, len(expected)))


if __name__ == "__main__":
    main()
