"""E1. Two parallel sponge beds beneath a submerged, two-level traffic interchange.

Godot metres above the sand datum. The three through routes are deliberately open:
the subway underpass, the deck above and the pedestrian bridge's lower arcade.
"""
from math import cos, sin, radians, degrees, pi, atan2, hypot, tau


def _strip(m, frames, width, thickness, colour, offset=0, lift=0, solid=True):
    """Closed continuous deck, including the slope of the parking spiral.

    Each frame is centreline x,y,z plus a horizontal lateral unit vector. The
    forward direction (dx,dz) is (lateral.z, -lateral.x). Split warped quads
    to make the helix triangulate identically for rendering and collision.
    """
    verts, faces = [], []
    for x, y, z, ux, uz in frames:
        b = len(verts)
        for sign, height in ((-1, 0), (1, 0), (1, -thickness), (-1, -thickness)):
            t = offset + sign * width * 0.5
            verts.append((x + ux*t, y + lift + height, z + uz*t))
        if b:
            for k in range(4):
                i, j = b+k, b+(k+1)%4
                faces.extend([(i-4, j-4, j), (i-4, j, i)])
    faces.extend([(3,2,1,0), (b,b+1,b+2,b+3)])
    m.mesh(verts, faces, colour, solid=solid)


def _pier(m, x, z, h, yaw):
    """T-head support with twin inclined haunches and rubber bearings."""
    m.box((x, .52, z), (4.6, 1.04, 3.5), 'slate', rot=(0, yaw, 0))
    m.box((x, (h-1.15)/2, z), (2.55, h-1.15, 2.12), 'concrete', rot=(0, yaw, 0))
    m.box((x, h-1, z), (10.8, 1.32, 2.35), 'ice', rot=(0,yaw,0))
    for side in (-1, 1):
        c, s = cos(radians(yaw))*side, -sin(radians(yaw))*side
        for dy,col in ((1.5,'algae'),(2.14,'yellow')):
            m.box((x+1.29*c,dy,z+1.29*s),(.11,.35,2.04),col,rot=(0,yaw,0),solid=False)
        m.beam((x, h-5, z), (x+4*c, h-1.1, z+4*s), 1.14, 'concrete', n=8)
        m.box((x+3*c, h-.15, z+3*s), (2, .34, 1.76), 'deep', rot=(0,yaw,0))


def _elevated(m, frames):
    _strip(m, frames, 13.8, 1.25, 'ice')
    _strip(m, frames, 12.96, .115, 'asphalt', lift=.1)
    for side in (-1,1):
        _strip(m, frames, 2.25, 1.15, 'slate', offset=3*side, lift=-1.20)
        _strip(m, frames, .50, .78, 'concrete', offset=6.63*side, lift=.76)
        _strip(m, frames, .14, .14, 'steel', offset=6.63*side, lift=1.32)
        _strip(m, frames, .13, .035, 'yellow', offset=5.8*side, lift=.123, solid=False)
        for x,y,z,ux,uz in frames:
            m.cyl((x+6.63*ux*side,y+1,z+6.63*uz*side),.07,.54,'steel',n=6,solid=False)
        for x,y,z,ux,uz in frames[1::3]:
            yaw=-degrees(atan2(uz,ux))
            m.box((x+6.9*ux*side,y+.38,z+6.9*uz*side),(.104,.26,.67),
                  'yellow' if side<0 else 'lamp_glow',rot=(0,yaw,0),solid=False)
    for (x,y,z,ux,uz), (xx,yy,zz,*_) in zip(frames,frames[1:]):
        m.box(((x+xx)/2, y+.113, (z+zz)/2), (.18,.04,hypot(xx-x,zz-z)*.46),
              'white', rot=(0,degrees(atan2(xx-x,zz-z)),0),solid=False)


