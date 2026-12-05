# 外部附属：条纹顶棚、外倾立柱、旗、护栏、屋顶木架与布幔、绳梯、护舷浮球、排水口、菜单板、救生圈、网兜。
from math import sin, cos, pi, tau, sqrt

DECK = 0.90
ROOF_TOP = 3.40
ROOF_X0, ROOF_X1 = -2.30, 4.50
ROOF_Y0, ROOF_Y1 = -0.95, 1.95
FRONT_Y = -0.55
CABIN_X1 = 4.30
# 顶棚收窄后的范围：左端让开屋顶左前角的咖啡豆幡，前缘不再探出船舷。
# 后缘直接搭在屋檐封檐板上（不落在屋面内，避免与屋顶绳栏柱穿插）。
# 第三轮（用户反馈）：再往里收（前伸 0.77 → 0.62 m），并抬高倾角（前缘抬高到 3.02，坡度更陡）。
AWN_X0, AWN_X1 = -1.30, 1.60
AWN_Y_BACK, AWN_Y_FRONT = -1.01, -1.63
AWN_Z_BACK, AWN_Z_FRONT = ROOF_TOP + 0.10, 3.02


def build_awning():
    part('awning')
    # 条纹顶棚：橙/米白相间布面，从屋顶檐口向外下斜，前缘扇贝边。
    # 收窄后前伸 1.33 m（左端对齐吧台左端、右端对齐吧台右端），前缘落在船舷以内。
    x0, x1 = AWN_X0, AWN_X1
    y_back, y_front = AWN_Y_BACK, AWN_Y_FRONT
    z_back, z_front = AWN_Z_BACK, AWN_Z_FRONT
    strips = 8
    for s in range(strips):
        u0, u1 = s / strips, (s + 1) / strips
        grid = []
        for j in range(9):
            t = j / 8
            y = y_back + (y_front - y_back) * t
            z = z_back + (z_front - z_back) * t - 0.14 * sin(pi * t) * 0.9
            row = []
            for i in range(5):
                u = u0 + (u1 - u0) * i / 4
                x = x0 + (x1 - x0) * u
                sag = 0.03 * sin(u * strips * pi) * (0.3 + t)
                row.append((x, y, z - sag))
            grid.append(row)
        sheet('awning stripe %d' % s, grid, 0.03, ('coral', 'cream')[s % 2])
    # 扇贝前檐
    for s in range(strips):
        u0, u1 = s / strips, (s + 1) / strips
        grid = []
        for r in range(5):
            t = r / 4
            row = []
            for i in range(7):
                w = i / 6
                u = u0 + (u1 - u0) * w
                x = x0 + (x1 - x0) * u
                drop = 0.18 * sin(pi * w) ** 0.7
                row.append((x, y_front - 0.03 * t, z_front - drop * t - 0.02))
            grid.append(row)
        sheet('awning scallop %d' % s, grid, 0.03, ('cream', 'peach')[s % 2])
    # 顶棚骨架：前后横杆 + 斜撑，后端搭在屋檐封檐板上
    tube('awning front bar', [(x0, y_front + 0.02, z_front + 0.02), (x1, y_front + 0.02, z_front + 0.02)], 0.05, 'bark', sides=8)
    tube('awning back bar', [(x0, y_back, z_back + 0.02), (x1, y_back, z_back + 0.02)], 0.05, 'wood_dark', sides=8)
    for k, x in enumerate([x0 + 0.1, (x0 + x1) / 2, x1 - 0.1]):
        tube('awning rafter %d' % k, [(x, y_back, z_back), (x, y_front + 0.02, z_front + 0.02)], 0.04, ('wood_dark', 'bark')[k % 2], sides=8)
    # 顶棚上的咖啡杯徽标（参考图正中），贴合布面坡度贴在布面上方
    cx, cy, cz = -0.15, -1.34, 3.22
    tilt = 0.72
    oval('awning emblem cup', (cx, cy, cz), (0.28, 0.21, 0.04), 'bark', rot=(tilt, 0, 0))
    oval('awning emblem saucer', (cx, cy - 0.05, cz - 0.08), (0.38, 0.24, 0.035), 'bark', rot=(tilt, 0, 0))
    for k, dx in enumerate((-0.10, 0.0, 0.10)):
        oval('awning emblem steam %d' % k, (cx + dx, cy + 0.17, cz + 0.13), (0.04, 0.10, 0.03), 'bark', rot=(tilt, 0, 0))
    oval('awning emblem bean', (cx + 0.52, cy, cz - 0.01), (0.13, 0.09, 0.035), 'bark', rot=(tilt, 0, 0))


