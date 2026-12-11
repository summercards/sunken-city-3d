"""钓鱼竿的单件源：竿身、软木握把、绕线轮、导环与挂点。

只生成 `art_source/items/fishing_rod/v001` 的源、GLB、manifest 与导入设置；
已存在的文件默认拒绝覆盖，避免把正式资产当成批量产物重写。
共享色板与 PaletteUV 约定与海底采集物、收藏品一致。

造型约定（Blender 坐标，导出 Y-up 后对应 Godot）：
  · 竿身沿 +Z（Godot +Y），**原点在右手握点**，所以装配时不需要再猜偏移。
  · 绕线轮与导环都挂在 +Y 一侧（Godot -Z），即装配后的「竿下」方向，钓线从这一侧走。
  · 上半段（Joint 以上）单独成组 `Upper`，节点原点在关节上：运行时绕它转就是弯竿。
  · 钓线、浮漂、渔获是动态几何，由运行时生成，**不进模型**。

用法：
  Blender --background --factory-startup --disable-autoexec \
    art_source/items/fishing_rod/v001/build_fishing_rod.py
"""
import hashlib
import json
import math
import struct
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

MODEL = 'fishing_rod'
SPEC = {
    'asset_id': 'SEA-ITEM-FISHING-ROD',
    'name': '手作钓鱼竿',
    'category': 'fishing_gear',
    'category_label': '钓鱼装备',
    'brief': '软木握把、竹色竿身与青蓝绕线轮；右手握点在原点，上半段可绕关节弯竿',
}

# ---- 尺寸（米）。全部以右手握点为原点，沿 +Z 向上量。 ----------------------
BUTT_Z = -0.160      # 竿尾
GRIP_LEFT_Z = 0.280  # 左手握点（在前握把上）
REEL_Z = 0.140       # 绕线轮所在高度
SEAT_TOP_Z = 0.445   # 握把结束、竿身开始
JOINT_Z = 1.120      # 弯竿关节（Upper 组的原点）
TIP_Z = 1.700        # 竿尖
REAR_R = 0.0195      # 后握把半径
FORE_R = 0.0185      # 前握把半径
BLANK_R0 = 0.0125    # 竿身根部半径
BLANK_R1 = 0.0080    # 关节处半径
BLANK_R2 = 0.0035    # 竿尖半径
REEL_Y = 0.075       # 绕线轮轴心离竿心的距离（+Y = 竿下）
REEL_R = 0.040
REEL_W = 0.034
CRANK_X = -0.048     # 摇臂在 -X（装配后朝角色左侧，左手摇轮）
CRANK_Z = 0.090


def blank_radius(z):
    if z <= JOINT_Z:
        return BLANK_R0 + (BLANK_R1 - BLANK_R0) * (z - SEAT_TOP_Z) / (JOINT_Z - SEAT_TOP_Z)
    return BLANK_R1 + (BLANK_R2 - BLANK_R1) * (z - JOINT_Z) / (TIP_Z - JOINT_Z)


def refuse_existing(*paths):
    existing = [str(path.relative_to(ROOT)) for path in paths if path.exists()]
    if existing:
        raise SystemExit('拒绝覆盖已存在的正式文件：' + '、'.join(existing))


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    scene.name = 'fishing_rod'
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
    collection = bpy.data.collections.new('FishingRod')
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


def box(name, center, dims, color, mats, collection, width=.004, taper=.0, role='Matte', segments=2):
    half = Vector(dims) / 2
    verts = []
    for side in (-1, 1):
        scale = 1 - taper * side / 2
        for x, y in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
            verts.append(Vector(center) + Vector((x * half.x * scale, y * half.y * scale, side * half.z)))
    faces = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return bevel(mesh(name, verts, faces, color, mats, collection, role), min(width, min(dims) * .40), color, segments)


def profile(name, center, rings, color, mats, collection, n=20, sy=1, role='Matte',
            closed=False, cap=True):
    """绕 Z 轴的回转体。rings = [(z, r), ...]，z 是绝对高度。"""
    verts = []
    for z, r in rings:
        for i in range(n):
            angle = 2 * pi * i / n
            verts.append(Vector(center) + Vector((r * cos(angle), sy * r * sin(angle), z)))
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


