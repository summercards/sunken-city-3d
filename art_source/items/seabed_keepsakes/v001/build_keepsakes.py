import bpy, bmesh, json, math, os, sys
from pathlib import Path
from mathutils import Vector, Matrix
from math import sin, cos, pi

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
# 历史首批生成器会全量写入；正式制作请使用 scripts/collectibles.py。
sys.path.insert(0, str(ROOT / 'godot/tools'))
from authored_guard import require_candidate
require_candidate(ROOT / 'godot/tools/authored_guard.py')
OUT = ROOT / 'godot/assets/models/items/keepsakes/v001'
PREVIEW = ROOT.parent / 'sea-work/outputs/keepsakes_v001'
PLAN = json.loads((HERE / 'component_plan.json').read_text())
PALETTE = ROOT / PLAN['palette']
CELLS = {a['name']: (a['column'], a['row']) for a in json.loads(PALETTE.with_suffix('.json').read_text())['cells']}
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
master = bpy.context.scene
master.name = '01_Asset_Masters'
master.unit_settings.system = 'METRIC'
image = bpy.data.images.load(str(PALETTE))
image.filepath = '//../../../shared/palettes/' + PALETTE.name
mats = {}
for name, rough, metal in [('Matte', .79, 0), ('Metal', .39, .59), ('Gloss', .22, .08)]:
    m = bpy.data.materials.new('SEA_' + name)
    m.use_nodes = True
    n = m.node_tree.nodes
    bsdf = n.get('Principled BSDF')
    bsdf.inputs['Roughness'].default_value = rough
    bsdf.inputs['Metallic'].default_value = metal
    uv = n.new('ShaderNodeUVMap'); uv.uv_map = 'PaletteUV'; uv.location = (-640, 60)
    tex = n.new('ShaderNodeTexImage'); tex.image = image; tex.interpolation = 'Closest'; tex.extension = 'EXTEND'; tex.location = (-420, 60)
    m.node_tree.links.new(uv.outputs['UV'], tex.inputs['Vector'])
    m.node_tree.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
    mats[name] = m

coll = None
Z = Vector((0, 0, 1))

def palette_uv(me, colors):
    layer = me.uv_layers.get('PaletteUV') or me.uv_layers.new(name='PaletteUV')
    layer.active_render = True
    me.uv_layers.active = layer
    for poly, color in zip(me.polygons, colors):
        u, v = CELLS[color]
        k = len(poly.loop_indices)
        for j, loop in enumerate(poly.loop_indices):
            a = 2*pi*j/k
            layer.data[loop].uv = ((u+.5)/8+.033*cos(a), 1-(v+.5)/8+.033*sin(a))


def mesh(name, verts, faces, color, role='Matte', smooth=False, recalc=False):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    if recalc:
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces)); bm.to_mesh(me); bm.free()
    me.update()
    obj = bpy.data.objects.new(name, me); coll.objects.link(obj)
    me.materials.append(mats[role]); obj['palette_role'] = role
    for p in me.polygons: p.use_smooth = smooth
    palette_uv(me, [color]*len(me.polygons) if isinstance(color, str) else color)
    return obj


def bevel(obj, w, color, segments=2):
    if not w: return obj
    bpy.context.view_layer.objects.active = obj
    b = obj.modifiers.new('实体圆边', 'BEVEL'); b.width = w; b.segments = segments; b.limit_method = 'ANGLE'; b.harden_normals = True
    obj['bevel_radius_m'] = w; obj['bevel_segments'] = segments
    bpy.ops.object.modifier_apply(modifier=b.name)
    for p in obj.data.polygons: p.use_smooth = True
    b = obj.modifiers.new('平面加权法线', 'WEIGHTED_NORMAL'); b.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier=b.name)
    palette_uv(obj.data, [color]*len(obj.data.polygons))
    return obj


