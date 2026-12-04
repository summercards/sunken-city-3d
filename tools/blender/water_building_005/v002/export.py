"""导出 water_building_005 v002：色板入库、派生 Blender、GLB、导出清单。

    Blender --background --factory-startup --python tools/blender/water_building_005/v002/export.py

与 v001 的差别只有两处（v002 改了建模规则，结构没变）：
  1. v002 把零件按 01..37 号集合重新分组，不再有一个「A · 水上商住楼与平台」总集合，
     所以改成「取场景 01 里的全部网格」；
  2. v002 带 216 帧落装动画（水上）与 38 帧（水下），必须先把帧定到落装帧再烘变换，
     否则量到的包围盒和落装姿态对不上。

其余流程沿用 v001：色板另存 → 烘父级变换 → 三角化 → 校验 UV → 导 GLB（不内嵌贴图）。
"""
import json
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).resolve().parent))
from plan import (EXPECTED, EXPORT, GLB_DIR, INTERFACE_Z_M, PALETTE, PALETTE_META,
                  PARTS, ROLE_BY_MATERIAL, ROOT, VERSION, WATER_Y, digest, write_json)

TOL = 1.0e-3


def srgb_from_linear(value: float) -> int:
    if value <= 0.0031308:
        encoded = value * 12.92
    else:
        encoded = 1.055 * (value ** (1 / 2.4)) - 0.055
    return max(0, min(255, int(round(encoded * 255))))


def extract_palette():
    """源色板是内嵌的 512² 8×8 色板；另存为项目公共色板并写格子元数据。"""
    bpy.ops.wm.open_mainfile(filepath=str(PARTS["above_water"]["blend"]))
    image = next(i for i in bpy.data.images if i.size[0] == 512 and i.size[1] == 512)
    if image.packed_file is not None:
        PALETTE.parent.mkdir(parents=True, exist_ok=True)
        image.filepath_raw = str(PALETTE)
        image.file_format = "PNG"
        image.save()
    else:
        print("[palette] 源内嵌色板未找到打包数据，沿用既有公共色板")

    width, height = image.size
    pixels = np.array(image.pixels[:], dtype=np.float32).reshape(height, width, 4)
    pixels = pixels[::-1]  # Blender 像素原点在左下；元数据按行从上到下
    step = width // 8
    cells, seen_name = [], set()
    for row in range(8):
        for column in range(8):
            y = row * step + step // 2
            x = column * step + step // 2
            r, g, b = (srgb_from_linear(float(v)) for v in pixels[y, x, :3])
            hex_value = "#%02X%02X%02X" % (r, g, b)
            name = "cell_%d_%d" % (row, column)
            suffix = 2
            while name in seen_name:
                name = "cell_%d_%d_%d" % (row, column, suffix)
                suffix += 1
            seen_name.add(name)
            cells.append({"name": name, "hex": hex_value, "row": row, "column": column})
    meta = {
        "schema": "sea.palette",
        "size_px": 512,
        "grid": [8, 8],
        "row_origin": "top",
        "sampling": "Closest",
        "uv_layer": "PaletteUV",
        "source_image": "海巷小镇 · 8×8 色板（内嵌于 water_building_005 v002 源文件）",
        "cells": cells,
    }
    write_json(PALETTE_META, meta)
    print("[palette] %s  %d 个格子" % (PALETTE.name, len(cells)))
    return {"png": str(PALETTE.relative_to(ROOT)), "png_sha256": digest(PALETTE),
            "cells": len(cells), "size_px": [width, height]}


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mesh_objects():
    return [o for o in bpy.data.objects if o.type == "MESH"]


def keep_scene(prefix: str, frame: int):
    """只留目标场景的网格。

    先把帧定到落装帧：v002 的零件带 216/38 帧的落装动画，父级空物体的 transform
    在这一帧才等于成品姿态。定帧之后再烘 matrix_world，量到的包围盒才是落装后的。
    """
    scene = next((s for s in bpy.data.scenes if s.name.startswith(prefix)), None)
    if scene is None:
        raise SystemExit("找不到场景：%s，现有 %s" % (prefix, [s.name for s in bpy.data.scenes]))
    bpy.context.window.scene = scene
    scene.frame_set(frame)
    bpy.context.view_layer.update()

    keep_names = {o.name for o in scene.objects if o.type == "MESH"}
    kept = 0
    for obj in [o for o in bpy.data.objects if o.type == "MESH"]:
        if obj.name in keep_names:
            kept += 1
            continue
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.context.view_layer.update()
    print("[scene] %s 帧 %d，保留 %d 网格" % (scene.name, frame, kept))
    return kept


def drop_non_mesh():
    for obj in [o for o in bpy.data.objects if o.type != "MESH"]:
        bpy.data.objects.remove(obj, do_unlink=True)


def flatten_transforms():
    """把父级（落装空物体）的世界变换烘进网格数据。"""
    for obj in mesh_objects():
        if obj.data.users > 1:
            obj.data = obj.data.copy()
        matrix = obj.matrix_world.copy()
        if matrix.determinant() <= 0:
            raise SystemExit("负行列式会翻转绕序：%s" % obj.name)
        if not matrix.is_identity:
            obj.data.transform(matrix)
            obj.data.update()
        obj.parent = None
        obj.matrix_world = Matrix.Identity(4)
    drop_non_mesh()


def triangulate():
    total = 0
    for obj in mesh_objects():
        mesh = obj.data
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        total += len(mesh.polygons)
    return total


def bounds():
    low = [float("inf")] * 3
    high = [float("-inf")] * 3
    for obj in mesh_objects():
        for vertex in obj.data.vertices:
            for axis in range(3):
                low[axis] = min(low[axis], vertex.co[axis])
                high[axis] = max(high[axis], vertex.co[axis])
    return low, high


