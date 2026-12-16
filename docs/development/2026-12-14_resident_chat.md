# 2026-12-14 · 居民交谈：让回应接得上眼前这句话

[主文档](../../GDD_V1.0.md#sea-resident) · [人物与节目](../features/resident/characters.md) · [居民](../features/resident/ledger.md) · [界面](../features/ui/ledger.md) · [交互](../features/interact/ledger.md) · [船票](../features/goal/ledger.md) · [商店](../features/shop/ledger.md) · [验收](../features/quality/ledger.md) · [登记](../features/asset/ledger.md)

## 从小花的十项菜单改起

原先点了「聊聊」，小花还在推荐花种，玩家却要在十项里再选一次「随便聊聊」。现在见面办事、聊天接话、翻看资料分开。沿用[上一轮](2026-12-14_neighbors.md)的人物和玩法，菜单以本次为准。

| 当前情境 | 右侧回应 | 其他操作 |
|---|---|---|
| 初见、可触发故事、偶发日常 | 仍先听台词，有分支时自己选 | 第一次确认补全，下一次推进 |
| 小花问候、推荐花种 | 花种与花礼 · 商店、聊聊 | 有未完委托才加查看或交付；下沿是邻居小记和有条件的送礼 |
| 点「聊聊」 | 先听本人日常，听过便直接接下文 | 未听完取消可重来，原交谈规则每天最多加一次亲近度 |
| 「今晚想给晚归的人留一瓶花。你帮我挑个搭配，好吗？」 | 一起配一瓶花吧、想问你点事 | 双方完成初见才再有「给豆豆捎信」；只在主动问事后列四个具体问题 |
| 选完答案、听完回应 | 「就摆在窗台上吧。船还没靠岸，先能看见这瓶花。」之后仍可问事或捎信 | 本次见面不重邀，答到一半取消仍可重试 |

「邻居小记」的 **人物 / 故事 / 关系** 是同层页签。滚轮或 Page Up / Down 只滚正文，返回始终在纸面下沿。Esc 逐层退，回信首页退到接待人的聊天；现场根页 Esc 或右下角 × 结束会面。送礼与交付仍要单独确认，取消不扣料。小花的贝壳与木板二选一，选中的材料不足不自动换另一种。

## 实现边界

- `NpcService` 沿用已有额度、背包查询和扣料端口，问候时找到可赠的一件即停；确认仍重新校验。日常、节目和普通话题在真正完成时返回不同类型，节目不结算。`NpcSession` 只在本次会面按人物记住已听的日常或节目，接待人与收信人分开；离开清空，不写入存档。根 v4、NPC v1 不变。
- `NpcPanel` 依快照排列回应与次要操作。`CharacterDialogue` 复用底部对白，居民由下层 `NpcOverlay` 拦世界输入，HUD 的 × 可点；切到开场、咖啡师前清空页脚。`NpcSheet` 分开页签、滚动正文和固定返回，确认的两个操作保留在一起。键鼠沿用原会话、渲染代次和同帧保护。
- `visits.json` 仅为七人各加邀请、接受和收尾三句，`NpcVisits` 校验；两轮题目、选择回应和阿汐的坐席流程不变。职业、店铺和捎信人仍从原目录读取。营业建议跟随本人问候。`ReturnTicket` 将两条捎信路径写成实际可点的文字，隔水 H/J 不提供交易。

## 当前版本实测

工作树基于 `f3bd992780b562576e54d2b50f56586683fadda3`，含开工前已有未提交内容。使用 `GODOT=/Applications/Godot.app/Contents/MacOS/Godot python3 scripts/run_verification.py <检查名> --label <chat-标签> --timeout <秒>`，实窗另加 `--visual`。各批 `../sea-work/verification/<目录>/report.json` 与同目录日志独立保存，Autoload 前隔离用户目录；restart 由 runner 自动配对 seed，不接触玩家存档。

| 目录 | 检查入口与断言数 | 渲染 / 超时 | 批退出码 |
|---|---|---|---|
| `20261214-225321-chat-controls-1ef9d7` | npc-profile-ui 1524、npc-rules 655、npc-people 3054、npc-world 135、npc-careers 87、npc-shop 18 | headless / 180 s | 0 |
| `20261214-225321-chat-answers-78f9ef` | npc-visits 736、npc-conversation 646 | headless / 270 s | 0 |
| `20261214-225502-chat-walk-b2bfb0` | npc-integration 958、npc-relocation 1065 | headless / 330 s | 0 |
| `20261214-225502-chat-reload-bbc947` | npc-save 777、npc-save-seed 549、npc-save-restart 319、return-ticket 239、onboarding 81、first-days 185、coffehouse-gameplay 165 | headless / 285 s | 0 |
| `20261214-225502-chat-window-2ebefe` | visual-npc-visits 682、visual-npc-conversation 670、visual-return-ticket 268、visual-coffehouse 53 | 实窗 / 390 s | 0 |

21 个不同入口共 **12,866 项断言，0 失败**。各引擎退出码均为 0，均有完成标志，非仅编译；预期错误、意外错误和失败标签均为空。201 条警告：导航半径取整 185、异侧锚点尺寸 15、无二维内容的 2D MSAA 1。实窗走访中的锚点栈指向 `landing_markers.gd:78`。未改白名单。

- 专项覆盖七人问候、条件送礼、委托从缺料到交付后撤下、自动与主动日常去重、问答中断与收尾、旧回调、信件署名及原接待人进度、固定返回、键鼠与实际点击 ×。集成另走故事、职业、两店、站点、存读与开场。关系进度和部分到访使用合法夹具，不等于完整手玩一季。
- 实窗 Godot 4.7.2，Metal 4.0 Forward+ / Apple M6。`chat-window` 目录下 `project/outputs/` 共 85 张 PNG，重点目检而非逐张验收。问候、邀约、收尾见 `ticket-flower-home.png`、`ticket-visit-flower.png`、`ticket-after-flower.png`；另看人物与关系长页、故事锁定、礼物、委托、阿店、两张捎信卡和咖啡师。
- `npc-conversation/` 的 `layout-`、`chat-`、`topics-` 三组均核对。文件名为请求尺寸；实窗实际为 **1280×800、1600×928、1920×928**，对应逻辑画布 1600×1000、1600×928、1862×900。菜单不压对白，返回在框内。完整 1600×1000 和 1920×1080 窗口只做了 headless 布局断言，没有这两个原尺寸的实窗截图。未测发行包、其他硬件、手柄、触屏和长时性能。

## 过程及登记

首轮 `chat-base/3f2f48`、`chat-input/4ccea4`、`chat-progress/3330e6`、`chat-paper/4c2754`、`chat-lines/0672d0` 均退出 0，只有 `chat-paper` 为实窗。首拍发现长资料把返回挤到卷末，节目结束又会立即重复邀请。把返回移出滚动区、补七人的收尾、分行改写捎信指路后，用上表版本重新验证，不累计中间结果。

运行清单审核组 `resident_chat_20261214` 按 `../sea-work/chat-1214/before/` 核对原签名及字节，14 条更新，另补登原已跟踪的 `test_npc_profile_ui.gd`。14 份 GDScript 与五批隔离副本和 `reviewed/` 逐一比对。`assets` 为只读挂接，不是独立快照；单存 `reviewed/godot/assets/data/npc/visits.json`，SHA-256 `1de0a664cc6a97ee7a28c78a22ca3f3e0be71959f3bd48d39ae60c5206b094c3`。观赏鱼旧报告中的脚本名是历史快照及差异记录，未追改。不新增美术编号，不改变许可、手摆主场景或网页原型。