def _interchange(city):
    # East-west lower deck doubles as the roof of a 16 m covered road.
    m = city.model('e1_underpass', '下穿通道与东西向高架')
    _elevated(m, [(x,10,0,0,1) for x in range(-84,85,4)])
    for side in (-1,1):
        for d in (32,56,80):
            _pier(m, side*d, 0, 7.65, 90)
        m.box((side*9.9, 4.39, 0), (1.1,8.78,13.8), 'concrete')
        m.box((side*9.30, 2.28, 0), (.2,.42,13.86), 'aqua', solid=False)
        for z in (-6.88,6.88):
            m.box((side*9.85,4.48,z),(1.5,8.96,.68),'ice')
            for h in (1.0,1.7,2.4):
                m.box((side*9.85,h,z*1.052),(1.55,.30,.13),'yellow',solid=False)
            if side > 0:
                m.box((0,8.15,z),(18.4,1.26,.6),'concrete')
        for z in (-3.1,3.1):
            m.box((side*9.28,4.5,z),(0.35,2.94,3.1),'slate')
            m.cyl((side*9.04,4.5,z),1.28,.19,'deep',rot=(0,0,90))
            m.cyl((side*8.87,4.5,z),.27,.25,'steel',rot=(0,0,90))
            for k in range(6):
                t = tau*k/6
                m.box((side*8.88,4.5+.7*cos(t),z+.7*sin(t)),(.15,.88,.31),
                      'concrete',rot=(degrees(t)+16,0,0),solid=False)
        for x in (4.9,5.4,5.9):
            m.beam((side*x,7.25,-6.89),(side*x,7.25,6.89),.17,'steel')
        for z in (-5,0,5):
            m.box((side*2.28,8.15,z),(.21,1.31,.13),'steel',solid=False)
            m.box((side*2.28,7.51,z),(1.6,.35,1.1),'steel')
            m.box((side*2.28,7.32,z),(1.46,.1,1.02),'lamp_glow',solid=False)
        # Contrasting lane lights sit on both mouths of the tunnel, clear of the diver.
        for z in (-7.19,7.19):
            direction=1 if z>0 else -1
            x=side*3.2
            m.box((x,8.15,z),(3.46,1.13,.17),'deep',solid=False)
            for sign in (-1,1):
                m.box((x+.26*sign,8.15,z+.12*direction),(.18,.89,.117),
                      'mint' if side==direction else 'orange',rot=(0,0,sign*-43),solid=False)
            for i in range(4):
                m.box((side*(5.68+.77*i),8.16,z+.087*direction),(.38,1.29,.24),
                      'yellow' if i%2 else 'slate',rot=(0,0,29*side),solid=False)
        for z in (-5.8,0,5.8):
            m.box((side*5.39,7.39,z),(1.57,.68,.175),'slate',solid=False)
            m.box((side*5.39,8.02,z),(.19,1.63,.198),'steel',solid=False)
    city.put('e1_underpass',(0,0,13))
    # Main carriageway turns through 90 degrees at constant radius.
    m = city.model('e1_flyover', '双音弧线高架')
    frames = [(x,24,-21,0,1) for x in range(-84,-16,4)]
    for i in range(21):
        a = pi*i/40
        frames.append((-16+45*sin(a),24,24-45*cos(a),-sin(a),cos(a)))
    frames.extend((29,24,z,-1,0) for z in range(28,85,4))
    _elevated(m, frames)
    for x in (-80,-58,-37,-16):
        _pier(m,x,-21,21.65,90)
    # Skip the lower carriageway. Pier spacing across the crossing is 27 m.
    for i in (9,14,22,28,34):
        x,_,z,ux,uz = frames[17+i]
        _pier(m,x,z,21.65,-degrees(atan2(uz,ux)))
    # Gantry with worn blank direction signs.
    for x in (-6.43,6.43):
        m.cyl((29+x,27.6,52),.18,7.2,'steel')
    for h in (30.2,31.1):
        m.beam((22.57,h,52),(35.43,h,52),.13,'steel')
    for x in (26,32):
        m.box((x,30.66,52.25),(5.4,2.3,.24),'ice')
        m.box((x,30.66,52.4),(5.2,2.1,.12),'blue')
        m.box((x,30.6,52.49),(.17,1.35,.08),'white',solid=False)
        for k in (-1,1):
            m.box((x+k*.22,31.02,52.49),(.17,.77,.08),'white',rot=(0,0,k*40),solid=False)
        for sign in (-1,1):
            m.cyl((x+sign*2.18,30.66,52.47),.105,.07,'brass',(90,0,0),n=8,solid=False)
    for i in range(16):
        m.beam((22.56+i*.8,30.2,52),(23.36+i*.8,31.1,52),.055,'steel',solid=False)
    city.put('e1_flyover',(0,0,0))
    for x,z,yaw,h in ((26,57,12,24.1),(-53,-18,83,24.1),(-32,10,106,10.1),(47,16,83,10.1)):
        city.put('car',(x,h,z),rot=(0,yaw,0))


