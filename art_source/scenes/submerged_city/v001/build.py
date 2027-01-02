"""Rebuild the four submerged districts in Blender (factory startup, background).
XYZ layout data uses Godot coordinates. Each component lives once in its own
collection, with shared data for every occurrence in the four Blender scenes.
"""
import json
from math import pi, sin, cos, radians
from pathlib import Path
import sys
import struct

import bpy
import bmesh
from mathutils import Euler, Vector, Matrix

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
GLB = ROOT / 'godot/assets/models/submerged_city'
PREFAB = ROOT / 'godot/scenes/underwater/submerged_city'
PALETTE = 'art_source/shared/palettes/sea_cozy_8x8_512.png'
sys.path.insert(0, str(HERE))
import district, w1, s1, e1, n1

COLORS = dict(cream=1, ice=62, concrete=60, slate=58, glass=19, aqua=18,
              blue=20, deep=23, steel=59, yellow=50, orange=53, red=55,
              white=63, green=36, sand=2, pink=41, purple=46, mint=34,
              asphalt=57, black=56)
MODELS = {}
UP = Matrix(((1,0,0),(0,0,-1),(0,1,0)))


def dump(name, data):
    (HERE/name).write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')


def rotation(rot):
    return Euler(tuple(map(radians,rot)), 'XYZ').to_matrix()


class Model:
    def __init__(self,key,label):
        self.key = key
        self.label = label
        self.verts, self.faces, self.colors, self.solid, self.rounding = [], [], [], [], []
        self.record = dict(key=key, name=label, asset_id='SEA-SCENE-SUBCITY-'+key.upper().replace('_','-'))

    def mesh(self,verts,faces,color,solid=True):
        base = len(self.verts)
        self.verts.extend((x,-z,y) for x,y,z in verts)
        for face in faces:
            self.faces.append(tuple(base+i for i in face))
            self.colors.append(COLORS[color])
            self.solid.append(solid)

    def box(self,loc,size,color,rot=(0,0,0),solid=True):
        pivot, basis = Vector(loc), rotation(rot)
        assert min(size)>0, (self.key,size)
        corners = [pivot+basis @ Vector((x*size[0],y*size[1],z*size[2]))
                   for z in (-.5,.5) for y in (-.5,.5) for x in (-.5,.5)]
        if min(size) >= .13 and self.key not in ('street','garden'):
            self.rounding.append((len(self.verts), min(size)))
        self.mesh(corners,[(0,2,3,1),(4,5,7,6),(0,1,5,4),(3,2,6,7),
                           (1,3,7,5),(2,0,4,6)],color,solid)

    def _tube(self,loc,r,h,c,basis,n,solid):
        pivot=Vector(loc)
        assert h>0 and r>0
        points=[pivot+basis @ Vector((r*cos(i*2*pi/n),t*h,r*sin(i*2*pi/n)))
                for t in (-.5,.5) for i in range(n)]
        sides=[(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)]
        self.mesh(points,sides+[tuple(range(n)),tuple(reversed(range(n,2*n)))],c,solid)

    def cyl(self,loc,radius,height,color,rot=(0,0,0),n=16,solid=True):
        self._tube(loc,radius,height,color,rotation(rot),n,solid)

    def beam(self,a,b,radius,color,n=8,solid=True):
        a,b=Vector(a),Vector(b)
        self._tube((a+b)/2,radius,(b-a).length,color,(b-a).to_track_quat('Y','Z').to_matrix(),n,solid)


class City:
    def __init__(self,zone,depth):
        self.zone,self.depth=zone,depth
        self.instances=[]

    def model(self,key,label):
        assert key not in MODELS, key
        MODELS[key]=Model(key,label)
        return MODELS[key]

    def put(self,key,loc,rot=(0,0,0)):
        self.instances.append((key,loc,rot))


def define():
    cities = []
    for mod,depth in [(w1,69),(s1,54),(e1,64),(n1,59)]:
        city=City(mod.__name__,depth)
        if not cities:
            district.architecture(city)
            district.garden(city)
        mod.build(city)
        district.surround(city)
        for key,loc,rot in city.instances:
            assert key in MODELS, key
        cities.append(city)
        print('PLAN',city.zone,len(city.instances),city.pois,flush=True)
    return cities


