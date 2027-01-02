"""Build just the road revision from v002 recipes in an isolated candidate.
Coordinates of authored breaks are above sand. Each opening is cut through
all layers (including painted lines) before the new support faces are built.
"""
import json
from pathlib import Path
import re
import sys
from dataclasses import dataclass
import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
V2 = HERE.parent/'v002'
sys.path.insert(0,str(HERE))
sys.path.insert(0,str(V2))
import settlement
import build as city
from assemble import _numbers

CONFIG = json.loads((HERE/'production_plan.json').read_text())
VARIANTS = {'street_fold':'沉折路板', 'street_shift':'错台断路', 'street_scour':'冲蚀浅槽'}


@dataclass
class Site:
    x: float
    z: float
    width: float
    length: float
    y: float
    drop: float
    lateral: bool
    kind: str
    across: int
    along: int

    def point(self,u,v,h):
        a = u*self.across*self.width/2
        b = v*self.along*self.length/2
        dx,dz = (b,-a) if self.lateral else (a,b)
        return self.x+dx,self.y+h,self.z+dz

    @property
    def rect(self):
        w,l = (self.length,self.width) if self.lateral else (self.width,self.length)
        return self.x-w/2,self.z-l/2,self.x+w/2,self.z+l/2

    def samples(self):
        return settlement.probes(self)

    def carve(self,rect):
        x,z,X,Z=rect
        l,t,r,b=self.rect
        l,t,r,b=max(x,l),max(z,t),min(X,r),min(Z,b)
        if r<=l+.00001 or b<=t+.00001:
            return [rect]
        return [(i,j,k,h) for i,j,k,h in [(x,z,l,Z),(r,z,X,Z),(l,z,r,t),(l,b,r,Z)]
                if k-i>.025 and h-j>.025]

    def make(self,m):
        settlement.build(self,m,city.COLORS)


SITES={key:[Site(*row) for row in rows] for key,rows in CONFIG['sites'].items()}


class CutRoad(city.Model):
    def box(self,loc,size,color,rot=(0,0,0),solid=True):
        x,y,z=loc
        w,h,l=size
        rects=[(x-w/2,z-l/2,x+w/2,z+l/2)]
        for site in SITES[self.key]:
            rects=[piece for r in rects for piece in site.carve(r)]
        for x0,z0,x1,z1 in rects:
            # Arrowheads along the E1 lane use yaw. Skip any clipped bars.
            if any(rot) and (abs(x1-x0-w)>.001 or abs(z1-z0-l)>.001):
                assert not solid
                continue
            # Keep cut edges flush against the new road. Inset bevels on
            # adjoining sources otherwise leave a slit of daylight.
            rounds=len(self.rounding)
            super().box(((x1+x0)/2,y,(z1+z0)/2),(x1-x0,h,z1-z0),color,rot,solid)
            if len(rects)>1 and solid:
                del self.rounding[rounds:]

    def beam(self,a,b,radius,color,n=8,solid=True):
        if self.key=='w1_avenue' and abs(a[2])<5 and abs(a[0])<7:
            return
        super().beam(a,b,radius,color,n,solid)


def split_loft(model,rows,color,solid=True):
    if model.key!='w1_avenue' or len(rows)!=13:
        return original_loft(model,rows,color,solid)
    # Cross the level part of W1 only. Leave the outer ramps and rails intact.
    x0,z0,x1,z1=SITES['w1_avenue'][0].rect
    a,b=rows[5:7]
    assert a[0][0]==-15 and b[0][0]==14
    if a[0][2]>=z1 or a[2][2]<=z0:
        return original_loft(model,rows,color,solid)
    original_loft(model,rows[:6]+[[(x0,y,z) for x,y,z in a]],color,solid)
    original_loft(model,[[(x1,y,z) for x,y,z in b]]+rows[6:],color,solid)
    for lo,hi in ((a[0][2],z0),(z1,a[2][2])):
        if hi-lo>.001:
            original_loft(model,[[(x,y,lo if j<2 else hi) for j,(_,y,z) in enumerate(a)]
                                 for x in (x0,x1)],color,solid)


original_loft=city.w1._loft


class Kit(city.City):
    def model(self,key,label):
        if key in SITES:
            self.pack[key]=CutRoad(key,label)
            return self.pack[key]
        if key=='street':
            name=self.street
            self.pack[name]=CutRoad(name,VARIANTS[name])
            return self.pack[name]
        return city.Model(key,label)


def produce(level):
    city.LEVEL=level
    kit=Kit('roads',0)
    kit.pack={}
    for kit.street in VARIANTS:
        city.district.architecture(kit)
    city.w1._loft=split_loft
    city.w1._seafront(kit)
    city.w1._district(kit)
    city.s1._roads(kit)
    city.e1._ground(kit)
    city.n1._quay(kit)
    for key,m in kit.pack.items():
        for site in SITES[key]:
            site.make(m)
    return kit.pack


