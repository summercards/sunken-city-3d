# SEA-MOVE · 角色移动与上下船 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-move) · [功能文档](spec.md)

## 登记头

以下为本功能状态的唯一编辑源；主文档状态摘要与机器索引由工具读取本页汇总。`partial` 不代表失败，`planned` 不代表已有实现。

```json
{
  "feature_id": "SEA-MOVE",
  "status": "partial",
  "owner": "ActorController / Character 表现",
  "code_paths": [
    "godot/src/player",
    "godot/src/navigation/walk_area.gd",
    "godot/src/navigation/ground_path.gd",
    "godot/src/navigation/landing_point.gd"
  ],
  "verification": [
    "shore-stride",
    "visual-shore-stride",
    "keyboard-farm-loop",
    "visual-keyboard-farm-loop",
    "shift-jog",
    "visual-shift-jog",
    "facing-interaction",
    "visual-facing-interaction",
    "gift-kiosk",
    "interaction-reach",
    "control-feel",
    "keyboard-control",
    "rowing-fit",
    "visual-rowing-fit",
    "visual-rowing-game",
    "walk-on-planters",
    "visual-walk-on-planters",
    "character-motor",
    "ground-space",
    "actor-presentation",
    "harvest-receive",
    "visual-harvest-receive",
    "walk-facing",
    "visual-walk-facing",
    "walk-deck-fit",
    "visual-walk-deck",
    "click",
    "framework-modules",
    "framework-integration",
    "sleep-cycle",
    "building-kit",
    "character-space-save",
    "visual-formal-surface-handoff",
    "formal-facility-berths",
    "coffehouse-gameplay",
    "visual-coffehouse"
  ]
}
```

## 设计承接与实施条目

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-MOVE-R01 | 合法地面求路及步进复核；非全地图穷举；可行走矩形与实测甲板的贴合、点地面落点的身影内收，由 walk-deck-fit + visual-walk-deck 两条门禁守着 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md)；[栈桥越界与身影内收修复](../../development/2026-10-29_walk_deck_rect_fix.md) |
| SEA-MOVE-R02 | 独立上下船动作与状态转换；surface/selftest通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-MOVE-R03 | 自动接近、模态阻断、完成一次、取消回调；framework-integration通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-MOVE-R04 | 已实现并专项核验 | [框架交付记录](../../development/2026-10-27_modular_framework.md)；[模块接口约定](../../architecture/module_contracts.md) |
| SEA-MOVE-R09 | 已实现；八方向 × 30/60/120 FPS，专项102项、真实渲染106项通过；旧公式对照复现26项朝向失败 | [朝向修复与实测](../../development/2026-10-29_walk_facing.md) |
| SEA-MOVE-R11 | 正式角色已接胶囊扫掠及唯一物理帧驱动，岸/船/潜水碰撞启停；保留原速度和转向 | [本轮交付及实测](../../development/2026-10-29_character_physics_framework.md) |
| SEA-MOVE-R12 | 正式区块接GroundSpace，现有布局派生地板/边界/导航；三维表面及上下坡控制器专项通过 | [本轮交付及实测](../../development/2026-10-29_character_physics_framework.md) |
| SEA-MOVE-R13 | 独立动作生命周期、token及注册/播放/取消接口；播种/浇水1.1秒，收获按R14更新 | [框架实测](../../development/2026-10-29_character_physics_framework.md)；[当前收获实测](../../development/2026-10-30_harvest_receive_animation.md) |
| SEA-MOVE-R14 | 已按R28将双手支撑改为固定臂长的胸前示意；保留三种实物、帽上停留、包盖/收物、真实鼠标只触发一次及7类中断；30/60/120FPS及长帧清理通过 | `harvest-receive`、`visual-harvest-receive`；[当前修正与实测](../../development/2026-11-08_harvest_gesture.md)；[最初交付历史](../../development/2026-10-30_harvest_receive_animation.md) |

## 资源与调用入口

- [godot/src/player](../../../godot/src/player)
- [godot/src/navigation/walk_area.gd](../../../godot/src/navigation/walk_area.gd)
- [godot/src/navigation/ground_path.gd](../../../godot/src/navigation/ground_path.gd)
- [godot/src/navigation/landing_point.gd](../../../godot/src/navigation/landing_point.gd)

资产记录见 [资产总入口](../../../assets/registry/README.md)。共用资产按 AssetID 引用；未取得生产 AssetID 的旧运行资源通过路径定位并标注补登，不自动认定正式资产验收完成。

## 当前接口清单

2026-10-30表现：`play_receive_item(crop_id)`、`play_farm_action(event,payload={})`、`play_action(id,context={})`。业务成功事件负责发起，动画不持有背包或Farm；原动作token、取消和查询接口保留。

`set_move_intent()` 接收岸上移动输入，`transfer_berth()` 执行上下船，`restore_pose()` 恢复角色姿势。`state_changed` 和 `mode_changed` 发布状态变化。

[模块接口约定](../../architecture/module_contracts.md) 给出跨功能依赖、状态机和持久化契约；兼容字段仅供已有调试工具，不作为新增业务写入口。

## 验证记录

正式船岸往返与划桨表现的验证入口为 `python3 scripts/run_verification.py formal-facility-berths visual-formal-surface-handoff visual-rowing-fit`。

2026-10-23 历史实测结果见 [工程拆分记录](../../development/2026-10-23_feature_split.md)，该记录标明每项测试、退出码、日志与未执行项。历史验证不自动升级为本次通过。与本功能目标相关但未被现有测试覆盖的条款仍保持待核验。

- 2026-10-23 验证：主文档、条款承接、路径与资产结构检查通过。 核心专项 surface、click 本轮均退出 0；测试覆盖范围以[验证摘要](../../development/2026-10-23_verification_summary.json)为准。

## 遗留与下一步

