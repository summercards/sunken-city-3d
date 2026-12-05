# 甲板与舱内陈设：吧凳、边桌、船头长凳、咖啡机、磨豆机、手冲壶、蛋糕台、豆罐、吸管杯、抹布、吊杯、货架、咖啡豆袋、吊灯、灯笼、床、床头灯、挂画、净水器。
from math import sin, cos, pi, tau

DECK = 0.90
COUNTER = 1.80
FRONT_Y = -0.55
BAR_X0, BAR_X1 = -1.90, 1.00
CABIN_X0, CABIN_X1 = 1.70, 4.30
ROOF_BOTTOM = 3.20
BACK_Y = 1.75


def build_bar_stool():
    part('bar_stool')
    # 吧凳：十字底座 + 立柱 + 橙色圆垫（参考图四只橙垫凳）。
    for k in range(4):
        a = tau * k / 4 + tau / 8
        box('stool base arm %d' % k, (cos(a) * 0.16, sin(a) * 0.16, 0.03), (0.32, 0.07, 0.06), 'steel', b=0.015, rot=(0, 0, a), mat='Metal')
    cyl('stool column', (0, 0, 0.05), 0.05, 0.50, 'slate', 'Metal', sides=10)
    cyl('stool column collar', (0, 0, 0.30), 0.075, 0.06, 'gray', 'Metal', sides=10)
    cyl('stool seat pan', (0, 0, 0.55), 0.24, 0.05, 'wood_dark', sides=14)
    cyl('stool seat cushion', (0, 0, 0.60), 0.25, 0.09, 'coral', sides=14)
    oval('stool seat crown', (0, 0, 0.69), (0.25, 0.25, 0.03), 'peach')
    # Keep the ring circular and give the chibi seated legs an actual footrest.
    radius,height = (.32,.47) if LAYOUT else (.15,.22)
    tube('stool foot ring', [(cos(tau * i / 16) * radius, sin(tau * i / 16) * radius, height) for i in range(17)], 0.025, 'steel', 'Metal', sides=8)
    if LAYOUT:
        for i in range(4):
            a=tau*i/4
            tube('stool foot spoke %d'%i,[(0,0,height),(cos(a)*radius,sin(a)*radius,height)],.022,'slate','Metal',sides=6)


def build_side_table():
    part('side_table')
    # 圆边桌：独脚 + 圆桌面 + 咖啡杯与小花（参考图左前）。
    cyl('side table foot', (0, 0, 0), 0.22, 0.05, 'wood_dark', sides=12)
    cyl('side table leg', (0, 0, 0.05), 0.06, 0.62, 'wood_mid', sides=10)
    cyl('side table top', (0, 0, 0.67), 0.42, 0.07, 'honey', sides=16)
    cyl('side table top rim', (0, 0, 0.69), 0.44, 0.04, 'wood_light', sides=16)
    # 咖啡杯
    cyl('side table cup', (0.12, -0.10, 0.74), 0.08, 0.09, 'cream', sides=10)
    cyl('side table saucer', (0.12, -0.10, 0.735), 0.13, 0.02, 'white', sides=12)
    tube('side table cup handle', [(0.20, -0.10, 0.76), (0.25, -0.10, 0.79), (0.20, -0.10, 0.82)], 0.015, 'cream', sides=6)
    # 小花盆
    cyl('side table pot', (-0.14, 0.08, 0.74), 0.08, 0.10, 'seafoam', sides=10)
    for k in range(5):
        a = tau * k / 5
        oval('side table leaf %d' % k, (-0.14 + cos(a) * 0.07, 0.08 + sin(a) * 0.07, 0.87), (0.06, 0.04, 0.03), ('leaf', 'leaf_mid', 'lime')[k % 3], rot=(0, 0, a))
    oval('side table bloom', (-0.14, 0.08, 0.92), (0.05, 0.05, 0.04), 'butter')


def build_bow_bench():
    part('bow_bench')
    # 船头长凳：橙垫木凳（参考图左侧船头的两段橙垫）。
    box('bow bench seat plank', (0, 0, 0.36), (1.20, 0.42, 0.08), 'wood', b=0.025)
    box('bow bench cushion a', (-0.30, 0, 0.44), (0.56, 0.40, 0.10), 'coral', b=0.03)
    box('bow bench cushion b', (0.30, 0, 0.44), (0.56, 0.40, 0.10), 'peach', b=0.03)
    for k, x in enumerate((-0.50, 0.50)):
        box('bow bench leg %d' % k, (x, 0, 0.16), (0.12, 0.38, 0.32), ('wood_dark', 'bark')[k], b=0.025)
    box('bow bench stretcher', (0, 0, 0.14), (1.00, 0.08, 0.08), 'wood_mid', b=0.02)


