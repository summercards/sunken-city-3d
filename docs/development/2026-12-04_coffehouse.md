# 海上咖啡屋 coffehouse v001（2026-12-04）

[主文档](../../GDD_V1.0.md) · [功能账本](../features/asset/ledger.md) · [命名表](../features/asset/building_names.md) · [场景账本](../../assets/registry/ledgers/scenes.json)

## 结论先说

按用户提供的参考图（`Clipboard_Screenshot.png`，1254×1254，sha256 `7fd9588f…de38`），
在 **Blender 5.3.0 内经 Blender MCP（safe mode 开启）** 完成一艘**船形咖啡屋**的建模、
室内结构与物件、组装下落动画、逐组件打包与账本登记。设施名 **coffehouse**，AssetID `SEA-SCENE-CFH`。

- 源：`art_source/scenes/coffehouse/v001/coffehouse.blend`（890,648 bytes，sha256 `f8d3f768…6c50`）
- 组件：**50**（建筑结构 24 / 固定设施与陈设 23 / 花草 3），静态实例 **60**
- 阶段：**源级（`source_verified_runtime_pending`）**，Godot 接入 **未做**，`runtime_path` 为 `None`
- 契约：`scripts/check_feature_contracts.py` 登记前后均为 **54 issues，零新增**（源资产 1287 → 1338）

## 用户要求与落实

| 要求 | 落实 |
|---|---|
| 用 Blender 的 MCP 在 Blender 内完成 | 全部几何经 `execute_blender_code` 在运行中的 Blender 会话里创建；建模脚本在 `tools/blender/coffehouse/`，`mcp_build.py` 分 architecture / interior / assembly 三阶段送入 |
| 按 skill 要求制作 | 现行 `sea-scene-component-authoring` + `sea-blender-scene-standard`；PaletteUV 单格、四材质角色、外链共用色板、集合=AssetID、底部中心原点、正面 −Y |
| 海上建筑规范 | `building_class: above_water`；水层按 `tools/apply_water_layer.py` 登记：总成 `amphibious/entity`，船壳等 `surface/part`，水下龙骨 `submerged/part` 并进 `UNDERWATER_VISUAL_COMPONENTS`，屋顶植物 `none/none` |
| 账本含室内结构和物件 | 23 件家具与陈设各自独立 AssetID（吧台、咖啡机、磨豆机、手冲壶、蛋糕台、豆罐、吊杯架、货架、床、床头灯、挂画、净水设备等），全部进 `scenes.json` |
| 组件从上到下落下的组装动画 | `spring_drop_v4`，222 帧 / 24 fps，固定正交镜头，60 个实例全部只对 `location` Z 打关键帧 |
| 不做草对象 | 交付范围显式排除；`delivery_scope.excluded` 记有「草对象（游戏内刷）」 |
| 不制作海水部分 | 无海水网格；`delivery_scope.excluded` 记有「海水网格」 |
| 尽量还原设计稿 | 尖船头、三段船舷、船头咖啡杯徽标、护舷浮球、船尾排水管、L 形吧台与四张吧凳、卧室舱拱门与圆角窗、屋顶咖啡园、橙白条纹顶棚与扇贝前檐 |
| 整体带倾斜风格化 | 倾斜只落在船体舷侧外飘、顶棚立柱与旗杆外倾、顶棚布面下垂、种植箱与货架微倾、招牌与菜单板斜挂；承重主体保持水平垂直。例外登记在 `component_plan.json` 的 `form_style_notes`（现行 skill 为「工整优先」） |
| 邻近色搭配、单件不只一种颜色 | 共用已登记色板 `SEA-PALETTE-COZY-64`（`sea_cozy_8x8_512.png`），未新建、未复制进包；木色组 / 橙米组 / 蓝绿组 / 叶绿组邻近配色 |
| 设施名 coffehouse 记录在账本 | `scenes.json` 的 `SEA-SCENE-CFH`（name「海上咖啡屋 coffehouse」）、`current_source_index.json`、两个 building views、`building_names.md` 水上第 22 栋 |

## 实测数据

### 几何（`verification.json`）

| 项 | 值 |
|---|---|
| 母版网格对象 | 810 |
| 多边形 / 三角面 | 39,346 / 72,946 |
| 闭合流形网格 | 810 / 810 |
| 边界边 / 线边 / 非流形边 / 非流形顶点 / 游离顶点 / 反绕边 | 0 / 0 / 0 / 0 / 0 / 0 |
| 展开实例三角面（参考装配） | 99,102（校验脚本另计 99,104，差 2 为统计口径） |

### PaletteUV 与材质（`validate.json`，`passed: true`）

16 项检查全通过：全部母版网格有 PaletteUV、落在 8×8 单格内、既是活动编辑层也是渲染层、
无未申报额外 UV 层、材质读 PaletteUV、图片用 `Closest`、色板外链未打包、单一共用色板文件、
材质不超过四个 SEA 角色、无未用材质、无展示网格混入母版、发光体不与本体混材质、
发光体命名清晰、本体至多三材质槽、发光体单材质。

材质角色实际使用：`SEA_Matte` / `SEA_Metal` / `SEA_Gloss` / `SEA_Emission`；`non_sea_role_materials`、`unused_materials`、`showcase_leaks`、`mixed_emission_objects` 均为空。

### 组装动画（`spring_drop_v4`）

| 项 | 值 |
|---|---|
| 帧范围 / 帧率 | 1–222 / 24 fps |
| 静态实例 / 动画实例 / 有关键帧实例 | 60 / 60 / 60 |
| 七阶段到位数（帧 1/42/86/126/166/205/222） | 0 / 1 / 7 / 14 / 22 / 44 / 60（严格递增） |
| 末帧与静态总成偏差 | 0（`final_mismatches` 空，`MATRIX_TOL=1e-4`） |
| 竖直运动采样 | 13,320 帧样本，0 错误 |
| 最小画外余量 | 0.16 m |
| 最小连续穿越上沿帧数 | 2.58 |
| 可见性轨道 | 无（部件靠画外入场，不做显隐） |

落地最晚 218 帧（`vine_plant`），早于 `AIRDROP_END=222`。

### 打包与重开

- 50 个独立组件包 `components/<key>.blend` + 50 个 `export/v001/<key>.glb`
- 优化副本 `export/v001/coffehouse_optimized_v001.blend`（891,123 bytes，sha256 `cf108efb…07e6`）
- `finish.py verify` 重开 50 个独立包 + 优化副本，全部 `passed`
- 渲染验收：`hero / front / right / back / top`（外观）与 `bar / cabin / plan / dollhouse / roof`（室内剖视）共 10 张
- 动画成片：`promo/coffehouse/coffehouse_assembly_spring_drop_v4.mp4`（222 帧 PNG → H.264）

## 尺寸基准与例外

采用参考图的紧凑船屋体量，**不是**阳光房同族的 4.9 m 净高：

| 项 | 值 |
|---|---|
| 船体长 / 宽 | 9.4 m / 4.8 m |
| 船底 / 水线 / 甲板顶 | −0.9 m / 0.0 m / +0.9 m |
| 登船踏台地板顶 / 板底 | +0.3 m / +0.1 m（只用于水上临水平台） |
| 吧台净高 / 屋顶板底 / 屋顶顶 | 2.3 m / 3.2 m / 3.4 m |
| 舱门净宽 / 净高 | 0.8 m / 1.5 m |
| 吧台台面 / 吧凳座面 | 1.8 m / 1.5 m |
| 约略最高点 | 5.7 m |
| 板厚（船壳 / 甲板 / 墙壳 / 屋顶 / 台面 / 玻璃 / 门 / 顶棚布 / 踏台 / 踏步） | 0.2 / 0.2 / 0.2 / 0.2 / 0.1 / 0.04 / 0.06 / 0.03 / 0.2 / 0.08 m |

角色胶囊按 `godot/src/avatar/avatar_dimensions.gd` 的 `BODY_RADIUS=0.22`、`BODY_HEIGHT=1.30`
（注释写明是玩法包络，不随视觉体型缩放）。1.5 m 净门洞与 2.3 m 净高据此留出，
**但只验证了 Blender 表现与几何**。

`stylized_form` 用 `rule_version: 2`，只登记 `bodies` 与 `bevel_profiles`；
`check_stylized_form.py` 结论「0 项超限，0 项跳过」。

## 未验证 / 待办

`contact_dimensions.not_verified` 四项，均未签：

