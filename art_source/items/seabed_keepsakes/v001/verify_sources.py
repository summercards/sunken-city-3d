import bpy, hashlib, json, struct
from pathlib import Path
from mathutils import Matrix

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
PLAN = json.loads((HERE/'component_plan.json').read_text())
OUT = ROOT.parent/'sea-work/outputs/keepsakes_v001'
PALETTE = ROOT/PLAN['palette']
ROLES = {'SEA_Matte','SEA_Metal','SEA_Gloss'}


def inspect(coll):
    assert coll.instance_offset.length == 0 and coll['front_axis'] == '+Y'
    lo = [float('inf')]*3; hi=[-v for v in lo]
    areas = {}; polygons=triangles=0
    for ob in sorted(coll.objects, key=lambda o:o.name):
        assert ob.type == 'MESH' and len(ob.users_collection)==1 and ob.matrix_world == Matrix.Identity(4), ob.name
        assert not ob.modifiers and len(ob.data.materials)==1, ob.name
        role=ob.data.materials[0]; assert role.name in ROLES, role.name
        uv_node=next(n for n in role.node_tree.nodes if n.type=='UVMAP'); tex=next(n for n in role.node_tree.nodes if n.type=='TEX_IMAGE')
        assert uv_node.uv_map=='PaletteUV' and tex.inputs['Vector'].links[0].from_node==uv_node
        assert tex.interpolation=='Closest' and tex.image.packed_file is None and tex.image.filepath.startswith('//')
        assert Path(bpy.path.abspath(tex.image.filepath)).resolve()==PALETTE and tex.image.size[:]==(512,512)
        mesh=ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
        assert len(mesh.uv_layers)==1 and mesh.uv_layers.active.name=='PaletteUV' and mesh.uv_layers.active.active_render
        uv=mesh.uv_layers.active.data
        mesh.calc_loop_triangles(); triangles+=len(mesh.loop_triangles); polygons+=len(mesh.polygons)
        assert len(mesh.polygons)>0
        for p in mesh.polygons:
            assert p.area>1e-12, (ob.name, p.index)
            pts=[uv[i].uv for i in p.loop_indices]
            tiles={(int(u.x*8),int(u.y*8)) for u in pts}; assert len(tiles)==1
            assert all(.125 <= (v*8)%1 <= .875 for u in pts for v in u)
            assert abs(sum(a.x*b.y-b.x*a.y for a,b in zip(pts,pts[1:]+pts[:1])))>1e-8
            areas[role.name]=areas.get(role.name,0)+p.area
        for v in mesh.vertices:
            for i in range(3): lo[i]=min(lo[i],v.co[i]); hi[i]=max(hi[i],v.co[i])
    assert abs(lo[2])<1e-6 and abs(lo[0]+hi[0])<1e-6 and abs(lo[1]+hi[1])<1e-6
    f=hashlib.sha256()
    for ob in sorted(coll.objects,key=lambda o:o.name):
        for v in ob.data.vertices: f.update(struct.pack('<3f',*v.co))
        for p in ob.data.polygons: f.update(struct.pack('<I',len(p.vertices))); f.update(struct.pack('<'+'I'*len(p.vertices),*p.vertices))
    return {'parts':len(coll.objects),'polygons':polygons,'triangles':triangles,'blender_bounds':[lo,hi],
            'godot_bounds':[[lo[0],lo[2],-hi[1]],[hi[0],hi[2],-lo[1]]],
            'roles':sorted(areas),'geometry_sha256':f.hexdigest()}


