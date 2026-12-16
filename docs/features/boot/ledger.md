# SEA-BOOT · 启动与会话装配 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-boot) · [功能文档](spec.md)

## 登记头

以下为本功能状态的唯一编辑源；主文档状态摘要与机器索引由工具读取本页汇总。`partial` 不代表失败，`planned` 不代表已有实现。

```json
{
  "feature_id": "SEA-BOOT",
  "status": "partial",
  "owner": "Main 装配 / ActorController 模式 / GameState 投影",
  "code_paths": [
    "godot/src/bootstrap",
    "godot/project.godot",
    "godot/scenes/main.tscn"
  ],
  "verification": [
    "onboarding",
    "first-days",
    "visual-formal-surface-handoff",
    "visual-title-screen-day",
    "visual-title-screen-night",
    "visual-title-screen-dawn",
    "framework-integration",
    "save-protection",
    "visual-formal-default-launch"
  ]
}
```

## 设计承接与实施条目

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-BOOT-R01 | 装配通过；selftest537项覆盖正式主场景 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-BOOT-R02 | 控制器输出模式；潜水 enter/swim/exit 与读档复位已测 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-BOOT-R03 | runner 在 Autoload 前隔离，专项配对单独共享存档 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-BOOT-R04 | 已实现并专项核验 | [框架交付记录](../../development/2026-10-27_modular_framework.md)；[模块接口约定](../../architecture/module_contracts.md) |

## 资源与调用入口

- [godot/src/bootstrap](../../../godot/src/bootstrap)
- [godot/project.godot](../../../godot/project.godot)
- [godot/scenes/main.tscn](../../../godot/scenes/main.tscn)

资产记录见 [资产总入口](../../../assets/registry/README.md)。共用资产按 AssetID 引用；未取得生产 AssetID 的旧运行资源通过路径定位并标注补登，不自动认定正式资产验收完成。

## 当前接口清单

Main._setup_save_registry 装配模块快照；capture_world_state / restore_world_state / validate_world_state 为世界适配接口。

[模块接口约定](../../architecture/module_contracts.md) 给出跨功能依赖、状态机和持久化契约；兼容字段仅供已有调试工具，不作为新增业务写入口。

## 验证记录

当前入口为 `python3 scripts/run_verification.py visual-formal-default-launch framework-integration save-protection`。

2026-10-23 历史实测结果见 [工程拆分记录](../../development/2026-10-23_feature_split.md)，该记录标明每项测试、退出码、日志与未执行项。历史验证不自动升级为本次通过。与本功能目标相关但未被现有测试覆盖的条款仍保持待核验。

- 2026-10-23 验证：主文档、条款承接、路径与资产结构检查通过。 核心专项 selftest 本轮均退出 0；测试覆盖范围以[验证摘要](../../development/2026-10-23_verification_summary.json)为准。
- 2026-10-24 验证：SEA-BOOT-R01 的装配顺序缺陷（`_unhandled_input` 在 HUD 建成前读 `hud._panel_open`）已修；`run_verification.py selftest ocean parity` 三项 exit=0，证据见[启动报错修复记录](../../development/2026-10-24_bootstrap_startup_input_guard.md)。

## 遗留与下一步

Main 保留场景装配、输入路由、跨功能流程及兼容转发；行走、航路、奖励、状态机和存储规则由独立服务拥有。GameState.mode 仅作兼容投影，正式模式由 ActorController 驱动。

## 变更记录

2026-10-29角色物理接入：Main只增加唯一物理帧驱动与空间/高度适配；原Explorer节点路径与Transform保留，原生类型改为CharacterBody3D，其它内容不变。[角色框架交付](../../development/2026-10-29_character_physics_framework.md)。

- 2026-10-23：从主文档和现有工程建立本功能独立文档、账本与代码入口；目标设计完整保留，未修改玩法数值。
- 2026-10-24：`_unhandled_input` 增加 HUD 存在性早退，`cam_panel` / `grade` / 船靠岸提示的 `hud` 访问补空判断。装配顺序与玩法数值未变。

## 2026-10-26 功能与健康审计

