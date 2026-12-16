"""Right-handed authoring in game metres. Positive Z faces the street."""
import bpy
from math import sin,cos,pi
from mathutils import Vector, Euler
class Builder:
    def __init__(self):
        self.xyz=[]
        self.polys=[]
        self.tiles=[]
        self.groups={}
        self.group='Shell'
        self.y=0
    def add(self,v,f,t):
        base=len(self.xyz)
        self.xyz.extend((x,y+self.y,z) for x,y,z in v)
        for i,face in enumerate(f):
            self.polys.append(tuple(j+base for j in face))
            self.tiles.append(t[i] if isinstance(t,list) else t)
        self.groups.setdefault(self.group,[]).extend(range(base,len(self.xyz)))
    def box(self,x,y,z,sx,sy,sz,t,rz=0,ry=0,rx=0,b=0):
        a,h,c=sx*.5,sy*.5,sz*.5
        b=min(a*.85,h*.85,c*.85,b)
        # mitred vertical corners
        loop=[(-a,-c),(a,-c),(a,c),(-a,c)] if b<=0 else [(-a+b,-c),(a-b,-c),(a,-c+b),(a,c-b),(a-b,c),(-a+b,c),(-a,c-b),(-a,-c+b)]
        n=len(loop)
        pts=[(X,Y,Z) for Y in (-h,h) for X,Z in loop]
        if rx or ry or rz:
            m=Euler((rx,ry,rz)).to_matrix()
            pts=[m@Vector(p) for p in pts]
        v=[(x+X,y+Y,z+Z) for X,Y,Z in pts]
        f=[tuple(range(n)),tuple(reversed(range(n,2*n)))]
        for i in range(n):
            j=(i+1)%n
            f.append((i,i+n,j+n,j))
        self.add(v,f,t)
    def rod(self,p1,p2,r,t,n=6):
        a=Vector(p1);b=Vector(p2)
        if (a-b).length<.0001:return
        axis=(b-a).normalized()
        x=axis.orthogonal().normalized()*r
        y=axis.cross(x)
        v=[c+cos(i*2*pi/n)*x+sin(i*2*pi/n)*y for c in [a,b] for i in range(n)]
        f=[tuple(reversed(range(n))),tuple(range(n,2*n))]
        for i in range(n):
            j=(i+1)%n
            f.append((i,j,j+n,i+n))
        self.add(v,f,t)
    def cyl(self,x,y,z,r,h,t,n=10,axis='y'):
        a=Vector((x,y,z));b=Vector((0,0,0));b['xyz'.index(axis)]=h*.5
        self.rod(a-b,a+b,r,t,n)
    def ball(self,x,y,z,rx,ry,rz,t,n=8):
        rows=max(3,n//2)
        v=[(x,y-ry,z),(x,y+ry,z)]
        for j in range(1,rows):
            a=pi*j/rows
            for i in range(n):
                u=i*2*pi/n
                v.append((x+rx*sin(a)*cos(u),y-ry*cos(a),z+rz*sin(a)*sin(u)))
        f=[]
        for i in range(n):
            k=2+i;l=2+(i+1)%n
            f.append((0,k,l))
            for j in range(rows-2):
                f.append((k,k+n,l+n,l));k+=n;l+=n
            f.append((k,1,l))
        self.add(v,f,t)
    def breach(self,x0,x1,x2,y1,y2,z,t):
        # two sharp torn edges joined by a sloping fracture
        loop=[(x0,y1),(x1,y1),(x2,y2),(x0,y2)]
        if x0>x1:loop.reverse()
        self.add([(x,y,z+u) for u in (-.22,.22) for x,y in loop],[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)], [t,t,11,11,11,11])
    def object(self,id,data,material):
        import numpy as np
        lo=np.array(data['lo']);hi=np.array(data['hi'])
        p=np.asarray(self.xyz)
        f=(hi-lo)/np.ptp(p,axis=0)
        off=lo-p.min(axis=0)*f
        p=p*f+off
        mesh=bpy.data.meshes.new(id)
        mesh.from_pydata([(x,-z,y) for x,y,z in p],[],self.polys)
        mesh.update()
        uv=mesh.uv_layers.new(name='Boardwalk')
        # Project each face separately, including rear and side signs.
        coords=[]
        for poly,idx,t in zip(mesh.polygons,self.polys,self.tiles):
            nx,nz,ny=poly.normal
            a=p[list(idx)]
            if abs(ny)>max(abs(nz),abs(nx)):u,v=a[:,0],-a[:,2]
            elif abs(nz)>abs(nx):u,v=a[:,0]*(-1 if nz>0 else 1),a[:,1]
            else:u,v=a[:,2]*(-1 if nx>0 else 1),a[:,1]
            u=(u-u.min())/max(.000001,np.ptp(u))
            v=(v-v.min())/max(.000001,np.ptp(v))
            coords.extend(zip((t%8+.026+.948*u)/8,(7-t//8+.026+.948*v)/8))
        uv.data.foreach_set('uv',np.array(coords,dtype='f').ravel())
        mesh.materials.append(material)
        obj=bpy.data.objects.new(id,mesh)
        bpy.context.collection.objects.link(obj)
        for g,vert in self.groups.items():
            obj.vertex_groups.new(name=g).add(vert,1,'REPLACE')
        return obj,f,off
