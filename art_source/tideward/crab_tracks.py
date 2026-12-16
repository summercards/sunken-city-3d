"""Bake crab walk strips in the centre of low-slope sand cells."""
import struct,json,math
from pathlib import Path
base=Path("godot/assets/baked")
raw=(base/'seabed_sand.bin').read_bytes()
mask=(base/'seabed_sand_mask.bin').read_bytes()
cells=struct.unpack_from('i',mask,8)[0]
pts={}
for row in json.loads((base/'seabed_sand.json').read_text())['chunks']:
 for i in range(row['vertex_count']):
  x,y,z=struct.unpack_from('fff',raw,row['offset']+i*12)
  if max(abs(x),abs(z))<118 and struct.unpack_from('f',mask,12+4*((int(z)+cells//2)*cells+int(x)+cells//2))[0]>2.0 and y>-19: pts[x,z]=y
tracks=[]
for x,z in sorted(pts,key=lambda a:math.hypot(a[0]-60,a[1]-29)):
 if any(math.hypot(x-p[0],z-p[2])<17 for p in tracks): continue
 ys=[pts.get((x+i,z+j),99.) for i in (-2,0,2) for j in (-2,0,2)]
 if max(ys)-min(ys)>.205:continue
 tracks.append([x,round(pts[x,z],4),z,round((ys[7]-ys[1])*.25,5),round((ys[5]-ys[3])*.25,5)])
 if len(tracks)>=36: break
print(len(tracks),tracks[:5])
(base/'shore_crabs.json').write_text(json.dumps(tracks,indent=1)+'\n')
