"""Front terrace for the presentation file. Runtime uses the live repair kit."""
from geo import part
import json
from pathlib import Path
from math import sin,cos,pi
def build():
    p=part('Pavement',0,group=1,support='Apron')
    fill=part('Repair',1,group=1,support='Apron')
    soil=part('RootSoil',1,group=1,support='Apron')
    soil.box((-1.075,9.68,-1.145),(6.4,.89,6.4),4)
    layout=json.loads(Path('godot/scenes/components/facilities/rooftop_ranch/v012/repair_layout.json').read_text())
    repair={(round((p['states'][-1][1][0]+16.125)/2.15),round((p['states'][-1][1][2]+5.725)/2.29)) for p in layout['placements'] if p['key'].startswith('deck_tile_')}
    for j in range(6):
        for i in range(16):
            x=-16.125+2.15*i;z=-5.725+2.29*j;y=10.56 if i<5 else 10.2
            if (i,j)==(7,2):continue
            fixed=(i,j) in repair
            (fill if fixed else p).box((x,y-.10,z),(2.142,.2,2.282),2 if (j+i)%5 else 0)
    def rail(p,a,b):
        p.rod(a,b,.06,5)
        for v in (a,b):p.rod((v[0],v[1]-.94,v[2]),v,.057,6)
    p=part('Dock',0,group=1,support='Apron')
    for i in range(10):p.box((15.29+i*.5,7.01,9.53),(.49,.2,2.58),5)
    p=part('Stairs',0,group=1,support='Dock')
    p.box((10.325,8.64,8.25),(.84,.2,2.85),5)
    p.box((15.02,10.10,7.43),(.94,.20,1.58),5)
    p.box((14.8,7.19,8.97),(.5,.20,1.34),5)
    for y,h,z in [(8.74,7.29,8.97),(8.74,10.2,7.53)]:
        for i in range(9):
            p.box((10.745+(i+.5)*3.805/9,y+(h-y)*(i+.5)/9-.09,z),(.42,.18,1.34),5)
        for dz in [-.63,.63]:
            rail(p,(10.74,y+.94,z+dz),(14.55,h+.94,z+dz))
            p.rod((10.74,y-.16,z+dz),(14.55,h-.16,z+dz),.10,4)
    for z in (6.9,9.62):
        rail(p,(9.97,9.68,z),(10.74,9.68,z))
    rail(p,(9.97,9.68,6.9),(9.97,9.68,9.62))
    rail(p,(14.55,11.14,8.16),(15.5,11.14,8.16))
    rail(p,(15.5,11.14,8.16),(15.5,11.14,6.66))
    rail(p,(15.1,8.05,10.77),(20,8.05,10.77))
    rail(p,(15.56,8.05,8.3),(20,8.05,8.3))
    p=part('CatDeck',3,group=1,support='Apron')
    for i in range(12):p.box((-12+(i+.5)*6.8/12,8.53,9.20),(6.8/12-.01,.18,4.3),5)
    p.box((-15.675,10.10,9.06),(1.75,.20,4.58),5)
    for x,y,z,h in [(-14.8,10.2,10.06,8.62),(-5.2,8.62,10.06,7.08)]:
        for i in range(8):p.box((x+(i+.5)*.35,y+(h-y)*(i+.5)/8-.09,z),(.34,.18,2.54),5)
        for side in [-1,1]:rail(p,(x,y+.94,z+side*1.2),(x+2.8,h+.94,z+side*1.2))
    p=part('SeaDeck',3,group=1,support='Apron')
    for i in range(9):p.box((-2.4+(i+.5)*5.1/9,6.99,9.25),(5.1/9-.01,.18,4.2),5)
    for x,y in [(-16.24,10.2),(-11.81,8.62),(-5.4,8.62),(-2,7.08),(2.44,7.08)]:
        for z in (7.37,11.13):p.rod((x,5.2,z),(x,y+.35,z),.13,4)
    rail(p,(-12,9.56,11.25),(-5.2,9.56,11.25))
    rail(p,(-12,9.56,7.17),(-5.2,9.56,7.17))
    rail(p,(-2.4,8.02,7.24),(2.68,8.02,7.24))
    rail(p,(-2.4,8.02,11.25),(2.68,8.02,11.25))
    rail(p,(2.68,8.02,7.24),(2.68,8.02,11.25))
    p=part('Cabin',0,group=1)
    for x in (-14.4,-8.2):
        p.box((x,12.05,-2.88),(.19,2.98,4.92),0)
    p.box((-11.3,12.05,-5.34),(6.2,2.98,.19),0)
    for x in (-13.3,-9.3):
        p.box((x,12.05,-.42),(2.19,2.98,.18),3)
        for i in (-1,0,1):p.box((x+i,12.05,-.28),(.095,2.98,.14),5)
    p.box((-11.3,13.25,-.40),(1.84,.58,.18),5)
    p=part('Eaves',1,group=1,support='Cabin')
    p.box((-11.3,13.65,-2.88),(6.75,.22,5.52),0)
    p=part('Counter',2,group=2,support='Cabin')
    p.box((-11.3,11.08,-4.4),(3.7,1.04,1.2),5)
    for x in (-12.4,-11.3,-10.2):
        p.rod((x,11.60,-4.4),(x,12.02,-4.4),.21,7,.29,12)
    p=part('Planters',3)
    for x in (-14,-11,-8,6,9,12):
        for z in (4.72,-4.7):
            h=10.56 if x<0 else 10.2
            if z<0 and x<0:continue
            p.box((x,h+.24,z),(2.8,.48,1.22),5)
            for j in range(7):
                a=x-1.2+j*.4
                p.ball((a,h+.62,z),(.47,.35,.59),8+j%3)
                p.ball((a,h+.94,z),(.13,.18,.14),12+j%2)

def orient_access():
    """Move the complete landing groups into the matching tangent frames."""
    from geo import parts,cube
    from perimeter import arc,access
    from mathutils import Vector as V
    deck=next(p for p in parts if p.name=='CatDeck')
    for p in parts:
        left=p.name.startswith(('CatDeck','SeaDeck','EcoShelter','EcoCat','EcoSeal'))
        if left or p.name in ('Dock','Stairs'):
            points=[access(x,y,-v,left) for x,v,y in p.vertices]
            p.vertices=[(x,-z,y) for x,y,z in points]
    angle=-37.5*pi/180
    gate=part('WestGate',0,3,1,'RearPaving')
    for h in (10.54,11.14):
        gate.box(arc(angle,20.99,h),(3.12,.105,.11),5,angle)
    foot=V(arc(angle,21.17,10.2))
    direction=V((cos(angle),0,-sin(angle)))
    span=[]
    for side in (-1,1):
        a=foot+direction*(1.55*side)
        b=V(access(-14.95+1.55*side,10.2,6.78,True))
        span.append((a,b))
        for rise in (.36,.94):
            offset=V((0,rise,0))
            deck.rod(a+offset,b+offset,.06,5)
        for point in (a,b):deck.rod(point,point+offset,.068,6)
    for i in range(5):
        x,y=i/5,(i+.96)/5
        top=[a.lerp(b,t) for j,t in ((0,x),(1,x),(1,y),(0,y)) for a,b in [span[j]]]
        deck.poly([v-V((0,.18,0)) for v in top]+top,cube,5)