def build_espresso_machine():
    part('espresso_machine')
    # 咖啡机：橙白机身 + 冲煮头 + 蒸汽棒 + 暖杯架（参考图吧台左侧）。
    box('machine body', (0, 0, 0.22), (0.62, 0.42, 0.40), 'coral', b=0.04)
    box('machine top plate', (0, 0, 0.44), (0.64, 0.44, 0.06), 'steel', b=0.02, mat='Metal')
    box('machine front panel', (0, -0.215, 0.26), (0.56, 0.03, 0.22), 'cream', b=0.015)
    box('machine drip tray', (0, -0.26, 0.05), (0.60, 0.18, 0.06), 'gray', b=0.02, mat='Metal')
    box('machine base', (0, 0, 0.02), (0.64, 0.46, 0.05), 'slate', b=0.02, mat='Metal')
    for k, x in enumerate((-0.17, 0.17)):
        cyl('machine group head %d' % k, (x, -0.24, 0.24), 0.06, 0.08, 'steel', 'Metal', sides=10)
        tube('machine portafilter %d' % k, [(x, -0.26, 0.25), (x, -0.40, 0.25)], 0.022, 'rubber', sides=8)
        cyl('machine cup %d' % k, (x, -0.26, 0.08), 0.05, 0.07, 'white', sides=10)
    for k, x in enumerate((-0.24, -0.08, 0.08, 0.24)):
        oval('machine knob %d' % k, (x, -0.24, 0.37), (0.03, 0.02, 0.03), ('slate', 'gold')[k % 2], 'Metal')
    tube('machine steam wand', [(0.30, -0.20, 0.36), (0.36, -0.28, 0.26), (0.34, -0.30, 0.10)], 0.018, 'steel', 'Metal', sides=6)
    # 顶部暖杯：四只白杯
    for k in range(4):
        x = -0.21 + k * 0.14
        cyl('machine warm cup %d' % k, (x, 0.02, 0.47), 0.055, 0.09, ('white', 'cream')[k % 2], sides=10)
    tube('machine cup rail', [(-0.30, 0.16, 0.47), (-0.30, 0.16, 0.56), (0.30, 0.16, 0.56), (0.30, 0.16, 0.47)], 0.012, 'steel', 'Metal', sides=6)


def build_bean_grinder():
    part('bean_grinder')
    # 磨豆机：深色机身 + 透明豆仓（参考图咖啡机右侧）。
    box('grinder base', (0, 0, 0.12), (0.24, 0.28, 0.24), 'slate', b=0.03, mat='Metal')
    box('grinder front', (0, -0.145, 0.14), (0.20, 0.02, 0.18), 'steel', b=0.01, mat='Metal')
    oval('grinder dial', (0, -0.16, 0.16), (0.05, 0.02, 0.05), 'gold', 'Metal')
    cyl('grinder collar', (0, 0, 0.24), 0.09, 0.06, 'gray', 'Metal', sides=12)
    tube('grinder hopper', [(0, 0, 0.30), (0, 0, 0.56)], 0.10, 'ice', 'Gloss', taper=-0.5, sides=12)
    oval('grinder hopper lid', (0, 0, 0.57), (0.12, 0.12, 0.02), 'slate', 'Metal')
    oval('grinder beans', (0, 0, 0.40), (0.09, 0.09, 0.08), 'bark')
    tube('grinder chute', [(0, -0.14, 0.20), (0, -0.22, 0.12)], 0.03, 'steel', 'Metal', sides=6)


