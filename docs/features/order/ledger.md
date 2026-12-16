# SEA-ORDER · 交易与订单 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-order) · [功能文档](spec.md)

## 登记头

以下为本功能状态的唯一编辑源；主文档状态摘要与机器索引由工具读取本页汇总。`partial` 不代表失败，`planned` 不代表已有实现。

```json
{
  "feature_id": "SEA-ORDER",
  "status": "partial",
  "owner": "OrderBoard / 注入式交易展示",
  "code_paths": [
    "godot/src/orders",
    "godot/assets/data/orders.json",
    "godot/assets/data/trade_board.json"
  ],
  "verification": [
    "first-days",
    "pocket-services",
    "management",
    "modules",
    "framework-integration",
    "minimum-loop",
    "visual-plot-shipping",
    "visual-pocket-services",
    "visual-home-lighting",
    "sea-supply"
  ]
}
```

## 设计承接与实施条目

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-ORDER-R01 | 本轮实现；正式最小范围与独立专项验证 | [本轮交付](../../development/2026-10-27_minimum_loop_and_title.md) |
| SEA-ORDER-R02 | 背包整笔扣货及奖励试装规则保留；modules/management通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-ORDER-R03 | 单次交付与补位快照；selftest/management通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-ORDER-R04 | 保留原规划历史身份；本次未改订单玩法数值 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-ORDER-R05 | 已实现并专项核验 | [框架交付记录](../../development/2026-10-27_modular_framework.md)；[模块接口约定](../../architecture/module_contracts.md) |
| SEA-ORDER-R06 | 已实现并专项核验 | [边界补强记录](../../development/2026-10-27_framework_boundary_hardening.md) |
| SEA-ORDER-R07 | 本轮实现；正式最小范围与独立专项验证 | [本轮交付](../../development/2026-10-27_minimum_loop_and_title.md) |
| SEA-ORDER-R08 | 本轮实现；正式最小范围与独立专项验证 | [本轮交付](../../development/2026-10-27_minimum_loop_and_title.md) |
| SEA-ORDER-R09 | 已实现，场景点击与存读专项验证 | [本轮证据](../../development/2026-10-27_plot_shipping_loop.md) |

## 资源与调用入口

- [godot/src/orders](../../../godot/src/orders)
- [godot/assets/data/orders.json](../../../godot/assets/data/orders.json)
- [godot/assets/data/trade_board.json](../../../godot/assets/data/trade_board.json)

资产记录见 [资产总入口](../../../assets/registry/README.md)。共用资产按 AssetID 引用；未取得生产 AssetID 的旧运行资源通过路径定位并标注补登，不自动认定正式资产验收完成。

## 当前接口清单

configure / fulfill / reroll / tick / to_dict / from_dict；changed、fulfilled；orders.slots 保留订单和补位剩余时间。

[模块接口约定](../../architecture/module_contracts.md) 给出跨功能依赖、状态机和持久化契约；兼容字段仅供已有调试工具，不作为新增业务写入口。

## 验证记录

当前入口：`python3 scripts/run_verification.py management selftest modules framework-integration`。

2026-10-23 历史实测结果见 [工程拆分记录](../../development/2026-10-23_feature_split.md)，该记录标明每项测试、退出码、日志与未执行项。历史验证不自动升级为本次通过。与本功能目标相关但未被现有测试覆盖的条款仍保持待核验。

- 2026-10-23 验证：主文档、条款承接、路径与资产结构检查通过。 核心专项 management、selftest、modules 本轮均退出 0；测试覆盖范围以[验证摘要](../../development/2026-10-23_verification_summary.json)为准。

## 遗留与下一步

订单规则保持纯端口注入；TradeBoard 注入 Orders，OrderPanel 注入 Inventory。额外交易品类和商人实体尚未扩展。

## 变更记录

- 2026-10-23：从主文档和现有工程建立本功能独立文档、账本与代码入口；目标设计完整保留，未修改玩法数值。

## 2026-10-27 模块框架落地

订单规则保持纯端口注入；TradeBoard 注入 Orders，OrderPanel 注入 Inventory。额外交易品类和商人实体尚未扩展。

