import math
from mathutils import Matrix, Vector

from forms import AQUA, BLUE, DARK, GAP, GLASS, GREEN, IRON, IVORY, PINK, RED, STEEL, STONE, WOOD


def slab(m, key):
    roof = key.startswith('roof')
    wide = key == 'roof_rear'
    hole = key not in ('deck_plain', 'roof_rear')
    side = 1 if key.endswith('left') else -1
    x0, x1 = (-4.32, 4.32) if roof else (-4.2, 4.2)
    y0, y1 = (-4.38, 4.38) if roof else (-4.16, 4.16)
    cut0, cut1 = sorted((.45*side, 3.70*side))
    if hole:
        chunks = [(x0, x1, y0, -.35), (x0, x1, 3.82, y1),
                  (x0, cut0, -.35+GAP, 3.82-GAP), (cut1, x1, -.35+GAP, 3.82-GAP)]
    else:
        chunks = [(x0, x1, y0, y1)]
    for i, (xa, xb, ya, yb) in enumerate(chunks):
        m.within(f'concrete_{i}', xa, xb, ya, yb, 0, .2, STONE if roof else IVORY,
                 bevel=.044, one_axis=True, kind='horizontal_cover')
        if roof:
            pitch_x,pitch_y=(1.13,.96) if wide else (.96,.80)
            for ix in range(math.ceil((xb-xa)/pitch_x)):
                a = xa+ix*pitch_x+.04
                b = min(a+pitch_x-.05, xb-.035)
                if b-a < .14:
                    continue
                for iy in range(math.ceil((yb-ya)/pitch_y)):
                    c = ya+iy*pitch_y+.04
                    d = min(c+pitch_y-.05, yb-.025)
                    if d-c > .14:
                        m.within(f'roof_paver_{i}_{ix}_{iy}', a,b,c,d,.207,.27,
                                 STONE[ix % 4:]+STONE[:ix % 4], bevel=.013, one_axis=True)
    if roof:
        for x in (-4.10, 4.10):
            m.box(f'coping_{x}', (x,0,.35), (.32,8.57,.16), STONE, bevel=.063, one_axis=True)
        m.box('front_coping', (0,-4.21,.345), (7.86,.31,.17), IVORY, bevel=.066, one_axis=True)
        if wide:
            m.box('back_coping', (0,4.21,.345), (7.86,.31,.17), IVORY, bevel=.066, one_axis=True)


def window(m, prefix, cx, width, bottom, height, *, opened=False, y=0, frame=DARK, panes=3):
    z1 = bottom+height
    half = width/2
    taper = half*.024
    def profile(name, x0,x1,z0,z1, y0,y1,col, role='Matte'):
        def v(x,z,depth):
            return (cx+x*(1-.024*(z-bottom)/height),depth+y,z)
        front = [v(x0,z0,y0), v(x1,z0,y0), v(x1,z1,y0), v(x0,z1,y0)]
        back = [v(x0,z0,y1), v(x1,z0,y1), v(x1,z1,y1), v(x0,z1,y1)]
        return m.prism(prefix+name,front,back,col,kind='opening',bottom=x1-x0,top=(x1-x0)*.976,
                       bevel=min(.024,(y1-y0)*.3),role=role)
    t=.095
    for tag,a,b in [('jamb_left',-half,-half+t),('jamb_right',half-t,half)]:
        profile(tag,a,b,bottom,z1,-.182,.06,frame)
    profile('head',-half+t+GAP,half-t-GAP,z1-t,z1,-.182,.06,frame)
    profile('sill',-half+t+GAP,half-t-GAP,bottom,bottom+t,-.182,.06,frame)
    usable=width-2*t
    h0,h1=bottom+t+GAP,z1-t-GAP
    transom=h0+(h1-h0)*.72
    profile('transom',-half+t+GAP,half-t-GAP,transom-.04,transom+.04,-.18,-.045,frame)
    for i in range(panes):
        a=-half+t+i*usable/panes
        b=a+usable/panes
        if i:
            profile(f'mullion_{i}',a-.035,a+.035,h0,transom-.045,-.181,-.04,frame)
        a+=.043 if i else GAP
        b-=.043 if i<panes-1 else GAP
        if opened and i in (0,panes-1):
            before=set(m.collection.objects)
            for n,lo,hi in [('casement_head',transom-.13,transom-.045),('casement_sill',h0,h0+.085)]:
                profile(n+str(i),a,b,lo,hi,-.213,-.12,frame)
            for n,lo,hi in [('casement_in',a,a+.065),('casement_out',b-.065,b)]:
                profile(n+str(i),lo,hi,h0+.092,transom-.137,-.213,-.12,frame)
            profile(f'open_glass_{i}',a+.072,b-.072,h0+.093,transom-.139,-.175,-.153,GLASS,'Gloss')
            hinge=a if i==0 else b
            m.rotate(set(m.collection.objects)-before,(cx+hinge,y-.15,h0),(0,0,-46 if i==0 else 51))
        else:
            profile(f'glass_{i}',a,b,h0,transom-.047,-.146,-.119,GLASS,'Gloss')
    if panes:
        profile('clerestory',-half+t+GAP,half-t-GAP,transom+.048,h1,-.145,-.119,GLASS,'Gloss')
    return taper