1. **承重与支撑接触** —— 到位判定只比世界矩阵，不代表支撑或碰撞接触验证
2. **角色净空** —— 未测 Godot 角色能否通过门洞、吧台与舱内
3. **碰撞及穿插** —— 未做碰撞体，未测实例间穿插
4. **Godot 接入** —— `runtime_integration: pending`，未导入、未建预制体、未签 WalkArea / 泊位 / 航行 / 潜水

另有：

- `reference_license: pending_user_reference_rights_review` —— 参考图授权待用户确认
- `visual_acceptance: pending`（账本 `visual_acceptance: user_review_pending`）—— 渲染图待用户审阅
- 优化副本 `visual_comparison: pending`

## 契约基线说明

`scripts/check_feature_contracts.py` 登记前后都是 **54 issues**（`--sync` 与不带参数版本一致），
其中包含 `tools/apply_water_layer.py` 的 `runtime hash drift`（本次为登记 `SEA-SCENE-CFH` 水层规则而改了该文件）
与若干既有 `runtime hash drift` / `broken link`。这些是**既有基线问题**，本次未顺手覆盖或批量重算哈希掩盖，
只保证不新增。源资产数由 1287 增至 1338，差值 51 即 coffehouse 的 1 条总成 + 50 条组件。

## 复现命令

```bash
# 1) 经 Blender MCP 建几何（需先启动 Blender 并开启 MCP）
~/.workbuddy/blender-mcp-venv/bin/python tools/blender/coffehouse/mcp_build.py --validate
~/.workbuddy/blender-mcp-venv/bin/python tools/blender/coffehouse/mcp_build.py

# 2) PaletteUV / 材质校验
/Applications/Blender.app/Contents/MacOS/Blender -b art_source/scenes/coffehouse/v001/coffehouse.blend \
  --python ~/.workbuddy/skills/sea-blender-scene-standard/scripts/validate_sea_scene.py

# 3) 打包 / 渲染 / 动画 / 验收
B=/Applications/Blender.app/Contents/MacOS/Blender
S=art_source/scenes/coffehouse/v001/coffehouse.blend
F=tools/blender/coffehouse/finish.py
$B -b $S --python $F -- package
$B -b $S --python $F -- render
$B -b $S --python $F -- animation
$B -b $S --python $F -- verify --require-packages

# 4) 登记账本
python3 tools/blender/coffehouse/register.py
python3 scripts/check_feature_contracts.py --sync
python3 scripts/check_feature_contracts.py
```

## 第二轮修改（2026-12-04 晚，用户按参考图反馈 5 条）

用户反馈原文：「二楼的种植需要有培养土和木头箱子，一楼的棚子太大了往里收一点，灯笼没有，旗子位置不对，
部分穿插穿模的 bug 要修复，咖啡店里的装饰要工整。」

对照参考图（sha256 `7fd9588f…de38`，1254×1254）裁剪放大逐区域核对后，改动如下：

1. **屋顶种植箱加培养土与木箱**（`plants.py`）：改成敞口浅木箱（四壁 + 底板 + 四边箱沿压条 + 三道铁箍带 + 咖啡豆徽标），
   培养土面抬到只比箱沿低 0.055 m（`PLANTER_SOIL_Z = 0.245`），表面再起 5 处小土堆，俯视与斜视都能看到成片深色土；
   咖啡树主干起点下沉到 `-0.05`，摆放标高改到 `ROOF + 0.045 + 0.30`，根颈落在土面以下、树从土里长出。
2. **一楼顶棚往里收**（`fittings.py`）：`y_front` 从 `-3.05` 收到 `-1.78`（前伸由 2.5 m 收到 0.77 m），
   `x` 由 `[-2.45, 1.55]` 收到 `[-1.30, 1.60]`，条纹由 9 条改 8 条；后缘直接搭在屋檐封檐板上，不再落在屋面内。
3. **补灯笼**（`furniture.py` + `house.py`）：灯笼尺寸加大（玻璃罩半径 0.115、高 0.30，灯罩整体 `Emission` 发光），
   原点改到顶部吊环；摆位从船外的 `(-4.35, -2.95)` 改到吊灯臂末端 `(-3.35, -1.00, 3.28)`，落在船头护栏内侧上方。
4. **旗子位置修正**（`fittings.py`）：参考图里该物件是**挂在屋顶左前角檐口下的竖直橙色咖啡豆幡**，不是插在甲板上的横飘旗。
   原实现把旗杆插在甲板 `(-3.55, -1.45)`、旗面横向飘出船外；现改为挂在檐口梁外侧
   （`x ∈ [-2.28, -1.44]`、`z ∈ [2.68, 3.22]`），两根短吊杆 + 顶部金色挂饰，幡面朝正面竖直展开。
5. **修复穿插穿模**（逐项量世界包围盒确认后修）：
   - 屋顶木架立柱从 `y = ROOF_Y0 + 0.45` 后移到 `ROOF_Y0 + 1.00`，不再插在种植箱内；布幔同步收窄。
   - 屋顶绳栏四边内缩 0.10 m，前侧柱不再压种植箱。
   - 绳梯从穿过屋顶板的 `x = 4.35` 移到屋顶右端之外 `x = ROOF_X1 + 0.22`，顶端改为绳圈挂在檐口梁外侧。
   - 网兜从挂在绳梯上（`y = -0.25`）移到舱体右墙外侧（`x = CABIN_X1 + 0.14, y = 0.95`），不再与绳梯相交。
   - 菜单板从 `x = 1.36` 移到承重柱正面 `x = 1.30`、缩到 0.80×1.10，不再与舱门相撞。
   - 顶棚立柱从 `(-2.75, -2.20)` 移到 `(-2.85, -1.00)`（船头护栏内侧甲板），柱身不再与吧台 / 边桌区域重叠；
     斜拉绳改到船头甲板，不再擦灯笼。
   - 边桌从压在船头护栏上的 `(-1.75, -1.80)` 移到 `(-1.85, -1.15)` 护栏内侧。
   - 咖啡豆幡右端收到顶棚左端之外，两者不再重叠。
6. **咖啡店装饰工整化**（`house.py`）：吧凳改等距 `x = -1.20 / -0.50 / 0.20 / 0.90`、去掉随机旋转；
   船头长凳、屋顶木箱 / 豆袋 / 喷壶、种植箱与咖啡树全部去掉 `r=` 歪斜摆放，对齐网格；盆栽移到吧台左端台面。

### 第二轮重跑结果

- 三阶段经 MCP 重建成功（`Component collections ready 50` → `Saved coffehouse.blend`）。
- 源文件更新为 897,193 bytes，sha256 `88d74cdf7e22463dd5641d230f0c1442a756f343aba8c23f129b6bc1a5431652`。
- 母版 **823** 个网格全部闭合流形，40,104 多边形 / 74,278 三角面，边界边、线边、非流形边、非流形顶点、
  游离顶点、反绕边均为 0；展开实例 57,298 多边形 / 104,718 三角面。
- `finish.py verify --require-packages` 通过：60 个实例、末帧与静态总成 0 偏差、竖直运动 13,320 帧样本 0 错误、
  最小画外余量 0.16 m、最小连续穿越上沿 2.58 帧；50 个独立包与优化副本重开全过。
- `validate_sea_scene.py` 16 项 PaletteUV / 材质检查全过（`passed: true`）。
- 10 张规范视图、222 帧动画与 `promo/coffehouse/coffehouse_assembly_spring_drop_v4.mp4` 已重出。
- `register.py` 重新登记 51 条源记录（哈希随源文件更新）；`check_feature_contracts.py --sync` 与不带参数版本
  均为 **1 issue**，即 `tools/apply_water_layer.py` 的 `runtime hash drift`——该登记项的 `audit_note` 已自述
  「本行哈希对应 HEAD 提交字节；本地工作副本另有未提交改动，待提交后重新登记」。本次未重算哈希掩盖它。

## 第三轮修改（2026-12-04 下午，用户按截图反馈 3 条）

用户反馈原文：「里屋缺少装饰，这里的净水桶穿模了要调整一下。调整后导入游戏，制作好规范的阻挡，
顶蓬往里收一点，然后角度高一些。」

1. **净水桶穿模修复**（`house.py`）：摆位改到 `(3.55, -1.05)`，贴在舱体正面窗下墙外、整体落在甲板内。
   复测世界包围盒 `min[3.29,-1.41,0.90] max[4.29,-0.81,1.80]` 已完全在甲板内，不碰舷墙与登船踏步。
   *遗留观察*：改位后净水设备在 Cabin 视图里挡住床铺下半部分。用户只要求「不穿模」，此项已达成，
   未擅自再调摆位；如需让床铺完整可见，要用户另行指定。
