"""量 coffehouse 甲板与登船踏台的「角色中心可站」区域，输出给 tools/build_coffehouse_scene.py。

为什么不能让行走矩形等于甲板轮廓：吧台、吧凳、边桌、净水桶、舱体、舷墙都立在甲板上，
矩形不扣掉它们，导航网格会把路线规划穿家具。角色胶囊半径 0.22 m，
所以障碍物轮廓按 0.22 m 外扩后再扣 —— 输出的矩形就是「角色中心可站」的域
（对应 WalkArea.body_radius = 0 的语义）。

三个与旧版不同的地方：

1. 支撑面判定用「点到支撑三角形距离 <= SUPPORT_TOL」而不是「点被三角形覆盖」。
   deck_floor 沿中线 y=0 有一条 0.02~0.04 m 的板缝（左右两块板各留 0.022 m），
   旧版按覆盖判定会把整条中缝切成不可走，角色过不了船中线。

2. 障碍判定同样用距离，且 NOT_OBSTACLE 只保留「整件都在角色头顶以上」的构件。
   菜单板下沿距甲板 0.66 m、挂画 0.89 m、藤蔓 1.03 m、货架 0.04 m，都低于角色头顶
   （甲板 0.94 + 1.30 = 2.24），必须挡人。

3. 只输出从登船口 BFS 真正走得到的连通域。走不到的孤岛（吧台后方、船头）
   留在场景里只是让导航以为能到 —— 保留在 unreachable 统计里供交付记录如实登记。

用法: blender -b <coffehouse.blend> --python analyze_walkable.py -- <scene> <out.json>
"""
import json
import math
import sys
from pathlib import Path

import bpy

# 允许被探针脚本 import：参数与 main() 都推迟到直接运行时才取。
if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    SCENE = args[0]
    OUT = args[1]
else:
    SCENE = ''
    OUT = ''

CELL = 0.02            # 栅格边长；0.02 的整数倍覆盖 0.80/1.02/1.68/1.78/1.90/2.50 等接口坐标
BODY_RADIUS = 0.22
DECK_TOP = 0.94
PLATFORM_TOP = 0.35
# 角色胶囊在站立面上方要占的高度带（略去脚底 0.05，避免被地板自身挡住）。
CLEAR_BELOW = 0.05
CLEAR_ABOVE = 1.30
# 支撑面判定容差：填掉 deck_floor 沿中线的板缝（实测 0.022~0.044 m）。
SUPPORT_TOL = 0.05

# 不参与「障碍」的构件。判据是整件都在角色头顶以上，或提供的是支撑面。
# 任何下沿低于 甲板面 + BODY_HEIGHT (2.24) 的挂件都不许进这个集合。
NOT_OBSTACLE = {
    # 支撑面与水面以下
    'deck_floor', 'boarding_platform', 'keel',
    # 船外侧挂件（不占甲板）
    'fender', 'water_outlet', 'life_ring', 'net_bag',
    # 头顶以上：顶棚 2.82+、布幔 5.22+、旗 2.67+、吊灯 2.25+、灯笼 2.83+、
    # 咖啡豆袋 2.33+、吊杯 2.3+、植物在屋顶或台面上
    'awning', 'pergola_canopy', 'flag', 'pendant_lamp', 'lantern',
    'coffee_bags', 'hanging_cups', 'coffee_bush', 'potted_plant',
    # 吧台台面上的小件（吧台本体已挡）
    'espresso_machine', 'bean_grinder', 'pour_over', 'cake_stand',
    'bean_jar', 'straw_cup', 'counter_towel',
    # 船尾外侧竖直绳梯（不占甲板）
    'rope_ladder',
}

# 登船口种子区：台阶顶端接到甲板处。
SEED_X = (0.80, 1.90)
SEED_Y = -1.80

