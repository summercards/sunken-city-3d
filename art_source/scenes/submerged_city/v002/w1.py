"""Western bay W1: submerged seaside promenade, sculpture garden and civic gallery.
Godot x east, y above seabed, z south. The wave, eddy and sun repeat on the arcade.
"""
from math import atan2, cos, degrees, hypot, pi, radians, sin, tau


def _loft(m, rows, color, solid=True):
    """Watertight sweep, with non-planar faces split the same way as the collision."""
    verts, faces = [], []
    for row in rows:
        j = len(verts)
        verts.extend(row)
        if not j:
            continue
        for k in range(4):
            a,b = j+k,j+(k+1)%4
            faces.extend(((a-4,b-4,b),(a-4,b,a)))
    faces.extend(((3,2,1,0),(j,j+1,j+2,j+3)))
    m.mesh(verts,faces,color,solid=solid)


def _motif(m, kind, cx, cy, scale, surface):
    """Raised marks conform to the curved stone, not floating decals."""
    def ribbon(points, color='deep', lift=.0):
        rows=[]
        for i,(u,v,w) in enumerate(points):
            a,b,_=points[max(0,i-1)]
            c,d,_=points[min(len(points)-1,i+1)]
            factor=.5*w/hypot(c-a,d-b)
            row=[]
            for side,h in ((-1,-.03),(1,-.03),(1,.125),(-1,.125)):
                x=cx+(u-side*(d-b)*factor)*scale
                y=cy+(v+side*(c-a)*factor)*scale
                row.append((x,y,surface(x,y)+scale*(lift+h)))
            rows.append(row)
        _loft(m,rows,color,False)
    if kind==0:
        for off in (-.62,.62):
            pts=[]
            for i in range(41):
                t=i/40
                pts.append(((t-.5)*9.1,.96*sin((t-.5)*tau-.3)+off,.16+.62*sin(pi*t)**.9))
            ribbon(pts)
    elif kind==1:
        pts=[]
        for i in range(101):
            t=i/100
            a=3.62*pi*t+pi*.41
            r=.21+3.59*t
            pts.append((r*cos(a),r*sin(a),.21+.51*sin(pi*t)**.5))
        ribbon(pts)
    else:
        _loft(m, [[(cx+scale*r*cos(a),cy+scale*r*sin(a),
                    surface(cx+scale*r*cos(a),cy+scale*r*sin(a))+scale*h)
                   for r,h in ((2,-.035),(1.57,-.035),(1.57,.12),(2,.12))]
                  for a in [j*tau/48 for j in range(49)]],'deep',False)
        # The centre is open stone. Ten strong wedge shapes distinguish this
        # mark from the spiral even in distant, nearly monochrome views.
        for j in range(10):
            a=j*tau/10+pi/10
            ribbon([(r*cos(a),r*sin(a),width) for r,width in
                    ((2.42,.42),(2.83,.56),(3.65 if j%2==0 else 3.94,.062))])


