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
              asphalt=57, black=56, glass_dark=23, brass=10, timber=11, algae=37, lamp_glow=48)
LEVEL = 0
MODELS = {}
UP = Matrix(((1,0,0),(0,0,-1),(0,1,0)))


def dump(name, data):
    (HERE/name).write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')


def rotation(rot):
    return Euler(tuple(map(radians,rot)), 'XYZ').to_matrix()


class Model:
    def __init__(self,key,label):
        self.key = key
        self.level = LEVEL
        self.frond = 0
        self.thickness = []
        self.label = label
        self.verts, self.faces, self.colors, self.solid, self.rounding = [], [], [], [], []
        self.record = dict(key=key, name=label, asset_id='SEA-SCENE-SUBCITY-'+key.upper().replace('_','-'))

    def mesh(self,verts,faces,color,solid=True):
        if self.level and self.key in ('kelp','meadow'):
            self.frond += 1
            if self.frond % (3 if self.level==1 else 2)==0:
                return
            stride = 2**self.level
            verts=[v for i,v in enumerate(verts) if (i//4)%stride==0]
            end = len(verts)-4
            faces=[(3,2,1,0),tuple(range(end,end+4))]
            for i in range(4,end+4,4):
                for j in range(4):
                    c,k=i+j,i+(j+1)%4
                    faces.append((c-4,k-4,k,c))
        base = len(self.verts)
        self.verts.extend((x,-z,y) for x,y,z in verts)
        for face in faces:
            self.faces.append(tuple(base+i for i in face))
            self.colors.append(COLORS[color])
            self.solid.append(solid)

    def box(self,loc,size,color,rot=(0,0,0),solid=True):
        pivot, basis = Vector(loc), rotation(rot)
        assert min(size)>0, (self.key,size)
        thin, width, length = sorted(size)
        if self.level:
            if self.key=='street':
                if color=='yellow' or self.level==2 and color=='white':
                    return
            elif self.key=='w1_seat' and self.level==2 and color in ('sand','cream'):
                # Merge the slats into one board for each of the seat and back.
                if color=='sand' and abs(loc[2]-.07)<.01:
                    size=(3.26,.11,.92)
                elif color=='cream' and abs(loc[1]-1.2)<.01:
                    size=(3.26,.91,.12)
                else:
                    return
            elif self.key.startswith('n1_stay_'):
                pass
            elif self.level==2 and not solid and self.key in ('flats','office','condo','block','shop') and length<6 and width<.6:
                return
            elif not solid and color not in ('lamp_glow','glass','glass_dark','aqua','blue'):
                if width < (.085 if self.level==1 else .30) and length < (3 if self.level==1 else 14):
                    return
                if self.level==2 and width*length<.65:
                    return
        elif solid and thin>=.10:
            self.thickness.append(thin)
        corners = [pivot+basis @ Vector((x*size[0],y*size[1],z*size[2]))
                   for z in (-.5,.5) for y in (-.5,.5) for x in (-.5,.5)]
        if (self.level==0 and thin>=.115 or self.level==1 and thin>=.86) and self.key!='street':
            self.rounding.append((len(self.verts), min(size)))
        self.mesh(corners,[(0,2,3,1),(4,5,7,6),(0,1,5,4),(3,2,6,7),
                           (1,3,7,5),(2,0,4,6)],color,solid)

    def _tube(self,loc,r,h,c,basis,n,solid):
        pivot=Vector(loc)
        assert h>0 and r>0
        if self.level:
            if self.level==2 and not solid and r<.075 and h<4 and not self.key.startswith('n1_stay_'):
                return
            n=max(4,round(n*.62)) if self.level==1 else max(3,round(n*.35))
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




def enamel(name,rough,metal):
    mat=bpy.data.materials.new('SEA_'+name)
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    surface=nodes.get('Principled BSDF')
    surface.inputs['Roughness'].default_value=rough
    surface.inputs['Metallic'].default_value=metal
    tex=nodes.new('ShaderNodeTexImage')
    tex.image=bpy.data.images.load(str(ROOT/PALETTE),check_existing=True)
    tex.interpolation='Closest'
    tex.location=(-520,400)
    coords=nodes.new('ShaderNodeUVMap')
    coords.uv_map='PaletteUV'
    coords.location=(-800,400)
    mat.node_tree.links.new(coords.outputs['UV'],tex.inputs['Vector'])
    mat.node_tree.links.new(tex.outputs['Color'],surface.inputs['Base Color'])
    if name=='Emission':
        mat.node_tree.links.new(tex.outputs['Color'],surface.inputs['Emission Color'])
        surface.inputs['Emission Strength'].default_value=1.25
    if name=='Gloss':
        surface.inputs['Coat Weight'].default_value=.6
    return mat


def mesh_name(model):
    return model.key+('_lod%d'%model.level if model.level else '')


def build_mesh(model,mat):
    key=mesh_name(model)
    me=bpy.data.meshes.new(key)
    me.from_pydata(model.verts,[],model.faces)
    me.update()
    me.calc_loop_triangles()
    phys=[]
    for tri in me.loop_triangles:
        if not model.level and model.solid[tri.polygon_index] and tri.area>1e-7:
            for i in reversed(tri.vertices):
                x,y,z=model.verts[i]
                phys.extend([x,z,-y])
    for p,c in zip(me.polygons,model.colors):
        p.material_index=c
    bm=bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    rounds=[([], .009, 1),([], .016, 2),([], .04, 3)]
    for start,size in model.rounding:
        rank=0 if size<.26 else 1 if size<1.2 else 2
        rounds[rank][0].extend(bm.verts[i] for i in range(start,start+8))
    model.record['bevels']=[]
    for rank,(verts,width,count) in enumerate(rounds):
        if not verts: continue
        if model.level: count=1
        model.record['bevels'].append(dict(tier='L%d'%(2-rank),radius_m=width,segments=count,boxes=len(verts)//8))
        # Blender may assign slot 0 to new bevel faces. Carry each box
        # colour across its bevel so emission remains a closed island.
        groups={}
        for v in verts:
            groups.setdefault(v.link_faces[0].material_index,[]).append(v)
        for slot,subset in groups.items():
            edges={e for v in subset for e in v.link_edges}
            result=bmesh.ops.bevel(bm,geom=subset+list(edges),offset=width,segments=count,
                                   profile=.5,affect='EDGES',clamp_overlap=True)
            for f in result['faces']:
                f.material_index=slot
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    if any(not e.is_manifold for e in bm.edges):
        raise RuntimeError('Open component '+key)
    bm.to_mesh(me)
    bm.free()
    uv=me.uv_layers.new(name='PaletteUV')
    model.roles=[]
    for p in me.polygons:
        color=p.material_index
        assert color in COLORS.values(), (key,color)
        model.roles.append(3 if color==48 else 2 if color in (19,23) else 1 if color in (59,10) else 0)
        p.material_index=0
        u,v=((color%8+.5)/8,1-(color//8+.5)/8)
        for j,k in enumerate(p.loop_indices):
            a=j*2*pi/p.loop_total
            uv.data[k].uv=(u+.035*cos(a),v+.035*sin(a))
    me.materials.append(mat)
    me.update()
    me.calc_loop_triangles()
    model.record.update(polygons=len(me.polygons),triangles=len(me.loop_triangles),collision_triangles=len(phys)//9,
                         bounds_blender_m=[[round(f(v[i] for v in model.verts),4) for i in range(3)] for f in (min,max)])
    obj=bpy.data.objects.new(key,me)
    obj['asset_id']=model.record['asset_id']
    obj['display_name']=model.label
    obj['front_axis']='-Y'
    col=bpy.data.collections.new(model.record['asset_id']+('_lod%d'%model.level if model.level else ''))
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
    for n in [1,2]:
        body+=f'[ext_resource type="PackedScene" path="res://assets/models/submerged_city/{key}_lod{n}.glb" id="lod{n}"]\n'
    body+='\n'
    if phys:
        data=', '.join(str(round(t,5)) for t in phys)
        body+='[sub_resource type="ConcavePolygonShape3D" id="shell"]\nbackface_collision = true\n'
        body+=f'data = PackedVector3Array({data})\n\n'
    body+=f'[node name="{key}" type="Node3D"]\nmetadata/asset_id = "{model.record["asset_id"]}"\n'
    a,b=model.record['lod_range']
    body+=f'metadata/lod_range = Vector2({a}, {b})\nmetadata/lod1 = ExtResource("lod1")\nmetadata/lod2 = ExtResource("lod2")\n'
    body+='metadata/water_layer = "none"\n\n[node name="Visual" parent="." instance=ExtResource("mesh")]\n\n'
    body+=f'[node name="{key}" parent="Visual" index="0"]\nmaterial_override = ExtResource("paint")\n\n'
    if phys:
        body+='[node name="Structure" type="StaticBody3D" parent="."]\n\n'
        body+='[node name="Shell" type="CollisionShape3D" parent="Structure"]\nshape = SubResource("shell")\n\n'
    body+='[editable path="Visual"]\n'
    (PREFAB/(key+'.tscn')).write_text(body)


def import_options(key):
    pre=GLB/(key+'.glb.import')
    if not pre.exists():
        pre.write_text('[remap]\nimporter="scene"\ntype="PackedScene"\n\n[params]\nmeshes/generate_lods=false\nmeshes/create_shadow_meshes=false\nmeshes/force_disable_compression=true\nanimation/import=false\n')


def export(model,mats):
    key=mesh_name(model)
    obj,col,phys=build_mesh(model,mats[0])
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
    import_options(key)
    # Split complete, closed lighting elements in the editable source. The
    # engine uses one surface with the same UV roles to avoid extra draws.
    me=obj.data
    me.materials.clear()
    for mat in mats: me.materials.append(mat)
    for p,role in zip(me.polygons,model.roles):
        p.material_index=role
    if 3 in model.roles:
        glow=bpy.data.objects.new(key+'_emission',me.copy())
        col.objects.link(glow)
        glow['asset_id']=model.record['asset_id']
        for part,emission in [(obj,False),(glow,True)]:
            bm=bmesh.new()
            bm.from_mesh(part.data)
            remove=[f for f in bm.faces if (f.material_index==3)!=emission]
            bmesh.ops.delete(bm,geom=remove,context='FACES')
            bm.to_mesh(part.data)
            bm.free()
    for part in col.objects:
        used=sorted({p.material_index for p in part.data.polygons})
        indices=[used.index(p.material_index) for p in part.data.polygons]
        part.data.materials.clear()
        for idx in used: part.data.materials.append(mats[idx])
        for p,i in zip(part.data.polygons,indices): p.material_index=i
        part.data.update()
    if not model.level:
        pack=bpy.data.scenes.new('Asset_'+key)
        pack.collection.children.link(col)
        pack.unit_settings.system='METRIC'
        bpy.data.libraries.write(str(HERE/'components'/(key+'.blend')),{pack},compress=True,path_remap='RELATIVE_ALL')
        wrapper(model,phys)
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
    library=bpy.data.scenes.new('Master')
    for col in collections.values():
        library.collection.children.link(col)
    scenes.append(library)
    bpy.data.libraries.write(str(HERE/'submerged_city.blend'),set(scenes),compress=True,path_remap='RELATIVE_ALL',fake_user=True)


def main():
    global LEVEL
    bpy.ops.wm.read_factory_settings(use_empty=True)
    optimized=HERE/'export/v002'
    for path in (HERE/'components',optimized,GLB,PREFAB):
        path.mkdir(parents=True,exist_ok=True)
    plan=json.loads((HERE/'production_plan.json').read_text())
    variants=[]
    for LEVEL in range(3):
        MODELS.clear()
        cities=define()
        variants.append(MODELS.copy())
    assert all(set(v)=={c['key'] for c in plan['components']} for v in variants)
    pivots={}
    for record in plan['components']:
        k=record['key']
        near=variants[0][k]
        verts=near.verts
        pivot=Vector([.5*(min(x)+max(x)) if i<2 else min(x) for i,x in enumerate(zip(*verts))])
        pivots[k]=UP.transposed()@pivot
        for v in variants:
            v[k].verts=[tuple(Vector(p)-pivot) for p in v[k].verts]
        record['original_pivot_offset_blender_m']=list(pivot)
        near.record=record
    for c in cities:
        c.instances=[(key,tuple(Vector(pos)+rotation(rot)@pivots[key]),rot) for key,pos,rot in c.instances]
        c.blender_transforms=[dict(key=k,pos=list(UP@Vector(pos)),rotation_xyz_rad=list((UP@rotation(rot)@UP.transposed()).to_euler()))
                              for k,pos,rot in c.instances]
    dump('component_instances.json',{c.zone:vars(c) for c in cities})
    mats=[enamel(*params) for params in [('Matte',.83,0),('Metal',.39,.72),('Gloss',.16,.08),('Emission',.36,0)]]
    collections=[{} for _ in variants]
    errors=[]
    for rec in plan['components']:
        k=rec['key']
        lods=[]
        for level,kit in enumerate(variants):
            model=kit[k]
            collections[level][k]=export(model,mats)
            lods.append(dict(level=level,path=str((GLB/(mesh_name(model)+'.glb')).relative_to(ROOT)),
                             triangles=model.record['triangles'],polygons=model.record['polygons'],bounds=model.record['bounds_blender_m']))
        rec['lods']=lods
        rec['bevel']=rec['bevels'][-1] if rec['bevels'] else dict(tier='smooth',radius_m=0,segments=0)
        sections=variants[0][k].thickness
        rec['thickness_m']=min(sections,key=lambda s:abs(s-.18)) if sections else None
        sizes=[o['triangles'] for o in lods]
        if not rec['triangle_budget']>=sizes[0]>sizes[1]>sizes[2]>0:
            errors.append((k,sizes,rec['triangle_budget']))
        print('BUILT',k,sizes,flush=True)
    plan['status']='exported'
    dump('component_plan.json',plan)
    assert not errors,errors
    master(cities,collections[0])
    libraries=set()
    for level in (1,2):
        sc=bpy.data.scenes.new('LOD%d'%level)
        for col in collections[level].values():
            sc.collection.children.link(col)
        libraries.add(sc)
    bpy.data.libraries.write(str(optimized/'submerged_city_optimized_v002.blend'),libraries,compress=True,path_remap='RELATIVE_ALL',fake_user=True)
    dump('catalog.json',dict(version='v002',components=plan['components']))
    from assemble import assemble
    for c in cities:
        assemble(c)
    print('SUBMERGED CITY OK',len(MODELS),sum(len(c.instances) for c in cities))


if __name__=='__main__':
    main()
