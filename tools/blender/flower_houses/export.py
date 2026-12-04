"""把三套花屋的「参考装配」导出为 Godot GLB。

    Blender --background --factory-startup --python tools/blender/flower_houses/export.py

三套源的结构相同：
  组件母版_建筑与花草  ——  所有零件的原点是叠在原点上的（只用于编辑）
  <套件>_参考装配      ——  用集合实例把零件摆成房子（真正的成品在这里）

所以导出必须从参考装配场景取，把每个集合实例的世界变换烘进网格，再合并。

与 water_building_005 的 export.py 相比，这里多两步：
  1. 递归展开集合实例（含嵌套），得到 (网格, 世界矩阵) 列表；
  2. 合并成一个网格，材质槽保留 4 个角色，供 Godot 端按槽覆盖材质。
"""
import hashlib
import json
import os
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = str(Path(__file__).resolve().parents[3])

SUITES = {
    "solar_flower_house": {
        "blend": "art_source/scenes/solar_flower_house/v004/solar_flower_house.blend",
        "version": "v004",
        "asset_id": "SEA-SCENE-SOLAR-FLOWER-HOUSE",
        "label": "太阳能花屋参考装配",
    },
    "tropical_flower_house": {
        "blend": "art_source/scenes/tropical_flower_house/v001/tropical_flower_house.blend",
        "version": "v001",
        "asset_id": "SEA-SCENE-TFH-ASSEMBLY",
        "label": "饱满卡通热带花屋",
    },
    "pastel_flower_harbor": {
        "blend": "art_source/scenes/pastel_flower_harbor/v001/pastel_flower_harbor.blend",
        "version": "v001",
        "asset_id": "SEA-SCENE-PFH-ASSEMBLY",
        "label": "清新错层花屋码头",
    },
}

ROLE_BY_MATERIAL = {
    "SEA_Matte": "matte",
    "SEA_Gloss": "gloss",
    "SEA_Metal": "metal",
    "SEA_Emission": "emission",
}
MAX_DISPLAY_DIM = 50.0  # 展示地面/背景板 200×200，按尺寸剔除


def digest(path):
    return hashlib.sha256(open(path, "rb").read()).hexdigest()


def is_display(obj):
    if any("展示" in c.name for c in obj.users_collection):
        return True
    return max(obj.dimensions) > MAX_DISPLAY_DIM


def expand(objs, base, depth, out):
    """递归展开集合实例，就地复制网格并把世界矩阵烘进去。

    必须在删除原对象之前复制：源集合里的网格被多个实例共享，直接记引用会在清场后失效
    （2026-11-30 首次试跑就是 ReferenceError: StructRNA of type Object has been removed）。
    """
    if depth > 8:
        raise SystemExit("集合实例嵌套过深")
    for o in objs:
        if o.instance_type == "COLLECTION" and o.instance_collection is not None:
            expand(list(o.instance_collection.all_objects), base @ o.matrix_world, depth + 1, out)
        elif o.type == "MESH" and not is_display(o):
            mat = base @ o.matrix_world
            if mat.determinant() <= 0:
                raise SystemExit("负行列式会翻转绕序：%s" % o.name)
            data = o.data.copy()
            data.transform(mat)
            data.update()
            out.append((o.name, data))


