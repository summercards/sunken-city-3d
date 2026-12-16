# SEA-GOAL · 小目标追踪与引导 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-goal) · [功能文档](spec.md)

## 登记头

以下为本功能状态的唯一编辑源；主文档状态摘要与机器索引由工具读取本页汇总。`partial` 不代表失败，`planned` 不代表已有实现。

```json
{
  "feature_id": "SEA-GOAL",
  "status": "partial",
  "owner": "GoalService / FirstDays / HUD 展示",
  "code_paths": [
    "godot/src/goals/goal_service.gd",
    "godot/src/goals/first_days.gd",
    "godot/src/goals/first_days_note.gd",
    "godot/src/goals/return_ticket.gd",
    "godot/src/ui/neighbor_guide.gd",
    "godot/src/ui/hud.gd"
  ],
  "verification": [
    "management",
    "framework-integration",
    "return-ticket",
    "visual-return-ticket",
    "first-days",
    "visual-formal-surface-handoff"
  ]
}
```

## 设计承接与实施条目

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-GOAL-R01 | GoalService保存追踪选择，HUD显示材料；management通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-GOAL-R02 | 独立查询推荐与tracked_goal快照；经营/存档专项通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-GOAL-R03 | 完整首局教学和真人20分钟节奏仍待验收 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-GOAL-R04 | 已实现并专项核验 | [框架交付记录](../../development/2026-10-27_modular_framework.md)；[模块接口约定](../../architecture/module_contracts.md) |

## 资源与调用入口

- [godot/src/goals/goal_service.gd](../../../godot/src/goals/goal_service.gd)
- [godot/src/ui/hud.gd](../../../godot/src/ui/hud.gd)

资产记录见 [资产总入口](../../../assets/registry/README.md)。共用资产按 AssetID 引用；未取得生产 AssetID 的旧运行资源通过路径定位并标注补登，不自动认定正式资产验收完成。

## 当前接口清单

track_goal / goal_info / goal_complete / to_dict / from_dict；resources_changed。

[模块接口约定](../../architecture/module_contracts.md) 给出跨功能依赖、状态机和持久化契约；兼容字段仅供已有调试工具，不作为新增业务写入口。

## 验证记录

当前入口：`python3 scripts/run_verification.py management framework-integration`。

2026-10-23 历史实测结果见 [工程拆分记录](../../development/2026-10-23_feature_split.md)，该记录标明每项测试、退出码、日志与未执行项。历史验证不自动升级为本次通过。与本功能目标相关但未被现有测试覆盖的条款仍保持待核验。

- 2026-10-23 验证：主文档、条款承接、路径与资产结构检查通过。 核心专项 management 本轮均退出 0；测试覆盖范围以[验证摘要](../../development/2026-10-23_verification_summary.json)为准。

## 遗留与下一步

目标规则已移入 GoalService，查询建筑、设施与船级端口；已有小目标仍不等于完整首局教学。

## 变更记录

- 2026-10-23：从主文档和现有工程建立本功能独立文档、账本与代码入口；目标设计完整保留，未修改玩法数值。

## 2026-10-27 模块框架落地

目标规则已移入 GoalService，查询建筑、设施与船级端口；已有小目标仍不等于完整首局教学。

新增条款 SEA-GOAL-R04 已接入独立文件和公开接口。本次结果见 [框架交付记录](../../development/2026-10-27_modular_framework.md)；此前审计是历史观测，已修复项以本次实测为准，未覆盖目标保持原状态。

## 2026-11-14 B3 查询副本承接

`GoalService.goal_info`对设施、船级和施工成本返回递归副本，外部修改不污染下一次展示或权威支付；`b3-goal-query-copy`、`management`、`framework-integration`均exit0。完整首局教学、全局契约和其它目标条款仍未签，登记头partial保持。

## 2026-12-13 · 不占建设追踪位的首程

