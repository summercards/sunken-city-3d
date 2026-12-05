# 船形浮台：龙骨（水下）、水上船壳、甲板铺板、登船踏台。
# 坐标：+X 船尾、-X 船头，-Y 为正面（参考图观察侧），z=0 为水面。
from math import sin, cos, pi, tau

# 船体站位：x、该站半宽系数（0=尖头 1=平行舯体）、舷弧抬高
STATIONS = [
    (-4.70, 0.00, 0.62),
    (-4.35, 0.34, 0.55),
    (-3.70, 0.63, 0.44),
    (-2.80, 0.86, 0.30),
    (-1.70, 0.98, 0.17),
    (-0.50, 1.00, 0.08),
    (0.80, 1.00, 0.02),
    (2.10, 0.99, 0.00),
    (3.30, 0.94, 0.03),
    (4.20, 0.86, 0.10),
    (4.70, 0.78, 0.16),
]
HALF_BEAM = 2.40
KEEL_Z = -0.90
DECK_Z = 0.90
BULWARK_H = 0.22
REF_TOP = DECK_Z + BULWARK_H + 0.62   # 舷弧最高点，用作外飘归一化上限
FLARE = 0.55
XS = [-4.70 + 0.47 * i for i in range(21)]
BOARD_X0, BOARD_X1 = 0.75, 1.95        # 登船缺口（正面舷墙开口）


def _interp(x, idx):
    if x <= STATIONS[0][0]:
        return STATIONS[0][idx]
    for a, b in zip(STATIONS, STATIONS[1:]):
        if a[0] <= x <= b[0]:
            t = (x - a[0]) / (b[0] - a[0])
            return a[idx] + (b[idx] - a[idx]) * t
    return STATIONS[-1][idx]


def half_width(x):
    return HALF_BEAM * _interp(x, 1)


def sheer(x):
    return _interp(x, 2)


def hull_w(x, z):
    """船体外表面在高度 z 处的半宽（外飘）。"""
    t = (z - KEEL_Z) / (REF_TOP - KEEL_Z)
    t = 0.0 if t < 0 else 1.0 if t > 1 else t
    return half_width(x) * (t ** FLARE)


def deck_w(x, inset=0.10):
    return max(0.02, hull_w(x, DECK_Z) - inset)


def boat_half_width(x):
    return hull_w(x, DECK_Z)


def band_ring(x, lo, hi, inset=0.0, n=3, sk=0.5):
    s = sheer(x) * sk
    zs = [lo + s + (hi - lo) * i / n for i in range(n + 1)]
    port = [(x, -max(0.0, hull_w(x, z) - inset), z) for z in zs]
    star = [(x, max(0.0, hull_w(x, z) - inset), z) for z in reversed(zs)]
    return port + star


def band(name, col, lo, hi, inset=0.0, b=0.0, mat='Matte', sk=0.5, n=3, xs=None):
    xs = xs or XS
    return loft(name, [band_ring(x, lo, hi, inset, n, sk) for x in xs], col, mat, b)


def side_wall(name, col, x0, x1, lo, hi, side, inset=0.0, thick=0.24, b=0.02, sk=0.5, mat='Matte', step=0.47):
    n = max(2, int(round((x1 - x0) / step)) + 1)
    rings = []
    for i in range(n):
        x = x0 + (x1 - x0) * i / (n - 1)
        s = sheer(x) * sk
        o_lo, o_hi = lo + s, hi + s
        yo_lo = side * max(0.0, hull_w(x, o_lo) - inset)
        yo_hi = side * max(0.0, hull_w(x, o_hi) - inset)
        yi_hi = side * max(0.0, hull_w(x, o_hi) - inset - thick)
        yi_lo = side * max(0.0, hull_w(x, o_lo) - inset - thick)
        rings.append([(x, yo_lo, o_lo), (x, yo_hi, o_hi), (x, yi_hi, o_hi), (x, yi_lo, o_lo)])
    return loft(name, rings, col, mat, b)


def build_keel():
    part('keel')
    # 水下龙骨：整条实心船底，吃水 0.9 米。
    band('keel dark hull body', 'darkwood', KEEL_Z, 0.00, b=0.03, sk=0.0, n=5)
    for i, x in enumerate([-3.4, -2.0, -0.6, 0.8, 2.2, 3.6]):
        w = max(0.25, hull_w(x, KEEL_Z + 0.20) * 0.9)
        box('keel rib %02d' % i, (x, 0, KEEL_Z + 0.10), (0.16, w * 2, 0.16), ('bark', 'darkwood')[i % 2], b=0.03)
    box('keel centre skeg', (0.2, 0, KEEL_Z - 0.02), (6.6, 0.24, 0.20), 'bark', b=0.04)


