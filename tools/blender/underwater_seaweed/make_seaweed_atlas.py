"""生成家园海底海草的贴图图集：一张透明 PNG，四列 × 三档 LOD 变体。

  Blender -b --python tools/blender/underwater_seaweed/make_seaweed_atlas.py -- \
      --out godot/assets/textures/vegetation/seaweed_atlas.png

图集布局（每格 256×1024，整张 1024×3072，两边都是 2 的幂）：
  列 = 四种形态（0 长带状大叶藻 / 1 细长丝带草 / 2 宽叶海带幼株 / 3 分叉鹿角草）
  行 = 三档 LOD（0 近景 / 1 中景 / 2 远景）
  行 0 在图像顶部，行 2 在底部；着色器按 LOD 档位换算 V 起点。

口径：
  · 根在底部中央（V = 0），尖在顶部（V = 1）。UV 只用到 V 方向的 0..1，
    U 方向每列 1/4，着色器按实例自定义数据选列。
  · 叶片从根到尖逐渐变窄，顶部收成尖；整株自下而上略有弯曲。
  · 颜色走「水下绿」：根 → 尖的平滑渐变，**不画任何纹理**。
  · Alpha 只有两级：0 或 1 的软边过渡，着色器用 alpha scissor 走不透明深度路径，
    避免被水面 shader 当透明物体抹掉。

⚠️⚠️ 2026-12-11 用户判「海草的贴图也太写实了。最好是在简单一些，再细长一些」：
  写实层全部去掉 —— 纵向细纹（streak）、中脉（midrib）、侧脉（veins）、
  边缘提亮（rim）、边缘起伏（wobble）、啃咬缺口（notch）。
  实拍读成「照片贴上去的叶子」，与整个低多边形场景的平涂风格不搭；
  在 1.2–3.6 m 的草上这些细节只有几个像素，只会糊成一片脏噪声。
  叶片一片一片分得开靠的是叠印时的**深度压暗**（depth_dim，见 render_column）。
  同时叶片整体收窄约 0.6 倍（列 2「宽叶幼株」收得更多，它原来长宽比只有 9:1）。
"""

import math
import sys
from pathlib import Path

import numpy as np


CELL_W = 256
CELL_H = 1024
COLUMNS = 4
ROWS = 3
ATLAS_W = CELL_W * COLUMNS
ATLAS_H = CELL_H * ROWS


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


def blade_mask(shape, center, half_width, sway, seed, notch=0.0):
    """一条从底到顶的带状叶片：center(v) 是中线 x，half_width(v) 是半宽。

    ⚠️ 边缘**不加任何起伏 / 啃咬**（2026-12-11 用户判「太写实」）：
      早先叠了两层值噪声做边缘起伏（wobble）和近景的啃咬缺口（notch），
      实拍读成「被虫啃过的照片叶子」。现在轮廓是一条干净的解析曲线。
      `seed` / `notch` 两个入参**保留但不再使用** —— 保留是为了不改动调用点。
    """
    h, w = shape
    v = np.linspace(0.0, 1.0, h)[:, None]
    x = np.linspace(-1.0, 1.0, w)[None, :]
    center_line = center + sway * (v ** 1.6)
    offset = np.abs(x - center_line)
    # 叶片从根到尖逐渐收窄，尖端收到 0。
    #
    # ⚠️ 收窄起点从 v^2.2 提前到 v^1.6（2026-12-11「再细长一些」）：
    #   原曲线前 60% 几乎是等宽的直板子，只有最后 20% 才收尖，
    #   整片叶读成「一根扁板」而不是「越往上越细的飘带」。
    taper = half_width * (1.0 - v ** 1.6) * (0.55 + 0.45 * smoothstep(0.0, 0.12, v))
    edge = taper
    mask = smoothstep(edge + 0.012, edge - 0.012, offset)
    return mask, offset, edge, v


