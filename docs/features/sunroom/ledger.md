# SEA-SUNROOM · 阳光房分阶段修缮、攀爬与季节表现 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-sunroom) · [功能文档](spec.md)

## 登记头

以下为本功能状态的唯一编辑源；主文档状态摘要与机器索引由工具读取本页汇总。`partial` 不代表失败，`planned` 不代表已有实现。

```json
{
  "feature_id": "SEA-SUNROOM",
  "status": "partial",
  "owner": "SunroomService / ActorController / SunroomView",
  "code_paths": [
    "godot/src/facilities/sunroom_service.gd",
    "godot/src/facilities/sunroom_view.gd",
    "godot/src/facilities/sunroom_repair_interactable.gd",
    "godot/src/facilities/sunroom_upper_interactable.gd",
    "godot/src/facilities/sunroom_ladder_interactable.gd",
    "godot/src/player/actions/climb_ladder_action.gd",
    "godot/src/player/states/climbing.gd",
    "godot/scenes/facilities/solar_cabin_surface.tscn",
    "godot/scenes/zones/zone1_home_harbor.tscn"
  ],
  "verification": [
    "sunroom-repair",
    "sunroom-runtime",
    "solar-components",
    "visual-solar-cabin",
    "save-protection"
  ]
}
```

## 2026-11-07 初始状态拆分与攀爬实现

## 设计承接与实施条目

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-SUNROOM-R01 | 已实现状态所有者 `SunroomService`，阶段为 `ruined / ladder_fixed / restored`，操作单调前进且重复拒绝。 | `godot/src/facilities/sunroom_service.gd`；`sunroom-repair` |
| SEA-SUNROOM-R02 | 已实现原子材料检查与扣除：修梯 `wood×5`；二楼 `wood×8 + soil×2 + glass×1`；统一走仓储 Construction 端口。 | `SunroomService.repair_ladder/restore_upper`；`sunroom-repair` 14 checks / 0 failures |
| SEA-SUNROOM-R03 | 已实现 `climbing` 状态与端点线性连续攀爬；关闭普通地面碰撞和输入，完成后回 `ashore_idle`。 | `actor_controller.gd`、`climb_ladder_action.gd`、`states/climbing.gd`；需补正式主场景真实攀爬专项 |
| SEA-SUNROOM-R04 | 已实现二楼休整交互、二楼沙发显隐和 `sunroom_upper_deck` 行走面启停。 | `sunroom_upper_interactable.gd`、`sunroom_view.gd`、`zone1_home_harbor.tscn`；需补真实角色上下往返专项 |
| SEA-SUNROOM-R05 | 已实现初始单花、破损叠加、阶段化下层植物、二楼沙发和完整植物集合显隐；未写入 Farm。 | `sunroom_view.gd`、`sunroom_damage_visual.gd`；资产回归 `solar-components` 415 / 0 |
| SEA-SUNROOM-R06 | 已实现读取 `WorldClock.day` 的季节推导：春/夏/秋/冬仅影响表现；不自动修缮。 | `SunroomService.season()`；需补季节真实渲染取证 |
| SEA-SUNROOM-R07 | 已实现根 v4 不变、旧档缺少 `economy.sunroom` 时迁移为破损初始态、阶段旗标一致性校验。 | `save_game.gd`、`save_schema.gd`、`SunroomService.validate_snapshot`；需补整档 runner 读写 |
| SEA-SUNROOM-R08 | 已按职责拆分：修缮状态归 SunroomService，材料归 Inventory/Warehouse，攀爬执行归 ActorController，表现归 SunroomView。 | 代码静态边界；`framework-modules` 仍有既有 1 项无关失败，不能代签本条全部完成 |
| SEA-SUNROOM-R09 | 已实现：下层 WalkArea 增加楼梯脚下真实甲板通行带，与主甲板重叠接通，不放开建筑内部或水面。 | `zone1_home_harbor.tscn`；`sunroom-runtime` 梯脚路径断言通过 |
| SEA-SUNROOM-R10 | 已实现：修梯、上下梯端点、二楼休整、破损表现锚点均由 `solar_cabin_surface.tscn` 保存，Bootstrap 仅注入服务/角色命令。 | `solar_cabin_surface.tscn`、`main.gd`；运行时锚点存在断言通过 |
| SEA-SUNROOM-R11 | 已实现：`climbing` 状态消费 `climbing_action.gd` 手脚交替表现，根位仍由 `climb_ladder_action.gd` 连续执行。 | `character.gd`、`climbing_action.gd`、`climb_ladder_action.gd`；`sunroom-runtime` 动作状态断言通过 |
| SEA-SUNROOM-R12 | 已实现：二楼从梯顶到内部目标有真实路线，角色可在二楼移动并从顶部下梯回到一楼。 | `test_sunroom_runtime.gd` 20 checks / 0 failures；证据见 `docs/development/2026-11-11_sunroom_access.md` |

