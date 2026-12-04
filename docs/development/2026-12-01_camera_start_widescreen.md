# 2026-12-01 · 正式开局远景与画幅修订

[项目中控](../../GDD_V1.0.md) · [SEA-CAMERA-R24](../features/camera/spec.md#2026-12-01-正式玩法开局机位) · [SEA-BOOT-R11](../features/boot/spec.md)

- `main.tscn` 只调整 Camera 启动姿态：参考图保留斜向下看屋顶和立面的构图，俯角约 45° → 38°，不改变水平朝向或跟随中心。`OrbitCam` 在载入原室外 profile 后，由正式场景选择已有 `zoom_max` 作为初值，16.8 m → 29 m；逻辑距离和实际机位在初始化时一次到位。手动缩放仍为 13.82–29 m，俯仰仍为 22–78°，垂直 FOV 46°，历史视野刻度仍约 7%–29%。
- 保留标题淡入与角色创建时的肖像特写；新、旧旅人真正开始玩法后回到上述远景。白盒相机初值、室内机位、潜水机位、所有玩家存档和建筑摆位均未改。
- `project.godot` 后续修订为 1600×900（精确 16:9）逻辑画幅与 1280×720 默认桌面窗口；`canvas_items` + `keep` 使 HUD 与场景同画幅等比缩放，窗口比例不同时留边。此前的 2100×900／1400×600 21:9 配置已被用户要求改为本现行方案。

## 隔离验证

Godot 4.7.2；视觉项目使用 Apple Metal Forward+。报告根为 `/Users/zyq/work/sea-work/verification/`。

| 批次 / 入口 | 实测及退出码 |
|---|---|
| `20261201-120036-start-widescreen-final-950b64` · `camera` / `onboarding` | 21/0、38/0，均 exit 0。相机覆盖初值、两端限制、跟随与阻尼；角色创建流程为逻辑检查。该批是在 21:9 配置下完成，保留为历史证据。 |
| 同批 `visual-title-screen` / `visual-formal-default-launch` | 41/0、正式启动冒烟，均 exit 0。前者在 1280×800 宿主窗口内真实点击标题继续，历史逻辑画面为 2100×900，读取画面内容截图为 1280×548（像素取整、不含窗口留边）。后者使用项目默认窗口，不单独出图。 |
| 同批 `visual-formal-surface-handoff` | 45/0、exit 0；真实窗口使用默认 1400×600，新旅人结束创建后首段可操作视角 38°/29 m，后续跟随、登离船与手动转向通过。该批为 21:9 配置下的历史证据。 |
| `20261201-120115-widescreen-mode-regression-c4a1be` · `room` / `dive-control` | 761/0、466/0，均 exit 0；本批为 21:9 配置下的逻辑回归，无截图，保留为历史基线。 |

两个最终 runner 均 exit 0，报告各入口 `unexpected_errors=[]`。真实截图在首批 `project/outputs/`，目检 `formal-handoff-00-fresh-shore.png`、`formal-handoff-01-aboard.png` 与 `sea-start-entered.png`：角色／船及角落 HUD 可见；居中跟随时会自然裁到部分临近建筑顶部，不另改构图目标。未验系统全屏切换实机矩阵、其他平台或人工操控手感。

验证过程第一批标题测试调用已删除的 `_on_destination`，诊断后中止；移除该旧测试调用，并改用现行背包入口验证恢复操作（商店已独立于 HUD），未改玩法。最终专项无预期故障豁免。

`check_feature_contracts.py --sync` 与只读检查均 exit 1，各 665 项；现有登记存在大批资源漂移，其中 `project.godot` 和 runner 的登记散列在上一轮编辑前已与 HEAD 不一致，未覆盖旧问题。仅刷新上一轮与登记一致的 `orbit_camera.gd` 散列。`check_placed_positions.py` 检查 51 处，exit 1，原有 `water_building_001` 台账实测与场景值不一致，未改该位置与台账。`git diff --check` 对上一轮相关文件 exit 0。16:9 修订后的验证结果追加在下方。

## 2026-12-01 16:9 修订

- 用户要求将前一轮 21:9 改为标准 16:9。正式项目现为 1600×900 逻辑画面、1280×720 默认窗口；`window/stretch/aspect="keep"`、相机 46° 垂直 FOV、29 m 默认远景、38° 俯角及 13.82–29 m 手动范围均保持不变。
- `20261201-191155-start-16x9-final-7be825`：`camera`、`onboarding`、`visual-title-screen`、`visual-formal-default-launch`、`visual-formal-surface-handoff` 分别 exit 0，计数为 21/0、38/0、41/0、启动冒烟 exit 0、45/0；各入口 `unexpected_errors=[]`。
- `20261201-191204-16x9-mode-regression-final-2ec63b`：`dive-control` 466/0、exit 0；`room` 首次 761/1，唯一失败为“角色真的走动了”。随后 `20261201-191800-16x9-room-rerun-c9648c` 单独复跑 `room`，exit 0，761/0，确认是一次时序波动而非 16:9 回归。
- 真实渲染截图位于 `20261201-191155-start-16x9-final-7be825/project/outputs/`，`formal-handoff-00-fresh-shore.png`、`formal-handoff-01-aboard.png`、`sea-start-entered.png` 等均为 **1280×720**；独立标题实窗批次 `20261201-190935-title-16x9-letterbox-fix-1f0259` 的标题和入场截图同为 1280×720。首次标题测试在 1280×800 非 16:9 宿主下因测试点击未换算 `KEEP` 留边坐标而失败，已修正为 `get_screen_transform()`，复测 exit 0；正式 16:9 批次已使用修正后的测试。
- 未执行：系统全屏切换矩阵、其他平台和人工操控手感；这些不影响本次 16:9 配置落地。