def shade_blade(mask, offset, edge, v, seed, detail):
    """叶身着色：**只有**根 → 尖的平滑渐变 + 根部压暗。

    ⚠️ 这里的数值是 **sRGB 美术色**，不是线性值。
    bpy 落盘 PNG 不做色彩管理，Godot 侧采样器带 `source_color` 会再解码一次；
    按线性意图写值会被二次压暗到近乎纯黑（实测叶片均值线性只有 0.013/0.066/0.011）。
    城市材质（sunroom_underwater_palette）用的是 sRGB 美术色，这里必须同口径。

    ⚠️⚠️ `detail` 入参**不再使用**（2026-12-11 用户判「贴图太写实了」）：
      早先按 LOD 档位分层：detail≥1 画中脉 + 侧脉，恒定画纵向细纹 + 边缘提亮。
      实拍读成「照片贴上去的叶子」，与整个低多边形场景的平涂风格不搭。
      现在三档 LOD 的**着色完全一致**，只有叶片数与宽度不同 ——
      远近档的差别靠轮廓（叶片数 / 宽度）表达，不靠纹理。
    """
    h, w = mask.shape
    t = np.broadcast_to(np.clip(v, 0.0, 1.0), (h, w))
    low = smoothstep(0.0, 0.45, t)[..., None]
    high = smoothstep(0.45, 1.0, t)[..., None]
    # 水下橄榄绿到黄绿（sRGB）。根部仍压暗，但不再接近黑。
    #
    # ⚠️ 根部亮度是「逆光黑带」的主因，别随手调深：
    #   sRGB 0.40 → 0.80 看着只差一倍，换成线性是 0.133 → 0.604（4.5 倍），
    #   再乘下面的根部压暗、再乘着色器的 root_darkness 与透射高度因子，
    #   逆光时根部透射量实测只有叶尖的 1/22 —— 整株底端读成一条齐刷刷的黑带。
    #   现行值把根部透射抬到叶尖的约 1/6.6，仍有「根暗尖亮」的层次。
    root = np.array([0.215, 0.455, 0.225])
    mid = np.array([0.300, 0.620, 0.260])
    tip = np.array([0.480, 0.800, 0.340])
    body = root * (1 - low) + mid * low
    body = body * (1 - high) + tip * high
    # 根部压暗，和海床的接触处自然过渡。
    # ⚠️ 两处都别随手调深（逆光黑带的两层来源）：
    #   · 压暗幅度：原先 0.55 叠上 root 色与着色器的 root_darkness 之后，
    #     根部在逆光下直接掉进黑带（实测整株底端一条齐刷刷的黑边）。
    #   · 过渡高度：原先只铺 10% 株高，2.5 m 的草就是底部 25 cm 一条**硬边色带**，
    #     读起来像贴图接缝而不是自然过渡。摊到 25% 才没有那条横线。
    body = body * (0.74 + 0.26 * smoothstep(0.0, 0.25, t))[..., None]
    return np.clip(body, 0.0, 1.0)


