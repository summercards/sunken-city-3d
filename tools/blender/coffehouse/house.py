# 场景搭建：母版初始化、实例摆位、相机灯光、三个装配场景。
import bpy
from math import pi
from mathutils import Vector, Euler

MASTER = '咖啡屋_组件母版'
STATIC = '咖啡屋_参考装配'
INTERIOR = '咖啡屋_室内剖视'
ANIMATION = '咖啡屋_组装动画'


def path(name, pts, radius, color, mat='Matte', sides=12):
    out = [Vector(pts[0])]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        a, b, c = Vector(a), Vector(b), Vector(c)
        d = min((a - b).length * .32, (c - b).length * .32, .135)
        p = b + (a - b).normalized() * d
        q = b + (c - b).normalized() * d
        out += [(1 - t) ** 2 * p + 2 * t * (1 - t) * b + t * t * q for t in (0, .125, .25, .375, .5, .625, .75, .875, 1)]
    out.append(Vector(pts[-1]))
    return tube(name, out, radius, color, mat, sides=sides)


def placement(scene, layers, items, animated=False):
    seq = 0
    for key, pos, rot, scale, phase, zone, delay in items:
        seq += 1
        if zone in ('hide',) and scene.name == INTERIOR:
            continue
        if zone == 'roof' and scene.name == INTERIOR:
            continue
        obj = bpy.data.objects.new(('BUILD ' if animated else '') + key + ' %03d' % seq, None)
        layers[zone].objects.link(obj)
        obj.instance_type = 'COLLECTION'
        obj.instance_collection = PARTS[key]
        obj.empty_display_size = .08
        obj['asset_key'] = key
        obj['instance_index'] = seq
        obj['phase'] = phase
        p = Vector((pos[0], pos[1], pos[2] + PARTS[key]['original_min_z'] * scale[2]))
        rz = Euler(rot)
        orig = Vector(scale)
        obj.location = p
        obj.rotation_euler = rz
        obj.scale = orig
        if animated:
            assembly_keyframes(scene, obj, p, rz, orig, phase, seq)


DECK = 0.90
COUNTER = 1.80
ROOF = 3.40


