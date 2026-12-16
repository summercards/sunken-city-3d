"""Export a reviewed SEA enamel master to a fresh candidate, not to the live project."""
from hashlib import sha256
import json
from pathlib import Path
import struct
import sys

import bpy
from mathutils import Vector

here = Path(__file__).resolve().parent
contract = json.loads((here / 'asset_contract.json').read_text())
meta = json.loads((here / 'reef_speargun.manifest.json').read_text())
source = here / Path(contract['source']).name
assert meta['source_sha256'] == sha256(source.read_bytes()).hexdigest()
assert meta['asset_id'] == contract['asset_id']
work = Path(sys.argv[sys.argv.index('--')+1]).resolve()
model = work / Path(contract['stable_glb']).name
assert not model.exists() and work.is_dir()
bpy.ops.wm.open_mainfile(filepath=str(source))
root = bpy.data.collections[contract['source_collection']]
obj, = root.children['02_游戏输出_整合模型'].objects
assert obj.name == contract['logical_id'] and obj.matrix_world.is_identity
assert [m.name for m in obj.data.materials] == contract['material_roles']
assert set(root.children['80_挂点_交互接口'].objects.keys()) == set(contract['anchor_contract'])
for name, anchor in [('HoldAnchor','hold_anchor'),('Tip','tip')]:
    p = bpy.data.objects[name].location
    assert (Vector((p.x,p.z,-p.y))-Vector(meta[anchor])).length < 1e-5
bpy.ops.object.select_all(action='DESELECT')
obj.select_set(True)
bpy.context.view_layer.objects.active = obj
obj.modifiers.new(name='Runtime',type='TRIANGULATE')
bpy.ops.export_scene.gltf(filepath=str(model),export_format='GLB',use_selection=True,
    export_apply=True,export_animations=False,export_image_format='NONE',
    export_vertex_color='NAME',export_vertex_color_name='Enamel',export_all_vertex_colors=False)
blob = model.read_bytes()
glb = json.loads(blob[20:20+struct.unpack_from('<I',blob,12)[0]])
mesh, = glb['meshes']
prim, = mesh['primitives']
assert len(glb['materials']) == 1 and len(glb['nodes']) == 1
assert not any(glb.get(k) for k in ['animations', 'images', 'skins', 'cameras'])
assert set(prim['attributes']) >= {'POSITION','NORMAL','COLOR_0','TEXCOORD_0'}
# With image export disabled Blender can put white into slot 0 and enamel into slot 1.
assert 'COLOR_1' not in prim['attributes']
color = glb['accessors'][prim['attributes']['COLOR_0']]
view = glb['bufferViews'][color['bufferView']]
start = 28 + struct.unpack_from('<I',blob,12)[0] + view.get('byteOffset',0) + color.get('byteOffset',0)
rgba = struct.Struct('<' + {'VEC3':3,'VEC4':4}[color['type']] * {5121:'B',5123:'H',5126:'f'}[color['componentType']])
assert len({rgba.unpack_from(blob,start+i*view.get('byteStride',rgba.size)) for i in range(color['count'])}) == 6
positions = glb['accessors'][prim['attributes']['POSITION']]
bounds = {k:positions[k] for k in ['min','max']}
w,d,h = [contract['dimensions_m'][k] for k in ('width','depth','height')]
assert (Vector(bounds['min'])-Vector((-w/2, 0, -d/2))).length < 1e-5
assert (Vector(bounds['max'])-Vector((w/2, h, d/2))).length < 1e-5
result = dict(runtime_sha256=sha256(blob).hexdigest(), visual_aabb=bounds,
              triangles=glb['accessors'][prim['indices']]['count']//3)
(work/'export.json').write_text(json.dumps(result,indent=2)+'\n')
print(result)
