"""Shallow failure of an asphalt road. All heights are metres above the
intact surface. The outward face of a continuous bed carries the fallen
pieces. Supports are built from the same planes as the underside of the beam.
"""
from dataclasses import dataclass

FRAME = [(-1,-1),(-.37,-1),(.47,-1),(1,-1),(1,-.45),(1,.34),
         (1,1),(.39,1),(-.38,1),(-1,1),(-1,.35),(-1,-.47)]
BED = [(-.81,-.64),(-.48,-.87),(.39,-.83),(.68,-.72),(.86,-.47),(.91,.13),
       (.73,.67),(.45,.86),(-.37,.83),(-.72,.68),(-.90,.35),(-.88,-.38)]


@dataclass
class Part:
    name: str
    poly: list
    bottom: object
    top: object
    color: str
    paint: bool = False


def flat(h):
    return lambda u,v: h


def girder(s):
    # Sheared ends of a broad concrete curb. The line of fall changes both
    # across the lane and along it. Limit the actual span on the longer quays.
    x,z,drift,span,breadth,rise = {
        'fold': (-.568,.067,.103,.83,.201,.234),
        'shift':(-.544,-.082,-.135,.744,.203,.25),
        'scour':(-.592,.03,.066,.62,.161,.214),
    }[s.kind]
    half=min(span/2, (s.drop+.86)/(s.length*rise))
    def uv(a,b):
        return (x+breadth*a+drift*b,z+half*b)
    h0=-s.drop+.46
    def top(u,v):
        return h0+rise*s.length*.5*(z+half-v)
    return uv,top


def probes(s):
    uv,top=girder(s)
    q=uv(0,0)
    return [s.point(.045,.012,-s.drop),s.point(*q,top(*q)),s.point(.94,-.97,0)]


def layout(s,level):
    d=s.drop
    floor=flat(-d)
    blocks=[]
    def plate(name,p,fn,color='asphalt',stripe=None):
        blocks.append(Part(name,p,floor,fn,color))
        if stripe and level<2:
            u,v,w,z,tone=stripe
            if s.y>1 or (s.lateral and s.z<0):
                tone='white'
            elif tone=='white':
                tone='yellow'
            if s.y==.49:
                # Preserve the paired dividing lines of W1 on both plates.
                for sign in [-1,1]:
                    a,b=(sign*.26-.104)/s.width,(sign*.26+.104)/s.width
                    line=[(u+a,v),(u+b,v),(w+b,z),(w+a,z)]
                    blocks.append(Part(name+' line '+str(sign),line,fn,
                                       lambda i,j:fn(i,j)+.021,tone,True))
                return
            r=.18/s.width
            line=[(u-r,v),(u+r,v),(w+r,z),(w-r,z)]
            blocks.append(Part(name+' stripe',line,fn,lambda a,b:fn(a,b)+.021,tone,True))

    # The two sections retain a displaced lane stripe. Thick exposed aggregate
    # and a detached, unpainted shoulder alternate with open areas of subbase.
    if s.kind=='fold':
        plate('north',[(-.67,-.68),(-.42,-.84),(.37,-.796),(.51,-.48),
                       (.31,-.17),(-.13,-.27),(-.39,-.45)],
              lambda u,v:.12-(d+.11)*(v+.84)-.21*u,
              stripe=(-.03,-.76,.044,-.29,'yellow'))
        plate('south',[(-.43,.59),(.15,.18),(.54,.29),(.65,.68),(.4,.81),(-.36,.797)],
              lambda u,v:.08-(d+.12)*(.81-v)+.29*u,
              stripe=(.053,.32,-.045,.76,'yellow'))
        plate('curb',[(.595,-.61),(.78,-.48),(.87,.086),(.695,.492),(.512,.086)],
              lambda u,v:.39+1.65*(u-.76)-.64*v,'concrete')
        plate('heel',[(-.81,.398),(-.54,.545),(-.68,.63),(-.77,.525)],
              lambda u,v:.3-.94*(u+.71)-.45*v,'steel')
    elif s.kind=='shift':
        plate('north',[(-.4,-.77),(-.29,-.839),(.39,-.79),(.57,-.674),
                       (.48,-.39),(-.17,-.143)],
              lambda u,v:.21-.43*u-(d+.05)*(v+.77),
              stripe=(-.048,-.78,-.013,-.29,'yellow'))
        plate('south',[(-.37,.648),(-.11,.316),(.29,.104),(.71,.27),(.64,.68),
                       (.39,.814),(-.28,.781)],
              lambda u,v:.23+.31*u-(d+.18)*(.79-v),
              stripe=(.19,.229,.057,.738,'white'))
        plate('curb',[(.635,-.64),(.813,-.449),(.868,.123),(.743,.233),(.357,.036)],
              lambda u,v:.56+1.45*(u-.725)-.57*v,'steel')
        plate('heel',[(-.816,.34),(-.285,.243),(-.242,.421),(-.59,.66),(-.72,.563)],
              lambda u,v:.25-1.78*(u+.474)-.6*(v-.46),'concrete')
    else:
        plate('north',[(-.687,-.683),(-.41,-.814),(.36,-.79),(.61,-.6),
                       (.084,-.277),(-.27,-.151),(-.46,-.313)],
              lambda u,v:.08-.32*u-(d+.07)*(v+.82),
              stripe=(-.01,-.731,-.057,-.329,'yellow'))
        plate('south',[(-.65,.59),(-.198,.191),(.26,.305),(.63,.675),
                       (.34,.823),(-.326,.811)],
              lambda u,v:.13+.16*u-(d-.1)*(.82-v),
              stripe=(-.117,.28,-.014,.746,'yellow'))
        plate('curb',[(.204,-.238),(.634,-.562),(.788,-.421),(.868,.106),
                      (.714,.384),(.51,.356)],
              lambda u,v:.37+.94*(u-.71)-.41*v,'steel')

    # Detached pieces of kerb sit skew across the broken pavement. Their
    # bearing faces follow the road tilt; the broad upper cuts are independent.
    if s.kind=='fold':
        pad=next(p for p in blocks if p.name=='north')
        cap=[(-.527,-.645),(-.385,-.747),(-.153,-.504),(-.121,-.338),(-.294,-.43)]
        blocks.append(Part('fallen kerb',cap,pad.top,lambda u,v:pad.top(u,v)+.63-.96*(v+.55),'steel'))
    if s.kind=='shift':
        pad=next(p for p in blocks if p.name=='south')
        cap=[(.236,.616),(.317,.31),(.423,.228),(.59,.345),(.401,.696)]
        blocks.append(Part('broken shoulder',cap,pad.top,lambda u,v:pad.top(u,v)+.52+1.12*(v-.45),'concrete'))
    uv,top=girder(s)
    underside=lambda u,v:top(u,v)-.375
    for n,seat in enumerate([
            [(-.91,-.645),(-.4,-.956),(.58,-.813),(.85,-.319),(-.83,-.175)],
            [(-.79,.444),(.625,.49),(.75,.712),(.398,.849),(-.61,.82)]]):
        blocks.append(Part('seat'+str(n),[uv(*q) for q in seat],floor,underside,'slate'))
    ends=[(-1,-.748),(-.611,-1),(.78,-.941),(1,-.331),(.87,.764),
          (.38,1),(-.77,.936),(-.964,.71)]
    blocks.append(Part('girder',[uv(*q) for q in ends],underside,top,
                       'concrete' if s.kind!='shift' else 'steel'))
    if level==0 and s.kind=='shift':
        blocks.append(Part('girder stripe',[uv(a,b) for a,b in [(-.48,-.78),(-.32,-.78),
                            (-.32,.83),(-.48,.83)]],top,lambda u,v:top(u,v)+.021,'yellow',True))
    return blocks


