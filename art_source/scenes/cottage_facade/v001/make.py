"""Generate the model library, then run assemble.py from Blender 5.x for the master and QA."""
import bpy, bmesh, math, json, random, hashlib, itertools
from mathutils import Vector, Matrix
from math import pi, sin, cos
from pathlib import Path
ROOT = Path(__file__).resolve().parents[4]
BASE = Path(__file__).resolve().parent
PALETTE=ROOT/'art_source/shared/palettes/sea_cabin_timber_8x8_512.png'
MODELS=ROOT/'godot/assets/models/cottage_facade'
SCENES=ROOT/'godot/scenes/components/cottage_facade'
for folder in (MODELS, SCENES):
    folder.mkdir(exist_ok=True,parents=True)
names={'window':'海沫百叶花窗','door':'珊瑚法式门套','wall':'海松石竖板墙','drapery':'奶油绑带双层帘','thatch_sw':'麦浪茅顶 · 前左','thatch_se':'麦浪茅顶 · 前右','thatch_nw':'麦浪茅顶 · 后左','thatch_ne':'麦浪茅顶 · 后右'}
def save_json(path,d): path.write_text(json.dumps(d,ensure_ascii=False,indent=2)+'\n')
def digest(f): return hashlib.sha256(f.read_bytes()).hexdigest()
def aid(k): return 'SEA-SCENE-COAST-'+k.replace('_','-').upper()
def rel(f): return str(f.relative_to(ROOT))
plan={'suite':'cottage_facade','version':'v001','palette':rel(PALETTE),'visual_priorities':['厚实错层、慵懒海边小屋','松石绿竖板、奶油白百叶、珊瑚红山墙木框','金色麦秆分层、圆鼓厚檐与长短不齐的流苏','前后有山墙和半圆双扇阁窗，前檐挂暖光灯线'],'reference':'用户参考图 2 与 4，仅参考轮廓和用色，未导入原图或模型，授权待确认。','units':'metres','layout_revision':'4 个 5 米模块合成 10×10 米屋面。局部 +Z 朝前，坐标原点对应现有构件底中心，墙面保留门洞宽 1.85 高 3.10；窗 2.80 × 2.35。','bevel':'1 segment on timber edges, softened fabric sheets and individually tapered straw','components':[{'asset_id':aid(k),'name':v,'key':k,'front_axis':'-Y','origin':'bottom_center','basis':'kit bay, Godot +Z forward','thickness_m':0.5 if k.startswith('thatch') else (.0 if k=='drapery' else .064),'bevel':{'tier':'trim','radius_m':.012,'segments':1},'triangle_limit':18000,'family':'thatch' if k.startswith('thatch') else k} for k,v in names.items()]}
save_json(BASE/'component_plan.json',plan)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
sc=bpy.context.scene
sc.unit_settings.system='METRIC'
tex=bpy.data.images.load(str(PALETTE))
mats=[]
for label in ['Matte','Gloss','Emission']:
    mat=bpy.data.materials.new('SEA_'+label)
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    shader=nodes.get('Principled BSDF')
    shader.inputs['Roughness'].default_value=.34 if label=='Gloss' else .68
    img=nodes.new('ShaderNodeTexImage')
    img.image=tex
    img.interpolation='Closest'
    uv=nodes.new('ShaderNodeUVMap')
    uv.uv_map='PaletteUV'
    mat.node_tree.links.new(uv.outputs[0],img.inputs[0])
    mat.node_tree.links.new(img.outputs[0],shader.inputs['Base Color'])
    mats.append(mat)
def batch(label,role=0):
    global verts,faces,colors
    verts=[];faces=[];colors=[]
    groups[label]=(verts,faces,colors,role)
def add(points,polys,color):
    start=len(verts)
    verts.extend((x,-z,y) for x,y,z in points)
    for poly in polys:
        faces.append(tuple(start+j for j in poly))
        colors.append(color)
def prism(outline,offset,c):
    n=len(outline)
    add(outline+[Vector(p)+Vector(offset) for p in outline],[list(range(n)),list(reversed(range(n,2*n)))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],c)
