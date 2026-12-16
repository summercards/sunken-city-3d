"""Blender --background --factory-startup --python author.py -- <empty review dir>.
Build only the flying fish. Never save over a previous master or export from this script.
"""
import json
import shutil
import sys
from math import cos, sin, tau
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Vector

HERE = Path(__file__).resolve().parent
contract = json.loads((HERE / 'asset_contract.json').read_text())
assert contract['animation_tier'] == 'tier_0_static'
work = Path(sys.argv[sys.argv.index('--') + 1]).resolve()
work.mkdir(parents=True, exist_ok=True)
source = work / Path(contract['source']).name
assert not source.exists()
# Use the SEA enamel and the same editable/output split, not the old batch builder.
shutil.copyfile(HERE.parent / 'bubble_ring.blend', source)
bpy.ops.wm.open_mainfile(filepath=str(source))
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
root = bpy.data.collections.new(contract['source_collection'])
scene.collection.children.link(root)
for obj in list(bpy.data.objects):
    bpy.data.objects.remove(obj, do_unlink=True)
parts, game = [bpy.data.collections[n] for n in ('01_制作组件', '02_游戏输出')]
for coll in (parts, game):
    scene.collection.children.unlink(coll)
    root.children.link(coll)
parts.hide_viewport = False
parts.name, game.name = '01_制作组件_已统一材质', '02_游戏输出_整合模型'
for name in ('10_骨骼与动画', '80_挂点_交互接口', '90_展示环境_灯光相机'):
    root.children.link(bpy.data.collections.new(name))
root.children[-1].hide_render = True
material = bpy.data.materials['PearlEnamel']
ink, sea, mint, milk, gold, red = '14394F', '187591', '36D6C0', 'FFF0CD', 'FFB641', 'FF7656'


def shell(name, verts, faces, paint):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(contract['display_name_zh'] + '_制作组件_' + name, mesh)
    parts.objects.link(obj)
    uv = mesh.uv_layers.new(name='PaletteUV')
    colors = mesh.color_attributes.new(name='Enamel', type='FLOAT_COLOR', domain='CORNER')
    for face in mesh.polygons:
        face.use_smooth = True
        hue = paint if isinstance(paint, str) else paint(face)
        rgb = tuple((int(hue[i:i+2], 16)/255)**2.2 for i in (0, 2, 4))
        cell = (ink, sea, mint, milk, gold, red).index(hue)
        axis = max(range(3), key=lambda i: abs(face.normal[i]))
        for j in face.loop_indices:
            p = mesh.vertices[mesh.loops[j].vertex_index].co
            uv.data[j].uv = (cell*.1+.05+p[(axis+1)%3]*.08, .05+p[(axis+2)%3]*.08)
            colors.data[j].color = (*rgb, 1)
    mesh.materials.append(material)


def sweep(name, rows, paint, n=16, center=(0, 0, 0), angle=0):
    # Each row is a painted oval in the lateral/vertical plane of the fish.
    verts, faces = [], []
    rot = Euler((angle, 0, 0)).to_matrix()
    for k, (y, z, w, h) in enumerate(rows):
        for i in range(n):
            a = i*tau/n
            verts.append(Vector(center) + rot @ Vector((w*cos(a), y, z+h*sin(a))))
            if k:
                j = (k-1)*n+i
                nxt = (k-1)*n+(i+1)%n
                faces.append((j, j+n, nxt+n, nxt))
    faces += [tuple(range(n)), tuple(reversed(range(len(verts)-n, len(verts))))]
    shell(name, verts, faces, paint)


def drop(name, paint, center, radii, angle=0, n=12):
    w, length, h = radii
    sweep(name, [(length*sin(a), 0, w*cos(a), h*cos(a))
                 for a in (-1.54, -1.14, -.68, 0, .68, 1.14, 1.54)], paint, n, center, angle)


# A lacquered flying fish: forked sunset tail, scalloped wings and a floating pearl.
sweep('飞鱼流线', [(-.37,.238,.025,.031),(-.29,.245,.048,.046),(-.19,.25,.065,.063),
      (-.08,.252,.079,.078),(.055,.25,.091,.093),(.153,.25,.093,.096),(.21,.25,.085,.083),
      (.252,.254,.064,.064),(.29,.257,.046,.046),(.36,.26,.034,.034),(.414,.26,.025,.025)],
      lambda face: milk if 14 <= face.index % 24 <= 21 else sea if 1 <= face.index % 24 <= 10 else mint, 24)