def material_roles():
    roles = []
    unknown = set()
    for obj in sorted(mesh_objects(), key=lambda o: o.name):
        slots = []
        used = {poly.material_index for poly in obj.data.polygons}
        for index, material in sorted(enumerate(obj.data.materials)):
            if index not in used or material is None:
                continue
            name = material.name.split(".")[0]
            if name not in ROLE_BY_MATERIAL:
                unknown.add("%s(%s)" % (name, obj.name))
                continue
            slots.append(ROLE_BY_MATERIAL[name])
        roles.append({"object": obj.name, "slots": slots})
    if unknown:
        raise SystemExit("未知材质角色：%s" % sorted(unknown)[:6])
    return roles


def uv_inside_cells(sample):
    """抽样核对 PaletteUV 落在格子安全区内（8×8，留 1/8 边）。"""
    checked = bad = 0
    for obj in mesh_objects():
        mesh = obj.data
        layer = mesh.uv_layers.active
        if layer is None:
            raise SystemExit("缺 UV 层：%s" % obj.name)
        if layer.name != "PaletteUV":
            raise SystemExit("UV 层名不是 PaletteUV：%s → %s" % (obj.name, layer.name))
        for index, polygon in enumerate(mesh.polygons):
            if sample and index % sample:
                continue
            for loop in polygon.loop_indices:
                u, v = layer.data[loop].uv
                col, row = int(u * 8), int(v * 8)
                if not (col + .125 <= u * 8 <= col + .875 and row + .125 <= v * 8 <= row + .875):
                    bad += 1
                checked += 1
    return checked, bad


def build(kind):
    part = PARTS[kind]
    clear()
    bpy.ops.wm.open_mainfile(filepath=str(part["blend"]))
    keep_scene(part["scene"], part["frame"])
    names = {o.name for o in mesh_objects()}
    assert names, kind
    flatten_transforms()
    polys = triangulate()
    low, high = bounds()
    print("[%s] %d 网格 / %d 三角面 / bounds %s → %s"
          % (kind, len(mesh_objects()), polys, [round(v, 4) for v in low], [round(v, 4) for v in high]))

    expected = EXPECTED[kind]
    assert len(mesh_objects()) == expected["meshes"], (kind, len(mesh_objects()), expected["meshes"])
    for axis in range(3):
        assert abs(low[axis] - expected["world_bounds_min"][axis]) < TOL, (kind, "min", axis, low[axis])
        assert abs(high[axis] - expected["world_bounds_max"][axis]) < TOL, (kind, "max", axis, high[axis])
    # 水线对接：水上件底面落在 0，水下件顶面落在 0。
    if kind == "above_water":
        assert abs(low[2] - INTERFACE_Z_M) < TOL, (kind, "水上件底面必须在 Z=0", low[2])
    else:
        assert abs(high[2] - INTERFACE_Z_M) < TOL, (kind, "水下件顶面必须在 Z=0", high[2])
        span = high[2] - low[2]
        assert abs(span - 47.24) < TOL, ("水下基座总深", span)

    roles = material_roles()
    checked, bad = uv_inside_cells(sample=17)
    assert bad == 0, (kind, "UV 出格", bad, checked)

    EXPORT.mkdir(parents=True, exist_ok=True)
    derived = EXPORT / ("water_building_005_%s_optimized_%s.blend" % (kind, VERSION))
    bpy.ops.wm.save_as_mainfile(filepath=str(derived), compress=True, relative_remap=False)

    part["glb"].parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(part["glb"]),
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_tangents=False,
        export_materials="EXPORT",
        export_image_format="NONE",
        export_animations=False,
        export_cameras=False,
        export_lights=False,
        export_extras=False,
        export_skins=False,
        export_morph=False,
    )
    print("[%s] GLB → %s (%.2f MB)" % (kind, part["glb"].relative_to(ROOT), part["glb"].stat().st_size / 1e6))
    return {
        "asset_id": part["asset_id"],
        "name": part["name"],
        "building_class": part["building_class"],
        "water_layer": part["water_layer"],
        "scene": part["scene"],
        "settled_frame": part["frame"],
        "source": str(part["blend"].relative_to(ROOT)),
        "source_sha256": digest(part["blend"]),
        "derived": str(derived.relative_to(ROOT)),
        "derived_sha256": digest(derived),
        "glb": str(part["glb"].relative_to(ROOT)),
        "glb_sha256": digest(part["glb"]),
        "glb_bytes": part["glb"].stat().st_size,
        "meshes": len(mesh_objects()),
        "triangles": polys,
        "world_bounds_m": [low, high],
        "uv_checked_loops": checked,
        "uv_outside_cells": bad,
        "material_slots": roles,
        "object_names": sorted(o.name for o in mesh_objects()),
    }


def main():
    palette = extract_palette()
    parts = {kind: build(kind) for kind in ("above_water", "underwater")}
    manifest = {
        "schema": "sea.scene.export_manifest",
        "asset_id": "SEA-SCENE-WATER-BUILDING-005",
        "version": VERSION,
        "date": "2026-11-30",
        "tool": "Blender glTF 2.0 (GLB, Y-up, 不内嵌贴图)",
        "coordinate_system": {"blender_up": "Z", "blender_front": "-Y", "unit": "m",
                              "godot_up": "Y", "godot_front": "-Z"},
        "interface_z_m": INTERFACE_Z_M,
        "water_y_m": WATER_Y,
        "palette": palette,
        "parts": parts,
        "expected": EXPECTED,
    }
    write_json(EXPORT / "export_manifest.json", manifest)
    print("[done] 导出清单 → %s" % (EXPORT / "export_manifest.json").relative_to(ROOT))


if __name__ == "__main__":
    main()