def build_pour_over():
    part('pour_over')
    # 手冲壶 + 滤杯 + 分享壶（参考图咖啡师手里的壶与台面）。
    tube('kettle body', [(0, 0, 0.0), (0, 0, 0.06), (0, 0, 0.16), (0, 0, 0.20)], 0.085, 'steel', 'Metal', taper=0.25, sides=12)
    cyl('kettle lid', (0, 0, 0.20), 0.06, 0.02, 'slate', 'Metal', sides=10)
    oval('kettle lid knob', (0, 0, 0.24), (0.025, 0.025, 0.02), 'rubber')
    tube('kettle spout', [(0.07, 0, 0.06), (0.16, 0, 0.12), (0.20, 0, 0.19)], 0.016, 'steel', 'Metal', sides=6)
    tube('kettle handle', [(-0.08, 0, 0.17), (-0.16, 0, 0.15), (-0.16, 0, 0.05), (-0.08, 0, 0.04)], 0.016, 'rubber', sides=6)
    # 滤杯与分享壶
    tube('dripper cone', [(0.34, 0, 0.12), (0.34, 0, 0.24)], 0.05, 'white', taper=-0.9, sides=10)
    box('dripper plate', (0.34, 0, 0.115), (0.16, 0.14, 0.02), 'wood_light', b=0.008)
    tube('server jug', [(0.34, 0, 0.0), (0.34, 0, 0.10)], 0.06, 'ice', 'Gloss', taper=0.2, sides=10)
    oval('server coffee', (0.34, 0, 0.04), (0.055, 0.055, 0.03), 'bark')


def build_cake_stand():
    part('cake_stand')
    # 蛋糕台：高脚木台 + 玻璃罩 + 纸杯蛋糕（参考图吧台右侧）。
    cyl('cake stand foot', (0, 0, 0), 0.14, 0.04, 'wood_dark', sides=12)
    cyl('cake stand stem', (0, 0, 0.04), 0.04, 0.10, 'wood_mid', sides=10)
    cyl('cake stand plate', (0, 0, 0.14), 0.24, 0.04, 'honey', sides=16)
    for k in range(4):
        a = tau * k / 4 + 0.4
        x, y = cos(a) * 0.11, sin(a) * 0.11
        cyl('cupcake liner %d' % k, (x, y, 0.18), 0.05, 0.06, ('peach', 'butter', 'cream', 'pink_light')[k], sides=10, taper=0.25)
        oval('cupcake top %d' % k, (x, y, 0.25), (0.06, 0.06, 0.035), ('coral', 'gold', 'cream', 'pink')[k])
        oval('cupcake cherry %d' % k, (x, y, 0.29), (0.02, 0.02, 0.02), 'red')
    # 玻璃罩：穹顶 + 顶钮
    tube('cake dome', [(0, 0, 0.18), (0, 0, 0.32), (0, 0, 0.40)], 0.22, 'ice', 'Gloss', taper=0.75, sides=16)
    oval('cake dome knob', (0, 0, 0.42), (0.03, 0.03, 0.03), 'gold', 'Metal')


def build_bean_jar():
    part('bean_jar')
    # 两只玻璃豆罐（参考图吧台上的两只罐子）。
    for k, x in enumerate((-0.16, 0.16)):
        cyl('bean jar glass %d' % k, (x, 0, 0), 0.10, 0.22, 'ice', 'Gloss', sides=12)
        cyl('bean jar content %d' % k, (x, 0, 0.01), 0.09, 0.15, ('bark', 'darkwood')[k], sides=12)
        cyl('bean jar lid %d' % k, (x, 0, 0.22), 0.105, 0.04, ('wood_light', 'honey')[k], sides=12)
        oval('bean jar knob %d' % k, (x, 0, 0.27), (0.03, 0.03, 0.02), ('coral', 'wood')[k])


def build_straw_cup():
    part('straw_cup')
    # 吸管杯 + 一把吸管（参考图蛋糕台右侧）。
    cyl('straw cup body', (0, 0, 0), 0.06, 0.13, 'cream', sides=10, taper=0.15)
    cyl('straw cup rim', (0, 0, 0.13), 0.065, 0.015, 'coral', sides=10)
    for k in range(7):
        a = tau * k / 7
        tube('straw %d' % k, [(cos(a) * 0.025, sin(a) * 0.025, 0.04), (cos(a) * 0.045, sin(a) * 0.045, 0.22 + 0.02 * (k % 2))],
             0.008, ('butter', 'coral', 'cream', 'peach')[k % 4], sides=5)


