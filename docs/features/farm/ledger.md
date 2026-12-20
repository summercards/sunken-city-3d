# SEA-FARM · 种植与日常照料 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-farm) · [功能文档](spec.md)

## 登记头

以下为本功能状态的唯一编辑源；主文档状态摘要与机器索引由工具读取本页汇总。`partial` 不代表失败，`planned` 不代表已有实现。

```json
{
  "feature_id": "SEA-FARM",
  "status": "partial",
  "owner": "Farm / FarmField 场景适配",
  "code_paths": [
    "godot/src/farming",
    "godot/assets/data/crops.json",
    "godot/scenes/props/farm_plot.tscn",
    "godot/scenes/props/farm_cell.tscn"
  ],
  "verification": [
    "first-days",
    "shore-stride",
    "keyboard-farm-loop",
    "visual-keyboard-farm-loop",
    "keyboard-travel",
    "keyboard-panels",
    "visual-corner-notebook",
    "farming",
    "management",
    "modules",
    "framework-integration",
    "minimum-loop",
    "visual-plot-shipping",
    "initial-planters",
    "visual-initial-planters",
    "harvest-receive",
    "visual-harvest-receive",
    "farm-day-change"
  ]
}
```

## 设计承接与实施条目

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-FARM-R01 | 本轮实现；正式最小范围与独立专项验证 | [本轮交付](../../development/2026-10-27_minimum_loop_and_title.md) |
| SEA-FARM-R02 | 本轮实现；正式最小范围与独立专项验证 | [本轮交付](../../development/2026-10-27_minimum_loop_and_title.md) |
| SEA-FARM-R03 | 容量、余额及多茬逻辑；farming/management通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-FARM-R04 | farm v2与旧秒制迁移；farming/selftest通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-FARM-R05 | 无Autoload modules通过；场景显式注入Farm | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-FARM-R06 | 本轮实现；正式最小范围与独立专项验证 | [本轮交付](../../development/2026-10-27_minimum_loop_and_title.md) |
| SEA-FARM-R07 | 已实现并专项核验 | [边界补强记录](../../development/2026-10-27_framework_boundary_hardening.md) |
| SEA-FARM-R08 | 已改用世界气泡，选择后接近并消费一次；实际鼠标三日种植/收获/出货通过 | [本轮证据](../../development/2026-10-28_pocket_action_bubbles.md) |
| SEA-FARM-R09 | 已实现，场景点击与存读专项验证 | [本轮证据](../../development/2026-10-27_plot_shipping_loop.md) |
| SEA-FARM-R11 | 已实现；双尺寸动态地格、带作物搬移/读档和空格注销验证通过 | [本轮交付](../../development/2026-10-29_open_ocean_building.md) |
| SEA-FARM-R12 | 已实现；六格真实输入247项、真实渲染250项及玩家档副本40项通过；新局显式登记、旧档保留作物和重复登记不重置通过 | [本轮交付](../../development/2026-10-29_initial_six_planters.md) |
| SEA-FARM-R13 | 已实现；三品种原产量只结算一次，正式鼠标收获只启动一次动画，满包不改作物且不庆祝；取消/恢复不重发奖励 | `harvest-receive`、`visual-harvest-receive`及farming回归；[本轮交付](../../development/2026-10-30_harvest_receive_animation.md) |

## 资源与调用入口

- [godot/src/farming](../../../godot/src/farming)
- [godot/assets/data/crops.json](../../../godot/assets/data/crops.json)
- [godot/scenes/props/farm_plot.tscn](../../../godot/scenes/props/farm_plot.tscn)
- [godot/scenes/props/farm_cell.tscn](../../../godot/scenes/props/farm_cell.tscn)

资产记录见 [资产总入口](../../../assets/registry/README.md)。共用资产按 AssetID 引用；未取得生产 AssetID 的旧运行资源通过路径定位并标注补登，不自动认定正式资产验收完成。

## 当前接口清单

configure；plant / water / harvest / advance_day / access_reason；register_plot / clear_plot_specs；plots_changed；farm v2 to_dict/from_dict。

[模块接口约定](../../architecture/module_contracts.md) 给出跨功能依赖、状态机和持久化契约；兼容字段仅供已有调试工具，不作为新增业务写入口。

## 验证记录

当前入口：`python3 scripts/run_verification.py farming management modules framework-integration`。

2026-10-23 历史实测结果见 [工程拆分记录](../../development/2026-10-23_feature_split.md)，该记录标明每项测试、退出码、日志与未执行项。历史验证不自动升级为本次通过。与本功能目标相关但未被现有测试覆盖的条款仍保持待核验。

- 2026-10-23 验证：主文档、条款承接、路径与资产结构检查通过。 核心专项 farming、management、modules 本轮均退出 0；测试覆盖范围以[验证摘要](../../development/2026-10-23_verification_summary.json)为准。

