"""Blender background check for the road overlay, including connected support."""
from pathlib import Path
import json
import sys
import bpy
import bmesh
from mathutils.bvhtree import BVHTree
sys.path.insert(0,str(Path(__file__).resolve().parent))
import road_falls as roads


def contacts(site,key,level):
    # The original unbroken road is the plane of support outside the rectangle.
    # Inside it all plates must connect to the underlying bed or a supported
    # solid, allowing 1 cm of numeric tolerance. Only examine fracture pieces.
    solids=[]
    vertices=[]
    fixed=set()
    class Collect:
        def mesh(self,v,f,color,solid=True):
            if not solid:
                return
            if not solids:
                fixed.add(0)
            for x,y,z in v:
                x0,z0,x1,z1=site.rect
                if not (x0<=x<=x1 and z0<=z<=z1) and y<site.y:
                    fixed.add(len(solids))
            vertices.append(v)
            solids.append(BVHTree.FromPolygons(v,f,epsilon=.01))
    model=Collect()
    model.colors=[]
    model.key=key
    model.level=level
    site.make(model)
    missing=set(range(len(solids)))-fixed
    def touching(i,j):
        # BVH triangle crossings alone miss coplanar caps seated flush.
        if solids[i].overlap(solids[j]):
            return True
        return any(solids[j].find_nearest(v,.01)[0] is not None for v in vertices[i])
    while missing:
        found={i for i in missing if any(touching(i,j) or touching(j,i) for j in fixed)}
        if not found:
            raise ValueError((key,site,level,'unattached solids',missing))
        fixed.update(found)
        missing-=found
    return len(fixed)


def check_source(path,count):
    bpy.ops.wm.open_mainfile(filepath=str(path))
    objects=[ob for ob in bpy.data.objects if ob.type=='MESH']
    assert len(objects)==count, (path,len(objects),count)
    for obj in objects:
        mesh=obj.data
        bm=bmesh.new()
        bm.from_mesh(mesh)
        assert all(edge.is_manifold for edge in bm.edges),obj.name
        bm.free()
        uv=mesh.uv_layers.active
        assert uv.name=='PaletteUV'
        for face in mesh.polygons:
            cells={(int(uv.data[i].uv.x*8),int(uv.data[i].uv.y*8)) for i in face.loop_indices}
            assert len(cells)==1 and face.area>1e-8,(obj.name,face.index,face.area)
        for mat in mesh.materials:
            tex=next(n for n in mat.node_tree.nodes if n.type=='TEX_IMAGE')
            assert tex.interpolation=='Closest' and Path(bpy.path.abspath(tex.image.filepath)).is_file()


if __name__=='__main__':
    plan=json.loads((roads.HERE/'component_plan.json').read_text())
    total=0
    for row in plan['components']:
        key=row['key']
        a,b,c=row['lod_triangles']
        assert 0<c<b<a
        total+=sum(contacts(site,key,n) for n in range(3) for site in roads.SITES[key])
        check_source(roads.HERE/'components'/(key+'.blend'),1)
    check_source(roads.HERE/'road_falls.blend',8)
    check_source(roads.HERE/'export/v004/road_falls_lod.blend',16)
    print('ROADS PASS: 8 sources, 3 levels, connected solid checks',total)