def ball(name, center, radii, color, mats, collection, n=14, m=8, role='Matte'):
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
    return mesh(name, [Vector(center) + p for p in verts], faces, color, mats, collection, role, True)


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


def ring(name, center, radius, tube_r, color, mats, collection, role='Metal', n=14, seg=6):
    """立在 XY 平面上的导环：环面垂直于竿轴，钓线从中间穿过。"""
    points = [(center[0] + radius * cos(2 * pi * i / n),
               center[1] + radius * sin(2 * pi * i / n),
               center[2]) for i in range(n + 1)]
    return tube(name, points, tube_r, color, mats, collection, n=seg, along=(0, 0, 1), role=role)


def revolve_x(name, center, radius, length, color, mats, collection, role='Matte', n=18):
    """轴线沿 X 的圆盘（绕线轮用）：先绕 Z 造，再转 90° 推到位。"""
    band = min(.23 * length, .14 * radius)
    obj = profile(name, (0.0, 0.0, 0.0),
                  [(-length / 2, radius - band), (-length / 2 + band, radius),
                   (length / 2 - band, radius), (length / 2, radius - band)],
                  color, mats, collection, n=n, role=role)
    obj.data.transform(Matrix.Translation(Vector(center)) @ Matrix.Rotation(pi / 2, 4, 'Y'))
    obj.data.update()
    return obj


def rebase(obj, origin):
    """把绝对坐标建好的网格改挂到 origin 上（节点原点 = origin，网格数据相对它）。"""
    obj.data.transform(Matrix.Translation(-Vector(origin)))
    obj.data.update()
    obj.location = Vector(origin)


def marker(name, location, collection, parent=None, size=0.02):
    node = bpy.data.objects.new(name, None)
    node.empty_display_size = size
    node.location = Vector(location)
    collection.objects.link(node)
    if parent is not None:
        node.parent = parent
        node.location = Vector(location) - Vector(parent.location)
    return node


# ---- 造型 -------------------------------------------------------------------

