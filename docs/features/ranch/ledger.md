# SEA-RANCH · 顶层牧场经营账本

[主文档中控](../../../GDD_V1.0.md#sea-ranch) · [功能文档](spec.md)

## 登记头

```json
{
  "feature_id": "SEA-RANCH",
  "status": "implemented",
  "owner": "RanchService 持有修复、批次、鸟巢和花园阶段，RanchController 与 HomeProjects 连接屋顶、笔记和建造手册",
  "code_paths": [
    "godot/src/facilities/season_gathering.gd",
    "godot/src/facilities/season_feast.gd",
    "godot/src/facilities/season_table.gd",
    "godot/src/facilities/ranch_service.gd",
    "godot/src/facilities/ranch_controller.gd",
    "godot/src/facilities/rooftop_ranch_zone.gd",
    "godot/src/facilities/round_home.gd",
    "godot/src/facilities/round_home_surface.gd",
    "godot/tests/test_round_home.gd",
    "godot/tools/record_round_home.gd",
    "godot/src/facilities/rooftop_ranch_repair_prompt.gd",
    "godot/src/ui/ranch_panel.gd",
    "godot/tests/test_ranch_life.gd",
    "godot/tools/record_ranch_life.gd",
    "godot/src/building/home_projects.gd",
    "godot/src/facilities/rooftop_pet_view.gd",
    "godot/tests/test_home_projects.gd",
    "godot/tests/home_roof_fixture.gd",
    "godot/tools/record_home_projects.gd",
    "godot/src/building/ui/grove_page.gd",
    "godot/src/facilities/grove_view.gd",
    "godot/src/facilities/grove_geometry.gd",
    "godot/src/facilities/grove_seabirds.gd",
    "godot/src/facilities/grove_story.gd",
    "godot/src/facilities/grove_foliage.gdshader",
    "godot/tests/test_canopy.gd",
    "godot/tests/test_grove_season.gd",
    "godot/tools/record_canopy.gd",
    "godot/src/facilities/grove_deck.gd",
    "godot/src/facilities/grove_colony.gd",
    "godot/src/facilities/grove_cats.gd",
    "godot/src/facilities/grove_letters.gd",
    "godot/src/facilities/grove_porch.gd",
    "godot/src/facilities/grove_trellis.gd",
    "godot/tests/test_grove_deck.gd",
    "godot/src/ui/project_icon.gd"
  ],
  "verification": [
    "round-home", "visual-round-home", "round-home-bake",
    "season-festivals",
    "visual-four-seasons",
    "ranch-life", "rooftop-ranch", "rooftop-ranch-safety", "journey", "save-reset", "visual-ranch-life-video", "home-projects", "visual-home-projects-video", "canopy", "grove-season", "visual-canopy", "grove-deck"]
}
```

## 接口

装配层注入日历、解锁、背包查询与原子交换端口、作物定义。区域动画结束后发送 repair_finished，控制器调用 finish 并更新教程。经营页只读 query，提交 command(配方 ID 或 claim)。存读经 to_dict、validate、restore，场景只保留渲染和交互缓存。[本次交付记录](../../development/2026-12-19_ranch_life.md)

## 设计承接与实施条目

| 条款 | 现行实现 | 证据入口 |
|---|---|---|
| SEA-RANCH-R01 | 灯伯解锁、首次修复任务、测试全开 | journey、ranch-life |
| SEA-RANCH-R02 | 八处独立施工与一次总装 | rooftop-ranch、rooftop-ranch-safety |
| SEA-RANCH-R03 | 复用中央入口、笔记与经营页 | ranch-life、visual-ranch-life-video |
| SEA-RANCH-R04 | 日历日差判断，未领保留 | ranch-life |
| SEA-RANCH-R05 | 六种留种和鱼制肥 | ranch-life、visual-ranch-life-video |
| SEA-RANCH-R06 | 整批结算、满包保留、背包回调重入拒绝 | ranch-life |
| SEA-RANCH-R07 | v1 快照与候选日校验、坏档拒绝 | ranch-life、save-reset |
| SEA-RANCH-R08 | 旧旅程迁移、分区几何回放与站位恢复 | ranch-life、rooftop-ranch-safety |

## 五、楼顶鸟巢与宠物

[接入范围、实测与录像](../../development/2026-12-19_home_projects.md)

| 条款 | 实施与依据 |
|---|---|
| SEA-RANCH-R09 | tend_bird 按阶段交换材料，pet 以日历判定到访。home-projects、visual-home-projects-video |
| SEA-RANCH-R10 | HomeProjects 读取布局并处理拆顶，RooftopPetView 跟随场景节点。home-projects、visual-home-projects-video |
| SEA-RANCH-R11 | validate 与 validate_host 校验日号和建筑引用。home-projects、save-reset |

## 海上乐园五期工程

[实测与录像](../../development/2026-12-19_sea_paradise.md)

| 条款 | 实施与依据 |
|---|---|
| SEA-RANCH-R12 | RanchService.grow_grove 处理支付与重入保护。canopy |
| SEA-RANCH-R13 | WorldClock 日号和 command 的成功领取分支。canopy、ranch-life |
| SEA-RANCH-R14 | GroveView 复用植物工作台的枝干几何和风动，场景本地投影。canopy、visual-canopy、rooftop-ranch-safety |
| SEA-RANCH-R15 | validate 和分期磁盘往返。canopy、save-reset |
| SEA-RANCH-R16 | RanchService.soil_state 取中央修复日与时钟，RanchController 和 HomeProjects 在完工后触发 GroveStory。canopy 验证跨日互切和镜头还权。 |
| SEA-RANCH-R17 | GroveView、GroveGeometry、GroveSeabirds 共同还原树杈、筑巢和栖息。canopy 与 visual-canopy 验证。 |

[缺砖与野鸟剧情实测](../../development/2026-12-19_first_nest.md) 取代早期树池表现，修建各期配方与日数保留。

## 回访与一季经营

[实测记录及录像](../../development/2026-12-19_garden_season.md)

| 条款 | 实施与依据 |
|---|---|
| SEA-RANCH-R18 | RanchService.garden_life 计算当日状态，GroveSeabirds 呈现蛋与练飞，GroveStory 近观。canopy、visual-canopy。 |
| SEA-RANCH-R19 | grove-season 贯通主场景内修复、渔场、作物、留种复种、制肥、五次付款和三次写盘切档。 |

## 从树梢到海面

[设计与实测](../../development/2026-12-19_harbor_life.md)

| 条款 ID | 实施与证据 |
|---|---|
| SEA-RANCH-R20 | GroveStory 复用 CharacterDialogue 与 NpcDialogueRunner。GroveView 将近景遮挡焦点临时移到副巢。canopy、visual-canopy 检查手动推进、焦点、恢复和回访。 |
| SEA-RANCH-R21 | GroveDeck 随花园阶段切换栏杆、步行面、船体边界、花草和导航。grove-deck、rooftop-ranch-safety 覆盖上下通行和切档。 |
| SEA-RANCH-R22 | GroveGeometry、GroveCats、GroveSeabirds 与 GroveColony 由 GroveView 装配。canopy、grove-season、visual-canopy 覆盖落地状态、日龄与实拍。 |

## 灯伯的日常照料与屋顶家书

[实现与验证](../../development/2026-12-19_harbor_life.md)

| 条款 ID | 实现与证据 |
|---|---|
| SEA-RANCH-R23 | RanchService.send_parcel、next_morning、help_repair 与 RanchController.new_day 共用唯一存档。canopy 验证全程离场、重复日信号、寄件等待、切档和观察。grove-season 验证长期经营。 |

## 2026-12-20 · 小满的屋顶家书

[实机验收和版本说明](../../development/2026-12-20_xiaoman.md)

| 条款 ID | 实现与证据 |
|---|---|
| SEA-RANCH-R24 | RanchController.greet、GroveStory.introduced、RanchService.help_repair。ranch-life、canopy、grove-season、visual-canopy 覆盖初见、跨日、回信和读档。 |

## 2026-12-20 · 先给菜搭个家

[跨系统设计](../../systems/garden_to_home.md) · [实施与验收](../../development/2026-12-20_garden_home.md)

| 条款 | 当前实现与核对入口 |
|---|---|
| SEA-RANCH-R25 | GroveLetters、GrovePorch、GroveTrellis 和猫窝共用 garden_life。canopy、grove-season、grove-deck、visual-canopy。 |
| SEA-RANCH-R26 | RanchController.roots_set 与 RanchService._crop_block。canopy、ranch-life、grove-season。 |

## 2026-12-20 · 海上的四季

| 规则 | 实施与验证 |
|---|---|
| SEA-RANCH-R27 | 已实现。SeasonGathering、SeasonFeast、SeasonTable、GroveStory。分季实拍，验证原相机归还与成长线隔离。[四季验收](../../development/2026-12-20_four_seasons.md) |

## 2026-12-20 · 从摆桌到散席

| 规则 | 实施与验证 |
|---|---|
| SEA-RANCH-R28 | 已实现。SeasonTable 与 SeasonMenu 生成分阶段场景。SeasonFeast 按筹备人和节庆座次安排演出角色。[实机与回归](../../development/2026-12-20_festival_tables.md) |

```ledger-update
{
  "feature_id": "SEA-RANCH",
  "from_status": "implemented",
  "status": "implemented",
  "code_paths": ["godot/src/facilities/season_menu.gd"]
}
```

## 2026-12-20 · 从楼顶亮到海面

| 规则 | 实施与验证 |
|---|---|
| SEA-RANCH-R29 | 已实现。RanchService 原状态与变更信号驱动 SeasonGathering、FestivalGarlands。[海边验收](../../development/2026-12-20_shore_lights.md) |

```ledger-update
{
  "feature_id": "SEA-RANCH",
  "from_status": "implemented",
  "status": "implemented",
  "code_paths": [
    "godot/src/facilities/festival_garlands.gd"
  ]
}
```

## 2026-12-20 · 家园四季与冬夜引航

[家园设计](../../systems/ranch.md) · [本版证据](../../development/2026-12-20_home_review.md)

| 条款 | 实施与验证 |
|---|---|
| SEA-RANCH-R30 | SeasonGathering 使用 RanchService 进度。桌席、餐点、挂饰归 SEA-DECO-FEAST-TABLE、SEA-DECO-FEAST-MENU、SEA-DECO-FEAST-GARLANDS。楼体沿用 ORF7 v014，鸟屋沿用 ORF2 v004。 |

### 现行条款阅读顺序

| 内容 | 以这些条款为准 | 早期描述处理 |
|---|---|---|
| 认识小满、修屋、寄件 | R23–26 | R01–03、R12–16、R19–20 里灯伯、逐期施工、生产批数和必须到场的成长条件已更替。保留修缮现场、缺砖和自然发芽 |
| 每日生产、宠物和存档 | R04–11、R23–26 | 生产和宠物仍到场办理。小满负责屋顶，灯伯保留档案服务。旧档兼容不构成新旅程的前置 |
| 树巢、木梯与漂流猫 | R14、R17–18、R21–22、R25 | 动物按阶段和日龄生活，不额外收费。海豹仅预留 |
| 邻里生活 | R27–30 | R28 替换共用长桌。R30 与 SEA-TIME-R17、SEA-AMBIENT-R46 共同限定引航夜 |

## 2026-12-20 · 楼顶散席前的九位邻居

[逐夜设计与人物分工](../../systems/four_seasons.md#neighbors) · [实现与验收](../../development/2026-12-20_festival_neighbors.md)

| 条款 | 实施与验证 |
|---|---|
| SEA-RANCH-R31 | SeasonGathering 传入当晚三人，SeasonFeast 交换原席位，TableGesture 挂在 Character 动作端口。回访、取消、换夜均不写角色位置或花园进度。season-festivals 逐夜查九个独立座位和说话动作，visual-four-seasons 检查实景。 |

## 2026-12-27 · 圆形天台与临海平台

承接 SEA-RANCH-R02、R07、R08、R14、R16、R22、R24、R30。圆楼装配升至 v015，保留原八区与五封来信，二十个沉水楼层仅供观赏。新增后廊、独立护栏、十二段船阻和按阶段变化的藤蔓。每期读档直接恢复。十组回归与实机录制见[分期和验收](../../development/2026-12-27_round_home.md)。

## 2026-12-28 · 楼体与天台同心

| 条款 | 实施与核验 |
|---|---|
| SEA-RANCH-R32 | v016 取代 v015 的直边前台。圆周按 96 段制作，保留八区修缮。RoundHomeSurface 管理坡面、圆周护栏和船阻，GroveDeck 控制左梯门。圆心与缺砖同位，旧档落脚点跟随新码头。详见[三阶段俯视、八阶段读档与实走](../../development/2026-12-28_round_home.md)。 |

## 2026-12-28 · 窗带、楼板与西侧新泊位

承接 SEA-RANCH-R32。正式装配 v017 采用内凹浅色窗带和分段窗楣，码头、上梯支架和楼板分别连接。五个修缮区域的破损表面独立消退，继续沿用原支撑判定。全楼沿地图西向移 8 米，主泊位、楼顶居民和猫台跟随。旧版在楼内、船停旧泊点的存档按新位置恢复。参见[制作与验证](../../development/2026-12-28_round_home_structure.md)。
