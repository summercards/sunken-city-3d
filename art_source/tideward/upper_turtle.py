"""Run in Blender from project root. UV.y stores limb membership, COLOR_0 the hand-mixed palette."""
import bpy, math, os
from math import sin,cos,pi,sqrt
from mathutils import Vector as V
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
verts=[];faces=[];colors=[];codes=[]
joint=0
def color(h):
 return tuple((int(h[j:j+2],16)/255)**2.2 for j in (0,2,4))+(1,)
dark=color("35403c");ink=color("171f20");olive=color("797a51");cream=color("dfca96")
skin=color("97a181");jade=color("61765f");umber=color("806341");bronze=color("b6935c")
def face(ids,c):
 faces.append(ids);colors.append(c);codes.append(joint)
def mix(a,b,t):
 return tuple(x*(1-t)+y*t for x,y in zip(a,b))
def add(p):
 verts.append(tuple(p));return len(verts)-1
def oval(p,r,c,n=12,m=7):
 rows=[]
 for j in range(m+1):
  b=pi*j/m
  row=[]
  for i in range(n):
   a=2*pi*i/n
   row.append(add((p[0]+r[0]*sin(b)*cos(a),p[1]+r[1]*sin(b)*sin(a),p[2]+r[2]*cos(b))))
  rows.append(row)
 for j in range(m):
  for i in range(n):
   k=(i+1)%n
   ids=[rows[j][i],rows[j+1][i],rows[j+1][k],rows[j][k]]
   if j==0:ids.pop()
   if j==m-1:ids.pop(2)
   face(ids,c)
def dome(x,y,h=0):
 return (.51*x*(1-.16*y),.715*y,.028+.245*max(0,1-x*x-y*y)**.70+h)
def tile(poly,c,small=False):
 center=sum((V(p) for p in poly),V((0,0)))/len(poly)
 rings=[(.985,.001,dark),(.945,.012,bronze),(.88,.022,c),(.68,.024,mix(c,cream,.16)),(.60,.025,c),(.35,.027,mix(c,bronze,.23))]
 if small:rings=[rings[i] for i in [0,1,2,5]]
 prev=None
 for scale,h,col in rings:
  row=[]
  for p in poly:
   x,y=center.lerp(V(p),scale)
   row.append(add(dome(x,y,h)))
  if prev:
   for i in range(len(poly)):face([prev[i-1],prev[i],row[i],row[i-1]],col)
  prev=row
 v=add(dome(center.x,center.y,.034))
 for i in range(len(poly)):face([prev[i-1],prev[i],v],mix(c,bronze,.35))
# Plastron, inset dark grout bed and scalloped rim.
oval((0,0,-.013),(.492,.681,.166),cream,24,10)
oval((0,-.018,.012),(.475,.66,.18),dark,28,10)
# Continuous backing catches light in the seams between scutes.
previous=None
for j in range(10,0,-1):
 row=[add(dome(.10*j*cos(i*pi/24),.10*j*sin(i*pi/24),-.006)) for i in range(48)]
 if previous:
  for i in range(48):face([previous[i-1],previous[i],row[i],row[i-1]],dark)
 previous=row
face(row,dark)
for i in range(24):
 def edge(k,r):
  t=(i+k)*pi/12
  return (r*cos(t),r*sin(t))
 tile([edge(0,.818),edge(0,1),edge(.5,1.015),edge(1,1),edge(1,.818)],
      [olive,umber,bronze][i%3],True)
# Five axial and eight pleural shields with real raised growth bands.
for i in range(5):
 lo,hi=-.80+i*.32,-.48+i*.32
 w0=.255 if i else .035;w1=.255 if i<4 else .035
 poly=[(-w0,lo),(w0,lo),(.395,(lo+hi)*.5),(w1,hi),(-w1,hi),(-.395,(lo+hi)*.5)]
 tile(poly,[umber,olive,jade,olive,umber][i])
for side in [-1,1]:
 for i in range(4):
  y=-.64+i*.32
  # Follow interlocking central shields, then return along the arc.
  edge_y=[-.749,-.36,0,.36,.749]
  lo=math.asin(edge_y[i]/.827);hi=math.asin(edge_y[i+1]/.827)
  poly=[(.395,y),(.255,y+.16),(.395,y+.32)]
  if i==0:poly.insert(0,(.035,-.80))
  if i==3:poly.append((.035,.80))
  poly+=[(.827*cos(t),.827*sin(t)) for t in [hi,(hi+lo)/2,lo]]
  if side==1:poly.reverse()
  tile([(x*side,y) for x,y in poly],[jade,olive,umber,olive][i])
 # Belly scutes.
 for i in range(4):
  y=(i-1.5)*.233
  oval((side*.133,y,-.152+.17*y*y),(.132,.12,.027),mix(cream,bronze,i*.055),10,4)
