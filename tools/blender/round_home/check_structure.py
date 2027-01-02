"""Read-only checks on the saved v003 assembly, in model-local metres."""
from pathlib import Path
import json, math
import bpy,bmesh
assert bpy.app.background
scene=bpy.context.scene
out=Path('sea-work/round_home/v003')
records=json.loads((Path(bpy.data.filepath).parent/'component_instances.json').read_text())
report={}
for row in records:
    obj=bpy.data.objects[row['id']]
    bm=bmesh.new()
    bm.from_mesh(obj.data)
    bad=sum(not e.is_manifold for e in bm.edges)
    loose=sum(not v.link_faces for v in bm.verts)
    zero=sum(f.calc_area()<1e-10 for f in bm.faces)
    # Four outer edges per folded leaf are open by design. Require each
    # connected boundary to be exactly that four-edge perimeter.
    if bad and obj.name.startswith('EcoTree'):
        boundary={e for e in bm.edges if e.is_boundary}
        assert len(boundary)==bad
        while boundary:
            edge=boundary.pop()
            connected={edge}
            stack=[edge]
            while stack:
                for v in stack.pop().verts:
                    for other in v.link_edges:
                        if other in boundary:
                            connected.add(other)
                            stack.append(other)
                            boundary.remove(other)
            assert len(connected)==4, obj.name
        report.setdefault('open_leaf_cards',{})[obj.name]=bad//4
    else:
        assert not bad,(obj.name,bad)
    assert not (loose or zero),(obj.name,loose,zero)
    bm.free()
report['checked_meshes']=len(records)
def points(name):
    obj=bpy.data.objects[name]
    return [obj.matrix_world@v.co for v in obj.data.vertices]
def limits(name):
    levels=[v.z for v in points(name)]
    return min(levels),max(levels)
def radius(v):
    return math.hypot(v.x+1.075,v.y-1.145)
scene.frame_set(39)
for row in records:
    if row['id'].startswith('Rupture'):
        obj=bpy.data.objects[row['id']]
        assert not obj.hide_render
        lo,hi=limits(obj.name)
        assert 9.23<lo<10 and hi-lo>=.68
        report[obj.name]=[lo,hi]
scene.frame_set(333)
assert not any(not bpy.data.objects[x].hide_render for x in report if x.startswith('Rupture'))
glass=points('Glazing')
# Each pane is a closed, inset solid. Its edges seat inside the steel returns.
assert len(glass)==8*(96+88)
assert all(21.085 < radius(p) < 21.141 for p in glass)
report['lights']={'transom':96,'lower':88,'boarded':8}
for first,second in [('Piles','StairBraces'),('Slab','Drum'),('WindowFrames','Sills'),('Solar','Pavilion'),('RainTank','Cistern'),('DomeGlass','Dome'),('Glazing','WindowFrames')]:
    a,b=limits(first)
    c,d=limits(second)
    # Interval checks only. Verify actual attachments at the detail cameras.
    assert min(b,d)+1e-4>=max(a,c),(first,second,a,b,c,d)
# Check all possible rotor angles against the largest tank radius using a
# swept disk and cylinder in the horizontal plane. Ignore the central hub.
wings=[p for p in points('Rotor') if math.hypot(p.x+10,p.z-17.72)>.9]
reach=max(math.hypot(p.x+10,p.z-17.72) for p in wings)
tank_gap=min(math.hypot(4-reach,13-p.y) for p in wings)-1.94
assert tank_gap>0,tank_gap
report['rotor_tank_radial_margin_m']=tank_gap
(out/'structure.json').write_text(json.dumps(report,indent=2)+'\n')
print(report)
