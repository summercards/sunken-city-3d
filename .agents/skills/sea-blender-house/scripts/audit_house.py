"""Read-only Blender background audit for the project's assembled house collections."""
import argparse
from collections import Counter
import json
import math
from pathlib import Path
import sys

import bpy


def options():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", action="append", help="Exact assembly collection. Repeat for more roots.")
    parser.add_argument("--atlas", type=int, help="Check render UV and image resolution, e.g. 1024.")
    parser.add_argument("--grid", type=int, default=1, help="Equal cells per side, e.g. 4.")
    parser.add_argument("--pad", type=int, default=0, help="Inset in pixels per cell edge.")
    parser.add_argument("--pbr", action="store_true", help="Check direct Principled atlas connections.")
    parser.add_argument("--animation", action="store_true", help="Sample assembly transforms on every frame.")
    parser.add_argument("--report", type=Path, help="New JSON file. Existing files are never replaced.")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    if not bpy.app.background:
        parser.error("Use a separate Blender background process.")
    if args.atlas is None and (args.grid != 1 or args.pad or args.pbr):
        parser.error("--grid, --pad and --pbr require --atlas")
    if args.atlas is not None and (args.grid < 1 or args.atlas % args.grid or
                                  args.pad < 0 or args.atlas <= 2 * args.pad * args.grid):
        parser.error("Invalid atlas, grid or inset")
    return args


def uv_errors(mesh, args):
    layer = next((uv for uv in mesh.uv_layers if uv.active_render), None)
    if not layer or not mesh.polygons:
        return {"no_render_uv_or_faces": 1}
    cell = args.atlas // args.grid
    epsilon = 0.0001  # tolerate roundoff in pixel space
    bad = Counter()
    examples = []
    for face in mesh.polygons:
        coords = [layer.uv[i].vector for i in face.loop_indices]
        issue = None
        for axis in (0, 1):
            values = [v[axis] * args.atlas for v in coords]
            if not all(map(math.isfinite, values)):
                issue = "nonfinite"
                break
            lo, hi = min(values), max(values)
            if lo < -epsilon or hi > args.atlas + epsilon:
                issue = "outside"
                break
            k = min(args.grid - 1, max(0, math.floor((lo + hi) / (2 * cell))))
            margin = min(lo - k * cell, (k + 1) * cell - hi)
            if margin < -epsilon:
                issue = "cross_cell"
            elif margin < args.pad - epsilon and not issue:
                issue = "inset"
        if issue:
            bad[issue] += 1
            if len(examples) < 5:
                examples.append(face.index)
    return {**bad, "example_face_indices": examples} if bad else {}


def source(node, socket):
    links = node.inputs[socket].links if node and socket in node.inputs else ()
    return links[0].from_node if links else None


def check_materials(objects, args, result):
    materials = set()
    problems = result["errors"]
    for obj in objects:
        for slot in {f.material_index for f in obj.data.polygons}:
            mat = obj.material_slots[slot].material if slot < len(obj.material_slots) else None
            if mat:
                materials.add(mat)
            else:
                problems.append(f"{obj.name}: missing material slot {slot}")
    required = {"Base Color", "Normal", "Metallic", "Roughness"}
    base_images = set()
    full = False
    result["materials"] = {}
    for mat in sorted(materials, key=lambda m: m.name):
        nodes = mat.node_tree.nodes if mat.node_tree else []
        out = next((n for n in nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output), None)
        shader = source(out, "Surface")
        if not shader or shader.type != "BSDF_PRINCIPLED":
            problems.append(f"{mat.name}: expected direct Principled BSDF, review custom shader manually")
            continue
        channels = {}
        for channel in sorted(required):
            node = source(shader, channel)
            if channel == "Normal":
                node = source(node, "Color") if node and node.type == "NORMAL_MAP" and node.space == "TANGENT" else None
            if not node or node.type != "TEX_IMAGE" or not node.image:
                continue
            im = node.image
            channels[channel] = im.name
            if channel == "Base Color":
                base_images.add(im.as_pointer())
            expected = "sRGB" if channel == "Base Color" else "Non-Color"
            if tuple(im.size) != (args.atlas, args.atlas) or im.colorspace_settings.name != expected:
                problems.append(f"{mat.name}: {channel} needs {args.atlas}px square {expected} image")
        result["materials"][mat.name] = channels
        if not {"Base Color", "Normal"} <= channels.keys():
            problems.append(f"{mat.name}: missing base atlas or tangent normal")
        if required <= channels.keys():
            full = True
        elif not shader.inputs["Emission Color"].is_linked:
            result["review"].append(f"{mat.name}: check missing direct metal/roughness maps")
    if not full or len(base_images) != 1:
        problems.append("Expected one shared base atlas and a full four-map Principled material")


