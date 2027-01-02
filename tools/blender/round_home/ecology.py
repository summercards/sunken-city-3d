"""Round home. Model-local metres (Y up), matching the in-game GroveView."""
from math import sin, cos, tau
from random import Random
from mathutils import Vector as V

ROOT = V((-1.075, 10.131, -1.145))
UP = V((0, 1, 0))
X = V((1, 0, 0))
Z = V((0, 0, 1))


def radial(theta):
    return X*cos(theta)+Z*sin(theta)


def tube(p, points, radii, slot, n=8):
    """Transport the ring basis along curved branches without twisted joins."""
    coords, faces = [], []
    cross = X
    for j, pos in enumerate(points):
        tangent = (points[min(j+1,len(points)-1)]-points[max(j-1,0)]).normalized()
        if abs(tangent.dot(cross))>.98:
            cross = Z if abs(tangent.z)<.85 else UP
        cross = (cross-tangent*cross.dot(tangent)).normalized()
        side = tangent.cross(cross)
        for k in range(n):
            angle = k*tau/n
            coords.append(pos+(cross*cos(angle)+side*sin(angle))*radii[j])
            if j:
                a,b = j*n+k,j*n+(k+1)%n
                faces.append((a-n,b-n,b,a))
    faces.extend([tuple(reversed(range(n))),tuple(range(len(coords)-n,len(coords)))])
    p.poly(coords,faces,slot,smooth=True)


def leaf(p, base, axis, width, slot):
    side = axis.cross(UP).normalized()*width
    fold = side.cross(axis).normalized()*width*.43
    mid = base+axis*.45
    p.poly([base,mid-side,mid+fold,mid+side,base+axis],
           [(0,2,1),(2,4,1),(2,3,4),(3,2,0)],slot,smooth=True)


def cluster(p, at, r, level, rng):
    # Broad layered sprays with a deep underside, lopsided crest and folded tips.
    palette = (10, 8, 9)
    p.ball(at,(r,.69*r,.95*r),palette[level],n=9,m=5)
    for i in range(5):
        arm = radial(i*2.4)*(.68*r)
        point = at+arm+UP*r*rng.uniform(-.22,.45)
        scale = rng.uniform(.43,.61)*r
        shade = palette[min(2,level+(i%2))]
        p.ball(point,(scale,.84*scale,scale),shade,n=7,m=4)
        for k in range(5):
            d = radial(k*2.4)
            leaf(p,point+d*scale*.68,d*scale*.76+UP*scale*rng.uniform(-.26,.81),
                 scale*.27, palette[rng.choice((level,min(2,level+1)))])
    p.ball(at+UP*.48*r,(r*.78,r*.54,r*.69),palette[min(2,level+1)],n=7,m=4)


def collar(p, r):
    # All lateral runs are below paving. At grade every root stays within the
    # 2.166 x 2.316 opening, including its bark. No roots reach the slab below.
    for i in range(9):
        a = i*tau/9+.16
        side = 1 if i%2 else -1
        d = radial(a)
        edge = min(1.08/max(abs(d.x),.01),1.15/max(abs(d.z),.01))
        joint = ROOT + d*min(r*1.57,edge-r*.208)
        fork = joint + radial(a+side*.21)*.49*r-UP*max(.28,r*.39)
        end = fork + (radial(a-side*.19)*1.17-UP*.30)*r
        tube(p,[ROOT+(radial(a-.18*side)*.67+UP*1.94)*r,
                ROOT+(radial(a+.06*side)*.83+UP*.82)*r,ROOT.lerp(joint,.94)+UP*.36*r,
                joint,joint-UP*max(.21,r*.24),fork,end],
             [r*.27,r*.29,r*.198,r*.126,r*.135,r*.088,.009],11,8)
        for sign in (-1,1):
            out = radial(a+sign*.88)
            tube(p,[fork,fork+(out*.4-UP*.15)*r,fork+(out*.85-UP*.38)*r],
                 [r*.07,r*.046,.005],11,5)


