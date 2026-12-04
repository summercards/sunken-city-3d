"""Reopen each editable source package and export independent visual GLBs."""

import json
import math
from pathlib import Path
import struct
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from plan import END, FPS, LEDGER, MAIN, PALETTE, ROOT, SOURCE, VERSION, WORK, digest, write_json


ROLES = {"SEA_Matte", "SEA_Metal", "SEA_Gloss", "SEA_Emission"}
OUTPUT = WORK / "exchange"


def isolate(collections, label):
    scene = bpy.data.scenes.new(label)
    bpy.context.window.scene = scene
    for collection in collections:
        scene.collection.children.link(collection)
    for old_scene in list(bpy.data.scenes):
        if scene != old_scene:
            bpy.data.scenes.remove(old_scene)
    for collection in list(bpy.data.collections):
        if collection.name not in scene.collection.children:
            collection.use_fake_user = False
    bpy.data.orphans_purge(do_recursive=True)
    bpy.context.view_layer.update()
    scene.unit_settings.system = "METRIC"
    return scene


def check_mesh(mesh, identity, report):
    assert mesh.type == "MESH" and mesh.matrix_basis == identity and mesh.parent is None, mesh.name
    data = mesh.data
    assert data.polygons and data.uv_layers.active is not None, mesh.name
    uv = data.uv_layers.active
    assert uv.name == "PaletteUV" and uv.active_render, mesh.name
    assert len(data.uv_layers) == 1, mesh.name
    for material in data.materials:
        assert material.name in ROLES and material.use_nodes, material.name
        texture = next(node for node in material.node_tree.nodes if node.type == "TEX_IMAGE")
        assert texture.image and not texture.image.packed_file, material.name
        path = bpy.path.abspath(texture.image.filepath, library=texture.image.library)
        assert Path(path).resolve() == PALETTE, path
        assert texture.interpolation == "Closest" and texture.inputs["Vector"].links[0].from_node.uv_map == "PaletteUV"
    for polygon in data.polygons:
        points = [uv.data[index].uv for index in polygon.loop_indices]
        col, row = (int(coordinate * 8) for coordinate in points[0])
        assert all(col + .125 <= u * 8 <= col + .875 and row + .125 <= v * 8 <= row + .875
                   for u, v in points), (mesh.name, polygon.index)
        area = sum(a.x * b.y - a.y * b.x for a, b in zip(points, points[1:] + points[:1]))
        assert abs(area) > 1e-7 and polygon.area > 1e-9, (mesh.name, polygon.index)
    report["source_faces"] += len(data.polygons)


def package_source(row):
    key = row["key"]
    source_path = SOURCE / "component_packages" / key / f"{key}.blend"
    source_path.parent.mkdir(parents=True, exist_ok=True)
    collection = bpy.data.collections[row["collection"]]
    isolate([collection], f"组件 | {row['name']}")
    bpy.ops.wm.save_as_mainfile(filepath=str(source_path), compress=True, relative_remap=True)
    bpy.ops.wm.open_mainfile(filepath=str(source_path))
    collection = bpy.context.scene.collection.children[0]
    assert len(bpy.context.scene.collection.children) == 1, key
    assert collection.instance_offset.length < 1e-6 and collection.objects, key
    meshes = list(collection.objects)
    assert {obj.name for obj in bpy.data.objects} == {obj.name for obj in meshes}, key
    vertices = [vertex.co for obj in meshes for vertex in obj.data.vertices]
    for axis in range(3):
        low = min(vertex[axis] for vertex in vertices)
        high = max(vertex[axis] for vertex in vertices)
        assert abs(low + high if axis < 2 else low) < 1e-4, (key, axis, low, high)
    result = {"source": str(source_path.relative_to(ROOT)), "source_sha256": digest(source_path),
              "source_faces": 0, "mesh_objects": len(meshes)}
    identity = Matrix.Identity(4)
    for obj in meshes:
        check_mesh(obj, identity, result)
    bpy.ops.wm.open_mainfile(filepath=str(MAIN))
    return result


def bake_mesh(obj, depsgraph):
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph), preserve_all_data_layers=True,
                                          depsgraph=depsgraph)
    bmesh_data = bmesh.new()
    bmesh_data.from_mesh(mesh)
    bmesh.ops.dissolve_degenerate(bmesh_data, dist=.000001, edges=list(bmesh_data.edges))
    bmesh.ops.triangulate(bmesh_data, faces=list(bmesh_data.faces))
    bmesh_data.to_mesh(mesh)
    bmesh_data.free()
    obj.modifiers.clear()
    obj.data = mesh
    mesh.calc_loop_triangles()
    return len(mesh.loop_triangles)


