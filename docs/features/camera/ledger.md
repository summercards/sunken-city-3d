# SEA-CAMERA · 相机跟随与手动控制 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-camera) · [功能文档](spec.md)

## 登记头

以下为本功能状态的唯一编辑源；主文档状态摘要与机器索引由工具读取本页汇总。`partial` 不代表失败，`planned` 不代表已有实现。

```json
{
  "feature_id": "SEA-CAMERA",
  "status": "partial",
  "owner": "OrbitCam / follow、manual 状态",
  "code_paths": [
    "godot/src/camera"
  ],
  "verification": [
    "dive-transition",
    "visual-dive-transition",
    "keyboard-travel",
    "visual-keyboard-farm-loop",
    "control-feel",
    "keyboard-control",
    "visual-corner-notebook",
    "visual-title-screen-day",
    "visual-title-screen-night",
    "visual-title-screen-dawn",
    "camera",
    "click",
    "framework-modules",
    "visual-title-screen"
  ]
}
```

## 设计承接与实施条目

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-CAMERA-R01 | follow/manual状态独立；camera8项通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-CAMERA-R02 | pan/orbit/zoom动作独立，阻断端口；click/camera通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-CAMERA-R03 | 潜水阶段切换及退出回海面；selftest与framework-integration通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-CAMERA-R04 | 已实现并专项核验 | [框架交付记录](../../development/2026-10-27_modular_framework.md)；[模块接口约定](../../architecture/module_contracts.md) |
| SEA-CAMERA-R05 | 独立镜头适配已实现，真实鼠标入场验证 | [本轮交付](../../development/2026-10-27_minimum_loop_and_title.md) |

## 资源与调用入口

- [godot/src/camera](../../../godot/src/camera)

资产记录见 [资产总入口](../../../assets/registry/README.md)。共用资产按 AssetID 引用；未取得生产 AssetID 的旧运行资源通过路径定位并标注补登，不自动认定正式资产验收完成。

## 当前接口清单

resume_follow / suspend_follow / restore_follow / setup / set_distance；状态见 camera/states，动作见 camera/actions。

[模块接口约定](../../architecture/module_contracts.md) 给出跨功能依赖、状态机和持久化契约；兼容字段仅供已有调试工具，不作为新增业务写入口。

## 验证记录

当前入口：`python3 scripts/run_verification.py camera click framework-modules`。

2026-10-23 历史实测结果见 [工程拆分记录](../../development/2026-10-23_feature_split.md)，该记录标明每项测试、退出码、日志与未执行项。历史验证不自动升级为本次通过。与本功能目标相关但未被现有测试覆盖的条款仍保持待核验。

- 2026-10-23 验证：主文档、条款承接、路径与资产结构检查通过。 核心专项 camera、click 本轮均退出 0；测试覆盖范围以[验证摘要](../../development/2026-10-23_verification_summary.json)为准。

## 遗留与下一步

镜头拆为 follow/manual 状态和 pan/orbit/zoom 动作，UI 阻断经 input_blocked 回调注入，读档恢复跟随。跨分辨率与目标设备手感仍需验收。

## 变更记录

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-CAMERA-R09 | follow按角色真实高度，manual保留旧范围；镜头数值未改 | [角色框架实测](../../development/2026-10-29_character_physics_framework.md) |

SEA-CAMERA-R09：仅移除follow模式的旧10m高度夹限，保留manual范围和全部镜头数值。camera与角色物理集成证据见[本轮交付](../../development/2026-10-29_character_physics_framework.md)。

- 2026-10-23：从主文档和现有工程建立本功能独立文档、账本与代码入口；目标设计完整保留，未修改玩法数值。

## 2026-10-26 功能与健康审计

SEA-CAMERA-R01/R02/R03：camera 8项通过，含默认跟随、手动接管、恢复与30/60/120FPS阻尼。visual-click打开视角面板失败；完整设备、遮挡与人工手感未验，保持partial。

