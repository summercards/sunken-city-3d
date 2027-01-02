"""S1 钟楼街 · 固定于 09:08 的城市图书馆与轻轨换乘中心。米制，+Z 朝南。"""
from math import cos, sin, radians, atan2, degrees


def _round(m, p, size, r, color, upright=False, solid=True):
    """Extrude a filleted rectangle. Upright for the railcar's section."""
    x,y,z = p
    w,h,d = size
    b,t = (h,d) if upright else (d,h)
    loop = []
    for k,(a,c) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for step in range(5):
            angle = radians(90*k+22.5*step)
            loop.append((a*(w/2-r)+r*cos(angle), c*(b/2-r)+r*sin(angle)))
    verts = [(x+u,y+v,z+s) if upright else (x+u,y+s,z-v)
             for s in (-t/2,t/2) for u,v in loop]
    n = len(loop)
    faces = [tuple(reversed(range(n))),tuple(range(n,2*n))]
    faces.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
    m.mesh(verts,faces,color,solid=solid)


def _clock(m, pos, r):
    """Both clocks read 09:08, with raised indices and scallops growing on the rim."""
    x,y,z = pos
    for a,b,c,col in [(0,.14,1.06,'slate'),(.09,.11,1.02,'brass'),(.156,.064,.967,'white')]:
        m.cyl((x,y,z+r*a),r*c,r*b,col,(90,0,0),n=48,solid=a==0)
    for j in range(60):
        if j%5:
            a=radians(j*6)
            m.box((x+.897*r*sin(a),y+.897*r*cos(a),z+.197*r),
                  (.016*r,.061*r,.026*r),'brass',(0,0,-6*j),solid=False)
    for j in range(12):
        a = radians(j*30)
        m.box((x+.815*r*sin(a),y+.815*r*cos(a),z+.199*r),
              (.056*r,(.203 if j%3==0 else .135)*r,.05*r),'deep',(0,0,-30*j),solid=False)
    m.cyl((x,y,z+.242*r),.062*r,.135*r,'brass',(90,0,0),n=12,solid=False)
    for i,(angle,length) in enumerate(((274,.57),(48,.77))):
        a = radians(angle)
        m.box((x+r*length*.43*sin(a),y+r*length*.43*cos(a),z+(.232+i*.047)*r),
              ((.088-i*.025)*r,r*length,.05*r),'deep',(0,0,-angle),solid=False)
    m.cyl((x,y,z+.296*r),.092*r,.064*r,'orange',(90,0,0),n=24,solid=False)
    for deg,scale in ((-52,.106),(-42,.088),(-30,.13),(123,.14),(137,.105)):
        a=radians(deg)
        cx,cy,cz=x+1.02*r*sin(a),y+1.02*r*cos(a),z+.17*r
        for j in (-2,-1,0,1,2):
            f=radians(deg+j*17)
            m.beam((cx,cy,cz),(cx+r*scale*sin(f),cy+r*scale*cos(f),cz+.036*r),
                   .24*r*scale,'sand' if j%2 else 'cream',n=6,solid=False)


def _book(m,p,s):
    x,y,z=p
    _round(m,p,(s*2.6,s*2.3,.14),.15*s,'orange',upright=True,solid=False)
    z-=.052
    for side in (-1,1):
        for h in (-.64,.57):
            m.beam((x,y+h*s-.12*s,z+.12),(x+.9*s*side,y+h*s+.1*s,z+.12),.046*s,'white',solid=False)
        m.beam((x+.9*s*side,y-.54*s,z+.12),(x+.9*s*side,y+.67*s,z+.12),.046*s,'white',solid=False)
    m.beam((x,y-.76*s,z+.12),(x,y+.45*s,z+.12),.05*s,'white',solid=False)


def _shelf(m,p,seed):
    x,y,z=p
    m.box((x,y+1.51,z),(3,3.02,.5),'sand')
    colors=('aqua','slate','mint','deep','cream','blue','orange','ice','steel')
    for row in range(5):
        m.box((x,y+row*.55+.16,z+.28),(2.84,.49,.1),'slate',solid=False)
        for j in range(8):
            k=seed+row*11+j*17
            height=.28+.04*(k%5)
            m.box((x-1.185+j*.34,y+row*.55+.045+height/2,z+.36),
                  (.32,height,.075),colors[k%9],solid=False)
        m.box((x,y+.05+row*.55,z+.32),(2.95,.084,.24),'concrete',solid=False)


