# 水上建筑主体：背墙、吧台、卧室舱、屋顶板。甲板顶 z=0.9，屋顶板底 z=3.2（净高 2.3）。
from math import sin, cos, pi, tau

DECK = 0.90
ROOF_BOTTOM = 3.20
ROOF_TOP = 3.40
BACK_Y = 1.75
FRONT_Y = -0.55
BAR_X0, BAR_X1 = -1.90, 1.00
CABIN_X0, CABIN_X1 = 1.70, 4.30
ROOF_X0, ROOF_X1 = -2.30, 4.50
ROOF_Y0, ROOF_Y1 = -0.95, 1.95
DOOR_X = 2.30
DOOR_W, DOOR_H = 0.80, 1.50
WIN_X, WIN_W, WIN_H, WIN_SILL = 3.50, 1.10, 1.00, 1.75


def build_back_wall():
    part('back_wall')
    # 承重背墙：厚 0.2，垂直不倾斜，正面朝 -Y。
    box('back wall core', ((ROOF_X0 + ROOF_X1) / 2, BACK_Y + 0.10, (DECK + ROOF_BOTTOM) / 2),
        (ROOF_X1 - ROOF_X0, 0.20, ROOF_BOTTOM - DECK), 'wood_mid', b=0.03)
    # 竖向拼板，邻近木色相间。
    n = 18
    w = (ROOF_X1 - ROOF_X0 - 0.1) / n
    for i in range(n):
        x = ROOF_X0 + 0.05 + w * (i + 0.5)
        box('back wall batten %02d' % i, (x, BACK_Y - 0.02, (DECK + ROOF_BOTTOM) / 2),
            (w - 0.012, 0.05, ROOF_BOTTOM - DECK - 0.06),
            ('wood', 'wood_light', 'honey', 'wood_mid', 'wood', 'wood_dark')[i % 6], b=0.01)
    # 踢脚与檐下横梁
    box('back wall skirting', ((ROOF_X0 + ROOF_X1) / 2, BACK_Y - 0.04, DECK + 0.09),
        (ROOF_X1 - ROOF_X0, 0.07, 0.18), 'wood_dark', b=0.02)
    box('back wall head beam', ((ROOF_X0 + ROOF_X1) / 2, BACK_Y - 0.05, ROOF_BOTTOM - 0.09),
        (ROOF_X1 - ROOF_X0, 0.09, 0.18), 'bark', b=0.02)
    # 背墙立柱（0.5 米方柱），把墙分段
    for k, x in enumerate([-2.05, -0.45, 1.35, 4.25]):
        box('back wall column %d' % k, (x, BACK_Y - 0.06, (DECK + ROOF_BOTTOM) / 2),
            (0.5, 0.24, ROOF_BOTTOM - DECK), ('bark', 'wood_dark')[k % 2], b=0.03)
    # 墙端橙色收边
    box('back wall left end cap', (ROOF_X0 - 0.02, BACK_Y + 0.10, (DECK + ROOF_BOTTOM) / 2),
        (0.08, 0.26, ROOF_BOTTOM - DECK), 'coral', b=0.02)


def build_bar_counter():
    part('bar_counter')
    top = 1.80
    # L 形吧台：正面一排 + 船头侧回转，正面朝 -Y。
    box('bar front body', ((BAR_X0 + BAR_X1) / 2, FRONT_Y + 0.18, (DECK + top - 0.10) / 2),
        (BAR_X1 - BAR_X0, 0.36, top - 0.10 - DECK), 'wood', b=0.03)
    box('bar side body', (BAR_X0 + 0.18, (FRONT_Y + 1.10) / 2, (DECK + top - 0.10) / 2),
        (0.36, 1.10 - FRONT_Y - 0.30, top - 0.10 - DECK), 'wood_mid', b=0.03)
    # 台面：厚 0.1，外沿单段外凸倒角，比柜体略出挑。
    box('bar top front', ((BAR_X0 + BAR_X1) / 2 - 0.05, FRONT_Y + 0.14, top - 0.05),
        (BAR_X1 - BAR_X0 + 0.10, 0.52, 0.10), 'honey', b=0.035)
    box('bar top side', (BAR_X0 + 0.14, 0.34, top - 0.05), (0.52, 0.96, 0.10), 'wood_light', b=0.035)
    # 正面竖向木条（邻近色交替）
    n = 12
    w = (BAR_X1 - BAR_X0 - 0.06) / n
    for i in range(n):
        x = BAR_X0 + 0.03 + w * (i + 0.5)
        box('bar front slat %02d' % i, (x, FRONT_Y - 0.02, (DECK + top - 0.12) / 2),
            (w - 0.014, 0.05, top - 0.12 - DECK - 0.04),
            ('wood_dark', 'wood', 'wood_mid', 'wood_light')[i % 4], b=0.01)
    box('bar front kick rail', ((BAR_X0 + BAR_X1) / 2, FRONT_Y - 0.07, DECK + 0.14),
        (BAR_X1 - BAR_X0 - 0.1, 0.06, 0.10), 'bark', b=0.02)
    tube('bar foot rail', [(BAR_X0 + 0.1, FRONT_Y - 0.16, DECK + 0.20), (BAR_X1 - 0.05, FRONT_Y - 0.16, DECK + 0.20)],
         0.035, 'steel', 'Metal', sides=8)
    # 吧台内侧工作面（放咖啡机与磨豆机）
    box('bar inner work shelf', ((BAR_X0 + BAR_X1) / 2, FRONT_Y + 0.62, DECK + 0.45),
        (BAR_X1 - BAR_X0 - 0.5, 0.56, 0.08), 'wood_mid', b=0.02)
    # 橙白相间的吧台前饰条（参考图右侧的木板墙）
    for k in range(3):
        box('bar orange trim %d' % k, (BAR_X1 - 0.08, FRONT_Y + 0.18, DECK + 0.28 + k * 0.26),
            (0.07, 0.38, 0.14), ('coral', 'peach', 'cream')[k], b=0.015)


