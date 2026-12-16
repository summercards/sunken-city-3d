"""Blender -b -P art_source/tideward/shore_crab.py (project root)."""
import bpy, math, os
from mathutils import Vector as V
from math import sin,cos,pi
bpy.ops.wm.read_factory_settings(use_empty=True)
verts=[];faces=[];colors=[];codes=[]
palette=[(1,.16,.036,1),(1,.56,.12,1),(1,.89,.49,1),(.39,.034,.02,1),(.007,.012,.025,1),(.98,1,.98,1),(1,.29,.052,1)]
joint=0
def face(a,c):
 faces.append(a); colors.append(palette[c]);codes.append((c,joint))
def shell(p,r,c,n=10,m=6,axis=None):
 o=len(verts)
 for j in range(m+1):
  b=pi*j/m
  for i in range(n):
   a=2*pi*i/n
   v=V((r[0]*sin(b)*cos(a),r[1]*sin(b)*sin(a),r[2]*cos(b)))
   if axis:v=axis@v
   verts.append(V(p)+v)
 for j in range(m):
  for i in range(n):
   a=o+j*n+i;b=o+j*n+(i+1)%n
   if j==0:face((a,a+n,b+n),c)
   elif j==m-1:face((a,a+n,b),c)
   else:face((a,a+n,b+n,b),c)
def link(p,q,r,c,n=7):
 a,b=V(p),V(q)
 shell((a+b)*.5,(r,r,(a-b).length*.62),c,n,4,(b-a).to_track_quat('Z','Y'))
shell((0,0,.247),(.337,.256,.14),1,16,8)
shell((0,0,.30),(.36,.272,.144),0,20,8)
shell((0,0,.305),(.365,.279,.045),6,20,4)
for side in [-1,1]:
 s=side
 joint=0
 for x,y,z,rad in [(.09,.1,.428,.036),(.205,.06,.415,.027),(.13,.165,.398,.024),(.29,-.035,.38,.018)]:
  shell((s*x,y,z),(rad,rad,.012),2,7,4)
 for i in range(3):
  shell((s*(.29+.027*i),.11-.065*i,.33),(.062,.04,.035),6,7,4)
 link((s*.097,-.15,.355),(s*.134,-.198,.514),.034,6)
 shell((s*.137,-.2,.507),(.078,.068,.088),2,12)
 shell((s*.137,-.25,.508),(.059,.042,.072),4,12)
 shell((s*.124,-.288,.532),(.018,.012,.021),5,7,4)
 shell((s*.158,-.29,.497),(.008,.006,.010),5,6,4)
 link((s*.066,-.269,.304),(0,-.273,.284),.009,3)
 for k in range(4):
  joint=1+(k+int(s>0))%2
  x=(.46,.505,.50,.43)[k]; y=(k-1.5)*.143+.038
  a=(s*.218,y*.55,.217);b=(s*x,y,.244);c=(s*(x+.087),y*1.18,.094);d=(s*(x+.082),y*1.26,.009)
  link(a,b,.039,3);link(b,c,.041,0);link(c,d,.024,1)
  shell(b,(.042,.039,.044),6,7,4)
 joint=3+int(s>0)
 link((s*.216,-.126,.216),(s*.395,-.285,.292),.053,3)
 shell((s*.398,-.316,.326),(.119,.11,.122),0,12,7)
 shell((s*.39,-.39,.35),(.105,.053,.08),6,10,5)
 link((s*.426,-.355,.339),(s*.421,-.44,.49),.05,1)
 link((s*.328,-.36,.35),(s*.286,-.433,.47),.042,2)
 shell((s*.415,-.42,.483),(.027,.025,.033),2,7,4)
mesh=bpy.data.meshes.new('ShoreCrab')
mesh.from_pydata(verts,[],faces);mesh.update()
uv=mesh.uv_layers.new(name='Palette_Gait')
col=mesh.color_attributes.new(name='Shell',type='FLOAT_COLOR',domain='CORNER')
for i,f in enumerate(mesh.polygons):
 f.use_smooth=True
 c,j=codes[i]
 for l in f.loop_indices:
  uv.data[l].uv=((c+.5)/8,1-(j+.5)/8)
  col.data[l].color=colors[i]
obj=bpy.data.objects.new('ShoreCrab',mesh);bpy.context.collection.objects.link(obj)
mat=bpy.data.materials.new('Apricot');mat.use_nodes=True
t=mat.node_tree;vc=t.nodes.new('ShaderNodeVertexColor');vc.layer_name='Shell'
t.links.new(vc.outputs[0],t.nodes.get('Principled BSDF').inputs['Base Color'])
obj.data.materials.append(mat)
bpy.context.view_layer.objects.active=obj;obj.select_set(True)
mesh.calc_loop_triangles();print('CRAB TRIS',len(mesh.loop_triangles))
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath('art_source/tideward/shore_crab.blend'))
bpy.ops.export_scene.gltf(filepath=os.path.abspath('godot/assets/models/tideward/shore_crab.glb'),export_format='GLB')