def _tower(city):
    m=city.model('s1_clock','双面站钟与玻璃升降井')
    # Lift shaft runs up the west corner. Concrete blade steps past the clock housing.
    _round(m,(0,18.5,0),(13,37,11),.55,'ice')
    m.box((-4.45,18.82,.09),(4.24,37.64,11.67),'glass')
    m.box((-6.57,18.9,.1),(.17,37.8,11.9),'steel')
    for i in range(11):
        m.box((-4.45,1+3.5*i,5.97),(4.28,.19,.19),'slate')
        m.box((-6.73,1+3.5*i,.1),(.2,.19,11.8),'slate')
    for x in (-6.42,-4.42,-2.43):
        m.box((x,18.9,6.01),(.19,37.8,.26),'steel')
    for z in (-5.72,-2.85,.04,2.93,5.82):
        m.box((-6.76,18.9,z),(.22,37.8,.18),'steel')
    for y in (1,5.8,10.6,15.4,20.2,25,36.75):
        m.box((1.85,y,5.5),(8.1,.07,.14),'concrete',solid=False)
        m.box((6.5,y,0),(.12,.07,9.96),'concrete',solid=False)
    for x in (-1.84,1.88,5.6):
        m.box((x,13,5.58),(.12,24,.2),'concrete',solid=False)
    m.box((6.5,12.7,0),(.23,24.97,7.5),'glass')
    for z in (-3.65,-1.21,1.21,3.65):
        m.box((6.7,12.5,z),(.2,25,.18),'steel')
    for i in range(6):
        m.box((6.72,1.6+4*i,0),(.28,.22,7.5),'steel')
    # Back-lit train line diagram runs down the solid clock blade.
    m.box((1.89,13.08,5.67),(4.45,21,.34),'deep',solid=False)
    m.box((1.89,13.08,5.86),(.33,18.33,.13),'orange',solid=False)
    for i in range(7):
        y=4.17+2.95*i
        m.cyl((1.89,y,5.95),.57 if i in (2,5) else .39,.16,'cream',(90,0,0),n=12,solid=False)
        m.cyl((1.89,y,6.05),.21,.089,'lamp_glow' if i==5 else 'blue',(90,0,0),n=12,solid=False)
        m.box((1.89+1.14*(-1)**i,y,5.86),(.86,.125,.084),'ice',solid=False)
    for i in range(5):
        m.box((4.55+.32*i,13,5.76),(.135,22,.73),'brass',rot=(0,-18,0),solid=False)
    _clock(m,(1.93,30.9,5.62),3.72)
    _round(m,(0,37.14,0),(13.45,.38,11.54),.46,'cream')
    m.box((1,37.94,-1.06),(6.35,1.25,3.71),'concrete')
    for i in range(5):
        m.box((1,37.56+i*.2,.87),(5.7,.08,.2),'steel',solid=False)
    for x in (-1.7,3.4):
        m.cyl((x,39.01,-1.2),.24,1.04,'steel')
        m.cyl((x,39.59,-1.2),.38,.17,'cream')
    city.put('s1_clock',(18,.38,-8))
    m=city.model('s1_dial','东向站钟')
    _clock(m,(0,3.96,0),3.7)
    city.put('s1_dial',(24.62,27.32,-8),rot=(0,90,0))


