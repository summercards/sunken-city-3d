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
dest = root/'godot/assets/models/underwater/echo_reef/v001/echo_reef.glb'
source = folder/'echo_reef.blend'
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


def shell(g,x,y,z,angle,h,w,t,pale,flutes):
    # Doubled, scalloped radial fan with a rolled outer growth lip.
    verts,faces,tiles = [],[],[]
    n = flutes*4+1
    for row,(r,dz) in enumerate(((.09,-.047),(.57,-.086),(.96,-.036),(1,.025),(.94,.061),(.48,.103),(.088,.047))):
        for j in range(n):
            a = (j/(n-1)-.5)*2.12
            flute = .5-.5*cos(.5*pi*j)
            q = r*(1-.057*(1-flute))
            u,v = w*q*sin(a), h*q*(.38+.62*cos(a))
            verts.append((x+u*cos(angle)+v*sin(angle),y+v*cos(angle)-u*sin(angle),z+dz+.053*q*flute))
            if j and row:
                k = len(verts)-1
                faces.append((k-n-1,k-n,k,k-1))
                tiles.append(pale if row in (2,4) else 15 if row==3 else t)
    for j in (0,n-1):
        for k in range(3):
            face = (j+n*k,j+n*(k+1),j+n*(5-k),j+n*(6-k))
            if k == 2: face = (j+n*2,j+n*3,j+n*4)
            faces.append(face if j==0 else face[::-1])
            tiles.append(t)
    for j in range(n-1):
        faces.append((j+1,j,j+6*n,j+6*n+1))
        tiles.append(t)
    # The contour winds toward the hinge on the viewer-facing surface.
    g.add(verts,[q[::-1] for q in faces],tiles)


def buoy(i):
    g = Builder()
    tone,pale,dark = ((19,17,23),(43,41,45),(53,49,55))[i]
    g.group='Float'
    g.cyl(0,-.717,0,.85,.291,23,22)
    g.cyl(0,-.548,0,.789,.095,50,22)
    torus(g,(0,-.664,0),.878,.158,tone)
    torus(g,(0,-.881,0),.736,.049,8,18)
    for j in range(8):
        a=tau*(j+.5)/8
        g.box(.906*sin(a),-.653,.906*cos(a),.162,.314,.284,0,ry=a,b=.045)
    g.group='Mooring'
    g.cyl(0,-1.001,0,.359,.22,38,12)
    for j in range(2):
        torus(g,(0,-1.26-j*.33,0),.149,.038,50 if j==0 else 11,12,'z',1.36)
    for sign in (-1,1):
        p=(sign*.147,-1.042,0)
        for j in range(3):
            q=(sign*(.37+.077*j),-1.189-.16*j,.112*sin(j))
            g.rod(p,q,.048-.01*j,37 if j%2==0 else 36,5)
            p=q
    g.group='Saddle'
    g.cyl(0,-.451,0,.381,.149,dark,16)
    g.cyl(0,-.376,0,.332,.082,50,16)
    for sign in (-1,1):
        g.rod((0,-.433,sign*.093),(0,-.132,sign*.116),.102,50,8)
        if i:
            g.rod((sign*.166,-.443,0),(sign*.319,-.268,0),.079,dark,8)
    g.group='Fluted nacre'
    if i==0:
        shell(g,0,-.544,-.103,0,1.74,1.137,tone,pale,9)
    elif i==1:
        for sign in (-1,1):
            shell(g,.029*sign,-.501,-.157,.633*sign,1.65,.64,tone,pale,6)
    else:
        for sign in (-1,1):
            shell(g,.149*sign,-.534,-.132,.717*sign,1.45,.416,tone,pale,5)
        shell(g,0,-.498,.019,0,1.86,.491,53,49,5)
    g.group='Pearl sockets'
    for k in range(i+1):
        a = k-.5*i
        x,y = .594*a,.127-.153*abs(a)
        r = (.341,.268,.212)[i]
        g.cyl(x,y,0,r*.74,.32,11,12,'z')
        for sign in (-1,1):
            depth=sign*.187
            g.cyl(x,y,depth,r+.053,.165,dark,16,'z')
            torus(g,(x,y,sign*.264),r+.034,.042,50,18,'z')
            g.ball(x,y,sign*.311,r,r,r*.793,4,12)
            g.ball(x-r*.34,y+r*.389,sign*(.305+r*.68),.053,.053,.034,16,6)
    g.group='Marine rivets'
    for j in range(7):
        a=(j-3)*.231
        g.ball(.809*sin(a),-.539,.744*cos(a),.041,.041,.041,50,6)
    output(g,('Moon','Wings','Crown')[i],((-5.59,.29,-2.1),(0,1.41,-6),(5.59,.47,-2.1))[i])


