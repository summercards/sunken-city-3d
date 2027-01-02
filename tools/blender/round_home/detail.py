"""Work on the background copy. Cut a local window into the final floor for the root section."""
from pathlib import Path
import bpy,bmesh
from mathutils import Vector as V
s=bpy.context.scene
assert bpy.app.background
s.frame_set(333)
s.camera.animation_data_clear()
s.render.resolution_x=1440;s.render.resolution_y=810
s.cycles.samples=8
s.world.use_nodes=True
s.world.node_tree.nodes.get('Background').inputs[0].default_value=(.60,.76,.92,1)
s.world.node_tree.nodes.get('Background').inputs[1].default_value=.88
s.view_settings.view_transform='AgX';s.view_settings.exposure=.1
out=Path('sea-work/round_home/v003').resolve()
def take(name,location,target,width):
    s.camera.location=location;s.camera.data.ortho_scale=width
    s.camera.rotation_euler=(V(target)-V(location)).to_track_quat('-Z','Y').to_euler()
    s.render.filepath=str(out/(name+'.jpg'))
    bpy.ops.render.render(write_still=True)
for o in list(s.objects):
    if o.name.startswith('Lower') or o.name=='Storey':bpy.data.objects.remove(o,do_unlink=True)
take('oblique',(-45,69,45),(-1,1,11),58)
take('full',(14,-66,42),(-1,1,11),58)
for o in list(s.objects):
    if o.type=='MESH' and o.name not in ['EcoTree7','RootSoil','Repair','Pavement']:
        bpy.data.objects.remove(o,do_unlink=True)
for name in ['Pavement','RootSoil','Repair']:
    o=bpy.data.objects[name]
    bm=bmesh.new();bm.from_mesh(o.data)
    cut=bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),dist=.00001,plane_co=V((0,1.49,10))-o.location,plane_no=(0,1,0),clear_inner=True)
    border=[e for e in cut['geom_cut'] if isinstance(e,bmesh.types.BMEdge) and e.is_valid and e.is_boundary]
    if border:bmesh.ops.holes_fill(bm,edges=border)
    bm.to_mesh(o.data);bm.free()
take('root-section',(-1,-11,11.3),(-1.075,1.145,10.10),5.8)