def render_candidates(layer):
    # A mesh can be linked through more than one collection path.
    if layer.exclude or layer.collection.hide_render:
        return set()
    objects = set(layer.collection.objects)
    for child in layer.children:
        objects.update(render_candidates(child))
    return objects


def timeline(scene, objects, result):
    first, last = scene.frame_start, scene.frame_end
    markers = sorted((m.frame, m.name) for m in scene.timeline_markers)
    # Record actual evaluated matrices, including parent motion. Hidden transforms do not count.
    previous, appeared, moved, mismatch = {}, {}, set(), set()
    last_change = first
    samples = {}
    for frame in range(first, last + 1):
        scene.frame_set(frame)
        candidates = render_candidates(bpy.context.view_layer.layer_collection)
        current = {}
        for obj in objects:
            rendered = obj in candidates and not obj.hide_render
            if bool(obj.visible_get()) != rendered:
                mismatch.add(obj.name)
            if not rendered:
                continue
            mat = obj.matrix_world
            if abs(mat.to_3x3().determinant()) < 1e-10:
                continue
            state = tuple(round(v, 6) for row in mat for v in row)
            current[obj.name] = state
            appeared.setdefault(obj.name, frame)
            if obj.name in previous and previous[obj.name] != state:
                moved.add(obj.name)
        if current != previous:
            last_change = frame
        if frame in (first, last) or any(f == frame for f, _ in markers):
            samples[frame] = len(current)
        previous = current
    unseen = sorted({o.name for o in objects} - previous.keys())
    result["timeline"] = {
        "start": first, "end": last, "fps": scene.render.fps / scene.render.fps_base,
        "markers": markers, "render_enabled_counts": samples, "last_change": last_change,
        "hold_after_change": last - last_change, "moving_meshes": len(moved),
        "first_appearance_counts": dict(sorted(Counter(appeared.values()).items())),
        "no_visible_motion": sorted({o.name for o in objects} - moved),
        "missing_at_end": unseen, "viewport_render_mismatch": sorted(mismatch),
    }
    if not moved or len(set(appeared.values())) < 2:
        result["errors"].append("No staggered construction with visible transform motion detected")
    if unseen:
        result["errors"].append(f"{len(unseen)} assembly meshes missing at final frame")
    if len(moved) < len(objects) or mismatch:
        result["review"].append("Review static meshes and viewport/render differences in timeline")
    if last_change == last:
        result["review"].append("No stable hold after last motion")
    for frame, name in markers:
        if "完工" in name and frame < last_change:
            result["review"].append(f"{name} at {frame} precedes last assembly change at {last_change}")


def main():
    args = options()
    scene = bpy.context.scene
    roots = args.root or ["01_房子结构", "02_室内装饰", "03_户外装饰"]
    active = {c.name: c for c in scene.collection.children_recursive}
    result = {"scene": scene.name, "roots": {}, "errors": [], "review": []}
    objects = set()
    for name in roots:
        if name not in active:
            result["errors"].append(f"Collection absent from scene: {name}")
            continue
        meshes = {o for o in active[name].all_objects if o.type == "MESH"}
        result["roots"][name] = len(meshes)
        objects.update(meshes)
    result["assembly_meshes"] = len(objects)
    if not objects:
        result["errors"].append("No assembly meshes")
    if objects and args.animation:
        timeline(scene, objects, result)
    if args.atlas and objects:
        result["uv_errors"] = {}
        for mesh in sorted({o.data for o in objects}, key=lambda m: m.name):
            bad = uv_errors(mesh, args)
            if bad:
                result["uv_errors"][mesh.name] = bad
        if result["uv_errors"]:
            result["errors"].append(f"UV errors in {len(result['uv_errors'])} mesh data blocks")
        if args.pbr:
            check_materials(objects, args, result)
    candidates = render_candidates(bpy.context.view_layer.layer_collection)
    for name in ("04_部件拆解样本库", "05_建造阶段过程拆解"):
        if name in active and any(o in candidates and not o.hide_render for o in active[name].all_objects):
            result["review"].append(f"Check camera for render-enabled auxiliary collection: {name}")
    output = json.dumps(result, ensure_ascii=False, indent=2)
    if args.report:
        with args.report.open("x", encoding="utf-8") as file:
            file.write(output + "\n")
    print(output)
    if result["errors"]:
        raise RuntimeError("Assembly audit failed. See errors above.")


if __name__ == "__main__":
    main()
