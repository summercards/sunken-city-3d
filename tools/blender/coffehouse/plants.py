# 屋顶咖啡园与花草：种植箱、咖啡树、木箱、豆袋、喷壶、藤蔓、盆栽。
# 花草与建筑分离（植物不焊进建筑或花盆）；不做草对象（游戏内刷）。
from math import sin, cos, pi, tau

ROOF_TOP = 3.40


def leaf_cluster(tag, cx, cy, cz, r, cols, n=6, seed=0):
    for k in range(n):
        a = tau * k / n + seed * 0.7
        rr = r * (0.55 + 0.25 * ((k * 3 + seed) % 3) / 2)
        oval('%s leaf %d' % (tag, k), (cx + cos(a) * rr * 0.6, cy + sin(a) * rr * 0.6, cz + 0.05 * ((k + seed) % 3)),
             (rr * 0.55, rr * 0.32, 0.05), cols[(k + seed) % len(cols)], rot=(0.25 * ((k % 3) - 1), 0.3 * ((k % 2) * 2 - 1), a))


def berry_cluster(tag, cx, cy, cz, r, n=5, seed=0):
    for k in range(n):
        a = tau * k / n + seed * 1.3
        oval('%s berry %d' % (tag, k), (cx + cos(a) * r, cy + sin(a) * r, cz - 0.03 * (k % 2)), (0.035, 0.035, 0.035),
             ('red', 'red_dark', 'coral')[k % 3])


PLANTER_W, PLANTER_D, PLANTER_H = 0.86, 0.52, 0.30
PLANTER_WALL = 0.05
PLANTER_SOIL_Z = 0.245         # 培养土面只比箱沿低 0.055，俯视与斜视都能看到成片深色土
PLANTER_SOIL_TOP = PLANTER_SOIL_Z + 0.03


def build_roof_planter_box():
    part('roof_planter_box')
    # 屋顶种植箱：敞口浅木箱（四壁 + 底板）+ 露出的培养土面 + 咖啡豆徽标。
    # 土面几乎齐箱沿（只低 0.055 m），箱沿压条做薄，保证俯视能看到整片深色培养土。
    w, d, h, t = PLANTER_W, PLANTER_D, PLANTER_H, PLANTER_WALL
    box('planter box bottom', (0, 0, 0.045), (w, d, 0.05), 'wood_dark', b=0.015)
    box('planter box wall front', (0, -d / 2 + t / 2, h / 2), (w, t, h), 'wood', b=0.02)
    box('planter box wall back', (0, d / 2 - t / 2, h / 2), (w, t, h), 'wood_light', b=0.02)
    for s in (-1, 1):
        box('planter box wall side %d' % s, (s * (w / 2 - t / 2), 0, h / 2), (t, d - 2 * t, h), ('wood_mid', 'wood')[s > 0], b=0.02)
    # 箱沿压条：四边各一条，盖住四壁接缝，只比壁顶高出 0.025。
    box('planter box rim front', (0, -d / 2 + t / 2, h + 0.012), (w + 0.04, t + 0.02, 0.03), 'wood_dark', b=0.01)
    box('planter box rim back', (0, d / 2 - t / 2, h + 0.012), (w + 0.04, t + 0.02, 0.03), 'wood_dark', b=0.01)
    for s in (-1, 1):
        box('planter box rim side %d' % s, (s * (w / 2 - t / 2), 0, h + 0.012), (t + 0.02, d - 2 * t, 0.03), 'bark', b=0.01)
    # 培养土：填满箱内直到接近箱沿，表面起伏成几处小土堆。
    box('planter box soil', (0, 0, PLANTER_SOIL_Z - 0.03), (w - 2 * t + 0.01, d - 2 * t + 0.01, 0.12), 'darkwood', b=0.01)
    for k, (x, y, r) in enumerate([(-0.26, -0.06, 0.11), (0.04, 0.07, 0.13), (0.27, -0.05, 0.10), (-0.05, -0.10, 0.09), (0.16, 0.09, 0.08)]):
        oval('planter box soil mound %d' % k, (x, y, PLANTER_SOIL_TOP - 0.005), (r, r * 0.85, 0.04), ('bark', 'wood_dark', 'darkwood')[k % 3])
    for k, x in enumerate((-0.28, 0.0, 0.28)):
        box('planter box strap %d' % k, (x, -d / 2 - 0.005, h / 2), (0.07, 0.03, h - 0.04), 'bark', b=0.01)
    oval('planter box bean mark', (0, -d / 2 - 0.02, h / 2), (0.09, 0.02, 0.10), 'cream')
    oval('planter box bean crease', (0, -d / 2 - 0.03, h / 2), (0.02, 0.02, 0.09), 'wood')
    for s in (-1, 1):
        box('planter box foot %d' % s, (s * 0.30, 0, 0.02), (0.14, d - 0.04, 0.04), 'wood_dark', b=0.012)