for i in range(3):
    buoy(i)
g=Builder()
g.group='Open coffer'
g.box(0,-.726,0,2.68,.263,1.711,23,b=.105)
g.box(0,-.583,0,2.55,.087,1.57,13,b=.083)
for sign in (-1,1):
    for j in range(4):
        g.box(0,-.459+.184*j,.753*sign,2.477,.178,.138,(37,38)[j%2],b=.027)
    g.box(sign*1.25,-.172,0,.158,.824,1.622,38,b=.064)
    g.box(0,.177,sign*.78,2.677,.137,.153,50,b=.027)
    g.box(sign*1.252,.177,0,.153,.137,1.667,50,b=.027)
    for s in (-1,1):
        g.box(sign*.963,-.203,s*.811,.17,.842,.09,50,b=.024)
        g.box(sign*1.241,-.201,s*.736,.243,.838,.235,11,b=.045)
        g.box(sign*1.244,-.494,s*.738,.274,.254,.278,50,b=.057)
        for y in (-.416,.044):
            g.cyl(sign*.963,y,s*.873,.044,.038,15,8,'z')
        g.ball(sign*1.166,-.885,s*.662,.235,.162,.212,50,8)
    g.cyl(sign*.736,.241,-.793,.082,.402,11,12,'x')
    g.cyl(sign*1.365,-.217,0,.19,.162,50,12,'x')
g.group='Latch'
g.box(0,-.169,.862,.52,.52,.115,23,rz=pi/4,b=.037)
g.cyl(0,-.121,.936,.128,.068,50,12,'z')
g.cyl(0,-.121,.978,.061,.027,56,10,'z')
g.box(0,-.203,.992,.065,.124,.016,56)
output(g,'Hull',(0,0,0))

g=Builder()
g.group='Hinged oak'
for j in range(11):
    a=(j+.5)*pi/11
    g.box(0,.681*sin(a),.788+.788*cos(a),2.58,.154,.239,37 if j%2 else 38,
          rx=pi*.5-a,b=.025)
for sign in (-1,1):
    for j in range(10):
        a=(j+.5)*pi/10
        g.box(sign*.965,.713*sin(a),.788+.832*cos(a),.179,.153,.257,50,rx=pi*.5-a,b=.018)
    for k in range(9):
        z=(k-4)*.165
        h=.682*(1-(z/.79)**2)**.5
        g.box(sign*1.247,h*.5,.788+z,.141,h,.167,11,b=.025)
    g.box(0,0,.789+.788*sign,2.665,.152,.158,50,b=.03)
g.group='Inlay'
shell(g,0,.051,1.626,0,.56,.467,18,16,7)
g.ball(0,.188,1.777,.155,.155,.125,4,12)
output(g,'Lid',(0,.249,-.788))

g=Builder()
g.group='Shell currency'
for j in range(7):
    x=(j-3)*.271
    for i in range(3):
        z=.382*(i-1)
        g.cyl(x,.014+.021*((j+i)%3),z,.179,.186,50 if i%2 else 8,10)
        g.cyl(x,.126+.021*((j+i)%3),z,.121,.04,49,10)
g.group='Coffer pearl'
g.ball(0,.294,0,.381,.381,.381,4,16)
torus(g,(0,.149,0),.412,.061,50)
for sign in (-1,1):
    g.ball(sign*.632,.197,0,.185,.215,.186,17,10)
output(g,'Prize',(0,-.318,0))

bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True,relative_remap=True)
bpy.ops.wm.open_mainfile(filepath=str(source))
assert bpy.data.images.get(palette.name).has_data or Path(bpy.path.abspath(bpy.data.images.get(palette.name).filepath)).is_file()
bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',export_image_format='NONE',export_texcoords=True,export_animations=False)
glb=dest.read_bytes()
data=json.loads(glb[20:20+int.from_bytes(glb[12:16],'little')])
assert len(data['meshes'])==6 and not data.get('images')
total=0
for m in data['meshes']:
    primitive,=m['primitives']
    assert 'TEXCOORD_0' in primitive['attributes']
    count=data['accessors'][primitive['indices']]['count']//3
    total+=count
    print(m['name'],count)
assert total<=plan['budget_triangles']
print('Total',total)
