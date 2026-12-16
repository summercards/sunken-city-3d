# SEA-KEEPSAKE · 收藏品 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-keepsake) · [功能文档](spec.md)

## 登记头

本登记头是功能状态的编辑源。`implemented` 表示正式玩法和专项已验证，未覆盖的逐地图路线、设备性能及退出警告见交付记录。

```json
{
  "feature_id": "SEA-KEEPSAKE",
  "status": "implemented",
  "owner": "KeepsakeService / 收藏品总表与制作总控 / Main 装配 / Inventory 结算",
  "code_paths": [
    "godot/src/keepsakes",
    "godot/src/inventory/item_db.gd",
    "godot/assets/data/collectibles.json",
    "godot/scenes/components/items/keepsakes",
    "scripts/collectibles.py",
    "scripts/collectible_dashboard.py",
    "tools/blender/export_collectible.py",
    "tests/tooling/test_collectibles.py",
    "godot/tests/test_keepsakes.gd",
    "godot/scenes/underwater/sunroom_region.tscn",
    "godot/scenes/underwater/sunroom_region/keepsake_layout.tscn",
    "godot/tests/test_home_seabed_keepsakes.gd",
    "godot/src/diving/dive_pickup_spacing.gd",
    "godot/tests/test_dive_pickup_spacing.gd"
  ],
  "verification": [
    "keepsakes",
    "visual-keepsakes",
    "home-seabed-keepsakes",
    "visual-home-seabed-keepsakes",
    "dive-pickup-spacing"
  ]
}
```