def build_coffee_bush():
    part('coffee_bush')
    # 咖啡树：主干 + 分层叶簇 + 咖啡果 + 白花（参考图屋顶的咖啡树）。
    # 原点在根颈，摆放时沉进培养土面以下 0.05 m，主干从土里长出而不是停在箱沿。
    tube('coffee trunk', [(0, 0, -0.05), (0.02, 0.01, 0.30), (-0.01, 0.02, 0.62)], 0.035, 'bark', taper=0.3, sides=8)
    for k in range(3):
        a = tau * k / 3 + 0.5
        tube('coffee branch %d' % k, [(0, 0, 0.34 + k * 0.09), (cos(a) * 0.16, sin(a) * 0.16, 0.52 + k * 0.09)], 0.02, 'bark', sides=6)
    leaf_cluster('coffee lower', 0, 0, 0.55, 0.34, ['leaf_dark', 'leaf_mid', 'forest'], n=7, seed=1)
    leaf_cluster('coffee upper', 0.03, 0.02, 0.78, 0.28, ['leaf', 'leaf_mid', 'leaf_dark'], n=6, seed=2)
    leaf_cluster('coffee top', -0.02, 0, 0.96, 0.20, ['leaf', 'lime', 'leaf_mid'], n=5, seed=3)
    berry_cluster('coffee fruit a', 0.14, -0.12, 0.58, 0.07, n=5, seed=1)
    berry_cluster('coffee fruit b', -0.12, 0.10, 0.74, 0.06, n=4, seed=2)
    for k in range(4):
        a = tau * k / 4 + 0.9
        oval('coffee flower %d' % k, (cos(a) * 0.13, sin(a) * 0.13, 0.88), (0.035, 0.035, 0.02), 'white')


def build_roof_crate():
    part('roof_crate')
    # 屋顶木箱：装咖啡果的浅箱（参考图屋顶右前）。
    box('roof crate body', (0, 0, 0.12), (0.58, 0.42, 0.24), 'wood_light', b=0.025)
    for k, z in enumerate((0.06, 0.18)):
        box('roof crate band %d' % k, (0, 0, z), (0.60, 0.44, 0.05), ('wood', 'wood_mid')[k], b=0.012)
    for s in (-1, 1):
        box('roof crate handle %d' % s, (s * 0.31, 0, 0.16), (0.04, 0.18, 0.05), 'bark', b=0.012)
    box('roof crate content', (0, 0, 0.22), (0.50, 0.34, 0.06), 'red', b=0.02)
    for k in range(8):
        a = tau * k / 8
        oval('roof crate berry %d' % k, (cos(a) * 0.15, sin(a) * 0.10, 0.26), (0.04, 0.04, 0.035), ('red', 'red_dark', 'coral')[k % 3])