def _station(city):
    m=city.model('s1_station','钟楼街站与双向扶梯')
    # Central island platform and lower station hall, leaving the bridge landing open.
    m.box((0,.19,0),(30,.38,54),'concrete')
    m.box((1.4,6.2,-14.7),(20,11.64,13.3),'glass')
    for x in range(-8,12,2):
        m.box((x,5.9,-7.99),(.18,11,.21),'steel')
    for z in (-21,-18,-15,-12,-9):
        for x in (-8.64,11.46):
            m.box((x,6,z),(.27,11,.21),'steel')
    for y in (1.1,5.5,10.7):
        m.box((1.4,y,-14.7),(20.6,.44,14),'ice')
    for x in (-11,3,14):
        for z in (-22,-9,8):
            m.cyl((x,5.8,z),.59,10.84,'ice')
            m.cyl((x,10.96,z),.86,.78,'steel')
    # Cut the island around the lift shaft, the escalators and the rail corridor.
    m.box((-4.2,11.52,-15.6),(19.6,1.0,18.8),'ice')
    m.box((-4.2,11.52,6.7),(19.6,1,3.2),'ice')
    m.box((4.05,11.52,-.55),(3.1,1,11.3),'ice')
    m.box((13,11.52,-8.35),(4,1,33.3),'ice')
    for x in (5.45,11.25):
        m.box((x,12.039,-8.35),(.29,.05,33.2),'yellow',solid=False)
    # East track is centred on local x=8; the canopy spans both platforms.
    for z in (-23,-16,-9,-2,5):
        m.box((14.21,15.84,z),(.49,7.68,.57),'steel')
        m.box((14.21,12.47,z),(.69,.89,.81),'orange')
        m.beam((14.21,17,z),(11.4,19.4,z),.21,'steel')
        m.box((8.72,19.52,z),(14.62,.46,.42),'steel')
    for z in (-19.5,-12.5):
        m.box((-.3,19.81,z),(32,.37,6.97),'ice')
    for z in (-5.5,1.5):
        m.box((9.12,19.81,z),(13.2,.37,6.98),'ice')
    for z in (-23.5,-9.4,5.4):
        m.box((9.1,19.87,z),(13.26,.77,.81),'cream')
        m.box((9.1,19.32,z),(13.15,.35,.47),'orange')
    # Pair of escalators rising from +Z, visible treads and handrails.
    for x in (-6.71,-3.49):
        for i in range(44):
            y=.38+(i+1)*11.64/44
            m.box((x,y-.27,23.5-i*.35),(2.86,.54,.35),'slate')
            m.box((x,y+.01,23.65-i*.35),(2.84,.028,.045),'yellow',solid=False)
    for x in (-8.25,-5.1,-1.95):
        for dy,col,th in ((-.52,'steel',1.28),(.72,'aqua',.8),(1.28,'slate',.17)):
            m.box((x,6.2+dy,15.975),(.29,th,19.31),col,rot=(degrees(atan2(11.64,15.4)),0,0))
        m.cyl((x,1.13,23.42),.15,1.5,'steel')
    for z in (11,17.6,23.6):
        for x in (-10.1,-.16):
            m.cyl((x,7.1,z),.19,13.44,'steel')
        m.box((-5.13,13.7,z),(10.72,.48,.4),'steel')
    for i in range(5):
        m.box((-5.1,14.02,10+i*3.2),(10.64,.21,3.14),'aqua')
        m.box((-5.1,14.1,8.4+i*3.2),(10.8,.38,.17),'steel')
    for x in (-10.38,-7.73,-5.1,-2.47,.18):
        m.box((x,14.08,16.39),(.17,.36,16.24),'steel')
    for x in (-12,-10.1,-.1,2.0,4.1):
        m.cyl((x,1.14,25.1),.17,1.52,'steel')
        m.cyl((x,1.64,25.1),.177,.15,'yellow',solid=False)
    # A suspended line marker hangs ahead of the escalator. Preserve 10 m clear.
    for x in (-7.45,-2.75):
        m.cyl((x,13.05,23.46),.061,1.31,'steel',n=8,solid=False)
    _round(m,(-5.1,11.77,23.46),(6.18,1.7,.3),.17,'deep',upright=True,solid=False)
    m.box((-5.85,11.77,23.633),(4.17,.13,.071),'orange',solid=False)
    for j in range(5):
        m.cyl((-7.64+j*.905,11.77,23.692),.154,.082,'lamp_glow' if j==3 else 'cream',
              (90,0,0),n=12,solid=False)
    for s in (-1,1):
        m.box((-3.09,11.8,23.64),(.13,1,.106),'white',solid=False)
        m.box((-3.09+.166*s,12.1,23.65),(.116,.55,.105),'white',(0,0,41*s),solid=False)
    for z in (-19.5,-12.5,-5.5,1.5):
        m.box((12.1,19.55,z),(.51,.16,5.7),'steel',solid=False)
        m.box((12.1,19.44,z),(.34,.086,5.47),'lamp_glow',solid=False)
        for i in range(3):
            cz=z-1.1+1.1*i
            m.cyl((13.44,12.3,cz),.107,.59,'steel',n=8,solid=False)
            m.box((13.44,12.64,cz),(.84,.16,.87),'orange' if i==1 else 'aqua',solid=False)
            m.box((13.82,13,cz),(.14,.78,.87),'blue',rot=(0,0,-10),solid=False)
    city.put('s1_station',(22,0,-10))
    # Open ends and clear interior permit traversal along X.
    m=city.model('s1_link','玻璃顶换乘天桥')
    m.box((0,.29,0),(19,.58,6.5),'concrete')
    m.box((0,.64,0),(19,.13,5.9),'ice')
    m.box((0,5.72,0),(19.4,.34,6.9),'cream')
    for side in (-1,1):
        z=3.1*side
        for i in range(6):
            x=-9.5+i*3.8
            m.box((x,3.02,z),(.21,5,.29),'steel')
            if i<5:
                a,b=(.57,5.54) if i%2==0 else (5.54,.57)
                m.beam((x,a,z),(x+3.8,b,z),.17,'ice')
        m.box((0,1.04,z),(19,.87,.23),'glass')
        m.box((0,1.59,z),(19,.14,.34),'sand')
        m.box((0,5.47,z),(19,.23,.26),'steel')
    for i in (-6,-2,2,6):
        m.box((i,5.47,0),(.2,.21,4.92),'aqua',solid=False)
    for side in (-1,1):
        for j in range(7):
            m.box((j*2.58-7.74,5.23,3.15*side),(2.49,.31,.35),
                  'orange' if j in (1,5) else 'deep',solid=False)
        m.box((0,.715,2.32*side),(18.87,.038,.16),'yellow',solid=False)
    city.put('s1_link',(-1.5,11.32,-20))


