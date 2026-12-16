"""Run in Blender from project root. Author a component collection, save, reopen, then bake copies."""
from pathlib import Path
from math import sin,cos,pi,tau
import bpy, bmesh, json, hashlib
from mathutils import Vector, Matrix
source=Path(__file__).resolve().parent
runtime=Path('godot/assets/models/items/tide_capture/v001').resolve()
scene=Path('godot/scenes/components/items/tide_capture/v001').resolve()
ink='18374a';rubber='254655';brass='f8b650';mint='41cdb7';aqua='90f2d8';white='fdedcc'
coral='ed6e53';coral_dark='bc4756';plum='655885';lavender='bea3dc';ocean='23727b'
def linear(h):return tuple((int(h[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
def mesh(name,verts,faces,col,smooth=True):
    me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update()
    bm=bmesh.new();bm.from_mesh(me);bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]);bm.to_mesh(me);bm.free()
    ob=bpy.data.objects.new(name,me);author.objects.link(ob)
    uv=me.uv_layers.new(name='FinishUV')
    cl=me.color_attributes.new(name='Enamel',type='FLOAT_COLOR',domain='CORNER')
    for f in me.polygons:
        f.use_smooth=smooth
        n=f.normal; axis=max(range(3),key=lambda i:abs(n[i]))
        for k in f.loop_indices:
            v=me.vertices[me.loops[k].vertex_index].co
            uv.data[k].uv=(v[(axis+1)%3]+.5,v[(axis+2)%3]+.5)
            cl.data[k].color=linear(col)
    me.materials.append(mat)
    return ob

def lathe(name,origin,profile,col,n=24,axis=(0,0,1),wave=0,span=1):
    # profile is ordered radially around local Z
    v=[];f=[];m=Vector(axis).to_track_quat('Z','Y').to_matrix()
    for j,(z,r) in enumerate(profile):
        for i in range(n):
            t=tau*i/n;rr=r*(1+wave*cos(8*t))
            v.append(Vector(origin)+m@Vector((rr*cos(t),rr*sin(t)*span,z)))
            if j:
                a=(j-1)*n+i;b=(j-1)*n+(i+1)%n
                f.append((a,b,b+n,a+n))
    f.append(tuple(reversed(range(n))));f.append(tuple(range(len(v)-n,len(v))))
    return mesh(name,v,f,col)

def ball(name,p,r,col,n=12,axis=(0,0,1)):
    rx,ry,rz=(r,r,r) if isinstance(r,(int,float)) else r
    return lathe(name,p,[(rz*sin(a),rx*cos(a)) for a in [(i/7-.5)*3.09 for i in range(8)]],col,n,axis,span=ry/rx)

def cable(name,points,r,col,n=7,closed=False):
    v=[];f=[];path=list(map(Vector,points));count=len(path);u=None
    for j,p in enumerate(path):
        a=path[(j-1)%count] if j or closed else p
        b=path[(j+1)%count] if j<count-1 or closed else p
        tangent=(b-a).normalized()
        if u is None:u=tangent.orthogonal().normalized()
        u=(u-tangent*tangent.dot(u)).normalized()
        w=tangent.cross(u)
        for i in range(n):
            t=tau*i/n;v.append(p+(u*cos(t)+w*sin(t))*r)
    for j in range(count if closed else count-1):
        for i in range(n):
            a=j*n+i;b=j*n+(i+1)%n
            f.append((a,b,(b+n)%len(v),(a+n)%len(v)))
    if not closed:f.extend([tuple(reversed(range(n))),tuple(range(len(v)-n,len(v)))])
    return mesh(name,v,f,col)

def ring(p,r,t,col,axis='y',n=32,m=7,aspect=1):
    def pos(a):
        x,y,z=p
        if axis=='y':return x+r*cos(a),y,z+r*sin(a)*aspect
        if axis=='z':return x+r*cos(a),y+r*sin(a)*aspect,z
        return x,y+r*cos(a),z+r*sin(a)*aspect
    cable('Band',[pos(tau*i/n) for i in range(n)],t,col,m,True)

def wand(c):
    lathe('Palm', (0,0,0),[(.0,.023),(.012,.037),(.037,.036),(.057,.027),(.171,.027),(.187,.042),(.215,.038),(.239,.026)],ink,16)
    for i in range(7):
        ring((0,0,.06+i*.016),.028,.0042,rubber,'z',16,5)
    for z in [.023,.184,.21]:
        ring((0,0,z),.036,.006,brass,'z',20,6)
    ball('SeaGlass',(0,0,.228),(.044,.044,.047),c)
    for s in [-1,1]:
        cable('Fork',[(s*.02,0,.206),(s*.052,.014,.222),(s*.10,.035,.25),(s*.134,.043,.308)],.013,brass,8)

def bubble_ring():
    wand(mint)
    ring((0,.042,.435),.204,.031,ocean,n=40,m=10)
    ring((0,.042,.435),.178,.013,aqua,n=40)
    ring((0,.022,.435),.218,.007,brass,n=40)
    for k in range(12):
        t=tau*k/12;p=(.203*cos(t),.019,.435+.203*sin(t))
        ball('Pearl',p,.023 if k%3==0 else .014,white if k%3 else brass,10)
    for k,(x,z,r) in enumerate([(-.095,.66,.055),(.009,.695,.079),(.11,.644,.041)]):
        ring((x,.042,z),r,.012,mint,n=24)
        ball('Dew',(x-r*.7,.04,z+r*.7),.014,white,8)

def tide_net():
    wand(coral)
    ring((0,.045,.463),.274,.022,coral_dark,n=44,m=9,aspect=.84)
    ring((0,.03,.463),.278,.013,coral,n=44,aspect=.84)
    ring((0,.045,.463),.25,.009,white,n=44,aspect=.84)
    for i in range(16):
        a=tau*i/16
        ball('Lashing',(.27*cos(a),.038,.463+.226*sin(a)),.025,brass,8)
        for side in [-1,1]:
            def knot(t):
                r=.258*(1-.87*t**1.5);w=a+side*t*1.74
                return r*cos(w),.045-.307*t,.463+.84*r*sin(w)-.044*t*t
            cable('Mesh',[knot(j/8) for j in range(9)],.0049,white if side<0 else mint,4)
    ball('Knot',(0,-.265,.418),(.044,.042,.044),coral)
    ring((0,-.27,.418),.04,.009,brass,n=16)

def echo_bell():
    wand(lavender)
    cable('Arc',[(0,.0,.22),(0,.005,.33),(0,.045,.423),(0,.127,.481),(0,.199,.473)],.025,plum,10)
    ring((0,.185,.455),.066,.014,brass,'x',24)
    lathe('FlutedShell',(0,.185,.42),[(-.262,.187),(-.245,.193),(-.218,.177),(-.173,.139),(-.078,.123),(-.026,.094),(0,.032)],lavender,48,wave=.066)
    for z,r,c in [(.167,.195,brass),(.202,.164,plum),(.347,.124,brass),(.393,.096,white)]:
        ring((0,.185,z),r,.012,c,'z',36)
    for i in range(8):
        a=i*tau/8
        ball('Drop',(.198*cos(a),.185+.198*sin(a),.164),(.017,.017,.026),aqua,8)
        cable('Flute',[(r*cos(a),.185+r*sin(a),z) for z,r in [(.204,.187),(.248,.153),(.346,.132),(.401,.095)]],.006,white,5)
    ball('Clapper',(0,.185,.136),(.062,.062,.068),brass)
    for side in [-1,1]:
        cable('Ribbon',[(side*.008,.195,.505),(side*.075,.178,.548),(side*.12,.152,.527),(side*.083,.169,.479),(side*.01,.194,.492)],.014,mint)
    ball('Topknot',(0,.194,.495),.03,brass)

def backpack():
    # local -Y is the front facing the swimmer; +Y faces camera.
    for side in [-1,1]:
        x=side*.105
        lathe('Flask',(x,0,0),[(-.236,.052),(-.224,.08),(-.176,.092),(.17,.092),(.202,.079),(.227,.043)],brass,20)
        for z in [-.141,.119]:
            lathe('Strap',(x,0,z),[(-.023,.091),(-.019,.098),(.019,.098),(.023,.091)],ink,20)
            ring((x,0,z),.098,.004,mint,'z',20,5)
        for z in [-.19,.175]:
            ring((x,0,z),.084,.009,white,'z',20)
        lathe('Cap',(x,0,.23),[(-.014,.04),(.014,.046),(.031,.041),(.036,.021)],ocean,14)
        cable('Loop',[(x,0,.251),(x,.045,.282),(x*.72,.064,.287),(x*.37,.075,.244),(0,.09,.101)],.014,ink)
        cable('Yoke',[(x,-.03,.174),(x*1.39,-.1,.223),(x*1.44,-.22,.263),(x*1.46,-.35,.206),(x*1.3,-.46,.069),(x*1.06,-.47,-.088)],.022,rubber)
        cable('YokeTrim',[(x*1.45,-.38,.194),(x*1.3,-.481,.069),(x*1.06,-.49,-.088)],.009,brass)
    lathe('Medallion',(0,.104,0),[(-.086,.093),(-.038,.139),(.012,.134),(.026,.106)],ocean,28,(0,1,0))
    ring((0,.126,0),.109,.014,white,n=32)
    ball('Compass',(0,.137,0),(.094,.026,.094),ink,18)
    for i in range(4):
        t=tau*i/4
        ball('Spoke',(.049*sin(t),.163,.049*cos(t)),(.017,.009,.050),coral if i==0 else brass,9,(sin(t),0,cos(t)))
    ball('Center',(0,.178,0),.02,white,10)

for name,procedure in [('bubble_ring',bubble_ring),('tide_net',tide_net),('echo_bell',echo_bell),('reef_pack',backpack)]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    author=bpy.data.collections.new('01_制作组件');bpy.context.scene.collection.children.link(author)
    output=bpy.data.collections.new('02_游戏输出');bpy.context.scene.collection.children.link(output)
    mat=bpy.data.materials.new('PearlEnamel');mat.use_nodes=True
    graph=mat.node_tree;vc=graph.nodes.new('ShaderNodeVertexColor');vc.layer_name='Enamel'
    shader=graph.nodes.get('Principled BSDF')
    graph.links.new(vc.outputs[0],shader.inputs['Base Color']);shader.inputs['Roughness'].default_value=.48
    procedure()
    for ob in author.objects:
        twin=ob.copy();twin.data=ob.data.copy();output.objects.link(twin);twin.select_set(True)
    bpy.context.view_layer.objects.active=output.objects[0];bpy.ops.object.join()
    merged=bpy.context.object;merged.name=name;merged.data.name=name
    author.hide_viewport=True;author.hide_render=True
    bpy.ops.wm.save_as_mainfile(filepath=str(source/(name+'.blend')))
    bpy.ops.wm.open_mainfile(filepath=str(source/(name+'.blend')))
    ob=bpy.data.objects[name];ob.select_set(True);bpy.context.view_layer.objects.active=ob
    ob.modifiers.new(name='Runtime',type='TRIANGULATE')
    bpy.ops.export_scene.gltf(filepath=str(runtime/(name+'.glb')),export_format='GLB',use_selection=True,export_apply=True)