## 设计承接与实施条目

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-KEEPSAKE-R01 | 20 份独立 Blender 源、GLB 及 Godot 包装已接入正式目录 | [源与组件证据](../../development/2026-12-03_seabed_keepsakes.md#2-已交付的资产与组件证据)；全部包装可实例化，60 个成色变体复用 20 份几何。 |
| SEA-KEEPSAKE-R02 | 每件一格、成色 ID 与内部定价已接入 | 抽查同品相两件占两格，口袋不加价格；落地／摆放／读档不改变具体成色。 |
| SEA-KEEPSAKE-R03 | 海域权重及电子例外已验 | 十图各抽 32 日 × 10 槽；电子件只有老旧和破损，机械闹钟抽到三态。 |
| SEA-KEEPSAKE-R04 | 确定性海域日槽已接入 | 七个正式路由均有池；家园正式入水与旧 `zone1` 实刷过，`zone1` 拾取后读档再潜不重刷；未逐海域人工游完所有点。 |
| SEA-KEEPSAKE-R05 | 近距可达星光和拾取提示已接入 | 水下 `G` 命令正常和满包拒绝，房间真实 `E` 输入拾回；水下玻璃瓶与室内地球仪实拍。 |
| SEA-KEEPSAKE-R06 | 口袋选中、真实右手骨与占用限制已接入 | 岸上双耳杯实拍与骨节点断言通过，船上不能新装备；未逐种体型与 20 件近景穷验。 |
| SEA-KEEPSAKE-R07 | 岸上／室内 `T`、房间 `V` 已接入 | 岸上真实 `T` 后检测甲板碰撞及稳定停留；房间真实 `V`、`E` 往返通过。 |
| SEA-KEEPSAKE-R08 | 水下 `T`、上浮写盘和同海域重入已验 | 真实刚体获得速度、原子只扣一件；上浮后隔离写盘、清空运行态、读盘恢复后同图找回落物。未做跨进程冷启专项。 |
| SEA-KEEPSAKE-R09 | 水下重力缩减、阻尼及干湿碰撞分层已验 | 同物真实下落速度与碰撞信号对比，家园/旧图支撑及原路线/过场回归通过；不保证全地图薄面和多层机关极端工况。 |
| SEA-KEEPSAKE-R10 | 可选 v4 快照与换图门禁已接入 | 隔离实盘核对室内/外与水下落物、重复恢复、同日耗损、旧 v4 补缺及读档收起手持。 |

## 资源与调用入口

- 资产权威：[源文件](../../../art_source/items/seabed_keepsakes/v001) · [运行包装](../../../godot/scenes/components/items/keepsakes/v001) · [items 分账本](../../../assets/registry/ledgers/items.json)。
- 玩法入口：[纪念品模块](../../../godot/src/keepsakes)与[物品数据库](../../../godot/src/inventory/item_db.gd)。库存写入、潜水格路由和房间所有权仍各归依赖功能，具体实现与实测由主线程复核。

## 验证记录

- `keepsakes`：603/0；`visual-keepsakes`：606/0，两个入口均退出 0、完成标记正常，三张实窗图已目检。
- [交付与验证记录](../../development/2026-12-03_seabed_keepsakes.md)分开登记真实截图、逻辑断言、退出警告、回归及历史失败。

## 遗留与下一步

跨进程冷启、低端设备性能、逐图全部路线及逐件握持细调未签。隔离潜水专项仍有引擎退出警告，全库静态门禁仍受历史问题阻塞。售价 UI、市场、真实浮力／水流及破损网格不在本轮范围。

## 变更记录

- 2026-12-03：登记 R01–R10；正式接入及专项通过后更新为 `implemented`，并保留未验与警告边界。

## 2026-12-04 · 卧室装饰接入

承接 R02/R05/R07/R10：房间编辑器不持有库存，摆放和原 `T`／`V` 共享陆上落物事务，使用同一 `keepsakes.land` 记录。正式 F5、重复读档与新进程启动均确认两种杯子成色的地板和矮柜落物，正常拾回两件；此冷启证据仅限卧室陈设，不外推水下所有落物。[本轮交付](../../development/2026-12-04_room_decoration.md)。

## 2026-12-04 · 家园海底定点布置

| 对应设计条款 | 当前实施状态 | 证据与边界 |
|---|---|---|
| SEA-KEEPSAKE-R11 | 已装配正式家园海底。独立点位场景编辑三组 6／6／8，20 种现有包装各一件；固定实体沿真实街面，玩家碰撞层和日槽保留。 | 20 件查承托、净空与双向可达，三组 Metal 实拍另附浅层入水图。正式输入验证了街角及低位广场的 `G`，未逐件手游。 |
| SEA-KEEPSAKE-R12 | 已接入原纪念品服务与 v4 可选 `home_taken`；用基础 ID 防重复，不改变日槽与玩家抛物。 | 满包、上浮后写盘、同日重入、跨日读盘及旧档缺字段通过。未读取实际玩家档，未另做跨进程冷启。 |

`home-seabed-keepsakes` 331/0，`visual-home-seabed-keepsakes` 343/0（4 PNG），均退出 0，完整回归、警告和静态门禁见[布置与验证记录](../../development/2026-12-04_home_seabed_keepsakes.md)。

## 2026-12-04 · 家园海底尺寸复调

| 对应设计条款 | 当前实施状态 | 证据与边界 |
|---|---|---|
| SEA-KEEPSAKE-R13 | 家园的定点与自然刷新共用分品类的 1.70–2.25 米模型最长边；三组仍各 6／6／8 件，沿原街区留出更宽间距。碰撞、承托、净空、星光和对焦跟随放大实例；原模板与相机不改。 | 隔离专项 551/0；实窗 593/0（4 PNG），20 件都可在默认 9.5 米／74° 跟拍的合法近距站位达到最小轮廓标准。检验真实 `G`、`T`、满包与读档；原纪念品、卧室与过场回归均退出 0。未签所有视角或其他平台。 |

[尺寸与实拍记录](../../development/2026-12-04_home_seabed_keepsakes.md#家园海底尺寸复调)。

## 2026-12-06 · 收藏品统一管理

| 对应设计条款 | 当前实施状态 | 证据与边界 |
|---|---|---|
| SEA-KEEPSAKE-R14 | 首批 20 件迁入总表，派生的 60 个品相、正式版本化包装、原刷新排序和尺寸不变。普通物品仍由 Inventory 结算；items 资产账本只登记资产。 | 对照 24 个普通物品、20 个收藏品原字段、200 项权重及 20 项家园尺寸；家园 551/0、卧室冷启动 9/0。 |
| SEA-KEEPSAKE-R15 | 房间陈设、手持展示、抛出、场景与随身使用分别按能力、品相和实际处理器启用。完好和老旧的指针闹钟可从两种入口看时间。 | `keepsakes` 648/0、`visual-keepsakes` 653/0，覆盖真实口袋点击和近距 E、未手持及破损拒绝、不扣库存。尚未增加其他装备槽和具体功能。 |
| SEA-KEEPSAKE-R16 | 制作总控按单件出工作单、构建工程外候选并校验；总览可搜索、筛选和查询。旧首批生成器不能在正本运行。 | 20 件资产联查、单件候选与草稿测试。候选静态检查不等于正式晋升。[操作及证据](../../development/2026-12-06_collectibles.md)。 |

## 2026-12-06 · 逐件尺寸标注

| 对应设计条款 | 当前实施状态 | 证据与边界 |
|---|---|---|
| SEA-KEEPSAKE-R17 | 目录每行和单件详情已同时列出原模型（cm）与家园海底（m）的宽 × 高 × 深。按现行 GLB 顶点生成，不复制玩法字段；升级单带现行尺寸，候选构建与验收另给测量结果。 | 20 件 GLB 与 manifest 全量对账；13 项总控测试通过；双耳杯 v002 候选实导出，家园隔离专项 551/0，均 exit 0。不改现有模型、碰撞、关卡或存档。[口径与验证](../../development/2026-12-06_collectibles.md#2026-12-06--逐件尺寸标注)。 |

补充 R13/R17 尺度证据：[地球仪与角色同尺度图](../../development/2026-12-06_collectibles.md#2026-12-07--地球仪与角色同尺度图)。同一正交机位核对原模型、家园海底版及默认角色站姿，未修改任何正式资源。

## 2026-12-07 · 房间同尺寸与可转地球仪

| 对应设计条款 | 当前实施状态 | 证据与边界 |
|---|---|---|
| SEA-KEEPSAKE-R18 | 海底发现、装饰预览、确认实体与读档恢复共用 `ItemDB.collectible_display_span`；房间不再使用原模型尺寸。矮柜台面按放大包络判定，放不下时提示改放地面。 | `room-decoration` 99/0、`room-decoration-restart` 9/0；覆盖实体实际最长边等于配置展示尺寸、柜面拒绝并保留库存、第二块地板提交与读档同尺寸。`home-seabed-keepsakes` 仍按同一尺寸通过。 |
| SEA-KEEPSAKE-R19 | 地球仪升到单件 v002：`globe_Rotor_Matte` 独立网格，包装带转子元数据；房间内「转动地球仪」只转球体，底座/半环/刚体不动，Tween 一圈后归零。破损款无入口。 | `collectibles.py check` 全表通过（含转子节点、球心与 72 步扫掠包络）；`keepsakes` 覆盖转子网格独立、只有球体转动、绕登记球心、破损无入口。v001 保留回滚。 |

## 2026-12-09 · 现行设计、包裹和底座承接及资料网页

以 [独立设计 r3](spec.md#collectible-reference) 为现行规则入口；[资料网页](../../../../sea-work/outputs/collectibles/collectibles.html) 由 [制作总控](../../../scripts/collectibles.py) 的 `report` 生成。以下 R20/R21 承接已有实现与历史证据，不计为今日重跑游戏；R22 为本轮资料关联专项。

| 对应设计条款 | 当前实施状态 | 证据与边界 |
|---|---|---|
| SEA-KEEPSAKE-R20 | `DiveSession._collect_keepsake` 先查 8 格包裹，再调用既有收藏品入包事务；`discard_bag_entry` 扣库存、更新包裹及尝试生成同品相海底落物；缺氧由 `_apply_air_penalty` 结算。自然槽与定点收取标记保持独立。 | [潜水包裹与自动上浮交付](../../development/2026-12-07_dive_bag_and_room_pedestal.md) 记录容量、丢弃、缺氧与家园拾取回归。现有 HUD 丢弃先扣库存，`spawn_discard` 失败时的原子回退仍待实装和专项；不将材料丢弃或缺氧样例当作收藏品逐件可拾回的实证。 |
| SEA-KEEPSAKE-R21 | `ItemDB.collectible_supports` 读取 `supports_place`，问号盒、饼干铁盒已登记。房间承托计算及底座占用保护由 Room 与 KeepsakeService 实现；房间物体使用阻挡层，尺寸不随房间缩放。 | [房间 R24–R25 账本](../room/ledger.md#room-decoration-block-pedestal-ledger)；既有隔离与实窗验证了单层底座、实体阻挡、先收上层。当前 `_space_layer` 按 room 上下文设置阻挡，散落物与陈设细分、多层及全部摆位仍待核验。 |
| SEA-KEEPSAKE-R22 | GDD、文档入口、独立规范及账本均链接默认离线网页；生成器提供主文档、稳定设计章节、账本、配置总表、items 分账本及制作记录反链。新增底座筛选/标记、单件能力和转子登记展示。 | 2026-12-09，基线 HEAD `be00d554` 加本地工作区，`python3 -B -m unittest tests.tooling.test_collectibles` 14 项通过、exit 0；`collectibles.py report` exit 0，生成 20 件；链接、锚点、数据标签与缺失文档拒绝已核验。非游戏玩法重验，不改正式场景、物品数据或玩家档。 |

[本轮记录](../../development/2026-12-06_collectibles.md#collectibles-reference-update)。整体仍为 `implemented`，不因文档和工具测试通过升级为完全验收。

## 2026-12-16 · 固定点与每日收藏品共用分区

| 对应设计条款 | 当前实施状态 | 证据与边界 |
|---|---|---|
| SEA-KEEPSAKE-R23 | `DiveKeepsakes` 每图先预留固定点，再按原随机流依次尝试每日槽；已取槽参与预留但不出实体。保留 20 件固定品相与 6/6/8 编辑组，8 件室内、12 件街面。玩家抛出物与丢弃物不计入分区，不改存读和库存。 | `dive-pickup-spacing` 303 项，家园初潜 9、取一件后同日 8 且余者不换点、次日 8 件按新日重排；十图峰值均为 2。`home-seabed-keepsakes` / `visual-home-seabed-keepsakes` 541 / 579 项，`keepsakes` 653 项，均 exit 0。固定收藏品最远往返含预留 85.98 秒，预算 87.7 秒。见[分布与实机拾取](../../development/2026-12-16_dive_pickup_spacing.md)。 |

## 2026-12-16 · 整理台修理与个人落物

| 对应设计条款 | 本版实施状态 | 证据 |
|---|---|---|
| SEA-KEEPSAKE-R24 | `KeepsakeRepairService` 复用背包交换。正式 20 款 × 两档诊断和用料，公用壶不拿私人原壶。`room_item_placed` 只在室内摆放成功后发出；手持原件修好不留残影。 | `keepsake-repair` 382/0；`keepsakes` 768/0；制作工具 15/0。[本次离线资料](../../../../sea-work/sea-loop-1216/repair.html)。本轮退出 0；[验证记录](../../development/2026-12-16_keepsake_story.md#checks)（`8851844a` + 工作区）。 |

```ledger-update
{
  "feature_id": "SEA-KEEPSAKE",
  "from_status": "implemented",
  "status": "implemented",
  "verification": [
    "keepsake-repair",
    "keepsake-gifts"
  ]
}
```


## 2026-12-16 · 潮汐通信与第一畦菜

| 对应设计条款 | 本版实施 | 验证入口 |
|---|---|---|
| SEA-KEEPSAKE-R25 | 未加新收藏品。灯伯成交和七点收据均可发陈设信；旧物修后去向仍核验完整 ID，完好件另认当面成交和摆放。 | `keepsake-buyer`, `keepsake-repair`, `keepsakes`, `home-seabed-keepsakes` |

[实录、退出码、失败复测及未测范围](../../development/2026-12-16_tide_post.md#checks)。仅承接上述增量。

```ledger-update
{
  "feature_id": "SEA-KEEPSAKE",
  "from_status": "implemented",
  "status": "implemented",
  "verification": [
    "keepsake-buyer",
    "keepsake-repair",
    "keepsakes",
    "home-seabed-keepsakes"
  ]
}
```
