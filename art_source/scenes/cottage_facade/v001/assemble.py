"""Blender 5.x — validate generated sources and create a linked preview assembly.

The 10 m mock-up exists only for seam and proportion review. Gameplay owns placement.
Run after make.py; pass -- --render for a four-view source proof.
"""
import bpy, hashlib, json, struct, math, sys
from pathlib import Path
from mathutils import Vector

BASE = Path(__file__).resolve().parent
ROOT = BASE.parents[3]
PALETTE = ROOT/'art_source/shared/palettes/sea_cabin_timber_8x8_512.png'
CATALOG = BASE/'catalog.json'
RECORDS = json.loads(CATALOG.read_text())
MASTER = BASE/'cottage_facade.blend'
PROOF = ROOT/'sea-work/CottageFacade'
PROOF.mkdir(parents=True,exist_ok=True)

def save(file, data):
    file.write_text(json.dumps(data,indent=2,ensure_ascii=False)+'\n')

def sha(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()

def key(row):
    return Path(row['source']).stem

def audit(row):
    source = ROOT/row['source']
    # Open each library and save a regular, directly editable project with UI.
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with bpy.data.libraries.load(str(source),link=False) as (src,dst):
        assert src.collections == [row['asset_id']]
        dst.collections = list(src.collections)
    coll = dst.collections[0]
    scene = bpy.context.scene
    scene.collection.children.link(coll)
    scene.unit_settings.system = 'METRIC'
    bpy.context.preferences.filepaths.save_version = 0
    for obj in coll.objects:
        if obj.name.startswith('DrapesClosed'):
            obj.hide_viewport = obj.hide_render = True
        for mat in obj.data.materials:
            for node in mat.node_tree.nodes:
                if node.type == 'TEX_IMAGE':
                    node.image.filepath = str(PALETTE)
    stage=source.with_name('clean.blend')
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_as_mainfile(filepath=str(stage),compress=True,relative_remap=True)
    stage.replace(source)
    bpy.ops.wm.open_mainfile(filepath=str(source),load_ui=False)
    coll = bpy.data.collections[row['asset_id']]
    assert coll.instance_offset.length == 0 and len(coll.objects)
    roles=set()
    bounds=[]
    triangles = 0
    for obj in coll.objects:
        assert obj.type=='MESH' and obj.matrix_local.is_identity
        mesh = obj.data
        bounds.extend(obj.bound_box)
        assert len(mesh.polygons)
        triangles += len(mesh.loop_triangles)
        for mat in mesh.materials:
            roles.add(mat.name)
            img=next(n for n in mat.node_tree.nodes if n.type=='TEX_IMAGE')
            assert img.interpolation=='Closest' and Path(bpy.path.abspath(img.image.filepath)).resolve()==PALETTE
        uv=mesh.uv_layers['PaletteUV'].data
        for face in mesh.polygons:
            pts=[uv[i].uv for i in face.loop_indices]
            assert len({(int(x*8),int(y*8)) for x,y in pts})==1
            assert all(.15 < coord*8 % 1 < .85 for p in pts for coord in p)
            assert abs(sum(x*yy-y*xx for (x,y),(xx,yy) in zip(pts,pts[1:]+pts[:1])))>.00001
    assert roles <= {'SEA_Matte','SEA_Gloss','SEA_Emission','SEA_Metal'}
    glb = ROOT/row['runtime_path']
    data = glb.read_bytes()
    meta = json.loads(data[20:20+struct.unpack_from('<I',data,12)[0]])
    assert not meta.get('images') and len(meta['nodes'])==len(coll.objects)
    assert triangles == sum(meta['accessors'][p['indices']]['count']//3 for m in meta['meshes'] for p in m['primitives'])
    assert triangles <= 18000
    row.update(source_sha256=sha(source),runtime_sha256=sha(glb),prefab_sha256=sha(ROOT/row['prefab']),
               category='fixture' if key(row)=='drapery' else 'structure',
               category_label='固定设施' if key(row)=='drapery' else '建筑结构',
               palette=str(PALETTE.relative_to(ROOT)),asset_key=key(row),
               component_contract='godot/src/ambient/scene_component.gd',
               instance_manifest=str((BASE/'component_instances.json').relative_to(ROOT)))
    info=dict(row,asset_ledger='assets/registry/ledgers/scenes.json#'+row['asset_id'],
              triangles=triangles,collection=coll.name,origin='bottom_center',front_axis='-Y',
              transform_basis='existing bay bottom centre',allow_rotation='yaw in 90-degree steps',
              material_roles=sorted(roles),collision='owned_by_host',verification='source_verified_runtime_pending',
              bounds_blender_m=[[round(f(v[i] for v in bounds),5) for i in range(3)] for f in [min,max]])
    save(ROOT/row['manifest'],info)

for row in RECORDS:
    audit(row)
save(CATALOG,RECORDS)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene
scene.unit_settings.system='METRIC'
sources={}
for row in RECORDS:
    with bpy.data.libraries.load(str(ROOT/row['source']),link=True) as (src,dst):
        dst.collections = list(src.collections)
    sources[key(row)] = dst.collections[0]

instances=[]
def place(k,location,rotation=0):
    obj=bpy.data.objects.new(k,None)
    scene.collection.objects.link(obj)
    obj.instance_type='COLLECTION'
    obj.instance_collection=sources[k]
    obj.location = location
    obj.rotation_euler.z=rotation
    instances.append(dict(asset_id=sources[k].name,instance_id=obj.name,
                          location_m=list(location),euler_xyz=[0,0,rotation]))

for x,side in [(-2.5,'w'),(2.5,'e')]:
    for y,end in [(-2.5,'s'),(2.5,'n')]:
        place('thatch_'+end+side,(x,y,5))
    for y,turn in [(-5,0),(5,math.pi)]:
        if y<0 and x>0:
            place('door',(x,y,0),turn)
        else:
            place('window',(x,y,0),turn)
            place('drapery',(x,y,0),turn)
    for y in [-2.5,2.5]:
        loc=(2*x,y,0)
        yaw=math.copysign(math.pi/2,x)
        place('wall' if y>0 else 'window',loc,yaw)
        if y<0: place('drapery',loc,yaw)
save(BASE/'component_instances.json',dict(source_preview=True,coordinates='Blender metres, XY plane, Z up; Godot (x,z,-y)',instances=instances))
bpy.ops.wm.save_as_mainfile(filepath=str(MASTER),compress=True,relative_remap=True)
bpy.ops.wm.open_mainfile(filepath=str(MASTER),load_ui=False)
scene=bpy.context.scene
assert len(scene.objects)==len(instances) and all(obj.instance_collection and obj.instance_collection.objects for obj in scene.objects)
print('COTTAGE SOURCE AUDIT PASS',len(RECORDS),len(instances))
if '--render' in sys.argv:
    scene.world = bpy.data.worlds.new('Sky')
    scene.world.color = (.48,.65,.8)
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 3
    scene.cycles.max_bounces = 2
    scene.cycles.use_denoising = True
    scene.render.resolution_x=864
    scene.render.resolution_y=648
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform='Standard'
    bpy.ops.object.light_add(type='SUN',location=(-6,-10,14))
    sun=bpy.context.object
    sun.rotation_euler = (-sun.location).to_track_quat('-Z','Y').to_euler()
    sun.data.energy=2.2
    sun.data.angle=.23
    bpy.ops.object.camera_add()
    cam=bpy.context.object
    scene.camera=cam
    cam.data.type='ORTHO'
    for name,location,target,scale in [
            ('full',(10,-23,11),(0,0,4.45),18),
            ('detail',(-8,-27,9),(-1.2,-5,4.5),9),
            ('top',(.1,-.2,30),(0,0,0),18),
            ('front',(0,-30,6),(0,0,5),15)]:
        cam.location=location
        cam.rotation_euler=(Vector(target)-cam.location).to_track_quat('-Z','Y').to_euler()
        cam.data.ortho_scale=scale
        scene.render.filepath=str(PROOF/(name+'.png'))
        bpy.ops.render.render(write_still=True)
