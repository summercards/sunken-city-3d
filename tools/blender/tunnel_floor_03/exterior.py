"""Modular masonry, envelope and seafront access."""
import math
from mathutils import Euler
from forms import AQUA, BLUE, DARK, GREEN, IVORY, RED, STONE, WOOD, IRON

PEACH = ('sand','plaster','cream','sand','blush','peach')
WARM_WALL = ('stone','cream','plaster','sand','sand','plaster')
STOREFRONT = ('stone','cream','peach','sand','blush','peach')
TEAL = ('sage','sage_gray','seafoam','sage','mint_white','sage_gray')


def facade(m,key):
    low = key=='upper_wall'
    height = 3.10 if low else 4.90
    width = 2.985
    is_door = key in ('wall_door','wall_shop')
    opening = {'wall_solid':0,'wall_window':1.67,'wall_door':1.67,
               'wall_shop':2.56,'wall_bay':2.44,'upper_wall':1.95}[key]
    sill = 0 if is_door else (.73 if low else 1.25)
    cap = 3.10 if is_door else (2.57 if low else 3.36)
    wallcolor = STOREFRONT if key=='wall_shop' else WARM_WALL

    def block(name,a,b,c,d):
        m.box(name,((a+b)/2,0,(c+d)/2),(b-a,.30,d-c),wallcolor,
              bevel=.058,one_axis=True,taper_axis=2)
    if opening:
        side=opening/2
        block('left_jamb',-width/2,-side+.005,0,height-.009)
        block('right_jamb',side-.005,width/2,0,height-.009)
        block('header',-side+.013,side-.013,cap,height-.009)
        if sill:
            block('sill_wall',-side+.013,side-.013,0,sill-.009)
        frame_y=-.161
        for x in (-side+.052,side-.052):
            m.box(f'wood_jamb_{x:+.2f}',(x,frame_y,(sill+cap)/2),(.105,.17,cap-sill-.009),WOOD,bevel=.027)
        m.box('opening_cap',(0,frame_y,cap-.057),(opening-.21,.17,.106),WOOD,bevel=.026)
        if not is_door:
            m.box('stone_sill',(0,-.212,sill-.008),(opening+.245,.31,.129),IVORY,bevel=.045)
            bay_depth = .44 if key=='wall_bay' else 0
            for i,x in enumerate((-side/2,side/2)):
                m.box(f'blue_glass_{i}',(x,-.244-bay_depth,(sill+cap-.10)/2),
                      (side-.113,.047,cap-sill-.16),BLUE,role='Gloss',bevel=.012)
            for x in (-side+.055,0,side-.055):
                m.box(f'window_upright_{x:+.2f}',(x,-.283-bay_depth,(sill+cap)/2),
                      (.088,.126,cap-sill-.03),WOOD,bevel=.019)
            for z in (sill+.066,(sill+cap)/2,cap-.068):
                m.box(f'window_rail_{z:.2f}',(0,-.283-bay_depth,z),(opening-.024,.126,.083),WOOD,bevel=.020)
            if bay_depth:
                m.box('bay_bottom',(0,-.38,sill-.09),(opening+.245,.81,.18),WOOD,bevel=.070)
                for x in (-side+.044,side-.044):
                    m.box(f'bay_return_{x:+.2f}',(x,-.39,(sill+cap)/2),(.135,.57,cap-sill-.08),WOOD,bevel=.039)
                for i in range(11):
                    m.box(f'balcony_spindle_{i}',(-1.09+i*.218,-.89,sill+.33),(.062,.085,.62),TEAL,bevel=.019)
                for z in (sill+.05,sill+.67):
                    m.box(f'balcony_rail_{z:.2f}',(0,-.89,z),(opening+.18,.12,.105),WOOD,bevel=.032)
            else:
                for side_sign in (-1,1):
                    x=side_sign*(side+.226)
                    m.box(f'shutter_{side_sign}',(x,-.193,(sill+cap)/2),(.415,.139,cap-sill-.16),TEAL,bevel=.037)
                    for i in range(11):
                        m.box(f'louver_{side_sign}_{i}',(x,-.271,sill+.20+i*(cap-sill-.38)/10),
                              (.322,.036,.062),GREEN if i%3==0 else TEAL,bevel=.012)
    else:
        block('plaster',-width/2,width/2,0,height-.009)
    # Layered corner bricks, with smaller keyed-in pieces near the base.
    for side in (-1,1):
        for row in range(4 if not low else 3):
            w=(.31,.42,.29,.44)[row]
            x=side*(1.45-w/2)
            m.box(f'quoin_{side}_{row}',(x,-.195,.23+row*.33),(w,.084,.229),
                  (PEACH,STONE,IVORY)[(row+(side>0))%3],bevel=.033)
            m.relief+=1
    if key=='wall_solid':
        for i,(x,z) in enumerate(((-.42,.38),(.07,.38),(-.12,.65),(.86,1.16),(.62,1.41))):
            m.box(f'embedded_brick_{i}',(x,-.191,z),(.39,.075,.173),PEACH if i%2 else STONE,bevel=.028)
            m.relief+=1


