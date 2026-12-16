"""Build the isolated oxygen vent model, reopen the Blender source and export."""
from pathlib import Path
from math import cos, sin, tau
from random import Random
import bpy, bmesh, json

D=Path(__file__).resolve().parent
ROOT=D.parents[3]
cfg=json.loads((D/'oxygen_vent_plan.json').read_text())
out=ROOT/'godot/assets/models/underwater/dive_supplies/v001/oxygen_vent.glb'
source=D/'oxygen_vent.blend'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
verts=[];faces=[];tiles=[]
rng=Random(3915)


def sweep(loops,colors):
    n=len(loops[0])
    for j,loop in enumerate(loops):
        s=len(verts)
        verts.extend((x,-z,y) for x,y,z in loop)
        if j==0:
            faces.append(tuple(range(s,s+n)));tiles.append(colors[0])
        else:
            for i in range(n):
                m=(i+1)%n
                faces.append((s-n+i,s+i,s+m,s-n+m));tiles.append(colors[j-1])
    faces.append(tuple(reversed(range(s,s+n))));tiles.append(colors[-1])


def rock(x,z,y,w,d,h,t,turn=0,n=9):
    corners=[(i*tau/n,rng.uniform(.83,1.12),rng.uniform(-.13,.10)) for i in range(n)]
    loops=[]
    for height,scale in [(0,.81),(.20,1),(.79,.93),(1,.72)]:
        ring=[]
        for a,r,dy in corners:
            u=w*(cos(a)*r*scale+.09*height);v=d*sin(a)*r*scale
            ring.append((x+u*cos(turn)-v*sin(turn), y+height*h*(1+dy), z+u*sin(turn)+v*cos(turn)))
        loops.append(ring)
    sweep(loops,[56,t,t+1,t+1])


def tube(x,z,y,r,h,c):
    sweep([[(x+r*k*cos(a*tau/6)+dy*.28*h,y+h*dy,z+r*k*sin(a*tau/6)) for a in range(6)]
          for dy,k in [(0,1),(.7,.76),(.94,.77),(1,.64),(.97,.38),(.61,.33)]],[c,c,5,1,58,56])


rock(0,0,0,1.43,1.02,.224,56,n=14)
# Two opposing broken lips with irregular negative space between them.
for side in (-1,1):
    seam=[(-1.24,.16),(-.98,.08),(-.66,.12),(-.48,-.03),(-.29,.05),
          (-.01,-.048),(.27,.05),(.56,-.098),(.74,-.017),(.97,-.07),(1.19,-.12)]
    edge=[(x,z+side*.105,.48+.13*cos(x*3)+rng.uniform(-.079,.065)) for x,z in seam]
    edge.extend([(1.1,.39*side,.41),(.64,.673*side,.65),(.04,.77*side,.73),(-.75,.62*side,.51),(-1.18,.41*side,.36)])
    if side<0:edge.reverse()
    sweep([[(x*k,.08+(h-.08)*dy,z*k) for x,z,h in edge]
          for k,dy in [(.91,0),(1.08,.32),(1,.83),(.91,1)]],[56,58 if side<0 else 57,59,60 if side<0 else 59])
rock(.04,-.84,.015,.49,.36,.94,58)
rock(.57,-.72,.021,.33,.3,.71,57)
rock(-.57,-.68,.02,.41,.39,.74,57)
for i in range(16):
    a=tau*i/16
    rock(1.31*cos(a),.87*sin(a),0,rng.uniform(.20,.4),.265,rng.uniform(.18,.43),rng.choice([57,58,59]),a)
for i in range(22):
    a=tau*i/22+.08
    rock(1.61*cos(a),1.095*sin(a),0,.105,.136,rng.uniform(.10,.19),rng.choice([58,59,60]),a,6)
for x,z,y in [(-.61,-.56,.58),(.60,-.70,.51),(-.75,.52,.33),(.71,.48,.31),(.08,-.83,.82)]:
    for i in range(4):
        a=i*2.51
        tube(x+.07*i**.5*cos(a),z+.06*i**.5*sin(a),y-.055,
             rng.uniform(.038,.069),rng.uniform(.18,.28),rng.choice([7,36,60]))
for x,z in [(-1.26,-.41),(.63,.88),(1.16,-.45)]:
    for i in range(4):
        tube(x+sin(i*1.52)*.122,z+cos(i*1.52)*.122,.11,.083,.34+.25*cos(i*1.22)*.62,37)
mesh=bpy.data.meshes.new('Vent')
mesh.from_pydata(verts,[],faces)
mesh.update()
assert not mesh.validate()
bm=bmesh.new();bm.from_mesh(mesh)
assert all(e.is_manifold for e in bm.edges)
bm.free()
uv=mesh.uv_layers.new(name='PaletteUV')
for f,t in zip(mesh.polygons,tiles):
    for i,j in enumerate(f.loop_indices):
        k=i*tau/f.loop_total
        uv.data[j].uv=((t%8+.5+.29*cos(k))/8,(7-t//8+.5+.29*sin(k))/8)
mat=bpy.data.materials.new('SEA_Matte')
mat.use_nodes=True
node=mat.node_tree.nodes.new('ShaderNodeTexImage')
node.image=bpy.data.images.load(str(ROOT/cfg['palette']))
node.interpolation='Closest'
bsdf=mat.node_tree.nodes.get('Principled BSDF')
mat.node_tree.links.new(node.outputs['Color'],bsdf.inputs['Base Color'])
bsdf.inputs['Roughness'].default_value=.86
mesh.materials.append(mat)
obj=bpy.data.objects.new('Vent',mesh)
bpy.context.collection.objects.link(obj)
bpy.ops.wm.save_as_mainfile(filepath=str(source),relative_remap=True)
bpy.ops.wm.open_mainfile(filepath=str(source))
bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',export_image_format='NONE',export_animations=False)
raw=out.read_bytes()
data=json.loads(raw[20:20+int.from_bytes(raw[12:16],'little')])
prim=data['meshes'][0]['primitives'][0]
tri=data['accessors'][prim['indices']]['count']//3
assert tri<=cfg['budget_triangles'] and not data.get('images') and 'TEXCOORD_0' in prim['attributes']
print('Triangles',tri,data['accessors'][prim['attributes']['POSITION']])
