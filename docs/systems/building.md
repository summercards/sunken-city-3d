# 家园设计 · 自由建房、固定建筑升级与木屋扩建

[系统总览](README.md) · 主文档入口：[SEA-BUILDING](../../GDD_V1.0.md#sea-building) · [SEA-BUILD](../../GDD_V1.0.md#sea-build) · [SEA-HOME-EXPANSION](../../GDD_V1.0.md#sea-home-expansion)

[家园生活与培育](ranch.md) · [小满和第一捧土](../../sea-work/Xiaoman.mp4) · [海虫寄件](../../sea-work/SeaWormCrawl.mp4) · [小满与海虫验收](../development/2026-12-20_xiaoman.md) · [早期手册验收](../development/2026-12-19_home_projects.md)

建造手册的两页服务同一个家。**自由建造**决定哪里铺平台、从哪面进门、哪一面开窗。**家园培育**把鸟巢、温室与风车、鱼池放在一起。项目按主线逐项显示。温室、风车和鱼池到场经营，小满的委托可以在信里寄件。搭好的平顶能让小浪入住。另有一套完整的**潮汐小筑委托**：木头叔用测量器划地，按八期图纸施工，可付清或先借料，最后由室内走向、夜间柔光和借料还清收尾；海底见闻转成新图纸是后续规划。

## 现行规则速查

> 本页是系统导读；出现新旧口径并存时，以下表和 [SEA-BUILDING 功能规范](../features/building/spec.md) 的现行条款为准。规划项不视作当前可玩内容。

| 主题 | 现行规则 | 历史或兼容说明 |
|---|---|---|
| 自由建造入口与套件 | **SEA-BUILDING-R57、R59、R30/R36**：K 手册分「建造」「设施」；当前正式 5 米套件 11 件、7 件海边小屋设施、2 件培养土、10 件旧摆件可新建，共 **43 个定义、30 件菜单可见** | `building_kit.json` 的 12 件旧结构（2.8 m）和 `deck` 只保留兼容，退出新建菜单；旧档和 API 仍可恢复、拆除或回收，不删除定义 |
| 潮汐小筑委托 | **SEA-BUILDING-R63–R72**：木头叔发放测量器；站在制造区已完工平台上划地、红绿校验；首期合并为整片 35×25 米底板与引桥，施工围栏在首期完工拆围；八期组件按第三人称环绕运镜逐个拼装；夜间灯具三档自动/常亮/关闭与太阳能联动；每期可付清或「先借料开工」，交付后「还清借料」才能开下一期，最后一期也可借并还清 | R60–R62 的三湾选区/旧区块只用于已开工旧档兼容；旧六间房庄园图纸仅旧档续建；R67 的地面线/临时阻挡已被 R68/R69 的实体围栏与首期整片平台取代 |
| 固定施工与木屋扩建 | **SEA-BUILD**：默认范围只有木头叔办理 `home_cabin` 原址扩建；**SEA-HOME-EXPANSION**：Lv.1–3 已开放，Lv.4 二楼、Lv.5 海底房仅规划 | `yokohama_station`、`rooftop_planter` 和施工牌页是旧完整配置/测试保留，默认范围不展示 |
| 建造与设施边界 | 自由建造含摆放、承载、搬移、拆除、施工体力和存档；房间陈设归 SEA-ROOM/SEA-KEEPSAKE；家园培育归 SEA-RANCH | 建造手册是入口聚合，不成为背包、作物或界面状态的第二写入者 |
| 海底见闻与新图纸 | **SEA-BUILDING-R73–R76（规划，未实现）**：潮汐小筑十期完成后木头叔开启「海底见闻」页，残页或照片任选其一，回岸展示后重新设计成新图纸，不做 1:1 复刻 | 首批六张灵感图纸和任务见 [海图关联](../features/dive/ocean_regions.md#blueprint-inspiration)；当前无新构件、资产或游戏入口 |



### 建造系统解锁路径与内容总表

> 这是面向策划和开发查阅的“解锁路径”，不是新任务系统。建造由三条并行的建筑路线组成：**自由建造/组件目录**、**潮汐小筑整屋委托**、**固定木屋+房间扩建**；家庭培育、房间装饰和家居互动各自归属其他所有者，只在建造手册中聚合入口。所有门槛以现存代码和功能条款为准，旧档默认解锁。

#### 三条并行建筑路线

| 路线 | 开局/解锁门槛 | 逐步解锁 | 当前上限 | 状态 |
|---|---|---|---|---|
| A. 自建建造（K 手册 · 建造/设施） | 初见木头叔 → 解锁 `craft`，K 手册开放；基础平台和培养土无需旧屋图 | 收过一茬→工具；亲手新建过培养土→制造区码头；有旧屋图→墙/门窗/楼梯/屋顶；亲手封顶→家具与立杆灯等；旧屋图任选海底营养泥或小满拓本二选一；庭院/海边小屋设施随 `cottage_kit` 目录规则进入设施页 | 43 个配方定义、30 件菜单可见；未开放新构件来自规划中的海底见闻 | `SEA-BUILDING` 已实现待完整验收；R73–76 为规划 |
| B. 潮汐小筑整屋委托（K 手册 · 潮汐小筑图纸） | 新旅程：认识木头叔 + 收过一茬 + 亲手添过培养土 + 有旧屋图；与木头叔「造房子」领测量器。旧档按已解锁处理 | 站制造区平台测量→围栏确认→八期逐期付料或借款→首期完工拆围→后续七期按图纸落成；每期可借料，完工后还清才可下一期；落成后可再还最后一期 | 8 期（原前三批合并首期），35×25 m 平台 + 48 畦 + 两层屋 + 天台 + 家具设施 | 已实现并通过专项；海底见闻页为规划 |
| C. 固定木屋（隧道街木头叔 · 造房子） + 房间 | 初见木头叔 → 解锁 `home_expand`；卧室和木屋 Lv.1 开局已有 | 木头叔面板 → 付价并等工期 → 竣工投影到房间；卧室装饰需灯伯初见（`room_decorate`），可摆背包内支持 `place_room` 的收藏品 | Lv.1→2→3 开放；Lv.4 二楼/外观、Lv.5 海底房仅规划；固定施工 `yokohama_station`/`rooftop_planter` 仍在旧配置不开放默认入口 | `SEA-BUILD`/`SEA-HOME-EXPANSION`/`SEA-ROOM` 已接入 Lv.1–3 |

#### A. 自建建造：每个内容的解锁路径

| 门槛/经历（`JourneyProgress` 真实判定） | 解锁内容（配方 ID） | 所属类别 | 材料/备注 |
|---|---|---|---|
| 开局基础生活；`craft` 尚未解锁时 K 手册入口隐藏，初见木头叔后才可见 | `platform_5x5`（5×5 木平台，20 木/6 s）；`planter`（标准培养土，3 木+2 土/4 s）；`planter_small`（小型培养土，2 木+1 土/3 s）；旧兼容 `deck` 不在菜单 | 平台/种植 | 新旅程即可用；材料/瓶盖自备，体力新建扣 4；K 可见性受 `craft` 门控 |
| 初见木头叔（`craft` 功能解锁） | K 手册整本、上述基础平台和 2 种培养土；普通摆件的菜单骨架开放 | 入口 | 入门小任务「第一块自建木板」= 完工一件自建件 |
| 收过一茬（`garden.harvest`） | `railing_5m` 交叉栏杆、`water_barrel` 补水木桶、`storage_crate` 木储物箱、`oil_lamp` 桌面油灯、`flower_pot` 开花陶盆；旧 r4 对应 `railing`/`water_barrel`/`storage_crate`/`oil_lamp`/`flower_pot` 同样受此后 5 件工具门槛 | 工具/摆件 | `TOOLS` 组，仅在 `craft` 已解锁后判定；配方费用见目录，逐件施工 |
| 收过一茬 + 亲手新建过培养土（`garden.bed`） | `workshop_dock` 制造区码头（10 木/4 s） | 平台 | 必须接在水面层普通平台后沿；初始 4 平台 + 1 码头是场景固定件，手册码头可新造 |
| 收过一茬 + 亲手添过培养土 + 已保存旧屋图（`plan_salt` 或 `plan_attic`） | `post_5m` 木柱、`beam_5m` 横梁、`wall_5m` 实墙、`window_wall_5m` 开窗木墙、`door_frame_5m` 门墙、`stairs_5m` 连续楼梯、`roof_slope_5x5` 斜屋顶、`roof_flat_5x5` 平顶（旧 r4 对应 `post`/`beam`/`wall`/`window_wall`/`door_frame`/`stairs`/`roof_slope`/`roof_flat` 同组） | 结构框架/屋顶 | 旧屋图两条来源任选其一：家园 C4–D5 ~52 m 屋顶营养箱开箱取营养泥并正常带回；或小满花园寄土后梁上拓本来信。图不占格子、不消耗；提前获得先保存 |
| 已经解锁结构组 + 亲手完工任意平顶/斜顶（`garden.roof`，`built_piece` 收到屋顶完工作为事实） | `table` 木桌、`stool` 矮凳、`wind_chime` 风铃、`flag` 小旗杆、`lamp_post` 立杆灯、`windmill` 小风车；七件海边小屋设施 `cottage_bed` 床、`cottage_sofa` 沙发、`cottage_kitchen` 厨房、`cottage_lantern` 老船灯、`cottage_solar` 太阳能板、`cottage_purifier` 净水器、`cottage_paint` 油漆桶（`FURNISHINGS` 组，需 `roof` 事实） | 生活摆件/家具 | `lamp_post` 与两种油灯共用三档灯光；家具可在设施页放置、旋转、搬移、拆除；旧摆件保留行为 |
| 老玩家/测试全开/旧档无 `garden` 记录 | 全部 43 个定义可建（包括旧 r4 12 结构兼容 API，但菜单仍隐藏旧结构；旧 `deck` 仅 API/旧档） | 全部 | 旧档迁移为 `all_unlocked=true`；不从菜单恢复旧 r4 结构 |
| 潮汐小筑十期完工后（**规划，未实现**） | 海底见闻图纸页开放；六张新图纸（回音石亭、舷窗船屋、折光花房、书廊阁、归航灯楼、潮汐拱院）在拿到对应残页或清晰照片并回岸向木头叔展示后解锁 | 新图纸（规划） | 残页/照片二选一；非 1:1 复刻；当前无新构件、配方或资产，规则见 [building spec R73–R76](../features/building/spec.md#blueprint-inspiration-building) |

**当前默认菜单的 30 件计数**：11 件 5 m 套件 + 7 件 `cottage_kit` + 10 件 `building_kit` decoration + 2 件培养土（`planter`/`planter_small`）；`building_kit` 的 12 件旧结构和旧 `deck` 隐藏但保留 API/旧档兼容。总定义 **43 = `building_kit.json` 22（12 旧结构 + 10 摆件）+ `building_kit_5m.json` 11 + `cottage_kit.json` 7 + 内置 3（`deck`、`planter`、`planter_small`）**；菜单可见 30 件，旧 r4 结构不因隐藏而删除。

#### B. 潮汐小筑整屋委托：解锁、阶段与费用

| 阶段（K 手册当前 8 期） | 入口与条件 | 产出内容 | 本期材料/瓶盖（实测） | 结算/后续 |
|---|---|---|---|---|
| 领取测量器 | 木头叔「造房子」面板；需 `craft` + 旧屋图资格。同一存档只能有一处在建或已开工工程 | 测量器入自建档 `building.surveyor`，不占背包；旧档已开工直接保留 | 免费；测量/划地/围栏不扣料 | 确认后围栏封地；旧档开工点位沿用 |
| 第 1 期：引桥与整片木台 | 站在制造区已完工 5 m 平台，K→图纸页「使用测量器」，R 转向，红绿校验后确认围栏；首期付款或「先借料开工」 | 35×25 m 宅地完整底板 35 块 + 引桥；原前三批合并 | **720 木 + 18 瓶盖**，施工 6 秒 | 开工后围栏封住，首期完工才拆围开放通行；后续不封路但仍保护预留地 |
| 第 2 期：西园 · 24 畦 | 第 1 期完工且无待还借料；在 K→潮汐小筑图纸 | 西侧 24 畦 + 2 个补水桶 | **82 木 + 48 泥土 + 8 瓶盖**，6 秒 | 可付清或借料；借料须本期完工并还清才开下一期 |
| 第 3 期：东园 · 24 畦 | 第 2 期结算完成/借料还清 | 东侧 24 畦 + 2 个补水桶 | **82 木 + 48 泥土 + 9 瓶盖**，6 秒 | 东西园共 48 畦 |
| 第 4 期：海景客厅和厨房 | 第 3 期结算 | 一楼客厅/厨房、墙门窗与廊柱 | **101 木 + 10 瓶盖**，6 秒 | 一楼主要空间和基础外壳到位；设施互动在后续完成 |
| 第 5 期：左梯与二楼长廊 | 第 4 期结算 | 左梯、二楼平台与临海长廊 | **300 木 + 11 瓶盖**，6 秒 | 左梯/二层长廊可走 |
| 第 6 期：卧室和海景书房 | 第 5 期结算 | 二楼卧室/书房隔间、窗、床 | **84 木 + 12 瓶盖**，6 秒 | 单床睡到床边；二楼卧室/书房可进入 |
| 第 7 期：茅草屋顶和观景台 | 第 6 期结算 | 四块茅顶、右梯、三平台观景天台 | **122 木 + 13 瓶盖**，6 秒 | 屋顶/天台可走；右梯接观景台 |
| 第 8 期：家具与生活设施 | 第 7 期结算 | 7 件 `cottage_kit`、桌椅、花箱、旗杆、装饰；太阳能、净水设施随之落成 | **236 木 + 14 瓶盖**，6 秒 | 八期委托全部落成、解除预留；最后一期也可借料，落成后仍可还清；夜间灯具与太阳能净水/照明联动可操作 |

> 全程合计 **1,727 木 + 96 泥土 + 95 瓶盖**；上表每期费用来源为 `building-estate`（borrow-rules 20261221）实测日志与 `estate_plan.gd`，`estate_status().stages` 对外展示这 8 期名称。旧档若只完成原第 1–3 个阶段，按首期合并规则补差；旧三湾选区只用于已开工旧档兼容。借料界面只用「先借料开工」「还清借料」，不出现「贷款」「借贷」。

#### C. 固定木屋、房间与设施解锁路径

| 项目/等级 | 解锁或前置 | 付费与工期 | 产出/结果 | 当前状态 |
|---|---|---|---|---|
| 木屋 Lv.1 | 新旅程开局自带；卧室、玄关、床和室外木屋已存在 | 无 | 初始房间、存储与床边醒来 | 开放 |
| 木屋 Lv.2 | 初见木头叔→`home_expand`；找隧道街木头叔「造房子」报价确认 | 20 瓶盖 + 4 木板 + 2 零件，18 秒；背包+仓库合计扣料 | 主卧净深约 11.25→12.94 m；卧室投影/窗光/碰撞同步；不改阳光房梯子 | 开放 |
| 木屋 Lv.3 | Lv.2 竣工后再次报价；同一施工服务唯一写入 | 45 瓶盖 + 9 木板 + 5 零件，30 秒 | Lv.3 保留推进后的主卧，并在原后墙外接阅读室和手作间（各带门/隔墙/固定陈设）；可走、可布置 | 开放 |
| 木屋 Lv.4 / Lv.5 | 目录中仅规划；不可报价/开工；伪造存档等级在恢复前拒绝 | 无报价 | Lv.4 二楼与外观、Lv.5 海底房 | 规划 |
| 卧室装饰（`room_decorate`） | 初见灯伯；人在屋内；持有登记 `place_room` 的收藏品 | 确认时扣对应成色 1 件（不是建造货币）；预览不扣 | 地板/空柜面/底座摆件、旋转、收回、读取恢复；可查看时间等已接功能 | 开放 |
| 初始六块培养土 | 新旅程首次进入制造区/建新档；由 `BuildingService` 生成并随 `starter_planters` 迁移 | 免费；已完工；可搬移/拆空 | 制造区六畦（`dynamic/built_1..6`）占用 `building.instances` | 开放 |
| 阳光房修缮线 | 初始 `ruined`；不受木头叔木屋升级替代；修梯后即可到二楼露台，二楼休整控制沙发/植被完整恢复 | 梯子 5 木 → `ladder_fixed`；二楼休整 8 木+2 土+1 玻璃 → `restored`；背包+仓库合并 | 梯子可攀爬、露台可到达；二楼完整休整后沙发/植被恢复 | 开放（属 `SEA-SUNROOM`，与木屋等级独立） |
| 旧固定设施/回收台 | `SEA-FACILITY` 目录：材料仓库、屋顶温室、太阳能回收台，需木屋/农场/铁道前置等级 | 仓库 12 盖+4 木；温室 15 盖+5 木+3 零件+2 玻璃；回收台 15 盖+4 木+4 零件 | 默认 `Scope.minimal()` 隐藏建造页与 `BuildField`；仓库默认直接由豆豆能力提供保管入口，旧温室/回收台只完整配置保留 | 旧配置/受限 |

#### 建造权限、支付与不冲突边界

- **门控来源**：新旅程的 `craft` 由木头叔初见开放，`home_expand` 同次开放；配方门槛由 `JourneyProgress.recipe_access_reason` 返回具体原因，菜单只显示当前已学件。旧档缺 `garden` 或 `all_unlocked=true` 时全部新配方开放，不重锁旧布局。
- **建造范围**：自建不要求旧屋图（只有墙/屋顶组需要），平台/培养土开局可建；潮汐小筑整屋才要求旧屋图完整门槛。木屋 Lv.2/3 是原址项目，不等同于自建墙/屋顶。
- **共用手册**：K 手册顶部是「建造 / 设施」；「家园培育」是家园系统聚合页（修复、温室/风车、小浪、鱼池、小满来信），建造 module 不写牧场或房间状态。
- **支付边界**：自由建造与潮汐小筑的 `pay` 当前只扣随身背包；木屋、阳光房、固定施工和渔场走背包+保管仓库合并。两者已知口径差异在「待收口」中保留，不伪装统一。
- **旧档兼容**：`building_kit.json` 的 2.8m 旧结构、旧 `deck` 和旧六间房庄园布局保留 API/旧档可读；旧结构不因菜单隐藏删除，潮汐小筑旧第 6 期及以后工程继续旧布局，不重排玩家己建物。
- **规划项**：海底见闻与六张新图纸仅写入设计文档，当前没有运行入口、资产或任务状态；在「建造系统解锁路径」里单列规划，不计入当前菜单 30 件。

### 修屋顶时少了一块砖

认识木头叔后，在海岛笔记的生活页读完「屋顶来的信」，就能认识常驻苗圃的小满。也可以先当面认识她。两人都认识后，小满每天修一处屋顶，八处完成后再做设施总装。玩家也可以登顶亲手修。修中央地块时少了一块砖，留下小小一块旧土。地面能安全行走，次日土里会冒出小苗。

总装完成后，在 **海岛笔记 → 生活 → 小满来信** 或建造手册的「家园培育」里读[小满的家书](sea_paradise.md)。每次只显示一件事，背包材料备齐就能从信里寄出。五次包裹分别要等 1、2、4、6、8 个游戏日。小满照料完才写下一封求助信。温室留种、风车制肥照常进行，不影响寄件或成长。

给小苗寄土后，西侧木梯通往临海平台。接着两只漂来的猫在下层安家。粗根沿砖下弯曲伸展，白海鸟在主杈上筑巢。给守巢的鸟捎来家园旧码头海草边的三条海虫后，雏鸟出壳，天台开花，上层迎来燕子。等寄去的蓝星花和番茄派上用场，幼鸟试飞，金雀停在低杈，树下长出草地。临海平台给海豹留了位置，尚未投放海豹。拆建自己的小屋不会移走大树、猫窝或平台。

从来信里可以远程查看花园。成长日主动查看才触发特写。小满说话时使用居民共用对话框，由玩家翻页，平日见闻走 HUD 轻提示。读档直接恢复当天景象。

### 先给菜搭个家

新旅程见过木头叔后，最早只有木平台和两种培养土可新建。收过一茬再添栏杆、水桶、储物箱、灯和陶盆。亲手添过一畦且有收成，码头就能建。此时带回旧屋图便能搭框架和屋顶，封顶后木头叔才寄来桌椅等做法。先拿到图也会保留。细节见[手册怎么慢慢添页](garden_to_home.md)。

### 第一间海上小屋

在制造区起始甲板外侧接一块 5×5 米平台。面向旧甲板放通行门墙，两侧放开窗木墙，背面补木墙，再到上一层放平顶遮棚。门的一侧要给出入留空间。手册中选「家园培育」即可照看已经入住的宠物。玩家站在同层墙脚附近，选横梁或屋顶时会取已完工墙柱的承载高度。可直接从门口对准屋中央封顶，也能按 U 选层。只搭一层无需先修楼梯。需要接二层时先规划楼梯出口。拆除承重件仍受原有校验约束。

自由建造的房子由实际构件组成，和施工牌升级的固定木屋各自保留。小浪只跟随完工的 `roof_flat_5x5` 实例。鸟巢留在顶层牧场，拆顶回巢不会多退材料或复制宠物。具体配方与存档见[家园生活](ranch.md)。

## 1. 系统边界与定位

| 子域 | FeatureID | 状态 | 一句话 |
|---|---|---|---|
| 海上自由建造 / DIY | SEA-BUILDING | 已实现待完整验收 | 在任意合法海面/完工平台上拼木板、框架、家具、培养土；有放置/搬移/拆回、原子扣费退款、布局存档、吸附与二维/多层承载 |
| 固定建筑升级 | SEA-BUILD | 部分实现 | `ConstructionService` 持有 `home_cabin / yokohama_station / rooftop_planter` 三个施工点的等级与工期；当前默认范围只有木屋由木头叔委托推进，其余是旧完整配置/占位 |
| 木屋五阶扩建 | SEA-HOME-EXPANSION | 部分实现 | Lv.1–3 开放（Lv.2 扩大主卧、Lv.3 新增阅读室+手作间）；Lv.4 二楼+Lv.5 海底房只规划不报价 |

设计定位（GDD 原则一）：**每次建造都改变场景**——完工件各自以独立组件投影、带独立碰撞，完工时播放垂直下落+触地回弹+归位的落装动画；家园施工与顶层牧场共用同一段落装曲线（SEA-BUILDING-R39）。

主线关系：新旅程中「自建建造」由与木头叔初见解锁（入口是侧栏/快捷键 `K` 的建造手册，未解锁时隐藏）；解锁后带入任务「第一块自建木板」（建成一件自建件）。「木屋扩建」同由木头叔解锁，带入任务「扩建主卧」。

## 2. 组成与所有者

| 模块 | 所有者 / 入口 | 职责 |
|---|---|---|
| 自由建造规则 | `godot/src/building/building_service.gd`（`BuildingService`） | 布局唯一写入者：`_fixed`（场景起始件）+ `_rows`（DIY 实例）；`can_place/begin/tick/move/remove`、候选生成、能量预检、支付/退款经注入端口；提交锁防重入 |
| 目录与几何 | `godot/src/building/building_catalog.gd`、`assembly_rules.gd`、`assembly_surfaces.gd`、`building_space.gd` | 读 `building_kit.json`、`building_kit_5m.json`、`cottage_kit.json` 与内置两种培养土；承载/挂点/接缝/重叠/平台并集；内容基线漂移检测（`verify_content`） |
| 世界投影 | `godot/src/building/building_world.gd`、`kit_visual.gd`、`deck_visual.gd`、`construction_animation.gd`、`home_furnishing.gd`、`home_cutaway.gd` | 实例化完工/施工中/预览件，投影行走面（`AssemblyWalk`）、船阻挡、支撑、操作点、动态培养土地格（`dynamic/<id>`）；潮汐小筑进室内剖切、家居交互、三档灯光与夜间海面波光 |
| 边界与准入 | `godot/src/building/building_boundary.gd`、`building_access.gd`、`survey_boundary.gd` | 实际世界占地、泊位、角色、作物阻挡；自建平台的动态登陆点与稀疏提示；潮汐小筑测量红绿范围、施工围栏与首期拆围 |
| UI / 控制 | `godot/src/building/building_controller.gd`、`godot/src/building/ui/*`（`building_book.gd`、`building_view.gd`、`recipe_card.gd`、`demolition_tool.gd`、`building_progress_presenter.gd`） | 建造手册（分类分页卡片）、虚影预览、红绿原因、鼠标/键盘放置、搬移/拆除确认、施工条与高度/吸附状态；只发命令不写状态 |
| 固定建筑施工 | `godot/src/construction/construction_service.gd`、`build_site.gd`、`build_field.gd` | `SITES` 等级/成本/工期与 `site_work` 倒计时；`BuildField` 按 `build_sites.json` 生成场景施工牌；**默认范围隐藏** |
| 潮汐小筑 | `estate_plan.gd`、`survey_view.gd`、`survey_boundary.gd`、`home_furnishing.gd`、`ui/estate_page.gd` | 十期整屋布局与首期整片平台、测量镜头、施工围栏、借料/还清状态、灯光运镜与书房/卧室/天台等构件；状态由 `BuildingService` 写入 |
| 木屋阶段目录 | `godot/src/home_expansion/plan.gd` | 五阶阶段数据与发行上限 `MAX_RELEASED_LEVEL = 3`；施工状态仍归 `ConstructionService`；室内投影由 `room_scene.gd` 按等级切换 |
| 海底见闻（规划） | 新 `BuildingInspiration`（尚未建立） | 拥有见闻、图纸解锁、来源与首选路径；`BuildingService` 仍是布局与施工唯一写入者；残页归 Inventory，照片归 DiveSession |
| 存档 | `save_schema.gd` | `building`（v1：`next_id`、`instances`、可选 `starter_planters`/`starter_planters_packed`、潮汐小筑 `site`/`estate_phase`/`estate_plot`/`estate_borrowed`/`work_left`/`surveyor`/`cottage`）、`economy.site_levels`、`economy.site_work`；见下文 |

## 3. 各子域玩法与规则

### 3.1 海上自由建造（SEA-BUILDING）

**当前内容目录**（`building_kit.json` 22 件 + `building_kit_5m.json` 11 件 + `cottage_kit.json` 7 件 + 内置 `planter`/`planter_small` 2 件 + 旧 `deck` 1 件，共 **43 个定义**；学齐并按当前菜单显示后 **30 件可见**，不是 23 件）：

- **r5 现行 5 m 套件（`building_kit_5m.json`，11 件，全部菜单可见）**：
  - 平台：`workshop_dock` 制造区码头（10 木料 / 4 s / 5×2.5 m，只接在水面层普通平台后沿）、`platform_5x5` 5×5 米木平台（20 木料 / 6 s）。
  - 框架：`wall_5m` 实墙、`window_wall_5m` 开窗木墙、`door_frame_5m` 通行门墙（门洞 1.85×3.1 m）、`post_5m` 层高木柱、`beam_5m` 承重横梁、`railing_5m` 交叉栏杆、`stairs_5m` 27 级连续楼梯（1.5×5 m 水平进深，爬升 H）、`roof_slope_5x5` 斜面屋顶、`roof_flat_5x5` 平顶遮棚。层高统一 5.086335 m。
- **海边小屋设施（`cottage_kit.json`，7 件，全部为设施菜单可见）**：`cottage_bed` 亚麻单人床、`cottage_sofa` 藤编沙发、`cottage_kitchen` 海盐厨房、`cottage_lantern` 老船灯、`cottage_solar` 太阳能板、`cottage_purifier` 海水净化器、`cottage_paint` 海岛油漆桶；支持自由摆放、旋转、搬移、拆除、窗帘/灯/太阳能/净水/油漆桶交互。
- **旧版 r4 套件（`building_kit.json`，22 件）**：12 件旧结构（`raft_4x4`、`raft_2x4`、`wall`、`window_wall`、`door_frame`、`post`、`beam`、`railing`、`stairs`、`upper_floor`、`roof_slope`、`roof_flat`，层高 2.8 m）**退出新建菜单**（`menu_visible=false`），但旧存档/API 仍可展示、恢复与回收；10 件摆件（油灯×2、小风车、陶盆、储物箱、木水桶、小旗杆、木桌、矮凳、风铃）菜单可见。其中储物箱打开共享仓库、水桶经注入端口补满水壶、灯发光，由 `kit_visual.gd` 提供交互。
- **培养土**：`planter` 标准培养土（3 木料+2 土壤 / 4 s）与 `planter_small` 小型培养土（2 木料+1 土壤 / 3 s），菜单可见，`movable/removable=true`、`blocks_actor=false`（可踩踏）。
- **旧拼接木板 `deck`**（2.15×2.575 m，6 木料 / 3 s）已退出新建菜单，仅保留给旧存档兼容。

**放置与空间规则**：

- 平台类（`role=deck`）只能接在同层已完成平台边（接缝 ≥ 0.6 m），或船上在开阔海面独立起板。框架/摆件必须落在完工承载面上，由挂点与支撑判定（真实墙/柱/楼梯连接）。
- 无固定面积或实例数量上限；以序列化字节预算兜底（布局 4 MiB、整档 8 MiB、扣费前检查并留 64 KiB）。
- 支持多层：立柱提供挂点，楼梯高端直接提供下一平面接板边；平台/楼梯可在任意合法平面上摆放。
- 自由摆位默认 0.1 m 吸附、Shift 精细到 0.01 m，R 旋转 90°；吸附辅助可关（G 吸附 / U 选平面 / H 自动识别鼠标面）。

**操作流程**：

1. 打开手册（`K` 或侧栏）→ 选配方 → 世界出现红绿虚影与不可放置原因（材料、承载、重叠、可达）。
2. 确认后角色/船走到工地附近（岸上到可达边缘、船上到目标旁水面，≤0.8 m 且停稳）→ 原子扣费开工（材料不足/资格不合格直接拒绝，不预留）。
3. 施工中模型无碰撞且不计入行走面；可同时施工多处，暂停冻结，关手册/离开继续。进度条为自绘 92×8 px 细条挂在工地上方。
4. 完工：`building.completed` 事件触发落装动画、实体碰撞/行走面/船阻挡/泊位/水线/操作点统一重建；培养土完工即登记为 `dynamic/<id>` 种植格。
5. 搬移：仅限完工的 `movable` 摆件（包括培养土），保留实例 ID、作物/浇水/生长/收获次数，不收费；木板只能拆回后重拼。
6. 拆回：以独立锤子工具进入拆除模式，点击合法对象弹「是·拆除 / 否·保留」确认（默认否）；有作物、承载物、角色所在板、通路/登陆点被切断时拒绝；成功全额按配方退款，背包放不下整笔退款则保留物件。
7. 自建平台外露安全边自动派生登陆点 `built:<id>:方向`，点击船锚或板面可航行并自动上岸；船上点击远处海面起新板后可从新板边登陆。

**起始布局与制造区**：zone5 制造区 `WorkshopStarter` 场景持有 4 块 5×5 平台 + 1 座制造区码头（`@starter/*` 固定件，不可搬移、不可拆）；首次进入/新档由 `BuildingService` 在起始甲板右侧生成 6 块已完工培养土（`built_1..built_6`，`kind=planter`，2 列×3 排贴边），计入 `instances` 可拆可搬，并用 `starter_planters_packed` 标记已按新布局摆放。旧档首次恢复时补到默认位置，旧固定种植格的活作物按格号迁入。

**燃料/体力**：新建扣 4、搬移扣 3、拆回扣 3（SEA-ENERGY）；体力见底拒绝并提示。

#### 3.1.1 潮汐小筑整屋委托（SEA-BUILDING 现行主流程）

1. **领取测量器**：与木头叔交谈，选择「造房子」里的「潮汐小筑 · 领取测量器」；新旅程沿用旧屋图纸门槛（认识木头叔、收过一茬、亲手添过培养土、取回旧屋图任意来源），旧档兼容；测量器随自建存档，不占背包。
2. **现场测量**：站在制造区任意已完工的水面 5 米平台，在 K 手册图纸页点击「使用测量器」；角色跟随相机可右键拖动或 Q/E 旋转，R 旋转整套 35×25 米图纸与引桥；红色禁放、绿色允许，确认前可收起，围地不扣料。
3. **围挡与首期**：确认后立即设实体施工围栏并锁住建地区域；付首期后计时 6 秒，首期合并交付整片 35×25 米底板和引桥，首期完工才拆围开放通行，后续各期不再封路，但仍保护图纸预留地。
4. **八期施工与运镜**：付款或借料后收起手册，第三人称环绕运镜随宅地方向旋转，本期组件按顺序逐个拼装，约 6 秒完工并恢复跟随；预留范围内不可拆改在建/预留构件，竣工恢复普通拼装规则。
5. **借料与还清**：每期可付清木板、泥土、瓶盖（首期 720 木 + 18 瓶盖，全程 1,727 木 + 96 泥 + 95 瓶盖），也可点「先借料开工」由木头叔先借本期整份用料，不扣现有库存；本期交付完成后才能「还清借料」，未还清前不能开下一期或再借，还清后继续；最后一期也可借，落成后仍可还清。界面只用剧情用语「先借料开工」「还清借料」，不出现「贷款」「借贷」。
6. **室内与夜间**：四块茅顶、花箱、窗帘、风场花草、单床睡到床边、沙发、厨房恢复体力、太阳能白天净水、油漆桶分块上漆；灯具三档（常亮/关闭/自动，18–6 点自动亮），太阳能夜间接通增强 30 米内夜灯；暖琥珀柔光、压低灯芯与海面波光，全局曝光不变；屋内进入自动剖切遮挡的墙与楼板。
7. **旧档兼容**：已建至第六期且缺 `cottage` 标志的旧海风庄园继续旧六间房图纸；三湾选区只用于旧档迁移；旧档未带 `estate_borrowed` 视为无借料。具体实测见[潮汐小筑](../development/2026-12-21_tide_cottage.md)、[现场测量](../development/2026-12-21_survey.md)、[借料与还清](../development/2026-12-21_story_borrow.md)；规划和正文冲突时以 `spec.md` R63–R72 为准。

### 3.2 固定建筑升级（SEA-BUILD）

- `ConstructionService.SITES`：
  - `home_cabin` 太阳能木屋：Lv.1→2 20 瓶盖 + 4 木板 + 2 零件 / 18 s；Lv.2→3 45 瓶盖 + 9 木板 + 5 零件 / 30 s；最高 3 级（由 SEA-HOME-EXPANSION 收口，Lv.4/5 规划）。
  - `yokohama_station` 横滨沉没铁道：仅 Lv.1→2（30 瓶盖 + 6 木板 + 4 零件 / 22 s）；默认范围不在开工路径上。
  - `rooftop_planter` 圆弧屋顶农场：Lv.1→2、2→3，zone3 已从主场景移除，属旧/保留内容。
- 流程：报价（`site_next_cost`）→ `begin_site_upgrade(id, expected_level)` 复核等级与库存后一次性扣料（背包 + 保管仓库 `WarehouseService.construction_pay`）并写 `site_work` → 工期结束 `site_work_finished` 升级；离开/关闭面板不中止，重复开工、过期报价、满级、缺料都拒绝。
- 默认范围（`Scope.minimal()`）里 `Economy._process` 只推进 `home_cabin` 一项工程；`BuildField` 施工牌场与「建造计划」页签被隐藏；木屋之外的固定点升级实际不在默认玩家路径上，是旧完整配置与测试保留。
- 付款口径：固定施工/木屋扩建及渔场走背包 + 保管仓库 `WarehouseService.construction_pay`；自由建造和潮汐小筑的 pay 端口当前只走背包 `Economy.inventory.pay`，两者差异仍属已知待收口事项。
- 默认玩家实际可走的「固定建筑」成长入口是 **木头叔的「造房子」委托**（NPC 职业页 `upgrade_home` → `ConstructionService.begin_site_upgrade("home_cabin", level)`），成功后由 `Main._sync_zone_levels` 投影到 `RoomScene.set_home_upgrade_level`。

### 3.3 木屋五阶扩建（SEA-HOME-EXPANSION）

| 等级 | 内容 | 状态 |
|---|---|---|
| Lv.1 | 卧室 + 玻璃前厅 + 房门 + 室外木屋（基线） | 开放 |
| Lv.2 | 主卧向后扩 ≈ 0.75 m（净深 ≈11.25→12.94 m） | 开放（20 瓶盖 + 4 木板 + 2 零件 / 18 s） |
| Lv.3 | 原后墙外新增阅读室 + 手作间（后翼宽 5.0 m，各有门、实体隔墙、独立布置区与固定陈设） | 开放（45 瓶盖 + 9 木板 + 5 零件 / 30 s） |
| Lv.4 | 二楼与室外外观改造 | 规划，不可报价/开工 |
| Lv.5 | 封闭海底房间 | 规划，不可报价/开工 |

- 规则要点：阶段目录只读；未开放阶段不可下单、伪造存档越权会在恢复时拒绝；室内按已竣工等级投影，不改 Main 手摆、房间根、室外外壳与前厅；房间陈设与收藏品归 SEA-ROOM/SEA-KEEPSAKE；Lv.2 及以上主动回屋才为第九幅画手记选定待客处（R05）。
- 存档仍用 `economy.site_levels/site_work`，无新字段；不可开工的等级不会出现在 `site_next_cost`。

### 3.4 建造与落装表现

- 每件完工物是独立组件（`kit/<id>.tscn` 或 `workshop_starter` / `buildables/kit/*`），随组件提供实体碰撞与挂点；预览与施工中关闭实体碰撞。
- 完工动画：`construction_animation.gd` 逐可见部件垂直下落、触地弹性放大再精确回位；`workshop_dock`、各 kit、顶层牧场落装共用同一曲线。
- 手册分类分页（每页 10 卡 5×2）：顶层区分「建造 / 设施」，再按平台、框架、生活摆件、灯饰、水电工具与种植分类（`building_book.gd` 先按 `Catalog.enabled`、再按旅程经历过滤，隐藏空分类，刷新时保留有效选择）；`building_kit_5m.json` 11 件、`cottage_kit.json` 7 件与 `building_kit.json` 10 件 decoration、2 件内置培养土可见，旧 12 件结构和 `deck` 隐藏。

## 4. 数据与存档

`save_schema.gd` 中建造相关字段：

```text
building: {
  version: 1, next_id: int,
  instances: [ { id, kind, x, z, px, pz, py?, turn, support, left, positioned?, estate?, paint?, ambience? } ],
  starter_planters?: bool, starter_planters_packed?: bool,
  surveyor?: bool, site?: { anchor, x, z, turn },
  estate_phase?: int, estate_plot?: int, estate_borrowed?: { wood?, soil?, coins? },
  work_left?: number, cottage?: bool
}
economy.site_levels: { home_cabin: 1..3, yokohama_station: 1..2, rooftop_planter: 1..3 }
economy.site_work:   { "<site>": { left, total } }
```

- 布局 v1 嵌在根快照 v4 中；每种配方经 `Catalog.RECIPES` 校验，未知/篡改定义会被 `verify_content` 拒绝；`deck` 的旧整数网格（`x/z`）与新显式坐标（`positioned=true, px/pz`）共存，旧档不强制回网格。
- 读档恢复顺序：先重建布局地格 → Farm 地格登记 → 恢复作物 → 角色/船落位复核（旧站位失去支撑时给到安全点）。
- `site_work` 剩余工期随档保存。

## 5. 跨系统交接

| 方向 | 交接内容 | 端口/事件 |
|---|---|---|
| 建造 → 牧场/种植 | 完工培养土登记为种植格、起始甲板六块培养土 | `BuildingWorld.bind_plot` → `FarmField.register_node`；`building.completed` |
| 建造 → 世界/导航 | 行走面 `AssemblyWalk`、水线泡沫、水域占用、登陆提示、船阻挡 | `building_world.changed` → `navigation.invalidate` / `ground_space` 重建 / `water_node.set_runtime_contact_rects` |
| 建造 → 主线/任务 | 入门小任务「第一块自建木板」；后续规划「海底见闻」任务监听首次解锁事件 | `building.completed` → `Main._complete_journey_task("craft")`；规划见 SEA-QUEST-R16–R18 |
| 建造 → 牧场/设施 | 施工点等级供电、钓鱼、梯子等前置查询 | `ConstructionService.site_level` → `FacilityService` / `GoalService` |
| NPC → 建造 | 木头叔·造房子委托、木屋扩建与「领取测量器」；船老大·升船（船只归 SEA-SHIP） | `NpcCareers.upgrade_home`/`survey_cottage` → `ConstructionService.begin_site_upgrade` / `BuildingService.take_surveyor` |
| 建造 → 时间/灯光 | 夜间灯具三档、太阳能白天净水与夜间增强、自动亮灭 | `BuildingWorld._update_lights`、`HomeFurnishing.show_style`、`world_clock` |
| 顶层牧场 → 建造体感 | 共用落装曲线与建筑摆放/投影规则 | `SEA-BUILDING-R39`、`SEA-WORLD` 顶层牧场条款 |
| 建造 → 存档 | `building` 模块与 `economy.site_levels/site_work` | `BuildingService.to_dict/from_dict/validate_snapshot` |

## 6. 当前实现健康度与待收口

**成熟面**：`BuildingService` 规则层独立（无 Autoload/Main/场景树依赖，有注入端口）；目录、几何与承载规则集中在 `building_catalog.gd` + `assembly_rules.gd`；放置/搬移/拆回原子性、落装动画、存档兼容、5 m 规则、UI 集中化均有专项与真实渲染。本轮实测 `workshop-dock`、`building-5m-rules`、`building-save-compat`、`rooftop-ranch-safety`、`home-upgrade-restart` 均 PASS。

**结构性问题（按优先级）**：

1. **概念重名与文档混淆**：`SEA-BUILD`（固定建筑修缮/升级）与 `SEA-BUILDING`（自由建造）名称过于接近；GDD 功能表两行相邻；旧 `SEA-BUILD` 文档大半是继承的旧版木屋/屋顶农场/绞盘站三级成长原文，其中屋顶农场（zone3）已从主场景移除，真实开放的只有 `home_cabin` 的 Lv.2–3。本页已用「固定施工」与「自建建造/潮汐小筑」分称。
2. **付款端口不一致**：自建建造与潮汐小筑当前只走 `Economy.inventory.pay`（随身背包），固定施工/木屋扩建和渔场走 `WarehouseService.construction_pay`（背包 + 仓库合并）。后续统一前，大件用仓库材料仍不能直接用于自建/潮汐小筑。
3. **正式套件与旧兼容套件并存**：当前正式可新建为 5 m 套件 11 件 + `cottage_kit` 7 件 + 旧 decoration 10 件 + 内置培养土 2 件（菜单 30 件）；`building_kit.json` 的 12 件 2.8 m 旧结构与 `deck` 只隐藏菜单，仍可被旧档/API 创建。保留兼容是故意行为，清理/退役需另立迁移，不在本轮隐藏它们。
4. **默认范围里固定施工只剩木屋一条线**：`BuildField` 与「建造计划」页隐藏、`Economy._process` 只 tick `home_cabin`；`yokohama_station`、`rooftop_planter` 两个施工点只剩旧完整配置/测试保留。
5. **木屋 Lv.4/5 与 GDD 原则的落差**：Lv.3 两间新房的固定陈设只是陈设（无读书/手作玩法）；Lv.4 二楼与 Lv.5 海底房仍是规划，不能当成可玩等级。
6. **制造区和键盘回归**。建造集成、键盘和五米体验专项已改用当前制造区初始布局、近距开工与方向键行走。楼梯接缝及高层存读见[本轮验证](../development/2026-12-19_home_projects.md)。
7. **潮汐小筑与借料的记录位置**：状态在 `building` 可选字段 `estate_phase`/`estate_plot`/`estate_borrowed`/`site`/`work_left`，不是新顶层模块；全局规则检查中与本轮无关的旧快捷工具图标哈希仍需另行处理。

<a id="blueprint-inspiration-system"></a>
## 2026-12-21 · 海底见闻与新图纸（历史规划，已被 12-22 六地域方案替代）

> 本节六张小筑已被下方 [2026-12-22 · 六地域风格整屋蓝图](#2026-12-22--六地域风格整屋蓝图规划) 替代。

[设计细则](../features/building/spec.md#blueprint-inspiration-building) · [任务](../features/quest/spec.md#blueprint-inspiration-tasks) · [海图地标关联](../features/dive/ocean_regions.md#blueprint-inspiration)

后续新建筑不再只靠原有旅程配方静默解锁，而是让木头叔从海底特殊建筑获得新灵感：玩家拾取残页或拍摄目标清晰的照片，回岸在木头叔「造房子 → 海底见闻」展示，即可换得一张重新设计的海面图纸。**不是 1:1 复刻海底建筑**：只提取 2–3 项构造特征，重新做成可建体量。首批六张为回音石亭、舷窗船屋、折光花房、书廊阁、归航灯楼、潮池拱院，具体来源见海图关联表。该功能为规划，尚未实现；现有自由建造、固定施工、潮汐小筑、借料与木屋扩建规则不变。


## 2026-12-22 · 六地域风格整屋蓝图（规划）

[设计细则](../features/building/spec.md#blueprint-cultures-building) · [海图关联](../features/dive/ocean_regions.md#blueprint-cultures) · [任务](../features/quest/spec.md#blueprint-cultures-tasks)

12-22 起「海底见闻」改为六种地域文化风格的整屋建筑：京都町屋小宅（东北鸟居）、爱琴海石厅（西侧神庙）、雪顶木屋（北侧洋葱顶教堂）、南太平洋草屋（南侧塔下图书馆水下特殊任务）、船匠船屋（东侧沉船）、武侠客栈小楼（东/西中式遗迹水下特殊任务）。每张解锁一栋**方形或矩形占地、层高各不相同、最高两层且带天台**的成栋建筑，以及一套与现有 5 m 套件同规格、只换风格外观的组件（地基/平台/楼梯/墙/门窗/柱/梁/屋顶/栏杆）。非结构特殊组件另列清单，由海底探索/收集/拍照/特殊任务单独获取。旧 12-21 六张灵感小筑不再作为现行规划来源，保留为历史。全部为规划，未实现入口、新构件或资产。