def _pages(city):
    placements=[(-20,1.06,3,24),(-6,1.06,-8,15),(9,1.06,-19,-8)]
    for i,(x,y,z,yaw) in enumerate(placements):
        name=('w1_wave','w1_spiral','w1_sun')[i]
        m=city.model(name,('双浪石页','潮涡石页','日轮石页')[i])
        m.cyl((0,.24,0),6.49,.48,'ice',n=40)
        m.cyl((0,.55,0),5.98,.22,'slate',n=40)
        m.cyl((0,.78,0),5.77,.27,'cream',n=40)
        def face(u,v):
            return .57+.028*u*u+.095*u+.016*v
        # Two companion leaves flare from the same base and differ in height.
        for back in (1,0):
            rows=[]
            for j in range(33):
                k=j/32
                u=(k-.5)*(10.74 if back else 11.24)
                peak=13.31+.36*i+2.38*sin((k-.48)*pi)-.44*cos(k*tau)
                if back:
                    peak=14.23+.23*i-2.03*sin((k-.45)*pi)
                def position(t):
                    return face(u,t) if not back else -.95-.05*u+.041*t-.022*u*u
                thick=.62 if back else .98
                rows.append([(u,t,position(t)+offset) for t,offset in
                             ((.8,-thick),(peak,-thick),(peak,0),(.8,0))])
            _loft(m,rows,'ice' if back else 'cream')
        _motif(m,i,0,7.04,.99,face)
        for side in (-1,1):
            m.box((side*4.34,1.08,1.18),(1.32,.46,1.99),'concrete')
            m.cyl((side*4.34,1.38,1.77),.19,.19,'steel')
            m.cyl((side*4.34,1.49,1.77),.155,.065,'lamp_glow',n=10,solid=False)
        # Catalogue plates use the same one, two, three sequence as the colonnade.
        m.box((0,1.19,4.26),(2.07,.56,.54),'slate',solid=False)
        m.box((0,1.495,4.29),(2.23,.21,.86),'brass',rot=(17,0,0),solid=False)
        m.box((0,1.612,4.31),(1.98,.076,.68),'deep',rot=(17,0,0),solid=False)
        for j in range(i+1):
            m.box(((j-i*.5)*.27,1.665,4.33),(.124,.052,.47),'cream',rot=(17,0,0),solid=False)
        for j in range(9):
            t=(j-4)*.292
            m.box((5.92*sin(t),.58,5.92*cos(t)),(.74,.096,.17),
                  'brass' if j%2 else 'aqua',rot=(0,degrees(t),0),solid=False)
        city.put(name,(x,y,z),rot=(0,yaw,0))