def build_cabin_shell():
    part('cabin_shell')
    # 卧室舱三面墙 + 舱内地板；正面由 cabin_front 承担（可单独隐藏看室内）。
    mid = (DECK + ROOF_BOTTOM) / 2
    h = ROOF_BOTTOM - DECK
    box('cabin left wall', (CABIN_X0 + 0.10, (FRONT_Y + BACK_Y) / 2, mid), (0.20, BACK_Y - FRONT_Y, h), 'wood', b=0.03)
    box('cabin right wall', (CABIN_X1 - 0.10, (FRONT_Y + BACK_Y) / 2, mid), (0.20, BACK_Y - FRONT_Y, h), 'wood_mid', b=0.03)
    box('cabin rear lining', ((CABIN_X0 + CABIN_X1) / 2, BACK_Y - 0.03, mid), (CABIN_X1 - CABIN_X0 - 0.4, 0.06, h - 0.04), 'wood_light', b=0.02)
    # 舱内木地板（略高于甲板 0.05）
    box('cabin inner floor', ((CABIN_X0 + CABIN_X1) / 2, (FRONT_Y + BACK_Y) / 2, DECK + 0.04),
        (CABIN_X1 - CABIN_X0 - 0.4, BACK_Y - FRONT_Y - 0.3, 0.08), 'honey', b=0.02)
    # 舱内天花板与横梁
    box('cabin inner ceiling', ((CABIN_X0 + CABIN_X1) / 2, (FRONT_Y + BACK_Y) / 2, ROOF_BOTTOM - 0.03),
        (CABIN_X1 - CABIN_X0 - 0.4, BACK_Y - FRONT_Y - 0.3, 0.06), 'wood_mid', b=0.02)
    # 舱内竖向墙板
    n = 7
    w = (BACK_Y - FRONT_Y - 0.4) / n
    for i in range(n):
        y = FRONT_Y + 0.2 + w * (i + 0.5)
        box('cabin inner left panel %d' % i, (CABIN_X0 + 0.22, y, mid), (0.04, w - 0.012, h - 0.12),
            ('wood_light', 'honey', 'wood_light', 'cream')[i % 4], b=0.01)
        box('cabin inner right panel %d' % i, (CABIN_X1 - 0.22, y, mid), (0.04, w - 0.012, h - 0.12),
            ('honey', 'wood_light', 'cream', 'wood_light')[i % 4], b=0.01)


