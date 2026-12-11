"""海底采集物的单件源：泥土堆与种子袋。

只生成 `art_source/items/seabed_materials/v001` 的两件源、GLB、manifest、
导入设置与包装；已存在的文件默认拒绝覆盖，避免把正式资产当成批量产物重写。
共享色板与 PaletteUV 约定与收藏品一致。

用法：
  Blender --background --factory-startup --disable-autoexec \
    art_source/items/seabed_materials/v001/build_seabed_materials.py
"""
import hashlib
import json
import math
import struct
import sys
from math import cos, pi, sin
from pathlib import Path

import bpy
import bmesh
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
PALETTE = ROOT / 'art_source/shared/palettes/sea_cozy_8x8_512.png'
IMPORT_SCRIPT = 'res://assets/models/items/keepsakes/v001/keepsake_palette_import.gd'
CELLS = {cell['name']: (cell['column'], cell['row'])
         for cell in json.loads(PALETTE.with_suffix('.json').read_text())['cells']}
PREVIEW = ROOT.parent / 'sea-work/outputs/seabed_materials_v001'
Z = Vector((0, 0, 1))

MODELS = {
    'soil_pile': {
        'asset_id': 'SEA-ITEM-SEABED-SOIL-PILE',
        'name': '海底泥土堆',
        'category': 'seabed_material',
        'category_label': '海底采集物',
        'brief': '湿泥堆、碎石与几株嫩芽；挖掘后得到既有「土壤」',
    },
    'seed_cache': {
        'asset_id': 'SEA-ITEM-SEABED-SEED-CACHE',
        'name': '海底种子袋',
        'category': 'seabed_material',
        'category_label': '海底采集物',
        'brief': '敞口麻袋、溢出的种子与两枚种荚；拾取后得到既有「种子」',
    },
}


def refuse_existing(*paths):
    existing = [str(path.relative_to(ROOT)) for path in paths if path.exists()]
    if existing:
        raise SystemExit('拒绝覆盖已存在的正式文件：' + '、'.join(existing))


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    scene.name = 'seabed_materials'
    scene.unit_settings.system = 'METRIC'


def build_materials():
    image = bpy.data.images.load(str(PALETTE))
    image.filepath = '//../../../shared/palettes/' + PALETTE.name
    mats = {}
    for name, rough, metal in [('Matte', .79, 0), ('Metal', .39, .59), ('Gloss', .22, .08)]:
        material = bpy.data.materials.new('SEA_' + name)
        material.use_nodes = True
        nodes = material.node_tree.nodes
        bsdf = nodes.get('Principled BSDF')
        bsdf.inputs['Roughness'].default_value = rough
        bsdf.inputs['Metallic'].default_value = metal
        uv = nodes.new('ShaderNodeUVMap')
        uv.uv_map = 'PaletteUV'
        uv.location = (-640, 60)
        tex = nodes.new('ShaderNodeTexImage')
        tex.image = image
        tex.interpolation = 'Closest'
        tex.extension = 'EXTEND'
        tex.location = (-420, 60)
        material.node_tree.links.new(uv.outputs['UV'], tex.inputs['Vector'])
        material.node_tree.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
        mats[name] = material
    collection = bpy.data.collections.new('SeabedMaterial')
    bpy.context.scene.collection.children.link(collection)
    return mats, collection


def palette_uv(mesh_data, colors):
    layer = mesh_data.uv_layers.get('PaletteUV') or mesh_data.uv_layers.new(name='PaletteUV')
    layer.active_render = True
    mesh_data.uv_layers.active = layer
    for polygon, color in zip(mesh_data.polygons, colors):
        u, v = CELLS[color]
        count = len(polygon.loop_indices)
        for j, loop in enumerate(polygon.loop_indices):
            angle = 2 * pi * j / count
            layer.data[loop].uv = ((u + .5) / 8 + .033 * cos(angle),
                                   1 - (v + .5) / 8 + .033 * sin(angle))