SEA-BOOT-R01/R03：Main仍合并移动、交互与存档协调。隔离双进程复现默认启动不自动读档而开启120秒自动存档，会覆盖旧槽。需先完成继续/新局与自动保存门禁。

[本轮审计与证据](../../development/2026-10-26_feature_architecture_save_3c_audit.md)。本轮只审计和登记，未修改玩法实现。

## 2026-10-27 模块框架落地

Main 保留场景装配、输入路由、跨功能流程及兼容转发；行走、航路、奖励、状态机和存储规则由独立服务拥有。GameState.mode 仅作兼容投影，正式模式由 ActorController 驱动。

新增条款 SEA-BOOT-R04 已接入独立文件和公开接口。本次结果见 [框架交付记录](../../development/2026-10-27_modular_framework.md)；此前审计是历史观测，已修复项以本次实测为准，未覆盖目标保持原状态。

## 2026-10-28 开始构图与存档时刻

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-BOOT-R05 | 已实现；保持角度的房屋上移、按钮右移、三分辨率原生布局，白天/夜间/清晨存档冷启动与实际点击入场光照连续核验 | [本轮交付](../../development/2026-10-28_title_composition_saved_time.md) |

开始机位只在TitleCamera临时接管，不改变玩家存档姿态；未修改光照时段参数、资产资源或存档格式。当前整体功能状态保持原状，目标设备等边界见交付记录。

## 2026-11-02 新旅程与角色档案

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-BOOT-R06 | 已接入，专项与回归以本轮记录为准 | `avatar-restart / onboarding / visual-avatar / framework-integration`；[交付](../../development/2026-11-02_avatar_and_arrival.md) |

## 2026-11-07 潜水地图会话挂起与返回

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-BOOT-R07 | 源码已接入Main轻量DiveSession装配、来源/奖励注入及移出树缓存；切current_scene后只保留一张海底runtime。返回同一Main，不free/重建/读档，恢复原姿态模式、相机环境及出树清理的投影/端口；挂起期间保留save_registry并暂停海面时间/天气/经营/自动存档 | `Main._setup_dive / _exit_tree / resume_after_dive_map`、`DiveSession.enter_map / _commit_return`；`dive-maps / visual-dive-maps`结果 **pending，待父线程补充** |