def build_counter_towel():
    part('counter_towel')
    # 条纹抹布：橙白相间，搭在吧台前沿（参考图吧台正中）。
    for s in range(5):
        x0 = -0.25 + s * 0.10
        col = ('coral', 'cream')[s % 2]
        grid = []
        for j in range(7):
            t = j / 6
            row = []
            for i in range(3):
                u = i / 2
                x = x0 + u * 0.10
                if t < 0.4:
                    y = 0.18 - t * 0.45
                    z = 0.02
                else:
                    y = 0.0
                    z = 0.02 - (t - 0.4) * 0.62
                row.append((x, y - 0.012 * sin(u * pi), z))
            grid.append(row)
        sheet('towel stripe %d' % s, grid, 0.02, col)


def build_hanging_cups():
    part('hanging_cups')
    # 吊杯：吧台上方挂杆 + 三只白杯（参考图左上）。
    tube('cup rail', [(-0.34, 0, 0.36), (0.34, 0, 0.36)], 0.015, 'steel', 'Metal', sides=6)
    for s in (-1, 1):
        tube('cup rail hanger %d' % s, [(s * 0.30, 0, 0.36), (s * 0.30, 0, 0.52)], 0.012, 'steel', 'Metal', sides=6)
    for k, x in enumerate((-0.22, 0.0, 0.22)):
        tube('cup hook %d' % k, [(x, 0, 0.36), (x, 0, 0.30)], 0.008, 'steel', 'Metal', sides=5)
        cyl('hanging cup %d' % k, (x, 0, 0.20), 0.065, 0.10, ('white', 'cream', 'white')[k], sides=10)
        tube('hanging cup handle %d' % k, [(x + 0.06, 0, 0.28), (x + 0.11, 0, 0.25), (x + 0.06, 0, 0.22)], 0.012, 'cream', sides=5)


def build_shelf_jars():
    part('shelf_jars')
    # 背墙货架：两层搁板 + 一排罐子（参考图吧台后方）。
    for k, z in enumerate((0.0, 0.30)):
        box('shelf board %d' % k, (0, 0, z), (1.50, 0.26, 0.05), ('wood_light', 'honey')[k], b=0.015)
        box('shelf lip %d' % k, (0, -0.12, z + 0.04), (1.50, 0.03, 0.06), ('wood', 'wood_mid')[k], b=0.01)
    for s in (-1, 1):
        box('shelf bracket %d' % s, (s * 0.66, 0.04, -0.08), (0.06, 0.20, 0.18), 'bark', b=0.015)
    cols = ['ice', 'cream', 'peach', 'honey', 'coral', 'seafoam', 'butter']
    for k in range(7):
        x = -0.60 + k * 0.20
        h = 0.16 + 0.04 * (k % 3)
        cyl('shelf jar %d' % k, (x, 0, 0.025), 0.065, h, cols[k], 'Gloss' if k % 2 == 0 else 'Matte', sides=10)
        cyl('shelf jar lid %d' % k, (x, 0, 0.025 + h), 0.07, 0.03, ('wood_light', 'wood', 'honey')[k % 3], sides=10)
    for k in range(4):
        x = -0.45 + k * 0.30
        cyl('shelf bottle %d' % k, (x, 0, 0.325), 0.05, 0.20, ('wood_dark', 'bark', 'wood_mid', 'wood_dark')[k], sides=10)
        cyl('shelf bottle neck %d' % k, (x, 0, 0.525), 0.02, 0.06, ('cream', 'honey')[k % 2], sides=8)


def build_coffee_bags():
    part('coffee_bags')
    # 咖啡豆袋：两只麻布袋 + 咖啡豆徽标（参考图吧台上方）。
    for k, x in enumerate((-0.24, 0.24)):
        box('bean sack body %d' % k, (x, 0, 0.19), (0.34, 0.26, 0.36), ('cream', 'sand')[k], b=0.05, rho=0.10)
        box('bean sack neck %d' % k, (x, 0, 0.42), (0.20, 0.14, 0.10), ('sand', 'plaster')[k], b=0.03)
        tube('bean sack tie %d' % k, [(x - 0.12, -0.08, 0.40), (x + 0.12, -0.08, 0.40)], 0.018, ('sand', 'coral')[k], sides=6)
        box('bean sack top fold %d' % k, (x, 0, 0.49), (0.26, 0.16, 0.05), ('plaster', 'cream')[k], b=0.02)
        oval('bean sack mark %d' % k, (x, -0.14, 0.20), (0.07, 0.02, 0.09), 'bark')
        oval('bean sack mark crease %d' % k, (x, -0.15, 0.20), (0.015, 0.02, 0.08), ('cream', 'sand')[k])


