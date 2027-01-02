"""浮箱湾 | N1. Interrupted evening ferry service and intermodal port, metres Y up."""
from math import cos, sin, pi, sqrt


def _ring(m,p,r,t,colour,axis=(1,0,0),up=(0,1,0),span=1.,bands=False):
    """Tubular ring with a real central opening. Stretched links alternate planes."""
    a,b,c=axis
    d,e,f=up
    normal=b*f-c*e,c*d-a*f,a*e-b*d
    n,k=(32,8) if bands else (16,6)
    verts=[]
    for i in range(n):
        u=2*pi*i/n
        for j in range(k):
            v=2*pi*j/k
            x=(r*span+t*cos(v))*cos(u)
            y=(r+t*cos(v))*sin(u)
            verts.append(tuple(p[h]+axis[h]*x+up[h]*y+normal[h]*t*sin(v) for h in range(3)))
    faces=[]
    for i in range(n):
        for j in range(k):
            l=(j+1)%k
            h=(i+1)%n
            faces.append((i*k+j,h*k+j,h*k+l,i*k+l))
    if not bands:
        m.mesh(verts,faces,colour)
        return
    # The white covers are a second concentric surface only over the four straps.
    m.mesh(verts,faces,colour)
    for i in range(0,n,8):
        for j in range(i,i+2):
            a,b=2*pi*j/n,2*pi*(j+1)/n
            m.beam((p[0]+r*cos(a),p[1]+r*sin(a),p[2]),
                   (p[0]+r*cos(b),p[1]+r*sin(b),p[2]),t*1.07,'white',n=12,solid=False)


