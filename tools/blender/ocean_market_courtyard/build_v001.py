from pathlib import Path
import os, json, math, random, hashlib, bmesh, bpy
from mathutils import Vector, Matrix, Euler
from collections import defaultdict
from math import sin, cos, pi

R=Path(__file__).resolve().parents[3]; D=R/'art_source/scenes/ocean_market_courtyard/v001'
W=Path(os.environ.get('SEA_WORK_ROOT',R.parent/'sea-work'))/'ocean_market_courtyard/v001'
plan=json.loads((D/'component_plan.json').read_text()); specs={r['slug']:r for r in plan['components']}
P=R/'art_source/shared/palettes/sea_cabin_timber_8x8_512.png'; colors={c['name']:(c['column'],7-c['row']) for c in json.loads(P.with_suffix('.json').read_text())['cells']}
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def dump(p,x): p.write_text(json.dumps(x,ensure_ascii=False,indent=2)+'\n')
S=bpy.data.scenes.new('海上珊瑚集市 · Ocean Market'); bpy.context.window.scene=S
S.unit_settings.system='METRIC'; S.render.fps=30; S.frame_end=150
S['asset_id']='SEA-SCENE-OMC-ASSEMBLY'; S['waterline_Z_m']=0.; S['source_class']='above_water'
def coll(n, parent=None):
 c=bpy.data.collections.new(n)
 if parent: parent.children.link(c)
 return c
structure=coll('01 建筑与平台',S.collection); interior=coll('02 室内陈设',S.collection); props=coll('03 户外设施',S.collection); flora=coll('04 花盆植物与藤蔓（无草）',S.collection); base=coll('05 海下观赏基座',S.collection); studio=coll('90 展示相机与日光（非资产）',S.collection)
image=bpy.data.images.load(str(P),check_existing=True)
mats={}
for role,met,rough in [('Matte',0,.76),('Metal',.35,.48),('Gloss',.08,.24)]:
 m=bpy.data.materials.new('SEA_'+role); m.use_nodes=True; n=m.node_tree.nodes; l=m.node_tree.links
 tex=n.new('ShaderNodeTexImage'); tex.image=image; tex.interpolation='Closest'; tex.extension='EXTEND'
 uv=n.new('ShaderNodeUVMap'); uv.uv_map='PaletteUV'; l.new(uv.outputs['UV'],tex.inputs['Vector']); shader=next((node for node in n if node.type=='BSDF_PRINCIPLED'),None) or n.new('ShaderNodeBsdfPrincipled'); out=next((node for node in n if node.type=='OUTPUT_MATERIAL'),None) or n.new('ShaderNodeOutputMaterial'); l.new(shader.outputs[0],out.inputs['Surface']); l.new(tex.outputs['Color'],shader.inputs['Base Color']); shader.inputs['Metallic'].default_value=met; shader.inputs['Roughness'].default_value=rough; mats[role]=m
rng=random.Random(3548); geo=defaultdict(lambda:defaultdict(lambda:([],[],[],[]))); catalog=[]; poses=[]; kits={}; origins={}
key=None

def part(k):
 global key
 key=k
 assert k in specs and k not in geo

def raw(vs,fs,col,role='Matte',smooth=False):
 V,F,C,SS=geo[key][role]; off=len(V); V.extend(tuple(v) for v in vs); F.extend(tuple(i+off for i in f) for f in fs); C.extend([col]*len(fs) if isinstance(col,str) else col); SS.extend([smooth]*len(fs) if isinstance(smooth,bool) else smooth)

def box(x,y,z,w,d,h,c,b=.055,rot=None,role='Matte',lean=0):
 pts=[(-w/2,-d/2,-h/2),(w/2,-d/2,-h/2),(w/2,d/2,-h/2),(-w/2,d/2,-h/2),(-w/2,-d/2,h/2),(w/2,-d/2,h/2),(w/2,d/2,h/2),(-w/2,d/2,h/2)]
 fs=[(3,2,1,0),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)]
 bm=bmesh.new(); a=[bm.verts.new((p[0]+lean*(p[2]+h/2),p[1],p[2])) for p in pts]
 for f in fs: bm.faces.new([a[i] for i in f])
 if b: bmesh.ops.bevel(bm,geom=list(bm.edges),offset=min(b,min(w,d,h)*.43),segments=3,affect='EDGES')
 bm.normal_update(); bm.verts.index_update(); T=Euler(rot or (0,0,0)).to_matrix(); t=Vector((x,y,z)); face=list(bm.faces)
 if not isinstance(c,str):
  cols=[c[0] if f.normal.z > .55 else c[-1] if f.normal.z < -.55 else c[min(1,len(c)-1)] for f in face]
 else: cols=c
 raw([T@v.co+t for v in bm.verts],[[v.index for v in f.verts] for f in face],cols,role,[max(abs(i) for i in f.normal)<.995 for f in face]); bm.free()

def beam(a,b,w,d,c,bev=.035,role='Matte'):
 a,b=Vector(a),Vector(b); q=(b-a).to_track_quat('Z','Y'); box(*((a+b)*.5),w,d,(a-b).length,c,bev,tuple(q.to_euler()),role)

def lathe(x,y,z,rings,c,n=24,role='Matte',rot=None):
 T=Euler(rot or (0,0,0)).to_matrix(); t=Vector((x,y,z)); vs=[T@Vector((r*cos(2*pi*i/n),r*sin(2*pi*i/n),zz))+t for zz,r in rings for i in range(n)]; fs=[tuple(reversed(range(n)))]; cc=[c[0] if isinstance(c,list) else c]
 for k in range(len(rings)-1):
  for i in range(n): fs.append((k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i)); cc.append(c[k%len(c)] if isinstance(c,list) else c)
 fs.append(tuple(range(len(vs)-n,len(vs)))); cc.append(c[-1] if isinstance(c,list) else c); raw(vs,fs,cc,role,[False]+[True]*(len(fs)-2)+[False])

def tube(points,r,col,role='Matte',n=8):
 pts=list(map(Vector,points)); vs=[]; fs=[]
 for i,p in enumerate(pts):
  t=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized(); u=t.cross(Vector((0,1,0)))
  if u.length<.05: u=t.cross(Vector((1,0,0)))
  u.normalize(); v=t.cross(u)
  vs.extend(p+r*(u*cos(2*pi*j/n)+v*sin(2*pi*j/n)) for j in range(n))
 for i in range(len(pts)-1):
  for j in range(n): fs.append((i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j))
 raw(vs,fs,col,role,True)

def blob(center, dims, col, rot=(0,0,0),role='Matte'):
 t=Vector(center); T=Euler(rot).to_matrix(); n=10; vs=[T@Vector((0,0,-dims[2]))+t]; fs=[]
 for k in range(1,6):
  a=pi*k/6
  for j in range(n): vs.append(T@Vector((dims[0]*sin(a)*cos(j*2*pi/n),dims[1]*sin(a)*sin(j*2*pi/n),-dims[2]*cos(a)))+t)
 vs.append(T@Vector((0,0,dims[2]))+t)
 for j in range(n):
  jj=(j+1)%n; fs.append((0,1+jj,1+j)); fs.append((len(vs)-1,41+j,41+jj))
  for k in range(4): fs.append((1+k*n+j,1+k*n+jj,1+(k+1)*n+jj,1+(k+1)*n+j))
 raw(vs,fs,col,role,True)

