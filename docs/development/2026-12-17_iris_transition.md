# 进入游戏与完成创角统一改用黑幕圆幕

2026-12-17。承接 [SEA-ONBOARDING-R21](../../docs/features/onboarding/spec.md#iris-transition) 与 [SEA-UI-R69](../../docs/features/ui/spec.md#iris-transition)。

## 改动

- `godot/src/ui/sleep_curtain.gd`：`SleepCurtain` 画布层级由 100 提到 120，确保黑幕圆幕覆盖标题（100）、对白（70）与创角编辑（110），复用既有 `cover_blank()`/`uncover_blank()` 0.85 秒收圆 + 1.05 秒开圆，无新增黑幕文字。
- `godot/src/ui/start_screen.gd`：`_start()` 去掉 0.45 秒淡出与上移 tween，点击「开始游戏」立即发出 `start_requested`；标题入场淡入和排版未改。
- `godot/src/bootstrap/main.gd`：
  - `_suspend_for_avatar_or_title()` 隐藏其余 CanvasLayer 时跳过 `sleep_curtain`，让圆幕在标题层之上可正常收放。
  - `_begin_title()` 先 `cancel_blank()` 复位圆幕状态。
  - `_enter_game()` 改为异步防重入：`cover_blank()` 全黑后按新档创建 / 待续开场 / 已完成档案分别切换目标（首建走 `arrival_flow.begin()` 并瞬时切到独立舞台位置，不播放 `portrait()` 1.8 秒推近；待续/已完成用 `title_camera.finish()` 直接恢复原机位，不再做 1.1 秒 `title_camera.blend()` 镜头过渡），随后 `uncover_blank()`，首建最后 `arrival_flow.reveal_editor()` 打开编辑界面。
- `godot/src/avatar/avatar_session.gd`：
  - 首建 `begin(true)` 直接切到独立舞台相机位置（`portrait(..., 1.0, ...)` 一次性），不再播放 1.8 秒推近 tween；0.65 秒角色转身动画保留（仅表现旋转，不移动相机）。
  - `leave()` 首建分支改用同一 `curtain.cover_blank()`：先合幕遮住编辑界面与舞台，全黑中释放编辑器/清舞台/恢复原相机并发 `finished`（进入梦醒开场），再 `uncover_blank()` 展开圆幕到开场纸页，最后 `phase="idle"`。既有旅人改衣的 1 秒 `blend_back` 路径保持原样（不在本次请求范围）。
- `godot/src/onboarding/arrival_flow.gd`：新增 `reveal_editor()` 供主流程在开幕后打开编辑；`play_story()` 若检测到圆幕正在收/开，暂停开场故事处理直到 `phase_changed("idle")`，避免开场纸页在圆幕揭开期间计时导致字页提前读完。
- 既有 `title_camera.gd`、`arrival_camera.gd`、`homecoming.gd` 的镜头逻辑保持，仅入口与首建前后由镜头运动改为黑幕切换；卧室/玄关等其它流程（原已使用无字圆幕）未改。

## 实测与证据

全部通过 `scripts/run_verification.py` 在隔离用户目录运行，退出码取脚本原值。

| 批次 | 检查 | 结果 |
|---|---|---|
| `20261217-160621-iris-final-reg-e1e5d0` | onboarding、first-days、keyboard-entry、avatar、avatar-restart、title-screen、sleep-cycle | 85/0、193/0、47/0、185/0、8/0、39/0、46/0，全部 exit 0 |
| `20261217-155158-iris-titles-2-c74474` | title-screen、visual-title-screen-day/night/dawn | 39/0；三档 title-saved 各 29/0，全部 exit 0（含 `entry_phases==["closing","closed","opening","idle"]` 与灯光连续性检查） |
| `20261217-155904-iris-visual-d7bc3a` | visual-avatar-stage、visual-formal-surface-handoff、visual-avatar | 15/0、67/0、141/0，全部 exit 0 |
| `20261217-161050-iris-film-838c87` | visual-story-opening-video | 34/0，实窗 1280×720 / 24 fps / 1597 帧，exit 0 |

- 真实渲染回看：`iris-film-838c87/project/outputs/keepsake-story/` 抽帧拼图 `sea-work/iris-1217/transition-sheet.jpg` 已见标题上圆幕合拢（第 46/52 帧）、全黑后展开圆形看见新舞台（第 66 帧）、编辑界面出现（第 88 帧）；提交后圆幕合拢遮住舞台（第 205/212/222 帧），全黑中切回梦境办公室页（第 254 帧）。`visual-title-screen` 三档 16:9 构图仍保持。
- 验收视频：`iris-film-838c87` 的 1597 帧编码为 `sea-work/iris-1217/opening-iris-20261217.mp4`（66.50 s，H.264/yuv420p/24 fps/1280×720，SHA-256 `f6bff5daa98468ebce1dd906ed88333c415d76652909c5dd19366b4f8da0f42a`），FFmpeg 全片解码 exit 0。
- 测试更新：`test_onboarding.gd` 增加首次进入圆幕 `closing`、提交 `["closing","closed","opening","idle"]` 断言；`test_title_screen.gd`/`test_title_saved_time.gd`/`test_avatar_restart.gd`/`test_first_days.gd` 改为等待异步圆幕完成（真实时间上限或帧上限），不改断言目标。

## 过程失败与未执行项

- `iris-reg1` 编译失败：`main.gd` 中 `fresh_creation`/`pending_story` 布尔推断缺类型；改为显式 `bool` 后 `iris-reg2` 运行。
- `iris-reg2` 首次入口把开场立即计时，圆幕展开期间纸页字已跑完（onboarding 14 失败，均因字页已提前推进）：`avatar_session.leave()` 改为在圆幕全开前保持 `phase="leaving"`、`arrival_flow.play_story()` 对非 idle 圆幕暂停故事 `process_mode`，`iris-reg4`/`iris-reg5` 后 onboarding 全过。
- `iris-titles` 首次 `title-screen` 固定 1.9 秒计时在 headless 下不足以等完 3.0 秒圆幕，`visual-title-screen-day/night/dawn` 因主场景冷启动两帧读档在断言后才完成而失败（同既有测试异步时机）：改为等待条件/帧上限，`iris-titles-2` 后均 0 失败。
- `iris-reg6` 中 onboarding 85/0、first-days 193/0、keyboard-entry 47/0、avatar 185/0、avatar-restart 8/0 全过。
- 未重跑：全量 `core`、NPC 全量、线下/手机实机、全章节合并视频（旧逐章视频 MS-00 为旧转场版，不改动旧产物）。本轮仅改标题进入与创角前后转场及必要测试等待，未改其它玩法、存档、任务、地图与场景。
