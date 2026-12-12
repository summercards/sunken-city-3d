"""生成家园海底**宽叶巨藻（海带林）**的贴图图集：一张透明 PNG，四列 × 三档 LOD 变体。

  Blender -b --python tools/blender/underwater_seaweed/make_kelp_atlas.py -- \
      --out godot/assets/textures/vegetation/kelp_atlas.png

为什么要单独一张图集（而不是往 seaweed_atlas.png 里加列）：
  · 巨藻要 **20 m 起步**（用户口径：「高的海草至少 20 米起步，不然感受不出来」），
    一株上有 50–60 片大叶，层层叠叠。
  · 格子必须是 512×2048（1:4）：256 px 宽的格子横向只有 113 px 可伸展，
    叶片长度被卡死在 100 px、只能画短叶 —— 实拍读成「蕨叶」而不是参考图里的海带林。
  · 形态结构完全不同：巨藻是「一根主茎 + 沿途密集交替长出的大叶 + 叶柄基部的气囊」，
    海带是「一丛从根部长出来的带状叶」。
  · 网格也不一样：巨藻 20 m 高要 24 段才扭得顺滑（海带是 8 段）。

图集布局（每格 512×2048，整张 2048×6144）：
  列 = 四种形态（0 标准成株 / 1 高茎密叶 / 2 宽叶丛 / 3 幼株）
  行 = 三档 LOD（0 近景：叶脉 + 褶皱 + 气囊 / 1 中景：只留轮廓与明暗 / 2 远景：更少叶更宽）
  行 0 在图像顶部，行 2 在底部；着色器按 LOD 档位换算 V 起点（与另两张图集同口径）。

口径：
  · 根在底部中央（V = 0），尖在顶部（V = 1）。
  · 主茎自下而上略有弯曲、贯通整株；叶片从主茎两侧**密集交替**伸出，
    每片带一段叶柄与一个气囊，叶片中段以后因重量明显下垂。
  · 颜色走「水下橄榄褐黄」：真实巨藻是褐藻门的，深水光下偏橄榄褐，
    与现有亮绿海带拉开一个色相 —— 这是玩家能一眼分出两种东西的关键。
  · Alpha 只有两级：0 或 1 的软边过渡，着色器用 alpha scissor 走不透明深度路径。

⚠️⚠️ 叶片必须用「中线弧线 + 逐像素最近距离」画（前六版全错在这里）：
   前六版用「直线方向投影估 s，再按 s 加下垂量修正」。那个方法里 s 的等值线
   **永远垂直于初始方向**，叠加下垂后叶片被压短成卵形 —— 于是无论怎么调
   长度 / 半宽 / 下垂系数，实拍都读成「一根茎上挂着一串橡树叶」
   （左右严格交替、间距均匀、叶片宽圆、整体往上斜插）。
   正确做法：先按切线角积分出一条中线弧（θ 从初始仰角渐变到末端下垂角），
   再对每个像素求到中线的最近距离 d 与对应进度 s，d < 半宽(s) 即在叶片内。
   这样长度、宽度、下垂量、波浪边互相独立，可以逐项对准参考图。

⚠️ 像素空间参数化：格子是 512×2048，横向 1.0 单位 = 256 px 而纵向 1.0 单位 = 2048 px。
   拿 (x, v) 直接当二维坐标算角度会把 45° 画成近乎竖直。
   本文件一律用像素坐标 (px, py)：px ∈ [-256, 256]（0 = 主茎），py ∈ [0, 2048]（0 = 根）。
   数组索引 = [py, px + 256]（bpy 的 pixels 从下往上，所以数组第 0 行就是根）。
"""

import math
import sys
from pathlib import Path

import numpy as np


CELL_W = 512
CELL_H = 2048
COLUMNS = 4
ROWS = 3
ATLAS_W = CELL_W * COLUMNS
ATLAS_H = CELL_H * ROWS