2. **里屋补装饰**（`house.py`）：在舱体左墙外侧（墙面 `x = CABIN_X0 = 1.70`，朝 −X）补挂画、藤蔓、
   货架与吊灯，物件绕 Z 转 `−90°` 让正面转向 −X，全部贴墙不外飘、不与吧台 / 菜单板相交。
   **复用已登记组件，未新增组件** —— 单套件组件预算 50 已满。
3. **顶棚往里收 + 角度抬高**（`fittings.py`）：`AWN_Y_FRONT` 由 `-1.78` 收到 `-1.63`、
   `AWN_Z_FRONT` 由 `2.80` 抬到 `3.02`；徽标随之移到 `(-0.15, -1.34, 3.22)`、倾角 `0.72`。
   参数已同步进 `component_plan.json` 的 `dimensions.awning_*` 与 `form_style_notes`。

## 第四轮：导入游戏、制作阻挡、布置进主场景（2026-12-05）

用户指令原文：「完成后布置在游戏中」。

### 4.1 导入与包装

- 50 个组件各自 `godot/assets/models/facilities/coffehouse/<key>/<key>.glb` + `godot/scenes/components/facilities/coffehouse/<key>.tscn`。
- 总成包装场景 `godot/scenes/facilities/coffehouse.tscn`（`sea_supply_zone.gd`，`zone_id = "coffehouse"`，
  `asset_id = "SEA-SCENE-CFH"`，`water_layer = amphibious / entity`），64 个组件实例。
- 碰撞由 `godot/tools/author_coffehouse_collision.gd` 从**实际几何**派生（`ActorCollision` layer 8192、
  `HullContact` layer 4096），未手写碰撞盒。

### 4.2 水面阻挡（`BlockerSet`）

`target_path` 一开始只指向 `hull_shell_002`，但登船踏台局部 z 1.84..3.44 伸出舷墙外沿（船壳到 2.20）
整整 1.24 m、y −0.32..0.90 完整落在水线带内却不在阻挡里 —— 船能直接开进踏台底下。
改为 `NodePath("../Visual/Structure")` 后派生包络从 `z −2.20..2.20` 扩到 `z −2.20..3.40`，
踏台伸出段覆盖率 100%。`Visual/UnderwaterVisual`（keel）标了 `visual_only`，`BlockerSet._scan` 会跳过。

### 4.3 行走面坐标系（踩过的坑）

`walk_area.gd:176-180` 的 `area_span()` 与 `floor_y()` 都由同一个 `local_surface_height` 开关控制
「是否相对本节点」。coffehouse 的**局部原点 y=0 就是水面**（Blender z=0 为水面），摆进主场景时
节点 y 必须等于 `WATER_LEVEL = 1.12`。三个 WalkArea 全部开 `local_surface_height = true`，
`surface_y` 保持局部标高 0.94 / 0.35 / 0.35。关掉这个开关（默认）会把 `surface_y` 当绝对世界高度，
导航面掉到水面下 0.18 m（甲板）/ 0.77 m（踏台），`native_route` 的 `ENDPOINT_TOLERANCE = 0.25` 直接判空。

### 4.4 布置进主场景

- 摆位由 `godot/tools/probe_coffehouse_placement.gd` 实测 15 个候选点净空后选定 **(95, 1.12, 60)**：
  离最近既有结构（`tropical_flower_house`）净空 18.18 m（主场景按真实网格 AABB 复算 17.98 m，
  差异来自包络常量取整）、离岸线形状 64.77 m、离家园 112.4 m、离海上补给站实测位 32.7 m。
- `godot/scenes/main.tscn` 加 ext_resource 与节点（`unique_id = 2026120401`，
  `transform = Transform3D(1,0,0, 0,1,0, 0,0,1, 95, 1.12, 60)`）。
- `godot/assets/data/zones.json` 插入 `coffehouse` 条目（15 → 16 条）。
- `godot/src/core/play_scope.gd` 白名单加 `"coffehouse"` —— 不加会被 `_apply_play_scope` 整栋隐藏并
  `PROCESS_MODE_DISABLED`，泊位、行走面和水面阻挡一起失效。
- `docs/features/world/placed_positions.md` 加一行；`scripts/check_placed_positions.py`
  → **PASS: 52 placed structure(s), 0 warning(s)**（原 51 → 52）。

### 4.5 验收结果

| 脚本 | 结果 |
|---|---|
| `godot/tools/verify_coffehouse_scene.gd` | **82 checks / 0 errors** |
| `godot/tools/verify_coffehouse_blocking.gd` | **20 checks / 0 errors** |
| `godot/tools/verify_coffehouse_main.gd` | **29 checks / 0 errors** |
| `godot/tools/capture_coffehouse.gd` | **11 checks / 0 errors**，6 张实际场景截图 |
| `godot/tests/test_formal_facility_berths.gd`（纳入 coffehouse 后） | **106 checks / 0 failures**（见 4.12） |
| `scripts/check_placed_positions.py` | PASS 52 / 0 warning |
| `check_stylized_form.py --plan` | 0 项超限 / 0 项跳过 |

主场景级实测：`_zone_nodes` 12 个区块（含 coffehouse）；默认最小范围下可见、未被禁用；
甲板导航面世界高度 **2.060**（= 水面 1.12 + 局部 0.94）；泊位 → 甲板可达域导航路径 **38 点**、终点偏差 0.000；
船头（不可达域）导航拒绝 points=0；靠泊交接成功（`dock_above_water = 0.35`，`park_above_water = 0`，
`park_in_docking_box = true`）；coffehouse 阻挡已并进 `_water_shapes`（208 个形状）。
**不需要**登记进 `godot/tests/fixtures/berth_acceptance.json`。

### 4.6 实际场景截图验证

`godot/outputs/coffehouse/01_overview.png` … `06_stern.png`（1600×900）。跑法必须是
`--script res://tools/capture_coffehouse.gd -- --skip-title --nosave`：

- `--skip-title`：标题屏（`StartScreen`，CanvasLayer layer=100）不是场景节点，而是 `main.gd:477`
  在 `_ready` 里动态 new 的，只在不带 `--skip-title` / `--capture` 时才建。不传它，SEA 大字和
  「开始游戏」会压在画面上。
- `--nosave`：存档里角色在卧室里。跳过标题屏后读档会走 `main.gd:3744` →
  `room_controller.resync_inside()` → `_hide_outdoor()`，把 `World/SeaStructures` **整个容器**藏掉
  （11 个设施全部 `in_tree=false`）。这是正确的游戏逻辑（人在屋里当然看不见屋外），不是 bug。

六张图逐张核对：船体水线正确（无悬空/沉没）、三段船舷与条纹顶棚完整、吧凳四张对齐、
顶棚立柱不压吧台、净水桶在甲板内不穿模、踏台伸出舷外且略高出水面、泊位锚标在踏台上、
里屋有床铺/床头灯/挂画、屋顶木架与布幔与种植箱齐全、无材质丢失、无漂浮碎片。

### 4.7 既有体检脚本的两处假阳性（未改脚本，如实登记）

`godot/tools/audit_facility_access.gd` 对 coffehouse 三个 WalkArea 各报 flag
（`surface_at_or_below_water` / `walk_over_water` / `walk_under_covers_deck`）。取证结论：**脚本局限，不是 coffehouse 的 bug**。

1. **高度取错**：脚本第 135 / 140-141 / 257 / 265 / 322 行直接读 `float(area.get("surface_y"))`
   当世界高度，**不走** `walk_area.gd:180` 的 `floor_y()`。coffehouse 开 `local_surface_height = true`，
   真实世界高度是 1.12 + 0.94 = 2.06，脚本按 0.94 算，于是 `floor_lo/hi = 0.64..1.24` 那条带在世界里
   **找不到任何几何**，全部 flag 由此而来。
2. **`nav` 缺方法**：脚本调 `water_navigation.gd`（55 行，只有 `is_open_water` / `is_geometric_water`）
   不存在的 `plan_route_to` / `segment_clear`，`_audit_landing` 中途抛 SCRIPT ERROR 中断、返回默认空字典，
   所以报告里 **全部 11 个有泊位的设施** `landings` 都是 `[{}]`。

同一批 flag 在既有设施上普遍存在：`godot/tools/probe_audit_false_positive.gd` 实测项目里有 **32 条**
WalkArea 用 `local_surface_height = true`（如 `rooftop_arcade` 的 `surface_y = 0.086` → `floor_y() = -9.300`）。
**决定不改脚本**：改它会动到其它 10+ 个设施的既有报告基线，属于超出本次任务范围的改动。

### 4.8 账本运行时字段

