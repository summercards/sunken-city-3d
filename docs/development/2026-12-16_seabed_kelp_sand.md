# 长海带减速与海底沙面受光校正

2026-12-16 · [主文档](../../GDD_V1.0.md#sea-dive) · [潜水设计 R151–R152](../features/dive/spec.md) · [潜水账本](../features/dive/ledger.md) · [交付视频](../../../sea-work/deliveries/2026-12-16/Seabed-Kelp.mp4)

## 需求与结果

1. **长海带飘动慢一倍多。** `SeaweedPatch` 新增 `RIBBON_SWAY_SPEED_SCALE = 0.43`，`_apply_motion()` 只对 `Kind.RIBBON` 把 `sway_speed` 从 0.62 乘成 0.2666（周期约为原来的 2.33 倍）。摆幅、压低、扭转、网格、株位、密度与长海带原材质均未改。宽叶巨藻（`kind = 1`）与贴地苔藓（`kind = 2`）仍用 0.62；对应速度断言已补入 `godot/tests/test_sunroom_ambience.gd`。
2. **海底沙面太亮，与海底光亮相一致。** 改动分成两层：
   - 反照率增益 `tint_gain` 从 `(1.4, 1.2, 1.15)` 校准为 `(0.60, 0.72, 0.82)`，深水色带亮端从偏暖的 `(1.14, 1.22, 1.38)` 收紧到 `(0.94, 1.0, 1.04)`，原先铺亮斑的暖色宽域自发光从 `(0.73, 0.58, 0.49)` 降至 `(0.20, 0.27, 0.31)` 并乘 0.42，保留微弱散射而不是显眼自亮。
   - 仅改反照率后，独立沙层探针已接近铺装亮度，但**正式场景开着头灯时沙面仍发白**。原因是沙面同时接受真实 `SpotLight3D` 照明与 `uw_emission()` 的附加头灯自发光，而且旧代码在灯命中时把反照率从 `tint_gain` 抬到 `1.0`。现将 `uw_common.gdshaderinc` 的共享部分拆为 `uw_emission_without_lamp()` 与 `uw_emission()`，后者对其余水下实体保持原公式（焦散、闪光、头灯逐项不变）；`seabed_sand.gdshader` 只调用无附加头灯的版本，让真实灯光和环境光照亮沙面。沙粒、沙纹、踩痕、扬沙、隐边、承托与网格均未改。

本次未改动建筑、植物、鱼群、水体、光照场景配置、收藏品点位、奖励、存读档或 `godot/scenes/main.tscn` 的用户手摆 transform。

## 实拍与回归证据

所有 Godot 检查均使用 `GODOT=/Applications/Godot.app/Contents/MacOS/Godot python3 scripts/run_verification.py`，在 Autoload 前隔离新用户目录；观测窗口为 Godot 4.7.2 / Metal Forward+ / Apple M6。

### 沙面与环境的真实亮度

`visual-sand-match` 在 `20261216-220235-sand-kelp-final-1b5d26` 作为扫描基线运行（原有 `tools/_probe_sand_match.gd`，采样由开/关沙层差分确定，不把墙面或天空算作铺装）；在去除重复头灯自发光后，`20261216-221808-sand-lamp-fix-e9d20b` 实窗复跑 exit 0、0 警告、0 预期/意外错误：

| 指标（关沙层时同点铺装作参照） | 旧 `tint_gain` `(1.4, 1.2, 1.15)` | 新 `tint_gain` `(0.60, 0.72, 0.82)` |
|---|---:|---:|
| 12 m 俯视：沙面出屏 RGB | `(0.379, 0.557, 0.478)` | `(0.208, 0.442, 0.408)` |
| 12 m 俯视：沙面/周围铺装亮度比 | 1.30 | **0.99** |
| 12 m 俯视：红绿比差 | 0.211 | **0.002** |
| 1.5 m 近景：沙面/铺装亮度比 | 1.66（原值） | **1.25** |
| 1.5 m 近景：红绿比差 | 0.234（原值） | **0.049** |

最终实拍截图 `20261216-221808-sand-lamp-fix-e9d20b/project/outputs/home-seabed-keepsakes-street-corner.png` 中，同一沙地取景框的屏幕平均从旧版 `(195.0, 201.4, 177.3)` 降到 `(40.6, 77.1, 65.5)`，与相邻铺装 `(41.5, 75.0, 72.4)` 同属深水青灰；区域均值受构图和沙斑遮挡影响，方向以独立差分读数与整图目检互证。环境物体（如 `home-seabed-keepsakes-neighborhood.png` 的墙体和 `seabed-materials` 的沙斑）已逐图回看，沙面不再是一块发白的贴片。

### 回归批次

| 批次 | 入口 | 结果 |
|---|---|---|
| `20261216-221808-sand-lamp-fix-e9d20b`（最终着色器修正后，实窗） | `visual-sand-match`；`visual-home-seabed-keepsakes`；`visual-seabed-materials`；`sunroom-ambience` | 依次 exit 0；579 项、107 项、735 项均 0 失败；警告分别 0 / 54 / 44 / 0；预期与意外错误均为空。4 张收藏品图、3 张采集图及 `_probe_sand_match/` 保留在批次 `project/outputs/`。 |
| `20261216-220913-kelp-swish-sand-b59fb5`（长海带减速后，实窗） | `sunroom-ambience`；`visual-sunroom-seaweed-layout`；`visual-tideward` | exit 0；735 / 69 项 0 失败，`visual-tideward` 27 lots、44 帧；警告 0 / 3 / 0。正式布置的 41 丛 2326 株海草仍全部落地，沙地、屋顶、墙面、巨藻、苔藓形态检查全通过。 |
| 同上 | `visual-sunroom-seaweed-kinds` | **exit 1，11 项中 1 项失败**：临时 `_ProbeMoss` 墙面样本只种上 3 株（阈值 ≥12）。该项只是测试内临时样本的墙体净空计数，不代表正式 41 丛布置；同批正式 `visual-sunroom-seaweed-layout` 69/0，未将该失败记为通过或隐藏。 |

警告是 Godot 既有 `agent_radius`、Control 锚点或退出时 ObjectDB 未清理提示，未伪称零警告。`visual-sunroom-seaweed-kinds` 的墙面样本失败保留，不据此放宽阈值；如需专门处理，应另查该临时样本所在建筑/净空条件，不属于本次速度或沙面改动。

### 当前版本连续实景录像

[Seabed-Kelp.mp4](../../../sea-work/deliveries/2026-12-16/Seabed-Kelp.mp4)：`sea-work/deliveries/2026-12-16/Seabed-Kelp.mp4`，5,445,605 字节，SHA-256 `0a623180d354851f9d3dc2003266c212de9c7994fd698f877304bf5a21ec599e`。H.264 High / yuv420p / 1280×720 / 24 fps / faststart，15.96 秒、383 帧，无音轨；FFmpeg `-xerror` 完整解码 exit 0，383 个时间戳逐帧连续，没有近重复的相邻粗缩略帧。

录制批次 `20261216-222044-seabed-polish-final-d527f9`，`visual-seabed-polish-video` exit 0、11 项断言 0 失败、0 警告、0 预期/意外错误。视频由正式 `sunroom_region.tscn` 真实渲染：0–7.96 秒为下层沙斑中的长海带（`sway_speed=0.2666`），7.96–11.96 秒为持续摆动的宽叶巨藻（`sway_speed=0.62`），11.96–15.96 秒为沙纹、海草与同层铺装同框（`tint_gain=(0.60,0.72,0.82)`）。使用隔离工程与 `--nosave`，脚本固定机位、隐藏 HUD，镜头在三段切换，未进行玩家游动或镜头输入；这是按 R06 对本次视觉改动提供的实机成片，来源帧与同帧参数在批次 `project/outputs/seabed-polish/`（`capture.json`、`00000.jpg`–`00382.jpg`），成片回看总览在 `mp4-review/decoded-sheet.jpg`。

## 范围与限制

- 长海带减速为 `0.43×`（比原来慢约 2.33 倍），未改摆幅；宽叶巨藻与苔藓不减速。
- 沙面只回归家园海底；未改旧九图、水面、水上参数或其他功能。低端设备、连续长时性能、全部手动路线与最终美术审美仍不签署。
- 沙面增益与当前深海环境、曝光、头灯与铺装色绑定；若以后改同层环境光、水深或 tonemap，需重跑 `visual-sand-match` 并重新回看，不靠估算续用旧值。
- 静态与契约门禁本次在文档完成后按项目约定运行，结果附在交付说明；工作区中并行产生的 `web/story.*` 与 `docs/features/quest/main_story.md` 不是本任务改动，未接触。