def audit_assembly(layout):
    scene = bpy.context.scene
    assert (scene.frame_start, scene.frame_end, scene.frame_current, scene.render.fps) == (1, END, END, FPS)
    instances = {obj.name:obj for obj in scene.objects if obj.instance_type == "COLLECTION"}
    rows = {row["name"]:row for row in layout["instances"]}
    assert instances.keys() == rows.keys()
    for name, point in layout["markers"].items():
        marker = scene.objects[name]
        assert (marker.matrix_world.translation - Vector(point)).length < 1e-4, name
        if name.startswith("Dock/"):
            assert marker.parent == scene.objects[layout["dock_interface"]["owner"]], name
    for mode, prefix in (("street","02 "),("home","03 ")):
        section = next(item for item in bpy.data.scenes if item.name.startswith(prefix))
        actual = {obj["placement_id"]:obj for obj in section.objects if obj.instance_type=="COLLECTION"}
        expected = {row["placement_id"]:row for row in rows.values() if mode in row["section_visible"]}
        assert actual.keys() == expected.keys(), mode
        for key,obj in actual.items():
            assert (obj.location-Vector(expected[key]["location"])).length < 1e-4, key
            assert obj.animation_data is None, key

    frames = (1,40,78,114,155,185,END)
    settled = []
    for frame in frames:
        scene.frame_set(frame)
        count = 0
        for name,obj in instances.items():
            row = rows[name]
            start, hit, rest = row["frame_keys"]
            final = Vector(row["location"])
            delta = obj.location-final
            assert obj.instance_collection["asset_id"]==row["asset_id"], name
            assert obj.animation_data.action.name.startswith("construction |"), name
            assert (Vector(obj.rotation_euler)-Vector(tuple(map(math.radians,row["rotation_euler_deg"])))).length < 1e-4, name
            assert start < hit < rest <= END, name
            assert abs(delta.x)+abs(delta.y)<1e-4 and delta.z>=-1e-4, (name,frame)
            if frame==1:
                assert abs(delta.z-row["drop_height_m"])<1e-4 and obj.scale.length<.01, name
            if frame>=rest:
                assert delta.length<1e-4 and (obj.scale-Vector(row["scale"])).length<1e-4, name
                count+=1
        settled.append(count)
    assert settled[0]==0 and settled[-1]==len(rows) and len(set(settled))>=4, settled
    return {"frames":list(frames),"settled_counts":settled}


def prepare_exchange(row, result):
    key = row["key"]
    collection = bpy.data.collections[row["collection"]]
    isolate([collection], "逐件交换导出")
    depsgraph = bpy.context.evaluated_depsgraph_get()
    count = sum(bake_mesh(obj, depsgraph) for obj in collection.objects)
    assert count <= row["triangle_budget"], (key,count,row["triangle_budget"])
    result["triangles"] = count
    for material in bpy.data.materials:
        material.use_nodes = False
    for image in list(bpy.data.images):
        bpy.data.images.remove(image, do_unlink=True)
    path = OUTPUT / "optimized" / f"{key}_optimized.blend"
    path.parent.mkdir(exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(path),compress=True)
    bpy.ops.wm.open_mainfile(filepath=str(path))
    result.update(optimized_blend=str(path.relative_to(OUTPUT)),optimized_sha256=digest(path))


def export_component(row):
    collection = bpy.data.collections[row["collection"]]
    bpy.ops.object.select_all(action="DESELECT")
    for obj in collection.objects:
        obj.select_set(True)
    path = OUTPUT / f"{row['key']}.glb"
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                              export_yup=True, export_animations=False, export_cameras=False,
                              export_lights=False, export_image_format="NONE", export_texcoords=True)
    binary = path.read_bytes()
    magic, version, length = struct.unpack_from("<4sII", binary)
    assert magic == b"glTF" and version == 2 and length == len(binary), path
    chunk_length = struct.unpack_from("<I", binary, 12)[0]
    payload = json.loads(binary[20:20 + chunk_length])
    assert not payload.get("images") and not payload.get("textures"), path
    assert payload["meshes"] and all("TEXCOORD_0" in primitive["attributes"] for mesh in payload["meshes"]
                                     for primitive in mesh["primitives"]), path
    assert {material["name"] for material in payload["materials"]} <= ROLES, path
    return {"glb_filename": path.name, "glb_sha256": digest(path)}


def main():
    assert bpy.app.background and Path(bpy.data.filepath).resolve() == MAIN, bpy.data.filepath
    bpy.context.preferences.filepaths.save_version = 0
    OUTPUT.mkdir(parents=True, exist_ok=True)
    layout = json.loads((SOURCE / "component_instances.json").read_text())
    rows = layout["components"]
    source_hash = digest(MAIN)
    animation = audit_assembly(layout)
    results = {row["key"]: package_source(row) for row in rows}
    for row in rows:
        result = results[row["key"]]
        prepare_exchange(row, result)
        result.update(export_component(row))
        bpy.ops.wm.open_mainfile(filepath=str(MAIN))
        manifest = {**row, **result}
        manifest.update(version=VERSION, stage="source_verified_exported", runtime_status="pending_godot_import",
                        palette=str(PALETTE.relative_to(ROOT)), asset_ledger=f"{LEDGER}#{row['asset_id']}")
        write_json(SOURCE / "component_packages" / row["key"] / "asset_manifest.json", manifest)

    assert digest(MAIN) == source_hash, "Assembly changed during read-only packaging"
    triangles = sum(results[row["key"]]["triangles"] for row in layout["instances"])
    report = {"passed": True, "blender_version": bpy.app.version_string,
              "assembly_source_sha256": source_hash, "animation_audit":animation,
              "components": len(rows), "placements": len(layout["instances"]),
              "evaluated_triangles_at_completion": triangles,
              "source_faces_checked": sum(result["source_faces"] for result in results.values()),
              "component_exports": results, "runtime_status": "pending_godot_import"}
    write_json(OUTPUT / "exchange_manifest.json", report)
    write_json(WORK / "blender_validation.json", report)
    print(f"{len(rows)} independent source files reopened, {len(rows)} GLBs audited, {triangles} assembled triangles")


if __name__ == "__main__":
    main()