def enamel():
    mat=bpy.data.materials.new('SEA_Matte')
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    surface=nodes.get('Principled BSDF')
    surface.inputs['Roughness'].default_value=.83
    tex=nodes.new('ShaderNodeTexImage')
    tex.image=bpy.data.images.load(str(ROOT/PALETTE))
    tex.interpolation='Closest'
    tex.location=(-520,400)
    mat.node_tree.links.new(tex.outputs['Color'],surface.inputs['Base Color'])
    return mat


def build_mesh(model,mat):
    key=model.key
    me=bpy.data.meshes.new(key)
    me.from_pydata(model.verts,[],model.faces)
    me.update()
    me.calc_loop_triangles()
    phys=[]
    for tri in me.loop_triangles:
        if model.solid[tri.polygon_index] and tri.area>1e-7:
            for i in reversed(tri.vertices):
                x,y,z=model.verts[i]
                phys.extend([x,z,-y])
    for p,c in zip(me.polygons,model.colors):
        p.material_index=c
    bm=bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    rounds=[([], .009, 1),([], .022, 2),([], .046, 3)]
    for start,size in model.rounding:
        rank=0 if size<.4 or key in ('condo','office','flats','block') else 1 if size<1.6 else 2
        rounds[rank][0].extend(bm.verts[i] for i in range(start,start+8))
    for verts,width,count in rounds:
        if not verts: continue
        edges={e for v in verts for e in v.link_edges}
        bmesh.ops.bevel(bm,geom=verts+list(edges),offset=width,segments=count,
                        profile=.5,affect='EDGES',clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    if any(not e.is_manifold for e in bm.edges):
        raise RuntimeError('Open component '+key)
    bm.to_mesh(me)
    bm.free()
    uv=me.uv_layers.new(name='PaletteUV')
    for p in me.polygons:
        color=p.material_index
        p.material_index=0
        u,v=((color%8+.5)/8,1-(color//8+.5)/8)
        for j,k in enumerate(p.loop_indices):
            a=j*2*pi/p.loop_total
            uv.data[k].uv=(u+.035*cos(a),v+.035*sin(a))
    me.materials.append(mat)
    me.update()
    me.calc_loop_triangles()
    model.record.update(triangles=len(me.loop_triangles),collision_triangles=len(phys)//9,
                         bounds_blender_m=[[round(f(v[i] for v in model.verts),4) for i in range(3)] for f in (min,max)])
    obj=bpy.data.objects.new(key,me)
    obj['asset_id']=model.record['asset_id']
    obj['display_name']=model.label
    obj['front_axis']='-Y'
    col=bpy.data.collections.new(key)
    col.objects.link(obj)
    return obj,col,phys


def wrapper(model,phys):
    key=model.key
    material='plant' if key in ('kelp','meadow') else 'paint'
    if key in ('e1_single','e1_double'):
        material=key
    body='[gd_scene format=3]\n\n'
    body+=f'[ext_resource type="PackedScene" path="res://assets/models/submerged_city/{key}.glb" id="mesh"]\n'
    body+=f'[ext_resource type="Material" path="res://assets/models/submerged_city/{material}.tres" id="paint"]\n\n'
    if phys:
        data=', '.join(str(round(t,5)) for t in phys)
        body+='[sub_resource type="ConcavePolygonShape3D" id="shell"]\nbackface_collision = true\n'
        body+=f'data = PackedVector3Array({data})\n\n'
    body+=f'[node name="{key}" type="Node3D"]\nmetadata/asset_id = "{model.record["asset_id"]}"\n'
    body+='metadata/water_layer = "none"\n\n[node name="Visual" parent="." instance=ExtResource("mesh")]\n\n'
    body+=f'[node name="{key}" parent="Visual" index="0"]\nsurface_material_override/0 = ExtResource("paint")\n\n'
    if phys:
        body+='[node name="Structure" type="StaticBody3D" parent="."]\n\n'
        body+='[node name="Shell" type="CollisionShape3D" parent="Structure"]\nshape = SubResource("shell")\n\n'
    body+='[editable path="Visual"]\n'
    (PREFAB/(key+'.tscn')).write_text(body)
    pre=GLB/(key+'.glb.import')
    if not pre.exists():
        pre.write_text('[remap]\nimporter="scene"\ntype="PackedScene"\n\n[params]\nmeshes/generate_lods=false\nmeshes/create_shadow_meshes=false\nmeshes/force_disable_compression=true\nanimation/import=false\n')


def export(model,mat):
    key=model.key
    obj,col,phys=build_mesh(model,mat)
    scene=bpy.context.scene
    scene.collection.children.link(col)
    bpy.context.view_layer.update()
    obj.select_set(True)
    bpy.context.view_layer.objects.active=obj
    normal=obj.modifiers.new('Area weighted','WEIGHTED_NORMAL')
    normal.keep_sharp=True
    bpy.ops.object.modifier_apply(modifier=normal.name)
    path=GLB/(key+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,
                             export_image_format='NONE',export_texcoords=True,export_materials='EXPORT',
                             export_yup=True,export_cameras=False,export_lights=False)
    raw=path.read_bytes()
    desc=json.loads(raw[20:20+struct.unpack_from('<I',raw,12)[0]])
    assert not desc.get('images') and not desc.get('textures')
    assert len(desc['meshes'])==1 and len(desc['meshes'][0]['primitives'])==1
    prim=desc['meshes'][0]['primitives'][0]
    assert 'TEXCOORD_0' in prim['attributes']
    assert desc['accessors'][prim['indices']]['count']==3*model.record['triangles']
    assert [n['name'] for n in desc['nodes'] if 'mesh' in n]==[key]
    obj.select_set(False)
    scene.collection.children.unlink(col)
    pack=bpy.data.scenes.new('Asset_'+key)
    pack.collection.children.link(col)
    pack.unit_settings.system='METRIC'
    bpy.data.libraries.write(str(HERE/'components'/(key+'.blend')),{pack},compress=True,path_remap='RELATIVE_ALL')
    wrapper(model,phys)
    print('ASSEMBLED',key,model.record['triangles'],len(phys)//9,flush=True)
    return col


def master(cities,collections):
    scenes=[]
    for city in cities:
        scene=bpy.context.scene if not scenes else bpy.data.scenes.new(city.zone.upper())
        scene.name=city.zone.upper()
        scenes.append(scene)
        scene.unit_settings.system='METRIC'
        scene['water_level']=city.depth
        scene['route']=json.dumps(city.route)
        scene['poi']=json.dumps(city.pois,ensure_ascii=False)
        groups={}
        for index,(key,pos,rot) in enumerate(city.instances):
            if key not in groups:
                groups[key]=bpy.data.collections.new(city.zone+'_'+key)
                scene.collection.children.link(groups[key])
            ob=bpy.data.objects.new('%s_%04d_%s'%(city.zone,index,key),None)
            ob.empty_display_size=.4
            ob.instance_type='COLLECTION'
            ob.instance_collection=collections[key]
            ob.matrix_world=Matrix.Translation(UP@Vector(pos)) @ (UP @ rotation(rot) @ UP.transposed()).to_4x4()
            groups[key].objects.link(ob)
    bpy.data.libraries.write(str(HERE/'submerged_city.blend'),set(scenes),compress=True,path_remap='RELATIVE_ALL',fake_user=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for path in (HERE/'components',GLB,PREFAB):
        path.mkdir(parents=True,exist_ok=True)
    cities=define()
    plan=dict(version='v001',origin='local site datum, metres',front_axis='-Y (Blender), +Z (Godot)',
              material_roles=['SEA_Matte'],palette=PALETTE,
              components=[m.record for m in MODELS.values()])
    dump('component_plan.json',plan)
    dump('component_instances.json',{c.zone:vars(c) for c in cities})
    mat=enamel()
    collections={k:export(m,mat) for k,m in MODELS.items()}
    master(cities,collections)
    dump('component_plan.json',plan)
    from assemble import assemble
    for c in cities:
        assemble(c)
    print('SUBMERGED CITY OK',len(MODELS),sum(len(c.instances) for c in cities))


if __name__=='__main__':
    main()
