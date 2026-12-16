"""Hand-authored clusters and offline contact shading. Does not add runtime lights."""
from mathutils.bvhtree import BVHTree
from mathutils import Vector
from math import sin,cos,pi
def shade(obj):
    mesh=obj.data
    pts=[v.co.copy() for v in mesh.vertices]
    tree=BVHTree.FromPolygons(pts,[p.vertices[:] for p in mesh.polygons])
    cols=mesh.color_attributes.new(name='Contact',type='BYTE_COLOR',domain='CORNER')
    rays=[Vector((cos(n*2.4)*.79,sin(n*2.4)*.79,.61 if n%2 else -.61)) for n in range(10)]
    data=[]
    for p in mesh.polygons:
        normal=p.normal.copy()
        center=p.center.copy()
        dirs=[d for d in rays if d.dot(normal)>.06]
        for i in p.vertices:
            pt=pts[i].lerp(center,.18)+normal*.026
            occ=0
            for d in dirs:
                hit=tree.ray_cast(pt,d,2.4)[3]
                if hit!=None:occ+=1/(1+hit*2)
            k=max(.32,1-occ/len(dirs)*.95)
            data.extend((k,k,k,1.))
    cols.data.foreach_set('color',data)

def overgrowth(g,x,y,z,s,r):
    # trailing fronds, barnacle crowns and bifurcating red gorgonian
    for j in range(5):
        a=r.uniform(-.64,.64)*s
        l=s*r.uniform(.46,1.95)
        for i in range(3):
            g.ball(x+a+.09*s*sin(i*1.3),y-l*i*.35,z,.15*s,.25*l,.11*s,[4,7,14][(i+j)%3],6)
    for j in range(6):
        a=x+r.uniform(-.95,.95)*s
        b=y+s*r.uniform(-.06,.36)
        g.cyl(a,b,z,.123*s,.29*s,0,6)
        g.cyl(a,b+.15*s,z,.076*s,.02*s,9,6)
    for j in [-1,0,1]:
        a=x+s*.52*j
        b=y+s*r.uniform(.54,1.19)
        g.rod((x,y,z),(a,b,z),.13*s,57)
        for q in [-1,1]:
            p=(a+q*.26*s,b+.31*s,z+q*.09*s)
            g.rod((a,b,z),p,.088*s,59)
            g.ball(*p,.117*s,.135*s,.117*s,58,6)