def mesh(name, verts, faces, color, mats, collection, role='Matte', smooth=False, recalc=False):
    mesh_data = bpy.data.meshes.new(name)
    mesh_data.from_pydata(verts, [], faces)
    if recalc:
        bm = bmesh.new()
        bm.from_mesh(mesh_data)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(mesh_data)
        bm.free()
    mesh_data.update()
    obj = bpy.data.objects.new(name, mesh_data)
    collection.objects.link(obj)
    mesh_data.materials.append(mats[role])
    obj['palette_role'] = role
    for polygon in mesh_data.polygons:
        polygon.use_smooth = smooth
    palette_uv(mesh_data, [color] * len(mesh_data.polygons) if isinstance(color, str) else color)
    return obj


def bevel(obj, width, color, segments=2):
    if not width:
        return obj
    bpy.context.view_layer.objects.active = obj
    modifier = obj.modifiers.new('实体圆边', 'BEVEL')
    modifier.width = width
    modifier.segments = segments
    modifier.limit_method = 'ANGLE'
    modifier.harden_normals = True
    obj['bevel_radius_m'] = width
    obj['bevel_segments'] = segments
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    modifier = obj.modifiers.new('平面加权法线', 'WEIGHTED_NORMAL')
    modifier.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    palette_uv(obj.data, [color] * len(obj.data.polygons))
    return obj


def box(name, center, dims, color, mats, collection, width=.008, taper=.035, role='Matte', segments=2):
    half = Vector(dims) / 2
    verts = []
    for side in (-1, 1):
        scale = 1 - taper * side / 2
        for x, y in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
            verts.append(Vector(center) + Vector((x * half.x * scale, y * half.y * scale, side * half.z)))
    faces = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return bevel(mesh(name, verts, faces, color, mats, collection, role), min(width, min(dims) * .40), color, segments)


def profile(name, center, rings, color, mats, collection, n=20, sy=1, role='Matte',
            closed=False, cap=True, wobble=0.0, phase=0.0, lean=(0.0, 0.0)):
    verts = []
    top = max(ring[0] for ring in rings) or 1.0
    for z, r in rings:
        shift = (lean[0] * z / top, lean[1] * z / top)
        for i in range(n):
            angle = 2 * pi * i / n
            rr = r * (1.0 + wobble * cos(3.0 * angle + phase + z * 6.0))
            verts.append(Vector(center) + Vector((rr * cos(angle) + shift[0],
                                                  sy * rr * sin(angle) + shift[1], z)))
    faces, colors = [], []
    for j in range(len(rings) if closed else len(rings) - 1):
        j2 = (j + 1) % len(rings)
        for i in range(n):
            i2 = (i + 1) % n
            faces.append((j * n + i, j * n + i2, j2 * n + i2, j2 * n + i))
            colors.append(color if isinstance(color, str) else color[j])
    if not closed and cap:
        faces += [tuple(reversed(range(n))), tuple(range((len(rings) - 1) * n, len(rings) * n))]
        colors += [colors[0], colors[-1]]
    obj = mesh(name, verts, faces, colors, mats, collection, role, True)
    if not closed and cap:
        for polygon in list(obj.data.polygons)[-2:]:
            polygon.use_smooth = False
    return obj


def disc(name, center, r, h, color, mats, collection, sy=1, role='Matte', n=20):
    band = min(.23 * h, .14 * r)
    return profile(name, center, [(-h / 2, r - band), (-h / 2 + band, r), (h / 2 - band, r * .98), (h / 2, r * .98 - band)],
                   color, mats, collection, n, sy, role)


def ball(name, center, radii, color, mats, collection, n=16, m=8, rot=None, role='Matte'):
    verts = [Vector((0, 0, -radii[2]))]
    faces = []
    for j in range(1, m):
        b = -pi / 2 + j * pi / m
        for i in range(n):
            a = 2 * pi * i / n
            verts.append(Vector((radii[0] * cos(a) * cos(b), radii[1] * sin(a) * cos(b), radii[2] * sin(b))))
    verts.append(Vector((0, 0, radii[2])))
    for i in range(n):
        faces.append((0, 1 + (i + 1) % n, 1 + i))
    for j in range(m - 2):
        for i in range(n):
            a = 1 + j * n + i
            b = 1 + j * n + (i + 1) % n
            faces.append((a, b, b + n, a + n))
    for i in range(n):
        faces.append((len(verts) - 1, 1 + (m - 2) * n + i, 1 + (m - 2) * n + (i + 1) % n))
    return mesh(name, [Vector(center) + (rot @ p if rot else p) for p in verts], faces, color,
                mats, collection, role, True)