cream=['cream','plaster','sand']; brick=['peach','plaster','sand','plaster','stone','cream']; wood=['wood_light','wood','wood_mid']; teal=['seafoam','jade','petrol']; terr=['peach','coral','red']; gray=['lightgray','silver','gray']; flora_colors=['lime','leaf_yellow','leaf','leaf_mid','moss','sage']

def wall(length, height, apertures, x,y,z=0, yaw=0, tint='plaster'):
 # Rectilinear load-bearing shell; separate, staggered masonry veneer bounded by true openings.
 cz=cos(yaw); sz=sin(yaw)
 def put(s,z0,w,h,depth,offset,c,bev): box(x+cz*s-sz*offset,y+sz*s+cz*offset,z+z0,w,depth,h,c,bev,(0,0,yaw))
 cuts=sorted({-length/2,length/2,*[q for a,b,l,h in apertures for q in (a,b)]}); zz=sorted({0,height,*[q for a,b,l,h in apertures for q in (l,h)]}); filled=lambda s,z0:not any(a<s<b and l<z0<h for a,b,l,h in apertures)
 for a,b in zip(cuts,cuts[1:]):
  for l,h in zip(zz,zz[1:]):
   if filled((a+b)/2,(l+h)/2): put((a+b)/2,(l+h)/2,b-a,h-l,.25,0,tint,.031)
 for j in range(math.ceil(height/.43)):
  lo=j*.43+.018; hi=min(height,lo+.38)
  if hi-lo<.1: continue
  intervals=[(-length/2+.026,length/2-.026)]
  for a,b,l,h in apertures:
   if lo<h and hi>l: intervals=[p for aa,bb in intervals for p in ((aa,min(bb,a-.035)),(max(aa,b+.035),bb)) if p[1]-p[0]>.11]
  for aa,bb in intervals:
   at=aa; i=0
   while at<bb-.13:
    end=min(bb,at+(0.62 if (j%2 and i==0) else rng.uniform(.93,1.57)))
    if bb-end<.21: end=bb
    c=rng.choices(brick,weights=[1,7,6,5,1,3])[0]; dep=rng.uniform(.07,.14)
    put((at+end)/2,(lo+hi)/2,end-at-.025,hi-lo,dep,-.121,c,.035); at=end; i+=1

# Offset corner of continuous deck: masonry paving and sandy, stepped coping.
part('deck')
for j in range(12):
 y=-6.6+j*1.2
 for i in range(16):
  if (j==0 and i in (0,15)) or (j==11 and i in (0,1,15)): continue
  x=-9+i*1.2
  box(x,y,.173,1.2,1.2,.146,'stone',.038)
  box(x,y,.2675,1.16,1.16,.065,rng.choices(['sand','plaster','cream','stone'],[7,6,4,2])[0],.024)
for x in (-6.9,-2.3,2.3,6.9):
 for y in (-5.87,5.87): box(x,y,.06,.73,.73,.12,['silver','steel','slate'],.039,role='Metal')
for x in (-8.4,8.4):
 for y in (-5.99,6): box(x,y,.33,1.4,.25,.22,cream,.05)
part('pontoon')
box(0,0,-1.15,17.35,12.9,2.30,['gray','slate','steel'],.23)
for k in range(4):
 z=-.29-k*.57
 for j in range(14):
  x=(j-6.5)*1.23+(.25 if k%2 else 0); w=1.17 if j not in (0,13) else .92
  for y in (-6.45,6.45): box(x,y,z,w,.54,.53,rng.choice(['gray','slate','steel','silver','stone']),.078)
 for j in range(10):
  y=(j-4.5)*1.28+(.28 if k%2 else 0)
  for x in (-8.67,8.67): box(x,y,z,.52,1.22,.53,rng.choice(['gray','slate','steel','silver','stone']),.075)
for x in (-6.9,-2.3,2.3,6.9):
 for y in (-5.87,5.87): box(x,y,-1.10,.55,.55,2.17,['silver','steel','slate'],.082)
part('dock')
for i in range(8): box(0,-i*.39,.20,2.45,.365,.2,wood if i%2 else ['wood','wood_mid','wood_dark'],.065)
for x in (-1.02,1.02): box(x,-1.37,.12,.23,3.12,.19,['wood','wood_dark','bark'],.045)
for x in (-1.06,1.06):
 box(x,-2.82,.43,.24,.24,.67,wood,.04); box(x,-2.82,.73,.3,.3,.10,['wood_edge','honey','wood'],.032)
part('fender')
for r in (.40,.37):
 tube([(r*cos(i*2*pi/32),0,.54+r*sin(i*2*pi/32)) for i in range(33)],.11,'rubber' if r==.40 else 'slate')
tube([(-.13,0,.90),(-.12,.16,1.15),(0,.27,1.25),(.13,.16,1.15),(.13,0,.90)],.033,'wood_mid')
part('cleat')
box(0,0,.08,.45,.46,.16,gray,.04,role='Metal'); box(0,0,.24,.24,.24,.30,teal,.039,role='Metal'); box(0,0,.43,.54,.25,.13,['silver','steel','slate'],.045,role='Metal')
part('post')
box(0,0,2.45,.5,.5,4.9,cream,.095,lean=.054)
for z in (.17,4.72): box(.054*z,0,z,.59,.58,.31,wood,.065)

part('shop_shell')
wall(15.6,4.9,[(-5.9,-4.15,0,3.1),(-2.15,.03,.73,3.24),(2.1,6.64,.62,3.35)],0,-4.9)
wall(15.6,4.9,[(-5.25,-2.88,1.10,3.17),(3.32,5.02,0,3.1)],0,4.9,yaw=pi)
wall(9.55,4.9,[(-2.0,.45,1.07,3.25)],-7.8,0,yaw=-pi/2)
wall(9.55,4.9,[(-1.25,.95,1.07,3.25)],7.8,0,yaw=pi/2)
for x in (-7.4,7.4): box(x,-4.78,4.6,.50,.40,.38,wood,.062)
part('home_shell')
wall(15.6,4.9,[(-6.4,-4.65,0,3.1),(-3.22,-.86,1.61,3.71),(.12,1.23,2.34,3.50),(2.18,6.78,1.38,3.69)],0,-4.9,tint='sand')
wall(15.6,4.9,[(-5.65,-3.29,1.61,3.71),(2.74,4.49,0,3.10)],0,4.9,yaw=pi,tint='sand')
wall(9.55,4.9,[(-2.2,.16,1.61,3.71)],-7.8,0,yaw=-pi/2,tint='sand')
wall(9.55,4.9,[(-1,1.36,1.61,3.71)],7.8,0,yaw=pi/2,tint='sand')
part('roof_room')
wall(4.85,3.1,[(-1.12,1.24,.84,2.94)],0,-1.85,tint='cream')
wall(4.85,3.1,[(-.86,.89,0,3.0)],0,1.85,yaw=pi,tint='cream')
wall(3.45,3.1,[(-.54,.57,1.03,2.19)],-2.425,0,yaw=-pi/2,tint='cream')
wall(3.45,3.1,[],2.425,0,yaw=pi/2,tint='cream')
part('floor')
box(0,0,-.10,15.67,9.87,.20,cream,.047)
for j in range(12):
 for x in (-5.76,-1.91,1.94,5.79): box(x,-4.50+j*.814,-.019,3.80,.785,.037,rng.choice(wood),.009)
