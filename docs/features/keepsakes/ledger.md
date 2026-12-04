# SEA-KEEPSAKE · 海底纪念品 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-keepsake) · [功能文档](spec.md)

## 登记头

本登记头是功能状态的编辑源。`implemented` 表示正式玩法和专项已验证，未覆盖的逐地图路线、设备性能及退出警告见交付记录。

```json
{
  "feature_id": "SEA-KEEPSAKE",
  "status": "implemented",
  "owner": "Keepsakes / Main 与 DiveSession 装配 / Inventory 结算",
  "code_paths": [
    "godot/src/keepsakes",
    "godot/src/inventory/item_db.gd",
    "godot/assets/data/items.json",
    "godot/scenes/components/items/keepsakes/v001",
    "godot/tests/test_keepsakes.gd",
    "godot/scenes/underwater/sunroom_region.tscn",
    "godot/scenes/underwater/sunroom_region/keepsake_layout.tscn",
    "godot/tests/test_home_seabed_keepsakes.gd"
  ],
  "verification": [
    "keepsakes",
    "visual-keepsakes",
    "home-seabed-keepsakes",
    "visual-home-seabed-keepsakes"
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