def _floats(city):
    # Cargo pontoons identified by actual raised paint strokes, no texture fonts.
    cells=['abcdef','bc','abdeg','abcdg','bcfg','acdfg','acdefg','abc','abcdefg','abcdfg']
    def markings(m,x,y,z,i):
        segments=[(0,1),(.5,.5),(.5,-.5),(0,-1),(-.5,-.5),(-.5,.5),(0,0)]
        for dx,digit in [(-.79,i//10),(.79,i%10)]:
            for letter,(a,b) in zip('abcdefg',segments):
                if letter in cells[digit]:
                    w,h=(1.12,.215) if not a else (.215,.835)
                    m.box((x+dx+a*1.12,y+b*1.10,z),(w,h,.06),'white',solid=False)
    # coordinates denote the bottom of each cargo float and the level of its mooring
    positions=[(-7,40,22,6.3),(7.2,34,12,0),(-6,27,3,6.3),(4,20,-5,6.3),
               (-7.6,14,-10,6.3),(8,12,-54,0),(18,17,-61,0),(28,23,-70,0)]
    m=city.model('n1_buoy','双箍浮箱')
    m.box((0,1.85,0),(7.4,3.5,3.75),'blue')
    for s in (-1,1):
        m.box((s*2.8,1.85,0),(.33,3.7,3.95),'steel')
        for k in (-1,1):
            for y in (.53,3.15):
                m.box((s*2.8,y,k*1.985),(.37,.50,.09),'orange',solid=False)
            m.box((s*3.43,1.85,k*1.89),(.19,2.96,.07),'aqua',solid=False)
        m.box((0,3.63,s*1.27),(4.88,.11,.15),'ice',solid=False)
        m.box((s*3.72,1.85,0),(.1,2.3,2.7),'slate',solid=False)
        for y in (.83,2.87):
            for z in (-1.08,1.08):
                m.cyl((s*3.79,y,z),.144,.094,'brass',(0,0,90),n=6,solid=False)
        for j in range(4):
            m.box((s*3.79,1.37+j*.31,0),(.13,.12,1.83),'steel',solid=False)
    m.cyl((0,3.63,0),.82,.19,'slate',n=12,solid=False)
    m.cyl((0,3.76,0),.69,.09,'orange',n=12,solid=False)
    m.cyl((0,.065,0),.39,.13,'yellow')
    for i,(x,y,z,base) in enumerate(positions,1):
        city.put('n1_buoy',(x,y,z))
        # Each mooring is independently anchored. Its stencil sits on the float.
        name='n1_stay_%02d'%i
        m=city.model(name,'浮箱锚座与编号 %02d'%i)
        h=y-base
        m.cyl((0,.4,0),1.27,.8,'slate',n=8)
        m.cyl((0,.88,0),.66,.18,'orange')
        m.cyl((0,(h+.97)/2,0),.105,h-.97,'deep',n=8)
        markings(m,0,h+1.85,1.884,i)
        # Thin illuminated tendrils, offset downstream.
        for j in range(14):
            u=2*pi*j/14
            a=(cos(u)*1.85,h+.11,sin(u)*1.14)
            b=(a[0]+.18,h-.7-.23*cos(u*3),a[2]+.12)
            c=(a[0]+.70,h-1.65-.48*sin(3*u),a[2]+.45)
            m.beam(a,b,.065,'mint',n=5,solid=False)
            m.beam(b,c,.048,'aqua',n=5,solid=False)
        city.put(name,(x,base,z))


def _crane(city):
    m=city.model('n1_crane','双轨岸桥')
    for s in (-1,1):
        for q in (-1,1):
            x,z=s*13,q*7
            m.box((x,.80,z),(3,1.6,6),'slate')
            m.box((x,2,z),(3.25,.8,6.1),'yellow')
            for j in range(5):
                m.box((x+(j-2)*.58,2,z+q*3.065),(.34,.78,.05),'black',
                      rot=(0,0,-23),solid=False)
            m.beam((x,2,z),(s*9,24,q*3),1.12,'orange',n=6)
            m.beam((x,3,z),(s*8,18,-q*4),.41,'red',n=6)
            m.beam((x,4,z),(s*1,18,q*4.5),.45,'orange',n=6)
        m.box((0,18,s*4.5),(23,1.2,1.15),'orange')
        m.box((5,24,s*2.7),(57,2.35,1.05),'orange')
        m.box((5,25.22,s*2.7),(57,.15,1.16),'cream',solid=False)
        m.beam((-7,25,s*2.7),(-.6,36,s*2.7),.88,'orange')
        m.beam((3,25,s*2.7),(-.6,36,s*2.7),.57,'red')
        for x in (-22,15,31):
            m.beam((-.6,36,s*2.7),(x,25,s*2.7),.125,'steel',n=6)
        for x in range(-20,34,3):
            m.beam((x,25.2,s*3.18),(x,26.25,s*3.18),.062,'steel',n=5,solid=False)
        m.beam((-20,26.25,s*3.18),(33,26.25,s*3.18),.06,'yellow',solid=False)
    for x in range(-21,34,4):
        m.box((x,24,0),(.46,.9,4.55),'red')
    m.box((-.6,36.2,0),(1.75,1.2,7.2),'orange')
    m.box((-17,27.2,0),(10,4,5.25),'cream')
    m.box((-17,29.34,0),(10.5,.38,5.8),'slate')
    m.box((-17,27.35,2.64),(8,1.4,.09),'glass',solid=False)
    for j in range(6):
        m.box((-21+j*1.6,27.35,2.68),(.14,1.55,.15),'steel',solid=False)
    for j in range(7):
        m.box((-17,26.67+j*.27,-2.7),(7.89,.12,.23),'steel',solid=False)
    m.cyl((-.6,36.96,0),.39,.39,'slate',n=10,solid=False)
    m.cyl((-.6,37.33,0),.24,.4,'lamp_glow',n=10,solid=False)
    m.box((11,22.38,0),(5,1.1,6),'steel')
    m.box((11,20.8,3.9),(3.6,2.8,2.4),'glass')
    m.box((11,22.08,4.16),(4,.3,2.93),'orange',solid=False)
    for j in (-1,0,1):
        m.box((11+1.74*j,20.72,5.09),(.13,2.61,.17),'steel',solid=False)
    m.box((11,20.09,5.13),(3.78,.15,.13),'yellow',solid=False)
    m.box((11,19.25,3.9),(3.9,.39,2.7),'yellow')
    for s in (-1,1):
        for q in (-1,1):
            m.beam((11+s*1.8,22,q*1.5),(11+s*4.5,13,q*1.3),.09,'deep')
    m.box((11,12.8,0),(11,.65,3.2),'yellow')
    for x in (6.5,15.5):
        m.box((x,12.2,0),(.65,.8,3.35),'steel')


def _cargo(city):
    for name,col in (('n1_box','blue'),('n1_coral_box','orange')):
        m=city.model(name,'港区货柜'+('蓝' if col=='blue' else '橙'))
        m.box((0,1.45,0),(11.9,2.88,2.5),col)
        for s in (-1,1):
            for j in range(-9,10):
                m.box((j*.606,1.45,s*1.26),(.13,2.47,.08),col,solid=False)
            for h in (.1,2.8):
                m.box((0,h,s*1.25),(12,.2,.16),'slate',solid=False)
            for z in (-.76,.76):
                m.box((s*5.96,1.45,z),(.1,2.52,.11),'steel',solid=False)
        m.box((3.7,1.94,1.328),(2.65,.8,.08),'cream',solid=False)
        m.box((-4.9,.85,1.328),(.61,.61,.07),'yellow',solid=False)
        for s in (-1,1):
            # Hardware stays inside the nominal 2.90 m stacking height.
            m.box((s*5.97,1.43,0),(.094,2.68,.08),'slate',solid=False)
            for y in (.5,2.36):
                for z in (-.76,.76):
                    m.box((s*6.024,y,z),(.082,.128,.38),'brass',solid=False)
        for j in range(6):
            m.box((2.72+.37*j,1.94,1.38),(.18,.46,.04),'blue' if j%3 else 'slate',solid=False)
    m=city.model('n1_hangar','货运站与卷帘月台')
    m.box((0,5.7,0),(36,11.4,19),'blue')
    m.box((0,11.54,0),(36.9,.36,19.8),'ice')
    m.box((0,10.19,9.53),(36,.65,.25),'orange')
    for x in (-14,-7,0,7,14):
        m.box((x,4.25,9.64),(5.8,6.65,.36),'deep')
        m.box((x,5.1,9.84),(5.01,4.8,.18),'steel')
        m.box((x,8,9.96),(6.3,.43,1.5),'ice')
        for y in range(3,8):
            m.box((x,y,9.935),(4.9,.1,.07),'slate',solid=False)
        m.box((x,.75,10.9),(6.2,1.5,2.8),'concrete')
        for s in (-1,1):
            m.cyl((x+s*2.6,2.42,12),.18,1.95,'yellow')
            m.box((x+s*2.36,1.05,12.32),(.68,.66,.28),'deep',solid=False)
            m.cyl((x+s*2.6,3.22,12),.192,.14,'slate',n=10,solid=False)
        m.box((x,7.75,10.27),(4.67,.12,.29),'lamp_glow',solid=False)
        m.box((x,9.13,9.56),(3.52,1.25,.13),'slate',solid=False)
        bars=3+x//7
        for j in range(bars):
            m.box((x+(j-(bars-1)*.5)*.43,9.13,9.65),(.19,.79,.09),'yellow',solid=False)
    for x in range(-17,18):
        m.box((x,5.7,-9.54),(.18,11,.21),'slate',solid=False)
    for s in (-1,1):
        m.box((18*s,6,0),(.18,3,16),'glass')
        for z in range(-8,9,2):
            m.box((18.11*s,6,z),(.11,3.1,.16),'ice',solid=False)
        m.box((s*10,12.65,-4),(6,1.9,5),'slate')
        for x in (-1.4,1.4):
            m.cyl((s*10+x,13.67,-4),1.04,.16,'steel')
            m.cyl((s*10+x,13.775,-4),.85,.08,'deep',solid=False)
    m=city.model('n1_truck','码头接驳货车')
    m.box((0,1,0),(3,.7,8),'steel')
    m.box((0,2.59,-1.12),(3.1,2.6,5.9),'ice')
    m.box((0,2,3),(3,1.62,2.1),'orange')
    m.box((0,3.07,3),(2.94,1.1,2.05),'glass')
    m.box((0,3.68,3),(3.06,.19,2.18),'cream')
    m.box((0,1.5,4.09),(1.54,.38,.15),'deep')
    for s in (-1,1):
        m.box((s*1.18,1.67,4.07),(.48,.25,.15),'white',solid=False)
        m.beam((s*1.43,2.76,3.35),(s*1.84,3.11,3.58),.06,'steel',solid=False)
        m.box((s*1.84,3.16,3.58),(.17,.51,.32),'slate',solid=False)
        m.box((s*1.536,2.65,-1.18),(.082,.59,5.54),'aqua',solid=False)
        for z in (2.9,-1.4,-2.85):
            m.cyl((s*1.32,.66,z),.66,.54,'black',(0,0,90),n=12)
            m.cyl((s*1.61,.66,z),.32,.10,'steel',(0,0,90),n=12,solid=False)


def _ferry(city):
    m=city.model('n1_ferry','海湾客轮与环窗客舱')
    # Tapered steel hull with a rounded bow facing the entrance.
    def hull(y0,y1,k0,k1,shade):
        plan=[(-6.4,-20),(6.4,-20),(8,-18),(8,9),(7.2,13),(5.8,16),
              (3.7,18.8),(1,21),(-1,21),(-3.7,18.8),(-5.8,16),(-7.2,13),
              (-8,9),(-8,-18)]
        n=len(plan)
        v=[(x*k,y,z*k) for y,k in ((y0,k0),(y1,k1)) for x,z in plan]
        f=[tuple(range(n)),tuple(reversed(range(n,2*n)))]
        f.extend((i,i+n,n+(i+1)%n,(i+1)%n) for i in range(n))
        m.mesh(v,f,shade)
    hull(0,1.45,.69,.86,'deep')
    hull(1.45,5.25,.86,1,'blue')
    hull(5.25,5.72,1,1.01,'orange')
    hull(5.72,6.3,1.01,1.02,'cream')
    for s in (-1,1):
        # Side access aligned to the pier gallery; alternate egress on starboard.
        for a,b in ((-17,-1.65),(3.65,11)):
            z=(a+b)/2
            m.box((s*6.15,6.91,z),(.31,1.22,b-a),'cream')
            m.box((s*6.15,8.7,z),(.14,2.36,b-a),'glass')
            m.box((s*6.15,10.24,z),(.32,.72,b-a),'ice')
            for j in range(6):
                m.box((s*6.15,8.7,a+.16+(b-a-.32)*j/5),(.36,2.46,.20),'white')
        m.box((s*6.15,10.25,1),(.34,.7,5.3),'orange')
        m.box((s*4,8.45,-16.85),(4.14,4.3,.33),'ice')
        # Low deck guardrail broken at both boarding doors.
        for a,b in ((-17,-1.65),(3.65,10.5)):
            for j in range(7):
                m.cyl((s*7.81,6.89,a+(b-a)*j/6),.07,1.18,'steel',n=6)
            m.beam((s*7.81,7.48,a),(s*7.81,7.48,b),.08,'white')
            m.beam((s*7.81,6.91,a),(s*7.81,6.91,b),.04,'steel',solid=False)
        for j in range(6):
            # Porthole accents at the bridge deck.
            z=-13+j*3.9
            m.cyl((s*5.45,12.4,z),.76,.15,'steel',(0,0,90),n=16)
            m.cyl((s*5.54,12.4,z),.59,.07,'glass',(0,0,90),n=16)
        # Inward handles, pedestal seats, ceiling racks.
        for j in (-13,-10,-7,-4,5,8):
            m.box((s*4,6.65,j),(.55,.7,.79),'steel')
            m.box((s*4,7,j),(2.92,.19,.89),'slate')
            for x in (3.05,4,4.95):
                m.box((s*x,7.18,j),(.86,.20,.82),'blue')
                m.box((s*x,7.69,j-.39),(.86,1.18,.21),'blue',rot=(-9,0,0))
                m.box((s*x,8.1,j-.55),(.38,.10,.09),'aqua',solid=False)
        for j in (-11,-5,6):
            m.cyl((s*2.45,8.4,j),.07,4.2,'yellow')
        m.beam((s*2.45,10,-15),(s*2.45,10,9),.08,'yellow')
        for j in (-13,-10,-8,-6,-3,0,4,6,9):
            m.cyl((s*2.45,9.71,j),.04,.55,'slate',solid=False)
            _ring(m,(s*2.45,9.35,j),.11,.029,'cream')
        # Luggage racks and faded aisle lighting under the cabin ceiling.
        for z in (-12.8,-6.7,6.4):
            m.box((s*4.43,9.57,z),(1.46,.127,5.52),'timber',solid=False)
            for dz in (-2.12,2.12):
                for x in (3.84,5.05):
                    m.cyl((s*x,10,z+dz),.062,1.24,'steel',n=6,solid=False)
            m.box((s*4.45,9.71,z),(1.57,.2,5.54),'brass',solid=False)
            m.box((s*1.35,10.49,z),(.32,.17,4.83),'lamp_glow',solid=False)
        for z in (-11.74,5.13):
            m.box((s*4.52,10.14,z),(1.04,.68,1.16),'orange' if s<0 else 'blue',solid=False)
            for dz in (-.36,.36):
                m.box((s*4.52,10.18,z+dz),(1.07,.69,.088),'slate',solid=False)
    # Closed side panels surround an actual circular through-hole.
    for i in range(24):
        a,b=2*pi*i/24,2*pi*(i+1)/24
        def unit(u,r):
            return r*cos(u),8.45+r*sin(u)
        def rim(u):
            return unit(u,1.94/max(abs(cos(u)),abs(sin(u))))
        ring=[unit(a,1.49),rim(a),rim(b),unit(b,1.49)]
        v=[(x,y,z) for z in (-17.03,-16.67) for x,y in ring]
        m.mesh(v,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),
                  (2,3,7,6),(3,0,4,7)],'ice')
    for y in (6.41,10.49):
        m.box((0,y,-16.85),(4,.22,.36),'ice')
    _ring(m,(0,8.45,-16.65),1.57,.119,'steel',bands=True)
    for j in range(16):
        t=2*pi*j/16
        m.cyl((1.81*cos(t),8.45+1.81*sin(t),-16.64),.059,.092,'brass',(90,0,0),n=6,solid=False)
    m.box((3.98,8.45,-16.61),(2.27,2.85,.23),'steel',solid=False)
    m.box((3.98,8.42,-16.46),(2.01,2.59,.13),'deep',solid=False)
    for j in range(7):
        x=3.98+.61*sin(j*.84)
        m.cyl((x,7.52+.3*j,-16.36),.092,.079,'lamp_glow' if j==5 else 'aqua',(90,0,0),n=8,solid=False)
        if j:
            m.beam((3.98+.61*sin((j-1)*.84),7.22+.3*j,-16.4),(x,7.52+.3*j,-16.4),
                   .033,'ice',solid=False)
    _ring(m,(-3.18,8.5,-16.37),.82,.194,'orange',bands=True)
    m.box((-3.18,9.36,-16.57),(.22,.3,.4),'steel')
    m.box((0,7.03,11),(12.6,1.46,.3),'cream')
    m.box((0,9.17,11),(12.6,2.83,.16),'glass')
    for x in (-6,-3,0,3,6):
        m.box((x,8.8,11),(.22,3.6,.36),'white')
    m.box((0,10.78,-2.9),(14,.47,29.75),'cream')
    m.box((0,12.41,-3.4),(10.9,3.13,23.6),'ice')
    m.box((0,14.04,-3.4),(11.7,.36,24.5),'white')
    m.box((0,15.85,4.4),(10.1,3.4,7.6),'cream')
    m.box((0,16.23,4.5),(10.26,1.93,7.73),'glass')
    for x in (-5,-3,-1,1,3,5):
        m.box((x,16.23,8.4),(.2,2,.26),'cream')
    m.box((0,17.62,4.4),(11,.29,8.95),'white')
    for x in (-2.6,2.6):
        m.cyl((x,16,-8),1.32,3.8,'blue')
        m.cyl((x,17.81,-8),1.4,.65,'orange')
        m.cyl((x,18.28,-8),1.33,.38,'deep')
    m.cyl((0,20.32,4),.18,5.2,'steel')
    m.box((0,21.38,4),(4,.28,.42),'white')
    m.cyl((0,22.92,4),.27,.52,'red')
    # A real linked chain runs off the stern to a concrete deadman on the bed.
    m.cyl((.25,7.3,-19.3),.36,2.1,'steel')
    m.cyl((.25,8.36,-19.3),.55,.17,'orange')
    direction=(-.37,-.43,-1)
    length=sqrt(sum(v*v for v in direction))
    direction=tuple(v/length for v in direction)
    flat=(1.,0.,-.37)
    flat=tuple(v/sqrt(1+.37**2) for v in flat)
    a,b,c=direction
    d,e,f=flat
    across=(b*f-c*e,c*d-a*f,a*e-b*d)
    for i in range(17):
        pos=tuple(v+i*.99*direction[k] for k,v in enumerate((.25,8.21,-19.3)))
        _ring(m,pos,.42,.102,'steel' if i%2 else 'deep',direction,
              flat if i%2 else across,span=1.52)
    m.cyl((pos[0],pos[1]/2,pos[2]),1.48,pos[1],'slate',n=8)