- 新建 `tools/blender/coffehouse/make_runtime_manifest.py` → `art_source/scenes/coffehouse/v001/export/v001/runtime_export_manifest.json`
  （5 sources / 50 components，全部哈希现算，不手写）。
- `register.py` 补齐总成行的运行时字段：`runtime_path` / `prefab`（均为 `godot/scenes/facilities/coffehouse.tscn`）、
  `runtime_sha256` / `prefab_sha256`（`df1678dc…3c25`）、`runtime_version = v001`、`optimization_manifest`、
  `collision = {walkable_deck: true, water_blocker: "hull_and_structure_geometry"}`、`interactive = false`、
  `consumer_features` 加 `SEA-WORLD`、`stage = source_runtime_verified_provenance_pending`。
  组件行保持源级字段（各自的 glb/prefab 哈希在 `runtime_export_manifest.json` 里）。
- 重新登记 **51** 条源记录。

### 4.9 契约校验现状（未掩盖）

`check_feature_contracts.py --sync` 一度报 **6 issues**（5 条 runtime hash drift + zones.json content ID drift）。
按 `scripts/refresh_runtime_inventory.py` 的规则「只处理能追到提交的文件；未跟踪/未提交的一律跳过」，
本轮先把改动提交（`7b5cbf9e`），再登记哈希，**没有用重算哈希的方式掩盖任何 drift**：

| 文件 | 旧 → 新 | 依据 |
|---|---|---|
| `godot/assets/data/zones.json` | `cd9cd0e66ca1` → `87b9551a6ec8` | `7b5cbf9e` |
| `godot/scenes/main.tscn` | `700bba1ec1fc` → `2f10aad77ef9` | `7b5cbf9e` |
| `godot/src/bootstrap/main.gd` | `b9dbd0b6c227` → `d2ab50930055` | `c1cd41c9` |
| `godot/src/core/play_scope.gd` | `8856627dec2f` → `a0d230d676fc` | `7b5cbf9e` |

`content_index.json` 的 `zones.json` `ids` 由 15 条更新为 16 条（新增 `coffehouse`，原有 15 条相对顺序未变）。

上面第 5 条 drift 是 `tools/apply_water_layer.py`：它的第一轮改动（coffehouse 的 CFH 水层分类规则 +
`SEA-SCENE-CFH-KEEL` 进 `UNDERWATER_VISUAL_COMPONENTS`）此前一直停在工作区未提交 —— 这正是第二轮基线里
那 1 条 issue 的真身。本轮先随 coffehouse 一起提交（`c4aed2cb`），再登记哈希（`b1188012`）。

最终 `--sync` 与不带参数版本均为 **0 issues**：
`PASS: 47 features, 1338 source assets, 2920 runtime resource hashes; 0 issues; 51 external evidence links unverified`。
（那 51 条 NOTE 是既有的仓库外证据链接，脚本本身不做事后可达性断言，与本轮无关。）

### 4.10 派生登记过期（改 `component_plan.json` 之后必须重跑 `refresh-motion`）

第三轮改过 `component_plan.json`（`dimensions` 补顶棚新尺寸 `awning_front_y_m` / `awning_front_z_m` /
`awning_back_y_m` / `awning_back_z_m`，`form_style_notes` 补净水桶摆位与里屋装饰说明），但当时只跑了
`check_stylized_form.py`，**没有重跑派生登记**。结果是 `asset_manifest.json`、
`runtime_export_manifest.json`、`package_report.json` 三处的 `plan` 哈希全部过期，`finish.py verify
--require-packages` 真的报出来：

```
RuntimeError: 验收发现 1 项错误：路径、大小或 SHA-256 不匹配：art_source/scenes/coffehouse/v001/component_plan.json
```

修复：

1. `finish.py refresh-motion` 同步派生登记（`plan` / `catalog` / `component_instances` / `optimized_blend` /
   `scenes` / `motion_revision`），并**断言 50 个组件母版与静态 GLB 原哈希不变**。
   它会重写 `coffehouse_optimized_v001.blend`（900133 → 899027 bytes），**但不会更新 `package_report.json`**。
2. `finish.py verify --require-packages` 重新通过（`passed = True` / `errors = 0`）。
3. `make_runtime_manifest.py` 两处 assert 改为**从磁盘现算哈希**。原先它读 `package_report.json` 的登记值
   并断言一致，于是被自己的 assert 拦住两次（`component_plan.json` 与 `coffehouse_optimized_v001.blend`）。
   改成现算 + 逐条比对登记值，report 过期时如实打印注意信息，而不是静默沿用一个文件已不具有的哈希。
4. 重新生成 `runtime_export_manifest.json`，与文件实际哈希逐条核对：**不一致总数 = 0**
   （sources 5/5、optimized_blend、runtime_scene、50 个组件 glb + staging 全部 OK）。

**教训**：`component_plan.json` 是一份会被改动的手写源，任何改动之后都必须重跑 `refresh-motion` 再跑
`verify`；`package_report.json`（在仓库外 `sea-work/coffehouse_v001/`）不会跟着 `refresh-motion` 更新，
所以读它登记值的地方都要改成现算。

`refresh-motion` 重写了 optimized blend 之后，Godot 侧运行时资产未受影响（已实测，见 4.5 / 4.6）：
场景 82/0、阻挡 20/0、主场景 29/0、截图 11/0、`test_core` 422/0。

### 4.11 截图脚本不能在 `--headless` 下跑

`capture_coffehouse.gd` 要 `await RenderingServer.frame_post_draw` 再 `get_texture().get_image()`，
`--headless` 没有渲染上下文，**帧永远等不到**，进程跑到超时被杀（exit 137 + stdout 全空）——
和「GDScript parse error」的表征一模一样，容易误判成脚本坏了。

正确跑法（两个参数都不能少，理由见脚本头部注释）：

```
/Applications/Godot.app/Contents/MacOS/Godot --path godot --resolution 1600x900 \
  --script res://tools/capture_coffehouse.gd -- --skip-title --nosave
```

`--skip-title`：标题屏（`StartScreen`，CanvasLayer layer=100）不是场景节点，而是 `main.gd:477` 在 `_ready`
里动态 new 的，不传会盖住画面。`--nosave`：存档里角色在卧室里，跳过标题屏后读档会走
`main.gd:3744 → room_controller.resync_inside() → _hide_outdoor()` 把 `World/SeaStructures` 整个容器藏掉
（11 个设施全部 `in_tree=false`）—— 这是正确的游戏逻辑，不是 bug。

### 4.12 纳入正式泊位套件（`test_formal_facility_berths.gd`）

原先 coffehouse 只由 `verify_coffehouse_main.gd` 覆盖，不在项目通用泊位套件里。本轮把它加进
`supports` 与 `zone_ids`：

```gdscript
"coffehouse/main": "World/SeaStructures/coffehouse/WalkAreas/Walk_coffehouse_platform",
```

支撑节点选 `Walk_coffehouse_platform`（`Landing_main` 的父节点，承载整个登船踏台）。套件从 97 checks
涨到 **106 checks**（+9：挂载跟随 4 项 + 进场净空 1 项 + 交接/行进中交接/登船 3 项 + 远处船体拒绝 1 项）。

**已反向验证这 9 项确实在执行**，而不是静默跳过：把支撑路径临时改成 `WalkAreas/DOES_NOT_EXIST` 后，
套件立刻报 `FAIL coffehouse/main missing dock support`（103 checks / 2 failures），改回即恢复。
（套件只在失败时打印，正常项不输出，所以不能只看「没报错」就认为跑到了。）

#### 顺带查出一条既有偶发断言（与 coffehouse 无关，未修）

复跑时发现 `zone1/main rejects distant hull` **不稳定**：

| 运行 | 结果 |
|---|---|
| 6 次（含一次改动前提交 `c1cd41c9` 的对照） | 5 次 `FAIL zone1/main rejects distant hull`，1 次通过 |

它测的是「把船挪到泊位外 20 m 后 `transfer.hull_at_berth()` 应为 false」。在改动前的 `c1cd41c9` 上同样复现，
**确认与本轮改动无关**。但它不是稳定基线红，而是**偶发** —— 既有交付记录里写的「`formal-facility-berths` 97/0」
不准确，本轮如实更正。本轮**没有改这条断言**（属家园栈桥泊位，不在 coffehouse 范围内，改动需另立一轮）。
6 次运行中 coffehouse 的 9 项从未失败。


## 第五轮：净水设备改挂船尾外侧（2026-12-05）

