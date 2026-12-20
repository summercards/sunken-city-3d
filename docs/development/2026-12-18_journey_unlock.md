# 2026-12-18｜主线随行解锁（SEA-QUEST-R09 / SEA-TOOL-R08）

[主文档](../../GDD_V1.0.md#sea-quest) · [任务规范](../features/quest/spec.md#journey-unlock) · [任务账本](../features/quest/ledger.md#journey-unlock-ledger-20261218) · [测试工具规范](../features/tool/spec.md#unlock-all)

用户要求：新手旅程的成长功能不再建档即全部开放，要跟着 NPC 主线逐步解锁；测试功能里提供一键开启解锁。

## 规则

- `godot/src/goals/journey_progress.gd` 是唯一解锁集合所有者。默认（既有旅程、旧档、直接建档的测试夹具）为全部已解锁；只有**新旅程首次建档落盘成功**时才由 `Main` 调用 `begin_new_journey()` 重置为未解锁。首次保存失败回滚原集合。
- 基础生活不受限：行走、镜头、上下船航行、种菜/浇水/收成、岸上采集、海上浮木、出货箱、背包、笔记、读信、睡觉、存档。
- 13 项成长功能按公开事件解锁：
  - 七位居民首次读完问候（`npc_service.first_conversation_finished`）：船老大→钓鱼、小船升级；豆豆→保管仓库；阿海→潜水、打捞与修理、浅水养殖；木头叔→自建建造、木屋扩建；灯伯→灯火与档案、卧室装饰；小花→花店；阿店→综合商店。
  - 潮汐通信来信（`tide_post.letter_sent`）：阿汐首单信→海上咖啡屋；装备信→潜水。
- 未解锁时：未解锁成长功能的 **UI 按钮整体隐藏**（侧栏菜单的商店/仓库/建造手册/潜水、面板建造/仓储图标格、卧室「装饰」按钮、Alt 快捷工具环里的建造/拆除/钓鱼/潜水，整环无可选项时不打开、背包「存入保管仓库」选项、笔记里的商店/保管卡片），解锁后才出现；直接调用命令/快捷键/世界交互仍由 `Main` 拦下并提示下一步线索，不改变任何所有者状态。
- 每个解锁功能附一项 **入门小任务** 作教程（HUD 左侧常驻小任务卡 + 笔记总目录「小任务」卡）：钓鱼=钓起一条鱼；潜水=下潜后回到海面；自建建造=建成一件自建件；保管仓库=存入一次材料；卧室装饰=摆一件收藏品；海上咖啡屋=和阿汐聊完一次；综合商店/花店=对应商店完成一次购买；打捞与修理=完成一次打捞；灯火与档案=出售一件收藏品或回看一段故事；木屋扩建=木屋开工竣工一次；小船升级=升到二级；浅水养殖=补给站建成渔场。只认已解锁功能的真实完成事件，完成后提示并自动换下一项；全部完成或一键解锁全部后卡片收起。进度随 `progress.tasks` 存读档。
- 存档新增可选模块 `progress`：写入根档，旧档缺省迁移为全部已解锁；坏记录拒绝。
- 测试页（P 面板→测试）新增「解锁」组：显示 `已解锁 / 总数`，按钮「一键解锁全部」只调用 `grant_all()`，不直接改字典、不新增存档字段；重置后回到未解锁。

## 改动文件

- 新增 `godot/src/goals/journey_progress.gd`、`godot/tests/test_journey_progress.gd`
- `godot/src/bootstrap/main.gd`：装配、存档注册、创建重置、解锁通知、入口拦截
- `godot/src/goals/tide_post.gd`：投信发 `letter_sent` 信号
- `godot/src/save/save_schema.gd` / `save_game.gd`：`progress` 模块与旧档迁移
- `godot/src/ui/hud.gd`：未解锁入口隐藏、笔记/背包过滤与拦截、HUD 小任务卡
- `godot/src/quick_tools/quick_tools.gd`：Alt 环按解锁状态过滤动作
- `godot/src/debug/test_tools_page.gd`：解锁组与 `unlock_all_journey()`
- `scripts/run_verification.py`：注册 `journey`、`visual-journey-unlock-video`

## 验证（当前工作树实测，`scripts/run_verification.py`，隔离用户数据）

- `journey`：PASS，exit 0（模块规则、新建档未解锁、基础生活可用、未解锁按钮隐藏、入口拦截、NPC/来信解锁、入门小任务与完成事件、存读档、测试页一键解锁、重置回到未解锁、旧档迁移、坏记录拒绝）。
- `test-tools`：PASS，exit 0（23 checks / 0 failures）。
- `first-days`：193 checks / 0 failures，exit 0。
- `tide-post`：PASS，exit 0。
- `return-ticket`：240 checks / 0 failures，exit 0。
- `onboarding`：PASS，exit 0。
- `ninth-picture`：PASS，exit 0。
- `visual-journey-unlock-video --visual`：PASS，exit 0；真实渲染连续 536 帧（22.33 s，1280×720，24 fps）。成片 `sea-work/journey-unlock-1218/journey-unlock-20261218.mp4`，H.264 yuv420p，静音，7.95 MB，SHA-256 `d02e0c8fe716cedfe9d1c0bc6abebafa1d13642d38088b3711164f0ed62510b7`；全片解码 exit 0（536 帧）并抽帧回看：未解锁时侧栏只有基础入口、未解锁命令被拒并给出线索、船老大问候后解锁提示与 HUD 小任务卡「小任务 · 第一竿（共 3 项待完成）」、笔记总目录「小任务」卡、完成任务后换下一项、测试页 `13 / 13 已解锁（全部）`、解锁后全部入口出现且建造手册可打开。
- 静态：`check_architecture.py` PASS（0 issues）；`check_test_api.py` PASS；`check_placed_positions.py` PASS；`check_feature_contracts.py --sync` 后无参运行 49 features / 1,359 source assets / 3,417 runtime resource hashes，剩余 9 项均为并行工作区既有 `coffehouse` 文件漂移，未由本次改动引入。

## 未执行项与边界

- 未运行全量视觉矩阵与真实窗口人工长流程试玩；本次为逻辑与入口专项 + 相关回归。
- 本次不改变任何功能自身的数值、奖励、存档字段或场景/资产位置；手摆 `main.tscn` 未修改。
- 解锁顺序仍允许玩家自由访问所有地点；只是功能入口按主线随行解锁。旧网页原型不在此规则内。

## 2026-12-19 复录
- 按用户要求重新录制验收视频：`visual-journey-unlock-video --visual --label unlock-video-final1219` PASS，exit 0，24 checks / 0 failures，连续 536 帧真实渲染（1280×720，24 fps，22.33 s）。首跑一次因首帧 HUD 小任务卡显隐时序抖动失败 1 项，未改逻辑，复跑与稳定性复跑（`unlock-video-stability`）均 PASS。
- 成片：`sea-work/journey-unlock-1218/journey-unlock-20261219.mp4`，H.264 High yuvj420p，8,176,900 字节，SHA-256 `af37338daebb6ea2fddb12822d68c010d0612131070c5c8107f4fa6aba77a9dd`，全片解码 exit 0；抽帧回看：未解锁家园仅有菜单圆钮、船老大问候后解锁提示与「小任务 · 第一竿（共 3 项待完成）」卡片、笔记总目录小任务卡、测试页 `3 / 13 已解锁` 与一键解锁、解锁后建造手册可打开。