def _terminal(city):
    m=city.model('n1_terminal','客运码头候船楼')
    m.box((0,5.65,0),(28,11.3,25),'glass')
    for h in (.45,5.5,11.3):
        m.box((0,h,0),(29.1,.64,26.2),'ice')
    for s in (-1,1):
        for j in range(-12,13,3):
            m.box((j,5.65,s*12.55),(.19,11.3,.22),'aqua',solid=False)
            m.box((s*14.05,5.65,j),(.22,11.3,.19),'aqua',solid=False)
        for j in (-9,0,9):
            m.beam((j,.15,s*14.24),(j-2.8,11.52,s*14.24),.41,'steel')
            m.beam((j,.15,s*14.24),(j+2.8,11.52,s*14.24),.41,'steel')
        m.box((s*2.1,2.28,12.8),(4,4.56,.29),'blue')
        m.box((s*2.1,2.49,12.98),(3.65,3.87,.17),'aqua')
        m.box((s*.52,2.25,13.13),(.15,1.26,.14),'steel')
        for i in range(6):
            x=s*(1.55+i*2.43)
            m.box((x,8.71,12.53),(2.11,4.87,.114),'glass_dark' if i%3 else 'aqua',solid=False)
            for j in range(3):
                m.box((x,9.45+j*.57,12.91),(2.28,.16,1.15),'timber',rot=(14,0,0),solid=False)
        m.box((s*7.1,5.52,13.45),(14,.39,1.92),'steel',solid=False)
        m.box((s*7.1,5.28,13.66),(13,.13,.33),'lamp_glow',solid=False)
    m.box((0,11.72,0),(33,.74,31),'cream')
    m.box((0,11.65,15.52),(15,.74,.16),'orange',solid=False)
    m.box((0,12.45,-2),(17,.77,13),'steel')
    for j in range(-3,4):
        m.box((j*2.33,12.93,-2),(2.23,.22,12.5),'glass',solid=False)
    for i in range(9):
        m.box((0,13.055,-7.81+1.47*i),(16.39,.11,.13),'slate',solid=False)
    m=city.model('n1_bridge','登船廊与开放式入口')
    m.box((0,.13,0),(17,.26,5.3),'slate')
    m.box((0,4.16,0),(17,.31,5.52),'ice')
    for s in (-1,1):
        # Four metre opening facing south, between the 5th float and ferry.
        intervals=[(-8.5,8.5)] if s<0 else [(-8.5,-4.5),(-.5,8.5)]
        for a,b in intervals:
            m.box(((a+b)/2,2.1,s*2.53),(b-a,3.87,.13),'glass')
            m.box(((a+b)/2,.64,s*2.59),(b-a,.4,.29),'orange')
            for i in range(round((b-a)/2)+1):
                x=a+.1+(b-a-.2)*i/round((b-a)/2)
                m.box((x,2.1,s*2.53),(.18,4,.32),'steel')
            m.box(((a+b)/2,1.44,s*2.47),(b-a,.125,.21),'brass',solid=False)
    for i in range(6):
        m.box((-7.06+i*2.8,3.96,0),(.24,.179,4.81),'steel',solid=False)
        m.box((-7.06+i*2.8,3.84,0),(.13,.116,3.97),'lamp_glow',solid=False)
    for s in (-1,1):
        m.box((0,.268,s*1.85),(16.96,.053,.17),'yellow',solid=False)