def foundation(m):
    m.box('ashlar_core',(0,0,.375),(1.145,.90,.75),STONE,bevel=.107,taper_axis=2)
    for i,(a,b,z) in enumerate(((-.548,.145,.54),(.158,.542,.54),(-.542,-.137,.22),(-.123,.546,.22))):
        m.box(f'face_stone_{i}',((a+b)/2,-.475,z),(b-a,.099,.263),
              (IVORY,PEACH,STONE,DARK)[i],bevel=.040)
        m.relief+=1
    for i,z in enumerate((.22,.54)):
        m.box(f'turned_stone_{i}',(-.57,-.12+i*.20,z),(.078,.47,.26),
              (STONE,PEACH)[i],bevel=.033)
        m.relief+=1


def panel(m,key):
    if key=='floor_panel':
        m.box('thick_slab',(0,0,.078),(3.990,2.990,.156),STONE,bevel=.046,one_axis=True)
        for y in range(3):
            for x in range(4):
                m.box(f'floor_tile_{x}_{y}',(x-1.5,y-1,.179),(.988,.987,.042),
                      (IVORY,PEACH,STONE)[(3*x+2*y+x*y)%3],bevel=.014,one_axis=True)
    else:
        m.box('stone_slab',(0,0,.10),(.994,.994,.20),IVORY,bevel=.056,one_axis=True)
        for i,(x,y,w,d) in enumerate(((-.27,-.28,.19,.12),(.31,.19,.13,.17))):
            m.box(f'corner_patch_{i}',(x,y,.203),(w,d,.012),(STONE,PEACH)[i],bevel=.005)


def roof(m,key):
    tile=key=='roof_tile'
    d=2.50 if tile else 1.30
    w=3.35
    angle=20 if tile else 26
    rotation=Euler((math.radians(angle),0,0)).to_matrix()
    strips=9
    for i in range(strips):
        x=(i-(strips-1)/2)*w/strips
        colors=(RED,('red','coral','peach','red','coral','red_dark')) if tile else (
                 (RED,IVORY) if key=='awning' else (TEAL,IVORY))
        m.box(f'roof_strip_{i}',(x,0,math.sin(math.radians(angle))*d/2+.07),
              (w/strips-.009,d/math.cos(math.radians(angle)),.105 if tile else .070),
              colors[i%2],bevel=.033,rho=.030,kind='horizontal_cover',
              tilt=angle,rotation=rotation,one_axis=True)
        m.form[-1]['tilt_kind'] = 'canopy_pitch'
        if tile:
            m.box(f'overlap_rib_{i}',(x-.145,-.016,math.sin(math.radians(angle))*d/2+.126),
                  (.078,d/math.cos(math.radians(angle)),.069),
                  RED,bevel=.030,rotation=rotation)
        else:
            m.box(f'canvas_drop_{i}',(x,-d/2-.011,.055),(w/strips-.012,.083,.208),
                  colors[i%2],bevel=.037,rho=.025,kind='horizontal_cover',tilt=8,
                  rotation=Euler((math.radians(8),0,0)).to_matrix())
    if not tile:
        for x in (-1.45,1.45):
            m.beam(f'awning_bracket_{x:+.2f}',(x,d/2,.31),(x,-d/2+.06,.005),
                   .083,DARK,bevel=.023)