def _vehicles(city):
    m=city.model('s1_guideway','跨街轻轨桥与断口')
    # Local z ±61.5, terminates over the plaza.
    m.box((0,10.4,0),(4.42,.94,123),'concrete')
    m.box((0,11.15,0),(5.04,.56,123),'ice')
    for x in (-2.26,2.26):
        m.box((x,11.66,0),(.29,.51,123),'steel')
        m.box((x,12.03,0),(.39,.24,123),'cream')
    for x in (-.83,.83):
        m.box((x,11.63,0),(.12,.41,123),'steel')
    for j in range(89):
        m.box((0,11.52,-60.8+1.37*j),(2.51,.18,.24),'slate')
    for z in (-56,-40,-24,-8,8,24,40,56):
        m.cyl((0,5,z),.86,10,'concrete',n=20)
        m.cyl((0,.69,z),1.3,1.38,'steel',n=20)
        m.box((0,9.66,z),(4.28,.55,2.06),'ice')
        for x in (-1.7,1.7):
            m.beam((0,7.7,z),(x,9.55,z),.37,'concrete')
    for i in range(8):
        x=i*.53-1.85
        m.beam((x,10.28,61.4),(x+.15*cos(i),10-.5*sin(i),62.2+.63*cos(i*2)),.049,'steel',solid=False)
    city.put('s1_guideway',(30,0,-23.5))
    for train in (True,False):
        m=city.model('s1_train' if train else 's1_bus','橙带轻轨车厢' if train else '低地板公交')
        w,h,l=(3.48,3.92,17.92) if train else (2.78,3.21,11.7)
        r=.39 if train else .51
        f=l/2
        _round(m,(0,h/2+.55,0),(w,h,l),.48,'ice',True)
        _round(m,(0,h*.63+.55,0),(w+.04,h*.49,l+.06),.26,'deep',True)
        _round(m,(0,1.38,0),(w+.08,.56,l+.095),.16,'orange',True)
        _round(m,(0,h+.61,0),(w*.63,.29,l*.62),.14,'steel',True)
        for z in (-f*.43,0,f*.43):
            m.box((0,h+.88,z),(w*.49,.3,1.49),'cream')
            for j in range(4):
                m.box((0,h+1.04,z-.48+j*.32),(w*.41,.06,.12),'slate',solid=False)
        for i in (-1,1):
            for fz in ((.56,.76) if train else (.62,)):
                z=i*f*fz
                m.box((0,.65,z),(w*.74,.57,1.22),'slate')
                for side in (-1,1):
                    m.cyl((side*(.85 if train else w*.44),r,z),r,.32,
                          'steel' if train else 'black',(0,0,90),n=20)
                    if not train:
                        m.cyl((side*w*.5,r,z),.29,.12,'steel',(0,0,90))
            for j in range(9):
                z=(j-4)*l/9
                x=i*(w/2+.049)
                if j in (1,6):
                    m.box((x,2,z),(.085,2.7,l/9-.13),'concrete')
                    for s in (-1,1):
                        m.box((x+i*.05,2.47,z+s*l/36),(.072,1.42,l/18-.17),'glass')
                    m.box((x+i*.06,2,z),(.064,2.62,.059),'steel',solid=False)
                else:
                    m.box((x,h*.63+.55,z),(.075,h*.413,l/9-.13),'glass')
            _round(m,(0,h*.63+.55,i*(f+.056)),(w*.83,h*.417,.09),.21,'glass',True)
            m.box((0,.67,i*(f+.08)),(w*.8,.26,.26),'slate')
            m.box((0,h+.22,i*(f+.03)),(w*.61,.31,.19),'slate')
            for s in (-1,1):
                m.cyl((s*w*.3,1.27,i*(f+.097)),.145,.15,'lamp_glow' if i>0 else 'red',(90,0,0))
                m.beam((s*w*.34,h*.47+.55,i*(f+.105)),(s*w*.11,h*.62+.55,i*(f+.105)),.034,'steel',solid=False)
    city.put('s1_train',(30,11.835,28.58))
    city.put('s1_train',(30,11.835,10.24))
    city.put('s1_bus',(-24,.22,22),rot=(0,81,-2))
    city.put('s1_bus',(46.2,.22,-21),rot=(0,-3,0))


