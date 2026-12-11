# 2026-12-07 潜水电包、上浮门禁、深度耗氧与摆件阻挡

承接用户本轮八项修改，归 [SEA-DIVE-R90–R94](../features/dive/spec.md#dive-bag-oxygen-20261207) 与 [SEA-ROOM-R24–R25](../features/room/spec.md#room-decoration-block-pedestal)。只改潜水电包/返航/耗氧和房间摆件的物理/叠放，不改切图事务、入水过场、根 v4 存档、地图目录、用户手摆布局或 R18–R23 的尺寸与扣减。

## 潜水

- **8 格电包**：新增 `godot/src/diving/dive_bag.gd`，只记录本次下潜捞到的物品；同一物品按现有 `stack` 合堆。收藏品与材料采集都先查电包，满格整件拒绝，目标不消耗。
- **HUD**：`dive_map_hud.gd` 增加 `DiveBagPanel`，固定 8 个格子、图标/件数与“丢弃选中”。选中后丢弃先从同一 `Inventory` 扣除，再把收藏品实体留在当前海域；材料只扣除。返回海面或切换地图即清空电包。
- **氧气耗尽**：`DiveSession._apply_air_penalty()` 在 `air.emptied` 时执行一次，按件数保留不超过一半（向下取整），后获得的一半从 Inventory 扣除并提示；正常上浮不扣。
- **上浮门禁**：`DiveRuntimeController.SURFACE_RANGE = 6.0`（旧九图胶囊最近只能到水面下约 5.9 米），只限制 `swim` 阶段的玩家主动上浮；允许后进入既有 `exit` 阶段，播放真实碰撞的可见上浮。氧气耗尽走 `request_surface(true)`；`DiveSession.debug_surface()` 与地图层 `surface()` 保留给夹具/工具。
- **深度耗氧**：`DiveAir.depth_steps()` 从 50 米起每 20 米一档，`depth_step_factor()` 每档 +30%，与原有连续深度、移动、冲刺系数相乘；HUD 不加档位文字。

## 房间

- **阻挡**：`keepsake_body.DECOR_LAYER` + `KeepsakeService._space_layer()` 让房间已摆陈设占 `ITEM_LAYER | DECOR_LAYER`；`CharacterMotor` 地面掩码加入 `DECOR_LAYER`。岸上落物和水下收藏品仍只占物品层。
- **底座**：总表给问号盒、饼干铁盒登记 `supports_place`；`ItemDB.collectible_supports()` 查询。`room_decoration_placement` 识别底座朝上顶面，用实际碰撞底面的 OBB 完全落在顶面内才给候选；提交按 `pedestal_uid` 解析同一实体。底座上仍有摆件时拒绝收回底座。

## 兼容与修复

- 地图层 `surface()` 改为强制进入 `exit`，玩家门禁只在 `DiveSession.surface()`；避免旧测试/工具在深处上浮被误伤。
- `SeabedMaterials` 与 `DiveKeepsakes` 只在附近确有目标时消费 `G`，修复家园海底两种采集抢同一按键的问题。
- 潜水测试改为按名字找 `DiveMapHUD`，不再假设它是地图最后一个子节点。

## 验证

均为隔离 runner 实测、exit 0：

| 入口 | 结果 / 覆盖 |
|---|---|
| `room-decoration` | 121+ 项；含底座放置、顶面叠放、实体阻挡、占用时拒绝收回、先收上层再收底座 |
| `dive-control` | 484 项；十图 20 米拒绝上浮、水面附近进入 exit、50/70/90 米耗氧档位常数值 |
| `seabed-materials` | 8 格电包、采集入包、HUD 8 格、丢弃扣除、缺氧返航保留一半、浅水可见上浮 |
| `keepsakes` | 真实 Main/潜水拾取、手持与存档回归 |
| `home-seabed-keepsakes` | 20 件手摆、真实 G 拾取、返回后卸载 |
| `dive-maps` | 十图入水/切图/返回与 HUD |
| `dive-transition` | 圆幕、浅水 Esc 菜单上浮、返回同一 Main |

证据目录：

- `sea-work/verification/20261207-160945-room-pedestal5-490e43`
- `sea-work/verification/20261207-162835-dive-air-gate5-e82278`
- `sea-work/verification/20261207-165755-dive-bag2-eba13e`
- `sea-work/verification/20261207-163215-keepsakes-bag-501cce`
- `sea-work/verification/20261207-165208-home-keepsakes-bag4-ea5993`
- `sea-work/verification/20261207-172151-dive-maps-bag3-d176e8`
- `sea-work/verification/20261207-173612-dive-transition-bag2-898591`

## 未签边界

- 底座只验证一层叠放；倾斜顶面、非容器物品临时当底座、全房间摆位组合与真实渲染终审未做。
- 电包只验证收藏品/材料与 HUD 交互；8 格全满后的继续采集、低端设备、长时间连续潜水和手柄/触屏未测。
- 深度耗氧的档位常数为本轮的数值选择，未做完整 3–5 分钟路线人工体验与平衡终审。
- 本轮修改未提交，`runtime_resource_inventory.json` 的哈希仍指向旧提交；提交后再按既有流程刷新。

## 补充（同日二轮）：水下只留上浮，深处自动游到水面再上浮

用户要求：水下只保留「上浮」按钮；点击后自动向上游泳，游到可上浮的地方自动上浮；右下「操控提示」去掉。

- **命令栏单按钮**：`dive_map_hud.gd` 的右上命令栏只建 `DiveSurfaceButton`（`command_buttons` 仅剩 `surface`），不再并排“上游/下潜/头灯/取消游动”。键盘 WASD/E/Q/Shift/F 与点击水面仍保留原能力，头灯照旧 `F`。
- **右下提示移除**：整块「操控提示」面板连同四条按键说明删除，不再占右下角。
- **上浮不再门禁拒绝**：`DiveSession.surface()` 改走 `DiveRuntimeController.request_auto_surface()`。浅水（水面约 6 米内）直接进 `exit`；深处置 `_auto_surface`，每段用地图 `dive_route()` 规划约 6 米爬升，正上方被平台/礁体挡住时按 `AUTO_SURFACE_LATERALS` 试横向偏移，`_auto_surface_tick()` 在范围内自动交接 `request_surface()` 的可见上浮。
- **保持不瞬移**：自动上浮只复用与手动游动相同的 `dive_move`、碰撞与镜头入口；玩家重新推杆、点击水面、`cancel_navigation()` 或路线被挡都会立即解除，挡路时提示“上方被挡住了”。
- **按钮不调暗**：上浮入口始终可点，自动上浮期间文字显示「上浮中」，取消后回到「上浮」。
- `debug_surface()`、地图层 `surface()` 与缺氧 `request_surface(true)` 仍是夹具/工具的强制收束端口，不受自动上浮流程影响。

### 本轮验证（隔离 runner，exit 0）

| 入口 | 结果 / 覆盖 |
|---|---|
| `dive-control` | 490 checks, 0 failures；zone1 与 home 各验 20 米点击不瞬移、自动爬升 >8 米后才进 `exit` |
| `seabed-materials` | 106 checks, 0 failures；命令栏只有一枚「上浮」、无「操控提示」、深处点上浮变「上浮中」、取消后复原 |
| `visual-seabed-materials` | 真实渲染，含电包 HUD 与单按钮命令栏实拍 |
| `dive-maps` / `dive-transition` | PASS；十图切换、圆幕、菜单上浮 |

证据：`sea-work/verification/20261207-204820-auto-surface-*`、`...205703-hud-single-float-d5ff94`。

### 已知存量红（非本轮引入）

`click`（`tests/test_click_controls.gd`）调 `main._approach` / `main._cancel_action`、`visual-click`（`tools/capture_click_controls.gd`）调 `main._autosave_on` 与 `main.farm_field.find("home_plot")`，这些成员早已不存在（测试最后改动 2026-11-08）；在干净 HEAD 工作树上同样跑不起来，与本轮改动无关。