# 斜坡两端必须与甲板、踏台两张导航网格的**边界边**共边，否则三张网格互不连通：
# 泊位起点会被 map_get_closest_point 吸到甲板上（实测 dist 0.83 m，超出
# native_route 的 ENDPOINT_TOLERANCE=0.25），整条上船路线判空。
#
# 四轮合成探针（godot/tools/probe_region_edge_join{,2,3,4}.gd）实测的规律：
#   1. 斜坡顶边必须是一条**整边**，按甲板切点细分 -> 13 个 edge error、断连 ❌
#   2. 坡脚必须落在踏台网格的**边界边**上；落在踏台内部 -> 断连 ❌（第三轮 F/G/H）
#   3. 坡脚是踏台边界的一个**子段**即可连通，不需要把踏台切开（第四轮 I）
#   4. 坡面必须走**踏步鼻线**：旧坡面 (2.50,0.35)->(1.84,0.94) 会让脚陷进可见
#      踏步最多 0.25 m（低踏顶 0.60、高踏顶 0.90 都高于坡面）
#
# 而 SUPPORT_TOL 是按距离填缝的，它把**外沿**也一起外扩了 0.05 m：
# 甲板真实前缘在 y=-1.79（x<=1.40）/ -1.77（x>=1.45），可达域却伸到 y=-1.84，
# 且最外一行只剩 x 0.98..1.44（x>=1.45 那侧够不到）。直接拿它当坡顶，
# 坡面只有 0.46 m 宽、还悬在甲板外的空气上。
#
# 所以把可达域裁到下面两条线，让两端各成为一条干净的直线边界：
#   甲板侧 y=-1.78：可达域实测 x 0.98..1.74（宽 0.76 m），是甲板网格的外沿边
#   踏台侧 y=-2.79：可达域实测 x 0.44..2.28，坡脚 0.80..1.90 是它的子段
# 两条线都必须落在栅格线上（CELL=0.02，dy0=-2.0 / py0=-3.45），
# 否则裁出来的边界会带 2 cm 的量化台阶，坡面就对不上边。
DECK_CLIP_Y = -1.78       # 甲板侧裁切线（同时是坡顶）
PLATFORM_CLIP_Y = -2.79   # 踏台侧裁切线（同时是坡脚）
# 坡面几何（Blender y；Godot z = -y）：
#   顶段平板 y -1.78..-2.12 @ z=0.94  —— 填掉甲板前缘到高踏之间的缺口
#   鼻线坡面 y -2.12..-2.79，z 0.94->0.35，斜率 0.8806 / 41.4°（< 48°）
# 鼻线校验：y=-2.50（低踏外沿）坡面 0.6054 > 顶 0.60；y=-2.16（高踏外沿）0.9048 > 0.90。
RAMP_FLAT_Y = -2.12       # 平板与坡面的折线
RAMP_TOP_X = (0.98, 1.74) # 顶边 = 甲板登船口可达走廊整条边
RAMP_FOOT_X = (0.80, 1.90)  # 坡脚 = 台阶 footprint，是踏台边界的子段
# 台阶可见踏步的 footprint（物理坡面与导航面共用同一组 x）。
STEP_X = (0.80, 1.90)


def collect(scene):
    """返回 {asset_key: [(a, b, c)]}，世界坐标三角形。"""
    out = {}
    for o in scene.objects:
        if o.instance_type != 'COLLECTION' or o.instance_collection is None:
            continue
        key = o.get('asset_key')
        lst = out.setdefault(key, [])
        for ob in o.instance_collection.all_objects:
            if ob.type != 'MESH':
                continue
            me = ob.data
            mw = o.matrix_world @ ob.matrix_world
            vs = [mw @ v.co for v in me.vertices]
            for p in me.polygons:
                idx = list(p.vertices)
                for i in range(1, len(idx) - 1):
                    lst.append((vs[idx[0]], vs[idx[i]], vs[idx[i + 1]]))
    return out


