"""Submerged blocks v005. Run in a generation candidate with the v002 source tree."""
from pathlib import Path
import sys, json, math
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/'v002'))
import build as kit
kit.HERE = HERE
# Local strike vector, structural and glazing targets. The clock loses the
# back of its lift shaft. Keep the lab bridge joint and the gallery glyphs.
STRIKE = {
    'flats':(-1, .98, .74, 21, 47), 'condo':(1,.54,-.75,25,52),
    'office':(-.74,.71,-1,19,39), 'block':(1,1.48,.41,23,56),
    'shop':(-1,1.56,.68,18,43),
    'w1_gallery':(1,1.62,.56,19,42), 'w1_slip':(-1,.34,.93,24,57),
    'w1_bays':(1,1.08,.49,25,50),
    's1_clock':(-1,.12,-.79,18,42), 's1_station':(-.43,1,-.71,20,43),
    's1_corner':(.69,.98,1,23,47), 's1_library':(-1,1.21,.76,19,41),
    's1_books':(1,1.55,.74,22,44),
    'e1_lab':(-1,1.36,.91,20,49), 'e1_parking':(-.65,1.15,1,18,52),
    'n1_terminal':(-1,1.99,.91,23,54), 'n1_hangar':(1,1.32,.59,21,51)
}
GLASS = (19,23)

def survey(model, step=.15):
    """Sample first hits in five orthographic projections, once per dominant face.
    Returns centres in Godot coordinates and a projected area estimate in m²."""
    verts=[(x,h,-y) for x,y,h in model.verts]
    tree=BVHTree.FromPolygons(verts,model.faces)
    lo,hi=map(lambda f: Vector([f(t) for t in zip(*verts)]),(min,max))
    hits=[[],[]]
    for axis,side in [(0,1),(0,-1),(2,1),(2,-1),(1,1)]:
        i,j=(axis+1)%3,(axis+2)%3
        ray=Vector((0,0,0))
        ray[axis]=-side
        p=lo.copy()
        p[axis]=(hi if side>0 else lo)[axis]+side
        for a in range(math.ceil((hi[i]-lo[i])/step)):
            p[i]=lo[i]+(a+.5)*step
            for b in range(math.ceil((hi[j]-lo[j])/step)):
                p[j]=lo[j]+(b+.5)*step
                pos,n,k,_=tree.ray_cast(p,ray)
                if k is None or max(range(3),key=lambda t:abs(n[t]))!=axis:
                    continue
                glass=model.glazing[k]
                if glass or model.solid[k]:
                    hits[glass].append(pos)
    return hits

def clip(vertices, faces, normal, limit):
    """Intersect one convex member and close its sawn end."""
    distances=[normal.dot(p)-limit for p in vertices]
    if max(distances)<.002:
        return vertices,faces,False
    if min(distances)>-.012:
        return [],[],False
    out,polys,lookup,edge=[],[],{},set()
    def take(key,p):
        if key not in lookup:
            lookup[key]=len(out)
            out.append(p)
        return lookup[key]
    for f in faces:
        poly=[]
        for a,b in zip(f,f[1:]+f[:1]):
            da,db=distances[a],distances[b]
            if da<=0:
                poly.append(take(a,vertices[a]))
            if (da<0<db) or (db<0<da):
                k=take((min(a,b),max(a,b)),vertices[a].lerp(vertices[b],da/(da-db)))
                poly.append(k)
                edge.add(k)
            elif da==0:
                edge.add(poly[-1])
        if len(poly)>=3:
            polys.append(tuple(poly))
    assert len(edge)>=3
    centre=sum((out[i] for i in edge),Vector())/len(edge)
    u=normal.orthogonal().normalized()
    v=normal.cross(u)
    polys.append(tuple(sorted(edge,key=lambda i:math.atan2((out[i]-centre).dot(v),(out[i]-centre).dot(u)))))
    return out,polys,True