def build_awning_pole():
    part('awning_pole')
    # 船头外倾立柱：下粗上细，向外（-X/-Y）倾斜，顶端挑出吊灯臂挂灯笼（参考图左上角）。
    # 柱脚落在船头护栏内侧的甲板上，柱身与顶棚、边桌、长凳都不相交。
    base = (-2.85, -1.00, DECK - 0.02)
    top = (-3.00, -1.20, 3.15)
    tube('awning pole trunk', [base, ((base[0] + top[0]) / 2, (base[1] + top[1]) / 2, 2.0), top], 0.11, 'wood_mid', taper=-0.35, sides=10)
    box('awning pole foot block', (base[0], base[1], DECK + 0.09), (0.30, 0.30, 0.22), 'bark', b=0.03)
    box('awning pole foot collar', (base[0], base[1], DECK + 0.24), (0.22, 0.22, 0.10), 'coral', b=0.02)
    # 顶端的吊灯臂，臂端落在船头护栏内侧上方
    arm_end = (-3.35, -1.00, 3.30)
    tube('awning pole lamp arm', [top, (-3.18, -1.12, 3.27), arm_end], 0.06, 'wood_dark', sides=8)
    tube('awning pole arm brace', [(-2.93, -1.11, 2.30), (-3.22, -1.09, 3.24)], 0.04, 'bark', sides=8)
    # 绳索缠绕
    for k, z in enumerate((1.6, 2.2, 2.7)):
        t = (z - base[2]) / (top[2] - base[2])
        p = (base[0] + (top[0] - base[0]) * t, base[1] + (top[1] - base[1]) * t, z)
        tube('awning pole rope wrap %d' % k, [(p[0] + cos(tau * i / 10) * 0.12, p[1] + sin(tau * i / 10) * 0.12, p[2] + 0.02 * sin(i)) for i in range(11)],
             0.03, ('sand', 'honey', 'sand')[k], sides=6)
    # 斜拉绳：从柱顶拉到船头甲板（避开灯笼与护栏）
    tube('awning pole stay rope', [top, (-3.20, -1.55, 1.02)], 0.025, 'sand', sides=6)


def build_flag():
    part('flag')
    # 咖啡豆幡：竖直挂在屋顶左前角外侧的檐口下（参考图左侧那块带咖啡豆徽标的橙色幡）。
    # 幡面朝正面（-Y）竖直展开，顶端有金色挂饰，两根短吊杆固定在檐口梁上。
    y = ROOF_Y0 - 0.12
    xa, xb = ROOF_X0 + 0.02, ROOF_X0 + 0.86
    zt, zb = ROOF_BOTTOM + 0.02, ROOF_BOTTOM - 0.50
    for s, x in enumerate((xa + 0.10, xb - 0.10)):
        tube('flag hanger %d' % s, [(x, y + 0.10, zt + 0.14), (x, y, zt)], 0.022, 'sand', sides=6)
    oval('flag pole knob', ((xa + xb) / 2, y + 0.02, zt + 0.12), (0.06, 0.06, 0.06), 'gold', 'Metal')
    grid = []
    for j in range(7):
        t = j / 6
        row = []
        for i in range(11):
            u = i / 10
            x = xa + (xb - xa) * u
            wave = 0.045 * sin(u * 6.0 + t * 1.4) * (0.35 + t)
            row.append((x, y + wave, zt - (zt - zb) * t - 0.03 * sin(u * 4.0) * t))
        grid.append(row)
    sheet('flag cloth', grid, 0.03, 'coral')
    # 幡面咖啡豆徽标（居中偏左）
    cx, cz = xa + (xb - xa) * 0.42, (zt + zb) / 2
    oval('flag bean mark', (cx, y - 0.03, cz), (0.13, 0.03, 0.19), 'cream', rot=(0, 0.5, 0))
    oval('flag bean crease', (cx, y - 0.05, cz), (0.028, 0.03, 0.17), 'coral', rot=(0, 0.5, 0))


