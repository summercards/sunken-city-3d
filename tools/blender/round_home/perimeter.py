"""Shared datum in the playable Models frame. Angle zero faces the sea (+Z)."""
from math import cos, sin, tau, pi, radians
from geo import chain, cube
X, Z = -1.075, -1.145
R, RAIL = 21.30, 21.04
STEP = tau / 96
GAPS = [(-41.72476162, -33.27523838), (32.25207848, 35.24792152)]

def arc(a, r, h):
    return X + r*sin(a), h, Z + r*cos(a)

def strip(p, a, b, inside, outside, y0, y1, slot):
    p.poly([arc(t,r,h) for h in (y0,y1)
            for t,r in [(a,inside),(a,outside),(b,outside),(b,inside)]],cube,slot)

def clipped(tile):
    # Sutherland-Hodgman clip against the very same chords as the fascia.
    for i in range(96):
        if not tile: break
        a=(i+.5)*STEP
        def distance(q):
            return (q[0]-X)*sin(a)+(q[1]-Z)*cos(a)-R*cos(STEP/2)
        out=[]
        for j,q in enumerate(tile):
            p=tile[j-1]
            d,e=distance(p),distance(q)
            if (d>0)!=(e>0):
                out.append(tuple(k+(l-k)*d/(d-e) for k,l in zip(p,q)))
            if e<=0: out.append(q)
        tile=out
    return tile

def pavement(p):
    area=0
    for i in range(-4,20):
        for j in range(-8,14):
            if 0<=i<16 and 0<=j<6: continue
            x,z=(i-8)*2.15,(j-3)*2.29
            ring=clipped([(x,z),(x+2.15,z),(x+2.15,z+2.29),(x,z+2.29)])
            n=len(ring)
            if n<3:continue
            area+=sum(ring[k-1][0]*q[1]-ring[k-1][1]*q[0] for k,q in enumerate(ring))*.5
            cx,cz=[sum(v)/n for v in zip(*ring)]
            # Slight bevel at the tile joints. Keep the outermost rim continuous.
            verts=[(x,10,z) for x,z in ring]+[(x,10.183,z) for x,z in ring]
            verts.extend((x+.008*(cx-x),10.2,z+.008*(cz-z)) for x,z in ring)
            faces=[tuple(reversed(range(n))),tuple(range(2*n,3*n))]+chain(n)
            faces.extend(tuple(j+n for j in f) for f in chain(n))
            p.poly(verts,faces,2 if (i+3*j)%11 else 0)
    assert abs(area+34.4*13.74-48*R**2*sin(STEP))<1e-6,area
    # Three mitred slopes around the raised western repair terrace.
    inner=[(-6.45,-6.87),(-17.2,-6.87),(-17.2,6.87),(-6.45,6.87)]
    outer=[(-5.55,-7.77),(-18.1,-7.77),(-18.1,7.77),(-5.55,7.77)]
    for i in range(3):
        top=[(x,h,z) for (x,z),h in [(inner[i],10.56),(inner[i+1],10.56),
                                       (outer[i+1],10.20),(outer[i],10.20)]]
        p.poly([(x,10.06,z) for x,h,z in top]+top,cube,1)
    for i in (0,3):
        x,z=inner[i]
        u,v=outer[i]
        p.poly([(x,10.56,z),(u,10.2,z),(u,10.2,v),(x,10.06,z),(u,10.06,z),(u,10.06,v)]
               ,chain(3)+[(0,1,2),(3,4,5)],1)

def balustrade(p):
    for lo,hi in [(GAPS[0][1],GAPS[1][0]),(GAPS[1][1],360+GAPS[0][0])]:
        a,b=radians(lo),radians(hi)
        run=[a]+[j*STEP for j in range(-10,86) if a+.009<j*STEP<b-.009]+[b]
        for a,b in zip(run,run[1:]):
            for y in (10.54,11.14):
                p.rod(arc(a,RAIL,y),arc(b,RAIL,y),.05,6 if y<11 else 5)
        for a in run:
            p.rod(arc(a,RAIL,10.2),arc(a,RAIL,11.2),.059,6)
            p.rod(arc(a,RAIL,10.2),arc(a,RAIL,10.34),.093,7)

def access(x,y,z,left):
    yaw=radians(-19.5 if left else 33.75)
    a=radians(-37.5) if left else yaw
    u,_,v=arc(a,22.85 if left else R,0)
    x-= -14.95 if left else 15.04
    z-=6.87
    return (u+cos(yaw)*x+sin(yaw)*z,y,v-sin(yaw)*x+cos(yaw)*z)