def box(p,sz,c,w=.012,rot=0,axis='Z'):
    # Single bevel, chamfered corners. All meshes retain identity transforms.
    basis=Matrix.Rotation(rot,3,axis)
    e=[a*.5 for a in sz]
    w=min(min(e)*.65,w)
    points=[];polys=[]
    def put(v):
        points.append(basis@Vector(v)+Vector(p))
        return len(points)-1
    if w==0:
        for side in (-1,1):
            for a,b in ((-1,-1),(-1,1),(1,1),(1,-1)): put((a*e[0],b*e[1],side*e[2]))
        polys=[[0,1,2,3],[4,5,6,7]]+[(j,(j+1)%4,(j+1)%4+4,j+4) for j in range(4)]
    else:
        lookup={}
        for signs in itertools.product((-1,1),repeat=3):
            tri=[]
            for i in range(3):
                idx=put([(a-(0 if j==i else w))*signs[j] for j,a in enumerate(e)])
                lookup[(signs,i)]=idx;tri.append(idx)
            polys.append(tri)
        for i in range(3):
            j=(i+1)%3; k=(i+2)%3
            def key(u,v,t):
                a=[0]*3;a[i]=u;a[j]=v;a[k]=t
                return tuple(a)
            for s in (-1,1):
                polys.append([lookup[(key(s,a,b),i)] for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))])
                for t in (-1,1):
                    polys.append([lookup[(key(s,t,a),b)] for a,b in ((-1,i),(1,i),(1,j),(-1,j))])
    add(points,polys,c)
def beam(a,b,thick,depth,c,w=.012):
    a,b=Vector(a),Vector(b)
    box((a+b)*.5,((a-b).length,thick,depth),c,w,math.atan2(b.y-a.y,b.x-a.x))
def tube(a,b,r,c,n=8,tip=None):
    a,b=Vector(a),Vector(b)
    u=(b-a).normalized()
    x=u.orthogonal().normalized()
    y=u.cross(x)
    ring=[x*cos(i*2*pi/n)+y*sin(i*2*pi/n) for i in range(n)]
    add([a+v*r for v in ring]+[b+v*(r if tip is None else tip) for v in ring],[list(range(n)),list(range(n,n*2))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],c)
def orb(p,sz,c,n=8):
    vs=[]
    for r,h in [(0.3,-1),(.85,-.7),(1,0),(.85,.7),(.3,1)]:
        vs.extend(Vector(p)+Vector((cos(a*2*pi/n)*sz[0]*r,h*sz[1],sin(a*2*pi/n)*sz[2]*r)) for a in range(n))
    fs=[tuple(range(n)),tuple(range(4*n,5*n))]
    for j in range(4):
        fs.extend((i+n*j,(i+1)%n+n*j,(i+1)%n+n*(j+1),i+n*(j+1)) for i in range(n))
    add(vs,fs,c)
