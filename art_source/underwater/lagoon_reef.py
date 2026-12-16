"""Rebuild underwater specimens with Blender -b --factory-startup --python art_source/underwater/lagoon_reef.py."""
from math import sin,cos,pi,tau
from random import Random
from pathlib import Path
import json
import bpy
from mathutils import Vector as V

root = Path(__file__).resolve().parents[2]
rng = Random(42672)
rnd = rng.uniform
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
mat=bpy.data.materials.new("Atoll pigment")
mat.use_nodes=True
shader=mat.node_tree.nodes.get('Principled BSDF')
colour=mat.node_tree.nodes.new('ShaderNodeVertexColor')
colour.layer_name='Pigment'
mat.node_tree.links.new(colour.outputs['Color'],shader.inputs['Base Color'])
mat.use_backface_culling=False
up=V((0,0,1))
def radial(a):
    return V((cos(a),sin(a),0))
def rgb(code):
    return V(tuple((c/255)**2.2 for c in bytes.fromhex(code)))

p,f,c=[],[],[]
def put(v,t):
    p.append(v)
    c.append((*t,1.))
    return len(p)-1

def strip(rows,loop=False):
    for a,b in zip(rows,rows[1:]):
        for i in range(0 if loop else 1,len(a)):
            f.append((a[i-1],a[i],b[i],b[i-1]))

def save(name,w,h):
    mesh=bpy.data.meshes.new(name)
    lo,hi=V(map(min,zip(*p))),V(map(max,zip(*p)))
    anchor=(lo+hi)*.5
    anchor.z=lo.z
    scale=w/(hi.x-lo.x)
    points=[((q.x-anchor.x)*scale,(q.y-anchor.y)*scale,(q.z-lo.z)*h/(hi.z-lo.z)) for q in p]
    mesh.from_pydata(points,[],f)
    mesh.update()
    pigment=mesh.color_attributes.new(name='Pigment',type='FLOAT_COLOR',domain='POINT')
    for j,col in enumerate(c):
        pigment.data[j].color=col
    mesh.color_attributes.active_color=pigment
    for poly in mesh.polygons:
        poly.use_smooth=True
    obj=bpy.data.objects.new(name,mesh)
    mesh.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    p.clear()
    f.clear()
    c.clear()

# Local coordinates follow the diver's view. The shore is behind the reef.
def at(x,y,h):
    return V((x,-y,h))

def cap(row,center,tone):
    idx=put(center,rgb(tone))
    for i,j in zip(row,row[1:]+row[:1]):
        f.append((i,j,idx))

def rock(o,w,d,h,n=10,hue='327c96'):
    phase=rnd(0,tau)
    dirs=[radial(phase+tau*(i+rnd(-.16,.16))/n)*rnd(.86,1.1) for i in range(n)]
    rows=[]
    center=radial(phase)*.115
    for z,r,t in [(0,.87,'22244b'),(.42,1,'2a3968'),(.84,.85,'315780'),(.95,.615,hue)]:
        row=[]
        for u in dirs:
            v=(u*r+center*z)*V((w,d,1))
            v.z=h*z*rnd(.93,1.043)
            row.append(put(o+v,rgb(t)*rnd(.73,1.09)))
        rows.append(row)
    strip(rows,True)
    f.append(tuple(rows[0][::-1]))
    cap(rows[-1],o+center*V((w,d,1))+up*h,hue)

# Colour ramps include a shadowed calyx, rim highlight and accent growth ring.
ROSE=('671950','cf2876','ff649c','ffdbb8','ff709c','e93482','a41f69')
PEACH=('8e2f55','d84463','ff9768','ffeebd','ff9c72','ff605b','b02452')
MINT=('1f6469','38aa9a','87e8b5','f9ffce','a0efb6','61d8a8','429693')
INDIGO=('172149','223767','416997','88baba','5997ba','366f95','274472')
LILAC=('482765','9e4eaf','dd74dd','ffd7fa','ec97e8','ba62c8','953b9b')


