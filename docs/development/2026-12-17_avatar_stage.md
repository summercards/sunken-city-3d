# 新手角色创建的独立舞台

2026-12-17。承接 [SEA-ONBOARDING-R20](../../docs/features/onboarding/spec.md#新手搭建角色的独立舞台)。只调整新旅程首次创建角色时的展示舞台；既有旅人的改衣入口（`avatar_session.begin(false)`）、角色模型、存档、场景手摆、玄关、主线与海底改动均未触碰。`arrival_camera.gd` 曾短暂重构，确认范围后已恢复 HEAD 原字节，改由独立舞台复用原肖像镜头参数。

## 改动

- 新增 `godot/src/avatar/creation_stage.gd`：在玩家当前位置围绕肖像镜头方向搭建独立摄影舞台——宽 52 m、高 30 m 的珊瑚橙（`#ff8765`）纯色背景平面（QuadMesh）和同色地面平面（`PlaneMesh`）；无木质甲板、无实景。
- 新增 `godot/shaders/creation_stage_backdrop.gdshader`：unshaded 纯色平面，叠加从 `godot/assets/ui/handdrawn/` 现有 28 个手绘图标动态生成的 7×4 白色 alpha 图集；70×40 图标网格（严格 7/4 整数倍避免接缝）作为暗纹平铺，着色器内持续平移、波动与呼吸；黄色（`#e8c85f`）暗纹压在珊瑚橙上，减少动态时停止推进但仍保留暗纹。
- `avatar_session.gd`：仅 `first_creation` 时创建 `CreationStage`，通过 `camera.environment` 临时覆盖独立工作室环境（纯色背景、无天空/雾/后期），挂两盏工作室灯；通过新增可选注入端口 `stage_world` 通知装配层暂停实时世界呈现。离开或销毁时解除相机环境、释放舞台并恢复世界。既有旅人编辑、旋转/焦点/保存/取消逻辑与 `arrival_camera.gd` 原逻辑不改。
- `bootstrap/main.gd`：在 `_setup_avatar` 注入 `stage_world = _set_creation_world_hidden`，仅对本次首建舞台临时隐藏 `World` 下可见世界节点与根下可见 3D 子节点（除 `Camera`、玩家与 `World`；保留 `Interior`/`VegetationWind` 不处理），并原样恢复 `visible`/`process_mode`；不改玩法状态、时钟、经济或存档。
- `avatar_editor.gd`：仅首次创建时左下提示文案改为「这是属于你的登岸留影，选好模样就出发吧。」；既有旅人编辑保留原文案。
- 新增验收入口 `godot/tools/capture_avatar_stage.gd`（`visual-avatar-stage`，注册在 `scripts/run_verification.py`），真实渲染检查纯色舞台存在、未着色着色器、手绘图标图集、暗纹随时间变化、实时世界隐藏、相机环境覆盖、离开后舞台与世界/相机环境恢复。

## 实测与证据

全部通过 `scripts/run_verification.py` 在隔离用户目录运行；真实渲染批次使用 Metal 实窗。

| 批次 | 检查 | 结果 / 退出码 |
|---|---|---|
| `20261217-150019-avatar-stage-final-20ada9` | `visual-avatar-stage`、`onboarding`、`home-upgrade` | 15/0 实窗 12 张检查、84/0、152/0；全部 exit 0 |
| `20261217-145041-avatar-stage-reg1-825e2b` | `onboarding`、`keyboard-entry`、`avatar` | 84/0、47/0、185/0；全部 exit 0 |
| `20261217-145241-avatar-stage-reg2-2c812d` | `first-days`、`visual-avatar-stage`、`visual-formal-surface-handoff` | 193/0、15/0、67/0；全部 exit 0 |
| `20261217-150134-avatar-stage-film-65259a` | `visual-story-opening-video` | 34/0，1583 帧 / 65.96 s，exit 0 |

- 真实渲染：`visual-avatar-stage` 在隔离工程 `project/outputs/avatar-stage-name.png` 与 `avatar-stage-name-later.png` 输出 822×462（按运行窗口 1280x800 逻辑缩放）画面并核对纯色背景（珊瑚橙主色）、黄色手绘图标暗纹平铺、人物站在纯色面前、右侧面板与既有创建流程正常。另回看 `avatar-stage-film-65259a/project/outputs/keepsake-story/` 第 101、151、221、281 帧确认名字、外貌、旅人证三页均为新背景，且第 541 帧起梦醒卧室恢复原场景。
- 验收视频：由 `avatar-stage-film-65259a` 全部 1583 帧编码到 `sea-work/avatar-stage-1217/opening-avatar-stage-20261217.mp4`（65.92 s，H.264/yuv420p/24 fps/1280×720，约 19 MB，SHA-256 `44406d48b3207fc018a331e6384450d05e36d29545ac11e479dd5aa2a2dd9c6e`），FFmpeg 全片解码 exit 0；回看拼图 `sea-work/avatar-stage-1217/opening-sheet.jpg`。
- 范围确认：`arrival_camera.gd` 已恢复与 HEAD 同字节；既有旅人改衣保留世界实景背景（`avatar_session.begin(false)` 不创建舞台），旧存档与角色数据未改。

## 过程与未执行项

- 首个探针 `20261217-144411-avatar-stage-probe1-6898fc` 编译失败（脚本里误用 `Vector3(Color)`），改为逐通道差后 `probe2`（11/0）通过；`probe3` 实拍时发现灯光过曝且图标图集参数键名不一致、`probe4` 修正 `icon_grid` 平铺与灯光；`probe5` 将暗纹由深红改为黄色提升可读性并确认最终参数。过程图仅作调试，不替代最终实拍。
- 未重新跑 `visual-avatar-customization`、NPC 外观、全部换装排列与旧 `b2-bedside` 旧接口测试；本轮只修改首次创建舞台与提示，不改变角色、存档、场景摆位或其它玩法。