# Coral ledges use the existing Garden tier construction. Anchor by ray
# against intact horizontal slabs only. No additional scene nodes or colliders.
def ledges(m):
    if m.level==2:
        return
    verts=[(x,h,-y) for x,y,h in m.verts]
    tree=BVHTree.FromPolygons(verts,m.faces)
    cells=[]
    for f,solid,c in zip(m.faces,m.solid,m.colors):
        if not solid or c not in (1,60,62,58) or len(f)<3:
            continue
        points=[Vector(verts[i]) for i in f]
        if max(p.y for p in points)-min(p.y for p in points)>.01:
            continue
        for a,b in zip(points,points[1:]+points[:1]):
            if a.y<3.4 or (b-a).length<5:
                continue
            mid=a.lerp(b,.32 if int(a.y)%2 else .71)
            direction=Vector((mid.x,0,mid.z))
            if direction.length<3:
                continue
            pos=mid-direction.normalized()*.16
            hit,n,idx,_=tree.ray_cast(pos+Vector((0,1.25,0)),(0,-1,0),1.29)
            if hit is None or abs(hit.y-mid.y)>.025 or abs(n.y)<.99:
                continue
            if tree.ray_cast(hit+Vector((0,.07,0)),direction.normalized(),1.1)[0] is not None:
                continue
            cells.append((hit,(b-a).normalized()))
    used=[]
    # Choose the seaward half first. Each support gets one species.

    for p,t in sorted(cells,key=lambda row: -row[0].z+.4*row[0].y):
        if any((p-q).length<6.8 for q in used):
            continue
        used.append(p)
        outward=Vector((t.z,0,-t.x))
        if outward.dot(p)<0:
            outward.negate()
        if len(used)%2:
            for j in range(5 if not m.level else 3):
                loc=p+t*(.33*j-.5)+outward*(.55 if j%2 else .2)
                r=(1.27,.94,1.04,.77,.44)[j]
                m.cyl((loc.x,p.y+.075+.20*j,loc.z),r,.26,
                      ('red','orange','red','sand','pink')[j],(0,j*24,7),n=8,solid=False)
        else:
            # Broad flat blades grow up from the lip. Fold in the current.
            fronds(m,p,t,outward)
        if len(used)>=(3 if '_' not in m.key else 10):
            break

def fronds(m,p,t,outward):
    for j in range(6 if not m.level else 3):
        h=(1.8,3.3,2.2,1.2,2.6,1.5)[j]
        root=p+outward*.02+t*((j%3-1)*.6+j*.08)
        # Connected rhombic sections, with the same rooted silhouette at mid LOD.
        pts=[]
        faces=[(3,2,1,0)]
        for u,width,bend in [(0,.13,0),(.43,.27,.23),(.81,.18,.13),(1,.015,.51)]:
            point=root+Vector((0,u*h-.05,0))+outward*bend+t*((j%3-1)*.53*u)
            k=len(pts)
            pts.extend([point-t*width,point-outward*.05,point+t*width,point+outward*.05])
            if k:
                for a in range(k,k+4):
                    b=k+(a+1)%4
                    faces.append((a-4,b-4,b,a))
        faces.append(tuple(range(k,k+4)))
        m.mesh(pts,faces,('algae','green','mint')[j%3],False)

def prune(m):
    # Track contact between independent construction solids. Drop severed
    # islands rather than leave unanchored signs or mullions in the water.
    trees=[]
    boxes=[]
    parent=[]
    def root(i):
        while parent[i]!=i:
            parent[i]=parent[parent[i]]
            i=parent[i]
        return i
    for i,(a,b) in enumerate(m.members):
        parent.append(i)
        faces=m.faces[a:b]
        pts=[m.verts[j] for f in faces for j in f]
        lo=[min(t) for t in zip(*pts)]
        hi=[max(t) for t in zip(*pts)]
        boxes.append((lo,hi))
        start=min(map(min,faces))
        tree=BVHTree.FromPolygons(m.verts[start:max(map(max,faces))+1],
            [tuple(j-start for j in f) for f in faces],epsilon=.028)
        trees.append(tree)
        for j in range(i):
            x,y=boxes[j]
            if root(i)==root(j) or any(hi[k]<x[k]-.06 or lo[k]>y[k]+.06 for k in range(3)):
                continue
            if tree.overlap(trees[j]):
                parent[root(i)]=root(j)
    floor=min(a[2] for a,b in boxes)
    grounded={root(i) for i,(a,b) in enumerate(boxes) if a[2]<floor+.14}
    # Interior solids enclosed by larger walls may have no surface crossing.
    # Only trim loose secondary members, never remove a load-bearing floor.
    retain=[root(i) in grounded or (m.solid[a] and
            max(y-x for x,y in zip(*boxes[i]))>5) for i,(a,b) in enumerate(m.members)]
    remove=set()
    for good,(a,b) in zip(retain,m.members):
        if not good:
            remove.update(range(a,b))
    if remove:
        used=sorted({idx for i,f in enumerate(m.faces) if i not in remove for idx in f})
        remap={v:i for i,v in enumerate(used)}
        m.verts=[m.verts[i] for i in used]
        m.faces=[tuple(remap[v] for v in f) for i,f in enumerate(m.faces) if i not in remove]
        m.colors=[c for i,c in enumerate(m.colors) if i not in remove]
        m.solid=[c for i,c in enumerate(m.solid) if i not in remove]
        m.rounding=[(remap[v],r) for v,r in m.rounding if v in remap]
    print("TRIM",m.key,m.level,retain.count(False),len(retain))