def cross(a,b,p):
    return (b[0]-a[0])*(p[1]-a[1])-(b[1]-a[1])*(p[0]-a[0])


def edges(poly):
    return zip(poly[-1:]+poly[:-1],poly)


def area(poly):
    return .5*sum(a[0]*b[1]-a[1]*b[0] for a,b in edges(poly))


def intersection(p,q):
    for a,b in edges(q):
        out=[]
        for i,j in edges(p):
            di,dj=cross(a,b,i),cross(a,b,j)
            if (di<0)!=(dj<0):
                out.append(tuple(x+(y-x)*di/(di-dj) for x,y in zip(i,j)))
            if dj>=0:
                out.append(j)
        p=out
    return p


def inset(poly):
    x,y=(sum(a)/len(poly) for a in zip(*poly))
    return [(x+.945*(u-x),y+.961*(v-y)) for u,v in poly]


def bevel(block,level):
    return level==0 and not block.name.startswith('seat') and not block.paint


def validate(s,parts,level):
    """Planar heights attain extrema at vertices of convex overlaps.
    Check full thickness envelopes (before any top bevel), then the actual
    support faces after bevel. A point or edge touch cannot carry a load.
    """
    errors=[]
    contacts={}
    for poly,name in [(BED,'bed')]+[(p.poly,p.name) for p in parts]:
        if not all(cross(a,b,v)>=-1e-8 for a,b in edges(poly) for v in poly):
            errors.append(('concave',name))
    for i,p in enumerate(parts):
        if any(cross(a,b,v)<1e-5 for a,b in edges(BED) for v in p.poly):
            errors.append(('rim',p.name,[v for v in p.poly if any(cross(a,b,v)<1e-5 for a,b in edges(BED))]))
        low=min(p.top(*x)-p.bottom(*x) for x in p.poly)
        if low<(.018 if p.paint else .076):
            errors.append(('thickness',p.name,low))
        if max(p.top(*x) for x in p.poly)>1.55:
            errors.append(('height',p.name))
        contacts[p.name]=[]
        if all(abs(p.bottom(*x)+s.drop)<1e-6 for x in p.poly):
            contacts[p.name].append('bed')
        for q in parts[:i]:
            common=intersection(p.poly,q.poly)
            if area(common)<1e-8:
                continue
            gap=[p.bottom(*x)-q.top(*x) for x in common]
            if min(gap)<-1e-6:
                errors.append(('overlap',p.name,q.name,round(area(common),6)))
            if max(map(abs,gap))<1e-6:
                bearing=inset(q.poly) if bevel(q,level) else q.poly
                supported=intersection(p.poly,bearing)
                if area(supported)*s.width*s.length/4>.1:
                    contacts[p.name].append(q.name)
                if (p.paint or p.name in ['fallen kerb','broken shoulder']) and area(supported)<area(p.poly)-1e-6:
                    errors.append(('edge overhang',p.name))
        if not contacts[p.name]:
            errors.append(('floating',p.name))
    if contacts['girder']!=['seat0','seat1']:
        errors.append(('missing seat',contacts['girder']))
    # Check the centreline crosses a bearing on each side of midspan.
    uv,_=girder(s)
    for i,t in enumerate([-.65,.65]):
        pad=next(p for p in parts if p.name=='seat'+str(i))
        if min(cross(a,b,uv(0,t)) for a,b in edges(pad.poly))<=0:
            errors.append(('off-centre',i))
    if errors:
        raise ValueError(s.kind,errors)