def build_pendant_lamp():
    part('pendant_lamp')
    # 吊灯：伞形金属灯罩 + 发光灯泡（参考图顶棚下）。
    cyl('pendant cord', (0, 0, 0.30), 0.012, 0.40, 'rubber', sides=6)
    tube('pendant shade', [(0, 0, 0.30), (0, 0, 0.24), (0, 0, 0.14), (0, 0, 0.10)], 0.06, 'slate', 'Metal', taper=-2.2, sides=14)
    oval('pendant bulb | emission', (0, 0, 0.11), (0.07, 0.07, 0.06), 'butter', 'Emission')
    cyl('pendant socket', (0, 0, 0.28), 0.03, 0.04, 'gold', 'Metal', sides=8)


def build_lantern():
    part('lantern')
    # 灯笼：船头吊灯臂上的挂灯（参考图左上角）。尺寸按参考图加大，玻璃罩整体发光。
    # 原点 = 顶部吊环，摆放时挂在吊灯臂末端正下方。
    tube('lantern hanger', [(0, 0, 0.16), (0, 0, 0.04)], 0.016, 'steel', 'Metal', sides=6)
    tube('lantern top cap', [(0, 0, 0.0), (0, 0, -0.10)], 0.075, 'slate', 'Metal', taper=-1.4, sides=12)
    cyl('lantern top plate', (0, 0, -0.10), 0.16, 0.03, 'slate', 'Metal', sides=12)
    for k in range(6):
        a = tau * k / 6
        tube('lantern cage bar %d' % k, [(cos(a) * 0.135, sin(a) * 0.135, -0.10), (cos(a) * 0.135, sin(a) * 0.135, -0.42)], 0.014, 'rubber', sides=6)
    cyl('lantern bottom plate', (0, 0, -0.45), 0.16, 0.03, 'slate', 'Metal', sides=12)
    oval('lantern glass | emission', (0, 0, -0.26), (0.115, 0.115, 0.15), 'butter', 'Emission')
    oval('lantern finial', (0, 0, 0.07), (0.035, 0.035, 0.04), 'gold', 'Metal')


def build_bed():
    part('bed')
    # 舱内床铺：床架 + 床垫 + 条纹被 + 枕头（参考图右侧卧室）。
    box('bed frame', (0, 0, 0.16), (1.50, 1.05, 0.24), 'wood_mid', b=0.03)
    box('bed headboard', (-0.78, 0, 0.48), (0.10, 1.09, 0.70), 'wood_dark', b=0.03)
    box('bed footboard', (0.78, 0, 0.34), (0.08, 1.09, 0.44), 'wood', b=0.03)
    box('bed mattress', (0, 0, 0.36), (1.46, 0.99, 0.16), 'cream', b=0.04)
    # 条纹被：橙白相间
    for s in range(6):
        x0 = -0.30 + s * 0.17
        grid = []
        for j in range(6):
            t = j / 5
            row = []
            for i in range(3):
                u = i / 2
                x = x0 + u * 0.17
                y = -0.50 + t * 1.00
                z = 0.46 + 0.03 * sin(pi * t) - 0.06 * (1 if j == 0 or j == 5 else 0)
                row.append((x, y, z))
            grid.append(row)
        sheet('bed quilt stripe %d' % s, grid, 0.04, ('coral', 'cream')[s % 2])
    box('bed pillow a', (-0.52, -0.22, 0.50), (0.34, 0.40, 0.12), 'white', b=0.04)
    box('bed pillow b', (-0.52, 0.24, 0.50), (0.34, 0.40, 0.12), 'cream', b=0.04)
    box('bed blanket fold', (-0.30, 0, 0.50), (0.16, 0.96, 0.08), 'peach', b=0.03)


def build_bedside_lamp():
    part('bedside_lamp')
    # 床头灯：木底座 + 发光灯罩（参考图卧室内的暖灯）。
    box('bedside lamp base', (0, 0, 0.04), (0.16, 0.16, 0.08), 'wood_dark', b=0.02)
    cyl('bedside lamp stem', (0, 0, 0.08), 0.02, 0.16, 'gold', 'Metal', sides=8)
    tube('bedside lamp shade | emission', [(0, 0, 0.22), (0, 0, 0.38)], 0.09, 'butter', 'Emission', taper=0.35, sides=12)
    oval('bedside lamp cap', (0, 0, 0.39), (0.04, 0.04, 0.02), 'gold', 'Metal')


