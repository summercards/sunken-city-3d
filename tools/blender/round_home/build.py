"""Blender 5.3 background only. Run from the project root."""
import sys,json,math,csv
from pathlib import Path
import bpy,bmesh
from mathutils import Vector as V
sys.path.insert(0,str(Path(__file__).resolve().parent))
import geo,shell
assert bpy.app.background
src=Path('art_source/scenes/round_home/v003').resolve()
out=Path('sea-work/round_home/v003').resolve()
gray='gray' in sys.argv
assert (src/'component_plan.json').exists()
bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene
s.render.resolution_percentage=100;s.render.resolution_x=1088;s.render.resolution_y=612
s.render.engine='CYCLES';s.cycles.samples=4;s.cycles.max_bounces=2
s.world=bpy.data.worlds.new('Haze');s.world.color=(.63,.79,.91)
s.render.image_settings.file_format='JPEG';s.render.image_settings.quality=93
s.render.fps=30;s.frame_end=336
s.unit_settings.system='METRIC'
groups=[None]
for n in ['01_房子结构','02_室内装饰','03_户外装饰','04_部件拆解样本库','05_建造阶段过程拆解','06_环境灯光与镜头','07_阻挡与通行']:
    c=bpy.data.collections.new(n);s.collection.children.link(c);groups.append(c)
for k in (4,5,7):groups[k].hide_render=True;groups[k].hide_viewport=True
def aux(name,data):
    a=bpy.data.objects.new(name,data);groups[6].objects.link(a);return a
sun=aux('Afternoon',bpy.data.lights.new('Sun','SUN'));sun.data.energy=2.6;sun.data.angle=.22;sun.rotation_euler=(.48,-.56,-.32)
cam=aux('Context',bpy.data.cameras.new('Context'));s.camera=cam
def view(pos=(25,-68,38),target=(0,7,10),width=52):
    cam.data.type='ORTHO';cam.data.ortho_scale=width
    cam.location=pos;cam.rotation_euler=(V(target)-V(pos)).to_track_quat('-Z','Y').to_euler()
def render(name):
    s.render.filepath=str(out/(name+'.jpg'));bpy.ops.render.render(write_still=True)
view()
shell.body()
if gray:shell.gray()
else:
    import assembly
    assembly.finish()
def create(p):
    me=bpy.data.meshes.new(p.name)
    lo=V(map(min,zip(*p.vertices)));hi=V(map(max,zip(*p.vertices)))
    pos=(lo+hi)/2;pos.z=lo.z
    me.from_pydata([V(v)-pos for v in p.vertices],[],p.faces)
    o=bpy.data.objects.new(p.name,me);groups[p.group].objects.link(o);o.location=pos
    if not gray:assembly.texture(o,p)
    return o
objects={p.name:create(p) for p in geo.parts}
if gray:
    view((17,-70,44),(-1,1,10),56);render('gray')
    s.render.resolution_y=s.render.resolution_x
    view((-1.075,1.145,85),(-1.075,1.145,10),55)
    cam.rotation_euler=(0,0,0)
    render('gray-plan')
else:assembly.save(s,groups,objects,view,render)
