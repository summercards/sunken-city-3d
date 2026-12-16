"""Compare exported local AABBs, UV streams and triangle budgets with measured source geometry."""
import struct, json
from pathlib import Path
src=Path(__file__).parent
bounds=json.loads((src/'bounds.json').read_text())
lots=json.loads((src/'lots.json').read_text())
old=new=0
for token,m in bounds.items():
    with open('godot/assets/models/tideward/'+token+'.glb','rb') as f:
        f.seek(12)
        data=json.loads(f.read(struct.unpack('<II',f.read(8))[0]))
    part,=data['meshes'][0]['primitives']
    a=data['accessors']
    p=a[part['attributes']['POSITION']]
    assert a[part['attributes']['TEXCOORD_0']]['count']==p['count']
    assert 'COLOR_0' in part['attributes']
    assert max(abs(x-y) for x,y in zip(m['lo']+m['hi'],p['min']+p['max']))<.001,token
    count=a[part['indices']]['count']//3
    assert count==lots[token]['tri'], token
    old+=m['count']*m['original_tris']
    new+=m['count']*count
print(len(bounds),sum(d['count'] for d in bounds.values()),old,new,round(100*(1-new/old),2))