def build(s,m,colors):
    if not .45<=s.drop<=1.20:
        raise ValueError('Use an explicit gameplay layout and exit tests for deep holes')
    parts=layout(s,m.level)
    validate(s,parts,m.level)

    def shell(rings,side_colors,base,cap,solid=True):
        n=len(rings[0][0])
        verts=[s.point(u,v,h(u,v)) for contour,h in rings for u,v in contour]
        faces=[tuple(reversed(range(n)))]
        tones=[base]
        for k,tone in enumerate(side_colors):
            for j in range(n):
                a=k*n+j
                b=k*n+(j+1)%n
                faces.append((a,b,b+n,a+n))
                tones.append(tone[j] if isinstance(tone,list) else tone)
        faces.append(tuple(range(len(verts)-n,len(verts))))
        tones.append(cap)
        m.mesh(verts,faces,cap,solid)
        m.colors[-len(tones):]=[colors[t] for t in tones]

    # A single closed, stepped surface replaces the asphalt and sand. The
    # lip and subbase share edges so no hidden lead-in faces can clip slabs.
    # Alternate breaks with unbroken strips that fold down into the bed.
    # Horizontal sectors are independent of beam and plate supports.
    rupture={
        'fold': [1,.14,.24,.86,.09,.18,.84,.23,.95,.11,.74,.42],
        'shift':[.12,.92,.19,.64,.78,.24,.08,.97,.56,.33,.8,.78],
        'scour':[.22,.77,.13,.96,.31,.8,.38,.09,.78,.82,.16,.08]
    }[s.kind]
    rim=[(u+(x-u)*k*.93,v+(z-v)*k*.93)
         for (u,v),(x,z),k in zip(BED,FRAME,rupture)]
    # Keep cuts nested and validate both diagonals of every projected quad.
    # This also keeps the rendered and collision tessellations compatible.
    for outer,inner in ((FRAME,rim),(rim,BED)):
        for (a,b),(d,c) in zip(edges(outer),edges(inner)):
            loop=[a,b,c,d]
            if any(cross(i,j,v)<-1e-8 for i,j in edges(loop) for v in loop):
                raise ValueError(('folded rim',s.kind,loop))
    sheared=[k+rupture[(i+1)%12]>.97 for i,k in enumerate(rupture)]
    profile=[(FRAME,flat(-s.drop-.18)),(FRAME,flat(0)),(rim,flat(0))]
    tones=['slate','asphalt']
    if m.level<2:
        profile.append((rim,flat(-.135)))
        tones.append(['steel' if q else 'asphalt' for q in sheared])
    if m.level==0:
        profile.append(([((u+x)/2,(v+z)/2) for (x,z),(u,v) in zip(rim,BED)],flat(-.256)))
        tones.append(['slate' if q else 'steel' for q in sheared])
    shell(profile+[(BED,flat(-s.drop))],tones+[['asphalt' if q else 'slate' for q in sheared]],'slate','slate')
    for p in parts:
        rings=[(p.poly,p.bottom)]
        tones=[]
        side='concrete' if p.color=='asphalt' else p.color
        if bevel(p,m.level):
            rings.append((p.poly,lambda u,v:p.top(u,v)-.064))
            tones.append(side)
            side={'asphalt':'slate','steel':'concrete','concrete':'ice'}[p.color]
            rings.append((inset(p.poly),p.top))
        else:
            rings.append((p.poly,p.top))
        shell(rings,tones+[side],p.color,p.color,not p.paint)

