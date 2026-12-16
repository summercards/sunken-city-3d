"""Blender 5.3, from the project root: blender -b --factory-startup -P art_source/underwater/author_tidepool.py"""
import bpy
from math import cos, sin, tau, pi
from mathutils import Vector
from pathlib import Path
from random import Random

ROOT = Path(__file__).resolve().parents[2]
rng = Random(5367)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
V, F, C = [], [], []
mat = bpy.data.materials.new("Tidepool | vertex pigment")
mat.use_nodes = True
attr = mat.node_tree.nodes.new("ShaderNodeVertexColor")
attr.layer_name = "Pigment"
bsdf = mat.node_tree.nodes.get("Principled BSDF")
mat.node_tree.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = .61


def finish(label, x):
    mesh = bpy.data.meshes.new(label)
    mesh.from_pydata(V, [], F)
    mesh.update()
    assert not mesh.validate()
    pigment = mesh.color_attributes.new(name="Pigment", type="FLOAT_COLOR", domain="POINT")
    for slot, color in zip(pigment.data, C):
        slot.color_srgb = [int(color[i:i+2], 16)/255 for i in (0, 2, 4)] + [1]
    for poly in mesh.polygons:
        poly.use_smooth = True
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(label, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location.x = x
    print(label, "triangles", sum(len(f)-2 for f in F))
    V.clear()
    C.clear()
    F.clear()


def lathe(points, n=8, scallop=0, oval=1):
    """Oriented ring sweep, from root into a folded lip or crown."""
    up = Vector(points[-1][0]) - Vector(points[0][0])
    up.normalize()
    u = up.cross(Vector((0, 1, 0))).normalized()
    v = up.cross(u)
    for i, (center, radius, color) in enumerate(points):
        j = len(V)
        for k in range(n):
            a = k*tau/n
            pos = Vector(center) + radius*(1+scallop*(-1)**k)*(cos(a)*u+oval*sin(a)*v)
            V.append(tuple(pos))
            C.append(color)
            if i:
                q = (k+1)%n
                F.append((j-n+k,j-n+q,j+q,j+k))
        if i == 0:
            F.append(tuple(reversed(range(j,j+n))))
    F.append(tuple(range(j,j+n)))


def cobble(x, y, r):
    lathe([((x,y,-.19*r),r*.82,"203454"),((x,y,.18*r),r,"355f77"),
           ((x+.08*r,y,.43*r),.68*r,"519f9b"),((x+.04*r,y,.52*r),.39*r,"90c39d")],7,.12,.78)


def star(x,y,r):
    lathe([((x,y,-.072),r*.66,"bf275f"),((x,y,.075*r),r*.66,"ff6c47"),
           ((x,y,r*.22),r*.29,"ffb445"),((x,y,r*.29),r*.09,"ffe798")],10,.5)
    for k in range(5):
        a = tau*k/5 + pi
        p = (x+.47*r*cos(a),y+.47*r*sin(a))
        lathe([((*p,r*.12),.07*r,"ffa554"),((*p,r*.25),.035*r,"fffad6")],5)


def twig(p,q,r,color,tip):
    lathe([(p,r,color),(p.lerp(q,.79),r*.79,tip),(q,r*.36,"ffe8ae")],6)


def growth(x,y,h,turn):
    root = Vector((x,y,.09))
    mid = Vector((x+.18*turn,y+.05,h*.59))
    end = Vector((x+.3*turn,y,h))
    twig(root,mid,.13,"9a235c","e9497e")
    twig(mid.lerp(root,.09),end,.082,"ec3864","ff9475")
    for k in range(4):
        b = root.lerp(mid,.47+k*.19)
        d = 1 if k%2 else -1
        c = b+Vector((d*rng.uniform(.24,.42),-.08*k,.21))
        a = c+Vector((d*.1,.02,rng.uniform(.18,.42)))
        twig(b,c,.071,"ee4569","ff664a")
        twig(c.lerp(b,.17),a,.057,"ff6843","ffb25e")


cobble(0,0,.81)
cobble(.56,.2,.43)
cobble(-.72,-.17,.39)
growth(-.3,.04,1.4,-1)
growth(.07,.14,1.88,0)
growth(.34,-.09,1.32,1)
star(-.46,-.72,.34)
finish("SunFan",-4)

cobble(0,0,.9)
for i in range(8):
    a = i*2.4
    h = 1.55-i*.128
    r = .24-i*.012
    p = Vector((cos(a),sin(a),0))
    stem = p*(i*.084)
    rim = stem+p*.24+Vector((0,0,h))
    neck = rim.lerp(stem,.09)
    lathe([(stem,.52*r,"431965"),(rim.lerp(stem,.3),r,"aa54d5"),
           (neck,.86*r,"e577c6"),(rim,r,"ffac72"),
           (rim,.64*r,"ffefab"),(neck,.61*r,"b84281"),(rim.lerp(stem,.34),.37*r,"3d134d")],9)
star(.71,-.53,.42)
finish("BellSponge",-1.5)

star(0,0,.54)
star(.63,-.12,.28)
for x,y,r in ((-.46,.54,.38),(.22,.44,.24),(-.58,-.32,.19)):
    lathe([((x,y,-.07),r*.72,"653976"),((x,y,.02),r,"f98381"),
           ((x,y-.05,r*.24),r*.89,"ffe0ad"),((x,y-.09,r*.48),r*.46,"ff9795"),
           ((x,y-.1,r*.53),r*.2,"fff8c3")],20,.13,.72)
finish("ShellBank",1)

# Moon jelly. Striped, scalloped mantle and eight tapered oral arms.
lathe([((0,0,-.12),.18,"7f4bdf"),((0,0,-.2),.43,"9b66ed"),
       ((0,0,-.16),.47,"ffb6ce"),((0,0,-.095),.45,"ffe9d1"),
       ((0,0,.08),.42,"73e4ea"),((0,0,.25),.32,"78f5df"),
       ((0,0,.33),.16,"dffff3"),((0,0,.34),.07,"fffae7")],24,.065)
for k in range(8):
    a = tau*k/8
    p = Vector((cos(a),sin(a),0))
    length = .65+.21*(k%2)+rng.uniform(0,.18)
    lathe([(p*.38+Vector((0,0,-.12)),.043,"ee94c6"),
           (p*.26+Vector((0,0,-.4)),.027,"c798f4"),
           (p*.33+Vector((0,0,-length*.78)),.032,"90e5ed"),
           (p*.44+Vector((0,0,-length)),.009,"fffab5")],5)
finish("MoonDrifter",3)
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"art_source/underwater/tidepool.blend"))
bpy.ops.export_scene.gltf(filepath=str(ROOT/"godot/assets/models/underwater/tidepool.glb"),
                          export_format="GLB",export_vertex_color="ACTIVE")