def build_wall_frame():
    part('wall_frame')
    # 挂画：木框 + 画心（参考图卧室墙上的画）。
    box('wall frame border', (0, 0, 0), (0.62, 0.05, 0.44), 'wood_dark', b=0.02)
    box('wall frame canvas', (0, -0.02, 0), (0.52, 0.03, 0.34), 'cream', b=0.01)
    box('wall frame hill a', (-0.10, -0.035, -0.06), (0.26, 0.02, 0.14), 'leaf', b=0.01)
    box('wall frame hill b', (0.12, -0.035, -0.09), (0.24, 0.02, 0.10), 'leaf_dark', b=0.01)
    oval('wall frame sun', (0.10, -0.035, 0.08), (0.05, 0.015, 0.05), 'gold')


def build_water_purifier():
    part('water_purifier')
    # 净水设备：控制箱 + 压力罐 + 三只滤芯（参考图右下）。
    # 第四轮用户要求「挪到船外面来悬挂」：本体不再放在甲板上，改挂到船尾横梁外侧。
    # 组件预算 50 已满，所以吊具（托架 / 吊带 / 吊环 / 背板）并进本组件，不新增组件。
    # 本体仍按「正面 -Y」建模，摆放时由 house.py 绕 Z 转 +90° 让正面朝船外（+X）。
    box('purifier cabinet', (0, 0, 0.30), (0.52, 0.36, 0.56), 'lightgray', b=0.04, mat='Metal')
    box('purifier screen', (-0.05, -0.185, 0.40), (0.24, 0.02, 0.18), 'sky', b=0.01, mat='Gloss')
    oval('purifier screen drop', (-0.05, -0.20, 0.40), (0.05, 0.015, 0.07), 'white', 'Gloss')
    for k, x in enumerate((-0.14, -0.02, 0.10)):
        oval('purifier button %d' % k, (x, -0.19, 0.20), (0.03, 0.02, 0.03), ('lime', 'coral', 'leaf')[k], 'Gloss')
    # 压力罐
    cyl('purifier tank', (0.52, 0.02, 0.10), 0.22, 0.62, 'silver', 'Metal', sides=14)
    oval('purifier tank dome', (0.52, 0.02, 0.72), (0.22, 0.22, 0.10), 'lightgray', 'Metal')
    cyl('purifier tank neck', (0.52, 0.02, 0.80), 0.06, 0.10, 'steel', 'Metal', sides=10)
    oval('purifier tank mark', (0.52, -0.21, 0.44), (0.09, 0.02, 0.11), 'aqua', 'Gloss')
    # 连接管
    tube('purifier pipe', [(0.26, 0, 0.50), (0.36, 0, 0.56), (0.52, 0.02, 0.86)], 0.03, 'steel', 'Metal', sides=8)
    # 三只滤芯
    for k, x in enumerate((-0.16, 0.0, 0.16)):
        cyl('purifier filter %d' % k, (x, -0.30, 0.0), 0.06, 0.26, 'sky', 'Gloss', sides=10)
        cyl('purifier filter cap %d' % k, (x, -0.30, 0.26), 0.065, 0.05, 'slate', 'Metal', sides=10)
    # 船外悬挂：背板贴在船尾横梁外表面，底下托架托住整机，两根吊带从托架绕到上方吊环。
    # 背板在 +Y 侧（贴船尾），正面滤芯在 -Y 侧（朝船外）。
    box('purifier mount plate', (0.13, 0.215, 0.46), (0.96, 0.05, 0.86), 'slate', b=0.015, mat='Metal')
    box('purifier mount bracket low', (0.13, 0.02, -0.03), (0.94, 0.42, 0.06), 'wood_dark', b=0.02)
    for k, x in enumerate((-0.20, 0.52)):
        box('purifier mount strap %d' % k, (x, 0.02, 0.50), (0.07, 0.46, 0.05), 'sand', b=0.012)
        box('purifier mount upright %d' % k, (x, 0.215, 0.52), (0.07, 0.05, 1.06), 'wood_dark', b=0.012)
        oval('purifier mount eye %d' % k, (x, 0.215, 1.07), (0.06, 0.03, 0.06), 'steel', 'Metal')