def _library(city):
    m=city.model('s1_library','市图书馆与退台阅览厅')
    # Local origin (-32,-16). On the east flank, a roofless landing overlooks the street.
    m.box((0,.24,4),(44,.48,58),'concrete')
    m.box((0,.76,-1),(37,.56,34),'ice')
    for j in range(4):
        m.box((1,1.05-.14*j,16.32+.64*j),(26,.16,.64),'cream')
    m.box((-2,6.15,-4),(30,10.24,23),'glass')
    for y in (1.29,6.35,11.65):
        m.box((-2,y,-4),(30.52,.46,23.6),'ice')
    for i in range(12):
        m.box((-16.89+i*2.7,6.14,7.66),(.2,10.28,.32),'steel')
    for i in range(9):
        for side in (-1,1):
            m.box((-2+15.16*side,6.08,-15+i*2.7),(.32,10.2,.19),'steel')
    # Ground floor south reading room, accessible through a six metre opening.
    m.box((-4,6.17,15.8),(30.09,.49,.59),'cream')
    for x in (-17.9,-15,-12,-9,2,5,8,14):
        m.box((x,6.37,15.43),(.34,10.83,.39),'steel')
    for x in (-13.57,8.17):
        m.box((x,3.54,15.47),(8.26,4.94,.13),'glass')
    for i in range(3):
        _shelf(m,(-5.8+i*3.31,1.04,8.63),i+2)
    for x in (-11,-6,6):
        m.box((x,1.88,12.1),(3.1,.18,1.19),'cream')
        for s in (-1,1):
            m.box((x+s*1.22,1.43,12.1),(.18,.78,.96),'steel')
            m.box((x+s*.96,1.57,13.46),(.94,.19,.8),'ice')
            m.cyl((x+s*.96,1.29,13.46),.14,.5,'steel')
            m.box((x+s*.96,2.01,13.83),(.94,.97,.17),'slate',rot=(10,0,0))
        # Forgotten hardback and task lamp on each reading desk.
        for k,c in enumerate(('red','cream','red')):
            m.box((x+.68,1.983+.04*k,12.13),(.5,.052,.65),c,rot=(0,-17,0),solid=False)
        m.cyl((x-.81,2.009,11.89),.218,.085,'steel',n=10,solid=False)
        m.beam((x-.81,2.01,11.89),(x-.81,2.64,11.98),.045,'brass',solid=False)
        m.box((x-.81,2.65,12.07),(.68,.18,.31),'green',solid=False)
        m.box((x-.81,2.547,12.107),(.5,.07,.194),'lamp_glow',solid=False)
    # Deep sun blades running up the stacks over the window wall.
    for j in range(3):
        x=-14+j*5
        m.box((x,6.31,1),(1.18,10.55,33.2),'ice')
        m.box((x,6.33,17.59),(.92,10.45,.23),'cream')
    for x in (-16,-10,-6,0,4,8,12):
        m.box((x,9.08,15.4),(.19,5.45,.26),'steel')
    m.box((-1,9,15.21),(32.75,5.54,.14),'glass')
    # East landing with no upper overhang. Leading edge ends at x=-11.
    m.box((0,11.65,-.4),(42,.73,36),'cream')
    for z in (-15,-9,-3,3,9,15):
        m.cyl((19.76,5.91,z),.39,10.86,'steel')
        m.cyl((19.76,11.08,z),.77,.49,'ice')
    for z,d in ((-13.02,9.56),(8.63,17.3)):
        m.box((20.72,12.59,z),(.21,1.16,d),'glass')
        m.box((20.72,13.24,z),(.29,.17,d),'sand')
    for j,(x,z,w,d,level) in enumerate(((-3,-1,31,30,12),(-3,-6,27,20,18.1))):
        m.box((x,level+3,z),(w,6,d),'glass_dark' if j else 'glass')
        for k in range(10):
            for i in range(3):
                if (k+i+2*j)%11==1:
                    continue
                m.box((x+w*(k/10-.455),level+4.5+.31*i,z+d/2+.38),
                      (w/10-.09,.123,.86),'timber',rot=(14,0,0),solid=False)
        for side in (-1,1):
            for i in range(11):
                m.box((x+(i/10-.5)*w,level+3,z+side*(d/2+.16)),(.17,6,.27),'steel')
                m.box((x+side*(w/2+.15),level+3,z+(i/10-.5)*d),(.28,6,.17),'steel')
            m.box((x+side*w/2,level+3.89,z),(.42,.14,d),'aqua')
        m.box((x,level+4.12,z+d/2+.17),(w,.16,.35),'aqua')
        m.box((x,level+6.04,z),(w+2.44,.66,d+1.98),'cream')
        m.box((x,level+5.57,z+d/2+.6),(w+2.1,.38,.36),'sand')
    _book(m,(-14,15.07,14.54),1.72)
    m.box((-8,25.72,-7),(11,2.58,6),'ice')
    for i in range(4):
        m.box((-8,24.85+.49*i,-3.88),(9.58,.29,.29),'steel')
    for i in range(3):
        m.cyl((i*3.63-11.7,27.13,-7),1.51,.35,'concrete',n=24)
        m.cyl((i*3.63-11.7,27.35,-7),1.27,.14,'slate',n=24)
    for x in (1,5):
        for z in (-12,-6,0):
            m.box((x,25.14,z),(3.7,.18,5.63),'blue',rot=(11,0,0))
            m.box((x,24.68,z),(2,.65,1.07),'concrete')
    city.put('s1_library',(-32,0,-16))
    # Return hatch is recessed behind a free standing, open-sided counter.
    m=city.model('s1_return','共时钟与自助还书口')
    m.box((0,2.97,-.4),(4.94,5.94,.5),'concrete')
    for x in (-2.11,2.11):
        m.box((x,2.99,0),(.73,5.98,1.32),'ice')
    m.box((0,.43,.19),(3.5,.86,.96),'ice')
    m.box((0,3.69,.19),(3.5,4.49,.96),'ice')
    m.box((0,1.15,-.12),(3.5,.57,.12),'deep')
    m.box((0,.85,.35),(3.74,.14,1.19),'steel')
    m.box((0,1.48,.34),(3.75,.15,1.15),'steel')
    for x in (-1.76,1.76):
        m.box((x,1.16,.41),(.12,.68,.89),'steel')
    for y,c,h in ((.94,'blue',.04),(1.055,'cream',.19),(1.17,'blue',.04)):
        m.box((.37,y,.83),(1.07,h,1.14),c,rot=(0,-12,0),solid=False)
    _clock(m,(0,4.08,.76),1.46)
    _book(m,(-1.07,2.05,.724),.36)
    m.box((.64,2.05,.77),(1.65,.76,.24),'slate')
    m.box((.64,2.07,.902),(1.47,.59,.036),'glass',solid=False)
    m.box((1.99,2.46,.704),(.76,.51,.16),'yellow')
    for i in range(3):
        m.box((1.77+.21*i,2.47,.81),(.08,.23,.084),'slate',solid=False)
    m.box((0,6.12,.18),(5.42,.34,1.99),'cream')
    for i in range(5):
        m.box((.21+.218*i,2.07,.932),(.112,.236,.047),'lamp_glow' if i==3 else 'aqua',solid=False)
    m.box((0,1.391,.72),(2.57,.067,.25),'lamp_glow',solid=False)
    city.put('s1_return',(-24.65,1.07,.18))