用户指令：「净水设备挪到船外面来悬挂」，并确认舱门与屋顶**保持「仅作展示」**（沿用 `rooftop_arcade` 先例，
不改门扇开合与绳梯）。用户同时在两个选项里选了：挂在船尾横梁外侧、移除角色碰撞。

### 5.1 为什么只能改一个组件

单套件组件预算 **50 已满**，不能新增独立吊架组件。所以吊具（背板 / 托架 / 吊带 / 立柱 / 吊环）
全部并进 `water_purifier` 组件本身，摆位只在 `house.py` 一行：

```python
a('water_purifier', 5.08, -0.45, 0.50, 4, 'furniture', r=pi / 2, delay=16)
```

绕 Z 转 `+90°` 后正面（滤芯/屏幕）朝船外 `+X`，背板贴 transom。

### 5.2 实测几何与间距（不是按包络估的）

`water_purifier.manifest.json` 实测局部包围盒（含吊具）`x[-0.35, 0.74] y[-0.362, 0.25] z[0, 1.19]`，
摆位后世界 `x[4.830, 5.442] y[-0.800, 0.290] z[0.500, 1.690]`：

| 相对物 | 间距 | 说明 |
|---|---|---|
| transom cap 外表面 x=4.82 | **0.010 m** | 不穿模也不悬空 |
| 救生圈 y 下沿 0.475 | **0.185 m** | 初版 `oy=-0.35` 只 0.085 m，太贴；改 `-0.45` |
| 排水管 y 上沿 −1.010 | **0.210 m** | 两侧最均衡 |
| 水面 z=0 | 底面高 0.50 m | 未浸水；顶 1.69 m 略高于船体接触带上沿 1.6 |

**教训**：我第一版按手算包络估「离救生圈 0.29 m」，实测只有 0.085 m —— 救生圈是「环半径 0.30 + 管半径
0.075 = 外沿 0.375」，不是按 0.30 算的。**间距一律用实测包围盒复核，别用估算。**

### 5.3 碰撞与可达域

- 净水桶从 `author_coffehouse_collision.gd` 的 `ACTOR_SOLID` 移除（船外没有可行走面，留着只会在船外生成
  实体三角面）。重新派生后 `per key` 已无 `water_purifier`。
- `verify_coffehouse_scene` 的「净水桶本体」阻挡断言改为两条：
  「净水桶原甲板位已腾空」与「船尾外挂点无角色实体」，checks **82 → 83 / 0**。
- 甲板可达矩形 45 个 / 1.514 m²（`free` 7.575 → 7.593 m²）；导航多边形 **750 → 1045**；
  泊位→甲板路径 **38 → 43 点**（原位腾空后路径变宽）。

### 5.4 重跑 `mcp_build` 必须三段按序全跑

第一次只重跑 `interior` + `assembly`，`finish.py package` 报 **82 项**「仍有未应用的 BEVEL 修改器」。
根因：`architecture` 段调 `initialize()`（全清后重建），而 `interior` 段调 `recover()` **只恢复
`PARTS` 引用、不清旧对象**，重跑就产生 `.001` 副本（`stool base arm 1.001`、`grinder base.001` 等）。
**正确做法是三段按序全跑**（`architecture` 的 `initialize()` 会清空）。

### 5.5 产物与验收

链路：`mcp_build`（三段）→ `finish.py package`（50 组件 / 64 实例）→ `analyze_walkable.py` →
`build_coffehouse_scene.py` → 同步 GLB → `--editor --quit` 重新导入 → `author_coffehouse_collision.gd`
→ `finish.py verify --require-packages` → `register.py`。

**50 个 GLB 里只有 `water_purifier.glb` 字节变化**（126160 → 179240），其余 49 个完全一致。
重跑 `mcp_build` 会重新保存每个组件 `.blend`，所以 50 个 `manifest.json` 的 `source_sha256` 都变了，
但逐字段比对确认**只有净水桶的 `bounds` / `material_roles` 真变**，其余 49 个几何完全一致。

| 检查 | 结果 |
|---|---|
| `verify_coffehouse_scene.gd` | **83 / 0** |
| `verify_coffehouse_blocking.gd` | 20 / 0 |
| `verify_coffehouse_main.gd` | 29 / 0 |
| `capture_coffehouse.gd` | 11 / 0（6 张截图已逐张查看） |
| `test_core.gd` | 422 / 0 |
| `test_formal_facility_berths.gd` | **106 / 0** |
| `finish.py verify --require-packages` | 通过 |
| 契约 `--sync` / 只读 | **0 issues** / 0 issues |

截图确认：净水桶挂在船尾外侧、吊挂立柱可见、高于水面、与救生圈有明显间隙；舱室窗下原位已腾空、床铺完整可见。

## 第六轮：放大、加宽、四座位与咖啡师

2026-12-05。用户原话：「太小了，放大1.68倍，然后船的宽度太遍了，要更宽一些，就是最小边的那一面。椅子是可以坐的。里头增加一个npc 坐上去后可以对话」。承接第五轮的净水设备外挂、舱门及屋顶仅展示决定。本轮换为 **coffehouse v002**；对应 SEA-ASSET-R108 / SEA-WORLD-R100 / SEA-MOVE-R49 / SEA-INTERACT-R35 / SEA-RESIDENT-R29 / SEA-SAVE-R30，不另造功能树或资产 ID。

### 尺度、源文件与组装动画

以 Blender 局部水线原点 `(0,0,0)` 作轴心，用户指定长、高 ×1.68，本轮短水平轴在此基础再加宽 25%（×2.10）。`mesh.py` 将尺度写入网格顶点、保留实际倒角；`house.py` 同步实例位置。独立圆形陈设、吧凳、吧台和低位码头按游戏角色及船的使用尺度处理，不把非均匀缩放施加到正式物理根。玩家、玩家小船及通用胶囊尺寸不变。

| 实测 / 契约 | v001 | v002 |
|---|---:|---:|
| 船壳包围盒长 × 最小水平边（不含外伸码头） | 9.5949 × 4.4065 m | 16.1194 × 9.2537 m |
| 甲板承托高于水线 | 0.94 m | 1.5876 m |
| 低位登船踏台 | 0.35 m | 0.35 m |
| 甲板连通角色中心域 | 约 1.514 m² | 10.3104 m² |
| 独立组件 / 静态实例 | 50 / 64 | 50 / 64 |

`art_source/scenes/coffehouse/v002/coffehouse.blend` 经 Blender 5.3.0 MCP 安全模式完整重建，941,735 bytes；SHA-256 `f411b22a115620216754d94ac675e414e9a6a6984406b4b55573d05af99e2519`。880 个母版网格全部闭合流形、41,728 多边形／77,176 三角面；展开装配 118,144 三角面。逐面 PaletteUV 使用原 `sea_cozy_8x8_512.png`，四个共享材质角色、16 项材质检查全部通过。50 独立 Blend 包及优化副本重开通过，无新海水、草对象或人物几何。尺度与局部挂点的计划值见 `component_plan.json.layout_revision`，最终几何以实测 bounds 为准。

新版 `spring_drop_v4` 保持固定正交镜头与 1–222 帧 / 24 FPS，64 件仅 Z 轴入场、两次衰减回弹，末帧无位姿差。14,208 个实例帧样本 0 错误，最小画外余量 0.16 m。已渲染 222 帧并交付 [v002 组装成片](../../promo/coffehouse/coffehouse_v002_assembly_spring_drop_v4.mp4)（1,065,236 bytes），原视频保留。收尾经 FFmpeg 完整解码，800×800、H.264、24 FPS、222 帧、9.25 秒，退出码 0。安全模式的 AST 数量限制通过分阶段裁去无关函数满足，没有关闭安全模式；放大件初次超出 20 m 画外落差门禁时，调整固定镜头取景并重新打包，未放宽门禁。动画为 Blender 源和展示成片，不新增游戏内播放触发、建设状态或费用。

源级证据：`sea-work/coffehouse_v002/{verification.json,validate.json,package_report.json,walkable.json,animation_ordered_frames.json}`，规范十视图 `hero/front/right/back/top/bar/cabin/plan/dollhouse/roof.png` 及 222 个动画帧。沿用本设施计划的 `stylized_form.rule_version=2` 及已登记形体例外，当前 `check_stylized_form.py --plan` 为 0 项超限／0 项跳过，校验器 `--selftest` 的 33 个反例、正例及 v2 轮廓检查均通过。参考图授权和用户视觉确认仍 pending，未以源级检查替代人工美术签署。

### 正式游戏装配、阻挡与通路