def build_bow_rail():
    part('bow_rail')
    # 船头弧形护栏：立柱 + 上下两道横栏 + 交叉斜撑（参考图左前角）。
    pts = []
    for i in range(13):
        t = i / 12
        x = -4.55 + t * 3.0
        y = -(boat_half_width(x) - 0.12)
        pts.append((x, y, DECK))
    rail_h = 0.85
    for k, i in enumerate(range(0, 13, 2)):
        x, y, z = pts[i]
        box('bow rail post %d' % k, (x, y, z + rail_h / 2), (0.14, 0.14, rail_h), ('wood_dark', 'bark')[k % 2], b=0.025)
        box('bow rail post cap %d' % k, (x, y, z + rail_h + 0.04), (0.18, 0.18, 0.08), 'coral', b=0.02)
    for h in (0.42, rail_h):
        tube('bow rail bar %d' % int(h * 100), [(p[0], p[1], p[2] + h) for p in pts], 0.045, 'wood', sides=8)
    for i in range(0, 12):
        a, b2 = pts[i], pts[i + 1]
        tube('bow rail cross %d' % i, [(a[0], a[1], a[2] + 0.42), (b2[0], b2[1], b2[2] + rail_h)], 0.025, 'honey', sides=6)
        tube('bow rail cross back %d' % i, [(a[0], a[1], a[2] + rail_h), (b2[0], b2[1], b2[2] + 0.42)], 0.025, 'wood_light', sides=6)


def build_roof_rail():
    part('roof_rail')
    # 屋顶绳栏：立柱 + 上下两道绳（参考图屋顶四周）。
    # 前侧绳栏内缩到种植箱前方之外（y = ROOF_Y0 + 0.10），避开种植箱与木架立柱。
    h = 0.75
    m = 0.10
    corners = [(ROOF_X0 + m, ROOF_Y0 + m), (ROOF_X1 - m, ROOF_Y0 + m),
               (ROOF_X1 - m, ROOF_Y1 - m), (ROOF_X0 + m, ROOF_Y1 - m)]
    posts = []
    for i in range(4):
        a, b2 = corners[i], corners[(i + 1) % 4]
        n = 5 if i % 2 == 0 else 4
        for k in range(n):
            t = k / n
            posts.append((a[0] + (b2[0] - a[0]) * t, a[1] + (b2[1] - a[1]) * t))
    for k, (x, y) in enumerate(posts):
        box('roof rail post %02d' % k, (x, y, ROOF_TOP + h / 2), (0.16, 0.16, h), ('wood', 'wood_dark', 'wood_mid')[k % 3], b=0.025)
        box('roof rail post cap %02d' % k, (x, y, ROOF_TOP + h + 0.04), (0.20, 0.20, 0.08), ('coral', 'peach')[k % 2], b=0.02)
    for level in (0.38, h - 0.04):
        for i in range(4):
            a, b2 = corners[i], corners[(i + 1) % 4]
            n = 5 if i % 2 == 0 else 4
            pts = []
            for k in range(n + 1):
                t = k / n
                pts.append((a[0] + (b2[0] - a[0]) * t, a[1] + (b2[1] - a[1]) * t, ROOF_TOP + level - 0.05 * sin(pi * t)))
            tube('roof rail rope %d %d' % (i, int(level * 100)), pts, 0.03, 'sand', sides=6)


def build_pergola_frame():
    part('pergola_frame')
    # 屋顶木架：四根立柱 + 顶框 + 横档（参考图屋顶的四柱布幔架）。
    # 立柱落在种植箱后方（y = ROOF_Y0 + 1.00），避开前侧绳栏柱与整排种植箱。
    z0, z1 = ROOF_TOP, ROOF_TOP + 2.20
    posts = [(0.05, ROOF_Y0 + 1.00), (3.25, ROOF_Y0 + 1.00), (3.25, ROOF_Y1 - 0.45), (0.05, ROOF_Y1 - 0.45)]
    for k, (x, y) in enumerate(posts):
        tube('pergola post %d' % k, [(x, y, z0), (x + 0.03 * (k % 2), y, z1)], 0.10, ('wood_dark', 'wood_mid')[k % 2], taper=0.15, sides=8)
        box('pergola post foot %d' % k, (x, y, z0 + 0.08), (0.26, 0.26, 0.16), 'bark', b=0.025)
    for i in range(4):
        a, b2 = posts[i], posts[(i + 1) % 4]
        tube('pergola top beam %d' % i, [(a[0], a[1], z1), (b2[0], b2[1], z1)], 0.07, ('wood', 'bark')[i % 2], sides=8)
        tube('pergola mid rail %d' % i, [(a[0], a[1], z0 + 1.05), (b2[0], b2[1], z0 + 1.05)], 0.045, 'wood_light', sides=8)
    for k in range(5):
        x = 0.30 + k * 0.68
        tube('pergola cross bar %d' % k, [(x, ROOF_Y0 + 0.45, z1 + 0.03), (x, ROOF_Y1 - 0.45, z1 + 0.03)], 0.04, 'wood_mid', sides=8)