for i, sign in enumerate((-1, 1)):
    drop('燕尾'+str(i), red, (0,-.392,.245+sign*.049), (.029,.087,.034), -.78*sign)
    drop('尾纹'+str(i), gold, (0,-.374,.245+sign*.032), (.032,.046,.019), -.78*sign)
    x = sign*.085
    drop('翼鳍'+str(i), gold, (x,-.025,.239), (.030,.127,.036), -.22)
    drop('翼尖'+str(i), red, (sign*.105,-.046,.245), (.010,.071,.014), -.22)
    drop('眼圈'+str(i), milk, (x,.159,.262), (.016,.038,.038))
    drop('眼珠'+str(i), ink, (sign*.097,.166,.265), (.011,.025,.025))
    drop('眼光'+str(i), milk, (sign*.106,.173,.274), (.004,.008,.008), n=8)
    for j in range(3):
        drop('星点%d%d' % (i,j), milk, (sign*(.078-.009*j),-.072-.041*j,.282-.005*j),
             (.006,.012-.002*j,.009-.001*j), n=8)
drop('背鳍', red, (0,.005,.332), (.02,.08,.025), -.37)
drop('额饰', gold, (0,.21,.312), (.023,.032,.021), -.35)
drop('浪花', sea, (0,-.198,.145), (.048,.157,.054), 1.04)
drop('水滴', mint, (0,-.229,.094), (.051,.067,.057), 1.04)
drop('浪边', gold, (0,-.268,.025), (.051,.062,.024), -.22)
for name, y, z, w, paint in [('尾环',-.294,.245,.053,gold),('雪线',.269,.255,.064,milk),
                              ('日轮',.305,.258,.055,gold),('涟漪',.369,.26,.048,sea)]:
    sweep(name, [(y+a,z,w*r,w*r) for a,r in [(-.021,.75),(-.012,1),(.012,1),(.021,.75)]], paint)
drop('珍珠', milk, (0,.413,.26), (.046,.047,.046), n=16)
# Fit vertex coordinates once, never scale the runtime node. +Y becomes Godot -Z.
points = [v.co.copy() for ob in parts.objects for v in ob.data.vertices]
lo, hi = [Vector(fn(c) for c in zip(*points)) for fn in (min, max)]
size = Vector(tuple(contract['dimensions_m'][k] for k in ('width', 'depth', 'height')))
base = Vector(((hi.x+lo.x)*.5, (hi.y+lo.y)*.5, lo.z))
ratio = Vector(size[i]/(hi-lo)[i] for i in range(3))
for obj in parts.objects:
    for v in obj.data.vertices:
        v.co = (v.co-base)*ratio
    obj.data.update()
    dup = obj.copy()
    dup.data = obj.data.copy()
    game.objects.link(dup)
    dup.select_set(True)
bpy.context.view_layer.objects.active = game.objects[0]
bpy.ops.object.join()
merged = bpy.context.object
merged.name = merged.data.name = contract['logical_id']
parts.hide_viewport = parts.hide_render = True
for name, at in [('ItemRoot',(0,0,0)),('HoldAnchor',(0,-.214,.108)),('Tip',(0,.46,.26))]:
    marker = bpy.data.objects.new(name, None)
    root.children['80_挂点_交互接口'].objects.link(marker)
    marker.empty_display_size = .035
    if name != 'ItemRoot': marker.location = (Vector(at)-base)*ratio
root.children['80_挂点_交互接口'].hide_viewport = True
bpy.ops.wm.save_as_mainfile(filepath=str(source))
bpy.ops.wm.open_mainfile(filepath=str(source))
obj = bpy.data.objects[contract['logical_id']]
assert len(obj.data.materials) == 1 and obj.data.materials[0].name == 'PearlEnamel'
assert obj.matrix_world.is_identity and (obj.dimensions - size).length < .0001
assert len(obj.data.uv_layers) == 1 and obj.data.uv_layers.active.name == 'PaletteUV'
assert obj.data.color_attributes['Enamel'] and len(bpy.data.armatures) == 0
assert all(p.area > 0 for p in obj.data.polygons)
print('SEA model:', list(obj.dimensions), len(obj.data.loop_triangles), 'triangles')
for key in contract['anchor_contract']:
    p = bpy.data.objects[key].location
    print(key, 'Godot', [round(v,6) for v in (p.x,p.z,-p.y)])