def _seafront(city):
    m=city.model('w1_avenue','潮痕大道与沉降车道')
    # The road descends almost six metres through two separate fault shoulders.
    section=[(-85,1.4),(-70,1.4),(-56,3.9),(-40,5.8),(-25,2.27),(-15,.49),
             (14,.49),(28,1.5),(43,4.85),(54,6.28),(68,3.6),(78,1.4),(85,1.4)]
    def elev(x):
        for (a,h),(b,k) in zip(section,section[1:]):
            if a<=x<=b:
                return h+(k-h)*(x-a)/(b-a)
        return section[-1][1]
    def strip(z,d,offset,thickness,col):
        rows=[]
        for x,y in section:
            low=y+offset-thickness if thickness else -.25
            rows.append([(x,h,z+w) for h,w in ((low,-d/2),(y+offset,-d/2),
                                                (y+offset,d/2),(low,d/2))])
        _loft(m,rows,col)
    strip(0,15.96,0,0,'asphalt')
    for side in (-1,1):
        strip(10.03*side,4.10,.25,0,'concrete')
        strip(8.83*side,1.34,.276,.054,'red')
        strip(7.94*side,.28,.34,.48,'ice')
        strip(7.41*side,.15,.026,.036,'cream')
        strip(.13*side,.104,.032,.04,'yellow')
        for i in range(-20,21):
            x=i*4
            if not abs(x)<22:
                h=elev(x)+.25
                m.cyl((x,h+.54,side*11.65),.083,1.08,'steel')
                if i%3:
                    m.cyl((x,h+1.08,side*11.65),.13,.17,'orange')
            if -20<i<21 and not abs(x)<26:
                m.beam((x,elev(x)+1.36,side*11.65),(x+4,elev(x+4)+1.36,side*11.65),.128,'ice')
            if i%2==0 and x not in (-8,8):
                m.beam((x-1.22,elev(x-1.22)+.028,side*3.84),
                       (x+1.22,elev(x+1.22)+.028,side*3.84),.083,'ice',solid=False)
    for x in (-8.7,9.41):
        for j in range(-6,7):
            m.box((x,.553,j*1.08),(3.56,.068,.51),'cream',solid=False)
    for x in (-77,-52,-32,-15,4,25,46,66,79):
        h=elev(x)
        m.cyl((x,h+4.83,-10.8),.126,9.27,'steel')
        m.cyl((x,h+1.03,-10.8),.24,1.66,'slate')
        m.box((x,h+9.43,-8.84),(.33,.34,4.13),'steel')
        m.box((x,h+9.27,-7.79),(.42,.29,2.08),'cream')
    city.put('w1_avenue',(0,0,29))
    for x,z,angle in ((-77,-4,91),(-49,3,-81),(-30,2,-96),(-5,-5,73),(13,4,11),
                      (34,-3,92),(49,-5,98),(67,4,-92),(75,2,-59)):
        slope=degrees(atan2(elev(x+1)-elev(x-1),2))
        city.put('car',(x,elev(x)-.05,29+z),rot=(0,angle,slope))
    m=city.model('w1_park','雕塑公园与折线滨海步道')
    m.box((0,.52,0),(51,1.04,45),'concrete')
    # Expansion joints, cream paving bands, sandy garden beds, broad entry stairs.
    for i in range(8):
        m.box((0,1.048,-20.7+i*5.9),(50.96,.024,.075),'slate',solid=False)
    for j in range(9):
        m.box((-23.9+j*6,1.053,0),(.071,.025,44.95),'steel',solid=False)
    for i in range(4):
        m.box((0,.91-.195*i,22.77+i*.6),(47,.34,.61),'ice')
    for x,z,w,d in ((-21,-13,6,14),(-10,-17.4,13,4.1),(20,8,7,19),
                    (4,18,14,4),(21,-7.5,4,8),(-22,18,6,5)):
        m.box((x,1.53,z),(w,.99,d),'ice')
        m.box((x,2.02,z),(w-.42,.16,d-.42),'sand')
        for s in (-1,1):
            m.box((x+s*(w*.5-.09),2.11,z),(.17,.24,d),'cream')
    for x,z,yaw in ((-10,14,0),(4,3,0),(16,-9,0)):
        m.box((x,1.43,z),(1.97,.91,.52),'slate',rot=(0,yaw,0))
        m.box((x,1.98,z),(2.32,.18,.88),'ice',rot=(19,yaw,0))
        m.box((x,2.1,z),(1.81,.035,.62),'blue',rot=(19,yaw,0),solid=False)
    # Beds stand above the paving so the reef roots must sit on the sand insets.
    for i,(x,z) in enumerate(((-21,-17),(-21,-10),(-12,-17.4),(20,2),(20,8),(20,14),
                               (1,18),(8,18),(21,-8),(-22,18))):
        key=('garden','kelp','meadow','meadow')[i%4]
        city.put(key,(x-4,2.08,z-9),rot=(0,31*i,0))
    city.put('w1_park',(-4,0,-9))
    m=city.model('w1_seat','滨海长椅')
    for x in (-1.18,1.18):
        m.box((x,.34,0),(.17,.68,.79),'steel')
        m.box((x,.84,-.33),(.16,1.63,.17),'steel',rot=(-12,0,0))
        m.box((x,.95,.15),(.18,.12,.99),'steel')
        m.box((x,.78,.57),(.14,.39,.14),'steel')
    for j in range(5):
        m.box((0,.66,-.31+j*.19),(3.26,.11,.16),'sand')
        m.box((0,.82+j*.19,-.24-.04*j),(3.26,.15,.12),'cream',rot=(-12,0,0))
    for x,z,yaw in ((-9,5,14),(5,-4,84),(-20,-21,25),(-10,-23,23),
                    (11,8,-91),(-24,-10,81),(-1,4,0)):
        city.put('w1_seat',(x,1.06,z),rot=(0,yaw,0))