def tube(name, points, radius, color, mats, collection, n=8, along=(0, 1, 0), role='Matte'):
    points = list(map(Vector, points))
    guide = Vector(along)
    verts, faces = [], []
    for i, point in enumerate(points):
        left = points[i - 1] if i else point
        right = points[i + 1] if i < len(points) - 1 else point
        tangent = (right - left).normalized()
        axis = (guide - tangent * guide.dot(tangent)).normalized()
        bitangent = tangent.cross(axis)
        for k in range(n):
            angle = 2 * pi * k / n
            verts.append(point + (axis * cos(angle) + bitangent * sin(angle)) * radius)
    for i in range(len(points) - 1):
        for k in range(n):
            k2 = (k + 1) % n
            faces.append((i * n + k, i * n + k2, (i + 1) * n + k2, (i + 1) * n + k))
    return mesh(name, verts, faces, color, mats, collection, role, True)


def build_soil_pile(mats, collection):
    # 一坨泥由三块互相压住的大土丘组成；轮廓靠体块叠出来，不贴小片。
    profile('SoilMain', (0.0, 0.0, 0.0),
            [(-0.02, 0.335), (0.02, 0.352), (0.09, 0.330), (0.16, 0.276),
             (0.22, 0.202), (0.27, 0.118), (0.302, 0.048)],
            'bark', mats, collection, n=22, sy=0.94, wobble=0.075, phase=1.1)
    profile('SoilFront', (-0.21, 0.10, 0.0),
            [(-0.01, 0.235), (0.02, 0.248), (0.07, 0.222), (0.13, 0.168),
             (0.175, 0.098), (0.202, 0.036)],
            'bark', mats, collection, n=18, sy=0.90, wobble=0.09, phase=3.0)
    profile('SoilBack', (0.26, -0.13, 0.0),
            [(-0.01, 0.262), (0.02, 0.276), (0.08, 0.246), (0.14, 0.184),
             (0.192, 0.104), (0.222, 0.040)],
            'bark', mats, collection, n=20, sy=0.88, wobble=0.08, phase=0.3)
    # 塌下来的大土块：压在地面、和主堆咬在一起，只露上半。
    profile('SoilSpill', (0.10, 0.30, 0.0),
            [(-0.01, 0.175), (0.02, 0.186), (0.06, 0.162), (0.11, 0.108), (0.148, 0.030)],
            'bark', mats, collection, n=16, sy=0.92, wobble=0.10, phase=4.1)
    # 地面上的湿石：贴着土堆脚，不在坡面上。
    for index, (x, y, radius, color, turn) in enumerate([
            (-0.36, -0.16, 0.070, 'slate', 0.0), (0.36, 0.13, 0.054, 'gray', 1.3),
            (0.24, 0.33, 0.042, 'steel', 2.6), (-0.20, 0.34, 0.036, 'slate', 3.4)]):
        ball('Stone%d' % index, (x, y, radius * 0.52),
             (radius, radius * 0.86, radius * 0.60), color, mats, collection,
             n=10, m=6, rot=Matrix.Rotation(turn, 3, 'Z'))
    # 两段枯根：从堆脚斜插出来，贴着地面。
    tube('RootA', [(-0.30, 0.02, 0.055), (-0.40, -0.10, 0.075), (-0.47, -0.20, 0.060)],
         0.016, 'darkwood', mats, collection, n=6, along=(0, 0, 1))
    tube('RootB', [(-0.47, -0.20, 0.060), (-0.52, -0.29, 0.038)], 0.010,
         'darkwood', mats, collection, n=6, along=(0, 0, 1))
    tube('RootC', [(0.20, -0.28, 0.050), (0.31, -0.35, 0.062)], 0.012,
         'wood_dark', mats, collection, n=6, along=(0, 0, 1))
    # 三株嫩芽：长在堆顶和坡上，说明这土能种东西。
    for index, (x, y, base, scale, tilt) in enumerate([
            (-0.08, 0.04, 0.300, 1.0, 0.08), (0.09, -0.06, 0.268, .78, -0.11),
            (0.22, 0.06, 0.205, .62, 0.05)]):
        tip = (x + tilt, y + tilt * .6, base + 0.125 * scale)
        tube('Stem%d' % index, [(x, y, base - 0.04), (x + tilt * .5, y + tilt * .3, base + 0.065 * scale), tip],
             0.008 * scale, 'leaf_dark', mats, collection, n=5, along=(0, 0, 1))
        ball('Leaf%dA' % index, (tip[0] + 0.050 * scale, tip[1] - 0.005, tip[2] - 0.006),
             (0.050 * scale, 0.021 * scale, 0.009 * scale), 'leaf_mid', mats, collection,
             n=10, m=5, rot=Matrix.Rotation(0.40, 3, 'Y'))
        ball('Leaf%dB' % index, (tip[0] - 0.044 * scale, tip[1] + 0.007, tip[2] + 0.018),
             (0.044 * scale, 0.019 * scale, 0.008 * scale), 'leaf', mats, collection,
             n=10, m=5, rot=Matrix.Rotation(-0.38, 3, 'Y'))


