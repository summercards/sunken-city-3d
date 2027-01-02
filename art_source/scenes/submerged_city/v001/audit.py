"""Read-only city audit. blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_source/scenes/submerged_city/v001/audit.py"""
from pathlib import Path
from tempfile import TemporaryDirectory
import hashlib
import json
import math
import shutil
import struct

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Euler, Vector

ROOT = Path(__file__).resolve().parents[4]
CITY = Path('art_source/scenes/submerged_city/v001')
PLAN = json.loads((ROOT/CITY/'component_plan.json').read_text())
LAYOUT = json.loads((ROOT/CITY/'component_instances.json').read_text())
RECORDS = {m['key']:m for m in PLAN['components']}
PALETTE = Path(PLAN['palette'])
MODELS = ROOT/'godot/assets/models/submerged_city'
FILES = [CITY/'submerged_city.blend']+[CITY/'components'/(k+'.blend') for k in RECORDS]
UP = Matrix(((1,0,0),(0,0,-1),(0,1,0)))
errors = []
checks = 0
mesh_ids = {}
margins = []
uv_areas = []
tex_count = 0


def expect(ok, message):
    global checks
    checks += 1
    if not ok:
        errors.append(message)
        if len(errors) <= 35:
            print('FAIL', message, flush=True)
    return ok


def texture(file, expected):
    global tex_count
    name = file.name
    images = [img for img in bpy.data.images if img.source == 'FILE']
    if not expect(len(images)==1, name+' single file image'):
        return
    img = images[0]
    path = Path(bpy.path.abspath(img.filepath,library=img.library)).resolve()
    expect(img.filepath.startswith('//') and not img.packed_file, name+' relative external image')
    if not expect(path == expected.resolve() and path.is_file(), name+' palette path '+str(path)):
        return
    # Force Blender's texture decoder, so a stub datablock cannot pass.
    img.reload()
    size = tuple(img.size)
    if expect(size==(512,512) and img.has_data and len(img.pixels)==512*512*4,
              name+' unreadable palette '+str(size)):
        tex_count += 1
    mat = bpy.data.materials.get('SEA_Matte')
    if not expect(mat is not None and mat.node_tree is not None,name+' material nodes'):
        return
    active = next((n for n in mat.node_tree.nodes if n.type=='OUTPUT_MATERIAL' and n.is_active_output),None)
    if not expect(active and active.inputs['Surface'].is_linked,name+' shader output'):
        return
    surface = active.inputs['Surface'].links[0].from_node
    if not expect(surface.type=='BSDF_PRINCIPLED' and surface.inputs['Base Color'].is_linked,
                  name+' principled surface'):
        return
    tex = surface.inputs['Base Color'].links[0].from_node
    expect(tex.type=='TEX_IMAGE' and tex.image == img and tex.interpolation=='Closest',
           name+' palette texture node')


def fetch(data, key, width, dtype):
    array = np.empty(len(data)*width,dtype=dtype)
    data.foreach_get(key,array)
    return array.reshape((-1,width))


def component(key, independent):
    rec = RECORDS[key]
    c = bpy.data.collections.get(key)
    if not expect(c and len(c.objects)==1 and c.instance_offset.length < 1e-7,key+' component collection'):
        return
    ob = c.objects[0]
    if not expect(ob.type=='MESH' and ob.name==key and ob.data.name==key,key+' single mesh'):
        return
    me = ob.data
    expect(ob.get('asset_id')==rec['asset_id'] and ob.get('display_name')==rec['name']
           and ob.get('front_axis')=='-Y',key+' asset identity')
    expect(not ob.modifiers and np.allclose(ob.matrix_world, np.eye(4), atol=1e-6), key+' base transform')
    expect(len(me.materials)==1 and me.materials[0].name in PLAN['material_roles']
           and not fetch(me.polygons,'material_index',1,np.int32).any(),key+' material assignment')
    me.calc_loop_triangles()
    expect(len(me.loop_triangles)==rec['triangles']>0,key+' triangle count')
    coords = fetch(me.vertices, 'co', 3, np.float32)
    bounds = np.array([coords.min(axis=0), coords.max(axis=0)])
    # Plan bounds are prior to corner rounding. Bevel can only reduce extents.
    nominal = np.array(rec['bounds_blender_m'])
    inset = (bounds-nominal)*np.array([[1],[-1]])
    expect(np.isfinite(coords).all() and inset.min()>-.0002 and inset.max()<.047,
           key+' unexpected bounds '+str(bounds.tolist()))
    bm = bmesh.new()
    bm.from_mesh(me)
    expect(all(e.is_manifold and e.is_contiguous for e in bm.edges),key+' open edge or winding')
    bm.free()
    tri = fetch(me.loop_triangles,'vertices',3,np.int32)
    xyz = coords[tri].astype(np.float64)
    area = np.linalg.norm(np.cross(xyz[:,1]-xyz[:,0],xyz[:,2]-xyz[:,0]),axis=1)
    expect((area > 1e-11).all(),key+' zero-area faces '+str((area<=1e-11).sum()))
    uv = me.uv_layers.active
    if not expect(len(me.uv_layers)==1 and uv and uv.name=='PaletteUV' and uv.active_render,key+' UV layer'):
        return
    uv = fetch(uv.data,'uv',2,np.float32)
    texels = uv*512
    cells = np.floor(texels/64)
    margin = (32-np.abs(texels%64-32)).min()
    margins.append(float(margin))
    expect(np.isfinite(uv).all() and uv.min()>0 and uv.max()<1 and margin>=8,key+' UV inset '+str(margin))
    starts = fetch(me.polygons,'loop_start',1,np.int32).ravel()
    expect((np.maximum.reduceat(cells,starts,axis=0)==np.minimum.reduceat(cells,starts,axis=0)).all(),
           key+' UV polygon crosses palette cell')
    loops = fetch(me.loop_triangles,'loops',3,np.int32)
    uvt = uv[loops].astype(np.float64)
    a,b = uvt[:,1]-uvt[:,0],uvt[:,2]-uvt[:,0]
    areas = .5*np.abs(a[:,0]*b[:,1]-a[:,1]*b[:,0])
    uv_areas.append(float(areas.min()))
    expect((areas>1e-12).all(),key+' collapsed UV triangles '+str((areas<=1e-12).sum()))
    fingerprint = hashlib.sha256(b''.join(a.tobytes() for a in (coords,tri,loops,uv))).digest()
    if independent:
        expect(mesh_ids.get(key)==fingerprint,key+' standalone mesh differs from master')
    else:
        mesh_ids[key]=fingerprint