def arrangement():
    items = []

    def a(k, x, y, z, p, zone='structure', r=0, scale=(1, 1, 1), delay=0, tilt=(0, 0)):
        if LAYOUT:
            sx, sy, sz = LAYOUT['assembly_scale_xyz']
            x,y,z=x*sx,y*sy,z*sz
            if k in ('bar_stool','bow_bench','side_table'):
                z=LAYOUT['deck_surface_m']
            if k=='bar_stool':
                y=LAYOUT['seat']['stool_center_blender_y']
            if k in ('espresso_machine','bean_grinder','pour_over','cake_stand','bean_jar','straw_cup','counter_towel','potted_plant'):
                z=DECK*sz+(COUNTER-DECK)*LAYOUT['counter_height_scale']
        items.append((k, (x, y, z), (tilt[0], tilt[1], r), scale, p, zone, delay))

    # 0 基础：龙骨、船壳、甲板、登船踏台（按世界坐标建，z 一律 0）
    a('keel', 0, 0, 0, 0)
    a('hull_shell', 0, 0, 0, 0, delay=4)
    a('deck_floor', 0, 0, 0, 0, delay=9)
    a('boarding_platform', 0, 0, 0, 0, delay=14)
    # 1 骨架：背墙、吧台、舱体、舱门、舱窗、屋顶板
    a('back_wall', 0, 0, 0, 1)
    a('bar_counter', 0, 0, 0, 1, delay=5)
    a('cabin_shell', 0, 0, 0, 1, delay=9)
    a('cabin_front', 0, 0, 0, 1, 'hide', delay=13)
    a('cabin_door', 0, 0, 0, 1, 'hide', delay=16)
    a('cabin_window', 0, 0, 0, 1, 'hide', delay=19)
    a('roof_slab', 0, 0, 0, 2)
    # 2 屋面附属：顶棚、立柱、旗、护栏、木架、布幔、绳梯、护舷、排水、菜单、救生圈、网兜
    a('awning', 0, 0, 0, 3, 'hide', delay=3)
    a('awning_pole', 0, 0, 0, 2, delay=6)
    a('flag', 0, 0, 0, 3, delay=8)
    a('bow_rail', 0, 0, 0, 2, delay=10)
    a('roof_rail', 0, 0, 0, 3, delay=5)
    a('pergola_frame', 0, 0, 0, 3, delay=10)
    a('pergola_canopy', 0, 0, 0, 4, 'hide', delay=4)
    a('rope_ladder', 0, 0, 0, 2, delay=14)
    a('fender', 0, 0, 0, 2, delay=17)
    a('water_outlet', 0, 0, 0, 2, delay=20)
    a('menu_board', 0, 0, 0, 3, delay=13)
    a('life_ring', 0, 0, 0, 3, delay=16)
    a('net_bag', 0, 0, 0, 3, delay=19)
    # 3 甲板与舱内陈设：全部对齐网格、等距摆放，不加随机旋转（用户要求装饰工整）
    for k, x in enumerate((-1.20, -0.50, 0.20, 0.90)):
        a('bar_stool', x, -1.15, DECK, 4, 'furniture', delay=2 + k * 3)
    a('side_table', -1.85, -1.15, DECK, 4, 'furniture', delay=6)
    a('bow_bench', -3.35, -0.95, DECK, 4, 'furniture', delay=9)
    a('espresso_machine', -1.35, -0.25, COUNTER, 4, 'furniture', delay=4)
    a('bean_grinder', -0.72, -0.22, COUNTER, 4, 'furniture', delay=7)
    a('pour_over', -0.10, -0.30, COUNTER, 4, 'furniture', delay=10)
    a('cake_stand', 0.55, -0.30, COUNTER, 4, 'furniture', delay=13)
    a('bean_jar', -0.62, -0.68, COUNTER, 4, 'furniture', delay=15)
    a('straw_cup', 0.92, -0.20, COUNTER, 4, 'furniture', delay=17)
    a('counter_towel', -0.45, -0.80, COUNTER, 4, 'furniture', delay=19)
    a('hanging_cups', -1.30, 0.20, 2.55, 4, 'furniture', delay=21)
    a('shelf_jars', -0.85, 1.50, 2.30, 4, 'furniture', delay=12)
    a('coffee_bags', 0.10, 1.48, 2.32, 4, 'furniture', delay=15)
    a('pendant_lamp', -0.55, -0.90, 2.20, 4, 'furniture', delay=18)
    a('pendant_lamp', 0.60, -0.85, 2.20, 4, 'furniture', delay=21)
    # 灯笼：挂在船头立柱吊灯臂末端（参考图左上角的大号发光灯笼），原点在顶部吊环
    a('lantern', -3.35, -1.00, 3.28, 4, 'furniture', delay=23)
    a('bed', 3.35, 1.15, DECK + 0.08, 4, 'furniture', delay=8)
    a('bedside_lamp', 2.15, 1.55, DECK + 0.60, 4, 'furniture', delay=11)
    a('wall_frame', 3.30, 1.66, 2.35, 4, 'furniture', delay=14)
    # 净水设备：第四轮用户要求「挪到船外面来悬挂」。挂在船尾横梁外侧：
    # 绕 Z 转 +90° 让正面（滤芯/屏幕）朝船外 +X，mount plate 背面贴 transom。
    # 转 +90° 后局部 +Y → 世界 -X，所以背板（局部 y=+0.25）是整机最小 x 处。
    # 实测局部包围盒 x[-0.35,0.74] y[-0.362,0.25] z[0,1.19]（含吊具），
    # 摆位后世界 x[4.830,5.442] y[-0.800,0.290] z[0.500,1.690]：
    #   距 transom cap 外表面 4.82 留 0.010 m（不穿模也不悬空）；
    #   离 life_ring(y 下沿 0.475) 净空 0.185 m、离 water_outlet(y 上沿 -1.010) 净空 0.210 m
    #   —— oy 取 -0.45 让两侧最均衡（-0.35 时离救生圈只 0.085 m 太贴）；
    #   整机仍在船尾板半宽 1.35 以内；底面离水面 0.50 m，顶 1.69 m 略高于船体接触带上沿
    #   1.6（船壳本身已挡住来船，无需额外阻挡）。
    a('water_purifier', 5.08, -0.45, 0.50, 4, 'furniture', r=pi / 2, delay=16)
    # 4b 舱体左墙外侧补装饰（用户反馈「里屋缺少装饰」）：从船头方向看过去的那面空墙。
    # 复用已登记组件，不新增组件（单套件预算 50 已满）；全部贴墙不外飘、不与吧台/菜单板相交。
    # 墙面在 x = CABIN_X0 = 1.70，朝 -X；物件绕 Z 转 -90° 让正面（-Y）转向 -X。
    HALF_PI = -pi / 2
    a('wall_frame', 1.66, 0.30, 2.05, 4, 'furniture', r=HALF_PI, delay=17)
    a('vine_plant', 1.64, 1.15, 2.92, 6, 'plants', r=HALF_PI, delay=12)
    a('shelf_jars', 1.52, 0.55, 1.15, 4, 'furniture', r=HALF_PI, delay=19)
    a('pendant_lamp', 1.40, 0.40, 2.42, 4, 'furniture', delay=20)
    # 4 屋顶咖啡园：种植箱沿前缘等距横排（x 间距 0.95），咖啡树根颈沉进培养土面
    PLANTER_X = (-0.30, 0.65, 1.60, 2.55)
    for k, x in enumerate(PLANTER_X):
        a('roof_planter_box', x, -0.42, ROOF + 0.045, 5, 'roof', delay=2 + k * 3)
    for k, (x, s) in enumerate(zip(PLANTER_X, (1.0, 1.10, 0.95, 1.05))):
        a('coffee_bush', x, -0.42, ROOF + 0.045 + 0.30, 6, 'plants', scale=(s, s, s), delay=3 + k * 3)
    a('roof_crate', 2.95, 0.62, ROOF + 0.045, 5, 'roof', delay=14)
    a('bean_sack', 3.60, 0.40, ROOF + 0.045, 5, 'roof', delay=17)
    a('watering_can', 3.62, 1.10, ROOF + 0.045, 5, 'roof', delay=20)
    a('vine_plant', 1.30, 1.62, 2.95, 6, 'plants', delay=8)
    a('potted_plant', -1.75, -0.30, COUNTER, 6, 'plants', delay=11)
    return items