def build_cabin_front():
    part('cabin_front')
    y = FRONT_Y + 0.10
    t = 0.20
    mid = (DECK + ROOF_BOTTOM) / 2
    # 正面板：门洞 0.8×1.5、窗洞 1.1×1.0；由上下左右墙板块围成真实开口。
    door_l, door_r = DOOR_X - DOOR_W / 2, DOOR_X + DOOR_W / 2
    door_t = DECK + DOOR_H
    win_l, win_r = WIN_X - WIN_W / 2, WIN_X + WIN_W / 2
    win_t = WIN_SILL + WIN_H
    box('cabin front pier left', ((CABIN_X0 + door_l) / 2, y, mid), (door_l - CABIN_X0, t, ROOF_BOTTOM - DECK), 'wood', b=0.02)
    box('cabin front pier mid', ((door_r + win_l) / 2, y, mid), (win_l - door_r, t, ROOF_BOTTOM - DECK), 'wood_light', b=0.02)
    box('cabin front pier right', ((win_r + CABIN_X1) / 2, y, mid), (CABIN_X1 - win_r, t, ROOF_BOTTOM - DECK), 'wood_mid', b=0.02)
    box('cabin front door head', (DOOR_X, y, (door_t + ROOF_BOTTOM) / 2), (DOOR_W, t, ROOF_BOTTOM - door_t), 'wood', b=0.02)
    box('cabin front window sill wall', (WIN_X, y, (DECK + WIN_SILL) / 2), (WIN_W, t, WIN_SILL - DECK), 'wood_light', b=0.02)
    box('cabin front window head', (WIN_X, y, (win_t + ROOF_BOTTOM) / 2), (WIN_W, t, ROOF_BOTTOM - win_t), 'wood', b=0.02)
    # 橙白相间的下护墙（参考图右侧船舱下部的横条）
    for k in range(4):
        box('cabin front wainscot %d' % k, ((door_r + CABIN_X1) / 2, y - 0.12, DECK + 0.16 + k * 0.22),
            (CABIN_X1 - door_r - 0.04, 0.05, 0.19), ('coral', 'cream', 'peach', 'cream')[k], b=0.012)
    # 转角柱
    for k, x in enumerate([CABIN_X0 + 0.02, CABIN_X1 - 0.02]):
        box('cabin front corner post %d' % k, (x, y - 0.06, mid), (0.24, 0.16, ROOF_BOTTOM - DECK),
            ('bark', 'wood_dark')[k], b=0.03)


def build_cabin_door():
    part('cabin_door')
    y = FRONT_Y + 0.04
    # 门框：外凸单段倒角，包住 0.8×1.5 净门洞。
    frame = 0.12
    for k, x in enumerate([DOOR_X - DOOR_W / 2 - frame / 2, DOOR_X + DOOR_W / 2 + frame / 2]):
        box('door jamb %d' % k, (x, y, DECK + DOOR_H / 2 + frame / 2), (frame, 0.16, DOOR_H + frame), 'bark', b=0.03)
    box('door lintel', (DOOR_X, y, DECK + DOOR_H + frame / 2), (DOOR_W + frame * 2, 0.16, frame), 'wood_dark', b=0.03)
    box('door threshold', (DOOR_X, y, DECK + 0.03), (DOOR_W + frame * 2, 0.18, 0.06), 'wood_mid', b=0.02)
    # 拱形门楣饰板（参考图的拱顶门）
    for k in range(7):
        a = pi * (k + 0.5) / 7
        x = DOOR_X - cos(a) * (DOOR_W / 2 + frame * 0.5)
        z = DECK + DOOR_H + frame + sin(a) * 0.16
        box('door arch segment %d' % k, (x, y, z), (0.20, 0.14, 0.16), ('wood_dark', 'bark')[k % 2], b=0.03,
            rot=(0, -(pi / 2 - a), 0))
    # 门扇（半开，绕铰链向外 25°）
    leaf_w, leaf_t = DOOR_W - 0.04, 0.06
    hx = DOOR_X - DOOR_W / 2 + 0.02
    ang = -0.44
    cx = hx + cos(ang) * leaf_w / 2
    cy = y - 0.06 + sin(ang) * leaf_w / 2 * -1
    box('door leaf', (cx, cy, DECK + DOOR_H / 2), (leaf_w, leaf_t, DOOR_H - 0.04), 'wood', b=0.025, rot=(0, 0, ang))
    box('door leaf panel lower', (cx, cy, DECK + 0.42), (leaf_w - 0.16, leaf_t + 0.03, 0.55), 'wood_light', b=0.02, rot=(0, 0, ang))
    # 圆舷窗
    px = hx + cos(ang) * leaf_w * 0.55
    py = y - 0.06 + sin(ang) * leaf_w * 0.55 * -1
    for s in (-1, 1):
        ring = [(px + cos(tau * i / 16) * 0.19, py + s * 0.045, DECK + 1.05 + sin(tau * i / 16) * 0.19) for i in range(17)]
        tube('door porthole rim %d' % s, ring, 0.03, 'steel', 'Metal', sides=8)
    oval('door porthole glass', (px, py, DECK + 1.05), (0.17, 0.02, 0.17), 'ice', 'Gloss', rot=(0, 0, ang))
    # 门把
    oval('door handle', (hx + cos(ang) * (leaf_w - 0.10), y - 0.11 + sin(ang) * (leaf_w - 0.10) * -1, DECK + 0.80),
         (0.05, 0.04, 0.05), 'gold', 'Metal')