def build_hull_shell():
    part('hull_shell')
    # 水上船壳色带：米白腰线、橙色舷板、上部木色，再加舷墙。
    band('hull cream waist strake', 'cream', 0.00, 0.18, b=0.025, sk=0.3)
    band('hull cream inner band', 'sand', 0.02, 0.16, inset=0.05, sk=0.3)
    band('hull orange sheer strake', 'coral', 0.18, 0.52, b=0.025, sk=0.35)
    band('hull orange inner strake', 'red', 0.22, 0.48, inset=0.05, sk=0.35)
    band('hull upper timber strake', 'wood_mid', 0.52, 0.72, b=0.02, sk=0.4)
    # 舷墙：正面在登船处留 1.2 米缺口。
    top = DECK_Z + BULWARK_H
    side_wall('bulwark port bow', 'wood', -4.70, BOARD_X0, 0.72, top, -1, b=0.025, sk=0.4)
    side_wall('bulwark port stern', 'wood', BOARD_X1, 4.70, 0.72, top, -1, b=0.025, sk=0.4)
    side_wall('bulwark starboard', 'wood_light', -4.70, 4.70, 0.72, top, 1, b=0.025, sk=0.4)
    # 舷顶压条（外凸单段倒角，参考图最外沿的木边）
    for side, segs in ((-1, [(-4.70, BOARD_X0), (BOARD_X1, 4.70)]), (1, [(-4.70, 4.70)])):
        for k, (a, b2) in enumerate(segs):
            n = max(2, int(round((b2 - a) / 0.47)) + 1)
            pts = []
            for i in range(n):
                x = a + (b2 - a) * i / (n - 1)
                pts.append((x, side * (hull_w(x, top + sheer(x) * 0.4) + 0.03), top + sheer(x) * 0.4 + 0.02))
            tube('gunwale cap %d %d' % (side, k), pts, 0.085, ('bark', 'wood_dark')[k % 2], sides=8)
    # 棕色护舷木（rub rail）与下腰线
    for side in (-1, 1):
        pts = [(x, side * (hull_w(x, 0.50 + sheer(x) * 0.35) + 0.05), 0.50 + sheer(x) * 0.35) for x in XS]
        tube('hull rub rail %d' % side, pts, 0.075, 'bark', sides=8)
        pts2 = [(x, side * (hull_w(x, 0.12 + sheer(x) * 0.3) + 0.03), 0.12 + sheer(x) * 0.3) for x in XS]
        tube('hull lower wale %d' % side, pts2, 0.055, 'wood_dark', sides=8)
    # 船头咖啡杯徽标（正面 -Y 侧）
    ex = -2.35
    ey = -(hull_w(ex, 0.34) + 0.06)
    mark('bow cup emblem', 'C', (ex, ey, 0.30), 0.42, 'cream')
    for i, (dx, dz, r) in enumerate([(-0.14, 0.34, 0.07), (0.0, 0.40, 0.08), (0.14, 0.34, 0.07)]):
        oval('bow steam puff %d' % i, (ex + dx, ey - 0.01, dz), (r, 0.02, r * 1.5), 'white')
    # 船尾横梁
    box('transom board', (4.66, 0, 0.30), (0.14, hull_w(4.70, 0.30) * 2, 0.9), 'wood_dark', b=0.04)
    box('transom cap', (4.72, 0, 0.78), (0.20, hull_w(4.70, 0.78) * 2 + 0.06, 0.12), 'bark', b=0.03)
    if LAYOUT:
        # The wider stern can now be reached on foot. Close its exposed edge
        # with a warm timber/rope rail; the low boarding dock stays open.
        for i,y in enumerate((-1.36,-.68,0,.68,1.36)):
            box('stern rail post %d'%i,(4.58,y,1.13),(.14,.14,.52),'wood_mid',b=.022)
            box('stern rail cap %d'%i,(4.58,y,1.41),(.18,.18,.07),'coral',b=.014)
        for z,r,col in ((1.16,.03,'sand'),(1.38,.048,'bark')):
            tube('stern rail %.2f'%z,[(4.58,-1.40,z),(4.58,1.40,z)],r,col,sides=8)


def build_deck_floor():
    part('deck_floor')
    # 甲板实体：板厚 0.2，顶面 +0.9。
    # The solid substrate closes deep plank seams at the enlarged scale. The
    # visible seam remains 2.2cm below the boards, within the five-point foot check.
    core_top = DECK_Z + (0.032 if LAYOUT else 0.0)
    rings = [[(x, -deck_w(x), DECK_Z - 0.20), (x, deck_w(x), DECK_Z - 0.20),
              (x, deck_w(x), core_top), (x, -deck_w(x), core_top)] for x in XS]
    loft('deck slab core', rings, 'wood_mid', 'Matte', 0.02)
    # 逐块铺板（板宽 0.89、拼缝 0.026、节距 0.92），按船形裁短。
    pitch, width = 0.92, 0.894
    i = 0
    x = -4.55
    while x < 4.60:
        w = deck_w(x, 0.16)
        if w > 0.12:
            col = ('wood', 'wood_light', 'honey', 'wood_mid', 'wood_light', 'wood')[i % 6]
            for side in (-1, 1):
                box('deck plank %02d %s' % (i, 'L' if side < 0 else 'R'),
                    (x, side * (w / 2 + 0.01), DECK_Z + 0.02), (width, w, 0.05), col, b=0.012)
        x += pitch
        i += 1
    for k, (cx, w) in enumerate([(-4.62, 0.24), (4.62, 1.10)]):
        box('deck end filler %d' % k, (cx, 0, DECK_Z + 0.02), (0.26, w, 0.05), ('wood_dark', 'wood')[k], b=0.012)


