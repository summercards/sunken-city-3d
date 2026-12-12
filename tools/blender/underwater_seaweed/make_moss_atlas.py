"""生成家园海底**贴地苔藓 / 藻斑**的贴图图集：一张透明 PNG，四列 × 三档 LOD 变体。

  Blender -b --python tools/blender/underwater_seaweed/make_moss_atlas.py -- \
      --out godot/assets/textures/vegetation/moss_atlas.png

与海带 / 巨藻两张图集的根本区别：**苔藓是平躺在面上的**，不是立起来的。
所以这一格的形态不是「一丛往上长的叶」，而是「一块不规则铺开的斑」——
网格是一张贴面的四边形，贴图决定它的轮廓（四周全是 alpha 毛边，没有硬边）。

为什么要单独一张图集：
  · 格子必须是**正方**（512×512）：苔藓斑的长宽比接近 1，竖长格会把它拉成一条。
  · 形态结构完全不同：苔藓是「团块 + 毛边 + 颗粒」，没有根 / 茎 / 叶。
  · 着色器的摆动权重对苔藓必须为 0（它贴着面，不该飘），单独一张图集便于走不同参数。

图集布局（每格 512×512，整张 2048×1536）：
  列 = 四种形态（0 圆团块 / 1 长条裂缝斑 / 2 多团连片 / 3 稀疏散点）
  行 = 三档 LOD（0 近景：绒毛颗粒 + 细碎毛边 / 1 中景：只留团块明暗 / 2 远景：更简的色块）
  行 0 在图像顶部，行 2 在底部；着色器按 LOD 档位换算 V 起点（与另两张图集同口径）。

口径：
  · **四周全部是 alpha 毛边**：贴地四边形的四条边必须都落在透明区里，
    否则玩家会看到一块方形贴片贴在墙上（这是贴地类资产最常见的翻车）。
  · 颜色走「水下苔绿 + 少量珊瑚藻粉紫」：苔藓本体暗绿带黄绿绒毛高光，
    零星几处粉紫（壳状珊瑚藻）给色彩层次 —— 贴在灰白墙面上时这点颜色很跳。
  · Alpha 只有两级：0 或 1 的软边过渡，着色器用 alpha scissor 走不透明深度路径。
"""

import math
import sys
from pathlib import Path

import numpy as np


CELL = 512
COLUMNS = 4
ROWS = 3
ATLAS_W = CELL * COLUMNS
ATLAS_H = CELL * ROWS

# 毛边必须收到格内这么靠里（比例）：着色器留 3% 内边距，这里再多留一点，
# 保证四角一定是透明的 —— 贴地四边形露出一个角就前功尽弃。
SAFE = 0.07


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
    """无外部依赖的平铺值噪声。"""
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


def fbm(shape, seed):
    """三档频率叠起来的有机噪声（0..1）。"""
    return (value_noise(shape, 90.0, seed) * 0.5
            + value_noise(shape, 34.0, seed + 11) * 0.3
            + value_noise(shape, 12.0, seed + 23) * 0.2)


# —— 配色（sRGB 美术色，**不是**线性值）——
# ⚠️ 与 make_seaweed_atlas.py / make_kelp_atlas.py 同口径：
#   bpy 落盘不做色彩管理，Godot 采样器带 source_color 会再解码一次，
#   按线性意图写值会被二次压暗到近乎纯黑。
MOSS_DEEP = np.array([0.150, 0.300, 0.150])     # 团块凹处 / 边缘暗部
MOSS_BODY = np.array([0.270, 0.480, 0.190])     # 主体苔绿
MOSS_FUZZ = np.array([0.520, 0.740, 0.300])     # 绒毛高光
CORAL_PINK = np.array([0.700, 0.380, 0.520])    # 壳状珊瑚藻的粉紫
CORAL_DEEP = np.array([0.460, 0.220, 0.360])


