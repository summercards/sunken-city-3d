"""Sample the currently saved Blender overlay. Use -- <review directory>."""
from hashlib import sha256
from pathlib import Path
import json
import sys
import bpy

here = Path(__file__).resolve().parent
work = Path(sys.argv[sys.argv.index('--')+1]).resolve()
meta = json.loads((here/'animation_transfer.json').read_text())
source = work / Path(meta['source']).name
if not source.exists():
    source = here / source.name
out = work / Path(meta['sampled_motion']).name
assert not out.exists()


def load_rig(path):
    bpy.ops.wm.open_mainfile(filepath=str(path))
    rig = bpy.data.objects[meta['control_rig']]
    assert rig.matrix_world.is_identity and list(rig.data.bones.keys()) == meta['controls']
    assert bpy.context.scene.render.fps == meta['fps']
    data = [(b.name, b.parent.name if b.parent else '', [list(row) for row in b.matrix_local])
            for b in rig.data.bones]
    data.append(bpy.context.scene.unit_settings.scale_length)
    return sha256(json.dumps(data).encode()).hexdigest()


signature = load_rig(here.parent/'capture_actions.blend')
assert load_rig(source) == signature
rig = bpy.data.objects[meta['control_rig']]
assert set(bpy.data.actions.keys()) == set(meta['clip_end_frame'])
clips = {}
lines = ['extends RefCounted', '## Flying fish overlay. Sampled at 30 Hz from flying_fish_actions.blend (sample_pose.py).', 'const TRACKS := {']
for name, last in meta['clip_end_frame'].items():
    action = bpy.data.actions[name]
    assert list(action.frame_range) == [0, last]
    rig.animation_data.action = action
    rig.animation_data.action_slot = action.slots[0]
    lines.append('\t"'+name+'": [')
    rows = []
    for f in range(last+1):
        bpy.context.scene.frame_set(f)
        r = [rig.pose.bones[b].rotation_euler for b in meta['controls']]
        values = [r[0].x,r[0].z,r[1].x,r[1].z,r[2].x,r[2].z,r[3].x,r[4].z,r[5].x,r[5].z]
        row = [round(v,5) for v in values]
        rows.append(row)
        lines.append('\t\t'+json.dumps(row)+',')
    if name in meta['looping']:
        assert rows[0] == rows[-1]
    lines.append('\t],')
    clips[name] = rows
    print(name, len(rows), 'samples, shoulder:', min(r[0] for r in rows), max(r[0] for r in rows))
assert clips['cast'][-1] == clips['reel'][0]
assert clips['aim'][0] == clips['cast'][0] == clips['reel'][-1]
out.write_text('\n'.join(lines+['}'])+'\n')
meta.update(sha256=sha256(source.read_bytes()).hexdigest(), sampled_sha256=sha256(out.read_bytes()).hexdigest(),
            control_signature=signature, channels=10, stage='exported_pending_godot_validation')
(work/'animation_transfer.json').write_text(json.dumps(meta,indent=2,ensure_ascii=False)+'\n')