## 遗留与下一步

Farm 的规则端口保留；FarmField/FarmPlot 显式注入 Farm，不再访问全局 Economy。开垦、工具升级、品质和季节仍为规划。

## 变更记录

2026-10-29 SEA-FARM-R11关联验证：穿越前后作物/水分/生长快照一致，成熟不自动收获；正常操作仍走原Farm命令，Farm代码未改。[通行实测](../../development/2026-10-29_walk_on_planters.md)。

- 2026-10-28：完成可建木板上放置种植箱的静态研究；确认可复用单格预制体及Farm规则，待补增量登记、交互接线与先登记后恢复作物的存档链路。[研究方案](../../development/2026-10-28_buildable_deck_planters_research.md)。现有种植状态与实现不变，未执行运行验收。

- 2026-10-23：从主文档和现有工程建立本功能独立文档、账本与代码入口；目标设计完整保留，未修改玩法数值。

## 2026-10-27 模块框架落地

Farm 的规则端口保留；FarmField/FarmPlot 显式注入 Farm，不再访问全局 Economy。开垦、工具升级、品质和季节仍为规划。

新增条款 SEA-FARM-R06 已接入独立文件和公开接口。本次结果见 [框架交付记录](../../development/2026-10-27_modular_framework.md)；此前审计是历史观测，已修复项以本次实测为准，未覆盖目标保持原状态。

## 2026-10-27 查询与恢复边界补强

state/spec/crop_def/plot_specs/crop_definitions 深副本；debug_set_growth 仅截图调试使用；modules31项覆盖。

[本轮实测记录](../../development/2026-10-27_framework_boundary_hardening.md)。

## 2026-10-27 当前最小循环与开始画面

本节及本轮修改条款优先于下方保留的历史范围。默认发布配置只开放家园生活循环；旧全功能验证须显式 `--full-world`，不能代替最小版本验收。接口、迁移及实测见[交付记录](../../development/2026-10-27_minimum_loop_and_title.md)。

2026-10-27 场景点击循环：07:00收货、瓶盖、木土种植格及码头出货箱；[本轮记录](../../development/2026-10-27_plot_shipping_loop.md)。

2026-10-28：R08输入与视图更新；`visual-plot-shipping`覆盖按气泡播种/浇水/收获、已浇水拒绝、仅显示持有种子、07:00出货及存读。

## 2026-10-28 种植一律走种子二级

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-FARM-R22 | 已实现；单一种子也弹二级并标数量 | `dock-seed` 5 项断言；`visual-plot-menu` 真实点击两张截图 |
| SEA-FARM-R10 | 已实现；簇按包围盒夹取 | `visual-plot-menu` 锚点居中与靠边两种情况 |

[本轮记录](../../development/2026-10-28_dock_seed_weather_asset_fix.md)。


## 2026-10-28 HUD与笔记表现接线

种植入口归入海岛笔记的种植分类。UI读取crop_definitions、grow_days、yield_of、plot_specs、state、status_text与access_reason展示真实资料和地格状态；前往地格仍经plot_focus_requested，播种/浇水/收获继续在世界气泡中明确选择。规则和状态所有权保持Farm。

对应SEA-UI-R35–R38；[本轮交付](../../development/2026-10-28_corner_hud_notebook.md)。本功能整体状态与玩法边界保留。

## 2026-10-29 家园建造接入

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-FARM-R23 | 已实现；相关专项通过，详细范围以交付记录为准 | [本轮交付](../../development/2026-10-28_building_delivery.md) |

## 2026-11-01 作物按「天」结算

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-FARM-R14 | 已实现；`advance_to_day(calendar_day)` 为唯一换天入口并带 `grow_day` 水位线，醒来即生长、07:00 不重复、缺水停长、读档与旧档均不重长（23 项 0 失败） | [本轮交付](../../development/2026-11-01_farm_day_change.md) |

修订说明：本条取代 R02/R11 中「07:00 生长」的时机表述 —— 生长改为在睡觉醒来那一刻发生，07:00 只保留出货结算。R02 的「只推进一次已浇水作物」「缺水只停长」两件事不变，只是时刻提前。

## 2026-11-06 默认种植区全键盘闭环

登记头 `status: partial` 保持；默认键盘种植专项及四项旧契约适配回归已通过；主线程keyboard-final-contracts最终合批待附，不影响已接受结果。证据根为 `D:/projects/sea-work/verification/`。

| 对应设计条款 | 当前实施状态 | 实测证据 |
|---|---|---|
| SEA-FARM-R15 | 近距循环、选中目标E优先、成熟也先开菜单、二级返回与防连发专项通过 | `20261106-200446-keyboard-release-regression-eae88a/report.json`：keyboard-farm-loop606/0、travel374/0，均exit0、passed=true |
| SEA-FARM-R16 | 原命令播种/照料/三次床铺换天/收获/再播种、拒绝与成功一次表现专项通过 | 同一headless报告farm606/0；`20261106-194828-keyboard-visual-travel-final-09cca9/report.json`：visual-keyboard-farm-loop617/0、exit0、真实1280×800；9张唯一截图，本轮画面目视审阅4张确认无底部条/键位教程 |

