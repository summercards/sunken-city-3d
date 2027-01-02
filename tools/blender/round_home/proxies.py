"""Static Blender authoring overlays in the Models frame (metres, +Y up in game).

Read the retained component floor triangles, props and repair tracks directly.
The Godot assembly owns live collision. Never export these as a second set.
"""
import csv
import json
import re
from math import atan2, asin, cos, sin, tau, floor, ceil, radians
from pathlib import Path
from functools import lru_cache
import bpy
from mathutils import Vector as V, Quaternion, Euler, Matrix, geometry
from geo import chain, cube

HOME = Path('godot/scenes/facilities/rooftop_ranch.tscn')
LAYOUT = Path('godot/scenes/components/facilities/rooftop_ranch/v012/repair_layout.json')
TEMPLATE = Path('.agents/skills/sea-blender-house/assets/collision-parts.csv')
COLORS = {'Floor':(.1,.95,.67,1),'Actor':(1,.34,.05,1),'Guard':(1,.08,.15,1),
          'Hull':(.12,.46,1,1),'Trigger':(1,.78,.04,1),'Marker':(.97,.21,.95,1)}
USE = dict(Floor='角色支撑 8192',Actor='角色阻挡 8192',Guard='临边防坠 8192',
           Hull='船壳 4096',Trigger='交互范围示意',Marker='定位参照')
XYZ = 'Models (x,y高,z) m → Blender (x,-z,y)'
IDENTITY = Matrix.Identity(3)


def numbers(s):
    return [float(v.strip()) for v in s.split(',')]


def field(block, key, default=(0,0,0)):
    match = re.search(r'^'+key+r' = \w+\(([^)]*)\)',block,re.M)
    return numbers(match[1]) if match else default


def pose(text):
    pos = V(field(text,'position'))
    if 'quaternion = ' in text:
        x,y,z,w = field(text,'quaternion')
        rot = Quaternion((w,x,y,z)).normalized().to_matrix()
    else:
        rot = Euler(field(text,'rotation'),'YXZ').to_matrix()
    return pos,rot @ Matrix.Diagonal(V(field(text,'scale',(1,1,1))))


def nodes(text):
    for header,data in re.findall(r'^\[node name="([^\n]*)\]\n([^\[]*)',text,re.M):
        yield header.split('"')[0],header,data


def shapes(text):
    return {key:numbers(raw) for key,raw in re.findall(
        r'\[sub_resource type="\w+Shape3D" id="([^"]+)"\]\n(?:data|size) = \w+\(([^)]*)\)',text)}


@lru_cache(None)
def component(path):
    text = Path(path.replace('res://','godot/')).read_text()
    return shapes(text),list(nodes(text))


def fmt(point):
    return ' '.join(f'{v:.5f}' for v in point)