def point_tri_dist2(px, py, a, b, c):
    """点到三角形在 XY 平面的距离平方（内部为 0）。"""
    pa, pb, pc = (a.x, a.y), (b.x, b.y), (c.x, c.y)
    area = (pb[0] - pa[0]) * (pc[1] - pa[1]) - (pc[0] - pa[0]) * (pb[1] - pa[1])
    if abs(area) > 1e-12:
        w0 = ((pb[0] - px) * (pc[1] - py) - (pc[0] - px) * (pb[1] - py)) / area
        w1 = ((pc[0] - px) * (pa[1] - py) - (pa[0] - px) * (pc[1] - py)) / area
        if w0 >= 0 and w1 >= 0 and w0 + w1 <= 1:
            return 0.0
    best = 1e18
    for p, q in ((pa, pb), (pb, pc), (pc, pa)):
        dx, dy = q[0] - p[0], q[1] - p[1]
        l2 = dx * dx + dy * dy
        t = 0.0 if l2 < 1e-18 else max(0.0, min(1.0, ((px - p[0]) * dx + (py - p[1]) * dy) / l2))
        ex, ey = p[0] + t * dx - px, p[1] + t * dy - py
        best = min(best, ex * ex + ey * ey)
    return best


def band(tris, lo, hi):
    return [t for t in tris if max(t[0].z, t[1].z, t[2].z) >= lo and min(t[0].z, t[1].z, t[2].z) <= hi]


def raster_mark(tri_list, x0, y0, nx, ny, reach, grid):
    """把到 tri_list 中任一三角形 XY 距离 <= reach 的格子置 True。"""
    r2 = reach * reach
    for a, b, c in tri_list:
        minx = min(a.x, b.x, c.x) - reach
        maxx = max(a.x, b.x, c.x) + reach
        miny = min(a.y, b.y, c.y) - reach
        maxy = max(a.y, b.y, c.y) + reach
        i0 = max(0, int((minx - x0) / CELL))
        i1 = min(nx - 1, int((maxx - x0) / CELL))
        j0 = max(0, int((miny - y0) / CELL))
        j1 = min(ny - 1, int((maxy - y0) / CELL))
        if i1 < i0 or j1 < j0:
            continue
        for j in range(j0, j1 + 1):
            py = y0 + (j + 0.5) * CELL
            row = grid[j]
            for i in range(i0, i1 + 1):
                if row[i]:
                    continue
                px = x0 + (i + 0.5) * CELL
                if point_tri_dist2(px, py, a, b, c) <= r2:
                    row[i] = True


def flood(seed_cells, nx, ny, free):
    """从种子做 4 邻 BFS，返回可达格子集合。"""
    seen = [[False] * nx for _ in range(ny)]
    stack = []
    for i, j in seed_cells:
        if 0 <= i < nx and 0 <= j < ny and free[j][i] and not seen[j][i]:
            seen[j][i] = True
            stack.append((i, j))
    while stack:
        i, j = stack.pop()
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            p, q = i + di, j + dj
            if 0 <= p < nx and 0 <= q < ny and free[q][p] and not seen[q][p]:
                seen[q][p] = True
                stack.append((p, q))
    return {(i, j) for j in range(ny) for i in range(nx) if seen[j][i]}