def build_seed_cache(mats, collection):
    # 软麻袋：底鼓、颈豁、袋口薄薄外翻且不规则；表面有竖向褶皱。
    rings = [(0.0, 0.175), (0.015, 0.205), (0.055, 0.238), (0.105, 0.252), (0.155, 0.246),
             (0.205, 0.226), (0.245, 0.198), (0.278, 0.176), (0.300, 0.168)]
    profile('Sack', (0.0, 0.0, 0.0), rings, 'honey', mats, collection, n=26, sy=0.88,
            wobble=0.06, phase=0.35, lean=(0.048, 0.016))
    # 袋口：只做一圈起伏的布边（不封顶），口内保持空腔。
    profile('Lip', (0.048, 0.016, 0.0),
            [(0.278, 0.160), (0.294, 0.180), (0.302, 0.176), (0.300, 0.162)],
            'wood_light', mats, collection, n=26, sy=0.92, wobble=0.16, phase=0.9, cap=False)
    # 口内壁：往下收，颜色压暗，形成能看见袋底的深口。
    profile('Mouth', (0.048, 0.016, 0.0),
            [(0.296, 0.152), (0.268, 0.142), (0.240, 0.122), (0.222, 0.098)],
            'wood_dark', mats, collection, n=24, sy=0.92, wobble=0.05, phase=0.9, cap=False)
    profile('InnerWall', (0.048, 0.016, 0.0),
            [(0.222, 0.098), (0.216, 0.078), (0.214, 0.052)],
            'darkwood', mats, collection, n=20, sy=0.92, cap=False)
    profile('InnerFloor', (0.048, 0.016, 0.0),
            [(0.214, 0.052), (0.216, 0.026), (0.216, 0.004)],
            'darkwood', mats, collection, n=20, sy=0.92)
    # 竖褶：八条浅褶从底部拉到颈部，把光滑面破开。
    for index in range(8):
        angle = index * pi / 4.0 + 0.17
        points = []
        for step in range(6):
            height = 0.02 + step * 0.05
            base = 0.175 + 0.078 * sin(pi * min(height / 0.29, 1.0)) ** 0.7
            points.append(((base + 0.006) * cos(angle) + 0.048 * height / 0.30,
                           (base + 0.006) * 0.88 * sin(angle) + 0.016 * height / 0.30,
                           height))
        tube('Wrinkle%d' % index, points, 0.007, 'wood_light', mats, collection, n=4, along=(0, 0, 1))
    # 颈绳：绑在袋颈，打结，绳尾垂下。
    profile('NeckRope', (0.040, 0.014, 0.0),
            [(0.232, 0.180), (0.240, 0.192), (0.256, 0.192), (0.264, 0.180)],
            'bark', mats, collection, n=24, sy=0.88, wobble=0.03, phase=0.3)
    ball('Knot', (0.088, -0.158, 0.246), (0.036, 0.026, 0.028), 'darkwood', mats,
         collection, n=10, m=6, rot=Matrix.Rotation(0.4, 3, 'Z'))
    tube('RopeEnd', [(0.102, -0.170, 0.230), (0.152, -0.184, 0.180), (0.166, -0.178, 0.136)],
         0.010, 'darkwood', mats, collection, n=5, along=(0, 0, 1))
    # 袋口里的种子：沉在袋底，高出袋底一点，从斜上方能看到。
    inside = [(0.014, 0.040, 0.268), (0.066, 0.052, 0.272), (0.104, 0.016, 0.264),
              (0.038, -0.022, 0.268), (0.092, -0.018, 0.260), (0.000, 0.048, 0.260),
              (0.060, 0.002, 0.274), (0.128, -0.004, 0.256), (0.032, 0.014, 0.278)]
    for index, (x, y, z) in enumerate(inside):
        ball('SeedIn%d' % index, (x, y, z), (0.050, 0.042, 0.034),
             'butter' if index % 2 == 0 else 'gold', mats, collection, n=9, m=5,
             rot=Matrix.Rotation(index * 0.9, 3, 'Z'))
    # 溢到袋脚的种子。
    outside = [(0.17, -0.20, 0.022, 0.8), (0.23, -0.13, 0.021, 1.9), (0.11, -0.26, 0.021, 2.7),
               (-0.18, -0.17, 0.021, 3.5), (-0.24, -0.06, 0.020, 4.4), (-0.15, 0.14, 0.020, 5.2),
               (0.04, -0.29, 0.020, 0.4), (0.26, 0.03, 0.020, 1.3), (-0.06, 0.25, 0.020, 2.2)]
    for index, (x, y, z, turn) in enumerate(outside):
        ball('SeedOut%d' % index, (x, y, z), (0.034, 0.027, 0.020),
             'gold' if index % 2 == 0 else 'butter', mats, collection, n=9, m=5,
             rot=Matrix.Rotation(turn, 3, 'Z') @ Matrix.Rotation(0.3, 3, 'Y'))
    # 叠起来的粗布：三层错开，压在地面。
    for index, (x, y, z, size, color, turn) in enumerate([
            (-0.31, -0.20, 0.020, (0.215, 0.175, 0.036), 'seafoam', 0.10),
            (-0.30, -0.19, 0.053, (0.180, 0.145, 0.030), 'sage_gray', -0.16),
            (-0.31, -0.21, 0.080, (0.140, 0.110, 0.024), 'mint_white', 0.22)]):
        box('Cloth%d' % index, (x, y, z), size, color, mats, collection, width=.010, taper=.04)
        bpy.data.objects['Cloth%d' % index].rotation_euler = (0, 0, turn)
    # 木铲：铲面平放，短柄插在铲面后端。
    box('Scoop', (0.335, -0.245, 0.016), (0.140, 0.155, 0.026), 'wood_light', mats, collection,
        width=.006, taper=.10)
    tube('ScoopHandle', [(0.322, -0.182, 0.024), (0.300, -0.136, 0.030), (0.288, -0.110, 0.032)],
         0.013, 'wood_mid', mats, collection, n=6, along=(0, 0, 1))