新增条款 SEA-ORDER-R05 已接入独立文件和公开接口。本次结果见 [框架交付记录](../../development/2026-10-27_modular_framework.md)；此前审计是历史观测，已修复项以本次实测为准，未覆盖目标保持原状态。

## 2026-10-27 查询与恢复边界补强

交易牌、面板与样式适配器已接查询；modules 验证返回副本和越界。

[本轮实测记录](../../development/2026-10-27_framework_boundary_hardening.md)。

## 2026-10-27 当前最小循环与开始画面

本节及本轮修改条款优先于下方保留的历史范围。默认发布配置只开放家园生活循环；旧全功能验证须显式 `--full-world`，不能代替最小版本验收。接口、迁移及实测见[交付记录](../../development/2026-10-27_minimum_loop_and_title.md)。

2026-10-27 场景点击循环：07:00收货、瓶盖、木土种植格及码头出货箱；[本轮记录](../../development/2026-10-27_plot_shipping_loop.md)。

## 2026-10-28 服务界面补齐

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-ORDER-R10 | 已实现；真实GUI存取、商店购买与三分辨率专项 | [实测记录](../../development/2026-10-28_service_pockets.md) |

DailyShipping.query新增capacity/slots_used只读字段；存档结构、结算时刻与售价保持不变。

2026-10-28 恢复验收（request ID `21726f14-a5f7-438f-9db2-83ed622dd271`）：当前源码重新通过服务口袋、实体出货箱全流程、场景气泡三项真实渲染专项及最小循环/模块检查；完整世界3项可行走面失败单列，不签署全工程通过。见[本轮记录](../../development/2026-10-28_service_pockets.md)与[机器证据](../../development/2026-10-28_service_pockets.json)。

## 2026-10-28 家园箱子与夜灯修复

SEA-ORDER-R09/R10：稳定出货箱模型与交互同锚点；当前实体点击专项及出货、取回、07:00结算流程通过。

[交付记录](../../development/2026-10-28_home_lighting_recovery.md)。

## 2026-10-29 家园建造接入

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-ORDER-R11 | 已实现；相关专项通过，详细范围以交付记录为准 | [本轮交付](../../development/2026-10-28_building_delivery.md) |

## 2026-10-31 海上补给站入口

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-ORDER-R12 | 已实现；补给站不新增商品表与数值，入口直接开既有商店页（种子走 `Farm.buy_seed`、土壤走 `MaterialShop`），浮店不提供保管仓库与出货箱。 | `sea-supply` 专项断言打开的是 `shop` 页而非新界面；[接入记录](../../development/2026-10-31_sea_supply_station.md) |

## 2026-11-14 B2 订单提交窗口承接

承接SEA-ORDER-R02/R03/R05/R06（S15/S16）：fulfill在owner busy内用正式Inventory.exchange合并扣货和coins/bonus，成功后写refill槽再发布changed/fulfilled，失败整笔拒绝；reroll/reset/from_dict/tick补位以及表/随机种子修改受同一owner重入保护，不让同步回调覆盖新slots。Economy聚合Orders.is_busy进入保存门禁；报价/长期订单范围不变，不自动吃仓库。

