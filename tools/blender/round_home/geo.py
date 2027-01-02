"""Meters in the existing ranch's Models frame. Convert axes exactly once."""
from math import pi,sin,cos,tau
from mathutils import Vector as V
parts=[]
cube=[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
def chain(n):
    return [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
class Part:
    def __init__(self,name,stage,end,group,support):
        self.name,self.stage,self.end,self.group,self.support=name,stage,end,group,support
        self.vertices=[];self.faces=[];self.mats=[]
        self.runtime=False
    def poly(self,verts,faces,slot,smooth=False):
        off=len(self.vertices)
        self.vertices.extend((x,-z,y) for x,y,z in verts)
        for f in faces:
            self.faces.append(tuple(i+off for i in f));self.mats.append((slot,smooth))
    def box(self,center,size,slot,angle=0):
        w,h,d=(s/2 for s in size)
        ca,sa=cos(angle),sin(angle)
        def p(x,y,z):return (center[0]+x*ca+z*sa,center[1]+y,center[2]-x*sa+z*ca)
        loop=[(-w,-d),(-w,d),(w,d),(w,-d)]
        # one-segment chamfer on exposed edges
        r=min(.025,w*.24,h*.24,d*.24)
        if r<.008:
            self.poly([p(x,y,z) for y in (-h,h) for x,z in loop],cube,slot);return
        v=[];f=[tuple(reversed(range(8))),tuple(range(24,32))]
        for j,(y,k) in enumerate([(-h,r*.75),(-h+r,0),(h-r,0),(h,r*.75)]):
            a=w-k;b=d-k
            for x,z in [(-a,-b+r),(-a,b-r),(-a+r,b),(a-r,b),(a,b-r),(a,-b+r),(a-r,-b),(-a+r,-b)]:
                v.append(p(x,y,z))
            if j<3:f.extend(tuple(i+8*j for i in t) for t in chain(8))
        self.poly(v,f,slot)
    def rod(self,a,b,r,slot,r2=None,n=8):
        d=V(b)-V(a)
        if d.length<.00001:return
        u=d.orthogonal().normalized();v=d.normalized().cross(u)
        verts=[V(o)+(u*cos(tau*i/n)+v*sin(tau*i/n))*s for o,s in [(a,r),(b,r if r2 is None else max(.001,r2))] for i in range(n)]
        self.poly(verts,chain(n)+[tuple(reversed(range(n))),tuple(range(n,2*n))],slot)
    def ball(self,center,radii,slot,n=8,m=5):
        x,y,z=center
        a,b,c=radii
        verts=[(x+a*sin(pi*j/m)*cos(tau*i/n),y+b*cos(pi*j/m),z+c*sin(pi*j/m)*sin(tau*i/n)) for j in range(1,m) for i in range(n)]
        k=len(verts)
        verts.extend([(x,y+b,z),(x,y-b,z)])
        faces=[(k,(i+1)%n,i) for i in range(n)]+[(k+1,k-n+i,k-n+(i+1)%n) for i in range(n)]
        for j in range(m-2):faces.extend(tuple(i+j*n for i in f) for f in chain(n))
        self.poly(verts,faces,slot,True)
def part(name,stage,end=8,group=3,support='Pavement'):
    assert not any(a.name==name for a in parts),name
    p=Part(name,stage,end,group,support);parts.append(p);return p
def exterior(name,s=0,end=8,group=1,support='Drum'):
    p=part(name,s,end,group,support);p.runtime=True;return p