def _museum(city):
    m=city.model('w1_gallery','滨海美术馆与双排架空廊')
    m.box((0,.53,0),(47,1.06,28),'ice')
    m.box((-16,4.85,-4.2),(11,7.6,13.8),'glass')
    for i in range(5):
        m.box((-21+i*2.52,4.82,2.84),(.22,7.57,.24),'steel')
    for x in (-19,-10,0,10,19):
        for z in (-10,0,10):
            if x==-19 and z<=0:
                continue
            m.cyl((x,4.91,z),.986,7.84,'cream',n=20)
            m.cyl((x,1.39,z),1.23,.66,'concrete',n=20)
            m.cyl((x,8.48,z),1.27,.69,'ice',n=20)
    for i,x in enumerate((-10,0,10)):
        m.box((x,4.56,10.95),(3.46,3.37,.34),'blue')
        _motif(m,i,x,4.56,.311,lambda u,v:11.118)
    for j in range(5):
        m.box((0,1.07,-12+j*6),(45,.051,.17),'steel',solid=False)
    for side in (-1,1):
        m.box((side*5,1.084,0),(.36,.06,27.9),'sand',solid=False)
    m.box((0,8.94,0),(47.88,.88,28.75),'cream')
    m.box((0,9.72,0),(47.12,.68,28.12),'concrete')
    for i in range(2):
        x,z,y,w,d=(-.51,-.52,10.06,43,24) if i==0 else (-3,-2,17.81,37,20)
        m.box((x,y+3.56,z),(w,7.12,d),'glass_dark' if i else 'glass')
        # Split the upper clerestory from the window wall and vary shaded bays.
        for j in range(14):
            mx=x+w*((j+.5)/14-.5)
            if (j+2*i)%5 in (1,2):
                m.box((mx,y+3.68,z+d/2),(w/14-.22,6.47,.095),'glass' if i else 'glass_dark',solid=False)
        m.box((x,y+5.39,z+d/2+.13),(w,.22,.36),'brass',solid=False)
        for j in range(14):
            mx=x+w*((j+.5)/14-.5)
            m.box((mx,y+6.17,z+d/2+.42),(.125,1.36,.94),'timber',rot=(0,-27,0),solid=False)
        for side in (-1,1):
            for j in range(15):
                mx=x+w*(j/14-.5)
                m.box((mx,y+3.57,z+side*(d/2+.1)),(.19,7.16,.28),'steel')
            for j in range(9):
                mz=z+d*(j/8-.5)
                m.box((x+side*(w/2+.1),y+3.57,mz),(.28,7.16,.19),'steel')
            for j in range(4):
                m.box((x,y+.62+j*.59,z+side*(d/2+.42)),(w+1.77,.22,.57),'ice')
                m.box((x+side*(w/2+.48),y+5.06+j*.5,z),(.69,.17,d+1.31),'steel')
        m.box((x,y+7.43,z),(w+3.3,.69,d+3.69),'cream')
        m.box((x,y+7.03,z+d/2+.8),(w+2.71,.28,1.32),'slate')
    m.box((-14.59,18.21,11.7),(9.18,17.08,3.19),'ice')
    m.box((-14.59,19,13.39),(7.38,8.21,.27),'blue')
    _motif(m,0,-14.59,19,.7,lambda x,y:13.521)
    for j in range(4):
        m.box((-9+6*j,26.16,-2),(4.61,1.25,10.3),'steel')
        for k in range(6):
            m.box((-9+6*j,26.84,-6.26+1.68*k),(4.41,.18,1.55),'aqua')
    # Underside of the cantilever, visible when following the route through the arcade.
    for x in (-14.5,-5,5,14.5):
        m.box((x,8.42,11.7),(7.34,.21,3.32),'slate',solid=False)
        for i in range(9):
            m.box((x-3.2+i*.8,8.28,11.7),(.23,.165,3.19),'timber',solid=False)
        m.box((x,8.181,12.3),(6.6,.096,.19),'lamp_glow',solid=False)
        m.box((x,8.82,14.4),(7.73,.29,.12),'aqua',solid=False)
    for j in range(8):
        m.box((-18.1+j,12.37,13.32),(.22,3.98,.41),'timber',solid=False)
    city.put('w1_gallery',(-2,0,-45.5))
    for x in (-17,13):
        city.put('w1_seat',(x,1.06,-48.6),rot=(0,0,0))