def ground_model():
    bpy.context.view_layer.update()
    graph = bpy.context.evaluated_depsgraph_get()
    low = min((obj.evaluated_get(graph).matrix_world @ vertex.co).z
              for obj in bpy.context.scene.objects if obj.type == 'MESH'
              for vertex in obj.data.vertices)
    if abs(low) > 1e-6:
        shift = Matrix.Translation((0.0, 0.0, -low))
        for obj in bpy.context.scene.objects:
            if obj.type == 'MESH':
                obj.data.transform(shift)
                obj.data.update()
        bpy.context.view_layer.update()


def center_model():
    graph = bpy.context.evaluated_depsgraph_get()
    xs = [(obj.evaluated_get(graph).matrix_world @ vertex.co).x
          for obj in bpy.context.scene.objects if obj.type == 'MESH' for vertex in obj.data.vertices]
    ys = [(obj.evaluated_get(graph).matrix_world @ vertex.co).y
          for obj in bpy.context.scene.objects if obj.type == 'MESH' for vertex in obj.data.vertices]
    shift = Matrix.Translation((-(min(xs) + max(xs)) / 2.0, -(min(ys) + max(ys)) / 2.0, 0.0))
    for obj in bpy.context.scene.objects:
        if obj.type == 'MESH':
            obj.data.transform(shift)
            obj.data.update()
    bpy.context.view_layer.update()