def _ground(city):
    m = city.model('e1_avenue','科研环路与自行车道')
    m.box((0,.09,0),(16,.18,168),'asphalt')
    for side in (-1,1):
        for start,end in ((-84,-65),(-55,55),(65,84)):
            m.box((side*7.64,.35,(end+start)/2),(.6,.43,end-start),'ice')
        for start, end in ((-84,-65),(-55,55),(65,84)):
            centre = (start+end)/2
            m.box((side*9.45,.17,centre),(3.04,.34,end-start),'concrete')
            m.box((side*11.96,.105,centre),(2,.21,end-start),'red')
        for z in range(-82,83,6):
            m.box((side*3.65,.2,z),(.14,.043,2.85),'ice',solid=False)
            m.box((side*11.95,.23,z),(.114,.042,2.14),'white',solid=False)
        for z in (-60,60):
            m.box((side*46,.09,z),(76,.18,10),'asphalt')
            for x in range(13,85,5):
                m.box((x*side,.2,z),(2.4,.046,.13),'white',solid=False)
            for off in (-1,1):
                m.box((side*49,.2,z+off*4.64),(70,.042,.16),'yellow',solid=False)
            for x in range(1,7):
                m.box((x*side,.20,z+7*side),(.57,.04,3.6),'ice',solid=False)
    for z in range(-51,52,8):
        m.box((0,.205,z),(.18,.06,7.96),'yellow',solid=False)
    for z in (-38,3,28,48):
        m.box((1.88,.21,z),(.32,.05,3.4),'white',solid=False)
        for k in (-1,1):
            m.box((1.88+.5*k,.21,z-1.18),(.28,.05,1.62),'white',rot=(0,35*k,0),solid=False)
    city.put('e1_avenue',(0,0,0))
    for side in (-1,1):
        for z in (-49,-21,0,25,51,74):
            city.put('lamp',(side*9.7,.34,z),rot=(0,-90*side,0))
    for x,z,a in ((-4.8,31,11),(4.8,11,-8),(-3.3,-36,23),(-46,60,95),(59,-58,-76),(-22,-61,72)):
        city.put('car',(x,.18,z),rot=(0,a,0))


def _sponge(m, x, z, height, r, drift, double):
    """A hollow bent body and raised bands; the silhouette encodes the echo count."""
    n = 16
    def skin(profile, colour):
        v, f = [], []
        for t, radial in profile:
            for i in range(n):
                a = tau*i/n
                radius = r*radial*(1+.042*cos(5*a+.4)+.032*sin(3*a))
                v.append((x+radius*cos(a)+drift*t*t,
                          height*t+.08*t*sin(3*a), z+radius*sin(a)+.38*drift*t))
        for k in range(len(profile)):
            for i in range(n):
                ii, j = (i+1)%n, (k+1)%len(profile)
                f.extend([(k*n+i,j*n+i,j*n+ii),(k*n+i,j*n+ii,k*n+ii)])
        m.mesh(v,f,colour)
    skin([(0,.92),(.22,1.02),(.58,.92),(.84,.97),(.985,1.12),(1,.79),
          (.86,.68),(.62,.59),(.05,.47),(0,.47)],'aqua' if double else 'purple')
    for i in range(2 if double else 1):
        t = .98-.15*i
        radius = 1.13-.13*i
        skin([(t-.047,radius-.07),(t-.012,radius+.05),(t+.021,radius),
              (t+.02,.79),(t-.035,.79)], 'mint' if double else 'white')
    for i in range(24):
        a = tau*i*.381966
        t = .19+.57*i/24
        m.cyl((x+.967*r*cos(a)+drift*t*t,height*t,z+.967*r*sin(a)+.38*drift*t),
              .115*r*(1+.26*cos(i*2)),.19,'blue' if double else 'deep',
              rot=(90,90-degrees(a),0),n=8,solid=False)


