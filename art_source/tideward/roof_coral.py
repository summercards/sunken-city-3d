"""Encrusting reef colonies, in building-local metres, Y up, Z toward the street.

The colour changes follow growth rings and branch tips. Each polyp group is
inserted into the house mesh and shares its atlas and material.
"""
from math import cos, sin, tau, sqrt
from random import Random


def _unit(v):
    k = 1 / sqrt(sum(t*t for t in v))
    return tuple(k*t for t in v)


def _cross(a, b):
    x,y,z = a
    u,v,w = b
    return y*w-z*v, z*u-x*w, x*v-y*u


def _loft(rows, pigments, crown):
    """Close each end and triangulate corrugated sides before Blender UV projection."""
    verts = [point for ring in rows for point in ring]
    n = len(rows[0])
    faces = [tuple(reversed(range(n)))]
    tiles = [pigments[0]]
    for j, tile in enumerate(pigments):
        for i in range(n):
            a,b = j*n+i, j*n+(i+1)%n
            faces.extend(((a,b,b+n),(a,b+n,a+n)))
            tiles.extend((tile,tile))
    end = len(verts)
    verts.append(crown)
    for i in range(n):
        faces.append((end-n+i, end-n+(i+1)%n, end))
        tiles.append(pigments[-1])
    return verts, faces, tiles


def _branch(start, bend, end, radius, main=57, n=5):
    # Transport a ring along the bend. The last ring rolls over the apex.
    v = _unit(tuple(a-b for a,b in zip(end,bend)))
    last = tuple(a+.44*radius*b for a,b in zip(end,v))
    crown = tuple(a+.62*radius*b for a,b in zip(end,v))
    path = (start,bend,end,last)
    rings = []
    normal = (0,0,1)
    for i,(pt,k) in enumerate(zip(path,(1,.817,.631,.417))):
        axis = _unit(tuple(b-a for a,b in zip(path[max(i-1,0)],path[min(i+1,3)])))
        tangent = _unit(_cross(axis, normal))
        normal = _cross(tangent,axis)
        ring = []
        for j in range(n):
            a = tau*j/n
            ring.append(tuple(p+radius*k*(u*cos(a)-w*sin(a))
                              for p,u,w in zip(pt,tangent,normal)))
        rings.append(ring)
    return _loft(rings,(main,main,58),crown)


def _table(x,y,z,w,phase,base,main=57):
    # Each shelf grows out of a narrow foot and curls up into a bright lip.
    rings = []
    for radius,height in ((.155,base),(.865,y-.102*w),(1,y),(.894,y+.037*w),(.51,y-.071*w)):
        row = []
        for j in range(16):
            a = tau*j/16
            lobes = .119*sin(4*a+phase) + .061*cos(7*a-phase) + .042*sin(3*a)
            r = radius*w*(1+lobes)
            rise = radius*w*(.092*sin(3*a+phase)+.044*cos(6*a)-.078*sin(a))
            row.append((x+r*cos(a),height+rise,z-.68*r*sin(a)))
        rings.append(row)
    return _loft(rings,(main,main,58,main),(x,y-.038*w,z))


def _staghorn(r):
    bend = r.uniform(-.054,.054)
    yield _branch((0,0,0),(bend,.46,.01),(-.028,.95,.033),.106,57,7)
    phase = r.uniform(-.26,.26)
    for j in range(5):
        a = phase+2.4*j
        dx,dz = cos(a),sin(a)*.74
        h = .142+j*.112
        joint = (.252*dx,h+.098,.252*dz)
        elbow = (.372*dx,h+.215,.372*dz)
        top = (.418*dx,h+r.uniform(.285,.352),.418*dz)
        yield _branch((bend*.58,h,0),joint,elbow,.076,57)
        for sign in (-1,1):
            side = a+sign*.833
            u,v = cos(side),.69*sin(side)
            start = joint if sign<0 else elbow
            mid = (start[0]+.156*u,start[1]+.053,start[2]+.156*v)
            end = (mid[0]+.045*u, top[1] if sign>0 else top[1]-.072, mid[2]+.045*v)
            yield _branch(start,mid,end,.053,59 if j%2 else 57)


def _fan(r):
    # Alternate the forks so gaps remain open between neighbouring rays.
    for j in range(-3,4):
        angle = .374*j+r.uniform(-.096,.096)
        x = .773*sin(angle)
        h = .246+.694*cos(angle)+r.uniform(-.055,.055)
        z = .107*sin(3*angle+.7)
        knee = (x*.56,.121+h*.316,z*.44)
        tip = (x,h,z)
        yield _branch((0,0,0),knee,tip,.076 if j==0 else .054,59)
        side = (-1 if j<0 else 1)
        for k in range(2 if j%2 else 1):
            p = .27+.418*k
            t = tuple(a*(1-p)+b*p for a,b in zip(knee,tip))
            s = side if k==0 else -side
            mid = (t[0]+.089*s,t[1]+.106,t[2]+.037*s)
            end = (mid[0]+.013*s,mid[1]+r.uniform(.061,.103),mid[2]-.014*s)
            yield _branch(t,mid,end,.032,57)


def _shelves(r):
    yield _branch((0,0,0),(-.057,.301,.021),(.014,.632,-.063),.123,59)
    for x,y,z,w,base,t in ((-.187,.198,.077,.447,.021,57),(.293,.366,.044,.389,.028,59),
                            (-.257,.512,-.017,.356,.17,59),(.006,.713,-.045,.496,.246,57)):
        yield _table(x,y,z,w,r.uniform(0,tau),base,t)


def _emit(g,x,y,z,s,kind,r,vertical):
    if s <= 0:
        return
    a = r.uniform(-.26,.26)
    cs,sn = cos(a),sin(a)
    scale = s*r.uniform(.915,1.004)
    for points,faces,tiles in (_staghorn,_fan,_shelves)[kind](r):
        verts = [(x+scale*(u*cs-w*sn),y+v*vertical*s,z+scale*(u*sn+w*cs))
                 for u,v,w in points]
        g.add(verts,faces,tiles)
    g.ball(x,y+.028*s,z,.264*s,.091*s,.191*s,59,6)
    g.ball(x+.208*s,y+.02*s,z+.064*s,.152*s,.072*s,.123*s,57,6)


def colony(g,x,y,z,s,variant=0):
    seed = round(x*1317) ^ round(y*1987) ^ round(z*5337)
    _emit(g,x,y,z,s,int(variant)%3,Random(seed),.911)


def overgrowth(g,x,y,z,s,r):
    # Preserve the generation stream consumed by the previous façade kit.
    samples = [r.random() for _ in range(25)]
    _emit(g,x,y,z,s,int(3*samples[0]),Random(samples[1]),1.03+.139*samples[2])
