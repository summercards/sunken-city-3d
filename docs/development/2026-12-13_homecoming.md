# 2026-12-13 · 外婆的船票：从回家到第一笔出货

[主文档](../../GDD_V1.0.md#sea-onboarding) · [开场](../features/onboarding/spec.md) · [首程](../features/goal/spec.md) · [移动](../features/move/spec.md) · [交互](../features/interact/spec.md) · [存档](../features/save/spec.md)

## 新档的前四天

外婆寄来一张旧船票，背面写着「累了，就回来睡一觉。」旅人昨晚搭末班船回来。姓名、捏人与旅人证是昨夜的回乡登记；直到盖章成功才开演。深夜还在赶加班申请的人，收到了「全世界的农场继承协会」的信：整座农场外加一条狗，附注是早上五点起床挤奶。正要辞职，人笑醒了。手里只有船票，狗也不见了。

推门是第一人称绘制的转场，门后是正式甲板和玩家创建的旅人，不是另建的室内行走场景。旅人背对镜头望海、停顿、转身举手：

> 对哦！海水已经把世界都淹没好多年了呢！太好了！不用工作了！

肚子响了，想到外婆的生菜卷，又想到屋前那箱干土：「四面全是水，我还得去浇水？！」首程中收获两棵生菜、尚未出货入账时，便笺呼应开场：「一棵放进出货箱，一棵留着做生菜卷。给自己干活，倒也不赖。」不代玩家装箱、吃菜或做饭。没有新增料理系统。

- **开始操作**：首日 07:00，80 瓶盖、3 包生菜种子、能用的水壶。读信与对白不走日历。点击、回车或空格推进，Esc 可跳过故事，不能跳过登记。关动效时去掉镜头推进和欢呼跳跃，保留关键画面和原句。
- **当天就能出海**：WASD / 方向键移动，Shift 提速，Q 切附近物件，E 互动或上下船。停船后按 Alt 选择潜水，或在鱼影旁钓鱼；上浮回船，靠泊后 E 上岸。家园梯子原有费用为 5 块木板；不因便笺隐藏其他入口。
- **按成功事件送补给**：第一次浇水得蓝星花种子 ×1；第一次实际捞到海上木料额外获木板 ×2；第一笔非零出货收入附番茄种子 ×1。三者独立，顺序不限，不以开菜单、失败或空箱计数。`FirstDays` 不写 `tracked_goal`，通过库存的 `add_all` 交付。满包可跨日、跨存档重试；领取中禁止重入及保存中间态。普通建议仅前四天显示，每条 9 秒，已收获、出货且上浮则提前结束；补给通知 4.8 秒，未领补给不随建议过期。
- **睡醒与卖菜**：23:00 自动休息，或进屋走到床边确认。06:00 醒，07:00 收货。默认 1200 秒一天，两个时间点相隔约 50 秒实际时间；第一天从 07:00 到 23:00 约 13 分 20 秒，不含暂停。连续三个浇水日，最早第 4 天早上收获 2 份生菜；实测七点前装一份，七点收到 6 瓶盖。提前出货鱼等合格物品无需等生菜成熟。

## 实现边界

- 主泊位 `Arrival` 的实际变换决定站位，沿用 `ActorController`、正式相机和 `CharacterDialogue`。`ArrivalFlow` 接管到 `Homecoming` 的最后一页或跳过。故事阶段与姓名、外观同一次存储；失败回滚，草稿可重试。根 v4 新增可选 `first_days` v1：`inactive` / `story` / `life`，仅记录成功与领取标记。中断后从梦境开头再看，不重做档案。老档缺模块不补发；只有真实旧档可以补默认档案，带 story/life 却缺 profile 的快照拒绝。普通换装不重播。
- 走跑最高速度保留 2.8 / 4.0768 m/s。30、60、120 Hz 的 100 ms 起步实测均约 1.94 m/s，步行松键分别约 233、233、225 ms 停稳，滑行约 10.9、12.9、14.0 cm。反向先转，顶墙不空跑，斜向保留贴墙移动；检查 18° 坡面。岸上减速中可暂存一次 E，最长 0.30 秒；停稳后原物件仍可达且赢得通常仲裁才执行。失焦、转向、暂停、菜单或目标改变均不把输入转交别的目标。
- `FarmPlot.acted` 成功后用实际土面定朝向与洒水落点，动作不写库存、根位置或碰撞。播种、浇水各 1.1 秒，收获仍为 2.4 秒。按体型计算髋部补偿，三档腿长、两脚各取 20 帧蒙皮鞋底，播种偏差小于 0.001 mm，倾壶最大约 10.7 mm。复用 `SEA-ITEM-KEEPSAKE-WATERING-CAN` v001 的 Visual / HoldAnchor；14 颗水滴只做表现。原模型、包装、来源及能力不变。首次引用前用 `collectibles.py inspect keepsake_watering_can` 查总表；按 `ledger_index.json` 路由更新原 items 行，不新增 AssetID。
- 连续在早七点前再睡，`DailyShipping.observe` 可能在时间广播时先完成日生长，随后 `_wake_at_home` 的同日调用会跳过。晨报改读 `Farm.growth_applied` 的实际结果，不再用跳过结果覆盖；仍由 Farm 的 `grow_day` 防重复。手账、操作手册与出货界面统一现行按键与时间，房间晨间建议提示 X 出门，不催玩家刚醒又睡。

## 最终隔离实测

统一入口 `scripts/run_verification.py`；工作区外 `sea-work/verification/`，每批独立 `user://`，先隔离再启动 Autoload。两批均无 source overlay，正式主场景未改写。以下每个项目 `passed=true`、`completion_marker=true`、Godot exit **0**；两个 runner 均 exit **0**。预期错误 0、未预期错误 0，无错误豁免。坏档、满包、失败重试等是明确断言的测试输入。数值为各项目自身断言数，逻辑与渲染有重复覆盖，不是独立玩法数量。

| 批次 | 入口与检查数 | 输出 |
|---|---|---|
| `20261213-230451-homecoming-accept-c54570` | `first-days` 65、`onboarding` 48、`keyboard-entry` 44、`avatar` 185、`avatar-restart` 8、`save-boundaries` 190、`save-reset` 217；`save-corrupt-seed` 与 `save-protection` 以完成标记验收，后者为 protected / unchanged / separate | headless，无截图 |
| 同批 | `farming` 35、`farm-day-change` 23、`sleep-cycle` 46、`actor-presentation` 33、`shore-stride` 76、`interactor-action-target` 93、`interactor-query-reuse` 15、`keyboard-farm-loop` 649、`pocket-services` 57、`npc-appearance` 2469 | 合计 19 入口，4253 条计数断言，另 2 个完成标记 |
| `20261213-230453-homecoming-accept-frames-b763d2` | `visual-keyboard-farm-loop` 663、`visual-sleep-cycle` 51、`visual-avatar` 59、`visual-shore-stride` 83、`visual-pocket-services` 57、`visual-formal-surface-handoff` 64 | real，6 入口，977 条断言、61 张 PNG |

报告见各批 `report.json`，日志为 `<入口>.log`。最后一批的 `project/outputs/` 包含 `avatar-*.png` 22 张、`formal-handoff-*.png` 10 张、`stride-*.png` 7 张、`keyboard-farm-*.png` 9 张、`sleep-*.png` 6 张以及出货/商店/仓库 7 张。已目检该批 `opening.jpg`、`gestures.jpg`、`voyage.jpg`、`living.jpg` 和 `morning-messages.jpg` 的关键帧拼图，不等于逐帧审完所有装扮。

- 正式首航从标题经登记与剧情，步行去泊位、上下船、两档划行、未务农先 Alt → 2 实际进入家园海底、点击上浮、返岸步行回家。实测普通 3.900、Shift 5.850 m/s。角色编辑步骤由用例设置姓名并推进，首航不通过调试传送或改氧气进入潜水。独立 `visual-avatar` 另验鼠标创角、剧情和三种尺寸。
- `first-days` 用生产 Farm、DailyShipping、Inventory 与时钟命令复现第 4 天首笔生菜收入，并用海上木料实际收取接口核对额外补给。`keyboard-farm-loop` 使用跨区站位、库存、初始日期夹具，之后通过实际按键种菜、浇水、进屋、睡三次、收获再播。`sleep-cycle` 在有效门口检查拾取后用房间端口进入，床与确认气泡用鼠标。`shore-stride` 是正式角色在独立物理场的动作实测，另在正式 Main 木屋菜箱回放按键。不是单次真人无夹具走完四天。
- 仍有导航体素、边同步、UI 锚点、2D MSAA 警告；含下潜的首航退出报告 30 个 ObjectDB 实例未释放，相同警告也出现在独立海底批次。未判定根因，未作为已修复项。未执行完整钓鱼上钩到售出、全设备/全部衣装组合、声音与音画同步、实际断电、发行包或真人二十分钟体验测试。

## 过程中保留的失败与修正

目录前缀均为 `20261213-`。下表不是最终通过数；失败日志未删除，未将失败归入 expected errors。

| 批次 | 实际结果和修复 |
|---|---|
| `200152-homecoming-entry-da6364` | runner 1，两入口 124，Main 布尔类型推导报错，给出显式类型。 |
| `200252-homecoming-entry2-2d7afd` | runner 1；开场 0，键盘 1、3 项失败。补暂停菜单到设置、滑杆的方向焦点。 |
| `200324-homecoming-frames-fa91d6` | runner 0；目检发现家书字幕重影、船票被遮、画幅与对白拥挤。调整构图与取帧。 |
| `202813-homecoming-input-3759ed` | runner 1，交互目标 1、8 项失败；同帧移开后的旧重叠导致命令误执行。按实时形状先排除越界，再执行正常物理查询。 |
| `203214-homecoming-services-e75349` | runner 1；旧农业、跨日、睡眠夹具分别 1、124、1。用真实木屋与工坊动态培养土、门口与床边、手动航行替换已退役路径。 |
| `205423-homecoming-voyage-52101b` | runner 0；上船瞬间仍见菜箱提示。泊位切换重算普通建议，保留正在显示的补给。 |
| `210731-homecoming-stride-eb1ab3` | 70 条断言通过且 Godot 0，但 Camera RID 泄漏使 runner 1。只在渲染场景创建相机；`210938-homecoming-braking-0fdff2` 重跑 0。 |
| `210940-homecoming-stride-frames-8cbe6f` | runner 0；可见播种鞋陷入地面。改按腿长屈膝、检查真实蒙皮鞋底。 |
| `213608-homecoming-soil-frames-0674e2` | runner 0；连续早睡第二、三次醒来没显示生长/成熟。改接实际生长事件并每晨断言，`225702-homecoming-early-wake-2716de` 及最终两批均 0。 |
| `224017-homecoming-final-frames-e0c99a` | 隔离导入 0，三项渲染 0。仅取回与本次新测试源匹配、无冲突的 `test_shore_stride.gd.uid`，未回写场景或导入缓存。 |

## 登记、静态检查与保留问题

- `check_placed_positions.py` exit 0（52 处，0 警告），`collectibles.py check` exit 0（20 件），`git diff --check` exit 0。`check_test_api.py` 首次 exit 1，核对本次睡眠夹具已移除 `_on_destination`，以及提交 `99b696b2` 后海面拾取测试已移除 `_begin_pick_sail`；只销掉这两条旧记录，复验 exit 0。没有恢复已删除的寻路接口。
- 从开工快照 `sea-work/before-new-morning-hashes.json` 追溯，`main.tscn` 与开始时字节一致。正式 UI 的 `SEA-UI-AVATAR-001` 源指纹原与 HEAD、运行登记一致；更新同一行、源索引及清单中实际变动的编辑器和会话。原相机脚本未变，未重签其旧清单指纹。水壶的 Blend、GLB 与包装指纹均与原资产行一致。
- 仅定点更新 8 条原登记（编辑器、会话、角色、种植、存档适配、交互、对白、runner），新登记 4 份正式源码和 2 份测试及其 `.uid`。Godot 文件与两份验收副本逐字节核对。共用 runner 从开工字节到本次登记只多五行：首程三项，另有并行 `visual-diver-touch` 与 `visual-capture-outfit`。反扣五行与原登记 SHA-256 完全相同；后两行仅核对入口路径及完成标记（另批 `20261213-222013-easy-reef-handoff-f41d8e`），不签并行修改中的海底用例或其实现。
- 全局契约第一次 `--sync` / 普通检查 exit 1，31 / 32 项，含本轮旅人编辑器源需更新。补齐后 `check_feature_contracts.py --sync` 仍 exit 1（30 项），随后不带参数 exit 1（31 项，另 51 条工程外历史证据未核验）。该次完整输出在逻辑验收批次的 `contracts-review-sync.log`、`contracts-review.log`。脚本因问题未清零拒绝落盘，未手改 `docs/generated/feature_index.json`。
- 31 项中，开工前已有 23 项：`UI-NOTEBOOK-001` 源指纹、21 条运行指纹、派生索引陈旧。另 8 项来自并行 SEA-DIVE：7 个运行文件与登记不一致，以及 R136–R138 尚未在账本承接（检查器汇为 1 项）。本轮没有替其他工作补写条款或刷新未知资源。以下四个已有漂移的文件由本轮继续增量改动；与实测副本一致，但不以这次局部验收代签早期改动。保留 SHA-256 前 12 位供对照：

| 路径 | 原登记 | 开工时（与 HEAD 一致） | 本次实测 |
|---|---|---|---|
| `godot/src/bootstrap/main.gd` | `08e37454a026` | `48220a18777e` | `8cd2096fe628` |
| `godot/src/save/save_schema.gd` | `7e5c91ea85b6` | `8d87f2bf6ada` | `84b1f3deca90` |
| `godot/src/ui/hud.gd` | `266141bbd741` | `80b9f639c480` | `bcd36ec4e0ee` |
| `godot/src/ui/pocket_service.gd` | `1ad62ecbfeed` | `704f1e7ea7bb` | `b37664396463` |