def _echo(city):
    for double in (False,True):
        key = 'e1_double' if double else 'e1_single'
        m = city.model(key, '双回音管珊瑚' if double else '单回音管珊瑚')
        _sponge(m,0,0,5.9 if double else 5.15,1.02,.57,double)
        _sponge(m,1.24,1.28,3.1,.56,.65,double)
        _sponge(m,-1.18,.89,2.2,.43,-.5,double)
        m.cyl((0,.23,.3),1.87,.45,'slate',n=9)
        for i, z in enumerate((34,26,1,-6,-14,-23)):
            side = 1 if double else -1
            city.put(key,(side*(7.58+.28*cos(3*i)),.18,z+.7*side*sin(i)),rot=(0,side*(23+127*i),0))
    m = city.model('e1_peaks','石隙双峰标牌')
    for k in (-1,1):
        m.cyl((k*2, .83, -.3), 1.28, 1.89, 'slate', rot=(17*k,5,-10*k), n=7)
        m.box((k*.98,1.33,0),(.18,2.66,.24),'steel')
    m.box((0,2.38,.02),(3.24,2.5,.28),'cream')
    m.box((0,2.38,.18),(3.08,2.34,.09),'blue')
    for i in range(2):
        x = -.51+i*1.08
        v = [(u,y,z) for z in (.213,.262+i*.038) for u,y in
             ((x-.82,1.82),(x+.82,1.82),(x,3.1-.2*i))]
        m.mesh(v,[(2,1,0),(3,4,5),(0,1,4,3),(1,2,5,4),(2,0,3,5)],'white',solid=False)
    city.put('e1_peaks',(7.4,.35,-30.5),rot=(0,-22,0))