def roost(p, birds, spine, site, scale, body, wing, chicks):
    """One bifurcated support, woven twig cup, occupants in a separate part."""
    knee = spine.lerp(site,.54)-UP*.29
    tube(p,[spine,knee,site-UP*.065,site+X*.61*scale+UP*.25*scale],
         [.29*scale,.2*scale,.105*scale,.029],11)
    for sign in (-1,1):
        tube(p,[knee,site+(Z*.19*sign-UP*.06)*scale,site+(Z*.35*sign+UP*.18)*scale],
             [.12*scale,.081*scale,.014],11,5)
    p.ball(site,(.48*scale,.125*scale,.44*scale),5,n=9,m=4)
    for i in range(18):
        a = tau*i/18
        t = site + radial(a)*.435*scale+UP*scale*(.09+.041*cos(i*3.7))
        d = radial(a+1.58)*scale*.233
        p.rod(t-d,t+d+UP*.07*scale,.046*scale,(5,4,11)[i%3],n=5)
    for side in (-1,1):
        c = site+V((side*.245,.29,-.06))*scale
        head = c+V((-side*.103,.2,.097))*scale
        birds.ball(c,(scale*.153,scale*.215,.194*scale),body)
        birds.ball(head,(scale*.138,)*3,body)
        birds.ball(c+X*side*scale*.096,(scale*.091,scale*.149,scale*.163),wing)
        birds.rod(head+Z*scale*.09,head+V((-side*.072,-.02,.26))*scale,.052*scale,13,r2=.009,n=6)
        for k in (-1,1):
            birds.ball(head+(X*k*.076+Z*.112)*scale,(scale*.02,)*3,6,n=6,m=3)
        if chicks:
            child = site+V((side*.091,.224,.195))*scale
            birds.ball(child,(scale*.092,)*3,0)
            birds.rod(child+Z*.058*scale,child+(UP*.072+Z*.168)*scale,.036*scale,13,r2=.001,n=5)


