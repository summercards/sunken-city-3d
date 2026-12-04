"""Interior furnishings and independent rooftop equipment."""
import math
from mathutils import Vector, Euler
from forms import AQUA, BLUE, DARK, GREEN, IRON, IVORY, PINK, RED, STEEL, STONE, WOOD

GOLD = ('honey','wood_light','gold','ochre','butter','wood')
CLAY = ('coral','peach','ochre','red','coral','red_dark')


def build(m,key):
    def box(name,x,y,z,w,d,h,c=WOOD,r=.035,**kw):
        return m.box(name,(x,y,z),(w,d,h),c,bevel=r,**kw)

    def ring(name,x,y,z,h,r0,r1,c,**kw):
        return m.round(name,(x,y,z),(x,y,z+h),r0,r1,c,**kw)

    def case(w,d,h,doors=3,color=WOOD):
        box('case',0,0,h*.51,w,d,h*.90,color,.05)
        box('cap',0,0,h,w+.063,d+.074,.086,IVORY if color==AQUA else GOLD)
        for i in range(doors):
            x=(i-(doors-1)/2)*w/doors
            box(f'face_{i}',x,-d/2-.026,h*.51,w/doors-.029,.067,h*.71,color,.018)
            box(f'pull_{i}',x,-d/2-.084,h*.73,.145,.041,.039,DARK,.014)
        box('toe_kick',0,.028,.045,w-.065,d-.062,.09,DARK)

    def legs(w,d,height,color=WOOD):
        for i,(sx,sy) in enumerate(((-1,-1),(-1,1),(1,-1),(1,1))):
            box(f'leg_{i}',sx*(w/2-.085),sy*(d/2-.085),height/2,.086,.086,height,color,.022)

    if key=='counter':
        case(2.40,.75,1.02,4)
        box('display_riser',0,.17,1.14,2.14,.39,.115,DARK)
        for i in range(6):
            col=(GOLD,AQUA,CLAY,IVORY)[i%4]
            ring(f'jar_{i}',-.89+i*.35,.17,1.20,.23+.046*(i%3),.105,.099,col,n=10)
            ring(f'jar_lid_{i}',-.89+i*.35,.17,1.43+.046*(i%3),.052,.102,.096,GOLD,n=10)
    elif key=='shelf':
        for s in (-1,1):
            box(f'shelf_side_{s}',s*1.06,0,1.07,.115,.535,2.14,DARK)
        box('back',0,.24,1.07,2.04,.069,2.07,DARK)
        for j in range(4):
            z=.13+j*.605
            box(f'shelf_{j}',0,0,z,2.12,.55,.107,WOOD)
            for i in range(7):
                x=-.88+i*.292
                col=(CLAY,AQUA,GOLD,BLUE,IVORY)[(i+2*j)%5]
                h=.17+.062*((i+3*j)%5)
                ring(f'stock_{j}_{i}',x,-.009,z+.058,h,.106,.100,col,n=8,bevel=.011)
                ring(f'stock_cap_{j}_{i}',x,-.009,z+.062+h,.033,.070,.066,WOOD,n=8,bevel=.006)
    elif key in ('table','chair'):
        w,d,h=(1.50,.90,.84) if key=='table' else (.48,.49,.49)
        legs(w,d,h-.06)
        box('top',0,0,h-.017,w,d,.103,WOOD,.046)
        if key=='table':
            for i,x in enumerate((-.35,.30)):
                ring(f'plate_{i}',x,-.03,h+.038,.036,.145,.137,IVORY,n=12,bevel=.009)
                ring(f'cup_{i}',x,.17,h+.040,.13,.071,.067,AQUA,n=10,bevel=.013)
            ring('bottle',.035,.039,h+.037,.27,.083,.077,CLAY,n=10,bevel=.017)
        else:
            for s in (-1,1):
                box(f'back_post_{s}',s*.188,.202,.753,.058,.071,.57,WOOD,.016)
            box('back',0,.202,.914,.39,.059,.139,GOLD,.023)
    elif key=='bed':
        legs(1.85,2.54,.24)
        box('bedframe',0,0,.291,1.91,2.54,.22,DARK,.065)
        box('headboard',0,1.225,.693,1.97,.12,1.09,WOOD,.050)
        box('mattress',0,-.03,.473,1.80,2.37,.17,IVORY,.064)
        box('quilt',0,-.34,.579,1.84,1.76,.119,PINK,.052)
        for i in range(7):
            for j in range(6):
                box(f'quilt_check_{i}_{j}',-.775+i*.255,-1.06+j*.284,.642,
                    .238,.264,.014,(PINK,RED,IVORY)[(i+j+i*j)%3],.005)
        for i,x in enumerate((-.43,.43)):
            box(f'pillow_{i}',x,.80,.640,.70,.49,.188,IVORY,.064)
    elif key=='dresser':
        case(1.29,.61,.88,2)
        for i in range(4):
            box(f'book_{i}',-.35+i*.13,.07,1.01,.108,.18,.23,(BLUE,RED,GREEN,IVORY)[i],.016)
        ring('bowl',.37,-.07,.929,.094,.135,.128,AQUA,n=12)
    elif key=='kitchenette':
        case(2.60,.64,.96,4,AQUA)
        box('sink_rim',-.70,.032,1.022,.65,.43,.039,STEEL,.017,role='Metal')
        box('sink_recess',-.70,.032,1.047,.54,.32,.016,IRON,.005)
        m.beam('faucet',(-.70,.24,1.04),(-.70,.24,1.34),.045,STEEL,role='Metal')
        m.beam('spout',(-.70,.24,1.34),(-.70,.11,1.34),.045,STEEL,role='Metal')
        for i in range(3):
            ring(f'pot_{i}',.40+i*.253,.035,1.008,.16+.025*i,.093,.088,(CLAY,AQUA,GOLD)[i],n=10)
    elif key=='vanity':
        case(1.14,.58,.89,2,AQUA)
        ring('basin',0,-.071,.94,.15,.245,.233,IVORY,n=16)
        ring('basin_inner',0,-.071,1.094,.024,.173,.163,STONE,n=16)
        m.beam('tap',(0,.22,.94),(0,.22,1.19),.046,STEEL,role='Metal')
    elif key=='bath':
        box('bath_plinth',0,0,.10,.79,1.31,.20,STONE,.067)
        for i,s in enumerate((-1,1)):
            box(f'bath_side_{i}',s*.332,0,.339,.14,1.30,.49,IVORY,.058)
            box(f'bath_end_{i}',0,s*.58,.339,.51,.136,.49,IVORY,.054)
        box('bath_inside',0,0,.238,.49,1.08,.137,IVORY,.048)
        m.beam('tap',(.16,.53,.581),(.16,.45,.72),.048,STEEL,role='Metal')
    elif key=='rug':
        box('rug',0,0,.020,1.58,2.08,.04,AQUA,.014)
        for s in (-1,1):
            box(f'border_edge_{s}',s*.71,0,.041,.070,1.91,.012,GOLD,.005)
            box(f'border_end_{s}',0,s*.92,.043,1.40,.077,.012,GOLD,.005)
        for j in range(5):
            box(f'pattern_{j}',0,(j-2)*.28,.048,.29,.29,.012,IVORY,.005,
                rotation=Euler((0,0,math.radians(45))).to_matrix())
    elif key=='tank_stand':
        for x in (-.86,.86):
            for y in (-.86,.86):
                box(f'post_{x}_{y}',x,y,1.19,.213,.213,2.38,WOOD,.052)
        for y in (-.86,.86):
            m.beam(f'cross_rising_{y}',(-.78,y,.27),(.78,y,2.15),.136,DARK)
            m.beam(f'cross_falling_{y}',(.78,y-.146,.27),(-.78,y-.146,2.15),.131,WOOD)
        for x in (-.86,.86):
            m.beam(f'cross_side_{x}',(x,-.78,.27),(x,.78,2.15),.14,WOOD)
        box('stand_deck',0,0,2.30,2.04,2.04,.20,WOOD,.072)
    elif key=='water_tank':
        ring('tank_belly',0,0,.09,1.63,.818,.777,('silver','steel','silver','silver','gray','steel'),role='Metal',n=28,bevel=.045,kind='shell')
        for j,z in enumerate((.08,.46,1.15,1.62)):
            radius=.84-j*.012
            ring(f'ring_{j}',0,0,z,.091,radius,radius*.968,('silver','gray','silver','silver'),role='Metal',n=28,bevel=.020,kind='horizontal_cover')
        ring('shoulder',0,0,1.72,.30,.764,.705,STEEL,role='Metal',n=28,bevel=.10,kind='horizontal_cover')
        ring('top_cover',0,0,2.018,.12,.203,.192,STEEL,role='Metal',n=18)
        m.round('side_pipe',(-.89,.31,.14),(-.89,.31,2.11),.076,.070,STEEL,role='Metal')
        m.beam('return_pipe',(-.89,.31,2.11),(-.50,.31,2.11),.135,STEEL,role='Metal')
    elif key in ('sail','umbrella'):
        if key=='sail':
            corners=[(-2.62,-1.76,2.90),(2.61,-1.66,3.36),(2.52,1.78,2.73),(-2.51,1.78,3.32)]
            for i,(x,y,z) in enumerate(corners):
                m.round(f'wood_pole_{i}',(x,y,0),(x,y,z+.05),.086,.080,WOOD,n=10)
                ring(f'pole_cap_{i}',x,y,z+.05,.095,.103,.097,GOLD,n=10)
            width=8
            verts=[]
            p0,p1,p2,p3=map(Vector,corners)
            for j in range(width+1):
                v=j/width
                for i in range(width+1):
                    u=i/width
                    p=p0.lerp(p1,u).lerp(p3.lerp(p2,u),v)
                    p.z-=.48*math.sin(math.pi*u)*math.sin(math.pi*v)
                    verts.append(tuple(p))
            faces=[(j*(width+1)+i,j*(width+1)+i+1,(j+1)*(width+1)+i+1,(j+1)*(width+1)+i)
                   for i in range(width) for j in range(width)]
            m.mesh('sewn_catenary_canvas',verts,faces,('cream','cream','sand','plaster','cream','butter'),smooth=True)
            m.form.append(dict(id='sail.sewn_catenary_canvas',kind='soft'))
        else:
            ring('umbrella_post',0,0,0,2.82,.083,.077,WOOD,n=12)
            verts=[(0,0,2.82)]+[(1.42*math.cos(i*math.tau/12),1.42*math.sin(i*math.tau/12),2.22)
                                 for i in range(12)]
            m.mesh('umbrella_canvas',verts,[(0,i+1,1+(i+1)%12) for i in range(12)],
                   ('cream','sand','cream','peach','cream','butter'))
            m.form.append(dict(id='umbrella.umbrella_canvas',kind='soft'))
    elif key=='laundry':
        for s in (-1,1):
            m.round(f'laundry_post_{s}',(s*1.43,0,0),(s*1.43,0,2.1),.072,.067,WOOD,n=10)
        for i in range(12):
            x=-1.43+i*(2.86/12)
            q=x+2.86/12
            z=lambda t: 1.96+.14*(t/1.43)**2
            m.round(f'line_{i}',(x,0,z(x)),(q,0,z(q)),.020,.019,DARK,n=6,bevel=0)
        for i,x in enumerate((-.83,-.16,.57)):
            box(f'linen_{i}',x,-.04,1.62-i*.045,.52,.028,.67,(BLUE,GOLD,IVORY)[i],.010,
                kind='flat_attached',tilt=6,rotation=Euler((math.radians(6),0,0)).to_matrix())
    elif key=='planter':
        box('box_floor',0,0,.07,1.23,.60,.14,DARK,.039)
        for s in (-1,1):
            box(f'plank_wall_{s}',0,s*.25,.248,1.32,.098,.37,WOOD)
            box(f'end_wall_{s}',s*.612,0,.248,.087,.51,.37,GOLD)
        box('soil',0,0,.407,1.126,.386,.041,DARK,.015)
    elif key=='flowerpot':
        ring('terracotta_body',0,0,0,.295,.218,.233,CLAY,n=16,bevel=.030,kind='freestanding')
        ring('rim',0,0,.275,.063,.253,.266,RED,n=16,bevel=.022,kind='freestanding')
        ring('soil',0,0,.303,.024,.216,.206,DARK,n=16,bevel=.008,kind='horizontal_cover')
    elif key=='aircon':
        box('enamel_housing',0,0,.365,.95,.36,.73,IVORY,.070)
        m.round('fan_grille',(-.12,-.185,.36),(-.12,-.235,.36),.255,.240,STEEL,role='Metal',n=14,bevel=.010)
        for i in range(7):
            box(f'vent_{i}',.264,-.202,.18+i*.063,.203,.043,.036,IRON,.008)
    elif key=='vending':
        box('machine_body',0,0,1.03,.87,.49,2.06,IVORY,.064)
        box('blue_trim',0,-.263,1.41,.72,.063,1.08,AQUA,.032)
        for j in range(3):
            for i in range(4):
                box(f'drink_{j}_{i}',-.246+i*.161,-.303,1.075+j*.285,.11,.044,.197,
                    (BLUE,RED,GOLD,AQUA)[(i+j)%4],.014)
        box('delivery_tray',0,-.275,.37,.55,.11,.22,IRON,.028)
    else:
        raise KeyError(key)