def _court(city):
    m=city.model('w1_court','滨海球场与阶梯看台')
    m.box((0,.31,0),(26,.62,36),'concrete')
    m.box((0,.66,0),(20,.12,33.8),'blue')
    def paint(a,b):
        m.beam((a[0],.733,a[1]),(b[0],.733,b[1]),.053,'white',n=6,solid=False)
    def arc(r,z,start,end):
        n=36
        pts=[(r*cos(start+(end-start)*j/n),z+r*sin(start+(end-start)*j/n)) for j in range(n+1)]
        for a,b in zip(pts,pts[1:]):
            paint(a,b)
    paint((-7.5,0),(7.5,0))
    arc(1.81,0,0,tau)
    for s in (-1,1):
        paint((-7.5,14*s),(7.5,14*s))
        paint((7.5*s,-14),(7.5*s,14))
        for x in (-2.45,2.45):
            paint((x,14*s),(x,s*8.2))
        paint((-2.45,s*8.2),(2.45,s*8.2))
        m.box((0,.719,11.1*s),(4.83,.021,5.69),'aqua',solid=False)
        arc(1.8,8.2*s,0,tau)
        arc(6.75,12.4*s,0,-pi*s)
        for x in (-6.75,6.75):
            paint((x,12.4*s),(x,14*s))
        m.box((0,1.078,s*15.37),(1.63,.72,2.3),'steel')
        m.beam((0,1.29,s*15.6),(0,4.04,s*14.3),.137,'steel')
        m.beam((0,4.04,s*14.3),(0,4.04,s*12.74),.122,'steel')
        m.box((0,4.18,s*12.77),(1.92,1.24,.14),'ice')
        for xx in (-.34,.34):
            m.box((xx,4.02,12.68*s),(.057,.51,.055),'orange',solid=False)
        for yy in (3.76,4.28):
            m.box((0,yy,12.68*s),(.72,.066,.06),'orange',solid=False)
        for j in range(16):
            a,b=j*tau/16,(j+1)*tau/16
            p=(.26*cos(a),3.77,s*12.39+.26*sin(a))
            q=(.26*cos(b),3.77,s*12.39+.26*sin(b))
            m.beam(p,q,.036,'orange',solid=False)
            m.beam(p,(.18*cos(b),3.36,s*12.39+.18*sin(b)),.017,'cream',n=5,solid=False)
        for x in range(-9,10,3):
            m.cyl((x,2.91,s*17.26),.074,4.64,'steel')
        for y in (.77,1.92,3.12,5.22):
            m.beam((-9,y,s*17.26),(9,y,s*17.26),.069,'steel')
        for x in range(-9,9):
            m.beam((x,.77,s*17.26),(x+1,5.22,s*17.26),.021,'steel',n=5,solid=False)
            m.beam((x+1,.77,s*17.26),(x,5.22,s*17.26),.021,'steel',n=5,solid=False)
    for i in range(5):
        m.box((10+i*.64,.93+i*.21,0),(.65,.64+i*.42,24),'ice')
        for j in range(4):
            m.box((10+i*.64,1.32+i*.42,-9.78+j*6.5),(.64,.14,4.8),'sand')
    # Poolside-style digital scoreboard on the fence, with a failed segment.
    m.box((0,4.3,-17.07),(5.26,1.73,.33),'slate',solid=False)
    for s in (-1,1):
        m.box((1.35*s,4.3,-16.88),(2.34,1.5,.12),'glass_dark',solid=False)
        for dx in (-.35,.35):
            x=1.35*s+dx
            for k,(ox,oy) in enumerate(((0,.5),(0,0),(0,-.5),(.26,.25),(.26,-.25),(-.26,.25),(-.26,-.25))):
                vertical=k>=3
                if k in ((1,) if dx<0 else ((0,1,2,5,6) if s<0 else (4,5))):
                    continue
                m.box((x+ox,4.3+oy,-16.806),(.09,.4,.065) if vertical else (.47,.09,.065),
                      'orange' if s<0 else 'lamp_glow',solid=False)
    city.put('w1_court',(50,0,-13))