def tree(api, frame):
    p = api.part('EcoTree%d'%frame,frame,frame+1)
    if frame==2:
        tip = ROOT+V((.07,.37,-.04))
        tube(p,[ROOT-UP*.08, ROOT+V((-.03,.19,0)),tip],[.022,.015,.009],10)
        leaf(p,tip,V((.26,.15,-.07)),.105,9)
        leaf(p,tip,V((-.24,.21,.11)),.115,8)
        return
    stage = frame-2
    rng = Random(48301)
    h = (0,1.9,4.4,7.6,10.3,13.2)[stage]
    w = (0,.72,2.65,4.9,7.7,10.2)[stage]
    r = (0,.112,.34,.63,.83,1.04)[stage]
    spine = [ROOT+V(v)*h for v in ((0,0,0),(.015,.15,.006),(-.021,.32,.012),
                                   (.02,.49,-.015),(.047,.71,.002),(-.015,.94,.003))]
    tube(p,[ROOT-UP*r*.48]+spine,[r*q for q in (.69,.86,.87,.76,.59,.4,.046)],11,14)
    collar(p,r)
    if stage>=3:
        occupants = api.part('EcoBirds%d'%frame,frame,frame+1,support='EcoTree%d'%frame)
        roost(p,occupants,spine[1],ROOT+V((1.55,2.85,1.12))*(1+.22*(stage-3)),1.18,15,2,stage>=4)
        if stage>=4:
            roost(p,occupants,spine[2],ROOT+V((-4.1,5.76,3.25))*(1 if stage==5 else .82),
                  .85,3,15,False)
        if stage==5:
            roost(p,occupants,spine[1],ROOT+V((-2.72,3.13,1.19)),.72,13,5,False)
        for i in range(36):
            d = radial(i*.28)
            pos = ROOT.lerp(spine[2],.1+.9*i/36)+d*r*(.85-i*.003)
            leaf(p,pos,(d+UP*sin(i*.82))*.28,.11,9 if i%4==0 else 8)
    for i in range(3+3*stage):
        a = i*2.4+.27
        tier = i%3
        d = radial(a)
        if tier==0 and d.dot(V((.73,0,.68)))>.82:
            d = radial(-.18 if i==0 else 1.63)
        base = spine[2+tier]
        spread = (1-tier*.2)*rng.uniform(.74,.97)
        tip = ROOT + d*w*spread+UP*h*(.60+tier*.136+rng.uniform(-.055,.045))
        cross = d.cross(UP)
        knee = base.lerp(tip,.42)+cross*w*.105-UP*h*.024
        fork = knee.lerp(tip,.57)+UP*h*.027
        tube(p,[base,knee,fork,tip],[r*.52,r*.34,r*.186,r*.048],11,8)
        radius = w*rng.uniform(.187,.246)
        cluster(p,tip,radius,tier//2,rng)
        for sign in (-1,1):
            side = fork+(cross*sign+UP*.62)*radius
            tube(p,[knee,fork,side],[r*.168,r*.126,.013],11,6)
            cluster(p,side,radius*.78,1,rng)
        if stage>=4 and tier==0:
            point = tip-UP*.33*radius
            for j in range(14):
                next_point = point+V((sin(j*.8)*.059,-.179,cos(j*.8)*.053))
                p.rod(point,next_point,.017,10,n=5)
                leaf(p,point,radial(j*2.4)*.31-UP*.14,.126,9 if j%2 else 8)
                if stage==5 and j%3==1:
                    p.ball(point+Z*.1,(.09,.134,.095),12,n=6,m=4)
                point = next_point
        if stage==5 and tier==0:
            lamp = fork-UP*(1.88+.48*sin(i*2.76))
            p.rod(fork,lamp,.02,4,n=5)
            p.ball(lamp,(.23,.34,.23),13)
            for q in (-1,1):
                p.rod(lamp+UP*.3*q,lamp+UP*.385*q,.123,4,n=8)
    cluster(p,spine[-1],w*.27,1,rng)


def cats(api):
    p = api.part('EcoShelter',3,support='CatDeck')
    at = V((-9.1,8.62,8.12))
    for x in (-1.27,1.27):
        for z in (-.52,.52):
            foot = at+X*x+Z*z
            p.rod(foot,foot+UP*1.14,.057,5)
    for i in range(11):
        a = at+V((-1.25+i*.25,1.19,-.57))
        slot = 14 if i%2==0 else 0
        tube(p,[a,a+V((0,.04,.55)),a+V((0,-.08,1.18))],[.157,.157,.157],slot)
    for side in (-1,1):
        bed = at+X*side*.56
        p.ball(bed+UP*.104,(.54,.147,.438),5)
        p.ball(bed+UP*.19,(.5,.115,.402),14)
        cat = api.part('EcoCat'+('Tabby' if side<0 else 'Cream'),4,support='EcoShelter')
        fur = 7 if side<0 else 0
        h = bed+V((side*.135,.576,.119))
        cat.ball(bed+UP*.404,(.31,.167,.226),fur)
        cat.ball(h,(.194,.167,.166),fur)
        for q in (-1,1):
            cat.rod(h+X*q*.105+UP*.097,h+X*q*.143+UP*.247,.086,fur,r2=.008,n=5)
            cat.ball(h+X*q*.082+Z*.145,(.026,.025,.025),6,n=6,m=4)
            cat.ball(h+V((q*.036,-.054,.15)),(.047,.04,.038),15)
        cat.ball(h+V((0,-.033,.184)),(.022,.015,.014),12,n=6,m=3)
        tube(cat,[bed+V((-side*.23,.42,0)),bed+V((-side*.332,.39,.104)),
                  bed+V((-side*.17,.36,.247)),bed+V((side*.094,.363,.26))],
             [.058,.056,.052,.041],fur)


def seals(api):
    for i, x in enumerate((-.52,.82)):
        p = api.part('EcoSeal'+('Pup' if i else 'Adult'),5+i,support='SeaDeck')
        s = .65 if i else 1.0
        side = -1 if i else 1
        fur = 15 if i else 2
        b = V((x,7.08+.229*s,9.1))
        head = b+V((side*.447,.29,.023))*s
        p.ball(b,(s*.613,s*.24,s*.268),fur,n=12,m=6)
        p.ball(head,(s*.258,s*.259,s*.252),fur,n=10,m=6)
        for q in (-1,1):
            p.ball(head+V((q*.127,.044,.212))*s,(s*.034,)*3,6,n=6,m=4)
            p.ball(head+V((q*.067,-.052,.221))*s,(s*.089,s*.073,s*.064),0)
            p.ball(b+V((side*.189,-.134,q*.25))*s,(s*.174,s*.056,s*.164),fur)
            p.ball(b+V((-side*.62,-.111,q*.092))*s,(s*.21,s*.064,s*.098),fur)
        p.ball(head+V((0,-.005,.278))*s,(s*.043,s*.035,s*.033),6)


def build(api):
    for frame in range(2,8):
        tree(api,frame)
    cats(api)
    seals(api)