def camera(scene, col, name, pos, target, scale):
    if LAYOUT:
        sx,sy,sz=LAYOUT['assembly_scale_xyz']
        pos=(pos[0]*sx,pos[1]*sy,pos[2]*sz)
        target=(target[0]*sx,target[1]*sy,target[2]*sz)
        # The final assembly occupies about 18.5m in the hero projection.
        # Keep its off-screen drop below the existing 20m travel limit rather
        # than blindly expanding the unused sky margin with the short axis.
        scale*=1.75 if name=='Assembly hero' else max(sx,sy,sz)
    d = bpy.data.cameras.new(name)
    o = bpy.data.objects.new(name, d)
    col.objects.link(o)
    o.location = pos
    o.rotation_euler = (Vector(target) - o.location).to_track_quat('-Z', 'Y').to_euler()
    d.type = 'ORTHO'
    d.ortho_scale = scale
    d.lens = 50
    return o


def light(col, name, pos, target, power, size, color):
    if LAYOUT:
        sx,sy,sz=LAYOUT['assembly_scale_xyz']
        pos=(pos[0]*sx,pos[1]*sy,pos[2]*sz)
        target=(target[0]*sx,target[1]*sy,target[2]*sz)
        power*=sz*sz
        size*=sz
    l = bpy.data.lights.new(name, 'AREA')
    l.energy = power
    l.shape = 'DISK'
    l.size = size
    l.color = color
    o = bpy.data.objects.new(name, l)
    col.objects.link(o)
    o.location = pos
    o.rotation_euler = (Vector(target) - o.location).to_track_quat('-Z', 'Y').to_euler()


