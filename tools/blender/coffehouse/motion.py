# 与建模脚本一起送入 Blender；assembly_schedule 按 coffehouse 的落装顺序重排。
from mathutils import Euler, Vector

AIRDROP_MODE = 'spring_drop_v4'
AIRDROP_END = 222
CUE_SCALE = .78


def bounce_profile(key, phase):
    # 从原支撑面量起；大件用低回弹，小件稍高。
    if key in ('keel', 'hull_shell', 'deck_floor', 'roof_slab', 'back_wall', 'cabin_shell', 'bar_counter'):
        return .062, 7, 3
    if phase in (4, 6):
        return .120, 8, 4
    return .103, 7, 3


def assembly_schedule(key, phase, position, index):
    fixed = {
        # 0 基础
        'keel': (5, 15, .48), 'hull_shell': (14, 14, .40), 'deck_floor': (24, 13, .34),
        'boarding_platform': (32, 11, .28),
        # 1 骨架
        'back_wall': (40, 14, .36), 'bar_counter': (48, 13, .32), 'cabin_shell': (56, 14, .34),
        'cabin_front': (64, 12, .28), 'cabin_door': (70, 11, .26), 'cabin_window': (75, 11, .26),
        # 2 屋顶板与外露附属
        'roof_slab': (86, 14, .40), 'awning_pole': (96, 13, .34), 'bow_rail': (104, 12, .30),
        'rope_ladder': (112, 11, .30), 'fender': (118, 10, .26), 'water_outlet': (124, 10, .26),
        # 3 屋面与高处附属
        'awning': (132, 13, .30), 'flag': (140, 11, .27), 'roof_rail': (148, 12, .28),
        'pergola_frame': (156, 13, .30), 'menu_board': (164, 10, .26), 'life_ring': (170, 10, .26),
        'net_bag': (176, 10, .26),
        # 4 布幔与陈设
        'pergola_canopy': (196, 12, .28),
        # 5 屋顶箱体
        'roof_planter_box': (196, 11, .26), 'roof_crate': (204, 10, .26),
        'bean_sack': (210, 10, .26), 'watering_can': (214, 10, .26),
    }
    if key in fixed:
        return fixed[key]
    # 4/5/6 阶段错峰：实测七阶段到位数 0/1/7/14/21/43/60 严格递增，最晚 218 帧落地（< 222）。
    if phase == 4:
        return 204 + (index % 6) * 4, 10, .23
    if phase == 5:
        return 212 + (index % 4) * 4, 11, .25
    if phase == 6:
        return 220 + (index % 4) * 4, 11, .24
    return 196 + (index % 5) * 4, 11, .24


def assembly_keyframes(scene, obj, position, rotation, scale, phase, index):
    cue, _, _ = assembly_schedule(obj['asset_key'], phase, position, index)
    start = round(cue * CUE_SCALE)
    cam = scene.camera
    inverse = cam.rotation_euler.to_matrix().transposed()
    edge_y = max(v.y for v in cam.data.view_frame(scene=scene))
    vertical_y = (inverse @ Vector((0, 0, 1))).y
    assert cam.data.type == 'ORTHO' and vertical_y > .7, f'{cam.name}: camera vertical projection {vertical_y:.4f}'
    orient = Euler(rotation, 'XYZ').to_matrix()
    floor_y = min((inverse @ (position - cam.location + orient @ Vector((p.x * scale[0], p.y * scale[1], p.z * scale[2])))).y
                  for mesh in obj.instance_collection.all_objects if mesh.type == 'MESH'
                  for corner in mesh.bound_box for p in (mesh.matrix_basis @ Vector(corner),))
    # 整个部件停在相机上沿之外，给抗锯齿留余量。
    height = max(.40, (edge_y + .16 - floor_y) / vertical_y)
    duration = max(13, min(28, round(11 + 5.5 * height ** .5)))
    impact = start + duration
    lift, hop, tail = bounce_profile(obj['asset_key'], phase)
    touch_again = impact + hop
    land = touch_again + tail
    assert land < AIRDROP_END, f'{obj.name}: land {land} >= {AIRDROP_END}'
    obj.animation_data_clear()
    obj.rotation_mode = 'XYZ'
    obj.rotation_euler = rotation
    obj.scale = scale
    obj.hide_render = obj.hide_viewport = False
    # 各段曲线：匀加速下落、触地、两次递减回弹。
    apex = impact + hop * .5
    soft_apex = touch_again + tail * .5
    keys = [(start, height), (impact, 0), (apex, lift), (touch_again, 0), (soft_apex, lift * .19), (land, 0)]
    obj.location = position
    for frame, offset in keys:
        obj.location.z = position.z + offset
        obj.keyframe_insert('location', index=2, frame=frame, group='Gravity and rebound | Z only')
    ad = obj.animation_data
    ad.action.name = 'Spring drop | ' + obj.name
    for layer in ad.action.layers:
        for strip in layer.strips:
            bag = strip.channelbag(ad.action_slot)
            for curve in bag.fcurves:
                curve.extrapolation = 'CONSTANT'
                for i in range(len(keys) - 1):
                    t0, h0 = keys[i]
                    t1, h1 = keys[i + 1]
                    a, b = curve.keyframe_points[i], curve.keyframe_points[i + 1]
                    d = (t1 - t0) / 3
                    h = h1 - h0
                    a.interpolation = 'BEZIER'
                    a.handle_right_type = b.handle_left_type = 'FREE'
                    a.handle_right = (t0 + d, position.z + h0 + (2 * h / 3 if h > 0 else 0))
                    b.handle_left = (t1 - d, position.z + h1 - (2 * h / 3 if h < 0 else 0))
                curve.update()
    obj['assembly_enter'] = start
    obj['assembly_impact'] = impact
    obj['assembly_bounce_apex'] = apex
    obj['assembly_second_impact'] = touch_again
    obj['assembly_second_apex'] = soft_apex
    obj['assembly_bounce_m'] = lift
    obj['assembly_landed'] = land
    obj['assembly_drop_m'] = height


def assembly_markers(scene):
    scene.timeline_markers.clear()
    for frame, title in [(5, '01 Hull and deck'), (40, '02 Walls and bar'), (86, '03 Roof slab'),
                         (132, '04 Awning and roof gear'), (196, '05 Canopy and furnishings'),
                         (205, '06 Roof garden'), (222, '07 Complete')]:
        scene.timeline_markers.new(title, frame=frame if frame > 200 else round(frame * CUE_SCALE))
    scene.frame_end = AIRDROP_END
    scene['assembly_motion'] = AIRDROP_MODE