def greedy_rects(cells, x0, y0):
    """贪心最大矩形分解：反复取面积最大的全 1 子矩形。矩形数远少于按行合并。"""
    rows = {}
    for (i, j) in cells:
        rows.setdefault(j, set()).add(i)
    grid = {j: set(v) for j, v in rows.items()}
    out = []
    while grid:
        best = None
        for j in sorted(grid):
            if not grid[j]:
                continue
            xs = sorted(grid[j])
            runs = []
            start = prev = xs[0]
            for x in xs[1:]:
                if x == prev + 1:
                    prev = x
                    continue
                runs.append((start, prev))
                start = prev = x
            runs.append((start, prev))
            for i0, i1 in runs:
                j1 = j
                while j1 + 1 in grid and all(x in grid[j1 + 1] for x in range(i0, i1 + 1)):
                    j1 += 1
                area = (i1 - i0 + 1) * (j1 - j + 1)
                if best is None or area > best[0]:
                    best = (area, i0, i1, j, j1)
        if best is None:
            break
        _, i0, i1, j0, j1 = best
        out.append((i0, i1, j0, j1))
        for j in range(j0, j1 + 1):
            grid[j].difference_update(range(i0, i1 + 1))
            if not grid[j]:
                del grid[j]
    # Godot 局部 (x, z=-y)：矩形用 (x, z, w, d)。
    rects = []
    for i0, i1, j0, j1 in out:
        xa = x0 + i0 * CELL
        xb = x0 + (i1 + 1) * CELL
        ya = y0 + j0 * CELL
        yb = y0 + (j1 + 1) * CELL
        rects.append([round(xa, 4), round(-yb, 4), round(xb - xa, 4), round(yb - ya, 4)])
    rects.sort()
    return rects