同批回归 initial-planters247/0、walk-on-planters53/0、farm-day-change23/0通过。minimum-loop141/10（scene harvest及库存/仓储/出货连锁断言）、harvest-receive80/1（旧E直接收获预期）、dock-seed21/1（旧二级标题预期）、interaction-reach35/1（旧角标预期）均exit1，作为本轮过程失败保留，不标范围外。新菜单/无角标契约适配后，`20261106-201957-keyboard-contract-regression-888baa/report.json`：minimum-loop147/0、harvest-receive92/0、dock-seed22/0、interaction-reach35/0，四项均exit0、passed=true、completion_marker=true、unexpected_errors空；已收口，不再pending。主线程keyboard-final-contracts包含面板及旧pocket回归的最终批次待附。

旅行旧轮374/0但负Rect导致runner FAIL的过程保留；`.abs()`修复后194828与200446两份report均travel374/0、exit0、passed=true。夹具边界、截图清单与完整路径见[总交付](../../development/2026-11-06_keyboard_complete.md)。建造40/0与visual43/0仅引用[building设计](../building/spec.md)/[账本](../building/ledger.md)，未改其文档；不外推全部作物/DIY布局/full-world与设备验收。

## 2026-11-07 种植区瞬发

| 对应设计条款 | 当前实施状态 | 最终实测证据 / 边界 |
|---|---|---|
| SEA-FARM-R17 | 已实现并通过：`farm_plot.gd` 的 `hold_time = 0`（原读条），六个入口全部瞬发；作物表 6 种，笔记按 6 条一页自动分页 | `D:/projects/sea-work/verification/20261108-030208-sweep2-006789/report.json` keyboard-farm-loop、keyboard-panels、initial-planters、farm-day-change、harvest-receive 全 PASS/exit0；`D:/projects/sea-work/verification/20261108-032620-visual-mark2-b3156f/report.json` visual-keyboard-farm-loop PASS。测试侧两处旧契约断言已按事实修正：`keyboard-farm-loop` 由「开菜单前必须有 hold 进度」改为「触发式不读条、按一下就开菜单」；`keyboard-panels` 由「恰好两页」改为「按条目数算页数」。[总交付](../../development/2026-11-07_trigger_interaction.md)。功能仍 `partial`。 |

## 2026-11-10 种植集合归档与 Farm 所有权边界（引用 SEA-ASSET-R63）

本节只引用原有 `SEA-FARM-R11`、`SEA-FARM-R13`、`SEA-FARM-R17`，不新增 Farm 条款，也不把 Blender 集合当成玩法、存档或代码实现。

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-ASSET-R63；SEA-FARM-R11/R13/R17 | 种植库包含24个四阶段组件、2设施、6手持、2装配，共34 Collection；其职责仍是可追溯的美术源归档。真实场景名为 `01_组件总览_只摆实例` 与 `02_组件母版_按AssetID追加`；最终源验证9047 checks/0 failures、`passed=true`，登记只给原AssetID增加 `library_refs`。Farm 规则、地格状态、播种/浇水/换天/收获、存档与手持动作的所有权仍由既有 Godot/Farm 与 Crop 条款持有；本轮代码变化仅为生产提取脚本与 runner 入口，JSON变化仅为三域既有记录增加 `library_refs`，未改玩法、运行资源、GDD或 `current_source_index`。`farm_plot` 实际 hash 与登记 hash 的既有差异按 `preserved_drift` 保留，不改原 `stage` / `source` / `hash`。 | [最终归档记录](../../development/2026-11-10_botanical_collection_libraries.md)；[最终源验证](../../../../sea-work/botanical_libraries/v001/source_verification.json)；[登记结果](../../../../sea-work/botanical_libraries/v001/registration.json)；[最终提取报告](../../../../sea-work/verification/20261110-095851-botanical-final-8de438/report.json)实际292/0、exit0。8个Cycles PNG已生成，两个overview与植被top已审阅但不冒称8图全细节目视通过；用户美术终审、性能、运行接入仍未签。全库sync/check日志因既有 manifest `asset_ledger` KeyError exit1且无同步写入。 |

## 2026-11-14 B2 种植收支事务承接

承接SEA-FARM-R03/R05/R07/R13/R14/R16（S15/S16）：plant/water/harvest/buy_seed持owner busy覆盖支付/体力/地格状态与业务事件，Economy聚合后进入Registry门禁；正式FarmingPorts.exchange接Inventory.exchange，买种/收获/换种整笔收支，失败保留原作物/余额，不以退款拼原子性。遗留无exchange的give适配分支仍在，不称已移除；transaction_begin/end只有声明、不计正式接线。作物产量、日次与grow_day规则不变。

