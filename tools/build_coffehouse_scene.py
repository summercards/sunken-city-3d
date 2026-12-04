#!/usr/bin/env python3
"""生成 coffehouse 的 Godot 装配场景（视觉 + 行走域 + 泊位 + 水面阻挡）。

碰撞不在这里手写：按项目既有做法（godot/tools/probe_surface_collision_authoring.gd），
角色实体与船体接触的碰撞由 godot/tools/author_coffehouse_collision.gd 从**实际几何**派生，
本脚本只负责把派生出的 .scn 挂到场景里。

行走矩形来自 tools/blender/coffehouse/analyze_walkable.py 的实测结果
（/Users/zyq/work/sea-work/coffehouse_v001/walkable.json 或 --walkable 指定）：
按角色胶囊半径 0.22 m 外扩障碍后，从登船口做 BFS，只保留真正走得到的连通域。
不用「甲板轮廓」当行走域 —— 那样导航会把路线规划穿吧台、吧凳和净水桶。

三个 WalkArea：
  Walk_coffehouse_deck      甲板（实测可达域，40 个矩形）
  Walk_coffehouse_platform  登船踏台平台面（实测可达域）
  Walk_coffehouse_ramp      两级台阶处的连续斜坡（surface_triangles，包装场景负责）

坐标契约：Blender (x, y, z) -> Godot (x, z, -y)。船体 +X 船尾、-X 船头，
Blender 的 -Y（参考图观察侧）是 Godot 的 +Z；水面为 Godot y = 0。
"""
import argparse
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
SRC = ROOT / 'art_source/scenes/coffehouse/v001'
OUT = ROOT / 'godot/scenes/facilities/coffehouse.tscn'
LAYOUT = ROOT / 'godot/scenes/components/surface_collision/coffehouse_layout.json'
DEFAULT_WALKABLE = pathlib.Path('/Users/zyq/work/sea-work/coffehouse_v001/walkable.json')
COLLISION_DIR = 'res://scenes/components/surface_collision'

# 船体坐标系下的关键标高（Blender z，水面为 0）——全部取自实测包围盒。
DECK_TOP = 0.94        # 甲板木板顶面（deck plank z 0.90..0.94）
PLATFORM_TOP = 0.35    # 登船踏台面
ROOF_TOP = 3.45        # 屋顶板面
# 角色胶囊（src/avatar/avatar_dimensions.gd）：半径 0.22、高 1.30。
BODY_RADIUS = 0.22

# 登船斜坡（Godot 坐标）——与 author_coffehouse_collision.gd 的 _ramp() 必须一致，
# 也与 analyze_walkable.py 输出的 walk['ramp'] 一致。
#
# 顶段平板 z 1.78..2.12 @ y=0.94：填掉甲板前缘（z 1.77/1.79）到高踏之间的缺口。
# 鼻线坡面 z 2.12..2.79，y 0.94->0.35：过两个踏步外沿，脚不会陷进可见踏步。
#   斜率 0.8806 / 41.4°，低于 CharacterMotor.floor_max_angle 48°。
#   鼻线校验：z=2.50（低踏外沿）坡面 0.6054 > 顶 0.60；
#            z=2.16（高踏外沿）坡面 0.9048 > 顶 0.90。
# 顶边 x 0.98..1.74 = 甲板登船口可达走廊整条边；坡脚 x 0.80..1.90 = 台阶 footprint，
# 是踏台边界（x 0.44..2.26 @ z=2.79）的子段。顶/底宽度不同 -> 梯形。
# 两端都必须落在相邻网格的**边界边**上，否则三张导航网格互不连通
# （四轮合成探针 godot/tools/probe_region_edge_join{,2,3,4}.gd 实测）。
RAMP_TOP_X = (0.98, 1.74)
RAMP_FOOT_X = (0.80, 1.90)
RAMP_Z_TOP = 1.78
RAMP_Z_FLAT = 2.12
RAMP_Z_FOOT = 2.79
RAMP_THICKNESS = 0.20