def _corner(city):
    m=city.model('s1_corner','转角便利店与弧角阳台公寓')
    _round(m,(0,.3,0),(20,.6,19),2.8,'concrete')
    _round(m,(0,2.58,0),(18,4.42,16),2.4,'glass')
    _round(m,(0,4.7,0),(19.87,1.03,18.58),2.97,'orange')
    _round(m,(0,4.11,0),(19.59,.18,18.26),2.93,'cream')
    for i in range(7):
        m.box((-6+i*2,2.2,8.05),(.13,3.62,.22),'steel')
        m.box((9.05,2.2,-6+i*2),(.22,3.62,.13),'steel')
    for i in range(5):
        y=5.19+i*4.05
        _round(m,(0,y+2,0),(17.5,4.13,15.3),1.76,'ice')
        _round(m,(0,y+.26,0),(20.02,.53,18.74),3.29,'cream')
        _round(m,(6.1,y+.81,5.32),(7.76,1.16,8.02),3.29,'concrete')
        _round(m,(6.1,y+1.46,5.32),(7.86,.19,8.12),3.34,'cream')
        for x in (-5.8,-1.63,3.45):
            m.box((x,y+2.27,7.72),(3.32,2.43,.23),'glass')
            m.box((x,y+2.27,7.87),(.16,2.49,.11),'steel')
            m.box((8.79,y+2.27,x),(.2,2.43,3.31),'glass')
            m.box((8.93,y+2.27,x),(.16,2.49,.15),'steel')
        for x in (-5,3):
            m.box((x,y+2.18,-7.71),(4.56,2.33,.19),'glass')
            m.box((-8.87,y+2.18,x),(.31,2.33,4.56),'glass')
        m.box((-6.67,y+1.15,8.12),(1.48,1.02,.72),'concrete')
        m.cyl((-6.95,y+1.15,8.51),.385,.14,'steel',(90,0,0))
    _round(m,(0,25.65,0),(20,.62,18.7),3.22,'cream')
    m.box((-4,27,0),(7.8,2.14,6.9),'concrete')
    for x in (0,4.1):
        m.cyl((x,26.61,-1.83),1.6,1.41,'ice')
    city.put('s1_corner',(-70,0,5))
    city.put('s1_corner',(67,0,-24),rot=(0,-90,0))
    m=city.model('s1_books','社区书店')
    m.box((0,.24,0),(23,.48,16),'concrete')
    m.box((0,5.58,-1.8),(21.4,10.24,10.48),'glass')
    for i in range(3):
        m.box((0,5.4+i*2.68,0),(22.83,.54,15.93),'cream')
    m.box((0,8.02,5.48),(21.4,4.9,4.18),'glass')
    for i in range(9):
        x=-10.45+i*2.61
        m.box((x,8.13,7.73),(.19,4.89,.24),'steel')
        if i not in (4,5):
            m.box((x,2.8,7.47),(.29,4.71,.41),'steel')
    for j in range(13):
        m.box((-9.81+j*1.63,4.83,7.31),(1.61,.14,2.12),
              'cream' if j%2 else 'orange',rot=(18,0,0),solid=False)
    _book(m,(-7.17,8.17,7.96),1.72)
    for i,x in enumerate((-8,-4,6)):
        _shelf(m,(x,.48,3.96),i)
    city.put('s1_books',(-32,0,47),rot=(0,180,0))


