from pathlib import Path
from collections import Counter
import bpy,json,math,hashlib,os
from mathutils import Matrix, Vector
R=Path(__file__).resolve().parents[3]; D=R/'art_source/scenes/ocean_market_courtyard/v001'; W=Path(os.environ.get('SEA_WORK_ROOT',R.parent/'sea-work'))/'ocean_market_courtyard/v001'; M=D/'ocean_market_courtyard_v001.blend'
plan=json.loads((D/'component_plan.json').read_text()); cat=json.loads((D/'component_catalog.json').read_text()); pal=(R/cat['palette']).resolve(); rows=cat['components']; instances=json.loads((D/'component_instances.json').read_text())['instances']; sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def dump(p,obj):p.write_text(json.dumps(obj,ensure_ascii=False,indent=2)+'\n')
def audit(c,p):
 meshes=[o for o in c.objects if o.type=='MESH']; assert meshes and len(c.objects)==len(meshes)+1 and c.instance_offset.length<1e-7,c.name
 assert all(o.matrix_basis==Matrix.Identity(4) for o in c.objects),c.name
 verts=[v.co for o in meshes for v in o.data.vertices]; lo=[min(v[i] for v in verts) for i in range(3)]; hi=[max(v[i] for v in verts) for i in range(3)]
 assert abs(lo[2])<1e-5 and all(abs(lo[i]+hi[i])<1e-5 for i in range(2)),(c.name,lo,hi)
 faces=tris=0
 for o in meshes:
  me=o.data; assert len(me.uv_layers)==1 and me.uv_layers.active.name=='PaletteUV' and me.uv_layers.active.active_render,o.name
  assert len(me.materials)==1 and me.materials[0].name in ('SEA_Matte','SEA_Metal','SEA_Gloss'),o.name
  nodes=me.materials[0].node_tree.nodes; im=next(n for n in nodes if n.type=='TEX_IMAGE'); assert im.interpolation=='Closest' and Path(bpy.path.abspath(im.image.filepath)).resolve()==pal and im.image.packed_file is None,(p,im.image.filepath)
  assert any(n.type=='UVMAP' and n.uv_map=='PaletteUV' for n in nodes)
  uv=me.uv_layers.active.data
  for face in me.polygons:
   seq=[uv[i].uv for i in face.loop_indices]; x,y=(math.floor(a*8) for a in seq[0]); assert all(.124<(v.x*8-x)<.876 and .124<(v.y*8-y)<.876 for v in seq),(c.name,face.index)
   assert abs(sum(a.x*b.y-b.x*a.y for a,b in zip(seq,seq[1:]+seq[:1])))>1e-8,(c.name,face.index)
   faces+=1; tris+=len(seq)-2
 return faces,tris
s=bpy.context.scene; assert len(rows)==len(plan['components'])<=50 and len(instances)==len({r['instance_id'] for r in instances}); counts=Counter(r['component_key'] for r in instances)
assert sha(D/'reference.jpg')==plan['reference_sha256'] and sha(pal)==cat['palette_sha256']
maincounts={row['slug']:audit(bpy.data.collections[row['collection']],M) for row in rows}
assert not any(o.type=='MESH' for o in s.objects)
assert len([o for o in s.objects if o.type=='LIGHT'])==3 and all('90 ' in o.users_collection[0].name for o in s.objects if o.type=='LIGHT')
s.frame_set(1); heights={o.name:o.location.z for o in s.objects if o.instance_type=='COLLECTION'}
s.frame_set(150); xyz=[[],[],[]]
for row in instances:
 o=s.objects[row['instance_id']]; assert o.instance_type=='COLLECTION' and o.instance_collection.name==row['collection']; assert o.animation_data.action and heights[o.name]-o.location.z>5; assert (o.location-Vector(row['location_m'])).length<1e-6
 for ob in o.instance_collection.objects:
  if ob.type!='MESH':continue
  for v in ob.bound_box:
   for a,u in enumerate(o.matrix_world@Vector(v)):xyz[a].append(u)
faces=tris=0; deps=bpy.context.evaluated_depsgraph_get()
for inst in deps.object_instances:
 if inst.object.type=='MESH':
  mesh=inst.object.data; mesh.calc_loop_triangles(); faces+=len(mesh.polygons); tris+=len(mesh.loop_triangles)
assert tris==sum(maincounts[k][1]*n for k,n in counts.items()),(tris,counts)
for row in rows:
 p=R/row['component_blend']; p.parent.mkdir(parents=True,exist_ok=True)
 bpy.ops.wm.read_factory_settings(use_empty=True)
 with bpy.data.libraries.load(str(M),link=False) as (src,dst):dst.collections=[row['collection']]
 s=bpy.context.scene; s.collection.children.link(dst.collections[0]); s.name='Component | '+row['slug']; s.unit_settings.system='METRIC'; s['asset_id']=row['component_id']
 for im in bpy.data.images:
  if im.source=='FILE':im.filepath=bpy.path.relpath(str(pal),start=str(p.parent))
 for screen in bpy.data.screens:
  for area in screen.areas:
   if area.type=='VIEW_3D':
    a=area.spaces.active; a.shading.type='MATERIAL'; a.region_3d.view_location=(0,0,row['bounds'][1][2]*.48); a.region_3d.view_distance=max(b-a for a,b in zip(*row['bounds']))*1.7
 bpy.context.preferences.filepaths.save_version=0; bpy.ops.wm.save_as_mainfile(filepath=str(p),compress=True,relative_remap=False)
 bpy.ops.wm.open_mainfile(filepath=str(p),load_ui=False)
 assert audit(bpy.data.collections[row['collection']],p)==maincounts[row['slug']]
 row['source_sha256']=sha(p); assert counts[row['slug']]==row['instance_count']>0
 dump(p.parent/'asset_manifest.json',dict(row,asset_id=row['component_id'],source=row['component_blend'],version='v001',license=plan['reference_license'],runtime_status='pending'))
dump(D/'component_catalog.json',cat)
report=dict(passed=True,source_sha256=sha(M),components=len(rows),packages_reopened=len(rows),instances=len(instances),unique_faces=sum(x[0] for x in maincounts.values()),expanded_faces=faces,expanded_triangles=tris,assembly_bounds_m=[[round(min(a),3) for a in xyz],[round(max(a),3) for a in xyz]],animation_frames=[1,150],palette_sha256=sha(pal),runtime_status='pending')
dump(D/'source_verification.json',report); print('OMC_QA',report,flush=True)