def wide_layout(scene, data, spec):
    """v002: derive a centre-safe navigable domain at the unchanged avatar scale.

    A grid cell is valid only when its centre and four foot probes are on real
    deck boards/substrate. Obstacles are inflated by the capsule and grid error;
    the exposed ramp joins the domain on exactly two authored cut lines.
    """
    global CELL
    CELL = .08
    radius = BODY_RADIUS
    deck_top, platform_top = spec['deck_surface_m'], spec['platform_surface_m']
    ramp = spec['ramp']
    top, flat, foot = ramp['top_z'], ramp['flat_end_z'], ramp['foot_z']
    lx, rx = ramp['physical_x']
    nx0, nx1 = ramp['nav_x']
    # Use the same lattice on both ends. Its coarser cells keep the exact
    # navigation mesh's edges above the Godot map cell_size (0.05 m).
    assert abs(top/CELL-round(top/CELL)) < 1e-5 and abs(foot/CELL-round(foot/CELL)) < 1e-5
    assert abs(nx0/CELL-round(nx0/CELL)) < 1e-5 and abs(nx1/CELL-round(nx1/CELL)) < 1e-5
    def domain(support, height, window, extra_support=()):
        x0, x1, y0, y1 = window
        x0, y0 = math.floor(x0/CELL)*CELL, math.floor(y0/CELL)*CELL
        nx, ny = math.ceil((x1-x0)/CELL), math.ceil((y1-y0)/CELL)
        sup = [[False]*nx for _ in range(ny)]
        raster_mark(band(support, height-.04, height+.02), x0, y0, nx, ny, .028, sup)
        for y in range(ny):
            py=y0+(y+.5)*CELL
            for x in range(nx):
                px=x0+(x+.5)*CELL
                if any(a<=px<=b and c<=py<=d for a,b,c,d in extra_support):
                    sup[y][x]=True
        blk = [[False]*nx for _ in range(ny)]
        for key,tris in data.items():
            if key in NOT_OBSTACLE or key=='water_purifier': continue
            raster_mark(band(tris, height+.045,height+CLEAR_ABOVE),x0,y0,nx,ny,radius+.035,blk)
        # Reject the last row of unsupported cells at open edges. At the two
        # stair interfaces the real flat/slope provides the continuation.
        reach_cells = math.ceil(.18/CELL)
        free = [[False]*nx for _ in range(ny)]
        for j in range(reach_cells,ny-reach_cells):
            for i in range(reach_cells,nx-reach_cells):
                if not sup[j][i] or blk[j][i]: continue
                if all(sup[j+dj][i+di] for di,dj in ((reach_cells,0),(-reach_cells,0),(0,reach_cells),(0,-reach_cells))):
                    free[j][i]=True
        return x0,y0,nx,ny,free
    # The solid top entry is genuine support, from the deck edge to the first
    # descending tread. Keep the outer part only in the ramp area, not twice.
    dx0,dy0,nx,ny,free=domain(data['deck_floor'],deck_top,(-8.8,8.4,-4.4,4.4),
                              ((lx,rx,-flat,-top+.12),))
    seeds=[]
    for j in range(ny):
        py=dy0+(j+.5)*CELL
        if not -top<=py<=-top+.28: continue
        for i in range(nx):
            if nx0<=dx0+(i+.5)*CELL<=nx1: seeds.append((i,j))
    reach=flood(seeds,nx,ny,free)
    reach={(i,j) for i,j in reach if dy0+j*CELL>=-top-1e-7}
    # The ramp and deck use one uninterrupted edge, even if the deck interior
    # has larger rectangles. Verify that the entire intended interface is free.
    top_row=int(round((-top-dy0)/CELL))
    top_columns=[i for i in range(nx) if nx0<dx0+(i+.5)*CELL<nx1]
    assert top_columns and all((i,top_row) in reach for i in top_columns), 'deck/ramp interface obstructed'
    pleft=ramp['center_x']-ramp['platform_width']*.5
    pright=ramp['center_x']+ramp['platform_width']*.5
    outer=ramp['platform_outer_z']
    px0,py0,pnx,pny,pfree=domain(data['boarding_platform'],platform_top,
                                (pleft-.5,pright+.5,-outer-.5,-foot+.6),
                                ((lx,rx,-foot-.10,-foot+.28),))
    p_cells={(i,j) for j in range(pny) for i in range(pnx) if pfree[j][i] and py0+(j+1)*CELL<=-foot+1e-7}
    assert p_cells, 'platform has no safe foot positions'
    for i in range(pnx):
        if nx0<px0+(i+.5)*CELL<nx1:
            assert (i,int(round((-foot-py0)/CELL))-1) in p_cells, 'platform/ramp interface obstructed'
    step_noses=[[round(flat+(i+1)*(foot-flat)/ramp['step_count'],6),
                 round(deck_top-(i+1)*(deck_top-platform_top)/ramp['step_count'],6)]
                 for i in range(ramp['step_count'])]
    seats=[]
    for ob in scene.objects:
        if ob.get('asset_key')!='bar_stool': continue
        p=ob.location
        stand=(float(p.x),-float(p.y)+spec['seat']['stand_offset_m'])
        i,j=math.floor((stand[0]-dx0)/CELL),math.floor((-stand[1]-dy0)/CELL)
        assert (i,j) in reach, 'seat %s stand not reachable: %s'%(ob.name,stand)
        seats.append({'index':int(ob['instance_index']),'stand_local':[stand[0],deck_top,stand[1]],
                      'seat_local':[p.x,p.z+spec['seat']['seat_height_m'],-p.y]})
    assert len(seats)==4
    # The stationary barista is behind the counter, on the same true deck.
    bx,by,bz=spec['barista_local_godot']
    bi,bj=math.floor((bx-dx0)/CELL),math.floor((-bz-dy0)/CELL)
    assert 0<=bi<nx and 0<=bj<ny and free[bj][bi], 'barista has no clear standing space'
    free_count=sum(sum(row) for row in free)
    area=CELL*CELL
    return {'schema_version':3,'cell':CELL,'body_radius':radius,'support_tol':.028,
            'deck_top':deck_top,'platform_top':platform_top,
            'deck_rects_godot':greedy_rects(reach,dx0,dy0),
            'platform_rects_godot':greedy_rects(p_cells,px0,py0),
            'deck_free_area_m2':round(free_count*area,4),
            'deck_reachable_area_m2':round(len(reach)*area,4),
            'deck_unreachable_area_m2':round((free_count-len(reach))*area,4),
            'platform_area_m2':round(len(p_cells)*area,4),
            'ramp':{'top_x':[nx0,nx1],'foot_x':[nx0,nx1],'physical_x':[lx,rx],
                    'y_top':-top,'y_flat':-flat,'y_foot':-foot,'z_top':deck_top,'z_foot':platform_top,
                    'thickness':ramp['thickness'],'step_noses':step_noses},
            'seats':sorted(seats,key=lambda s:s['index']), 'barista_local_godot':[bx,by,bz],
            'dock_center_x':ramp['center_x'],'dock_outer_z':outer+.02}


