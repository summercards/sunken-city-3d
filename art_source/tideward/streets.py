"""Tideward civic kit. Deck elevations in metres, origin at the underside."""
from math import sin, cos, pi


def build_street(g, id, w, H, d):
    B = g.box
    g.group = 'Civic masonry'
    if id in ('c18', 'c19', 'c20', 'c48'):
        ramp = id in ('c19', 'c48')
        # Build level slabs first, then shear all markings and curbs along the incline.
        start = len(g.xyz)
        rise = 4.8 if ramp else 0.
        B(0,.3,0,w,.6,d,31)
        if id == 'c48':
            for i in range(6):
                for j in range(4):
                    B(-10+i*4,.6095,-9+j*6,3.98,.019,5.96,22 if (i+j)%4 else 4)
        elif id == 'c20':
            for a in (-1,1):
                for b in (-1,1):
                    B(a*9,.7,b*9,6,.2,6,14,b=.09)
                    B(a*7.35,.8275,b*7.35,2.5,.055,2.5,13,b=.025)
                for i in range(10):
                    B(a*7,.615,i*1.1-4.95,2.25,.03,.52,0)
                    B(i*1.1-4.95,.615,a*7,.52,.03,2.25,0)
                B(a*9,.615,0,.18,.03,10.8,2)
                B(0,.615,a*9,10.8,.03,.18,2)
        else:
            for a in (-1,1):
                B(0,.697,a*9,w,.194,6,4)
                for j in range(6):
                    B(-10+4*j,.802,a*9.2,3.974,.016,5.56,14 if j%3 else 22)
                    B(-10+4*j,.704,a*6.16,3.96,H-rise-.602,.32,5 if j%2 else 0)
                B(0,.612,a*5.56,23.95,.024,.145,0)
                B(7*a,.8325,a*9.4,1.24,.045,.85,56)
            for x in (-10,-6,-2,2,6,10):
                B(x,.613,0,2.28,.026,.17,2)
        if ramp:
            for j in range(start,len(g.xyz)):
                x,y,z = g.xyz[j]
                g.xyz[j] = x,y + rise*(x/w+.5),z
        return
    if id == 'c22':
        B(0,.255,0,w,.51,d,31)
        for i in range(6):
            for j in range(6):
                t = 14 if i in (0,5) or j in (0,5) else 22
                B(4*i-10,.555,4*j-10,3.957,.09,3.957,t,b=.035)
        return
    if id == 'c21':
        # Three broad embankment terraces, descending towards +Z.
        for i in range(3):
            z = 8-8*i
            level = (2.11,3.69,5.32)[i]
            B(0,level/2,z,w,level,8,14)
            for j in range(4):
                B(-9+j*6,level-.14,z+3.9,5.965,.3,.2,22)
        B(0,(H+5.32)/2,-10,w,H-5.32,4,22)
        for x in range(-10,12,4):
            B(x,5.98,-7.89,.62,1.39,.29,4,b=.08)
            B(x,6.61,-7.73,.78,.16,.21,5)
        return
    if id == 'c44':
        B(0,.16,0,w,.32,d,31,b=.14)
        for j,n in enumerate((4,3,2,1,2,3,2,1)):
            x = (j-3.5)*w/8
            for i in range(n):
                h = (H-.32)/4
                B(x,.32+h*(i+.5),.02,w/8-.022,h,.94,14 if i+1<n else 22,b=.068)
        for i in range(8):
            B(-2.9+i*.71,.46,.74,.47,.28,.3,8 if i%3 else 4,ry=.23*i,b=.05)
        return
    if id == 'c25':
        g.group = 'Ferry stairs'
        for i in range(40):
            z = d/2 - (i+.5)*d/40
            y = .1+i*.263
            B(0,y,z,w,.2,d/40,22)
            B(0,y+.107,z+.12,w-.16,.014,.072,2 if i%5==0 else 4)
            if i%4 == 0 or i==39:
                for side in (-1,1):
                    g.rod((side*1.76,y,z),(side*1.76,y+1,z),.053,11)
        for x in (-1.76,1.76):
            g.rod((x,1.1,6.65),(x,H-.062,-6.65),.07,8,8)
            g.rod((x,.12,6.65),(x,10.35,-6.65),.15,4,8)
        return
    if id not in ('c23','c24','c49'):
        raise KeyError(id)
    curved = id == 'c49'
    broken = id == 'c24'
    g.group = 'Tram trestle'
    top = H-1.118
    end = w/2-5.3 if broken else w/2
    def point(u,z):
        if curved:
            a = (u-.5)*pi*.52
            return (10.3+z)*sin(a), (10.3+z)*cos(a)-8.7
        return -w/2+u*(end+w/2),z
    for u in (.13,.87):
        x,z = point(u,0)
        g.cyl(x,top*.46,z,.85,top*.92,22,10)
        g.cyl(x,.32,z,1.24,.64,4,10)
        g.cyl(x,top-1.33,z,1.35,1.32,4,10)
        for y in (1,1.35,top-2.08):
            g.cyl(x,y,z,.9,.16,8,10)
    steps = 10 if curved else 8
    for i in range(steps):
        a,b = i/steps,(i+1)/steps
        def span(z,r,y,h,t):
            corners = [point(a,z-r),point(b,z-r),point(b,z+r),point(a,z+r)]
            g.add([(x,Y,Z) for Y in (y,y+h) for x,Z in corners],
                  [(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],t)
        span(0,4.5,top-.56,.56,22)
        span(0,2.33,top-.98,.42,4)
        for sign in (-1,1):
            span(sign*1.67,.084,top,.09,11)
            span(sign*4.23,.26,top,.22,4)
            if broken and i==steps-1:
                continue
            span(sign*4.23,.073,top+1.006,.112,8)
            span(sign*4.23,.037,top+.64,.076,11)
            x,z=point((a+b)/2,sign*4.23)
            B(x,top+.62,z,.114,.82,.125,4)
    if broken:
        for i in range(9):
            z=-4+i
            B(end+.34,top-.38,z,.71,.42,.71,31,rz=-.32,b=.09)
            g.rod((end,top-.23,z),(end+1.52,top-.62,z+.08),.055,8)
        B(w/2-2.5,top-1,0,5,.42,3.6,4)