def build_boarding_platform():
    part('boarding_platform')
    if LAYOUT:
        wide_boarding_platform()
        return
    # 登船踏台：地板顶 +0.3、板底 +0.1（按水上临水平台基准），板厚 0.2。
    cx = 1.35
    cy = -2.95
    box('boarding platform slab', (cx, cy, 0.20), (1.80, 0.90, 0.20), 'wood_mid', b=0.03)
    for i in range(4):
        box('boarding platform board %d' % i, (cx, cy - 0.34 + i * 0.225, 0.325), (1.74, 0.205, 0.05),
            ('wood', 'wood_light', 'honey', 'wood')[i], b=0.01)
    # 两级实心踏步：+0.3 平台 → +0.6 → +0.9 甲板。
    box('boarding step low', (cx, -2.33, 0.45), (1.10, 0.34, 0.30), 'wood_dark', b=0.02)
    box('boarding step high', (cx, -2.00, 0.75), (1.10, 0.32, 0.30), 'wood_mid', b=0.02)
    # 两只浮筒托住踏台（水下可见，水上只露顶盖）
    for k, sx in enumerate((-0.55, 0.55)):
        cyl('boarding pontoon %d' % k, (cx + sx, cy, -0.32), 0.26, 0.52, ('ocean', 'teal')[k], sides=10)
        box('boarding pontoon strap %d' % k, (cx + sx, cy, 0.06), (0.16, 0.60, 0.08), 'steel', b=0.01, mat='Metal')
    # 踏台外沿橙色防撞条
    box('boarding edge guard', (cx, cy - 0.46, 0.20), (1.80, 0.06, 0.14), 'coral', b=0.02)


def wide_boarding_platform():
    # v002: low dock follows the real boat, not the enlarged cabin floor.
    r = LAYOUT['ramp']
    low = LAYOUT['platform_surface_m']
    high = LAYOUT['deck_surface_m']
    cx, outer, inner = r['center_x'], r['platform_outer_z'], r['platform_inner_z']
    cy = -(outer+inner)*0.5
    width, depth = r['platform_width'], outer-inner
    box('boarding platform slab', (cx,cy,low-.15),(width,depth,.20),'wood_mid',b=.035)
    for i in range(7):
        pitch = depth/7
        box('boarding platform board %d' % i,(cx,-inner-(i+.5)*pitch,low-.025),
            (width-.06,pitch-.018,.05),('wood','honey','wood_light')[i%3],b=.01)
    # Let the substrate rise into the seams, but NOT to the visible top faces.
    # The outer lip is open for the boat; step-side handrails protect the ascent.
    box('boarding platform seam support',(cx,cy,low-.045),(width-.08,depth-.04,.065),'wood',b=.008)
    left,right=r['physical_x']
    tread_width=right-left
    flat,foot=r['flat_end_z'],r['foot_z']
    n=r['step_count']
    run=(foot-flat)/n
    rise=(high-low)/n
    # Flush top entry. Subsequent treads are under the straight nose-line ramp.
    z0=r['top_z']-.025
    box('boarding step entry',((left+right)*.5,-(z0+flat)*.5,high-.105),
        (tread_width,flat-z0,.21),'wood_mid',b=.022)
    for i in range(n):
        a,b=flat+i*run,flat+(i+1)*run
        top=high-(i+1)*rise
        box('boarding step tread %d'%i,((left+right)*.5,-(a+b)*.5,top-.105),
            (tread_width,run+.006,.21),('wood','honey','wood_mid')[i%3],b=.021)
    for k,x in enumerate((left+.035,right-.035)):
        path_pts=[]
        for j,z in enumerate((r['top_z']+.06,flat+.08,(flat+foot)*.5,foot-.06,foot+.25)):
            height=high if z<=flat else low if z>=foot else high-(z-flat)/(foot-flat)*(high-low)
            box('boarding rail post %d %d'%(k,j),(x,-z,height+.41),(.115,.115,.82),('wood_dark','wood_mid')[k],b=.02)
            box('boarding rail cap %d %d'%(k,j),(x,-z,height+.84),(.15,.15,.07),'coral',b=.014)
            path_pts.append((x,-z,height+.84))
        tube('boarding rail %d'%k,path_pts,.055,'wood_light',sides=8)
        tube('boarding stringer %d'%k,[(x,-r['top_z'],high-.19),(x,-flat,high-.19),(x,-foot,low-.19)],.12,'bark',sides=8)
    for i,x in enumerate((cx-.88,cx+.88)):
        cyl('boarding pontoon %d'%i,(x,cy,-.42),.36,.64,('ocean','teal')[i],sides=12)
        box('boarding pontoon strap %d'%i,(x,cy,.09),(.24,1.1,.10),'steel',b=.018,mat='Metal')
    box('boarding edge guard',(cx,-outer+.025,low-.14),(width,.09,.17),'coral',b=.025)