def _quay(city):
    m=city.model('n1_quay','双岸堆场与防撞泊位')
    for start,end,z0,z1 in [(-84,5,-84,84),(36,84,-84,28)]:
        x,z=(start+end)/2,(z0+z1)/2
        edge=5 if start<0 else 36
        sign=1 if edge==5 else -1
        m.box((x,3,z),(end-start,6,z1-z0),'slate')
        m.box((x,6.15,z),(end-start,.30,z1-z0),'concrete')
        for k in range(z0+4,z1-1,8):
            m.box((edge+sign*.2,3.5,k),(.7,4.65,2),'deep')
            m.box((edge+sign*.57,5.5,k),(.08,.47,2),'yellow',solid=False)
            if not (-21<k<-13 and edge==5):
                m.cyl((edge-sign,6.93,k),.44,1.27,'steel')
                m.cyl((edge-sign,7.57,k),.65,.2,'yellow')
        m.box((edge-sign*2.2,6.319,z),(.33,.04,z1-z0-.4),'yellow',solid=False)
        line=-45 if start<0 else 48
        m.box((line,6.316,z),(12,.04,z1-z0),'asphalt',solid=False)
        for k in range(z0+3,z1,8):
            m.box((line,6.35,k),(.18,.035,3.4),'white',solid=False)
        for side in (-1,1):
            m.box((line+side*5.8,6.345,z),(.2,.035,z1-z0),'white',solid=False)
        for lane in ((-29,-3) if start<0 else (44,70)):
            m.box((lane,6.39,45 if start<0 else -18),(.32,.18,67 if start<0 else 59),'steel')
    for x,z in [(-14,64),(-14,12),(61,14)]:
        for i in range(-3,4):
            m.box((x+i*1.1,6.333,z),(.4,.07,6),'yellow',rot=(0,32,0),solid=False)
    for k in range(5):
        m.box((-45,6.37,-42+k*1.05),(11,.04,.52),'white',solid=False)
    city.put('n1_quay',(0,0,0))


