"""把生成好的鱼资产渲染成三张侧视图，用于人工确认造型与摆尾姿态。

  Blender -b --python tools/blender/underwater_fish/render_fish_preview.py -- \
      --blend art_source/underwater/fish/sea_fish.blend --out outputs/fish_preview
"""

import math
import sys
from pathlib import Path

import bpy


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = {}
    for i in range(0, len(argv), 2):
        out[argv[i].lstrip("-")] = argv[i + 1]
    return out


def main():
    args = parse_args()
    bpy.ops.wm.open_mainfile(filepath=str(Path(args["blend"]).resolve()))
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "VERTEX"
    scene.display.shading.show_backface_culling = False
    scene.render.resolution_x = 1400
    scene.render.resolution_y = 520
    world = bpy.data.worlds.new("preview")
    world.color = (0.05, 0.12, 0.16)
    scene.world = world

    for name in ("fish_lod1", "fish_lod2"):
        obj = bpy.data.objects.get(name)
        if obj is not None:
            obj.hide_render = True

    arm = bpy.data.objects["fish_rig"]
    for track in arm.animation_data.nla_tracks:
        track.mute = True

    camera_data = bpy.data.cameras.new("preview_cam")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 1.5
    camera = bpy.data.objects.new("preview_cam", camera_data)
    scene.collection.objects.link(camera)
    camera.location = (3.0, -0.1, 0.0)
    camera.rotation_euler = (math.radians(90.0), 0.0, math.radians(90.0))
    scene.camera = camera

    out_dir = Path(args["out"]).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    views = {
        "side": ((3.0, -0.1, 0.0), (math.radians(90.0), 0.0, math.radians(90.0)), 1.5),
        # 摆尾是绕竖轴的左右位移，侧视看不出来；俯视才能确认动画真的在动。
        # 俯视时鱼沿画面竖直方向，正交视野按宽高比折算，所以要单独放大。
        "top": ((0.0, -0.08, 3.0), (0.0, 0.0, 0.0), 3.2),
    }
    for view_name, (location, rotation, ortho_scale) in views.items():
        camera.location = location
        camera.rotation_euler = rotation
        camera_data.ortho_scale = ortho_scale
        for action in bpy.data.actions:
            arm.animation_data.action = action
            if hasattr(arm.animation_data, "action_slot") and action.slots:
                arm.animation_data.action_slot = action.slots[0]
            scene.frame_set(int(action.frame_range[1] * 0.25))
            scene.render.filepath = str(out_dir / f"fish_{action.name}_{view_name}.png")
            bpy.ops.render.render(write_still=True)
            print("RENDERED", action.name, view_name)


main()
