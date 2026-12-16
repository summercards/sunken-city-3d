"""Freeze original component bounds before replacing the home-only layout."""
from pathlib import Path
import re, json, struct
root=Path('godot')
layout=(root/'scenes/underwater/sunroom_region/sunken_city_layout.tscn').read_text()
models=json.loads(Path(__file__).with_name('bounds.json').read_text())
for folder,key,id in re.findall(r'path="res://scenes/components/scenery/(sunken_city(?:_tall)?)/(\w+).tscn" id="(\w+)"',layout):
    f=open(root/'assets/models/scenery'/folder/key/(key+'.glb'),'rb')
    f.seek(12)
    j=json.loads(f.read(struct.unpack('<II',f.read(8))[0]))
    assert all(not any(k in n for k in ('matrix','scale','translation','rotation')) for n in j['nodes']),id
    acc=[j['accessors'][p['attributes']['POSITION']] for m in j['meshes'] for p in m['primitives']]
    lo=[min(a['min'][i] for a in acc) for i in range(3)]
    hi=[max(a['max'][i] for a in acc) for i in range(3)]
    tris=sum(j['accessors'][p['indices']]['count']//3 for m in j['meshes'] for p in m['primitives'])
    count=layout.count('instance=ExtResource("'+id+'")')
    print(id,key,*[round(b-a,2) for a,b in zip(lo,hi)],count,tris)
    models[id]=dict(key=key,lo=lo,hi=hi,count=count,original_tris=tris)
print(sum(m['count'] for m in models.values()),sum(m['count']*m['original_tris'] for m in models.values()))
Path(__file__).with_name('bounds.json').write_text(json.dumps(models,indent=2))
