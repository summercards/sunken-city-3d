"""Shelves on both sides of sand channels. Source elevations are barycentric sand samples."""
from pathlib import Path
import math,struct,random,re,json
root=Path(__file__).resolve().parents[2]/'godot'
dest=root/'assets/baked'
raw=(dest/'seabed_sand.bin').read_bytes()
rnd=random.Random(3145)
sites=[]
for chunk in json.loads((dest/'seabed_sand.json').read_text())['chunks']:
    off=chunk['offset'];n=chunk['vertex_count']
    vs=list(struct.iter_unpack('<fff',raw[off:off+12*n]))
    for tri in struct.iter_unpack('<fff',raw[off+40*n:off+chunk['bytes']]):
        a,b,c=[vs[int(i)] for i in tri]
        if max(a[1],b[1],c[1])-min(a[1],b[1],c[1])>.19:continue
        sites.append(tuple(sum(q)/3 for q in zip(a,b,c)))
avoid=[]
for name in ['keepsake_layout','material_layout']:
    for line in re.findall(r'position = Vector3\((.*?)\)',(root/('scenes/underwater/sunroom_region/'+name+'.tscn')).read_text()):
        x,y,z=map(float,line.split(','))
        avoid.append((x,z,3.2))
for x,_,z,*rest in json.loads((dest/'shore_crabs.json').read_text()):avoid.append((x,z,1.55))
names=['ShelfRose','BranchPeach','DeepShelf','SeaBloom']
out={n:[] for n in names}
def place(x,z,k,s,angle,manual=False):
    px,y,pz=min(sites,key=lambda v:(x-v[0])**2+(z-v[2])**2)
    if math.hypot(px-x,pz-z)>1.6 or y>-14:return
    if abs(px-9)<1.92 and abs(pz+44)<8:return
    if abs(px-60)<1.86 and abs(pz-30)<4.7:return
    rad=[1.1,.83,1.98,.53][k]*s
    if any(math.hypot(px-a,pz-b)<r+rad*.78 for a,b,r in avoid):return
    avoid.append((px,pz,rad*.63))
    out[names[k]].append([round(v,3) for v in [px,y-.11*s,pz,s,angle]])
# Oblique silhouettes frame the swimming lanes.
for x,z in [(9,-44),(60,30),(84,26),(14,-29),(-34,-58),(-82,12),(48,43),(18,-11)]:
    for u in [-1,1]:
        for i,(dx,dz,k,s) in enumerate([(5.6,-3,2,1.36),(3.4,-1.3,0,1.04),(2.5,1.3,1,.86),(1.96,-3,3,1.04),(4.3,3.1,0,1.23),(3.5,-7,1,1.2),(5.4,6.1,2,1.13)]):
            place(x+u*dx,z+dz+u*.56,k,s*(1+u*.11),-u*.82+rnd.uniform(-.26,.26))
for x,y,z,*_ in json.loads((dest/'tidepool.json').read_text())['SunFan']:
    u=rnd.choice([-1,1])
    for dx,dz,k in [(3.8,1,2),(1.72,2.36,0),(.7,1.4,3),(-1.6,1,1)]:
        place(x+u*dx,z+dz,k,rnd.uniform(.69,1.15),rnd.uniform(-1.9,1.9))
print({k:len(v) for k,v in out.items()})
(dest/'lagoon_reef.json').write_text(json.dumps(out,separators=(',',':')).replace('],[','],\n[')+'\n')