oval((0,.63,-.044),(.074,.194,.043),jade)
# Flexible neck, rounded skull, separate upper and lower beak.
joint=3
oval((0,-.627,.011),(.158,.268,.14),skin,16,8)
oval((0,-.802,.06),(.188,.219,.165),skin,18,10)
oval((0,-.859,-.009),(.169,.177,.081),cream,16,8)
oval((0,-.925,.022),(.139,.123,.026),dark,16,5)
oval((0,-.919,.066),(.151,.135,.068),mix(cream,skin,.43),16,8)
for s in [-1,1]:
 oval((s*.139,-.889,.11),(.059,.062,.064),cream)
 oval((s*.157,-.898,.111),(.046,.052,.05),umber)
 oval((s*.17,-.913,.111),(.038,.041,.043),ink)
 oval((s*.197,-.933,.127),(.009,.01,.009),cream,7,4)
 oval((s*.043,-1.041,.092),(.011,.008,.008),dark,7,4)
 for j,(x,y,z,r) in enumerate([(.06,-.864,.203,.04),(.062,-.769,.213,.044),(.119,-.793,.184,.033),(.167,-.776,.134,.026),(.181,-.823,.065,.019),(.16,-.741,.04,.018),(.136,-.612,.059,.016)]):
  oval((s*x,y,z),(r,r*1.22,.014),olive if j%2 else jade,8,4)
 # A foil built from elliptical cross sections with swept, tapered tips.
 for joint in [1,2]:
  if joint==1:
   profile=[(.25,-.4,-.04,.092,.06),(.42,-.45,-.04,.13,.075),(.56,-.49,-.038,.142,.06),(.72,-.477,-.05,.149,.043),(.9,-.399,-.065,.135,.039),(1.06,-.303,-.083,.106,.03),(1.18,-.213,-.115,.061,.022),(1.25,-.15,-.156,.008,.007)]
  else:
   profile=[(.12,.364,-.063,.087,.059),(.232,.475,-.06,.147,.056),(.316,.59,-.068,.153,.04),(.42,.654,-.093,.124,.033),(.489,.697,-.112,.063,.028),(.52,.737,-.127,.015,.012)]
  last=None
  for k,(x,y,z,width,depth) in enumerate(profile):
   row=[]
   for i in range(12):
    a=i*pi/6
    row.append(add((s*x,y+width*cos(a),z+depth*sin(a))))
   if last:
    for i in range(12):
     ids=[last[i-1],last[i],row[i],row[i-1]]
     c=skin if i in [1,6] else (jade if 1<i<6 else mix(skin,cream,.54))
     face(ids if s==1 else ids[::-1],c)
   else:face(row[::-1] if s==1 else row,skin)
   last=row
   if 0<k<len(profile)-1:
    for q in [-.575,.085,.62]:
     oval((s*x,y+q*width,z+depth*sqrt(1-q*q)),(.036 if joint==1 else .023,.2*width,.006),mix(olive,cream,.36),7,4)
  face(last if s==1 else last[::-1],skin)
 joint=3
mesh=bpy.data.meshes.new('KelpTurtle')
mesh.from_pydata(verts,[],faces);mesh.update()
uv=mesh.uv_layers.new(name='SkinRegion')
col=mesh.color_attributes.new(name='Shell',type='FLOAT_COLOR',domain='CORNER')
for i,f in enumerate(mesh.polygons):
 f.use_smooth=True
 for l in f.loop_indices:
  uv.data[l].uv=(.5,1-(codes[i]+.5)/8)
  col.data[l].color=colors[i]
obj=bpy.data.objects.new('KelpTurtle',mesh);bpy.context.collection.objects.link(obj)
mat=bpy.data.materials.new('KelpPatina');mat.use_nodes=True
t=mat.node_tree;vc=t.nodes.new('ShaderNodeVertexColor');vc.layer_name='Shell'
t.links.new(vc.outputs[0],t.nodes.get('Principled BSDF').inputs['Base Color'])
obj.data.materials.append(mat)
bpy.context.view_layer.objects.active=obj;obj.select_set(True)
mesh.calc_loop_triangles();print('TURTLE TRIS',len(mesh.loop_triangles))
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath('art_source/tideward/upper_turtle.blend'))
bpy.ops.export_scene.gltf(filepath=os.path.abspath('godot/assets/models/tideward/upper_turtle.glb'),export_format='GLB')
