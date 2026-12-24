"""Blender 5.x batch build. Save editable, packed source first. Export each lot in local space."""
import sys,json,bpy,random,math
from pathlib import Path
from math import sin,cos,pi
src=Path(__file__).resolve().parent
out=src.parents[1]/'godot/assets/models/tideward'
sys.path.insert(0,str(src))
from geometry import Builder
from fixtures import build_fixture
from streets import build_street
from weather import shade
from roof_coral import colony as grow, overgrowth
from interiors import furnish
from variants import VARIANT_BOUNDS, build_variant
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
mat=bpy.data.materials.new('Salt Enamel')
mat.use_nodes=True
nodes=mat.node_tree.nodes
link=mat.node_tree.links.new
bs=nodes.get('Principled BSDF')
for i,file in enumerate(['boardwalk','boardwalk_n']):
    img=nodes.new('ShaderNodeTexImage')
    img.image=bpy.data.images.load(str(out/(file+'.png')))
    img.location=(-800,-420*i)
    if i:
        img.image.colorspace_settings.name='Non-Color'
        nm=nodes.new('ShaderNodeNormalMap');nm.location=(-420,-360)
        link(img.outputs[0],nm.inputs['Color']);link(nm.outputs[0],bs.inputs['Normal'])
    else:link(img.outputs[0],bs.inputs['Base Color'])
    img.image.pack()
models=json.loads((src/'bounds.json').read_text())
models['quay']=dict(lo=[-2.351374,-17.02,-4.82],hi=[11.569836,1.46,9.18805],key='quay')
for _vk, _vd in VARIANT_BOUNDS.items():
    models[_vk] = dict(lo=_vd['lo'], hi=_vd['hi'], key=_vd['key'])
