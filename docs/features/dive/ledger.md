# SEA-DIVE · 潜水探索与宝箱 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-dive) · [功能文档](spec.md)

## 登记头

以下为本功能状态的唯一编辑源；主文档状态摘要与机器索引由工具读取本页汇总。`partial` 不代表失败，`planned` 不代表已有实现。

```json
{
  "feature_id": "SEA-DIVE",
  "status": "partial",
  "owner": "DiveSession / DiveAir / Shared DiveRuntimeController / Map适配器",
  "code_paths": [
    "godot/src/diving",
    "scripts/build_offshore_whiteboxes.py",
    "godot/tools/record_offshore.gd",
    "godot/tests/test_offshore_grid.gd",
    "godot/scenes/underwater",
    "godot/shaders/fish_swim.gdshader",
    "godot/shaders/seaweed_card.gdshader",
    "godot/shaders/seabed_sand.gdshader",
    "godot/shaders/sand_puff.gdshader",
    "godot/assets/textures/vegetation/seaweed_atlas.png",
    "godot/assets/models/underwater/fish/sea_fish.fbx",
    "godot/assets/models/underwater/fish/sea_fish.json",
    "godot/assets/baked/seabed_sand.json",
    "godot/assets/baked/seabed_sand.bin",
    "godot/assets/baked/seabed_sand_mask.bin",
    "art_source/underwater/fish/sea_fish.blend",
    "tools/blender/underwater_fish/build_fish.py",
    "tools/blender/underwater_seaweed/make_seaweed_atlas.py",
    "godot/tools/build_seabed_sand.gd",
    "godot/tools/build_fish_paths.gd",
    "godot/tools/tideward_review.gd",
    "godot/tests/test_home_single_fish.gd",
    "godot/tools/_probe_fish_schools.gd",
    "godot/tools/_probe_fish_color.gd",
    "godot/tools/_probe_fish_sweep.gd",
    "godot/tools/_probe_fish_overlap.gd",
    "godot/tools/_probe_fish_schools_density.gd",
    "godot/tools/_probe_fish_solve_routes.gd",
    "godot/assets/textures/vegetation/kelp_atlas.png",
    "godot/assets/textures/vegetation/moss_atlas.png",
    "tools/blender/underwater_seaweed/make_kelp_atlas.py",
    "tools/blender/underwater_seaweed/make_moss_atlas.py",
    "godot/scenes/underwater/sunroom_region/seaweed_layout.tscn",
    "godot/tools/_probe_kinds.gd",
    "godot/tools/_probe_seaweed_layout.gd",
    "godot/tools/_probe_wall_visible.gd",
    "godot/tools/_probe_kelp_sites.gd",
    "godot/tools/_probe_kelp_trial.gd",
    "godot/tools/_probe_moss_bury.gd",
    "godot/tools/_probe_wall_growth.gd",
    "godot/tools/_probe_wall_clearance.gd",
    "godot/tests/test_sunroom_ambience.gd",
    "art_source/items/tide_capture/v001/reef_speargun",
    "godot/scenes/components/items/tide_capture/v001/reef_speargun.tscn",
    "godot/tests/test_first_dive.gd",
    "godot/tests/test_reef_trip.gd",
    "godot/tests/test_capture_outfit.gd",
    "godot/tests/test_tide_interface.gd",
    "godot/tests/test_dive_pickup_spacing.gd",
    "godot/tools/record_dive_entry.gd"
  ],
  "verification": ["seabed-materials", "visual-seabed-materials",
    "visual-first-dive",
    "visual-reef-trip",
    "visual-capture-outfit",
    "visual-diver-touch",
    "visual-tide-interface",
    "dive-supplies",
    "dive-pickup-spacing",
    "visual-dive-entry-video",
    "dive-control",
    "visual-dive-control",
    "dive-transition",
    "visual-dive-transition",
    "sunroom-collision",
    "sunroom-ambience",
    "visual-home-single-fish",
    "visual-tideward",
    "visual-sunroom-fish-schools",
    "visual-sunroom-fish-color",
    "visual-sunroom-seaweed-wall",
    "visual-sunroom-seaweed-kinds",
    "visual-sunroom-seaweed-layout",
    "offshore-grid",
    "visual-offshore",
    "dive-maps",
    "visual-dive-maps",
    "sunroom-underwater",
    "visual-sunroom-underwater",
    "underwater-experience",
    "visual-underwater-experience",
    "modules",
    "framework-integration",
    "decorations",
    "visual-decorations"
  ]
}
```

## 设计承接与实施条目

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-DIVE-R01 | DiveAir纯模块与自检通过；真实深度画面另计 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-DIVE-R02 | 搜索独立动作，奖励通过give_resource；selftest通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-DIVE-R03 | 快照由模块全量恢复，读档稳定海面；存档与自检通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-DIVE-R04 | 已实现并专项核验 | [框架交付记录](../../development/2026-10-27_modular_framework.md)；[模块接口约定](../../architecture/module_contracts.md) |
| SEA-DIVE-R05 | 已接入；逻辑与组件检查通过 | 7群各18条鱼独立组件；自主更新关闭，潜水时钟sample驱动；见本轮记录 |

## 资源与调用入口

- [godot/src/diving](../../../godot/src/diving)
- [godot/scenes/underwater](../../../godot/scenes/underwater)

资产记录见 [资产总入口](../../../assets/registry/README.md)。共用资产按 AssetID 引用；未取得生产 AssetID 的旧运行资源通过路径定位并标注补登，不自动认定正式资产验收完成。

## 当前接口清单

dive / surface / swim_to / cancel_navigation / to_dict / from_dict；phase_machine；exited、air_changed；give_resource 注入。

[模块接口约定](../../architecture/module_contracts.md) 给出跨功能依赖、状态机和持久化契约；兼容字段仅供已有调试工具，不作为新增业务写入口。

## 验证记录

当前入口：`python3 scripts/run_verification.py selftest modules framework-integration`。

2026-10-23 历史实测结果见 [工程拆分记录](../../development/2026-10-23_feature_split.md)，该记录标明每项测试、退出码、日志与未执行项。历史验证不自动升级为本次通过。与本功能目标相关但未被现有测试覆盖的条款仍保持待核验。

- 2026-10-23 验证：主文档、条款承接、路径与资产结构检查通过。 核心专项 selftest、modules 本轮均退出 0；测试覆盖范围以[验证摘要](../../development/2026-10-23_verification_summary.json)为准。

## 遗留与下一步

潜水已拆为 surface/enter/swim/exit 状态及7个独立动作；UnderwaterWorld 保留几何与内容装配，奖励回调注入。真实深度、透明渲染和设备性能仍需专项 GPU 验收。

## 变更记录

- 2026-10-23：从主文档和现有工程建立本功能独立文档、账本与代码入口；目标设计完整保留，未修改玩法数值。

## 2026-10-27 模块框架落地

潜水已拆为 surface/enter/swim/exit 状态及7个独立动作；UnderwaterWorld 保留几何与内容装配，奖励回调注入。真实深度、透明渲染和设备性能仍需专项 GPU 验收。

新增条款 SEA-DIVE-R04 已接入独立文件和公开接口。本次结果见 [框架交付记录](../../development/2026-10-27_modular_framework.md)；此前审计是历史观测，已修复项以本次实测为准，未覆盖目标保持原状态。

2026-10-27 接口收口：公开头灯与诊断入口：toggle_lamp / uses_underwater_environment。

## 2026-10-27 场景组件细分与动物恢复

见[本轮交付与验证记录](../../development/2026-10-27_scene_component_split.md)及[组件分类目录](../../../assets/registry/SCENE_COMPONENTS.md)。运行验证与素材授权分别登记；交互请求端口不代表玩家摆放编辑器已实现。

最终补验：decorations 1589项通过；visual-decorations 1592项通过（包含独立实例、真实鱼群近景和正常上浮环境恢复）。surface 503项/30航线、自检537项通过；静态契约32功能/426源资产/317运行哈希0问题。旧水下网页同机位测试缺基准未执行，单列在本轮记录。

## 2026-11-07 按海域切换独立潜水地图