def missing_arc(p):
    x,y,z=p
    if z>1 or not 6.76<math.hypot(x,z+12)<13.1:
        return False
    angle=(math.atan2(x,z+12)*20/math.pi)%40
    return any(a<angle<b and abs(y-(.5+.1*(turn+angle))-.4)<1.15
               for turn,a,b in [(40,5,22),(80,7,34)])

def parking(target,points,colour,solid):
    # Split the continuous sweep on existing radial seams. Columns end
    # underneath, and the four occupied parking decks retain all car bays.
    frames=[points[i:i+4] for i in range(0,len(points),4)]
    run=[]
    for a,b in zip(frames,frames[1:]+[None]):
        if b and not missing_arc((a[0]+b[0])*.5):
            if not run:
                run.extend(a)
            run.extend(b)
        elif run:
            end=len(run)-4
            faces=[(3,2,1,0),tuple(range(end,end+4))]
            for offset in range(0,end,4):
                for k in range(4):
                    i,j=offset+k,offset+(k+1)%4
                    faces.extend([(i,j,j+4),(i,j+4,i+4)])
            target.mesh(run,faces,colour,solid)
            run=[]

def failed_ramp(m):
    # One intact length of the upper deck has tipped down about 13 degrees.
    # The interior edge pulls away from the surviving pier line.
    frames=[]
    for i in range(87,98):
        angle=math.pi*i/20
        x,z=math.sin(angle),math.cos(angle)
        r=10+min(.8,(i-87)*.18)
        frames.append((x*r,9.2-.34*(i-87),z*r-12,x,z))
    kit.e1._strip(m,frames,6,.47,'slate')
    kit.e1._strip(m,frames[:-2],.18,.05,'yellow',lift=.038,solid=False)
    kit.e1._strip(m,frames[:7],.39,.92,'ice',2.84,.90)
    kit.e1._strip(m,frames[:4],.39,.92,'ice',-2.84,.90)

def damage(m,normal,cut,pane):
    target=kit.Model(m.key,m.label)
    target.level=m.level
    # Each construction call adds one independent solid, with contiguous vertices.
    rounded=dict(m.rounding)
    for start,end in m.members:
        low=min(m.faces[start])
        high=max(max(f) for f in m.faces[start:end])
        points=[Vector((x,h,-y)) for x,y,h in m.verts[low:high+1]]
        faces=[tuple(i-low for i in f) for f in m.faces[start:end]]
        colour=m.colors[start]
        solid=m.solid[start]
        glass=m.glazing[start]
        if m.key=='e1_parking':
            if len(points)>80:
                parking(target,points,next(k for k,v in kit.COLORS.items() if v==colour),solid)
                continue
            center=sum(points,Vector())/len(points)
            if center.z<0 and missing_arc(center) and not solid:
                continue
        # Set the fracture back on alternate structural courses and take a
        # deeper bite out of the cladding. Keep the base and circulation clear.
        center=sum(points,Vector())/len(points)
        relief=0 if m.key=='e1_parking' else (.82*math.sin(1.34*center.y)+(.15 if solid else -.45))
        pts,polys,sliced=clip(points,faces,normal,(pane if glass else cut)+relief)
        if pts:
            if not sliced and low in rounded and (m.level==0 and rounded[low]>.31 or rounded[low]>1.4):
                target.rounding.append((len(target.verts),rounded[low]))
            target.mesh(pts,polys,next(k for k,v in kit.COLORS.items() if v==colour),solid)
            if sliced:
                target.colors[-1]=57 if glass else 2
        if glass and solid and max(normal.dot(p) for p in points)>pane:
            # Set back the room lining behind the missing window bays.
            bounds=[(min(d),max(d)) for d in zip(*points)]
            if min(b-a for a,b in bounds)<.65:
                continue
            for p in points:
                for axis in (0,1,2):
                    a,b=bounds[axis]
                    p[axis]=(a+b)*.5+(p[axis]-(a+b)*.5)*max(.62,1-(.06 if axis==1 else 2.24)/(b-a))
            pts,polys,_=clip(points,faces,normal,cut-.36)
            if pts:
                target.mesh(pts,polys,'asphalt',True)
    if m.key=='e1_parking':
        failed_ramp(target)
    prune(target)
    ledges(target)
    return target