def _lab(city):
    m = city.model('e1_lab','海洋声学实验楼')
    m.box((0,.6,0),(25,1.2,20),'concrete')
    m.box((0,11,0),(22,20,17),'glass')
    for floor in range(5):
        y = 1.2 + floor*4
        m.box((0,y,0),(24,.5,18.6),'ice')
        for side in (-1,1):
            m.box((0,y+.48,8.68*side),(23,.58,.5),'slate')
            for x in range(-10,11,2):
                m.box((x,y+2,side*8.6),(.13,3.79,.25),'steel',solid=False)
            for z in range(-8,9,2):
                m.box((11.08*side,y+2,z),(.22,3.79,.14),'aqua',solid=False)
        # Projecting fins and recessed tinted panels isolate each instrument bay.
        for k in range(7):
            x=-4.97+2*k
            if (k+floor)%4 in (0,1):
                m.box((x,y+2.11,8.50),(1.76,2.59,.105),'glass_dark',solid=False)
            for i in range(2):
                m.box((x,y+3.16+i*.34,8.79),(1.96,.15,.85),'ice',rot=(14,0,0),solid=False)
    for i in range(5):
        m.box((11.19,11.24,-7.83+i*.53),(.51,18.9,.19),'steel',solid=False)
    m.box((-8.8,11.34,8.81),(4,22.68,2.16),'cream')
    for y in (15,16.2,17.4):
        for j in range(7):
            m.beam((-10.2+.4*j,y+.22*sin(j),9.94),(-9.8+.4*j,y+.22*sin(j+1),9.94),
                   .14,'blue',solid=False)
    m.box((0,21.21,0),(24.8,.75,19.2),'cream')
    m.box((0,21.66,0),(22,.17,17.5),'slate')
    m.box((5,22.95,-1),(8,2.7,10),'concrete')
    for x in (3.4,6.6):
        for z in (-4,0,2.5):
            m.cyl((x,24.44,z),1.1,.31,'steel')
            m.cyl((x,24.61,z),.79,.1,'deep',solid=False)
            for i in range(3):
                m.box((x,24.68,z+.33*(i-1)),(1.5,.08,.1),'concrete',solid=False)
    # Directional dish: shallow tapered bowl, tilted off zenith.
    m.cyl((-5,23,0),.34,2.9,'steel')
    # Parabolic reflector with a rolled edge, closed rear shell and an angled feed.
    rings=((.18,-.04),(1.16,.108),(2.11,.48),(2.21,.51),(2.21,.36),(1.2,-.035),(.18,-.20))
    verts,faces=[],[]
    for i,(r,h) in enumerate(rings):
        for j in range(24):
            a=tau*j/24
            verts.append((-5+r*cos(a),24+h*cos(pi/6)-r*sin(a)*.5,h*.5+r*sin(a)*cos(pi/6)))
            k=24*i+j
            q=24*i+(j+1)%24
            if i:
                faces.append((k-24,q-24,q,k))
    faces.extend([tuple(reversed(range(24))),tuple(range(len(verts)-24,len(verts)))])
    m.mesh(verts,faces,'ice')
    for a in (0,pi*.67,pi*1.33):
        m.beam((-5+2*cos(a),24.32-sin(a),.185+1.732*sin(a)),(-5,26,1.15),.065,'steel',solid=False)
    m.cyl((-5,26,1.15),.24,.48,'orange',rot=(30,0,0))
    m.box((1,5.1,10.55),(11,.37,5.1),'cream')
    for x in (-3.85,5.85):
        m.cyl((x,3.1,12.39),.21,3.87,'steel')
    for i in range(6):
        m.box((1,.1+i*.2,13.25-.6*i),(10,.2+i*.4,.62),'ice')
    for x in (-.1,2.1):
        m.box((x,3.07,8.78),(2.1,3.25,.34),'aqua')
        m.box((x,3.1,8.99),(.065,.78,.09),'steel',solid=False)
    for i in range(5):
        m.box((1,4.9,9.19+.79*i),(9.45,.084,.14),'lamp_glow',solid=False)
    for x in (-26,26):
        city.put('e1_lab',(x,0,-43))
    m = city.model('e1_link','通透斜撑连廊')
    m.box((0,.25,0),(30,.5,5.2),'concrete')
    m.box((0,4.15,0),(30.4,.33,5.4),'cream')
    for side in (-1,1):
        m.box((0,.89,2.42*side),(30,.77,.17),'glass')
        m.box((0,3.81,2.42*side),(30,.42,.17),'aqua')
        for i in range(10):
            x = -15+3*i
            m.box((x,2.22,2.43*side),(.15,3.65,.24),'steel')
            y = 1.26 if i%2 else 3.66
            m.beam((x,y,2.43*side),(x+3,4.92-y,2.43*side),.11,'slate')
        for i in range(10):
            m.box((-13.5+3*i,3.85,side*2.53),(2.77,.13,.13),
                  'lamp_glow' if i%3 else 'blue',solid=False)
    city.put('e1_link',(0,9,-43))