def main():
    scene = bpy.data.scenes[SCENE]
    data = collect(scene)
    plan = json.loads(Path(bpy.data.filepath).with_name('component_plan.json').read_text())
    if 'layout_revision' in plan:
        result=wide_layout(scene,data,plan['layout_revision'])
        Path(OUT).write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
        print('[walkable] v002 deck %.3f m2 reachable, platform %.3f m2, %d rects, %d reachable stands'%(
            result['deck_reachable_area_m2'],result['platform_area_m2'],len(result['deck_rects_godot']),len(result['seats'])))
        return

    # ---- 甲板 ----
    dx0, dx1, dy0, dy1 = -5.0, 4.8, -2.0, 2.0
    nx = int(round((dx1 - dx0) / CELL))
    ny = int(round((dy1 - dy0) / CELL))
    sup = [[False] * nx for _ in range(ny)]
    raster_mark(band(data['deck_floor'], DECK_TOP - 0.03, DECK_TOP + 0.03),
                dx0, dy0, nx, ny, SUPPORT_TOL, sup)
    blk = [[False] * nx for _ in range(ny)]
    lo, hi = DECK_TOP + CLEAR_BELOW, DECK_TOP + CLEAR_ABOVE
    for key, tris in data.items():
        if key in NOT_OBSTACLE:
            continue
        raster_mark(band(tris, lo, hi), dx0, dy0, nx, ny, BODY_RADIUS, blk)
    free = [[sup[j][i] and not blk[j][i] for i in range(nx)] for j in range(ny)]

    seeds = [(i, int((SEED_Y - dy0) / CELL))
             for i in range(nx) if SEED_X[0] <= dx0 + (i + 0.5) * CELL <= SEED_X[1]]
    reach = flood(seeds, nx, ny, free)
    # 裁掉甲板可达域在登船口外沿的那一圈（见 DECK_CLIP_Y 注释）：
    # SUPPORT_TOL 把外沿也外扩了 0.05 m，裁掉后外沿才是一条干净的直线边界，
    # 斜坡顶边才能与甲板网格整条共边。
    reach = {(i, j) for (i, j) in reach if dy0 + j * CELL >= DECK_CLIP_Y - 1e-9}

    # ---- 登船踏台：平台面 0.35（台阶走连续斜坡，斜坡面由碰撞脚本生成）----
    px0, px1, py0, py1 = 0.40, 2.30, -3.45, -2.45
    pnx = int(round((px1 - px0) / CELL))
    pny = int(round((py1 - py0) / CELL))
    psup = [[False] * pnx for _ in range(pny)]
    raster_mark(band(data['boarding_platform'], PLATFORM_TOP - 0.03, PLATFORM_TOP + 0.03),
                px0, py0, pnx, pny, SUPPORT_TOL, psup)
    pblk = [[False] * pnx for _ in range(pny)]
    plo, phi = PLATFORM_TOP + CLEAR_BELOW, PLATFORM_TOP + CLEAR_ABOVE
    for key, tris in data.items():
        if key in NOT_OBSTACLE or key == 'boarding_platform':
            continue
        raster_mark(band(tris, plo, phi), px0, py0, pnx, pny, BODY_RADIUS, pblk)
    pfree = [[psup[j][i] and not pblk[j][i] for i in range(pnx)] for j in range(pny)]
    # 裁掉踏台**内侧**那一圈（z < 2.79，Blender y > -2.79），让坡脚正好落在
    # 踏台网格的边界边上。坡脚落在踏台内部会断连（第三轮探针 F/G/H 全断）。
    # 代价：平台内侧 0.29 m（台阶 footprint 之后那一条）不再进导航网格 ——
    # 物理上平台板仍在碰撞里、角色站得住，只是导航不覆盖，如实登记。
    # 判据用格子的**上沿**（py0+(j+1)*CELL），保证整格都在裁切线外侧，
    # 这样矩形边界才正好落在裁切线上；用下沿会多留一格、边界偏出 2 cm。
    p_cells = {(i, j) for j in range(pny) for i in range(pnx)
               if pfree[j][i] and py0 + (j + 1) * CELL <= PLATFORM_CLIP_Y + 1e-9}

    # ---- 台阶与踏台接口：供装配脚本生成连续斜坡 ----
    step = [t for t in data['boarding_platform']
            if all(abs(v.z - 0.90) < 0.02 or abs(v.z - 0.60) < 0.02 for v in t)]
    sx = sorted({round(v.x, 3) for t in step for v in t})
    sy = sorted({round(v.y, 3) for t in step for v in t})
    sz = sorted({round(v.z, 3) for t in step for v in t})

    free_cells = sum(1 for j in range(ny) for i in range(nx) if free[j][i])
    area = CELL * CELL
    result = {
        'schema_version': 2,
        'cell': CELL,
        'body_radius': BODY_RADIUS,
        'support_tol': SUPPORT_TOL,
        'deck_top': DECK_TOP,
        'platform_top': PLATFORM_TOP,
        'seed_x': list(SEED_X),
        'seed_y': SEED_Y,
        'deck_rects_godot': greedy_rects(reach, dx0, dy0),
        'platform_rects_godot': greedy_rects(p_cells, px0, py0),
        'deck_free_area_m2': round(free_cells * area, 4),
        'deck_reachable_area_m2': round(len(reach) * area, 4),
        'deck_reachable_cells': len(reach),
        'deck_unreachable_area_m2': round((free_cells - len(reach)) * area, 4),
        'platform_area_m2': round(len(p_cells) * area, 4),
        # 斜坡导航面：顶段平板 + 鼻线坡面，两端与甲板/踏台边界共边
        # （见 DECK_CLIP_Y / PLATFORM_CLIP_Y / RAMP_* 注释与四轮合成探针）。
        'ramp': {
            'top_x': list(RAMP_TOP_X),
            'foot_x': list(RAMP_FOOT_X),
            'y_top': DECK_CLIP_Y,
            'y_flat': RAMP_FLAT_Y,
            'y_foot': PLATFORM_CLIP_Y,
            'z_top': DECK_TOP,
            'z_foot': PLATFORM_TOP,
            'step_x': list(STEP_X),
        },
        'step_x_range': [sx[0], sx[-1]] if sx else None,
        'step_y_range': [sy[0], sy[-1]] if sy else None,
        'step_z_levels': sz,
    }
    if reach:
        xs = [dx0 + i * CELL for i, _ in reach]
        ys = [dy0 + j * CELL for _, j in reach]
        result['deck_reachable_bbox'] = [round(min(xs), 4), round(min(ys), 4),
                                         round(max(xs) + CELL, 4), round(max(ys) + CELL, 4)]
    with open(OUT, 'w', encoding='utf-8') as fh:
        json.dump(result, fh, ensure_ascii=False, indent=2)
    print('[walkable] deck free=%.3f m2 reachable=%.3f m2 (%.1f%%) rects=%d; '
          'platform=%.3f m2 rects=%d'
          % (result['deck_free_area_m2'], result['deck_reachable_area_m2'],
             100.0 * len(reach) / max(1, free_cells), len(result['deck_rects_godot']),
             result['platform_area_m2'], len(result['platform_rects_godot'])))
    print('[walkable] step x=%s y=%s z=%s'
          % (result['step_x_range'], result['step_y_range'], result['step_z_levels']))


if __name__ == '__main__':
    main()
