"""Build and export the tunnel rail access stair as a standalone component."""
import json
from pathlib import Path
import sys

import bpy

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "rooftop_restoration")]

from forms import Kit, STONE, WOOD
from geometry import make_materials
from plan import PALETTE, ROOT, WORK, digest, write_json


def main():
    key = "rail_access_stair"
    source_dir = ROOT / "art_source/scenes/tunnel_floor_01/v007/component_packages" / key
    work = WORK.with_name("v007")
    source_dir.mkdir(parents=True, exist_ok=True)
    work.mkdir(parents=True, exist_ok=True)
    source = source_dir / f"{key}.blend"
    optimized = work / f"{key}_optimized.blend"
    glb = work / f"{key}.glb"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    scene.name = "轨道返程小楼梯"
    collection = bpy.data.collections.new("02 游戏输出 | 轨道返程小楼梯")
    scene.collection.children.link(collection)
    materials, swatches, _ = make_materials(PALETTE)
    model = Kit(collection, materials, swatches, key)
    # Blender +Y is uphill, which exports as Godot -Z.
    width, depth, rise, count = 3.56, 1.48, .647, 4
    pitch = depth / count
    for index in range(count):
        level = rise * (index + 1) / count
        y = -depth / 2 + pitch * (index + .5)
        model.box(f"riser_{index + 1}", (0, y, (level - .055) / 2),
                  (width, pitch + .005, level - .055), STONE,
                  bevel=.025, rho=.018, kind="vertical_structure")
        shift = index % len(WOOD)
        model.box(f"tread_{index + 1}", (0, y, level - .0275),
                  (width, pitch, .055), WOOD[shift:] + WOOD[:shift],
                  bevel=.012, rho=.015, kind="horizontal_cover")
    for role in ("Metal", "Gloss", "Emission"):
        bpy.data.materials.remove(materials[role])
    scene["component_origin"] = "bottom_center"
    scene["rise_m"] = rise
    bpy.ops.wm.save_as_mainfile(filepath=str(source), compress=True)
    bpy.ops.wm.open_mainfile(filepath=str(source))
    assert len(bpy.context.scene.objects) == 8
    for obj in bpy.context.scene.objects:
        assert obj.data.uv_layers.active.name == "PaletteUV"
        assert obj.data.uv_layers.active.active_render
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.convert(target="MESH")
    for material in bpy.data.materials:
        material.use_nodes = False
    for image in list(bpy.data.images):
        bpy.data.images.remove(image, do_unlink=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(optimized), compress=True)
    bpy.ops.wm.open_mainfile(filepath=str(optimized))
    bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB",
                              export_yup=True, export_animations=False,
                              export_texcoords=True, export_image_format="NONE")
    data = glb.read_bytes()
    model_data = json.loads(data[20:20 + int.from_bytes(data[12:16], "little")])
    assert not model_data.get("images") and not model_data.get("textures")
    assert all("TEXCOORD_0" in primitive["attributes"]
               for mesh in model_data["meshes"] for primitive in mesh["primitives"])
    triangle_count = sum(model_data["accessors"][part["indices"]]["count"] // 3
                         for mesh in model_data["meshes"] for part in mesh["primitives"])
    write_json(work / "rail_access_stair_export.json", {
        "source_sha256": digest(source),
        "optimized_sha256": digest(optimized),
        "glb_sha256": digest(glb),
        "bounds_m": [width, depth, rise],
        "triangles": triangle_count,
        "treads": count,
    })


if __name__ == "__main__":
    main()
