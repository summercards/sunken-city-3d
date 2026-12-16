# SEA-HOME-EXPANSION · 太阳能木屋五阶扩建 · 独立账本

[总设计](../../../GDD_V1.0.md#sea-home-expansion) · [设计规格](spec.md)

## 登记头

```json
{
  "feature_id": "SEA-HOME-EXPANSION",
  "status": "partial",
  "owner": "HomeExpansionPlan / ConstructionService / RoomScene",
  "code_paths": ["godot/src/home_expansion", "godot/src/construction/construction_service.gd", "godot/src/room/room_scene.gd"],
  "verification": ["home-upgrade", "visual-home-upgrade", "home-upgrade-restart"]
}
```

## 设计承接与实施条目

| 条款 | 验收证据 |
|---|---|
| SEA-HOME-EXPANSION-R01 | 独立 `plan.gd`；木头叔对话、报价、取消、资金变化、重复确认、过期报价、关面板计时、施工中读档和两笔整付已实测。Lv.4/5 无报价，非法等级、未开放工单在正式恢复前拒绝。 |
| SEA-HOME-EXPANSION-R02 | Lv.2 主卧真实向后延伸；Lv.3 旧主卧完整保留，新增两间可物理往返的后翼房间。验证对应楼板、隔墙、导航、未竣工／室外关闭碰撞、屋内竣工玩家位置不变、旧后沿摆件仍受原地面支承。Main 手摆文件字节未变。 |
| SEA-HOME-EXPANSION-R03 | 原家具尺寸和姿态保持；阅读室茶几、木凳与手作工作台各有实体。两间可经编辑器独立摆放，`V` 在门道拒绝、在阅读室正常放下并可收回；背包变化与实体提交一致。三件不同位置、朝向与品相的陈设经过正式 v4 写盘、恢复与新进程启动比对。 |
| SEA-HOME-EXPANSION-R04 | 本轮开放阶段通过下列隔离测试。Lv.4/5 仍是设计项，故独立功能整体为 `partial`。全库契约门禁与平台范围另计。 |

### 2026-12-08 · Lv.1–3 实机验收

- Godot 4.7.2 / Metal Forward+ 实窗 `visual-home-upgrade` **156/0，exit 0**；四张 PNG 对应木头叔报价、Lv.1 后窗与原前厅、Lv.2 扩深、Lv.3 三房剖切。目视确认两处开口、隔墙和不同的固定陈设均可辨。
- 隔离无窗：`home-upgrade-seed` **153/0**、`home-upgrade-restart` **27/0**（不同进程，正式启动读取共同隔离档）、`room` **768/0**、`room-decoration` **119/0**、`room-decoration-restart` **9/0**、`keepsakes` **659/0**、`npc-careers` **87/0**、`framework-modules` **51/0**、`b2-transactions` **103/0**、`save-boundaries` **180/0**，全部 **exit 0**。
- [隔离报告](../../../../sea-work/verification/20261208-185753-home-expansion-release-7d1ba9/report.json)；同目录下 `project/outputs/home_upgrade/` 为真实实窗截图。保留导航烘焙半径取整、边合并及 UI 锚点警告；此次双房的导航与实体往返断言均通过。未执行 Web、Windows 或移动端实窗，也不签署 Lv.4/5 或全库测试。
- 本次仅登记专属代码及已核对的房间、施工、职业、存档接口文件，逐项与隔离副本比对；未批量重签并行变更。`git diff --check`、测试接口检查均退出 **0**。全库 `check_feature_contracts.py --sync` 退出 **1**（17 处混合改动或其他工作造成的运行文件指纹差异）；只读复查退出 **1**（同 17 处，另有派生功能索引待同步）。包括 Main 装配、公共 runner、收藏品与潜水文件；不把共享文件的其他改动冒充本次验证完成，也不绕过同步门禁。`main.tscn` 的实际字节保持本次开始时的 SHA-256 `f923e72e28ec686fec0af3a9ba45a7e57896eaffcb3a012bc2ee0699817cd7e8`。

## 2026-12-16 · 竣工后看一眼新主卧

| 对应设计条款 | 本版实施状态 | 证据 |
|---|---|---|
| SEA-HOME-EXPANSION-R05 | 保留 `ConstructionService` 工单；主线只读等级。实录先看一级房，104 瓶盖实付 20 并扣木板 4、零件 2，二级回访余 84。未改三级后开放边界。 | `home-upgrade` 152/0、seed 153/0、restart 27/0，`sunroom-runtime` 49/0，`ninth-picture` 32/0。本轮退出 0；[验证记录](../../development/2026-12-16_keepsake_story.md#checks)（`8851844a` + 工作区）。 |