part('roof')
box(0,0,-.10,16.12,10.38,.20,cream,.045)
for j in range(8):
 for i in range(13): box(-7.5+i*1.25,-4.55+j*1.30,-.027,1.22,1.26,.053,rng.choice(['cream','sand','plaster','stone']),.018)
for y in (-5.16,5.16):
 box(0,y,.08,16.16,.24,.28,cream,.052)
for x in (-8.00,8.00): box(x,0,.08,.23,10.25,.28,cream,.052)

part('red_roof')
for side in (-1,1):
 angle=-side*.32
 box(0,side*1.1,.52,5.43,2.36,.18,['red','coral','red_dark'],.05,(angle,0,0))
 for i in range(12):
  x=-2.54+i*.46
  for j in range(3):
   y=side*(.31+j*.77); z=.98-abs(y)*.33
   box(x,y,z,.44,.80,.105,rng.choice(terr[1:]+['red_dark']),.031,(angle,0,0)); box(x-.19,y,z+.076,.072,.83,.10,['peach','coral','red'],.03,(angle,0,0))
box(0,0,1.00,5.50,.25,.24,terr,.065)
part('bay_roof')
box(0,0,.20,5.3,1.45,.18,['red','coral','red_dark'],.052,(.27,0,0))
for i in range(12):
 x=-2.49+i*.452; box(x,0,.31,.421,1.44,.13,rng.choice(terr),.036,(.27,0,0)); box(x-.18,0,.39,.07,1.45,.09,terr,.026,(.27,0,0))

part('stairs')
# local ascent in +X; ground starts at x=-6.2 on the walkway, then enters the 2F side landing.
for i in range(26):
 x=-3.38+i*.26; z=.10+(i+1)*5.1/26
 box(x,0,z,.274,1.62,.12,teal,.028)
 box(x+.10,0,z+.053,.047,1.57,.035,'seafoam',.01)
for y in (-.84,.84):
 beam((-3.55,y,.15),(3.4,y,5.22),.22,.25,teal,.045)
 beam((-3.50,y,1.24),(3.40,y,6.34),.105,.135,teal,.025)
 for x in (-3.48,-1.83,-.13,1.57,3.38):
  z=.24+(x+3.38)*5.1/6.76; beam((x,y,z),(x,y,z+1.04),.13,.13,teal,.027)
part('roof_stairs')
for i in range(21): box(0,-2.10+i*.215,.16+(i+1)*5.1/21,1.15,.236,.13,teal,.023)
for x in (-.63,.63):
 beam((x,-2.23,.20),(x,2.35,5.3),.17,.20,teal,.027)
 beam((x,-2.2,1.25),(x,2.33,6.35),.11,.13,teal,.025)
 for i in (0,7,14,21):
  y=-2.2+i*.215; z=.24+i*5.1/21; beam((x,y,z),(x,y,z+1.05),.10,.10,teal,.024)

def railseg(w):
 for x in (-w/2+.08,w/2-.08): box(x,0,.62,.19,.19,1.24,wood,.045); box(x,0,1.24,.26,.26,.09,['wood_edge','honey','wood'],.022)
 for z in (.19,1.10): box(0,0,z,w,.16,.16,wood,.031)
 for i in range(1,8): box(-w/2+i*w/8,0,.63,.105,.105,.80,rng.choice(wood),.022)
part('rail'); railseg(3.74)
part('landing')
box(0,0,-.10,3.48,1.78,.2,cream,.062)
for j in range(4): box(0,-.64+j*.43,-.027,3.42,.407,.053,wood,.019)
for x in (-1.46,1.46): beam((x,.53,-.78),(x,-.65,-.11),.16,.17,teal,.03)
# The outside rail is open at the left-hand stair entry.
for x in (-.16,.54,1.24,1.61): box(x,-.79,.52,.13,.16,1.04,teal,.025)
box(.73,-.79,1.04,1.9,.18,.14,teal,.03)

def glazing(w,h,x=0,z=0,shutters=False):
 box(x,.05,z,w-.18,.095,h-.18,'petrol',.028)
 for i in range(3):
  X=x+(i-1)*w*.285
  for j in range(2): box(X,-.021,z+(j-.5)*h*.425,w*.268,.048,h*.39,['ice','sky','aqua','sage_gray','teal','ice'][(i+2*j)%6],.018,role='Gloss')
 for xx in (-w/2,-w/6,w/6,w/2): box(x+xx,-.105,z,.115,.17,h+.08,wood,.027)
 for zz in (-h/2,0,h/2): box(x,-.105,z+zz,w+.16,.17,.118,wood,.025)
 box(x,-.16,z-h/2-.11,w+.22,.37,.16,['wood_edge','wood_light','wood_mid'],.038)
 if shutters:
  for side in (-1,1):
   X=x+side*(w/2+.29); box(X,-.16,z,.55,.14,h+.04,teal,.046,(0,-side*.036,side*.12))
   for j in range(10): box(X,-.246,z+(j-4.5)*h*.092,.48,.069,.078,['seafoam','jade','fern'][j%3],.012,(.16,0,side*.12))
part('window'); glazing(2.32,2.06,shutters=True)
part('small_window'); glazing(1.08,1.11)
part('bay')
box(0,0,.02,4.92,.95,.34,wood,.07)
for x in (-1.59,0,1.59): glazing(1.53,1.82,x,1.22)
for x in (-2.42,2.42):
 box(x,.31,1.22,.13,.8,1.84,'wood_dark',.045); box(x+(.073 if x>0 else -.073),.30,1.26,.056,.51,1.43,'aqua',.016,role='Gloss')
for z in (.28,2.24): box(0,0,z,4.92,.87,.18,['wood_light','wood','wood_mid'],.038)
part('door')
for x in (-.88,.88): box(x,0,1.53,.14,.29,3.05,wood,.042)
box(0,0,3.035,1.90,.31,.14,wood,.04); box(0,0,.034,1.84,.42,.068,['wood_light','wood','wood_mid'],.021)
# Open panel at the right jamb; leaves a genuine open doorway.
a=-.97
for i in range(4):
 lx=(i+.5)*.37; box(.78-lx*cos(a),lx*sin(a),.87,.37,.14,1.65,wood,.028,(0,0,-a))
 lx=(i+.5)*.37; box(.78-lx*cos(a),lx*sin(a),2.23,.37,.12,1.05,['sky','aqua','ice','sage_gray'][i],.018,(0,0,-a),'Gloss')
