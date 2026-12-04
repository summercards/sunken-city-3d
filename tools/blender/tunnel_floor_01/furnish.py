import math
import random
from mathutils import Matrix, Vector

from forms import AQUA, BLUE, DARK, GLASS, GREEN, IRON, IVORY, PINK, RED, STEEL, STONE, WOOD
from structure import railing


def interior(m, key):
    def box(name, at, size, color=WOOD, **kwargs):
        return m.box(name,at,size,color,**kwargs)

    def table(name,x,y,w,d,h,color=WOOD):
        box(name+'_top',(x,y,h),(w,d,.12),color,bevel=.045,one_axis=True)
        for i,(sx,sy) in enumerate(((-1,-1),(-1,1),(1,-1),(1,1))):
            box(name+f'_leg_{i}',(x+sx*(w/2-.14),y+sy*(d/2-.13),(h-.067)/2),(.125,.13,h-.067),DARK,bevel=.027)

    def cabinet(name,x,y,w,z,h,color=AQUA):
        box(name+'_case',(x,y,z+h/2),(w,.62,h),color,bevel=.058)
        box(name+'_top',(x,y,z+h+.063),(w+.06,.68,.11),WOOD,bevel=.031,one_axis=True)
        for i in range(3):
            xx=x+w*((i+.5)/3-.5)
            box(name+f'_front_{i}',(xx,y-.346,z+h/2),(w/3-.027,.052,h-.12),color[i:]+color[:i],bevel=.017)
            box(name+f'_pull_{i}',(xx,y-.391,z+h*.76),(.165,.027,.036),DARK,bevel=.008)

    def bookshelf(name,x,y,w,h,layers):
        for s in (-1,1):
            box(name+f'_side_{s}',(x+s*(w/2-.08),y,h/2),(.15,.53,h),DARK)
        for j in range(layers):
            z=.16+j*(h-.28)/(layers-1)
            box(name+f'_shelf_{j}',(x,y,z),(w-.30,.52,.094),WOOD,one_axis=True)
            if j<layers-1:
                for i in range(6):
                    pal=(GREEN,WOOD,BLUE,RED,AQUA,IVORY)[(i+j)%6]
                    height=.25+.04*((i*7+j)%5)
                    box(name+f'_object_{j}_{i}',(x+w*((i+.64)/6-.5),y+.035,z+.054+height/2),
                        (w/8,.20+.027*((i+j)%3),height),pal,bevel=.019)

    if key=='partition':
        for x in (-1.46,1.46):
            box(f'panel_{x}',(x,0,2.44),(1.08,.17,4.88),WOOD,bevel=.038,taper_axis=2)
        box('lintel',(0,0,3.995),(1.81,.17,1.77),WOOD,taper_axis=2)
        for x in (-.93,.93):
            box(f'door_trim_{x}',(x,-.042,1.55),(.084,.236,3.1),DARK,bevel=.025)
    elif key=='cafe_counter':
        cabinet('display_base',0,.62,3.25,0,1.01,GREEN)
        box('showcase_cap',(0,.65,1.82),(3.27,.65,.105),IVORY,one_axis=True)
        for x in (-1.53,1.53):
            box(f'showcase_end_{x}',(x,.65,1.46),(.09,.61,.62),WOOD)
        for j in range(2):
            box(f'display_tray_{j}',(0,.66,1.21+j*.254),(2.92,.50,.06),STONE,bevel=.022,one_axis=True)
            for i in range(7):
                box(f'pastry_{j}_{i}',(-1.27+i*.414,.64,1.306+j*.254),(.27,.22,.125),GLASS,bevel=.048,rho=-.08,kind='freestanding')
        box('showcase_glass',(0,.325,1.46),(2.93,.025,.623),GLASS,role='Gloss',bevel=.008)
        table('cafe_table',-.86,-1.02,1.27,.80,.80)
        for i in (-1,1):
            table(f'stool_{i}',-.86+i*.87,-1,.43,.44,.53,RED)
    elif key=='shelf':
        bookshelf('stock',0,.26,2.66,2.58,4)
        for i in (-1,1):
            box(f'stacking_crate_{i}',(i*.86,-.50,.29),(.84,.65,.58),WOOD,bevel=.061,kind='freestanding',rho=-.08)
            for j in range(3):
                box(f'crate_slat_{i}_{j}',(i*.86,-.856,.12+j*.17),(.79,.038,.133),DARK,bevel=.012)
    elif key=='living':
        box('sofa_base',(-.48,.59,.25),(2.56,1.06,.46),DARK,bevel=.095)
        box('sofa_back',(-.48,1.03,.80),(2.56,.26,.83),GREEN,bevel=.098)
        for i in (-1,0,1):
            box(f'seat_pad_{i}',(-.48+i*.69,.44,.573),(.67,.72,.17),GREEN,bevel=.062)
            box(f'back_pad_{i}',(-.48+i*.69,.835,.89),(.64,.17,.48),PINK if i==-1 else GREEN,bevel=.057)
        for i in (-1,1):
            box(f'sofa_arm_{i}',(-.48+i*1.14,.57,.74),(.24,1.015,.42),GREEN,bevel=.088)
        table('coffee_table',-.48,-.81,1.5,.66,.49)
        box('rug',(-.55,-.69,.027),(2.65,1.64,.041),RED,bevel=.014,one_axis=True)
        bookshelf('living_bookcase',1.48,.78,.90,2.25,4)
    elif key=='kitchen':
        cabinet('kitchen_counters',0,.96,3.28,0,.94,AQUA)
        cabinet('wall_units',.11,1.02,2.72,1.79,.81,IVORY)
        box('sink_rim',(-.84,.82,1.091),(.72,.38,.046),STEEL,role='Metal',bevel=.017,one_axis=True)
        box('sink_inner',(-.84,.82,1.12),(.55,.26,.024),IRON,bevel=.008,one_axis=True)
        m.round('faucet',(-.84,1.02,1.09),(-.84,1.02,1.42),.042,.039,STEEL,role='Metal',bevel=.008)
        table('dining',.22,-.62,1.55,.81,.80)
        for s in (-1,1):
            x=.22+s*1.05
            table(f'chair_{s}',x,-.62,.44,.45,.46,DARK)
            box(f'chair_back_{s}',(x+s*.18,-.62,.73),(.085,.42,.50),WOOD)
        for i in range(3):
            m.round(f'cup_{i}',(-.14+i*.29,-.63,.87),(-.14+i*.29,-.63,.993),.061,.065,IVORY,kind='freestanding')
    elif key=='bedroom':
        box('bedstead',(-.29,.0,.275),(1.76,2.28,.44),DARK,bevel=.075)
        box('headboard',(-.29,.99,.73),(1.92,.16,1.32),WOOD,bevel=.064)
        box('mattress',(-.29,-.067,.59),(1.67,1.99,.18),IVORY,bevel=.065)
        box('quilt',(-.29,-.34,.72),(1.70,1.48,.16),PINK,bevel=.059)
        for i in (-1,1):
            box(f'pillow_{i}',(-.29+i*.36,.63,.756),(.65,.36,.146),IVORY,bevel=.059)
        cabinet('bedside',1.13,.68,.71,0,.67,WOOD)
    elif key=='study':
        table('writing_desk',-.42,.18,1.83,.74,.81)
        table('desk_stool',-.42,-.61,.49,.48,.47,RED)
        bookshelf('paper_archive',1.05,.31,.91,2.18,4)
        for j in range(3):
            box(f'folio_{j}',(-.74+j*.45,.16,.90),(.24,.32,.043),(BLUE,RED,GREEN)[j],bevel=.012)
    elif key=='workbench':
        table('joiners_bench',0,.29,2.78,.82,1.00,DARK)
        box('toolboard',(0,.86,1.90),(2.58,.13,1.06),AQUA,taper_axis=2)
        for i in range(7):
            x=-1.02+i*.34
            m.beam(f'canvas_tool_{i}',(x,.753,1.51),(x+.11*(i%2),.753,1.91+.074*(i%3)),
                   .061,WOOD,bevel=.012)
            box(f'tool_head_{i}',(x+.05,.735,1.94+.062*(i%3)),(.17,.095,.073),STEEL,bevel=.015,role='Metal')
        for i in (-1,1):
            box(f'bench_bin_{i}',(i*.86,.22,.31),(.78,.65,.58),AQUA,kind='freestanding',rho=-.08,bevel=.055)