items={}
report={}
def build(id,data,i):
    g=Builder();r=random.Random(230+i)
    B=g.box;C=g.cyl;R=g.rod;O=g.ball
    w,H,d=[b-a for a,b in zip(data['lo'],data['hi'])]
    if id in VARIANT_BOUNDS:
        vtheme = build_variant(g, id, data)
        return g, 0, vtheme
    if id=='quay':
        # Continuous watertight envelope, modest recessed bays and a full-height stair core.
        g.group='Quay shell'
        B(0,H*.5,0,w-1.04,H,d-1.04,31,b=.64)
        step=H/6
        for v in [-1,1]:
            B(0,H*.5,v*(d*.5-.36),3.92,H-.12,.51,60,b=.18)
            for u in [-1,1]:
                B(u*6.16,H*.5,v*6.15,.91,H,.91,31,b=.26)
            for n in range(6):
                y=step*n
                if n in (0,2,5):
                    B(0,y+.22,v*(d*.5-.36),w-.68,.18,.61,31,b=.16)
                    B(v*(w*.5-.36),y+.22,0,.61,.18,d-.68,31,b=.16)
                # Alternating solid bays break up the old dark/light grid.
                for u in [-1,1]:
                    x=u*3.98
                    if n==0 or (n==4 and u*v<0):
                        B(x,y+1.3,v*6.49,2.1,1.43,.12,60,b=.05)
                        continue
                    B(x,y+1.55,v*6.5,2.36,1.39,.16,24+(n+1)%6)
                    B(x,y+.83,v*6.61,2.62,.13,.54,31,b=.06)
                    B(v*6.46,y+1.55,x,.18,1.38,2.78,24+(n+3)%6)
                    B(v*6.56,y+.83,x,.51,.13,2.96,31,b=.06)
                    if n in (1,3,5) and u*v==(-1 if n==3 else 1):
                        grow(g,x-.29,y+.89,v*6.68,.74,n%3)
                if n not in (2,5):
                    B(0,y+1.84,v*(d*.5-.081),1.41,.77,.08,26)
                    B(0,y+1.41,v*(d*.5-.08),1.63,.09,.16,60)
        for y,h in [(.28,.56),(H-.18,.36)]:
            B(0,y,0,w,h,d,31,b=.69)
        return g,0,'quay'
    if id.startswith('c') and int(id[1:]) in [*range(18,26),44,48,49]:
        build_street(g,id,w,H,d)
        return g,0,'street'
    if id.startswith('c') and int(id[1:]) in [*range(26,42),45,47]:
        build_fixture(g,id,w,H,d)
        return g,0,'fixture'
    tall=id.startswith('t')
    # Keep homes dominant. Special uses belong to individual landmarks.
    theme={'c0':'cafe','c3':'studio','c12':'cinema','c13':'hotel','c46':'market',
           't7':'cafe','t9':'market','t2':'hotel','t10':'living','t11':'kitchen',
           't8':'study','t6':'laundry'}.get(id,('living','kitchen','laundry','study')[i%4])
    home=theme in ('living','kitchen','laundry','study')
    k=i%6 if home else ['cafe','bookshop','hotel','cinema','market','studio'].index(theme)
    ac=[14,9,4,10,14,9][k];trim=[10,0,9,0,10,4][k]
    wall=[22,62,30,60,63,31,61][i%7]
    def colony(x,y,z,s):
        # Preserve the independent seeded placements of furnishings and rubble.
        for _ in range(21): r.random()
        grow(g,x,y,z,s)
    if id=='c46':
        B(0,.16,0,w,.32,d,14,b=.28)
        for u in (-1,1):
            for v in (-1,1):C(u*2,.5*H,v*1.5,.11,H,4)
        B(0,1,-1.5,4.4,1.6,.3,50+k);B(0,.61,.76,4.6,1.01,.72,10)
        B(0,1.14,.76,4.72,.12,.9,0)
        for j in range(7):
            O((j-3)*.57,1.32,.7,.32,.21,.27,[2,3,7][j%3])
        B(0,3,0,5,.3,4,38+k,rx=-.12,b=.4);B(0,3.26,1.45,3,1,.2,16+k)
        return g,1.8,theme
    X=w*.5-1.13;Z=d*.5-1.46
    deck=14.6 if tall else min(2.85,H*.155)
    if id in ['c6','c7','c15']:deck=4.12
    room=min(6.5 if tall else 5.8,H-deck-1.52)
    top=deck+room
    g.group='Piers'
    for u in [-1,1]:
        for v in [-1,1]:
            x=u*(X-.46);z=v*(Z-.46)
            if id=="t7":x*=.67;z*=.67
            B(x,deck*.5,z,1.27,deck,1.27,11,b=.18)
            if tall:
                for a in [.09,.45,.92]:B(x,a*deck,z,1.49,.5,1.49,ac,b=.19)
                C(x+.68*u,deck*.5,z,.15,deck,trim)
    if not tall:B(0,deck*.49,0,X*2,deck*.98,Z*2,14,b=.6)
    sealed=id in {"c1","c2","c4","c5","c6","c7","c8","c9","c10","c11","c14","c15","c16","c17","c42","c43","t0","t1","t3","t4","t5"}
    g.group='Atrium' 
    B(0,deck-.21,0,w,.42,d,22,b=.51)
    B(0,top+.18,0,w-.4,.36,d-.78,9,b=.54)
    if sealed:
        g.group='Closed arcade'
        B(0,deck+room*.5,0,2*X,room,2*Z,wall,b=.53)
        for v in [-1,1]:
            B(0,deck+1.39,v*(Z+.13),1.8,2.78,.32,9,b=.09)
            B(0,deck+1.87,v*(Z+.32),1.49,1.08,.1,24+k)
            B(0,deck+.13,v*(Z+.55),2.49,.26,1.31,11)
            B(0,deck+2.9,v*(Z+.5),2.86,.17,1.38,15,rx=.18*v)
            B(v*(X+.06),deck+room*.56,0,.17,room*.5,Z*1.49,24+k)
            for u in [-1,1]:
                a=u*X*.56
                B(a,deck+room*.55,v*(Z+.1),X*.64,room*.5,.29,24+(k+1)%6)
                B(a,deck+room*.29,v*(Z+.25),X*.7,.21,.78,0)
                for j in (-1,1):
                    B(a+j*X*.35,deck+room*.55,v*(Z+.26),.55,room*.51,.15,14,ry=j*.22)
                C(u*(X-.44),deck+room*.5,v*(Z-.02),.31,room,9,8)
                if v*u>0:overgrowth(g,a,deck+.28,v*(Z+.57),.85,r)
        theme="sealed"
    else:
        for u in (-1,1):
            B(u*X,deck+room*.5,0,.42,room,Z*2,wall)
            for v in (-1,1):
                B(u*(X-.35),deck+room*.5,v*(Z-.34),.74,room,.74,ac,b=.14)
                B(u*(X-.24),deck+.37,v*Z,.99,.67,1,1,b=.09)
            B(u*(X+.26),deck+room*.52,0,.14,room*.7,Z*1.55,24+k)
            B(u*(X+.38),deck+room*.24,0,.24,.25,Z*1.6,0)
            for a in [-.78,0,.78]:
                B(u*(X-.53),top-.22,Z*a,.48,.44,.45,2)
                B(0,top-.1,Z*a,2*X,.2,.2,11)
            # sawtooth concrete reveals, hanging conduit & facade art
            for v in (-1,1):
                z=Z*v
                xs=[max(min(2.85, .61*X), r.uniform(.36,.58)*X) for _ in range(9)]
                for j in range(8):
                    y=deck+room*j/8
                    g.breach(X*u,xs[j]*u,xs[j+1]*u,y,y+room/8,z,wall)
                    if j in [2,6]:
                        R((xs[j]*u,y,z),((xs[j]-.56)*u,y+.18,z+.14),.043,9)
                B(X*.78*u,deck+room*.49,z+v*.27,X*.28,room*.5,.14,24+k)
                B(X*.78*u,deck+room*.23,z+v*.41,X*.35,.14,.53,0)
                for side in (-1,1):
                    B(X*(.78+side*.17)*u,deck+room*.49,z+v*.36,X*.062,room*.53,.16,14,ry=side*.14)
                # sill planter and earthenware pots
                if u*v<0:
                    for m in (-.36,.14):
                        C(X*.78*u+m,deck+room*.23+.24,z+v*.55,.18,.34,3)
                        C(X*.78*u+m,deck+room*.23+.39,z+v*.55,.21,.08,8)
                        O(X*.78*u+m,deck+room*.23+.56,z+v*.55,.24,.24,.2,7,7)
                B(X*.78*u,deck+room*.82,z+v*.61,X*.43,.19,1.2,38+k,rx=.24*v)
                for j in range(3):
                    a=r.uniform(.68,.9)*X
                    B(u*a,deck+.12,z+r.uniform(-.88,1),r.uniform(.16,.62),r.uniform(.19,.45),.46,r.choice([0,11,14,9]),rz=r.uniform(-.52,.52),ry=r.random())
                colony(u*.6*X,deck+.14,z+.64*v,.79)
                # Exposed wall fragments, layers of render peeled back to brick.
                for j in (0,2,3,5,7):
                    y=deck+(j+.35)*room/8
                    xx=(xs[j]+xs[j+1])*.5
                    for a in range(2):
                        B((xx+.16+a*.49)*u,y+a*.25,z+v*.23,.59,.24,.2,15 if a else 11,rz=r.uniform(-.28,.28))
                overgrowth(g,u*.54*X,deck+.32,z+.57*v,.91,r)
                if u*v>0:overgrowth(g,u*.67*X,top+.34,z+.61*v,.82,r)
        g.group='Fittings' 
        g.y=deck
        furnish(g,2*X-.55,2*Z-.75,room,theme,i,r)
        g.y=0
        # Keep a thin tide line on the outside edges instead of debris in both exits.
        g.group='Drift'
        for u in [-1,1]:
            x=u*X*.73
            O(x,deck+.025,u*(Z-.54),.68,.112,.72,22,8)
    g.group='Facade'
    roof=max(top+.42,H-(4.2 if tall else 2.52))
    n=max(0,round((roof-top-.35)/3.45))
    if not n:roof=top+.4
    for j in range(n):
        dy=(roof-top-.36)/n
        y=top+.36+dy*j
        setback=(j>=n*.65)*[.1,.26,.05,.19,.06,.32][k]
        x=X*(1-setback);z=Z*(1-.5*setback)
        dx=setback*X*(1 if i%2 else -1)*.88
        B(dx,y+.5*dy,0,2*x,dy,2*z,wall,b=[.21,.17,1.1,.16,.72,.12][k])
        B(dx,y+.14,0,2*x+.61,.2,2*z+.61,31,b=.49)
        for v in (-1,1):
            for u in (-1,1):
                a=dx+x*.47*u
                if (j+u+i)%6!=2:
                    B(a,y+dy*.54,v*(z+.06),x*.68,dy*.54,.16,24+(j+i+u)%6)
                else:
                    B(a,y+dy*.54,v*(z+.06),x*.57,dy*.54,.22,24+(i+j)%6)
                B(a,y+dy*.21,v*(z+.19),x*.74,.12,.46,31)
                if (j+i+u)%3==0:
                    B(a,y+.26,v*(z+.42),x*.91,.24,1.44,trim,b=.19)
                    B(a,y+.92,v*(z+1.03),x*.89,.14,.15,0,rz=.06 if j==n-1 else 0)
                    for m in range(-2,3):
                        B(a+x*.2*m,y+.56,v*(z+1.03),.075,.77,.09,1)
                    if j%2==0:colony(a+.3,y+.46,v*(z+.68),.85)
            B(dx+v*(x+.07),y+.54*dy,0,.17,dy*.53,z*1.19,24+(j+k)%6)
            if k%2==0:C(dx+v*(x-.25),y+dy*.5,z-.21,.42,dy,ac,12)
            else:B(dx+v*(x-.29),y+dy*.5,z,.54,dy,.44,trim)
        if j%3==1:
            B(dx-x-.24,y+dy*.53,0,.37,dy*.49,2.1,56)
        if j%3==0:
            # Sagging clothes line, towels, wooden pins and two rusted supports.
            u=1 if j%2 else -1
            mid=dx+u*x*.47
            for v in (-1,1):
                for sign in [-1,1]:
                    R((mid+sign*1.94,y+dy*.85,v*z),(mid+sign*1.94,y+dy*.85,v*(z+.91)),.053,9)
                    R((mid+sign*1.94,y+dy*.85,v*(z+.91)),(mid,y+dy*.77,v*(z+.91)),.027,9)
                for m in [-1,0,1]:
                    hh=(.86,1.26,.79)[m+1]
                    py=y+dy*(.77+.04*abs(m))
                    B(mid+m*1.04,py-hh*.5,v*(z+.91),.86,hh,.061,[0,6,13][m+1],rz=m*.12,rx=.11)
                    B(mid+m*1.04,py-hh+.15,v*(z+.91),.85,.08,.11,4,rz=m*.12,rx=.11)
    height_limit=(H-roof)*.52
    # Broken balconies. One side falls away, with lengths of reinforcement exposed.
    for v in [-1,1]:
        if n>0:
            for a in range(0,n,3):
                u=1 if (a+i)%2 else -1
                y=top+.5+a*dy
                z=v*(Z+.94)
                overgrowth(g,u*X*.48,y,z,.86,r)
                if a%2:
                    B(-u*.48*X,y-.56,z,3.7,.32,.76,11,rz=u*.43)
                    for j in range(3):
                        R((-u*.42*X+j*.3,y,z),(-u*.54*X+j*.3,y-1.53,z-.2*v),.055,9)
        overgrowth(g,X*.61*v,roof+.24,(d*.5-.42)*v,min(1.26,height_limit),r)
    g.group='Lintels'
    for v in (-1,1):
        z=v*(Z+.56)
        if home:
            # Snapped timber lintel, terracotta awning, only the stubs survive.
            for u in (-1,1):
                B(u*X*.56,top-.28,z,2.17,.23,.32,9,rz=u*.21)
                R((u*X*.48,top-.42,z),(u*X*.38,top-.74,z),.06,11)
        else:
            B(0,top,z,4.76,1.27,.29,9,rz=.043,b=.09)
            B(0,top,z+v*.16,4.62,1.19,.07,16+k,rz=.043)
            for u in (-1,1):R((u*1.45,top+.17,v*(Z-.4)),(u*1.45,top,z),.06,11)
    g.group='Roof'
    B(0,roof,0,w-.67,.32,d-1,22,b=.56)
    for u in [-1,1]:
        B(X*u,roof+.36,0,.28,.64,Z*1.93,ac)
        for j in range(3):
            B(u*X*(.21+j*.29),roof+.33,-Z,X*.27,.6,.25,0,rz=r.uniform(-.19,.15))
    height=H-roof
    for j in range(3):
        xx=(j-1)*2
        B(xx,roof+.64,-Z*.55,1.72,.98,1.72,11,b=.15)
        C(xx,roof+1.16,-Z*.55,.68,.14,1,12)
        C(xx,roof+1.23,-Z*.55,.58,.11,56,12)
        R((xx,roof+.5,-Z*.55),(xx,roof+.5,-Z*.22),.13,4)
    if i%3==0:
        C(-X*.51,roof+height*.44,0,1.43,height*.87,10,16)
        for p in (.18,.65,.86):C(-X*.51,roof+height*p,0,1.5,.16,1,16)
        C(-X*.51,roof+height*.92,0,1.58,.15,ac,16)
    else:
        B(-X*.44,roof+height*.31,0,X*.76,height*.63,3.21,wall,b=.25)
        B(-X*.44,roof+height*.63,0,X*.81,.23,3.6,ac,b=.22)
        B(-X*.44,roof+height*.29,1.64,1.41,height*.51,.13,56)
    # Tilted antenna, bent rebar, fallen chimney pieces and encrusted roof edges.
    R((X*.66,roof,0),(X*.47,roof+height,0),.068,1)
    for j in range(4):
        R((X*.49-.9,roof+height*(.67+.08*j),0),(X*.49+.9,roof+height*(.67+.08*j),0),.04,11)
    for j in range(11):
        B(r.uniform(-.8,.8)*X,roof+.28,r.uniform(.26,.87)*Z,r.uniform(.34,1.9),r.uniform(.22,.66),.42,r.choice([11,0,wall]),rz=r.uniform(-.6,.6),ry=r.random())
    for j in range(4):colony(r.choice([-1,1])*X*.88,roof+.21,r.uniform(-.7,.92)*Z,r.uniform(.6,1.22))
    if height>1.85:
        # Shallow tiled dormer, flue and chimney cap.
        a=X*.28
        for u in (-1,1):
            B(a+u*1.29,roof+.98,Z*.57,2.81,.16,2.87,15,rz=-u*.26)
        B(a,roof+.4,Z*.57,4.6,.83,2.4,wall)
        B(a,roof+.49,Z*.57+1.24,2.11,.71,.13,24+k)
        B(a+1.26,roof+.89,Z*.46,.53,1.79,.52,15)
        B(a+1.26,roof+1.77,Z*.46,.69,.16,.67,0)
    return g,deck+.48*room,theme