def blob_field(shape, cx, cy, rx, ry, seed, detail, angle=0.0):
    """一个不规则团块的「距离场」：0 = 团块中心，1 = 团块边缘，>1 = 外面。

    边缘用噪声撕成毛边；近景再加一层细碎的小凸起（苔藓的绒毛感）。
    """
    h, w = shape
    y = np.linspace(-1.0, 1.0, h)[:, None]
    x = np.linspace(-1.0, 1.0, w)[None, :]
    ca, sa = math.cos(angle), math.sin(angle)
    dx = (x - cx) * ca + (y - cy) * sa
    dy = -(x - cx) * sa + (y - cy) * ca
    dist = np.sqrt((dx / rx) ** 2 + (dy / ry) ** 2)
    # 大尺度：把圆撕成不规则的团。
    dist = dist + (fbm(shape, seed) - 0.5) * 0.55
    # 细碎毛边：近景 / 中景才加，远景档只剩色块。
    if detail >= 1:
        fuzz = value_noise(shape, 5.0, seed + 41)
        dist = dist + (fuzz - 0.5) * (0.26 if detail >= 2 else 0.16)
    return dist


def shade_blob(dist, shape, seed, detail, coral_bias=0.0):
    """按距离场给团块上色：边缘暗、中心亮，叠绒毛颗粒。"""
    # 0 = 边缘，1 = 中心
    inner = smoothstep(1.0, 0.35, dist)
    body = MOSS_DEEP[None, None, :] * (1 - inner[..., None]) + MOSS_BODY[None, None, :] * inner[..., None]
    if detail >= 1:
        # 绒毛：高频噪声当颗粒，近景才明显。
        grain = value_noise(shape, 3.0, seed + 61)
        clump = value_noise(shape, 16.0, seed + 71)
        lit = np.clip((grain * 0.6 + clump * 0.6) * inner, 0.0, 1.0)[..., None]
        amount = 0.85 if detail >= 2 else 0.50
        body = body * (1 - amount * lit) + MOSS_FUZZ[None, None, :] * amount * lit
    # 珊瑚藻斑：几处粉紫的壳状斑，给灰白墙面一点跳色。
    if coral_bias > 0.0:
        patch = smoothstep(0.62, 0.80, value_noise(shape, 26.0, seed + 97)) * coral_bias
        tone = smoothstep(0.3, 1.0, inner)[..., None]
        coral = CORAL_DEEP[None, None, :] * (1 - tone) + CORAL_PINK[None, None, :] * tone
        body = body * (1 - patch[..., None]) + coral * patch[..., None]
    return np.clip(body, 0.0, 1.0)