角色控制已由 Main 拆到 ActorController；9 个状态、4 个控制动作和7个表现动作分别独立文件。已有行为完成回归；移动端手感、跳跃/战斗等未设计玩法不计完成。

## 变更记录

SEA-MOVE-R02/R03初始六格修复：带操作点的自动接近从船上使用所属泊位站立点预筛陆路，最终仍由start_walk检查靠泊与同面；固定六格真实鼠标播种/浇水/收获通过，原边缘格靠泊上岸场景通过。[实测](../../development/2026-10-29_initial_six_planters.md)。

SEA-MOVE-R08同日种植区修订：固定六格及DIY双尺寸可踩踏，导航/物理/恢复同源，平台外缘保护保留。[通行实测](../../development/2026-10-29_walk_on_planters.md)。

- 2026-10-23：从主文档和现有工程建立本功能独立文档、账本与代码入口；目标设计完整保留，未修改玩法数值。
- 2026-10-29：码头栈桥左右两侧可走进水里（可行走矩形 x 0…6.5 / z 11.5…18 越过实测甲板 x 0.6…5.8 / z 12.9…17.9）。拆成「主甲板南沿 + 栈桥本体」两块矩形，甲板覆盖率 0.903 → 0.943。新增 `walk-deck-fit`（数据断言）与 `visual-walk-deck`（五区块甲板覆盖率基线）两条门禁。
- 2026-10-29（同日复查）：只收窄矩形后人物中心在甲板内、帽檐仍压在水面上。`clamp_point()` 改为两步——先夹进矩形并集、再按 `body_radius = 0.38`（渔夫帽檐实测半径）内收，保证整个身影落在甲板上；内收只用于点地面走路（`zone_scene.pick_walk()`），`path_between()` 不动，以免挪动交互目标落点。`walk-deck-fit` 补四条"站位身影净空 ≥ 半径"断言。[记录](../../development/2026-10-29_walk_deck_rect_fix.md)

## 太阳能木屋接入影响验证（2026-10-25）

SEA-MOVE-R01/R02：新栈桥、前平台可走区域与 main 登岸点同步，六格菜箱可达；surface 338 检查与 click 30 检查通过。 验证入口：`python3 scripts/run_verification.py surface click management selftest visual-solar-cabin`；[证据](../../development/2026-10-25_solar_cabin_integration.md)。

## 太阳能木屋 v004（2026-10-25）

SEA-MOVE：同步放大后的桥与平台可走矩形、main 登岸点、种植点和交互点；surface、click、management、selftest 本轮全通过。 [当前证据](../../development/2026-10-25_solar_cabin_v004.md)。

## 太阳能木屋 v005（2026-10-25）

SEA-MOVE：桥长增加1.587米，更新主桥可走矩形和登岸点；顶面Y=2.15不变，30航路503检查及537自检通过。 [当前证据](../../development/2026-10-25_solar_cabin_v005.md)。

## 2026-10-26 功能与健康审计

SEA-MOVE-R01/R02/R03：正式surface 30航路503检查及click 30检查通过；Main仍持有行走状态。selftest订单板可行走区域等失败、真实第二地格点击失败仍待按当前场景核对；不宣称全部移动交互验收完成。

[本轮审计与证据](../../development/2026-10-26_feature_architecture_save_3c_audit.md)。本轮只审计和登记，未修改玩法实现。

## 2026-10-27 模块框架落地

角色控制已由 Main 拆到 ActorController；9 个状态、4 个控制动作和7个表现动作分别独立文件。已有行为完成回归；移动端手感、跳跃/战斗等未设计玩法不计完成。

新增条款 SEA-MOVE-R04 已接入独立文件和公开接口。本次结果见 [框架交付记录](../../development/2026-10-27_modular_framework.md)；此前审计是历史观测，已修复项以本次实测为准，未覆盖目标保持原状态。

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-MOVE-R05 | 已实现，自动/主动睡觉验证 | [本轮实测](../../development/2026-10-28_sleep_cycle_delivery.md) |

## 2026-10-28 登陆标记的双向往返

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-MOVE-R06 | 已实现；三种情况均在状态表内完成，无新增状态 | `dock-seed` 5 项断言（上岸/上船/自动上岸/父节点/落点） |
| SEA-MOVE-R07 | 已实现；6 处清零点覆盖取消、改道、拾取、挡停、读档 | `dock-seed` 2 项断言（意图只消费一次、取消后不擅自下船） |

[本轮记录](../../development/2026-10-28_dock_seed_weather_asset_fix.md)。

## 2026-10-29 家园建造接入

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-MOVE-R08 | 已实现；角色宽度、桥板拆回保护、操作点与旧边缘迁移专项通过 | [本轮交付](../../development/2026-10-29_open_ocean_building.md) |

## 2026-10-29 角色正向行走

SEA-MOVE-R09：将偏航计算从局部 +X 对齐改为模型局部 +Z 对齐，保留平滑转向与步速。`walk-facing`（102项）、`visual-walk-facing`（106项）、`board-click`（12项）、`framework-integration`（44项）均退出0。真实渲染近景已目视核对。

`surface`（456项/1失败）、`click`（32项/3失败）退出1；工程外恢复旧朝向公式后的对照运行产生完全相同的4项失败，涉及种植场景路径与拾取/建造流程，未计为本次通过。初次主场景验证遇到HUD类型推断错误，已补bool声明，后续无该编译错误。详细日志、预期对照失败及未执行项见[交付记录](../../development/2026-10-29_walk_facing.md)。

## 2026-10-29 自建平台上下船

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-MOVE-R10 | 已实现；离岸基础施工、动态泊位靠岸/回船与存读档实测通过 | [本轮交付](../../development/2026-10-29_open_ocean_building.md) |