def plate(o,w,d,colors,n=26,tilt=.13):
    phase=rnd(0,tau)
    rings=[]
    count=rng.choice((4,5,6))
    for depth,extent,col in zip((-.39,-.106,-.034,.018,.031,-.023,-.052),
                                (.21,.762,.975,1,.918,.674,.36),colors):
        row=[]
        for j in range(n):
            a=tau*j/n
            wave=.093*cos(count*a+phase)+.056*sin((count+3)*a)+.075*sin(3*a+phase)
            q=radial(a)*V((w,d,1))*extent*(1+wave)
            q.z=w*(depth+extent*(.058*sin(a*3+phase)+.047*sin(a*6)))+tilt*q.y
            row.append(put(o+q,rgb(col)*(.92+.08*sin(a*10+phase))))
        rings.append(row)
    strip(rings,True)
    cap(rings[-1],o-up*.024*w,colors[5])
    f.append(tuple(reversed(rings[0])))

def arm(path,hues,n=6):
    # A consistent transverse basis keeps the twist out of the elbow.
    rings=[]
    axis=(path[-1][0]-path[0][0]).normalized()
    u=axis.orthogonal().normalized()
    for i,((o,r),t) in enumerate(zip(path,hues)):
        v=(path[min(i+1,len(path)-1)][0]-path[max(0,i-1)][0]).normalized()
        b=v.cross(u).normalized()
        u=b.cross(v)
        rings.append([put(o+(u*cos(j*tau/n)+b*sin(j*tau/n))*r,rgb(t)) for j in range(n)])
    strip(rings,True)
    f.append(tuple(reversed(rings[0])))
    cap(rings[-1],path[-1][0]+v*path[-1][1]*.33,hues[-1])


def staghorn(o,h,rot,colors,limbs=6):
    shade,mid,tip,gold=colors
    trunk=o+up*h*.58
    arm([(o,.105*h),(trunk,.073*h),(o+up*.87*h,.045*h),(o+up*.916*h,.027*h)],
        [shade,mid,tip,gold],7)
    for j in range(limbs):
        a=rot+j*2.4
        direction=radial(a)
        base=o+up*h*(.137+j*.063)
        elbow=base+direction*rnd(.115,.21)*h+up*h*rnd(.12,.212)
        joint=elbow+up*h*rnd(.114,.194)+direction*h*.025
        arm([(base,.066*h),(elbow,.058*h),(joint,.047*h),(joint+up*h*.07,.024*h)],
            [shade,mid,tip,gold])
        for sign in (-1,1):
            fork=elbow if sign==-1 else joint-up*.067*h
            side=fork+radial(a+sign*.883)*rnd(.116,.213)*h+up*h*.084
            pt=side+up*h*rnd(.089,.164)
            arm([(fork,.042*h),(side,.037*h),(pt,.035*h),(pt+up*h*.038,.017*h)],
                [mid,mid,tip,gold],5)

def bloom(o,w,colors,count=15):
    # Short bulbous centre polyps and a longer fringe of curled petals.
    for j in range(count):
        a=j*2.399
        t=((j+.5)/count)**.5
        v=radial(a)
        u=radial(a+1.57)
        r=w*rnd(.096,.149)
        stem=o+v*w*t*.34
        q=o+v*w*t*.76+up*w*(.39-.186*t*t)
        bulb=o+v*w*t+u*w*.079+up*w*(1.21-.63*t*t)*rnd(.89,1.07)
        arm([(stem,.55*r),(q,.83*r),(bulb-up*r,1.02*r),(bulb,.564*r)],colors,5)


pink=('a3226b','ff5676','ffad82','ffe2ad')
amber=('843457','f06337','ffb55b','fff1ac')
seafoam=('16686d','4abfa5','97f7b7','eaffc3')
orchid=('5f296d','ae5db0','fc93e6','ffd3f9')