def build_pergola_canopy():
    part('pergola_canopy')
    # 米白布幔：屋顶架上方向下垂的两道布面。
    z = ROOF_TOP + 2.20
    ya, yb = ROOF_Y0 + 1.00, ROOF_Y1 - 0.45
    for s, (xa, xb) in enumerate([(0.05, 1.65), (1.65, 3.25)]):
        grid = []
        for j in range(7):
            t = j / 6
            row = []
            for i in range(11):
                u = i / 10
                x = xa + (xb - xa) * u
                y = ya + (yb - ya) * t
                sag = 0.42 * sin(pi * u) * (0.75 + 0.25 * sin(pi * t))
                row.append((x, y, z + 0.06 - sag))
            grid.append(row)
        sheet('pergola canopy sheet %d' % s, grid, 0.03, ('cream', 'sand')[s])
    # 布幔两端的系带
    for k, x in enumerate((0.05, 1.65, 3.25)):
        for y in (ya, yb):
            tube('pergola canopy tie %d %d' % (k, int(y * 10)), [(x, y, z + 0.05), (x + 0.02, y, z - 0.14)], 0.03, 'sand', sides=6)


def build_rope_ladder():
    part('rope_ladder')
    # 绳梯：挂在屋顶右端外侧，从甲板爬到屋顶露台（上下层连接）。
    # 整体在屋顶板右端之外（x > ROOF_X1），顶端绳圈挂在檐口梁外侧，不穿屋顶板。
    x, y = ROOF_X1 + 0.22, -0.20
    top = ROOF_TOP - 0.12
    for s in (-1, 1):
        tube('rope ladder side %d' % s, [(x, y + s * 0.24, DECK), (x + 0.02, y + s * 0.22, (DECK + top) / 2), (x, y + s * 0.22, top)],
             0.035, 'sand', sides=6)
        tube('rope ladder hook %d' % s, [(x, y + s * 0.22, top), (x - 0.14, y + s * 0.22, ROOF_TOP + 0.02), (x - 0.26, y + s * 0.22, ROOF_TOP - 0.02)],
             0.03, 'sand', sides=6)
    n = 8
    for i in range(n):
        z = DECK + 0.22 + i * (top - DECK - 0.3) / (n - 1)
        box('rope ladder rung %d' % i, (x + 0.01, y, z), (0.10, 0.52, 0.06), ('wood', 'wood_light', 'honey')[i % 3], b=0.015)
        for s in (-1, 1):
            tube('rope ladder knot %d %d' % (i, s), [(x + 0.01, y + s * 0.22, z - 0.04), (x + 0.01, y + s * 0.22, z + 0.05)], 0.045, 'sand', sides=6)


def build_fender():
    part('fender')
    # 护舷浮球：橙白两段，一根绳吊在舷边（参考图船舷四只）。
    def one(tag, x, side):
        y = side * (boat_half_width(x) + 0.14)
        z = 0.52
        cyl('fender upper %s' % tag, (x, y, z), 0.13, 0.26, 'cream', sides=10)
        cyl('fender band %s' % tag, (x, y, z + 0.26), 0.135, 0.12, 'coral', sides=10)
        cyl('fender lower %s' % tag, (x, y, z + 0.38), 0.13, 0.24, 'cream', sides=10)
        oval('fender top cap %s' % tag, (x, y, z + 0.62), (0.13, 0.13, 0.05), 'coral')
        oval('fender bottom cap %s' % tag, (x, y, z), (0.13, 0.13, 0.05), 'coral')
        tube('fender rope %s' % tag, [(x, y, z + 0.64), (x, side * (boat_half_width(x) - 0.02), 1.02)], 0.025, 'sand', sides=6)
    one('a', -1.85, -1)
    one('b', 0.15, -1)
    one('c', 2.38 if LAYOUT else 1.85, -1)
    one('d', 3.35, -1)
    one('e', 2.40, 1)
    one('f', 0.20, 1)