def _residences(city):
    # A datum pillar grid, useable pilotis and a pair of stepped apartment wings.
    # The displaced tower has its own foundation; the entire base is buried.
    for tower in (False,True):
        model='w1_slip' if tower else 'w1_bays'
        m=city.model(model,'西岸倾斜塔楼' if tower else '错层阳台住宅')
        w,d=(19,18) if tower else (29,18)
        levels=13 if tower else 6
        m.box((0,.24,0),(w+.98,.48,d+1.22),'concrete')
        for s in (-1,1):
            for x in range(-2,3):
                m.box((x*w*.23,3.2,s*7.34),(.77,5.5,.77),'cream')
        m.box((-w*.27,3.12,-1.24),(w*.38,5.37,11.94),'glass')
        m.box((w*.37,3.01,-.31),(w*.21,5.36,15.74),'concrete')
        for j in range(levels):
            y=5.89+4.08*j
            trim=0 if tower else max(0,j-2)*3.81
            width=w-trim
            center=trim/2
            m.box((center,y+.26,0),(width+1.32,.57,d+1.68),'cream')
            m.box((center,y+2.13,-.34),(width,3.87,d-1.45),'glass')
            m.box((center,y+.98,8.99),(width+1.27,1.1,.34),'ice')
            m.box((center,y+1.69,9.01),(width+1.23,.13,.31),'steel')
            m.box((center,y+1.29,-8.77),(width+1.32,1.49,.32),'concrete')
            for s in (-1,1):
                x=center+s*(width/2-.31)
                m.box((x,y+2.18,0),(.57,3.88,17.36),'ice')
                for z in (-4.83,.12,5.21):
                    m.box((x+s*.34,y+2.32,z),(.18,2.36,3.69),'glass')
                m.box((x+s*.65,y+1.53,5.22),(.66,.97,4.01),'concrete')
                m.box((x+s*.64,y+1.13,4.97),(.78,.17,4.42),'cream')
            for i in range(9):
                x=center+width*(i/8-.5)
                m.box((x,y+2.11,7.99),(.18,3.97,.31),'steel')
                if not i%2:
                    m.box((x,y+2.11,-8.71),(.31,3.97,.77),'ice')
                    m.box((x,y+1.38,9.01),(.12,.81,.12),'steel',solid=False)
            pos=center+.32*width*(-1 if j%3==2 else 1)
            m.box((pos,y+2.54,8.35),(1.37,.99,.89),'ice')
            m.cyl((pos+.24,y+2.54,8.817),.37,.11,'steel',(90,0,0),n=12)
            m.box((center,y+2.3,8.03),(.73,4,1.49),'cream')
            # Air plant guards, shade fins and irregular balcony accent panels.
            for k in range(4):
                m.box((pos-.42,y+2.28+.17*k,8.811),(.33,.061,.092),'steel',solid=False)
            m.box((pos,y+1.03,9.184),(2.49,.61,.091),'algae' if j%3 else 'aqua',solid=False)
            for k in range(4):
                m.box((2*center-pos-.91+k*.59,y+2.48,8.45),(.15,3.13,.98),'timber',
                      rot=(0,-15,0),solid=False)
            if not tower:
                for i in range(2):
                    m.box((center+.79+i*.4,y+2.71,8.71),(.18,2.72,.46),'sand')
        y=5.89+4.08*levels
        m.box((center,y+.36,0),(width+1.42,.74,d+1.91),'ice')
        m.box((center-2,y+1.82,-3),(8.49,2.49,6.29),'concrete')
        m.cyl((center+2.2,y+2.83,2.46),2.05,4.22,'steel',n=24)
        for j in range(4):
            m.cyl((center+2.2,y+1.14+j*1.14,2.46),2.14,.117,'ice',n=24)
        for s in (-1,1):
            for i in range(4):
                m.box((center-2,y+1.13+i*.52,-3+s*3.15),(7.4,.21,.28),'steel')
    city.put('w1_slip',(-47,-4.68,-5),rot=(0,0,22))
    city.put('w1_bays',(51,0,-49))
    city.put('w1_bays',(-47,0,-57),rot=(0,8,0))
    city.put('w1_bays',(-49,0,62),rot=(0,160,0))