ARCH = {
    'keel', 'hull_shell', 'deck_floor', 'boarding_platform', 'back_wall', 'bar_counter',
    'cabin_shell', 'cabin_front', 'cabin_door', 'cabin_window', 'roof_slab',
    'awning', 'awning_pole', 'flag', 'bow_rail', 'roof_rail', 'pergola_frame',
    'pergola_canopy', 'rope_ladder', 'fender', 'water_outlet', 'menu_board',
    'life_ring', 'net_bag', 'roof_planter_box', 'roof_crate', 'bean_sack',
    'watering_can',
}
PLANTS = {'coffee_bush', 'vine_plant', 'potted_plant'}


def godot(x, y, z):
    """Blender 世界坐标 -> Godot。"""
    return (x, z, -y)


def fmt(v):
    if abs(v) < 1e-9:
        return '0'
    return ('%.6f' % v).rstrip('0').rstrip('.')


def vec3(p):
    return 'Vector3(%s, %s, %s)' % (fmt(p[0]), fmt(p[1]), fmt(p[2]))


def godot_basis(quat_wxyz, scale):
    """Blender 四元数（w,x,y,z）-> Godot 基向量（按 Godot 序列化顺序的 9 个数）。

    轴置换 M 把 Blender (x,y,z) 变成 Godot (x,z,-y)；Godot 矩阵 = M·R·M⁻¹。
    Godot 的 Transform3D 文本顺序是 (xx, yx, zx, xy, yy, zy, xz, yz, zz)，即按行。
    """
    w, x, y, z = quat_wxyz
    r = [
        (1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)),
        (2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)),
        (2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)),
    ]
    m = ((1, 0, 0), (0, 0, 1), (0, -1, 0))
    mt = ((1, 0, 0), (0, 0, -1), (0, 1, 0))
    tmp = [[sum(m[i][k] * r[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    g = [[sum(tmp[i][k] * mt[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    sx, sy, sz = scale
    return [g[0][0] * sx, g[0][1] * sy, g[0][2] * sz,
            g[1][0] * sx, g[1][1] * sy, g[1][2] * sz,
            g[2][0] * sx, g[2][1] * sy, g[2][2] * sz]


def group_of(key):
    if key == 'keel':
        return 'UnderwaterVisual'
    if key in PLANTS:
        return 'Plants'
    if key in ARCH:
        return 'Structure'
    return 'Furnishings'


def rects_text(rects):
    return ', '.join('Rect2(%s, %s, %s, %s)' % tuple(fmt(v) for v in r) for r in rects)


def ramp_triangles():
    """斜坡导航面：顶段平板 + 鼻线坡面，四个三角形。

    梯形：顶边 RAMP_TOP_X @ RAMP_Z_TOP，折线处按线性插值，坡脚 RAMP_FOOT_X @ RAMP_Z_FOOT。
    顶边必须是**一条整边**（不能按甲板矩形切点细分），否则 NavigationServer 报
    edge error 并断连 —— 实测结论见 godot/tools/probe_region_edge_join.gd。
    """
    k = (RAMP_Z_FLAT - RAMP_Z_TOP) / (RAMP_Z_FOOT - RAMP_Z_TOP)
    mx0 = RAMP_TOP_X[0] + (RAMP_FOOT_X[0] - RAMP_TOP_X[0]) * k
    mx1 = RAMP_TOP_X[1] + (RAMP_FOOT_X[1] - RAMP_TOP_X[1]) * k
    a = (RAMP_TOP_X[0], DECK_TOP, RAMP_Z_TOP)
    b = (RAMP_TOP_X[1], DECK_TOP, RAMP_Z_TOP)
    c = (mx1, DECK_TOP, RAMP_Z_FLAT)
    d = (mx0, DECK_TOP, RAMP_Z_FLAT)
    e = (RAMP_FOOT_X[0], PLATFORM_TOP, RAMP_Z_FOOT)
    f = (RAMP_FOOT_X[1], PLATFORM_TOP, RAMP_Z_FOOT)
    pts = [a, d, c, a, c, b, d, e, f, d, f, c]
    return ', '.join('%s, %s, %s' % (fmt(p[0]), fmt(p[1]), fmt(p[2])) for p in pts)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--walkable', default=str(DEFAULT_WALKABLE),
                        help='analyze_walkable.py 输出的 json')
    args = parser.parse_args()

    catalog = json.loads((SRC / 'component_instances.json').read_text(encoding='utf-8'))
    manifest = json.loads((SRC / 'asset_manifest.json').read_text(encoding='utf-8'))
    walk = json.loads(pathlib.Path(args.walkable).read_text(encoding='utf-8'))
    instances = catalog['instances']
    keys = sorted(c['asset_key'] for c in manifest['components'])
    assert len(instances) == 64, len(instances)
    assert len(keys) == 50, len(keys)
    assert catalog['coordinate_mapping'] == '(x,y,z)->(x,z,-y)', catalog['coordinate_mapping']
    # 分析脚本与本脚本必须用同一套标高，否则矩形与碰撞错位。
    assert abs(walk['deck_top'] - DECK_TOP) < 1e-6, walk['deck_top']
    assert abs(walk['platform_top'] - PLATFORM_TOP) < 1e-6, walk['platform_top']
    assert abs(walk['body_radius'] - BODY_RADIUS) < 1e-6, walk['body_radius']
    # 斜坡几何以 analyze_walkable.py 为唯一来源：它按真实几何裁出了两条共边线，
    # 本脚本只是照抄。两处不一致就会静默断连，所以直接断言。
    rw = walk['ramp']
    assert abs(rw['top_x'][0] - RAMP_TOP_X[0]) < 1e-6 and abs(rw['top_x'][1] - RAMP_TOP_X[1]) < 1e-6, rw
    assert abs(rw['foot_x'][0] - RAMP_FOOT_X[0]) < 1e-6 and abs(rw['foot_x'][1] - RAMP_FOOT_X[1]) < 1e-6, rw
    assert abs(-rw['y_top'] - RAMP_Z_TOP) < 1e-6, rw
    assert abs(-rw['y_flat'] - RAMP_Z_FLAT) < 1e-6, rw
    assert abs(-rw['y_foot'] - RAMP_Z_FOOT) < 1e-6, rw
    # 坡顶/坡脚必须正好等于甲板外沿与踏台内沿，否则坡面落不到边界边上。
    deck_outer = max(r[1] + r[3] for r in walk['deck_rects_godot'])
    plat_inner = min(r[1] for r in walk['platform_rects_godot'])
    assert abs(deck_outer - RAMP_Z_TOP) < 1e-6, (deck_outer, RAMP_Z_TOP)
    assert abs(plat_inner - RAMP_Z_FOOT) < 1e-6, (plat_inner, RAMP_Z_FOOT)

    deck_rects = walk['deck_rects_godot']
    platform_rects = walk['platform_rects_godot']
    assert deck_rects and platform_rects, '行走域为空'

    # ---- 布局清单：给碰撞派生脚本用，与 TSCN 同源 ----
    layout = {
        'schema_version': 2,
        'suite': 'coffehouse',
        'version': 'v001',
        'coordinate_mapping': catalog['coordinate_mapping'],
        'deck_top': DECK_TOP,
        'platform_top': PLATFORM_TOP,
        'roof_top': ROOF_TOP,
        'body_radius': BODY_RADIUS,
        'ramp': {'top_x': list(RAMP_TOP_X), 'foot_x': list(RAMP_FOOT_X),
                 'z_top': RAMP_Z_TOP, 'z_flat': RAMP_Z_FLAT, 'z_foot': RAMP_Z_FOOT,
                 'thickness': RAMP_THICKNESS},
        'instances': [],
    }
    for inst in instances:
        key = inst['asset_key']
        basis = godot_basis(inst['rotation_quaternion_wxyz'], inst['scale'])
        origin = godot(*inst['position_m'])
        layout['instances'].append({
            'node': '%s_%03d' % (key, inst['instance_index']),
            'asset_key': key,
            'group': group_of(key),
            'basis': basis,
            'origin': list(origin),
        })
    LAYOUT.parent.mkdir(parents=True, exist_ok=True)
    LAYOUT.write_text(json.dumps(layout, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

    # ---- TSCN ----
    ext = [
        '[ext_resource type="Script" path="res://src/world/sea_supply_zone.gd" id="zone"]',
        '[ext_resource type="Script" path="res://src/world/blocker_set.gd" id="blocker"]',
        '[ext_resource type="Script" path="res://src/navigation/walk_area.gd" id="walk"]',
        '[ext_resource type="Script" path="res://src/navigation/landing_point.gd" id="landing"]',
        '[ext_resource type="PackedScene" path="res://scenes/components/docking_area.tscn" id="dock_area"]',
        '[ext_resource type="PackedScene" path="%s/coffehouse_actor_collision.scn" id="actor_collision"]' % COLLISION_DIR,
        '[ext_resource type="PackedScene" path="%s/coffehouse_hull_collision.scn" id="hull_collision"]' % COLLISION_DIR,
    ]
    for k in keys:
        ext.append('[ext_resource type="PackedScene" '
                   'path="res://scenes/components/facilities/coffehouse/%s.tscn" id="%s"]' % (k, k))

    lines = ['[gd_scene format=3]', '']
    lines += ext
    lines.append('')
    lines += [
        '[node name="coffehouse" type="Node3D"]',
        'script = ExtResource("zone")',
        'zone_id = "coffehouse"',
        'zone_label = "海上咖啡屋"',
        'asset_id = "SEA-SCENE-CFH"',
        'role = "landmark"',
        'water_layer = "amphibious"',
        'water_layer_role = "entity"',
        'metadata/asset_id = "SEA-SCENE-CFH"',
        'metadata/asset_version = "v001"',
        'metadata/building_class = "above_water"',
        'metadata/source_version = "v001"',
        'metadata/component_count = 50',
        'metadata/instance_count = 64',
        'metadata/deck_top_local = %s' % fmt(DECK_TOP),
        'metadata/deck_reachable_area_m2 = %s' % fmt(walk['deck_reachable_area_m2']),
        'metadata/deck_unreachable_area_m2 = %s' % fmt(walk['deck_unreachable_area_m2']),
        '',
        '[node name="Visual" type="Node3D" parent="."]',
        '',
        '[node name="Structure" type="Node3D" parent="Visual"]',
        '',
        '[node name="Furnishings" type="Node3D" parent="Visual"]',
        '',
        '[node name="Plants" type="Node3D" parent="Visual"]',
        '',
        '[node name="UnderwaterVisual" type="Node3D" parent="Visual"]',
        'metadata/visual_only = true',
        'metadata/building_class = "underwater"',
        'metadata/water_layer = "submerged"',
        'metadata/water_layer_role = "part"',
        '',
    ]
    for inst in instances:
        key = inst['asset_key']
        basis = godot_basis(inst['rotation_quaternion_wxyz'], inst['scale'])
        origin = godot(*inst['position_m'])
        lines.append('[node name="%s_%03d" parent="Visual/%s" instance=ExtResource("%s")]'
                     % (key, inst['instance_index'], group_of(key), key))
        lines.append('transform = Transform3D(%s)' % ', '.join(
            [fmt(v) for v in basis] + [fmt(v) for v in origin]))
    lines.append('')

    # 行走域。scene_collision=true：角色实体由场景碰撞提供，ground_space 不再补 GroundFloor。
    # body_radius=0：矩形已是「角色中心可站」的域，导航网格用精确矩形、不二次内收。
    #
    # surface_y / span 的坐标系（**踩过的坑**）：
    #   walk_area.gd:180  floor_y() = `to_global(UP*surface_y).y`（local_surface_height=true）
    #                  或 `surface_y` 本身（false）。
    #   walk_area.gd:177  area_span() = `span_min/max + global_position.y`（true）或原值（false）。
    #   两者都由同一个 local_surface_height 开关控制「是否相对本节点」。
    #
    # coffehouse 的局部原点 y=0 就是水面，摆进主场景时节点 y = WATER_LEVEL(1.12)。
    # 所以**必须开 local_surface_height**：surface_y / span 保持局部标高，
    # 运行时再加上节点高度。关掉这个开关（默认）会把 surface_y 当绝对世界高度，
    # 导航面掉到水面下 0.18 m（甲板 0.94）或 0.77 m（踏台 0.35），
    # native_route 的 ENDPOINT_TOLERANCE=0.25 直接判空。
    #
    # 对照样板 floating_shop：它没开这个开关、surface_y 写 1.42 —— 那是**绝对世界高度**
    # （水面 1.12 + 甲板 0.30），因为它固定摆在 y=1.12。两写法都对，但只能选一种；
    # coffehouse 选相对写法，用户手摆改高度时行走面自动跟随。
    lines += [
        '[node name="WalkAreas" type="Node3D" parent="."]',
        '',
        '[node name="Walk_coffehouse_deck" type="Node3D" parent="WalkAreas"]',
        'script = ExtResource("walk")',
        'area_id = "coffehouse_deck"',
        'scene_collision = true',
        'zone_id = "coffehouse"',
        'local_surface_height = true',
        'surface_y = %s' % fmt(DECK_TOP),
        'span_min = %s' % fmt(DECK_TOP - 0.30),
        'span_max = %s' % fmt(DECK_TOP + 0.45),
        'body_radius = 0.0',
        'rects = [%s]' % rects_text(deck_rects),
        '',
        '[node name="Walk_coffehouse_platform" type="Node3D" parent="WalkAreas"]',
        'script = ExtResource("walk")',
        'area_id = "coffehouse_platform"',
        'scene_collision = true',
        'zone_id = "coffehouse"',
        'local_surface_height = true',
        'surface_y = %s' % fmt(PLATFORM_TOP),
        'span_min = %s' % fmt(PLATFORM_TOP - 0.30),
        'span_max = %s' % fmt(PLATFORM_TOP + 0.30),
        'body_radius = 0.0',
        'rects = [%s]' % rects_text(platform_rects),
        '',
        # 连续斜坡：两级可见踏步只负责表现，行走面由包装场景这一条坡面负责。
        # body_radius 必须写 0：ground_space.rebuild() 只在 body_radius <= EPS 时走
        # _exact_rect_mesh 的 rects.is_empty() 分支（直接从 faces 建精确网格）。留默认
        # 0.38 会进 Recast 烘焙，而 filter_ledge_spans=true 会把两侧无相邻几何的孤立
        # 坡面当 ledge 滤掉 —— 实测斜坡烘出 0 个多边形、整条从导航网格消失。
        #
        # 斜坡用 surface_triangles（不经 floor_y），所以 surface_y 只作 span 的锚。
        '[node name="Walk_coffehouse_ramp" type="Node3D" parent="WalkAreas"]',
        'script = ExtResource("walk")',
        'area_id = "coffehouse_ramp"',
        'scene_collision = true',
        'zone_id = "coffehouse"',
        'local_surface_height = true',
        'surface_y = %s' % fmt(PLATFORM_TOP),
        'span_min = %s' % fmt(PLATFORM_TOP - 0.05),
        'span_max = %s' % fmt(DECK_TOP + 0.05),
        'body_radius = 0.0',
        'surface_triangles = PackedVector3Array(%s)' % ramp_triangles(),
        '',
    ]

    # 泊位：登船踏台外沿（Godot +Z 是外海侧）。
    #
    # Landing_main 挂在 Walk_coffehouse_platform 下（walk_area_path 留空即取父节点），
    # 它的 position 与 rects 同属 WalkArea 局部空间 —— 所以 x/z 是**绝对局部坐标**，
    # 不是相对某个矩形。y 必须等于 PLATFORM_TOP：
    # landing_point.stand_position() 返回 global_position，而 native_route 的
    # ENDPOINT_TOLERANCE=0.25 会拒绝离导航面超过 0.25 m 的端点。
    #
    # 落脚点取踏台最大可达矩形的中心（实测 x 1.35 / z 3.11），保证落在导航面上。
    # 旧值 z=0.45 落在船舱里，mapped_start 距离 0.83 m > 0.25，所有路线判空。
    stand = max(((r[0] + r[2] / 2.0, r[1] + r[3] / 2.0, r[2] * r[3])
                 for r in platform_rects), key=lambda t: t[2])
    # 泊船点与码头边：都在落脚点外侧（+Z 是外海），y 降到水面。
    stand_z = stand[1]
    park_dz = max(2.15, 0.6)
    edge_dz = 0.45
    lines += [
        '[node name="Landing_main" type="Marker3D" parent="WalkAreas/Walk_coffehouse_platform"]',
        'position = Vector3(%s, %s, %s)' % (fmt(stand[0]), fmt(PLATFORM_TOP), fmt(stand_z)),
        'script = ExtResource("landing")',
        'landing_label = "海上咖啡屋"',
        '',
        '[node name="BoatPark" type="Marker3D" parent="WalkAreas/Walk_coffehouse_platform/Landing_main"]',
        'position = Vector3(0, %s, %s)' % (fmt(-PLATFORM_TOP), fmt(park_dz)),
        'rotation = Vector3(0, 1.570796, 0)',
        '',
        '[node name="DockEdge" type="Marker3D" parent="WalkAreas/Walk_coffehouse_platform/Landing_main"]',
        'position = Vector3(0, 0, %s)' % fmt(edge_dz),
        '',
        '[node name="DockingArea" parent="WalkAreas/Walk_coffehouse_platform/Landing_main/DockEdge" '
        'instance=ExtResource("dock_area")]',
        'position = Vector3(0, %s, 0.9)' % fmt(-PLATFORM_TOP),
        'rotation = Vector3(0, 1.570796, 0)',
        '',
        # 角色实体（layer 8192）与船体接触（layer 4096）——由 author_coffehouse_collision.gd 派生。
        '[node name="ActorCollision" parent="." instance=ExtResource("actor_collision")]',
        '',
        '[node name="HullContact" parent="." instance=ExtResource("hull_collision")]',
        '',
    ]

    # 水面阻挡：BlockerSet auto（默认 mode），从吃水高度这一段几何派生，不手写矩形。
    #
    # target_path 必须指向**整个 Visual/Structure**，不能只指船壳：
    # 登船踏台（boarding_platform_004）局部 z 1.84..3.44 伸出舷墙外沿（船壳到 2.20）
    # 整整 1.24 m，y -0.32..0.90 完整落在水线带 [water-0.05, water+1.6] 内。
    # 只从船壳派生时这段踏台不进阻挡 —— 船能直接开进踏台底下，看不见的墙反而没有。
    #
    # 不覆盖 Visual/UnderwaterVisual（keel）：BlockerSet._scan 跳过带 visual_only
    # meta 的子树，keel 本身也标了 visual_only，双重排除。水下龙骨不参与水面阻挡。
    lines += [
        '[node name="Blockers" type="Node3D" parent="."]',
        'script = ExtResource("blocker")',
        'target_path = NodePath("../Visual/Structure")',
        'cell = 0.2',
        '',
    ]

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text('\n'.join(lines) + '\n', encoding='utf-8')
    print('wrote %s' % OUT.relative_to(ROOT))
    print('wrote %s' % LAYOUT.relative_to(ROOT))
    print('  组件实例 %d；甲板行走矩形 %d（可达 %.3f m² / 不可达 %.3f m²）；'
          '踏台行走矩形 %d；斜坡 1 条'
          % (len(instances), len(deck_rects), walk['deck_reachable_area_m2'],
             walk['deck_unreachable_area_m2'], len(platform_rects)))


if __name__ == '__main__':
    main()