def door(m, name, x, w, *, color=BLUE, opened=False, roller=False):
    h = 3.10
    for sign in (-1,1):
        m.box(f'{name}_jamb_{sign}',(x+sign*(w/2-.068),-.023,h/2),(.135,.27,h),STONE,
              bevel=.028, kind='opening')
    m.box(name+'_header',(x,-.025,h-.086),(w-.286,.27,.154),STONE, bevel=.034,kind='opening')
    if roller:
        for j in range(16):
            m.box(f'{name}_shutter_{j}',(x,.058,.106+j*.172),(w-.288,.085,.161),STEEL,
                  bevel=.016,kind='opening')
    else:
        before=set(m.collection.objects)
        m.box(name+'_leaf',(x,.045,1.465),(w-.31,.115,2.90),color,bevel=.039,kind='opening')
        if opened:
            m.rotate(set(m.collection.objects)-before,(x-w/2+.16,.045,0),(0,0,74))
        else:
            for j in range(2):
                m.box(f'{name}_inset_{j}',(x,-.018,1.+j*.72),(w-.65,.018,.49),GLASS if j else color,
                      bevel=.006,kind='opening',taper_axis=2)
            m.box(name+'_pull',(x+w/2-.36,-.081,1.34),(.07,.09,.18),DARK,bevel=.02)


def brickwork(m, label, x0,x1,y,z, rows, color, *, render_shell=False):
    for row in range(rows):
        pitch=.574
        x=x0 if row%2==0 else x0-.285
        index=0
        while x < x1:
            a,b=max(x,x0)+.008,min(x+pitch,x1)-.008
            if b-a>.155:
                depth=.07 if index%3==1 else .056
                m.within(f'{label}_{row}_{index}',a,b,y-depth/2,y+depth/2,z+row*.305,z+row*.305+.29,
                         color[index%4:]+color[:index%4],bevel=.017,taper_axis=2,kind='shell')
                m.relief += 1
            x+=pitch
            index+=1
    if render_shell:
        m.within(label+'_back',x0,x1,y+.071,y+.24,z-.025,z+rows*.305+.025,color,bevel=.024)


