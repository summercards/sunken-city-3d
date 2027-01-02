"""Window wall, structure and marine joints. All dimensions in Models metres."""
from math import sin, cos, pi
from random import Random
from geo import exterior
from perimeter import R, STEP, arc, strip, access

def facade():
    floor = exterior('Storey',support='submerged floors')
    wall = exterior('Drum',support='Storey')
    slab = exterior('Slab',support='Drum')
    window = exterior('Glazing',support='WindowFrames')
    frames = exterior('WindowFrames',support='Drum')
    sills = exterior('Sills',support='Drum')
    metal = exterior('Ironwork',support='WindowFrames')
    fascia = exterior('Apron',support='Slab')
    # The load-bearing plate is below the soil and the fracture backing.
    # Align its edges with the inner lip of the structural collar.
    slab.rod((-1.075,8.97,-1.145),(-1.075,9.23,-1.145),R-.39,1,n=96)
    for i in range(16):
        a=i*6*STEP
        slab.rod(arc(a,.75,9.08),arc(a,R-.44,9.08),.21,1,n=8)
    rng=Random(271)
    for i in range(96):
        a=i*STEP
        b=a+STEP
        mid=(a+b)/2
        strip(floor,a,b,R-.45,R-.18,3.21,6.59,3)
        strip(floor,a,b,R-.7,R-.04,6.59,6.81,1)
        strip(floor,a,a+.006,R-.22,R-.11,3.21,6.59,6)
        # A continuous sill, inset glazing and a projecting edge beam.
        strip(wall,a,b,R-.76,R,6.81,7.16,1)
        strip(wall,a,b,R-.76,R-.43,7.16,9.43,1)
        strip(wall,a,b,R-.76,R,9.43,9.98,0)
        strip(fascia,a,b,R-.53,R+.031,9.98,10.19,1)
        strip(fascia,a,b,R-.28,R,10.19,10.246,0)
        strip(sills,a,b,R-.47,R+.029,7.16,7.28,0)
        strip(sills,a,b,R-.49,R+.035,9.36,9.445,1)
        strip(sills,a,b,R-.10,R+.014,9.456,9.50,6)
        strip(sills,a,b,R-.16,R+.037,9.90,9.952,0)
        # Frames meet the lintel and sill. At every sixth joint a pier
        # continues through the spandrel, with a collar at each bearing.
        if i%6==0:
            strip(frames,a-.009,a+.009,R-.62,R+.035,7.12,9.52,0)
            for low in (7.13,9.29):
                strip(frames,a-.011,a+.011,R-.59,R+.073,low,low+.136,1)
        else:
            strip(frames,a-.0022,a+.0022,R-.29,R-.048,7.26,9.38,6)
            strip(frames,a-.00135,a+.00135,R-.055,R-.024,7.28,9.36,0)
        # Recessed return on both sides of each pier bay.
        l=a+(.0084 if i%6==0 else .0019)
        r=b-(.0084 if (i+1)%6==0 else .0019)
        for h in (7.296,8.91,9.322):
            strip(frames,l,r,R-.256,R-.055,h-.036,h+.036,6)
        strip(window,l,r,R-.214,R-.16,8.935,9.30,3)
        if i not in {3,14,25,43,56,68,79,88}:
            strip(window,l,r,R-.214,R-.16,7.32,8.89,3)
        else:
            # A backed panel with paired cleats and individual fixings.
            strip(metal,l,r,R-.33,R-.23,7.31,8.89,1)
            for side in (-1,1):
                metal.box(arc(mid+side*.021,R-.198,8.10),(.125,1.61,.136),4,mid)
            for j in range(3):
                h=7.56+j*.51+rng.uniform(-.065,.065)
                metal.box(arc(mid,R-.086,h),(1.19,.252,.133),5 if j!=1 else 4,mid)
                for side in (-1,1):
                    metal.rod(arc(mid+side*.021,R-.07,h),arc(mid+side*.021,R-.006,h),.029,6,n=6)
        # Embedded tide stains vary around the circular plinth.
        for k in range(3):
            t=a+k*STEP/3
            h=6.915+.046*sin(7*t)+rng.uniform(-.029,.04)
            strip(metal,t,t+STEP/3,R-.026,R+.016,6.81,h,8)
        if i%6==0:
            strip(fascia,a-.00085,a+.00085,R-.06,R+.005,9.505,9.9,1)
        if i%12==6:
            # Drain from the roof flashing to the high-water line.
            metal.rod(arc(a,R+.108,7.03),arc(a,R+.108,9.91),.069,7,n=10)
            metal.rod(arc(a,R+.108,9.9),arc(a,R-.09,9.9),.076,7)
            for h in (7.14,7.62,8.95,9.74):
                metal.rod(arc(a,R+.108,h-.037),arc(a,R+.108,h+.037),.094,6)
                metal.box(arc(a,R+.05,h),(.22,.069,.14),6,a)
            metal.rod(arc(a,R+.108,7.07),arc(a,R+.29,6.97),.077,7)

def footings():
    """All braces stop under the existing collision floors and inside the pier."""
    piles=exterior('Piles',support='Storey')
    beams=exterior('StairBraces',support='Piles')
    theta=pi*33.75/180
    def at(x,h,z):return access(x,h,z,False)
    def timber(x,h,z,w,d,l,slot=4):
        beams.box(at(x,h,z),(w,d,l),slot,theta)
    for x,z,h in [(10.28,7.08,8.45),(10.28,9.42,8.45),(15.48,8.57,6.83),
                  (15.48,10.54,6.83),(19.50,8.57,6.83),(19.50,10.54,6.83)]:
        piles.rod(at(x,5.29,z),at(x,h,z),.152,4,n=12)
        for y in (6.57,h-.16):
            piles.rod(at(x,y,z),at(x,y+.08,z),.171,6,n=12)
    # Landing, dock bed, lateral stringers and knee braces at each end.
    timber(10.28,8.49,8.25,.62,.22,2.83)
    for z in (7.14,9.35):
        beams.rod(at(10.28,7.56,z),at(10.28,8.46,8.25),.094,5)
    for z in (8.53,10.50):
        timber(17.52,6.84,z,4.61,.19,.185)
    for x in (15.49,17.53,19.51):
        timber(x,6.765,9.53,.155,.149,2.42)
    for z in (6.997,8.024):
        # Upper bridge hangs off the slab, not the window pane below it.
        timber(15.05,9.90,z,.96,.154,.115)
    for x in (14.68,15.40):
        timber(x,9.843,7.29,.143,.184,1.74)
        beams.rod(at(x,9.451,6.73),at(x,9.816,7.96),.084,6)
        timber(x,9.599,6.83,.227,.346,.121,6)
    for z in (8.48,9.49):
        beams.rod(at(14.60,7.056,z),at(15.49,6.68,z),.097,4)
        timber(14.91,7.018,z,.68,.126,.122)