初填pending为过程状态；最终R07由`20261107-190643-dive-map-switch-signed-451501`签署：dive-maps312/0、真实322/0、framework-integration52/0、minimum-loop147/0，均exit0，无非预期错误。九图返回同Main/镜头环境/地面投影、缺氧及异常销毁已覆盖；破损资源setup回滚未故意损坏文件实测。功能状态保持partial。[最终实测与边界](../../development/2026-11-07_dive_map_switch.md#10-最终实测与签署)。

## 2026-11-11无损性能优化第一批

承接 SEA-BOOT-R01/R02/R04；仅按本轮主线程提供的实施与已通过结果追加登记，不修改登记 JSON、status 或原条款历史。

- Main 在室内不提交室外 zone/water 表现更新，但 `water.time` 与 weather 模拟相位继续推进，不能把隐藏优化解释为冻结模拟。
- 近距交互仲裁结果只在同一次调用内复用，不新增跨调用陈旧缓存；提示、图标与动作继续同源。
- Weather 表现相位由 Main 的 `advance_time(delta)` 推进，不读取系统墙钟；原会话暂停与生命周期所有权保留。
- 已提供结果：`performance-equivalence` 19/0、UI 19/0、interactor 15/0；`click`、`keyboard-panels`、`pick-mesh`、facing、`boat-water-contact` 通过。这里只回填已提供结果，未新增测试或本地复跑。
- `roof_reveal`、`shop_sightline` 的门控尝试已撤回，`boat.gd`、`farm_plot.gd` 已还原，不计为本批优化。串行两轮室内耗时为 6.222→4.782 ms、5.236→4.458 ms；海面收益波动，不承诺稳定收益。

[主记录](../../development/2026-11-11_performance_optimization.md)由主线程建立并回填最终数据；最终视觉、存档及经营回归仍处理中，本节不预签完整验收。

## 2026-11-13 架构与生命周期深审（未修复）

承接R01/R02/R04/R07。46功能有独立文档/账本、导航图无环，但28脚本多功能路径覆盖、11无覆盖，code_paths未区分唯一编辑权/整合/依赖；Main仍含NPC/打捞策略、跨私有调用，DiveSession回读全局与HUD宽门面。25服务/0架构门禁有盲区，不签完整独立维护。

真实潜水zone1往返同Main同职业Panel，退树清query/perform而返树未重注入，职业入口报未接入(G02)；房间/疲劳稳定态busy遗漏(S08/S09)和动作目标转交(G01)亦有动态证据。优先统一挂起/最终销毁及会话事务；规则按行为归所属模块，Main/HUD/SaveSchema整合热点单写者串行接线，不按行机械拆分。未修生产。逐项A01–A08及B0–B4计划见[深审记录](../../development/2026-11-13_engine_deep_audit.md)。

## 2026-11-13 B1 最小装配修复

承接 R02/R04/R07：Main仅增加房间/疲劳统一busy、共享过场互斥、恢复与旧timer失效接线，职业面板返树resume及最终dispose。未移动业务策略、未改SaveGame/schema、资产或main.tscn；本子批保留共享工作区已有存档核心修改。

最终合批15入口exit0/PASS，含framework52/0、room163/0、energy40/0、careers87/0、dive-transition501/0、外部b1-lifecycle109/0；最后两脚本守卫加强另跑interactor41/0+room163/0。npc-integration当前锚点前置失败/exit124仍留。全部headless，不签真实渲染、跨进程零体力或零泄漏。[实际证据与边界](../../development/2026-11-13_engine_deep_audit.md#b1-交互生命周期子批实际实施)。

## 2026-11-14 B2 会话装配承接

承接SEA-BOOT-R01/R02/R04（S11/S12/S14/S15/G05）：统一busy_query汇集Economy/NPC/SeaProps，拒绝跨owner中间存读；恢复主动刷新纯消费者。启动识别pending reset intent（即使无主档/bak），read_recoverable先恢复；失败临时_save_protected与_autosave_on意愿分离，保护时倒计时冻结，成功显式load/reset接管成功target防覆坏槽，不开启nosave/capture/测试禁用。睡前owned modal真实close/cancel再hide，醒来不复活旧确认。

b2-session51/0、reset-atomic98/0、transactions103/0 PASS/exit0；集成B19入口18PASS，旧save-protection断言exit1保留，新冻结断言补跑待父最终追加。memento修订后跨进程、真实视觉及最终契约另待，不用早批hash/旧图签当前；登记头partial不变，不将共享workshop/plant_authoring改动归本批。[B2主记录](../../development/2026-11-13_engine_deep_audit.md#b2-业务事务与空间修复最终回填2026-11-14)。

### B2 最终状态（2026-11-14）· [主记录](../../development/2026-11-13_engine_deep_audit.md#b2-最后复测与签署范围2026-11-14)
- 012421强化真实可支付及旧确认Callable有效后session53/0、exit0；010438十入口全exit0，含修订save-protection行为门禁与三视觉，旧失败保留；当前去重33最新入口33PASS/exit0（30逻辑+3视觉），非单批/全selftest。
- 当前012203矩阵unit0、五seed预期引擎-9/runner1、五recover0、外层0，详见`/Users/zyq/work/sea-work/b2-reset-atomic-results.json`；契约sync532/check533 issues均exit1，未写派生/刷hash。设备断电/磁盘满/并发写/长时泄漏未签，登记头partial不变。


## 2026-11-20 正式 Main 默认入口恢复

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-BOOT-R10 | 已恢复共享默认入口为 `res://scenes/main.tscn`，并恢复 Zones/Economy/GameState 三项 Autoload；隔离实际启动检查 9/0、asset-import exit 0。阳光房实体盒、手动海面、上下船迁移仍未完成，F5 恢复不代签这些功能。 | `/Users/zyq/work/sea-work/formal-main-default-jcAzcj/verification/20261120-100955-verification-1be1cc`；[本次记录](../../development/2026-11-20_formal_main_default_entry.md) |

## 2026-11-19 默认入口与可回退旧入口

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-BOOT-R08 | 最小入口范围内已实现并验证；既有功能条款状态不变 | 独立备份旧循环 112/0；默认真实启动 exit 0；本地恢复配置 9/0。并行新增 GLB 导入后对当前树复验同样 9/0。 [开发与证据](../../development/2026-11-19_minimal_main.md)。 |


## 2026-11-19 最小海面入口：海上 3C

| 对应设计条款 | 当前实施与证据 |
|---|---|
| SEA-BOOT-R09 | 默认入口真实窗口启动 120 帧 exit 0；隔离重导入后旧入口 9/0、exit 0。 |

[开发与验证](../../development/2026-11-19_minimal_sea_3c.md)。

## 2026-11-20 正式世界总集成门禁

R02/R04/R07：原完整入口及三 Autoload 隔离重启通过，zone1 往返恢复原 Main。R09 白盒入口现状不变；正式入口候选未落地。 部署状态不变，结果及未验边界见[开发与证据](../../development/2026-11-20_formal_world_integration.md)。

## 2026-12-01 统一 21:9 游戏画幅（历史版本）

| 对应设计条款 | 实施状态 | 证据 |
|---|---|---|
| SEA-BOOT-R11 | 曾设定 2100×900 逻辑视口、1400×600 默认桌面窗口。`canvas_items` 保持等比，非 21:9 宿主留边；该画幅由下方 16:9 修订取代。 | 历史实测记录见[本轮记录](../../development/2026-12-01_camera_start_widescreen.md)。 |

## 2026-12-01 统一 16:9 游戏画幅（现行）

| 对应设计条款 | 实施状态 | 证据 |
|---|---|---|
| SEA-BOOT-R11 | `project.godot` 现设定 1600×900 逻辑视口、1280×720 默认桌面窗口。`canvas_items` 保持等比，非 16:9 宿主留边；启动入口、相机参数和存档未改。 | `start-16x9-final`：camera、onboarding、visual-title-screen、visual-formal-default-launch、visual-formal-surface-handoff 均 exit 0；`16x9-room-rerun` room exit 0、`dive-control` exit 0。截图均为 1280×720。 |

## 2026-12-13 · 开场与自由生活的交接

| 对应设计条款 | 当前实施状态 | 实测入口 |
|---|---|---|
| SEA-BOOT-R12 | Main 从真实泊位 `Arrival` 放置角色、注入读档分流及演出端口。启动读档等待标题，手动恢复未完成首程直接接演。实窗完成登记、推门、步行、登船、下潜、上浮、靠岸和步行回家。 | `onboarding`、`first-days`、`visual-formal-surface-handoff` |

[隔离报告、实拍、失败修复与未测范围](../../development/2026-12-13_homecoming.md)。仅承接本轮条款，不升级整个功能的验收状态。

## 2026-12-14 · 船票背面的画

承接 SEA-BOOT-R12。`Main` 仅装配房间、屋外落脚、鸟群和人物会话端口。提交首程前不写室内中间态；普通进出、按键释放及日常计时经 `onboarding` 58/0、`visual-formal-surface-handoff` 64/0。见[实测记录](../../development/2026-12-14_morning.md)。

## 2026-12-14 · 读信、出门与生活输入交接

承接 SEA-BOOT-R12。`Main` 注入开场占用查询并注册推门动作。未完成的 `story` 从雨夜重播，不重复创角；读信、室内步行与屋外取景仍由演出占用。结束或跳过后交还模拟、镜头和界面，保留方向与 E 释放门禁。`visual-formal-surface-handoff` 67/0 从正式标题实走三页补字、推门、对白、登船、划船、下潜和回港；`first-days` 185/0 覆盖中断与重播。见[实测记录](../../development/2026-12-14_papercut.md)。

## 2026-12-14 · 问好之后

承接 SEA-BOOT-R01/R04。Main 移除职业正反查表与报价代码，按原有生命周期注入 `NpcCareers`、柜台建议、手账种子来源和咖啡回访。职业、店铺和档案交接不叠开旧模态。`npc-integration` 966/0、`first-days` 185/0、`b2-session` 53/0。

[本轮实现、实际报告与未测范围](../../development/2026-12-14_neighbors.md)