def facade(m,key):
    color={'wall_mint':GREEN,'wall_sand':IVORY,'wall_shop':IVORY,'wall_side':IVORY,
           'wall_utility':GREEN,'wall_stucco':STONE,'rear_wall_bay':RED,'rear_wall_back':IVORY,'rear_wall_front':GREEN}[key]
    configs={
        'wall_mint': [(-3.58,-.47,1.13,3.67,'grid'),(-.17,3.56,1.13,3.67,'grid')],
        'wall_sand': [(-3.55,-1.25,1.38,3.67,'open'),(-.82,3.56,1.42,3.92,'wide')],
        'wall_shop': [(-3.64,-1.84,0,3.10,'door'),(-1.52,1.05,1.03,3.35,'wide'),(1.37,3.63,0,3.10,'roller')],
        'wall_side': [(-2.24,.13,1.39,3.66,'open'),(.65,3.09,1.44,3.67,'wide')],
        'wall_utility': [(-3.27,-1.47,0,3.10,'door'),(.17,2.75,1.29,3.42,'wide')],
        'wall_stucco': [(-.91,.89,0,3.10,'door'),(1.38,3.42,1.60,3.72,'wide')],
        'rear_wall_bay': [(-3.56,-.34,1.23,3.93,'project'),(.13,3.57,1.23,3.93,'project')],
        'rear_wall_back': [(-3.35,-1,1.36,3.6,'open'),(-.43,2.96,1.35,3.6,'wide')],
        'rear_wall_front': [(-3.66,-.9,1.14,3.86,'project'),(-.78,1.02,0,3.10,'door'),(1.18,3.68,1.14,3.86,'project')],
    }
    openings=configs[key]
    left=-3.985
    def wall(tag, a,b,lo,hi):
        if b-a>.08 and hi-lo>.07:
            m.within(tag,a,b,-.17,.17,lo,hi,color,bevel=.038,taper_axis=2,kind='shell')
    for i,(a,b,lo,hi,typ) in enumerate(openings):
        wall(f'jamb_masonry_{i}',left,a-GAP,0,4.884)
        wall(f'spandrel_{i}',a+.005,b-.005,0,lo-GAP)
        wall(f'header_masonry_{i}',a+.005,b-.005,hi+GAP,4.884)
        x,w=(a+b)/2,b-a
        if typ in ('door','roller'):
            door(m,f'door_{i}',x,w,opened=typ=='door',roller=typ=='roller')
        else:
            proj=-.35 if typ=='project' else 0
            if proj:
                for sign in (-1,1):
                    m.box(f'bay_return_{i}_{sign}',(x+sign*(w/2-.042),-.24,(hi+lo)/2),(.075,.35,hi-lo),RED,
                          bevel=.021,kind='shell')
                m.box(f'bay_apron_{i}',(x,-.31,lo-.19),(w+.11,.46,.35),RED,bevel=.043)
            window(m,f'window_{i}_',x,w,lo,hi-lo,opened=typ=='open',y=proj,
                   frame=IVORY if typ in ('grid','project','wide') else DARK,panes=4 if typ=='grid' else 3)
            m.box(f'stone_sill_{i}',(x,proj-.145,lo-.074),(w+.21,.39,.125),IVORY,bevel=.038,one_axis=True)
        left=b+GAP
    wall('last_jamb_masonry',left,3.985,0,4.884)
    if key in ('wall_shop','wall_mint','wall_utility'):
        for i,(a,b,lo,hi,typ) in enumerate(openings):
            if lo>1:
                brickwork(m,f'brick_facing_{i}',a+.11,b-.11,-.225,.13, min(3,int(lo/.31)),color)
    m.box('projecting_cornice',(0,-.158,4.73),(8.02,.55,.235),STONE if key!='rear_wall_bay' else RED,
          bevel=.07,one_axis=True,kind='horizontal_cover')
    for x in (-3.79,3.79):
        for j in range(4):
            m.box(f'quoin_{x}_{j}',(x,-.23,.32+j*.46),(.21 if j%2 else .37,.107,.26),STONE,
                  bevel=.028,taper_axis=2)


def arch(m, key):
    full = key=='arch_portal'
    y0,y1=(-.43,.43) if full else (-1.25,1.25)
    spring, width, height, top=4.42,3.0,3.27,10.19
    steps=19
    outer=width+.36 if full else width
    navy=STONE if full else IVORY
    def ring_point(angle,r,h):
        return (r*math.cos(angle),spring+h*math.sin(angle))
    def extrude(name,points,col,*,front=y0,back=y1):
        p=[(x,front,z) for x,z in points]
        q=[(x*.983,back,z) for x,z in points]
        return m.prism(name,p,q,col,bottom=1.,top=.983,bevel=.026)
    outline=[ring_point(i*math.pi/steps,outer,height+(.33 if full else 0)) for i in range(steps+1)]
    extrude('masonry_over_arch',outline+[(-outer,top),(outer,top)],navy)
    for i in range(steps):
        a,b=(i*math.pi/steps+.0018,(i+1)*math.pi/steps-.0018)
        if full:
            pts=[ring_point(a,width,height),ring_point(a,outer-.011,height+.315),
                 ring_point(b,outer-.011,height+.315),ring_point(b,width,height)]
            tint=(IVORY,STONE,('honey','sand','wood_light','stone'))[i%3]
            extrude(f'voussoir_{i}',pts,tint,front=y0-.065-(.07 if i==9 else 0))
            m.relief+=1
    for sign in (-1,1):
        cx=sign*(outer+3.44)/2 if not full else sign*(3.44+width)/2
        w=.43 if full else .42
        m.box(f'arch_wall_top_{sign}',(sign*(outer+.1),(y0+y1)/2,(spring+top)/2),
              (.18,y1-y0,top-spring),navy,taper_axis=2)
        if full:
            for j in range(13):
                m.box(f'arch_jamb_{sign}_{j}',(cx,(y0+y1)/2-.018,(j+.5)*spring/13),
                      (w-(j%3)*.04,y1-y0+.079,spring/13-GAP),
                      (IVORY,STONE,('sand','honey','wood_light'))[j%3],bevel=.037,taper_axis=2)
                m.relief+=1
        else:
            m.box(f'arch_long_jamb_{sign}',(cx,(y0+y1)/2,spring/2),(w,y1-y0,spring),navy,bevel=.054)


