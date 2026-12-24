# SEA-QUEST · 任务成就与区域复兴 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-quest) · [功能文档](spec.md)

## 登记头

以下为本功能状态的唯一编辑源；主文档状态摘要与机器索引由工具读取本页汇总。`partial` 不代表失败，`planned` 不代表已有实现。

```json
{
  "feature_id": "SEA-QUEST",
  "status": "planned",
  "owner": "规划：QuestService",
  "code_paths": [],
  "verification": []
}
```

## 设计承接与实施条目

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-QUEST-R01 | 规划待实现 | 当前代码入口与本轮验证记录；不以历史通过签署本条完成 |
| SEA-QUEST-R02 | 规划待实现 | 当前代码入口与本轮验证记录；不以历史通过签署本条完成 |
| SEA-QUEST-R03 | 规划待实现 | 当前代码入口与本轮验证记录；不以历史通过签署本条完成 |

## 资源与调用入口

- 尚无正式实现；不创建空实现冒充完成。

资产记录见 [资产总入口](../../../assets/registry/README.md)。共用资产按 AssetID 引用；未取得生产 AssetID 的旧运行资源通过路径定位并标注补登，不自动认定正式资产验收完成。

## 当前接口清单

以下是拆分时的代码事实快照，便于定位公开命令、查询和事件；不等于允许直接访问所有内部字段。变更接口时同步本页与功能文档。

规划功能尚无正式接口实现。

## 验证记录

入口：尚无专项实现；先完成设计和测试入口，再进入实现阶段。。

本轮实测结果统一见 [工程拆分记录](../../development/2026-10-23_feature_split.md)，该记录标明每项测试、退出码、日志与未执行项。历史验证不自动升级为本次通过。与本功能目标相关但未被现有测试覆盖的条款仍保持待核验。

- 2026-10-23 验证：主文档、条款承接、路径与资产结构检查通过。 尚无本功能独立运行验收，不将结构通过视为玩法完成。

## 遗留与下一步

已有小目标不等于章节任务和成就系统；未开始实现。

## 变更记录

- 2026-10-23：从主文档和现有工程建立本功能独立文档、账本与代码入口；目标设计完整保留，未修改玩法数值。

## 2026-12-16 · 第一卷《外婆的船票》剧情稿 v0.1