[本轮审计与证据](../../development/2026-10-26_feature_architecture_save_3c_audit.md)。本轮只审计和登记，未修改玩法实现。

## 2026-10-27 模块框架落地

镜头拆为 follow/manual 状态和 pan/orbit/zoom 动作，UI 阻断经 input_blocked 回调注入，读档恢复跟随。跨分辨率与目标设备手感仍需验收。

新增条款 SEA-CAMERA-R04 已接入独立文件和公开接口。本次结果见 [框架交付记录](../../development/2026-10-27_modular_framework.md)；此前审计是历史观测，已修复项以本次实测为准，未覆盖目标保持原状态。

2026-10-27 接口收口：公开姿态入口：apply_pose / orbit；Main 不再调用镜头私有姿态方法。

## 2026-10-28 开始构图与存档时刻

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-CAMERA-R06 | 已实现；保持角度的房屋上移、按钮右移、三分辨率原生布局，白天/夜间/清晨存档冷启动与实际点击入场光照连续核验 | [本轮交付](../../development/2026-10-28_title_composition_saved_time.md) |

开始机位只在TitleCamera临时接管，不改变玩家存档姿态；未修改光照时段参数、资产资源或存档格式。当前整体功能状态保持原状，目标设备等边界见交付记录。


## 2026-10-28 右下视角锁定

| 对应条款 | 实施状态 | 证据 |
|---|---|---|
| SEA-CAMERA-R07 | 已实现；真实鼠标点定位图标恢复跟随、手动观察释放、状态颜色回填及三分辨率右下布局 | [本轮交付](../../development/2026-10-28_hud_date_camera_lock.md) |

复用原resume_follow/follow_enabled，不增加镜头状态写入者；UI只有展示状态。

## 2026-10-29 自由海域镜头

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-CAMERA-R08 | 已实现；远处相机目标不被旧边界夹回，真实海上施工近景通过 | [本轮交付](../../development/2026-10-29_open_ocean_building.md) |

## 2026-11-02 新旅程与角色档案

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-CAMERA-R10 | 已接入，专项与回归以本轮记录为准 | `onboarding / visual-avatar`；[交付](../../development/2026-11-02_avatar_and_arrival.md) |

## 2026-11-05 缩放上限 77.8 米

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-CAMERA-R11 | 已实现（含同日修订）；`zoom_max` 190→**77.8**（旧区间 9~190 的 38%），开局 `distance` 保持 54.25 不变；滚轮/捏合/面板均被钉在 77.8 米，下限 9 米；8 个需要更宽机位的证据脚本在自己文件内临时抬高 `zoom_max` | `camera` 12 项、`visual-camera-zoom` 14 项；[本轮交付](../../development/2026-11-05_camera_zoom_max_38.md) |

玩家侧只有一条变化：能拉到的最远处从 190 m 收到 77.8 m，开局机位不变。FOV、俯角、阻尼、跟随/手动接管、UI 阻断、存档字段均未改动；工具侧的 `zoom_max` 抬高只影响证据取景，不代表玩家可达范围。

首次落地按 38 m 实施，同日由主人指认「截图那个取景才是最远」后修订为 77.8 m。
38 m 那一版的实施与实测记录保留在交付文档中，作为被推翻过程的证据，不作为当前状态。

## 2026-11-05 键盘不再驱动镜头

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-CAMERA-R12 | 已实现；删除 `OrbitCam._keyboard()` 的平移与 Q/E 旋转，键盘全部归角色与交互，镜头只保留鼠标拖拽/旋转/滚轮/捏合；跟随、俯角、FOV、阻尼、77.8 米上限、UI 阻断未改 | `keyboard-control`（按住方向键时 `cam.target` 不变）、`camera` 复跑通过；[本轮交付](../../development/2026-11-05_keyboard_control.md) |