def exported(key):
    rec = RECORDS[key]
    raw = (MODELS/(key+'.glb')).read_bytes()
    n = struct.unpack_from('<I',raw,12)[0]
    doc = json.loads(raw[20:20+n])
    prim = doc['meshes'][0]['primitives'][0]
    expect(len(doc['meshes'])==1 and len(doc['meshes'][0]['primitives'])==1
           and doc['accessors'][prim['indices']]['count']==rec['triangles']*3
           and 'TEXCOORD_0' in prim['attributes'] and not doc.get('images'),key+' GLB mismatch')
    prefab = (ROOT/'godot/scenes/underwater/submerged_city'/(key+'.tscn')).read_text()
    expect(rec['asset_id'] in prefab and '/'+key+'.glb' in prefab,key+' prefab identity')
    segment = 'data = PackedVector3Array('
    size = prefab.split(segment,1)[1].split(')',1)[0].count(',')+1 if segment in prefab else 0
    expect(size == rec['collision_triangles']*9,key+' collision triangle count')


def master():
    expect(set(bpy.data.scenes.keys())=={z.upper() for z in LAYOUT},'four scenes')
    for zone, data in LAYOUT.items():
        scene = bpy.data.scenes[zone.upper()]
        # Blender evaluates only the active scene on library load. Without this
        # switch the other three scenes' matrix_world caches still read as I.
        bpy.context.window.scene = scene
        bpy.context.view_layer.update()
        count = len(data['instances'])
        expect(len(scene.objects)==count,zone+' instance count')
        expect(scene.unit_settings.system=='METRIC' and scene.unit_settings.scale_length==1,zone+' metres')
        expect(scene.get('water_level')==data['depth'] and json.loads(scene['route'])==data['route']
               and json.loads(scene['poi'])==data['pois'],zone+' route/POIs/datum')
        largest = 0.
        for index,(key,loc,rot) in enumerate(data['instances']):
            name = f'{zone}_{index:04d}_{key}'
            ob = scene.objects.get(name)
            if not expect(ob and ob.type=='EMPTY' and ob.instance_type=='COLLECTION'
                          and ob.instance_collection==bpy.data.collections[key],name+' reference'):
                continue
            pose = (UP @ Euler(tuple(map(math.radians,rot)),'XYZ').to_matrix() @ UP.transposed()).to_4x4()
            pose.translation = UP @ Vector(loc)
            error = float(np.abs(np.array(pose)-np.array(ob.matrix_world)).max())
            largest = max(largest,error)
            expect(error<2e-5,name+' placement error '+str(error))
        print(f'AUDIT {zone} {count} instances max transform delta {largest:.8g}',flush=True)


def inspect(root, file, relocated):
    if not expect(bpy.ops.wm.open_mainfile(filepath=str(root/file),load_ui=False,use_scripts=False)=={'FINISHED'},
                  'open '+file.name):
        return
    texture(file, root/PALETTE)
    standalone = file.parent.name == 'components'
    names = {file.stem} if standalone else set(RECORDS)
    expect(set(bpy.data.meshes.keys())==names,file.name+' mesh inventory')
    if standalone:
        expect(bpy.context.scene.name=='Asset_'+file.stem and len(bpy.context.scene.objects)==1,
               file.name+' standalone scene')
    if relocated:
        return
    if not standalone:
        master()
    for key in sorted(names):
        component(key,standalone)
        if standalone:
            exported(key)


def audit():
    expect(set(LAYOUT)=={'w1','s1','e1','n1'},'zone inventory')
    expect(len(RECORDS)==len(PLAN['components']) and len({i['asset_id'] for i in RECORDS.values()})==len(RECORDS),
           'unique asset names')
    for files in [(ROOT/CITY/'components').glob('*.blend'),MODELS.glob('*.glb')]:
        expect({f.stem for f in files}==set(RECORDS),'package file inventory')
    # Disposable external location, only the .blend files and referenced palette.
    # Opening twice prevents absolute references or cached data passing unnoticed.
    with TemporaryDirectory(prefix='sea-city-check-') as tmp:
        target = Path(tmp).resolve()
        for file in [PALETTE,*FILES]:
            (target/file).parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(ROOT/file,target/file)
        for base in (ROOT,target):
            for file in FILES:
                try:
                    inspect(base,file,base!=ROOT)
                except Exception as exc:
                    expect(False,f'{file.name} {type(exc).__name__}: {exc}')
    print('AUDIT models',len(mesh_ids),'triangles',sum(r['triangles'] for r in RECORDS.values()),
          'collision triangles',sum(r['collision_triangles'] for r in RECORDS.values()),
          'min UV area',min(uv_areas,default=None),'min UV margin px',min(margins,default=None))
    print('AUDIT palette decodes',tex_count,'/',2*len(FILES))
    print(f'AUDIT {checks} checks, {len(errors)} failures',flush=True)
    if errors:
        raise RuntimeError(f'{len(errors)} audit errors')


audit()
