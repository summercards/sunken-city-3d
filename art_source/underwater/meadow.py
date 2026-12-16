"""Rebuild underwater specimens with Blender -b --factory-startup --python art_source/underwater/meadow.py."""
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
mat=bpy.data.materials.new("Meadow pigment")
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
    scale=w/max(hi.x-lo.x,hi.y-lo.y)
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

# Arching eelgrass with ridged midribs and three offset crowns.
for j in range(33):
    a=2.4*j
    v=radial(a)
    base=radial(j%3*2.094)*.121+v*rnd(.01,.113)
    width=rnd(.012,.026)
    h=rnd(.185,.45)
    lean=rnd(.04,.23)
    tone=rgb(rng.choice(('a1cd63','78b651','75c888','b7cc5a')))
    rows=[]
    for t in (0,.32,.65,.89,1):
        center=base+up*h*(t+.22*sin(pi*t))+v*lean*t**1.62+radial(.23)*.026*sin(t*4)
        tangent=radial(a+1.57+t*.57)*width*(1-.92*t**3)
        rows.append([put(center+tangent*k-v*(1-abs(k))*width*.33,rgb('185451').lerp(tone,t**.83)*(.84+.13*(k==0))) for k in (-1,0,1)])
    strip(rows)
save("MeadowGrass",.78,.45)

# Fan-shaped calcified algae with scalloped edges and radial corrugation.
for j in range(10):
    a=j*2.4
    v=radial(a)
    side=radial(a+pi/2)
    base=v*rnd(.02,.148)
    h=rnd(.34,.69)
    width=rnd(.14,.214)
    tip=rgb(rng.choice(('67c288','93c862','c3d76e','66b573')))
    lean=rnd(.08,.354)
    rows=[]
    for t,w in ((0,.034),(.37,.076),(.68,.88),(1,1)):
        row=[]
        for k in range(-4,5):
            u=k/4
            q=base+v*(lean*t*t+(.013*(-1)**k+.05*u*u)*t)+side*u*width*w
            q.z=h*(t-(.225*u*u+.012*(k%2))*t**3)
            row.append(put(q,rgb('125244').lerp(tip,t*t)*(.85+.145*(k%2))))
        rows.append(row)
    strip(rows)
save("MeadowFan",1.03,.7)

# Small grove of long amber olive laminaria. Wavy blade edges curl towards a common current.
for j in range(8):
    a=j*2.4
    v=radial(a)
    base=v*rnd(.04,.23)
    h=rnd(.69,1.59)
    width=rnd(.064,.135)
    lean=rnd(.033,.41)
    tip=rgb(rng.choice(('b1984d','cbba61','afbf5c','c89450')))
    rows=[]
    for k in range(12):
        t=k/11
        center=base+up*t*h+v*(lean*t+.048*sin(8*t+a)*t)+radial(.12)*(.208*t*t+.07*sin(8*t)*t)
        tangent=radial(a+1.57+.66*sin(a+4*t))*width*(.065+.935*sin(pi*t)**.68)
        row=[]
        for u in (-1,-.2,.2,1):
            q=center+tangent*u+v*(.047*t*abs(u)*sin(k*2.2+a+u))
            row.append(put(q,rgb('384a32').lerp(tip,t**.7)*(.79 if abs(u)==1 else .997)))
        rows.append(row)
    strip(rows)
save('MeadowKelp',1.11,1.6)

# Low hummocks of eroded limestone.
for j in range(6):
    q=radial(j*2.4)*(.34 if j else 0)
    w=rnd(.175,.262) if j else .35
    h=rnd(.103,.199) if j else .297
    top=rgb(rng.choice(('8c9e73','889a8b','91ac87')))
    rows=[]
    for t,sz in ((0,1),(.62,.94),(1,.56)):
        rows.append([put(q+radial(tau*k/7)*sz*w*rnd(.856,1.16)+up*h*t*rnd(.906,1.058),rgb('3f5861').lerp(top,t)) for k in range(7)])
    strip(rows,True)
    f.append(tuple(rows[-1]))

# Forked staghorn coral and flared tube sponges.
def branch(start,end,r0,r1,base,tip):
    axis=(end-start).normalized()
    right=axis.orthogonal().normalized()
    forward=axis.cross(right)
    rows=[]
    for q,r,t in ((start,r0,base),(end,r1,tip)):
        rows.append([put(q+r*(right*cos(tau*k/5)+forward*sin(tau*k/5)),t) for k in range(5)])
    strip(rows,True)
    f.append(tuple(rows[-1]))

for j in range(5):
    a=j*2.4
    v=radial(a)
    start=v*.098+up*.192
    mid=start+v*.091+up*rnd(.112,.185)
    coral=rgb('ee8363')
    branch(start,mid,.043,.028,rgb('ac574a'),coral)
    for angle in (-.8,.73):
        end=mid+radial(a+angle)*rnd(.061,.13)+up*rnd(.112,.234)
        branch(mid-up*.023,end,.028,.016,coral,rgb('ffc391'))

for j in range(4):
    q=radial(3.68)*.298+radial(j*1.57)*.088
    h=rnd(.226,.339)
    rows=[]
    for z,r,t in ((.072,.033,'a14c2c'),(h,.056,'f1ad49'),(h,.039,'ffce7b'),(h-.082,.026,'692e38')):
        rows.append([put(q+up*z+radial(tau*k/6)*r,rgb(t)) for k in range(6)])
    strip(rows,True)
    f.append(tuple(rows[-1]))
save('MeadowReef',1.18,.65)

source=root/'art_source/underwater/meadow.blend'
target=root/'godot/assets/models/underwater/meadow.glb'
bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True)
bpy.ops.export_scene.gltf(filepath=str(target),export_format='GLB',export_vertex_color='ACTIVE')
blob=target.read_bytes()
gltf=json.loads(blob[20:20+int.from_bytes(blob[12:16],'little')])
assert len(gltf['meshes'])==4 and len(gltf['materials'])==1
for m in gltf['meshes']:
    a,=m['primitives']
    assert 'COLOR_0' in a['attributes']
    tris=gltf['accessors'][a['indices']]['count']//3
    print(m['name'],tris,gltf['accessors'][a['attributes']['POSITION']]['max'])
    assert 200<=tris<=600
