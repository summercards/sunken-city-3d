"""Read-only city audit. blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P art_source/scenes/submerged_city/v002/audit.py"""
from pathlib import Path
from tempfile import TemporaryDirectory
import contextlib
import io
import os
import runpy
import sys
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
CITY = Path('art_source/scenes/submerged_city/v002')
OUT = Path(os.environ.get('SEA_WORK_ROOT', ROOT/'sea-work')).resolve()/'city-levels-v2/blender'
VALIDATE = ROOT/'.agents/skills/sea-blender-scene-standard/scripts/validate_sea_scene.py'
SUFFIXES = ('', '_lod1', '_lod2')
PLAN = json.loads((ROOT/CITY/'component_plan.json').read_text())
LAYOUT = json.loads((ROOT/CITY/'component_instances.json').read_text())
RECORDS = {m['key']:m for m in PLAN['components']}
PALETTE = Path(PLAN['palette'])
MODELS = ROOT/'godot/assets/models/submerged_city'
OPTIMIZED = CITY/'export/v002/submerged_city_optimized_v002.blend'
FILES = [CITY/'submerged_city.blend']+[CITY/'components'/(k+'.blend') for k in RECORDS]+[OPTIMIZED]
UP = Matrix(((1,0,0),(0,0,-1),(0,1,0)))
errors = []
checks = 0
mesh_ids = {}
margins = []
uv_areas = []
tex_count = 0
standard = {}
zones = {}
components = {}
exports = {}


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
    for mat in bpy.data.materials:
        if mat.users:
            material(mat, img, name)


def material(mat, img, name):
    name += '/'+mat.name
    if not expect(mat.name in PLAN['material_roles'] and mat.node_tree is not None, name+' role'):
        return
    active = next((n for n in mat.node_tree.nodes if n.type=='OUTPUT_MATERIAL' and n.is_active_output), None)
    if not expect(active and active.inputs['Surface'].is_linked, name+' shader output'):
        return
    surface = active.inputs['Surface'].links[0].from_node
    if not expect(surface.type=='BSDF_PRINCIPLED' and surface.inputs['Base Color'].is_linked,
                  name+' principled surface'):
        return
    roughness = surface.inputs['Roughness'].default_value
    metallic = surface.inputs['Metallic'].default_value
    rough, metal = {
        'SEA_Matte': ((.72, .9), (0., 0.)), 'SEA_Metal': ((.28, .45), (.6, .85)),
        'SEA_Gloss': ((.12, .22), (.05, .2)), 'SEA_Emission': ((.3, .45), (0., 0.))
    }[mat.name]
    expect(rough[0]-1e-6 <= roughness <= rough[1]+1e-6 and metal[0]-1e-6 <= metallic <= metal[1]+1e-6,
           name+' roughness / metalness')
    tex = surface.inputs['Base Color'].links[0].from_node
    if mat.name=='SEA_Gloss':
        expect(.5 <= surface.inputs['Coat Weight'].default_value <= .7, name+' gloss coat')
    if mat.name=='SEA_Emission':
        expect(1. <= surface.inputs['Emission Strength'].default_value <= 2.
               and surface.inputs['Emission Color'].links[0].from_node==tex, name+' emissive input')
    if not expect(tex.type=='TEX_IMAGE' and tex.image == img and tex.interpolation=='Closest',
                  name+' palette texture node'):
        return
    uv = tex.inputs['Vector'].links[0].from_node if tex.inputs['Vector'].is_linked else None
    expect(uv and uv.type=='UVMAP' and uv.uv_map=='PaletteUV', name+' shader UV input')


def validate_standard(keys, optimized=False):
    # Check both the validator exit status and its actual inventory: an empty
    # asset set can otherwise satisfy every universal predicate in the tool.
    standalone = len(keys)==1
    tag = next(iter(keys)) if standalone else 'optimized' if optimized else 'master'
    old = sys.argv
    output = io.StringIO()
    try:
        sys.argv = ['blender', '--', '--scene', bpy.context.scene.name if standalone or optimized else 'W1',
                    '--shared-palette', str(ROOT/PALETTE)]
        if not standalone:
            sys.argv += ['--json', str(OUT/('standard-lods.json' if optimized else 'standard.json'))]
        with contextlib.redirect_stdout(output):
            try:
                runpy.run_path(str(VALIDATE))['main']()
            except SystemExit as result:
                expect(result.code==0, tag+' standard exit '+str(result.code))
    finally:
        sys.argv = old
    report = json.loads(output.getvalue())
    ids = {RECORDS[k]['asset_id'] for k in keys}
    if optimized:
        ids = {asset+suffix for asset in ids for suffix in SUFFIXES[1:]}
    expect(set(report['asset_collections'])==ids, tag+' standard collection coverage')
    expect(report['master_mesh_count']==len(bpy.data.meshes)>=len(ids), tag+' standard mesh coverage')
    failed = [k for k,v in report['checks'].items() if not v]
    expect(report['passed'] and not failed, tag+' standard '+str(failed))
    expect(report['polygon_count']==report['valid_island_polygon_count']>0, tag+' standard UV coverage')
    standard[tag] = dict(passed=report['passed'], components=len(report['asset_collections']),
                         meshes=report['master_mesh_count'], polygons=report['polygon_count'])