| 对应设计条款 | 当前实施状态 | 实测入口 |
|---|---|---|
| SEA-GOAL-R05 | `FirstDays.suggestion` 读当前地点、船态、日程、格子与库存。`FirstDaysNote` 单独计时，普通提示 9 秒，前四天有效。已实测未播种先下潜、上浮返岸、清晨出门建议和留一棵做生菜卷；不扣食材。 | `first-days`、`visual-formal-surface-handoff` |
| SEA-GOAL-R06 | `mark` 记录成功事件，`deliver` 经注入的 `Inventory.add_all` 原子交付。三项分别为浇水得蓝星花种子 ×1、首次海上木料额外木板 ×2、首笔非零出货得番茄种子 ×1。满包跨日重试、重入、读回不重复；不修改 `tracked_goal`。 | `first-days`：第 4 天 07:00 一份生菜 +6 瓶盖 |

[隔离报告、实拍、失败修复与未测范围](../../development/2026-12-13_homecoming.md)。仅承接本轮条款，不升级整个功能的验收状态。

## 2026-12-14 · 外婆的船票

| 对应设计条款 | 实施与边界 | 证据 |
|---|---|---|
| SEA-GOAL-R07 | `ReturnTicket` 只读交谈日期与咖啡师完成事件，推导已问候数、下一位、回忆与尾声。临时便笺在业务空闲时显示，让出补给和气泡；不改 `tracked_goal`。 | 乱序、第五天、两次读档；`return-ticket` 239/0；[记录](../../development/2026-12-14_morning.md) |
| SEA-GOAL-R08 | `Main` 按岸/船状态查询当前落脚点、目的地 BoatPark、邻居或真实吧凳 Stand；霓虹花园两人都指向实际角色，不指向淹没的浮台。 | `visual-return-ticket` 268/0；泊位和设施分段另验；[记录](../../development/2026-12-14_morning.md) |

## 2026-12-14 · 问好之后

| 条款 ID | 实施与实测 |
|---|---|
| SEA-GOAL-R09 | `ReturnTicket` 查询已问候状态、身份、节目和两组信使。不提前透露故事。`return-ticket` 239/0、`visual-return-ticket` 268/0、`npc-visits` 658/0。旧档不补票、不另存名单。 |

[本轮实现、实际报告与未测范围](../../development/2026-12-14_neighbors.md)

## 2026-12-14 · 居民交谈：只列当前回应

| 条款 ID | 实施与实测 |
|---|---|
| SEA-GOAL-R10 | `ReturnTicket` 在已问候卡片分行提示停船按键、找谁聊聊与给谁捎信，仍由居民判断双方初见。船老大与豆豆两条路线见 `npc-visits` 736/0、`visual-npc-visits` 682/0；`return-ticket` 239/0、`visual-return-ticket` 268/0。 |

[交谈流程、复拍与验收范围](../../development/2026-12-14_resident_chat.md)

## 2026-12-16 · 八人船票与独立手记

| 对应设计条款 | 本版实施状态 | 证据 |
|---|---|---|
| SEA-GOAL-R11 | `ReturnTicket.snapshot` 接受旧档开启和咖啡屋完成事实，邻居仍为八人。首程档总目录第五张船票、第六张手记，旧档未开启时第五张是邀请。 | `return-ticket` 239/0、`first-days` 185/0、`ninth-picture` 32/0。本轮退出 0；[验证记录](../../development/2026-12-16_keepsake_story.md#checks)（`8851844a` + 工作区）。 |


## 2026-12-16 · 潮汐通信与第一畦菜

| 对应设计条款 | 本版实施 | 验证入口 |
|---|---|---|
| SEA-GOAL-R12 | 首屏未播种也能进笔记。首单不算七点出货，八人问候仍独立。 | `return-ticket`, `first-days`, `tide-post` |

[实录、退出码、失败复测及未测范围](../../development/2026-12-16_tide_post.md#checks)。仅承接上述增量。

```ledger-update
{
  "feature_id": "SEA-GOAL",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "return-ticket",
    "first-days",
    "tide-post"
  ]
}
```
