"""Scatter clustered gardens on actual baked sand triangles, leaving all pickups clear."""
from pathlib import Path
import json
import struct
import random
import re
import math

GODOT = Path(__file__).resolve().parents[2]/'godot'
BAKED = GODOT/'assets/baked'
SITES = GODOT/'scenes/underwater/sunroom_region'
rng = random.Random(751)
mask = (BAKED/'seabed_sand_mask.bin').read_bytes()
size = struct.unpack_from('<i', mask, 8)[0]
raw = (BAKED/'seabed_sand.bin').read_bytes()
keep_out = []
for filename in ('material_layout', 'keepsake_layout', 'ecology'):
    text = (SITES/(filename+'.tscn')).read_text()
    for pos in re.findall(r'position = Vector3\(([^)]+)\)', text):
        x,y,z = map(float, pos.split(','))
        keep_out.append((x,z))

candidates = []
for chunk in json.loads((BAKED/'seabed_sand.json').read_text())['chunks']:
    start = chunk['offset']
    count = chunk['vertex_count']
    vertices = list(struct.iter_unpack('<fff',raw[start:start+count*12]))
    for tri in struct.iter_unpack('<fff',raw[start+40*count:start+chunk['bytes']]):
        corners = [vertices[int(i)] for i in tri]
        if max(p[1] for p in corners) - min(p[1] for p in corners) > .14:
            continue
        x,y,z = [sum(v)/3 for v in zip(*corners)]
        if max(abs(x),abs(z)) > 85 or y > -15 or math.hypot(x,z) < 13:
            continue
        index = math.floor(x+size/2)+size*math.floor(z+size/2)
        distance = struct.unpack_from('<f',mask,12+4*index)[0]
        if distance < 3.8 or any(math.hypot(px-x,pz-z) < 3.4 for px,pz in keep_out):
            continue
        candidates.append((x,y,z))

rng.shuffle(candidates)
out = {'SunFan':[], 'BellSponge':[], 'ShellBank':[], 'MoonDrifter':[]}


def add(name, p, scale, offset=0):
    x,y,z = p
    out[name].append([round(v,3) for v in (x,y+offset,z,scale,rng.random()*math.tau)])


anchors = []
for p in candidates:
    if len(anchors) >= 46:
        break
    x,y,z = p
    if any(math.dist(p,q) < 12 for q in anchors):
        continue
    anchors.append(p)
    neighbors = [v for v in candidates if 2.2 < math.dist(v,p) < 4.2 and abs(v[1]-y) < .16]
    kind = len(anchors)%2
    add(('SunFan','BellSponge')[kind],p,rng.uniform(.84,1.45),-.025)
    if neighbors:
        q = neighbors.pop()
        add('ShellBank',q,rng.uniform(.65,1.12))
        if len(anchors)%3 != 0:
            second = next((v for v in neighbors if math.dist(v,q) > 2.0),None)
            if second:
                add(('BellSponge','SunFan')[kind],second,rng.uniform(.64,1.08),-.025)
    if len(anchors)%5 == 0:
        for i in range(3):
            add('MoonDrifter',(x+i*1.17, y, z+(-1)**i*.75),rng.uniform(.63,1.27),rng.uniform(3.1,5.3))
assert len(anchors) == 46
print({k:len(v) for k,v in out.items()})
print('Jelly sightings',out['MoonDrifter'][::3])
(BAKED/'tidepool.json').write_text(json.dumps(out, separators=(', ', ': ')).replace('], [', '],\n    [')+'\n')
