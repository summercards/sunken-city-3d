"""Reopen, check bake against static stages, and export the editable module set."""
import bpy,bmesh,json,math,sys
from mathutils import Vector as V
from pathlib import Path
assert bpy.app.background
src=Path(bpy.data.filepath).parent
out=Path('sea-work/round_home/v003').resolve()
s=bpy.context.scene
records=json.loads((src/'component_instances.json').read_text())
units=src/'components';units.mkdir(exist_ok=True)
proof=[]
for k in range(8):
    s.frame_set(k*42+39)
    count=tris=faces=0
    for row in records:
        o=bpy.data.objects[row['id']]
        active=row['stage']<=k<row['until']
        assert active == o.visible_get() == (not o.hide_render),(k,o.name)
        if not active: continue
        assert (o.location-V(row['pivot'])).length<1e-4 and (o.scale-V((1,1,1))).length<1e-4
        copy=bpy.data.objects['S%d-%s'%(k,row['id'])]
        assert copy.data==o.data
        assert (copy.location-V(((k%4-1.5)*46,60+k//4*54,0))-o.location).length<1e-4
        rep=20 if row['id']=='Storey' else 1
        count+=rep;tris+=row['triangles']*rep;faces+=len(o.data.polygons)*rep
    proof.append(dict(stage=k,meshes=count,triangles=tris,faces=faces))
for img in bpy.data.images:
    if img.source=='FILE' and img.users:assert Path(bpy.path.abspath(img.filepath)).is_file()
for row in records:
    name=row['id']
    original=bpy.data.objects[name]
    scene=bpy.data.scenes.new('Kit_'+name)
    o=bpy.data.objects.new(name,original.data)
    scene.collection.objects.link(o)
    bpy.data.libraries.write(str(units/(name+'.blend')),{scene},path_remap='RELATIVE_ALL',compress=True)
    bpy.data.scenes.remove(scene)
    bpy.data.objects.remove(o,do_unlink=True)
for row in records:
    name=row['id']
    with bpy.data.libraries.load(str(units/(name+'.blend')) ,link=True) as (source,target):
        target.scenes=source.scenes
    sc=target.scenes[0]
    assert len(sc.objects)==1
    obj=sc.objects[0]
    assert obj.location.length<.0001 and len(obj.data.vertices)==row['vertices']
    for node in obj.data.materials[0].node_tree.nodes:
        if node.type=='TEX_IMAGE':assert Path(bpy.path.abspath(node.image.filepath,library=node.image.library)).is_file()
    bpy.data.scenes.remove(sc)
print(proof)
(out/'stage-proof.json').write_text(json.dumps(proof,indent=2))

# Verify the saved geometry after resolving every installation transform.
# Checking only the central column or object bounds misses flat extensions.
def points(name):
    mesh=bpy.data.objects[name]
    return [mesh.matrix_world@v.co for v in mesh.data.vertices]
center=V((-1.075,1.145,0))
def radius(v):
    return (v-center).xy.length
for name in ('Drum','Apron','RearPaving','Pavement','Repair','Storey'):
    assert max(radius(v) for v in points(name))<21.341, name
rim=[v for v in points('Apron') if abs(v.z-10.246)<.0001]
error=max(min((q.xy-(center+V((math.sin(a),-math.cos(a),0))*21.30).xy).length
              for q in rim) for a in (k*math.tau/96 for k in range(96)))
assert error<.0001, error
soil=bpy.data.objects['RootSoil']
assert (soil.location.xy-center.xy).length<.0001
s.frame_set(123)
assert min(radius(v) for v in points('EcoTree2'))<.04
s.frame_set(333)
roots=[v for v in points('EcoTree7') if v.z<10.195]
assert min(v.z for v in roots)<10 and max(map(radius,roots))>1.12
(out/'circle.json').write_text(json.dumps(dict(center_models=[-1.075,-1.145],rim_vertices=96,
    radius=21.3,max_error_m=error,root_min_y=min(v.z for v in roots),root_span_m=max(map(radius,roots))),indent=2))