def street(m,key):
    if key.startswith('awning'):
        blue=key.endswith('blue')
        w,d=(5.52,2.68) if blue else (3.3,1.82)
        angle=10 if blue else 9
        for i in range(9):
            x=w*((i+.5)/9-.5)
            color=(BLUE if blue else PINK) if i%2==0 else IVORY
            m.box(f'canvas_stripe_{i}',(x,0,2.64),(w/9-.010,d,.085),color,bevel=.027,
                  rotation=Matrix.Rotation(math.radians(angle),3,'X'),kind='horizontal_cover',tilt=abs(angle),one_axis=True)
            m.box(f'canvas_valance_{i}',(x,-d/2,2.52-math.sin(math.radians(angle))*d/2),
                  (w/9-.012,.09,.26),color,bevel=.036,kind='horizontal_cover')
        for s in (-1,1):
            z=2.64-math.sin(math.radians(angle))*d/2
            m.box(f'canopy_post_{s}',(s*(w/2-.14),-d/2+.08,z/2),(.22,.22,z-.03),DARK,bevel=.055)
            m.beam(f'canopy_bracket_{s}',(s*(w/2-.14),-d/2+.08,z-.38),
                   (s*(w/2-.14),-d/2+.57,z-.03),.094,DARK,bevel=.028)
    elif key=='tank':
        for x in (-.62,.62):
            for y in (-.55,.55):
                m.box(f'tank_post_{x}_{y}',(x,y,1.22),(.184,.184,2.44),IRON,role='Metal',bevel=.036)
            m.beam(f'brace_{x}',(x,-.48,.34),(x,.48,2.35),.097,STEEL,role='Metal')
        m.box('tank_support',(0,0,2.52),(1.64,1.42,.144),DARK,bevel=.043,one_axis=True)
        m.box('tank',(0,0,3.20),(1.58,1.38,1.19),IVORY,bevel=.138,rho=-.08,kind='freestanding')
        m.box('tank_cap',(0,0,3.91),(.78,.70,.18),STEEL,bevel=.066,one_axis=True)
        for i in range(7):
            m.beam(f'access_rung_{i}',(-.35,-.747,.29+i*.46),(.35,-.747,.29+i*.46),.071,STEEL,role='Metal')
        for x in (-.40,.40):
            m.box(f'ladder_rail_{x}',(x,-.732,1.81),(.085,.093,3.54),IRON,bevel=.017,role='Metal')
    elif key=='roof_service':
        m.box('service_steel_body',(0,0,1.04),(2.57,1.58,2.08),STEEL,bevel=.092,taper_axis=2)
        for i in (-1,0,1):
            m.box(f'meter_door_{i}',(i*.79,-.818,1.0),(.73,.073,1.77),IVORY,bevel=.026)
            m.box(f'recessed_vent_{i}',(i*.79,-.868,1.43),(.44,.026,.27),IRON,bevel=.010)
        m.box('rain_cap',(0,0,2.20),(2.69,1.71,.22),RED,bevel=.077,one_axis=True)
        m.round('antenna',(1.58,.29,.07),(1.58,.29,3.35),.073,.064,IRON,role='Metal')
        for j in range(5):
            m.beam(f'aerial_{j}',(1.13+.058*j,.29,2.51+j*.16),(2.03-.05*j,.29,2.51+j*.16),.062,IRON,role='Metal')
    elif key=='aircon':
        m.box('aircon_case',(0,0,.30),(1.03,.49,.59),IVORY,bevel=.081)
        m.round('fan_inset',(-.11,-.257,.302),(-.11,-.311,.302),.223,.210,IRON,role='Metal',bevel=.013)
        m.round('fan_hub',(-.11,-.319,.302),(-.11,-.353,.302),.092,.087,STEEL,role='Metal',bevel=.009)
        for k in range(8):
            angle=k*math.tau/8
            m.beam(f'grille_{k}',(-.11,-.331,.302),(-.11+.192*math.cos(angle),-.334,.302+.192*math.sin(angle)),
                   .025,STEEL,role='Metal',bevel=.006)
        for x in (-.35,.36):
            m.beam(f'wall_brace_{x}',(x,.23,-.27),(x,-.17,-.036),.082,STEEL,bevel=.022)
    elif key.startswith('sign'):
        w,h,col,angle={'sign_roof':(4.04,2.65,IVORY,-8), 'sign_cafe':(.94,3.74,BLUE,8),
                       'sign_blade':(.62,2.05,IRON,-7)}[key]
        before=set(m.collection.objects)
        m.box('sign_chassis',(0,0,h/2+.19),(w,.176,h),col,bevel=.073,kind='flat_attached',tilt=abs(angle))
        if key=='sign_roof':
            for j in range(4):
                m.box(f'advertising_tile_{j}',(w*((j+.5)/4-.50),-.136,h*.58),(w/4-.105,.082,h*.49),
                      ('red','coral','red_dark','red'),
                      bevel=.013,one_axis=True)
            m.box('advertising_bottom_rule',(0,-.138,h*.265),(w-.25,.074,.22),('red','coral','red_dark'),bevel=.017,one_axis=True)
        else:
            for j in range(3):
                for i in range(3):
                    if (i+j)%3!=1:
                        m.box(f'letter_pixel_{j}_{i}',((i-1)*w*.18,-.104,h*.30+j*h*.24),
                              (w*.161,.044,h*.17),IVORY,bevel=.012,one_axis=True)
            m.box('top_route_number',(0,-.098,h*.94),(w*.64,.038,.22),IVORY,bevel=.012)
            if key=='sign_cafe':
                m.round('station_medallion',(0,.083,h+.90),(0,-.16,h+.90),.681,.641,BLUE,n=8,bevel=.05)
                for x in (-.188,.188):
                    m.box(f'medallion_roman_{x}',(x,-.189,h+.90),(.117,.048,.65),IVORY,bevel=.015)
        m.rotate(set(m.collection.objects)-before,(0,0,h/2),(0,angle,0))
        if key=='sign_roof':
            for x in (-1.52,1.52):
                m.box(f'roof_sign_standard_{x}',(x,.16,.45),(.16,.19,.90),IRON,role='Metal')
    elif key=='planter':
        m.box('terracotta_planter',(0,0,.245),(1.59,.62,.49),RED,kind='freestanding',rho=-.08,bevel=.09)
        m.box('planter_lip',(0,0,.515),(1.70,.72,.095),RED,bevel=.034,one_axis=True)
        m.box('soil_insert',(0,0,.575),(1.49,.50,.018),DARK,bevel=.006,one_axis=True)