## 资源与调用入口

- 修缮状态：[sunroom_service.gd](../../../godot/src/facilities/sunroom_service.gd)
- 场景表现：[sunroom_view.gd](../../../godot/src/facilities/sunroom_view.gd)
- 阳光房总成：[solar_cabin_surface.tscn](../../../godot/scenes/facilities/solar_cabin_surface.tscn)
- 家园行走面：[zone1_home_harbor.tscn](../../../godot/scenes/zones/zone1_home_harbor.tscn)
- 攀爬执行：[climb_ladder_action.gd](../../../godot/src/player/actions/climb_ladder_action.gd)

资产仍引用既有稳定阳光房梯子、沙发、植物和公共材质，不新增或改名 AssetID；破损效果为运行时表现叠加，不替换原梯子 GLB。

## 当前接口清单

```text
SunroomService.repair_ladder()
SunroomService.restore_upper()
SunroomService.ladder_repaired()
SunroomService.upper_restored()
SunroomService.query()
SunroomService.to_dict()/from_dict()
SunroomService.validate_snapshot()
ActorController.climb_ladder(start, end, subject)
```

## 验证记录

新增隔离专项：

```text
python3 scripts/run_verification.py sunroom-repair
```

2026-11-07 实测：`sunroom-repair` 14 checks / 0 failures，退出码 0；覆盖新局破损、精确材料支付、重复拒绝、阶段迁移、坏阶段拒绝。

真实运行专项：`sunroom-runtime` 自身报告 14 checks / 0 failures、进程退出码 0；覆盖正式 main 场景装配、阶段显隐、二楼行走面启用和角色沿梯子端点连续到达二楼支撑面。统一 runner 仍记录 1 条既有水下地图 `push_error`，因此 runner 汇总未标为 clean pass；该错误发生在 `underwater_world.gd` 的旧潜水地图初始化，不在本功能调用链。

资产专项：`solar-components` 415 checks / 0 failures，退出码 0。

`visual-solar-cabin` 当前仍被既有资产专项的「四个直接语义模块」断言阻塞：运行时 helper 不能作为第四个直接子模块挂在阳光房总成下，因此本轮保持 helper 归入既有场景子树的架构决定，真实视觉截图不宣称通过。该失败不是把业务状态写错，而是历史资产测试尚未适配本次运行时辅助节点边界。

本轮未把历史 `management` / `framework-modules` 的既有失败冒充为阳光房失败：

- management：36 checks / 4 failures，涉及既有仓库/种植床前置；另有 avatar nil 错误。
- framework-modules：50 checks / 1 failure，涉及既有 solid/world boundary。

2026-11-11 通行修订：按参考图反馈修复楼梯下方断路、二楼实际行走与攀爬动作缺失。`solar_cabin_surface.tscn` 新增五个场景锚点（修梯、上下梯、二楼休整、破损表现），`main.gd` 改为读取锚点的世界位置，不再维护第二套玩法坐标；`zone1_home_harbor.tscn` 下层 WalkArea 增加真实甲板通行带 `Rect2(3.5, 2.5, 2.0, 5.2)`，与既有区域重叠0.2米以接回梯脚，不开放建筑内部或水面；`Character.set_climbing()` 改为消费 `climbing_action`，角色攀爬时手脚交替，根位仍归 `climb_ladder_action`。