def build_water_outlet():
    part('water_outlet')
    # 船尾排水口：金属弯管 + 出水（参考图右下）。
    x, y = 4.78, -1.10
    tube('water outlet pipe', [(x - 0.35, y, 0.30), (x, y, 0.32), (x + 0.10, y, 0.20), (x + 0.12, y, -0.05)], 0.09, 'steel', 'Metal', sides=10)
    tube('water outlet collar', [(x - 0.36, y, 0.30), (x - 0.28, y, 0.30)], 0.12, 'slate', 'Metal', sides=10)
    for k in range(3):
        oval('water outlet drip %d' % k, (x + 0.12 + 0.01 * k, y, -0.12 - k * 0.10), (0.05 - 0.01 * k, 0.05 - 0.01 * k, 0.07), ('ice', 'sky', 'aqua')[k], 'Gloss')


def build_menu_board():
    part('menu_board')
    # 菜单黑板：挂在吧台与舱体之间的承重柱正面（x 居中于两柱之间，不与舱门相撞）。
    x, y, z = 1.30, FRONT_Y - 0.20, 2.15
    box('menu board frame', (x, y, z), (0.80, 0.08, 1.10), 'wood_dark', b=0.03)
    box('menu board slate', (x, y - 0.03, z), (0.68, 0.05, 0.98), 'rubber', b=0.015)
    oval('menu board cup icon', (x, y - 0.06, z + 0.24), (0.15, 0.02, 0.12), 'cream')
    oval('menu board cup handle', (x + 0.18, y - 0.06, z + 0.25), (0.06, 0.02, 0.06), 'cream')
    for k in range(4):
        box('menu board line %d' % k, (x, y - 0.06, z - 0.05 - k * 0.13), (0.46 - 0.06 * (k % 2), 0.02, 0.045), 'cream', b=0.005)
    oval('menu board bean icon', (x - 0.20, y - 0.06, z - 0.42), (0.06, 0.02, 0.08), 'coral')
    for s in (-1, 1):
        box('menu board hanger %d' % s, (x + s * 0.26, y + 0.02, z + 0.59), (0.07, 0.08, 0.12), 'sand', b=0.015)


def build_life_ring():
    part('life_ring')
    # 救生圈：橙白相间，挂在船尾右侧。
    x, y, z = 4.92, 0.85, 1.05
    seg = 12
    for i in range(seg):
        a0, a1 = tau * i / seg, tau * (i + 1) / seg
        pts = [(x + 0.02 * sin(a0 + (a1 - a0) * t / 3), y + cos(a0 + (a1 - a0) * t / 3) * 0.30,
                z + sin(a0 + (a1 - a0) * t / 3) * 0.30) for t in range(4)]
        tube('life ring segment %d' % i, pts, 0.075, ('coral', 'cream')[i % 2], sides=8)
    box('life ring hook', (x - 0.03, y, z + 0.34), (0.06, 0.08, 0.12), 'steel', b=0.01, mat='Metal')


def build_net_bag():
    part('net_bag')
    # 网兜：挂在舱体右墙外侧（参考图右侧），避开绳梯与救生圈。
    x, y, z = CABIN_X1 + 0.14, 0.95, 1.95
    box('net bag hook', (x - 0.04, y, z + 0.36), (0.10, 0.08, 0.10), 'steel', b=0.01, mat='Metal')
    for k in range(8):
        a = tau * k / 8
        tube('net bag strand %d' % k, [(x, y, z + 0.34), (x + cos(a) * 0.20, y + sin(a) * 0.20, z + 0.05), (x + cos(a) * 0.10, y + sin(a) * 0.10, z - 0.26)],
             0.018, 'sand', sides=5)
    for k, zz in enumerate((0.26, 0.08, -0.10)):
        r = 0.12 + 0.08 * (1 - abs(k - 1))
        tube('net bag ring %d' % k, [(x + cos(tau * i / 10) * r, y + sin(tau * i / 10) * r, z + zz) for i in range(11)], 0.016, 'honey', sides=5)
    oval('net bag content', (x, y, z - 0.02), (0.15, 0.15, 0.22), 'peach')