def stage(scene, kind):
    col = group(scene.collection, '90 展示支持_不导出')
    scene.unit_settings.system = 'METRIC'
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 20
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1000
    scene.render.resolution_y = 1000
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'AgX - Medium High Contrast'
    scene.view_settings.exposure = .46
    w = bpy.data.worlds.new('Cloudy sea light ' + kind)
    w.use_nodes = True
    # Blender 5.3 的默认世界节点名为本地化中文「背景」，按类型查而不是按名字查。
    bg = None
    for n in w.node_tree.nodes:
        if n.bl_idname == 'ShaderNodeBackground':
            bg = n
    bg.inputs['Color'].default_value = (.63, .73, .80, 1)
    bg.inputs['Strength'].default_value = .46
    scene.world = w
    grd = bpy.data.materials.get('Stage only - mist blue')
    if not grd:
        grd = bpy.data.materials.new('Stage only - mist blue')
        grd.diffuse_color = (.265, .406, .44, 1)
    m = bpy.data.meshes.new('Shadow catcher not exported')
    m.from_pydata([(-200, -200, -.03), (200, -200, -.03), (200, 200, -.03), (-200, 200, -.03)], [], [(0, 1, 2, 3)])
    m.materials.append(grd)
    o = bpy.data.objects.new('Backdrop / not exported', m)
    col.objects.link(o)
    light(col, 'Sun through coastal clouds', (-6, -9, 12), (0, 0, 2.0), 2600, 9, (1, .86, .69))
    light(col, 'Cool sky return', (7, -2, 9), (0, 0, 2.2), 1700, 6, (.69, .86, 1))
    light(col, 'Soft rim', (-2, 7, 10), (0, 0, 2.2), 2300, 6, (1, .95, .78))
    light(col, 'Bounce under the awning', (-.6, -2.2, 2.5), (.2, .6, 1.6), 60, 1.6, (1, .82, .64))
    light(col, 'Bounce inside the cabin', (3.0, -.2, 2.9), (3.0, 1.2, 1.5), 45, 1.1, (1, .82, .63))
    if kind == 'Exterior':
        scene.camera = camera(scene, col, 'Hero', (-11.5, -15.5, 9.5), (.1, -.3, 2.35), 12.6)
        camera(scene, col, 'Front', (0, -20, 2.6), (0, 0, 2.6), 12.0)
        camera(scene, col, 'Right', (20, 0, 2.6), (0, 0, 2.6), 12.0)
        camera(scene, col, 'Back', (0, 20, 2.6), (0, 0, 2.6), 12.0)
        camera(scene, col, 'Top', (0, -.01, 22), (0, 0, 0), 12.4)
    elif kind == 'Interior':
        scene.camera = camera(scene, col, 'Bar', (-4.6, -11, 3.4), (-.35, .35, 1.85), 5.6)
        camera(scene, col, 'Cabin', (4.2, -10.5, 3.1), (3.0, .55, 1.85), 4.6)
        camera(scene, col, 'Plan', (1.0, -3.5, 16), (.2, .2, 1.6), 11.0)
        camera(scene, col, 'Dollhouse', (-2.2, -14, 6.2), (.3, .2, 2.0), 11.6)
        camera(scene, col, 'Roof', (-1.2, -10, 7.2), (1.6, .2, 3.9), 6.4)
        light(col, 'Bar bounce', (-.5, -.8, 2.6), (-.4, .9, 1.5), 110, 1.6, (1, .75, .43))
        light(col, 'Cabin bedside bounce', (2.6, .2, 2.6), (3.2, 1.2, 1.4), 70, 1.2, (1, .74, .44))
    else:
        scene.camera = camera(scene, col, 'Assembly hero', (-11.5, -15.5, 9.5), (.1, -.3, 2.35), 12.6)
    return col