本轮 `sunroom-runtime` 已扩为 20 项：场景锚点、下层梯脚可达、二楼走域从梯顶到内部目标可达、上梯、攀爬动作状态、二楼实际移动、下梯回一楼全部通过；`sunroom-repair` 14/0、`save-protection` 与 `save-corrupt-seed` 均 exit 0。最终证据：`D:/projects/sea-work/verification/20261111-151325-verification-ae19ef`。

`visual-solar-cabin` 本轮仍未通过：退出码 124，且历史断言在 `tests/test_solar_cabin_asset.gd:44` 读取没有 `asset_component` 元数据的节点，报「four independent semantic modules」；这属于既有资产视觉专项与运行时 helper/场景节点边界不兼容，不把它归因成通行修复通过。最新记录：`D:/projects/sea-work/verification/20261111-151534-verification-b60437`。因此真实截图验收继续 pending。

存档契约同时补强：`save_schema.gd` 在字段结构检查后显式调用 `SunroomService.validate_snapshot()`，阶段与兼容旗标矛盾时在恢复前拒绝，避免 `from_dict()` 的兼容降级绕过坏状态断言。

当前仍未宣称真实截图验收；本轮验证是正式主场景运行专项，截图审阅仍是独立表现门禁。

## 2026-11-20 阳光房实体阻挡迁移门禁

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-SUNROOM-R13 | 阻断：独立 61 件和正式木屋运行树均无碰撞盒；未接入、不撤旧。 | 无头/实窗盘点 69/0、70/0；修缮 14/0、正式上下梯与二楼 21/0，exit 0。实体挡墙、过门及船壳未验。[实测](../../development/2026-11-20_sunroom_collision_handoff.md)。 |

## 2026-11-20 正式下层临水窗前甲板复验

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-SUNROOM-R13 | 上栏为历史盘点：正式表层现有 8 件可编辑盒，层 256／掩码 512；本轮未改这些盒。不以局部接触签署整屋对齐或船壳。 |
| SEA-SUNROOM-R14 | 文字定位复现后，沿可见铺板补下层可行动区，消除铺板中间的派生边。实窗 19/0、exit 0：真实键盘横穿、实墙阻挡、梯脚通道、上下梯及真实水侧边缘保护。不是原录像机位；原门扇玩法未列为本次实窗断言。[A/B 与截图](../../development/2026-11-20_formal_sunroom_deck.md)。 |

## 2026-11-20 家园实体碰撞往返

R03/R04/R13/R14：梯子修好后先启用上端落脚面，二楼休整后切换到完整楼面，角色在实体楼面走动。下层脚下与外缘由场景甲板决定，临水无实体护栏处开放落水返回。修缮与二楼运行专项 22 项全过，退出 0。[运行记录](../../development/2026-11-20_native_home_roundtrip.md)。

## 2026-11-20 阳光房制作源修订

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-SUNROOM-R15 | 梯后补墙随下层墙体落装。Blender 重开后，对旧洞做 48 点射线确认实体覆盖，另检梯级净距和梯钩高度。游戏接入待验。[制作记录](../../development/2026-11-20_sunroom_blender_structure.md)。 |

## 2026-11-21 Godot 结构与动画

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-SUNROOM-R16 | 正式 Main 已引用新版阳光房，梯后墙实体化、梯脚外侧通路保留。128 个表现摆件中出货箱由已有可交互场景负责，其他 127 个实例纳入落装。原植被及修缮状态继续由游戏维护。落装实窗、修缮上下往返、补墙与梯脚碰撞均通过，实际播放契机待定。[接入与验证](../../development/2026-11-21_sunroom_godot_animation.md)。 |

## 2026-11-22 阳光房组件与设施热区

| 条款 ID | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-SUNROOM-R17 | 已实现。阳光房 PackedScene 自身拥有下层/上层 WalkArea、Landing_main、BoatPark、DockEdge、DockingArea 和临时坡道；zone1 不再保留同名建筑空间节点。 | `godot/scenes/facilities/solar_cabin.tscn`、`godot/scenes/zones/zone1_home_harbor.tscn`；`sunroom-runtime`、`sunroom-surface-collision` exit 0 |
| SEA-SUNROOM-R18 | 已实现。`Facilities/home_plot`、`Facilities/ShippingBox`、`Facilities/RoomDoor` 和两个带阳光房归属的采集点作为独立物件挂在阳光房根下，脚本和 Area3D 触发器仍各自拥有，移动建筑根节点即可整体跟随。 | `godot/src/gathering/gather_field.gd`、`godot/src/bootstrap/main.gd`、`godot/src/interaction/interactable.gd`；`interaction-reach` 现有夹具仍依赖退役 ActorController 属性，需后续修测试入口。 |