- 原 `main.tscn` 未改，保持既有 `World/SeaStructures/coffehouse`、区块及泊位身份。参考位和实测位沿用[摆位账本](../features/world/placed_positions.md)。`zones.json` 只更新说明，不改变参考位。`build_coffehouse_scene.py` 在带标记的仓库外候选工程生成装配，审阅后只回填咖啡屋目标资源，不重写 Main。
- 50 个稳定组件包装场景引用 `godot/assets/models/facilities/coffehouse/<key>/v002/<key>.glb`；旧运行 GLB 和旧碰撞文件保留。导入坐标为 Blender `(x,y,z)` → Godot `(x,z,-y)`，旋转保留完整 Basis。复查发现净水器等四个侧挂件曾因矩阵行列序误转，已修生成器，重新派生碰撞；新增逐个实例完整 Basis 对照，而不只验原点。最终船尾设备滤芯、屏幕朝外，救生圈分开可见。
- `godot/scenes/components/surface_collision/` 新增 `coffehouse_actor_collision_v002.scn`（角色 layer 8192，35,539 三角面）、`coffehouse_hull_collision_v002.scn`（船体 layer 4096，8,247 三角面），更新 `coffehouse_layout.json`。水域占用另从实际结构及伸出的净水设备派生；外挂净水器无角色实体，水下龙骨仍只有观赏职责。可见六级踏步配连续实体坡，坡角约 27.47°。实体坡宽 `x=[1.40,3.12]`，导航中心带 `x=[1.68,2.80]`（设施局部米制）。导航声明 `scene_collision=true`、`local_surface_height=true`；角色中心域已经扣胶囊净空，`body_radius=0` 不做二次缩边。
- `analyze_walkable.py` 对真实三角面按 0.08 m 栅格核支撑、障碍和五点承托，从坡顶做连通搜索，52 个甲板矩形合 10.3104 m²、低踏台中心域合 2.816 m²；四个 Stand 都可到达。低踏台落点局部参考 `(2.26,0.35,7.28)`，停船标记 `(2.26,0,9.70)`，实际位置服从场景变换。正式船体停船和外侧 6 m 进场无实体相交；船壳／低踏台水域覆盖率 84%／100%，最近其它海面结构 `floating_shop` 净空 13.92 m。卧室及屋顶仍不开放，也不生成对应可走面。

### 椅子与咖啡师实际玩法

在 `godot/scenes/facilities/coffehouse.tscn` 中四张 `bar_stool_025`–`028` 各自安装 `Seat`、`Stand`：座面距各自凳底 0.72 m，面朝吧台（Godot −Z），起身点在凳外侧 +Z 0.66 m；咖啡师局部参考站点 `BaristaStand=(-0.65,1.5876,-1.28)`。`coffehouse_gameplay.gd` 绑定这四个独立凳子交互和一个复用 `NpcActor` 的站立店员，人物不烘进模型。

实际流程：靠岸按 E 上岸 → 手动走坡上甲板 → 走到某凳外侧，按 E 或点击提示坐下 → 松键再按 E 或点图标交谈 → 关闭对白后仍坐着，默认起身（Q 可切换交谈/起身，方向键也可请求起身）→ 沿实际通路走回踏台按 E 返船。站立与船上不开放咖啡师对白，不开新模态座位菜单或点击自动走路。

`ActorController` 拥有唯一 `bar_seated`，仍属岸上模式；`bar_entry_feet` 检查同层、朝向侧、目标与当前落脚支撑、胶囊净空及接近扫掠。坐姿暂停行走和站立碰撞，独立 `bar_seated_action.gd` 提供屈膝和手臂姿态；`bar_standing_feet` 重新检查 Stand 及进入时脚点，没有安全候选则不强行恢复胶囊。Main 统一 E/点击/近距提示，`Interactor.require_release()` 与释放观察避免一次按下穿透坐下→交谈或关闭对白→起身；工具、船岸交接和对白期间方向键均不越过坐姿限制。

咖啡师 ID `coffehouse/barista`，台词「欢迎。今天海风正好，坐一会儿再出发吧。」复用 `CharacterDialogue`；不加入七名持久居民及其日程、好感、礼物或订单。存档只写原 v4 `game.player` 的安全起身点，不改变实时坐姿，不新增 NPC/座位/对白字段；无安全点明确拒绝写档，成功恢复时清除座位及对白、失败读档保留现场。专项真实写读隔离槽位，玩家正常存档未动。

### 最终实测与回归

Godot 4.7.2，全部运行验证经 `scripts/run_verification.py` 隔离用户数据执行。结论取以下实际日志，不把只编译或引擎退出 0 当作完整通过：

| 检查 | 范围与结果 | 退出码 |
|---|---|---:|
| `coffehouse-import` | 50 组件、880 surfaces、64 实例及完整 Basis；0 错误 | 0 |
| `coffehouse-scene` | 137/0；可达域、实体、座位、挂点、局部跟随 | 0 |
| `coffehouse-blocking` | 94/0；船体、码头、屋顶/水下职责及实际进场 | 0 |
| `coffehouse-main` | 最终 33/0；正式实例、区块、四凳导航、实际泊位 | 0 |
| `coffehouse-gameplay` | 115/0；真实按键/点击、四凳往返、长按、模态、受阻、存读及返船 | 0 |
| `visual-coffehouse` | 25/0；Metal Forward+ 实窗，8 张 1280×720 PNG | 0 |
| `parity` | 422/0（旧规则对照，不代替正式运行） | 0 |
| `formal-facility-berths` | 106/0（含咖啡屋；旧家园远船偶发断言本轮未失败） | 0 |
| `character-space-save` | 11/0 | 0 |
| `npc-rules` | 655/0 | 0 |
| `npc-save` | 381/28，既有失败，详见基线 | 1 |

实际报告（2026-12-05 17:11–17:31，基于 `74db6a9f` 加本轮已审阅的工作树改动；改前基线为同提交的独立干净工作树）：

- [v002 最终资源、场景、阻挡、玩法与实窗批次](../../../sea-work/verification/20261205-172143-cfh-v002-release-24d920/report.json)。其中初次 Main 32/0 但因测试为取原始 transform 额外实例化第二个 Main、退出仍有两项资源占用，runner 正确判失败。测试修为唯一 Main 实例入树前读取 authored transform，未改生产逻辑；最终 Main 单独复验见 [33/0 终验](../../../sea-work/verification/20261205-172817-cfh-v002-main-final-4d5a9c/report.json)。其余五个专项以前一批通过值为准。178 个本轮 Godot 改动文件与两份对应验收副本实际字节一致。
- [集成回归](../../../sea-work/verification/20261205-171119-cfh-v002-regression-eead5c/report.json)；[改前 74db6a9f 的 npc-save 基线](../../../sea-work/verification/20261205-172521-cfh-v002-npc-save-baseline-d2fbb0/report.json)。两次均 381 检查／28 失败、退出 1；28 条断言失败标签及 26 条 SCRIPT ERROR 逐条一致。旧基线额外有 15 条与 zone2 贴图、Terrain3D 类等有关的导入/资源错误，当前没有新增错误标签。失败涉及旧天台草地站点/高度及重复建平台的存档前置，不改旧套件或其它设施来迁就本轮。此对照只说明已见失败不是本轮新增，不签全居民或全存档通过。
- [实际游戏全景](../../../sea-work/verification/20261205-172143-cfh-v002-release-24d920/project/outputs/coffehouse/01_overview.png)、[船尾](../../../sea-work/verification/20261205-172143-cfh-v002-release-24d920/project/outputs/coffehouse/06_stern.png)、[实际坐姿](../../../sea-work/verification/20261205-172143-cfh-v002-release-24d920/project/outputs/coffehouse/07_seated.png)、[咖啡师对白](../../../sea-work/verification/20261205-172143-cfh-v002-release-24d920/project/outputs/coffehouse/08_barista_dialogue.png)。同目录另有正面、吧台、泊位与屋顶花园四图。截图以 `--skip-title --nosave` 的新开局取景，没有读写玩家正常槽位。实窗为脚本驱动实际渲染；完整键鼠往返另由玩法专项验证，不把截图等同人工游玩验收。

本轮仍有 Godot 导航体素半径取整和现有 UI 锚点警告，专项无未预期错误。未执行全工程全部验证入口、全体型/装扮坐姿矩阵、手柄和跨平台性能检查；参考图授权、优化副本定量视觉同一性及用户美术确认不签。封闭舱室、屋顶通行与游戏内咖啡买卖不属于本轮范围。

### 资产登记与交付追溯

