from pathlib import Path
import json,hashlib
from collections import Counter
from importlib.util import spec_from_file_location,module_from_spec
R=Path(__file__).resolve().parents[3]; D=R/'art_source/scenes/ocean_market_courtyard/v001'; A=R/'assets/registry'
def load(p):return json.loads(p.read_text())
def dump(p,data):p.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def rel(p):return p.relative_to(R).as_posix()
sp=spec_from_file_location('sea_water_layer',R/'tools/apply_water_layer.py'); mod=module_from_spec(sp); sp.loader.exec_module(mod)
routes=load(A/'ledger_index.json')['domains']; route=routes['scenes']; bp=R/route['ledger']; book=load(bp); qa=load(D/'source_verification.json'); manifest=load(D/'asset_manifest.json'); cat=load(D/'component_catalog.json'); assert qa['passed'] and qa['source_sha256']==manifest['source_sha256'] and qa['packages_reopened']==len(cat['components'])
old=book[route['asset_key']]; old_by={a['asset_id']:a for a in old}; new=[]
for row in cat['components']+[dict(component_id=manifest['asset_id'],name='海上珊瑚集市与住宅',component_blend=manifest['source'],source_sha256=manifest['source_sha256'],category='scene_assembly',building_class='above_water',geometry_fingerprint=None,collision='runtime_facility_projection_pending')]:
 p=R/row['component_blend']; assert sha(p)==row['source_sha256']; ap=p.parent/'asset_manifest.json'; aid=row['component_id']; am=load(ap); assert am['asset_id']==aid
 am['asset_ledger']=route['ledger']+'#'+aid; layer,role=mod.classify(aid); am.update(water_layer=layer,water_layer_role=role); dump(ap,am)
 layer,role=mod.classify(aid); assert mod.classify_building(aid)==row['building_class']
 a=dict(asset_id=aid,name=row['name'],domain='scenes',stage='source_verified_runtime_pending',source=rel(p),source_sha256=sha(p),manifest=rel(ap),version='v001',runtime_path=None,prefab=None,license=manifest['license'],geometry_fingerprint=row['geometry_fingerprint'],consumer_features=['SEA-ASSET'],category=row['category'],scope='scene_local',building_class=row['building_class'],water_layer=layer,water_layer_role=role,note='本批仅 Blender 原始组件及总装动画；无草、海面、室内灯饰；不接入 Godot。')
 if aid in old_by: assert old_by[aid]['source']==a['source'],aid
 new.append(a)
ids={a['asset_id'] for a in new}; book[route['asset_key']]=[a for a in old if a['asset_id'] not in ids]+new
srcp=A/'current_source_index.json'; idx=load(srcp); idx['sources']=[]
for domain,r in routes.items():
 entries=book[r['asset_key']] if domain=='scenes' else load(R/r['ledger'])[r['asset_key']]
 if domain!='scenes': assert not any(a['asset_id'] in ids for a in entries)
 idx['sources'].extend({k:a[k] for k in ('asset_id','source','source_sha256','manifest')} for a in entries)
assert len({r['asset_id'] for r in idx['sources']})==len(idx['sources'])
dump(bp,book); dump(srcp,idx)
for name,fn in route['building_views'].items():
 p=R/fn; v=load(p); v['asset_ids']=[a['asset_id'] for a in book[route['asset_key']] if a.get('building_class')==name]; dump(p,v)
print('REGISTERED',len(new),dict(Counter(x['building_class'] for x in new)))
