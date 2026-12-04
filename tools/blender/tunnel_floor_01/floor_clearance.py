"""Build v008 local anti-z-fighting variants without changing instance transforms."""
import hashlib
import json
import os
from pathlib import Path
import struct

import bpy

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / 'art_source/scenes/tunnel_floor_01'
OUTPUT = ROOT / 'godot/assets/models/facilities/tunnel_floor_01/v008'
WORK = Path(os.environ.get('SEA_WORK_ROOT', str(ROOT.parent / 'sea-work'))) / 'tunnel-floor-01-polish'


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def relative(path):
    return path.relative_to(ROOT).as_posix()


def build(key, parent, revision, clearance):
    original = ART / parent / 'component_packages' / key / f'{key}.blend'
    package = ART / 'v008' / 'component_packages' / revision
    package.mkdir(parents=True, exist_ok=True)
    source = package / f'{revision}.blend'
    optimized = WORK / f'{revision}_optimized.blend'
    output = OUTPUT / f'{revision}.glb'
    original_hash = digest(original)
    bpy.ops.wm.open_mainfile(filepath=str(original))
    bpy.context.preferences.filepaths.save_version = 0
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    assert meshes and all(o.matrix_world.is_identity for o in meshes)
    rank = max(v.co.z for o in meshes for v in o.data.vertices)
    assert .199 < rank < .215, rank
    # Inset only mesh height. The component origin, horizontal footprint and
    # node transforms stay fixed; both outer faces clear their old planes.
    for obj in meshes:
        for v in obj.data.vertices:
            v.co.z = v.co.z * ((rank - 2 * clearance) / rank) + clearance
    bpy.context.scene['floor_surface_inset_m'] = clearance
    bpy.ops.wm.save_as_mainfile(filepath=str(source), compress=True)
    bpy.ops.wm.open_mainfile(filepath=str(source))
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    faces = 0
    for obj in meshes:
        uv = obj.data.uv_layers.active
        assert uv.name == 'PaletteUV' and uv.active_render
        for face in obj.data.polygons:
            pts = [uv.data[i].uv for i in face.loop_indices]
            col, row = [int(v * 8) for v in pts[0]]
            assert all(col + .125 <= u * 8 <= col + .875 and row + .125 <= v * 8 <= row + .875 for u, v in pts)
            assert abs(sum(a.x * b.y - a.y * b.x for a, b in zip(pts, pts[1:] + pts[:1]))) > 1e-7
            faces += 1
    for image in bpy.data.images:
        if image.source == 'FILE':
            assert not image.packed_file and Path(bpy.path.abspath(image.filepath)).is_file(), image.filepath
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.convert(target='MESH')
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    for material in bpy.data.materials:
        material.use_nodes = False
    for image in list(bpy.data.images):
        bpy.data.images.remove(image, do_unlink=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(optimized), compress=True)
    bpy.ops.wm.open_mainfile(filepath=str(optimized))
    bpy.ops.export_scene.gltf(filepath=str(output), export_format='GLB', export_yup=True,
                              export_animations=False, export_texcoords=True, export_image_format='NONE')
    blob = output.read_bytes()
    gltf = json.loads(blob[20:20 + struct.unpack_from('<I', blob, 12)[0]])
    assert not gltf.get('images') and not gltf.get('textures')
    parts = [p for m in gltf['meshes'] for p in m['primitives']]
    assert all('TEXCOORD_0' in p['attributes'] for p in parts)
    heights = [(gltf['accessors'][p['attributes']['POSITION']]['min'][1],
                gltf['accessors'][p['attributes']['POSITION']]['max'][1]) for p in parts]
    assert abs(min(a for a, _ in heights) - clearance) < 1e-5
    assert abs(max(b for _, b in heights) - (rank - clearance)) < 1e-5
    assert digest(original) == original_hash
    manifest = {
        'asset_id': 'SEA-SCENE-TFL1-' + key.upper().replace('_', '-'),
        'version': 'v008', 'variant': revision, 'source': relative(source),
        'source_sha256': digest(source), 'derived_from': relative(original),
        'derived_from_sha256': original_hash, 'runtime_path': relative(output),
        'runtime_sha256': digest(output), 'optimized_sha256': digest(optimized),
        'palette_uv_faces_verified': faces, 'surface_inset_m': clearance,
        'triangles': sum(gltf['accessors'][p['indices']]['count'] // 3 for p in parts),
    }
    (package / 'asset_manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    print(json.dumps(manifest))


if __name__ == '__main__':
    OUTPUT.mkdir(parents=True, exist_ok=True)
    WORK.mkdir(parents=True, exist_ok=True)
    build('street_deck', 'v004', 'street_deck_recessed', .024)
    build('ground_square', 'v006', 'ground_square_recessed', .032)