## 2026-10-30 自建楼梯与二层通行

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-MOVE-R15 | 已实现；实际胶囊走楼梯到2.8米二层、根快照恢复仍在二层、角色所在楼梯/楼板拆除保护通过；GroundSpace及character-space-save回归通过，真实画面同向 | [本轮记录](../../development/2026-10-30_modular_building_kit.md)及[机器证据](../../development/2026-10-30_modular_building_verification.json) |

## 2026-11-02 新旅程与角色档案

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-MOVE-R16 | 已接入，专项与回归以本轮记录为准 | `avatar / character-motor / actor-presentation / harvest-receive`；[交付](../../development/2026-11-02_avatar_and_arrival.md) |

## 2026-11-02 连续四肢骨骼适配

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-MOVE-R17 | 已接真实骨骼及连续蒙皮；步行/划船/播种/浇水/获物/游泳与取消/恢复当前专项分别验收 | [本轮交付与实测](../../development/2026-11-02_avatar_limb_skinning.md) |

## 2026-11-04 · 座位与双桨适配

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-MOVE-R18 | 已实现；中排座板坐姿、屈膝避板、双手消费真实握点、按体型真实臂长与船体摇摆同步；停船、取消、上下船和恢复共用同一座点 | `rowing-fit`、`visual-rowing-fit`、`visual-rowing-game`及相关回归；[当前实测与原生画面](../../development/2026-11-04_rowing_seat_and_grips.md)。触摸/手柄与全部外观组合未执行，整体功能状态不因本次局部修复上调。 |

最终实测：6入口19028项、0失败，exit均0；正式场景22项与两套海面57项为真实渲染。全局文档门禁仍因范围外既有登记问题exit1，未强行同步索引；详见本轮交付记录。

## 2026-11-04 · 用户反馈后修正手臂扭转

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-MOVE-R19 | 已修正；桨架前移19cm，握点完整周期位于肩前；上下臂共用连续肘轴，消除轴向扭转和翻面。上臂允许自然的小幅后摆，限制35°，不靠拉长手臂握桨。此前R18验收只覆盖到点和坐姿，未覆盖扭转，不能作为本条通过证据。 | `visual-rowing-fit`、`actor-presentation`、`avatar-skinning`、`visual-rowing-game`及当前接水回归；[本轮记录与真实手臂近景](../../development/2026-11-04_rowing_arm_direction.md)。体型9组、30/60/120FPS、完整24相位及左右转向；设备/全部外观组合未验。 |

## 2026-11-05 键盘自由行走

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-MOVE-R20 | 已实现；新增 `strolling` 状态与 `free_walk_action`，方向键/WASD 按镜头朝向连续行走，共用同一物理胶囊、速度与 +Z 朝向；面板/过场期间不读键，船上与潜水一律清零；贴边能沿边滑动，不会因 0.30 米净空阈值在窄栈桥上卡死 | `keyboard-control` 29 项；`click`、`walk-facing`、`walk-deck-fit`、`character-space-save`、`framework-integration`、`walk-on-planters` 复跑通过；[本轮交付](../../development/2026-11-05_keyboard_control.md)。手柄、触屏与室内房间键位行走未实测。 |
| SEA-MOVE-R21 | 已实现；最后一个航点剩余 ≤ 0.10 米被胶囊挡停时视为到达，修掉「上船走到站立点差 6 厘米被判被挡住」的既有缺陷 | 同 `keyboard-control`（按 E 上船一项依赖该路径）；[本轮记录](../../development/2026-11-05_keyboard_control.md)。 |

## 2026-11-05 · 尺度联动

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-MOVE-R22 | 已实现；表现层随 `SCALE` 放大，玩法契约（胶囊 0.22/1.30、2.3 m/s、状态机、+Z 朝向）一字未改；坐姿骨盆间隙 0.05×SCALE、获物路径与挎包/背带/腕部偏移同乘 | `rowing-fit` 76631 项 0 失败（臀部-座板最大间隙 9.84 mm、腿部穿板 0 顶点）、`avatar-customization` exit0、`character-motor`/`surface`/`walk-facing`/`walk-deck-fit` exit0。[本轮交付](../../development/2026-11-05_character_scale_150.md) |


## 2026-11-05 行走手感

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-MOVE-R23 | 已实现；`free_walk_action` 用时间常数积分加减速（0.085 / 0.055 s），反向走弧线，撞墙吃掉动量；`Character.walk_phase()` 由地速驱动步频，满速仍 6.4 rad/s；`set_move_intent` 归零后不立刻换状态，交给 strolling 收速 | `control-feel` 31 项（含 30/60/120 FPS 位移一致、滑行 0.105 m、步频 6.17/3.20）、`keyboard-control`、`walk-facing`、`actor-presentation`、`character-space-save` 复跑通过；[本轮交付](../../development/2026-11-05_control_feel.md)。点击走路未加缓入（避免动到既有到站判据），手柄/触屏无模拟量。 |

## 2026-11-06 泊位里的方向键 = 下船

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-MOVE-R24 | 已实现；`_key_intent_is_toward_shore()` 用「朝向登陆点 ±76°」或「1.4 米探针撞岸」判意图，命中即 `_step_ashore()` 并进 0.35 s 冷却；朝水面按方向键仍是划船 | `interaction-reach`（朝岸=下船、沿岸不算、朝水面照旧划走）、`keyboard-control`、`control-feel` 复跑通过 |

2026-11-06 既有SEA-MOVE-R12/R15实施补记：`godot/src/navigation/ground_space.gd`已修复建筑坡脚sharedpoint及胶囊接触法线，修复4.7cm stuck；签署补充报告确认`ground-space`37/0，不放宽WalkAction。正式报告为`D:/projects/sea-work/verification/20261106-211435-building-5m-final-816d34/report.json`及对应日志。不新增需求ID，GroundSpace派生碰撞/导航所有权不变，building只登记适配依赖、不拥有导航或第二份布局。[建筑开发记录](../../development/2026-11-06_building_5m_and_ui.md)。