def compose(zone,pivots):
    p=ROOT/f'godot/scenes/underwater/offshore/{zone}.tscn'
    src=p.read_text()
    # Never replace the whole district with a rebuild of the older assembly.
    if 'script = ExtResource("road_bed")' in src:
        # Rebuild in a newer candidate without replacing non-road edits.
        # Placement choices are part of the plan. Do not orphan retired sites.
        previous=json.loads((HERE.parent/'v003/component_instances.json').read_text())[zone]
        old={r['name'] for r in previous['instances'] if r['name'].startswith('street_')}
        selected={f'street_{i:03d}' for ids in CONFIG['districts'][zone].values() for i in ids}
        if old!=selected:
            raise ValueError('Changed street selection requires restoring original street slots')
        src=re.sub(r'^script = ExtResource\("road_bed"\)\ncuts = [^\n]+\nmetadata/road_probes = [^\n]+\n','',src,flags=re.M)
    depth=json.loads(re.search(r'^metadata/review = (.*)$',src,re.M)[1])['depth']
    cuts,tests,instances=[],[],[]
    refs='[ext_resource type="Script" path="res://src/diving/submerged_city_floor.gd" id="road_bed"]\n'
    for key in VARIANTS:
        refs+=f'[ext_resource type="PackedScene" path="res://scenes/underwater/submerged_city/{key}.tscn" id="p_{key}"]\n'
    if 'id="road_bed"' not in src:
        src=src.replace('[sub_resource type="PlaneMesh"',refs+'\n[sub_resource type="PlaneMesh"',1)
        src=re.sub(r'load_steps=(\d+)',lambda m:'load_steps='+str(int(m[1])+4),src,count=1)
    targets={f'street_{idx:03d}':'street_'+kind for kind,ids in CONFIG['districts'][zone].items() for idx in ids}
    targets.update({k+'_001':k for k in SITES if k.startswith(zone+'_')})
    for name,key in targets.items():
        pattern=rf'(\[node name="{name}" parent="[^"]+" instance=ExtResource\(")p_\w+("\)\]\ntransform = Transform3D\()([^)]+)\)'
        match=re.search(pattern,src)
        a=list(map(float,match[3].split(',')))
        east=a[2]==1
        x,z=(a[9],a[11]) if key in VARIANTS else (0,29 if key=='w1_avenue' else 0)
        def world(pt):
            u,h,v=pt
            return [round(x+(v if east else u),6),round(h-depth,6),round(z+(-u if east else v),6)]
        for site in SITES[key]:
            i,j,k,l=site.rect
            u,_,v=world((i,0,j))
            U,_,V=world((k,0,l))
            if site.y<1:
                cuts.append('Rect2('+_numbers((min(u,U),min(v,V),abs(u-U),abs(v-V)))+')')
            tests.append([name]+[world(pt) for pt in site.samples()])
        position=world(pivots[key])
        instances.append(dict(name=name,key=key,position=position,east=east))
        src=src[:match.start()]+match[1]+'p_'+key+match[2]+_numbers(a[:9]+position)+')'+src[match.end():]
    anchor='[node name="Floor" type="StaticBody3D" parent="."]'
    src=src.replace(anchor,anchor+'\nscript = ExtResource("road_bed")\ncuts = Array[Rect2](['+', '.join(cuts)+'])\nmetadata/road_probes = '+json.dumps(tests))
    p.write_text(src)
    return dict(zone=zone,instances=instances,cuts=cuts,probes=tests)


def run():
    assert (ROOT/'godot/.sea-generation-candidate').is_file()
    city.HERE=HERE
    bpy.ops.wm.read_factory_settings(use_empty=True)
    (HERE/'components').mkdir(exist_ok=True)
    opt=HERE/'export'/'v004'
    opt.mkdir(exist_ok=True,parents=True)
    kits=[produce(i) for i in range(3)]
    mats=[city.enamel(*s) for s in [('Matte',.83,0),('Metal',.39,.72),('Gloss',.16,.08),('Emission',.36,0)]]
    lods=[bpy.context.scene]+[bpy.data.scenes.new('LOD%d'%i) for i in (1,2)]
    lods[0].name='Roads'
    records=[]
    pivots={}
    for key,m in kits[0].items():
        pivot=Vector([.5*(min(x)+max(x)) if i<2 else min(x) for i,x in enumerate(zip(*m.verts))])
        pivots[key]=city.UP.transposed()@pivot
        m.record.update(origin='bottom_center',lod_range=[42,94],pivot=list(pivots[key]),category='deck')
        sizes=[]
        for i,kit in enumerate(kits):
            part=kit[key]
            part.verts=[tuple(Vector(p)-pivot) for p in part.verts]
            col=city.export(part,mats)
            lods[i].collection.children.link(col)
            sizes.append(part.record['triangles'])
        print('ROAD',key,sizes,flush=True)
        assert CONFIG['triangle_budget_per_component']>=sizes[0]>sizes[1]>sizes[2]>0
        m.record['lod_triangles']=sizes
        records.append(m.record)
    city.dump('component_plan.json',dict(version='v004',components=records))
    city.dump('component_instances.json',{z:compose(z,pivots) for z in CONFIG['districts']})
    bpy.data.libraries.write(str(HERE/'road_falls.blend'),{lods[0]},compress=True,path_remap='RELATIVE_ALL')
    bpy.data.libraries.write(str(opt/'road_falls_lod.blend'),set(lods[1:]),compress=True,path_remap='RELATIVE_ALL')


if __name__=='__main__':
    run()