def box(name, c, dims, color, w=.008, taper=.035, axis=None, role='Matte', seg=2):
    h = Vector(dims)/2
    rot = Z.rotation_difference(Vector(axis).normalized()) if axis else None
    v = []
    for s in (-1, 1):
        scale = 1-taper*s/2
        for x,y in [(-1,-1),(1,-1),(1,1),(-1,1)]:
            p = Vector((x*h.x*scale,y*h.y*scale,s*h.z))
            v.append(Vector(c)+(rot@p if rot else p))
    f = [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    return bevel(mesh(name,v,f,color,role),min(w, min(dims)*.40),color,seg)


def profile(name, c, rings, color, n=20, sy=1, axis=None, role='Matte', closed=False, cap=True):
    rot = Z.rotation_difference(Vector(axis).normalized()) if axis else None
    v = []
    for z,r in rings:
        for i in range(n):
            a = 2*pi*i/n
            p = Vector((r*cos(a),sy*r*sin(a),z))
            v.append(Vector(c)+(rot@p if rot else p))
    f, colors = [], []
    for j in range(len(rings) if closed else len(rings)-1):
        j2 = (j+1)%len(rings)
        for i in range(n):
            i2=(i+1)%n
            f.append((j*n+i, j*n+i2, j2*n+i2, j2*n+i))
            colors.append(color if isinstance(color,str) else color[j])
    if not closed and cap:
        f += [tuple(reversed(range(n))),tuple(range((len(rings)-1)*n,len(rings)*n))]
        colors += [colors[0],colors[-1]]
    obj = mesh(name,v,f,colors,role,True)
    if not closed and cap:
        for p in list(obj.data.polygons)[-2:]: p.use_smooth = False
    return obj


def disc(name, c, r, h, color, axis=None, sy=1, role='Matte', n=20):
    b=min(.23*h,.14*r)
    return profile(name,c,[(-h/2,r-b),(-h/2+b,r), (h/2-b,r*.98),(h/2,r*.98-b)],color,n,sy,axis,role)


def ball(name, c, r, color, n=16, m=8, rot=None, role='Matte', face_color=None):
    v = [Vector((0,0,-r[2]))]; f=[]
    for j in range(1,m):
        b = -pi/2 + j*pi/m
        for i in range(n):
            a=2*pi*i/n
            v.append(Vector((r[0]*cos(a)*cos(b),r[1]*sin(a)*cos(b),r[2]*sin(b))))
    v.append(Vector((0,0,r[2])))
    for i in range(n): f.append((0,1+(i+1)%n,1+i))
    for j in range(m-2):
        for i in range(n):
            a=1+j*n+i; b=1+j*n+(i+1)%n
            f.append((a,b,b+n,a+n))
    for i in range(n): f.append((len(v)-1,1+(m-2)*n+i,1+(m-2)*n+(i+1)%n))
    cols=[face_color(sum((v[i] for i in ff),Vector())/len(ff)) for ff in f] if face_color else color
    return mesh(name,[Vector(c)+(rot@p if rot else p) for p in v],f,cols,role,True)


def tube(name, pts, r, color, n=8, closed=False, along=(0,1,0), role='Matte'):
    pts = list(map(Vector,pts)); guide=Vector(along); verts=[]; faces=[]
    for i,p in enumerate(pts):
        left=pts[(i-1)%len(pts)] if i or closed else p
        right=pts[(i+1)%len(pts)] if i<len(pts)-1 or closed else p
        tangent=(right-left).normalized(); a=(guide-tangent*guide.dot(tangent)).normalized(); b=tangent.cross(a)
        rad=r if isinstance(r,(int,float)) else r[i]
        verts += [p+rad*(a*cos(2*pi*j/n)+b*sin(2*pi*j/n)) for j in range(n)]
    for i in range(len(pts) if closed else len(pts)-1):
        a=i*n; b=(i+1)%len(pts)*n
        faces.extend((a+j,a+(j+1)%n,b+(j+1)%n,b+j) for j in range(n))
    if not closed: faces += [tuple(reversed(range(n))),tuple(range(len(verts)-n,len(verts)))]
    return mesh(name,verts,faces,color,role,True)


def rod(name, a, b, r, color, n=10, role='Matte'):
    a,b=Vector(a),Vector(b)
    return disc(name,(a+b)/2,r,(b-a).length,color,b-a,role=role,n=n)


def plate(name, xz, y, thick, color, w=.001, role='Matte'):
    k=len(xz); vs=[(x,yy,z) for yy in (y-thick/2,y+thick/2) for x,z in xz]
    fs=[tuple(range(k)),tuple(reversed(range(k,2*k)))]+[(j,k+j,k+(j+1)%k,(j+1)%k) for j in range(k)]
    return bevel(mesh(name,vs,fs,color,role,recalc=True),min(w,thick*.33),color,1)


def arc_xz(cx, cz, rx, rz, y, a0, a1, steps):
    return [(cx+rx*cos(a),y,cz+rz*sin(a)) for a in (a0+(a1-a0)*i/steps for i in range(steps+1))]


def question_box():
    box('蜜金圆角箱体',(0,0,.145),(.282,.263,.290),'gold',.023,seg=3)
    box('暖边承托',(0,0,.021),(.284,.265,.041),'ochre',.012)
    box('顶盖卷边',(0,0,.278),(.297,.276,.045),'yellow',.014)
    box('蜂蜜色浮雕底牌',(0,.133,.151),(.214,.022,.197),'butter',.009)
    glyph=[(.047,.184),(.051,.201),(.046,.216),(.035,.227),(.016,.235),(-.006,.236),(-.026,.230),(-.041,.219),(-.048,.204),(-.047,.189),(-.037,.176),(-.019,.163),(-.013,.156),(-.013,.147),(.008,.147),(.009,.162),(.002,.173),(-.022,.190),(-.025,.199),(-.019,.208),(-.005,.211),(.010,.210),(.024,.203),(.025,.191)]
    plate('手绘问号上段',glyph,.149,.010,'darkwood',.002)
    disc('问号圆点',(-.003,.149,.127),.012,.01,'darkwood',(0,1,0),n=12)
    for x in (-.121,.121):
        for z in (.056,.240): disc('角帽',(x,.134,z),.009,.010,'wood_mid',(0,1,0),n=10)
    for x in (-.145,.145): disc('侧面压扣',(x,0,.160),.026,.013,'honey',(1,0,0),n=12)


def globe():
    disc('暖木底台',(0,0,.022),.105,.044,'wood_mid')
    disc('镶边',(0,0,.039),.099,.012,'honey')
    profile('承托木柱',(0,0,0),[(.038,.058),(.052,.046),(.077,.036),(.092,.049)],'wood_dark')
    center=Vector((0,0,.228)); rot=Matrix.Rotation(.32,3,'Y')
    def surface(p):
        l=math.atan2(p.y,p.x); b=math.asin(max(-1,min(1,p.z/.121)))
        regions=[(1.89,.42,.64,.47), (1.34,-.41,.34,.52), (.15,.52,.47,.36), (-.38,-.13,.37,.49), (-1.19,.35,.63,.42),(-1.81,-.43,.40,.28),(2.93,-.15,.30,.20)]
        hit=False
        for a,c,rx,ry in regions:
            d=(l-a+pi)%(2*pi)-pi
            if (d/rx)**2+((b-c)/ry)**2<1+.17*sin(l*15+b*8): hit=True;break
        if b< -1.15 or b>1.31: return 'ice'
        return ('moss_light' if b>.13 else 'sage') if hit else ('aqua' if b>-.52 else 'teal')
    ball('海洋与大陆拼格',center,(.122,.122,.122),'ocean',32,18,rot,face_color=surface)
    path=[center+rot@Vector((.139*cos(t),-.005,.139*sin(t))) for t in [pi/2+pi*i/14 for i in range(15)]]
    tube('倾斜黄铜半环',path,.008,'honey',role='Metal')
    for s in (-1,1):
        rod('极轴销',center+rot@Vector((0,0,.110*s)),center+rot@Vector((0,0,.144*s)),.009,'wood_light')


def vase():
    profile('葫芦形厚胎陶瓷',(0,0,0),[(0,.065),(.008,.085),(.033,.100),(.074,.112),(.119,.111),(.161,.096),(.201,.070),(.224,.048),(.254,.038),(.292,.042),(.303,.053),(.319,.054),(.325,.047),(.321,.036),(.300,.031),(.258,.026),(.225,.036),(.196,.058),(.155,.083),(.088,.097),(.034,.083),(.020,.062)],['petrol','jade','jade','jade','jade','petrol','jade','jade','jade','cream','cream','mint_white','sage_gray','petrol','petrol','petrol','petrol','petrol','petrol','petrol','petrol'],24,.92)
    profile('釉色双腰线',(0,0,0),[(.068,.111),(.073,.114),(.077,.114),(.080,.113),(.084,.114),(.091,.115),(.097,.114),(.101,.113)],['sage_gray','sage_gray','jade','seafoam','cream','cream','sage_gray'],24,.92,cap=False)
    for i in range(8):
        a=2*pi*i/8+.1; ball('奶白釉珠',(.108*cos(a),.099*sin(a),.126),(.005,.005,.008),'cream',8,5)


def piggy_bank():
    ball('梨形猪肚',(0,-.011,.133),(.113,.151,.111),'pink_light',20,12)
    ball('圆吻',(0,.132,.135),(.052,.040,.038),'pink',16,8)
    for x in (-.019,.019): ball('鼻孔',(x,.170,.138),(.007,.003,.008),'berry',8,5)
    for s in (-1,1):
        x=.065*s
        plate('翘耳',[(x-.028,.182),(x-.024,.233),(x+.008*s,.265),(x+.028,.247),(x+.026,.205)],.063,.031,'pink',.008)
        ball('黑眼',(.052*s,.107,.169),(.009,.006,.010),'rubber',10,6)
        for y in (-.089,.058):
            ball('小蹄',(x,y,.042),(.035,.036,.043),'blush',12,7)
    box('投币凹色唇',(0,-.015,.241),(.082,.024,.010),'pink',.004)
    box('投币口',(0,-.014,.247),(.065,.009,.004),'berry',.0015)
    p=[(.021*sin(t),-.148-.011*t,.140+.019*cos(t)) for t in [i*.60 for i in range(12)]]
    tube('卷尾',p,.006,'pink',7,along=(0,1,0))


def mp3():
    box('冰蓝圆角外框',(0,0,.102),(.122,.040,.204),'teal',.012,seg=3)
    box('浅冰面盖',(0,.022,.104),(.108,.016,.187),'ice',.006)
    box('屏幕橡胶内衬',(0,.031,.147),(.083,.007,.060),'petrol',.003)
    box('暗紫蓝屏',(0,.035,.148),(.073,.004,.050),'deepblue',.0015,role='Gloss')
    for i,h in enumerate([.009,.018,.026,.014,.022,.009]):
        box('声波列',((i-2.5)*.009,.0375,.147),(.0045,.002,h),'sky' if i%2 else 'seafoam',.00065,seg=1)
    disc('播放面盘',(0,.031,.062),.033,.013,'sage_gray',(0,1,0))
    disc('确认键',(0,.039,.062),.016,.006,'cream',(0,1,0),n=16)
    plate('播放标记',[(.004,.054),(.004,.069),(-.008,.0615)],.043,.002,'petrol',0)
    box('侧边音量条',(-.061,-.001,.139),(.008,.016,.032),'cream',.003)


def radio():
    box('胡桃色箱身',(0,0,.127),(.392,.160,.213),'wood_dark',.027,seg=3)
    box('前置奶油面罩',(0,.082,.130),(.351,.018,.175),'cream',.013)
    box('扬声器底窗',(.087,.091,.128),(.163,.010,.130),'bark',.010)
    for i in range(6): box('圆角音栅',(.087,.098,.084+i*.018),(.135-.006*abs(i-2.5),.013,.008),'honey',.003,seg=1)
    box('调频读条',(-.083,.095,.170),(.139,.012,.041),'petrol',.005)
    for i in range(7): box('短刻度',(-.131+i*.016,.103,.167),(.003,.004,.012 if i%2==0 else .007),'ice',.001,seg=1)
    box('珊瑚游标',(-.063,.106,.173),(.005,.004,.029),'coral',.001)
    for x,r in [(-.108,.027),(-.043,.017)]:
        disc('旋钮黄铜外环',(x,.102,.101),r,.018,'wood_light',(0,1,0),role='Metal',n=16)
        disc('旋钮棕芯',(x,.113,.101),r*.66,.007,'bark',(0,1,0),n=12)
    tube('收音机提梁',[(-.094,0,.224),(-.094,0,.260),(-.079,0,.283),(-.057,0,.291),(.057,0,.291),(.079,0,.283),(.094,0,.260),(.094,0,.224)],.012,'darkwood')
    for x in [-.128,.128]: box('橡胶脚',(x,0,.016),(.049,.106,.032),'rubber',.007)


def tea_kettle():
    profile('搪瓷锅腹',(0,0,0),[(0,.087),(.006,.117),(.023,.136),(.054,.146),(.096,.144),(.135,.129),(.165,.107),(.184,.080),(.190,.073)],['petrol','ocean','cream','cream','cream','cream','cream','teal'],24,.91)
    profile('海蓝压盖',(0,0,0),[(.184,.076),(.189,.088),(.201,.085),(.209,.067),(.213,.041)],['deepblue','ocean','teal','teal'],24)
    ball('壶盖提钮',(0,0,.225),(.026,.025,.016),'wood_mid',14,7)
    xx=[.112,.148,.179,.204,.222,.237]; zz=[.074,.087,.112,.145,.185,.207]
    tube('渐细弯嘴',list(zip(xx,[.003]*6,zz)),[.039,.035,.029,.023,.019,.019],'cream',12)
    a,b=Vector((xx[-2],.003,zz[-2])),Vector((xx[-1],.003,zz[-1])); dr=b-a
    profile('海蓝壶嘴卷口',b,[(-.003,.019),(.001,.022),(.008,.021),(.010,.015),(.004,.013),(-.005,.013)],'teal',16,axis=dr,closed=True)
    disc('壶嘴内底',b-dr.normalized()*.004,.016,.002,'petrol',dr,n=12)
    tube('弧形提梁',arc_xz(0,.177,.112,.143,0,0,pi,14),.011,'ocean')
    tube('暖木握套',arc_xz(0,.177,.112,.143,0,1.13,2.01,6),.018,'wood_mid',10)
    for x in (-.108,.108): ball('把手耳',(x,0,.176),(.024,.023,.019),'teal',12,6)


def mug():
    profile('杯身与真实杯腔',(0,0,0),[(0,.066),(.007,.078),(.027,.084),(.090,.090),(.157,.091),(.172,.092),(.18,.086),(.178,.077),(.168,.077),(.076,.075),(.037,.067),(.022,.060)],['petrol','jade','jade','sage_gray','sage_gray','cream','cream','seafoam','seafoam','sage_gray','petrol'],24)
    for s in (-1,1):
        points=[(s*x,y,z) for x,y,z in [( .084,0,.144),(.113,0,.148),(.139,0,.134),(.147,0,.108),(.141,0,.082),(.124,0,.065),(.088,0,.063)]]
        tube('双耳圆把',points,.012,'jade',10)
    for i in range(5):
        a=1.08+.23*i
        ball('卷浪泡点',(.089*cos(a),.089*sin(a),.102+.009*sin(i*1.4)),(.006,.006,.005),'cream',8,4)


def bottle():
    profile('厚底蓝玻璃',(0,0,0),[(0,.058),(.006,.078),(.027,.083),(.138,.079),(.165,.074),(.189,.059),(.209,.035),(.226,.029),(.273,.029),(.278,.034),(.296,.034),(.301,.030),(.297,.022),(.273,.021),(.238,.020),(.214,.023),(.193,.042),(.164,.062),(.051,.069),(.024,.057)],['petrol','jade','sage_gray','seafoam','seafoam','seafoam','ice','sage_gray','aqua','ice','ice','ice','jade','jade','jade','jade','jade','jade','jade'],22,.89,role='Gloss')
    profile('锥形软木塞',(0,0,0),[(.281,.021),(.303,.024),(.319,.029),(.327,.027)],['wood_mid','wood','honey'],16,.89)
    for z in [.247,.255,.263]:
        profile('亚麻颈缠线',(0,0,0),[(z-.003,.028),(z,.032),(z+.003,.028)],'sand',18,.89,cap=False)
    tube('收结棉绳',[(.013,.028,.260),(.024,.043,.247),(.011,.046,.240),(-.003,.034,.250),(.016,.031,.260),(.025,.037,.233)],.003,'sand',7,along=(0,0,1))
    plate('切面高光',[(-.057,.052),(-.053,.142),(-.047,.156),(-.048,.067)],.053,.004,'ice',.001,role='Gloss')


def compass():
    disc('黄铜扁壳',(0,0,.028),.108,.056,'ochre',role='Metal',n=28)
    disc('奶油表盘',(0,0,.055),.088,.010,'cream',n=28)
    profile('斜面金边',(0,0,0),[(.044,.103),(.054,.109),(.066,.104),(.069,.093),(.060,.085),(.055,.087)],['wood_light','honey','honey','wood_mid','ochre','gold'],28,role='Metal',closed=True)
    for i in range(16):
        a=2*pi*i/16; pos=Vector((cos(a),sin(a),0)); rod('罗盘刻线',pos*(.057 if i%4==0 else .069)+Vector((0,0,.061)),pos*.081+Vector((0,0,.061)),.0025,'petrol',7)
    poly=[(-.012,-.006,.063),(.013,.008,.063),(-.021,.059,.063),(.021,-.053,.063)]
    for inds,color in [([0,1,2],'coral'),([1,0,3],'deepblue')]:
        v=[Vector(poly[i]) for i in inds]; mesh('双色罗盘针',v+[p+Vector((0,0,.004)) for p in v],[(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)],color,recalc=True)
    disc('黄铜中轴',(0,0,.067),.008,.012,'wood_mid',n=12)
    p=[(0.018*cos(a),-.113+.019*sin(a),.028) for a in [i*2*pi/14 for i in range(14)]]
    tube('折叠挂耳',p,.005,'wood_light',8,True,(0,0,1),'Metal')


def toy_boat():
    outline=[(-.174,0),(-.139,-.05),(-.028,-.075),(.085,-.074),(.145,-.053),(.174,-.025),(.176,.025),(.145,.053),(.085,.074),(-.028,.075),(-.139,.05)]
    rings=[(.001,.62,.53),(.012,.74,.69),(.039,.93,.94),(.060,1,1),(.074,.995,.98),(.080,.95,.91),(.075,.86,.82),(.051,.70,.68)]
    v=[(x*s,y*t,z+max(0,abs(x)-.1)*.17) for z,s,t in rings for x,y in outline]; k=len(outline)
    f=[tuple(reversed(range(k)))]; colors=['bark']
    for j,col in enumerate(['bark','wood_dark','ocean','honey','wood_edge','honey','wood_mid']):
        f += [(j*k+i,j*k+(i+1)%k,(j+1)*k+(i+1)%k,(j+1)*k+i) for i in range(k)]; colors += [col]*k
    f += [tuple(range((len(rings)-1)*k,len(rings)*k))]; colors+=['wood']
    mesh('彩色水线分层船壳',v,f,colors,smooth=True,recalc=True)
    for x in [-.065,.068]: box('船内木横梁',(x,0,.065),(.031,.112,.018),'wood_edge',.004)
    rod('微倾木桅',(.010,0,.066),(.031,0,.334),.010,'wood_dark')
    ball('金色球帽',(.031,0,.340),(.014,.014,.014),'gold',12,6)
    for name, verts, color in [('曲面主帆',[(.022,.002,.312),(.053,.020,.254),(.102,.028,.165),(.139,.011,.121),(.017,0,.114),(.063,.046,.158),(.054,.039,.206)],'cream'),('珊瑚侧帆',[(-.021,0,.266),(-.055,.013,.204),(-.125,.006,.129),(-.025,0,.120),(-.052,.033,.156),(-.038,.025,.193)],'coral')]:
        fs=[(0,1,6),(1,2,6),(2,5,6),(2,3,5),(3,4,5),(4,6,5),(4,0,6)] if len(verts)==7 else [(0,1,5),(1,2,4),(1,4,5),(2,3,4),(3,5,4),(3,0,5)]
        n=len(verts); border=5 if n==7 else 4
        mesh(name,verts+[(x,y-.007,z) for x,y,z in verts],fs+[tuple(n+i for i in reversed(f)) for f in fs]+[(i,(i+1)%border,(i+1)%border+n,i+n) for i in range(border)],color,smooth=True,recalc=True)
    rod('船舵',(.147,-.002,.045),(.151,-.002,.104),.010,'wood_dark')


def toy_duck():
    ball('金色胖鸭肚',(0,-.012,.082),(.104,.139,.080),'yellow',20,10)
    ball('圆头',(0,.061,.182),(.080,.074,.084),'gold',20,10)
    ball('双唇上橙嘴',(0,.136,.166),(.057,.046,.024),'ochre',16,8)
    ball('双唇下橙嘴',(0,.140,.149),(.046,.036,.013),'coral',14,6)
    ball('翘尾',(0,-.128,.126),(.087,.054,.031),'gold',14,7,Matrix.Rotation(-.46,3,'X'))
    for s in (-1,1):
        ball('小翅',(s*.080,-.037,.094),(.032,.085,.042),'gold',14,7,Matrix.Rotation(-.22,3,'X'))
        ball('黑眼',(s*.054,.115,.203),(.011,.009,.011),'rubber',10,6)
        ball('眼神光',(s*.056,.122,.207),(.0035,.003,.0035),'cream',8,5)


def camera():
    box('圆边相机机芯',(0,0,.097),(.267,.129,.170),'jade',.020,seg=3)
    box('奶灰外壳顶盖',(0,0,.168),(.271,.134,.060),'cloud',.011)
    box('奶灰底缘',(0,0,.022),(.265,.129,.045),'silver',.011)
    box('防滑皮套',(0,.063,.099),(.241,.017,.099),'petrol',.007)
    for name,y,r,h,col,role in [('金属镜座',.071,.073,.031,'silver','Metal'),('镜筒',.094,.064,.033,'rubber','Matte'),('镜圈',.116,.066,.017,'slate','Matte'),('抛光镜片',.125,.047,.008,'deepblue','Gloss'),('镜片内环',.130,.033,.006,'teal','Gloss')]:
        disc(name,(.027,y,.104),r,h,col,(0,1,0),role=role,n=24)
    profile('镜片深色中心',(.027,.134,.104),[(-.002,.024),(0,.027),(.003,.024),(.005,.012)],'deepblue',20,axis=(0,1,0),role='Gloss')
    box('取景窗',(-.083,.068,.167),(.046,.014,.024),'rubber',.004)
    box('取景玻璃',(-.083,.077,.168),(.034,.005,.016),'sky',.002,role='Gloss')
    disc('快门帽',(-.081,0,.198),.019,.015,'ochre',role='Metal',n=16)
    disc('卷片钮',(.089,-.009,.201),.025,.017,'slate',n=16)
    for i in range(9):
        a=i*2*pi/9; ball('镜圈压齿',(.027+.061*cos(a),.113,.104+.061*sin(a)),(.004,.004,.004),'silver',8,4)


def alarm_clock():
    cx, cz = 0,.130
    disc('海蓝钟壳',(cx,0,cz),.107,.094,'ocean',(0,1,0),n=28)
    for x in (-.069,.069): rod('斜钟脚',(x*.8,0,.061),(x,.010,.009),.012,'wood_light',role='Metal')
    for s in (-1,1):
        x=s*.074; a=(s*.48,0,.88)
        rod('斜铃支座',(x*.8,0,.20),(x,0,.236),.009,'slate')
        profile('黄铜双铃',(x,0,.241),[(-.012,.038),(-.007,.043),(.006,.041),(.020,.033),(.029,.021),(.032,.009)],['wood_mid','ochre','honey','honey','gold'],18,axis=a,role='Metal')
        ball('铃顶扣',(x+s*.016,0,.273),(.009,.010,.009),'gold',10,5)
    tube('铃间弓把',arc_xz(0,.223,.047,.060,0,0,pi,12),.006,'silver',8,role='Metal')
    disc('奶油表盘',(0,.048,cz),.091,.013,'sand',(0,1,0),n=28)
    profile('蓝釉表框',(0,.047,cz),[(-.010,.101),(.006,.104),(.014,.097),(.015,.092),(.010,.088),(-.001,.092)],['teal','ocean','ice','ocean','deepblue','deepblue'],28,axis=(0,1,0),closed=True)
    for i in range(12):
        a=i*pi/6; d=Vector((cos(a),0,sin(a))); c=Vector((0,.057,cz)); rod('时刻',(c+d*(.065 if i%3==0 else .076)),c+d*.084,.003 if i%3==0 else .002,'petrol',8)
    plate('珊瑚分针',[(-.005,.120),(-.002,.129),(.051,.175),(.055,.172),(.007,.124)],.061,.005,'red',.001)
    plate('海松时针',[(-.004,.122),(-.041,.152),(-.036,.159),(.007,.133),(.007,.127)],.062,.007,'petrol',.001)
    disc('中轴扣',(0,.068,cz),.010,.007,'ochre',(0,1,0),n=12)


def lantern():
    profile('下部铸蓝底座',(0,0,0),[(0,.068),(.005,.080),(.025,.086),(.045,.083),(.062,.071),(.070,.067)],['deepblue','ocean','ocean','teal','deepblue'],20,sy=.95)
    profile('四坡圆灯帽',(0,0,0),[(.218,.075),(.226,.083),(.245,.080),(.271,.061),(.280,.035),(.296,.029),(.299,.021)],['deepblue','ocean','teal','ocean','deepblue','teal'],20,sy=.95)
    for i in range(4):
        a=pi/4+i*pi/2
        rod('窗架圆柱',(.065*cos(a),.062*sin(a),.057),(.065*cos(a),.062*sin(a),.236),.009,'ocean',n=10)
    profile('淡蜜磨砂灯芯罩',(0,0,0),[(.063,.043),(.076,.050),(.105,.052),(.192,.051),(.217,.045),(.233,.039)],['honey','butter','cream','butter','honey'],20,.95,role='Gloss')
    disc('灯座铭纹',(0,.072,.043),.016,.008,'honey',(0,1,0),role='Metal',n=12)
    tube('提灯铜耳',arc_xz(0,.275,.047,.077,0,0,pi,13),.007,'wood_light',8,role='Metal')


def shell(name, center, angle, scale, col):
    cx,cy,cz=center; ca,sa=cos(angle),sin(angle)
    def local(x,y,z): return (cx+scale*(ca*x-sa*z),cy+scale*y,cz+scale*(sa*x+ca*z))
    vs=[local(0,0,0),local(0,.005,.018)]
    rows=[]
    for radial in (.53,1):
        row=[]
        for i in range(11):
            a=-1.10+2.20*i/10; r=(.039+.004*(i%2))*radial
            row.append(len(vs));vs.append(local(r*sin(a),(.008 if radial<.7 else .003)+.003*(i%2),r*cos(a)))
        rows.append(row)
    a,b=rows
    faces=[(0,i,j) for i,j in zip(a,a[1:])]+[(a[i],b[i],b[i+1],a[i+1]) for i in range(10)]
    perimeter=[0,a[0],*b,a[-1]]; n=len(vs)
    vs += [(vs[i][0],cy-.005*scale,vs[i][2]) for i in perimeter]
    faces += [(perimeter[i],n+i,n+(i+1)%len(perimeter),perimeter[(i+1)%len(perimeter)]) for i in range(len(perimeter))]+[tuple(range(n,n+len(perimeter)))]
    mesh(name,vs,faces,[col if i%2 else ('sand' if col=='cream' else 'peach') for i in range(len(faces))],recalc=True)


def seashell_frame():
    angle=.14
    def pos(x,y,z): return (x,y-angle*(z-.12),z)
    up=(0,-angle,1)
    box('木相框背板',pos(0,0,.127),(.223,.027,.237),'bark',.014,axis=up)
    box('内凹海色画芯',pos(0,.016,.128),(.180,.010,.196),'seafoam',.010,axis=up)
    for x in (-.098,.098): box('暖木竖框',pos(x,.024,.127),(.034,.025,.233),'wood',.011,axis=up)
    for z in (.028,.226): box('暖木横框',pos(0,.026,z),(.178,.026,.037),'wood_edge',.009,axis=up)
    disc('落日',pos(.040,.024,.169),.027,.004,'peach',(0,1,.14),n=16)
    for i in range(3):
        z=.089+i*.022
        plate('层叠浮雕海浪',[(-.080,z-.012),(-.080,z+.002),(-.047,z+.008),(-.012,z+.010),(.025,z-.004),(.062,z+.002),(.080,z+.005),(.080,z-.021)],.021-angle*(z-.12),.004,['ocean','aqua','teal'][i],.001)
    shell('扇贝·左上',pos(-.078,.037,.206),.52,1.07,'cream')
    shell('扇贝·右下',pos(.080,.039,.026),-.48,1.02,'pink_light')
    shell('扇贝·小',pos(.049,.043,.026),-.95,.56,'cream')
    rod('三角后撑',(0,-.015,.166),(0,-.089,.010),.013,'wood_dark')
    box('后撑触底', (0,-.083,.008),(.078,.030,.016),'bark',.004)


def tin_box():
    profile('卷口珊瑚铁盒',(0,0,0),[(0,.112),(.004,.127),(.011,.134),(.026,.135),(.070,.132),(.090,.133),(.094,.127)],['red_dark','coral','red','coral','coral','red_dark'],28)
    profile('带双卷边的盖',(0,0,0),[(.079,.133),(.084,.140),(.096,.140),(.105,.133),(.115,.117),(.117,.108)],['red_dark','cream','coral','red','coral'],28)
    profile('面盖奶油细圈',(0,0,0),[(.114,.097),(.119,.099),(.119,.091),(.116,.090)],'honey',28,closed=True)
    for i in range(6):
        a=i*pi/3
        r0=.048
        ball('花朵压瓣',(r0*cos(a),r0*sin(a),.118),(.031,.013,.005),'cream',10,5,Matrix.Rotation(a,3,'Z'))
    disc('压花中心',(0,0,.120),.021,.006,'wood_mid',n=16)


def book():
    box('暖纸整页',(0,0,.035),(.173,.239,.052),'sand',.009)
    box('海蓝下封',(0,0,.007),(.187,.254,.014),'deepblue',.005)
    box('海蓝上封',(0,0,.067),(.187,.254,.017),'ocean',.006)
    box('凸圆布脊',(.088,0,.036),(.028,.254,.071),'deepblue',.012,taper=.018)
    for z in (.024,.035,.046): box('错色页线',(-.085,0,z),(.006,.218,.002),'wood_edge',.00065,seg=1)
    for y in (-.098,.098): box('装订脊带',(.095,y,.036),(.017,.024,.065),'teal',.006)
    box('珊瑚织物书签',(-.044,.133,.025),(.024,.034,.008),'coral',.003)
    p=[(.037*cos(a)-.005,.047*sin(a)+.008,.076) for a in [i*2*pi/24 for i in range(24)]]
    tube('星图压圈',p,.0026,'honey',6,True,(0,0,1))
    vs=[(.057*cos(a)-.005,.008+.057*sin(a),.077) if i%2==0 else (.009*cos(a)-.005,.008+.009*sin(a),.077) for i,a in enumerate([k*pi/4 for k in range(8)])]
    mesh('北方星图',vs+[(x,y,z+.003) for x,y,z in vs],[tuple(reversed(range(8))),tuple(range(8,16))]+[(i,(i+1)%8,(i+1)%8+8,i+8) for i in range(8)],'cream')
    for x,y in [(-.057,.091),(.054,.082),(-.050,-.073),(.049,-.086)]: ball('封面星点',(x,y,.078),(.004,.004,.002),'honey',8,5)


def spool():
    profile('暖木下端盘与孔',(0,0,0),[(0,.052),(.003,.065),(.009,.072),(.021,.070),(.026,.062),(.025,.025),(.020,.015),(.004,.015),(0,.021)],['wood','wood','wood_mid','honey','honey','wood_mid','bark','bark','wood_mid'],22,closed=True)
    profile('木轴通孔',(0,0,0),[(.023,.030),(.128,.032),(.128,.015),(.023,.015)],'bark',20,closed=True)
    profile('上端盘与孔',(0,0,0),[(.117,.052),(.120,.064),(.128,.068),(.140,.066),(.148,.057),(.148,.023),(.143,.015),(.120,.015),(.118,.030)],['wood','wood','wood_mid','honey','wood_edge','wood_mid','bark','bark','wood'],22,closed=True)
    rings=[(.023,.046)]+[(.027+i*.005,.054-.003*sin(i*pi/19)+(.0015 if i%2 else 0)) for i in range(20)]+[(.126,.043)]
    profile('厚缠线层',(0,0,0),rings,['red','coral','peach','coral']*6,20)
    tube('松出的线头',[(.044,.029,.054),(.064,.044,.045),(.082,.047,.034),(.094,.035,.022),(.088,.018,.013),(.073,.015,.010),(.060,.027,.008)],.004,'coral',7,along=(0,0,1))


def watering_can():
    profile('鼠尾草鼓身与内壁',(0,0,0),[(0,.073),(.004,.093),(.019,.110),(.065,.113),(.110,.108),(.153,.101),(.181,.094),(.192,.085),(.191,.072),(.183,.068),(.168,.081),(.078,.098),(.026,.088),(.019,.073)],['petrol','jade','sage','sage','sage','sage','seafoam','seafoam','jade','jade','petrol','petrol','jade'],24,.86)
    profile('下部压圈',(0,0,0),[(.025,.111),(.030,.114),(.038,.114),(.043,.112)],['jade','seafoam','jade'],24,.86,cap=False)
    pts=[(.085,0,.051),(.117,0,.063),(.153,0,.082),(.193,0,.112),(.234,0,.152),(.271,0,.198)]
    tube('渐细浇水嘴',pts,[.034,.032,.027,.022,.016,.014],'sage',12)
    target=Vector(pts[-1]); axis=Vector(pts[-1])-Vector(pts[-2]); nd=axis.normalized()
    disc('洒水头卷边',target,.039,.025,'jade',axis,role='Metal')
    disc('洒水头奶油盘',target+nd*.014,.034,.007,'mint_white',axis)
    rot=Z.rotation_difference(nd)
    for x,y in [(0,0),(-.016,0),(.016,0),(-.008,.014),(.008,.014),(-.008,-.014),(.008,-.014)]:
        disc('花洒孔点',target+rot@Vector((x,y,.018)),.003,.002,'petrol',axis,n=7)
    tube('侧环把',[(-.085,0,.153),(-.120,0,.171),(-.148,0,.176),(-.173,0,.161),(-.181,0,.136),(-.177,0,.105),(-.159,0,.078),(-.123,0,.066),(-.106,0,.067)],.012,'jade',10)
    tube('浅绿手握套',[(-.148,0,.176),(-.173,0,.161),(-.181,0,.136),(-.177,0,.105)],.017,'seafoam',10)
    tube('开口横梁',[(0,-.083,.179),(0,-.047,.202),(0,.035,.202),(0,.080,.179)],.008,'jade',8,along=(1,0,0))


def limits(collection):
    points=[v.co for o in collection.objects for v in o.data.vertices]
    return [Vector([f(p[i] for p in points) for i in range(3)]) for f in (min,max)]


def select_collection(collection):
    bpy.ops.object.select_all(action='DESELECT')
    for o in collection.objects: o.select_set(True)
    bpy.context.view_layer.objects.active = collection.objects[0]


def studio(assets):
    global coll
    scene=bpy.data.scenes.new('02_Display_Contact_Sheet')
    bpy.context.window.scene=scene
    coll=bpy.data.collections.new('90_Studio_NO_EXPORT');scene.collection.children.link(coll)
    group=bpy.data.collections.new('20_Display_Instances');scene.collection.children.link(group)
    instances=[]
    for i,(item,source) in enumerate(assets):
        ob=bpy.data.objects.new(item['key'],None); group.objects.link(ob); ob.instance_type='COLLECTION'; ob.instance_collection=source
        ob.location=((2-i%5)*.77, (i//5-1.5)*1.12, 0)
        ob.rotation_euler.z = math.radians({'piggy_bank':25,'toy_duck':39,'mp3':-13,'question_box':-12,'globe':10,'bottle':-14,'lantern':-15,'camera':-11}.get(item['key'],0))
        instances.append(ob)
    def flat(name, color, luminous=False):
        mat=bpy.data.materials.new(name);mat.diffuse_color=(*color,1);mat.use_nodes=True
        bsdf=mat.node_tree.nodes.get('Principled BSDF');bsdf.inputs['Base Color'].default_value=(*color,1);bsdf.inputs['Roughness'].default_value=.87
        if luminous:
            bsdf.inputs['Emission Color'].default_value=(*color,1);bsdf.inputs['Emission Strength'].default_value=.8
        return mat
    clay=flat('Display_Oyster',(.25,.40,.39)); paper=flat('Display_Night_Sea',(.018,.053,.068)); ink=flat('Display_Type',(.75,.89,.85),True); accent=flat('Display_Type_Amber',(1,.59,.23),True)
    for o in instances:
        x,y,_=o.location
        ring=disc('陈列台',(x,y,-.022),.271,.044,'cream',n=32)
        ring.data.materials[0]=clay
    ground=box('背景',(0,0,-.076),(25,25,.063),'cream',0,taper=0)
    ground.data.materials[0]=paper
    cam_d=bpy.data.cameras.new('Catalog_Lens'); cam=bpy.data.objects.new('Catalog_Lens',cam_d);coll.objects.link(cam)
    center=Vector((0,0,.15)); view=Vector((0,6.1,5.1)); cam.location=center+view
    cam.rotation_euler=(-view).to_track_quat('-Z','Y').to_euler(); cam_d.type='ORTHO';cam_d.ortho_scale=4.24; scene.camera=cam
    cam_up=cam.rotation_euler.to_matrix()@Vector((0,1,0))
    def text(name,body,xy,size,mat,justify='CENTER'):
        cu=bpy.data.curves.new(name,'FONT'); cu.body=body;cu.size=size;cu.align_x=justify;cu.align_y='CENTER';cu.materials.append(mat)
        ob=bpy.data.objects.new(name,cu);coll.objects.link(ob); ob.rotation_euler=cam.rotation_euler
        ob.location=center+Vector((-xy[0],0,0))+cam_up*xy[1]+view.normalized()*3
    labels=['Question Box','Globe','Vase','Piggy Bank','MP3 Player','Radio','Enamel Kettle','Twin-Handle Mug','Cork Bottle','Brass Compass','Wooden Sailboat','Yellow Duck','Film Camera','Alarm Clock','Lantern','Shell Frame','Biscuit Tin','Voyage Journal','Thread Spool','Watering Can']
    for i,o in enumerate(instances):
        x,y,_=o.location
        projected=(Vector((x,y,0))-center).dot(cam_up)
        text('Catalog_Number',f'{i+1:02d}',(-x,projected-.223),.043,accent)
        text('Catalog_Label',labels[i],(-x,projected-.277),.041,ink)
    text('Catalog_Title','SEABED   KEEPSAKES',(-1.94,1.69),.157,ink,'LEFT')
    text('Catalog_Subtitle','S E A    /    C O L L E C T I O N    0 1',(-1.93,1.49),.052,accent,'LEFT')
    text('Catalog_Footer','FIELD COLLECTION     /     20 ORIGINAL OBJECTS',(1.95,-1.68),.038,ink,'RIGHT')
    world=bpy.data.worlds.new('Soft_Skylight');scene.world=world;world.use_nodes=True;world.node_tree.nodes['Background'].inputs[0].default_value=(.61,.77,1,1);world.node_tree.nodes['Background'].inputs[1].default_value=.34
    for name,pos,power,color,size in [('Key',(-3.3,1.6,5.2),570,(1,.84,.68),4.1),('Fill',(2.8,2,4),420,(.64,.85,1),4),('Rim',(1.7,-3.4,4),480,(.86,.96,1),3)]:
        data=bpy.data.lights.new(name,'AREA');data.energy=power;data.color=color;data.shape='DISK';data.size=size
        ob=bpy.data.objects.new(name,data);coll.objects.link(ob);ob.location=pos;ob.rotation_euler=(-Vector(pos)).to_track_quat('-Z','Y').to_euler()
    scene.render.engine='CYCLES';scene.cycles.samples=24;scene.cycles.use_denoising=True
    scene.view_settings.view_transform='AgX';scene.render.resolution_x=2240;scene.render.resolution_y=1904;scene.render.resolution_percentage=100
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D': area.spaces.active.region_3d.view_perspective='CAMERA'
    return scene


assets=[]
for item in PLAN['components']:
    key=item['key']
    coll=bpy.data.collections.new('SEA-ITEM-KEEPSAKE-'+key.replace('_','-').upper());master.collection.children.link(coll)
    globals()[key]()
    lo,hi=limits(coll);shift=Vector((-(lo.x+hi.x)/2,-(lo.y+hi.y)/2,-lo.z))
    for o in coll.objects:
        o.data.transform(Matrix.Translation(shift))
    coll['asset_key']=key;coll['front_axis']='+Y';coll['origin']='bottom_center'
    # 导出副本按材质角色合批；可维护母版仍保留独立部件和名称。
    staging=bpy.data.collections.new('Export_Staging'); master.collection.children.link(staging)
    for role in mats:
        bpy.ops.object.select_all(action='DESELECT')
        copies=[]
        for obj in coll.objects:
            if obj['palette_role']==role:
                dup=obj.copy();dup.data=obj.data.copy();staging.objects.link(dup);dup.select_set(True);copies.append(dup)
        if copies:
            bpy.context.view_layer.objects.active=copies[0]
            if len(copies)>1: bpy.ops.object.join()
            copies[0].name=key+'_'+role
            copies[0].data.name=key+'_'+role
    select_collection(staging)
    bpy.ops.export_scene.gltf(filepath=str(OUT/(key+'.glb')),export_format='GLB',use_selection=True,export_image_format='NONE',export_animations=False,export_cameras=False,export_lights=False)
    for obj in list(staging.objects): bpy.data.objects.remove(obj,do_unlink=True)
    bpy.data.collections.remove(staging)
    assets.append((item,coll))

# 写出独立源，保留相同的相对色板路径与各部件网格。
for item,source in assets:
    scene=bpy.data.scenes.new(item['key']); scene.unit_settings.system='METRIC'; scene.collection.children.link(source)
    bpy.data.libraries.write(str(HERE/(item['key']+'.blend')),{scene},path_remap='NONE',compress=True)
    bpy.data.scenes.remove(scene)

presentation=studio(assets)
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'seabed_keepsakes.blend'),compress=True,relative_remap=False)
if '--render' in sys.argv:
    presentation.render.filepath=str(PREVIEW/'seabed_keepsakes_catalog.png')
    bpy.ops.render.render(write_still=True)