def build_rod(mats, collection):
    # 竿尾：深木尾塞，比握把略粗，握在手里不硌手。
    profile('ButtCap', (0, 0, 0),
            [(BUTT_Z, 0.0160), (BUTT_Z + 0.005, 0.0212), (BUTT_Z + 0.025, 0.0212), (BUTT_Z + 0.030, REAR_R)],
            'darkwood', mats, collection, n=16)
    # 后握把：软木，中间略鼓。右手就握在这里（原点）。
    profile('RearCork', (0, 0, 0),
            [(BUTT_Z + 0.030, REAR_R), (-0.060, REAR_R + 0.0012), (0.000, REAR_R),
             (0.055, REAR_R - 0.0010)],
            'honey', mats, collection, n=16)
    # 轮座：深木轴套 + 两道金箍，绕线轮骑在这段上。
    profile('ReelSeat', (0, 0, 0),
            [(0.055, REAR_R - 0.0010), (0.060, 0.0185), (0.170, 0.0185), (0.175, FORE_R)],
            'darkwood', mats, collection, n=16)
    for index, z in enumerate([0.062, 0.166]):
        profile('SeatBand%d' % index, (0, 0, 0),
                [(z, 0.0185), (z + 0.003, 0.0205), (z + 0.012, 0.0205), (z + 0.015, 0.0185)],
                'gold', mats, collection, n=16, role='Metal')
    # 前握把：软木，向竿身收细；左手握在 0.28。
    profile('ForeCork', (0, 0, 0),
            [(0.175, FORE_R), (0.240, FORE_R + 0.0010), (0.340, 0.0178), (0.400, 0.0165)],
            'honey', mats, collection, n=16)
    # 收口金箍：把软木和竿身接起来。
    profile('WindingCheck', (0, 0, 0),
            [(0.400, 0.0170), (0.404, 0.0190), (0.432, 0.0190), (SEAT_TOP_Z, BLANK_R0 + 0.0008)],
            'gold', mats, collection, n=16, role='Metal')

    # 下半竿身：竹色，根粗梢细。
    profile('BlankLower', (0, 0, 0),
            [(SEAT_TOP_Z, BLANK_R0), (JOINT_Z, BLANK_R1)],
            'wood_light', mats, collection, n=12)
    for index, (z, ring_r, tube_r) in enumerate([
            (0.620, 0.0170, 0.0026), (0.860, 0.0130, 0.0023), (1.080, 0.0100, 0.0020)]):
        _guide('LowerGuide%d' % index, z, ring_r, tube_r, mats, collection)

    # 绕线轮：挂在竿下（+Y），轴线沿 X。
    box('ReelStem', (0.0, 0.034, REEL_Z), (0.016, 0.036, 0.030), 'slate', mats, collection,
        width=.003, role='Metal')
    revolve_x('ReelBody', (0.0, REEL_Y, REEL_Z), REEL_R, REEL_W, 'ocean', mats, collection,
              role='Gloss', n=20)
    for index, x in enumerate([-0.0200, 0.0200]):
        revolve_x('ReelRim%d' % index, (x, REEL_Y, REEL_Z), REEL_R + 0.004, 0.006, 'gold',
                  mats, collection, role='Metal', n=20)
    for index, x in enumerate([-0.0262, 0.0262]):
        revolve_x('ReelHub%d' % index, (x, REEL_Y, REEL_Z), 0.012, 0.008, 'silver',
                  mats, collection, role='Metal', n=12)
    # 摇臂：朝竿尾方向伸出去，末端是软木小握丸（左手摇轮）。
    box('CrankArm', (-0.0325, REEL_Y, (REEL_Z + CRANK_Z) / 2.0), (0.005, 0.011, REEL_Z - CRANK_Z + 0.014),
        'silver', mats, collection, width=.002, role='Metal')
    revolve_x('CrankKnob', (CRANK_X, REEL_Y, CRANK_Z), 0.0105, 0.026, 'wood_light', mats,
              collection, role='Matte', n=12)

    # 上半段：单独成组，节点原点在关节上，运行时绕它转就是弯竿。
    upper = marker('Upper', (0.0, 0.0, JOINT_Z), collection, size=0.03)
    parts = [
        profile('BlankUpper', (0, 0, 0), [(JOINT_Z, BLANK_R1), (TIP_Z, BLANK_R2)],
                'wood_light', mats, collection, n=10),
        ball('JointBall', (0.0, 0.0, JOINT_Z), (0.0094, 0.0094, 0.0094), 'wood_light',
             mats, collection, n=10, m=6),
    ]
    for index, (z, ring_r, tube_r) in enumerate([
            (1.300, 0.0080, 0.0018), (1.480, 0.0065, 0.0016), (1.630, 0.0050, 0.0015)]):
        parts.append(_guide('UpperGuide%d' % index, z, ring_r, tube_r, mats, collection))
    parts.append(_tip_top(mats, collection))
    for part in parts:
        rebase(part, (0.0, 0.0, JOINT_Z))
        part.parent = upper
        part.location = (0.0, 0.0, 0.0)

    # 挂点：装配与动画只读这些位置，不在代码里另写一套偏移。
    marker('GripRight', (0.0, 0.0, 0.0), collection)
    marker('GripLeft', (0.0, 0.0, GRIP_LEFT_Z), collection)
    marker('Reel', (0.0, REEL_Y, REEL_Z), collection)
    marker('ReelCrank', (CRANK_X, REEL_Y, CRANK_Z), collection)
    marker('LineStart', (0.0, REEL_Y + REEL_R * 0.72, REEL_Z + REEL_R * 0.72), collection)
    marker('Tip', (0.0, blank_radius(TIP_Z) + 0.0020 + 0.0045, TIP_Z), collection, parent=upper)