def build_bean_sack():
    part('bean_sack')
    # 屋顶豆袋：麻布袋 + 咖啡豆徽标（参考图屋顶右前的大袋）。
    box('roof sack body', (0, 0, 0.20), (0.40, 0.30, 0.38), 'cream', b=0.06, rho=0.12)
    box('roof sack neck', (0, 0, 0.42), (0.24, 0.16, 0.10), 'sand', b=0.03)
    tube('roof sack tie', [(-0.14, -0.09, 0.40), (0.14, -0.09, 0.40)], 0.02, 'sand', sides=6)
    box('roof sack top', (0, 0, 0.49), (0.30, 0.18, 0.05), 'plaster', b=0.02)
    oval('roof sack bean mark', (0, -0.16, 0.20), (0.08, 0.02, 0.10), 'bark')
    oval('roof sack bean crease', (0, -0.17, 0.20), (0.018, 0.02, 0.09), 'cream')


def build_watering_can():
    part('watering_can')
    # 喷壶：金属壶身 + 长嘴 + 提手（参考图屋顶右上）。
    tube('watering can body', [(0, 0, 0.0), (0, 0, 0.22)], 0.12, 'silver', 'Metal', taper=0.15, sides=12)
    oval('watering can top', (0, 0, 0.23), (0.10, 0.10, 0.02), 'gray', 'Metal')
    tube('watering can spout', [(0.10, 0, 0.08), (0.26, 0, 0.20), (0.34, 0, 0.30)], 0.022, 'silver', 'Metal', sides=6)
    oval('watering can rose', (0.36, 0, 0.32), (0.05, 0.05, 0.03), 'gray', 'Metal', rot=(0, -0.6, 0))
    tube('watering can handle', [(-0.08, 0, 0.20), (-0.18, 0, 0.24), (-0.16, 0, 0.06), (-0.10, 0, 0.04)], 0.018, 'steel', 'Metal', sides=6)
    tube('watering can top handle', [(-0.06, 0, 0.24), (0, 0, 0.32), (0.06, 0, 0.24)], 0.015, 'steel', 'Metal', sides=6)


def build_vine_plant():
    part('vine_plant')
    # 藤蔓：背墙边垂挂的绿藤（参考图吧台右侧的绿藤）。
    for k in range(5):
        x = -0.22 + k * 0.11
        pts = [(x + 0.03 * sin(i * 1.3 + k), -0.02 - 0.02 * sin(i * 0.9), 0.0 - i * 0.13) for i in range(8)]
        tube('vine stem %d' % k, pts, 0.014, ('leaf_dark', 'forest', 'leaf_mid')[k % 3], sides=5)
        for i in range(1, 8):
            a = (i * 2.1 + k) % tau
            oval('vine leaf %d %d' % (k, i), (x + 0.03 * sin(i * 1.3 + k) + cos(a) * 0.05, -0.04, -i * 0.13 + 0.02 * sin(a)),
                 (0.06, 0.045, 0.02), ('leaf', 'leaf_mid', 'lime', 'leaf_dark')[(i + k) % 4], rot=(0.2, 0, a))


def build_potted_plant():
    part('potted_plant')
    # 盆栽：吧台左端的橙花盆栽（参考图左侧的小盆栽）。
    cyl('potted plant pot', (0, 0, 0), 0.13, 0.18, 'coral', sides=12, taper=0.2)
    cyl('potted plant rim', (0, 0, 0.17), 0.145, 0.03, 'peach', sides=12)
    cyl('potted plant soil', (0, 0, 0.18), 0.12, 0.02, 'darkwood', sides=12)
    leaf_cluster('potted plant', 0, 0, 0.34, 0.20, ['leaf', 'leaf_mid', 'lime'], n=6, seed=1)
    leaf_cluster('potted plant top', 0.01, 0, 0.46, 0.14, ['leaf', 'lime', 'leaf_mid'], n=5, seed=2)
    for k in range(4):
        a = tau * k / 4 + 0.4
        oval('potted plant bloom %d' % k, (cos(a) * 0.09, sin(a) * 0.09, 0.50), (0.04, 0.04, 0.03), ('gold', 'ochre', 'butter')[k % 3])
