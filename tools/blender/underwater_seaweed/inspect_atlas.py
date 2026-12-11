"""量海草图集各 LOD 行的实际色值，确认「发黑」是贴图问题还是着色器问题。

  Blender -b --python tools/blender/underwater_seaweed/inspect_atlas.py
"""
import sys
from pathlib import Path

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[3]
ATLAS = ROOT / "godot/assets/textures/vegetation/seaweed_atlas.png"
CELL_H = 1024
ROWS = 3


def main():
    img = bpy.data.images.load(str(ATLAS))
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    print("ATLAS %dx%d" % (w, h))
    # 数组第 0 行 = 图像最底行；图像自上而下是 LOD0 → LOD2。
    for row in range(ROWS):
        y0 = (ROWS - 1 - row) * CELL_H
        cell = px[y0:y0 + CELL_H, :, :]
        mask = cell[..., 3] > 0.5
        if mask.sum() == 0:
            print("ROW %d empty" % row)
            continue
        rgb = cell[..., :3][mask]
        print("ROW %d coverage=%.3f mean=%s p90=%s max=%s"
              % (row, mask.mean(), np.round(rgb.mean(axis=0), 4),
                 np.round(np.percentile(rgb, 90, axis=0), 4), np.round(rgb.max(axis=0), 4)))
        # 格内数组自下而上是根 → 尖。
        for name, (lo, hi) in (("root", (0, 128)), ("mid", (448, 576)), ("tip", (896, 1024))):
            seg = cell[lo:hi, :, :]
            m = seg[..., 3] > 0.5
            if m.sum() > 0:
                print("    %-5s %s" % (name, np.round(seg[..., :3][m].mean(axis=0), 4)))
    # 整张图 alpha 的分布：确认软边存在（alpha 截断能切出干净轮廓）。
    a = px[..., 3]
    print("ALPHA >0.5=%.3f  0.05..0.95 软边占比=%.3f  ==0=%.3f"
          % ((a > 0.5).mean(), ((a > 0.05) & (a < 0.95)).mean(), (a == 0).mean()))


main()
