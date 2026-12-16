"""Root low meadows on the sand triangles, preserving clear lanes between patches."""
from pathlib import Path
import json,math,random,struct,re
from collections import defaultdict
root=Path(__file__).resolve().parents[2]/'godot'
dest=root/'assets/baked'
raw=(dest/'seabed_sand.bin').read_bytes()
mask=(dest/'seabed_sand_mask.bin').read_bytes()
size=struct.unpack_from('<i',mask,8)[0]
r=random.Random(461)
sites=[]
keys=['MeadowGrass','MeadowFan','MeadowKelp','MeadowReef']
groups=defaultdict(list)
avoid=[]
for name in ['keepsake_layout','material_layout']:
    for line in re.findall(r'position = Vector3\((.*?)\)',(root/('scenes/underwater/sunroom_region/'+name+'.tscn')).read_text()):
        x,y,z=map(float,line.split(','))
        avoid.append((x,z))
for chunk in json.loads((dest/'seabed_sand.json').read_text())['chunks']:
    start=chunk['offset']
    count=chunk['vertex_count']
    vs=list(struct.iter_unpack('<fff',raw[start:start+count*12]))
    for tri in struct.iter_unpack('<fff',raw[start+40*count:start+chunk['bytes']]):
        corners=[vs[int(i)] for i in tri]
        if max(p[1] for p in corners)-min(p[1] for p in corners)>.13:continue
        x,y,z=[sum(v)/3 for v in zip(*corners)]
        if abs(x)>105 or abs(z)>105 or y>-14 or any(math.hypot(x-a,z-b)<3.1 for a,b in avoid):continue
        off=math.floor(x+size/2)+size*math.floor(z+size/2)
        dist=struct.unpack_from('<f',mask,12+4*off)[0]
        if dist<2.9:continue
        sites.append((x,y,z,corners))
r.shuffle(sites)
gardens=json.loads((dest/'tidepool.json').read_text())
centers=[p[:3] for name in ('SunFan','BellSponge') for p in gardens[name]]
for x,y,z,_ in sites:
    if min(math.dist([x,y,z],v) for v in centers)>10:
        centers.append((x,y,z))
count=0
for x,y,z,corners in sites:
    j,d=min(enumerate(math.dist(v,[x,y,z]) for v in centers),key=lambda pair:pair[1])
    if d>5.4 or d<.49 or r.random()>1.1-.17*d:continue
    count+=1
    family=(j%3)
    for i in range(1+(r.random()<.64)):
        t,u=r.random(),r.random()
        if t+u>1:t,u=1-t,1-u
        px,py,pz=[t*a+u*b+(1-t-u)*c for a,b,c in zip(*corners)]
        k=3 if i==0 and d<2.7 and r.random()<.36 else (0 if d>3.6 or r.random()<.43 else family)
        s=r.uniform(.63,1.32)*min(1.35,1.54-d*.13)
        groups[keys[k]].append([round(v,3) for v in [px,py-.026,pz,s,r.random()*math.tau]])
print('centers',len(centers),{k:len(v) for k,v in groups.items()})
(dest/'meadow.json').write_text(json.dumps(groups,separators=(',',':')).replace('],[','],\n[')+'\n')