def initialize():
    """把当前 Blender 会话重置为干净的母版起点（可重复执行）。"""
    if LAYOUT:
        assert bpy.data.filepath in (BASE_SOURCE, DEST), 'Open the saved coffehouse base or target before rebuilding.'
        assert not bpy.data.is_dirty, 'Save the current coffehouse before rebuilding its version.'
    master = bpy.data.scenes.get(MASTER) or bpy.context.scene
    for win in bpy.context.window_manager.windows:
        win.scene = master
    for scene in list(bpy.data.scenes):
        if scene != master:
            bpy.data.scenes.remove(scene)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for c in list(bpy.data.collections):
        bpy.data.collections.remove(c)
    for block in (bpy.data.meshes, bpy.data.cameras, bpy.data.lights, bpy.data.materials, bpy.data.worlds):
        for item in list(block):
            block.remove(item)
    for im in list(bpy.data.images):
        if im.name.startswith('sea_cozy'):
            bpy.data.images.remove(im)
    master.name = MASTER
    master.unit_settings.system = 'METRIC'
    labels = {'architecture': '01 水上建筑结构', 'furniture': '02 室内家具与附属设施', 'plants': '03 花草'}
    for cat, keys in PLAN.items():
        top = group(master.collection, labels[cat])
        for key in keys:
            p = group(top, 'SEA-SCENE-CFH-' + key.upper().replace('_', '-'))
            p['asset_key'] = key
            PARTS[key] = p
    materials()
    print('Component collections ready', len(PARTS))


def recover():
    for keys in PLAN.values():
        for k in keys:
            PARTS[k] = bpy.data.collections['SEA-SCENE-CFH-' + k.upper().replace('_', '-')]
    for role in ('Matte', 'Metal', 'Gloss', 'Emission'):
        MATS[role] = bpy.data.materials['SEA_' + role]


def finish_assembly():
    recover()
    master = bpy.data.scenes[MASTER]
    for win in bpy.context.window_manager.windows:
        win.scene = master
    # 可重入：清掉上一次中断留下的装配场景、实例、相机灯光与展示支持集合。
    for scene in list(bpy.data.scenes):
        if scene != master:
            bpy.data.scenes.remove(scene)
    keep = set(PARTS.values()) | set(master.collection.children)
    for o in list(bpy.data.objects):
        if not any(c in keep for c in o.users_collection):
            bpy.data.objects.remove(o, do_unlink=True)
    for c in list(bpy.data.collections):
        if c not in keep:
            bpy.data.collections.remove(c)
    for block in (bpy.data.meshes, bpy.data.cameras, bpy.data.lights, bpy.data.worlds):
        for item in list(block):
            if item.users == 0:
                block.remove(item)
    finalize_master(master)
    all_items = arrangement()
    for name, kind in [(STATIC, 'Exterior'), (INTERIOR, 'Interior'), (ANIMATION, 'Animation')]:
        scene = bpy.data.scenes.new(name)
        scene.render.fps = 24
        scene.frame_start = 1
        scene.frame_end = 241
        ls = {k: group(scene.collection, n) for k, n in [('structure', '01 建筑骨架'), ('hide', '02 可拆外皮'),
                                                         ('roof', '03 屋顶露台'), ('furniture', '04 家具和陈设'),
                                                         ('plants', '05 花草')]}
        stage(scene, kind)
        placement(scene, ls, all_items, kind == 'Animation')
        if kind == 'Animation':
            assembly_markers(scene)
            scene.frame_set(AIRDROP_END)
    scene = bpy.data.scenes[STATIC]
    bpy.context.window.scene = scene
    for ar in bpy.context.screen.areas:
        if ar.type == 'VIEW_3D':
            ar.spaces.active.region_3d.view_perspective = 'CAMERA'
            ar.spaces.active.shading.type = 'MATERIAL'
            ar.spaces.active.overlay.show_overlays = False
    for m in list(bpy.data.materials):
        if m.users == 0 or m.name == 'Material':
            bpy.data.materials.remove(m)
    bpy.ops.wm.save_as_mainfile(filepath=DEST, relative_remap=False)
    print('Saved', DEST)