def railing(m,length=4.12,*, z=0,y=0,x=0, prefix='rail', mesh=False):
    n=math.ceil(length/(.31 if mesh else .43))
    for i in range(n+1):
        xx=x-length/2+i*length/n
        size=.14 if i in (0,n) else .078
        m.box(f'{prefix}_upright_{i}',(xx,y,z+.57),(size,.12,1.14),IRON,bevel=.013,role='Metal')
    for j,zz in enumerate((.126,1.184)):
        m.box(f'{prefix}_cap_{j}',(x,y,z+zz),(length+.16,.166,.079),DARK if j else IRON,
              bevel=.022,one_axis=True,kind='horizontal_cover')
    if mesh:
        for i in range(n-1):
            a=x-length/2+i*length/n
            b=a+2*length/n
            for j,side in enumerate((-1,1)):
                m.beam(f'{prefix}_lattice_{i}_{j}',(a,y+.074,z+(.22 if side<0 else 1.10)),
                       (b,y+.074,z+(1.10 if side<0 else .22)),.034,IRON,bevel=.006,role='Metal')


def stair(m, key):
    if key=='stair_core':
        height, run, width, count=5.10,3.28,1.49,14
        flights=[(-.82,-1.92,0,1),(.82,1.36,height/2,-1)]
        m.box('half_landing',(0,1.72,height/2-.10),(3.23,.74,.2),WOOD,bevel=.044,one_axis=True)
    else:
        height,run,width,count=(5.10,7.6,1.82,28) if key=='stair_outer' else (5.10,6.85,1.8,28)
        flights=[(0,-run/2,0,1)]
    for fl,(x,y,z,direction) in enumerate(flights):
        rise=(height/len(flights))/count
        step=run/count
        for i in range(count):
            yy=y+(i+.5)*step*direction
            zz=z+(i+1)*rise
            m.box(f'tread_{fl}_{i}',(x,yy,zz-.08),(width,step-GAP,.16),IVORY if key=='stair_outer' else WOOD,
                  bevel=.026,one_axis=True,kind='horizontal_cover')
        for side in (-1,1):
            xx=x+side*(width/2-.115)
            m.beam(f'stringer_{fl}_{side}',(xx,y,z-.13),(xx,y+run*direction,z+rise*count-.22),.185,
                   STONE if key=='stair_outer' else DARK,depth=.275,bevel=.044)
            for i in range(0,count,3):
                yy=y+(i+.50)*step*direction
                zz=z+(i+1)*rise
                m.box(f'bannister_post_{fl}_{side}_{i}',(xx,yy,zz+.495),(.07,.07,.97),IRON,
                      bevel=.011,role='Metal')
            m.beam(f'bannister_{fl}_{side}',(xx,y,z+1.01),(xx,y+run*direction,z+rise*count+1.01),
                   .095,DARK,bevel=.019)