def export_model(model, builder):
    reset_scene()
    mats, collection = build_materials()
    builder(mats, collection)
    bpy.context.view_layer.update()

    source = HERE / (model + '.blend')
    runtime = ROOT / ('godot/assets/models/items/seabed_materials/v001/' + model + '.glb')
    prefab = ROOT / ('godot/scenes/components/items/seabed_materials/v001/' + model + '.tscn')
    manifest_path = HERE / (model + '.manifest.json')
    refuse_existing(source, runtime, prefab, manifest_path,
                    runtime.with_suffix('.glb.import'),
                    ROOT / ('godot/scenes/components/items/seabed_materials/v001/' + model + '.tscn'))

    ground_model()
    center_model()
    bpy.ops.wm.save_as_mainfile(filepath=str(source))
    bpy.ops.export_scene.gltf(filepath=str(runtime), export_format='GLB', use_selection=False,
                              export_image_format='NONE', export_animations=False,
                              export_cameras=False, export_lights=False, export_yup=True,
                              export_apply=True)

    geometry = glb_contract(runtime)
    bounds = geometry['bounds']
    collision = {
        'type': 'BoxShape3D',
        'position_m': [0.0, (bounds[0][1] + bounds[1][1]) / 2.0, 0.0],
        'size_m': [bounds[1][0] - bounds[0][0], bounds[1][1] - bounds[0][1], bounds[1][2] - bounds[0][2]],
    }
    spec = MODELS[model]
    manifest = {
        'asset_id': spec['asset_id'],
        'name': spec['name'],
        'asset_key': model,
        'domain': 'items',
        'category': spec['category'],
        'category_label': spec['category_label'],
        'stage': 'source_ready',
        'version': 'v001',
        'source': str(source.relative_to(ROOT)),
        'source_sha256': sha256(source),
        'manifest': str(manifest_path.relative_to(ROOT)),
        'runtime_path': str(runtime.relative_to(ROOT)),
        'runtime_sha256': sha256(runtime),
        'prefab': str(prefab.relative_to(ROOT)),
        'prefab_sha256': None,
        'license': 'project_authored_original_geometry_shared_project_palette',
        'origin': 'bottom_center',
        'front_axis': '-Z',
        'brief': spec['brief'],
        'asset_ledger': 'assets/registry/ledgers/items.json#' + spec['asset_id'],
        'source_palette': 'art_source/shared/palettes/sea_cozy_8x8_512.png',
        'runtime_palette': 'res://assets/textures/shared/sea_cozy_8x8_512.png',
        'godot_scene': 'res://' + prefab.relative_to(ROOT / 'godot').as_posix(),
        'collision': collision,
        'parts': geometry['meshes'],
        'polygons': geometry['polygons'],
        'triangles': geometry['triangles'],
        'godot_bounds': bounds,
        'roles': geometry['roles'],
        'geometry_sha256': geometry['geometry_sha256'],
    }
    runtime_res = 'res://' + runtime.relative_to(ROOT / 'godot').as_posix()
    prefab.write_text(wrapper(manifest, collision, runtime_res), encoding='utf-8')
    manifest['prefab_sha256'] = sha256(prefab)
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    runtime.with_suffix('.glb.import').write_text(import_settings(runtime_res), encoding='utf-8')
    print('[material] built %s bounds=%s triangles=%d' % (model, bounds, geometry['triangles']))
    return manifest