def fetch(data, key, width, dtype):
    array = np.empty(len(data)*width,dtype=dtype)
    data.foreach_get(key,array)
    return array.reshape((-1,width))


def component(key, independent):
    rec = RECORDS[key]
    c = bpy.data.collections.get(rec['asset_id'])
    if not expect(c and c.objects.get(key) and c.instance_offset.length < 1e-7, key+' component collection'):
        return
    ob = c.objects[key]
    expect(ob.get('asset_id')==rec['asset_id'] and ob.get('display_name')==rec['name']
           and ob.get('front_axis')=='-Y', key+' asset identity')
    points = []
    triangles = polygons = 0
    for part in c.all_objects:
        if not expect(part.type=='MESH', part.name+' non-mesh in asset collection'):
            continue
        validate_mesh(part, independent)
        points.append(fetch(part.data.vertices, 'co', 3, np.float32))
        triangles += len(part.data.loop_triangles)
        polygons += len(part.data.polygons)
    expect(triangles==rec['lods'][0]['triangles']>0, key+' triangle count')
    expect(polygons==rec['lods'][0]['polygons']>0, key+' polygon count')
    coords = np.concatenate(points)
    bounds = np.array([coords.min(axis=0), coords.max(axis=0)])
    # Plan bounds are prior to corner rounding. Bevel can only reduce extents.
    nominal = np.array(rec['bounds_blender_m'])
    inset = (bounds-nominal)*np.array([[1],[-1]])
    expect(np.isfinite(coords).all() and inset.min()>-.0002 and inset.max()<.047,
           key+' unexpected bounds '+str(bounds.tolist()))
    expect(max(abs(nominal[:,0].sum()), abs(nominal[:,1].sum()), abs(nominal[0,2]))<.0002,
           key+' origin is not bottom center')
    expect(set(c.all_objects.keys()) <= {key, key+'_emission'}, key+' unexpected extra mesh')
    component_data = dict(triangles=triangles, polygons=polygons, parts=sorted(c.all_objects.keys()))
    if independent:
        expect(component_data == components.get(key), key+' package differs from master')
    else:
        components[key] = component_data


def validate_mesh(ob, independent):
    key = ob.name
    me = ob.data
    expect(not ob.modifiers and np.allclose(ob.matrix_world, np.eye(4), atol=1e-6), key+' base transform')
    roles = [m.name for m in me.materials]
    indices = fetch(me.polygons, 'material_index', 1, np.int32)
    expect(roles and set(roles)<=set(PLAN['material_roles'])
           and set(indices.ravel())==set(range(len(roles))), key+' material assignment')
    me.calc_loop_triangles()
    coords = fetch(me.vertices, 'co', 3, np.float32)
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
    fingerprint = hashlib.sha256(b''.join(a.tobytes() for a in (coords,tri,loops,uv,indices))
                                 + json.dumps(roles).encode()).digest()
    if independent:
        expect(mesh_ids.get(key)==fingerprint,key+' standalone mesh differs from master')
    else:
        mesh_ids[key]=fingerprint


