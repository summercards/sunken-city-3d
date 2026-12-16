# 2026-12-14 · 问好之后：七位居民和一位咖啡师

[主文档](../../GDD_V1.0.md#sea-resident) · [人物与节目速查](../features/resident/characters.md#11-问好之后找谁聊什么能做什么) · [居民规则](../features/resident/spec.md) · [居民账本](../features/resident/ledger.md) · [海岛笔记](../features/ui/ledger.md) · [商店](../features/shop/ledger.md) · [验收](../features/quality/ledger.md)

## 玩起来有什么不同

- 仍然先从船票上认识八位邻居。`N → 邻居` 看身份、服务与去处；读过问候再显示回忆、节目和动态提示。不添加强制拜访顺序。给船老大修浮标缺缆绳时，阿店能根据实际背包告诉玩家还差多少。未开放故事显示前置、亲近度差值、时段或天气，不提前报出剧情结局。
- 五位可以走近的居民按 E 交谈。霓虹花园停稳，J 问船老大、H 回应豆豆，取消或路过不记首次。双方都听完初见后，阿海的「聊聊 → 给船老大捎信」和小花的「聊聊 → 给豆豆捎信」分别接通两位楼上邻居的故事、日常、节目、资料、送礼、委托和本职服务。人留在原地，收信人决定业务归属；原隔水短会话仍无购物或交付。手账仍可指向本人，不是假装新建了可登岸路线。
- 七人各保留 3 页初见、4 个双页主动话题与 12 个日常情境，每情境 3 句。保留 21 个个人和 4 个双人剧情、9 条关系边及 7 个请求的稳定键和旧成本。18 个带选择的故事，14 个单人和 4 个双人，各有两条分支；双人故事分别给两人写后续，共 44 条。偶数日可在问候中听到回话；「聊点别的」里的打算、朋友话题按原选择变化。同日多条按内容顺序取，恢复不要求新增顺序字段。生日优先，礼物与请求反馈按实际结果、实际亲近度变化。日常重复交谈不再报告已提交第二次。
- 八个节目各有两轮，按游戏日轮换，16 个问题、32 个不同回应。依旧用对白与按钮，不是独立动作小游戏或音频演出。只有选了才答，不用缴费，不刷礼物、好感、事件或票面次数。阿汐保留真实吧凳、四个原话题与静坐，完成一次交谈后再访新增「听声辨船」。已启用首程的档案可读回首次交谈事实；没有首程的旧档沿用当日临时回访，不强写第八人。
- 位置与文案统一：木头叔在隧道街一楼，小花在二楼，阿店守浮店，阿海和灯伯在牧场。豆豆当年种出生菜的第一袋和现在要试种的第二袋分清了；雨天看地格状态，不再说雨天一定免浇。阿海不再叫旧名“回声”。旧阳光房贝壳点已移除，花盆保留三枚贝壳，另可明确选三块木板做沥水架。每种都要确认；选中哪种就只尝试哪种，缺料不自动换扣。共享一次完成和亲近度，不重发。
- 船级满后不再报下一阶。豆豆读已开放地格、干湿、成熟、余种、首熟和实际产量；小花按真实花期推荐，阿店优先对照能供货的委托。木头叔报价、后续施工与平台手册仍走原入口。阿海按标准打捞整笔查容量、交付并显示真实冷却。灯伯只收录已听完的故事，注明参与者与日期；允许换选项回看，不改变原决定，也不会把远端作者的商店或职业带到现场。

## 模块边界与实现

| 入口 | 负责 | 不负责 |
|---|---|---|
| `assets/data/npc/npcs.json`、`npc_catalog.gd` | 人物身份、唯一职业或经营者、按钮、谁可替谁捎信；正反查共用一表，校验重复、错配、捎信链、故事/请求引用 | 定价、第二张 ID 映射、分支结算 |
| `visits.json`、`npc_visits.gd`、`npc_story_guide.gd` | 人物用语、节目、已选分支追述；日程和故事共用前置判定 | 副本好感、第二只时钟、改写存档 |
| `npc_service.gd`、`npc_session.gd`、`npc_dialogue_runner.gd` | 七人唯一持久状态；即时接待人、收信人、确认、只读档案；逐字与分支 | 新的支付实现、远程见面或实体移动 |
| `npc_careers.gd`、`bootstrap/main.gd` | 注入各业务拥有者，复核面板、身份和命令；Main 只负责生命周期和跨界面跳转 | 复制船级、工期、库存、价格或打捞份额 |
| `npc_sheet.gd`、`npc_panel.gd`、`npc_career_panel.gd` | 两个面板的共用纸面与焦点；底部继续复用 CharacterDialogue。去掉不能触达的旧页面，按所在页查询 | 持久进度、商品、重复扣费 |
| `coffehouse_barista.gd`、`coffehouse_gameplay.gd` | 原座位门禁和四项话题；再访读取同一节目库。打字速度及少动态与居民一致 | 新居民、新商店、物品结算 |
| `return_ticket.gd`、`notebook_data.gd`、`hud.gd`、`shop_service.gd` | 只读登记和实际商品来源，菜种走综合店、花种使用指路。原补给与快捷入口共用商店，经营者不匹配拒绝 | 第二套商店、按角色改价 |
| `ac_icon.gd`、`icon_tile.gd`、`flower_symbol.gd`、`shop_panel.gd` | 从现有商品格提取花材绘制，让种植卡、详情、背包、购物共用原色；成交反馈独立纸底，避开余额和关闭键 | 新美术源、改价、改卖品 |

### 站位与旧测试

`NpcAnchorHub` 按归属修正旧日程别名，补齐菜园桥现行名牌。街区一楼木工原 Social 和实体墙相交，改到本层 Door 检查接缝。菜园桥导航从土面派生，菜床边框才是胶囊的实际支撑。`NpcWorldPorts` 首次出生和到达按实际向上接触区分支撑高度；仅在同一走域、原生路径成立且实际胶囊接触可验证时采用站高。保持横向到达 0.035 m、竖向接触误差 0.06 m；没有追写 NPC 路线坐标、重设体型或让人穿墙。早间巡苗、午间理种改用桥上现有 Social、Door；晚上回 Rest。旧楼顶船老大与灯伯不再被对方的共享别名引向另一片海。活动根据明确的动作键映射，听潮不误播浇水，受阻不空播。移动浮店单独按 1.10 m/s 慢步，给实体接触修正留空间，不改普通 2 m/s 上限。静止支撑不逐帧反复投影。

旧 `npc-integration`、`npc-save`、`npc-conversation` 依赖退役的 `ROOF_Y`、自动接近和过时的站位、平台夹具。本轮使用真实手摆根、正式站点、胶囊、折返梯、实际按键、真实建设与背包；`npc-shop-site` 从旧占位天台改为只加载正式四区与六组站位，浮店 240 帧、临时失支撑与恢复另验。`npc-relocation` 使用相同走访段，验七资料、28 话题、56 页、42 条相处看法。测试 API 清单只去掉三个退役名称下已经不存在的四个调用关系，不恢复旧入口。`b2-session` 用注入打捞适配器做 0/1/2 空位和中间保存拒绝；独立 UI 与集成继续测试有确认的职业入口，无上下文命令明确拒绝。

## 最终验证

主工作区 HEAD `f3bd992780b562576e54d2b50f56586683fadda3`，有原有未提交内容。通过 `GODOT=/Applications/Godot.app/Contents/MacOS/Godot python3 scripts/run_verification.py <检查名> --label <标签> --timeout <秒>` 隔离，用户目录在 Autoload 前切换。Godot 4.7.2；实窗带 `--visual`、注明导入者另加 `--import-assets`。下列每批均有 `../sea-work/verification/<目录>/report.json`，每个检查 engine exit 0、runner exit 0、passed 与完成标志真、非仅编译、预期错误和意外错误均为空。按检查名称保留最后一次结果，32 个不同入口共 14,875 条断言，非 14,875 次独立游玩。

| 隔离目录（标签即中间的 neighbors-…） | 范围及断言数 | 类型 / 超时 |
|---|---|---|
| `20261214-212831-neighbors-regression-200526` | npc-rules 655、npc-people 3054、npc-profile-ui 1387、npc-shop 18、npc-careers 87、npc-world 135、npc-clock 303、npc-performance 61、npc-shop-site 405、shop-rules 252、garden-npc 26、town-tunnel 140、coffehouse-gameplay 165、b2-session 53、b2-transactions 165、return-ticket 239、first-days 185、pocket-services 57、save-boundaries 190、home-upgrade 152 | headless / 195s |
| `20261214-212831-neighbors-life-final-df5e81` | npc-save 786、npc-save-seed 557、npc-save-restart 319、npc-conversation 608、npc-integration 966、npc-relocation 1046 | headless / 220s，restart 自动带 seed |
| `20261214-212831-neighbors-show-final-0af2f9` | visual-npc-visits 596、visual-return-ticket 268、visual-coffehouse 53 | 实窗 / 360s，导入 0；前两项由图标修订后复拍覆盖 |
| `20261214-213323-neighbors-icons-5e4c1a` | npc-visits 658、shop-rules 252、flower-crops 1233、npc-profile-ui 1387、pocket-services 57 | headless / 155s |
| `20261214-213323-neighbors-bloom-443d51` | visual-npc-visits 599、visual-shop-grid 51、visual-return-ticket 268 | 实窗 / 355s，导入 0；三档船票及花瓣实图。购买反馈改进后再复拍前两项 |
| `20261214-213726-neighbors-receipt-72194c` | visual-shop-grid 53、visual-npc-visits 599 | 实窗 / 300s，购买回执读性、余款和按钮不重叠 |
| `20261214-213726-neighbors-handback-cf6aa8` | shop-rules 252、npc-profile-ui 1387、pocket-services 57、npc-visits 658、npc-integration 966 | headless / 210s，最终商店版本 |

- `npc-visits` 专测 32 个回答、44 条不同的选择反馈、七个生日、天气与时间开闭边界、真实材料变少不换扣、书信归属、版本不变的 v4 读档和旧选择回看。测试跨区域用正式恢复契约验证落脚点，再用现场 E 和鼠标；剧情阈值用校验过的关系夹具，不用模拟几个月。`npc-integration` 实际划船家园→牧场、牧场→浮店，最大单步 0.097502 m。浮店→隧道从有效泊位夹具起步，不算第三段实航；之后实走平交道、门洞和楼梯。两处隔水问候用合法停船夹具，未声称上楼可达。
- 浮店 heave 范围 0.271195 m，角色最大误差约 4.77e-7 m、热点误差 0。独立实走最大步长 0.030010 m，未放宽原 `2/60 + 0.001` 限制。读写隔离槽分别由 PID 10283 / 10833 完成，SHA-256 `84b1abd6aabfb76fc3df4da1fa2fbec86f5e9c43a22790b468b890db6679afeb`。没有读写玩家正式存档。
- 实窗 Metal 4.0 Forward+ / Apple M6 (Apple9)。目录下 `project/outputs/`：receipt 留 22 张走访与 8 张商店，bloom 留 17 张船票，show-final 留 17 张咖啡屋。另有重复版本不混计。已核对前后拼图和重点原图：`ticket-visit-flower.png`、`ticket-show-npc_luo_yan.png`、`ticket-request.png`、`ticket-seed-shop.png`、`shop-grid-purchase.png` 等。手账窗口实际 960×540、1280×720、1600×900。商店名义高分辨率截图被设备限制，实际为 1280×800 和 1484×928，不声称拍到 1920×1080。独立商店截图不是世界航行证据。
- 去重后有 252 次导航半径取整、20 次 Control 异侧锚点和 1 次 2D MSAA 警告。并非无告警。未测发行包、其他设备、触屏/手柄、长时间性能和所有路线的全程人工游玩。旧版 `visual-npc-release`、`visual-npc-people` 及无关水面专项不在这 32 项内；未改变既有图标的许可状态。

## 过程记录（不覆盖失败历史）

目录均在工程外验证目录下，以下以标签和末六位定位。除标明实窗者外均为隔离 headless；无预期故障白名单。一次合批有任何失败，runner 即为 1；即使引擎退出 0，脚本错误、无完成标志也记失败。

- `neighbors-baseline/bd6c0b`：原资料、职业、规则分别 1387/87/655 项退出 0；旧保存 371 项 20 失败退出 1，旧集成和对话各 124 超时，原因包括旧天台层级、ROOF_Y、已退役按键和平台重叠。
- `neighbors-legacy-save-01…08`：2ad230、d3e2f0、8ba954、fc8f08、4eb9fc、baaa14、6fbd62 均 1，分别有制作中目录字段、隧道支撑、牧场路径、木工墙碰撞、豆豆在晴/雨天不同站位仍卡住、船老大脚点与投影偏差等；9d1f62 786/0 退出 0。`legacy-conversation-01/436782`、`-02/4a0cfc` 557/0、600/0，退出 0。`legacy-integration-01/3d62c5` 866/10、退出 1，修正实走路线及工作站后 `-02/7299ca` 958/0、退出 0。`legacy-restart-01/d798df` 制作中缺冷却函数，1/1；`-02/9122fd` 557/0、319/0，0/0。`legacy-final-01/444aec` 五项 786、557、319、608、966 均零失败退出 0，之后再按浮店慢步修订复测。
- `neighbors-content/6335d3` 规则、人物、时钟、花园均 0。首轮 `stands/e04276` 日程 28/8 退出 1；`path/ded24d`、`bed/fcd63f`、`sweep/e09dbe`、`rim/1cef6d` 是临时物理探针，退出 0 仅取样，不计产品验收。`goals/fe7614` 合并条件接口途中旧调用未替换，退出 0 有脚本错误，判失败。`goals2/6ef1be` 28/6 退出 1，证实土面和木框有约 0.32 米高差且木工 Social 贴墙。修正后 `steps/47ebf3` 28、26、135、61 断言全过，退出 0。
- `dialogue/acccb2`：分支页布尔类型推断失败，资料/职业/规则/人物/世界分别 1/0/0/1/1，五项均未过。`dialogue2/ac628f` 前四项 0，world 135/1 退出 1，拒绝反馈覆盖了仍在读的句子，后改为只在非对白时反馈。`ports/5ac8c8` 9 项全 0；`requests/2ecd75` 4 项全 0。
- `round1/9d9e89` 测试少传两个端口，退出 0 但解析失败；`round2/2d53a7` 647/0 退出 0。`preview/f7bf89` 实窗 585/0、268/0，导入和两项均 0。`sites/a64485` 迁址 1038/0 退出 0，浮店 370/2 退出 1；先实走稳定再测后 `heave/2ee784` 405/1，退出 1，最高步长 0.04526 m。慢步修正后 `deck/beb6de` 405/0，退出 0。`rules-final/83927a` 新加时段断言变量重名，npc-visits 退出 0 但编译失败，其余十项正常退出 0；`visited/205713` 658/0 退出 0。
- 第一次种植手账虽已正确指路，目检三朵花的格子是空的；随后提取旧口袋花瓣组件并在卡片实测三种目标颜色，不用图标名代替实际像素。bloom 中原商店购买提示为深色字直接叠海色，后改独立浅纸底并实测对比度和矩形避让。receipt 与 handback 覆盖此次收尾。

## 登记和静态检查

- `assets/registry/ledger_index.json` 解析 UI 分账本，`UI-NOTEBOOK-001` 升 v003，主源与既有图片不改，保留 v002 依赖和审核历史。全部新脚本 UID 取自隔离导入；新内容表及代码不重复发美术 ID。`neighbor_visits_20261214` 更新 23 项、补入 26 项（含旧代码和验收脚本此前未列入库存的记录），其余 3264 项和原审核组相等。比对开工前 SHA、独立导入的六份内容数据及通过的测试副本，不重算无关文件。
- 首轮登记预检发现 `events.json`、`requests.json`、`shop_panel.gd`、`npc_dialogue_runner.gd`、`npc_world_ports.gd` 的旧库存长度与旧文件不相等；五项原 SHA 均与开工副本及 `git show HEAD:<path>` 原始字节一致，不是换行假差。保留原长度与核对结果，按本轮实质变更后大小入库。14 本功能账本逐本追加，全部旧前缀保留。正式主场景 SHA-256 `3ee4ebdb3165cbd73cc4054407050988d900a62c26a682023bcf2395ad00d7ed`，和开工前相同。未改 web。
- `python3 scripts/check_feature_contracts.py --sync` 后再跑无参版本，两次 exit 0：49 功能、1354 源资产、3313 运行签名、0 问题，51 条历史工程外证据未核验可达性。位置 52 处零警告；架构 28 个规则/存储服务零问题；退役 API 检查最初提示 4 条已消除引用待销账，纠正后 0 问题；材质 10 份登记、71 份文件。上述复核和 `git diff --check` 均退出 0。