## 2026-11-07 移动浮台承载角色

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-MOVE-R25 | ActorController唯一承载、CharacterMotor显式移动支撑；路径/目标同步，离船清理，跨浮动相位读档重新贴合当前甲板；静态区域仍走原胶囊/导航 | [本轮记录](../../development/2026-11-07_gift_kiosk.md)。30/60/120FPS起伏峰峰0.269085m，站立误差0、真实行走最大2.143mm、导航重烘焙0；当前专项7129/0及53项真实渲染通过。ground-space/character-motor/character-space-save/keyboard-control/board-click回归均exit0。 |

## 2026-11-07 轻快小步跑与岸边转脸

| 对应设计条款 | 当前实施状态 | 最终实测证据 / 边界 |
|---|---|---|
| SEA-MOVE-R26 | 已实现并通过最终合批；Shift目标2.576m/s、实际地速比基于2.3、步频补乘1.15/1.12至稳态7.36rad/s、0.12s混合与短步屈肘抬膝微前倾；原生命周期清理，不新增体力或存档 | `D:/projects/sea-work/verification/20261107-165822-movement-feel-final-9b7646/report.json`：`shift-jog`56/0、`visual-shift-jog`57/0，exit0、passed=true、完成标记真、unexpected_errors空；地速2.575827、相位7.359999，30/60/120FPS位移0.853191/0.834001/0.823888m、差异<5%。155921编译失败留历史，已不再阻塞；主任务已ViewImage目检shift phases，确认抬膝、屈肘与微前倾。[总交付](../../development/2026-11-07_movement_feel_refinement.md)。 |
| SEA-MOVE-R27 | 已实现并通过补丁后的最终合批；挡停按intent转脸，根位置不移动、实际速度比0且相位不增长；正常运动仍保留原方向平滑 | 同一165822报告轻跑56/0、视觉57/0已包含新增3条边界转脸断言（位置不挪、侧向转脸、无假地速/空踩），不再待验；同批朝向102/0、视觉105/0及keyboard-control30/0、control-feel31/0、interaction-reach35/0、travel374/0、farm636/0全部通过；170723渲染最终批真shore163769/0、visualfarm647/0双PASS/exit0无unexpected_errors，172123最新smoke朝向102/0 PASS，转脸/近距图标不因NPC/dive最新装配失去启动入口。 |

最终合批11项与170723渲染双项均已通过，NPC世界端口初始化已修复，旧断言未放宽；R25及其他ID不改，功能仍`partial`。`D:/projects/sea-work/verification/20261107-171743-movement-compat-final-7104b0/report.json`六compat仅actor-presentation PASS；当时潜水并发重构、本地WorldEnvironment缺失，click32/3失败，board12/0、dock22/0、save10/0、water41/0虽断言0失败仍runner FAIL。新版Main已接DiveSession，不修整套潜水，最终172517-movement-current-compatible-8e5f98报告五项已PASS：board-click12/0、dock-seed22/0、character-space-save10/0、boat-water-contact41/0、shift-jog56/0，均exit0且unexpected_errors空；旧click潜水三项本轮不代签通过。主任务17:16已执行全局sync得20 issues，普通check21（43features/930assets/1255runtime），未全绿且未强刷哈希；placed positions四项PASS/0warnings及本轮git diff --check通过。完整门禁问题见总交付，回填不改GDD、生产、registry/hash或手摆TSCN。

## 2026-11-08 收成手臂修正

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-MOVE-R14/R17 | 获物时序、作物展示与收包保留，双手改自然示意，覆盖原先手掌必须追随实物的旧要求 | [本轮记录](../../development/2026-11-08_harvest_gesture.md)；成功一次性、满包拒绝、7类中断及存读均由当前harvest-receive实测 |
| SEA-MOVE-R28 | 已移除追物拉伸；五组体型×30/60/120FPS全程保持上下臂与实际蒙皮辅助骨的原始体型长度，肩根固定，胸前屈肘抬手、左右依次收回 | `harvest-receive`137/0、`actor-presentation`31/0、`avatar-skinning`80/0、最终真实渲染150/0、`avatar-customization`重跑3559/0、`character-space-save`10/0均exit0、完成标记真、无非预期错误；12图/96帧已目检。集成52/1的菜单断言在同快照恢复旧动作后同样复现，未计通过。全局sync/check为范围外27/30项，未强刷哈希；摆位与diff检查exit0。报告、首轮超时与未执行项见[本轮记录](../../development/2026-11-08_harvest_gesture.md)及机器摘要；整体仍partial |