本节为当前契约，覆盖上方“UnderwaterWorld 常驻/统一几何所有者”的历史口径；旧记录与登记头完整保留，功能状态仍为 `partial`。稳定进度与共享 DiveAir 所有者改为 `DiveSession`，`UnderwaterWorld` 仅承担当前地图运行时；目录为 `godot/src/diving/dive_map_catalog.gd`，正式地图为 `godot/scenes/underwater/maps/*.tscn`。

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-DIVE-R06 | 源码已接入：岸上取 current_zone，船上取已安装且 Scope 启用区块的实际泊位 XZ 最近来源，全海平面分区；不是有限半径或 JSON 参考位 | `Main._dive_source_at` / `DiveSession.source_query`；运行 pending |
| SEA-DIVE-R07 | catalog 登记9个唯一 map_id/TSCN；按图组合旧 region、出生点、宝箱与鱼群，非9套新美术；zone3/4仅保留目录，不自动安装海面区块 | [九图目录与配置表](../../development/2026-11-07_dive_map_switch.md#3-九图目录与配置快照)；运行/视觉 pending |
| SEA-DIVE-R08 | preflight 后同一 Main 移出树缓存，稳定会话留树；current_scene 切到唯一 runtime，本地环境/相机/HUD接管，海面时间/天气/经营/自动存档暂停 | `DiveSession.enter_map`；失败回滚与正式生命周期 pending |
| SEA-DIVE-R09 | 上浮卸载 runtime、恢复同一 Main及原船人姿态/模式/相机/环境；共享 DiveAir 的恢复冷却跨图保留 | `DiveSession._commit_return` / `Main.resume_after_dive_map`；恢复/冷却专项 pending |
| SEA-DIVE-R10 | 根v4 `dive.found/opened`整数数组保持；zone1 0..4，其余百位基数100..800加固定局部子集；未知ID保留，读档全量覆盖 | 注册表仍注册稳定会话为 `dive`；旧档/跨图隔离/磁盘往返/直接写盘拒绝 pending |
| SEA-DIVE-R11 | 默认入口仍屏蔽；旧 underwater_world.tscn仅兼容资源，旧构建器限候选，不覆盖正式地图/Main；SunkenCity景观不动 | 范围与兼容边界已登记；不以内部enter_map可调宣称默认可玩 |

本轮接口：`configure(host)`、注入 `source_query(position)` / `give_resource`；命令 `dive / enter_map / surface / abort_to_surface / swim_to / cancel_navigation / toggle_lamp`；快照 `to_dict / from_dict`；事件 `depth_changed / zone_changed / air_changed / message / exited`；只读诊断 `runtime / active / switching / source_id / map_id`。生产不直接修改 runtime 私有状态。

上表pending保留为文档初填时的过程状态，最终结果以下节为准。

## 2026-11-07 独立地图机制最终实测

| 对应设计条款 | 最终实施状态 | 当前证据 |
|---|---|---|
| SEA-DIVE-R06 | 当前已安装启用泊位来源与岸上稳定ID测试通过；未知ID拒绝 | dive-maps312/0；手摆实际泊位查询，不写参考坐标 |
| SEA-DIVE-R07 | 9独立PackedScene/唯一map_id、23全局宝箱ID、安全入水及对应region碰撞专项通过；9张近景已目检 | visual-dive-maps322/0；旧资产组合，不宣称9套新美术 |
| SEA-DIVE-R08 | current_scene真实切换、同Main离树、海面时钟/船位暂停、重复/中间写盘拒绝通过 | dive-maps；异常退出清理亦覆盖；破损资源setup回滚仅实现，未故意注入损坏文件运行 |
| SEA-DIVE-R09 | 同实例/船人模式与姿态/相机/环境/地面投影/Terrain3D变换与top_level恢复、缺氧上浮、跨图冷却通过 | dive-maps312/0；framework-integration52/0 |
| SEA-DIVE-R10 | 原v4键/数组、旧0..4、未知ID、全量恢复、跨图进度与磁盘往返、直接busy写盘拒绝通过 | dive-maps；save-seed、save-corrupt-seed、save-protection全exit0 |
| SEA-DIVE-R11 | 默认入口仍屏蔽，未恢复zone3/4海面实例；SunkenCity位置不改 | minimum-loop147/0；placed_positions4结构/0warning |
| SEA-DIVE-R12 | 整份奖励原子入包、满包不吞奖励、本地消息/橙红告警/Esc暂停、缺氧与异常清理通过 | dive-maps312/0及visual322/0 |

最终报告：`D:/projects/sea-work/verification/20261107-190643-dive-map-switch-signed-451501/report.json`。该批9项全PASS/exit0/无非预期错误；另modules31/0、click39/0。旧综合selftest本轮511/24失败含farm_plot_a旧夹具脚本错误，未算通过；全局sync/check的资产/内容/哈希漂移不批量刷新。设备/全路线/美术差异深化仍未签，功能保持partial。[最终交付与范围](../../development/2026-11-07_dive_map_switch.md#10-最终实测与签署)。

## 2026-11-07 阳光房下独立水下区域（独立场景已验）

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-DIVE-R13 | 独立总成复用旧城50组件/388实例、海床及原基座。city240×240、terrain1024×1024、water1280×1280；海面1.12、旧城根43.487442与基座原矩阵保持。城市实测P(-120,-38.65286,-120)、S(240,37.00966,240)，最高-1.64320、余量2.7632米；海床-62..-18.562597、最大深63.12米。56生态根接地最大误差1.907e-6米，TSCN已固化 | 最终`D:/projects/sea-work/verification/20261107-205426-sunroom-underwater-signed-2fa2bb/report.json`：sunroom-underwater67/0、visual89/0，均exit0/PASS、无非预期错误；11真实视角已由父线程目检。[交付及过程](../../development/2026-11-07_sunroom_underwater_region.md)。仅F6独立预览，未接玩家潜水，原9来源/默认屏蔽保持；无新增玩法/存档/碰撞。204914 minimum-loop147/1 open shop仍FAIL，无脚本错误且未做因果回退，不归因本场景也不签全工程通过；全局sync/check及性能等未验项pending。 |

## 2026-11-07 阳光房水下 r2：独立区域阻挡（已独立验收，产品未接入）

初填历史：当时三个runner运行中，结果均pending，758代理/约300万三角为预计值。当前已有独立验收证据，以下取代初填状态；R13历史与登记头保留，功能仍partial。

| 对应设计条款 | 当前实施状态 | 当前证据 / 未验边界 |
|---|---|---|
| SEA-DIVE-R14 | 逐Mesh/MultiMesh exact concave/backface、mesh＋deformation immutable缓存；最终实测758proxy/85uniqueMeshes/3115351instanceTriangles，physicsrun缓存99、visual缓存158；同精确Basis key因启动浮点拆分而缓存数不同，各角色数量/assemblies/triangles一致，50源GLB不动。Terrain3D本实例collision_mode3；胶囊0.35/1.6、每段≤0.75米/8slide、总预算2048steps/4096tests，move_and_collide sweep并支持Shift。try_set拒绝重叠越界，raw set仅fixture，F6出生延迟物理校验，水面下中心上限1.12−0.8−0.02=0.30米 | 最终232826-signed：sunroom-collision264/0，exit0，无unexpected；旧100米cast保守停靠约0.09米属精度断言不满足，非穿透/阻挡失败，≤0.75米substep修至末位<0.03米；100米请求thinwall两轴精准接触<3厘米，全部8roles至少1抽样、海床/桥下路口/斜滑/安全定位已覆盖，不外推全部表面。setup1834.253ms/load256.285ms仅单次，不签FPS/低端/连续运行。scope仍本独立scene，可供未来角色复用但未接production player/路由/存档。原9图手工solid/toplevel/位置/范围/深度保持；原9图/旧城/base/海床/原GLB70保护项最终核对由父线程回填。本任务不改Main；Main 可能被并行修改，不要求 Main 字节不变。[r2记录](../../development/2026-11-07_sunroom_underwater_art_r2.md)。 |

### 本轮 verification 与最终运行签署

```json
{
  "verification": [
    "sunroom-underwater",
    "sunroom-collision",
    "visual-sunroom-underwater",
    "dive-maps",
    "modules"
  ],
  "status": "passed_standalone_only",
  "latest_final_status": "passed",
  "final_batch": "20261107-232826-sunroom-art-r2-signed-5f3e30",
  "final_owner": "父线程"
}
```

最终报告：`D:/projects/sea-work/verification/20261107-232826-sunroom-art-r2-signed-5f3e30/report.json`：78/0、264/0、118/0，新区域460/0；dive-maps302/0、modules31/0回归333/0；总793/0，五入口全PASS/exit0、无unexpected。225915为中间历史，运行final已签署；local env/sky/material均resource_local_to_scene保护多实例。v002定向登记已成功写入4个JSON、15源/17runtime，write exit0；事务备份与旧history保留，第二次dry-run为0项变更。`check_feature_contracts.py --sync` exit1/25项，普通check exit1/28项，均为其他并行/历史漂移，不签全工程、低端/连续performance/rights/user acceptance/02b/production通过；production_route_integrated=false。

## 2026-11-08 潜水重新开放与“家园海底”（现行）

本节取代 R11 的“默认屏蔽潜水入口”；R11 历史保留。潜水在默认范围重新开放，家园海底接管阳光房附近的入水，原 9 图与目录不变。

| 对应设计条款 | 当前实施状态 | 当前证据 / 边界 |
|---|---|---|
| SEA-DIVE-R15 | `home_map()` 提供唯一 `dive_home_seabed`（`scenes/underwater/sunroom_region.tscn`，label 家园海底，`world_aligned=true`，`entry_radius=60`，`domain=Rect2(-120,-120,240,240)`，chest_id_base=900 保留但无宝箱）；锚点取 `zone1 → 太阳能木屋` 实际 `global_position`；`source_ids()` 仍 9 条 | dive-maps：家园身份/标签/场景、九图目录仍 9、近处归家园、远处仍归各自海区；原 9 图 map_id/场景/宝箱基数逐条复核 |
| SEA-DIVE-R16 | 入水同 XZ、仅避让；环 16..30 米×12 角度×路面 +6/8/10/12 米；须 12 米球形净空、头顶 16 米无楼板、某向 18~38 米楼体（目标 26 米定朝向）；先 `enter` 占点、等垂直射线打到海床才选点；不满足逐级放宽并保底可下水 | dive-maps：`entry_verified` 后断言胶囊真实净空、阶段为 swim、水深与半径在声明范围内；真实渲染入水画面已目检（旧城楼房/街道/车辆可见，不贴墙、不落广场、不入基座内腔） |
| SEA-DIVE-R17 | 复用 sunroom_region 全部内容与尺度（240×240 城、1024 海床、最深 63.12 米、388 实例、138 鱼、32 珊瑚、24 灯、192 气泡、200 悬尘、10 射光）；新增 `begin_dive` 与 enter/swim/exit 三阶段、0.55 秒可见上浮、灯/游动/上浮命令与 5 个信号；阻挡沿用 758 精确代理与 ≤0.75 米分段扫掠；氧气共享 DiveAir（入水水面下 6 米越换气带）；本地 HUD 显示家园海底·氧气·水深 | dive-maps 家园段（入水、耗氧、HUD 名称、上浮返回同实例、相机与角色姿态不变）；visual-dive-maps 335/0 真实渲染；sunroom-underwater 78/0、sunroom-collision 264/0 保证场景与阻挡未回退 |
| SEA-DIVE-R18 | 无宝箱，`to_dict()` 仍为 v4 `{found:[],opened:[]}`；不变存档键/版本；返回走同一 `_commit_return`，恢复原 Main/船人姿态/相机/环境；长潜水后只重连存活且未连接的脚本信号，Terrain3D 原生信号不重复连接 | dive-maps 存档结构断言与返回后相机/角色姿态断言；framework-integration 52/0 覆盖真实进出；此前 `Parameter "obj" is null` 与 `already connected` 两处原生报错已修 |
| SEA-DIVE-R19 | 默认范围开放 `dive/lamp/rise/descend`，HUD 潜水按钮不再置灰，角落菜单在最小循环保留潜水；`build/hook/camera/orders/salvage` 仍锁 | minimum-loop 148/0（改为断言入口可用 + 其余入口锁定，不再断言潜水锁死）；click 39/0、modules 31/0 |

最终报告：`D:/projects/sea-work/verification/20261108-055128-dive-home-seabed-signed2-00d74f/report.json`。九入口全部 exit0/PASS、无 unexpected，合计 1270 项 0 失败：dive-maps 323/0、visual-dive-maps 335/0、framework-integration 52/0、minimum-loop 148/0、modules 31/0、click 39/0、sunroom-underwater 78/0、sunroom-collision 264/0、save-seed PASS。功能仍 `partial`：低端设备、连续运行性能、全路线人工探索、用户美术终审未签；家园海底不新增宝箱或收藏内容，不把“能下水”写成完整探索玩法。[机制与踩坑记录](../../development/2026-11-08_home_seabed_and_dive_reopen.md)。

```json
{
  "verification": ["dive-maps", "visual-dive-maps", "framework-integration", "minimum-loop", "modules", "click", "sunroom-underwater", "sunroom-collision", "save-seed"],
  "status": "passed_default_scope",
  "latest_final_status": "passed",
  "final_batch": "20261108-055128-dive-home-seabed-signed2-00d74f",
  "checks": 1270,
  "failures": 0
}
```

## 2026-11-08 家园海底第三人称、独立布局与 35 米深度

| 对应条款 | 当前实施状态 | 当前证据 / 边界 |
|---|---|---|
| SEA-DIVE-R20 | `DiverVisual` 纯表现层复用 Character/build/set_diving/swimming_action；ViewerBody仍唯一碰撞权威；潜水瓶/面罩可见；第三人称相机距5.5m、高度1.0m，射线避障；F6非潜水预览不接管 | dive-maps 326/0 覆盖角色节点、潜水可见、深度契约；visual-dive-maps338/0 实拍目检角色/装备/第三人称构图 |
| SEA-DIVE-R21 | sunroom_region改用本地 editable layout：sunken_city_layout、sunken_seabed_layout、solar_cabin_submerged_base_layout；Main/shared场景未替换；旧城组件仍共享，布局可手动编辑 | sunroom-underwater79/0 姿态/实例/本地布局包装检查；shared Terrain3D 数据明确 pending，不冒称独立高度图 |
| SEA-DIVE-R22 | viewer_min_y=-33.88、lowest_seabed_y=-34.68、water_level=1.12、target_depth_m=35；低于边界旧城视觉保留，真正独立 Terrain3D 高度图后续制作 | dive-maps 326/0 深度契约断言；sunroom-collision264/0 真实阻挡仍通过；35m是可游边界契约，不是新高度图验收 |
| SEA-DIVE-R23 | 角色深度驱动吸收；单一WaterFogPass；本地palette深度吸收/焦散；beam 16-step深度挡墙、软边、远景fade；192泡/200尘/10束保留；未改共享水/环境/原9图 | sunroom-underwater79/0、visual-dive-maps338/0；参考官方Volumetric Fog/FogVolume、GPUParticles3D、Sky shader与depth/Fresnel/caustics资料；低端/连续性能未签 |

最终专项报告：`D:/projects/sea-work/verification/20261108-123311-home-seabed-thirdperson-final-d703fe/report.json`，九入口全PASS/exit0/无unexpected，合计1241/0：dive-maps326、visual338、framework52、minimum112、modules31、click39、sunroom-underwater79、sunroom-collision264、save-seed PASS。第三人称实拍已确认角色/潜水装备/楼房/街道/翻倒巴士/射光可见。完整机制与未验边界见 [开发记录](../../development/2026-11-08_home_seabed_and_dive_reopen.md)。
## 2026-11-08 水面抬高 50 米、可游 85 米与雾/环境对齐

| 对应条款 | 当前实施状态 | 当前证据 / 边界 |
|---|---|---|
| SEA-DIVE-R24 | 水面 1.12→51.12（Water Mesh 同步），几何零位移；旧城街面约 19 米水深变 69 米；target_depth 35→85，viewer_min_y 仍 −33.88（51.12−85 与 −34.68+0.8 双重成立）；运行时中心最高 50.30；asset_version v003，metadata 记 depth_basis/city_deepened_by_m | `tests/test_sunroom_underwater_region.gd` 80/0 断言水面 51.12、最深 113.12 米、target 85、viewer_min −33.88；Main／原 9 图／catalog／388 实例／海床高度数据未改 |
| SEA-DIVE-R25 | `entry_street_y=-18`＋`entry_rise=10`，入水占位取街面层；`_entry_spot` 路面搜索同引用；选区判据不放宽 | 同上 80/0；未在真实渲染下重跑入水落点目检，本轮改为逻辑层验证 |
| SEA-DIVE-R26 | 雾改指数式 `1−exp(−(d×density)^1.8)`、density `mix(0.026,0.012,smoothstep(65,210,depth))`；背景/水面/终端雾统一 `uw_gradient_display(SCREEN_UV)`；删方向渐变、水平分层、XZ 边缘吸收；环境光回 SKY 双色 `1.9/π×(1−deep×0.6)`；glow/SSAO 关、方向光 0、FOV 55；palette 去深度染色保留焦散 | 与 zone1 同式同参数（30 米处 0.48）；真实渲染器加载无着色器编译错误；共享水材质/world_env/原 9 图未改 |

边界：本轮只跑本场景本地专项 80/0 与真实渲染器加载，**九入口批量回归（dive-maps／visual／minimum-loop 等）未重跑**，不继承历史 1241/0 作为本次证据；低端 GPU、连续运行性能、全路线探索与用户美术终审仍未签。深度参照仍是共享 `res://terrain/sunken_seabed`，独立 Terrain3D 高度图继续 pending。

## 2026-11-08 家园海底：回字型深沟高楼环（外圈已带参考位）

| 对应条款 | 实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-DIVE-R27 | `sunken_city_layout.tscn` 新增 40 个 2× 高楼实例，**沿矩形四边直线摆放**：外框半宽 112 m／每边 7 个（间距 37.33 m）共 24 个，内框半宽 72 m／每边 5 个（间距 36.00 m）共 16 个，沟宽 40 m。每条边 X 或 Z 严格共线，朝向只取 0/90/180/270 且朝框内，无抖动。行内最大平面重叠 0.83 m。**一栋原有实例都不删**（位置归用户）。地面块 24 m 见方，40/40 槽位落在真实街面上 | 40/40 `ground_ok`；楼顶露出水面 −22.3 ~ +49.8 m；新增 6.42M 三角面，整城约 2.46M → 8.9M。`sunroom-underwater` 83 项 1 失败：生态接地最大漂移 2.4160 m，为改动前既有（布局回滚快照实测同样数值，`20261108-181727-preexisting-drift-63cb5e`）。`sunken-city` PASS 33928/0，`water-layer` PASS 1613/0。[交付记录](../../development/2026-11-08_sealed_buildings_and_canyon_ring.md) |
| SEA-DIVE-R28 | 新沟壁节点 `tall_*` 不参与生态接地：`_build_surface_index` 跳过它们，珊瑚与设施灯只贴旧城街面与坡地，避免被抬到塔顶 | 同上；`sunken-city` 回归 PASS 33928/0（`20261108-182329-scity-sealed4-f10c7b`） |

边界：44 个高楼位置是**参考位**，等用户手工摆完后按实际 transform 更新，不回退参考值（AGENTS #12）。新增约 9.2M 三角面，整城约 2.46M → 约 11.7M，未做 LOD；帧率、显存与低端 GPU 未测。参考图商业权属仍 pending。

## 2026-11-08 统一潜水 3C：当前承接与主线程待验

本节覆盖登记头及历史章节中“单图 UnderwaterWorld 阶段/动作所有者”的运行口径，保留登记头、历史原文与历史 PASS/FAIL。`status` 仍 `partial`；当前所有权为 **DiveSession（事务/进度/共享 air 持有）+ Shared DiveRuntimeController（十图统一潜水 3C）+ Map 内容/空间适配**。海面/陆地 ActorController 独立，不增加第三套状态机。R27/R28 已占用，本次新增 R29–R38，不修改既有条款。

| 对应设计条款 | 当前实施状态 | 证据 / 待核验边界 |
|---|---|---|
| SEA-DIVE-R29 | 源码已接家园与旧九图同一 `dive_runtime_controller.gd`，共用 surface/enter/swim/exit；海面 ActorController 不参与潜水内部推进 | 已读控制器及两类 Map 适配；运行最终 PENDING，不借历史地图/框架 PASS |
| SEA-DIVE-R30 | Map 提供内容/入口/位置/碰撞/route/camera_clip/env/explore；phase/phase_machine 转发控制器，旧测试兼容不能继续驱动旧 3C actions；search_action 仅探索内容 | 两类 Map 与旧 states/actions 源核对；无双 tick/双 owner、卸载无循环泄漏的当前复测 PENDING |
| SEA-DIVE-R31 | Session 事务切图/同 Main 身份恢复、v4 found/opened、稳定/未知 ID、奖励原子和共享 air cooldown 继续有效；控制器耗氧与 Session 海面恢复分时推进 | 已读 DiveSession；坏入口回滚、跨图进度/冷却、直接写盘门禁、满包/重复奖励新回归 PENDING |
| SEA-DIVE-R32 | dive_ InputMap：WASD+arrow、Q/Ctrl下潜、E/Space上升、Shift加速；4.2/7m/s，指数 tau 0.22/0.16/反向0.13s；右键仅环视 | 控制器常量/输入/实际 move 回传核对；behaviour 暂报 [403 或 396]/0，精确批次与最终签署 PENDING |
| SEA-DIVE-R33 | 左键 release≤8px 且未拖过阈值才点击自动游；无路拒绝/受阻停止，滚轮4..13m默认7.5m | 源码已接；真实鼠标拖拽/短点与碰撞路线复测 PENDING |
| SEA-DIVE-R34 | FOV72→78、pitch[-1.1,1.15]、yaw tau0.07、主体位移继承/前视0.10s、防墙0.32m立即收回/缓出/最终clip | 已核对 update_camera；真实近墙/弯曲碰撞与镜头插值专项 PENDING；curved collision3448/42保持FAIL历史 |
| SEA-DIVE-R35 | 独立 Character 实例复用模型，碰撞后实际速度驱动 float/cruise/sprint、升降pitch/turnbank；入水隐藏hat显示mask、退出恢复帽子；海面动作不改 | 已读 Character/set_swim_motion/swimming_action；外观/装备与海面动画隔离实测、截图审阅 PENDING |
| SEA-DIVE-R36 | 共用 dive_map_hud 墨绿半透明板+奶油按钮、氧气bar/深度/状态/hint/Esc；Session命令与只读展示边界保持 | 已读 HUD；初批click39/0不等于PASS（resource leak）；暂停不耗氧/继续/上浮及真实UI新验 PENDING |
| SEA-DIVE-R37 | 本批不改水面51.12/85m/viewer_min-33.88、手摆layout/Base2/40高楼；历史388不作当前固定断言；独立海床数据仍pending | 仅文档追加，无场景/资产写入；当前布局数量和变换由主线程按TSCN实测，不回退参考位 |
| SEA-DIVE-R38 | 本批不签运行PASS；初批零断言失败但resource leak导致FAIL，修复中；弯曲碰撞失败历史不抹除 | [开发记录第5节](../../development/2026-11-08_unified_dive_3c.md#unified-dive-3c-acceptance)主线程精确回填最终报告/计数/exit/unexpected/leak与签署 |

### 当前已知结果（过程历史，不是最终通过）

- behaviour：[403 或 396]/0 为待核对的过程计数，实际 runner 入口、报告和精确数量 **PENDING（主线程回填）**，不选择其中一个冒充最终数。
- 初批 dive-maps326/0、click39/0、framework-integration52/0：断言零失败，但 **resource leak 导致 FAIL，正在修复**；不能按断言数写“全部通过”，也不借用上方同数字历史 PASS。
- curved collision：**3448/42，FAIL 历史保留**；修复后的新批次/精确结果 PENDING，不能宣称已通过。
- 本分支未运行 Godot/真实渲染，未签设备、连续性能或用户验收；最终运行签署统一回填开发记录第5节，回填后再在此**追加**最终报告与状态，不改旧失败历史。全局只读合同检查及范围/换行核对回填开发记录第6节；`--sync` 因会写范围外派生索引而留主线程执行。

[本轮源码定位、契约与待回填清单](../../development/2026-11-08_unified_dive_3c.md)。

## 2026-11-08 统一潜水 3C 最终验收回填

| 对应条款 | 当前实施状态 | 最终证据 |
|---|---|---|
| SEA-DIVE-R29–R36 | Shared DiveRuntimeController 已覆盖旧九图与家园；统一四阶段、输入、实际位移、第三人称广角镜头、角色动画、氧气、HUD；海面 ActorController 保持独立 | `D:/projects/sea-work/verification/20261108-202515-dive-unified-final-edbd96/report.json`：dive-control 396/0、dive-maps 326/0、visual-dive-maps 338/0、click 39/0、framework-integration 52/0、minimum-loop 112/0、modules 31/0、keyboard-control 30/0、control-feel 31/0、character-motor 42/0；真实渲染入口 visual-dive-maps exit0/PASS |
| SEA-DIVE-R31 | Session 同 Main 身份恢复、跨图共享 air/cooldown、v4 进度与奖励流程未回退 | 同批 `save-seed` PASS；dive-maps/framework-integration/minimum-loop 全部 exit0、无 unexpected |
| SEA-DIVE-R37 | 家园水面 51.12、可游 85m、viewer_min_y -33.88、Base2/用户手摆布局与40高楼保持；生态接地按当前真实支撑验收，不再用历史启动前 Y 漂移硬断言 | `sunroom-underwater` 83/0、`sunroom-collision` 3313/0；当前批次没有改场景手摆位置；独立 Terrain3D 高度图继续 pending |
| SEA-DIVE-R38 | 本批统一 3C 最终通过当前专项；旧 curved collision 3448/42 作为历史失败保留，不覆盖旧证据 | 最终批次共列 12 个入口，全部 exit0/PASS、无 unexpected；真实截图与日志在同一 run_dir。低端 GPU、连续运行性能、全路线人工探索和用户美术终审仍 pending |

最终结论：统一潜水 3C 的功能专项验收通过；功能整体仍为 `partial`，不把专项通过扩展为全工程、低端设备或生产发布签署。

## 2026-11-08 统一潜水3C最后签署（覆盖上方中间批次）

当前有效报告：`D:/projects/sea-work/verification/20261108-205037-dive-unified-signed-2f2292/report.json`；HEAD `842e2e07ed1ee78f2831a42c2ad29f0bc694e145`加报告中的工作树。13个计数入口共5196/0，连同save-seed前置共14项均exit0/PASS、unexpected_errors=[]。核心14文件与隔离快照逐字节一致。

| 对应条款 | 最后实施状态 | 当前证据 |
|---|---|---|
| SEA-DIVE-R29 | 海面/陆地一套ActorController，十图潜水同一Shared DiveRuntimeController；不是三套 | dive-control396/0、visual-dive-control403/0、dive-maps326/0 |
| SEA-DIVE-R30 | Map为内容/空间适配，输入、潜水FSM/运动意图、耗氧、镜头/动画统一所有者；无旧3C双tick，卸载引用释放 | 同批dive-maps、framework-integration52/0、click39/0，无unexpected |
| SEA-DIVE-R31 | 稳定Session、同Main恢复、v4进度及未知ID、原子奖励、共享air/cooldown保留 | dive-maps326/0、framework-integration52/0、minimum-loop112/0、save-seed PASS |
| SEA-DIVE-R32 | WASD/方向键无需右键；QE/Space/Ctrl、Shift及速度惯性统一 | 巡航4.1986m/s、冲刺6.9926m/s、固定步刹停1.0563m；操控两入口通过 |
| SEA-DIVE-R33 | 短点/拖拽区分，安全路线拒绝、手动取消、滚轮4..13m | dive-control396/0、visual-dive-control403/0，旧九图与家园均覆盖 |
| SEA-DIVE-R34 | 72°广角/冲刺78°、可调俯仰、防墙回缩与缓出、无roll | 真实渲染visual-dive-control403/0、visual-dive-maps338/0；sphere clip与实际墙面验证 |
| SEA-DIVE-R35 | 实际速度驱动悬浮/巡航/冲刺、升降与转向，独立潜水实例/装备生命周期 | 操控测试、真实渲染及character-motor42/0；未挪用海面角色 |
| SEA-DIVE-R36 | 十图共用墨绿/奶油HUD，氧气/水深/状态/键位/暂停/返回 | 两真实渲染入口及click39/0；生产家园与旧图已审阅 |
| SEA-DIVE-R37 | 保持水面51.12/85m/viewer_min-33.88、用户手摆layout/Base2/40高楼；修正入水点选在真实街区 | sunroom-underwater83/0、sunroom-collision3313/0；生产入水点(7,-10.61256,-39)，允许水平净空避让；独立高度图pending |
| SEA-DIVE-R38 | 最终专项通过，不借旧PASS、不抹除3448/42等历史FAIL | 本批14项全PASS、5196/0；modules31/0、keyboard-control30/0、control-feel31/0等回归通过。低端/持续性能/全路线人工/用户终审仍pending |

登记头owner已改为Session/Air/Shared DiveRuntimeController/Map适配器，并登记dive-control、visual-dive-control、sunroom-collision入口。全局资源门禁与派生索引同步另记，未知资产哈希不自动重签。完整签署见[开发记录](../../development/2026-11-08_unified_dive_3c.md)。

全局收尾实测：`check_feature_contracts.py --sync` exit1/72 issues，被源/运行资源哈希漂移与source index不一致阻断，未写入派生索引；随后只读检查exit1/73 issues（另含derived feature index stale）。没有SEA-DIVE条款缺漏/多余或未知测试入口，未批量重签未知资产。代码与文档diff --check exit0，行尾保持。十张生产潜水图、返回海面图和两张control取景均已审阅；静帧不替代动画/手感行为验收。本轮专项交付完成，功能partial与全局门禁限制如实保留。

## 2026-11-08 第二轮：水面 120 米与入水点在水下 1 米

| 对应条款 | 实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-DIVE-R29 | 家园海底水面 `water_level` 51.12 → **101.587442**（Water 节点同步），上街面 −18.412558 到水面正好 **120.0 m**；`target_depth_m` 85 → 120、`viewer_min_y` −33.88 → −18.412558、`lowest_seabed_y` −34.68 → −19.212558，深度契约两项仍同时成立（101.587442−120 = −18.412558 = lowest+0.8）。**「底部」口径明文取上街面**，不取最低海床台面（取最低台面则水面只有 43.6，塔顶会露出水面 57 m） | `sunroom-underwater` 83/0、`dive-maps` 328/0、`dive-control` PASS、`water-layer` 1613/0、`sunken-city` 33928/0。最高塔顶世界 Y=100.906 落在水面下 0.68 m。[交付记录](../../development/2026-11-08_surface_120m_and_entry_depth.md) |
| SEA-DIVE-R30 | 入水点从「街面 + 10 m」改为**水面下 1.0 m**（`entry_depth_below_surface`）；新增 `_entry_spot_below_surface` 只校验胶囊净空与头顶 3 m 是水，找不到才回退原街面搜索。为使「水下 1 米」真的是水下，`DiveAir` 增加可覆盖的 `surface_depth`（默认 5.0 不变，九张旧图不受影响），家园海底设 **0.5 m** | `dive-maps` 新增两条精确断言：入水深度误差 <0.05 m、水面 = 101.587442。**边界**：水下 0.5 m 内仍回氧，贴水面横游不掉氧，这是换气行为不是漏气 |
| SEA-DIVE-R31 | 雾密度上限：`region_fog_amount` 的 `region_view_depth` 参与密度时夹到 85 m，深水不再「越深越稀」。原因是这条曲线为 ≤85 m 调参，120 m 水深直接落在稀的一端，远处海床从雾里浮出来 | 远景雾连续性 0.094 → **0.051**，仍超 0.025 阈值；A/B 对照证明剩余部分与深度无关（水面回退 51.12 时同样 0.043，`20261108-220056-ab-old-water-5f200b`）。根因是雾通道写显示色、天空走 ACES 反解，两条路径差 16/255，修它要动合成顺序并波及九张旧图，本轮未做 |

边界：`visual-sunroom-underwater` 123 项 1 失败（far-fog-edge 0.051，既有问题），不据此宣称视觉通过。帧率/显存/低端 GPU 未测；120 米深沟的实际观感与入水第一帧取景仍需主人目检。

## 2026-11-08 水下光学与双向圆幕：本轮承接（partial / PENDING）

登记头 status=partial、owner= DiveSession / DiveAir / Shared DiveRuntimeController / Map适配器 原样保留，不退回单图所有权；历史 R29–R31 重复编号不重排，本轮从 R39 承接。旧5196/0等签署只证明对应旧批，不是本轮证据。

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-DIVE-R39 | 源码已接 request_dive deferred 事务、注入同一 SleepCurtain、无字0.85关/1.05开；低级同步 dive/enter_map 保留 | dive_session.gd、main.gd、sleep_curtain.gd 已读；生产/兼容回归PENDING |
| SEA-DIVE-R40 | 源码已等 cover_blank + frame_post_draw 后 threaded load/instantiate；等待 verified/swim 后展开，返回先遮黑再commit | trace.load_begin/entry_ready/commit_return 与真实全黑像素时序PENDING；headless不是绘制证据 |
| SEA-DIVE-R41 | switching、transition_frozen、Main及非继承process_mode冻结、busy写盘门禁、原Main/curtain恢复代码已接 | 成功/正常及缺氧返回/重复请求/失败回滚、日期耗氧输入锁、身份/parent/index/focus/处理模式恢复及泄漏PENDING |
| SEA-DIVE-R42 | 源码为水位101.587442、120m、viewer_min−18.412558、lowest−19.212558、入口水下1m/换气0.5m；不是旧51.12/85m或常规街面入口 | 已读sunroom_region.gd/TSCN；本轮文档分支不改Main/ExistingModels/Base2/任何手摆场景，不签当前运行通过 |
| SEA-DIVE-R43 | 当前仅规则/源码状态已登记，最终验收PENDING | 初始transition Parse black、Main子类Autoload Zones编译、visual timeout保留；水下体验195/8、195/4为真实视觉FAIL，后续修复运行中，主线程补报告，不预签PASS |

本轮已核实 runner 注册：`dive-transition`、`visual-dive-transition`、`underwater-experience`、`visual-underwater-experience`（scripts/run_verification.py）。这里只追加已存在入口关联，不修改登记头或编造新名。接口新增 request_dive 与 transition_started/transition_phase/transition_completed/transition_failed；布幕仍归SEA-SLEEP/UI，Session只借用。最终报告、命令、代码快照、计数/退出码/unexpected/leak和逐图审阅统一填[本轮记录第5节](../../development/2026-11-08_underwater_optics_and_transition.md#underwater-optics-transition-acceptance)；sync/check留主线程，未在本分支执行。

### 本轮主线程最终回填（覆盖本节PENDING，不覆盖失败历史）

| 条款 | 当前结果与证据 |
|---|---|
| SEA-DIVE-R39 | 生产request_dive异步接原幕、sync API保留；dive-transition226/0，dive-maps329/0、dive-control396/0，C批次通过 |
| SEA-DIVE-R40 | 真实全黑已绘制后才load/commit、prepared后展开；visual-dive-transition149/0，A批次exit0/PASS；重操作先退出post-draw信号栈 |
| SEA-DIVE-R41 | 关/加载/开阶段输入/Air/日期/save busy、同Main/原curtain/稳定mode恢复、缺氧/排队返回及失败回滚通过；切日42/0和房间112/0回归通过 |
| SEA-DIVE-R42 | 保持120m、水位101.587442、viewer_min−18.412558、入口1m；sunroom-underwater85/0、sunroom-collision2824/0。未改用户摆位或降低边界迁就地形测试 |
| SEA-DIVE-R43 | 本轮功能专项完成；A圆幕149/0、B真实光学生态195/0、C行为65/0及上述潜水回归通过。框架52/1的second generation write独立复跑仍FAIL，不宣称整批全绿 |

A=`20261109-023938-underwater-render-boundary-f5c046`，B=`20261109-030908-underwater-breath-contact-db6f99`，C=`20261109-031605-underwater-regression-final-2513b4`，均位于`D:/projects/sea-work/verification/`且各有report.json。通过计数入口合计4462/0，另save-seed通过；框架52/1另列不计入。全局sync69问题/只读70问题未通过，派生索引未写，不重签未知资产；功能partial。完整失败、像素与未签范围见[记录第7节](../../development/2026-11-08_underwater_optics_and_transition.md)。

收尾补验：旧图显式恢复默认5m换气带，避免家园0.5m留在共享Air。`20261109-033631-underwater-air-band-final-4cba0b/report.json`中dive-maps338/0、underwater-experience65/0均PASS；最终通过入口共4471/0，不重复计65，框架52/1仍另列。

## 2026-11-10 可见入水 R44–R51 承接（现行设计 / 运行 PENDING）

本次经用户明确授权更新设计，从既有最大 R43 后连续新增 R44–R51；旧 R30/R42 水下1m与 R40 等必须 swim 才开幕的规则由本轮覆盖，历史条款、重复编号及全部 PASS/FAIL 原文保留。登记头结构、status=`partial`、owner 和 code_paths 不变，verification 仅精确增加已存在的 `dive-transition` / `visual-dive-transition`，不表示通过。主线程创建并回填 [入水表现开发记录](../../development/2026-11-10_dive_entry_splash.md)；本次不创建该文件。

| 对应设计条款 | 当前承接状态 | 预计证据 / 待验证要求 |
|---|---|---|
| SEA-DIVE-R44 | 现行设计已登记，运行 pending：cover0.85s/真实全黑post-draw后加载及碰撞选点；prepared enter且entry_verified（如存在）后准备角色/镜头，uncover1.05s；opening位置/Air冻结；幕idle且不可见后Session phase entering并release_entry | `dive-transition`、`visual-dive-transition`：精确事件顺序/全黑像素/加载边界/完整opening零位移，不能再用swim作开幕前置 |
| SEA-DIVE-R45 | 现行设计已登记，运行 pending：home1.65s从水下1.6→4.8m，f=1-(1-u)^3、s=3.2f、v=3*3.2/1.65*(1-u)^2、末速0；move_viewer执行完整胶囊扫掠，水平避让只在黑幕，浅层不通保留街面安全兜底 | 过场/地图/碰撞专项：时长/深度/速度曲线、整段净空与运行扫掠、受阻不强制到点、opening及可见段不横跳；不是修改TSCN迁就测试 |
| SEA-DIVE-R46 | 现行设计已登记，运行 pending：old9仍2.2s、终点世界Y=-10、完整段预检；统一ease-out末速0，各自水位/默认5m换气带保持 | `dive-transition`、`dive-maps`：旧九图逐图验证，不套家园1.6→4.8m数值 |
| SEA-DIVE-R47 | 现行设计已登记，运行 pending：控制器唯一surface/enter/swim/exit四态、无Splash FSM；Map提供dive_entry_ready/progress及entry_tick执行，controller提供entry_is_prepared/release_entry/set_entry_view | 过场/3C专项：prepared是enter内握手、Session entering不是第五态、只在原幕退尽后释放、无Map第二tick/镜头owner |
| SEA-DIVE-R48 | 现行设计已登记，运行 pending：实际位置差/dt驱动velocity动画；swim边界清零入水残速/历史，相机不snap | 行为/真实渲染：受阻实速、opening零位移不假游、末速0与阶段边界、连续镜头，不以期望曲线速度代替碰撞结果 |
| SEA-DIVE-R49 | 现行设计已登记，运行 pending：同控制器镜头6.3→7.5m、76→72°、略仰回基础pitch、≤0.08m单次heave/无roll，保留0.32m双clip；常规72/78及4..13m不变 | [SEA-CAMERA-R17跨链](../camera/ledger.md#2026-11-10-潜水入水镜头-r17-跨链运行-pending)；`visual-dive-transition`/操控回归，不修改OrbitCam/海面镜头 |
| SEA-DIVE-R50 | 现行设计已登记，运行 pending：40池预算、一次16颗、复用shader、世界尾迹；swim后继续到自然回收，无Air/物理/奖励/存档写入 | 行为计数与真实连续表现：只发一次/不随角色粘连/不在swim截断，卸载清理；不把既有环境泡/呼气验收当本轮证据 |
| SEA-DIVE-R51 | 现行设计已登记，运行 pending：switching/transition_frozen持续到swim；整个entry输入/save/capture/日期/经营/氧气及海面air推进冻结；仅释放必要入水表现 | 过场/集成回归：opening完成但仍busy、进入swim才解锁、直接write/capture拒绝、失败/返回恢复同Main和原curtain；v4/用户TSCN/120m/101.587442不变 |

### 本轮待回填验证矩阵

优先入口为既有 `dive-transition` / `visual-dive-transition`；预计相关回归为 `dive-control` / `visual-dive-control`、`dive-maps` / `visual-dive-maps`、`sunroom-underwater`、`sunroom-collision`、`framework-integration`。主线程按实际运行回填命令/工程快照、报告路径、计数/退出码、unexpected/leak、全黑/opening/entering/swim的连续证据、镜头及气泡审阅与未验项；真实渲染与headless分别签署。

**当前运行测试 PENDING，未取得本轮最终报告，不预签 PASS，不复用旧149/0、226/0、5196/0等通过数。** 本次只做五份指定文档的追加及登记头verification精确增补，不运行runner/Godot/sync，不改GDD、代码、其他文档或用户场景。低端/持续性能/用户终审/独立海床等既有未签范围不变。

## 2026-11-10 可见入水最终签署（覆盖上方委派 PENDING）

| 条款 | 当前实施状态 | 当前证据 |
|---|---|---|
| SEA-DIVE-R44/R47/R51 | 已实现并验收：prepared enter后开幕，幕完全不可见后才释放，swim后解锁；黑帧、输入/日期/Air/save/capture冻结和同Main/原幕恢复 | A transition500/0、B真实transition404/0；readiness与release后两类失败遮黑回滚，排队上浮/缺氧通过 |
| SEA-DIVE-R45/R46/R48 | 已实现并验收：家园1.6→4.8m/1.65s，旧九图2.2s/Y=-10，cubic ease-out；实际速度与零残速、正常夹具完整胶囊段安全 | A maps857/0、control396/0、collision2824/0；未穷举每个街面兜底几何 |
| SEA-DIVE-R49 | 已实现并验收：6.3→7.5m、76→72°、0.08m heave；家园最终pitch0.16rad/入水偏移−0.22，opening固定、双clip/首swim连续 | B真实control403/0、transition404/0；21帧已审阅头顶与水面投影边缘分离 |
| SEA-DIVE-R50 | 已实现并验收：16颗/40池、release幂等、世界尾迹，swim继续更新至自然归零 | A/B transition、真实中段关键帧 |

A=`20261110-233501-dive-entry-polish-core-cc526e`，B=`20261110-233501-dive-entry-polish-visual-6a99e7`，C=`20261110-233926-dive-entry-final-integration-222f98`；报告均在`D:/projects/sea-work/verification/<批次>/report.json`。C水下体验179/0、家园85/0、camera14/0、modules31/0、minimum112/0、framework52/0及3个存档入口通过。12个计数入口5857/0，15项全exit0/PASS、unexpected=[]；5核心脚本与B快照一致。完整命令、帧轨迹、失败历史与交付见[开发记录](../../development/2026-11-10_dive_entry_splash.md)。

全局sync exit1/79、只读exit1/81，派生索引同步受阻；含本次sunroom_region.gd已修改资源待定向哈希签署，及SEA-ASSET/并行SEA-WORKSHOP和既有资源漂移，不批量重签。没有DIVE/CAMERA新增条款漏行/未知入口。功能专项完成但总体partial，未改用户TSCN/水位120m/v4；低端、长时、全路线/全部三角面、独立海床和用户终审未签。

## 2026-11-13 B1 返回海面职业端口生命周期

承接 R09/R31/R41/R51：本子批不改DiveSession/控制器/地图，只修NpcCareerPanel挂起协议与Main返树resume/最终dispose，避免同Main出树永久清空query/perform。dive-transition501/0、framework52/0与工程外b1-lifecycle109/0均exit0。外部探针真实zone1 request_dive→swim→abort返回三轮，同Main同Panel、端口相同、closed连接数不增，每轮五职业真实query可打开/刷新及真实perform可路由商店。

仅zone1/headless，不宣称默认家园往返、全图/全五职业付费结算或真实黑帧已验；dive-transition有9个、组合探针有4个ObjectDB退出泄漏警告，未归因、不签零泄漏。npc-integration锚点前置失败并超时124单列。[报告与边界](../../development/2026-11-13_engine_deep_audit.md#b1-交互生命周期子批实际实施)。

## 2026-11-14 3–5分钟水下体验与内容闭环规划承接（planned）

承接 [主方案](underwater_experience_plan.md) 的 SEA-DIVE-R52–R75，以及 SEA-CAMERA-R18/R19、SEA-MOVE-R32、SEA-SAVE-R20/R21 的跨功能设计。登记头仍为 `partial`；本节全部为 `planned/pending`，不借既有入水、3C或存档 PASS 代签新体验。

| 对应设计条款 | 当前实施状态 | 证据 / 待验证边界 |
|---|---|---|
| SEA-DIVE-R52 | planned；swim解锁到请求结束为180–300秒，三路线定210/225/240秒；主动游回浅层属于swim、计时耗氧，正式exit表演不计时；活动可选、可提前结束，无强制计时器/体力条/氧气字段 | [主方案第7节](underwater_experience_plan.md#7-三条首发体验路线与奖励预算)；连续路线与返程余量待实现实测 |
| SEA-DIVE-R53 | planned；继续复用来源海域与家园映射，经DiveSession事务拒绝无来源/重复请求 | [主方案第3、4节](underwater_experience_plan.md#3-所有权与接口关系)；既有入口背景不等于本条通过 |
| SEA-DIVE-R54 | planned；复用既有圆幕、真实黑帧、prepared enter、uncover/release，不加第二过场状态机 | [主方案第9节](underwater_experience_plan.md#9-3a品质取向镜头与电影化进出水)；新体验未运行 |
| SEA-DIVE-R55 | planned；实际碰撞速度驱动踢蹼、悬停、倒游、侧移、刹停、转身和返程姿态 | SEA-MOVE-R32；需5体型、30/60/120FPS连续真实验收 |
| SEA-DIVE-R56 | planned；9.5m候选默认、5..16m、vFOV74/80、KEEP_HEIGHT、0.32m双clip、无roll，镜头唯一归Shared Controller | SEA-CAMERA-R18；需近墙、挡停冲刺FOV和进出水连续录像 |
| SEA-DIVE-R57 | planned；中心55%不扭、短边1.5%默认/3%上限/可归零，HUD字形/圆幕不扭，标签锚点正向映射对齐世界、点击逆映射 | SEA-CAMERA-R19；需三宽高比与Compatibility真实渲染 |
| SEA-DIVE-R58 | planned；打捞/拍照/鱼群使用稳定ID，状态与位置/Air/中途动作分离 | [主方案第6节](underwater_experience_plan.md#6-现有海底内容基线与新增边界)；当前家园鱼群仍为观赏 |
| SEA-DIVE-R59 | planned；短时可取消一次性打捞token，完成后整份奖励原子提交，满包/重复/过期不改目标 | [主方案第10节](underwater_experience_plan.md#10-动画交互和舒适性补充)；需事务失败回滚测试 |
| SEA-DIVE-R60 | planned；抄网捕鱼必须由实际接触/命中确认，装饰鱼不作物品写者，不改SEA-PICKUP | [主方案第6、10节](underwater_experience_plan.md#10-动画交互和舒适性补充)；捕鱼内容端口未实现 |
| SEA-DIVE-R61 | planned；照片记录photo_id、构图摘要、首次日期和可选相对图片引用，图片失败不删观察 | SEA-CAMERA-R19/SEA-SAVE-R20；当前无摄影收集系统 |
| SEA-DIVE-R62 | planned；图片保留水下雾/光线/可选镜片效果，不含HUD/圆幕；摘要仅目标几何与可见性（雾影响可见度），不存雾颜色/渲染资源；不抢镜头，HUD字形不扭、标签锚点正向对齐世界、点击逆映射 | SEA-CAMERA-R19；图片与摘要分离、正逆映射待真实验收 |
| SEA-DIVE-R63 | planned；HUD只读显示深度、Air、活动反馈和剩余日配额，不直接写玩法状态 | [主方案第3节](underwater_experience_plan.md#3-所有权与接口关系)；HUD扩展未实现 |
| SEA-DIVE-R64 | planned；请求出水取消活动token，switching/frozen锁玩家输入/奖励/Air/保存/日期/经营，同一Controller受Session返回令牌授权的exit表现tick白名单放行；仅实碰撞安全末段4–6m/1.2–1.8秒→cover→真实黑帧→卸runtime→恢复同Main/uncover；深处/无安全短路径/缺氧原位抬头气泡0.3–0.6秒后遮黑压缩返程，不穿楼；可随时跳镜头但不跳恢复事务 | [主方案第9节](underwater_experience_plan.md#9-3a品质取向镜头与电影化进出水)；主动完整上浮在swim沿地图路径并提示气量，不锁输入强游40秒；全链待实现实测 |
| SEA-DIVE-R65 | planned；恢复同一Main及船人、OrbitCam、环境、GroundSpace、UI和处理模式，不重建/读档代替 | 既有R09/R31/R41/R51边界；本轮同一体验集成待验 |
| SEA-DIVE-R66 | planned；候选A=100，rate=(1/3)*(1+0.15*clamp(depth/120,0,1))*M+tool，悬停/巡航/冲刺M=1/1.08/1.35；灯耗气0，tool .02/s仅实际打捞/收网；首版无水下换气，返同Main再补气，6秒救援cooldown保留；稳定swim耗氧、切换/exit冻结，潜水时海面钟/换气/cooldown停；35%/15%加路径余量提前提示，游戏化而非现实潜水指导 | [主方案第8节](underwater_experience_plan.md#8-氧气与返程预算调优候选尚未实现)；不保存中途Air/位置/动作，候选待实现与路线实测 |
| SEA-DIVE-R67 | planned；active/switching/frozen仅作为save busy禁capture/write/restore，不禁稳定swim内存观察/奖励；活动需active且swim且非switching/frozen，独立content_busy与单次token锁、提交无await；切换/取消/过期照片回调不回写卸载会话，已提交观察保留，文件成功且Session归属有效才挂引用 | SEA-SAVE-R20/R21；需分别验证存档门禁、内容准入与异步归属 |
| SEA-DIVE-R68 | planned；整份capacity/稳定ID/token/epoch/配额预检→无await同线程提交库存+Session耗尽/配额/观察→最终广播，失败回滚；Inventory唯一物品写者，现add_all先广播需扩展抑制/延后广播及回滚入口，不宣称已有跨owner原子性 | SEA-SAVE-R21；需满包/失败/重入与外部观察一致性回归 |
| SEA-DIVE-R69 | planned；家园5个新稳定资源目标产出wood2/rope1/parts1/glass1/pearl1；全图新增资源共享同额日配额，fish2；WorldClock 07:00 epoch刷新，session/切图/重入不刷新；与23旧宝箱opened奖励分账，不设单次宝箱/摄影/抄网硬上限，以内容和全局日配额约束经济 | [主方案第7节](underwater_experience_plan.md#7-三条首发体验路线与奖励预算)；跨日与跨图总额待实现实测 |
| SEA-DIVE-R70 | planned；root v4、原dive found/opened及未知整数宝箱ID保留，可选expedition由Session唯一输出；仅缺整个模块迁移空，已有version1的version/resource_epoch/consumed/daily_yield/photos及照片记录必填字段须完整 | SEA-SAVE-R20；不改当前wire，未来可选模块一旦存在即严格验证必填字段 |
| SEA-DIVE-R71 | planned；严格校验必填字段/类型/未来版本与晨次/重复ID/非法计数/路径遍历，未知稳定ID保留；version1缺字段或consumed坏拒绝，不能补空刷资源；失败不改现场/有效备份 | SEA-SAVE-R20；缺整个模块迁移与已有模块损坏拒绝分别待验 |
| SEA-DIVE-R72 | planned；照片JSON不存二进制/绝对路径/雾颜色/渲染资源；异步成功且Session归属有效才挂相对引用，切换/取消/过期不回写卸载会话；缺图/失败仍保留已提交观察，迟到有效引用仅入内存待下次普通save，不逐图强写 | SEA-SAVE-R20/R21；图片生命周期与摘要恢复待实现 |
| SEA-DIVE-R73 | planned；每次返回同Main且全busy解锁后仅一次SaveGame.write请求，尊重禁存/nosave/坏档保护/保存意愿，失败不重发/撤销资源，只提示重试；迟到图片引用等下次普通save，不追加返回请求 | SEA-SAVE-R21；跨文件照片与存档不承诺原子提交 |
| SEA-DIVE-R74 | planned；覆盖连续3–5分钟、提前返回、交互失败、日配额、照片、进出水录像、多体型/帧率/宽高比/Compatibility | [开发记录验收矩阵](../../development/2026-11-14_underwater_experience_plan.md#5-预计实施与验收未执行)；当前全部pending |
| SEA-DIVE-R75 | planned；本轮仅规划，联动CAMERA/MOVE/SAVE并扩展既有入口，不新增假测试名或借历史PASS | [开发记录](../../development/2026-11-14_underwater_experience_plan.md)；功能仍partial |

本轮P0已改动潜水代码/测试，但没有新增宝箱、装备资产、摄影文件或家园资源目标；家园当前无宝箱/捕鱼奖励，旧九图23个宝箱继续沿原链路。首版路线、返程方式、无水下换气、资源与摄影规则已锁定；P0实现了候选耗氧、远广角镜头、KEEP_HEIGHT、近浅层安全出水表现与深处压缩返回。打捞/捕鱼/摄影内容、跨owner奖励事务、镜片后处理、完整3–5分钟路线仍未实现。

P0退出时序补验已收口：正式Session不在真实黑帧前切到surface；Controller保留exit和水下角色可见，黑帧绘制确认后才清理runtime。相关headless与Forward+专项均exit0；这只是P0表现时序修复，不改变R52–R75内容闭环的planned/pending状态。

### 2026-11-14 本轮口径收口与委派边界

R52–R75逐条承接不增删ID；设计规划仍全部 `planned/pending`，其中P0实现证据单独登记，不将整条内容闭环提前标成完成。本次不改历史和登记头，主方案详设由主线程补齐。委派写作阶段未运行全局checker/sync或Godot，仅做四文件diff-check与条款对应静态核对；主线程最终checker/sync静态结果见[开发记录](../../development/2026-11-14_underwater_experience_plan.md)，不以静态结果代签新体验运行通过。

### 2026-11-14 P0实现承接与专项证据

已实现的P0范围：`DiveAir`候选A耗气（深度归一化、悬停/巡航/冲刺倍率、工具动作可选微成本、头灯不额外耗气、正式潜水关闭水下续气）；Shared Controller镜头候选默认9.5m、5–16m、vFOV74/冲刺80、显式`KEEP_HEIGHT`；同一Controller在Session冻结期间受白名单授权推进exit表现tick；旧九图与家园出水改为浅层碰撞安全短段，否则0.45秒短表现后交由圆幕压缩返程，不在明场线性穿墙到水面。相关测试口径同步至dive-control、dive-transition、dive-maps、underwater-experience与core selftest的耗气断言。

专项实测：隔离headless `dive-control 406/0`、`dive-transition PASS`、`dive-maps PASS`，证据 `/Users/zyq/work/sea-work/verification/20261114-165857-dive-p0-air-camera-exit-ef80b0`；Forward+真实渲染1280x800/60FPS `visual-dive-control PASS`、`visual-dive-transition PASS`，证据 `/Users/zyq/work/sea-work/verification/20261114-170124-dive-p0-visual-air-camera-exit-15ee28`；`underwater-experience PASS`，以及修正72°旧断言后 `visual-underwater-experience PASS`，证据 `/Users/zyq/work/sea-work/verification/20261114-170450-dive-p0-underwater-experience-f412f8`、`/Users/zyq/work/sea-work/verification/20261114-171701-dive-p0-visual-underwater-fixed-8ab139`。未宣称真实3–5分钟完整路线、P1内容结算、P2动画装备或P3宽高比/Compatibility矩阵完成。

直接运行工程内`tests/integration/selftest.gd`未获有效结果：脚本在既有前置环境下报`Identifier not found: Zones`，外层exit0但不能算通过；隔离`core`批次曾包含多项未归因的视觉、资产、NPC和资源生命周期失败，不作为P0证据。

### 2026-11-14 P0退出时序收口补验

复审发现正式Session在 `dive_exit_tick()` 返回完成时可能过早进入 `surface`，导致 `dive_end()` 在真实黑帧前隐藏水下画面。现已改为：正式Session在 `exit` 中保留同一runtime和潜水角色，由 `exit_presentation_finished` 表示短表现完成；Session先完成 `cover_blank()` 与真实 `frame_post_draw` 黑帧，再调用Controller的 `complete_exit_presentation()` 清理到 `surface`。低级无Session预览继续保持同步退出兼容行为。

同时收口三处P0边界：工具动作参数接入Air更新；冲刺倍率要求实际运动且碰撞挡停清除冲刺意图；浅层出水首帧零位移不再误报阻塞。新增 `dive-transition` 断言确认收幕期间 `runtime`、Controller的 `exit` 和潜水角色仍可见。

补验报告：`dive-control`、`dive-transition`、`dive-maps` 均exit0，批次 `/Users/zyq/work/sea-work/verification/20261114-175029-dive-p0-exit-sequencing-fix-e76e34`；`visual-dive-transition`、`visual-dive-control` 均exit0，Forward+批次 `/Users/zyq/work/sea-work/verification/20261114-175307-dive-p0-exit-sequencing-visual-fix-1fc609`；加入黑帧前可见断言后的 `dive-transition` exit0，批次 `/Users/zyq/work/sea-work/verification/20261114-175537-dive-p0-exit-sequencing-regression-assertion-7cf265`。这只收口P0退出时序，不升级R52–R75的完整内容闭环状态。

状态更正：此前记录“core批次仍在运行”只反映中间观察；该批已安全停止，最终状态为killed、无全局最终退出码。观察到的其它失败保留为未完成/未归因，不写成已证实与本P0无关。

### 2026-11-14 主线程文档验收与全局阻塞

主方案已补齐16节详设，GDD及四功能共29条spec/ledger逐条对应，定向检查0问题，58个新增本地链接/锚点通过，8份功能文档历史前缀与4登记头未变；diff-check exit0。全局sync实际exit1/539 issues，正式check exit1/540 issues；与复审开始前工作区check的问题集合完全相同，新增0/减少0。主要为472运行hash、14源hash、51历史断链及3项资产配对/植物资源引用/派生索引；未刷hash或伪造报告，完整结果见开发记录第8节。设计交付完成不等于全局门禁通过，游戏代码/新装备/新目标/摄影链路及连续玩法视觉验收均未实施，新增条款继续planned/pending。

### 2026-11-14 P1远征数据协议第一阶段

本节覆盖当前工作区中已落地、但尚未等同于完整玩法闭环的 P1 协议实现；不改登记头、不删除上方历史。状态仍为 `partial`，R52–R75 的真实内容与表现验收仍 `planned/pending`。

| 对应设计条款 | 当前实施状态 | 当前证据 / 未完成边界 |
|---|---|---|
| SEA-DIVE-R58/R59/R61/R70/R71 | **协议已接入，真实目标未接入**：`DiveSession` 持有可选 `expedition.version=1`、07:00 epoch、consumed/daily_yield/photos；旧 found/opened 独立保留。`SaveSchema` 将 expedition 作为可选模块，缺整个模块迁移为空，已有模块缺字段/类型/重复ID/分数不一致/路径引用非法会拒绝；Main 注册表按候选存档 `time` 校验 epoch/照片日期。 | P1 `dive-maps` 873/0：legacy wire、目标归属、token 并发/取消/过期、配额、照片构图摘要、相对引用、JSON往返。尚未有正式地图打捞/捕鱼/摄影节点、交互UI或异步图片文件生产者。 |
| SEA-SAVE-R21 | **跨owner奖励协议第一阶段已接入**：Inventory 新增静默 `begin_add_all/commit_add_all/rollback_add_all`，Session 先做固定目标奖励与日配额校验，再预留库存、提交 expedition 与库存并统一广播；失败回滚且不耗目标。旧宝箱仍使用既有 `give_rewards` 原子入口。 | `b2-pickup-transactions` 191/0；`dive-maps` P1 事务夹具覆盖满包/重复/取消/奖励不匹配。尚未接真实打捞/捕鱼动作的距离、LOS、动作中断、捕鱼命中和目标实体消费。 |
| SEA-DIVE-R63/R72/R73 | **Session门禁已接入**：活动要求 active + swim + 非 switching/frozen，token绑定session代次、target、action、epoch；换图、出水、读档、dispose会失效。照片记录先存摘要，改进分数以旧最佳为准，图片引用仅接受受控相对字符串。 | `dive-control` 406/0、`dive-transition` exit0、`dive-maps` 873/0；存档回写/返回后单次保存请求、真实异步图片成功/失败/迟到回调尚未接入。 |

P1当前结论：**远征 wire、严格校验、Session token、Inventory静默事务和协议级照片记录已实现并完成窄范围回归；家园5个打捞目标、2个捕鱼代理、6个摄影观察点、HUD/UI、真实活动时长与图片异步链路仍未实现，不能签完整海底玩法。**

本阶段证据：`/Users/zyq/work/sea-work/verification/20261114-190910-dive-p1-target-ownership-6653a6`、`/Users/zyq/work/sea-work/verification/20261114-191056-dive-p1-final-control-regression-b2f959`、`/Users/zyq/work/sea-work/verification/20261114-191206-dive-p1-final-transition-regression-6f86c2`、`/Users/zyq/work/sea-work/verification/20261114-191428-dive-p1-final-inventory-regression-223e8d`、`/Users/zyq/work/sea-work/verification/20261114-191710-dive-p1-save-schema-seed-5b4c3b`、`/Users/zyq/work/sea-work/verification/20261114-191827-dive-p1-save-schema-corrupt-seed-c90d60`、`/Users/zyq/work/sea-work/verification/20261114-191946-dive-p1-save-schema-protection-6b4546`、`/Users/zyq/work/sea-work/verification/20261114-192115-dive-p1-framework-regression-bcfc34`。

<a id="dive-swim-feel-ledger"></a>
## 2026-11-19 潜水游感与障碍缓冲实施承接

承接 [SEA-DIVE-R76–R81](spec.md#dive-swim-feel-design) 与 [SEA-MOVE-R33–R36](../move/ledger.md#move-dive-swim-feel-ledger)。已实现并完成当前范围专项；功能总体仍为 `partial`。批次、实测和未验范围见[开发记录](../../development/2026-11-19_dive_swim_feel.md#dive-swim-feel-signoff)。

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-DIVE-R76 | 已接入十图共享 Controller 和独立潜水 Character；Map 保留原碰撞执行 | `dive-maps` 873/0；`dive-control` 466/0。 |
| SEA-DIVE-R77 | 已验证开幕静止、释放后头先且后踢、稳定水中 Q 头先 | `dive-transition` 504/0，真实 408/0；家园连续取帧 21 张，操控侧拍另含 Q。 |
| SEA-DIVE-R78 | 已验证前游/松键滑行、对齐 S 倒蹼、反向侧移转身、原点击和手动接管 | `dive-control` 466/0，真实 494/0；倒游定值 2.7 m/s。 |
| SEA-DIVE-R79 | 已验证家园胶囊扫查询和旧图判阻抽样，无位置副作用 | 家园真实塔墙、街面与 zone1 楼体、地台均无夹具；`sunroom-collision` 2824/0。 |
| SEA-DIVE-R80 | 已验证接触前降速、收臂收蹼、挡停不空踢及撤离衰减 | 保留家园不规则墙面低速擦移，不按完全静止签；全路线、多体型、多帧率待验。 |
| SEA-DIVE-R81 | 未改场景、摆位、镜头逻辑、Air、过场/读存档，并完成相关回归 | `framework-integration` 52/0，`save-seed` exit 0，摆位 6 处通过。全库静态门禁仍受已有登记问题阻塞。 |
| SEA-DIVE-R86 | 水色梯度改明亮青绿：深度衰减下限 0.26→0.76，深层顶/底色提到饱和青绿；雾、天空、粒子与海面远端继续共用 `uw_gradient_display`，雾密度曲线未改。 | `visual-underwater-experience` Metal 534/0，60m 平视上半幅亮度 0.554、绿-红差 0.519；旧海域 `visual-underwater-capture` 套图与 `dive-maps` 均 exit 0，[记录](../../development/2026-11-09_underwater_surface_wave_reuse.md#2026-12-03-深水水体提亮)。 |

## 2026-11-20 正式世界总集成门禁

R08/R09/R65/R76：旧正式入口正常选中 zone1、走实际 HUD 完整出入水链并返回同一船、人、Main、镜头及环境；不改潜图选区、不把旧入口结果冒签为白盒接线。 部署状态不变，结果及未验边界见[开发与证据](../../development/2026-11-20_formal_world_integration.md)。


## 2026-11-20 正式 Main 手动海上 3C

R09/R76：同一实体船通过海面按键航行后按正式指令下潜，家园水域仍优先 `dive_home_seabed`；恢复同一 Main、船、人、姿态和镜头、再次手动划行。旧九图兼容 `dive-maps` 882/0。 [实窗、碰撞来源和未覆盖范围](../../development/2026-11-20_formal_manual_sea.md)。

## 2026-12-03 潜水海底图册

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-DIVE-R82 | [海面／潜水交互图册](../../../web/sea-surface-grid.html#dive)已收录十张独立俯视图；7 张有默认切图来源，另 3 张仅目录。切换与 50 米网格保留验证通过。 | `visual-dive-atlas` Metal Forward+ 实拍 10 图，退出 0；[记录与边界](../../development/2026-12-03_sea_surface_coordinate_grid.md#潜水海底图册)。未复测全潜水路线、碰撞、实际水下光学及低端性能。 |

## 2026-12-03 正式潜水格网

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-DIVE-R83 | `dive_grid.gd` 提供互不重叠的字母列＋数字行矩形表；Main 只传海面实际坐标，Session 接受前解析并锁定，不再读取泊位或家园归属圆。 | `dive-maps` 检查边界、矩形、图 ID 与未登记海域。 |
| SEA-DIVE-R84 | 家园用世界 X/Z，独立图在浅盆地内保留同名格与相对位置，安全候选限于同格；切图、进度、上浮事务沿用既有端口。 | `dive-transition` 核对家园与霓虹沉街花园正式入水及返回；不能把抽查当全格实游。 |
| SEA-DIVE-R85 | 网页图册显示格范围，点击海面格可前往水下同格，也可反向对照。原建筑底图和玩家界面保持。 | `visual-dive-atlas` 实拍 10 图、退出 0；索引 [atlas/v01](atlas/v01/index.json)。 |

## 2026-12-03 远雾跟随水下海面色卡

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-DIVE-R87 | 家园与旧海域的屏幕远雾、可见远背景及水面淡出终值共用自定义色卡派生值。近景基色、消光量、环境辐照、面板现有 48 项及保存值保持。 | 隔离回放用户预设，调参 116/0、Metal 实窗 555/0，均退出 0；[同机位 A/B 及验证范围](../../development/2026-11-09_underwater_surface_wave_reuse.md#2026-12-03-远雾匹配自定义水面)。 |
| SEA-DIVE-R88 | 中层远景保留青蓝，60–72 米逐渐回到原深水配色。提亮只进入远雾、背景和水面淡出终色；雾量及预设不变。 | 家园 43/60/66/72 米实拍和远端遮蔽物显隐验证通过；[验证记录](../../development/2026-11-09_underwater_surface_wave_reuse.md#2026-12-03-中层水色保留到-60-米)。 |

## 2026-12-04 家园海底纪念品装配

家园海底仍按 R83–R84 加载，场景内新增三个定点旧物组，所有权、拾取与存档归 [SEA-KEEPSAKE-R11/R12](../keepsakes/spec.md#2026-12-04--家园海底定点布置)。不改胶囊移动、深度限位、水体或旧图目录。隔离联跑 `dive-maps` 917/0、`dive-transition` 507/0，退出 0；从家园测试入水点至二十件的可拾站位经实体胶囊双向扫掠。[布置及范围](../../development/2026-12-04_home_seabed_keepsakes.md)。

## 2026-12-07 海底泥土与种子采集

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-DIVE-R89 | 家园海底 `MaterialLayout` 六处定点：泥土堆三处、种子袋三处；`SeabedMaterials` 只做陈设、提示与 `G` 采集，产出既有 `soil` / `seed`，每日按 key 一次。已采记录存于远征快照 `materials`，不写入 `keepsakes`。 | `seabed-materials` 68/0、`visual-seabed-materials` 实拍；覆盖满包拒绝、重复与次日刷新、快照校验与重入。 |

<a id="dive-bag-oxygen-ledger-20261207"></a>
## 2026-12-07 潜水电包、上浮门禁与深度耗氧实施承接

承接 [SEA-DIVE-R90–R94](spec.md#dive-bag-oxygen-20261207)。电包是本次潜水的 8 格临时视图，物品仍由 Inventory 唯一持有；不新增存档键，不改根 v4。

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-DIVE-R90 | `DiveBag` 固定 8 格、按 `stack` 合堆；`DiveSession` 在收藏品与材料采集入口先占电包格，满格整件拒绝。HUD `DiveBagPanel` 固定 8 个格子并显示图标/件数。 | `seabed-materials` 通过 8 格容量、采集入包、HUD 8 格与丢弃扣除；`home-seabed-keepsakes` 复核真实 G 拾取仍走原事务。 |
| SEA-DIVE-R91 | HUD 选中一格后“丢弃选中”调用 `DiveSession.discard_bag_entry`：先扣同一 Inventory，再把收藏品实体留在当前海域；材料只扣除。 | `seabed-materials` 验土壤丢弃后 Inventory 扣除、电包格释放。 |
| SEA-DIVE-R92 | `_apply_air_penalty` 只在 `air.emptied` 时执行一次，按件数保留不超过一半，后获得的一半从 Inventory 扣除。 | `seabed-materials` 真实缺氧返航：soil×1 + seed×2 → 保留 1 件 soil、seed 全失，电包清空。 |
| SEA-DIVE-R93 | `DiveSession.surface()` 走 `DiveRuntimeController.request_auto_surface()`：浅水直接进 exit；深处置 `_auto_surface`，每段以 `dive_route()` 规划约 6 米爬升（`AUTO_SURFACE_LATERALS` 兜底横向绕挡），`_auto_surface_tick()` 在 `SURFACE_RANGE=6.0` 内自动交接 `request_surface()`。玩家推杆、`cancel_navigation()`、点击水面或路线被挡都会解除自动。`debug_surface()` 与地图层 `surface()` 仍是夹具/工具的强制收束端口；缺氧走 `request_surface(true)`。 | `dive-control` zone1 校验 20 米点击不瞬移、自动爬升 >8 米后才进入 exit；`seabed-materials` 浅水真实上浮且 `_exit_compressed=false`；`dive-transition` entering 阶段菜单上浮仍保留。 |
| SEA-DIVE-R94 | `DiveAir.depth_steps()`：50 米起每 20 米一档，`depth_step_factor()` 每档 +30%，与连续深度/移动/冲刺共同相乘；HUD 不增加档位文字。 | `dive-control` 十图校验档位 0/1/2/3/4 与 50/70/90 米每秒耗氧常数值。 |

| SEA-DIVE-R95 | `dive_map_hud.gd` 的命令栏只建 `DiveSurfaceButton` 一枚按钮，`command_buttons` 仅剩 `surface`；`_process` 按 `session.auto_surfacing()` 写「上浮/上浮中」，不再因深度调暗。右下“操控提示”面板整块删除。 | `visual-click` 直接枚举命令栏按钮只有「上浮」，并实拍电包 8 格与单按钮 HUD；`click` 仍验海面 HUD 入口。 |

电包只存在于当前潜水运行时：切图、返回、`dispose` 都会清空；活动潜水期间写盘仍由既有 busy 门禁阻断，不把电包写入 v4 存档。

<a id="dive-sunroom-ambience-ledger-20261210"></a>
## 2026-12-10 家园海底氛围三件套实施承接

承接 [SEA-DIVE-R96–R104](spec.md#dive-sunroom-ambience-20261210)。三件套都是家园海底的观赏内容，不写玩法状态、不改潜水规则、Air、存档结构与既有碰撞；功能总体仍为 `partial`。实施细节、踩坑与证据见[开发记录](../../development/2026-12-10_sunroom_ambience.md)。

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-DIVE-R96 | `FishPaths` 下 8 条 `Path3D`（入水点下方小环、浅水大环线、中层 S 形长线、深层绕柱大环、上层主街、下层街道、横向短街、南侧街区小环）各挂一个 `Emitter`（`fish_path_emitter.gd`），合计 170 条鱼、6 个鱼种。路线即鱼群路径，在编辑器里直接拖控制点与手柄；`tools/build_fish_paths.gd` 只是初始摆点，重跑会覆盖手调结果。 | `sunroom-ambience` 133/0：每条路线有长度、每条鱼都在路线包络内、每条鱼朝自己面对的方向前进（170/170 条被判，最差方向余弦 0.9385）、缩放合理。 |
| SEA-DIVE-R105 | 发射器新增 `school_size` / `school_radius` / `school_spacing`：按群发射，同群共用出发点与游速；群内位置走拒绝采样，判据是平行盒子的分离轴检测（近景模型实测包围盒 + 着色器摆尾/起伏位移 + 两条鱼各自的游走量）。`statistics()` 报 `school_overlaps` 供验收。 | `_probe_fish_overlap.gd` 世界空间 15 轴 SAT 实测：同群交叠 **0 对**、采样未满足约束 0 条。`_probe_fish_schools_density.gd` 复测成群度：最差群内最近邻 0.94 m = 2.2 体长（判据 < 3 体长）、穿模 0/170。 |
| SEA-DIVE-R106 | DeepColumn / MainStreet / CrossStreet / NorthLoop 的控制点由 `_probe_fish_solve_routes.gd` 栅格 A* 在**真实碰撞体**上重解（`_nearest_free` 吸附最大连通域），四条全部被挡 0 处；`_probe_fish_sweep.gd` 复核八条全程通畅。带渲染的 `_probe_fish_schools.gd` 注册进 runner（`visual-sunroom-fish-schools`）。 | `visual-sunroom-fish-schools` 36 checks 0 failures：八条路线近景与群像各出图 8/8、开/关鱼群像素差证明 8/8 真被渲染、穿模 0 条、焦点鱼在 9/36/110 m 分落近/中/远三档。 |
| SEA-DIVE-R97 | `art_source/underwater/fish/sea_fish.blend`（Blender 5.3.0）+ 生成脚本 `tools/blender/underwater_fish/build_fish.py` + `godot/assets/models/underwater/fish/sea_fish.fbx` 与 `sea_fish.json` 契约：7 骨骼蒙皮权重归一、三套动画 `swim_cruise` / `swim_dart` / `swim_idle`（1.0 / 0.5 / 2.4 秒）。运行时摆尾走 `fish_swim.gdshader`，曲线常量与 `fish_species.gd` 的 `SWIM`、生成脚本的 `SWIM_PROFILES` 同名同值。 | `sunroom-ambience` 核验 FBX 蒙皮 7 骨骼、权重和≠1 的顶点数为 0、三套动画齐全、UV 与顶点色齐全；`_probe_fbx_skin.gd` 复核 3 个 bind 与各 14 条轨道。 |
| SEA-DIVE-R98 | 三档网格（647 / 219 / 69 三角面）同在一份 FBX 内，运行时每档一个 MultiMesh、逐档一个 draw call，按鱼到相机的距离分档（`lod_for_distance()` 是判定的唯一来源，`sample()` 与验收接口共用），`force_lod` 可强制档位供验收与截图。验收走 `agent_transforms()` / `agent_world_positions()` / `agent_lods()`，不用 `MultiMesh.get_instance_transform()`。 | `sunroom-ambience` 断言三档三角面递减、相机贴近时近景档有鱼而拉远后清空。**基准必须是某条鱼的实际位置**，不能用发射器节点原点（那是曲线起点，鱼沿几十米曲线分布）。LOD 档位要看**指定那条鱼自己**：`agent_lods()`。 |
| SEA-DIVE-R99 | `sunroom_region.tscn` 里的旧 `FishSchools`（8 个 `fish_school.tscn` 实例）整段删除，换成 `FishPaths`。海面 `sea_props.gd` 仍在用的 `src/pickups/fish_school_visual.gd` 未动。 | 场景 diff 可见旧鱼群整段移除；`sunroom-collision` PASS、`underwater-experience` PASS。 |
| SEA-DIVE-R100 | `seaweed_card.gdshader` + 图集 `assets/textures/vegetation/seaweed_atlas.png`（4 列形态 × 3 行 LOD，1024²，由 `tools/blender/underwater_seaweed/make_seaweed_atlas.py` 生成）。每株一对交叉面片，三档竖向分段 8 / 4 / 1（每株 32 / 16 / 4 三角面）。面片走 alpha 截断 + `depth_draw_opaque`，不写 ALPHA。透射项不重复乘基础色。 | `sunroom-ambience` 断言三档三角面递减、三档都出现过；实拍确认逆光透光、无黑带、无穿模。 |
| SEA-DIVE-R101 | `seaweed_patch.gd` 用物理射线打真实碰撞接地；`_sand_ok_at()` 逐字复现着色器的沙斑边缘 discard 判据并比较沙面高度与株位地面高度。8 丛共 758 株、25 块。中心探针用 `_ground_below()` 穿透斜坡/立面逐层往下找朝上的面（最多 8 层），并重试到中心射线打中为止（最多 240 物理帧）。LOD 按块切，块心先过节点全局变换再比相机距离。 | `sunroom-ambience` 断言每丛都种上、每株脚下有沙；`_probe_seaweed_layout.gd` 19 checks 0 failures（758/758 脚下有沙、沙面高出地面 0.025–0.286 m、八丛逐丛抓图 8/8、同框 8/8、玩家视角 4/4）。 |
| SEA-DIVE-R102 | `tools/build_seabed_sand.gd` 离线烘焙落盘 `assets/baked/seabed_sand.{bin,json}` 与 1 m 距离场遮罩 `seabed_sand_mask.bin`：19,774 三角面 / 11,767 顶点 / 36 块 / 29,696 m²，是城市 2,903,296 三角面的 0.68%。沙层不建碰撞、不写 ALPHA、走边缘 discard；沙斑形状由遮罩贴图 + 两层噪声决定。 | 烘焙器落盘前自检；`sunroom-ambience` 断言沙层已加载；沙色与沙粒经真渲染实拍校准。 |
| SEA-DIVE-R103 | `seabed_sand.gd` 维护一张跟随潜水员的压痕窗口图（512² / 64 m，盖章半径 0.42 m、强度上限 0.78）、扬沙池（40 个实例）与贴底更深的印章；`seabed_sand.gdshader` 按压痕梯度给斜光 + 坑底遮蔽，并降低压实处的颗粒对比度。沙粒是每格一颗位置与半径都随机的圆点。区域只在真正潜水时推进压痕与扬沙。 | `sunroom-ambience` 覆盖踩踏留痕、悬空不留痕、扬沙生成、压痕不消失、窗口滑走后旧压痕丢弃。窗口丢弃是有意的内存边界，不是缺陷。 |
| SEA-DIVE-R104 | 珊瑚未改：`ecology.tscn` 的 32 簇珊瑚、模型、摆位与碰撞全部保持。盘点结论「珊瑚几乎全在沙斑边缘」（实测 32 簇里 29 簇距离 ≤ 1 m）已写进海草落点规则的前提说明。 | 无珊瑚改动；海草靠「放大半径 + 只种在沙里」铺到珊瑚脚下。 |

三件套的正式回归是新增的 `sunroom-ambience`（`godot/tests/test_sunroom_ambience.gd`，已注册进 `scripts/run_verification.py`），鱼群另有一套带渲染的实拍验收 `visual-sunroom-fish-schools`（`godot/tools/_probe_fish_schools.gd`）。此前鱼群、海草、沙层只有临时探针在验——探针不进 runner 等于没有回归。本轮回归口径：`sunroom-ambience` 133 checks 0 failures、`visual-sunroom-fish-schools` 36 checks 0 failures、`sunroom-collision` PASS、`underwater-experience` PASS；`sunroom-underwater` 80 checks 1 failure（`every retained instance still points at the same packed component`）是 HEAD 就有的基线红，与本轮无关。

实拍抓到过结构断言查不出的四件事，改判据时一并记下：
- **鱼不成群**：原来鱼是沿整条路线均匀撒开的，88 米环线上 22 条鱼相邻平均隔 3.7 米（11 个体长），拍出来是零散几条。→ 加 `school_size` / `school_radius`（R105）。
- **同群鱼穿插**：纯随机采的群内偏移让两条鱼贴到 0.06 米（0.16 体长），实拍里叠成一坨；而密度探针只量**平均**最近邻（0.79 米），平均值把少数几条贴在一起完全抹掉。→ 加间距约束的拒绝采样（R105）。判据曾漏掉着色器的整体起伏，差 0.004 米交叠，被世界空间 SAT 抓到。
- **路线穿墙**：最初定路线时的扫掠跑在 headless 的**错误碰撞体**上（MultiMesh 读回恒等 → 阳光房基座碰撞体丢光旋转/缩放），修好后重扫八条里有四条被挡。→ 栅格 A* 在真实碰撞体上重解（R106）。
- **朝向判据失效**：不能用「离鱼最近的曲线点」的切线当期望——NorthLoop 弧长 108.7 米与 116.6 米处有个发卡弯，两条腿空间只隔 0.26 米而切线相反，最近点会落到另一条腿上，4 条鱼游得完全正确（自己那段弧长的切线·朝向 = 1.000）却被判成倒着游。→ 改成「过 0.25 秒后鱼有没有朝自己面前走」，170/170 条全判、无跳过。

未完成边界：三件套只覆盖家园海底，未接旧九图；鱼群不参与捕鱼/图鉴/存档；海草与沙层没有性能实测数据（三角面与 draw call 数已量，帧率未测）；沙斑内部仍有约 609 个点（20%）沙面低于铺装、最深 0.498 m，已确认主要是头顶架空结构造成的假阳性，未做进一步处理。跨群鱼在路线发卡弯处偶发擦身而过（实测 DeepColumn 在 t=120 秒有 2 对），未做跨群间距约束。

<a id="dive-fish-species-expand-ledger-20261210"></a>
## 2026-12-10 鱼种与规模扩充实施承接（同日第二轮）

承接 [SEA-DIVE-R107–R113](spec.md#dive-sunroom-ambience-20261210)。用户要求「鱼群的种类需要多一些，主要是色彩和大小。还有范围大小。可以在海底多布置一些」。只加观赏内容，功能总体仍为 `partial`。实施细节与证据见[开发记录](../../development/2026-12-10_fish_species_expand.md)。

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-DIVE-R107 | `fish_species.gd` 从 6 鱼种扩到 **17 鱼种**：体长 0.13–1.16 m（8.9 倍，原先只有 0.24–0.42 = 1.75 倍），色相铺满黄 / 橙 / 红 / 玫红 / 紫 / 蓝 / 青 / 绿 / 银白 / 深蓝黑。`SPECIES_ORDER` 同步，发射器的 `@export_enum` 也补齐。 | `sunroom-ambience` 231 checks 0 failures：17 鱼种全部出场、体长跨度 ≥ 6 倍。 |
| SEA-DIVE-R108 | 新增**体型**维度 `shape`（体侧 / 背腹 / 体长的非等比缩放，z 恒为 1.0），17 个鱼种里 12 种体型档位。实例变换走 `look * Basis.from_scale(_shape * scale)`（局部缩放，不用会扭歪的 `Basis.scaled`）；体型同时进 `_school_offset()` 的盒子半长与中心、`_probe_fish_overlap.gd` 的世界空间 SAT，以及两条测试的体长判据（改取 z 轴）。 | `_probe_fish_overlap.gd`：同群交叠 0 对、采样未满足约束 0 条。`_probe_fish_schools.gd` 断言体型档位 ≥ 5 种。 |
| SEA-DIVE-R109 | `_drift_scale()` 按体长缩放群内游走量（`DRIFT_REACH` 是 0.34 m 锚点值）；`swim_rate()` 按 `pow(0.34 / length, 0.6)` 降摆尾频率，只改 `swim_period`、不多出动画。 | `_probe_fish_schools_density.gd`：最差群内最近邻 2.7 体长（判据 < 3）、穿模 0 / 421。 |
| SEA-DIVE-R110 | 路线 8 → **20 条**、鱼 170 → **421 条**，规模分四档（迷你 5–7 条 / 小 8–12 / 中 14–20 / 大 28–40，半径 0.48–2.6 m）。`build_fish_paths.gd` 支持可选的 `school_spacing` / `size_jitter`。 | `_probe_fish_sweep.gd`：20 条路线在真实碰撞体上全部全程通畅。 |
| SEA-DIVE-R111 | 暖色鱼全部放浅层（y 72–92，实测 100% 净空），街区层只放冷色。MainStreet / TetraLane 两处误配的暖色鱼种已改回冷色，另加 GoldReef / LemonDart 两条浅层路线安置金花鮨与柠檬灯鱼。 | 色彩探针量化：8 条暖色路线主色色相漂移全部 ≤ 25.6°。 |
| SEA-DIVE-R112 | `fish_swim.gdshader` 加 `color_preserve` 固有色保持（`EMISSION += base * color_preserve`），鱼种表逐鱼种给 `glow`：暖色 0.55–0.90、冷色 0。第一版 0.30–0.45 实测不够。 | `visual-sunroom-fish-color` 17 checks 0 failures：暖色主色饱和度保持 58%–80%、主色占鱼身 36%–75%。 |
| SEA-DIVE-R113 | 新建 `godot/tools/_probe_fish_color.gd` 并注册进 runner（`visual-sunroom-fish-color`）：同机位开 / 关鱼群拍两张，像素差里挑**主色像素**（色相在窗口内、饱和度不低于固有色的 0.35 倍）量色相 / 饱和度 / 占比，统计前做一次 4 邻域腐蚀。 | 见 R112。**这条探针第一版量错了东西**（整条鱼平均色），把肉眼读得很清楚的金花鮨判成 32% 保持率而红 —— 与「成群度不能只量平均最近邻」是同一个坑。 |

本轮回归口径：`sunroom-ambience` 231 checks 0 failures、`visual-sunroom-fish-schools` 74 checks 0 failures、`visual-sunroom-fish-color` 17 checks 0 failures、`_probe_fish_sweep.gd` 20 条全通畅、`_probe_fish_overlap.gd` 同群交叠 0 对、`_probe_fish_schools_density.gd` 穿模 0 / 421；`sunroom-underwater` 80 checks 1 failure 仍是 HEAD `be00d554` 就有的那条基线红（已用 git worktree 对照证实），与本轮无关。

实拍再次抓到结构断言查不出的两件事：
- **暖色被水色洗掉**：结构断言全绿时，深红笛鲷读成暗红褐、琥珀雀鲷读成暗橙、落日蝶鱼读成芥末黄。根因是水下太阳光偏青、红通道本来就少，暖色只靠 `ALBEDO × 引擎光照` 拿不到足够的红。→ 着色器加固有色保持（R112）。
- **暖色鱼放进深水层会整只读不出来**：柠檬灯鱼放 y=-17 时色相漂移 120°（黄读成青）、金花鮨放 y=-8 时饱和度只剩 5%（读成灰）。这违反了鱼种表里自己写的「暖色鱼放浅层」。→ 改路线鱼种分配 + 补两条浅层路线（R111）。

未完成边界：同上一节全部保留（未接旧九图、不参与捕鱼/图鉴/存档、无性能实测、沙斑内部 609 个点、跨群鱼偶发擦身而过）。新增一条：跨群擦身而过在扩充后仍是 1 对（ShallowDrift t=4），跨群间距约束未做。

<a id="dive-mega-schools-seaweed-expand-ledger-20261210"></a>
## 2026-12-10 巨群档与海草扩种实施承接（同日第三轮）

承接 [SEA-DIVE-R114–R119](spec.md#dive-sunroom-ambience-20261210)。用户要求「海底的鱼群，可以有一部分是非常多的那种，可以更加大胆一些。海草也可以种植进去，从建筑、海底都可以出来。可以多一些，让海底生态更加鲜活生动」。只加观赏内容，功能总体仍为 `partial`。实施细节与证据见[开发记录](../../development/2026-12-10_mega_schools_and_seaweed_expand.md)。

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-DIVE-R114 | 路线 20 → **22 条**、鱼 421 → **1241 条**，规模上限放宽到单条 160 条 / 群 40 条。实做 ChromisCloud 160 / RoseCloud 120 / SilverRush 120 / SunsetShoal 96 / LemonDart 90 / ShallowDrift 80。巨群仍走 R105 的同群间距拒绝采样，规模放宽不等于可以穿插。 | `_probe_fish_overlap.gd`：同群交叠 0 对、采样未满足约束 0 条；`_probe_fish_sweep.gd`：22 条路线在真实碰撞体上全部全程通畅。 |
| SEA-DIVE-R115 | 海草从 8 丛扩到 **25 丛 1684 株**（街面沙地 8 丛 758 株 + 屋顶 11 丛 612 株 + 墙面 6 丛 314 株）。屋顶丛的选点判据是「株位脚下没有沙层网格」而不是高度阈值，并开 `require_same_level` 同层硬约束。 | `_probe_seaweed_layout.gd`：沙地 758/758 脚下有沙、屋顶 612/612 脚下无沙、墙面 314/314 外侧有净空。 |
| SEA-DIVE-R116 | 墙面丛三道外侧净空判据（`wall_clearance` 球 / 水平 `wall_side_reach` / 45° 上行 `wall_sky_reach`）全开，株位必须落在种植圆盘内。 | `_probe_wall_patch_sites.gd` 选点；`_probe_seaweed_layout.gd` 墙面 314/314 外侧有净空、全部落在圆盘内。 |
| SEA-DIVE-R117 | 删掉与墙面相切的净空球，球心必须比半径离墙更远。上一轮墙面丛整丛打空 3 丛就是相切球造成的（平整外墙上假阳性 60.2%，8 方向 × 4 高度各试一次等于 32 次 40% 存活率）。 | `_probe_wall_clearance.gd` 实测相切球假阳性率；改后墙面丛全部种满。 |
| SEA-DIVE-R118 | 墙面草的生长方向走 `up_dir = UP.lerp(outward, wall_lean)`，`wall_lean` 由 0.55 改成 0.35（仰角 39° → 62°）。验收量**实例基的 Y 轴**而不是命中面法线。 | `_probe_wall_growth.gd` 的 A/B 实拍；`visual-sunroom-seaweed-wall` 墙面丛最小仰角 62°、偏横 0 株。 |
| SEA-DIVE-R119 | 新建 `godot/tools/_probe_wall_visible.gd` 并注册进 runner（`visual-sunroom-seaweed-wall`）：沿株位外法线退后正对墙拍，三层判据（开 / 关像素差、逐株穿模球体查询、逐株生长仰角）。 | `visual-sunroom-seaweed-wall` 33 checks 0 failures（上一轮口径，含墙面苔藓分流）。 |

本轮回归口径：`_probe_fish_overlap.gd` 同群交叠 0 对、`_probe_fish_sweep.gd` 22 条全通畅、`_probe_seaweed_layout.gd` 五类丛逐丛判据全绿、`visual-sunroom-seaweed-wall` 33 checks 0 failures。上一节遗留的基线红（`sunroom-underwater` 的 `every retained instance still points at the same packed component`）与本轮无关。

未完成边界：同上一节全部保留（未接旧九图、不参与捕鱼/图鉴/存档、无性能实测、沙斑内部 609 个点、跨群鱼偶发擦身而过）。

<a id="dive-kelp-moss-ledger-20261211"></a>
## 2026-12-11 宽叶巨藻与贴地苔藓实施承接

承接 [SEA-DIVE-R120–R125](spec.md#dive-kelp-moss-20261211)。用户要求「海草是那种长的海带一样的海草……这个也可以保留，但是我需要的是那种」「高的海草至少 20 米起步，不然感受不出来」「海带林参考这个感受，尽量叶子向上飘，不要往两边炸开」。原有 25 丛长海带保留不动，新增两种形态共用同一个种植器（`kind` 决定图集 / 网格 / 生长方向 / 着色器参数），海草丛 25 → **41 丛**、1684 → **2486 株**。只加观赏内容，功能总体仍为 `partial`。实施细节与证据见[开发记录](../../development/2026-12-11_kelp_and_moss.md)。

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-DIVE-R120 | 6 丛宽叶巨藻 52 株，株高 **20–32 m**（`height_min = 20 / height_max = 32`，`headroom = 34`）。种植器导出上限从 16 m 放到 40 m、`headroom` 上限放到 60 m。丛位由 `_probe_kelp_sites.gd` 实测选定：街面 2511 个采样点里头顶净空 ≥ 34 m 的 462 个（18.4%）、四周水平净空也 ≥ 4.5 m 的 232 个，取格内某个**实测合格点**而不是合格点的重心，离现有丛 ≥ 9 m、丛间 ≥ 24 m。 | `_probe_seaweed_layout.gd`：巨藻 52/52 头顶净空够株高、株高下限全部 ≥ 20 m；`sunroom-ambience` 同两项断言。 |
| SEA-DIVE-R121 | 图集 `kelp_atlas.png`（512×2048 一格，2048×6144 整张）由 `make_kelp_atlas.py` 重写为「中线弧线 + 逐像素最近距离」画法：切线角从初始仰角 28°–36° 按 `curve_pow` 渐变到末端角 78°–86°，`CURVE_STEPS = 56`。气囊在叶柄基部（`base_x + side * 14`），叶片按随机深度排序后叠印，叶柄基部半宽系数 0.30。 | `visual-sunroom-seaweed-kinds` 11 checks 0 failures：巨藻开/关像素差 36604、仰视 131447。人眼看图确认读成「叶片向上飘的窄高海带柱」。 |
| SEA-DIVE-R122 | 巨藻与长海带的五项按 `kind` 分流：网格分段 24 / 12 / 4（vs 8 / 4 / 1）、摆幅按 `mean_height / SWAY_REFERENCE_HEIGHT(2.6)` 等比放大、压低系数除回 `scale²`（着色器新增 `sway_drop` uniform）、透射色 `KELP_TRANSLUCENCY_TINT = Color(0.90, 0.86, 0.42)`（vs 长海带亮绿）、上方净空 `headroom`。 | `visual-sunroom-seaweed-kinds`：巨藻近景档 96 三角面/株（24 段）断言；`_probe_seaweed_layout.gd` 巨藻近景档同为 96。 |
| SEA-DIVE-R123 | 贴地苔藓（`kind = 2`）三档恒为 2 个三角面，生长方向 == 命中面法线，法线跟面走、不摆动、根部压暗、四边透明毛边。验收侧苔藓**豁免**「生长仰角 ≥ 45°」并改查「完全贴着面」（余弦 ≥ 0.999），`sunroom-ambience` 的「三档三角面递减」样本丛改挑立生海草。 | `visual-sunroom-seaweed-wall` 33 checks 0 failures：墙面苔藓 180/180 完全贴着面（最小余弦 1.0000）；`sunroom-ambience` 356 checks 1 failure（唯一那条是既有基线红）。 |
| SEA-DIVE-R124 | 沙地苔藓（`sand_only = true`）的根改为落在**沙面**上（`_sand_height_at()`），新增 `_plant_roots` 数组供验收读（与 `_plant_positions` 一一对应）。根因是沙层浮在铺装之上 0.08–0.29 m（实测中位 0.090 m），而着色器近处只抬 0.03 m。 | `_probe_moss_bury.gd` 实测：修前 4 丛 360 株里 357 株近处被沙埋；修后 `_probe_seaweed_layout.gd` 沙地苔藓 360/360 根不低于沙面。 |
| SEA-DIVE-R125 | 苔藓验收机位按形态分流：沙地苔藓从上往下**俯拍**（`moss_sand_top_*`）、屋顶 / 墙面苔藓**沿株位自己的法线退开**（`moss_face_*`），墙面取离丛心最近的那一株而不是株位重心。 | `visual-sunroom-seaweed-layout` 69 checks 0 failures：沙地苔藓俯拍 4 张、屋顶 / 墙面沿法线 6 张。人眼看图确认苔藓贴面、毛边、成片、无浮空无被埋。 |

本轮回归口径：`sunroom-ambience` **356 checks 1 failure**（唯一那条 `GobyShallows 每条鱼都朝自己面对的方向前进（34 / 40，最差方向余弦 -0.274）` 是上一轮就有的基线红，与本轮无关）、`visual-sunroom-seaweed-kinds` 11 checks 0 failures、`visual-sunroom-seaweed-layout` 69 checks 0 failures、`visual-sunroom-seaweed-wall` 33 checks 0 failures。三支带渲染的验收均已注册进 `scripts/run_verification.py`。

实拍抓到结构断言查不出的三件事：
- **巨藻图集前六版读成「一根茎上挂着一串橡树叶」**：根因不是参数而是画法 —— 用「直线方向投影估 `s` 再按 `s` 加下垂量修正」时，`s` 的等值线永远垂直于初始方向，叠加下垂后叶片被压短成卵形（实测 3:1）。→ 改成先积分出中线弧线、再逐像素求到中线的最近距离（R121）。
- **叶片方向反了**：第一版按「下垂」做（末端角 -55°~-75°），用户参考图（海带林）要求的是**向上飘**。→ 末端角改正值 78°–86°，整株读成窄而高的柱子（R121）。
- **沙地苔藓 357 / 360 株被沙埋掉**：「脚下有没有看得见的沙」那一项查不出这个（苔藓贴着铺装、沙在它头顶 0.09 m 时那一项是绿的）。→ 根落沙面 + 新增「根不低于沙面」断言（R124）。

未完成边界：同上一节全部保留（未接旧九图、不参与捕鱼/图鉴/存档、无性能实测、沙斑内部 609 个点、跨群鱼偶发擦身而过）。新增两条：巨藻与苔藓只有 6 丛 / 10 丛，是否需要再加要等玩家实际观感；巨藻 20–32 m 的摆幅是按长海带相对摆幅等比放大的，没有单独做流体手感标定。

## 2026-12-13 家园海底旧社区重制

旧城本地布局更换全部 423 个模型实例，独立重做木屋水下基座。原手摆变换和潜水深度保留。75 栋建筑中 27 栋开放、48 栋封闭，另有 3 个小亭。原有跨地图组件继续服务其他区域。美术流程、验证口径和视频见[开发记录](../../development/2026-12-13_tideward.md)。

## 2026-12-13 沙床、海草群落和近岸动物

家园新增 12 条近底及沿街鱼群路线、36 只沙蟹与 2,394 个低草、扇藻、褐藻和礁石实例。沙纹和建筑积沙统一，水体灯光保持原配置。见[生态验收](../../development/2026-12-13_tideward.md#生态验收)。

## 2026-12-13 珍珠沙路 · 珊瑚与光照试版

保留 120 米可游深度、波纹范围和分层衰减边界。新增 172 组珊瑚与阶状礁石，按沙层采样，保留螃蟹和采集物周围净空。详见[参数与验收](../../development/2026-12-13_pearl.md)。

## 2026-12-13 蓝灰社区与珊瑚受光

阳光房下方六层空廊封闭，探索楼入口全保留。建筑共用图集更新为低对比蓝灰窗墙，屋顶采用分枝、海扇和层片造型。光照参数及实机证据见[本轮记录](../../development/2026-12-13_blue_harbour.md)。

## 2026-12-13 浅海日光与鱼群

建筑按表面水深接受折射日光，焦散接受屋檐遮挡。上层楼群增设 17 丛珊瑚、9 条鱼群路线及 3 只海龟。保留水面范围和水深边界。详见[同机位对照、参数和验收](../../development/2026-12-13_daylight.md)。

## 2026-12-13 鱼群受光

家园游鱼移除常亮补色，使用带阴影的日照、鱼鳞角度反光及潜水头灯。仅近景鱼群投影。详见[受光参数与黑底测试](../../development/2026-12-13_fish_light.md)。

## 2026-12-13 室内探索和采集物

更新 11 套建筑室内与 26 个固定采集点。家园海底采用独立的拾取展示尺寸。详见[动线、参数和验收](../../development/2026-12-13_exploration.md)。

## 2026-12-13 沉没后的陈设

旧市场去除对称布局，调整室内家具、街边设施与采集物的倾覆姿态。保留 27 栋探索动线。见[参数与实机检查](../../development/2026-12-13_drift.md)。

## 2026-12-13 单鱼捕捉和三声贝

| 编号 | 实现 | 验证 |
| --- | --- | --- |
| SEA-DIVE-R126 | 家园 46 条环境路径按单鱼展示，十只交互生物各用自己的发现记录。取代家园 R96、R110、R114 的密集鱼群要求。 | visual-home-single-fish 828 次抽查、sunroom-ambience 640 项和 sunroom-underwater 131 项通过。 |
| SEA-DIVE-R127 | 以网内实际鱼数结算，单鱼不倍增。 | visual-reef-trip 59 项通过，包含两种鱼交错入网、单鱼入网、容量拒收和取消。 |
| SEA-DIVE-R128 | 鲸鳐预警、躲避、铃网环配合和三声贝宝箱。 | 实机验证受击、打断、错序恢复、开盖和重复领奖拒绝。 |
| SEA-DIVE-R129 | 新装备与七段动作接入原角色。 | 装备独立检查 41 项通过。完整记录见 [本次制作和验收](../../development/2026-12-13_reef_trip.md)。 |

## 2026-12-13 原地拾取与潜次补给

| 编号 | 变更 | 验收 |
| --- | --- | --- |
| SEA-DIVE-R130 | 命中和实际拾取分开，每条鱼独立结算。 | visual-reef-trip 109 项通过，验证远处不可拾取、命中停留、苏醒、逐条入包和声贝近取。 |
| SEA-DIVE-R131 | 四裂缝、六补给箱、两种强化和氧气瓶。 | dive-supplies 19 项通过，实际返航后再次入水，临时道具全部清空。 |
| SEA-DIVE-R132 | 真实地板检测、接触姿态和交互动作。 | visual-diver-touch 32 项通过，整段复核见 [验收记录](../../development/2026-12-13_dive_salvage.md)。 |

## 2026-12-13 潜水界面与点选

| 编号 | 变更 | 验收 |
| --- | --- | --- |
| SEA-DIVE-R133 | 潜水界面采用单色剪影与高明度彩色底板、气泡氧气条和独立暂停卡。 | 检查低氧、实际头灯状态、暂停、返航和三种窗口尺寸。 |
| SEA-DIVE-R134 | 场景标记支持点选靠近、再次点击执行，工具共用键鼠命令。 | 实机验证点击目标、实际导航、到达未入包、确认拾取、开箱和补氧。 |
| SEA-DIVE-R135 | 八格电包改用按需展开、物件预览和丢弃确认。 | visual-tide-interface 99 项通过，含取消丢弃及库存扣除。[录像和验证记录](../../development/2026-12-13_tide_interface.md) |

## 2026-12-13 游向与家园单次命中

| 编号 | 变更 | 验收 |
| --- | --- | --- |
| SEA-DIVE-R136 | 以实际位移决定游向，逐帧重建躯干姿态，装备只叠加局部动作。主动倒蹼保留，点选路线或自动上浮接手时退出倒游。 | `visual-diver-touch` 56 项、`visual-capture-outfit` 41 项通过。七段连续 497 帧，垂直下潜转平游最大单帧转角由 179.58° 降至 4.41°。 |
| SEA-DIVE-R137 | 空手点鱼或对准按 J 即出环。三工具一次有效命中，逐只闪圈、响提示音、六种生物各自反应。点空水仍导航；点远处手形只靠近，近身确认才入包。 | `visual-reef-trip` 106 项、`visual-tide-interface` 107 项通过，覆盖双鱼同网、水母伞部点选与侧标、苏醒、合堆、容量和同日重建。 |
| SEA-DIVE-R138 | 家园声呐只列九只生物和三声贝遗迹。移除家园鲸鳐遭遇和连用工具条件，保留组件，其他海域未投放。 | 原遭遇位置持具不触发战斗或额外扣氧；声贝可独立解谜并近取珍珠。`visual-home-single-fish` 46 路 828 个样本、`dive-supplies` 19 项通过。 |

以上入口退出码均为 0。原故障、复测、截图与未测范围见[游向和捕鱼实机记录](../../development/2026-12-13_simple_reef_and_swim.md)。

## 2026-12-14 家园景观鱼群恢复

| 编号 | 变更 | 验收 |
| --- | --- | --- |
| SEA-DIVE-R139 | 纠正 R126、R138 的景观单尾限制。`FishPaths` 按日光版恢复 46 路、17 种、442 群、4,188 尾，不进入可捕目标集合。4 条旧求解路线绕行，另 7 条只平移群心；金色观赏鱼在浅层减少鳞面反光，不补自发光。 | `sunroom-ambience` 733 项，`visual-home-single-fish` 828 组分档样本，`visual-sunroom-fish-schools` 154 项（46/46 逐路成像、六时刻 24,537 个位置零接触），`visual-sunroom-fish-color` 43 项。正式区域逻辑 131、碰撞 1,254、真实渲染 175 项。`visual-tideward` 八镜头 960 帧。最终各入口均退出 0。 |

初次实拍 41 尾接触及暖色复测失败均已留档；最终无预期故障或脚本错误。未做性能、连续跨群穷举、其他海域及捕捉专项。详见[复现、修正、截图与 40 秒实录](../../development/2026-12-14_home_scenic_schools.md)。

## 2026-12-14 潜水图标与海面一致

| 编号 | 变更 | 验收 |
| --- | --- | --- |
| SEA-DIVE-R140 | 潜水常驻图标按海面背包缩放，浅色剪影、细内圈和轻投影，选中工具为暖金底。按键说明移到悬停，简化氧气条、场景标记、电包和暂停卡。保留原点击范围、数量、动作和两档预警。 | `godot/tests/test_tide_interface.gd` 的 `visual-tide-interface` 实拍 186 项，1280×720 下海上与水下背包内圈均 45 px，三工具 45–46 px。圆外留白点击、三种窗口、补氧和八格电包均通过。`seabed-materials` 106、`home-seabed-keepsakes` 563、`dive-maps` 926、`dive-transition` 508、`visual-dive-maps` 938 项。以上均退出 0，无预期或非预期脚本错误。旧海面快捷工具测试的两处船只接口错误单列于[实拍对照与验收记录](../../development/2026-12-14_dive_surface_icons.md)。 |

## 2026-12-14 主泊位首潜与飞鱼渔枪

| 编号 | 变更 | 验收 |
| --- | --- | --- |
| SEA-DIVE-R141 | 家园第一格默认选中飞鱼渔枪 `SEA-ITEM-REEF-SPEARGUN-001`，替换泡泡环入口。低持、预备、抬手和收势单独采样；单颗泡泡跟随出手，命中反应和近取时不跳到下一条鱼。空手点鱼或按 J 可直接捕捉，按 X 仍能取消。网和铃沿用原动作。 | `visual-capture-outfit` 50、`visual-diver-touch` 56、`visual-tide-interface` 187、`visual-reef-trip` 121 项，实拍均退出 0。原生挂点、游向、近取、网捕两条、解谜和三档窗口通过。 |
| SEA-DIVE-R142 | 主泊位下方新增三条独立普通鱼。家园九条普通鱼、三只奇异生物和一处声贝遗迹；三种普通鱼各三条日配额。观赏鱼走原 46 路，不参与结算。 | `visual-first-dive` 完整实录 82 项退出 0：首屏全可点，键鼠各捕一条，逐条近取，电包、上浮、同日船位再入和动作侧拍通过。三条鱼各巡游五圈，共 2,888 个离散净空样本。全种收齐和超额快照拒绝由 `visual-reef-trip` 覆盖。 |

[实录、模型与验收明细](../../development/2026-12-14_first_dive.md)。景观鱼旧计数断言已按 R139 修正。单独的 `visual-underwater-experience` 环境光学检查改前、改后均 534 项中 10 项失败，退出 1，187 张 PNG 逐字节一致；不计入通过项。未测试触屏、手柄及性能。

## 2026-12-16 入水水面背面与逐层透光

| 编号 | 变更 | 验收 |
| --- | --- | --- |
| SEA-DIVE-R143 | 共享水面背面复用真实海上波场和 `large_wave_normals.gb`，新增移动细法线、Snell 透射窗口及 facet/fold 浅层动态；按实际相机水深、视线距离、太阳方向和日照衰减，不改水上波场、船只吃水或潜水状态机。 | `water-entry-depth-curve` 的 `visual-underwater-experience` 629 项退出 0；家园 1.35/3/10/20m 透光 lift 为 0.14983/0.12784/0.04132/0，time0→time2 动态差分为 0.12781/0.08489/0.02815/0；旧海域同项退出 0。 |
| SEA-DIVE-R144 | 家园一次性入水 wake 绑定碰撞解析后的 `_entry_start.xz`，只在 readiness 验证后随 `dive_entry_progress()` 播放，phase=1 后停止；wake 不拥有位置、速度、状态机、Air 或额外时钟，旧海域传零值。 | `water-entry-depth-curve` 的 `visual-dive-transition` 414 项退出 0：入水首帧/中段/末帧 surface contrast 为 0.0531/0.0900/0.0809，中段 `entry_wake.z≈0.505`，结束 `entry_wake.z=1.0`，结束后不续播。 |
| SEA-DIVE-R145 | 唯一 `WaterFogPass` 使用真实水位、真实不透明深度和折射太阳方向；Forward+ 水下光束 12 步，浅层稳定抖动和近端权重；焦散集中改 `ALBEDO`，小粒子保留数量与世界空间运动并补亚像素抗锯齿。 | `water-entry-optics-integration` 中 `underwater-surface-debug`、`sunroom-underwater`、`visual-sunroom-underwater`、`sunroom-collision` 分别 PASS，退出码均 0。`water-params` 仍失败，为既有调参面板与 shader 清单差异（原版16项、吸收式5项），不归本轮水下视觉实现。 |

[入水水面与水下光学开发记录](../../development/2026-12-16_underwater_entry_surface_optics.md)。最终专项不签低端设备、连续运行性能、完整路线人工体验、触屏/手柄、真实游戏视频和用户最终美术确认；Godot 的 agent_radius、Control anchor、ObjectDB 泄漏警告单列，不伪称零警告。

## 2026-12-16 海底拾取点分区与实录

| 编号 | 变更 | 验收 |
|---|---|---|
| SEA-DIVE-R146 | 同图各层合算，滑动 16×16 米方区含边界至多两处，最短水平间距 6 米。`DiveSession` 将材料、补给、声贝宝箱或本图旧箱的位置交给收藏品运行时。重排 12 件旧物、3 堆泥土、4 个补给箱，不删固定点或修改奖励。 | `dive-pickup-spacing` 303 项，家园固定点峰值 7 → 2，保留 37 处，合入每日槽仍为 2；旧九图各为 2，共 23 个箱。10 处补给净空、视线及往返余氧通过。实窗 `dive-supplies` 19 项，地图与碰撞 `dive-maps` / `visual-dive-maps` / `sunroom-collision` 926 / 938 / 1254 项，均 exit 0。 |

同日补充 R143–R145：实窗 `visual-dive-transition` 414 项、`visual-underwater-experience` 629 项、`visual-dive-entry-video` 28 项，均 exit 0。主泊位入水、仰看波纹、屋面开箱取瓶、绕出屋沿下潜至 119.95 米及两次拾取见[实录与验证明细](../../development/2026-12-16_dive_pickup_spacing.md#video)。

## 2026-12-16 · 拾取对象与返航保留清单

| 对应设计条款 | 本版实施状态 | 证据 |
|---|---|---|
| SEA-DIVE-R147 | `DiveKeepsakes` 复用原射线、距离、镜头和通路判定；`DiveSession.catch_returned` 只传实际剩余条目。复现旧壶提示被邻近瓶子抢走，修后实体 ID、背包、缺氧丢失与手记一致。没有移动场景点位。 | `keepsakes` 768/0、`home-seabed-keepsakes` 541/0、`dive-pickup-spacing` 303/0、`seabed-materials` 106/0。本轮退出 0；[验证记录](../../development/2026-12-16_keepsake_story.md#checks)（`8851844a` + 工作区）。 |


## 2026-12-16 · 潮汐通信与第一畦菜

| 对应设计条款 | 本版实施 | 验证入口 |
|---|---|---|
| SEA-DIVE-R148 | 手动与自动寻路遵守限深，超限恢复不向下或隔墙回拉。HUD 展示装备、深度和余量估计。 | `dive-progression`, `dive-control`, `tide-post` |
| SEA-DIVE-R149 | DiveDanger 由游泳控制器推进，检查障碍并支持侧移避开。梭鱼实拍，鲨鱼为逻辑验证。 | `dive-progression`, `visual-tide-post-video` |
| SEA-DIVE-R150 | 限定家园 soil_roof 与 nutrient_mud ×1；不占新摆位或覆盖普通土壤，固定点间距保持。 | `dive-progression`, `dive-pickup-spacing`, `dive-supplies`, `seabed-materials` |

[实录、退出码、失败复测及未测范围](../../development/2026-12-16_tide_post.md#checks)。仅承接上述增量。

```ledger-update
{
  "feature_id": "SEA-DIVE",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "dive-progression",
    "dive-control",
    "tide-post",
    "visual-tide-post-video",
    "dive-pickup-spacing",
    "dive-supplies",
    "seabed-materials"
  ],
  "code_paths": [
    "godot/src/diving/dive_runtime_controller.gd",
    "godot/src/diving/dive_danger.gd",
    "godot/src/diving/fauna/danger_fish.gd"
  ]
}
```


## 2026-12-16 · 长海带减速与沙面受光校正

| 对应设计条款 | 本版实施 | 验收 |
|---|---|---|
| SEA-DIVE-R151 | `SeaweedPatch._apply_motion()` 仅对 `Kind.RIBBON` 乘 `RIBBON_SWAY_SPEED_SCALE=0.43`，长海带 `sway_speed` 0.62 → 0.2666；摆幅、压低、扭转参数保持，巨藻与苔藓仍为 0.62。 | `sunroom-ambience` 735/0，新增分形态速度断言；`visual-sunroom-seaweed-layout` 69/0，逐丛 41 与 2326 株仍全部种上，`visual-tideward` 44 帧/exit0。`visual-sunroom-seaweed-kinds` 11 项中墙面苔藓临时样本只种上 3/低于 12，exit1 单列不签通过。 |
| SEA-DIVE-R152 | `seabed_sand.gdshader` 的深水增益从 `(1.4,1.2,1.15)` 改为 `(0.60,0.72,0.82)`，色带亮端收敛为 `(0.94,1.0,1.04)`，暖色宽域自发光削弱并收紧；新增 `uw_emission_without_lamp()`，沙面只接受真实 SpotLight3D，不再叠加 `uw_emission` 的附加头灯自发光或在灯下抬反照率。`uw_emission` 对其它实体逐项保持原公式。 | 实窗 `visual-sand-match` exit0，12 m 俯视沙面/同层铺装亮度比 1.30→0.99、红绿差 0.211→0.002，1.5 m 近景 1.25、色差 0.049；`visual-home-seabed-keepsakes` 579/0、`visual-seabed-materials` 107/0、`sunroom-ambience` 735/0。实机录像 383 帧见[长海带与沙面校验记录](../../development/2026-12-16_seabed_kelp_sand.md)。 |

```ledger-update
{
  "feature_id": "SEA-DIVE",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "visual-sand-match",
    "visual-seabed-polish-video"
  ],
  "code_paths": [
    "godot/tools/record_seabed_polish.gd",
    "godot/tools/_probe_sand_match.gd",
    "godot/shaders/uw_common.gdshaderinc"
  ]
}
```

## 家园浅海的漂藻

[实现与验证](../../development/2026-12-19_harbor_life.md)

| 条款 ID | 实现与证据 |
|---|---|
| SEA-DIVE-R153 | SeabedMaterials、DiveSession、TideCatch。seabed-materials、dive-pickup-spacing 和 visual-seabed-materials 涵盖水下拾取、返航与家书交付。 |

## 2026-12-20 · 贴面爬行与小满的来信

本次以 R154–R155 取代 R153 的三处漂藻方案。验证目录为 `sea-work/verification/20261220-000507-crawl-test-da16ac`。下列两个专项退出码均为 0，无意外错误。实窗和家书交付另见[小满与海虫](../../development/2026-12-20_xiaoman.md)。

| 条款 ID | 实现 | 验证 |
|---|---|---|
| SEA-DIVE-R154 | `sunroom_region/material_layout.tscn` 保留 `worm_inlet`、`worm_current`、`worm_west` 三个采集键，新增 `worm_quay`、`worm_wall`、`worm_sand`。`sea_worm.gd` 以局部 +Y 为支撑面法线，共用蒙皮网格，各自驱动分节、细足与触须。 | `seabed-materials` 185 项通过。六处逐一检查接近路线、沿圈 12 个位置的支撑和移动取点，沙床另查沙层高度与覆盖。`dive-pickup-spacing` 297 项通过，家园共 43 处固定点，最小水平间距 6 米，16×16 米内最多 2 处。 |
| SEA-DIVE-R155 | `SeabedMaterials` 用 `pickup_position()` 判距、验遮挡和跟随提示。采集经 `DiveSession.collect_material` 核对地图、采集键、物品和件数。小满收件沿用牧场寄件命令。 | 同批 `seabed-materials` 验初级装备三处路径、约 3 米处按 G 抓取、满包拒绝、重复领取拦截、电包合堆、返航、读档和次日恢复。专项分段设置潜水员位置，未测试手动连续游完全程。 |

<a id="far-seas"></a>
## 2026-12-20 · 四方远海与深潜调查（规划）

[远海设计稿](far_seas.md) · [核对与验收计划](../../development/2026-12-20_far_seas.md)。仅登记设计，实施状态保持 partial。

| 对应设计条款 | 实施状态 | 后续验收 |
|---|---|---|
| SEA-DIVE-R156 | 规划中，未实现 | 待验跨零格、四边取整、原七片映射、空格与同格避障。 |
| SEA-DIVE-R157 | 规划中，未实现 | 待验三级原装备可完成试缆、跨方向共用、各图限深和双程余气。 |
| SEA-DIVE-R158 | 规划中，未实现 | 待验每层与不同开门状态回程、手动接管、低气、缺氧和跨层密度。 |
| SEA-DIVE-R159 | 规划中，未实现 | 待验塔下辨向、五层互视、双顺序、绕门与分潜回访。 |
| SEA-DIVE-R160 | 规划中，未实现 | 待验侧倾镜头、低门、舱段捷径和两种顺序。 |
| SEA-DIVE-R161 | 规划中，未实现 | 待验旁观、主动进入、掩体、退出、重试和一次性结果。 |
| SEA-DIVE-R162 | 规划中，未实现 | 待验零份、单份、两种集齐顺序、限深与缆段、绕行点灯和撤离。 |
| SEA-DIVE-R163 | 规划中，未实现 | 待验分潜、满包、重入、缺氧、旧档及重复完成。 |

## 2026-12-20 · 外海奇幻生态与景观巨兽

[设计条款](spec.md#far-seas-fauna) · [出场设计](far_seas.md#ecology)

| 对应设计条款 | 实施状态 | 后续验收 |
|---|---|---|
| SEA-DIVE-R164 | 规划中，未实现 | 对照近海、过渡区与远海日夜实景，检查色彩、轮廓、奇观密度和建筑尺度。 |
| SEA-DIVE-R165 | 规划中，未实现 | 逐只追游、照灯、出手、请求上浮，核对普通耗氧、通路、声呐、库存和镜头。 |
| SEA-DIVE-R166 | 规划中，未实现 | 实窗回看舷窗、穹顶、外城与岩窗。静音和灰度下核对遮光与熄灯，回归西城敲钟和东沟预警。 |

## 2026-12-20 · 先给菜搭个家

[跨系统设计](../../systems/garden_to_home.md) · [实施与验收](../../development/2026-12-20_garden_home.md)

| 条款 | 当前实现与核对入口 |
|---|---|
| SEA-DIVE-R167 | DiveSession.catch_returned 交给 JourneyProgress。dive-progression 实测开箱到上浮，journey 覆盖空清单与双来源。 |

## 2026-12-20 · 总海域分区设计

| 条款 | 规划与核对 |
|---|---|
| SEA-DIVE-R168 | 设计图已出，运行未接入。核对覆盖面积与 24 组入水候选格，未占用原格表。[核对记录](../../development/2026-12-20_ocean_regions.md) |
| SEA-DIVE-R169 | 已对照图鉴和七片潜图，完成交互索引的逐项选择检查。鱼种分布为拟定选材，未修改玩法数据。[分区表](ocean_regions.md) |

<a id="expedition-kit"></a>
## 2026-12-20 · 远航与随身装备（规划）

[整备与成长设计](../dive/expedition_loadout.md) · [设计核对](../../development/2026-12-20_expedition_kit.md)

| 条款 | 实施状态与后续核对 |
|---|---|
| SEA-DIVE-R170 | 规划，尚未接入。后续按[整备反例](../dive/expedition_loadout.md#ownership)核验本条，设计页不作为实机证据。 |
| SEA-DIVE-R171 | 规划，尚未接入。后续按[整备反例](../dive/expedition_loadout.md#ownership)核验本条，设计页不作为实机证据。 |
| SEA-DIVE-R172 | 规划，尚未接入。后续按[整备反例](../dive/expedition_loadout.md#ownership)核验本条，设计页不作为实机证据。 |
| SEA-DIVE-R173 | 规划，尚未接入。后续按[整备反例](../dive/expedition_loadout.md#ownership)核验本条，设计页不作为实机证据。 |

## 2026-12-20 · 24 区场景与坐标

[设计](spec.md#offshore-whiteboxes) · [白盒图纸](whitebox_routes.md) · [运行记录](../../development/2026-12-20_offshore_whiteboxes.md)

| 条款 | 实施状态与证据 |
|---|---|
| SEA-DIVE-R174 | 已接入。现行目录为家园及远海 24 图。历史来源仅用于旧档校验和显式预览。见 offshore-grid、dive-maps 与 home-seabed-keepsakes。 |
| SEA-DIVE-R175 | 已接入。offshore-grid 核对 24 个参考位、偏位、接缝、旧图拒绝、家园原坐标。dive-transition 验证北向偏位进图与返回，visual-offshore 覆盖南向下潜与回原船。 |
| SEA-DIVE-R176 | 已搭白盒。visual-offshore 检查浅水入口、特殊地标与游动，visual-dive-atlas 导出 25 图。深层使用检查镜头，装备、奖励与生物仍按 R170–173 规划。 |

<a id="sea-grid-framework"></a>
## 2026-12-21 · 经纬大格真实构架与阳光房大格区（规划）

[构架规范与格表](../../development/2026-12-21_sea_grid_framework.md) · [设计条款](spec.md#sea-grid-framework)

| 对应设计条款 | 实施状态 | 后续验收 |
|---|---|---|
| SEA-DIVE-R177 | 已接入。`dive_grid.gd` 的 `zone_for_cell` 按 50 m 格归属选图，与 `sea_grid.json` 的 6,258 格、29 区逐格比对一致；`offshore-grid` 核对带状样本、斜向三段、外缘与北向跨零。 | 逐格核对接缝、负格、外缘格与各区连通性。 |
| SEA-DIVE-R178 | 已接入。`dive_grid.gd` 家园登记改为 A1–F6（`Rect2i(0,0,6,6)`）；`offshore-grid` 验 36 格每格入水与原世界 X/Z，`dive-maps`、`home-seabed-keepsakes`、`dive-progression` 通过。 | 场景保持不动；复验 A1–F6 真实入水安全点与返回原船。 |
| SEA-DIVE-R179 | 已接入。海面 50 m 格归属直接决定外海潜图，场景文件与本地大格占用在 `sea_grid.json` 同步；28 张外海白盒逐一加载和几何核对。 | 扩图时逐大格核对入口窗、地标与回程。 |
| SEA-DIVE-R180 | 已接入。`ocean.html`、`ocean-square.html`、`grid/grid-map.html` 与 `dive_grid.gd` 口径一致；`check_architecture.py`、`check_placed_positions.py` 通过。 | 复验旧图拒绝、存档与界面无回归。 |

<a id="outer-rings-2000"></a>
## 2026-12-21 · 外圈海域放大至 2,000 米

[设计条款](spec.md#outer-rings-2000)

| 对应设计条款 | 实施与证据 |
|---|---|
| SEA-DIVE-R181（历史，由 R183–R184 取代） | 已接入。`dive_grid.gd` 半径表改为 300/800/1150/1350/2000 与 300/1150/2000；`vessel_catalog.gd` 三级船 range_m=2000；`boat.gd` 巨沟风暴门槛 890→1340、提示阈值 2000；`ocean.html`/`ocean-square.html`/`grid-map.html` 重生成。 |
| SEA-DIVE-R182（历史，由 R183–R184 取代） | 已接入。`scripts/build_offshore_whiteboxes.py` 水平放大 4/3，经 `create_generation_candidate.py` 工程外生成后逐文件审阅接入 24 张 `offshore/*.tscn`；`offshore_region.gd` LIMIT 180→240。验证：`offshore-grid`、`dive-maps`、`sea-weather`、`fleet-nav`、`dive-transition`、`dive-control`、`dive-progression`、`voyage` 均退出 0。 |

<a id="outer-rings-2200"></a>
## 2026-12-21 · 外圈 2,200 米与斜向中段过渡

[设计条款](spec.md#outer-rings-2200)

| 对应设计条款 | 实施与证据 |
|---|---|
| SEA-DIVE-R183 | 已接入。`dive_grid.gd` 半径表 300/800/1150/1550/2200 与 300/1150/1550/2200；`dive_map_catalog.gd` 登记 28 个外海来源；`weather.json` 与海面环境组新增四个中段。海图 `ocean.html`、`ocean-square.html`、`grid/grid-map.html` 与 50 m 大格格表重生成（6,258 格、29 区）。 |
| SEA-DIVE-R184 | 已接入。24 张旧白盒重生成并水平放大 22/15，新增 `ne2.tscn`、`se2.tscn`、`sw2.tscn`、`nw2.tscn`，原 NE2/SE2/SW2/NW2 对应改为 NE3/SE3/SW3/NW3。`offshore-grid`、`dive-maps`、`sea-weather`、`fleet-nav`、`wild` 全部退出 0。 |

<a id="blueprint-inspiration-dive-ledger"></a>
## 2026-12-21 · 海底建筑见闻与取证点（规划）

[设计条款](spec.md#blueprint-inspiration-dive) · [海图关联](ocean_regions.md#blueprint-inspiration)

| 条款 ID | 实施状态与后续核对 |
|---|---|
| SEA-DIVE-R185 | 规划，未实现。当前没有残页点、摄影观察点或新场景节点；后续按海图地标核对稳定 ID、落位、可达与不新增潜水路由。 |
| SEA-DIVE-R186 | 规划，未实现。后续验照片目标可见性、摘要/图片异步、残页 8 格电包/容量/缺氧规则、正常回岸事件与不在水下解锁。 |
| SEA-DIVE-R187 | 规划，未实现。后续验新点不改变碰撞/通路/鱼群巨兽、接入 R146 分区、不占 R69 资源日配额、重复照片不重复解锁及旧档迁移。 |

<a id="sunroom-seabed-600m-ledger"></a>
## 2026-12-22 · 阳光房海底直径 600 米扩展与邻近色配色实施

[设计条款](spec.md#sunroom-seabed-600m) · [实施与验收记录](../../development/2026-12-22_sunroom_seabed_600m.md)

```ledger-update
{
  "feature_id": "SEA-DIVE",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "offshore-grid",
    "sunroom-underwater",
    "visual-sunroom-underwater",
    "sunroom-ambience",
    "visual-sunroom-seaweed-layout",
    "sunroom-collision",
    "visual-tideward",
    "dive-maps",
    "underwater-experience",
    "visual-underwater-experience",
    "visual-diver-touch",
    "seabed-materials",
    "home-seabed-keepsakes",
    "dive-pickup-spacing",
    "visual-sunroom-600m"
  ],
  "code_paths": [
    "godot/src/diving/dive_grid.gd",
    "godot/src/diving/sunroom_region.gd",
    "godot/src/diving/sunroom_region_collision.gd",
    "godot/src/diving/outer_reef_landscape.gd",
    "godot/scenes/underwater/sunroom_region.tscn",
    "godot/scenes/underwater/sunroom_region/outer_city_layout.tscn",
    "godot/shaders/tideward.gdshader"
  ]
}
```

| 条款 ID | 实施状态与实机证据 |
|---|---|
| SEA-DIVE-R188 | 已接入。dive_grid.gd 放开 r <= 300m 全圆域 1:1 路由至 home_seabed；sunroom_region 扩至 600×600m 并实现内圈 120m 至外圈 150m 径向可游水深下界。offshore-grid、dive-maps、home-seabed-keepsakes、dive-pickup-spacing 全部 exit=0。 |
| SEA-DIVE-R189 | 已接入。保留内城 423 处手摆与 27 栋室内不变，OuterCity 新增 273 处规划建筑、5 条跨谷/断落高架桥、5 处开阔广场空地及外圈倾斜坍塌带。sunroom-underwater、sunroom-collision、visual-tideward 全部 exit=0。 |
| SEA-DIVE-R190 | 已接入。atlas.py、weather.py 与 tideward.gdshader 完成邻近色低反差重调并重导全部 75 款 GLB；外圈新增 2,916 处珊瑚/水母/草甸、20 丛巨藻海草（共 61 丛）与 12 条鱼群路线（共 58 路 5,298 尾）。sunroom-ambience、visual-sunroom-seaweed-layout、visual-sunroom-600m 全部 exit=0，正交顶视图、规划顶视图与 33 秒实机验收视频位于 sea-work/sunroom-600-20261222/。 |


<a id="blueprint-cultures-dive-ledger"></a>
## 2026-12-22 · 六地域海底遗迹取证与水下特殊任务（规划）

[设计条款](spec.md#blueprint-cultures-dive)

| 条款 ID | 实施状态与后续核对 |
|---|---|
| SEA-DIVE-R191 | 规划，尚未落位。后续按六处地域遗迹逐点建场景/模型，核对不挪动现有白盒地标与规则。 |
| SEA-DIVE-R192 | 规划，尚未实现。后续核对四个拍摄点、照片摘要/首次日期/可选相对引用、正常回岸与错拍过滤。 |
| SEA-DIVE-R193 | 规划，尚未实现。后续核对 S4 塔下图书馆任务分段、既有门墙与环廊路线不受破坏、无第二套氧气/路由。 |
| SEA-DIVE-R194 | 规划，尚未实现。后续核对东/西唐代遗迹分段、不改变 W4 Boss 主动触发与离场规则。 |
| SEA-DIVE-R195 | 规划，尚未实现。后续核对通路、电包/缺氧、资源配额与重复拍摄幂等。 |
| SEA-DIVE-R196 | 设计替代已登记：旧 12-21 六图取证点为历史；当前无新场景节点、模型、任务 UI 或资产。 |

<a id="coastal-city"></a>

## 2026-12-27 · 四向近海的沉没街区

[功能条款](spec.md#coastal-city) · [逐区检查与影像](../../development/2026-12-27_submerged_city.md)

```ledger-update
{
  "feature_id": "SEA-DIVE",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "submerged-city",
    "visual-submerged-city",
    "offshore-grid",
    "dive-maps"
  ],
  "code_paths": [
    "godot/src/diving/submerged_city_life.gd",
    "godot/tools/review_city_levels.gd",
    "godot/scenes/underwater/offshore/w1.tscn",
    "godot/scenes/underwater/offshore/s1.tscn",
    "godot/scenes/underwater/offshore/e1.tscn",
    "godot/scenes/underwater/offshore/n1.tscn"
  ]
}
```

| 条款 | 实施与核验 |
|---|---|
| SEA-DIVE-R197 | W1 石页、球场、倾斜公寓与美术馆就位，主路线八段双向胶囊扫掠通过。 |
| SEA-DIVE-R198 | S1 站台、轻轨和图书馆就位，还书口有气泡，主路线七段双向胶囊扫掠通过。 |
| SEA-DIVE-R199 | E1 高架、车道、科研楼和停车楼就位，主路线七段双向胶囊扫掠通过。未接入声音谜题。 |
| SEA-DIVE-R200 | N1 岸桥、仓库、浮箱、客运码头和轮渡就位，主路线八段双向胶囊扫掠通过。 |

<a id="coastal-lod"></a>

## 2026-12-27 · 近海四区水下精修与分级模型

[实施与核验](../../development/2026-12-27_submerged_city_lod.md)

```ledger-update
{
  "feature_id": "SEA-DIVE",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "submerged-city",
    "visual-submerged-city",
    "offshore-grid",
    "dive-maps"
  ],
  "code_paths": [
    "godot/src/diving/submerged_city_lod.gd",
    "godot/shaders/submerged_city_water.gdshader"
  ]
}
```

| 条款 | 实施与核验 |
|---|---|
| SEA-DIVE-R201 | 28 条路线共 185 群，复用 13 种鱼，四区鱼群采样通过。 |
| SEA-DIVE-R202 | 4224 处实例逐档切换，四处主楼距离往返与四区潜游路线通过。 |

<a id="underwater-optics"></a>

## 2026-12-28 · 独立潜水关卡水深与光影

[制作标准](../../standards/underwater-lighting.md) · [四区实测](../../development/2026-12-28_underwater_optics.md)

```ledger-update
{
  "feature_id": "SEA-DIVE",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "submerged-city",
    "visual-submerged-city",
    "sunroom-underwater",
    "underwater-experience",
    "visual-underwater-experience",
    "offshore-grid",
    "dive-maps"
  ],
  "code_paths": [
    "godot/src/diving/underwater_optics.gd",
    "godot/src/diving/sunroom_region.gd",
    "godot/src/diving/offshore_region.gd",
    "godot/src/diving/submerged_city_region.gd",
    "godot/tools/review_city_levels.gd"
  ]
}
```

| 条款 | 实施与核验 |
|---|---|
| SEA-DIVE-R203 | 阳光房与 W1、S1、E1、N1 复用同一观察水深、太阳折射、天空、焦散和单次水雾计算。默认白天 5、25、50 米主光能量分别为 1.3700、1.2129 和 0.7926。 |
| SEA-DIVE-R204 | 同版本重取家园基准并逐区对照。固定 25 米三档日照、零日照头灯近区与锥外、50 米仰视、下潜和 LOD 往返均留有记录。切图与逐项覆盖范围见实测记录。 |

<a id="coastal-reef-reuse"></a>

## 2026-12-28 · 近海四区复用阳光房海底生态

[植被标准](../../standards/植被视效制作规范.md#coastal-reef-reuse) · [四区实测](../../development/2026-12-28_coastal_reef_reuse.md)

```ledger-update
{
  "feature_id": "SEA-DIVE",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "submerged-city",
    "visual-submerged-city",
    "sunroom-ambience",
    "sunroom-underwater",
    "offshore-grid",
    "dive-maps"
  ],
  "code_paths": [
    "godot/src/diving/submerged_city_gardens.gd",
    "godot/src/diving/submerged_city_region.gd",
    "godot/src/diving/outer_reef_landscape.gd",
    "godot/src/diving/seaweed_patch.gd",
    "godot/tools/review_city_levels.gd"
  ]
}
```

| 条款 | 实施与核验 |
|---|---|
| SEA-DIVE-R205 | 四区各有独立落点，按海床、街缘、屋顶、码头与墙面取样。共 112 株巨藻，离主游线最近的根部水平距离约 10.4 米。主游线往返、鱼群及切图检查通过。 |

<a id="subsea-workflow"></a>
## 2026-12-29 · 独立潜水关卡逐区交付

[制作流程](../../standards/海底场景制作流程.md) · [工具与往返复核](../../development/2026-12-29_underwater_workflow.md)

| 条款 | 实施与核验 |
|---|---|
| SEA-DIVE-R206 | 新增 29 区工作单生成和四区隔离往返检查。W1、S1、E1、N1 短程往返 4/4，通过。四区未检测到采集组件，S1 要求采集时按预期失败。实物入包、返船结算和完整游线未验。本次仅补流程和工具。 |

<a id="coastal-waterlife"></a>

## 2026-12-29 · 近海水下气泡、浮游生物与悬沙

[水体流程](../../standards/海底场景制作流程.md#water-effects) · [四区实测](../../development/2026-12-29_coastal_waterlife.md)

```ledger-update
{
  "feature_id": "SEA-DIVE",
  "from_status": "partial",
  "status": "partial",
  "verification": ["submerged-city", "visual-submerged-city", "offshore-grid", "dive-maps"],
  "code_paths": [
    "godot/src/diving/submerged_city_waterlife.gd",
    "godot/shaders/coastal_plankton.gdshader",
    "godot/tools/check_city_waterlife.gd"
  ]
}
```

| 条款 | 实施与核验 |
|---|---|
| SEA-DIVE-R207 | 四区各自绑定水位、光照与区域色。检查 17 处新泡源、S1 原有引路曲线 160 个位置及距离裁减、水面隐藏。海图预览时推迟特效节点创建至进场。近海、家园、海图和切图六项复测通过。主场景四区短游返船 4/4。切图与返船退出警告见实测。 |

<a id="reef-spacing"></a>

## 2026-12-29 · 海草与珊瑚分片留白

[植被规范](../../standards/植被视效制作规范.md#reef-spacing) · [四区实测](../../development/2026-12-29_garden_spacing.md)

```ledger-update
{
  "feature_id": "SEA-DIVE",
  "from_status": "partial",
  "status": "partial",
  "verification": ["submerged-city", "visual-submerged-city"],
  "code_paths": ["godot/tools/check_city_gardens.gd"]
}
```

| 条款 | 实施与核验 |
|---|---|
| SEA-DIVE-R208 | 四区疏开 Reef 和 OuterReef，分别指定阳光房草甸和珊瑚落点。四区全摆幅估算净距均超过 1 米。逻辑、实窗、主场景短游返船通过，退出警告见实测。 |

<a id="road-collapse"></a>

## 2026-12-30 · 近海断路与斜搭废墟

[制作与验收](../../standards/海底场景制作流程.md#road-collapse) · [实测记录](../../development/2026-12-30_road_falls.md)

```ledger-update
{
  "feature_id": "SEA-DIVE",
  "from_status": "partial",
  "status": "partial",
  "verification": ["submerged-city", "visual-submerged-city"],
  "code_paths": ["godot/src/diving/submerged_city_floor.gd"]
}
```

| 条款 | 实施与核验 |
|---|---|
| SEA-DIVE-R209 | W1、S1、E1、N1 分别 14、17、17、14 处。60 处切开沙面，另两处切入码头。186 处接触点及各坑胶囊升降验证通过。主游线往返与短游返船通过。 |

<a id="road-shallows"></a>

## 2026-12-30 · 道路浅沉降与支承

[制作与验收](../../standards/海底场景制作流程.md#road-collapse) · [四区实测](../../development/2026-12-30_road_shallows.md)

| 条款 | 实施与核验 |
|---|---|
| SEA-DIVE-R210 | 四区 62 处均为环境沉降。两轮正式检查各测浅底、斜板、路肩 186 点。逐处通过双向胶囊扫掠，四区主游线与短游返船通过。 |

<a id="road-debris"></a>

## 2026-12-30 · 海底残块分组与留白

[制作与验收](../../standards/海底场景制作流程.md#debris) · [四区复核](../../development/2026-12-30_road_debris.md)

| 条款 | 实施与核验 |
|---|---|
| SEA-DIVE-R211 | 工作单新增 04b 项。四区 v004 道路 62 处三档源布局检查通过，路心最窄连续留白占 23.90%。实景摆件、生态叠放与回望视线另验。 |

## 2026-12-30 · 近海四区建筑精修

[SEA-DIVE-R206 执行记录](../../development/2026-12-30_city_polish.md) 涵盖 17 款三档建筑、实机同机位对比和四区短程返船。保留共用水深光学、区域路网和鱼路。采集结算及低配设备未验。

## 2026-12-30 · 近海建筑 v006 正式生态复用

[四区验收记录](../../development/2026-12-30_coastal_native.md) 更新 17 款建筑的近中景，清除随楼导出的简化叶片和叠盘，撤销随机墙贴。八处台面复用阳光房海草和草甸。保留三档分级、原碰撞和关卡布局。

## 2026-12-30 · 近海四区海草配色

[同机位对照与实录](../../development/2026-12-30_coastal_teal.md) 记录蓝绿色海草、低草和巨藻的着色调整，保留阳光房原色。四区专项通过，阳光房独立测试有一项墙面苔藓株数不足。

## 2026-12-31 · 近海四区景观鱼与原位生态

[SEA-DIVE-R201、R205 四区实测](../../development/2026-12-31_reef_life.md) 沿原有 28 条路线增至 193 群。外围三类旧植被换为阳光房正式批次，保留原坐标与辨向地标。五类通用楼沿原门洞装配正式门框。
