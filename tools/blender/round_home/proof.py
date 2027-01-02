"""Render the actual assembly timeline and level inspections from the saved file."""
import bpy,sys,json,math
from mathutils import Vector as V
from pathlib import Path
assert bpy.app.background
out=Path('sea-work/round_home/v003').resolve()
s=bpy.context.scene
s.render.engine='BLENDER_WORKBENCH'
s.display.shading.light='STUDIO'
s.display.shading.color_type='TEXTURE'
s.display.shading.show_cavity=False
s.display.shading.show_object_outline=False
s.view_settings.exposure=.6
s.display.shading.cavity_type='BOTH'
s.display.shading.curvature_ridge_factor=.54
s.display.shading.curvature_valley_factor=1.42
s.display.shading.show_specular_highlight=False
s.display.shading.show_shadows=False
s.display.render_aa='FXAA'
s.render.resolution_x=1280;s.render.resolution_y=720
s.view_settings.view_transform='Standard'
s.world.color=(.16,.42,.53)
def render(name):
    s.render.filepath=str(out/(name+'.jpg'));bpy.ops.render.render(write_still=True)
def view(pos,target,width):
    s.camera.location=pos;s.camera.data.ortho_scale=width
    s.camera.rotation_euler=(V(target)-V(pos)).to_track_quat('-Z','Y').to_euler()
# Keep the 20 submerged storeys separate in the profile check.
if 'clip' in sys.argv:
    for o in list(s.objects):
        if o.name.startswith('Lower') or o.name=='Storey':bpy.data.objects.remove(o,do_unlink=True)
    for frame in range(1,337):
        s.frame_set(frame)
        for o in s.objects:
            if o.name.startswith('Lower'):o.hide_render=True
        render('frames/%04d'%frame)
else:
    s.camera.animation_data_clear()
    for o in s.objects:
        if o.name.startswith('Lower') or o.name=='Storey':
            o.animation_data_clear()
            o.hide_render=True
    for ph in range(8):
        s.frame_set(42*ph+39)
        for o in s.objects:
            if o.name.startswith('Lower'):o.hide_render=True
        view((10,-68,45),(-1.075,0,11.4),57)
        render('S%d'%ph)
        if ph in (0,2,7):
            s.render.resolution_y=1280
            view((-1.075,1.145,91),(-1.075,1.145,10),58)
            s.camera.rotation_euler=(0,0,0)
            render('plan' if ph==7 else 'plan%d'%ph)
            s.render.resolution_y=720
    view((-25,78,36),(-1,1,11),58);render('reverse')
    view((14,-34,17),(10.7,-18,8.9),13);render('stairs')
    view((-13,-38,19),(-7.5,-20.3,8),25);render('landing')
    for o in s.objects:
        if o.name.startswith('Lower') or o.name=='Storey':o.hide_render=False
    view((46,-84,-12),(-1,1,-21),183);render('tower')
    layer=bpy.data.collections['07_阻挡与通行']
    layer.hide_render=False;layer.hide_viewport=False
    for o in layer.all_objects:
        o.hide_render=not o['active_final']
    s.display.shading.color_type='OBJECT'
    view((13,-65,76),(-1,0,10),74);render('collision')
    view((14,-34,21),(10.7,-18,8.9),14);render('guard')