def _parking(city):
    m = city.model('e1_parking','科研区螺旋停车楼')
    # Open-ended ramp and decks share the same contact line at each floor.
    for floor in range(4):
        y = 4*floor
        m.box((0,.25+y,12),(32,.5,22),'concrete')
        for x in range(-15,16,3):
            m.box((x,.529+y,17.4),(.14,.065,8),'cream',solid=False)
        for k in (-1,1):
            m.box((16*k,y+1,12),(.27,1.1,22),'ice')
            m.box((9*k,y+1,1.15),(14,1.1,.29),'ice')
        m.box((0,y+.86,22.86),(32,.89,.31),'ice')
        for side in (-1,1):
            for j in range(6):
                m.box((side*16.15,y+.95,3.2+j*3.52),(.12,.32,3.35),
                      ('blue','aqua','yellow','orange')[floor],solid=False)
            if floor<3:
                for z in (6.81,16.8):
                    for j in range(6):
                        m.box((side*15.87,y+2.7,z-3.45+j*1.38),(.77,2.87,.17),
                              'steel',rot=(0,34*side,0),solid=False)
        for x in (-14,-6,6,14):
            if floor<3:
                for z in (2,12,21.6):
                    m.box((x,y+2.45,z),(.8,4,.8),'concrete')
        for i in (-3,-1,1,3):
            if (floor+i)%3:
                city.put('car',(58+3*i+1.5,.5+y,-10),rot=(0,6*sin(i+floor),0))
    # r=10, centre z=-12. Bend ends on the north edge of the decks.
    frames=[]
    for i in range(121):
        a = tau*i/40
        frames.append((10*sin(a),.5+i*.1,-12+10*cos(a),sin(a),cos(a)))
    _strip(m, frames,6,.47,'slate')
    _strip(m, frames,.18,.05,'yellow',lift=.038,solid=False)
    for side in (-1,1):
        batches = [(0,120)] if side<0 else [(i+3,i+37) for i in (0,40,80)]
        for a,b in batches:
            _strip(m,frames[a:b+1],.39,.92,'ice',side*2.84,.90)
            _strip(m,frames[a:b+1],.11,.11,'steel',side*2.84,1.24)
            for x,y,z,ux,uz in frames[a:b+1:2]:
                m.cyl((x+ux*2.84*side,y+1.03,z+uz*2.84*side),.065,.41,'steel',n=6,solid=False)
    for i in range(0,40,5):
        x,y,z,ux,uz=frames[i]
        h = y + (12 if i==0 else 8)
        m.cyl((x-ux*3.1,h/2,z-uz*3.1),.54,h,'concrete')
    m.box((-11,8,20),(5,16,7),'blue')
    # Recessed stair core and a three-dimensional parking icon.
    for i in range(3):
        m.box((-11,2.4+4*i,23.53),(3.9,2.81,.18),'glass_dark',solid=False)
        for j in range(3):
            m.box((-12.19+1.19*j,2.4+4*i,23.64),(.131,2.8,.15),'steel',solid=False)
    m.box((-11,13.59,23.609),(3.71,3.74,.27),'blue',solid=False)
    for x,y,w,h in ((-11.7,13.59,.45,2.88),(-10.84,14.83,1.63,.4),
                    (-10.84,13.36,1.63,.4),(-10.09,14.09,.42,1.73)):
        m.box((x,y,23.795),(w,h,.16),'white',solid=False)
    city.put('e1_parking',(58,0,-28))


def build(city):
    _ground(city)
    _interchange(city)
    _echo(city)
    _lab(city)
    _parking(city)
    for x,z in [(-71,-42),(-70,35),(73,-73),(-69,-73),(-21,-73),(24,-73)]:
        city.put('office',(x,0,z))
    for x,z in [(-40,39),(54,39),(-45,-74),(-60,73),(-28,73)]:
        city.put('flats',(x,0,z))
    for x,z in [(-53,-3),(-25,-4),(-74,-3),(-21,26),(62,75),(76,36),(46,-74)]:
        city.put('shop',(x,0,z))
    city.route = [(0,city.depth-4.8,34),(-2,26,36),(0,6,31),(0,3.8,16),
                  (-1,4.8,2),(1,5.6,-10),(2,4,-22),(5,3,-27)]
    city.pois = [('下穿通道',(0,9.16,19.8)),('弧线高架',(28.18,24.1,16)),
                 ('单环礁带',(-7.8,5.32,-6)),('双峰标牌',(7.4,2.73,-30.5)),
                 ('海洋声学楼',(-26,21.6,-43)),('螺旋停车楼',(58,12.5,-16))]
    city.views = [((-4,32,49),(1,7,-10)),((-.9,3.5,10),(.6,4,-12)),
                  ((1,3.2,-21),(7,3.6,-31)),((26,20,-15),(57,7,-32))]
