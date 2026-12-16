"""Tideward interior kits, emitted directly into the owning Blender mesh.

The two wings each have a 4 × 9 design grid. Mirror the placement coordinates,
never the UVs or object scales, so shop lettering is legible in both wings.
Every object is outside the 5 m swim corridor, including suspended fittings.
"""


from math import sin, cos


def settle(f, first, yaw=0., pitch=0., roll=0., shift=0., sink=.015):
    """Move a complete piece around its centre, then seat its lowest vertex on the deck."""
    g = f.g
    pts = g.xyz[first:]
    x, y, z = [(min(axis)+max(axis))*.5 for axis in zip(*pts)]
    def rotate(a,b,theta):
        return a*cos(theta)-b*sin(theta), a*sin(theta)+b*cos(theta)
    out = []
    for u,v,w in pts:
        u,v,w = u-x,v-y,w-z
        v,w = rotate(v,w,pitch)
        u,v = rotate(u,v,roll*f.sign)
        u,w = rotate(u,w,yaw*f.sign)
        out.append((u+x,v,w+z+shift*f.s))
    base = g.y - min(pt[1] for pt in out) - sink*f.s
    g.xyz[first:] = [(u,v+base,w) for u,v,w in out]


class _Wing:
    def __init__(self, g, sign, w, d, h):
        self.g, self.sign = g, sign
        self.s = min((w * .5 - 2.62) / 4, d / 9.2, h / 4.25, 1.55)
        self.start = (w * .5 + 2.60) / 2 - 2 * self.s
        self.top = h / self.s

    def pos(self, x, y, z):
        return (self.sign * (self.start + x * self.s), y * self.s, z * self.s)

    def box(self, x, y, z, dx, dy, dz, tile, rz=0, ry=0, rx=0, b=0):
        s = self.s
        self.g.box(*self.pos(x, y, z), dx*s, dy*s, dz*s, tile,
                   rz=rz*self.sign, ry=ry*self.sign, rx=rx, b=b*s)

    def tube(self, x, y, z, r, length, tile, axis='y', n=8):
        self.g.cyl(*self.pos(x, y, z), r*self.s, length*self.s, tile, n=n, axis=axis)

    def ell(self, x, y, z, rx, ry, rz, tile):
        self.g.ball(*self.pos(x, y, z), rx*self.s, ry*self.s, rz*self.s, tile, n=6)

    def rod(self, a, b, r, tile):
        self.g.rod(self.pos(*a), self.pos(*b), r*self.s, tile, n=6)


def _shopfront(f, tile, z=-3.94):
    # Unlit, printed sign with a lacquered lip and two drop brackets.
    for x in (.88, 3.12):
        f.rod((x, f.top, z), (x, 3.41, z), .044, 1)
    f.box(2, 3.01, z, 3.13, 1.44, .22, 1, b=.07)
    f.box(2, 3.01, z, 2.98, 1.31, .25, tile)
    f.box(2, 2.28, z, 2.9, .07, .18, 2)


def _desk(f, z, accent):
    B = f.box
    B(2, .14, z, 3.13, .28, .75, 1)
    B(2, .69, z, 3.36, .98, .91, accent)
    B(2, 1.18, z, 3.52, .14, 1.08, 9, b=.04)
    B(2, 1.08, z, 3.37, .055, .96, 2)
    for j in range(12):
        B(.46+.28*j, .6, z+.47, .09, .76, .05, 10)
    # Chunky till with a sliding drawer, receipt and coloured keys.
    B(.88, 1.35, z, .72, .2, .67, 1)
    B(.88, 1.58, z-.11, .64, .41, .27, 0, b=.044)
    B(.88, 1.63, z+.03, .5, .17, .04, 12)
    for j in range(3):
        B(.69+.19*j, 1.48, z+.18, .14, .07, .15, (3, 2, 4)[j])
    B(.64, 1.27, z+.41, .22, .028, .26, 0, ry=.12)