def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    (HERE/'components').mkdir(exist_ok=True)
    plans=json.loads((HERE.parent/'v002/production_plan.json').read_text())
    mesh=kit.Model.mesh
    def record(self,*args,**kw):
        start=len(self.faces)
        mesh(self,*args,**kw)
        material=args[2] if len(args)>2 else kw['color']
        self.__dict__.setdefault('glazing',[]).extend([material in ('glass','glass_dark')]*(len(self.faces)-start))
        if len(self.faces)>start:
            self.__dict__.setdefault('members',[]).append((start,len(self.faces)))
    kit.Model.mesh=record
    kits=[]
    for kit.LEVEL in range(3):
        kit.MODELS.clear()
        kit.define()
        kits.append(kit.MODELS.copy())
    mats=[kit.enamel(*args) for args in [('Matte',.83,0),('Metal',.39,.72),('Gloss',.16,.08),('Emission',.36,0)]]
    rows=[]
    packs=set()
    for rec in plans['components']:
        key=rec['key']
        if key not in STRIKE:
            continue
        original=kits[0][key]
        pivot=Vector([.5*(min(x)+max(x)) if i<2 else min(x) for i,x in enumerate(zip(*original.verts))])
        x,y,z,loss,windows=STRIKE[key]
        normal=Vector((x,y,z)).normalized()
        wall,glass=survey(original)
        def threshold(samples,percent):
            return sorted(normal.dot(p) for p in samples)[int(len(samples)*(1-percent*.01))]-.00013
        cut=threshold(wall,loss)
        pane=min(cut,threshold(glass,windows))
        if key=='e1_parking':
            normal=Vector((0,1,0))
            cut=99.
            pane=threshold(glass,windows)
        print('STRIKE',key,cut,pane,len(wall),len(glass),flush=True)
        counts=[]
        for level,models in enumerate(kits):
            kit.LEVEL=level
            model=damage(models[key],normal,cut,pane)
            if not level:
                # Validate the actual retained surfaces independently of the cut definition.
                tree=BVHTree.FromPolygons([(x,h,-y) for x,y,h in model.verts],model.faces)
                def loss_on(samples,is_pane):
                    gone=0
                    for p in samples:
                        _,_,idx,_=tree.find_nearest(p,.008)
                        if idx is None or (is_pane and model.colors[idx] not in GLASS):
                            gone+=1
                    return [round(len(samples)*.0225,2), round(gone*.0225,2),round(100*gone/len(samples),2)]
                rec['surface_estimate_m2']=[loss_on(wall,False),loss_on(glass,True)]
                print('RATES',key,rec['surface_estimate_m2'])
            model.verts=[tuple(Vector(p)-pivot) for p in model.verts]
            if not level:
                model.record=rec
            col=kit.export(model,mats)
            if level:
                packs.add(col)
            counts.append(model.record['triangles'])
        rec.update(lod_triangles=counts,normal=list(normal),cut=cut,pane=pane,original_pivot=list(pivot))
        print('DONE',key,counts,rec['triangle_budget'],flush=True)
        rows.append(rec)
    kit.dump('component_plan.json',dict(version='v005',components=rows))
    bpy.data.libraries.write(str(HERE/'buildings_lod.blend'),packs,compress=True,path_remap='RELATIVE_ALL',fake_user=True)

if __name__=='__main__':
    main()