def vegetation(m,key):
    rand=random.Random(413 if key=='vine' else 97)
    def leaf(name,p,w,d,h,col,angle):
        x,y,z=p
        vs=[(-w,0,0),(0,-d,-h*.19),(w,0,0),(0,d,0),(0,0,h),(0,0,-h*.29)]
        rotate=Matrix.Rotation(angle,3,'Z')
        vertices=[rotate@Vector(v)+Vector((x,y,z)) for v in vs]
        faces=[(0,1,4),(1,2,4),(2,3,4),(3,0,4),(1,0,5),(2,1,5),(3,2,5),(0,3,5)]
        m.mesh(name,vertices,faces,col,smooth=True)
    if key=='vine':
        for i in range(45):
            stem=i%4
            z=1.85-(i//4)*.125+rand.uniform(-.10,.12)-stem*.16
            x=(stem-1.5)*.23+math.sin(i*.57)*.18
            leaf(f'vine_leaf_{i}',(x,rand.uniform(-.22,.12),z),rand.uniform(.12,.26),rand.uniform(.13,.28),.09,
                 (('moss','sage','leaf_mid'),('lime','leaf_yellow','leaf'),('fern','leaf_dark','forest'))[i%3],i*.8)
    else:
        for i in range(31):
            leaf(f'window_leaf_{i}',(rand.uniform(-.74,.74),rand.uniform(-.28,.25),rand.uniform(.08,.30)),
                 rand.uniform(.11,.20),rand.uniform(.12,.24),.10,('leaf','moss_light','leaf_dark'),i)
        for j in range(9):
            x,y=-.67+j*.167,rand.uniform(-.15,.16)
            for k in range(4):
                a=k*math.tau/4
                leaf(f'petal_{j}_{k}',(x+.064*math.cos(a),y+.064*math.sin(a),.32+rand.uniform(0,.09)),
                     .093,.079,.061,(RED,PINK,('butter','gold','yellow'))[j%3],a)


def tram(m):
    orange=('ochre','gold','peach','ochre','gold','wood_dark')
    m.box('rolling_chassis',(0,0,.42),(2.36,6.42,.31),IRON,bevel=.096,one_axis=True)
    m.box('orange_skirt',(0,0,1.0),(2.62,6.53,.78),orange,bevel=.205,one_axis=True)
    m.box('belt_rail',(0,0,1.44),(2.66,6.55,.102),IVORY,bevel=.044,one_axis=True)
    m.box('cream_roof',(0,0,2.91),(2.68,6.60,.30),IVORY,bevel=.133,one_axis=True)
    for side in (-1,1):
        for i in range(7):
            y=-2.82+i*.94
            m.box(f'body_stile_{side}_{i}',(side*1.249,y,2.13),(.135,.135,1.27),IVORY,bevel=.036)
            if i<6:
                m.box(f'passenger_glass_{side}_{i}',(side*1.224,y+.47,2.12),(.038,.799,1.23),GLASS,
                      role='Gloss',bevel=.014,one_axis=True)
        for i in (-1,1):
            m.round(f'wheel_{side}_{i}',(side*.88,i*2.12,.30),(side*1.139,i*2.12,.30),.29,.274,IRON,
                    role='Metal',bevel=.037)
        for x in (-1.12,0,1.12):
            m.box(f'end_stile_{side}_{x}',(x,side*3.218,2.13),(.12,.115,1.29),IVORY,bevel=.034)
        for x in (-.56,.56):
            m.box(f'windscreen_{side}_{x}',(x,side*3.202,2.09),(1.008,.031,1.18),GLASS,role='Gloss',bevel=.011)
        m.box(f'route_plate_{side}',(0,side*3.274,2.65),(1.55,.064,.22),IRON,bevel=.032,one_axis=True)
        for x in (-.84,.84):
            m.round(f'front_light_{side}_{x}',(x,side*3.25,1.021),(x,side*3.333,1.021),.112,.105,IVORY,bevel=.018)
    for y in (-1.91,1.86):
        m.box(f'roof_vent_{y}',(0,y,3.13),(1.35,1.11,.15),STEEL,bevel=.059,one_axis=True)
    for x in (-.44,.44):
        m.beam(f'pantograph_lower_{x}',(x,-.64,3.09),(x,.36,3.86),.097,IRON,role='Metal')
        m.beam(f'pantograph_upper_{x}',(x,.36,3.86),(x,-.31,4.47),.076,IRON,role='Metal')
    m.beam('pantograph_head',(-.72,-.31,4.47),(.72,-.31,4.47),.076,IRON,role='Metal')
