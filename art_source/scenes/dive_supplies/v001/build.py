"""Blender background authoring. The saved .blend is reopened before glTF export."""
from pathlib import Path
import json, sys
from math import pi, cos, sin, tau
import bpy

folder = Path(__file__).resolve().parent
root = folder.parents[3]
sys.path.insert(0, str(root/'art_source/tideward'))
from geometry import Builder
plan = json.loads((folder/'component_plan.json').read_text())
palette = root/plan['palette']
dest = root/'godot/assets/models/underwater/dive_supplies/v001/supply_case.glb'
source = folder/'supply_case.blend'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
mat = bpy.data.materials.new('SEA_Gloss')
mat.use_nodes = True
nodes = mat.node_tree.nodes
shader = nodes.get('Principled BSDF')
shader.inputs['Roughness'].default_value = .37
tex = nodes.new('ShaderNodeTexImage')
tex.image = bpy.data.images.load(str(palette))
tex.interpolation = 'Closest'
tex.location = (-410,260)
coords = nodes.new('ShaderNodeUVMap')
coords.uv_map = 'PaletteUV'
coords.location = (-680,260)
mat.node_tree.links.new(coords.outputs[0],tex.inputs[0])
mat.node_tree.links.new(tex.outputs[0],shader.inputs[0])


