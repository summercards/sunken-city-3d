from math import tau,pi,cos,sin,sqrt
from geo import exterior,part,cube
from random import Random
from perimeter import R,STEP,arc,strip,balustrade,pavement,access

def body():
    from envelope import facade,footings
    facade()
    footings()
    pavement(exterior('RearPaving',support='Apron'))
    balustrade(exterior('Guard',support='RearPaving'))

def gray():
    p=part('Pavement',0,group=1,support='Apron')
    p.box((0,10.1,0),(34.4,.2,13.74),2)
    for x,y,z,r,h in [(7,10.2,-12.5,3.5,4.9),(-10,10.2,-12,.58,7),(-6,10.2,-13,1.95,7),(-1,10.2,-16,2.25,3.2),(-1.075,10.2,-1.145,1.05,8.5)]:
        p.rod((x,y,z),(x,y+h,z),r,1,n=20)
    p.box(access(17.54,7,9.53,False),(5,.2,2.5),5,pi*33.75/180)
    p.box(access(12.6,8.7,8.13,False),(5.6,.2,2.84),5,pi*33.75/180)
    p.box(access(-6.9,7,9.1,True),(19.2,.2,4.4),5,-pi*19.5/180)
def amenities():
    def new(name,s=0,end=8,group=3):return exterior(name,s,end,group,'RearPaving')
    def axis(p,x,z,y,h,r,c,r2=None):p.rod((x,y,z),(x,y+h,z),r,c,r2,n=24)
    dome=new('Dome')
    glass=new('DomeGlass',1)
    axis(dome,7,-12.5,10.2,.44,3.55,1)
    axis(dome,7,-12.5,10.64,.14,3.58,5)
    levels=[(3.47,10.78),(3.47,11.93),(3.46,12.9),(3.17,13.94),(2.34,14.92),(1.2,15.48),(.38,15.62)]
    for i in range(16):
        def loc(j,k,t=0):
            r,h=levels[k];a=tau*j/16
            return (7+(r-t)*cos(a),h,-12.5-(r-t)*sin(a))
        for k in range(6):
            dome.rod(loc(i,k),loc(i,k+1),.077,5)
            dome.rod(loc(i,k),loc(i+1,k),.052,6)
            glass.poly([loc(j,l,t) for t in (.012,.068) for j,l in [(i,k),(i+1,k),(i+1,k+1),(i,k+1)]],cube,14 if (i+k)%5 else 3)
    axis(dome,7,-12.5,15.58,.22,.52,7,.24)
    new('WinterLights',6).ball((7,15.95,-12.5),(.24,.23,.24),13)
    # An octagonal vent cap closes the crown. Seat ribs on the lower ring.
    axis(dome,7,-12.5,15.55,.084,.43,6)
    for i in range(16):
        dome.rod(loc(i,0),loc(i,0,.12),.11,6,n=8)
    p=new('RainTank')
    for i in range(6):
        a=i*tau/6;b=(i+1)*tau/6
        low=(-6+1.75*cos(a),10.2,-13+1.75*sin(a))
        p.rod(low,(-6+1.43*cos(a),13.74,-13+1.43*sin(a)),.14,4)
        axis(p,low[0],low[2],10.2,.165,.238,1)
        p.rod(low,(-6+1.43*cos(b),13.55,-13+1.43*sin(b)),.09,7)
    axis(p,-6,-13,13.57,.34,2.04,4)
    tank=new('Cistern',1)
    axis(tank,-6,-13,13.91,2.69,1.8,1)
    for y in [13.96,14.48,16,16.55]:axis(tank,-6,-13,y,.108,1.85,7)
    axis(tank,-6,-13,16.66,.59,1.94,7,.26)
    for x in [-6.3,-5.7]:tank.rod((x,10.2,-11.08),(x,16.76,-11.08),.047,6)
    for i in range(18):tank.rod((-6.3,10.47+i*.35,-11.08),(-5.7,10.47+i*.35,-11.08),.04,6)
    # Fix the access ladder to both the base and top hoop.
    for x in (-6.3,-5.7):
        axis(tank,x,-11.08,10.2,.102,.1,7)
        for y in (13.8,14.52,16.56):
            tank.rod((x,y,-11.06),(x,y,-11.43),.047,6)
    p=new('Wind')
    axis(p,-10,-12,10.2,.6,.59,1)
    axis(p,-10,-12,10.8,6.92,.31,0,.165)
    for i in range(6):
        a=tau*i/6
        axis(p,-10+.434*cos(a),-12+.434*sin(a),10.795,.082,.063,6)
    axis(p,-10,-12,17.32,.39,.234,6)
    blade=new('Rotor',1)
    blade.rod((-10,17.72,-12.8),(-10,17.72,-10.74),.36,15,.28,16)
    blade.ball((-10,17.72,-10.72),(.31,.31,.38),12)
    for i in range(3):
        a=i*tau/3+.52
        def q(t,w,d):return (-10+t*cos(a)-w*sin(a),17.72+t*sin(a)+w*cos(a),-10.94+d)
        blade.poly([q(t,w,d) for d in [-.066,.066] for t,w in [(.22,-.085),(.87,-.25),(3.25,.11),(3.21,.27),(.83,.21),(.22,.08)]],
            [tuple(range(6)),tuple(range(6,12))]+[(j,(j+1)%6,(j+1)%6+6,j+6) for j in range(6)],15)
    p=new('Pavilion')
    for j in range(12):
        a=tau*j/12
        p.box((-1+2.12*cos(a),11.82,-16-2.12*sin(a)),(1.13,2.7,.14),5 if j==9 else 3,a-pi/2)
        angle=a+pi/12
        axis(p,-1+2.19*cos(angle),-16-2.19*sin(angle),10.46,2.73,.09,6)
        for y in (10.58,12.85):
            p.box((-1+2.196*cos(a),y,-16-2.196*sin(a)),(1.12,.088,.075),0,a-pi/2)
    p.box((-.74,11.57,-13.773),(.08,.36,.12),6)
    for y in (10.77,12.46):
        p.box((-1.44,y,-13.78),(.13,.18,.089),7)
    axis(p,-1,-16,10.2,.28,2.26,0)
    axis(p,-1,-16,13.16,.29,2.5,0)
    solar=new('Solar',2)
    for z in (-16.93,-15.07):
        solar.box((-1,13.483,z),(3.29,.098,.105),6)
    for i in range(4):
        solar.box((-2.25+i*.83,13.53,-16),(.77,.14,2.17),6)
        for j in range(4):
            solar.box((-2.25+i*.83,13.614,-16.78+j*.52),(.72,.04,.49),3)
    p=new('RingPath')
    for i in range(192):
        a=i*tau/192
        strip(p,a,a+tau/192-.00085,19.95,20.89,10.201,10.239,5 if i%4 else 4)
    for angle, start in ((33.75,10.75),(-37.5,11.95)):
        a=angle*pi/180
        n=round((19.93-start)/.49)
        for i in range(n):
            pitch=(19.93-start)/n
            p.box(arc(a,start+(i+.5)*pitch,10.20),(2.04,.068,pitch-.018),5 if i%4 else 4,a)
    rng=Random(716)
    for stage in range(3,8):
        p=new('Ivy%d'%stage,stage)
        for j in range(20):
            a=(j*5+stage-3)*tau/100
            if min(abs(a-.589),abs(a-tau+.655))<.14:continue
            x,y,z=arc(a,21.12,10.28)
            p.ball((x,y,z),(.93,.31,.88),8,9,5)
            for k in range(5):
                xx=x+rng.uniform(-.65,.65);zz=z+rng.uniform(-.69,.69)
                height=rng.uniform(.21,.58)
                p.ball((xx,10.41,zz),(.37,height,.31),[9,8,10][k%3],7,4)
                if stage>3:
                    p.ball((xx,10.39+height,zz),(.16,.16,.16),[12,15,13][k%3],6,4)
            h=rng.randint(2,12)+stage//2
            a+=rng.uniform(-.028,.028)
            for d in (-.017,.018):
                for n in range(rng.randint(2,h+1)):
                    p.ball(arc(a+d+.005*sin(n*.75),R+.07,10.24-n*.19),(.24,.21,.25),[8,9,10][n%3],6,4)
            for i in range(h):
                p.ball(arc(a+.009*sin(i*.7+j),R+.09,10.21-i*.19),(.31-i*.015,.24,.28),[8,10,9][j%3],6,4)
    p=new('SaltGarden',3)
    for start,end in [(-.49,.43),(.77,1.04),(-1.1,-.85),(1.95,2.16),(3.71,4.14)]:
        for j in range(round((end-start)/.039)):
            a=start+j*.039
            x,y,z=arc(a,18.55+.29*sin(j*.4),10.21)
            p.ball((x,y,z),(.73,.22,.75),8,8,4)
            for k in range(3):
                p.ball((x-.15+k*.21,10.42,z+.16*k),(.14,.18,.14),[13,15,12][k],6,4)
    p=new('Meadow',4)
    # Drift-shaped planting islands flanking the two access paths.
    for x,z,rx,rz in [(-14,-11,2,1.65),(-8,-16,2.1,1.45),(2,-11,2.3,1.65),
                      (12,-10,2,2),(6,-17.4,1.75,1.1),(-3,-10,1.6,1.45),
                      (-4.1,12.8,3,2.4),(2.4,13,2,2.6),(10.1,10.22,2.05,1.6),
                      (13,8.6,1.8,1.34),(-12,11,2,1.47),(-14.5,8.95,1.4,1.05)]:
        p.ball((x,10.17,z),(rx,.19,rz),8,16,6)
        for _ in range(36):
            a=rng.random()*tau;r=sqrt(rng.random())*.94
            xx=x+cos(a)*rx*r;zz=z+sin(a)*rz*r
            h=rng.uniform(.12,.38)
            p.ball((xx,10.27,zz),(.46,h,.4),rng.choice([8,9,10]),6,4)
            if rng.random()<.56:p.ball((xx,10.27+h,zz),(.124,.145,.12),rng.choice([12,13,15]),6,4)
    # Shore grasses fill in between the flowers. Keep the two radial walks bare.
    for j in range(158):
        a=(j-79)*.022
        if min(abs(a-.589),abs(a+.655))<.175:continue
        r=17.2+.65*cos(a*13)
        x,y,z=arc(a,r,10.17)
        if z<8:continue
        p.ball((x,y,z),(.88,.15+rng.random()*.08,1.22),8 if j%5 else 9,7,4)
        for _ in range(5):
            xx=x+rng.uniform(-.74,.74)
            zz=z+rng.uniform(-1,1)
            for k in (-1,0,1):
                p.rod((xx,10.25,zz),(xx+k*.18,10.43+rng.random()*.29,zz+.12),.068,9 if k else 10,.003,4)
            if rng.random()<.4:
                p.ball((xx,10.55,zz),(.106,.12,.106),rng.choice([13,12,15]),6,3)
    p=new('Storm',0,1)
    # Tapered surface faults branching away from local impact points.
    # Keep the undamaged stretches and both plank approaches clear.
    for a,r in [(-1.23,18.3),(-.30,16.4),(.04,18.15),(.99,17.95),
                (1.94,18.35),(2.68,18.61),(3.93,18.55)]:
        x,_,z=arc(a,r,10.207)
        for k in range(rng.randint(3,5)):
            q=(x,10.208,z)
            heading=a+tau*k/4+rng.uniform(-.27,.27)
            for j in range(rng.randint(2,4)):
                heading+=rng.uniform(-.82,.82)
                run=rng.uniform(.28,.63)
                end=(q[0]+sin(heading)*run,10.209,q[2]+cos(heading)*run)
                p.rod(q,end,.034-j*.006,1,.028-j*.006,5)
                if j==1:
                    p.rod(end,(end[0]+.42*sin(heading+.93),10.208,end[2]+.42*cos(heading+.93)),.022,6,.005,4)
                q=end
        for _ in range(10):
            size=rng.uniform(.039,.26)
            p.ball((x+rng.uniform(-.76,.76),10.196,z+rng.uniform(-.64,.64)),
                   (size*1.34,size*.78,size),1,5,3)
        for _ in range(rng.randint(1,3)):
            p.box((x+rng.uniform(-.8,.8),10.263,z+rng.uniform(-.73,.73)),
                  (rng.uniform(.5,1.69),.131,.20),rng.choice([1,4,7]),rng.random()*pi)
    # An empty rain barrel under the stand, clear of its diagonal legs.
    p.rod((-6.52,10.63,-13.2),(-5.48,10.63,-12.8),.435,7,n=16)