## 2026-11-11 行走提速与步频翻倍

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-MOVE-R29 | 已实现；地速 2.3 → 2.8 m/s（键盘自由行走 `free_walk_action.SPEED` 与点击走路 `walk_action.SPEED` 同值；Shift 轻跑 2.8×1.12=3.136），玩家步行相位倍率 ×2.0（满速 12.8 rad/s、半速 6.4、轻跑 14.72）；倍率只写 `Character.walk_phase_scale`，NPC 保持 1.0。胶囊 0.22/1.30、+Z 朝向、加减速时间常数、地面判定、导航、上下船与存档未动 | `20261111-094932-move-speed-step-rate-r2`：`control-feel` 31/0（实测满速 12.800、半速 6.400 rad/s，滑行 0.129 m，30/60/120FPS 位移 0.927/0.907/0.896 m）、`shift-jog` 56/0（轻跑 3.135789 m/s、步频 14.720），同批 `character-motor` PASS exit0；`20261111-095049-move-speed-regression`：`click`/`keyboard-control`/`actor-presentation`/`character-space-save` 全 PASS、unexpected_errors 空，`walk-facing` 先因旧断言写死 1.15 m 失败（24 条同一断言），按 2.8×0.5 修正后复跑通过。已知代价：每米腿摆 2.78→4.57 rad/m，脚底轻微滑移；未做真实渲染目检与设备项。[本轮交付](../../development/2026-11-11_move_speed_and_step_rate.md) |
| SEA-MOVE-R30 | 已实现；同日「再加快50%」经两次收敛（50%→20%→10%）最终定为 **10%**，相位倍率 2.0 → 2.2：满速 14.08 rad/s（4.482 步/秒、每步 0.625 m、单帧 0.235 rad）、半速 7.04、轻跑 16.192。地速 2.8、时间常数、胶囊、朝向、导航与存档全部未动；NPC 仍 1.0 | `20261111-112313-move-step-rate-x1_1-81aec9`：`control-feel` 31/0（实测满速 14.080、半速 7.040 rad/s；滑行 0.129 m 与 30/60/120FPS 位移 0.927/0.907/0.896 m 与 R29 逐位相同，证明确实只动表现层）、`shift-jog` 56/0（轻跑 3.135789 m/s、步频 16.191962）、`actor-presentation` PASS；`20261111-112410-move-step-rate-x1_1-regression-570195`：`click`/`keyboard-control`/`walk-facing`/`character-space-save` 全 PASS exit0。脚底滑移 5.029 rad/m（原始 1.81 倍）；4.482 步/秒偏小跑节奏；真实渲染目检与设备项未执行。[本轮交付](../../development/2026-11-11_move_speed_and_step_rate.md) |

## 2026-11-11 Shift 快跑再快 30%

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-MOVE-R31 | 已实现；`SPRINT_MULTIPLIER` 1.12 → 1.456（2.8×1.456=4.0768 m/s、14.68 km/h），三处随动同时改：`walk_speed_ratio` clamp 上界 1.35→1.50（否则被截断打滑）、`JOG_PHASE_MULTIPLIER` 1.15/1.12→1.15/1.456（保住「轻跑步频=走路×1.15」，避免漂到 6.70 步/秒碎步）、`walking_action.gd` 腿摆 0.526→0.684 rad（步幅 0.625→0.791 m，+26.6%）。走路 2.8、点击走路、胶囊、朝向、时间常数、导航、存档未动 | `20261111-135227-sprint-x1_3-d2e165`：`shift-jog` 56/0（实测轻跑 **4.076526 m/s**、`walk_speed_ratio` 1.456 未被截断、步频 **16.192173 rad/s** = 走路 14.08 的 1.15 倍、30/60/120FPS 位移 1.350/1.320/1.304 m 偏差 3.5%）、`control-feel` 31/0（走路 14.08/7.04 与滑行 0.129 m 逐位不变）；`20261111-135439-sprint-x1_3-regression-a2ade9`：`actor-presentation`/`keyboard-control`/`click`/`walk-facing`/`character-space-save` 全 PASS exit0。单帧最大位移 0.204 m < 胶囊直径 0.44 m，扫掠不隧穿；相机前视 2.12 m 已顶 1.4 m 上限（既有，不改）。真实渲染目检与设备项未执行。[本轮交付](../../development/2026-11-11_move_speed_and_step_rate.md) |

## 2026-11-11 阳光房通行接入补充

竖直梯子使用特殊 `climbing` 状态，不进入普通 GroundSpace；梯脚下层甲板、梯顶二楼走面由 WalkArea/GroundSpace 提供实际支撑。正式 `sunroom-runtime` 20 项通过：下层梯脚可达、二楼内部目标可达、上梯、攀爬动作、二楼移动、下梯回一楼；攀爬表现由 `climbing_action.gd` 消费，根位仍由 `climb_ladder_action.gd` 执行。证据：`D:/projects/sea-work/verification/20261111-150345-verification-e20c4c`。

## 2026-11-14 潜水角色动画3C承接（planned）