def build(key, cfg):
    bpy.ops.wm.open_mainfile(filepath=os.path.join(ROOT, cfg["blend"]))
    scene = next((s for s in bpy.data.scenes if "参考装配" in s.name), None)
    if scene is None:
        raise SystemExit("找不到参考装配场景：%s" % [s.name for s in bpy.data.scenes])
    bpy.context.window.scene = scene
    bpy.context.view_layer.update()

    # 1) 展开实例
    pairs = []
    for obj in list(scene.objects):
        if obj.instance_type == "COLLECTION" and obj.instance_collection is not None:
            expand(list(obj.instance_collection.all_objects), obj.matrix_world, 1, pairs)
        elif obj.type == "MESH" and not obj.hide_render and not is_display(obj):
            mat = obj.matrix_world
            if mat.determinant() <= 0:
                raise SystemExit("负行列式会翻转绕序：%s" % obj.name)
            data = obj.data.copy()
            data.transform(mat)
            data.update()
            pairs.append((obj.name, data))
    print("[%s] 展开 %d 个网格实例" % (key, len(pairs)))
    if not pairs:
        raise SystemExit("没有可导出的网格")

    # 2) 清场，逐个烘成真实网格
    target = bpy.data.collections.new("EXPORT")
    scene.collection.children.link(target)
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)

    made = []
    for name, data in pairs:
        me = bpy.data.objects.new(name, data)
        target.objects.link(me)
        made.append(me)

    # 3) 合并成一个网格（材质槽合并，保留 4 个角色）
    bpy.ops.object.select_all(action="DESELECT")
    for me in made:
        me.select_set(True)
    bpy.context.view_layer.objects.active = made[0]
    bpy.ops.object.join()
    body = bpy.context.object
    body.name = "body"
    body.data.name = key + "_mesh"
    # glTF 的根节点名取自场景名，对象名取自网格对象；都改干净，
    # 否则标签里会出现「热带花屋_参考装配 / 太阳能花屋_参考装配」这类源名（pastel 尤其误导）。
    scene.name = key

    # 4) 三角化
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.to_mesh(body.data)
    bm.free()
    body.data.update()

    # 5) 统计与自检
    body.data.calc_loop_triangles()
    tris = len(body.data.loop_triangles)
    lo = Vector((1e9,) * 3)
    hi = Vector((-1e9,) * 3)
    for v in body.data.vertices:
        for i in range(3):
            lo[i] = min(lo[i], v.co[i])
            hi[i] = max(hi[i], v.co[i])
    slots = []
    used = {p.material_index for p in body.data.polygons}
    for i, m in enumerate(body.data.materials):
        if i not in used:
            continue
        role = ROLE_BY_MATERIAL.get(m.name.split(".")[0])
        if role is None:
            raise SystemExit("未知材质：%s" % m.name)
        slots.append({"index": i, "role": role, "material": m.name})

    uv_names = [l.name for l in body.data.uv_layers]
    if uv_names != ["PaletteUV"]:
        raise SystemExit("UV 层不符合约定：%s" % uv_names)
    # PaletteUV 每格留 1/8 安全边
    uv = body.data.uv_layers[0]
    bad = checked = 0
    for poly in body.data.polygons:
        if poly.index % 17:
            continue
        for li in poly.loop_indices:
            u, v = uv.data[li].uv
            col, row = int(u * 8), int(v * 8)
            ok = (col + .125 <= u * 8 <= col + .875) and (row + .125 <= v * 8 <= row + .875)
            bad += 0 if ok else 1
            checked += 1
    if bad:
        raise SystemExit("PaletteUV 出格 %d/%d" % (bad, checked))
    print("[%s] %d 三角面 / 材质槽 %s / UV 抽样 %d 全在格内" % (
        key, tris, [s["role"] for s in slots], checked))
    print("[%s] bounds %s → %s  尺寸 %s" % (
        key, [round(v, 3) for v in lo], [round(v, 3) for v in hi],
        [round(hi[i] - lo[i], 2) for i in range(3)]))

    # 6) 导出
    out_dir = os.path.join(ROOT, "godot/assets/models/facilities", key)
    os.makedirs(out_dir, exist_ok=True)
    glb = os.path.join(out_dir, key + ".glb")
    bpy.ops.export_scene.gltf(
        filepath=glb,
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
    print("[%s] GLB → %s (%.2f MB)" % (key, glb.replace(ROOT + "/", ""), os.path.getsize(glb) / 1e6))

    return {
        "key": key,
        "asset_id": cfg["asset_id"],
        "label": cfg["label"],
        "version": cfg["version"],
        "source": cfg["blend"],
        "source_sha256": digest(os.path.join(ROOT, cfg["blend"])),
        "glb": glb.replace(ROOT + "/", ""),
        "glb_sha256": digest(glb),
        "glb_bytes": os.path.getsize(glb),
        "instances": len(pairs),
        "triangles": tris,
        "bounds_min": [round(v, 4) for v in lo],
        "bounds_max": [round(v, 4) for v in hi],
        "size_m": [round(hi[i] - lo[i], 4) for i in range(3)],
        "material_slots": slots,
        "uv_layer": uv_names[0],
    }


def main():
    only = []
    if "--" in sys.argv:
        only = sys.argv[sys.argv.index("--") + 1:]
    results = {}
    for key, cfg in SUITES.items():
        if only and key not in only:
            continue
        results[key] = build(key, cfg)

    out = os.path.join(ROOT, "sea-work/tmp/flower_house_export.json")
    prev = json.load(open(out)) if os.path.isfile(out) else {}
    prev.update(results)
    with open(out, "w", encoding="utf-8") as f:
        json.dump(prev, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("[done] 清单 → sea-work/tmp/flower_house_export.json")


main()