def _district(city):
    m=city.model('w1_streets','球场支路与滨海住宅支路')
    for x in (28,-36):
        for lo,hi in ((-85,16.81),(41.16,85)):
            m.box((x,.13,(hi+lo)/2),(10,.26,hi-lo),'asphalt')
            for j in range(int(lo+3),int(hi-3),6):
                m.box((x,.28,j),(.16,.043,3.77),'yellow',solid=False)
            for side in (-1,1):
                m.box((x+5*side,.3,(hi+lo)/2),(.28,.24,hi-lo),'ice')
        for y in (-27,10,47,77):
            for j in range(-5,6):
                m.box((x+j*.84,.29,y),(.38,.052,2.72),'white',solid=False)
    for x,z in ((-19,-65),(6,-66),(61,54),(-13,65),(67,-13)):
        m.box((x,.13,z),(15,.26,10),'slate')
        for j in range(5):
            m.box((x-6+j*3,.27,z),( .13,.036,9.17),'cream',solid=False)
    m.box((-45,.52,-4),(22,1.04,22),'slate')
    for j in range(10):
        m.box((-37+.59*cos(j),.66,-12+j*1.83),(1.9+.61*sin(j),.96,2.42),
              'concrete' if j%2==0 else 'ice',rot=(9*j,15*j,31*j))
    city.put('w1_streets',(0,0,0))
    for key,x,z,yaw in (
        ('office',-72,-72,0),('flats',-74,-39,90),('shop',-77,1,90),
        ('shop',-74,55,90),('flats',-13,78,180),('shop',67,73,-90),
        ('office',74,-67,-90),('flats',75,-33,-90),('shop',75,6,-90),
        ('flats',44,-75,0),('flats',-15,-76,0),('office',14,-75,0)):
        city.put(key,(x,0,z),rot=(0,yaw,0))
    for x,z,a in ((25.6,4,0),(25.6,-39,-7),(30.2,-3,176),(30.2,59,181),
                  (-33.8,-20,176),(-33.8,-28,180),(-17.5,-65,12),(7.5,-66,28),
                  (62.5,54,-9),(-14.5,65,4),(68.5,-13,6)):
        city.put('car',(x,.26,z),rot=(0,a,0))
    for x,z in ((22,-74),(34,-48),(22,-11),(22,3),(22,56),(-30,-69),(-30,-7),
                (-30,-23),(-30,47),(-30,61),(-23,43)):
        city.put('lamp',(x,0,z),rot=(0,90 if x in (22,-30) else -90,0))


def build(city):
    _seafront(city)
    _pages(city)
    _museum(city)
    _court(city)
    _residences(city)
    _district(city)
    city.route=[(0,city.depth-4.8,34),(-6,34,31),(-12,14,24),(-14,7.1,12),
                (-4,7.6,1),(6,7.8,-8),(1,6.5,-17),(3,4.7,-30),(3,4.6,-41)]
    city.pois=[('双浪石页',(-19.4,8.10,3.7)),('潮涡石页',(-5.82,8.10,-7.3)),
               ('日轮石页',(8.91,8.10,-18.3)),('美术馆柱廊',(8,4.56,-34.36)),
               ('沉降大道',(4,.49,30)),('社区球场',(50,.72,-13))]
    city.views=[((14,16,39),(-8,8,-4)),((-12,7.7,17),(-18,7.79,7)),
                ((8,6.41,1),(9,7.79,-15)),((38,5,6),(51,7,-31))]