def _roads(city):
    m=city.model('s1_crossing','钟楼街与缆车路')
    # Two east-west roads, three north-south links. Stop bars precede the crossings.
    for z in (26,-48):
        m.box((0,.11,z),(170,.22,16),'asphalt')
        for i in range(-14,15):
            x=i*5.85
            if min(abs(x-a) for a in (0,48,-57))>11:
                m.box((x,.233,z),(2.92,.028,.17),'yellow',solid=False)
        for x in (0,48,-57):
            for side in (-1,1):
                for i in range(-5,6):
                    m.box((x+i*1.04,.24,z+side*6.31),(.51,.033,2.53),'cream',solid=False)
                    m.box((x+side*6,.24,z+i*.93),(2.56,.033,.43),'cream',solid=False)
    for x in (0,48,-57):
        for a,b in ((-85,-56),(-40,18),(34,85)):
            m.box((x,.11,(a+b)/2),(14,.22,b-a),'asphalt')
            for side in (-1,1):
                m.box((x+side*6.78,.3,(a+b)/2),(.43,.19,b-a),'ice')
            for i in range(a+3,b-1,6):
                m.box((x,.235,i),(.18,.033,2.97),'yellow',solid=False)
    for z in (17.87,34.15,-39.86,-56.14):
        for a,b in ((-85,-64),(-50,-7),(7,41),(55,85)):
            m.box(((a+b)*.5,.26,z),(b-a,.28,.31),'concrete')
    for x,z in ((-14,16),(14,16),(16,36),(-16,36),(-41,16),(39,36),(39,16)):
        m.cyl((x,.93,z),.19,1.86,'steel')
        m.cyl((x,1.55,z),.2,.24,'yellow',solid=False)
    city.put('s1_crossing',(0,0,0))
    m=city.model('s1_stop','玻璃公交站亭与候车椅')
    m.box((0,.21,0),(8,.42,3),'concrete')
    for x in (-3.56,0,3.56):
        m.box((x,1.93,-.98),(.15,3.16,.19),'steel')
        m.box((x,3.47,.12),(.17,.2,2.85),'steel')
        m.beam((x,2.71,-.98),(x,3.47,.79),.083,'steel')
    for i in range(4):
        x=-2.73+i*1.82
        m.box((x,3.61,.12),(1.78,.14,2.8),'aqua')
    for i in range(5):
        x=1.68-i*.84
        m.box((x,.94,0),(.8,.13,.82),'ice')
        m.box((x,1.34,-.41),(.8,.92,.13),'cream',rot=(-8,0,0))
    for x in (-1.43,1.43):
        m.cyl((x,.51,0),.08,.84,'steel')
    m.box((0,.8,0),(4.11,.16,.21),'steel')
    m.box((0,3.72,1.51),(7.56,.32,.16),'green')
    m.box((-2.94,1.78,-.93),(1.11,2.26,.19),'blue')
    m.box((-2.94,1.77,-.8),(.92,1.77,.1),'cream')
    for i in range(6):
        m.box((-2.94,1.16+i*.2,-.731),(.69,.083,.05),'glass' if i!=3 else 'orange',solid=False)
    city.put('s1_stop',(-25,.48,14.92))
    city.put('s1_stop',(-31,0,36.6),rot=(0,180,0))
    city.put('s1_stop',(38.82,0,-20),rot=(0,90,0))
    m=city.model('s1_signal','悬臂交通灯')
    m.cyl((0,3.88,0),.14,7.76,'steel')
    m.cyl((0,.77,0),.28,1.54,'slate')
    m.beam((0,7.51,0),(5.95,7.51,0),.129,'steel')
    m.beam((0,6.25,0),(2.76,7.51,0),.087,'steel')
    m.box((5.03,7.04,.15),(2.84,.91,.57),'slate')
    for i,c in enumerate(('red','yellow','green')):
        m.cyl((4.17+.86*i,7.03,.49),.36,.28,'deep',(90,0,0))
        m.cyl((4.17+.86*i,7.03,.636),.28,.052,c,(90,0,0),solid=False)
    for x,z,r in ((-8,16,0),(8,36,180),(39,16,0),(39,35,90),(-48,36,180),(-8,-39,0)):
        city.put('s1_signal',(x,0,z),rot=(0,r,0))
    for x,z,yaw in ((-4,41,183),(3,66,-4),(2,-62,171),(-53,-16,2),(-53,-23,-11),
                    (-61,46,183),(52,46,-4),(67,29,-90),(-42,30,-86),(65,-51,90),(-34,-50,90)):
        city.put('car',(x,.22,z),rot=(0,yaw,0))
    for x,z in ((-9,49),(-9,72),(-9,-31),(-9,-9),(8,59),(8,76),(-65,-15),
                (56,-32),(56,4),(-48,38),(-17,38),(57,40),(77,40),(39,55)):
        city.put('lamp',(x,0,z),rot=(0,90 if x<0 else -90,0))