for i,(id,m) in enumerate(models.items()):
    g,y,theme=build(id,m,i)
    if id=='c13':
        # The old station overlaps the west studio. Retain the original waterfront
        # at grade, step back the hotel wing above it for the studio swim lane.
        g.xyz=[(x*.76-2.48,y,z) for x,y,z in g.xyz]
        g.group='Quay'
        g.box(7.5,.19,0,6.3,.38,13.8,14,b=.49)
        for z in (-5,5):
            g.box(8,.54,z,4.8,.32,.52,11,ry=.18)
            g.cyl(9.6,.66,z,.38,.98,4)
    ob,f,off=g.object(id,m,mat)
    shade(ob)
    ob.location=((i%7-3)*26,(i//7)*32,0)
    items[id]=ob
    tri=sum(len(v)-2 for v in g.polys)
    report[id]=dict(theme=theme,tri=tri,entry=[float(off[0]-(2.48*f[0] if id=='c13' else 0)),float(y*f[1]+off[1]),float(off[2])])
    print(id,tri,theme,flush=True)
(src/'lots.json').write_text(json.dumps(report,indent=2))
bpy.ops.wm.save_as_mainfile(filepath=str(src/'Tideward.blend'),compress=True)
for id,ob in items.items():
    if '--interiors-only' in sys.argv and (report[id]['theme'] in ('street','quay','fixture','sealed') or id=='c46'):
        continue
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True)
    ob.location=(0,0,0)
    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(filepath=str(out/(id+'.glb')),use_selection=True,export_format='GLB',export_materials='NONE',export_texcoords=True,export_normals=True,export_animations=False)