for lx in (.04,1.47): box(.78-lx*cos(a),lx*sin(a),1.53,.125,.16,2.91,wood,.03,(0,0,-a))
for z in (1.68,2.78): box(.78-.74*cos(a),.74*sin(a),z,1.53,.17,.13,wood,.03,(0,0,-a))
blob((.78-1.26*cos(a),1.26*sin(a)-.09,1.36),(.08,.08,.08),'gold',role='Metal')

# Sewn arced fabric panels. Front -Y. A visible hem wraps down at the outer edge.
def awning(w,depth,n,pair):
 for i in range(n):
  x0=-w/2+i*w/n; x1=x0+w/n; v=[]
  for y,h in ((depth/2,.69),(depth*.16,.615),(-depth*.12,.43),(-depth*.36,.19),(-depth/2,.11),(-depth/2-.051,-.12)):
   v.extend(((x0,y,h),(x1,y,h)))
  raw(v,[(2*j,2*j+1,2*j+3,2*j+2) for j in range(5)],[pair[i%2]]*4+[pair[2+i%2]])
  if i%2==0: tube([(x0,depth/2,.702),(x0,depth*.16,.625),(x0,-depth*.12,.44),(x0,-depth*.36,.198),(x0,-depth/2,.12)],.024,pair[i%2])
 for x in (-w*.45,w*.45): beam((x,depth/2,-.31),(x,-depth/2,.09),.085,.085,wood,.014)
 tube([(-w/2,-depth/2,.09),(w/2,-depth/2,.09)],.048,'wood_mid')
part('awning'); awning(9.8,1.87,14,['coral','cream','red','sand'])
part('side_awning'); awning(3.50,1.60,6,['fern','cream','jade','plaster'])
part('sail')
for x,y,h in [(-3.20,-1.63,2.76),(3.2,-1.63,2.18),(-3.2,1.63,3.10),(3.2,1.63,3.65)]:
 box(x,y,h/2,.16,.16,h,wood,.043,lean=.018 if x>0 else -.018); blob((x+( .03 if x>0 else -.03),y,h+.04),(.11,.11,.135),'wood_mid')
v=[]; n=12
for j in range(n+1):
 t=j/n
 for i in range(n+1):
  u=i/n; x=(2*u-1)*(3.16-.42*sin(pi*t)); y=(2*t-1)*(1.61-.37*sin(pi*u)); z=(1-t)*(2.75*(1-u)+2.18*u)+t*(3.09*(1-u)+3.64*u)-.64*(.44*sin(pi*u)+.35*sin(pi*t)); v.append((x,y,z))
fs=[]; cs=[]
for j in range(n):
 for i in range(n):
  k=j*(n+1)+i; fs.append((k,k+1,k+n+2,k+n+1)); cs.append('honey' if i in (0,n-1) or j in (0,n-1) else 'cream' if i<9 else 'sand')
raw(v,fs,cs,smooth=True)
for idx in ([i for i in range(n+1)],[n*(n+1)+i for i in range(n+1)],[i*(n+1) for i in range(n+1)],[i*(n+1)+n for i in range(n+1)]): tube([v[i] for i in idx],.034,'honey')
part('umbrella')
box(0,0,1.43,.12,.12,2.86,wood,.029,lean=-.022)
v=[(0,0,3.20)]; n=12
for r,h in ((.75,3.06),(1.51,2.78)):
 for i in range(n): v.append((r*cos(i*2*pi/n),r*sin(i*2*pi/n),h))
raw(v,[(0,1+i,1+(i+1)%n) for i in range(n)]+[(1+i,13+i,13+(i+1)%n,1+(i+1)%n) for i in range(n)],['cream','sand']*n)
for i in range(n):
 a=i*2*pi/n; b=(i+1)*2*pi/n; tube([v[0],v[1+i],v[13+i]],.022,'honey'); beam((1.51*cos(a),1.51*sin(a),2.73),(1.51*cos(b),1.51*sin(b),2.73),.11,.13,'plaster',.018)

part('tank')
for x in (-.98,.98):
 for y in (-.90,.90): box(x,y,1.05,.27,.27,2.10,wood,.06)
 for sign in (-1,1): beam((x,-.9,.21 if sign>0 else 1.78),(x,.9,1.78 if sign>0 else .21),.12,.15,wood,.028)
for y in (-.90,.90):
 for sign in (-1,1): beam((-.98,y,.24 if sign>0 else 1.78),(.98,y,1.78 if sign>0 else .24),.13,.15,wood,.027)
box(0,0,2.12,2.53,2.32,.24,wood,.068)
lathe(0,0,2.24,[(0,1.12),(.12,1.36),(.28,1.45),(2.48,1.45),(2.62,1.40),(2.77,1.16),(2.91,.73),(2.97,.30)],['gray','silver','lightgray','silver','lightgray','cloud'],32,'Metal')
for z in (2.57,3.28,4.03,4.66): lathe(0,0,z,[(0,1.44),(.054,1.49),(.125,1.49),(.16,1.445)],['gray','silver','lightgray'],32,'Metal')
lathe(0,0,5.25,[(0,.31),(.13,.31),(.18,.27)],gray,20,'Metal')
tube([(1.1,.30,4.91),(1.63,.30,4.91),(1.82,.30,4.70),(1.82,.30,.31),(1.70,.30,.15)],.09,'steel','Metal')
for z in (.5,2.17,4.21): box(1.80,.30,z,.25,.27,.15,gray,.021,role='Metal')
part('ac')
box(0,0,.56,1.49,.53,1.12,['cloud','lightgray','silver'],.071)
lathe(-.29,-.287,.57,[(0,.38),(.043,.40),(.095,.38)],['silver','gray','slate'],24,'Metal',(pi/2,0,0))
for a in range(7):
 z=.57+(a-3)*.092; w=.67-abs(a-3)*.055; box(-.29,-.389,z,w,.051,.045,'silver',.011,role='Metal')
for i in range(5): box(.45,-.284,.29+i*.134,.31,.042,.048,'gray',.014,role='Metal')
part('laundry')
for x in (-2.08,2.08): box(x,0,1.01,.119,.119,2.02,wood,.027,lean=-.035 if x<0 else .025)
tube([(-2.11+i*.211,0,1.94-.31*sin(i*pi/20)) for i in range(21)],.025,'wood_dark')
for i,(x,w,h,col) in enumerate([(-1.42,.83,.67,'ice'),(-.52,.78,.89,'lilac'),(.44,.77,.73,'yellow'),(1.34,.62,.57,'cream')]):
 top=1.92-.31*cos(x*pi/4.3); v=[(x-w/2+w*k/10,.075*sin(k*.85)+j*.08,top-j*h-.055*sin(k*pi/10)) for j in (0,1) for k in range(11)]; raw(v,[(k,k+1,k+12,k+11) for k in range(10)],['sand' if k in (0,9) else col for k in range(10)],smooth=True)
 for X in (x-w*.39,x+w*.39): box(X,0,top+.02,.054,.056,.121,wood,.009)