承接 [SEA-MOVE-R32](spec.md#2026-11-14-潜水角色动画3c承接设计规划planned)、[SEA-DIVE-R52–R75](../dive/underwater_experience_plan.md#4-r52r75-设计条款) 与 [本轮开发记录](../../development/2026-11-14_underwater_experience_plan.md)。登记头 `status=partial`、owner 与既有 verification 保持不变。

| 对应设计条款 | 当前实施状态 | 证据 / 待验证要求 |
|---|---|---|
| SEA-MOVE-R32 | planned；独立潜水Character复用骨骼，碰撞后实际速度驱动踢蹼滑行/悬停/倒游/侧移/刹停转身；工具上身层+腿悬停、入水返程姿态；脚蹼待制作，不写根位/奖励/Air，不拉伸肢体，不套陆地2.2步频；头肩髋候选错开0.08..0.15s、混合0.15..0.25s，相位连续 | 待潜水行为/视觉入口与真实连续录像覆盖5体型、30/60/120FPS、碰撞挡停、无假踢蹼/无冲刺FOV及进出水姿态；当前planned/pending，不借历史PASS |

本轮仅设计登记，委派写作阶段未运行Godot、runner、sync；主线程最终文档静态检查及全局sync/check见[开发记录](../../development/2026-11-14_underwater_experience_plan.md)。不新增测试入口或生产装备资产。

2026-11-14复审承接R32：主方案补齐1.4m/s主动精细模式、巡航4.2/冲刺7m/s保留基线、踢蹼/滑行候选节拍及工具层/IK边界；P0保留实际速度驱动、碰撞挡停与出水表现白名单，未实现脚蹼/工具动作层/精细模式/五体型装备，固定帧率完整动画验收仍待后续。

P0补验补充：Controller在碰撞挡停后清除冲刺意图，实际角色表现不再继续消费冲刺状态；正式出水在真实黑帧前保持exit表现，随后才进入surface清理。相关`dive-control`、`dive-transition`与真实Forward+过渡专项exit0，但脚蹼、工具上身层、精细模式、五体型及多帧率录像仍未验收。

<a id="move-dive-swim-feel-ledger"></a>
## 2026-11-19 潜水动作与程序脚蹼实施承接

承接 [SEA-MOVE-R33–R36](spec.md#move-dive-swim-feel-design) 与 [SEA-DIVE-R76–R81](../dive/ledger.md#dive-swim-feel-ledger)。本轮程序姿态和脚蹼已接入；不升级 R32 完整规划和功能登记头。

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-MOVE-R33 | 已接入程序脚蹼并复用既有脚部关节与 21 骨蒙皮，不改碰撞 | `avatar-skinning` 80/0；脚蹼贴脚跟随、退场隐藏与真实近景在操控专项验证。 |
| SEA-MOVE-R34 | 入水折身时序、水中 Q 实际脚高于头均通过 | `visual-dive-transition` 408/0，有连续时序；`visual-dive-control` 含 Q 侧拍。 |
| SEA-MOVE-R35 | 髋→膝→踝实测错相、前游滑行、保朝向倒蹼与侧向转身通过 | `dive-control` 466/0，真实 494/0；倒游朝向点积 1.0。 |
| SEA-MOVE-R36 | 家园和 zone1 已通过近障姿态、慢擦/挡停与恢复抽样 | 五体型与 30/60/120 FPS 矩阵未验，不能代签全图网格。 |

[开发与验收记录](../../development/2026-11-19_dive_swim_feel.md#dive-swim-feel-signoff)。


## 2026-11-19 最小入口的原生地面运动

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-MOVE-R37 | 最小入口范围内已实现并验证；既有功能条款状态不变 | 真实 Godot 物理与输入事件覆盖上下坡、朝向、快跑、刹停、侧壁阻挡及落水返回；headless 35/0，真实渲染 42/0。 [开发与证据](../../development/2026-11-19_minimal_main.md)。 |


## 2026-11-19 最小海面入口：海上 3C

| 对应设计条款 | 当前实施与证据 |
|---|---|
| SEA-MOVE-R38 | 无头 43/0、实际渲染窗口 57/0；过远、动态船身、泊位外和不安全落点拒绝，Echo E 与跨态长按不误切。 |

[开发与验证](../../development/2026-11-19_minimal_sea_3c.md)。


## 2026-11-19 现成划桨复用与固定木块补充

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-MOVE-R39 | 真实主场景窗口采样座板、手掌、握点和桨叶运动，覆盖划行、停桨、下船；旧入口角色体型几何另外回归。 |

[开发与复验](../../development/2026-11-19_minimal_sea_3c.md#补充复验现成划桨与海面木块)。


## 2026-11-19 sea 0.1 镜头相对四向复验

复核 R20、R37–R39：白盒陆地映射和移动脚本不改；相同画面四向口径用于船输入。三机位的陆地四向与不同角色朝向、登离船安全交接及原握桨动作按最终专项通过。 [方向更正与复验](../../development/2026-11-19_minimal_sea_3c.md#sea-01-方向更正)。

## 2026-11-20 正式世界总集成门禁

R01/R02/R20：原完整入口的屏幕相对 WASD、E 登船及原泊位上岸均复验。R38–R39 白盒新判定和划桨的正式接线未签署。 部署状态不变，结果及未验边界见[开发与证据](../../development/2026-11-20_formal_world_integration.md)。

## 2026-11-20 阳光房实体阻挡迁移门禁

正式阳光房的旧支撑实测来自 GroundSpace，保留特殊 climbing 与返回一楼；无实体盒故不撤旧边界。 详见[实测](../../development/2026-11-20_sunroom_collision_handoff.md)。

## 2026-11-20 正式家园上下坡试走

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-MOVE-R40 | `FreeWalkAction` 优先沿当前支撑片，接缝才查同 GroundSpace 下一片，最后由正式胶囊扫掠。`visual-formal-home-ramp` Metal 实窗、正式输入 18/0，exit 0：新旅人落点走到坡脚，上坡、下坡并走回原甲板；不跳。人工手感未验。[结果及截图](../../development/2026-11-20_formal_home_ramp.md)。 |


## 2026-11-20 正式 Main 手动海上 3C

R41：已接入，按 E 同一旅人上下船，站点支撑与净空来自实际物理查询；回归涵盖远处拒绝与手动靠妥后交接。 [实窗、碰撞来源和未覆盖范围](../../development/2026-11-20_formal_manual_sea.md)。

| 条款 ID | 实施与证据 |
|---|---|
| SEA-MOVE-R41 | 同一角色安全交接与原父子关系验证；[实窗证据](../../development/2026-11-20_formal_manual_sea.md)。 |

## 2026-11-20 正式 F5 地面与船控交回复验

R41：相反方向键互相抵消时仍视为按住，不得误触登船；成功交接需要松键后才驱动新主体。F5 从正常新旅人落点走到码头，E 上船关闭地面胶囊，E 离船恢复原世界父节点及胶囊，真实 WASD 继续接地行走。`visual-formal-surface-handoff` 33/0，exit 0。

## 2026-11-20 晚间正式 Main 复核

R11/R12/R20/R40：键盘行走仍在胶囊扫掠前逐步查询 WalkArea 支撑和边缘，点击行走仍由 WalkArea 定落点、GroundSpace 寻路。正式家园试坡实窗 18 项全过，窗前甲板探测命中生成地板、生成外缘和场景墙体。晚间部分实窗输入专项受窗口失焦影响，证据见[正式 Main 复核](../../development/2026-11-20_3c_structure_audit.md#2026-11-20-晚间--正式-main-现状复核)。

## 2026-11-20 阳光房实体行走

| 对应设计条款 | 实施与证据 |
|---|---|
| SEA-MOVE-R42 | 正式家园主泊位步行绕过 WalkArea 步进与自动接近。实窗往返 38 项全过，包含同一角色 E 登离船、镜头交接、离船后重新接地以及返回阳光房庭院。[运行记录](../../development/2026-11-20_native_home_roundtrip.md)。 |

## 2026-11-20 家园船壳下船判定

| 对应设计条款 | 实施与证据 |
|---|---|
| SEA-MOVE-R43 | 下船候选优先匹配与船壳重叠的泊位，进入或离开区域后提示与 E 同步。实窗边界专项 27 项、正常往返 38 项通过。[验证记录](../../development/2026-11-20_home_docking_hull.md)。 |

## 2026-11-21 正式 Main 移动复核

R42/R43：阳光房 1.6 当前树往返实窗 38 项通过。场景地面仅由家园主泊位启用，其他泊位、设施和室内仍用旧行走判定。Main 存档和交互存在迁移差异。[审计与证据](../../development/2026-11-21_main_3c_audit.md)。

## 2026-11-21 正式设施实体行走

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-MOVE-R44 | 正式 Main 的岸上角色统一使用胶囊和场景碰撞。拆除点击走路、自动接近及相关状态。阳光房实窗往返 38 项通过，设施泊位与船壳扫掠专项 28 项通过。 [开发与验证](../../development/2026-11-21_main_native_facilities.md)。 |

## 2026-11-22 原生导航与 NPC 行为收口

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-MOVE-R45 | `GroundSpace.native_route()` 返回引擎导航意图，`CharacterMotor.move_ground()` 执行玩家/NPC 胶囊扫掠。正式建造、房间和住所查询已切换到该入口；兼容入口转发到同一实现。`npc-world`、`ground-space`、`room`、`building-integration` 均 exit 0。 |

NPC 集成测试改为手动 `Boat.set_drive()`，通过船壳泊位触发区和 E 交接，不恢复自动航行。完整 Main 集成启动仍记录既有 `building_world.gd` 装配错误，未冒签为移动逻辑通过。

## 2026-11-22 运动中船壳交接

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-MOVE-R46 | 航行中检查船壳热区重叠、实体落脚支撑和角色胶囊净空。成功后船体归位，由 `ActorController` 恢复同一角色的岸上碰撞和镜头跟随。`formal-facility-berths` 43/0，退出码 0，覆盖推进时的交接资格。`visual-formal-surface-handoff` 42/0，退出码 0，覆盖停稳后实窗按 E、船体归位和角色返岸。[验证记录](../../development/2026-11-23_manual_rowing.md)。 |

## 2026-11-23 加速划桨表现

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-MOVE-R47 | 在原划桨相位中混合加速出力。桨柄和座位继续作为角色姿态目标。`visual-rowing-fit` 102173/0，退出码 0。九种外观、三个帧率下覆盖普通与加速划桨完整周期，含五张实窗画面。[验证记录](../../development/2026-11-23_manual_rowing.md)。 |

## 2026-12-02 正式船加大划桨幅度

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-MOVE-R48 | 普通／Shift 水平半幅为 0.09／0.14 rad，肩部随新握点摆动而不拉长手臂。`visual-rowing-fit` 102175/0，退出码 0；九种体型和三个采样帧率下最大掌柄偏差 1.15 mm，蒙皮腿穿座板 0 顶点。 [实测与截图](../../development/2026-11-23_manual_rowing.md#2026-12-02-巡航提速与加大桨幅)。 |

## 2026-12-05 咖啡屋岸上坐姿和安全起身

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-MOVE-R49 | `ActorController` 唯一持有 `bar_seated` 与本次 Seat/Stand/进入脚点，实际站立支撑、同层、凳外侧、接近扫掠合格才落座。凳面距自身凳底 0.72 m，独立 `bar_seated_action.gd` 屈膝坐姿随凳朝向，暂停原站立碰撞，不借划桨状态；角色通用胶囊仍 0.22/1.30 m。显式起身、方向键请求起身先重新查净空；两处候选都被堵就保留坐姿。`coffehouse-gameplay` 115/0 以真实键盘走坡往返全部四座、验证坐站及受阻，`visual-coffehouse` 25/0 含实际 E 坐姿和对白，`character-space-save` 11/0，退出码均 0。[验证与截图](../../development/2026-12-04_coffehouse.md#第六轮放大加宽四座位与咖啡师)。 |

未改变玩家通用移动速度、划桨与角色比例；新版坐姿未作全体型、全部装扮或手柄表现矩阵验收。

## 2026-12-13 · 岸上动作与工具

| 对应设计条款 | 当前实施状态 | 实测入口 |
|---|---|---|
| SEA-MOVE-R50 | `FreeWalkAction` 按地速带动步幅，反向先转、撞墙消除法向惯性、切向可走，停下平滑收脚。30/60/120 Hz 实测步行停稳分别约 233/233/225 ms，另测贴墙和 18° 坡面。 | `shore-stride`、`visual-shore-stride` |
| SEA-MOVE-R51 | `Character` 按当前腿长补偿屈膝，测三档腿长实际鞋底。浇水复用 `SEA-ITEM-KEEPSAKE-WATERING-CAN` 的握点与视觉，不携带刚体；14 颗水滴指向对应土面。结束、打断和动作替换不残留；保留收获举物。 | `actor-presentation`、`visual-shore-stride`、`visual-keyboard-farm-loop` |

[隔离报告、实拍、失败修复与未测范围](../../development/2026-12-13_homecoming.md)。仅承接本轮条款，不升级整个功能的验收状态。

## 2026-12-13 持具游向与倒蹼切换

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-MOVE-R34 | 潜水动作从碰撞后的垂直速度比例还原俯仰，每帧重建完整躯干变换，不沿用上一帧的欧拉偏航；装备绕局部中心叠加，不挪动胶囊。斜潜及垂直下潜转平游的最大单帧转角分别为 1.78°、4.41°，未再出现近 180° 翻身。 |
| SEA-MOVE-R35 | 根节点持有水平朝向，手持道具连续七段游动，稳定段躯干与面罩对实际速度的最小点积分别为 0.959、0.894。保留对齐视角按 S 的倒蹼；点击寻路和自动上浮不再被判为倒游滑行。`visual-diver-touch` 56 项，`dive-control` 490 项、`visual-dive-control` 518 项，退出码均为 0。[复现、实拍和验证范围](../../development/2026-12-13_simple_reef_and_swim.md) |

## 2026-12-14 · 船票背面的画

承接 SEA-MOVE-R45。旋转中心域修正见 SEA-NAV-R41。测试只传方向意图或键鼠，实际位移由胶囊执行，未恢复自动行走。`ground-space` 39/0、实窗四凳往返 165/0；`shore-stride` 76/0、实拍 83/0。见[实测记录](../../development/2026-12-14_morning.md)。

## 2026-12-14 · 开场交还与首次下潜复核

| 条款 ID | 既有实现与本轮证据 |
|---|---|
| SEA-MOVE-R52 | `Homecoming` 在开场占用期间逐物理帧提交 `story_step`，沿用限速步态，停稳后播放 `door_push`。`onboarding` 81 项通过：床边至门前约 8.44 m，手与门板最近约 0.005 m，交还后拒绝剧情行走与转身。另由 `visual-first-dive` 验证跳过序章后站在手摆主泊位、可立即入水并正常返航。两入口退出 0。只补[交还实测记录](../../development/2026-12-14_first_dive.md)，未改移动和开场代码，未逐帧穷举中途跳过。 |

## 2026-12-14 · 卧室步态与推门动作

承接 SEA-MOVE-R52、R13。`ActorController.story_step` 仅在标题暂停且故事占用时接受方向；复用 `FreeWalkAction`、胶囊和刹车，剧情上限 1.95 m/s，日常方向输入与速度不变。停稳后播放 `door_push`，不写根位移；无路或受阻不硬推角色。默认布局本次实走 8.438 m，最大单步 0.0329 m。日常回归 `character-motor` 44/0、`shore-stride` 76/0；动态版 `onboarding` 81/0、正式交接 67/0。旧接口失效与复测见[实测记录](../../development/2026-12-14_papercut.md)。

## 2026-12-14 · 问好之后

承接 SEA-MOVE-R45。`GroundSpace.native_route` 仍给意图，角色胶囊实际行走。NPC 区分实体站高与导航土面，行走中不追写根坐标。`npc-visits` 四时段、`npc-relocation` 1046/0、`npc-shop-site` 405/0。移动甲板最大小步 0.030010 m，不放宽 2 m/s 原上限。未改玩家。

[本轮实现、实际报告与未测范围](../../development/2026-12-14_neighbors.md)

## 2026-12-19 · 自建楼梯坡顶

补充 SEA-MOVE-R12 / R15。实际胶囊沿 5 米梯走到接缝时，斜面和上平台边缘可能同时接触，普通步速下会原地踏步。CharacterMotor 仅在有向上意图、站在可行走陡坡且整帧停住时尝试沿切面移动，仍走胶囊扫掠，不改胶囊、楼层高度或障碍层。按物理帧复验普通上下楼、并排梯横穿及三层读档返程。见[实测记录](../../development/2026-12-19_home_projects.md)。

## 2026-12-19 · 咖啡屋入座与换座

接 [SEA-MOVE-R53](spec.md#coffee-seats-20261219)。[实测与录像](../../development/2026-12-19_coffee_seats.md)

| 对应设计条款 | 实施与边界 | 验证 |
|---|---|---|
| SEA-MOVE-R53 | ActorController 允许从 strolling 入座，清空移动意图和速度。吧凳专用脚点检查使用五个有效支撑样本的最高面校验胶囊，保留同层、外侧、扫掠和起身净空。泊位继续使用原中心高度。 | coffehouse-gameplay 206/0，含 52 个站位采样、挡路与悬空。shore-stride 76/0，formal-facility-berths 106/0，均退出 0。 |

补充 SEA-MOVE-R53。回看第一席录像发现，五点采样恰好落到板缝倒角时仍会误拒绝。仅对吧凳容许高差在 4 厘米内的倒角，仍要求五点都有支撑且至少两点平整。斜走 24 个物理帧每帧都能选中。最终 coffehouse-gameplay 207/0、formal-facility-berths 106/0、coffehouse-main 33/0，均退出 0。

<a id="fleet"></a>
## 2026-12-20 · 六种驾驶姿态与握点

[本轮实现与验证](../../development/2026-12-20_fleet.md)

| 条款 | 实施与核对 |
|---|---|
| SEA-MOVE-R54 | Boat 从桨或 Helm 取得座位及双手握点。RowingAction 按角色臂长求解双臂两段式逆向运动学（IK），上臂与前臂共用肘部铰接轴。核对直航、转向、加速和停船时的握点与坐姿。 |

<a id="voyage"></a>
## 2026-12-20 · 驾驶员操杆与舱内行走

[总设计](../../../GDD_V1.0.md) · [实机验证](../../development/2026-12-20_voyage.md)

| 条款 | 实施与验收 |
|---|---|
| SEA-MOVE-R55 | Helm 以吊钩深度驱动握点，沿用手臂动画。Cabin 与 CabinInterior 复用角色外观和移动逻辑，外部船与角色保持原位。 |

```ledger-update
{
  "feature_id": "SEA-MOVE",
  "from_status": "partial",
  "status": "partial",
  "code_paths": [
    "godot/src/ship/helm.gd",
    "godot/src/ship/cabin.gd",
    "godot/src/ship/cabin_interior.gd"
  ],
  "verification": [
    "visual-voyage"
  ]
}
```