## 2026-11-22 家具与边缘实体阻挡

| 条款 ID | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-SUNROOM-R19 | 已实现。`solar_cabin_surface_collision.tscn` 增加下层两张桌子、两个凳子的角色碰撞代理，使用 `SCENE_GROUND_LAYER`/角色掩码，不影响 `HullContact`。 | `sunroom-surface-collision` 直接胶囊碰撞断言；完整家具位置仍需实窗逐件复核。 |
| SEA-SUNROOM-R20 | 已实现。下层前沿分段、左右临水边和上层左右边缘增加角色防跌落盒，桥口和楼梯方向保持空缺。 | `sunroom-surface-collision` 边缘胶囊断言；`visual-formal-sunroom-deck` 仍包含历史 GroundBoundary/旧梯夹具失败，未用其代签本轮。 |

## 2026-11-22 桥口与屋前通行修订

| 条款 ID | 当前实施状态 | 证据 |
|---|---|---|
| SEA-SUNROOM-R21 | 左侧护栏退出桥口，栈桥两侧及外端补角色阻挡。沙发和玻璃房三面增加场景碰撞，保留沙发与梯脚之间的通路。 | 碰撞专项 49/0，正式登离船与回庭院实窗 39/0，均退出 0。桥口三条横向站位双向扫掠及地面支撑、桥沿、沙发、墙面与梯脚均有覆盖。[开发与验证](../../development/2026-11-22_sunroom_bridge_collision.md)。 |

## 2026-11-22 庭院菜箱摆放

| 条款 ID | 当前实施状态 | 证据 |
|---|---|---|
| SEA-SUNROOM-R22 | `home_plot` 沿甲板朝内移 0.57 米，保留地格 ID，交互区域随箱体移动。 | `sunroom-runtime` 27/0，`framework-integration` 52/0，均退出 0。[开发与验证](../../development/2026-11-22_sunroom_deck_cleanup.md)。 |

## 2026-11-22 二楼实体支撑

| 条款 ID | 当前实施状态 | 证据 |
|---|---|---|
| SEA-SUNROOM-R23 | 阳光房组件持续提供完整的楼板碰撞。梯修好后开放二楼空间查询，梯顶落点移至护栏内侧，前缘补足角色阻挡。 | `sunroom-runtime` 40/0、`sunroom-surface-collision` 49/0、`sunroom-repair` 14/0、正式上岸与回庭院 39/0，均退出 0。[开发与验证](../../development/2026-11-22_boat_ring_sunroom_upper_deck.md)。 |

## 2026-11-23 二楼栏杆和花草显隐

| 条款 ID | 当前实施状态 | 证据 |
|---|---|---|
| SEA-SUNROOM-R24 | 去掉二楼 13 段共用栏杆的夹层玻璃，保留栏杆框、竖杆和防跌落碰撞。 | 正式主场景同机位近景、`visual-sunroom-animation` 444/0、`sunroom-surface-collision` 49/0，退出 0。[开发与验证](../../development/2026-11-23_sunroom_railing_and_plants.md)。 |

R05/R06 复验。花草由 `SunroomView` 投影修缮阶段和季节。区块等级刷新跳过这批花草，读档后保留对应显隐。`sunroom-runtime` 修复前 49/5，修复后 49/0，退出 0。[复现与验证](../../development/2026-11-23_sunroom_railing_and_plants.md)。

## 2026-12-20 · 海上的四季

| 规则 | 实施与验证 |
|---|---|
| SEA-SUNROOM-R25 | 已实现。SunroomService，sunroom-runtime 与 sunroom-repair。[四季验收](../../development/2026-12-20_four_seasons.md) |
