import bpy,bmesh,json,sys,csv,math,os
import numpy as np
from mathutils import Vector as V
from pathlib import Path
import geo,shell
src=Path('art_source/scenes/round_home/v003').resolve()
out=Path('sea-work/round_home/v003').resolve()
def atlases():
    base=bpy.data.images.load(str(src/'maps/swatch.jpg'))
    base.scale(1024,1024)
    base.colorspace_settings.name='Non-Color'
    buf=np.empty(1024*1024*4,dtype=np.float32)
    base.pixels.foreach_get(buf)
    color=buf.reshape(1024,1024,4).copy()
    rough=np.ones_like(color);metal=rough.copy();normal=rough.copy()
    for i in range(16):
        y=(3-i//4)*256;x=i%4*256
        rect=np.s_[y:y+256,x:x+256,:3]
        sample=color[rect][16:-16,16:-16]
        if i==3:
            # Light, opaque sea glass. Preserve the source grain beneath a
            # vertical sky gradient. Only this material slot is affected.
            v,u=np.mgrid[0:1:224j,0:1:224j]
            glint=np.clip((.12-np.abs(u-v*.62-.33))*7,0,1)
            tint=(np.array([.38,.69,.72]) + v[:,:,None]*[.32,.17,.16]
                  + glint[:,:,None]*[.075,.055,.04])
            sample=np.clip(tint+.38*(sample-sample.mean(axis=(0,1))),0,1)
        color[rect]=np.pad(sample,((16,16),(16,16),(0,0)),mode='edge')
        h=color[rect].mean(axis=2)
        rough[rect]=np.clip((.27 if i in [3,14] else .48 if i in [6,7] else .82)+(h.mean()-h[:,:,None])*.45,0,1)
        metal[rect]=.72 if i==6 else .32 if i==7 else 0
        dy,dx=np.gradient(h);n=np.stack([-dx*2,-dy*2,np.ones_like(h)],axis=2)
        normal[rect]=.5+.5*n/np.linalg.norm(n,axis=2,keepdims=True)
    mat=bpy.data.materials.new('SEA_Matte');mat.use_nodes=True
    tree=mat.node_tree;bs=tree.nodes.get('Principled BSDF')
    uv=tree.nodes.new('ShaderNodeUVMap');uv.uv_map='PaletteUV';uv.location=(-1100,240)
    for j,(key,data) in enumerate(zip(['Base Color','Normal','Roughness','Metallic'],[color,normal,rough,metal])):
        path=src/'maps'/(key.replace(' ','')+'.png')
        im=bpy.data.images.new(key,1024,1024,alpha=False)
        im.colorspace_settings.name='Non-Color';im.pixels.foreach_set(data.ravel());im.filepath_raw=str(path);im.file_format='PNG';im.save()
        im=bpy.data.images.load(str(path))
        if j:im.colorspace_settings.name='Non-Color'
        node=tree.nodes.new('ShaderNodeTexImage');node.image=im;node.location=(-840,500-j*295)
        tree.links.new(uv.outputs[0],node.inputs[0])
        value=node.outputs[0]
        if j==1:
            nm=tree.nodes.new('ShaderNodeNormalMap');nm.location=(-490,90)
            tree.links.new(value,nm.inputs['Color']);value=nm.outputs[0]
        tree.links.new(value,bs.inputs[key])
    tree.nodes.active=next(n for n in tree.nodes if n.type=="TEX_IMAGE" and n.image.colorspace_settings.name=="sRGB")
    return mat
def texture(o,p):
    me=o.data;me.materials.append(material)
    bm=bmesh.new();bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(me);bm.free();me.update()
    uv=me.uv_layers.new(name='PaletteUV')
    for face,(slot,smooth) in zip(me.polygons,p.mats):
        face.use_smooth=smooth
        z=face.normal
        if z.length<.5:raise ValueError((o.name,face.index))
        u=V((0,0,1)).cross(z).normalized() if abs(z.z)<.97 else V((1,0,0))
        v=z.cross(u).normalized()
        pts=[me.vertices[k].co for k in face.vertices]
        xy=[(q.dot(u),q.dot(v)) for q in pts]
        mn=list(map(min,zip(*xy)));mx=list(map(max,zip(*xy)))
        for i,pos in zip(face.loop_indices,xy):
            a,b=[(pos[t]-mn[t])/max(.001,mx[t]-mn[t]) for t in (0,1)]
            if slot==3 and p.name=="Glazing":
                # Keep the reflected sky continuous across a transom.
                b=(me.vertices[me.loops[i].vertex_index].co.z+.06)/2.11
            uv.data[i].uv=((256*(slot%4)+14+228*a)/1024,(256*(3-slot//4)+14+228*b)/1024)
def finish():
    global material
    material=atlases()
    import fracture
    shell.amenities()
    fracture.build()
    if 'runtime' not in sys.argv:
        import foreground,ecology
        foreground.build()
        ecology.build(geo)
        foreground.orient_access()
def export(s,objects):
    s.frame_set(s.frame_end)
    target=out/'export';target.mkdir(exist_ok=True)
    index={}
    for p in geo.parts:
        if not p.runtime:continue
        o=objects[p.name];o.select_set(True)
        bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.triangulate(bm,faces=list(bm.faces));bm.to_mesh(o.data);bm.free();o.data.update()
        index[p.name]=[p.stage,p.end]
    bpy.ops.export_scene.gltf(filepath=str(target/'shell.glb'),export_format='GLB',export_animations=False,use_selection=True,export_image_format='NONE',export_tangents=True,export_yup=True)
    (target/'parts.json').write_text(json.dumps(index))
def save(s,groups,objects,view,render):
    if 'runtime' in sys.argv:
        export(s,objects);return
    import timeline
    timeline.make(s,groups,objects,view,render)