def glb(item, src):
    b=(ROOT/'godot/assets/models/items/keepsakes/v001'/f'{item}.glb').read_bytes()
    assert b[:4]==b'glTF' and struct.unpack_from('<I',b,8)[0]==len(b)
    length=struct.unpack_from('<I',b,12)[0]; g=json.loads(b[20:20+length]); binary=b[28+length:]
    assert not g.get('images') and not g.get('textures') and not g.get('animations') and not g.get('cameras') and not g.get('extensionsRequired')
    def bounds(a):
        accessor=g['accessors'][a]; return accessor['min'],accessor['max']
    def values(a):
        accessor=g['accessors'][a]; view=g['bufferViews'][accessor['bufferView']]
        offset=view.get('byteOffset',0)+accessor.get('byteOffset',0)
        fmt={5123:'H',5125:'I',5126:'2f'}[accessor['componentType']]; s=struct.Struct('<'+fmt)
        return [s.unpack_from(binary,offset+i*view.get('byteStride',s.size)) for i in range(accessor['count'])]
    t=0; pmins=[]; pmaxs=[]; roles=set()
    for node in g['nodes']:
        assert 'mesh' in node and not any(k in node for k in ('translation','rotation','scale','matrix'))
        for p in g['meshes'][node['mesh']]['primitives']:
            assert {'POSITION','NORMAL','TEXCOORD_0'} <= p['attributes'].keys() and p.get('mode',4)==4
            roles.add(g['materials'][p['material']]['name'])
            lo,hi=bounds(p['attributes']['POSITION']);pmins.append(lo);pmaxs.append(hi)
            uv=values(p['attributes']['TEXCOORD_0']); idx=values(p['indices']); assert len(idx)%3==0;t+=len(idx)//3
            for i in range(0,len(idx),3):
                pts=[uv[j[0]] for j in idx[i:i+3]]; cells={(int(u*8),int(v*8)) for u,v in pts}; assert len(cells)==1
                assert all(.125 <= (x*8)%1 <= .875 for pt in pts for x in pt)
                a,b,c=pts; assert abs((b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]))>1e-8
    assert t==src['triangles'] and roles==set(src['roles']), (item,t,src['triangles'],roles)
    got=[[min(a) for a in zip(*pmins)],[max(a) for a in zip(*pmaxs)]]
    assert all(abs(a-b)<1e-6 for av,bv in zip(got,src['godot_bounds']) for a,b in zip(av,bv)), (item,got,src['godot_bounds'])
    return t


keys=[a['key'] for a in PLAN['components']]
def maker_id(key): return 'SEA-ITEM-KEEPSAKE-'+key.replace('_','-').upper()

bpy.ops.wm.open_mainfile(filepath=str(HERE/'seabed_keepsakes.blend'))
master=bpy.data.scenes['01_Asset_Masters']; display=bpy.data.scenes['02_Display_Contact_Sheet']
bpy.context.window.scene=master
assert len(master.collection.children)==len(keys)
masters={key:inspect(master.collection.children[maker_id(key)]) for key in keys}
instances=display.collection.children['20_Display_Instances'].objects
assert len(instances)==len(keys) and {o.name for o in instances}==set(keys)
assert all(o.instance_collection.name==maker_id(o.name) for o in instances)
bpy.context.window.scene=display
scene_t=scene_p=0
for inst in bpy.context.evaluated_depsgraph_get().object_instances:
    if inst.is_instance and inst.parent.original.name in keys and inst.object.type=='MESH':
        mesh=inst.object.data;mesh.calc_loop_triangles();scene_t+=len(mesh.loop_triangles);scene_p+=len(mesh.polygons)
assert scene_t==sum(row['triangles'] for row in masters.values()) and scene_p==sum(row['polygons'] for row in masters.values())
for key,row in masters.items():
    bpy.ops.wm.open_mainfile(filepath=str(HERE/(key+'.blend')))
    assert len(bpy.data.scenes)==1 and len(bpy.context.scene.collection.children)==1
    independent=inspect(bpy.context.scene.collection.children[maker_id(key)])
    assert independent==row,(key,independent,row)
    assert glb(key,row)<=PLAN['triangle_budget_per_item'], key
    print('[source-ok]',key,row['polygons'],row['triangles'],flush=True)
report={'status':'passed','master_reopened':1,'independent_reopened':len(keys),'glb_validated':len(keys),
        'display_instance_count':len(keys),'display_instance_polygons':scene_p,'display_instance_triangles':scene_t,'items':masters}
(OUT/'source_validation.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
print('[source-ok]',len(keys),scene_p,scene_t,flush=True)
