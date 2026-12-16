"""Blender 5.3 background authoring, independent Sea fauna. Work in +Z-forward metres."""
import bpy, json, struct, hashlib
from math import sin, cos, pi, tau, sqrt
from mathutils import Vector
from pathlib import Path
import numpy as np
D = Path(__file__).resolve().parent
ROOT = D.parents[3]
OUTPUT = ROOT/'godot/assets/models/fauna/v001'
AUDIT = ROOT/'assets/registry/manifests/fauna'
V,F,C,W,U = [],[],[],[],[]
ink,navy,sea,mint,foam,cream='101229','1b245c','138abd','50eece','b2ffff','fff2ce'
peach,pink,red,berry,violet,gold='ff9e6e','fc557e','eb395b','8b2867','6b4ef4','ffca47'
def add(p,color,w):
    V.append(tuple(p))
    W.append(w)
    C.append(color.strip('*'))
    U.append(float(color.startswith('*')))

def band(rows,n,scallop=0):
    for j,(center,radius,a,b,c,w) in enumerate(rows):
        s=len(V)
        for k in range(n):
            t=tau*k/n
            point=Vector(center)+(Vector(a)*cos(t)+Vector(b)*sin(t))*radius*(1+scallop*cos(8*t))
            add(point,c(t) if callable(c) else c,w)
            if j:
                h=(k+1)%n
                F.append((s-n+k,s-n+h,s+h,s+k))
        if not j:F.append(tuple(reversed(range(s,s+n))))
    F.append(tuple(range(s,s+n)))