def build_cabin_window():
    part('cabin_window')
    y = FRONT_Y + 0.06
    win_l, win_r = WIN_X - WIN_W / 2, WIN_X + WIN_W / 2
    win_t = WIN_SILL + WIN_H
    mid = WIN_SILL + WIN_H / 2
    f = 0.09
    for k, x in enumerate([win_l - f / 2, win_r + f / 2]):
        box('window jamb %d' % k, (x, y, mid), (f, 0.16, WIN_H + f * 2), 'bark', b=0.025)
    box('window head', (WIN_X, y, win_t + f / 2), (WIN_W + f * 2, 0.16, f), 'wood_dark', b=0.025)
    box('window sill board', (WIN_X, y - 0.05, WIN_SILL - 0.04), (WIN_W + f * 2 + 0.08, 0.22, 0.08), 'wood_mid', b=0.025)
    # 圆角窗套（参考图卧室窗的圆角边框）
    for k in range(4):
        a = tau * k / 4 + tau / 8
        box('window corner block %d' % k, (WIN_X + cos(a) * (WIN_W / 2 + f * 0.4), y, mid + sin(a) * (WIN_H / 2 + f * 0.4)),
            (f * 1.5, 0.15, f * 1.5), 'wood_light', b=0.03, rot=(0, -a, 0))
    box('window glass', (WIN_X, y + 0.02, mid), (WIN_W, 0.04, WIN_H), 'sky', b=0.0, mat='Gloss')
    box('window mullion', (WIN_X, y, mid), (0.06, 0.07, WIN_H), 'bark', b=0.015)
    box('window transom', (WIN_X, y, mid + 0.18), (WIN_W, 0.07, 0.06), 'bark', b=0.015)


def build_roof_slab():
    part('roof_slab')
    # 屋顶板：厚 0.2，底 z=3.2、顶 z=3.4，外沿单段外凸倒角。
    box('roof slab core', ((ROOF_X0 + ROOF_X1) / 2, (ROOF_Y0 + ROOF_Y1) / 2, (ROOF_BOTTOM + ROOF_TOP) / 2),
        (ROOF_X1 - ROOF_X0, ROOF_Y1 - ROOF_Y0, 0.20), 'wood_mid', b=0.035)
    # 屋面铺板
    n = 22
    w = (ROOF_X1 - ROOF_X0 - 0.08) / n
    for i in range(n):
        x = ROOF_X0 + 0.04 + w * (i + 0.5)
        box('roof plank %02d' % i, (x, (ROOF_Y0 + ROOF_Y1) / 2, ROOF_TOP + 0.02),
            (w - 0.012, ROOF_Y1 - ROOF_Y0 - 0.06, 0.05),
            ('wood', 'wood_light', 'wood_mid', 'honey')[i % 4], b=0.012)
    # 檐口梁与橙色封檐
    box('roof front fascia', ((ROOF_X0 + ROOF_X1) / 2, ROOF_Y0 - 0.03, ROOF_BOTTOM + 0.12),
        (ROOF_X1 - ROOF_X0 + 0.06, 0.10, 0.26), 'bark', b=0.03)
    box('roof front fascia trim', ((ROOF_X0 + ROOF_X1) / 2, ROOF_Y0 - 0.09, ROOF_BOTTOM + 0.06),
        (ROOF_X1 - ROOF_X0 + 0.02, 0.05, 0.12), 'coral', b=0.02)
    for k, x in enumerate([ROOF_X0 - 0.03, ROOF_X1 + 0.03]):
        box('roof side fascia %d' % k, (x, (ROOF_Y0 + ROOF_Y1) / 2, ROOF_BOTTOM + 0.12),
            (0.10, ROOF_Y1 - ROOF_Y0, 0.26), ('wood_dark', 'bark')[k], b=0.03)
    # 屋顶板下的挑梁（承托屋檐）
    for k in range(7):
        x = ROOF_X0 + 0.35 + k * (ROOF_X1 - ROOF_X0 - 0.7) / 6
        box('roof joist %d' % k, (x, (ROOF_Y0 + ROOF_Y1) / 2, ROOF_BOTTOM - 0.07),
            (0.16, ROOF_Y1 - ROOF_Y0 - 0.1, 0.14), ('wood_dark', 'bark')[k % 2], b=0.02)
    # 舱体与背墙的承重柱（0.5 方柱）
    for k, (x, y) in enumerate([(ROOF_X0 + 0.25, FRONT_Y + 0.12), (BAR_X1 + 0.30, FRONT_Y + 0.12)]):
        box('roof front column %d' % k, (x, y, (DECK + ROOF_BOTTOM) / 2), (0.5, 0.5, ROOF_BOTTOM - DECK),
            ('bark', 'wood_dark')[k], b=0.035)
