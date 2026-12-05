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