def accessor(doc, blob, index):
    spec = doc['accessors'][index]
    view = doc['bufferViews'][spec['bufferView']]
    dtype = np.dtype({5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[spec['componentType']])
    width = {'SCALAR':1,'VEC2':2,'VEC3':3}[spec['type']]
    return np.ndarray((spec['count'],width), dtype=dtype, buffer=blob,
                      offset=view.get('byteOffset',0)+spec.get('byteOffset',0),
                      strides=(view.get('byteStride',width*dtype.itemsize),dtype.itemsize))


def check_glb(name, level):
    path = MODELS/(name+'.glb')
    raw = path.read_bytes()
    expect(struct.unpack_from('<4sII',raw)==(b'glTF',2,len(raw)), name+' GLB header')
    n = struct.unpack_from('<I',raw,12)[0]
    doc = json.loads(raw[20:20+n])
    blob = memoryview(raw)[28+n:]
    expect(not doc.get('images') and not doc.get('textures') and
           all('uri' not in buf for buf in doc['buffers']), name+' embedded or external data')
    total = 0
    for mesh in doc['meshes']:
        for prim in mesh['primitives']:
            attrs = prim['attributes']
            expect(prim.get('mode',4)==4 and 'TEXCOORD_0' in attrs, name+' missing UV or non-triangle')
            tri = accessor(doc, blob, prim['indices']).reshape((-1,3))
            coords = accessor(doc, blob, attrs['POSITION'])
            uv = accessor(doc, blob, attrs['TEXCOORD_0'])
            expect(len(coords)==len(uv)>0 and np.isfinite(coords).all(), name+' position/UV lengths')
            points = coords[tri].astype(np.float64)
            sides = points[:,1:]-points[:,:1]
            faces = np.linalg.norm(np.cross(sides[:,0],sides[:,1]),axis=1)
            expect((faces>1e-11).all(), name+' zero-area GLB triangles')
            delta = (uv[tri[:,1:]]-uv[tri[:,:1]]).astype(np.float64)
            area = np.abs(delta[:,0,0]*delta[:,1,1]-delta[:,0,1]*delta[:,1,0])
            expect((area>2e-12).all(), name+' collapsed GLB UV')
            expect(np.isfinite(uv).all() and uv.min()>0 and uv.max()<1 and
                   (32-np.abs(uv*512%64-32)).min()>=8, name+' GLB UV margin')
            cells = np.floor(uv[tri]*8)
            expect((cells==cells[:,:1]).all(), name+' GLB UV triangle crosses palette cells')
            total += len(tri)
    expect(total==level['triangles']>=level['polygons']>0, name+' GLB triangle inventory')
    flags = (MODELS/(name+'.glb.import')).read_text()
    for line in ['meshes/generate_lods=false', 'meshes/create_shadow_meshes=false',
                 'meshes/force_disable_compression=true', 'animation/import=false']:
        expect(line in flags.splitlines(), name+' import flag '+line)
    return total


def exported(key):
    rec = RECORDS[key]
    prefab = (ROOT/'godot/scenes/underwater/submerged_city'/(key+'.tscn')).read_text()
    expect(rec['asset_id'] in prefab, key+' prefab identity')
    expect(len(rec['lods'])==3, key+' LOD count')
    counts = []
    for suffix, level in zip(SUFFIXES,rec['lods']):
        expect('/'+key+suffix+'.glb"' in prefab, key+suffix+' missing prefab GLB')
        counts.append(check_glb(key+suffix,level))
    expect(rec['triangle_budget']>=counts[0]>counts[1]>counts[2]>0, key+' LOD progression '+str(counts))
    exports[key] = counts
    a,b = rec['lod_range']
    expect(0<a<b and f'metadata/lod_range = Vector2({a}, {b})' in prefab and all(
        f'metadata/lod{i} = ExtResource("lod{i}")' in prefab for i in (1,2)), key+' prefab LOD metadata')
    segment = 'data = PackedVector3Array('
    size = prefab.split(segment,1)[1].split(')',1)[0].count(',')+1 if segment in prefab else 0
    expect(size == rec['collision_triangles']*9,key+' collision triangle count')


def master():
    masters = set(bpy.data.scenes.keys())-{z.upper() for z in LAYOUT}
    if expect(len(masters)==1, 'one component scene'):
        source = bpy.data.scenes[next(iter(masters))]
        source_meshes = {o.data.name for o in source.objects if o.type=='MESH'}
        expect(source_meshes==set(bpy.data.meshes.keys()), 'component scene inventory')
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
                          and ob.instance_collection==bpy.data.collections[RECORDS[key]['asset_id']],name+' reference'):
                continue
            pose = (UP @ Euler(tuple(map(math.radians,rot)),'XYZ').to_matrix() @ UP.transposed()).to_4x4()
            pose.translation = UP @ Vector(loc)
            error = float(np.abs(np.array(pose)-np.array(ob.matrix_world)).max())
            largest = max(largest,error)
            expect(error<2e-5,name+' placement error '+str(error))
        levels = [sum(RECORDS[k]['lods'][i]['triangles'] for k,_,_ in data['instances']) for i in range(3)]
        triangles = polygons = 0
        for item in bpy.context.evaluated_depsgraph_get().object_instances:
            if item.object.type=='MESH':
                me = item.object.data
                triangles += len(me.loop_triangles)
                polygons += len(me.polygons)
        expect(triangles==levels[0], zone+' evaluated triangles')
        expect(polygons==sum(RECORDS[k]['lods'][0]['polygons'] for k,_,_ in data['instances']),
               zone+' evaluated polygons')
        zones[zone] = dict(instances=count, max_transform_error=largest, polygons=polygons, triangles=levels)
        print(f'AUDIT {zone} {count} instances max transform delta {largest:.8g}',flush=True)