经 `make_runtime_manifest.py` 和 `register.py` 将 `SEA-SCENE-CFH` 且仅其所属的 51 条记录更新至 v002，保留旧源 `previous_source` 与历史版本。`assets/registry/ledgers/scenes.json`、`current_source_index.json` 及命名表对齐；分类仍为水上功能建筑，水下龙骨独立观赏。运行总成 `godot/scenes/facilities/coffehouse.tscn` 的 SHA-256 为 `873142eba01a48c4468d26b38289cf28bc85a79db88b684c401c8024c540156f`。

`art_source/scenes/coffehouse/v002/export/v002/runtime_export_manifest.json` 逐条核对 260 个源、导出和运行文件哈希（含 50 个源组件、50 个导出 GLB、50 个运行 GLB、50 个 `.import`、50 个包装场景及总成和碰撞支持），无不一致；100 个源导出/运行 GLB 均不含内嵌图片或纹理。六本功能账本仅追加对应条款，不将整体功能状态提升为已全面验收。最终运行库存依据已审核提交的实际字节定点补登，结果如下。

实现及资产提交为 **`0f39239b`**（`feat(coffehouse): 放大加宽咖啡屋并接入坐席与咖啡师`），基于 `74db6a9f`。提交前已核查 178 个 Godot 改动文件与两份终验副本一致；提交后再次按 `git show` 的真实字节核对全部 179 个目标运行/验证文件。旧库存的六项变化均能追溯到此提交、且旧登记哈希匹配改前提交：

| 原登记路径 | SHA-256 前缀（旧 → 新） |
|---|---|
| `scripts/run_verification.py` | `044a2e7d93dc` → `ad5b395efc5b` |
| `godot/assets/data/zones.json` | `87b9551a6ec8` → `9a38f2ed419f` |
| `godot/src/bootstrap/main.gd` | `d2ab50930055` → `ca347f40d85f` |
| `godot/src/interaction/hover_card.gd` | `48d3b087b3ec` → `21864b77f1df` |
| `godot/src/player/actor_controller.gd` | `c6efcd22a8b1` → `43535f4cd142` |
| `godot/src/player/character.gd` | `27abe8a1a6b7` → `271ba3ca648e` |

运行库存另补登本次 173 个此前未登记的路径（含组件 GLB、导入设置、包装场景、新版碰撞与实际运行/验证脚本及新增 UID），共 2920 → **3093** 条。没有删除旧库存行或改写其他资源；六项旧登记保留历史 SHA-256，新增资源引用原有 AssetID 或明确运行文件所有者。资产分账本无需再发新 AssetID。详细报告哈希、实际退出码及失败基线写入 `runtime_resource_inventory.json` 的 `runtime_verification_evidence.runtime_verified_coffehouse_v002`。

| 最终管理检查（2026-12-05） | 实际输出摘要 | 退出码 |
|---|---|---:|
| `check_feature_contracts.py --sync` | 47 features / 1338 source assets / 3093 runtime hashes；0 issues | 0 |
| `check_feature_contracts.py` | 同上，0 issues | 0 |
| `refresh_runtime_inventory.py`（只读） | drift 0 / untracked or uncommitted 0 / missing 0 | 0 |
| `check_placed_positions.py` | 52 个结构，0 失败／0 警告 | 0 |
| `check_architecture.py` | 25 个独立服务，0 issues | 0 |
| `check_test_api.py` | 35 个退役成员、65 处旧引用、1 个此前恢复，0 新问题 | 0 |

契约两次仍列出 51 条既有仓库外历史证据链接 NOTE，不将其视为当前功能失败。本次新增六个 runner 入口已登记到相应功能账本和派生 `docs/generated/feature_index.json`，没有把整体功能状态升为 verified。正式主场景及 v001 文件与改前提交逐字节一致。回滚应从 `74db6a9f` 按咖啡屋所属文件和资产登记审阅恢复，不能用整树重置覆盖用户后续布置。

复验运行入口（在项目根）：

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot python3 scripts/run_verification.py coffehouse-import coffehouse-scene coffehouse-blocking coffehouse-main coffehouse-gameplay visual-coffehouse --label cfh-v002
```

新版生产工具默认 `SEA_CFH_VERSION=v002`；上方历史首版命令仅供追溯，复建旧版时应在隔离候选工程中显式选择旧版本，不能覆盖已确认的正式 Main 或 v001 回滚源。

## 第七轮：咖啡师阿汐

2026-12-05 · 为原咖啡师补名字、来历和本地 NPC 行为。**阿汐**以前在渡船上当修理学徒。船退役后，她用船上剩下的木料搭起吧台，留着旧船舷上的擦痕，也习惯给路过的人留一把空凳。玩家可在游戏里听到她讲船长留下钥匙的往事。保留 `coffehouse/barista` 的身份、原棕色丸子头和米白马甲外观；不加入七位持久居民，不改变建筑、座位、玩家相机或主场景位姿。对应 SEA-RESIDENT-R30、SEA-INTERACT-R36、SEA-UI-R62、SEA-SAVE-R31。

### 店员行为、会话与存档

- `godot/src/npc/coffehouse_barista.gd` 继承 `NpcActor`，在现有 `BaristaStand` 下工作。06:00–10:59 备豆、11:00–16:59 理杯、17:00–05:59 收台；沿吧台内原站与局部 +X 0.45 m 的工作点短距离往返，朝向与步态随实际行动。三点探地只允许局部甲板高度带内的可通行支撑，再用 `CharacterMotor.move_ground` 执行胶囊扫掠；阻挡则停步并尝试返回，不写坐标抄近路。该短路线不开放给玩家，店员也不新增玩家碰撞障碍。
- 使用实例注册的备豆、理杯、收台及点头手势，只驱动现有角色表现节点，不修改玩家动作、不生成杯子或交易。玩家在任一吧凳坐定后中断工作、朝实际座位点头；交谈时停止走动、退出对白仍面向坐席，玩家起身后继续工作。
- `godot/src/interaction/coffehouse_gameplay.gd` 将名字和动态近距焦点接入四席原入口。另一次 E 或点击开始对话，读完问候选择「这船有故事吗？」、「今天这杯是什么？」、「聊聊海上的日子」或「就坐一会儿」。首访、完成聊天后同日回访、雨天问候，以及早/午/晚咖啡有所不同；本次对白锁定开始时的时段和天气。复用 `NpcDialogueRunner` 和 `CharacterDialogue`，以会话及页面验证选择，支持方向键/Tab、确认键或鼠标。ESC 退出仍坐着；设施隐藏、离树、回标题时清理会话，不自动复开。
- 主场景只注入读时钟/天气和可用状态，`ActorController` 仍拥有玩家座位、站立碰撞和起身。正常保存只写原 v4 安全站点，不打断进行中对白；槽位不存在或校验拒绝时保留会话，成功读档恢复站姿并按恢复后的时间重新决定工作，旧选项与回访标记不持久化。没有咖啡订单、购买、礼物、关系结算、联网或大模型依赖。

### 实测与边界

证据时间 2026-12-05 20:42–20:58，Godot 4.7.2；基于 `fc0b1702` 和本轮差分。实际验证通过工程隔离入口执行，不读取玩家正式槽位。

| 专项 | 实测结果 | 退出码 |
|---|---|---:|
| `coffehouse-gameplay` | **165/0**；三时段工作、实体步距、受阻及返位、四席从泊位实走、四分支的键鼠选择、长按/过期选项、隐藏与恢复、读写隔离槽及返船 | 0 |
| `visual-coffehouse` | **36/0**；Metal Forward+ 实窗，11 张 1280×720 图；包含阿汐在实际工作点的动作、玩家坐姿、姓名、选项和身世页 | 0 |
| `coffehouse-scene` / `coffehouse-main` / `formal-facility-berths` | 137/0、33/0、106/0；设施原装配、摆位及泊位连通回归 | 0 / 0 / 0 |
| `actor-presentation` / `npc-rules` | 31/0、655/0 | 0 / 0 |
| `character-space-save` / `save-boundaries` / `title-screen` | 11/0、180/0、40/0 | 0 / 0 / 0 |
| `npc-conversation` | 旧屋顶夹具缺草皮节点和 `ROOF_Y`，在主对话断言之前中断；改前源码对照完全相同 | 124（改前同为 124） |

[玩法终验](../../../sea-work/verification/20261205-204651-cfh-axi-footing-5d6d73/report.json) · [实际渲染](../../../sea-work/verification/20261205-204921-cfh-axi-visual-36cc0f/report.json) · [正式回归](../../../sea-work/verification/20261205-204921-cfh-axi-regression-548ad3/report.json) · [改前居民对话对照](../../../sea-work/verification/20261205-205430-cfh-axi-conversation-baseline-fbe86a/report.json)。改前将四个有改动的原生产脚本恢复到 `fc0b1702` 字节后，25 条失败标签、77 条错误记录与当前完全相同；不修改旧屋顶夹具来让咖啡屋验收变绿。之前记录的 `npc-save` 历史问题未重跑，不视为修复。

首轮玩法 165 项中四项失败：移动前误用泊位的五点平地落脚检查，脚边采样读到真实板缝的 45° 倒角，把已供移动承托的甲板判为堵塞。改为本通道的前方支撑筛查及真实胶囊扫掠后 **165/0**，实体栏杆/障碍仍阻停，不修改通用泊位安全规则或原场景几何。

[阿汐工作实拍](../../../sea-work/verification/20261205-204921-cfh-axi-visual-36cc0f/project/outputs/coffehouse/09_barista_at_work.png) · [四个聊天话题](../../../sea-work/verification/20261205-204921-cfh-axi-visual-36cc0f/project/outputs/coffehouse/10_barista_topics.png) · [渡船故事](../../../sea-work/verification/20261205-204921-cfh-axi-visual-36cc0f/project/outputs/coffehouse/11_barista_story.png)。实窗由脚本定位拍摄、用正式键盘打开/推进对话；实际从泊位步行的证据单独由玩法专项提供。不签全工程运行、旧居民档、手柄、其它分辨率及跨平台表现；这不是新增 Blend/GLB，未重导模型或重制组装动画。

### 交付登记

角色实现与四项功能条款提交 `a5208032`，基线 `fc0b1702`。运行库存按已提交字节更新 5 条、补登 3 条，7 个脚本匹配各自隔离终验副本，新增 UID 匹配独立编辑器输出。未改资产主记录、场景几何或主场景摆位。功能契约 `--sync` 与只读复核均为 47 项功能、1338 项源资产、3096 条运行哈希、0 issues，退出 0；51 条仓库外历史链接仍为 NOTE。摆位 52 处、0 警告；库存无漂移及遗漏，架构边界通过。未推送远程。

## 第八轮：咖啡棕船身与随风挂件

2026-12-06 · 用户反馈原船身偏浅，要求从公共色盘重配，并让灯笼等适合的对象有动态。对应 SEA-ASSET-R109、SEA-AMBIENT-R37、SEA-WORLD-R101。基线为 `dc4b7bb2` 及改前工作区只存在的 `main.tscn` 外链声明顺序差异；该文件在本轮始终不写不暂存。

### 调色、分件与动效

- 主色由 `sea_cozy_8x8_512` 的 `bark`（`#8C5436`）承担，水线色带和防擦木换 `darkwood`（`#704536`），上侧过渡与焦糖舷口为 `wood_dark`（`#AD6F3D`）和 `wood_mid`（`#C78748`）。舷墙仅改外脸，内侧浅木、甲板、浅色杯徽、条纹棚、上层轮廓和全部固定物件保留；不触及公共色盘图或公共材质。按面整体平移已有 `PaletteUV` 岛，33 个船壳网格中 15 个、共 1,908 面换格；实际 GLB 的位置、法线、索引缓冲全同，非目标 UV 缓冲不变。不重烘碰撞。
- v003 独立母版、优化件及船壳包只导出一个新版 GLB；49 个其它分件仍用 v002 源和运行字节。同一 50 组件、64 个实例、77,176 母版三角面及 118,144 展开三角面，原 222 帧落装时间线末帧归位仍通过；不重新编码历史落装视频。这次交付的新视频是游戏内环境动效，不是落装动画。
- 八组硬挂件各自错相：船头灯笼绕灯臂下的真实连接点钟摆，玻璃发光与笼身共动；三盏吊灯仅拉长可见绳段至屋板底面，并从该支点小幅摆动；三只吊杯独立带杯耳轻晃，杯杆不动；船尾网兜依墙切向摆，挂钩不动。床头灯、栏杆、设备、护舷、救生圈、绳梯和船体不摇动。其余纯表现为幡面连豆标、扇贝篷边、屋顶双幅布幔沿固定边软动，四株咖啡树、两处藤蔓和盆栽根部固定、末端随风。`Visual/Breeze` 在游戏中自动运行，隐藏或暂停时停止推进；树、布与挂件不增加交互、物理、存档或新的全局风所有者。
- 正式 `godot/scenes/facilities/coffehouse.tscn` 的外观 `asset_version=v003`，布局仍为 v002；两个实体 `.scn`、布局 JSON、原 Main 场景外部挂载、E 路线与阿汐代码不变。动画相位改变前后占水矩形实测相同，实体和泊位位姿不变。

