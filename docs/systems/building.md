# 家园设计 · 自由建房、固定建筑升级与木屋扩建

[系统总览](README.md) · 主文档入口：[SEA-BUILDING](../../GDD_V1.0.md#sea-building) · [SEA-BUILD](../../GDD_V1.0.md#sea-build) · [SEA-HOME-EXPANSION](../../GDD_V1.0.md#sea-home-expansion)

[家园生活与培育](ranch.md) · [小满和第一捧土](../../sea-work/Xiaoman.mp4) · [海虫寄件](../../sea-work/SeaWormCrawl.mp4) · [小满与海虫验收](../development/2026-12-20_xiaoman.md) · [早期手册验收](../development/2026-12-19_home_projects.md)

建造手册的两页服务同一个家。**自由建造**决定哪里铺平台、从哪面进门、哪一面开窗。**家园培育**把鸟巢、温室与风车、鱼池放在一起。项目按主线逐项显示。温室、风车和鱼池到场经营，小满的委托可以在信里寄件。搭好的平顶能让小浪入住。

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
| 目录与几何 | `godot/src/building/building_catalog.gd`、`assembly_rules.gd`、`assembly_surfaces.gd`、`building_space.gd` | 读两份配方 JSON；承载/挂点/接缝/重叠/平台并集；内容基线漂移检测（`verify_content`） |
| 世界投影 | `godot/src/building/building_world.gd`、`kit_visual.gd`、`deck_visual.gd`、`construction_animation.gd` | 实例化完工/施工中/预览件，投影行走面（`AssemblyWalk`）、船阻挡、支撑、操作点、动态培养土地格（`dynamic/<id>`）；完工播放落装动画 |
| 边界与准入 | `godot/src/building/building_boundary.gd`、`building_access.gd` | 实际世界占地、泊位、角色、作物阻挡；自建平台的动态登陆点与稀疏提示 |
| UI / 控制 | `godot/src/building/building_controller.gd`、`godot/src/building/ui/*`（`building_book.gd`、`building_view.gd`、`recipe_card.gd`、`demolition_tool.gd`、`building_progress_presenter.gd`） | 建造手册（分类分页卡片）、虚影预览、红绿原因、鼠标/键盘放置、搬移/拆除确认、施工条与高度/吸附状态；只发命令不写状态 |
| 固定建筑施工 | `godot/src/construction/construction_service.gd`、`build_site.gd`、`build_field.gd` | `SITES` 等级/成本/工期与 `site_work` 倒计时；`BuildField` 按 `build_sites.json` 生成场景施工牌；**默认范围隐藏** |
| 木屋阶段目录 | `godot/src/home_expansion/plan.gd` | 五阶阶段数据与发行上限 `MAX_RELEASED_LEVEL = 3`；施工状态仍归 `ConstructionService`；室内投影由 `room_scene.gd` 按等级切换 |
| 存档 | `save_schema.gd` | `building`（v1：`next_id`、`instances`、可选 `starter_planters`/`starter_planters_packed`）、`economy.site_levels`、`economy.site_work` |

## 3. 各子域玩法与规则

### 3.1 海上自由建造（SEA-BUILDING）

**内容目录**（`godot/assets/data/building_kit_5m.json` + `building_kit.json` + 内置 `planter`/`planter_small`，共 36 个定义，以下菜单可见性均指学齐后的 23 件）：

- **r5 现行 5 m 套件（`building_kit_5m.json`，11 件，全部菜单可见）**：
  - 平台：`workshop_dock` 制造区码头（10 木料 / 4 s / 5×2.5 m，只接在水面层普通平台后沿）、`platform_5x5` 5×5 米木平台（20 木料 / 6 s）。
  - 框架：`wall_5m` 实墙、`window_wall_5m` 开窗木墙、`door_frame_5m` 通行门墙（门洞 1.85×3.1 m）、`post_5m` 层高木柱、`beam_5m` 承重横梁、`railing_5m` 交叉栏杆、`stairs_5m` 27 级连续楼梯（1.5×5 m 水平进深，爬升 H）、`roof_slope_5x5` 斜面屋顶、`roof_flat_5x5` 平顶遮棚。层高统一 5.086335 m。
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

### 3.2 固定建筑升级（SEA-BUILD）

- `ConstructionService.SITES`：
  - `home_cabin` 太阳能木屋：Lv.1→2 20 瓶盖 + 4 木板 + 2 零件 / 18 s；Lv.2→3 45 瓶盖 + 9 木板 + 5 零件 / 30 s；最高 3 级（由 SEA-HOME-EXPANSION 收口，Lv.4/5 规划）。
  - `yokohama_station` 横滨沉没铁道：仅 Lv.1→2（30 瓶盖 + 6 木板 + 4 零件 / 22 s）；默认范围不在开工路径上。
  - `rooftop_planter` 圆弧屋顶农场：Lv.1→2、2→3，zone3 已从主场景移除，属旧/保留内容。
- 流程：报价（`site_next_cost`）→ `begin_site_upgrade(id, expected_level)` 复核等级与库存后一次性扣料（背包 + 保管仓库 `WarehouseService.construction_pay`）并写 `site_work` → 工期结束 `site_work_finished` 升级；离开/关闭面板不中止，重复开工、过期报价、满级、缺料都拒绝。
- 默认范围（`Scope.minimal()`）里 `Economy._process` 只推进 `home_cabin` 一项工程；`BuildField` 施工牌场与「建造计划」页签被隐藏；木屋之外的固定点升级实际不在默认玩家路径上，是旧完整配置与测试保留。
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
- 手册分类分页（每页 10 卡 5×2）：平台 / 框架 / 生活摆件 / 种植（`building_book.gd` 先按 `Catalog.enabled`、再按旅程经历过滤，隐藏空分类，刷新时保留有效选择）；`building_kit_5m.json` 全部可见，`building_kit.json` 仅 decoration 可见。

## 4. 数据与存档

`save_schema.gd` 中建造相关字段：

```text
building: {
  version: 1, next_id: int,
  instances: [ { id, kind, x, z, px, pz, py?, turn, support, left, positioned? } ],
  starter_planters?: bool, starter_planters_packed?: bool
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
| 建造 → 主线/任务 | 入门小任务「第一块自建木板」 | `building.completed` → `Main._complete_journey_task("craft")` |
| 建造 → 牧场/设施 | 施工点等级供电、钓鱼、梯子等前置查询 | `ConstructionService.site_level` → `FacilityService` / `GoalService` |
| NPC → 建造 | 木头叔·造房子委托、船老大·升船（船只归 SEA-SHIP） | `NpcCareers.upgrade_home` → `ConstructionService.begin_site_upgrade` |
| 顶层牧场 → 建造体感 | 共用落装曲线与建筑摆放/投影规则 | `SEA-BUILDING-R39`、`SEA-WORLD` 顶层牧场条款 |
| 建造 → 存档 | `building` 模块与 `economy.site_levels/site_work` | `BuildingService.to_dict/from_dict/validate_snapshot` |

## 6. 当前实现健康度与待收口

**成熟面**：`BuildingService` 规则层独立（无 Autoload/Main/场景树依赖，有注入端口）；目录、几何与承载规则集中在 `building_catalog.gd` + `assembly_rules.gd`；放置/搬移/拆回原子性、落装动画、存档兼容、5 m 规则、UI 集中化均有专项与真实渲染。本轮实测 `workshop-dock`、`building-5m-rules`、`building-save-compat`、`rooftop-ranch-safety`、`home-upgrade-restart` 均 PASS。

**结构性问题（按优先级）**：

1. **概念重名与文档混淆**：`SEA-BUILD`（固定建筑修缮/升级）与 `SEA-BUILDING`（自由建造）名称过于接近；GDD 功能表两行相邻；旧 `SEA-BUILD` 文档大半是继承的旧版木屋/屋顶农场/绞盘站三级成长原文，其中屋顶农场（zone3）已从主场景移除，真实开放的只有 `home_cabin` 的 Lv.2–3。建议在功能表和总览里统一俗称（「固定施工」vs「自建建造」）。
2. **付款端口不一致**：自建建造（`BuildingService`）的 `pay` 注入的是 `Economy.inventory.pay`——**只扣随身背包**；而固定施工/木屋扩建（`ConstructionService`）走 `WarehouseService.construction_pay`（**背包 + 仓库合并**）。`main_story.md` 中「建造付款先用背包再用保管仓库」只对后者成立；两套口径需要在条款中明确并统一（推荐自建也走合并计数，否则大件无法用仓库材料）。
3. **菜单与条款计数有出入**：`SEA-BUILDING-R30` 写「总定义 35 件，菜单可见 22 项 = 10 新结构 + 10 家具 + 2 培养土」；R36 之后新增了 `workshop_dock`（制造区码头），现在实际为 **36 个定义、菜单可见 23 项**（11 件 5 m 套件 + 10 件旧装饰 + 2 件培养土）。条款需要补一条或修订计数，否则读者会以为数字是硬契约。
4. **两代套件并存**：`building_kit.json` 的 12 个 2.8 m 旧结构 + `deck` 只靠 `menu_visible=false` 隐藏，仍能被 API 创建（`api_enabled` 只查 `active`）；`building_catalog.gd` 的 `_load_recipes` 里也仍保留旧 `LEGACY_RECIPES`。长期应清理旧定义或给出退役计划，避免两条内容线（2.8 m / 5.086335 m）继续并行维护。
5. **默认范围里固定施工只剩木屋一条线**：`BuildField` 与「建造计划」页隐藏、`Economy._process` 只 tick `home_cabin`；`yokohama_station`、`rooftop_planter` 两个施工点只剩数据。SEA-BUILD 的状态为 `partial` 是准确的，但应该在功能文档头明确「默认范围只开放 home_cabin 施工，其余为保留数据」，避免和默认体验对照时误以为坏了。
6. **木屋 Lv.4/5 与 GDD 原则的落差**：原则一要求每次升级都有可见变化，Lv.3 两间新房的固定陈设只是陈设（无读书/手作玩法），已由条款诚实标注；后续若按 GDD 的「房屋、农场、船只互相依赖」推进，需要把 Lv.4 二楼、Lv.5 海底房与相应玩法一起设计。
7. **制造区和键盘回归**。建造集成、键盘和五米体验专项已改用当前制造区初始布局、近距开工与方向键行走。楼梯接缝及高层存读见[本轮验证](../development/2026-12-19_home_projects.md)。
