# 2026-12-19 三大系统设计文档梳理

## 交付

按用户要求，把游戏当前的三个大系统按「玩家实际玩到的整体」重新梳理成系统级设计文档，放在 `docs/systems/`，并从 `docs/README.md` 入口链接：

- [系统总览](../systems/README.md)：三个系统的一句话定位、主承载 FeatureID、当前状态、共同约束，以及与功能文档/账本的权威顺序（本目录是导读，不新增条款）。
- [潜水系统](../systems/diving.md)：边界与所有者、选图格表、切图事务与黑幕、入水表现、3C、氧气/装备/危险/电包/返航规则、内容与奖励、HUD、存档字段、跨系统交接、结构性问题。
- [家园牧场系统](../systems/ranch.md)：种植与作物（6 品种、起始六块培养土、换天水位线、营养泥）、渔场（成本/产鱼/收获/存档/实体）、设施（目录与默认范围现状）、顶层牧场（v014、八处修复 + 落装、会话内存进度、缺玩法规则）、存档、交接、结构性问题。
- [建造系统](../systems/building.md)：海上自由建造（5 m 套件 + 旧 2.8 m 套件、放置/搬移/拆回、起始布局、体力）、固定建筑升级（`ConstructionService`、默认范围只余木屋一条线）、木屋五阶扩建（Lv.1–3 开放，Lv.4/5 规划）、建造与落装表现、存档、交接、结构性问题。

## 梳理中核对到的实现事实与差异（未改代码）

- 文档仅是系统级汇总；未修改任何源码、条款或账本。静态门禁 `check_feature_contracts.py`、`check_architecture.py`、`check_placed_positions.py` 保持 PASS。
- 为核对现状实跑了一组专项（隔离用户数据，`sea-work/verification/`）：
  - PASS：`farm-day-change`、`fishery-production`、`building-join`、`rooftop-ranch`、`rooftop-ranch-safety`、`rooftop-house-repair`、`home-upgrade`、`home-upgrade-restart`、`workshop-dock`、`building-5m-rules`、`building-save-compat`、`farming`、`crops`。
  - FAIL（旧夹具/旧接口与制造区改版后现状不一致）：`initial-planters`（断言旧固定六格 `platform_plot`，8 项失败）、`walk-on-planters`（同因）、`fishery`（脚本访问已删除的 `main._reach_cache`，超时 exit 124）、`building-integration`（4 项失败）。这些旧专项已被 `workshop-dock` 等新版专项取代，但仍在账本 verification 列表中。
- 记入各系统文档「待收口」的主要差异：
  1. SEA-DIVE 条款 R29–R31 重号；`dive_session.gd` 直接 `get_node("Economy").ticking` 绕开注入端口；`diving/states/*` 已不被控制器引用。
  2. 顶层牧场没有独立功能文档/账本；八处修复与落装的进度只在会话内存，读档回到破损态；温室/水塔/风车无消耗产出规则。
  3. 设施在默认范围：建造计划页与建造牌隐藏、`_on_build_facility` 直接返回、`has_greenhouse` 恒为 false，而仓库存取由 `Scope.minimal()` 短路开放。
  4. 自建建造 `pay` 端口注入 `Economy.inventory.pay`（仅背包），固定施工走 `construction_pay`（背包+仓库合并），与 `main_story.md`「建造付款先用背包再用保管仓库」的笼统表述不一致。
  5. `SEA-BUILDING-R30` 的计数（35 定义 / 22 可见）落后于加入制造区码头后的 36 定义 / 23 可见。

## 二次调整：潜水文档按四个框架重组

按用户要求，`docs/systems/diving.md` 从原先的「入口→流程→数据→交接」叙述结构重组为四个大框架：① 水下基本操作与潜水规则；② 收集品收集与分布；③ 水下捕鱼系统；④ 水下区域规划、内容分布与水下环境影响（含大鱼 Boss 现状与珊瑚鲸鳐保留资产）。`docs/systems/README.md` 的潜水条目同步更新。只改系统级导读文档，未改条款、账本、代码或场景；契约检查仍 PASS。