def _guide(name, z, ring_r, tube_r, mats, collection):
    """一个导环 = 缠线红箍 + 一小段支脚 + 一个立环。"""
    r = blank_radius(z)
    band = profile(name + 'Wrap', (0, 0, 0),
                   [(z - 0.016, r + 0.0002), (z - 0.014, r * 1.28 + 0.0010),
                    (z + 0.014, r * 1.28 + 0.0010), (z + 0.016, r + 0.0002)],
                   'red', mats, collection, n=10, role='Gloss')
    ring_y = r + 0.0040 + ring_r
    foot = tube(name + 'Foot', [(0.0, r * 0.6, z), (0.0, r + 0.0052, z)], tube_r * 1.25,
                'silver', mats, collection, n=6, along=(1, 0, 0), role='Metal')
    loop = ring(name, (0.0, ring_y, z), ring_r, tube_r, 'silver', mats, collection)
    return _join([band, foot, loop], name)


def _tip_top(mats, collection):
    r = blank_radius(TIP_Z)
    ball('TipBead', (0.0, 0.0, TIP_Z), (0.0042, 0.0042, 0.0042), 'silver', mats, collection,
         n=8, m=5, role='Metal')
    loop = ring('TipTop', (0.0, r + 0.0020 + 0.0045, TIP_Z), 0.0045, 0.0014, 'silver',
                mats, collection, n=12, seg=5)
    return _join([bpy.data.objects['TipBead'], loop], 'TipTop')


def _join(objs, name):
    """把同一组零件并成一个网格对象：Guides 数量多，不合并会白白多出几十个 draw call。"""
    target = objs[0]
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = target
    if len(objs) > 1:
        bpy.ops.object.join()
    # join 之后其它零件已经消失，但它们占着的名字还在名字表里；
    # 不先让出名字，重命名会得到 `TipTop.001`。**网格数据名也要让**：
    # glTF 用 mesh 名当 primitive 名，只改对象名导入后挂点名依然对不上。
    for block in (bpy.data.objects, bpy.data.meshes):
        for item in block:
            if item is not target and item is not target.data and item.name == name:
                item.name = name + '_old'
    target.name = name
    target.data.name = name
    return target


# ---- 导出 -------------------------------------------------------------------