rock(at(-.17,-.12,0),1.077,.872,1.18,14)
rock(at(.72,.191,0),.619,.718,.793,11)
rock(at(-.767,.333,0),.488,.487,.71,10)
rock(at(.15,.761,0),.699,.411,.435,9)
for x,y,h,w,t in [
    (-.31,-.13,1.411,.907,ROSE),(.54,-.11,1.151,.784,PEACH),
    (-.83,.23,.968,.59,PEACH),(-.24,.51,1.074,.652,ROSE),
    (.73,.36,.841,.61,ROSE),(-.527,.698,.691,.508,PEACH),
    (.317,.762,.613,.563,PEACH),(-.19,.932,.447,.349,ROSE)]:
    plate(at(x,y,h),w,w*.743,t,28)
bloom(at(.983,.536,.232),.242,seafoam,10)
bloom(at(-.924,.659,.228),.227,orchid,9)
save('ShelfRose',3,1.8)

rock(at(0,-.066,0),.929,.527,.373,12,'57adb3')
for j in range(8):
    a=j*tau/8
    rock(at(.844*cos(a),.462*sin(a),0),.312,.317,rnd(.163,.318),7,'4babb0')
staghorn(at(-.17,-.109,.176),1.58,.221,pink,7)
staghorn(at(.529,.024,.128),1.216,1.92,amber,6)
staghorn(at(-.746,.182,.166),.826,2.48,amber,5)
bloom(at(.295,.513,.132),.332,seafoam)
bloom(at(-.423,.409,.126),.227,orchid,12)
save('BranchPeach',2.5,2)

rock(at(-.36,-.115,0),1.747,1.228,2.512,15)
rock(at(1.106,.03,0),1.182,.991,1.653,13)
rock(at(-1.482,.096,0),.989,.828,1.795,13)
rock(at(.099,.785,0),1.174,.788,.962,12)
for x,y,z,w in [(-.442,.023,2.416,1.776), (.975,.164,1.825,1.223),(-1.613,.457,1.67,1.173),
                (-.448,.694,1.479,1.047), (1.594,.644,1.168,1.046),(-1.236,.951,.937,.984),
                (.128,1.146,.84,1.178),(.997,1.143,.51,.898)]:
    plate(at(x,y,z),w,.786*w,INDIGO,22,.079)
for x,y,z,w,t in [(-1.677,.674,1.829,.58,ROSE),(1.429,.761,1.257,.532,MINT),
                  (-.256,1.49,.984,.424,ROSE),(-.86,.487,2.562,.53,MINT)]:
    plate(at(x,y,z),w,.769*w,t,18)
bloom(at(.62,.023,2.153),.534,pink,10)
bloom(at(-1.325,.97,.729),.438,seafoam,9)
save('DeepShelf',5,3)

rock(at(0,-.076,0),.639,.428,.493,12)
for x,y,z,r,t in [(-.04,-.131,.322,.49,orchid),(.419,-.033,.121,.358,seafoam),
                  (-.492,.023,.119,.331,pink),(.002,.319,.096,.378,pink),
                  (-.317,.31,.091,.198,seafoam),(.361,.322,.056,.219,orchid)]:
    rock(at(x,y,0),r*.779,r*.67,z*1.232,7)
    bloom(at(x,y,z*.932),r,t,19)
save('SeaBloom',1.5,1)

source=root/'art_source/underwater/lagoon_reef.blend'
target=root/'godot/assets/models/underwater/lagoon_reef.glb'
bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True)
bpy.ops.export_scene.gltf(filepath=str(target),export_format='GLB',export_vertex_color='ACTIVE')
blob=target.read_bytes()
gltf=json.loads(blob[20:20+int.from_bytes(blob[12:16],'little')])
assert len(gltf['meshes'])==4 and len(gltf['materials'])==1
for m in gltf['meshes']:
    a,=m['primitives']
    assert 'COLOR_0' in a['attributes']
    tris=gltf['accessors'][a['indices']]['count']//3
    pos=gltf['accessors'][a['attributes']['POSITION']]
    print(m['name'],tris,pos['min'],pos['max'])
