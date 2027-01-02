"""Assemble from installation pivots. Transient states live on a separate track."""
from math import sin,cos
from mathutils import Vector as V
from assembly import src,out
import bpy,csv,json,geo,proxies
def visibility(obj,hide,frame):
    for key in ('hide_viewport','hide_render'):
        setattr(obj,key,hide);obj.keyframe_insert(key,frame=frame)
def make(s,groups,objects,view,render):
    temporary=bpy.data.collections.new('00_阶段替换件');s.collection.children.link(temporary)
    stages=json.loads((src/'component_plan.json').read_text())['stages']
    rows=[];copies=[];seen=[0]*8
    for ph,title in enumerate(stages):
        s.timeline_markers.new('S%d %s'%(ph,title),frame=ph*42+39)
    for p in geo.parts:
        obj=objects[p.name]
        if p.end<8:
            groups[p.group].objects.unlink(obj);temporary.objects.link(obj)
        pos=obj.location.copy()
        if p.name=='Storey':
            for j in range(1,20):
                level=bpy.data.objects.new('Lower%02d'%(j+1),obj.data)
                groups[1].objects.link(level)
                level.location=pos-V((0,0,j*3.6))
                copies.append(level)
        for ph in range(p.stage,p.end):
            item=bpy.data.objects.new('S%d-%s'%(ph,p.name),obj.data)
            groups[5].objects.link(item);item.location=pos+V(((ph%4-1.5)*46,60+ph//4*54,0))
        tile=bpy.data.objects.new('Kit-'+p.name,obj.data);groups[4].objects.link(tile)
        tile.location=V(((len(rows)%8-4)*48,-60-52*(len(rows)//8),0))
        f=2+p.stage*42+min(16,seen[p.stage]);seen[p.stage]+=1
        if p.name=='Storey':f=1
        if p.name.startswith('EcoBird'):f=p.stage*42+17
        if p.name.startswith('EcoTree'):f=p.stage*42+1
        stop=1+p.end*42
        for o in ([obj]+copies if p.name=='Storey' else [obj]):
            loc=o.location.copy()
            visibility(o,True,0);visibility(o,False,f)
            if stop<s.frame_end:visibility(o,True,stop)
            # Living things unfurl at their contact point, structure lands from above.
            living=p.name.startswith(('Eco','Ivy','Meadow','SaltGarden'))
            for dt,lift,scale in [(0,.62,.74),(9,0,1),(12,.065,1.012),(18,0,1)]:
                o.location=loc+V((0,0,0 if living else lift))
                o.scale=(scale,)*3 if living else (1,1,1)
                for key in ('location','scale'):o.keyframe_insert(key,frame=f+dt)
            o['stage']=p.stage;o['until']=p.end;o['settle']=f+18
        rows.append(dict(id=p.name,group=obj.users_collection[0].name,pivot=list(pos),support=p.support,
                         slots=sorted(set(k for k,_ in p.mats)),stage=p.stage,until=p.end,
                         appear=f,settle=f+18,source='runtime' if p.runtime else 'presentation',
                         vertices=len(obj.data.vertices),triangles=sum(len(f)-2 for f in p.faces)))
    proxies.make(s,groups[7],objects,out)
    (src/'component_instances.json').write_text(json.dumps(rows,indent=2,ensure_ascii=False)+'\n')
    with (out/'parts.csv').open('w',newline='') as file:
        writer=csv.DictWriter(file,fieldnames=rows[0]);writer.writeheader();writer.writerows(rows)
    for frame,angle in [(1,-.52),(82,-.31),(165,.2),(253,.71),(336,1.08)]:
        view((-1.075+71*sin(angle),1.145-71*cos(angle),48),(-1.075,.1,10.8),62)
        for k in ['location','rotation_euler']:s.camera.keyframe_insert(k,frame=frame)
    s.frame_set(s.frame_end)
    # Keep the whole depth in the outliner. The presentation cameras crop underwater repeats.
    s.camera.data.clip_end=165
    for ob in s.objects:
        if ob.type=='CAMERA':ob.data.lens=50
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_perspective='CAMERA'
            area.spaces.active.shading.color_type='TEXTURE'
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(src/'round_home.blend'),relative_remap=True,compress=True)