def orb(x,y,z,a,b,c,col,w='Keel',n=12):
    rows=[]
    for j in range(n//2+1):
        t=pi*(.015+.97*j/(n//2))
        shader=col if isinstance(col,str) else col[min(len(col)-1,int(j*len(col)/(n//2+1)))]
        rows.append(((x,y-b*cos(t),z),sin(t),(a,0,0),(0,0,-c),shader,w))
    band(rows,n)

def hose(pl,r,col,w='Keel',n=7):
    rows=[]
    side=None
    for j,p in enumerate(pl):
        tangent=(Vector(pl[min(j+1,len(pl)-1)])-Vector(pl[max(j-1,0)])).normalized()
        side=tangent.orthogonal().normalized() if side is None else (side-side.dot(tangent)*tangent).normalized()
        rows.append((p,r[j] if isinstance(r,list) else r,side,tangent.cross(side),col[j] if isinstance(col,list) else col,w))
    band(rows,n)

def mix(a,b,t):return {a:1-t,b:t}
def eyes(x,y,z,r,monster=False):
    for s in (-1,1):
        orb(s*x,y,z,r,r*1.10,r*.76,navy,n=16)
        orb(s*x,y,z+r*.32,r*.94,r*.97,r*.64,'*'+gold if monster else cream,n=16)
        orb(s*(x-r*.08),y,z+r*.62,r*.78,r*.86,r*.54,[violet,sea if not monster else red,ink],n=16)
        orb(s*(x-r*.10),y+r*.03,z+r*.89,r*.58,r*.72,r*.35,ink,n=16)
        orb(s*(x-r*.10)-.19*r,y+.39*r,z+1.18*r,r*.21,r*.22,r*.11,'*ffffff')
        orb(s*(x-r*.10)+.22*r,y-.29*r,z+1.18*r,r*.09,r*.09,r*.06,'*'+mint,n=8)
        if not monster:orb(s*x,y-r*1.1,z+r*.35,r*.62,r*.22,r*.18,pink)
    if not monster:
        hose([(.38*r*i,y-r*(1.07-.06*i*i),z+.87*r) for i in range(-2,3)],r*.07,ink)

def fins(giant=False):
    for side,key in [(-1,'Port'),(1,'Starboard')]:
        rows=[]
        if giant:
            sections=[(.07,.01,.09,.05,.19,navy),(.17,.01,.11,.052,.195,sea),
                      (.22,.0,.07,.042,.166,mint),(.238,.0,.052,.042,.162,cream),
                      (.25,.004,.047,.04,.157,navy),(.32,.021,.014,.033,.122,sea),
                      (.39,.03,-.033,.025,.102,navy),(.422,.04,-.062,.02,.088,mint),
                      (.47,.051,-.11,.015,.068,sea),(.53,.085,-.16,.01,.043,navy),
                      (.59,.124,-.205,.003,.005,'*'+foam)]
        else:
            sections=[(.10,0,.0,.053,.10,sea),(.22,-.025,.006,.05,.098,pink),
                      (.32,-.04,-.035,.04,.085,peach),(.40,-.02,-.11,.018,.055,gold),
                      (.439,.01,-.18,.004,.004,cream)]
        for x,y,z,r,h,t in sections:
            f=min(1,max(0,(x-.11)*7))
            wt=mix('Keel',key,f) if x<.32 else mix(key,key+'Tip',min(1,(x-.32)*5))
            rows.append(((side*x,y,z),1,(0,r,0),(0,0,h*side),t,wt))
        band(rows,18 if giant else 12)

def leviathan():
    profile=[(-.44,.012,.015,-.013),(-.37,.022,.022,-.012),(-.30,.03,.032,-.014),
             (-.19,.066,.053,0),(-.12,.10,.08,0),(-.04,.13,.105,0),
             (.05,.17,.126,0),(.16,.187,.133,0),(.25,.183,.124,0),
             (.325,.162,.098,0),(.384,.115,.073,0),(.423,.044,.033,0),(.429,.014,.019,0)]
    def skin(t):
        m=sin(t)
        return [cream,foam,mint,navy,sea,navy][sum(m>a for a in (-.55,-.33,-.26,-.10,.58))]
    rows=[]
    for z,a,b,y in profile:
        w=mix('Keel','Tail',max(0,min(1,(-z-.05)*5))) if z>=-.25 else mix('Tail','Flukes',min(1,(-z-.25)*6))
        rows.append(((0,y,z),1,(a,0,0),(0,b,0),skin,w))
    band(rows,44)
    fins(True)
    eye_start=len(C)
    eyes(.114,.021,.357,.031,True)
    eye_end=len(C)
    # Open smiling baleen arch and sculpted lips.
    pts=[(i*.013,-.023-.015*cos(i*.20),.426-.00069*i*i) for i in range(-10,11)]
    hose(pts,[.004+.013*sin(pi*i/20) for i in range(21)],ink,n=12)
    hose([(x,y-.017,z-.004) for x,y,z in pts],.006,cream)
    for j in range(1,20):
        x,y,z=pts[j]
        hose([(x,y+.013,z+.010),(x,y-.001,z+.017)],[.0043,.0008],cream,n=5)
    for s in (-1,1):
        # Crown spires and branching staghorn antlers.
        for k in range(3):
            h=1-k*.23
            x=s*(.064+.013*k);z=.17-.102*k
            root=Vector((x,.076-.011*k,z))
            def branch(points,r):
                hose([root+Vector((s*a*h,b*h,c*h)) for a,b,c in points],
                     [v*r*h for v in (1,.88,.62,.22)],[berry,red,peach,'*'+gold],n=9)
            branch([(0,0,0),(.016,.086,-.034),(.043,.145,-.056),(.038,.19,-.093)],.025)
            branch([(.01,.062,-.025),(.07,.092,-.025),(.095,.142,-.038),(.112,.145,-.046)],.016)
            branch([(.048,.082,-.026),(.091,.091,.005),(.122,.114,.008),(.138,.145,.007)],.011)
            branch([(.026,.111,-.041),(-.006,.125,-.08),(-.018,.14,-.103),(-.014,.166,-.11)],.013)
        # Flaming swept flukes.
        band([((s*x,y,z),1,(0,r,0),(0,0,s*h),c,'Flukes') for x,y,z,r,h,c in
             [(0,-.01,-.42,.016,.044,navy),(.056,-.014,-.412,.015,.058,sea),
              (.105,.012,-.441,.013,.041,mint),(.151,.04,-.465,.009,.025,navy),
              (.193,.063,-.494,.002,.003,cream)]],12)
        for i in range(10):
            z=.294-i*.029
            x=.157-.012*max(0,i-4)
            orb(s*x,.062,z,.009,.008,.013,'*'+foam,n=8)
        for i in range(6):
            x=s*(.049+.020*i)
            orb(x,.106-i*.005,.227-.009*i,.007,.011,.017,'*'+mint,n=8)
        for i in range(4):
            hose([(s*(.104+i*.013),-.036,.33-i*.034),(s*(.117+i*.012),-.069,.29-i*.034),
                  (s*(.092+i*.011),-.094,.245-i*.034)],.0036,sea)
        # Cephalic fishing lobes.
        hose([(s*.133,-.008,.31),(s*.168,-.014,.376),(s*.162,.003,.442),(s*.139,.039,.465)],
             [.032,.024,.018,.003],[navy,sea,mint,cream],n=12)
        for i in range(2):
            hose([(s*.11,-.036,.34),(s*(.18+.026*i),-.072,.23),(s*(.214+.015*i),-.084,.082),
                  (s*(.174+.02*i),-.069,-.057),(s*(.133+.03*i),-.081,-.19-i*.035)],
                 [.006,.0065,.005,.003,.0005],['*'+cream,gold,pink,peach,'*'+foam])
    for i in range(7):
        r=.025-.002*i
        orb(0,.13-i*.004,.224-i*.041,r,r,r,[sea,mint,'*'+foam],n=10)

    # Cold blue-grey along the back and gills; keep the amber tint in the iris alone.
    slate={ink:'0e1a25',navy:'344e61',sea:'537787',mint:'78989b',foam:'97afb3',
           cream:'ced6d7',peach:'749398',pink:'527780',red:'587b81',
           berry:'3d5a65',violet:'314c5d',gold:'8da6a5'}
    iris={gold:'d7a05b',red:'985632',violet:'785035'}
    for i,c in enumerate(C):
        C[i]=iris[c] if eye_start<=i<eye_end and c in iris else slate.get(c,c)


def fish(hare):
    orb(0,0,.08,.254,.25,.319,[cream,cream,'ffe1a4',peach,pink,berry] if hare else [foam,cream,gold,'fc753f',red],n=32)
    fins()
    for s in (-1,1):
        hose([(0,0,-.15),(0,.021*s,-.28),(0,.108*s,-.375),(0,.157*s,-.438)],
             [.081,.06,.065,.009],[berry,pink,peach,cream],'Tail',12)
        if hare:
            # Long trailing ears have separate hinged roots.
            ear='EarL' if s<0 else 'EarR'
            rows=[]
            for y,x,z,r in [(.166,.091,.025,.051),(.263,.10,-.043,.063),(.42,.148,-.175,.068),
                            (.491,.176,-.222,.048),(.524,.18,-.238,.012)]:
                rows.append(((s*x,y,z),r,(1,0,0),(0,0,-.64),lambda t:pink if sin(t)<-.76 else cream,ear))
            band(rows,16)
        else:
            # Pocket nautilus with a raised logarithmic spiral on both cheeks.
            pts=[]
            for j in range(58):
                t=j*.226
                r=.009+.013*t
                pts.append((s*(.109+.101*sqrt(max(0,1-(r/.20)**2))),.159+r*cos(t),-.157+r*sin(t)))
            hose(pts,.015,cream,n=7)
            for i in range(7):
                z=.08+.14*sin(i*1.1)
                y=.092*cos(i*1.1)-.046
                x=s*.213
                hose([(x,y,z),(x*1.18,y*1.16,z),(x*1.35,y*1.28,z)],
                     [.028,.022,.004],[red,gold,cream])
        for i in range(5):
            orb(s*(.186+.013*i),.118-.009*i,.198-.047*i,.017,.017,.017,'*'+cream,n=8)
    if hare:
        hose([(0,.202,.18),(0,.335,.16),(0,.41,.284),(0,.368,.43)],
             [.021,.017,.014,.013],[berry,pink,peach,cream],n=10)
        orb(0,.326,.428,.066,.078,.066,['*'+gold,'*'+cream,'*'+gold],n=16)
    else:
        orb(0,.146,-.156,.202,.218,.213,[navy,violet,sea,mint],n=24)
    eyes(.112,.024,.357,.069)
    orb(0,-.052,.39,.028,.024,.024,berry,n=10)

def jelly():
    rows=[]
    for y,r,c in [(.107,.042,berry),(.049,.232,berry),(.019,.31,pink),(.045,.341,'*'+peach),
                  (.075,.342,'*'+foam),(.102,.324,violet),(.158,.322,sea),
                  (.223,.308,sea),(.312,.269,mint),(.386,.19,foam),(.419,.092,'*'+mint),(.428,.018,foam)]:
        rows.append(((0,y,0),r,(1,0,0),(0,0,-1),c,'Keel'))
    band(rows,48,.04)
    for i in range(16):
        a=tau*i/16
        arm='Tassel%02d'%(i%8)
        x,z=sin(a),cos(a)
        orb(.267*x,.031,.267*z,.064,.092,.063,[berry,pink,peach],arm,n=10)
        pts=[];r=[];c=[]
        for j in range(12):
            u=j/11
            d=.237+.046*sin(7*u+2*a)-.126*u
            pts.append((x*d+.043*sin(u*7+a),.036-u*(.59 if i%2 else .36),z*d-.108*u))
            r.append((.014 if i%2 else .038)*(1-.73*u))
            c.append([violet,'*'+mint,sea,violet,pink,'*'+gold][j//2])
        hose(pts,r,c,arm)
        orb(*pts[-1],.013,.024,.013,'*'+foam,arm,n=8)
        orb(.257*x,.31,.257*z,.018,.019,.018,'*'+cream,n=8)
    eyes(.102,.183,.306,.057)
    for j in range(6):
        t=j*tau/6
        orb(.08*sin(t),.42,.08*cos(t),.037,.057,.037,[red,peach,'*'+gold],n=10)

def signature(rig):
    return hashlib.sha256(repr([(b.name,b.parent.name if b.parent else '',tuple(round(x,6) for row in b.matrix_local for x in row)) for b in rig.data.bones]).encode()).hexdigest()

def make(name,index):
    V.clear();C.clear();F.clear();W.clear();U.clear()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    scene=bpy.context.scene
    scene.render.fps=24
    [leviathan,lambda:fish(True),lambda:fish(False),jelly][index]()
    geom=np.array(V)
    center=(geom.max(0)+geom.min(0))*.5
    factor=1/np.ptp(geom,axis=0)[1 if index==3 else 2]
    def transform(p):
        x,y,z=(np.array(p)-center)*factor
        return (x,-z,y)
    def collection(n,parent):
        col=bpy.data.collections.new(n)
        parent.children.link(col)
        return col
    skin=collection('Pigment',collection('Body',scene.collection))
    skin['slot_id']='body';skin['variant_id']=name
    rigcol=collection('Shared rig',scene.collection)
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata([transform(p) for p in V],[],F)
    mesh.update()
    assert not mesh.validate()
    for f in mesh.polygons:f.use_smooth=True
    vc=mesh.color_attributes.new(name='Pigment',type='FLOAT_COLOR',domain='POINT')
    for el,c in zip(vc.data,C):el.color_srgb=[int(c[j:j+2],16)/255 for j in (0,2,4)]+[1]
    uv=mesh.uv_layers.new(name='GlowMask')
    for loop in mesh.loops:
        i=loop.vertex_index
        uv.data[loop.index].uv=(.05+.90*U[i],.5+transform(V[i])[2]*.95)
    mat=bpy.data.materials.new('Pelagic pigment')
    mat.use_nodes=True
    vcnode=mat.node_tree.nodes.new('ShaderNodeVertexColor')
    vcnode.layer_name='Pigment'
    mat.node_tree.links.new(vcnode.outputs['Color'],mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
    mesh.materials.append(mat)
    obj=bpy.data.objects.new('PigmentSkin',mesh); skin.objects.link(obj)
    arm=bpy.data.armatures.new(name+'_skeleton')
    rig=bpy.data.objects.new('Rig',arm);rigcol.objects.link(rig)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.object.mode_set(mode='EDIT')
    def bone(k,p,parent='Keel'):
        b=arm.edit_bones.new(k);b.head=transform(p);b.tail=b.head+Vector((0,.084,0))
        if parent:b.parent=arm.edit_bones[parent]
    bone('Keel',(0,0,0),None)
    if index==3:
        for i in range(8):bone('Tassel%02d'%i,(0,.074,0))
    else:
        bone('Tail',(0,0,-.11))
        if not index:bone('Flukes',(0,0,-.31),'Tail')
        for s,k in [(-1,'Port'),(1,'Starboard')]:
            bone(k,(s*.135,0,0))
            bone(k+'Tip',(s*.32,0,0),k)
            if index==1:bone('EarL' if s<0 else 'EarR',(s*.09,.17,.025))
    bpy.ops.object.mode_set(mode='OBJECT')
    groups={b.name:obj.vertex_groups.new(name=b.name) for b in arm.bones}
    for j,w in enumerate(W):
        for k,value in ({w:1} if type(w)==str else w).items():
            if value>0:groups[k].add([j],value,'REPLACE')
    obj.parent=rig
    obj.modifiers.new('Skin','ARMATURE').object=rig
    sig=signature(rig)
    def save(rel):
        f=D/rel
        bpy.ops.wm.save_as_mainfile(filepath=str(f))
        return f
    model=save('source/'+name+'_model.blend')
    rig.animation_data_create()
    for act,duration,amp in [('idle',96,.37),('swim',72 if not index else 48,1.),('attack',24,1.5)]:
        action=bpy.data.actions.new(act)
        action.use_fake_user=True
        rig.animation_data.action=action
        for f in range(0,duration+1,3):
            t=f*tau/duration
            for b in rig.pose.bones:
                b.rotation_mode='XYZ'
                x=y=z=0;lift=0;stretch=1
                k=b.name
                if k=='Keel':
                    x=.059*sin(t+.4)*amp
                    y=.045*cos(t)*amp
                    lift=.024*sin(t)
                    if index==3:stretch=1+.092*sin(t)*amp
                    if act=='attack':x+=.25*sin(t)
                elif k.startswith(('Port','Starboard')):
                    y=(1 if k.startswith('Port') else -1)*.38*amp*sin(t-(1.2 if k.endswith('Tip') else 0))
                    x=.096*cos(t)
                elif k.startswith('Ear'):
                    x=.16*amp*cos(t-.85)
                elif k.startswith('Tassel'):
                    x=.24*sin(t+int(k[-1])*.8)*amp
                    y=.19*cos(t+int(k[-1])*.8)*amp
                elif k=='Tail':
                    if index==0:x=.26*sin(t-.3)*amp
                    else:z=.51*sin(t)*amp
                elif k=='Flukes':x=.31*sin(t-1.25)*amp
                b.rotation_euler=(x,y,z);b.location=(0,0,lift);b.scale=(1/sqrt(stretch),1/sqrt(stretch),stretch)
                for path in ('rotation_euler','location','scale'):b.keyframe_insert(path,frame=f)
        rig.animation_data.action=None
    rig.animation_data.action=bpy.data.actions['swim']
    scene.frame_end=48 if index else 72
    scene.frame_set(1)
    actions=save('source/'+name+'_actions.blend')
    assert signature(rig)==sig
    derived=save('export/'+name+'.blend')
    bpy.ops.wm.open_mainfile(filepath=str(derived))
    assert signature(bpy.data.objects['Rig'])==sig
    out=OUTPUT/(name+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',export_vertex_color='ACTIVE',
                              export_animation_mode='ACTIONS',export_frame_range=False,export_force_sampling=True)
    x=out.read_bytes()
    payload=json.loads(x[20:20+struct.unpack_from('<I',x,12)[0]])
    print('AUDIT',name,[a['name'] for a in payload['animations']],payload['meshes'][0]['primitives'][0]['attributes'])
    assert len(payload['animations'])==3 and len(payload['skins'])==1
    assert set(payload['meshes'][0]['primitives'][0]['attributes'])>={'JOINTS_0','WEIGHTS_0','COLOR_0','TEXCOORD_0'}
    sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
    item=dict(asset_id='SEA-CHAR-'+name.upper().replace('_','-')+'-001',domain='characters',version='v001',
      stage='exported_pending_godot_validation',source=str(model.relative_to(ROOT)),source_sha256=sha(model),
      runtime_path='godot/scenes/underwater/fauna/'+name+'.tscn',license='project_authored_original',
      consumer_features=['SEA-DIVE'],forward='+Z',up='+Y',size=(np.ptp(geom,axis=0)*factor).tolist(),
      triangles=sum(len(face)-2 for face in F),skeleton_sha256=sig,bones=len(groups),material_count=1,
      slots={'body':name},rollback='first version, remove actor inclusion',
      files={str(p.relative_to(ROOT)):sha(p) for p in [model,actions,derived,out]},
      clips={a['name']:{'loop':a['name']!='attack','tracks':len(a['channels']),
                   'seconds':payload['accessors'][a['samplers'][0]['input']]['max'][0]} for a in payload['animations']})
    item['asset_ledger']='assets/registry/ledgers/characters.json#'+item['asset_id']
    item['prefab']=item['runtime_path']
    item['runtime_path']=str(out.relative_to(ROOT))
    item['runtime_sha256']=sha(out)
    item['asset_index']=str((D/'fauna.xlsx').relative_to(ROOT))
    target=AUDIT/(name+'.json')
    if target.exists():
        existing=json.loads(target.read_text())
        existing['files'].update(item.pop('files'))
        existing.update(item)
        item=existing
    target.write_text(json.dumps(item,indent=2,ensure_ascii=False)+'\n')
import sys
selected=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
for i,n in enumerate(('coral_leviathan','lantern_hare','shell_puffer','aurora_jelly')):
    if not selected or n in selected:make(n,i)