b2-transactions103/0、farming35/0、farm-day-change23/0与modules101/0已PASS/exit0。legacy management --full-world36/1的“修复后开放第二种植床”仍失败：正式无farm_plot_a specs、zone3已退出main，旧完整范围夹具不可签，不为凑绿恢复旧内容。登记头partial保持；[B2主记录/报告/未决](../../development/2026-11-13_engine_deep_audit.md#b2-业务事务与空间修复最终回填2026-11-14)。

### B2 最终状态（2026-11-14）· [主记录](../../development/2026-11-13_engine_deep_audit.md#b2-最后复测与签署范围2026-11-14)
- 005436 transactions103/0 PASS/exit0；012647 management按当前安装内容区分zone3退役后37/0、exit0，不恢复生产内容，历史36/1保留。
- 010438 visual-garden-bubble产4张PNG、exit0，仅目检garden-bubble-single：对白可读但下半身被作物遮挡，不能签脚底接触/全站姿美术；全库契约仍失败，登记头partial不变。

## 2026-11-23 制造区旧种植格作物承接

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-FARM-R18 | 用户存档副本中的两株生菜状态通过核对。专项验证旧作物能随存档恢复，完工空种植格承接其中一株并清理原记录。 [交付及验证](../../development/2026-11-23_workshop_dock.md)。 |

## 2026-11-23 起始种植区与四轮胎护舷

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-FARM-R19 | 用原档副本恢复两株旧生菜并核对生长和浇水，太阳房菜箱原作物同步通过核对。 [交付和验证](../../development/2026-11-23_workshop_dock.md#起始种植区与四轮胎护舷)。 |

## 2026-12-13 · 生菜与实际种植位置

| 对应设计条款 | 当前实施状态 | 实测入口 |
|---|---|---|
| SEA-FARM-R20 | 按木屋 `home_plot`、工坊六份 `dynamic/` 实例验证。播种和浇水的成功反馈唯一来自 `FarmPlot.acted`，成功事件副本带实际土面。`Farm.growth_applied` 只在实际日生长时发出；重复调用不重发。三次浇水、实际睡眠、满包拒绝、收获再播与相邻格不误操作通过。 | `farming`、`farm-day-change`、`keyboard-farm-loop`、`visual-keyboard-farm-loop`、`first-days` |

[隔离报告、实拍、失败修复与未测范围](../../development/2026-12-13_homecoming.md)。仅承接本轮条款，不升级整个功能的验收状态。

## 2026-12-14 · 问好之后

承接 SEA-FARM-R20 的只读投影。豆豆的种植记录与小花荐花查实际品种、首熟、地块与产量。手账保留再生间隔，标明种子来源，雨天不虚报已浇。未改生产生长或收成。`flower-crops` 1233/0、`first-days` 185/0、`npc-integration` 966/0。

[本轮实现、实际报告与未测范围](../../development/2026-12-14_neighbors.md)


## 2026-12-16 · 潮汐通信与第一畦菜

| 对应设计条款 | 本版实施 | 验证入口 |
|---|---|---|
| SEA-FARM-R21 | Farm 经注入端口扣物，沿用 remaining、total、harvests；FarmPlot 分发 enrich，读档不再施第二次。 | `tide-post`, `farming`, `crops`, `keyboard-farm-loop` |

[实录、退出码、失败复测及未测范围](../../development/2026-12-16_tide_post.md#checks)。仅承接上述增量。

```ledger-update
{
  "feature_id": "SEA-FARM",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "tide-post",
    "farming",
    "crops",
    "keyboard-farm-loop"
  ]
}
```

## 2026-12-19 · 家园牧场

| 条款 | 实施与依据 |
|---|---|
| SEA-FARM-R24 | initial-planters、walk-on-planters、building-integration、farm-day-change、ranch-life。[本次范围与实测](../../development/2026-12-19_ranch_life.md) |

重号对照。旧 R09 中的单种子选择移至 R22，旧 R11 中的完成建造后登记种植区移至 R23。旧交付引用按章节主题查阅，原 R09 的生长与 R11 的动态地格管理编号保留。

## 2026-12-20 · 先给菜搭个家

[跨系统设计](../../systems/garden_to_home.md) · [实施与验收](../../development/2026-12-20_garden_home.md)

| 条款 | 当前实现与核对入口 |
|---|---|
| SEA-FARM-R25 | FarmModel.available_crops 与 crop_access_reason 接入旅程。farming、journey、tide-post。 |
| SEA-FARM-R26 | farming、farm-day-change、journey、home-projects 覆盖读取、变更与完工。 |
