"""Export only the completed assembly in Blender background mode. No source edits."""
import json
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector


def godot(v):
    return [round(float(x), 6) for x in (v.x, v.z, -v.y)]


def shape(o):
    world = o.matrix_world
    return dict(part=o["part_id"], name=o.name, role=o["role"], level=o["layer"],
                stage=o["stage"], end=o["until"], center=godot(world.translation),
                points=[godot(world @ v.co) for v in o.data.vertices],
                size=godot(Vector((o.dimensions.x, -o.dimensions.y, o.dimensions.z))),
                yaw=round(o.rotation_euler.z, 7))


def export(dst):
    if not bpy.app.background:
        raise RuntimeError("Use Blender -b on the saved courtyard file")
    dst.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    scene.frame_set(scene.frame_end)
    collections = bpy.data.collections
    source = [obj for name in ("01_房子结构", "02_室内装饰", "03_户外装饰")
              for obj in collections[name].all_objects if obj.type == 'MESH']
    proxies = collections["07_阻挡与通行"]
    proxies.hide_viewport = False
    bpy.context.view_layer.update()
    parts = {obj.name: dict(phase=obj["stage"], level=obj["level"]) for obj in source}
    lamps = []
    for bulb in collections["08_灯具与自动夜光"].all_objects:
        key = bulb["part_id"]
        mesh = bpy.data.objects[key]
        local = mesh.matrix_world.inverted() @ bulb.matrix_world.translation
        lamps.append(dict(name=key, kind="bed" if "Nightstand" in key else "lantern",
                          position=godot(local), frame=mesh["settle"]))
    meta = dict(parts=parts, lamps=lamps, proxies=[shape(o) for o in proxies.all_objects])
    (dst / "assembly.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    for obj in scene.objects:
        obj.select_set(False)
    for obj in source:
        matrix = obj.matrix_world.copy()
        obj.animation_data_clear()
        obj.parent = None
        obj.matrix_world = matrix
        obj.select_set(True)
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        bm.to_mesh(obj.data)
        bm.free()
        obj.data.update()
    bpy.context.view_layer.update()
    assert len(bpy.context.selected_objects) == len(parts)
    bpy.ops.export_scene.gltf(filepath=str(dst / "house.glb"), export_format="GLB",
                              export_animations=False, export_cameras=False, export_lights=False,
                              use_selection=True, export_yup=True, export_tangents=True)


if __name__ == "__main__":
    export(Path(sys.argv[sys.argv.index("--") + 1]).resolve())