def _cafe(a, b, k, rng):
    _shopfront(a, 16)
    first = len(a.g.xyz)
    _desk(a, -.66, 14)
    B, T = a.box, a.tube
    # Espresso machine backed by a long confectionery shelf.
    B(2, 1, -3.54, 3.64, 2, .63, 9)
    for y in (.45, 1.19, 1.94):
        B(2, y, -3.38, 3.66, .095, .64, 10)
    for j in range(7):
        x = .52 + .49*j
        T(x, 1.44, -3.3, .156, .4, (0, 8, 3, 4)[(j+k)%4])
        T(x, 1.66, -3.3, .169, .077, 2)
    B(2.78, 1.35, -.75, 1.18, .18, .73, 11)
    B(2.78, 1.74, -1, 1.1, .84, .29, 1)
    B(2.78, 2.01, -.74, 1.24, .45, .76, 3, b=.085)
    for x in (2.5, 3.06):
        T(x, 2.02, -.35, .14, .07, 0, 'z')
        B(x, 2.055, -.305, .02, .106, .015, 1, rz=-.5)
        T(x, 1.76, -.62, .077, .14, 11)
        T(x, 1.53, -.62, .126, .184, 0)
        T(x, 1.622, -.62, .091, .013, 9)
    settle(a,first,.16,shift=.23)
    # One booth at the rear. The other half stays clear for turning.
    for z in (-1.76,):
        for sign in (-1, 1):
            b.box(2.33, .28, z+sign*1.12, 2.55, .54, .77, 9)
            b.box(2.33, .62, z+sign*1.12, 2.65, .24, .86, 4, b=.08)
            b.box(2.33, 1.04, z+sign*1.49, 2.67, 1.32, .25, 4, rx=.085*sign, b=.08)
            b.box(2.33, 1.44, z+sign*1.524, 2.68, .082, .268, 0)
        b.tube(2.33, .5, z, .125, 1, 11)
        b.box(2.33, 1.02, z, 2.38, .15, 1.09, 10, b=.06)
        b.tube(1.68, 1.124, z, .33, .062, 0)
        b.ell(1.68, 1.24, z, .266, .133, .21, 8)
        b.tube(2.75, 1.34, z, .176, .49, 3)
        b.ell(2.75, 1.6, z, .182, .134, .182, 0)
        b.rod((2.8, 1.6, z), (2.91, 1.92, z+.08), .028, 5)