def inspect_optimized():
    expect(set(bpy.data.scenes.keys())=={'LOD1','LOD2'}, 'LOD library scenes')
    validate_standard(RECORDS, optimized=True)
    for n in (1,2):
        scene = bpy.data.scenes['LOD'+str(n)]
        bpy.context.window.scene = scene
        bpy.context.view_layer.update()
        for key, rec in RECORDS.items():
            name = key+SUFFIXES[n]
            coll = bpy.data.collections[rec['asset_id']+SUFFIXES[n]]
            tris = polys = 0
            for obj in coll.all_objects:
                expect(scene.objects.get(obj.name)==obj, name+' not linked in LOD scene')
                validate_mesh(obj, False)
                tris += len(obj.data.loop_triangles)
                polys += len(obj.data.polygons)
            level = rec['lods'][n]
            expect(tris==level['triangles'] and polys==level['polygons'],name+' optimized counts')


def inspect(root, file, relocated):
    if not expect(bpy.ops.wm.open_mainfile(filepath=str(root/file),load_ui=False,use_scripts=False)=={'FINISHED'},
                  'open '+file.name):
        return
    texture(file, root/PALETTE)
    if file==OPTIMIZED:
        if not relocated:
            inspect_optimized()
        return
    standalone = file.parent.name == 'components'
    names = {file.stem} if standalone else set(RECORDS)
    collections = [bpy.data.collections[RECORDS[k]['asset_id']] for k in names]
    parts = [o for c in collections for o in c.all_objects if o.type=='MESH']
    expect(len(parts)==len(bpy.data.meshes) and {o.data.name for o in parts}==set(bpy.data.meshes.keys()),
           file.name+' mesh inventory')
    if standalone:
        expect(len(bpy.data.scenes)==1 and set(bpy.context.scene.objects)==set(parts),
               file.name+' standalone scene')
    if relocated:
        return
    if not standalone:
        master()
    validate_standard(names)
    for key in sorted(names):
        component(key,standalone)
        if standalone:
            exported(key)


def audit():
    OUT.mkdir(parents=True, exist_ok=True)
    expect(set(LAYOUT)=={'w1','s1','e1','n1'},'zone inventory')
    expect(len(RECORDS)==len(PLAN['components'])==63 and len({i['asset_id'] for i in RECORDS.values()})==len(RECORDS),
           'unique asset names')
    expect({f.stem for f in (ROOT/CITY/'components').glob('*.blend')}==set(RECORDS),'package inventory')
    expect({f.stem for f in MODELS.glob('*.glb')}=={k+s for k in RECORDS for s in SUFFIXES},'GLB inventory')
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
    expect(len(components)==len(exports)==63 and len(standard)==65 and len(zones)==4, 'coverage')
    expect(tex_count==130, 'all package palette decodes')
    levels = [sum(level) for level in zip(*exports.values())]
    report = dict(passed=not errors, checks=checks, errors=errors, blender=bpy.app.version_string,
                  master_sha256=hashlib.sha256((ROOT/FILES[0]).read_bytes()).hexdigest(),
                  standard=standard, zones=zones, components=components, lod_triangles=exports,
                  total_lod_triangles=levels, palette_decodes=tex_count,
                  min_uv_area=min(uv_areas, default=None), min_margin_px=min(margins, default=None))
    (OUT/'audit.json').write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n')
    print('AUDIT models',len(components),'meshes',len(mesh_ids),'triangles',levels,
          'collision triangles',sum(r['collision_triangles'] for r in RECORDS.values()),
          'min UV area',min(uv_areas,default=None),'min UV margin px',min(margins,default=None))
    print('AUDIT palette decodes',tex_count,'/',2*len(FILES))
    print(f'AUDIT {checks} checks, {len(errors)} failures',flush=True)
    if errors:
        raise RuntimeError(f'{len(errors)} audit errors')


audit()