新增[唯一剧情正文](main_story.md)与[核对记录](../../development/2026-12-16_main_story.md)。本次为设计交付，登记头保持 `planned`；现行首程、船票、居民故事与住宅服务不是章节系统的运行证据。

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-QUEST-R04 | 已写现行路线及章序，章节引导待实现 | [功能开放条件](main_story.md#unlocks)；分别验证先种、先潜、先见人，四日后船票仍可独立读完 |
| SEA-QUEST-R05 | 已写检查、修理和去向分支，玩法待实现 | [MS-03](main_story.md#ms-03) 至 [MS-05](main_story.md#ms-05)；缺料、取消、收据、重复提交及不赠礼路径待实测 |
| SEA-QUEST-R06 | 已写七人认礼与关系衔接，待接入 | [认礼样稿](main_story.md#keepsakes)；待验收收件人、原礼额、亲近上下限、剧情未读与回访 |
| SEA-QUEST-R07 | 已写扩屋桥段与回信，待实现 | [MS-06](main_story.md#ms-06)、[MS-09](main_story.md#ms-09)；待验证先扩屋、只修梯、重读和旧档恢复不重复结算 |

## 2026-12-16 · 第一卷 v0.2 实装｜第九幅画

本节承接上版设计，不改历史。当前入口 `N → 总目录 → 第九幅画`，`NinthPicture` 只记录经历，实际物品与亲近由各自服务写入。根 v4 可选模块、读档互斥和前置事实见[规范](spec.md)。本功能为 `partial`；R01、通用任务与成就、区域复兴及 MS-07/08 补写演出仍未完成。

| 对应设计条款 | 本版实施状态 | 本版证据 |
|---|---|---|
| SEA-QUEST-R02 | 已接入返航、修理、陈设、收据、赠礼、进屋和登梯事件，不代扣库存或推进工单。 | `keepsakes` 768/0、`ninth-picture` 32/0 |
| SEA-QUEST-R03 | 本卷不另发奖励；原首程补给独立，旧档自愿开启，恢复不重付、不重发。通用奖励尚未实现。 | `first-days` 185/0、`save-boundaries` 190/0 |
| SEA-QUEST-R04 | 首程及八幅留言独立保留，日序不锁章节，手记不覆盖原建设目标。 | `return-ticket` 239/0；实录从 2/8 到 8/8 |
| SEA-QUEST-R05 | 按实际品相记首次有效去向；修理核料、公用壶、保留、陈设、出售与赠礼已接通。 | `keepsake-repair` 382/0、`ninth-picture` 32/0、`seabed-materials` 106/0 |
| SEA-QUEST-R06 | 七人认礼、重复与回访接原额度和实际收件人，阿汐只接回信。 | `keepsake-gifts` 235/0、`npc-integration` 958/0 |
| SEA-QUEST-R07 | 已扩屋实际进门、修梯后亲自登楼两条路线；三选一、晚点再写、取消与重读。 | `ninth-picture-seed` 56/0、`ninth-picture-restart` 12/0、`coffehouse-gameplay` 165/0 |

2026-12-16 19:07–19:20 启动各批，`8851844a` + 工作区。以上有效批次均退出 0，另有 `visual-keepsake-story-video` 实窗 282/0、退出 0。[实录与完整记录](../../development/2026-12-16_keepsake_story.md) · [剧情正文 v0.2](main_story.md)

```ledger-update
{
  "feature_id": "SEA-QUEST",
  "from_status": "planned",
  "status": "partial",
  "owner": "NinthPicture / 第一卷手记（Main 装配）",
  "code_paths": [
    "godot/src/goals/ninth_picture.gd",
    "godot/src/goals/return_ticket.gd",
    "godot/src/ui/notebook_data.gd",
    "godot/src/bootstrap/main.gd"
  ],
  "verification": [
    "ninth-picture",
    "ninth-picture-seed",
    "ninth-picture-restart",
    "return-ticket",
    "keepsake-repair",
    "keepsake-gifts",
    "visual-keepsake-story-video"
  ]
}
```


## 2026-12-16 · 潮汐通信与第一畦菜

| 对应设计条款 | 本版实施 | 验证入口 |
|---|---|---|
| SEA-QUEST-R08 | TidePost 独占投递顺序、首单、装备与首次成交等状态；Main 装配。第九幅画允许天然完好件当面出售或摆放记去向，不写假修理。 | `tide-post`, `keepsake-buyer`, `ninth-picture`, `visual-tide-post-video` |

[实录、退出码、失败复测及未测范围](../../development/2026-12-16_tide_post.md#checks)。仅承接上述增量。

```ledger-update
{
  "feature_id": "SEA-QUEST",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "tide-post",
    "keepsake-buyer",
    "ninth-picture",
    "visual-tide-post-video"
  ],
  "owner": "TidePost / 生活来信与首单、NinthPicture / 第一卷手记（Main 装配）",
  "code_paths": [
    "godot/src/goals/tide_post.gd"
  ]
}
```

<a id="journey-unlock-ledger-20261218"></a>
## 2026-12-18 · 主线随行解锁

| 对应设计条款 | 本版实施 | 验证入口 |
|---|---|---|
| SEA-QUEST-R09 | `JourneyProgress` 独占解锁集合：默认既有旅程/旧档全部已解锁；新旅程建档成功时重置为未解锁，按 NPC 首次问候与潮汐通信来信解锁；`Main` 接线事件与入口拦截，入口置灰并给出线索；测试页一键 `grant_all()`。| `journey`, `test-tools`, `first-days`, `tide-post`, `return-ticket`, `onboarding`, `ninth-picture` |

[交付记录](../../development/2026-12-18_journey_unlock.md)

```ledger-update
{
  "feature_id": "SEA-QUEST",
  "from_status": "partial",
  "status": "partial",
  "owner": "JourneyProgress / 主线随行解锁、TidePost / 生活来信与首单、NinthPicture / 第一卷手记（Main 装配）",
  "code_paths": [
    "godot/src/goals/journey_progress.gd",
    "godot/tests/test_journey_progress.gd"
  ],
  "verification": [
    "journey"
  ]
}
```

<a id="journey-unlock-tasks-ledger-20261218"></a>
## 2026-12-18 · 未解锁入口隐藏与入门小任务

| 对应设计条款 | 本版实施 | 验证入口 |
|---|---|---|
| SEA-QUEST-R10 | 侧栏/面板/卧室/Alt 环/背包/笔记里的未解锁按钮隐藏，解锁后出现；13 项功能各带一项入门小任务（HUD 常驻卡 + 笔记总目录卡），按真实完成事件推进，`progress.tasks` 持久化。 | `journey`, `visual-journey-unlock-video`, `test-tools`, `first-days` |

```ledger-update
{
  "feature_id": "SEA-QUEST",
  "from_status": "partial",
  "status": "partial",
  "owner": "JourneyProgress / 主线随行解锁与入门小任务、TidePost / 生活来信与首单、NinthPicture / 第一卷手记（Main 装配）",
  "code_paths": [
    "godot/src/goals/journey_progress.gd",
    "godot/src/ui/hud.gd",
    "godot/src/quick_tools/quick_tools.gd"
  ],
  "verification": [
    "journey",
    "visual-journey-unlock-video"
  ]
}
```

## 2026-12-19 · 家园牧场

| 条款 | 实施与依据 |
|---|---|
| SEA-QUEST-R11 | journey、ranch-life、fishery。[本次范围与实测](../../development/2026-12-19_ranch_life.md) |

## 2026-12-20 · 屋顶来的信

[实机验收和版本说明](../../development/2026-12-20_xiaoman.md)

| 条款 ID | 实现与证据 |
|---|---|
| SEA-QUEST-R12 | JourneyProgress 将 npc_xiaoman 映射到 ranch。journey、ranch-life、canopy 验证权限分离、旧档迁移和介绍信取消重读。 |

## 2026-12-20 · 先给菜搭个家

[跨系统设计](../../systems/garden_to_home.md) · [实施与验收](../../development/2026-12-20_garden_home.md)

| 条款 | 当前实现与核对入口 |
|---|---|
| SEA-QUEST-R13 | JourneyProgress 只读生产事件。journey、tide-post、canopy、dive-progression 检查颠倒顺序、切档和真实起因。 |
| SEA-QUEST-R14 | TidePost.garden_note 按信件去重，两个模块均拒绝双来源。journey、tide-post、home-projects。 |

<a id="expedition-kit"></a>
## 2026-12-20 · 远航与随身装备（规划）

[整备与成长设计](../dive/expedition_loadout.md) · [设计核对](../../development/2026-12-20_expedition_kit.md)

| 条款 | 实施状态与后续核对 |
|---|---|
| SEA-QUEST-R15 | 规划，尚未接入。后续按[整备反例](../dive/expedition_loadout.md#ownership)核验本条，设计页不作为实机证据。 |

<a id="blueprint-inspiration-tasks-ledger"></a>
## 2026-12-21 · 海底见闻任务（规划）

[设计条款](spec.md#blueprint-inspiration-tasks) · [海图关联](../dive/ocean_regions.md#blueprint-inspiration)

| 条款 ID | 实施状态与后续核对 |
|---|---|
| SEA-QUEST-R16 | 规划，未实现。后续验潮汐小筑落成/旧档入口、任务只读线索、不强制全收集与主线/小任务不回归。 |
| SEA-QUEST-R17 | 规划，未实现。后续验 `T-BI-01` 至 `T-BI-06` 双路径、首次解锁幂等、错地标/废片/重复/未带回不计进度及展示对白。 |
| SEA-QUEST-R18 | 规划，未实现。后续验首次进入海区只记线索、潮汐通信不重复写状态、从灵感与照片记录恢复任务及旧档缺字段兼容。 |


<a id="blueprint-cultures-tasks-ledger"></a>
## 2026-12-22 · 六地域整屋图纸任务（规划，替代 12-21 首批六图任务）

[设计条款](spec.md#blueprint-cultures-tasks) · [海图关联](../dive/ocean_regions.md#blueprint-cultures)

| 条款 ID | 实施状态与后续核对 |
|---|---|
| SEA-QUEST-R19 | 规划，未实现。后续核对潮汐小筑落成/旧档入口、六张地域任务卡与线索、不强制全收集。 |
| SEA-QUEST-R20 | 规划，未实现。后续核对拍照取证与水下特殊任务两条路径、首次结算幂等、错误/未带回证据不记账及展示对白。 |
| SEA-QUEST-R21 | 规划，未实现。后续核对任务只读潜水/场景公开事件、不写第二份计数、与塔下图书馆和唐代遗迹分段兼容。 |
| SEA-QUEST-R22 | 规划，未实现。后续核对整屋/同规格组件与特殊组件分流、旧 12-21 任务与旧档历史标记处理。 |
