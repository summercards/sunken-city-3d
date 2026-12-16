"""Check persisted Blender models, pose actions and export copies without saving."""
from pathlib import Path
import hashlib,json,bpy

D=Path(__file__).resolve().parent
root=D.parents[3]
for path in sorted((root/'assets/registry/manifests/fauna').glob('*.json')):
    manifest=json.loads(path.read_text())
    for rel,digest in manifest['files'].items():
        f=root/rel
        assert hashlib.sha256(f.read_bytes()).hexdigest()==digest,rel
        if f.suffix!='.blend':continue
        bpy.ops.wm.open_mainfile(filepath=str(f))
        rig=bpy.data.objects['Rig']
        sig=hashlib.sha256(repr([(b.name,b.parent.name if b.parent else '',tuple(round(x,6) for row in b.matrix_local for x in row)) for b in rig.data.bones]).encode()).hexdigest()
        assert sig == manifest['skeleton_sha256']
        mesh=bpy.data.objects['PigmentSkin'].data
        assert len(mesh.materials)==1 and len(mesh.uv_layers)==1 and len(mesh.color_attributes)==1
        assert all(abs(sum(g.weight for g in v.groups)-1)<1e-5 for v in mesh.vertices)
        assert sum(len(p.vertices)-2 for p in mesh.polygons)==manifest['triangles']
        if not rel.endswith('_model.blend'):
            for name,clip in manifest['clips'].items():
                rig.animation_data.action=bpy.data.actions[name]
                matrices=[]
                for frame in [0,int(clip['seconds']*6),int(clip['seconds']*24)]:
                    bpy.context.scene.frame_set(frame)
                    matrices.append([x for b in rig.pose.bones for row in b.matrix for x in row])
                assert max(abs(a-b) for a,b in zip(*matrices[:2]))>.03
                assert max(abs(a-b) for a,b in zip(matrices[0],matrices[-1]))<1e-4
        print('verified',rel)