无exchange的历史测试give分支仍保留，transaction_begin/end仅声明未正式消费，不能据字段存在声称新增事务协议。b2-transactions103/0含fulfilled/changed/offered异命令重入、正常恢复/免费换单，modules101/0、framework-modules52/0 PASS/exit0；不等于默认范围开放长期订单。登记头partial不变；[B2主记录与未决](../../development/2026-11-13_engine_deep_audit.md#b2-业务事务与空间修复最终回填2026-11-14)。

### B2 最终状态（2026-11-14）· [主记录](../../development/2026-11-13_engine_deep_audit.md#b2-最后复测与签署范围2026-11-14)
- 005436 transactions103/0、005741 framework52/0均PASS/exit0；仅承接订单整笔提交、事件发布期异命令重入及恢复的已覆盖链路。
- 不扩大长期订单开放范围，不把声明端口计作正式接线；全库契约仍失败，全selftest及并发写未签，登记头partial不变，冻结证据见主记录。

## 2026-12-09 收藏品出货承接

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-ORDER-R13 | 已接入既有 DailyShipping：三品相独立出货、原 ID 存取与快照，单价取 ItemDB，07:00 结算逻辑和 v1 wire 不变。HUD 复用资格，服务气泡显示出货单价；不引入商店。 | `b2-transactions` 165/0、`save-boundaries` 190/0、`pocket-services` 57/0，均 exit 0；真实渲染未执行，`minimum-loop` 被现有场景接口缺失阻断，详见下方。 |

- 隔离证据：`sea-work/verification/20261209-171014-collectible-shipping-3c10ce/report.json`（交易、存档）；`sea-work/verification/20261209-171139-collectible-shipping-integration-367cfd/report.json`（界面复测）。覆盖全部已登记收藏品三品相的资格及倍率、代表物品放入/取回/包满拒绝、06:59 前不付款、07:00 清货与历史收据、恢复后同晨不重复付款、合法与非法出货档；界面专项通过选择/按钮事件验证品相单价、待收金额和存取。
- 首次新增界面鼠标断言 54/10、exit 1；改用明确格选择与按钮事件后 57/0、exit 0。未签收藏品真实鼠标命中与视觉布局；原有鱼/作物/仓储鼠标断言继续通过。`minimum-loop` 在 `test_minimum_loop.gd:45` 调用不存在的 `main.plan_route_to` 后超时，exit 124；不属于本条已通过的证据，也未修改其他功能。无预期故障豁免。登记头 partial 不变；只读 `check_feature_contracts.py` exit 1（23 issues，运行资源哈希漂移及派生索引待同步，无新增条款承接报错）；主文档/派生索引、资源哈希由主线程统一处理。

## 2026-12-13 · 当天早起出货

| 对应设计条款 | 当前实施状态 | 实测入口 |
|---|---|---|
| SEA-ORDER-R14 | 正式出货箱与手账统一为每天 07:00。生菜路线实测为第 4 天 06:00 收 2 份、装 1 份，07:00 加 6 瓶盖；重复通知不多付。番茄种子由 SEA-GOAL 监听首笔非零收据后赠送，未改售价和订单端口。 | `first-days`、`pocket-services`、`visual-pocket-services` |

[隔离报告、实拍、失败修复与未测范围](../../development/2026-12-13_homecoming.md)。仅承接本轮条款，不升级整个功能的验收状态。

## 2026-12-14 · 问好之后

承接 SEA-ORDER-R12/R14。补给入口复用 ShopPanel 和 ShopService，旧键由真实目录解析。捎信与 NPC 材料请求不写订单，不引入新账或更改 07:00 出货。`pocket-services` 57/0、`first-days` 185/0、`shop-rules` 252/0。

[本轮实现、实际报告与未测范围](../../development/2026-12-14_neighbors.md)

## 2026-12-16 · 以成交收据记下旧物去向

| 对应设计条款 | 本版实施状态 | 证据 |
|---|---|---|
| SEA-ORDER-R15 | `DailyShipping.settled` 继续由原服务发出，手记只读 `income/items`，验证同晨重复观察、撤回、完好件与修后件分开。 | `keepsake-repair` 382/0、`first-days` 185/0；实录卖完好双耳杯 +24，茶壶仍为赠礼。本轮退出 0；[验证记录](../../development/2026-12-16_keepsake_story.md#checks)（`8851844a` + 工作区）。 |


## 2026-12-16 · 潮汐通信与第一畦菜

| 对应设计条款 | 本版实施 | 验证入口 |
|---|---|---|
| SEA-ORDER-R16 | 两入口均调 TidePost.act，Inventory.exchange 整笔交换，满包、重复及同步重入拒绝。灯伯当面付款不进入七点结算。 | `tide-post`, `keepsake-buyer` |

[实录、退出码、失败复测及未测范围](../../development/2026-12-16_tide_post.md#checks)。仅承接上述增量。

```ledger-update
{
  "feature_id": "SEA-ORDER",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "tide-post",
    "keepsake-buyer"
  ]
}
```