def rail(m):
    for j in range(2):
        x=-.936+j*1.872
        m.box(f'rail_square_post_{j}',(x,0,.576),(.128,.188,1.152),WOOD,bevel=.037)
        m.box(f'rail_post_cap_{j}',(x,0,1.154),(.154,.193,.052),IVORY,bevel=.020,kind='horizontal_cover',rho=-.036)
    m.box('handrail',(0,0,1.095),(1.98,.125,.105),WOOD,bevel=.043)
    m.box('lower_rail',(0,0,.265),(1.86,.105,.083),DARK,bevel=.028)
    for i in range(7):
        m.box(f'rail_fill_{i}',(-.754+i*.251,0,.668),(.071,.088,.723),WOOD,bevel=.025)


def stair(m):
    steps=14
    total=4.85
    step_y=total/steps
    rise=2.55/steps
    for i in range(steps):
        z=(i+1)*rise
        y=-total/2+(i+.5)*step_y
        m.box(f'tread_{i}',(0,y,z-.088),(1.58,step_y-.005,.176),TEAL,
              bevel=.040,one_axis=True)
    for sign in (-1,1):
        x=sign*.745
        m.beam(f'stringer_{sign}',(x,-2.44,.04),(x,2.43,2.43),.145,TEAL,depth=.245,bevel=.042)
        m.beam(f'handrail_{sign}',(x,-2.39,1.06),(x,2.38,3.55),.094,TEAL,bevel=.028)
        for i in (0,3,6,9,12,13):
            y=-total/2+(i+.5)*step_y
            z=(i+1)*rise
            m.box(f'square_upright_{sign}_{i}',(x,y,z+.46),(.092,.093,.93),TEAL,bevel=.026)


def dock(m):
    for i in range(5):
        m.box(f'berth_plank_{i}',(-1.596+i*.798,0,.1),(.782,2.50,.20),
              (WOOD,('wood_mid','wood_light','honey','wood','wood_edge','bark'))[i%2],bevel=.087,one_axis=True)
    for x in (-1.64,1.64):
        m.box(f'mooring_bollard_{x:+.2f}',(x,-1.00,.365),(.23,.23,.33),DARK,bevel=.062)
        m.box(f'mooring_cap_{x:+.2f}',(x,-1.00,.538),(.28,.28,.075),WOOD,bevel=.034,kind='horizontal_cover',rho=-.032)
    for x in (-1.32,0,1.32):
        m.round(f'buffer_{x:+.2f}',(x,-1.48,-.12),(x,-1.48,.30),
                .161,.152,IRON,n=12,bevel=.023)


def build(m,key):
    if key in ('wall_solid','wall_window','wall_door','wall_shop','wall_bay','upper_wall'):
        facade(m,key)
    elif key=='foundation_block':
        foundation(m)
    elif key in ('paving_tile','floor_panel'):
        panel(m,key)
    elif key=='column':
        m.box('square_shaft',(0,0,2.445),(.50,.50,4.89),IVORY,bevel=.095,taper_axis=2)
        for z in (.19,4.70):
            m.box(f'column_collar_{z:.2f}',(0,0,z),(.542,.542,.18),STONE,bevel=.055)
    elif key in ('roof_tile','awning','awning_teal'):
        roof(m,key)
    elif key=='rail':
        rail(m)
    elif key=='stair_flight':
        stair(m)
    elif key=='stair_landing':
        m.box('green_landing',(0,0,.10),(1.65,1.65,.20),TEAL,bevel=.044,one_axis=True)
    elif key=='dock':
        dock(m)
    else:
        raise KeyError(key)
