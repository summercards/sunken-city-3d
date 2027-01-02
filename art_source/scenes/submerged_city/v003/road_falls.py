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
sys.path.insert(0,str(V2))
import build as city
from assemble import _numbers

CONFIG = json.loads((HERE/'production_plan.json').read_text())
VARIANTS = {'street_fold':'沉折路板', 'street_shift':'错台断路', 'street_scour':'冲蚀槽谷'}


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
        # Physical probes: exposed bottom, large pitched slab, intact lip.
        if self.kind=='fold':
            a,b,pitch=(.23,.13),(-.37,-.51),.68-.40*(self.drop+.29)/.72
        elif self.kind=='shift':
            a,b,pitch=(-.22,.05),(.43,.36),.64-.5*(self.drop+.12)
        else:
            a,b,pitch=(.04,-.12),(-.3,.57),.19-.43*(self.drop+.16)/.71
        return [self.point(*a,-self.drop),self.point(*b,pitch),self.point(.94,-.97,0)]

    def carve(self,rect):
        x,z,X,Z=rect
        l,t,r,b=self.rect
        l,t,r,b=max(x,l),max(z,t),min(X,r),min(Z,b)
        if r<=l+.00001 or b<=t+.00001:
            return [rect]
        return [(i,j,k,h) for i,j,k,h in [(x,z,l,Z),(r,z,X,Z),(l,z,r,t),(l,b,r,Z)]
                if k-i>.025 and h-j>.025]

    def make(self,m):
        # Closed, single-colour solids. Shared seams are straight, cut surfaces
        # have a thick pale aggregate band, the dark wearing course sits on top.
        def block(poly,upper,lower,color,solid=True):
            n=len(poly)
            pts=[self.point(u,v,f(u,v) if callable(f) else f)
                 for f in (lower,upper) for u,v in poly]
            sides=[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
            m.mesh(pts,[tuple(reversed(range(n))),tuple(range(n,2*n))]+sides,color,solid)

        # Rectangular registration edge hidden by an asymmetric broken rim.
        frame=[(-1,-1),(-.26,-1),(.54,-1),(1,-1),(1,-.4),(1,.38),
               (1,1),(.34,1),(-.48,1),(-1,1),(-1,.24),(-1,-.46)]
        edge=[(-.74,-.68),(-.32,-.93),(.45,-.81),(.74,-.54),(.94,-.38),(.78,.34),
              (.62,.74),(.19,.93),(-.4,.8),(-.92,.64),(-.73,.16),(-.94,-.36)]
        if self.kind=='shift':
            edge[1:5]=[(-.3,-.71),(.38,-.91),(.85,-.83),(.77,-.36)]
            edge[9:11]=[(-.67,.58),(-.89,.12)]
        if self.kind=='scour':
            edge[2:6]=[(.15,-.78),(.68,-.54),(.86,-.29),(.93,.22)]
            edge[8:10]=[(-.43,.94),(-.69,.53)]
        d=self.drop
        block([(-1,-1),(1,-1),(1,1),(-1,1)],-d,-d-.36,'slate')
        for j,a in enumerate(edge):
            i=j-1
            poly=[frame[i],frame[j],a,edge[i]]
            block(poly,0,-.22,'asphalt')
            base=.67+.12*(j%3)
            if m.level<2:
                block(poly,-.22,-base,'concrete' if j%3 else 'steel')
            else:
                base=.22
            block(poly,-base,-d,'slate' if j%4 else 'steel')
            # Eroded fill slopes towards the bottom. Closed wedge in two
            # triangles, maintaining the same toe and shoulder at every LOD.
            foot=[(u*.71,v*.78) for u,v in (edge[i],a)]
            m.mesh([self.point(u,v,-base) for u,v in (edge[i],a)]
                   +[self.point(u,v,-d) for u,v in (edge[i],a,*foot)],
                   [(0,1,3,2),(2,3,5,4),(0,2,4),(1,5,3),(0,4,5),(0,5,1)],
                   'steel' if j in (0,2,7,8,11) else 'slate')

        def slab(poly,plane,thick,coat='asphalt',stripe=None):
            # The inclined portion carries its own old lane stripe and fascia.
            def offset(h):
                return lambda u,v: plane(u,v)+h
            if coat!='asphalt' and m.level==0:
                # Broad single bevel around the exposed upper rim. No grit.
                cu,cv=(sum(t)/len(poly) for t in zip(*poly))
                n=len(poly)
                outer=[self.point(u,v,plane(u,v)-.09) for u,v in poly]
                inner=[(cu+(u-cu)*.93,cv+(v-cv)*.96) for u,v in poly]
                top=[self.point(u,v,plane(u,v)) for u,v in inner]
                block(poly,offset(-.09),offset(-thick),coat)
                m.mesh(outer+top,[tuple(reversed(range(n))),tuple(range(n,2*n))]
                       +[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)],coat)
            elif m.level<2 and coat=='asphalt':
                block(poly,offset(-.16),offset(-thick),'concrete')
                block(poly,plane,offset(-.16),coat)
            else:
                block(poly,plane,offset(-thick),coat)
            if stripe and m.level==0:
                u,v,end,col=stripe
                r=.19/self.width
                block([(u-r,v),(u+r,v),(u+r,end),(u-r,end)],offset(.028),offset(-.01),col,False)

        # A few plates seat into the aggregate and the toe of the slope.
        # The high cantilever rests on a second, shorter block on the bank.
        if self.kind=='fold':
            slab([(-.77,-.91),(.02,-.86),(.09,-.37),(-.17,-.13),(-.61,-.19)],
                 lambda u,v:.68-(v+.91)*(d+.29)/.72,.83,stripe=(-.055,-.81,-.35,'yellow'))
            slab([(.38,.29),(.72,.18),(.89,.74),(.53,.87),(-.22,.92),(-.19,.52)],
                 lambda u,v:.61-(.9-v)*(d+.23)/.7,.96,stripe=(.01,.55,.86,'yellow'))
            block([(-.93,-.49),(-.69,-.43),(-.52,-.04),(-.77,.19),(-.98,.12)],
                  lambda u,v:.72-3.5*(u+.8)-.93*v,-1.6,'steel')
            slab([(-.96,-.19),(-.69,-.31),(-.49,.06),(-.26,.49),(-.5,.78),(-.87,.39)],
                 lambda u,v:1.68-3.5*(u+.8)-.93*v,1.02,'concrete')
            slab([(.56,-.64),(.72,-.71),(.97,-.11),(.84,.04),(.6,-.14)],
                 lambda u,v:.53+2.41*(u-.93)-1.12*v,1.23,'steel')
        elif self.kind=='shift':
            slab([(.07,.08),(.68,-.04),(.88,.78),(.26,.95),(.09,.66)],
                 lambda u,v:.64-(.79-v)*(d+.12)/.86,.94,stripe=(.28,.23,.76,'white'))
            slab([(-.93,-.45),(-.51,-.73),(.56,-.91),(.58,-.47),(-.43,-.19)],
                 lambda u,v:.44-(v+.77)*(d+.3)/.62-.76*u,.89,stripe=(-.08,-.71,-.36,'yellow'))
            block([(-.93,.21),(-.56,.28),(-.38,.65),(-.87,.8)],
                  lambda u,v:1.12-2.7*(u+.69)-.65*v,-1.34,'slate')
            slab([(-.97,.49),(-.81,.07),(-.52,.18),(.01,.81),(-.17,.91),(-.61,.82)],
                 lambda u,v:2.06-2.7*(u+.69)-.65*v,1.02,'concrete')
            slab([(.64,-.37),(.98,-.59),(.99,-.04),(.72,.05),(.36,-.12)],
                 lambda u,v:.54+2.53*(u-.9)-1.38*v,1.01,'steel')
        else:
            slab([(-.84,.42),(-.01,.27),(.41,.51),(.26,.94),(-.65,.96)],
                 lambda u,v:.19-(1-v)*(d+.16)/.71,.78,stripe=(-.14,.43,.9,'yellow'))
            slab([(-.59,-.87),(.45,-.81),(.22,-.44),(-.68,-.08)],
                 lambda u,v:.2-(v+.89)*(d+.35)/.81,.7,stripe=(0,-.78,-.48,'white'))
            slab([(.27,-.21),(.78,-.62),(.97,-.23),(.85,.48),(.61,.32)],
                 lambda u,v:.41+4.9*(u-.87)-v,.93,'concrete')
            slab([(-.92,-.36),(-.58,-.17),(-.37,.1),(-.77,.32)],
                 lambda u,v:.37-4.5*(u+.87)-.98*v,.85,'steel')

        # Secondary rubble collects on one shoulder. Long displaced pieces
        # extend onto intact asphalt. A skew deck rests on a shorter section.
        if self.kind=='shift':
            # Fallen edge of a viaduct. The narrow heel is embedded in the
            # pavement, the other end bears on a sheared plinth.
            high=3.5 if m.key=='s1_crossing' else 2.65
            plane=lambda u,v:.63+(1.3-v)*high+.45*(u+.67)
            seat=[(-.98,.48),(-.86,.32),(-.66,.4),(-.52,.72),(-.91,.79)]
            block(seat,lambda u,v:plane(u,v)-.78,-.56,'slate')
            girder=[(-.95,.24),(-.73,.19),(-.21,1.07),(-.24,1.3),(-.57,1.36),(-1.02,.52)]
            slab(girder,plane,.87,'steel')
            if m.level<2:
                paint=[(-.929,.39),(-.858,.37),(-.40,1.23),(-.472,1.25)]
                block(paint,lambda u,v:plane(u,v)+.04,lambda u,v:plane(u,v)-.07,'yellow',False)
            slab([(.18,-1.25),(.57,-1.38),(.85,-1.17),(.78,-.84),(.46,-.93)],
                 lambda u,v:.8+.78*(u-.6)+1.44*(v+1.17),1.16,'concrete')
            if m.key=='s1_crossing' and self.lateral:
                slab([(.36,-1.03),(.73,-1.11),(.93,-.73),(.71,-.48),(.51,-.54)],
                     lambda u,v:1.67-1.49*(v+.93)-u*.32,.94,'slate')
        elif self.kind=='fold':
            # A folded sidewalk and a curb carried off its line. The boulevard
            # and quay have different lengths of intact pavement at the lip.
            long=1.48 if m.key=='n1_quay' else 1.22
            slab([(-.7,.81),(-.55,.63),(-.24,.83),(.08,long-.08),(-.39,long)],
                 lambda u,v:.58+(long-v)*1.83+.49*u,1.09,'steel')
            slab([(-.89,.11),(-.68,.24),(-.25,.97),(-.33,1.13),(-.56,1),(-.97,.35)],
                 lambda u,v:1.18+(1.06-v)*1.91-.66*(u+.52),.84,'ice')
            if m.key in ('n1_quay','street_fold'):
                slab([(-.75,-1.33),(-.37,-1.48),(-.09,-1.31),(-.29,-.98),(-.8,-.96)],
                     lambda u,v:.83+u*.51-(v+1.21),1.06,'concrete')
                slab([(-.44,-1.26),(.4,-1.04),(.57,-.79),(.22,-.68),(-.58,-.99)],
                     lambda u,v:1.02-.96*u-.29*(v+1),.83,'steel')
        elif self.kind=='scour':
            # Keep the tunnel lane open overhead. Only a low pile of concrete
            # and one subsided shoulder mark this slower washout.
            slab([(-.61,-1.08),(-.14,-1.33),(.31,-1.14),(.14,-.95),(-.37,-.89)],
                 lambda u,v:.62+.63*u-1.37*(v+1.05),.91,'steel')
            slab([(.45,.36),(.86,.24),(.99,.55),(.93,.9),(.66,.95)],
                 lambda u,v:.87+1.36*(u-.86)-1.03*(v-.5),1.24,'slate')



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
        previous=json.loads((HERE/'component_instances.json').read_text())[zone]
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
    opt=HERE/'export'/'v003'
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
    city.dump('component_plan.json',dict(version='v003',components=records))
    city.dump('component_instances.json',{z:compose(z,pivots) for z in CONFIG['districts']})
    bpy.data.libraries.write(str(HERE/'road_falls.blend'),{lods[0]},compress=True,path_remap='RELATIVE_ALL')
    bpy.data.libraries.write(str(opt/'road_falls_lod.blend'),set(lods[1:]),compress=True,path_remap='RELATIVE_ALL')


if __name__=='__main__':
    run()