# 图集格内留边。
#
# ⚠️⚠️ 必须与着色器的 CELL_INSET **逐像素对齐**，否则生成器画出去的部分被着色器夹掉，
# 表现就是「叶片 / 主茎在株顶被齐刷刷切平」（用户 2026-12-11：「顶部会有切边」）。
#   着色器 `seaweed_card.gdshader`：`v = clamp(height, CELL_INSET, 1.0 - CELL_INSET)`，
#   CELL_INSET = 0.03 → 格内实际只采 py ∈ [61.44, 1986.56]。
#   早先这里写的是 TOP_MARGIN = 12 / BOTTOM_MARGIN = 8：生成器允许画到 py ≤ 2036，
#   着色器只采到 1986.56 —— **顶部约 50 px 被硬切**；主茎的收尖
#   （smoothstep(0.975, 0.997, v) → py 1996–2041）整段落在可见范围之外，
#   于是主茎在株顶是齐头断的。
#   横向同理：着色器 u 夹 [0.03, 0.97] → px ∈ [-240.6, 240.6]，SIDE_MARGIN 必须 ≥ 15.4。
SHADER_CELL_INSET = 0.03
INSET_X_PX = SHADER_CELL_INSET * CELL_W     # 15.36
INSET_Y_PX = SHADER_CELL_INSET * CELL_H     # 61.44
# 留 2–3 px 余量给软边与 mip 取样。
SIDE_MARGIN = math.ceil(INSET_X_PX) + 2.0
BOTTOM_MARGIN = math.ceil(INSET_Y_PX) + 2.0
TOP_MARGIN = math.ceil(INSET_Y_PX) + 2.0