part('counter')
box(0,0,.65,3.16,.86,1.30,teal,.07); box(0,0,1.36,3.29,1.02,.16,wood,.048)
for x in (-1.14,-.38,.38,1.14): box(x,-.45,.69,.66,.072,.86,['seafoam','fern','jade'],.04)
box(.96,.08,1.58,.46,.44,.32,gray,.05); box(.96,-.09,1.77,.37,.15,.12,'petrol',.031)

def shelf(w,h,depth,rows):
 for x in (-w/2,w/2): box(x,0,h/2,.14,depth,h,wood,.036)
 box(0,depth*.44,h/2,w,.13,h,'wood_dark',.028)
 for i in range(rows+1):
  z=.13+i*(h-.22)/rows; box(0,0,z,w,depth,.14,wood,.036)
  if i==rows: continue
  for j in range(8 if w>2 else 5):
   x=-w*.41+j*w*.113 if w>2 else -w*.37+j*w*.185; c=['cream','honey','wood_light','ochre','coral','aqua','fern','seafoam'][rng.randrange(8)]; b=rng.uniform(.22,.47)
   if (i+j)%3==0: box(x,-.02,z+.08+b/2,.22,.27,b,[c,c,'wood_mid'],.027); box(x,-.169,z+b*.50+.08,.146,.026,.11,'cream',.008)
   else: lathe(x,-.03,z+.08,[(0,.088),(.045,.108),(b*.70,.108),(b*.82,.072),(b,.069)],[c,c,'cream',c],10)
part('shelf'); shelf(2.45,3.08,.61,4)
part('stall'); shelf(2.12,2.15,.69,3)
for i in range(4): box(-.79+i*.54,-.36,.16,.49,.14,.24,wood,.031)
part('table')
for x in (-.66,.66):
 for y in (-.49,.49): box(x,y,.52,.14,.14,1.04,wood,.04,lean=.05 if x>0 else -.05)
box(0,0,1.04,1.69,1.30,.16,wood,.054)
for i in range(8):
 for j in range(6): box(-.73+i*.208,-.54+j*.216,1.133,.206,.214,.047,['cream','blush','coral'][min(2,i%2+j%2)],.008)
for y in (-.68,.68): box(0,y,1.03,1.67,.074,.18,['blush','coral','pink'],.023)
for x in (-.44,.44): lathe(x,0,1.16,[(0,.15),(.035,.174),(.065,.16)],['cream','sand'],16)
part('chair')
for x in (-.30,.30):
 for y in (-.28,.28): box(x,y,.30,.105,.105,.60,wood,.024,lean=.034 if x>0 else -.034)
for x in (-.3,.3): box(x,.29,.88,.11,.11,.68,wood,.03,lean=-.035)
box(0,0,.59,.78,.74,.14,wood,.047); box(0,0,.692,.65,.61,.12,['butter','honey','ochre'],.052)
for z in (.99,1.20): box(0,.29,z,.71,.12,.12,wood,.027)
part('bed')
for x in (-.98,.98):
 for y in (-1.49,1.48): box(x,y,.36,.17,.17,.72,wood,.034)
box(0,0,.47,2.18,3.24,.45,wood,.063); box(0,0,.79,2.11,3.08,.34,['cream','sand','plaster'],.13)
box(0,1.58,.89,2.20,.15,1.00,wood,.062)
for x in (-.48,.48): box(x,1.02,1.005,.77,.63,.22,['white','cream','sand'],.105,(0,0,x*.16))
for j in range(11):
 for i in range(10): box(-.95+i*.212,-1.43+j*.203,.982,.212,.203,.073,['blush','coral','pink_light'][min(2,i%2+j%2)],.019)
for x in (-1.064,1.064): box(x,-.416,.84,.075,2.14,.28,['blush','coral','pink_light'],.033)
part('nightstand')
box(0,0,.45,.95,.81,.84,wood,.063); box(0,0,.91,1.02,.86,.14,['wood_edge','wood_light','wood_mid'],.04)
for z in (.28,.64): box(0,-.414,z,.82,.064,.27,wood,.031); box(0,-.47,z,.26,.08,.07,'wood_dark',.021)
part('rug')
for j in range(11):
 for i in range(15): box((i-7)*.16,(j-5)*.16,.024,.161,.161,.052,'coral' if (min(j,10-j,i,14-i) in (0,2)) else 'teal' if (abs(i-7)+abs(j-5)<5) else ['honey','seafoam','aqua'][(i+j)%3],.012)
for i in range(15):
 for j in (-1,1): box((i-7)*.16,j*.92,.021,.06,.14,.038,'sand',.012)
part('partition')
wall(3.45,3.7,[(-.53,.92,0,2.74)],0,0,tint='mint_white')
for x in (-.56,.95): box(x,-.03,1.39,.15,.36,2.78,wood,.04)
box(.20,-.03,2.77,1.59,.36,.16,wood,.05)
part('bath')
box(-.77,0,.52,1.15,.63,1.04,teal,.058); box(-.77,0,1.08,1.31,.72,.15,cream,.045)
lathe(-.77,0,1.15,[(0,.23),(.08,.34),(.225,.38),(.26,.36),(.247,.31),(.085,.24)],['cream','snow','cloud','lightgray','stone'],24)
tube([(-.77,.29,1.16),(-.77,.29,1.54),(-.77,.23,1.62),(-.77,.09,1.62),(-.77,.063,1.53)],.041,'silver','Metal')
box(.74,.25,.74,.68,.33,.92,['snow','cloud','lightgray'],.085)
lathe(.74,-.11,.03,[(0,.26),(.1,.32),(.37,.24),(.43,.36),(.58,.39),(.64,.36),(.60,.26),(.52,.20)],['cream','snow','cloud','lightgray'],24)
part('crate')
box(0,0,.45,1.02,.90,.9,wood,.064)
for y in (-.476,.476):
 for z in (.13,.46,.77): box(0,y,z,.98,.081,.27,rng.choice(wood),.036)
 for x in (-.43,.43): box(x,y,.46,.124,.102,.90,['wood_edge','wood_light','wood_mid'],.047)
 beam((-.4,y,.20),(.40,y,.75),.109,.09,wood,.027)
part('planter')
for x in (-.66,.66): box(x,0,.30,.14,.89,.60,wood,.045)
for y in (-.43,.43):
 for j in range(2): box(0,y,.15+j*.29,1.33,.14,.275,['wood_light','wood','wood_mid'],.038)