class Overlay:
    def __init__(self, group):
        self.rows=[]
        self.origin=V((0,0,0))
        self.axis=IDENTITY
        self.layers={}
        for key in COLORS:
            layer = bpy.data.collections.new('07_'+key)
            group.children.link(layer)
            self.layers[key] = layer

    def add(self,kind,part,label,verts,faces,stage='S0',until='常驻',shape='三角面',
            opening='不封其他通路',angle='0',size=None):
        points = [self.origin+self.axis@V(p) for p in verts]
        bounds = list(zip(*points))
        center = V([(max(v)+min(v))/2 for v in bounds])
        name = f'{kind}_{len(self.rows):03d}_{label}'
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([(x,-z,y) for x,y,z in (p-center for p in points)],[],faces)
        assert not mesh.validate(), name
        item=bpy.data.objects.new(name,mesh)
        self.layers[kind].objects.link(item)
        item.location = (center.x,-center.z,center.y)
        item.display_type='WIRE'
        item.show_in_front=True
        item.color=COLORS[kind]
        item['component_id']=part
        item['enabled']=stage
        item['removed']=until
        item['shape']=shape
        item['active_final']=until=='常驻'
        dimensions = size or ' / '.join(fmt(p) for p in points)
        self.rows.append(['SEA-SCENE-ORF7-ROUND','v002',part,'天台' if center.y>=10 else '临海',
                          'Models/'+name,XYZ,fmt(center),angle+' rad',shape,dimensions,USE[kind],
                          opening,'固定设施',stage,until,label,'通过','Blender 几何校验 · '+name])

    def box(self,kind,part,label,c,size,rot=IDENTITY,**kw):
        x,y,z = (.5*v for v in size)
        pts = [V(c)+rot@V((a,b,d)) for b in (-y,y)
               for a,d in [(-x,-z),(-x,z),(x,z),(x,-z)]]
        self.add(kind,part,label,pts,cube,shape='盒',angle='XYZ '+fmt((self.axis@rot).to_euler('XYZ')),
                 size=fmt([rot.col[i].length*size[i] for i in range(3)]),**kw)

    def cylinder(self,kind,part,label,c,r,h,n=32,**kw):
        pts=[V(c)+V((cos(tau*i/n)*r,y,-sin(tau*i/n)*r)) for y in (-h/2,h/2) for i in range(n)]
        self.add(kind,part,label,pts,chain(n)+[tuple(reversed(range(n))),tuple(range(n,n*2))],
                 shape='圆柱',size=f'r={r} h={h}',**kw)

    def temporary(self,part,label,points,stage):
        dims=list(zip(*points))
        x,y,z=[(min(c)+max(c))/2 for c in dims]
        a,_,b=[(max(c)-min(c))/2 for c in dims]
        for side in (-1,1):
            self.box('Guard',part,label+'Z',(x,y+.35,z+b*side),(2*a+.16,1.5,.16),until=stage)
            self.box('Guard',part,label+'X',(x+a*side,y+.35,z),(.16,1.5,2*b),until=stage)

    def retained(self):
        text=HOME.read_text()
        dims=shapes(text)
        resources=dict((key,path) for path,key in re.findall(r'path="(res://[^"]+.tscn)" id="([^"]+)"',text))
        tracks={p['node']:p for p in json.loads(LAYOUT.read_text())['placements']}
        for name,header,data in nodes(text):
            if name=='FrontRails':
                front,turn=pose(data)
            if name=='Pier_Dock_123':
                pier,yaw=pose(data)
            if 'parent="RepairPrompts"' in header:
                pt=V(field(data,'position'))-V((0,52.04,0))
                self.cylinder('Trigger','Pavement',name,pt,1.25,.08,opening='交互中心，非阻挡')
                continue
            if 'parent="Models/FrontRails/EdgeStops"' in header:
                key = re.search('SubResource\\("([^"]+)"',data)[1]
                self.box('Guard','Dock' if name=='PierLip' else 'Stairs',name,front+turn@V(field(data,'position')),dims[key],turn)
                continue
            if 'parent="Models"' not in header and 'parent="Models/FrontRails"' not in header:
                continue
            ref=re.search(r'instance=ExtResource\("([^"]+)"',header)
            if not ref or ref[1]=='round_home': continue
            key=ref[1]
            info = tracks.get(name)
            opts={}
            pos,rot=pose(data)
            if info:
                _,p,(x,y,z,w),scale,show=info['states'][-1]
                if show:
                    pos,rot=V(p),Quaternion((w,x,y,z)).normalized().to_matrix()@Matrix.Diagonal(V(scale))
                    opts['stage']=info['area']+' 完工'
                else:
                    opts['until']=info['area']+' 清除'
            if 'parent="Models/FrontRails"' in header:
                pos,rot=front+turn@pos,turn@rot
            part='Pavement'
            if name=='WestGate':
                opts['until']='S3 木梯启用'
                part='WestGate'
            if key=='pier_dock' or name.startswith('Pier'):part='Dock'
            if key in ('access_stairs','upper_stair_bridge') or 'parent="Models/FrontRails"' in header:
                part='Dock' if name.startswith('Pier') else 'Stairs'
            if key.startswith('house_'):part='Cabin'
            local,children=component(resources[key])
            for shape,h,d in children:
                if 'type="CollisionShape3D"' not in h:continue
                shape_key=re.search(r'shape = SubResource\("([^"]+)"',d)
                if not shape_key:continue
                points=local[shape_key[1]]
                offset,axis=pose(d)
                origin=pos+rot@offset
                if len(points)==3:
                    kind='Hull' if 'parent="Hull"' in h else 'Actor'
                    if key in ('rail_section','access_stairs'):kind='Guard'
                    self.box(kind,part,name+shape,origin,points,rot@axis,**opts)
                else:
                    override='FrontBridgeFloor' if key=='upper_stair_bridge' else 'Floor_'+name
                    raw=dims.get(override,points)
                    points=[origin+rot@axis@V(raw[i:i+3]) for i in range(0,len(raw),3)]
                    faces=[(i,i+2,i+1) for i in range(0,len(points),3)]
                    self.add('Floor',part,name,points,faces,**opts)
                    if key.startswith('deck_tile_') and info:
                        self.temporary(part,name,points,opts['stage'])
        self.box('Trigger','Dock','DockingArea',pier+yaw@V((0,.51,2.8)),(3.2,1.6,1.6),yaw,
                 opening='只检测船壳 2048')
        for name,at in [('Landing',(0,.82,.4)),('BoatPark',(0,.51,3.05)),('DockEdge',(0,.81,1.35))]:
            self.cylinder('Marker','Dock',name,pier+yaw@V(at),.1,.32,opening='主泊位')

    def rear(self):
        # Ring with five cutouts. The raised west side has a mitred ramp.
        center=V((-1.075,-1.145))
        step=tau/96
        def pt(angle, radius=21.3):
            return center+radius*V((sin(angle),cos(angle)))
        contour=[pt(-i*step) for i in range(96)]
        seam=[(-18.1,-7.77),(-5.55,-7.77),(-5.55,-6.87),(17.2,-6.87),
              (17.2,6.87),(-5.55,6.87),(-5.55,7.77),(-18.1,7.77)]
        polygons=[list(range(96)),list(range(96,104))]
        contour.extend(V(pair) for pair in seam)
        for part,x,b,r,h in [('Dome',7,-12.5,3.5,4.9),('Wind',-10,-12,.58,7),
                             ('RainTank',-6,-13,1.95,7),('Pavilion',-1,-16,2.25,3.2)]:
            self.cylinder('Actor',part,part,(x,10.2+h/2,b),r,h)
            start=len(contour)
            contour.extend(V((x+r*cos(i*tau/32),b+r*sin(i*tau/32))) for i in range(32))
            polygons.append(list(range(start,start+32)))
        verts,_,faces,_,_,regions=geometry.delaunay_2d_cdt(contour,[],polygons,0,.000001)
        walk=[tuple(reversed(f)) for f,reg in zip(faces,regions) if list(reg)==[0]]
        self.add('Floor','RearPaving','ArcFloor',[(p.x,10.2,p.y) for p in verts],walk,
                 opening='内圈修复区及四个设施底座留空')
        inner=[(-6.45,10.56,-6.87),(-17.2,10.56,-6.87),(-17.2,10.56,6.87),(-6.45,10.56,6.87)]
        outer=[(-5.55,10.2,-7.77),(-18.1,10.2,-7.77),(-18.1,10.2,7.77),(-5.55,10.2,7.77)]
        self.add('Floor','RearPaving','RaisedSeam',inner+outer+[(-5.55,10.2,-6.87),(-5.55,10.2,6.87)],
                 [(i+4,i+5,i) for i in range(3)]+[(i+5,i+1,i) for i in range(3)]+[(8,4,0),(7,9,3)])
        west,front=-10*step,9*step
        gw,gf=asin(1.55/21.04),asin(.55/21.04)
        for start,end in ((west+gw,front-gf),(front+gf,tau+west-gw)):
            a=pt(start,21.04)
            for i in range(floor(start/step)+1,ceil(end/step)+1):
                b=pt(min(i*step,end),21.04)
                mid=(a+b)*.5
                yaw=-atan2((b-a).y,(b-a).x)
                self.box('Guard','Guard',f'Arc{i%96:02d}',(mid.x,10.7,mid.y),
                         ((b-a).length+.012,1.2,.15),Matrix.Rotation(yaw,3,'Y'))
                a=b
        for i in range(12):
            boundary=[center]+[pt(step*(i*8+j+24)) for j in range(9)]
            verts=[(p.x,y,p.y) for y in (6.2,8.2) for p in boundary]
            faces=chain(10)+[tuple(reversed(range(10))),tuple(range(10,20))]
            self.add('Hull','Drum',f'SurfaceBand{i:02d}',verts,faces,shape='凸面扇段')

    def west(self):
        for i,r in enumerate((.19,.39,.67,.88,1.07),3):
            self.cylinder('Actor',f'EcoTree{i}',f'Bole{i}',(-1.075,10.981,-1.145),r,1.7,
                          stage=f'S{i}',until=f'S{i+1}' if i<7 else '常驻')
        # Short fan-shaped bridge from the opening to the tangent of the stairs.
        center=V((-1.075,0,-1.145))
        gate=Matrix.Rotation(radians(-37.5),3,'Y')
        axis=Matrix.Rotation(radians(-19.5),3,'Y')
        origin=center+gate@V((0,0,22.85))-axis@V((-14.95,0,6.87))
        ends=[]
        for side in (-1,1):
            head=center+gate@V((side*1.55,10.2,21))
            end=origin+axis@V((-14.95+side*1.55,10.2,6.78))
            ends.extend([center+gate@V((side*1.55,10.2,21.17)),end])
            d=end-head
            self.box('Guard','CatDeck','ShortLink',(head+end)*.5+V((0,.4,0)),
                     (d.length+.06,.84,.14),Matrix.Rotation(-atan2(d.z,d.x),3,'Y'),stage='S3')
        self.add('Floor','CatDeck','ShortLink',ends,[(0,1,2),(2,1,3)],stage='S3')
        self.origin,self.axis=origin,axis
        for i,(left,right,back,front,y,to) in enumerate([
                (-16.55,-14.8,6.78,11.35,10.2,10.2),(-14.8,-13.35,6.78,8.81,10.2,10.2),
                (-14.8,-12,8.81,11.35,10.2,8.62),(-12,-10.6,7.05,8.8,8.62,8.62),
                (-7.6,-5.2,7.05,8.8,8.62,8.62),(-12,-5.2,8.8,11.35,8.62,8.62),
                (-5.2,-2.4,8.81,11.35,8.62,7.08),(-2.4,2.7,7.15,11.35,7.08,7.08)]):
            part='CatDeck' if i<6 else 'SeaDeck'
            self.add('Floor',part,'WestFloor%d'%i,[(left,y,back),(left,y,front),(right,to,front),(right,to,back)],
                     [(0,1,2),(0,2,3)],stage='S3')
            if y!=to:
                for z in (8.86,11.28):
                    delta=V((right-left,to-y))
                    self.box('Guard',part,'WestRail',((left+right)/2,(y+to)/2+.4,z),
                             (delta.length,.76,.12),Matrix.Rotation(atan2(delta.y,delta.x),3,'Z'),stage='S3')
        for x0,x1,z0,z1,y in [(-16.5,-16.5,6.62,11.28,10.2),(-13.41,-13.41,6.6,8.86,10.2),
                (-14.8,-13.41,8.86,8.86,10.2),(-16.5,-14.8,11.28,11.28,10.2),
                (-12,-5.2,11.28,11.28,8.62),(-11.94,-11.94,7.09,8.84,8.62),
                (-5.26,-5.26,7.09,8.84,8.62),(-2.34,-2.34,7.21,8.86,7.08),
                (-2.34,2.64,7.21,7.21,7.08),(2.64,2.64,7.21,11.29,7.08),(-2.4,2.64,11.29,11.29,7.08)]:
            self.box('Guard','SeaDeck' if y<8 else 'CatDeck','WalkRail',
                     ((x0+x1)/2,y+.4,(z0+z1)/2),(x1-x0 or .12,.76,z1-z0 or .12),stage='S3')
        self.box('Guard','CatDeck','RefugeBack',(-8.6,9.04,7.12),(6.8,.84,.14),stage='S3')
        self.box('Actor','EcoShelter','Beds',(-9.1,9.31,7.925),(3,1.38,1.75),stage='S3')
        self.box('Hull','SeaDeck','Posts',(-6.925,6.86,9.1),(19.25,1.2,4.5),stage='S3')
        self.origin,self.axis=V((0,0,0)),IDENTITY


def make(s,group,objects,out):
    proxies=Overlay(group)
    proxies.retained()
    proxies.rear()
    proxies.west()
    with (out/'collision-parts.csv').open('w',newline='',encoding='utf-8-sig') as f:
        csv.writer(f).writerows([TEMPLATE.read_text().strip().split(',')]+proxies.rows)
    return proxies.layers