def marine(m,key):
    if key=='bridge':
        m.box('bridge_crossing',(0,0,.10),(6.70,4.33,.2),STONE,bevel=.045,one_axis=True)
        for i in range(7):
            m.box(f'bridge_paving_{i}',(0,-1.87+i*.625,.226),(6.44,.604,.037),
                  STONE[i%3:]+STONE[:i%3],bevel=.011,one_axis=True)
    elif key=='viaduct':
        m.box('concrete_underdeck',(0,0,.10),(6.46,5.99,.20),STONE,bevel=.045,one_axis=True)
        m.box('track_ballast',(0,0,.255),(3.5,5.98,.10),IRON,bevel=.035,one_axis=True)
        for j in range(9):
            y=-2.68+j*.67
            m.box(f'rail_tie_{j}',(0,y,.370),(3.34,.26,.142),DARK,bevel=.036,one_axis=True)
        for side in (-1,1):
            m.box(f'rail_flange_{side}',(side*1.03,0,.465),(.247,5.982,.054),STEEL,role='Metal',bevel=.012,one_axis=True)
            m.box(f'rail_head_{side}',(side*1.03,0,.529),(.112,5.982,.059),IRON,role='Metal',bevel=.015,one_axis=True)
            m.box(f'walkway_{side}',(side*2.54,0,.271),(1.51,5.98,.127),IVORY,bevel=.033,one_axis=True)
    elif key=='pier':
        m.box('portal_cap',(0,0,4.83),(6.12,.56,.34),STONE,bevel=.064,one_axis=True)
        for x in (-2.33,2.33):
            m.box(f'pile_{x}',(x,0,2.315),(.50,.50,4.63),STONE,bevel=.095)
            m.box(f'pile_base_{x}',(x,0,.16),(.86,.86,.32),STEEL,bevel=.079,one_axis=True)
    elif key=='quayside':
        m.box('paved_quay',(0,0,.10),(8.39,4.98,.20),STONE,bevel=.045,one_axis=True)
        for x in (-3.56,3.56):
            m.box(f'footing_{x}',(x,1.42,.27),(.67,1.98,.328),STONE,bevel=.065,one_axis=True)
        brickwork(m,'sea_wall',-4.06,4.06,-2.445,0,1,STONE)
        for j in range(8):
            m.box(f'edge_limestone_{j}',(-3.60+j*1.028,-2.24,.245),(.985,.36,.089),IVORY,
                  bevel=.026,one_axis=True)
    elif key=='dock':
        for i in range(8):
            m.box(f'long_plank_{i}',(0,-2.614+i*.75,.10),(6.35,.724,.20),
                  WOOD[i%4:]+WOOD[:i%4],bevel=.088,one_axis=True,kind='horizontal_cover')
        for x in (-2.89,2.89):
            for y in (-2.59,1.96):
                m.box(f'mooring_bollard_{x}_{y}',(x,y,.59),(.32,.32,.78),DARK,bevel=.058)
                m.box(f'iron_top_{x}_{y}',(x,y,.983),(.36,.36,.12),IRON,bevel=.039,role='Metal',one_axis=True)
    elif key=='fender':
        radii=[(.20,-.08),(.25,-.13),(.36,-.075),(.385,-.042),(.377,.065),(.325,.09),(.20,.056),(.182,.01)]
        n=20
        verts=[(r*math.cos(j*math.tau/n),y,r*math.sin(j*math.tau/n)) for r,y in radii for j in range(n)]
        faces=[(i*n+j,i*n+(j+1)%n,((i+1)%len(radii))*n+(j+1)%n,((i+1)%len(radii))*n+j)
               for i in range(len(radii)) for j in range(n)]
        m.mesh('fender.tapered_tire_wall',verts,faces,IRON,smooth=True)
        m.form.append({'id':'fender.tapered_tire_wall','kind':'horizontal_cover','bottom':.770,'top':.754})
        m.round('rope_left',(-.11,-.029,.10),(-.06,-.027,.42),.033,.030,WOOD,n=8,bevel=.008)
        m.round('rope_right',(.083,-.029,.14),(.036,-.028,.42),.033,.030,WOOD,n=8,bevel=.008)


def balcony(m):
    m.box('cantilever_slab',(0,0,.1),(4.10,1.84,.2),STONE,bevel=.045,one_axis=True)
    railing(m,3.99,z=.207,y=-.82,prefix='front')
    for s in (-1,1):
        before=set(m.collection.objects)
        railing(m,1.57,z=.207,prefix=f'return_{s}')
        objects=set(m.collection.objects)-before
        m.rotate(objects,(0,0,0),(0,0,90))
        for obj in objects:
            obj.data.transform(Matrix.Translation((s*1.975,.08,0)))
        m.beam(f'cantilever_brace_{s}',(s*1.63,.79,-.62),(s*1.63,-.59,-.037),.14,STEEL,bevel=.031)
