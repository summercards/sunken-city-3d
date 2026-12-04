from mathutils import Vector
import math
from forms import IVORY, RED, PINK

COLORS = (('leaf_light','leaf','fern'),('lime','leaf_yellow','leaf_mid'),('moss_light','leaf_mid','forest'))

def build(m,key):
    if key == 'vine':
        for branch in range(3):
            for i in range(9-branch):
                p=Vector((-.25+branch*.24+.12*math.sin(i*.65+branch),.012,-.195*i-.03*branch))
                q=p+Vector((.24*(-1 if i%2 else 1),-.13,-.13))
                m.leaf(f'vine_{branch}_{i}',p,q,.103,COLORS[(i+branch)%3])
                if i:
                    m.round(f'runner_{branch}_{i}',p+Vector((0,0,.205)),p,.012,.0113,
                            ('fern','moss','sage'),n=6,bevel=0)
    else:
        for i in range(21):
            a=i*2.39996
            p=Vector((0,0,.06))
            q=Vector((math.cos(a)*(.26+.055*(i%3)),math.sin(a)*(.24+.055*(i%3)),.19+.058*(i%6)))
            m.leaf(f'leaf_{i}',p,q,.079,COLORS[i%3])
        for j in range(5):
            a=j*2.4
            x=.18*math.cos(a)
            y=.17*math.sin(a)
            z=.32+.075*(j%3)
            m.round(f'flower_stem_{j}',(0,0,.025),(x,y,z),.015,.0141,COLORS[j%3],n=6,bevel=0)
            for i in range(5):
                b=i*math.tau/5
                m.leaf(f'petal_{j}_{i}',(x,y,z),(x+.104*math.cos(b),y+.104*math.sin(b),z+.044),.048,(IVORY,RED,PINK)[j%3])
            m.round(f'pollen_{j}',(x,y,z),(x,y,z+.043),.030,.028,('butter','gold','yellow'),n=8,bevel=.009)
