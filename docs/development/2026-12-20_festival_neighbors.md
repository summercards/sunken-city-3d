# 2026-12-20 · 散席前的九位邻居

[四季逐夜设计](../systems/four_seasons.md#neighbors) · [家园总览](../systems/ranch.md) · [居民](../features/resident/ledger.md) · [屋顶](../features/ranch/ledger.md) · [交互](../features/ui/ledger.md) · [实机录像](../../sea-work/Neighbors.mp4)

## 改动和边界

- 四季各三晚，九人分别担起一次饭后故事。回访时按日期从原卡片进入。白天有当值居民的线索，七人各有三天不同的拜年话。初见、主线和委托顺序不变。第一年不用先过冬天，也不用先修好屋顶。
- 使用 SeasonFestivals 的年饭记录和现有居民对话分支。选种和雪人名字从当年首次完整正席读取，故事本身可重听。取消、同日重访不增加物品、亲密度、存档字段或经营进度。阿汐在聚会出镜，咖啡屋服务不迁移。引航只在冬 13、14 日开放。
- SeasonFeast 交换原九个席位的入座者。七种动作复用角色动作端口，头部、身体和手肘按播放进度回到休息姿势。沿用现有桌景、服装、角色、灯光、对话框、海岛笔记和相机。不生成额外服务 NPC，不更改美术外观和场景坐标。糖雪、借篮、瓜籽赛船和声音细节在对白中表现。
- 居民对话的中断通知和日程查询在同帧到达时，先处理暂停、就寝、进屋或剧情接管，避免定时取回的简短时钟丢掉中断。小满的 GARDENER 登记与这段逻辑共用 npc_world_presenter.gd，同步校准 SEA-CHAR-NPC-XIAOMAN 的文件摘要，外观和授权状态保持原样。

## 复验

所有批次均走 scripts/run_verification.py，使用隔离的主场景与用户数据。以下目录位于相邻的 sea-work/verification。引擎 Godot 4.7.2，真实画面使用 Apple M6、Forward+、1600×900。下表单列失败入口和复验，不把有失败的整批记为通过。

| 批次目录 | 本轮结果 |
|---|---|
| 20261220-174355-neighbors-reg-f4ec3d | npc-rules 655、npc-clock 306、canopy 436、save-reset 217、visual-corner-notebook 102 均通过，退出 0。npc-people 253 个断言失败，npc-conversation 的 sleeping 失败，两个入口退出 1 |
| 20261220-174508-neighbors-final-bf4557 | 初一到初三单查居民拜年，初四起两轮核对全部 252 句日常。npc-people 3103、season-festivals 1310、邻里画面抽帧 102 均通过，退出 0 |
| 20261220-174603-neighbors-modal-fd5596 | 强制定时查询和四种中断同帧，npc-conversation 646、npc-performance 61、season-festivals 1310 通过，退出 0。常规 visual-four-seasons 首日预热时邀请按钮不可见，退出 1 |
| 20261220-174920-neighbors-year-f5b237 | 录制器为标题退场多留准备帧，并显式检查邀请可见。YEAR_CHECK=1 的 visual-four-seasons 97 项通过，退出 0。覆盖四季准备、正席、春节谜面与后话、次年重逢 |
| 20261220-174344-neighbors-live-e9e8bd | NEIGHBOR_FILM=1 的 visual-four-seasons 102 项通过，退出 0。完整拍摄四季回访和冬季引航 |
| 20261220-175041-neighbors-reviewed-773899 | 最终版同批复验 canopy 436、npc-people 3103、season-festivals 1310、邻里版 visual-four-seasons 102 均通过，退出 0。对照隔离项目确认改动文件与实测版本一致 |

影片从当年已完成正席的记录开始，跳转日期，用真实笔记按钮、选项和键盘翻页。14 个章节共 4740 帧，24 fps，1280×720，无声，时长 197.5 秒。完整解码成功，抽帧检查人物、餐桌、选项和散席。拍摄之后补了日常拜年轮换、同帧中断修复和录制器启动等待，影片未展示白天岗位对话或睡觉取消。导航精度、界面锚点和 2D MSAA 仍有引擎警告。未做跨平台和连续全年手玩。

## 账本和静态检查

家园资产 137 项、运行路径 260 条，架构检查 29 个独立服务，位置检查 52 处，均通过。隔离基线 f90c2a22 加本轮文件，按顺序执行 check_feature_contracts.py --sync 及只读复查，50 项功能、1377 项源资产、3548 条运行资源均通过，67 条外部证据未验证。同步所得功能索引只增加 SEA-RESIDENT 的 festival_neighbors.gd。

共享工作区同时有船只功能改动。17 时 54 分复查仍有 13 项问题，含 SEA-SHIP 的条款与账本未对齐，以及 12 个非本轮文件的摘要变化。此次未替其登记或覆盖。记录见 sea-work/neighbors-isolated-check.log 和 sea-work/neighbors-check.log。