def build(city):
    _quay(city)
    _floats(city)
    _crane(city)
    _cargo(city)
    _ferry(city)
    _terminal(city)
    city.put('n1_terminal',(-22,6.3,-17))
    city.put('n1_bridge',(.5,6.3,-17))
    city.put('n1_ferry',(15,0,-18))
    city.put('n1_crane',(-16,6.3,43))
    city.put('n1_crane',(57,6.3,-23),(0,180,0))
    city.put('n1_hangar',(-65,6.3,43))
    city.put('n1_hangar',(64,6.3,-65))
    for x,z,angle in [(-54,62,5),(-75,63,-11),(64,-48,5),(47,-4,162),(-45,16,178)]:
        city.put('n1_truck',(x,6.3,z),(0,angle,0))
    # Staggered container rows leave a broad truck manoeuvring aisle.
    for x,z,count in [(-74,6,2),(-61,6,1),(-74,10,3),(-61,10,2),(-73,17,1),
                      (-21,25,2),(-21,29,1),(-18,69,1),(-18,73,2),(-7,56,1),
                      (-24,-51,2),(-10,-51,3),(-24,-55,1),(-9,-58,2),(-21,-71,1),
                      (62,4,2),(76,4,3),(76,8,2),(76,13,1),(61,8,1),(75,-39,2)]:
        for layer in range(count):
            key='n1_coral_box' if (x+layer)%4==0 else 'n1_box'
            city.put(key,(x,6.3+layer*2.9,z))
    for x,z,angle in [(28,12,17),(35,38,-17),(21,52,35),(17,63,28),(56,53,-19),
                      (54,58,13),(70,63,33)]:
        city.put('n1_box',(x,0,z),(0,angle,0))
    for key,x,z in [('flats',-67,-70),('office',-37,-72),('office',-67,-29),
                    ('shop',-69,-9),('shop',-64,-48)]:
        city.put(key,(x,6.3,z))
    for x,z in [(-36,-47),(-36,-43),(-77,-42),(-52,-17),(-51,-27),(-39,13),(-12,77),(79,-49)]:
        city.put('lamp',(x,6.3,z))
    for x,z,angle in [(-32,4,8),(-27,4,17),(-22,4,3),(-51,-51,25),(-55,-39,-9),(-45,69,6)]:
        city.put('car',(x,6.3,z),(0,angle,0))
    # Pass the floats at arm's reach, duck through the missing gallery pane,
    # traverse the aisle and look north through the open stern porthole.
    city.route=[(0,city.depth-4.8,34),(0,42,25),(0,36,14),(0,29,5),
                (-1,21,-3),(-2,8.45,-12),(-2,8.45,-17),(15,8.45,-17),(15,8.45,-31)]
    city.pois=[('双轨岸桥',(-16,42.5,43)),('编号浮箱',(-7,43.7,22)),
               ('候船厅',(-22,19.35,-17)),('登船廊',(.5,10.6,-17)),
               ('船尾环窗',(15,8.45,-34.65)),('物流月台',(64,14.3,-55))]
    city.views=[((24,26,67),(-11,19,19)),((22,11,19),(5,12,-14)),
                ((15.4,8.6,-28),(14.4,8.43,-35)),((34,23,-39),(62,14,-59))]