def render_column(column, row):
    """一格：column = 形态，row = LOD 档位（0 近 / 1 中 / 2 远）。"""
    shape = (CELL, CELL)
    detail = 2 if row == 0 else (1 if row == 1 else 0)
    # 边缘阈值：远景档把团块收小一点、轮廓更整，几像素大时才不会碎成噪点。
    cutoff = 1.0
    field = None
    coral = 0.0

    if column == 0:      # 圆团块：一大块不规则苔藓
        field = blob_field(shape, 0.0, 0.0, 0.66, 0.62, 100 + row * 10, detail, 0.2)
        coral = 0.55
    elif column == 1:    # 长条裂缝斑：沿墙缝长的一条
        field = blob_field(shape, 0.0, 0.0, 0.86, 0.30, 200 + row * 10, detail, 0.35)
        # 中段再收一下，让它不是一根均匀的香肠。
        y = np.linspace(-1.0, 1.0, CELL)[:, None]
        field = field + smoothstep(0.0, 1.0, np.abs(y)) * 0.18
        coral = 0.35
    elif column == 2:    # 多团连片：三个团块互相咬合
        field = np.minimum.reduce([
            blob_field(shape, -0.32, -0.20, 0.46, 0.44, 300 + row * 10, detail, 0.4),
            blob_field(shape, 0.30, -0.06, 0.44, 0.50, 320 + row * 10, detail, -0.3),
            blob_field(shape, -0.04, 0.38, 0.50, 0.40, 340 + row * 10, detail, 0.1),
        ])
        coral = 0.70
    else:                # 稀疏散点：星星点点的几簇
        field = np.minimum.reduce([
            blob_field(shape, -0.50, -0.42, 0.24, 0.22, 400 + row * 10, detail, 0.0),
            blob_field(shape, 0.42, -0.30, 0.20, 0.22, 420 + row * 10, detail, 0.6),
            blob_field(shape, 0.02, 0.06, 0.26, 0.22, 440 + row * 10, detail, -0.5),
            blob_field(shape, -0.40, 0.46, 0.20, 0.22, 460 + row * 10, detail, 0.3),
            blob_field(shape, 0.46, 0.48, 0.24, 0.20, 480 + row * 10, detail, -0.2),
        ])
        coral = 0.45

    alpha = smoothstep(cutoff + 0.02, cutoff - 0.02, field)
    color = shade_blob(field, shape, 1000 + column * 100 + row * 10, detail, coral)

    # ⚠️ 四边强制收到透明：贴地四边形的四条边必须都落在透明区里，
    # 否则玩家看到的是一块方形贴片而不是苔藓 —— 贴地类资产最常见的翻车。
    y = np.linspace(-1.0, 1.0, CELL)[:, None]
    x = np.linspace(-1.0, 1.0, CELL)[None, :]
    edge = np.maximum(np.abs(x), np.abs(y))
    alpha = alpha * (1.0 - smoothstep(1.0 - SAFE * 2.0, 1.0 - SAFE, edge))
    # 透明区颜色填成主体色（不是黑）：mipmap 采到边缘时不会带进黑边。
    color = np.where((alpha > 0.0)[..., None], color, MOSS_BODY[None, None, :])
    return color, alpha


def main():
    args = parse_args()
    atlas = np.zeros((ATLAS_H, ATLAS_W, 4), dtype=np.float32)
    # 数组第 0 行 = 图像最底一行，所以数组最顶上的那一格才是图像最顶上一格。
    for column in range(COLUMNS):
        for row in range(ROWS):
            color, alpha = render_column(column, row)
            y0 = (ROWS - 1 - row) * CELL
            x0 = column * CELL
            atlas[y0:y0 + CELL, x0:x0 + CELL, :3] = color
            atlas[y0:y0 + CELL, x0:x0 + CELL, 3] = alpha

    out_path = Path(args["out"]).resolve()
    out_path.parent.mkdir(parents=True, exist_ok=True)

    import bpy
    image = bpy.data.images.new("moss_atlas", ATLAS_W, ATLAS_H, alpha=True)
    image.pixels.foreach_set(atlas.astype(np.float32).ravel())
    image.filepath_raw = str(out_path)
    image.file_format = "PNG"
    image.save()

    coverage = float((atlas[..., 3] > 0.5).mean())
    cells = []
    # 四角透明自检：任何一格的角上有不透明像素就是 SAFE 没生效。
    corner_bad = 0
    for column in range(COLUMNS):
        for row in range(ROWS):
            y0 = (ROWS - 1 - row) * CELL
            x0 = column * CELL
            cell = atlas[y0:y0 + CELL, x0:x0 + CELL, 3]
            cells.append(float((cell > 0.5).mean()))
            for cy in (0, CELL - 1):
                for cx in (0, CELL - 1):
                    if cell[cy, cx] > 0.02:
                        corner_bad += 1
    print(f"MOSS_ATLAS_OK {out_path} {ATLAS_W}x{ATLAS_H} coverage={coverage:.3f}")
    print("MOSS_CELLS " + " ".join(f"{c:.3f}" for c in cells))
    print(f"MOSS_CORNER_OPAQUE {corner_bad}")


main()