def render_column(column, row):
    """一格：column = 形态，row = LOD 档位（0 近 / 1 中 / 2 远）。"""
    shape = (CELL_H, CELL_W)
    detail = 2 if row == 0 else (1 if row == 1 else 0)
    alpha = np.zeros(shape)
    color = np.zeros((shape[0], shape[1], 3))

    # 每种形态由若干叶片组成；远景档减少叶片数并加宽，保证几像素宽时还读得出。
    #
    # ⚠️⚠️ 2026-12-11「太宽了，不好看……再细长一些」：半宽整体收到约 0.6 倍。
    #   原值（列 0 的 0.24–0.30、列 2 的 0.40–0.44）在格内长宽比只有 13:1 / 9:1，
    #   再被卡片 `width_ratio`（默认 0.36）相对格宽高比（0.25）横向拉伸 1.44 倍，
    #   实拍读成「一根根宽板子」。收到 0.15–0.18 / 0.20–0.22 之后是 22:1 / 18:1，
    #   叶片之间露出更多缝隙，读成「一丛细长的草」。
    #   ⚠️ 叶片中心同步内收：叶片变窄后中心不动会让相邻叶片之间裂开大缝。
    if column == 0:      # 长带状大叶藻：三片，叶宽中等
        blades = [(-0.26, 0.16, -0.10), (0.01, 0.18, 0.05), (0.28, 0.15, 0.14)]
        if row == 2:
            blades = [(-0.14, 0.26, -0.05), (0.19, 0.24, 0.08)]
    elif column == 1:    # 细长丝带草：五片细长
        blades = [(-0.42, 0.085, -0.16), (-0.20, 0.095, -0.08), (0.0, 0.11, 0.0), (0.22, 0.09, 0.09), (0.42, 0.08, 0.16)]
        if row == 1:
            blades = [(-0.36, 0.11, -0.13), (-0.07, 0.13, -0.03), (0.25, 0.11, 0.10)]
        elif row == 2:
            blades = [(-0.18, 0.20, -0.06), (0.20, 0.19, 0.08)]
    elif column == 2:    # 宽叶海带幼株：两片宽叶（原来最宽，收得最多）
        blades = [(-0.15, 0.22, -0.06), (0.19, 0.20, 0.10)]
        if row == 2:
            blades = [(0.0, 0.32, 0.02)]
    else:                # 分叉鹿角草：四片，中部略鼓
        blades = [(-0.34, 0.12, -0.14), (-0.09, 0.14, -0.04), (0.14, 0.135, 0.05), (0.38, 0.11, 0.15)]
        if row == 1:
            blades = [(-0.27, 0.16, -0.10), (0.07, 0.18, 0.02), (0.34, 0.15, 0.12)]
        elif row == 2:
            blades = [(-0.13, 0.25, -0.04), (0.22, 0.23, 0.08)]

    for index, (center, half_width, sway) in enumerate(blades):
        seed = column * 100 + row * 10 + index
        # 远景档把叶片加宽：几像素宽时太细的叶会被采样抹掉。
        width = half_width * (1.0 if row == 0 else (1.18 if row == 1 else 1.45))
        mask, offset, edge, v = blade_mask(shape, center, width, sway, seed, notch=0.10 if row == 0 else 0.0)
        # 每片叶高度略不同，剪影才有层次。
        height = 1.0 - 0.10 * ((index * 37) % 4) / 3.0
        cut = np.clip((v - height) / 0.03, 0.0, 1.0)
        mask = mask * (1.0 - cut)
        # 远景档的叶片更矮一点，和近景的体量保持一致。
        if row == 2:
            mask = mask * (1.0 - np.clip((v - 0.86) / 0.05, 0.0, 1.0))
        shade = shade_blade(mask, offset, edge, v, seed, detail)
        # 后面的叶片压暗一点，前面的更亮，叠在一起有前后层次。
        depth_dim = 0.82 + 0.18 * (index / max(1, len(blades) - 1))
        shade = shade * depth_dim
        take = mask > alpha
        color = np.where(take[..., None], shade, color)
        alpha = np.maximum(alpha, mask)

    return color, alpha


def main():
    args = parse_args()
    atlas = np.zeros((ATLAS_H, ATLAS_W, 4), dtype=np.float32)
    # 数组第 0 行 = 图像最底一行，所以数组最顶上的那一格才是图像最顶上一格。
    # LOD0 要落在图像顶部，就写进数组的 y = (ROWS-1) 起那一格；LOD2 写进数组底部。
    # 落盘后图像自上而下是 LOD0 → LOD2，格内仍是「根在下、尖在上」。
    for column in range(COLUMNS):
        for row in range(ROWS):
            color, alpha = render_column(column, row)
            y0 = (ROWS - 1 - row) * CELL_H
            x0 = column * CELL_W
            atlas[y0:y0 + CELL_H, x0:x0 + CELL_W, :3] = color
            atlas[y0:y0 + CELL_H, x0:x0 + CELL_W, 3] = alpha

    out_path = Path(args["out"]).resolve()
    out_path.parent.mkdir(parents=True, exist_ok=True)

    # Blender 自带 numpy，但没有 PIL：用 bpy 的图像 API 落盘。
    import bpy
    image = bpy.data.images.new("seaweed_atlas", ATLAS_W, ATLAS_H, alpha=True)
    # bpy 的像素数组自下而上：数组第 0 行就是图像的最底一行。
    # 叶片在数组里是 v=0（根）→ v=1（尖），正好对应「根在图像底部、尖在顶部」，
    # 所以这里**不能**翻转；翻了就会根朝上。
    image.pixels.foreach_set(atlas.astype(np.float32).ravel())
    image.filepath_raw = str(out_path)
    image.file_format = "PNG"
    image.save()

    coverage = float((atlas[..., 3] > 0.5).mean())
    print(f"SEAWEED_ATLAS_OK {out_path} {ATLAS_W}x{ATLAS_H} coverage={coverage:.3f}")


main()