def sha256(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def wrapper(manifest, collision, runtime_res):
    size = ', '.join('%.6f' % value for value in collision['size_m'])
    position = ', '.join('%.6f' % value for value in collision['position_m'])
    return ('[gd_scene load_steps=3 format=3]\n\n'
            '[ext_resource type="PackedScene" path="%s" id="1_visual"]\n\n'
            '[sub_resource type="BoxShape3D" id="Shape_item"]\n'
            'size = Vector3(%s)\n\n'
            '[node name="ItemRoot" type="Node3D"]\n\n'
            '[node name="Visual" parent="." instance=ExtResource("1_visual")]\n\n'
            '[node name="PhysicsCollision" type="CollisionShape3D" parent="."]\n'
            'position = Vector3(%s)\nshape = SubResource("Shape_item")\n'
            % (runtime_res, size, position))


def import_settings(scene_path):
    runtime = scene_path.replace('res://', '')
    imported = 'res://.godot/imported/' + Path(runtime).name + '-' + hashlib.md5(
        scene_path.encode()).hexdigest() + '.scn'
    return ('[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n'
            f'path="{imported}"\n\n[deps]\n\nsource_file="{scene_path}"\n'
            f'dest_files=["{imported}"]\n\n[params]\n\n'
            'nodes/root_type="Node3D"\nmeshes/generate_lods=false\nmeshes/create_shadow_meshes=false\n'
            'meshes/force_disable_compression=true\nanimation/import=false\n'
            f'import_script/path="{IMPORT_SCRIPT}"\ngltf/embedded_image_handling=0\n')


def glb_contract(path):
    data = Path(path).read_bytes()
    magic, version, length, json_len, chunk_type = struct.unpack('<4sIII4s', data[:20])
    if magic != b'glTF' or version != 2 or length != len(data) or chunk_type != b'JSON':
        raise SystemExit('GLB 头部无效：' + str(path))
    document = json.loads(data[20:20 + json_len])
    binary = data[20 + json_len:]
    bin_len, bin_type = struct.unpack('<I4s', binary[:8])
    if bin_type != b'BIN\x00':
        raise SystemExit('GLB 缺少二进制块：' + str(path))
    binary = binary[8:8 + bin_len]
    minimum = [math.inf] * 3
    maximum = [-math.inf] * 3
    triangles = 0
    polygons = 0
    roles = set()
    for mesh_row in document['meshes']:
        for primitive in mesh_row['primitives']:
            position = document['accessors'][primitive['attributes']['POSITION']]
            count = position['count']
            view = document['bufferViews'][position['bufferView']]
            start = view.get('byteOffset', 0) + position.get('byteOffset', 0)
            stride = view.get('byteStride', 12)
            for i in range(count):
                point = struct.unpack_from('<3f', binary, start + i * stride)
                for axis in range(3):
                    minimum[axis] = min(minimum[axis], point[axis])
                    maximum[axis] = max(maximum[axis], point[axis])
            indices = document['accessors'][primitive['indices']]
            triangles += indices['count'] // 3
            polygons += indices['count'] // 3
            if 'material' in primitive:
                roles.add(document['materials'][primitive['material']]['name'])
    return {'bounds': [[round(value, 6) for value in minimum], [round(value, 6) for value in maximum]],
            'triangles': triangles, 'polygons': polygons, 'meshes': len(document['meshes']),
            'roles': sorted(roles),
            'geometry_sha256': hashlib.sha256(json.dumps(document['meshes'], sort_keys=True).encode()).hexdigest()}


def main():
    refuse_existing(HERE / 'component_plan.json')
    plan = {
        'schema_version': 1,
        'palette': 'art_source/shared/palettes/sea_cozy_8x8_512.png',
        'palette_import_script': IMPORT_SCRIPT,
        'note': '海底采集物：模型只做世界陈设，拾取后进入既有海上物品（土壤 / 种子）。',
        'components': [dict(key=model, **spec) for model, spec in MODELS.items()],
    }
    (HERE / 'component_plan.json').write_text(json.dumps(plan, ensure_ascii=False, indent=2) + '\n',
                                              encoding='utf-8')
    manifests = [export_model('soil_pile', build_soil_pile), export_model('seed_cache', build_seed_cache)]
    PREVIEW.mkdir(parents=True, exist_ok=True)
    for manifest in manifests:
        print('[material] %s -> %s (%d triangles)' % (manifest['name'], manifest['runtime_path'],
                                                     manifest['triangles']))


if __name__ == '__main__':
    main()
