"""Validate mesh and prefab data and append only this package to its domain ledgers."""
from pathlib import Path
import hashlib,json,struct
root=Path('art_source/items/tide_capture/v001')
models=Path('godot/assets/models/items/tide_capture/v001')
scenes=Path('godot/scenes/components/items/tide_capture/v001')
index=json.loads(Path('assets/registry/ledger_index.json').read_text())['domains']
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def write_json(p,d):p.write_text(json.dumps(d,ensure_ascii=False,indent=2)+'\n')
for key,label,tip in [
 ('bubble_ring','珍珠泡泡环',(0,.435,-.042)),('tide_net','编织潮网',(0,.463,-.045)),
 ('echo_bell','回声铃',(0,.24,-.36)),('reef_pack','罗盘双瓶潜水背包',None)]:
    domain='items' if tip else 'characters'
    asset_id=('SEA-ITEM-' if tip else 'SEA-CHAR-')+key.upper().replace('_','-')+'-001'
    glb=models/(key+'.glb');blend=root/(key+'.blend')
    b=glb.read_bytes();g=json.loads(b[20:20+struct.unpack_from('<I',b,12)[0]])
    assert len(g['meshes'])==1 and len(g['materials'])==1 and not g.get('cameras') and not g.get('animations')
    prim,=g['meshes'][0]['primitives'];a=g['accessors'];attrs=prim['attributes']
    assert set(attrs)>={'POSITION','NORMAL','TEXCOORD_0','COLOR_0'}
    pos=a[attrs['POSITION']]
    scene=scenes/(key+'.tscn')
    text=f'''[gd_scene format=3]

[ext_resource type="PackedScene" path="res://{glb.relative_to('godot')}" id="1_model"]

[node name="{'ItemRoot' if tip else 'ReefPack'}" type="Node3D"]
metadata/asset_id = "{asset_id}"
metadata/version = "v001"

[node name="Visual" parent="." instance=ExtResource("1_model")]
'''
    if tip:
        text+=f'''
[node name="HoldAnchor" type="Marker3D" parent="."]
position = Vector3(0, 0.111, 0)

[node name="Tip" type="Marker3D" parent="."]
position = Vector3{tip}
'''
    scene.write_text(text)
    record=root/(key+'.manifest.json')
    entry=dict(asset_id=asset_id,name=label,asset_key=key,domain=domain,category='held' if tip else 'diving_equipment',
      stage='exported_pending_godot_validation',version='v001',source=str(blend),source_sha256=sha(blend),
      manifest=str(record),runtime_path=str(glb),runtime_sha256=sha(glb),prefab=str(scene),prefab_sha256=sha(scene),
      license='project_authored_original_geometry_and_vertex_colors',origin='bottom_center' if tip else 'tank_center',
      front_axis='-Z',collision_responsibility='pure_visual',consumer_features=['SEA-DIVE'])
    details=dict(entry,asset_ledger=index[domain]['ledger']+'#'+asset_id,units='m',scale=1,visual_aabb={'min':pos['min'],'max':pos['max']},
      triangles=a[prim['indices']]['count']//3,controller='godot/src/diving/capture_outfit.gd',
      scene='godot/scenes/underwater/sunroom_region.tscn',socket='ItemSocket' if tip else 'DivingEquipment',
      animated_by='arm.R.tip' if tip else 'BodyPivot',rollback='remove capture_outfit and restore home tank')
    if tip:details.update(hold_anchor=[0,.111,0],tip=tip)
    write_json(record,details)
    ledger=Path(index[domain]['ledger']);raw=ledger.read_text();document=json.loads(raw)
    if any(e['asset_id']==asset_id for e in document['assets']):continue
    n=2 if domain=='items' else 1
    # Preserve unrelated records exactly.
    last=raw.rindex(']');prefix=raw[:last].rstrip()
    src='\n'.join(' '*(n*2)+s for s in json.dumps(entry,ensure_ascii=False,indent=n).splitlines())
    result=prefix+',\n'+src+raw[len(prefix):]
    assert json.loads(result)['assets'][:-1]==document['assets']
    ledger.write_text(result)