# 中线采样段数。56 段对 280 px 长的叶片约 5 px 一段，弧线足够顺滑。
CURVE_STEPS = 56


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = {}
    for i in range(0, len(argv), 2):
        out[argv[i].lstrip("-")] = argv[i + 1]
    if "out" not in out:
        raise SystemExit("缺少 --out")
    return out


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def value_noise(shape, scale, seed):
    """无外部依赖的平铺值噪声，够给叶片加一点有机的不均匀。"""
    rng = np.random.default_rng(seed)
    h, w = shape
    grid_h = max(2, int(h / scale) + 2)
    grid_w = max(2, int(w / scale) + 2)
    grid = rng.random((grid_h, grid_w))
    ys = np.arange(h) / scale
    xs = np.arange(w) / scale
    y0 = np.floor(ys).astype(int)
    x0 = np.floor(xs).astype(int)
    fy = (ys - y0)[:, None]
    fx = (xs - x0)[None, :]
    fy = fy * fy * (3.0 - 2.0 * fy)
    fx = fx * fx * (3.0 - 2.0 * fx)
    a = grid[y0][:, x0]
    b = grid[y0][:, x0 + 1]
    c = grid[y0 + 1][:, x0]
    d = grid[y0 + 1][:, x0 + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def scalar_noise(seed):
    return float(value_noise((1, 1), 1.0, seed)[0, 0])


# —— 配色（sRGB 美术色，**不是**线性值）——
# ⚠️ 与 make_seaweed_atlas.py 同口径：bpy 落盘不做色彩管理，Godot 采样器带 source_color 会再解码一次。
#   按线性意图写值会被二次压暗到近乎纯黑。
#
# 参考图是海带林：主茎褐黄、叶片橄榄褐，逆光处透出黄绿。
# 现有长海带是亮绿 —— 两者色相必须拉开，否则玩家分不出「长海带」和「巨藻」。
#
# ⚠️⚠️ 叶片是**纯色渐变**，不画任何纹理（用户 2026-12-11：「贴图太写实了……可以用纯色的」）。
#   早先画了六层写实细节：纵向细纹（streak）、主脉（midrib）、侧脉（veins）、
#   波浪边（ruffle）、褶皱明暗（fold）、边缘提亮（rim）。实拍读成「照片贴上去的叶子」，
#   与整个低多边形场景的平涂风格不搭；而且那些细节在 20 m 高、叶片只有几十像素的
#   株上根本分辨不出，只会糊成一片脏噪声。
#   现在只留两样东西：
#     ① 根 → 尖的**平滑渐变**（BLADE_ROOT → BLADE_MID → BLADE_TIP）；
#     ② 叠印时的**深度压暗**（depth_dim，见 render_column）—— 一片一片分得开靠的是这个，
#        不是纹理。
STIPE_ROOT = np.array([0.300, 0.235, 0.105])
STIPE_TIP = np.array([0.520, 0.440, 0.185])
BLADE_ROOT = np.array([0.250, 0.270, 0.095])
BLADE_MID = np.array([0.440, 0.430, 0.135])
BLADE_TIP = np.array([0.640, 0.580, 0.190])
BLADDER = np.array([0.780, 0.630, 0.240])


def _stamp_box(color, alpha, mask, shade, i0, i1, j0, j1):
    """在包围盒内按遮罩把这一层盖上去；alpha 取并集。

    ⚠️ 只在包围盒里盖，不要整格 `np.where` —— 一格 2048×512×3，一株 60 片叶，
    整格盖 12 格就是几十亿次元素操作，生成一次要几分钟。

    ⚠️ `mask` / `shade` 是**全格**尺寸，这里按包围盒切片后再比 ——
    直接拿全格 mask 去比盒内的 alpha 会广播失败。
    """
    sub_alpha = alpha[i0:i1, j0:j1]
    sub_color = color[i0:i1, j0:j1]
    sub_mask = mask[i0:i1, j0:j1]
    sub_shade = shade[i0:i1, j0:j1]
    take = sub_mask > sub_alpha
    sub_color[take] = sub_shade[take]
    sub_alpha[:] = np.maximum(sub_alpha, sub_mask)


def blade_layer(shape, side, base_x, base_y, length, half_px,
                theta0_deg, theta1_deg, curve_pow, seed, detail, top_margin_px,
                root_half_px=None):
    """一片巨藻叶片。返回 (全格 mask, 全格 shade, 包围盒)。

    中线：从叶柄 (base_x, base_y) 出发，切线角从 `theta0_deg`（初始仰角）按
    `curve_pow` 渐变到 `theta1_deg`（末端角，负数 = 往下），积分得到弧线。

    半宽 profile（披针形长带）：叶柄处窄 → 前 16% 迅速展开 → 中段保持最宽 →
    后 65% 渐尖。`half_px` 是最宽处的半宽。

    `root_half_px`：叶柄基部的半宽，**不跟随 `half_px` 缩放**（2026-12-11）。
      早先基部是 `half_px * 0.30` —— 叶片收窄到 11–13.5 px 之后基部只剩 3.3–4.1 px，
      比主茎半宽（5.6–6.7 px）还窄，整株中间会**露一条贯穿首尾的缝**
      （`tools/_probe_gap` 没有，靠实拍发现的）。
      现在基部按主茎半宽给（默认 = `half_px` 的 0.62 倍，最小 7.5 px），
      叶片收多窄都不会露缝。

    ⚠️⚠️ 长度是**精确求解**的，不是迭代试出来的：
      中线对长度是线性的（cx = base_x + kx·length），所以「最长能画多长」有闭式解 ——
      横向 (limit - side·base_x) / |kx|max、纵向 (格顶 - base_y) / ky_max，取两者较小值。
      早先这里是 `for _ in range(10): ... length *= 0.86` 的迭代收缩：溢出 3 px 的叶片
      也要连缩 14%，株顶那 15% 的叶片被砍成随机短叶（用户 2026-12-11：「可以长一些」）。
      精确求解只砍真正溢出的量，其余叶片保持原长。
    ⚠️ 纵向留 `top_margin_px` 的**随机余量**：否则被砍的叶片叶尖全部落在同一条水平线上，
      即使没被着色器切掉，读起来仍是一道「切边」。
    """
    h, w = shape
    half_cell = CELL_W * 0.5
    n = CURVE_STEPS
    s_lin = np.linspace(0.0, 1.0, n)
    theta = np.radians(theta0_deg + (theta1_deg - theta0_deg) * (s_lin ** curve_pow))
    dx = np.cos(theta) * side
    dy = np.sin(theta)
    step_x = 0.5 * (dx[1:] + dx[:-1])
    step_y = 0.5 * (dy[1:] + dy[:-1])
    # 单位长度下的中线偏移（长度乘上去就是像素位移）。
    kx = np.concatenate([[0.0], np.cumsum(step_x)]) / (n - 1)
    ky = np.concatenate([[0.0], np.cumsum(step_y)]) / (n - 1)
    kx_reach = float(np.abs(kx).max())
    ky_reach = float(ky.max())

    # —— 长度：精确求解，绝不迭代 ——
    limit_x = half_cell - SIDE_MARGIN
    limit_y = CELL_H - TOP_MARGIN - top_margin_px
    fits_x = (limit_x - side * base_x) / max(kx_reach, 1e-6)
    fits_y = (limit_y - base_y) / max(ky_reach, 1e-6)
    length = max(min(length, fits_x, fits_y), 40.0)

    cx = base_x + kx * length
    cy = base_y + ky * length

    pad = half_px * 1.9 + 8.0
    j0 = max(0, int(math.floor(cx.min() - pad)) + int(half_cell))
    j1 = min(w, int(math.ceil(cx.max() + pad)) + int(half_cell))
    i0 = max(0, int(math.floor(cy.min() - pad)))
    i1 = min(h, int(math.ceil(cy.max() + pad)))
    if j1 - j0 < 2 or i1 - i0 < 2:
        return np.zeros(shape), np.zeros((h, w, 3)), (0, 0, 0, 0)

    # —— 逐像素求到中线的最近距离 d 与对应进度 s ——
    bx = (cx[1:] - cx[:-1])[None, None, :]
    by = (cy[1:] - cy[:-1])[None, None, :]
    ax = cx[:-1][None, None, :]
    ay = cy[:-1][None, None, :]
    X = (np.arange(j0, j1) - half_cell)[None, :, None]
    Y = np.arange(i0, i1)[:, None, None]
    t = np.clip(((X - ax) * bx + (Y - ay) * by) / np.maximum(bx * bx + by * by, 1e-6), 0.0, 1.0)
    dist = np.hypot(X - (ax + t * bx), Y - (ay + t * by))
    pick = np.argmin(dist, axis=2)
    d = np.take_along_axis(dist, pick[..., None], axis=2)[..., 0]
    s = (pick + np.take_along_axis(t, pick[..., None], axis=2)[..., 0]) / (n - 1)

    box = (i1 - i0, j1 - j0)
    # —— 半宽：披针形长带 ——
    # ⚠️ 叶柄基部要盖过主茎中线（否则整株中间露一条贯穿首尾的缝）。
    #   基部宽度走 `root_half_px`（默认 max(half_px*0.62, 7.5)），**不随叶片收窄而缩**：
    #   2026-12-11 叶片半宽从 22–25 px 收到 11–13.5 px 之后，
    #   原来的 `half_px * 0.30` 只剩 3.3–4.1 px，比主茎半宽（5.6–6.7 px）还窄 → 露缝。
    #
    # ⚠️⚠️ 收尖段 2026-12-11 改「饱满」：
    #   原来 38% 起按 `1 - 0.94·smoothstep^1.25` 收 —— 到 60% 处只剩 80%、75% 处 46%、
    #   90% 处 14%，整片叶越往上越细，读成一根针（用户：「不要这么尖尖的」）。
    #   现在 66% 之前**保持全宽**，之后按**椭圆弧**收圆（`sqrt(1 - u²)`）——
    #   圆弧在起点处切线竖直（无折角），到叶尖处切线水平（圆润收口），不是针尖。
    #   对比（s → 相对半宽）：
    #     旧  0.60→0.80  0.75→0.46  0.90→0.14  1.00→0.06
    #     新  0.60→1.00  0.75→0.93  0.90→0.66  1.00→0.00
    root_half = max(half_px * 0.62, 7.5) if root_half_px is None else root_half_px
    tip_u = np.clip((s - 0.66) / 0.34, 0.0, 1.0)
    tip_round = np.sqrt(np.maximum(1.0 - tip_u * tip_u, 0.0))
    half = (root_half + (half_px - root_half) * smoothstep(0.0, 0.14, s)) * tip_round
    # ⚠️ 不画波浪边（ruffle）：用户要纯色。边缘只用一条 1.4 px 的软边过渡。
    mask = smoothstep(half + 1.4, half - 1.4, d)

    # —— 着色：**只有**根 → 尖的平滑渐变 ——
    # ⚠️ 早先这里叠了六层写实细节（纵向细纹 / 主脉 / 侧脉 / 波浪边 / 褶皱明暗 / 边缘提亮），
    #   用户 2026-12-11 判「太写实」，全部去掉。叶片一片一片分得开靠的是叠印时的
    #   深度压暗（depth_dim），不是纹理。
    body = BLADE_ROOT * (1 - smoothstep(0.0, 0.45, s)[..., None]) \
        + BLADE_MID * smoothstep(0.0, 0.45, s)[..., None]
    body = body * (1 - smoothstep(0.45, 1.0, s)[..., None]) \
        + BLADE_TIP * smoothstep(0.45, 1.0, s)[..., None]

    full_mask = np.zeros(shape)
    full_mask[i0:i1, j0:j1] = mask
    full_shade = np.zeros((h, w, 3))
    full_shade[i0:i1, j0:j1] = np.clip(body, 0.0, 1.0)
    return full_mask, full_shade, (i0, i1, j0, j1)


def bladder_layer(shape, side, base_x, base_y):
    """叶柄基部的气囊：一个小球，巨藻靠它把叶片浮起来。

    ⚠️⚠️ **已停用**（2026-12-11 用户判「最好是在简单一些」）：实拍里这一串小球
    在 20–32 m 高的株上只有几个像素，读成「主茎上挂着一串细碎的小黄点」，
    与整个低多边形场景的平涂风格不搭 —— 属于「太写实」的那一类细节。
    函数保留（调用点也保留），但 `render_column` 里不再调用，
    免得以后要加回来时重新写一遍几何。`BLADDER` 配色同理保留。
    """
    h, w = shape
    half_cell = CELL_W * 0.5
    cx = base_x + side * 14.0
    cy = base_y + 5.0
    r = 9.5
    j0 = max(0, int(cx - r - 3) + int(half_cell))
    j1 = min(w, int(cx + r + 4) + int(half_cell))
    i0 = max(0, int(cy - r - 3))
    i1 = min(h, int(cy + r + 4))
    if j1 - j0 < 2 or i1 - i0 < 2:
        return np.zeros(shape), np.zeros((h, w, 3)), (0, 0, 0, 0)
    X = (np.arange(j0, j1) - half_cell)[None, :]
    Y = np.arange(i0, i1)[:, None]
    dist = np.sqrt((X - cx) ** 2 + (Y - cy) ** 2)
    mask = smoothstep(r + 1.3, r - 1.3, dist)
    lit = np.clip(0.78 - 0.036 * ((X - cx) * 0.8 + (Y - cy) * 0.6), 0.50, 1.18)
    shade = np.broadcast_to(BLADDER[None, None, :], (i1 - i0, j1 - j0, 3)) * lit[..., None]
    full_mask = np.zeros(shape)
    full_mask[i0:i1, j0:j1] = mask
    full_shade = np.zeros((h, w, 3))
    full_shade[i0:i1, j0:j1] = np.clip(shade, 0.0, 1.0)
    return full_mask, full_shade, (i0, i1, j0, j1)


def stipe_center_at(stipe, y_px):
    """主茎在高度 y_px 处的中线 x（像素）。"""
    center, _, sway = stipe
    return (center + sway * ((y_px / CELL_H) ** 1.5)) * (CELL_W * 0.5)


def render_column(column, row):
    """一格：column = 形态，row = LOD 档位（0 近 / 1 中 / 2 远）。

    叶片参数用**像素**：一株 20 m 高对应 2048 px（102 px/m）。
    叶片长 240–290 px ≈ 2.4–2.8 m、半宽 18–24 px ≈ 35–47 cm 宽（长宽比 6:1）——
    真实巨藻叶片只有 0.3–0.8 m，这里**故意夸张**，因为 20 m 高的株上按真实比例
    画出来每片只有 30–80 px，实拍读成蕨叶。

    ⚠️ 叶片数是「读成海带林」和「读成一丛草」的分界：5–9 片读成草（前几版），
    50 片以上、且相邻叶片**纵向重叠 2.5 倍以上**才读成参考图里那种层层叠叠的海带。
    """
    shape = (CELL_H, CELL_W)
    detail = 2 if row == 0 else (1 if row == 1 else 0)
    alpha = np.zeros(shape)
    color = np.zeros((shape[0], shape[1], 3))

    # 形态：主茎（x[-1..1]、半宽[-1..1]、顶端横摆）
    #       + 叶片（间距 px / 长度 px / 半宽 px / 初始仰角 / 末端仰角 / 弯曲幂次）
    #
    # ⚠️⚠️ 叶片全程**向上飘**，末端角必须是明显正值（78°~86°）：
    #   用户参考图（海带林）里叶片靠气囊浮力往上拖，整株读成一根**窄而高的柱子**；
    #   叶片往下耷拉读成蕨叶、往两侧平伸读成「炸开」—— 两者都是上一轮被打回的原因。
    # ⚠️ 初始仰角必须明显**小于**末端角（差 40° 以上）：这个差值就是叶片「先向外伸、
    #   再向上卷」的弧度。初始角太陡（> 50°）叶片全贴着主茎往上窜，株宽只有格子的 1/3，
    #   读成一根带鳞片的棍子（上一版就是这样）。
    # ⚠️ 初始仰角要逐叶抖动 ±10°：所有叶片同一个角会排成一把梳子；
    #   抖动幅度也不能大 —— 超过 ±14° 底部叶片会明显往两侧摊开。
    #
    # ⚠️⚠️ 2026-12-11 用户判「太宽了，不好看……最好是在简单一些，再细长一些」：
    #   半宽从 18.5–25 px 收到 11–13.5 px（约 0.55 倍），长宽比从 10.7:1 提到约 19:1。
    #   原值下 72 片叶横向铺满格子的 87%、相邻叶片互相盖住，实拍读成「一根羽毛」/
    #   「一堵墙」；收窄之后叶片之间露出缝隙，读成「一根茎上挂着细长飘带」。
    #   ⚠️ 间距 `pitch` **不动**：叶片变窄后纵向重叠自然变小，但株高不变、
    #      叶片数不变，海带林「层层叠叠」的密度口径不变。
    #   ⚠️ 卡片 `width_ratio`（0.26）也**不动** —— 它约等于格宽高比（512/2048 = 0.25），
    #      改了会把贴图横向拉伸；「变窄」靠格内叶片收窄实现。
    #
    # ⚠️⚠️ 2026-12-11 第二轮：「海带还是太粗了，宽度到现在的 50%；
    #   叶子太细长了方向是对的，但是要饱满一点，不要这么尖尖的」
    #   两条不矛盾 —— 前者指**整丛的株宽**，后者指**叶片形状**。
    #   ① 株宽减半：曲线幂次 1.0 → **0.25**（角度 48/88 不变，弧度仍 40°）。
    #      幂次小 = 角度变化集中在前段：叶片从叶柄弯出来之后几乎直线向上飘，
    #      横向伸展从 173 px 降到 **82 px**，株宽 3.01 m → **1.60 m**（53%）。
    #      ⚠️ 不用动 `width_ratio` 实现「减半」—— 那会把贴图横向压扁 50%，
    #         叶片跟着变细一半，与「要饱满」直接冲突。
    #   ② 叶片饱满：半宽 12.5 → **16 px**（屏幕长宽比 18:1 → 14:1），
    #      叶尖从「38% 起收成针」改成「66% 起椭圆收圆」（见 blade_layer）。
    #      叶片占株宽从 21% 升到 33% —— 整丛读起来实，不是稀疏的骨架。
    if column == 0:      # 标准成株：一根主茎，叶片宽厚
        stipes = [(0.0, 0.026, 0.03)]
        pitch, blade_len, blade_half = 27.0, 470.0, 16.0
        theta0, theta1, curve = 48.0, 88.0, 0.25
    elif column == 1:    # 高茎密叶：叶片更密、略短更窄
        stipes = [(0.0, 0.022, 0.02)]
        pitch, blade_len, blade_half = 24.0, 440.0, 14.0
        theta0, theta1, curve = 48.0, 88.0, 0.25
    elif column == 2:    # 宽叶丛：叶片最宽（单茎）
        # ⚠️⚠️ 2026-12-11：这一列原来有**两根主茎**（-0.20 / 0.22，间距 107 px）。
        #   株宽减半后叶片横向只伸 82 px + 半宽 17 = 99 px，两束叶片在中间
        #   [-43, +48] 重叠 91 px —— 几乎完全重叠，糊成一根粗棍子、叶片互相穿插。
        #   要不重叠间距得 > 198 px（0.77 格宽），那样株半宽 297 px 又超出格子。
        #   **窄叶片下双茎结构不成立**，改回单茎，「宽叶」由半宽最宽表达。
        stipes = [(0.0, 0.024, 0.04)]
        pitch, blade_len, blade_half = 30.0, 420.0, 17.0
        theta0, theta1, curve = 48.0, 88.0, 0.25
    else:                # 幼株：叶片少而大（矮一些的株用）
        stipes = [(0.0, 0.022, 0.03)]
        pitch, blade_len, blade_half = 36.0, 440.0, 16.5
        theta0, theta1, curve = 48.0, 88.0, 0.25
    # LOD：远景档把叶片加宽、间距拉大 —— 几十米外每片叶只有几个像素，太密会糊成一坨。
    if row == 1:
        pitch *= 1.35
        blade_half *= 1.25
    elif row == 2:
        pitch *= 2.2
        blade_half *= 1.70

    h, w = shape
    v = np.linspace(0.0, 1.0, h)[:, None]
    x = np.linspace(-1.0, 1.0, w)[None, :]
    # 主茎收尖必须落在**着色器可见范围内**（py ≤ 1986.56）。
    # ⚠️ 旧值 smoothstep(0.975, 0.997, v) → py 1997–2042，整段在可见范围之外，
    #   主茎在株顶是**齐头断**的（用户说的「顶部会有切边」的第二处来源）。
    STIPE_TIP_FADE = ((CELL_H - INSET_Y_PX - 12.0) / CELL_H, (CELL_H - INSET_Y_PX - 2.0) / CELL_H)
    for stipe in stipes:
        center_line = stipe[0] + stipe[2] * (v ** 1.5)
        offset = np.abs(x - center_line)
        # 主茎宽度基本不变，顶端略收。
        edge = stipe[1] * (1.0 - 0.40 * smoothstep(0.85, 1.0, v))
        mask = smoothstep(edge + 0.004, edge - 0.004, offset)
        mask = mask * (1.0 - smoothstep(STIPE_TIP_FADE[0], STIPE_TIP_FADE[1], v))
        t = np.broadcast_to(np.clip(v, 0.0, 1.0), (h, w))
        shade = STIPE_ROOT * (1 - t[..., None]) + STIPE_TIP * t[..., None]
        # 主茎的圆柱感：中间亮两侧暗。
        shade = shade * (0.78 + 0.34 * smoothstep(edge, 0.0, offset))[..., None]
        _stamp_box(color, alpha, mask, np.clip(shade, 0.0, 1.0), 0, h, 0, w)

    # —— 叶片：两侧交替，从 v = 0.05 一路排到顶端 ——
    # ⚠️ 先收集全部叶片，再按**随机深度**排序后叠印：真实巨藻的叶片是螺旋排列、
    #   前后都有；自下而上按顺序画会读成「一层压一层」，亮暗层次也不对。
    #   亮的（靠前）后画 → 压在暗的上面，叠在一起才有前后纵深。
    blades = []
    index = 0
    y = 0.05 * CELL_H
    # ⚠️ 排到「叶片还剩得下一截」的高度为止：再往上叶片被纵向约束砍到只剩几十像素，
    #   画出来是株顶一撮碎屑。旧值 top = CELL_H - TOP_MARGIN - 30 把叶片一路排到顶，
    #   最后十几片全被砍成 100–130 px 的短叶。
    top = CELL_H - TOP_MARGIN - 40.0
    while y < top:
        stipe = stipes[index % len(stipes)]
        side = 1.0 if index % 2 == 0 else -1.0
        seed = column * 1000 + row * 100 + index
        # ⚠️ 顶端不再统一缩短（旧值 scale = 1 - 0.30 * smoothstep(0.82, 1.0, frac)）。
        #   用户要「长一些」，而顶端叶片本来就挨着格顶、最容易被纵向约束砍短；
        #   再叠一层主动缩短就成了一撮碎屑。现在只按纵向约束精确求解，
        #   高度压顶的叶片自然变短（靠 top_margin_px 随机错开叶尖高度）。
        #   半宽略收一点保留「顶叶还没长开」的观感，但不影响长度。
        half_scale = 1.0 - 0.12 * smoothstep(0.82, 1.0, y / CELL_H)
        blades.append({
            "seed": seed,
            "side": side,
            "base_x": stipe_center_at(stipe, y),
            "base_y": y,
            "length": blade_len * (0.86 + 0.28 * scalar_noise(seed)),
            "half": blade_half * half_scale,
            # 叶柄基部半宽：按**主茎**半宽给，不跟叶片半宽走（2026-12-11 收窄后露缝）。
            # 主茎半宽 = stipe[1] × 256 px；给 1.15 倍让基部稳盖过中线。
            "root_half": stipe[1] * (CELL_W * 0.5) * 1.15,
            "theta0": theta0 + (scalar_noise(seed + 55) - 0.5) * 20.0,
            "theta1": theta1 + (scalar_noise(seed + 66) - 0.5) * 12.0,
            # ⚠️ 曲线幂次抖动**必须按比例给并夹下限**（2026-12-11）：
            #   原来固定 ±0.35（`curve + (noise-0.5)*0.7`）是按 curve=1.0 定的。
            #   幂次调到 0.25 之后 0.25 − 0.35 = **−0.10**，而 `blade_layer` 里
            #   `theta = t0 + (t1-t0)·(s ** curve)` 在 s=0 处算 `0 ** 负数` = inf，
            #   中线整条炸成 NaN、叶片全消失（不报错，coverage 直接掉）。
            #   现在按 `curve × 0.7` 给抖动，并夹到 ≥ 0.08。
            "curve": max(curve * (0.65 + 0.70 * scalar_noise(seed + 77)), 0.08),
            # 深度：0 = 最靠后（暗），1 = 最靠前（亮）。
            "depth": scalar_noise(seed + 88),
            # 叶尖高度随机错开：被纵向约束砍短的叶片，叶尖都落在同一条水平线上
            # 读起来仍是一道切边。0–90 px 的随机余量把它打散成参差的株顶。
            "top_margin": 90.0 * scalar_noise(seed + 111),
        })
        index += 1
        # 每片错开半步，避免左右完全对称。
        y += pitch * (0.80 + 0.40 * scalar_noise(seed + 99))

    for blade in sorted(blades, key=lambda b: b["depth"]):
        mask, shade, box = blade_layer(
            shape, blade["side"], blade["base_x"], blade["base_y"], blade["length"],
            blade["half"], blade["theta0"], blade["theta1"], blade["curve"],
            blade["seed"], detail, blade["top_margin"],
            root_half_px=blade["root_half"])
        if box[1] - box[0] < 2 or box[3] - box[2] < 2:
            continue
        # 后面的叶片压暗，前面的更亮 —— 叠在一起才分得出一片一片。
        depth_dim = 0.66 + 0.40 * blade["depth"]
        _stamp_box(color, alpha, mask, np.clip(shade * depth_dim, 0.0, 1.0), *box)
        # ⚠️ 气囊（小黄点）**不再画**（2026-12-11「最好是在简单一些」）：
        #   实拍里在 20–32 m 高的株上只有几个像素，读成主茎上一串细碎的小黄点。
        #   `bladder_layer` 保留备用，`BLADDER` 配色也留着。

    return color, alpha


def main():
    args = parse_args()
    atlas = np.zeros((ATLAS_H, ATLAS_W, 4), dtype=np.float32)
    # 数组第 0 行 = 图像最底一行，所以数组最顶上的那一格才是图像最顶上一格。
    for column in range(COLUMNS):
        for row in range(ROWS):
            color, alpha = render_column(column, row)
            y0 = (ROWS - 1 - row) * CELL_H
            x0 = column * CELL_W
            atlas[y0:y0 + CELL_H, x0:x0 + CELL_W, :3] = color
            atlas[y0:y0 + CELL_H, x0:x0 + CELL_W, 3] = alpha

    out_path = Path(args["out"]).resolve()
    out_path.parent.mkdir(parents=True, exist_ok=True)

    import bpy
    image = bpy.data.images.new("kelp_atlas", ATLAS_W, ATLAS_H, alpha=True)
    image.pixels.foreach_set(atlas.astype(np.float32).ravel())
    image.filepath_raw = str(out_path)
    image.file_format = "PNG"
    image.save()

    coverage = float((atlas[..., 3] > 0.5).mean())
    cells = []
    for column in range(COLUMNS):
        for row in range(ROWS):
            y0 = (ROWS - 1 - row) * CELL_H
            x0 = column * CELL_W
            cell = atlas[y0:y0 + CELL_H, x0:x0 + CELL_W, 3]
            cells.append(float((cell > 0.5).mean()))
    print(f"KELP_ATLAS_OK {out_path} {ATLAS_W}x{ATLAS_H} coverage={coverage:.3f}")
    print("KELP_CELLS " + " ".join(f"{c:.3f}" for c in cells))


main()
