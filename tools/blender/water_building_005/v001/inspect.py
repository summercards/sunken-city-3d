"""Inspect water_building_005 source blends without modifying them."""
import json
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path("/Users/zyq/work/sea")
CASES = {
    "above": ROOT / "art_source/scenes/water_building_005/v001/component_packages/above_water/water_building_005_above_water.blend",
    "under": ROOT / "art_source/scenes/water_building_005/v001/component_packages/underwater/water_building_005_underwater.blend",
    "assembly": ROOT / "art_source/scenes/water_building_005/v001/water_building_005_v001.blend",
}


def bounds(objs):
    pts = []
    for o in objs:
        if o.type != "MESH":
            continue
        for c in o.bound_box:
            pts.append(o.matrix_world @ Vector(c))
    if not pts:
        return None
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    return lo, hi


def report(path):
    bpy.ops.wm.open_mainfile(filepath=str(path))
    scene = bpy.context.scene
    out = {
        "file": str(path),
        "unit_system": scene.unit_settings.system,
        "unit_scale": scene.unit_settings.scale_length,
        "length_unit": scene.unit_settings.length_unit,
        "frame_range": [scene.frame_start, scene.frame_end],
        "fps": scene.render.fps,
        "collections": [],
    }
    for col in bpy.data.collections:
        objs = [o for o in col.all_objects if o.type == "MESH"]
        if not objs:
            out["collections"].append({"name": col.name, "meshes": 0})
            continue
        b = bounds(objs)
        tri = 0
        for o in objs:
            me = o.data
            me.calc_loop_triangles()
            tri += len(me.loop_triangles)
        out["collections"].append({
            "name": col.name,
            "meshes": len(objs),
            "triangles": tri,
            "bounds": [b[0], b[1]] if b else None,
            "objects": [o.name for o in objs[:6]],
        })
    mats = {}
    for m in bpy.data.materials:
        if not m.use_nodes:
            continue
        tex = [n for n in m.node_tree.nodes if n.type == "TEX_IMAGE"]
        mats[m.name] = {
            "role": m.get("semantic_role"),
            "images": [bpy.path.abspath(t.image.filepath) if t.image else None for t in tex],
            "interp": [t.interpolation for t in tex],
        }
    out["materials"] = mats
    uv_names = set()
    for o in bpy.data.objects:
        if o.type == "MESH":
            for uvl in o.data.uv_layers:
                uv_names.add(uvl.name)
    out["uv_layers"] = sorted(uv_names)
    all_mesh = [o for o in bpy.data.objects if o.type == "MESH"]
    b = bounds(all_mesh)
    out["all_mesh_bounds"] = [b[0], b[1]] if b else None
    out["all_mesh_count"] = len(all_mesh)
    return out


if __name__ == "__main__":
    result = {k: report(v) for k, v in CASES.items()}
    dest = Path("/Users/zyq/work/sea/sea-work/tmp/wb005_inspect.json")
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
    print("WROTE", dest)