def finish():
    for label,(vs,fs,cs,role) in groups.items():
        if not vs:continue
        mesh=bpy.data.meshes.new(label)
        mesh.from_pydata(vs,[],fs)
        mesh.materials.append(mats[role])
        uv=mesh.uv_layers.new(name='PaletteUV')
        for p,c in zip(mesh.polygons,cs):
            for i,li in enumerate(p.loop_indices):
                a=i*2*pi/len(p.loop_indices)
                uv.data[li].uv=((c%8+.5+.28*cos(a))/8,1-(c//8+.5+.28*sin(a))/8)
        bm=bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
        bm.to_mesh(mesh);bm.free()
        mesh.update()
        ob=bpy.data.objects.new(label,mesh)
        collection.objects.link(ob)
def siding(target):
    curtain=target=='window'
    gap=1.4 if curtain else .925 if target=='door' else 0
    top=3.6 if curtain else 3.1
    batch('PaintBoards')
    for i in range(20):
        x=(i-9.5)*.245
        low=0.02 if abs(x)>=gap+.115 else top+.045
        box((x,(low+5.055)/2,.139),(.241,5.055-low,.064),[7,6,7,7,7][i%5],.009)
        if curtain and low>1:
            box((x,.59,.139),(.241,1.155,.064),7,.009)
    batch('Joinery')
    for s in (-1,1):
        box((2.36*s,2.54,.185),(.225,5.045,.17),0,.022)
        box((2.36*s,2.54,.286),(.113,5.014,.05),6)
        g=gap+.10 if target=='door' else .005
        box((s*(2.485+g)*.5,.195,.193),(2.485-g,.32,.115),0)
        beam((s*2.308,3.943,.198),(s*1.64,4.812,.198),.145,.115,0)
    box((0,4.89,.23),(4.98,.30,.205),0,.023)
    box((0,4.69,.194),(4.98,.115,.145),54)
    if not gap: return
    for s in (-1,1):
        low=1.18 if curtain else .016
        box((s*(gap+.103),(low+top)*.5,.213),(.181,top-low,.206),0,.02)
        box((s*(gap+.174),(low+top)*.5,.316),(.088,top-low,.065),54,.016)
        if not curtain:
            box((s*1.175,1.55,.235),(.183,3.06,.19),2)
            for y in (.25,2.872):
                box((s*1.167,y,.254),(.378,.19,.23),0,.022)
            for y in (.419,2.709):box((s*1.171,y,.25),(.269,.088,.219),54)
        else:
            # Shutters, stile and slats clear of the pane.
            x=s*1.945
            box((x,2.42,.187),(.599,2.36,.042),38,.008)
            for j in range(13):
                box((x,1.49+j*.155,.246),(.52,.155,.053),0,.009,-.43,'X')
            for a in (-1,1):
                box((x+.275*a,2.42,.267),(.088,2.392,.135),6)
                box((x,2.42+1.123*a,.279),(.615,.115,.154),0)
    box((0,top+.174,.20),(2*gap+.728,.30,.224),0,.025)
    box((0,top+.038,.258),(2*gap+.552,.051,.104),54)
    box((0,top+.346,.239),(2*gap+.875,.105,.384),0,.019)
    if not curtain:
        for s in (-1,1):
            beam((s*1.49,3.52,.241),(0,4.204,.241),.175,.233,54)
            beam((s*1.265,3.51,.242),(0,4.066,.242),.075,.121,0)
        orb((0,3.774,.268),(.137,.137,.085),50)
    else:
        box((0,2.416,.14),(2.785,.079,.081),0)
        box((0,2.41,.152),(.075,2.321,.078),0)
        box((0,1.17,.269),(3.22,.135,.321),0)
        batch('FlowerBox')
        for s in (-1,1):box((s*.885,.652,.381),(.151,.621,.447),14)
        box((0,.8,.512),(2.825,.352,.53),54,.035)
        box((0,1.005,.515),(2.97,.117,.601),53,.024)
        box((0,1.061,.514),(2.696,.036,.385),14)
        for i in range(6):box(((i-2.5)*.458,.808,.791),(.423,.273,.045),53,.01)

def drapery():
    batch('Rod')
    tube((-1.75,3.956,-.25),(1.75,3.956,-.25),.048,12,12)
    for s in (-1,1):
        orb((s*1.791,3.956,-.25),(.10,.095,.095),50)
        tube((s*1.47,3.92,-.08),(s*1.47,3.94,-.28),.055,12)
        for i in range(6):
            box((s*(.65+i*.17),3.937,-.25),(.083,.214,.114),0,.023)
    for closed in (True,False):
        batch('DrapesClosed' if closed else 'DrapesTied')
        for s in (-1,1):
            vs=[];fs=[];m=28;n=15
            for r in range(n+1):
                t=r/n
                # Gather towards a tied waist, keep the outer hem flared.
                inside=.012 if closed else .528+.694*sin(t*pi*.80)**2+.073*t
                outer=1.57+.061*sin(t*pi*2)
                for j in range(m+1):
                    a=j/m
                    wave=cos(a*8*pi+.4*t)
                    x=inside+(outer-inside)*a
                    y=3.89-2.987*t+.066*t**5*wave+.064*t*t*a
                    d=-.233-.086*wave-(.12 if not closed else .036)*(sin(t*pi*2)**2)
                    vs.append((x*s,y,d))
                    if r*j:
                        q=len(vs)-1
                        fs.append((q-m-2,q-m-1,q,q-1))
            add(vs,fs,2 if not closed else 0)
            if not closed:
                for off in (-.064,.064):
                    tube((s*1.19,2.04+off,-.365),(s*1.55,1.979+off,-.365),.081,54)
                orb((s*1.41,2.01,-.469),(.099,.106,.084),50)
                for off in (-.12,.13):
                    tube((s*1.43,1.98,-.42),(s*(1.41+off),1.63,-.477),.045,54,6,.067)

def roof(k):
    # Peak over the shared north-south seam. Work from the ridgeline
    # outwards with a slight sag to the lower courses.
    south=k[7]=='s'
    sx=1 if k.endswith('e') else -1
    sz=1 if south else -1
    def xyz(x,y,z):return (sx*(x-2.5),y,sz*(z-2.5))
    def plank(x,y,z,w,h,d,c,bevel=.014,angle=0):box(xyz(x,y,z),(w,h,d),c,bevel,-sx*angle)
    def pitch(x):return 4.14-.72*x+.007*x*x
    def truss(x,y,u,v,z,width,depth,color):beam(xyz(x,y,z),xyz(u,v,z),width,depth,color,.019)
    batch('PaintGable')
    # Cut a true half-arch opening into each gable board.
    for i in range(20):
        x=i*.25+.125
        left=x-.122; right=x+.122
        lo=0.0 if left>=1.27 else 1.56+math.sqrt(max(0,1.29**2-left**2))
        def upright(ay,by,cy):
            prism([xyz(left,ay,4.93),xyz(right,ay,4.93),xyz(right,by,4.93),xyz(left,cy,4.93)],(0,0,.14*sz),6 if i%6==0 else 7)
        upright(lo,pitch(right),pitch(left))
        if lo>0:upright(.012,.74,.74)
    batch('Gable')
    plank(2.5,.186,5.084,4.99,.36,.24,0,.021)
    plank(2.5,.401,5.127,4.99,.114,.22,54)
    for z in (0.105,2.56,4.911,5.45):
        truss(.015,4.028,5.46,.352,z,.252,.214,13 if z<5 else 54)
    plank(4.99,.299,2.8,.33,.293,5.59,12,.032)
    truss(3.3,.393,2.27,2.483,5.134,.161,.202,0)
    plank(1.339,1.137,5.129,.139,.825,.182,54)
    plank(.743,.699,5.16,1.468,.161,.382,54,.023)
    plank(1.251,1.133,5.221,.051,.846,.144,0)
    # Copper red arch, ivory muntins, sea glass behind.
    for i in range(12):
        a=i*pi/24;b=(i+1)*pi/24
        for r,z,w,c in ((1.338,5.13,.148,54),(1.247,5.214,.061,0)):
            truss(r*cos(a),1.549+r*sin(a),r*cos(b),1.549+r*sin(b),z,w,.177,c)
    plank(.039,1.801,5.172,.077,2.09,.19,0)
    plank(.642,1.55,5.178,1.26,.069,.202,0)
    plank(.636,2.046,5.171,1.12,.061,.189,0)
    plank(.64,1.704,5.16,.049,1.86,.175,0)
    batch('SeaGlass',1)
    outline=[xyz(0,.728,5.035),xyz(1.28,.728,5.035)]
    outline.extend(xyz(1.28*cos(i*pi/24),1.55+1.28*sin(i*pi/24),5.035) for i in range(13))
    prism(outline,(0,0,.024*sz),17)
    batch('Straw')
    # Continuous warm underside followed by individually bound sloping
    # sheaves. Course colour does not reset at the quadrant seam.
    for i in range(5):
        x0=i*1.12;x1=x0+1.12
        lines=[xyz(x0,pitch(x0),.0),xyz(x1,pitch(x1),0),xyz(x1,pitch(x1),5.55),xyz(x0,pitch(x0),5.55)]
        prism(lines,(0,.379,0),11)
    rng=random.Random(349+(sx+1)*5+(sz+1)*12)
    for j in range(24):
        z=(j+.5)*5.72/24
        z+=rng.uniform(-.016,.016)
        for i in range(5):
            a=i*1.09+(.0 if i==0 else rng.uniform(-.10,.10))
            b=(i+1)*1.09+rng.uniform(.183,.409)
            c=rng.choice([15,8,15,50,15,8,15])
            if i==4:b+=.015
            y0=pitch(a)+.407+rng.uniform(-.019,.019)
            y1=pitch(b)+.453+rng.uniform(.018,.067)
            tube(xyz(a,y0,z),xyz(b,y1,z),.176,c,7,.202)
            tube(xyz(a+.065,y0+.146,z-.045),xyz(b+.028,y1+.142,z-.052),.032,49 if j%5==0 else 15,5,.024)
        for piece in range(4):
            d=z+(piece-1.5)*.062
            end=5.635+rng.uniform(.131,.394)
            tube(xyz(5.341,.888,d),xyz(end,rng.uniform(.027,.302),d+rng.uniform(-.073,.073)),.068,rng.choice([8,15,50,15,8]),5,.032)
    # Overhanging gable rake: bundle fringe at the outer lip, painted
    # fascia and a line of little fishermen's lamps hanging from the edge.
    truss(.0,4.089,5.627,.31,5.711,.246,.202,54)
    truss(.0,3.948,5.56,.217,5.642,.109,.157,0)
    for i in range(59):
        x=(i+.5)*.095
        y=pitch(x)+.408
        u=x+rng.uniform(.02,.123)
        tube(xyz(x,y,5.58),xyz(u,y-rng.uniform(.35,.596),rng.uniform(5.785,5.927)),.078,rng.choice([15,50,15,8,8]),6,.047)
    tube(xyz(.01,4.581,.001),xyz(.01,4.583,5.78),.278,15,12)
    for i in range(10):
        z=(i+.45)*.565
        tube(xyz(.0,4.85,z),xyz(.389,4.48,z),.048,12,7)
    if south:
        batch('Garland')
        def wire(i):
            x=i*5.22/12
            return xyz(x,3.837-.673*x-.294*abs(sin(pi*i/6)),5.479)
        for i in range(12):tube(wire(i),wire(i+1),.022,14,6)
        for i in range(1,12,2):
            a=Vector(wire(i))
            tube(a,a-Vector((0,.123,0)),.047,14,7)
        batch('Wick',2)
        for i in range(1,12,2):
            orb(Vector(wire(i))-Vector((0,.183,0)),(.081,.11,.081),48,7)
records=[]
for k,name in names.items():
    src=BASE/'components'/k
    src.mkdir(parents=True,exist_ok=True)
    groups={}
    sc=bpy.data.scenes.new(k)
    sc.unit_settings.system='METRIC'
    bpy.context.window.scene=sc
    collection=bpy.data.collections.new(aid(k))
    sc.collection.children.link(collection)
    if k.startswith('thatch'): roof(k)
    elif k=='drapery': drapery()
    else: siding(k)
    finish()
    blend=src/(k+'.blend')
    glb=MODELS/(k+'.glb')
    prefab=SCENES/(k+'.tscn')
    bpy.data.libraries.write(str(blend),{sc},path_remap='RELATIVE_ALL',compress=True)
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    for obj in collection.objects: obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(glb),export_format='GLB',export_image_format='NONE',use_active_scene=True,use_selection=True,export_yup=True,export_texcoords=True,export_normals=True,export_materials='EXPORT')
    blocktext='''[gd_scene load_steps=3 format=3]

[ext_resource type="Script" path="res://src/world/sunny_palette_binding.gd" id="bind"]
[ext_resource type="PackedScene" path="res://assets/models/cottage_facade/KEY.glb" id="model"]

[node name="LABEL" type="Node3D"]
script = ExtResource("bind")
asset_id = "ASSET"
component_kind = "building"
subcategory = "structure"
movable = false
water_layer = "surface"
water_layer_role = "part"
metadata/asset_id = "ASSET"
metadata/asset_version = "v001"
metadata/water_layer = "surface"
metadata/water_layer_role = "part"

[node name="Visual" parent="." instance=ExtResource("model")]
'''
    prefab.write_text(blocktext.replace('KEY',k).replace('LABEL',name).replace('ASSET',aid(k)))
    info={'asset_id':aid(k),'name':name,'domain':'scenes','version':'v001','source':rel(blend),'source_sha256':digest(blend),'manifest':rel(src/'asset_manifest.json'),'runtime_path':rel(glb),'prefab':rel(prefab),'license':'pending_user_reference_rights_review','geometry_fingerprint':digest(glb),'category':'fixture','consumer_features':['SEA-ASSET','SEA-BUILDING'],'building_class':'above_water','water_layer':'surface','water_layer_role':'part','scope':'scene_local','note':'海边大宅 · 外观组件，碰撞及承载归已有 5 米构件。','stage':'runtime_integrated_pending_verification'}
    save_json(src/'asset_manifest.json',dict(info,palette=rel(PALETTE),runtime_sha256=digest(glb),prefab_sha256=digest(prefab),triangles=sum(len(m.data.loop_triangles) for m in collection.objects)))
    records.append(info)
save_json(BASE/'catalog.json',records)
print('COTTAGE EXPORT COMPLETE',len(records))
