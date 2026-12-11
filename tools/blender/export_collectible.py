"""只导出候选 Blender 内的单件收藏品；不保存 Blender 文件。"""

from collections import defaultdict
from pathlib import Path
import re
import sys

import bpy


ROLES = {'SEA_Matte', 'SEA_Metal', 'SEA_Gloss'}
ROOT = Path(__file__).resolve().parents[2]


def require(ok, message):
    if not ok:
        raise ValueError(message)


def export(candidate, model, asset_id, output):
    candidate, output = Path(candidate), Path(output)
    source = Path(bpy.data.filepath)
    require(candidate.resolve() == candidate and not candidate.is_relative_to(ROOT)
            and (candidate / 'work_order.json').is_file(), '只接受工程外候选目录')
    require(source.is_relative_to(candidate) and source.resolve() == source and source.stem == model,
            '当前 Blender 文件不是候选单件源')
    require(output.is_relative_to(candidate) and output.resolve() == output and output.name == f'{model}.glb'
            and output.relative_to(candidate).parts[0].startswith('.build-') and not output.exists(),
            'GLB 必须写入候选目录内的构建暂存区')
    require(re.fullmatch(r'[a-z][a-z0-9_]*', model) and not bpy.data.libraries,
            '只接受独立、未链接外部 Blend 的模型')
    matches = [(scene, collection) for scene in bpy.data.scenes
               for collection in scene.collection.children if collection.name == asset_id]
    require(len(matches) == 1, f'需要唯一顶层输出集合 {asset_id}')
    scene, collection = matches[0]
    require(collection.all_objects and all(obj.type == 'MESH' for obj in collection.all_objects),
            '只在指定输出集合内放入网格；相机、灯光、展台和挂点应留在集合外')
    bpy.context.window.scene = scene
    graph = bpy.context.evaluated_depsgraph_get()
    staged = bpy.data.collections.new('Collectible_Export_Staging')
    scene.collection.children.link(staged)
    order = __import__('json').loads((candidate / 'work_order.json').read_text(encoding='utf-8'))
    require(order.get('model') == model and order.get('asset_id') == asset_id,
            '工作单与 Blender 导出参数不一致')
    rotor = order.get('rotor')
    if rotor is not None:
        require(isinstance(rotor, dict) and rotor.get('object') and rotor.get('node'),
                'rotor 工作单字段无效')
    roles = defaultdict(list)
    rotor_roles = defaultdict(list)
    for obj in sorted(collection.all_objects, key=lambda value: value.name):
        evaluated = obj.evaluated_get(graph)
        mesh = bpy.data.meshes.new_from_object(evaluated, preserve_all_data_layers=True, depsgraph=graph)
        require(mesh.polygons and len(mesh.uv_layers) == 1 and mesh.uv_layers[0].name == 'PaletteUV',
                f'{obj.name} 必须有面，且只能使用 PaletteUV')
        require(len(mesh.materials) == 1 and mesh.materials[0] and mesh.materials[0].name in ROLES,
                f'{obj.name} 必须使用一个 SEA_Matte、SEA_Metal 或 SEA_Gloss 材质')
        role = mesh.materials[0].name
        transform = evaluated.matrix_world
        require(transform.to_3x3().determinant() > 0, f'{obj.name} 请先应用负缩放或修复退化变换')
        mesh.transform(transform)
        duplicate = bpy.data.objects.new('Staged_' + obj.name, mesh)
        staged.objects.link(duplicate)
        (rotor_roles if rotor is not None and obj.name == rotor.get('object') else roles)[role].append(duplicate)
    if rotor is not None:
        require(sum(len(parts) for parts in rotor_roles.values()) == 1,
                f'旋转件对象不存在或不唯一：{rotor.get("object")}')
    # 按色板材质合批，变换只作用于内存中的导出网格；旋转件保持独立节点。
    batch = []
    for role, parts in sorted(roles.items()):
        bpy.ops.object.select_all(action='DESELECT')
        for obj in parts:
            obj.select_set(True)
        active = parts[0]
        bpy.context.view_layer.objects.active = active
        if len(parts) > 1:
            require(bpy.ops.object.join() == {'FINISHED'}, f'{role} 合批失败')
        name = f'{model}_{role.removeprefix("SEA_")}'
        active.name = name
        active.data.name = name
        require(active.name == name and active.data.name == name, f'请释放导出专用名称：{name}')
        batch.append(active)
    for role, parts in sorted(rotor_roles.items()):
        require(len(parts) == 1 and rotor.get('node') == f'{model}_Rotor_{role.removeprefix("SEA_")}',
                f'旋转件节点名不符合约定：{rotor.get("node")}')
        active = parts[0]
        active.name = rotor['node']
        active.data.name = rotor['node']
        require(active.name == rotor['node'] and active.data.name == rotor['node'],
                f'请释放导出专用名称：{rotor["node"]}')
        # Blender Z-up → Godot Y-up；球心必须与工作单一致，避免绕错点转动。
        corners = [active.matrix_world @ __import__('mathutils').Vector(corner) for corner in active.bound_box]
        center = [(min(c[i] for c in corners) + max(c[i] for c in corners)) / 2.0 for i in range(3)]
        godot_center = [center[0], center[2], -center[1]]
        require(all(abs(a - float(b)) <= 0.001 for a, b in zip(godot_center, rotor['center_m'])),
                f'旋转件球心与工作单不符：{godot_center} vs {rotor["center_m"]}')
        batch.append(active)
    bpy.ops.object.select_all(action='DESELECT')
    for obj in batch:
        obj.select_set(True)
    result = bpy.ops.export_scene.gltf(filepath=str(output), export_format='GLB', use_selection=True,
                                      export_image_format='NONE', export_animations=False,
                                      export_cameras=False, export_lights=False, export_yup=True)
    require(result == {'FINISHED'}, f'GLB 导出未完成：{result}')


if __name__ == '__main__':
    export(*sys.argv[sys.argv.index('--') + 1:])