## 2026-11-05 · 尺度联动

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-CAMERA-R13 | 已实现；`Dimensions.CAMERA_FOCUS = 0.7×SCALE = 1.05` 统一替换 `follow.gd`/`orbit_camera.gd`/`main.gd` 三处/`room_controller.gd` 的写死 0.7；到达与捏人肖像的中心、距离、横移同乘 | `camera` 与 `onboarding` exit0（`camera-follow` 的「跟随世界坐标」断言改为对 1.05 m 取点）。[本轮交付](../../development/2026-11-05_character_scale_150.md) |


## 2026-11-05 跟随手感

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-CAMERA-R14 | 已实现；`_track_subject` 做位移继承 + 速度估计 + 前视缓动，`follow.gd` 只负责把前视加进目标点；跟随时不再残留匀速滞后 | `control-feel`（前视 1.19 m、残差 0.016 m、站定回零）、`camera`、`visual-camera-zoom`、`visual-walk-facing` 复跑通过；[本轮交付](../../development/2026-11-05_control_feel.md)。手动接管/固定机位/房间环视不加前视。 |

## 2026-11-06 独立键盘取景入口

登记头仍 `partial`。历史 R12 的「只留鼠标」由 R15 覆盖；WASD/方向/Q/E不驱动镜头的约束保留。

| 对应设计条款 | 当前实施状态 | 证据 / 待验 |
|---|---|---|
| SEA-CAMERA-R15 | `[`/`]`旋转、`-`/`=`缩放、F恢复跟随的正式室外键盘路径已通过；复用门禁与既有状态 | `test_keyboard_travel.gd:201`；`20261106-200446-keyboard-release-regression-eae88a/report.json`：travel374/0、camera12/0、keyboard-control30/0、control-feel31/0，均exit0、passed=true |

证据根`D:/projects/sea-work/verification/`，`20261106-194828-keyboard-visual-travel-final-09cca9/report.json`同样travel374/0通过，visual-farm617/0为真实渲染种植链，不冒称室内镜头边界视觉专项。旧374/0因负Rect导致runner FAIL保留为过程，`.abs()`修后已两轮通过，不再pending。200446完整报告14通过/4失败，其中interaction-reach/dock-seed/minimum-loop/harvest-receive旧契约失败保留为过程；201957适配报告已分别35/0、22/0、147/0、92/0，均exit0、passed=true，不再待填。主线程keyboard-final-contracts最终批次待附，不以旧批次冒称新批次通过。完整路径、室内/设备/组合边界见[总交付](../../development/2026-11-06_keyboard_complete.md)；整体partial。没有改用户TSCN、资产/哈希或运行新检查。

## 2026-11-09 缩放区间收窄到 7%–38%

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-CAMERA-R16 | implemented；`zoom_min/zoom_max` 9–77.8 → **13.82–35.14**，显示刻度改锚 `zoom_ref_min/zoom_ref_max = 9/77.8`，开局 `distance` 54.25 → **27.9**（区间 66%，显示读 27.5%）；抓图工具机位改锚**船**（原锚甲板点，13.82 m 时会被屋体挡住）并按目标屏幕位置取滚轮锚点（原固定 (540,337)，滚满 20 档把 target 拖走 21 m，近景拍成空水面） | `camera` 14/0 PASS（`D:/projects/sea-work/verification/20261109-172516-final-dock-cam-9ef8a4/report.json`）；`visual-camera-zoom` 18/0 PASS、真实渲染 1280×800 三张（最远/顶到上限/最近，`D:/projects/sea-work/verification/20261109-174222-camzoom-fix-5cae98/report.json`）。两端读数为 38% / 7%，与主人截图一致。本条覆盖 R11 的两端值，R11 其余内容（工具侧临高 `zoom_max`）保留。[本轮交付](../../development/2026-11-09_dock_hotspot_and_zoom_range.md)。 |

## 2026-11-10 潜水入水镜头 R17 跨链（运行 PENDING）