def output(g,name,origin):
    geo = bpy.data.meshes.new(name)
    geo.from_pydata([(x,-z,y) for x,y,z in g.xyz],[],g.polys)
    geo.update()
    uv = geo.uv_layers.new(name='PaletteUV')
    for face,t in zip(geo.polygons,g.tiles):
        # Inscribed islands leave >12 px around every face in its palette cell.
        for j,idx in enumerate(face.loop_indices):
            u = tau*j/face.loop_total
            uv.data[idx].uv = ((t%8+.5+.291*cos(u))/8,(7-t//8+.5+.291*sin(u))/8)
    geo.materials.append(mat)
    item = bpy.data.objects.new(name,geo)
    bpy.context.collection.objects.link(item)
    x,y,z = origin
    item.location = (x,-z,y)
    for key,ids in g.groups.items():
        item.vertex_groups.new(name=key).add(ids,1,'REPLACE')
    assert not geo.validate(), name


def torus(g,origin,r,tube,t,count=28,axis='y',stretch=1):
    verts,faces = [],[]
    for i in range(count):
        a = tau*i/count
        for j in range(6):
            b = tau*j/6
            x = (r+tube*cos(b))*cos(a)
            h = tube*sin(b)
            z = (r+tube*cos(b))*sin(a)*stretch
            p = (x,h,z) if axis=='y' else (x,z,-h)
            verts.append(tuple(u+v for u,v in zip(p,origin)))
            k = i*6+j
            l = i*6+(j+1)%6
            faces.append((k,l,(l+6)%(6*count),(k+6)%(6*count)))
    g.add(verts,faces,t)



def float_ring(g,x,y,z,r):
    torus(g,(x,y,z),r,r*.29,0,24,'z')
    for j in range(4):
        a=pi*j*.5
        g.box(x+r*cos(a),y+r*sin(a),z,.63*r,.57*r,.61*r,54,rz=a,b=.008)


g=Builder()
g.group='Enamel and gunwales'
B,C=g.box,g.cyl
B(0,.094,0,1.302,.111,.776,56,b=.069)
B(0,.156,0,1.233,.042,.704,38,b=.057)
for s in (-1,1):
    B(0,.344,.348*s,1.256,.424,.091,54,b=.035)
    B(s*.588,.345,0,.097,.429,.718,54,b=.031)
    B(0,.244,.397*s,1.133,.067,.018,0)
    B(0,.527,.364*s,1.317,.062,.095,23,b=.035)
    B(s*.612,.528,0,.096,.063,.732,23,b=.032)
    B(.645*s,.334,0,.047,.213,.322,23,b=.018)
    for j in range(4):
        B(.67*s,.288+.034*j,0,.019,.017,.223,60)
    for side in (-1,1):
        B(.542*s,.044,.289*side,.184,.088,.179,56,b=.026)
        B(.591*s,.337,.343*side,.113,.401,.107,11,b=.028)
        B(.595*s,.15,.343*side,.137,.184,.152,50,b=.046)
        B(.364*s,.303,.396*side,.102,.357,.048,23,b=.011)
        B(.364*s,.376,.431*side,.118,.153,.039,50,b=.014)
        B(.364*s,.385,.456*side,.072,.062,.018,13)
        for y in (.175,.471):
            C(.586*s,y,.422*side,.027,.027,15,8,'z')
    C(s*.371,.566,-.381,.043,.262,50,12,'x')
g.group='Rescue emblem'
C(0,.336,.405,.154,.05,23,24,'z')
float_ring(g,0,.336,.438,.104)
output(g,'Frame',(0,0,0))

g=Builder()
B,C=g.box,g.cyl
g.group='Gasket and handle'
B(0,.014,.377,1.336,.051,.827,50,b=.065)
B(0,.101,.377,1.299,.164,.794,54,b=.075)
B(0,.185,.377,1.199,.059,.696,53,b=.066)
B(0,-.012,.377,1.101,.021,.592,38,b=.023)
for s in (-1,1):
    B(s*.361,.155,.377,.11,.148,.768,23,b=.043)
    B(s*.361,.038,.775,.116,.266,.055,23,b=.019)
    B(s*.361,-.079,.815,.066,.081,.041,50,b=.011)
    B(s*.19,.232,.377,.097,.067,.159,50,b=.027)
    C(s*.19,.279,.377,.024,.129,11)
    B(.58*s,.107,.377,.063,.167,.656,0,b=.016)
    for t in (-1,1):
        B(.59*s,.103,.377+.312*t,.133,.143,.159,50,b=.034)
        C(.592*s,.18,.377+.319*t,.022,.025,15,8)
C(0,.334,.377,.032,.419,23,12,'x')
for j in range(-3,4):
    C(j*.043,.334,.377,.034,.021,58,10,'x')
output(g,'Cover',(0,.566,-.377))

g=Builder()
C,B=g.cyl,g.box
g.group='Porcelain bottle'
C(0,-.072,0,.16,.55,19,24)
g.ball(0,.195,0,.161,.131,.161,16,16)
g.ball(0,-.344,0,.161,.073,.161,19,16)
for y in (-.231,.144):
    C(0,y,0,.17,.056,23,24)
    C(0,y,0,.173,.027,50,24)
C(0,-.375,0,.168,.094,56,20)
C(0,-.356,0,.17,.015,60,20)
g.group='Raised lettering'
torus(g,(-.036,-.046,.161),.046,.012,4,16,'z',1.39)
for y in (-.041,-.083,-.125):
    B(.063,y,.164,.058,.012,.016,4)
for x,y in ((.087,-.062),(.039,-.104)):
    B(x,y,.164,.011,.052,.016,4)
g.group='Valve wheel'
C(0,.304,0,.076,.109,50,12)
C(0,.367,0,.043,.124,11,10)
C(.038,.344,0,.048,.232,50,10,'x')
C(.153,.344,0,.061,.034,23,10,'x')
torus(g,(0,.431,0),.096,.023,54,16)
for j in range(3):
    a=j*tau/3
    g.rod((0,.431,0),(.095*cos(a),.431,.095*sin(a)),.014,54)
C(0,.431,0,.03,.044,54)
output(g,'Oxygen',(-1.21,.49,0))

g=Builder()
C,B=g.cyl,g.box
g.group='Bakelite dial'
for radius,z,depth,t in ((.233,-.041,.137,56),(.215,.026,.093,50),(.182,.076,.018,0)):
    C(-.068,.123,z,radius,depth,t,32,'z')
torus(g,(-.068,.123,.089),.199,.02,11,24,'z')
for j in range(15):
    a=-2.19+4.38*j/14
    B(-.068+.145*sin(a),.123+.145*cos(a),.091,.016,.048 if j%2==0 else .032,.009,54 if j<4 else 38,rz=-a)
g.rod((-.09,.095,.104),(.036,.2,.104),.012,54,7)
C(-.068,.123,.11,.031,.03,56,12,'z')
C(-.068,.123,.129,.016,.01,50,10,'z')
g.group='Flexible loop'
points=[(-.066,-.08,-.02),(-.064,-.185,-.02),(.014,-.278,-.02),(.156,-.302,-.02),(.284,-.253,-.02),(.312,-.159,-.02),(.293,-.042,-.02),(.257,.022,-.02)]
for a,b in zip(points,points[1:]):
    g.rod(a,b,.041,56,9)
    g.ball(*b,.042,.042,.042,56,8)
    mid=tuple(.45*u+.55*v for u,v in zip(a,b))
    g.rod(mid,tuple(.27*u+.73*v for u,v in zip(a,b)),.044,58,8)
C(-.065,-.109,-.02,.061,.079,50,10)
C(.258,.069,-.02,.074,.119,50,10)
B(.256,.154,-.018,.161,.076,.111,23,b=.027)
B(.258,.196,-.018,.203,.028,.137,56,b=.014)
output(g,'Regulator',(0,.446,-1.15))

g=Builder()
B,C=g.box,g.cyl
g.group='Diamond net'
for j in range(5):
    y=-.143-j*.073
    for k in range(-3,4):
        x=.086*k
        if abs(k)==3 and j%2:continue
        if j%2==0:
            for sign in (-1,1):
                if abs(x+sign*.043)<.254:
                    g.rod((x,y,-.056),(x+sign*.043,y-.073,-.049),.009,37,5)
        else:
            for sign in (-1,1):
                g.rod((x+sign*.043,y,-.049),(x,y-.073,-.056),.009,18,5)
for s in (-1,1):
    g.rod((.257*s,-.11,-.053),(.218*s,-.509,-.055),.016,38,6)
g.rod((-.224,-.509,-.055),(.224,-.509,-.055),.014,37,6)
g.group='Six spoke reel'
C(0,.076,0,.184,.229,37,20,'z')
for j in range(-2,3):
    torus(g,(0,.076,.043*j),.195,.026,17 if j%2 else 18,22,'z')
for sign in (-1,1):
    z=.139*sign
    torus(g,(0,.076,z),.258,.028,50,24,'z')
    for k in range(6):
        a=k*tau/6
        B(.149*cos(a),.076+.149*sin(a),z,.226,.056,.039,9,rz=a,b=.013)
    C(0,.076,z,.09,.064,23,14,'z')
    C(0,.076,z*1.22,.054,.034,50,12,'z')
B(.084,.117,.204,.236,.055,.033,11,rz=.457,b=.009)
C(.173,.16,.252,.038,.116,54,10,'z')
output(g,'Net',(1.21,.578,0))

bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True,relative_remap=True)
bpy.ops.wm.open_mainfile(filepath=str(source))
assert bpy.data.images.get(palette.name).has_data or Path(bpy.path.abspath(bpy.data.images.get(palette.name).filepath)).is_file()
bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',export_image_format='NONE',export_texcoords=True,export_animations=False)
glb=dest.read_bytes()
data=json.loads(glb[20:20+int.from_bytes(glb[12:16],'little')])
assert len(data['meshes'])==5 and not data.get('images')
total=0
for m in data['meshes']:
    primitive,=m['primitives']
    assert 'TEXCOORD_0' in primitive['attributes']
    count=data['accessors'][primitive['indices']]['count']//3
    total+=count
    print(m['name'],count)
assert total<=plan['budget_triangles']
print('Total',total)
