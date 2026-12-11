import hashlib
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
# 历史初始化脚本会覆写整批包装，只允许在显式生成候选内试用。
sys.path.insert(0, str(ROOT / 'godot/tools'))
from authored_guard import require_candidate
require_candidate(ROOT / 'godot/tools/authored_guard.py')
OUTPUT = ROOT.parent/'sea-work/outputs/keepsakes_v001'
MODEL = ROOT/'godot/assets/models/items/keepsakes/v001'
WRAP = ROOT/'godot/scenes/components/items/keepsakes/v001'
REGISTRY = ROOT/'assets/registry'
LEDGER = REGISTRY/'ledgers/items.json'
PLAN = json.loads((HERE/'component_plan.json').read_text())
QA = json.loads((OUTPUT/'source_validation.json').read_text())


def relative(path): return path.relative_to(ROOT).as_posix()
def res(path): return 'res://'+path.relative_to(ROOT/'godot').as_posix()
def digest(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def asset_id(key): return 'SEA-ITEM-KEEPSAKE-'+key.upper().replace('_','-')
def vec(v): return 'Vector3('+', '.join(f'{x:.6f}' for x in v)+')'


def make_wrapper(item):
    key=item['key']; glb=MODEL/(key+'.glb'); wrapper=WRAP/(key+'.tscn')
    xmin,_ymin,zmin=QA['items'][key]['godot_bounds'][0]
    xmax,h,zmax=QA['items'][key]['godot_bounds'][1]
    w,d=xmax-xmin,zmax-zmin
    # 只拟合承重主体，提把、细尾、船帆等不单独增加模拟碰撞。
    center_x,center_z=0,0
    if item['collision']=='box':
        factors={'globe':(.85,.95,1),'piggy_bank':(.97,.88,.83),'radio':(.97,.79,.92),'tea_kettle':(.70,.61,.98),'mug':(.59,.98,.98),'toy_boat':(.95,.23,.91),'toy_duck':(.96,.84,.87),'camera':(.97,.91,.89),'alarm_clock':(.89,.82,.95),'seashell_frame':(.92,.98,.83),'watering_can':(.44,.82,.98)}
        w,h,d=[round(a*b,6) for a,b in zip((w,h,d),factors.get(key,(.99,.99,.99)))]; h=round(h,6)
        center_x,center_z={'tea_kettle':(-.048,0),'watering_can':(-.059,0),'camera':(0,.011),'piggy_bank':(0,-.005),'toy_duck':(0,.006),'seashell_frame':(0,-.005)}.get(key,(0,0))
        typ='BoxShape3D'; params='size = '+vec((w,h,d)); collision={'size_m':[w,h,d]}
    else:
        h=round(h*{'lantern':.84,'spool':.98}.get(key,.99),6)
        r=round(min(w,d)*.5*{'bottle':1.03,'spool':.98}.get(key,.99),6)
        if key=='spool': center_x=-.011
        if key=='compass': center_z=-.014
        typ='CylinderShape3D'; params=f'height = {h:.6f}\nradius = {r:.6f}'; collision={'height_m':h,'radius_m':r}
    hold=list(item['hold'])
    if key=='tea_kettle': hold[0]-=.052
    if key=='watering_can': hold[0]=-.229
    if key=='lantern': hold[1]=.343
    center=[center_x,h/2,center_z]
    wrapper.write_text(f'''[gd_scene load_steps=3 format=3]

[ext_resource type="PackedScene" path="{res(glb)}" id="1_visual"]

[sub_resource type="{typ}" id="Shape_item"]
{params}

[node name="ItemRoot" type="Node3D"]

[node name="Visual" parent="." instance=ExtResource("1_visual")]

[node name="HoldAnchor" type="Marker3D" parent="."]
position = {vec(hold)}

[node name="PhysicsCollision" type="CollisionShape3D" parent="."]
position = {vec(center)}
shape = SubResource("Shape_item")
''')
    sidecar=glb.with_suffix('.glb.import')
    if not sidecar.exists():
        source=res(glb); imported='res://.godot/imported/'+glb.name+'-'+hashlib.md5(source.encode()).hexdigest()+'.scn'
        sidecar.write_text(f'''[remap]

importer="scene"
importer_version=1
type="PackedScene"
path="{imported}"

[deps]

source_file="{source}"
dest_files=["{imported}"]

[params]

nodes/root_type="Node3D"
meshes/generate_lods=false
meshes/create_shadow_meshes=false
meshes/force_disable_compression=true
animation/import=false
import_script/path="{res(MODEL/'keepsake_palette_import.gd')}"
gltf/embedded_image_handling=0
''')
    return {'type':typ,'position_m':center,**collision},hold


def write_json(path, value):
    path.write_text(json.dumps(value,ensure_ascii=False,indent=2)+'\n')


def format_entries(values):
    raw=json.dumps(values,ensure_ascii=False,indent=2).splitlines()[1:-1]
    return '\n'.join('  '+line for line in raw)


def register(configs):
    rows=[]; inventory=[]
    keys=[a['key'] for a in PLAN['components']]
    destinations=[REGISTRY/'current_source_index.json',REGISTRY/'runtime_resource_inventory.json',LEDGER]
    assert not any(asset_id(key) in registry.read_text() for registry in destinations for key in keys), '此批次已登记，不覆盖已有记录'
    for item,(collision,hold) in zip(PLAN['components'],configs):
        key=item['key']; aid=asset_id(key)
        source=HERE/(key+'.blend'); glb=MODEL/(key+'.glb'); wrapper=WRAP/(key+'.tscn')
        manifest=HERE/(key+'.manifest.json'); data=QA['items'][key]
        row={'asset_id':aid,'name':item['name'],'asset_key':key,'domain':'items','category':'keepsake','category_label':'纪念品',
             'stage':'runtime_asset_verified','version':'v001','source':relative(source),'source_sha256':digest(source),'manifest':relative(manifest),
             'runtime_path':relative(glb),'runtime_sha256':digest(glb),'prefab':relative(wrapper),'prefab_sha256':digest(wrapper),
             'license':'project_authored_original_geometry_shared_project_palette','origin':'bottom_center','front_axis':'-Z',
             'collision_responsibility':'包装提供形状模板；运行服务将其转挂刚体',
             'consumer_features':['SEA-ASSET','SEA-KEEPSAKE'],'gameplay_integration':'main_and_dive_v001'}
        write_json(manifest,{**row,'asset_ledger':relative(LEDGER)+'#'+aid,'master':relative(HERE/'seabed_keepsakes.blend'),
                    'plan':relative(HERE/'component_plan.json'),'source_palette':PLAN['palette'],'runtime_palette':PLAN['runtime_palette'],
                    'godot_scene':res(wrapper),'hold_position_m':hold,'collision':collision,**data})
        rows.append(row)
        for path in (glb,glb.with_suffix('.glb.import'),wrapper):
            inventory.append({'path':relative(path),'asset_id':aid,'owner':'SEA-ASSET','status':'runtime_asset_verified','sha256':digest(path),'bytes':path.stat().st_size})
    path=MODEL/'keepsake_palette_import.gd'
    inventory.append({'path':relative(path),'owner':'SEA-ASSET','status':'runtime_asset_verified','sha256':digest(path),'bytes':path.stat().st_size})
    source_index, runtime_index, _=destinations
    old=source_index.read_text()
    # 源索引必须遵循分账本顺序；插入 items 块，不变更任何原记录。
    marker='    {\n      "asset_id": "SEA-VFX-WATER-CROSS-RIPPLE-001",'
    assert old.count(marker)==1
    source_rows=[{k:r[k] for k in ('asset_id','source','source_sha256','manifest')} for r in rows]
    new=old.replace(marker,format_entries(source_rows)+',\n'+marker)
    assert [r for r in json.loads(new)['sources'] if not r['asset_id'].startswith('SEA-ITEM-KEEPSAKE-')]==json.loads(old)['sources']
    source_index.write_text(new)
    old=runtime_index.read_text(); marker='\n  ]\n}'
    assert old.endswith(marker+'\n') and old.count(marker)==1
    new=old.replace(marker,',\n'+format_entries(inventory)+marker)
    assert json.loads(new)['resources'][:-len(inventory)]==json.loads(old)['resources']
    runtime_index.write_text(new)
    book=json.loads(LEDGER.read_text()); assert not book['assets']
    book['status']='partial';book['categories']={'keepsake':'纪念品'};book['assets']=rows
    write_json(LEDGER,book)


if __name__=='__main__':
    configs=[make_wrapper(item) for item in PLAN['components']]
    if '--register' in sys.argv: register(configs)