def _arcade(a, b, k, rng):
    _shopfront(a, 17, -4.18)
    for j, z in enumerate((-2.96, -.92, 1.12)):
        c = (3, 4, 5)[(j+k)%3]
        B, T = a.box, a.tube
        B(2.52, .68, z, 1.45, 1.36, 1.66, 1)
        B(2.8, 1.91, z, .95, 1.5, 1.64, c)
        for e in (-.81, .81):
            B(2.42, 1.38, z+e, 1.52, 2.72, .115, c, b=.04)
            B(2.19, .87, z+e*1.08, .73, .73, .035, 2, rz=.785)
        B(2.12, 1.87, z, .42, 1.35, 1.56, 1, rz=-.16)
        B(1.89, 1.87, z, .09, 1.08, 1.32, 33, rz=-.16)
        B(1.73, 2.64, z, .56, .45, 1.78, 17)
        B(1.69, 1.23, z, .87, .2, 1.64, c, b=.065)
        T(1.48, 1.47, z-.36, .035, .28, 11)
        a.ell(1.48, 1.63, z-.36, .108, .108, .108, 3)
        for e in (.08, .34, .6):
            T(1.52, 1.358, z+e, .096, .082, 2)
        B(1.776, .66, z, .075, .43, .45, 11)
        B(1.731, .72, z, .03, .14, .23, 1)
        T(.81, .35, z, .104, .69, 11)
        T(.81, .7, z, .395, .16, c)
    # Skeletal prize crane. The front glazing is gone.
    B = b.box
    B(2.16, .49, -2.31, 2.9, .98, 2.12, 5, b=.094)
    B(2.16, 3.19, -2.31, 2.94, .54, 2.14, 4, b=.094)
    B(2.16, 3.17, -1.23, 2.4, .39, .05, 17)
    B(2.16, 1.98, -3.3, 2.87, 2.16, .11, 12)
    for x in (.81, 3.51):
        for z in (-3.26, -1.36):
            B(x, 1.94, z, .14, 2.07, .14, 2)
    b.rod((1.74, 2.97, -2), (1.74, 2.21, -2), .051, 1)
    b.tube(1.74, 2.21, -2, .178, .23, 11)
    for sign in (-1, 1):
        mid = (1.74+.34*sign, 1.94, -2)
        b.rod((1.74, 2.21, -2), mid, .055, 11)
        b.rod(mid, (1.74+.22*sign, 1.71, -2), .055, 11)
    for j in range(8):
        b.ell(1.21+j%4*.614, 1.24, -2.71+j//4*.65, .317, .322, .317, rng.choice((0, 3, 5, 6, 8)))
    B(2, .55, -1.227, 1.2, .5, .06, 1)
    # Air hockey table with rails, pushers, raised score bar and a loose puck.
    B(2.08, .49, 1.93, 1.8, .96, 2.84, 1)
    B(2.08, .97, 1.93, 2.27, .36, 3.68, 4, b=.085)
    B(2.08, 1.159, 1.93, 2.04, .045, 3.47, 0)
    B(2.08, 1.187, 1.93, 2.04, .02, .053, 3)
    for x in (1., 3.16):
        B(x, 1.23, 1.93, .13, .2, 3.58, 2)
        B(x, 1.98, 1.93, .103, 1.4, .18, 1)
    B(2.08, 2.7, 1.93, 2.34, .47, .18, 17)
    for x, z, t in ((1.56, .67, 3), (2.38, 3.22, 4)):
        b.tube(x, 1.23, z, .214, .101, t)
        b.tube(x, 1.34, z, .103, .18, t)
    b.tube(2.65, 1.219, 1.52, .156, .076, 1)


def _hotel(a, b, k, rng):
    _desk(a, -.69, 3)
    B, T = a.box, a.tube
    B(2, 1.56, -3.54, 3.47, 3.12, .31, 9)
    for j in range(5):
        B(2, .71+j*.479, -3.29, 3.48, .069, .41, 10)
    for j in range(7):
        B(.38+j*.54, 1.68, -3.29, .064, 1.96, .39, 10)
    for j in rng.sample(range(24), 11):
        x, y = .65+(j%6)*.54, 1.12+(j//6)*.479
        B(x, y-.075, -3.27, .156, .225, .135, 2, rz=.19)
    T(2, 3.07, -3.22, .68, .26, 2, 'z', 16)
    T(2, 3.07, -3.089, .598, .09, 0, 'z', 16)
    a.rod((2, 3.07, -3.03), (1.79, 3.54, -3.03), .036, 1)
    a.rod((2, 3.07, -3.03), (2.3, 3.12, -3.03), .051, 1)
    T(1.8, 1.304, -.41, .24, .102, 9)
    a.ell(1.8, 1.36, -.41, .211, .18, .211, 2)
    T(1.8, 1.565, -.41, .059, .115, 11)
    B(2.86, 1.318, -.69, .84, .12, .55, 0, ry=.18)
    # Bent brass hotel cart and tagged trunks.
    first = len(a.g.xyz)
    B(1.83, .39, 2.51, 2.72, .19, 1.42, 3, b=.067)
    for x in (.64, 3.02):
        for z in (2.01, 3.01):
            T(x, .16, z, .16, .102, 1, 'z')
        a.rod((x, .478, 2.51), (x, 2.01, 2.51), .059, 2)
        a.rod((x, 2.01, 2.51), (1.83, 2.71, 2.51), .059, 2)
    T(1.83, 2.07, 2.51, .048, 2.2, 2, 'x')
    a.ell(1.83, 2.74, 2.51, .122, .122, .122, 2)
    for x, y, z, c in ((1.83, .84, 2.54, 4),):
        B(x, y, z, 1.68, .72, .87, c, b=.106)
        for e in (-.57, .57):
            B(x+e, y, z, .104, .731, .89, 2)
        B(x, y+.38, z, .47, .12, .125, 1)
        B(x+.27, y+.14, z+.442, .214, .32, .036, 0, rz=.28)
    settle(a,first,-.19,pitch=-1.57,shift=-.26)
    _shopfront(b, 18)
    for z in (-1.96,):
        b.box(2.96, .39, z, 1.17, .69, 3.11, 4, b=.099)
        b.box(3.46, 1, z, .39, 1.56, 3.18, 4, rz=-.12, b=.12)
        for e in (-1.38, 1.38):
            b.box(2.89, .77, z+e, 1.43, .64, .31, 4, b=.099)
        b.box(3.05, 1.04, z+.63, .32, .726, .73, 2, rz=-.2, rx=.29, b=.112)
        b.tube(1.14, .33, z, .139, .65, 2)
        b.tube(1.14, .704, z, .77, .133, 10, n=12)
        b.box(1.19, .83, z, .72, .101, .48, 18, ry=.26)


def _cinema(a, b, k, rng):
    B, T = a.box, a.tube
    B(2, 1.4, -3.93, 3.83, 2.8, .29, 1)
    B(2, 2.04, -3.87, 3.59, 2.45, .24, 0)
    B(2, 2.04, -3.724, 3.51, 2.3, .109, 35)
    for x in (.235, 3.765):
        T(x, 1.75, -3.49, .212, 3.5, 3)
        T(x, 1.31, -3.49, .219, .18, 2)
    B(2, 3.43, -3.61, 3.81, .36, .62, 3, b=.11)
    # One low bank, with the back of the auditorium left open.
    for j in range(1):
        y, z = .104, -.48
        B(2, .5*y, z, 3.69, y, 1.71, 9)
        B(2, y-.06, z+.86, 3.7, .1, .038, 2)
        for i in range(3):
            x = .85+i*1.15
            B(x, y+.26, z, .59, .52, .41, 1)
            B(x, y+.53, z, 1, .26, .858, 3, b=.078)
            tipped = (i == k%3)
            B(x, y+(.858 if tipped else 1), z+(.09 if tipped else .37),
              1.06, 1.15, .256, 3, rx=-.98 if tipped else .14, b=.107)
        for i in range(4):
            B(.275+i*1.15, y+.696, z, .113, .34, .79, 1)
    _shopfront(b, 19)
    _desk(b, -2.05, 3)
    first = len(b.g.xyz)
    # Twin-reel projector, two vented slides and a hood.
    B, T = b.box, b.tube
    for x in (1.3, 2.7):
        for z in (1.03, 2.22):
            b.rod((x, .059, z), (2, 1.46, 1.62), .088, 11)
    B(2, 1.36, 1.6, 1.69, .19, 1.13, 11)
    B(2, 1.86, 1.6, 1.64, .89, .92, 4, b=.112)
    T(1.16, 1.91, 1.6, .245, .67, 1, 'x')
    T(.827, 1.91, 1.6, .326, .15, 11, 'x')
    T(.741, 1.91, 1.6, .254, .049, 12, 'x')
    for i in range(5):
        B(2.18, 1.62+i*.12, 2.064, .85, .054, .044, 1)
    for x in (1.39, 2.61):
        T(x, 2.76, 1.62, .57, .44, 1, 'z', 16)
        T(x, 2.76, 1.858, .586, .062, 11, 'z', 16)
        T(x, 2.76, 1.903, .115, .076, 2, 'z')
        for dx, dy in ((.35, 0), (-.35, 0), (0, .35), (0, -.35)):
            T(x+dx, 2.76+dy, 1.899, .14, .036, 1, 'z')
    for x in (1.07, 2.94):
        T(x, .073, 3.64, .37, .146, 11)
        T(x, .64, 3.64, .069, 1.16, 2)
        b.ell(x, 1.24, 3.64, .14, .14, .14, 2)
        b.rod((x, 1.17, 3.64), (2, .8, 3.64), .076, 3)
    settle(b,first,.19,roll=1.57)


def _market(a, b, k, rng):
    _shopfront(a, 20, -4)
    for j, f in enumerate((a, b)):
        B, T = f.box, f.tube
        accent = (4, 3)[(j+k)%2]
        stall = len(f.g.xyz)
        B(2, .55, -.98, 3.51, 1.1, 1.8, 9)
        # One pole snapped. The surviving canvas sags across the empty counter.
        for x in (.33, 3.67):
            height = (1.51 if x<1 else 2.51) if j else (3.05 if x<1 else 3.32)
            T(x,height/2,-.98,.084,height,10)
        for i in range(9):
            if (j and i in (1,2,8)) or (not j and i==7): continue
            x = .32+i*.42
            c = accent if i%2 else 0
            y = (1.53+.123*i if j else 3.07+.032*i)
            roll = .285 if j else .078
            B(x,y,-.97,.44,.144,2.54,c,rx=.26,rz=roll)
            if i not in (0,6):
                B(x,y-.454,.231,.44,.309,.09,c,rz=roll)
                T(x,y-.608,.231,.207,.09,c,'z')
        for i in range(3):
            if j and i<2: continue
            x = .91+1.09*i
            B(x, 1.15, -.98, 1.08, .25, 1.52, 10 if j else 6)
            B(x, 1.32, -.245, 1.02, .17, .083, 10)
            B(x, 1.037, -.051, .54, .31, .05, 0, rz=-.12)
            B(x, 1.02, -.02, .33, .075, .029, 3, rz=-.12)
            for q in range(2 if j else 4):
                if not j:
                    if i==1 or q > 1:
                        continue
                    u = x-.237+.474*q
                    # Short-finned silver fish laid out on ice.
                    f.ell(u, 1.427, -.89, .207, .173, .502, (6, 0, 5)[i])
                    B(u, 1.4, -1.42, .293, .09, .286, 4, ry=.785)
                    B(u, 1.579, -.98, .046, .137, .236, 4, rx=.36)
                    T(u, 1.5, -.596, .045, .354, 1, 'x', n=6)
                else:
                    # Boxes of patterned tins.
                    z = -.72-.524*(q//2)
                    u = x-.22+.44*(q%2)
                    T(u, 1.525, z, .187, .506, 11, n=6)
                    T(u, 1.54, z, .193, .389, (8, 4, 5)[i], n=6)
        settle(f,stall,.19 if j else -.126,shift=.48 if j else -.54)
        crate = len(f.g.xyz)
        for x, y, z in ((2.32, .409, 1.65),):
            B(x, y-.316, z, 1.337, .18, 1.15, 9)
            for e in (-.53, .53):
                for off in (-.15, .14):
                    B(x, y+off, z+e, 1.34, .24, .087, 10)
                    B(x+1.17*e, y+off, z, .09, .24, 1.02, 9)
                for u in (-.59, .59):
                    B(x+u, y, z+e, .147, .81, .14, 8)
        settle(f,crate,-.44 if j else .63,roll=1.57 if j else 0,shift=.06 if j else 1.)
        if j:
            for x,z,r in ((.81,1.36,.23),(1.19,2.18,-.53),(.63,2.76,.67)):
                tin=len(f.g.xyz)
                T(x,.26,z,.184,.52,11,n=8)
                T(x,.26,z,.19,.41,4,n=8)
                settle(f,tin,r,pitch=1.57)
    scale=len(b.g.xyz)
    # A leaning shop scale.
    b.tube(2.47, .148, 3.38, .46, .27, 4)
    b.rod((2.47, .212, 3.38), (2.84, 1.91, 3.38), .088, 11)
    b.tube(2.84, 1.85, 3.38, .53, .28, 3, 'z', 12)
    b.tube(2.84, 1.85, 3.549, .454, .07, 0, 'z', 12)
    b.rod((2.84, 1.85, 3.61), (2.56, 2.09, 3.61), .033, 1)
    b.tube(2.51, .46, 3.59, .38, .136, 11)

    settle(b,scale,-.19,roll=1.57)

def _studio(a, b, k, rng):
    _shopfront(a, 21)
    B, T = a.box, a.tube
    # Small record stage, drum rims, a broken kick pedal, tambourine.
    B(2, .15, -1.84, 3.94, .3, 4.73, 9)
    T(2, 1.06, -1.36, .748, 1.17, 3, 'z', 16)
    T(2, 1.06, -.764, .761, .076, 11, 'z', 16)
    T(2, 1.06, -.714, .683, .059, 0, 'z', 16)
    T(2, 1.06, -.668, .394, .05, 1, 'z', 12)
    T(2, 1.06, -.625, .14, .06, 2, 'z')
    B(2.16, .39, -.376, .21, .15, .49, 11, ry=-.23)
    for x, y, z in ((.83, 1.1, -1.61), (1.55, 1.97, -1.48), (2.46, 2.05, -1.49), (3.26, 1.31, -1.42)):
        T(x, .5*y, z, .055, y, 11)
        T(x, y, z, .43, .52, 3, n=10)
        T(x, y+.266, z, .448, .105, 0, n=10)
        T(x, y-.246, z, .45, .069, 11, n=10)
    for x, y in ((.83, 2.34), (3.18, 2.69)):
        T(x, .5*y, -2.25, .052, y, 11)
        T(x, y, -2.25, .698, .079, 2, n=12)
        T(x, y+.076, -2.25, .163, .114, 2)
    for x in (.81, 3.19):
        B(x, 1.19, 2.69, 1.31, 2.38, 1, 1, b=.096)
        B(x, 1.18, 3.193, 1.13, 2.15, .052, 9)
        for y in (.69, 1.66):
            T(x, y, 3.261, .478, .176, 1, 'z', 12)
            T(x, y, 3.356, .305, .071, 12, 'z', 12)
            T(x, y, 3.409, .132, .06, 2, 'z')
    # Upright keyboard and record shop shelving.
    B, T = b.box, b.tube
    B(2, 1.41, -3.47, 3.67, 2.82, .68, 9)
    for j in range(3):
        y = .16+j*.884
        B(2, y, -3.28, 3.78, .144, .84, 10)
        for i in range(4):
            x = .73+i*.85
            B(x, y+.48, -3.09, .76, .78, .124, rng.choice((3, 4, 5, 8)))
            T(x, y+.48, -3.002, .343, .06, 1, 'z')
            T(x, y+.48, -2.955, .103, .059, 0, 'z', 6)
    B(2, .93, .296, 3.68, 1.86, .72, 4, b=.13)
    B(2, 1.2, .976, 3.72, .18, .9, 1)
    for j in range(21):
        x = .41+j*.159
        B(x, 1.348, 1.022, .146, .127, .72, 0)
        if j%7 not in (2, 6):
            B(x+.082, 1.458, .856, .091, .123, .398, 1)
    first = len(b.g.xyz)
    B(2, .699, 2.44, 2.41, .254, .73, 3, b=.087)
    for x in (1.05, 2.95):
        B(x, .34, 2.44, .189, .68, .6, 9)
    settle(b,first,-.34,pitch=1.57,shift=.21)


def _wrack(f, rng, accent):
    # One low cluster, away from the threshold. No hanging cables.
    for j in range(3):
        x, z = rng.uniform(2.75, 3.3), rng.uniform(3.5, 3.8)
        h = rng.uniform(.19, .45)
        f.tube(x, .5*h, z, .107, h, accent, n=6)
        f.tube(x, h+.013, z, .088, .039, 1, n=6)


_KITS = {'cafe': _cafe, 'arcade': _arcade, 'hotel': _hotel, 'cinema': _cinema,
         'market': _market, 'studio': _studio}


def furnish(g, w, d, h, theme, i, rng):
    """Fit one themed landmark to a clear room without narrowing the throughway."""
    if w <= 5.24 or min(d, h) <= 0:
        raise ValueError('Room too small for the swim corridor')
    side = -1 if i%2 else 1
    a, b = (_Wing(g, sign, w, d, h) for sign in (side, -side))
    _KITS[theme](a, b, i, rng)
    # Silt drifts collect against one side of the breach.
    for j,(x,z,r) in enumerate(((1.4,3.4,1.1),(2.7,3.2,.72),(1.14,2.73,.65))):
        b.g.ball(*b.pos(x,0,z),r*b.s,.095*b.s,r*b.s*.57,22,n=9)
    for x,z,angle in ((1.14,3.1,-.46),(1.62,3.25,.19),(2.81,2.81,.76)):
        b.box(x,.089,z,.38,.084,.17,10,ry=angle,rz=.12)
    _wrack(b, rng, 7)


def _table(f,z,h=1.12):
    f.box(2,h-.09,z,3.16,.18,1.57,10,b=.12)
    for x in (.69,3.31):
        for q in (-.56,.56):
            f.box(x,h*.46,z+q,.14,h*.92,.14,9)


def _seat(f,x,z,c):
    f.box(x,.62,z,.92,.18,.94,c,b=.08)
    for u in (-.34,.34):
        for v in (-.35,.35):
            f.box(x+u,.3,z+v,.106,.6,.106,9)
        f.box(x+u,1.04,z+.39,.102,.94,.102,9)
    f.box(x,1.41,z+.39,.95,.44,.14,c,b=.052)


def _dresser(f,z,c):
    f.box(2,.78,z,3.43,1.56,1.11,9,b=.06)
    for x in (1.17,2.83):
        for y in (.35,.82,1.29):
            f.box(x,y,z+.56,1.57,.406,.14,c,b=.038)
            f.box(x,y,z+.65,.38,.065,.103,2)
    f.box(2,1.59,z,3.6,.135,1.26,10,b=.059)


def _sofa(f,z,c):
    B=f.box
    B(2,.41,z,3.53,.61,1.44,9,b=.12)
    B(2,1.05,z-.62,3.61,1.66,.44,c,rx=-.13,b=.177)
    for x in (.456,3.544):
        B(x,.81,z,.51,1.09,1.61,c,b=.19)
    for x in (1.15,2,2.85):
        B(x,.796,z+.104,.86,.31,1.19,c,b=.108)
    B(1.24,1.294,z,.848,.842,.324,2,rz=-.236,rx=-.15,b=.142)
    B(2.84,1.255,z,.76,.79,.35,0,rz=.31,rx=-.247,b=.129)


def _living(a,b,k,rng):
    _dresser(a,-2.64,10)
    B,T=a.box,a.tube
    # Cathode-ray set with curved lacquered frame and rabbit ears.
    B(2,2.399,-2.62,2.35,1.51,1.06,9,b=.169)
    B(1.78,2.399,-2.081,1.76,1.286,.138,11,b=.061)
    B(1.78,2.399,-2,1.58,1.14,.161,12,b=.08)
    for y in (2.51,2.85):
        T(2.894,y,-2.04,.13,.164,0,'z')
    B(2.882,2.074,-2.053,.306,.356,.102,56)
    for e in (-1,1):
        a.rod((2,3.12,-2.6),(2+e*.84,4.03,-2.6),.024,11)
    first = len(b.g.xyz)
    _sofa(b,-2.64,3)
    settle(b,first,.19)
    _table(b,.044,.69)
    b.tube(1.19,.75,.09,.32,.12,0)
    b.tube(1.19,.948,.09,.174,.27,4)
    for j in range(3):
        b.box(2.64,.759+j*.114,.02,.92,.108,.708,(0,3,7)[j],ry=.16*j)
    first = len(b.g.xyz)
    # Rotary phone and side stand.
    b.tube(2.63,.42,2.78,.177,.84,9)
    b.tube(2.63,.89,2.78,.764,.132,10)
    b.box(2.63,1.123,2.78,.971,.351,.676,4,b=.104)
    b.tube(2.63,1.314,2.89,.234,.044,0)
    b.tube(2.63,1.34,2.89,.122,.038,1)
    b.tube(2.63,1.51,2.564,.104,1.09,1,'x')
    for x in (2.126,3.134):
        b.tube(x,1.429,2.564,.166,.284,1)
    settle(b,first,.29,roll=1.57)


def _kitchen(a,b,k,rng):
    _dresser(a,-3.23,4)
    B,T=a.box,a.tube
    for x in (1.02,2.98):
        T(x,1.72,-3.13,.436,.068,1)
        T(x,1.976,-3.13,.369,.444,3)
        T(x,2.218,-3.13,.39,.068,11)
        T(x,2.31,-3.13,.068,.143,1)
        B(x,2,-3.13,1.084,.088,.13,9)
    first = len(a.g.xyz)
    B(2.92,1.59,.37,1.65,3.18,1.56,0,b=.2)
    for y,h in ((1.13,2.16),(2.712,.897)):
        B(2.92,y,1.196,1.61,h,.245,6,b=.102)
        B(2.432,y+.184,1.355,.535,.096,.122,11)
    B(3.21,1.65,1.335,.44,.48,.048,0,rz=.25)
    settle(a,first,-.09,pitch=1.57,shift=.86)
    _dresser(b,-3.25,10)
    for x in (.926,2,3.074):
        for j in range(4):
            b.tube(x,1.72+.083*j,-3.22,.419,.084,0)
    _table(b,.21)
    for x in (1.13,2.87):
        first = len(b.g.xyz)
        _seat(b,x,1.883,4)
        settle(b,first,-.31 if x<2 else .24,pitch=1.57 if x<2 else 0,shift=.42)
        b.tube(x,1.16,.42,.361,.077,0)
        b.tube(x,1.285,-.216,.136,.318,3)
        for q in (.403,.463):
            b.box(x+q,1.148,.408,.029,.047,.729,9)
    b.ell(2,1.4,.12,.27,.31,.27,4)
    b.tube(2,1.69,.12,.14,.228,4)


def _laundry(a,b,k,rng):
    for x in (1.09,2.91):
        a.box(x,1.05,-2.31,1.731,2.1,1.67,0,b=.149)
        for r,z,c in ((.693,-1.417,4),(.57,-1.315,11),(.483,-1.247,12)):
            a.tube(x,.89,z,r,.162,c,'z',n=12)
        a.box(x,1.812,-1.468,1.56,.367,.102,4)
        for off in (-.46,0,.46):
            a.tube(x+off,1.812,-1.379,.116,.118,0,'z')
        a.tube(x,2.394,-2.36,.206,.618,8)
        a.tube(x,2.758,-2.36,.125,.132,4)
    _table(a,1.62)
    for j in range(2):
        a.box(1.5,1.225+.179*j,1.61,1.67,.189,1.056,(4,0,3)[j%3],ry=.03*j,b=.082)
    _dresser(b,-3.21,6)
    first = len(b.g.xyz)
    b.tube(2,.51,2.76,.764,1.02,10,n=12)
    for j in range(3):
        b.ell(1.607+.388*j,1.054,2.76,.334,.269,.591,(4,0,8)[j])
    settle(b,first,.31,roll=-1.57,shift=-.31)


def _study(a,b,k,rng):
    B=a.box
    B(2,1.706,-3.406,3.6,3.412,.74,9)
    for j in range(4):
        y=.147+j*.813
        B(2,y,-3.196,3.66,.117,.831,10)
        for i in range(14):
            h=rng.uniform(.416,.712)
            color = rng.choice((0,1,3,4,7,8,10))
            if (i+2*j)%7 in (2,3): continue
            B(.489+.228*i,y+.06+.5*h,-2.938,.192,h,.332,color,rz=-.29 if (i+2*j)%7==4 else 0)
    first = len(a.g.xyz)
    _table(a,.317)
    for j in range(5):
        B(1.132,1.184+.118*j,.41,.816,.118,.665,(0,7,3)[j%3],ry=.096*j)
    B(2.517,1.142,.448,1.193,.041,.797,0,ry=-.18)
    a.tube(2.93,1.357,-.154,.15,.478,4)
    settle(a,first,-.28,shift=.32)
    _sofa(b,-2.86,7)
    first = len(b.g.xyz)
    _table(b,.722)
    B=b.box
    B(2,1.199,.761,2.234,.182,.753,1,b=.065)
    B(2.672,1.795,.761,.489,1.128,.528,1,b=.069)
    B(1.984,2.201,.761,1.819,.432,.514,1,b=.089)
    B(1.262,1.947,.761,.349,.665,.414,1,b=.066)
    b.tube(1.262,1.475,.761,.03,.404,11)
    b.tube(3.01,2.121,.761,.352,.226,11,'x')
    b.tube(2.221,2.616,.761,.126,.422,3)
    B(1.205,1.312,1.046,.764,.038,1.065,6)
    B(1.205,.862,1.574,.764,.924,.038,6)
    settle(b,first,.17,shift=.54)


_KITS.update(living=_living, kitchen=_kitchen, laundry=_laundry, study=_study)