def build(city):
    _roads(city)
    _library(city)
    _station(city)
    _tower(city)
    _vehicles(city)
    _corner(city)
    for key,x,z,yaw in (
        ('office',-75,-30.8,0),('office',-72,-71,0),('flats',-37.5,-69,0),
        ('office',-16,-72,0),('office',15,-72,0),('flats',72,-71,-90),
        ('shop',67,8,-90),('shop',-75,45,90),('flats',-74,69,90),
        ('flats',-36,72,180),('shop',22,68,180),('shop',68,65,-90)):
        city.put(key,(x,0,z),rot=(0,yaw,0))
    city.route=[(0,city.depth-4.8,34),(8.6,30,14),(9.3,14.2,-7),(9.3,14.2,-20),
                (-14,14.2,-20),(-14,14.2,4),(-14,4,6),(-24.65,2.35,2.29)]
    city.pois=[('车站钟楼',(19.93,31.28,-1.64)),('轻轨断口',(30,14.85,37.62)),
               ('换乘天桥',(-1.5,17.21,-20)),('市图书馆',(-34,24.47,-10)),
               ('还书口',(-24.65,2.22,1.01)),('社区书店',(-32,10.9,47))]
    city.views=[((8,19,64),(0,13,-4)),((44,19,51),(21,19,1)),
                ((-28.2,3.36,8.3),(-24.65,3.34,1.22)),((-11.8,16,-20),(6,14.13,-20))]