box(0,0,.438,1.23,.74,.22,['wood_dark','bark','darkwood'],.023)
for x in (-.61,.61):
 for y in (-.46,.46): box(x,y,.32,.15,.12,.56,['wood_edge','wood_light','wood_mid'],.031)
part('pot')
lathe(0,0,0,[(0,.24),(.073,.32),(.48,.42),(.51,.47),(.61,.47),(.635,.423),(.59,.35),(.47,.31)],['peach','wood_mid','coral','peach','coral','red','wood_dark'],18)
lathe(0,0,.47,[(0,.33),(.045,.34)],['bark','darkwood'],18)
part('foliage')
for i in range(16):
 a=i*2.39996; z=rng.uniform(.22,1.02); r=rng.uniform(.14,.62); x,y=r*cos(a),r*sin(a)
 tube([(0,0,.04),(x*.56,y*.54,z*.48),(x,y,z)],.026,'sage'); blob((x,y,z),(.13,.28,.078),rng.choice(flora_colors),(rng.uniform(-1.05,1.10),.12,a-pi/2))
part('vine')
for side in (-1,1):
 for i in range(10):
  z=i*.27+.1; x=.20*sin(i*.64+side)+side*.12; tube([(x,.025,z),(x+.07,.025,z+.27)],.026,'leaf_dark'); blob((x+side*.15,-.035,z),(.18,.13,.073),flora_colors[(i+(side+1)//2)%len(flora_colors)],(-.9,side*.26,side*.43))
part('flowers')
for i in range(6):
 a=i*2.39996; r=.27+.045*(i%2); x=r*cos(a); y=r*sin(a); z=.54+i*.080
 tube([(0,0,.02),(x*.55,y*.52,z*.52),(x,y,z)],.028,'fern')
 for j in range(5):
  p=j*2*pi/5; blob((x+.121*cos(p),y+.121*sin(p),z),(.133,.082,.064),['lavender','lilac','white','blush','pink_light','lilac'][i],(.12,.2,p))
 blob((x,y,z+.051),(.102,.10,.064),'gold')
 blob((x*.65,y*.68,z*.50),(.12,.24,.059),'moss',(a*.22,.41,a))

# Create one disconnected-but-editable baked mesh per material role in each master collection.
def make_asset(k,role,dat,origin,col):
 v,f,cs,ss=dat; m=bpy.data.meshes.new(k+'_'+role); m.from_pydata([Vector(q)-origin for q in v],[],f); m.update(); m.materials.append(mats[role]); uv=m.uv_layers.new(name='PaletteUV'); uv.active_render=True
 for p,c,smooth in zip(m.polygons,cs,ss):
  p.use_smooth=smooth; cx,cy=colors[c]; n=len(p.loop_indices)
  for j,idx in enumerate(p.loop_indices):
   a=2*pi*j/n; uv.data[idx].uv=((cx+.50+.20*cos(a))/8,(cy+.50+.20*sin(a))/8)
 o=bpy.data.objects.new('Mesh_'+k+'_'+role,m); col.objects.link(o)

for k,data in geo.items():
 v=[p for d in data.values() for p in d[0]]; lo=[min(p[i] for p in v) for i in range(3)]; hi=[max(p[i] for p in v) for i in range(3)]
 origin=Vector(((lo[0]+hi[0])/2,(lo[1]+hi[1])/2,lo[2])); origins[k]=origin
 c=kits[k]=coll('MASTER_'+k); c.use_fake_user=True; c.asset_mark(); c['asset_id']=specs[k]['component_id']; c['class']=specs[k]['building_class'] or 'not_a_building'
 root=bpy.data.objects.new('Root_'+k,None); c.objects.link(root)
 for role,dat in data.items():
  make_asset(k,role,dat,origin,c); c.objects.get('Mesh_'+k+'_'+role).parent=root
 catalog.append(dict(**specs[k],collection=c.name,bounds=[[-(hi[0]-lo[0])/2,-(hi[1]-lo[1])/2,0],[(hi[0]-lo[0])/2,(hi[1]-lo[1])/2,hi[2]-lo[2]]],material_roles=['SEA_'+s for s in data],triangles=sum(sum(len(f)-2 for f in v[1]) for v in data.values()),geometry_fingerprint=hashlib.sha256(repr(data).encode()).hexdigest()))
assert set(kits)==set(specs)

def pos(k,x=0,y=0,z=0,yaw=0,rot=(0,0,0),scale=1,stage=0,layer=None,tag=None):
 sp=specs[k]; col=layer or (base if sp['building_class']=='underwater' else flora if sp['category']=='flora' else structure if sp['building_class']=='above_water' else props)
 rot=(rot[0],rot[1],yaw+rot[2]); M=Euler(rot,'XYZ').to_matrix(); p=Vector((x,y,z))+M@(origins[k]*scale)
 n=f'{len(poses)+1:03d} {sp["name"]}'; o=bpy.data.objects.new(n,None); o.empty_display_type='PLAIN_AXES'; o.empty_display_size=.18; col.objects.link(o); o.instance_type='COLLECTION'; o.instance_collection=kits[k]; o.rotation_euler=rot; o.scale=(scale,)*3; o.location=p
 o['component_key']=k; o['cut_layer']=tag or ''; o['landing_group']=stage
 poses.append((o,p,stage))

pos('pontoon',stage=0); pos('deck',stage=1); pos('dock',-1.3,-7.12,stage=2)
for x in (-6.9,-3.8,1.05,6.8): pos('fender',x,-7.12,-.93,stage=2)
for y in (-4.9,.3,4.8): pos('fender',-9.13,y,-.92,-pi/2,stage=2)
for x,y in [(-3.0,-6.7),(.37,-6.7),(-8.84,5.3),(8.8,-5.8)]: pos('cleat',x,y,.3,stage=2)
# The upper shell uses one common yaw plus coherent placement offsets; floors stay level.
A=(0,.79,.3); B=(-.18,.84,5.4); T=(-.18,.84,10.5); yaw2=math.radians(-1.6)
def upper(k,xx,yy,zz,yaw=0,**kwargs):
 x=B[0]+xx*cos(yaw2)-yy*sin(yaw2); y=B[1]+xx*sin(yaw2)+yy*cos(yaw2)
 pos(k,x,y,B[2]+zz,yaw+yaw2,**kwargs)
pos('shop_shell',*A,stage=3,tag='L1'); upper('floor',0,0,0,stage=5,tag='L2'); upper('home_shell',0,0,0,stage=6,tag='L2'); upper('roof',0,0,5.1,stage=8,tag='roof')
for x in (-7.43,7.44):
 for y in (-4.77,4.78): pos('post',x,y+.79,.3,stage=3,tag='L1')
for x,y,ang in [(-5.03,-4.99,0),(-4.18,4.99,pi)]: pos('door',x,y+.79,.30,ang,stage=4,tag='L1')
for x,y,ang in [(-7.91,.76,-pi/2),(7.91,-.15,pi/2),(4.07,5.02,pi),(-1.10,-4.98,0)]: pos('window',x,y+.79,2.44,ang,stage=4,tag='L1')
upper('door',-5.51,-4.96,0,stage=7,tag='L2'); upper('door',-3.61,4.96,0,pi,stage=7,tag='L2')
for x,y,ang in [(-2.03,-5.00,0),(-7.94,1.02,-pi/2),(7.94,.17,pi/2),(4.47,5.0,pi)]: upper('window',x,y,2.66,ang,stage=7,tag='L2')
upper('small_window',.67,-5.00,2.91,stage=7,tag='L2'); upper('bay',4.47,-5.12,1.37,stage=7,tag='L2'); upper('bay_roof',4.47,-5.16,3.80,stage=7,tag='L2',rot=(0,-.032,0))
pos('awning',2.03,-4.99,3.62,stage=4,tag='L1',rot=(0,-.033,0)); upper('side_awning',-5.49,-5.48,3.21,stage=7,tag='L2')
# Front staircase rises toward left; the upper end meets the side-entry landing.
upper('landing',-5.46,-5.72,0,stage=7,tag='L2'); pos('stairs',-2.82,-5.67,.245,pi,stage=7,tag='L2')
upper('roof_stairs',-3.52,5.83,-.17,pi/2,stage=8,tag='roof'); upper('landing',-5.61,5.38,5.10,pi,stage=8,tag='roof')
upper('roof_room',-5.13,-.67,5.10,stage=9,tag='roof'); upper('red_roof',-5.13,-.67,8.14,yaw=.028,rot=(0,-.035,0),stage=10,tag='roof'); upper('window',-5.13,-2.62,6.99,stage=10,tag='roof'); upper('small_window',-7.58,-.67,6.67,-pi/2,stage=10,tag='roof'); upper('door',-5.15,1.26,5.10,pi,stage=10,tag='roof')
for x in (-5.95,-1.99,1.97,5.92):
 for y in (-4.99,4.99): upper('rail',x,y,5.25,stage=9,tag='roof')
for x in (-7.93,7.93):
 for y in (-2.51,1.25): upper('rail',x,y,5.25,pi/2,stage=9,tag='roof')
upper('sail',-.08,1.73,5.12,-.065,stage=11,tag='roof'); upper('tank',5.63,2.42,5.12,.074,rot=(0,-.021,0),stage=11,tag='roof'); upper('laundry',-.13,-2.61,5.13,stage=11,tag='roof'); upper('ac',7.88,2.78,2.23,pi/2,stage=7,tag='L2')
for x in (2.55,5.22): pos('stall',x,-4.0,.3,stage=4,tag='L1'); pos('stall',x,-3.53,.3,pi,stage=4,layer=interior,tag='L1')
for x in (-5.4,-2.62,.07,2.75,5.44): pos('shelf',x,5.12,.31,stage=4,layer=interior,tag='L1')
for x in (.5,4.2): pos('counter',x,1.2,.303,stage=4,layer=interior,tag='L1')
pos('table',-3.06,-.55,.305,stage=4,layer=interior,tag='L1')
for x in (-4.32,-1.85): pos('chair',x,-.55,.305,pi/2 if x>-3 else -pi/2,stage=4,layer=interior,tag='L1')
upper('bed',-4.83,2.61,.0,stage=7,layer=interior,tag='L2'); upper('nightstand',-3.09,3.49,.0,stage=7,layer=interior,tag='L2'); upper('nightstand',-6.55,3.49,.0,stage=7,layer=interior,tag='L2'); upper('rug',-.65,.5,.0,stage=7,layer=interior,tag='L2'); upper('shelf',-7.03,1.8,.0,-pi/2,stage=7,layer=interior,tag='L2'); upper('table',1.66,-2.34,.0,.12,stage=7,layer=interior,tag='L2'); upper('chair',2.91,-2.34,.0,pi/2,stage=7,layer=interior,tag='L2'); upper('partition',5.73,1.56,.0,stage=7,tag='L2'); upper('bath',5.56,4.13,.0,stage=7,layer=interior,tag='L2')
pos('table',-7.35,-4.24,.30,-.17,stage=4); pos('umbrella',-7.4,-4.4,.30,-.18,stage=4)
for x,y,a in [(-8.43,-4.30,-pi/2),(-6.24,-4.2,pi/2),(-7.38,-5.30,pi)]: pos('chair',x,y,.30,a,stage=4)
for x,y,a in [(-6.55,-6.26,.16),(8.15,-1.86,-.12),(-8.6,1.1,.11),(6.94,-5.95,.19)]: pos('crate',x,y,.30,a,stage=4)
upper('table',.54,1.02,5.10,-.13,stage=11,tag='roof'); upper('chair',1.7,1.04,5.10,pi/2,stage=11,tag='roof'); upper('crate',4.12,1.04,5.10,.15,stage=11,tag='roof')
# No grass meshes: only broad-leaved pots, vines and reference flower bunches.
for i,(x,y,s) in enumerate([(-8.52,4.9,1.23),(-8.28,-6.10,1),(-5.9,-6.55,.93),(-4.37,-6.52,.78),(4.1,-6.30,.86),(7.89,-6.2,1.40),(8.29,-4.52,.91),(8.69,.8,1.05),(8.30,3.7,1),(6.5,6.33,1.05),(-5.3,6.4,.86),(5.01,-4.56,.55),(3.22,-4.53,.55)]):
 k='pot' if i%3 else 'planter'; pos(k,x,y,.3,rng.uniform(-.22,.22),scale=s,stage=4)
 pos('foliage',x,y,.30+s*(.52 if k=='pot' else .48),i*.61,scale=s,stage=4)
 if i in (3,4,5,8): pos('flowers',x+.14,y-.11,.30+s*.51,i*.23,scale=s*.87,stage=4)
for i,(x,y,s) in enumerate([(-7.09,-3.97,.84),(-3.31,-4.61,1.04),(-2.18,-4.62,.88),(.78,-4.56,1.12),(2.19,-4.55,.87),(6.62,-3.76,.92),(7.04,-2.49,1.29),(6.95,.89,1.04),(6.97,3.99,1.4),(-.98,4.14,1),(-3.01,4.14,.98),(-5.84,3.98,1.04),(-6.72,1.98,.83)]):
 k='planter' if i%2 else 'pot'; upper(k,x,y,5.13,rot=(0,0,i*.01),scale=s,stage=11,tag='roof')
 upper('foliage',x,y,5.13+s*.47,yaw=i*.81,scale=s,stage=11,tag='roof')
 if i%4==1: upper('flowers',x+.19,y,5.13+s*.48,scale=s*.86,stage=11,tag='roof')
for x,y,z,s in [(-7.66,-5.06,7.24,1.20),(-3.18,-5.16,8.03,.94),(1.60,-5.12,7.02,1.27),(7.77,-4.99,7.06,1.27),(-6.81,-4.42,10.37,.91),(-9.45,-6.12,-1.62,.63),(6.4,-7.24,-1.72,.77),(-4.25,-7.33,-1.28,.55)]:
 pos('vine',x,y,z,scale=s,stage=11 if z>4 else 4,tag='roof' if z>4 else 'L1' if z>0 else None)

# All component instances get editable, staggered drop keys. Only vertical travel keeps the assembly registration fixed.
markers=[(1,'Drop starts'),(24,'Deck and mooring'),(42,'Ground-floor shops'),(62,'Upper residence'),(91,'Roof and terrace'),(122,'Assembled hold')]
for f,n in markers: S.timeline_markers.new(n,frame=f)
for idx,(o,p,stage) in enumerate(poses):
 start=1+stage*8+idx%5; end=start+16; height=5.8+stage*.69+(idx%4)*.36
 for f,lift in ((1,height),(start,height),(start+7,height*.79),(end,0),(end+3,.10 if stage>2 else .045),(end+7,0)):
  o.location=p+Vector((0,0,lift)); o.keyframe_insert(data_path='location',frame=f,group='Drop | global Z')
 o.animation_data.action.name='Drop '+o.name
 try:
  for fc in o.animation_data.action.layers[0].strips[0].channelbag(o.animation_data.action_slot).fcurves:
   for kpt in fc.keyframe_points: kpt.handle_left_type=kpt.handle_right_type='AUTO_CLAMPED'
 except AttributeError: pass

# Neutral studio environment; no water/sky objects and no interior light fixtures.
S.world=bpy.data.worlds.new('Sea studio'); S.world.use_nodes=True; nodes=S.world.node_tree.nodes; bg=next((n for n in nodes if n.type=='BACKGROUND'),None) or nodes.new('ShaderNodeBackground'); worldout=next((n for n in nodes if n.type=='OUTPUT_WORLD'),None) or nodes.new('ShaderNodeOutputWorld'); S.world.node_tree.links.new(bg.outputs[0],worldout.inputs['Surface']); bg.inputs[0].default_value=(.245,.38,.50,1); bg.inputs[1].default_value=.55
S.render.engine='BLENDER_EEVEE'; S.eevee.taa_render_samples=32; S.render.resolution_x=1200; S.render.resolution_y=1100; S.render.resolution_percentage=100
S.view_settings.view_transform='AgX'; S.view_settings.look='AgX - Medium High Contrast'; S.view_settings.exposure=.32

def cam(n, d, ctr, scale):
 data=bpy.data.cameras.new(n); o=bpy.data.objects.new(n,data); studio.objects.link(o); t=Vector(ctr); o.location=t+Vector(d); o.rotation_euler=(t-o.location).to_track_quat('-Z','Y').to_euler(); data.type='ORTHO'; data.ortho_scale=scale; data.clip_end=300; return o
S.camera=cam('01 Hero',(-25,-36,23),(0,0,6.30),30)
cam('02 Front',(0,-42,2),(0,0,6.30),26)
cam('03 Roof plan',(0,-.01,45),(-.1,.3,7),22)
cam('04 Rear',(25,34,21),(0,.2,6.5),29)
cam('05 Shop cutaway',(-24,-31,30),(0,.4,.9),20)
cam('06 Home cutaway',(-24,-31,30),(-.3,.9,5.9),19)
cam('07 Detail',(-16,-29,11),(3,-3.0,4.0),15.8)
anim=cam('08 Assembly',(-26,-39,18),(0,0,10.0),40)
for f,sc,z in [(1,44,14),(28,43,12.0),(81,38,9.3),(121,30,6.30),(150,30,6.30)]:
 anim.data.ortho_scale=sc; anim.data.keyframe_insert(data_path='ortho_scale',frame=f); anim.location.z=18+z; anim.keyframe_insert(data_path='location',frame=f)

def light(n,xyz,color,energ,sun=False):
 d=bpy.data.lights.new(n,'SUN' if sun else 'AREA'); o=bpy.data.objects.new(n,d); studio.objects.link(o); o.location=xyz; o.rotation_euler=(Vector((0,0,4))-o.location).to_track_quat('-Z','Y').to_euler(); d.color=color; d.energy=energ
 if sun: d.angle=.17
 else: d.shape='DISK'; d.size=16
light('Key sun',(-14,-20,27),(1,.91,.79),2.25,True); light('Sky bounce',(10,-13,16),(.80,.89,1),1800); light('Rim bounce',(9,15,21),(1,.87,.73),2400)

S.frame_set(150); bpy.context.view_layer.update()
for screen in bpy.data.screens:
 for area in screen.areas:
  if area.type=='VIEW_3D':
   a=area.spaces.active; a.region_3d.view_perspective='CAMERA'; a.shading.type='MATERIAL'; a.overlay.show_overlays=False
# Open in Blender without closing or resetting the original scene. Only remove pristine untitled starter data.
for old in list(bpy.data.scenes):
 if old!=S and sorted(o.name for o in old.objects)==['Camera','Cube','Light']:
  for o in list(old.objects): bpy.data.objects.remove(o,do_unlink=True)
  bpy.data.scenes.remove(old)
S.render.filepath='//'
blend=D/'ocean_market_courtyard_v001.blend'; image.filepath=str(P)
bpy.ops.wm.save_as_mainfile(filepath=str(blend),compress=True,relative_remap=False)
image.filepath=bpy.path.relpath(str(P),start=str(D)); bpy.ops.wm.save_as_mainfile(filepath=str(blend),compress=True,relative_remap=False)
# Write standalone scene packages in a separate Blender process after this assembly is saved.
for row in catalog:
 k=row['slug']; path=D/'component_packages'/k/(k+'.blend')
 row.update(instance_count=sum(o['component_key']==k for o,p,f in poses),component_blend=str(path.relative_to(R)))
dump(D/'component_catalog.json',dict(components=catalog,palette=str(P.relative_to(R)),palette_sha256=sha(P)))
dump(D/'component_instances.json',dict(coordinate_contract={'plane':'XY','up':'+Z','front':'-Y','godot_mapping':'(x,y,z) -> (x,z,-y)','rotation':'Euler XYZ radians'},instances=[dict(instance_id=o.name,component_key=o['component_key'],collection=o.instance_collection.name,location_m=list(p),rotation_euler_xyz_rad=list(o.rotation_euler),scale=list(o.scale),matrix=[list(row) for row in o.matrix_world],drop_phase=stage) for o,p,stage in poses]))
dump(D/'asset_manifest.json',dict(asset_id=S['asset_id'],source=str(blend.relative_to(R)),source_sha256=sha(blend),version='v001',building_class='above_water',water_layer='surface',runtime_status='pending',reference='reference.jpg',reference_sha256=plan['reference_sha256'],license=plan['reference_license'],component_catalog='component_catalog.json',component_instances='component_instances.json',component_count=len(kits),instance_count=len(poses),preview_only_lighting=True,exclusions=plan['exclusions']))
print('OMC_BUILD_OK',len(kits),len(poses),sum(r['triangles']*r['instance_count'] for r in catalog),flush=True)