### 验收与实拍

| 层级 | 本轮实测 | 退出码 |
|---|---|---:|
| Blender／公共色盘 | 母版、优化件、50 个独立包重开；41,728/41,728 面岛合规，16 项材质与 UV 检查通过；10 个原摄像机渲染 | 0 |
| `coffehouse-import` | 新版依正式导入脚本入库，50 组件、880 个表面、64 个实装实例；33 个船壳网格的顶点与位置保持，15 个换色目标均匹配公共色盘；错误 0 | 0 |
| `coffehouse-scene` | 210/0：八组挂点、错相、幅度；十一组局部风动、自动启用、隐藏／暂停、占水矩形与固定支座 | 0 |
| `coffehouse-blocking` / `coffehouse-main` / `formal-facility-berths` | 94/0、33/0、106/0，原码头、船壳进泊和回程 | 0 / 0 / 0 |
| `coffehouse-gameplay` | 165/0：四席往返，阿汐动作、对白与既有存读档 | 0 |
| `visual-coffehouse` | 59/0：Metal Forward+、17 张 1280×720 实景图；船色同机位对照，灯笼、咖啡豆幡及屋顶的同机位相位像素差；船头、吧台、屋顶三个连续 96 帧镜头 | 0 |

[源级重开](../../../sea-work/coffehouse_v003/verification.json) · [色盘面岛检查](../../../sea-work/coffehouse_v003/validate.json) · [同机位对比](../../../sea-work/coffehouse_v003/coffehouse_v003_palette_comparison.png) · [12 秒实拍](../../../sea-work/coffehouse_v003/coffehouse_v003_gameplay_breeze.mp4)。视频为 1280×720、24 fps、288 帧，完整解码无误；同机位保留相同实际光照、海面和镜头。拍摄期用可复现的局部相位固定镜头，不替代自动播放专项。

2026-12-06 15:18–15:35 隔离证据：[重新导入](../../../sea-work/verification/20261206-151835-cfh-v003-engine-probe-ec8241/report.json) · [正式设施与交互回归](../../../sea-work/verification/20261206-153013-cfh-v003-validation-5b373f/report.json) · [图像与视频相位](../../../sea-work/verification/20261206-153013-cfh-v003-visual-e2e360/report.json)。首次复制在本机 Python 的宿主复制后端里发生目标路径冲突，未启动 Godot；改用系统 Python 后隔离导入成功，正式工作区未被编辑器写回。保留既有导航精度等告警；本轮未跑历史 `npc-save` / `npc-conversation`，不把旧失败视为修复。参考图授权、用户美术签署、跨平台和低端长时性能未签。

### 复建和回滚

用 `SEA_CFH_VERSION=v003` 下的 `finish.py recolor` 从 v002 母版生成新源，再用 `package` 从新母版生成优化副本与单一船壳 GLB。使用 `verify --require-packages`、共享色盘校验脚本与 `render`，再隔离导入并用 `make_runtime_manifest.py` 和 `register.py` 核对和登记。复拍连续帧时给原 `visual-coffehouse` 设置 `SEA_CFH_BREEZE_CLIP=1`。只更新 `SEA-SCENE-CFH` 和 `SEA-SCENE-CFH-HULL-SHELL` 两条主记录及其派生源索引，原 49 条保持。若回退，只恢复底版提交中设施视觉总成、船壳包装和对应登记，保留两版模型，不回写 Main 或重生碰撞。

### 最终登记

实现提交 `087f3367`。运行库存更新 6 项、补登 6 项，无删除；全部 12 路径的哈希和大小对应实际提交与隔离验收副本。隔离工作树保留已提交的 Main，并带入本机原有的两份建筑外挂证据附件；功能契约 `--sync` 和只读复核均退出 0：47 项功能、1338 项源资产、3102 条运行资源、0 issues。正式工作区只读契约仍退出 1，唯一差异为开始工作前已有的 `main.tscn` 外链声明顺序，未改写、暂存或重新登记。摆位 52 处、0 警告；架构和测试接口检查均退出 0。未推送远程。