def sha256(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def import_settings(scene_path):
    runtime = scene_path.replace('res://', '')
    imported = 'res://.godot/imported/' + Path(runtime).name + '-' + hashlib.md5(
        scene_path.encode()).hexdigest() + '.scn'
    return ('[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n'
            f'path="{imported}"\n\n[deps]\n\nsource_file="{scene_path}"\n'
            f'dest_files=["{imported}"]\n\n[params]\n\n'
            'nodes/root_type="Node3D"\nmeshes/generate_lods=false\nmeshes/create_shadow_meshes=false\n'
            'meshes/force_disable_compression=true\nanimation/import=false\n'
            f'import_script/path="{IMPORT_SCRIPT}"gltf/embedded_image_handling=0\n')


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
    triangles = 0
    roles = set()
    for mesh_row in document['meshes']:
        for primitive in mesh_row['primitives']:
            triangles += document['accessors'][primitive['indices']]['count'] // 3
            if 'material' in primitive:
                roles.add(document['materials'][primitive['material']]['name'])
    return {'triangles': triangles, 'meshes': len(document['meshes']), 'roles': sorted(roles),
            'geometry_sha256': hashlib.sha256(json.dumps(document['meshes'], sort_keys=True).encode()).hexdigest()}


def world_bounds():
    """整体包围盒，转成 Godot 轴向（Y-up，-Z = Blender +Y）。

    不能靠遍历 GLB accessor 推：上半段挂在 `Upper` 空节点下，accessor 里是节点本地坐标，
    不乘节点变换就会只量到关节为止，看着像竿子只有 1.12 米长。
    """
    bpy.context.view_layer.update()
    graph = bpy.context.evaluated_depsgraph_get()
    lo = [math.inf] * 3
    hi = [-math.inf] * 3
    for obj in bpy.context.scene.objects:
        if obj.type != 'MESH':
            continue
        for vertex in obj.data.vertices:
            point = obj.evaluated_get(graph).matrix_world @ vertex.co
            for axis, value in enumerate((point.x, point.z, -point.y)):
                lo[axis] = min(lo[axis], value)
                hi[axis] = max(hi[axis], value)
    return [[round(value, 6) for value in lo], [round(value, 6) for value in hi]]


def main():
    source = HERE / (MODEL + '.blend')
    runtime = ROOT / ('godot/assets/models/items/fishing_rod/v001/' + MODEL + '.glb')
    manifest_path = HERE / (MODEL + '.manifest.json')
    plan_path = HERE / 'component_plan.json'
    refuse_existing(source, runtime, manifest_path, plan_path, runtime.with_suffix('.glb.import'))

    reset_scene()
    mats, collection = build_materials()
    build_rod(mats, collection)
    bpy.context.view_layer.update()

    bpy.ops.wm.save_as_mainfile(filepath=str(source))
    bpy.ops.export_scene.gltf(filepath=str(runtime), export_format='GLB', use_selection=False,
                              export_image_format='NONE', export_animations=False,
                              export_cameras=False, export_lights=False, export_yup=True,
                              export_apply=True)

    geometry = glb_contract(runtime)
    bounds = world_bounds()
    runtime_res = 'res://' + runtime.relative_to(ROOT / 'godot').as_posix()
    manifest = {
        'asset_id': SPEC['asset_id'],
        'name': SPEC['name'],
        'asset_key': MODEL,
        'domain': 'items',
        'category': SPEC['category'],
        'category_label': SPEC['category_label'],
        'stage': 'source_ready',
        'version': 'v001',
        'source': str(source.relative_to(ROOT)),
        'source_sha256': sha256(source),
        'manifest': str(manifest_path.relative_to(ROOT)),
        'runtime_path': str(runtime.relative_to(ROOT)),
        'runtime_sha256': sha256(runtime),
        'prefab': None,
        'license': 'project_authored_original_geometry_shared_project_palette',
        'origin': 'right_hand_grip',
        'front_axis': 'rod along +Y; reel and guides face -Z',
        'brief': SPEC['brief'],
        'asset_ledger': 'assets/registry/ledgers/items.json#' + SPEC['asset_id'],
        'source_palette': 'art_source/shared/palettes/sea_cozy_8x8_512.png',
        'runtime_palette': 'res://assets/textures/shared/sea_cozy_8x8_512.png',
        'godot_scene': runtime_res,
        'godot_bounds': bounds,
        'markers': {
            'GripRight': [0.0, 0.0, 0.0],
            'GripLeft': [0.0, GRIP_LEFT_Z, 0.0],
            'Reel': [0.0, REEL_Z, -REEL_Y],
            'ReelCrank': [CRANK_X, CRANK_Z, -REEL_Y],
            'LineStart': [0.0, REEL_Z + REEL_R * 0.72, -(REEL_Y + REEL_R * 0.72)],
            'Upper': [0.0, JOINT_Z, 0.0],
            'Tip': [0.0, TIP_Z - JOINT_Z, -(blank_radius(TIP_Z) + 0.0020 + 0.0045)],
        },
        'bend_joint_y': JOINT_Z,
        'rod_length_m': TIP_Z - BUTT_Z,
        'parts': geometry['meshes'],
        'triangles': geometry['triangles'],
        'roles': geometry['roles'],
        'geometry_sha256': geometry['geometry_sha256'],
    }
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    runtime.with_suffix('.glb.import').write_text(import_settings(runtime_res), encoding='utf-8')
    plan = {
        'schema_version': 1,
        'palette': 'art_source/shared/palettes/sea_cozy_8x8_512.png',
        'palette_import_script': IMPORT_SCRIPT,
        'note': '手持装备：原点在右手握点；钓线、浮漂与渔获由运行时生成，不进模型。',
        'components': [dict(key=MODEL, **SPEC)],
    }
    plan_path.write_text(json.dumps(plan, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print('[rod] built %s bounds=%s triangles=%d roles=%s' % (
        MODEL, bounds, geometry['triangles'], geometry['roles']))


if __name__ == '__main__':
    main()
