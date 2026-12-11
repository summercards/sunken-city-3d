# 2026-12-06 · 收藏品总表与制作总控

[主设计](../../GDD_V1.0.md#sea-keepsake) · [收藏品规范](../features/keepsakes/spec.md#collectible-reference) · [实施账本](../features/keepsakes/ledger.md) · [资料网页](../../../sea-work/outputs/collectibles/collectibles.html) · [资产分账本](../../assets/registry/ledgers/items.json)

现行规则以独立设计 r3 为准，以下各轮制作记录保留当时的实施与验收背景。

## 总表与所有权

- **玩法与制作入口：[收藏品总表](../../godot/assets/data/collectibles.json)**。每款只登记一个基 ID，包含家族、造型要求、图标、质量、估价、能力、可选潜水来源与正式包装路径。`ItemDB` 从总表派生完好、老旧、破损，普通物品仍从 `items.json` 读取；两个来源不能重复登记。
- **资产登记：** `items` 分账本和单件 manifest 只持有同一 AssetID 的资产版本、来源、授权、几何测量与指纹。总表的包装路径必须指向其已登记版本。离线总览是只读派生视图，不另抄一份可编辑表。
- **游戏状态：** `Inventory` 持有数量，`KeepsakeService` 持有选中和实体，`WorldClock` 持有时间。根 v4、`keepsake_*`、品相后缀、`keepsakes` 快照与原有落物语义不换。本轮未改正式关卡摆位、模型或玩家存档。

| 总表字段 | 使用边界 |
|---|---|
| `place_room` | 可以在卧室摆放；已摆物只在装饰模式明确收回。 |
| `mount` | 省略即不挂载；现行支持 `right_hand`。有挂点才验 `HoldAnchor`，手持展示不等于可使用。 |
| `throw` | 可以通过已有抛出命令放下；需要右手能力。 |
| `room_use` | 摆好后，关闭装饰并进入无遮挡的近距才能使用；品相匹配且功能已注册才出现入口。 |
| `held_use` | 实际装备到右手后，通过背包的物品操作使用；不另开背包或快捷键。 |
| `dive` | 不填即不加入自然池。填时按稳定 `rank` 和海域权重抽取；家园定点物仍由场景布置和基 ID 收取记录管理（快照最多记 256 个唯一基 ID）。改变权重会改变该池抽样，普通改名或换包装不会。 |

目前 20 件保留摆放和手持展示。**指针闹钟是已接通的使用样例**：完好或老旧，手持时从背包点「看时间」，或摆好后走近按 E／点操作图标；读取实时游戏时间，不拿走物品、不扣库存。破损闹钟仍可展示，其他未登记功能的物品不冒出使用按钮。本轮不承诺设闹钟、指针实时动画、提灯照明或头／背等其他挂点。

## 单件制作与扩展

从项目根目录运行 [制作总控](../../scripts/collectibles.py)：

```sh
python3 scripts/collectibles.py report
python3 scripts/collectibles.py inspect keepsake_mug
python3 scripts/collectibles.py plan keepsake_mug --version v002
candidate=$(python3 scripts/collectibles.py prepare keepsake_mug --version v002)
# 在候选目录调整 work_order.json 和独立 Blender 源，确认碰撞与握点。
python3 scripts/collectibles.py build "$candidate"
python3 scripts/collectibles.py verify "$candidate"
python3 scripts/collectibles.py check
```

1. **先立项。** 一件东西可叠加多种能力，先写清使用场景、可用品相、实际动作和造型辨识点。新增物从 `prepare <新模型键> --name <名称> --family <家族> --version v001` 起步；只生成未登记的工作单。旧物重制用同一个物品 ID 和 AssetID、提升单件版本。
2. **只在候选内制作。** 默认输出到工程外的 `sea-work/outputs/collectibles/candidates/`，也可用 `SEA_WORK_ROOT` 指定工程外工作根。工作单记录独立源、用途、包装与碰撞。Blender 含按 AssetID 命名的单件网格集合，米制、底面中心、正面 +Y；用公共色板 `PaletteUV`，最多 3200 三角面。`build` 导出该件的 GLB、Godot `.glb.import` 与 PackedScene，并写 `build.json`。首批全量建模和包装脚本只保留用于回顾，在正式工程调用会拒绝写入。
3. **按用途验收。** `verify` 查候选指纹、GLB、PaletteUV、碰撞和可选 `HoldAnchor` 包装契约，结果 `verified_static_only` 不等于实机通过。先在独立候选工作树接入本件差异，再从该工作树用 `scripts/run_verification.py --import-assets` 隔离导入、试装；按该件能力验证造型辨识、拾取／收回、握点和遮挡、已注册功能的正常与拒绝路径，以及相关存读档。不要覆盖正式工作区后再试。需要预览动态件时先扩展生成契约，再制作，不把当前静态出口当成已支持动画。
4. **审阅后才接入正式项目。** 将审核过的新版本源、manifest、GLB、导入设置和包装只接入本件；更新总表版本引用、items 分账本及内容／源／运行索引，保留旧资源与基 ID。新能力由原功能所有者注入命令，不能拿声明当实现。运行 `check`、项目契约与适用玩法专项，再 `report` 刷新离线总览。工具不会发布、覆盖正式模型或修改玩家档。

离线总览默认输出 `sea-work/outputs/collectibles/collectibles.html`；可按名称／ID／家族搜索、叠加能力筛选、查看实际版本与测量，并复制单件命令。页面不在浏览器里执行生产命令。

## 本轮实际验证

- `collectibles.py check`：20 件，退出 0；总表、品相冲突、动作装配、潜水池、正式资产、包装、导入设置、PaletteUV、三角面及源／GLB／包装 SHA-256 对账。用原基线逐值复核 24 个普通物品、20 个收藏品的原字段、200 项海域权重和 20 项家园尺寸；原稳定抽样顺序不变。
- `python3 -B -m unittest tests.tooling.test_collectibles`：10 项，退出 0。覆盖单件隔离、目录和品相键冲突、假功能、握点、几何与草稿门禁。首批 20 件的正式资产仍为 v001。
- 实际用 Blender 生成双耳杯 v002 单件候选，`verify` 退出 0，1084 三角面并输出独立导入设置和包装；本次并未用候选替换正式 v001。另创建「刻纹卵石」脚手架检查新件工作单，未建模、入池或发布。

| 隔离 runner | 退出码与断言 | 实际覆盖 |
|---|---|---|
| `keepsakes` | 0，648/0 | 真实口袋点击和近距 E 读时、破损及未持有拒绝、物品不消耗、干湿落物和既有快照。 |
| `home-seabed-keepsakes` | 0，551/0 | 家园三组 20 个摆点、独立日槽、满包、可达、同日及跨日存读。 |
| `room-decoration` / `room-decoration-restart` | 0，95/0、9/0 | 目录、明确收回、近距不误拾及另起进程加载卧室陈设。 |
| `npc-rules` | 0，655/0 | 物品基 ID 查询改由 ItemDB 后的居民规则回归。 |
| `visual-keepsakes` / `visual-room-decoration` | 0，653/0、99/0 | Metal Forward+ 实窗，共 8 张 PNG；包括手持和摆放两种读时，以及房间图标、预览与读档。 |

逻辑、实窗、最终家园尺寸用例的报告分别位于 `sea-work/verification/20261206-173431-collectibles-runtime-71a826/`、`sea-work/verification/20261206-174142-collectibles-visual-9b077d/` 和 `sea-work/verification/20261206-175636-collectibles-home-table-final-c22ae2/`；各 `report.json` 保存逐项命令和退出码。全部运行先隔离 `user://`。满包、破损、未装备和过场中写盘拒绝属于预期；保留引擎导航精度、退出对象等既有警告，不签零警告。未执行发行包导出、跨平台／手柄和新候选的正式玩法晋升；原保存档案未被读取或改动。

架构与差异格式检查退出 0；正式摆位检查 52 项、0 警告。`check_feature_contracts.py --sync` 与只读检查均退出 1，唯一阻塞是本轮开始前已有的 `godot/scenes/main.tscn` 外链声明顺序差异，与已登记的 HEAD 字节不同。本轮保留现场，不重签场景；按检查器同一投影只更新 SEA-KEEPSAKE 索引项，并核对全部条目一致。51 条仓库外历史证据仅属提示，不计为失败。日志在 `sea-work/outputs/collectibles/`。

## 2026-12-06 · 逐件尺寸标注

- 离线总览每行与单件详情显示**宽 × 高 × 深**：依 Godot 模型局部 `X/Y/Z`，原模型用厘米（陆上、手持、房间及玩家主动丢出物），家园海底定点／自然刷新用等比放大后的米制尺寸。这里量的是可见外形，不是碰撞盒，也不是转过角度后的世界占地。无家园定点或正权重的件不显示海底尺寸。
- `collectibles.py list --dimensions` 可直接查整表；`inspect` 提供米制 `dimensions`；升级工作单的 `base.dimensions` 留下原版本基线，`build`／`verify` 输出候选 `model_size_m`。从正式 GLB 顶点测量并核对 `manifest.godot_bounds`，任一尺寸不一致就拒绝生成总览。家园尺寸按既有 `home_span_m` 与最小最长边 1.70 m 推导，不把同一资产尺寸再写进玩法数据。
- 实测：20 件正式 GLB、manifest 边界一致，`check` 退出 0；总控单元测试 13 项，退出 0；双耳杯 v002 单件候选重新用 Blender 导出并静态核对尺寸，已有候选也能用新版 `verify` 查看尺寸。不晋升资产。
- 报表脚本验证 20 行同时显示两组尺寸，并覆盖搜索、能力筛选和单件详情（模拟 DOM，非浏览器截图）。浏览器临时验证目录的清理被保护规则拦下，目录保留，该次浏览器运行不计为通过。
- 隔离 `home-seabed-keepsakes` 551/0、exit 0，证据 `sea-work/verification/20261206-230953-collectible-dimensions-home-44c7b9/report.json`；无非预期错误，保留原导航精度与 ObjectDB 退出警告。没有改游戏代码、模型或玩家档；本轮未重拍游戏实窗、未做发行包导出。
- 架构、索引投影和格式检查通过。全仓契约同步及只读校验均只报既有的 `godot/scenes/main.tscn` 指纹差异（exit 1）；未修改主场景或重签指纹。

## 2026-12-07 · 地球仪与角色同尺度图

- 用正式默认角色及地球仪包装，在同一正交机位、同一地面线展示。角色站姿（脚底至发顶）1.8943 m；地球仪原模型宽 × 高 × 深为 26.8 × 37.4 × 24.4 cm，家园海底版为 1.61 × 2.25 × 1.47 m。
- 成图 `sea-work/outputs/collectibles/globe-character-scale.png`；隔离验证 `sea-work/verification/20261207-100026-globe-character-scale-final-fce52e/report.json`，Metal Forward+ 实际渲染 1440 × 860、exit 0，无错误或警告。该图只比较外形尺度，不是关卡镜头，未变更模型、碰撞、正式摆位或存档，也不替代玩法与可达性验收。

<a id="collectibles-reference-update"></a>
## 2026-12-09 · 独立设计完善及资料双向关联

- 正式设计仍为 [SEA-KEEPSAKE spec.md](../features/keepsakes/spec.md#collectible-reference)，修订 r3，不新设重复 FeatureID。补充玩家使用流程、数据字段、尺寸与物理口径、保存上限、扩展验收流程，以及 R20（潜水包裹）、R21（房间阻挡与底座）、R22（资料双向关联）。在 [实施账本](../features/keepsakes/ledger.md) 逐条区分已有实施、历史证据和待验缺口。
- [默认资料网页](../../../sea-work/outputs/collectibles/collectibles.html) 增加设计资料导航，直接链接 GDD、独立设计稳定章节、实施账本、配置总表、资产分账本与制作文件。生成器按当前项目根生成本地文件链接，附项目相对路径；浏览器若限制本地链接，仍可用编辑器打开。补齐 `supports_place` 标记与筛选、底座承托约束、地球仪独立转子登记等展示，不复制第二份物品数据。页面仍为只读。
- 本轮静态验证（2026-12-09，基线 HEAD `be00d554` + 工作区）：`python3 scripts/collectibles.py check` 20 件通过、exit 0；`python3 -B -m unittest tests.tooling.test_collectibles` 14 项通过、exit 0；`python3 scripts/collectibles.py report` exit 0，生成现行 20 件快照。核对 5 份文档的正向链接与网页 9 条反链全部指向同一套现行资料；`check_architecture.py` 0 issues，差异格式检查退出 0。此次只修改项目文档、网页生成器、工具测试和本次生成器的资源指纹，不运行或修改游戏内容、模型、用户摆位与玩家存档。历史玩法验证不冒充本轮新实测。
- 全仓契约检查：修改前 18 issues（17 项既有资源 SHA-256 漂移、1 项旧功能索引）；修改后已执行 `check_feature_contracts.py --sync`，因 17 项既有漂移 exit 1，未能写入派生索引；正式只读复检仍为相同 18 issues，新增 0 项。仅定点登记本轮经核验的 `scripts/collectible_dashboard.py` 指纹，其他漂移保留待对应改动审阅，未批量重签或绕过同步门禁。