核对既有最大 R16 后追加 R17，历史完整保留。登记头 status=`partial`、owner=`OrbitCam / follow、manual 状态` 和 code_paths 原样保留，verification 仅精确追加已存在的 `dive-transition` / `visual-dive-transition`，不代表新增实现或运行通过。潜水镜头归 **SEA-DIVE / Shared DiveRuntimeController**，本账本只登记 SEA-CAMERA-R03 的交接关系，不修改 OrbitCam 或海面 R16 参数。

| 对应设计条款 | 当前承接状态 | 预计证据 / 待验证要求 |
|---|---|---|
| SEA-CAMERA-R17 | 现行设计已登记，运行 pending：同控制器/同entry进度，黑幕内prepared enter且entry_verified（如存在）即准备初始镜头并uncover，不等swim；opening位置/Air/镜头保持，幕idle不可见后进入entering/release；6.3→7.5m、76→72°、略仰回基础pitch、≤0.08m单次heave/无roll，保留0.32m双clip，swim清入水残速但镜头不snap | [DIVE R44–R51承接](../dive/ledger.md#2026-11-10-可见入水-r44r51-承接现行设计--运行-pending)；预计 `dive-transition` / `visual-dive-transition` 检验时序/碰撞/连续构图，`dive-control` / `visual-dive-control` 检验常规72/78及距离4..13m不变；当前没有本轮通过计数/最终报告 |

关联时序：cover0.85s → 真实全黑post-draw → 加载/碰撞选点 → prepared enter/verified与角色镜头准备 → uncover1.05s（零位移/Air冻结）→ 原幕彻底idle且不可见 → Session phase entering / controller.release_entry → home1.65s水下1.6→4.8m或old9 2.2s至Y=-10（统一ease-out）→ swim才解除switching/transition_frozen。整个entry输入/save/日期/氧气冻结，Map只提供camera_clip，不新增Splash FSM或第二镜头owner。

**运行验收 PENDING，不预签 PASS**：主线程创建并回填 [入水表现开发记录](../../development/2026-11-10_dive_entry_splash.md)，记录命令/批次/报告、计数/退出码、unexpected/leak、真实全黑与opening/entering/swim连续证据，以及近墙双clip、heave、尾迹和无snap的审阅结果。旧camera14/0、visual-camera-zoom18/0等仅为旧海面专项，不证明本轮通过。本次不运行Godot/runner/sync，不改GDD/代码/其他文档或用户TSCN；120m/水位101.587442保持，设备/持续性能/用户终审仍未签。

## 2026-11-10 R17最终回填

| 条款 | 当前状态 | 本轮证据 |
|---|---|---|
| SEA-CAMERA-R17 | 已实现并专项验收：潜水Controller统一入水镜头，opening Transform/FOV固定，幕退场后下压/拉开回稳，首swim无snap；最终家园pitch0.16rad/偏移−0.22rad，水面边缘高于头顶；不改OrbitCam所有者或海面参数 | A transition500/0、control396/0；B真实transition404/0、control403/0，21帧已审阅；C海面camera14/0 |

A=`20261110-233501-dive-entry-polish-core-cc526e`、B=`20261110-233501-dive-entry-polish-visual-6a99e7`、C=`20261110-233926-dive-entry-final-integration-222f98`，报告位于工程外verification目录。三批12个计数入口合计5857/0，另3存档入口通过，均exit0/PASS、unexpected=[]。此前PENDING为文档委派阶段，现以本节和[开发记录](../../development/2026-11-10_dive_entry_splash.md)为准；全局sync79/只读81问题未过（含本轮已改脚本待定向哈希及其它登记漂移），功能保持partial，低端/长时/用户终审未签。

## 2026-11-14 水下体验镜头与轻潜水镜（planned）

承接 [3–5分钟潜水主方案](../dive/underwater_experience_plan.md)、[SEA-DIVE-R52–R75](../dive/underwater_experience_plan.md#4-r52r75-设计条款) 与 [本轮开发记录](../../development/2026-11-14_underwater_experience_plan.md)。本节只登记设计，保留登记头 `status=partial`、owner 与既有验证入口；不把历史 R17 运行签署外推为本轮通过。

| 对应设计条款 | 当前实施状态 | 证据 / 待验证要求 |
|---|---|---|
| SEA-CAMERA-R18 | planned；候选默认距离9.5m、滚轮5..16m、vFOV74°/冲刺80°，显式KEEP_HEIGHT；由Shared DiveRuntimeController唯一拥有，0.32m双clip、无roll、手动不抢镜，海面OrbitCam/R16不变 | 待 `underwater-experience`、`visual-underwater-experience`、`dive-transition`、`visual-dive-transition`、`camera` 实现后验证；需覆盖碰撞挡停、实际速度为零时冲刺FOV归零、进出水连续与三宽高比，当前planned/pending |
| SEA-CAMERA-R19 | planned；轻潜水镜可关闭，中心55%不扭，边缘默认位移≤短边1.5%、上限3%、可归零；世界雾与透明合成后、HUD/圆幕前；共享正向标签投影与点击逆映射，零强度等价 | 待真实渲染验证16:9、16:10、21:9及Compatibility的合成顺序、边缘位移、标签/拾取对齐和零强度等价；不能以静态shader或无渲染断言代签 |

委派写作阶段不运行 Godot、runner、sync；主线程本轮静态检查与全局sync/check结果见[开发记录](../../development/2026-11-14_underwater_experience_plan.md)，不新增verification名称、登记头不变。

2026-11-14复审承接R18/R19：补齐入水7.8m/78°→用户距离/74°候选、实际旧值区分、径向55%定义、照片保留水下环境与标签锚点映射；出水只白名单推进表现tick，不解除输入/奖励门禁。P0已实现9.5m、5–16m、vFOV74/80、KEEP_HEIGHT与浅层clip，`dive-control`及真实Forward+视觉专项通过；轻潜水镜/标签逆映射和宽高比矩阵仍未实现。

P0补验补充：同一Controller在正式Session返回时保持exit，直到真实黑帧后才进入surface；挡墙后冲刺意图清除，避免冲刺FOV残留。`dive-transition`、`visual-dive-transition`和`visual-dive-control`本轮exit0。R19轻潜水镜、标签逆映射、三宽高比与Compatibility仍为planned/pending。


## 2026-11-19 最小入口复用 OrbitCam

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-CAMERA-R20 | 最小入口范围内已实现并验证；既有功能条款状态不变 | 复用未改的镜头组件；真实输入事件验证跟随、右拖旋转、缩放、旋转后移动轴、F 恢复；未单测触控板手势。 [开发与证据](../../development/2026-11-19_minimal_main.md)。 |


## 2026-11-19 最小海面入口：海上 3C

| 对应设计条款 | 当前实施与证据 |
|---|---|
| SEA-CAMERA-R21 | 实际窗口验证镜头跟船、F 恢复船目标、泊位拒绝不切镜头及安全回岸后恢复陆地跟随；原陆地镜头专项 42/0。 |

[开发与验证](../../development/2026-11-19_minimal_sea_3c.md)。


## 2026-11-19 白盒登离船拖拽复验

复核 SEA-CAMERA-R04／R21：补读后确认 OrbitCam 的 `resume_follow()` 只清平移，不清右键/中键旋转。仅白盒成功登离船时先释放旋转，再走原跟随复位；拒绝时不清手动状态。覆盖按住右键上船、按住中键与左键下船两个反例。详见[契约复核与当前实测](../../development/2026-11-19_minimal_sea_3c.md#补读与契约复核)。


## 2026-11-19 sea 0.1 镜头相对四向复验

复核 R04/R21：同一镜头拥有显示和手动轨道，用户转动后陆地和船都读取当前实际相机方向；原脚本、跟随交接、F 恢复及跨态清拖拽不变。实际窗口包含两次独立鼠标改变视角及其后的四向测试。 [方向更正与复验](../../development/2026-11-19_minimal_sea_3c.md#sea-01-方向更正)。

## 2026-11-20 正式世界总集成门禁

R04/R21：原入口 zone1 往返恢复同一海面镜头；F 复焦原主体通过。白盒按模式切换船/人目标的正式移植未签署。 部署状态不变，结果及未验边界见[开发与证据](../../development/2026-11-20_formal_world_integration.md)。

## 2026-11-20 陆地与海面近距广角

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-CAMERA-R22 | 两入口局部 profile 已接入；其他镜头默认、交接及百分比刻度保持。F5 仍白盒。 | 实窗同机位 8 对、合入后镜头 19/0、室内 763/0、白盒海上 157/0，exit 0；独立潜水和正式键盘往返通过。标题镜头新断言通过，商店旧断言前后均失败。详见[交付记录](../../development/2026-11-20_surface_camera.md)。 |


## 2026-11-20 正式 Main 手动海上 3C

R04/R22：上下船只在正式安全命令成功后调用一次 `restore_follow(player)`；失败不改视角，潜水往返恢复原海面镜头，不改标题、室内与潜水镜头。 [实窗、碰撞来源和未覆盖范围](../../development/2026-11-20_formal_manual_sea.md)。

## 2026-11-20 正式 Main 船与人物跟随复验

| 条款 ID | 实施与证据 |
|---|---|
| SEA-CAMERA-R23 | 已补上白盒交接语义：真窗口开启跟随，登船转跟船体、右键／中键释放前即取消拖转、无镜头瞬移；鼠标改变机位后方向键仍按画面航向；F 恢复船目标，上岸后继续跟随步行旅人。`visual-formal-surface-handoff` 33/0，exit 0。[复验](../../development/2026-11-20_formal_manual_sea.md#正式-f5-角色镜头操控补齐与实窗复验) |

## 2026-11-21 正式 Main 镜头接线复核

R23：跟随交接实窗 38 项通过，镜头专项 19 项通过。运行探针另确认 Main 传给镜头的面板输入门禁未绑定，相关赋值位于提前返回后的不可达区。[审计与证据](../../development/2026-11-21_main_3c_audit.md)。

## 2026-12-01 正式玩法开局机位

| 对应设计条款 | 实施状态 | 证据 |
|---|---|---|
| SEA-CAMERA-R24 | 正式 Main 在初始化时选现有最远档 29 m，俯角约 38°；缩放和俯仰边界、垂直 FOV、切换和跟随规则保持。 | `camera` 检查起始值及两端；新、旧旅人入场实窗证据与未验项见[本轮记录](../../development/2026-12-01_camera_start_widescreen.md)。 |

## 2026-12-14 · 船票背面的画

承接 SEA-CAMERA-R24。`Homecoming` 临时取景，不改日常跟随参数。门内看向外景，白光后看木屋、掠海、跟鸟和旅人反应；第二页平滑回正，少动态直接切回，跳过同样复位。`visual-avatar` 75/0、`first-days` 97/0。见[实测记录](../../development/2026-12-14_morning.md)。

## 2026-12-14 · 从肩后望海，再绕出木屋

承接 SEA-CAMERA-R24。全黑换景后，`Homecoming` 用一条连续弧线衔接开圈 1.05 秒、背影 2.8 秒和绕屋 5.8 秒；海面、飞鸟和反应后才出对白。只调整临时机位避开入口玻璃与立杆，第二页起回归日常 29 m、俯视 38°、垂直 FOV 46°。少动态固定取景，跳过也复位。实拍按真实像素换算肩部投影，动态最低对比度 0.499，少动态展开和背影均大于 0.60。`camera` 21/0、`visual-avatar` 138/0、正式交接 67/0。见[实测记录](../../development/2026-12-14_papercut.md)。
