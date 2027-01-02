# SEA-DIVE · 潜水探索与宝箱

[主文档中控](../../../GDD_V1.0.md#sea-dive) · [本功能账本](ledger.md)

设计修订：r1（2026-10-23 工程拆分，未更改玩法数值）。所属系统：探索。
范围来源：主文档保留的全局设计、拆分前文档与当前代码核对；下面明确区分目标与实现边界。

## 功能目的与边界

正式或规划入口：潜水入口按来源海域切换独立海底地图，探索发现宝箱。2026-11-08 起潜水在默认 PlayScope 重新开放，阳光房附近下水进入「家园海底」。旧四个 region 作为复用内容组件，不再表示所有海域共用一张常驻地图。

本功能以这一玩家行为或工程交付闭环为管理粒度，内部操作作为设计条款逐项承接；不按脚本数量拆功能。跨功能前置和关系由主文档本行统一维护。

## 设计条款与验收标准

| 条款 ID | 目标规则 / 应验证的行为 |
|---|---|
| SEA-DIVE-R01 | 氧气随深度、运动与头灯消耗，归零强制上浮并恢复冷却，不扣已有资源。 |
| SEA-DIVE-R02 | 宝箱先发现再交互，未发现不显示可点击目标；搜索完成才给奖励。 |
| SEA-DIVE-R03 | 存档记录宝箱发现/开启状态，恢复采用全量复位；读档回到海面而非恢复中途潜水。 |
| SEA-DIVE-R04 | 潜入、游泳、上浮使用公共状态机生命周期；搜索、移动、镜头、姿态各自独立动作，不直接访问经济全局。 |
| SEA-DIVE-R05 | 海底鱼群复用场景装饰/动物组件，由潜水表现层注入时间与深度材质；不接管鱼类资源、宝箱或存档。 |

## 所有者、接口与数据

状态/交付所有者：**UnderwaterWorld / DiveAir / 阶段状态机**。正式代码和资源入口：

- [godot/src/diving](../../../godot/src/diving)
- [godot/scenes/underwater](../../../godot/scenes/underwater)

读取上述所有者的公开查询，修改通过其命令或交互入口；事件由拥有该状态的对象发出。具体公开方法、信号和持久化字段见本账本的接口清单。原有稳定 ContentID、场景 ID 和存档键保持不变，重命名须另做迁移。

共享资源的所有权以被依赖功能为准。本功能引用它们，不复制背包数值、资产记录或其他功能规则。规划中的接口尚无实现时必须先补契约再编码。

## 当前实现与待完成边界

潜水已拆为 surface/enter/swim/exit 状态及7个独立动作；UnderwaterWorld 保留几何与内容装配，奖励回调注入。真实深度、透明渲染和设备性能仍需专项 GPU 验收。

2026-10-27 接口：dive / surface / swim_to / cancel_navigation / to_dict / from_dict；phase_machine；exited、air_changed；give_resource 注入。

详细所有权、状态转换与扩展方法见 [模块接口约定](../../architecture/module_contracts.md)；实测范围见 [框架交付记录](../../development/2026-10-27_modular_framework.md)。原目标中尚未实现的内容保持登记，不因架构拆分自动升级完成度。

## 验收入口

通过主文档定位本功能后执行账本列出的检查。正常、拒绝、取消/重复、存档恢复均按适用范围记录；真实渲染、听验和设备项单列。本次使用统一 runner 的隔离存档项目，不能直接拿玩家存档做测试。

## 来源与交付记录

- [拆分前完整主文档](../../archive/pre_split_20261023/GDD_V1.0.md)
- [拆分前功能计划](../../archive/pre_split_20261023/功能重做计划.md)
- [本次工程拆分记录](../../development/2026-10-23_feature_split.md)
- [godot/UNDERWATER_RENDERING.md](../../../godot/UNDERWATER_RENDERING.md)

2026-10-27 接口收口：公开头灯与诊断入口：toggle_lamp / uses_underwater_environment。

## 2026-11-07 按来源海域切换独立地图

本节是现行规则，覆盖前文统一海底几何/所有者的历史描述，不改R01–R05的稳定ID与原玩法数值。状态仍为 `partial`；Main装配稳定 `DiveSession`，它唯一持有全局进度与共享 `DiveAir`；`UnderwaterWorld`只拥有当前地图的阶段/动作、内容与表现。

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R06 | 生产入口经注入source_query解析稳定来源ID：岸上使用GameState.current_zone；船上在实际已安装、Scope启用且catalog有映射的区块中，按各自TSCN实际泊位global_position的XZ距离取最近者，近似等距按来源ID稳定仲裁。划分覆盖整个海平面，无有限半径限制，不取zones.json参考origin、不取显示名称作为map key；没有有效来源则拒绝，不回退家园。 |
| SEA-DIVE-R07 | 每来源海域唯一map_id与独立TSCN，目录9来源含规划zone3/4，目录存在不自动把海面区块装回Main。各图复用旧basin/neighborhood/reef/trench资产，以不同组合、出生点、宝箱及鱼群子集区分，不宣称9套新美术。配置及几何/碰撞归属一致：街区solids 0..32、海沟33..42，移除region同时撤对应碰撞；无海沟图封闭原北口；setup返回bool，失败不得继续运行半初始化地图。 |
| SEA-DIVE-R08 | 先校验目录、场景必需节点、map_id/基数与数据可用性，再把同一Main移出树缓存；不free、不重建、不读档。稳定DiveSession临时留在树根，SceneTree.current_scene切为唯一海底runtime；地图拥有本地WorldEnvironment、DiveCamera、潜水角色及HUD，海面时钟/天气/经营/自动存档暂停。runtime.setup使用本地环境并继续验证出生点完整入水段、宝箱站位及内容结构，失败回滚同Main，重复/重入拒绝。 |
| SEA-DIVE-R09 | 正常或缺氧上浮返回同一Main实例及原船/角色姿态、角色模式、相机、环境，卸载海底runtime，恢复原外部信号/可见性、GroundSpace及必要表现端口；不能用重读存档或重跑Main._ready恢复。DiveAir在稳定会话跨图共享，卸载/改选地图不能清空恢复冷却，海面继续推进换气/冷却；氧气归零仍不扣已有资源。 |
| SEA-DIVE-R10 | 进度保持根v4原 `dive:{found:int[],opened:int[]}`；zone1原0..4保留，其它固定百位基数100..800加各图局部子集，全局ID唯一且不重编号。稳定会话保留未知ID与未加载图进度，返回合并当前图结果；from_dict是全量覆盖，必须清除现场旧进度再应用，不叠加读档。无需map_id必填扩展，不换key、不重复发已开启奖励。active/switching经SnapshotRegistry.busy_query拒绝直接SaveGame.write及中间快照，不只屏蔽UI。 |
| SEA-DIVE-R12 | 宝箱通过注入give_rewards整份原子入包，背包不足不发部分奖励、不记已开启，地图本地消息说明原因；已开箱重复请求不再奖励。独立HUD消费当前图氧气/水深，30%橙/15%红告警，Esc暂停期间不耗氧，菜单能上浮。正常返回和异常地图销毁均释放runtime/挂起会话资源；正常返回保存原手摆Terrain3D实例、变换与top_level，不能让地形缓存退出中的潜水相机。 |
| SEA-DIVE-R11 | 默认PlayScope仍屏蔽潜水/灯入口，内部enter_map与显式开发回归不代表默认开放。旧underwater_world.tscn保留为旧资源，不在Main运行常驻；旧build_underwater.py只允许工程外候选生成，不覆盖正式maps或Main。海面World/SunkenCity及其海床继续纯观赏，本次不移动、不改造为潜水地图。 |

### 公开端口与内容维护

- `DiveSession.configure(host)`；装配注入 `source_query(position)` 与原子 `give_rewards(reward)->bool`（生产接Inventory.add_all；give_resource仅旧工具兼容）。命令 `dive / enter_map / surface / abort_to_surface / swim_to / cancel_navigation / toggle_lamp`；事件 `depth_changed / zone_changed / air_changed / message / exited`；快照 `to_dict / from_dict`。`runtime / active / switching / source_id / map_id`供只读诊断，兼容转发不作为新增私有写入口。
- `DiveMapCatalog.source_ids / get_map / validate`只管静态目录与副本查询，不持实例、会话或进度。2026-11-08 追加 `home_map()` 与 `is_home_water(point, anchor)`：家园海底是世界对齐目标，不进 `source_ids()`，`validate()` 一并校验其唯一 map_id 与场景路径。`UnderwaterWorld.setup(surface_nodes, world_env) -> bool`在地图ready后接收本地环境；生产传空海面节点表，不从已出树Main借环境。
- [九图目录与配置表](../../development/2026-11-07_dive_map_switch.md#3-九图目录与配置快照)逐项摘录catalog和正式TSCN；修改内容时保持稳定全局宝箱ID，不按当前排列重新编号。

### 本轮验收状态

最终统一runner实测：`dive-maps`312/0、`visual-dive-maps`322/0，九图真实渲染；`modules`31/0、`framework-integration`52/0、`click`39/0、`minimum-loop`147/0以及存档种子/保护均exit0、无非预期错误。九张近景已目检，属于机制验收与旧内容组合，不是九套新美术或全空间/性能签署。旧综合selftest511/24与全局资产/内容/哈希漂移单列未通过；低端GPU、全部人工探索、手柄触屏未执行。[完整结果与边界](../../development/2026-11-07_dive_map_switch.md#10-最终实测与签署)。

## 2026-11-07 阳光房下独立水下区域（独立预览）

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R13 | 独立 `sunroom_region.tscn`复用当前SunkenCity、SunkenSeabed与SolarCabinBase，本轮不写Main、原9图或catalog。city逻辑域240×240、terrain1024×1024、water1280×1280（与原Main同尺寸），各域长宽一致；海面Y=1.12、旧城根Y=43.487442和基座原矩阵保持。海床实测-62..-18.562597、最大深63.12米；城市实测包络P(-120,-38.65286,-120)、S(240,37.00966,240)，最高-1.64320、海面余量2.7632米，不混用逻辑域和几何包络。追加鱼/珊瑚/设施灯仅观赏，不新增玩法、碰撞、宝箱奖励或存档。最终205426-signed专项67/0、真实渲染89/0均exit0/PASS；只签独立场景，F6及右键＋WASD/QE/Shift为预览控制，不代表玩家潜水接入。production_route_integrated=false，原9来源及默认屏蔽保持，不称第10可潜水图或默认已开放；集成minimum-loop147/1仍FAIL，全局静态与来源/性能/用户美术等未验项另列。 |

[最终交付、过程与未验边界](../../development/2026-11-07_sunroom_underwater_region.md)。

## 2026-11-07 阳光房水下美术 r2 与独立区域阻挡（已独立验收，产品未接入）

本轮追加覆盖 R13 中“不新增碰撞”的阶段限制，仅对独立 `sunroom_region.tscn` 生效；R13 原记录及旧结果保留，不外推到海面主场景或原9图。初填时三个专项均pending，当前已有下述独立场景实测，不再以初填状态代表当前结果。

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R14 | 新区域按实际 Mesh/MultiMesh 实例建立 exact `ConcavePolygonShape3D`、backface_collision 代理，非均匀缩放/剪切烘入形状，以mesh＋deformation缓存并immutable复用；保持真实洞口/桥下/凹形空间，不用整包AABB替代。最终实测758 proxy、85 uniqueMeshes、3115351 instanceTriangles；physicsrun缓存99、visual缓存158，同一精确Basis key受启动浮点拆分影响，缓存数不强求相同，各角色数量/assemblies/triangles一致，50源GLB不动；原9图手工solid不改。Terrain3D仅本实例collision_mode=3，不改高度源/data/material/assets。Viewer胶囊半径0.35米/高1.6米，move_and_collide每段≤0.75米、每段最多8slide，总预算2048steps/4096tests，余量0.001米，Shift 8→18米/秒；水面下中心上限=1.12−0.8−0.02=0.30米。raw set仅测试fixture；try_set拒绝重叠/越界，F6出生延迟至物理提交后校验。当前sunroom-collision264/0覆盖100米请求thinwall两轴接触误差<3厘米、全部8roles至少1抽样、海床/桥下路口/斜滑/安全定位，不冒称每个三角面均测。setup1834.253ms/load256.285ms为单次建树记录，非FPS通过；低端/连续运行与性能签署仍pending。scope只限本独立scene，可供未来角色复用，未接production player、路由或存档；toplevel、位置、范围、深度不变，不新增宝箱/奖励，仍F6、production_route_integrated=false。本任务不改Main；Main 可能被并行修改，不要求 Main 字节不变。 |

美术归SEA-AMBIENT-R24，资产归SEA-ASSET-R60。[最终证据与静态门禁回填位](../../development/2026-11-07_sunroom_underwater_art_r2.md)。最终报告：`D:/projects/sea-work/verification/20261107-232826-sunroom-art-r2-signed-5f3e30/report.json`：sunroom-underwater78/0、sunroom-collision264/0、visual118/0，新区域460/0；dive-maps302/0、modules31/0，回归333/0；五入口总793/0，全部PASS/exit0无unexpected。225915为中间历史，运行final已签署。旧100米cast保守停靠约0.09米导致接触精度断言未达标，不是穿透或阻挡失败；≤0.75米substep修正精度，最终误差<0.03米。local env/sky/material均resource_local_to_scene保护多实例。登记工具执行中，实际成功及sync/check真实输出由父线程补；低端/连续performance/rights/user acceptance/02b/production仍pending。

## 2026-11-08 潜水重新开放与“家园海底”（现行）

本节覆盖 R11 中“默认屏蔽潜水入口”的阶段限制，R11 原记录保留为历史。**潜水在默认范围重新开放**：`dive / lamp / rise / descend` 随家园海域可用；`build / hook / camera / orders / salvage` 仍不在最小循环范围。功能状态仍 `partial`（设备、低端性能、美术深化未签）。

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R15 | 第 10 个潜水目标“家园海底”按**世界坐标**归属而非海区 ID：`DiveMapCatalog.home_map()/is_home_water(point,anchor)` 提供唯一 `dive_home_seabed` 映射，锚点取 `zone1 → 太阳能木屋` 的实际 `global_position`，不写死坐标；水平半径 `entry_radius=60` 米，`domain=Rect2(-120,-120,240,240)`。`source_ids()` 仍为 9 条，原 9 图 map_id/场景/宝箱基数不变，家园不占来源 ID，也不作为第 10 条海区。 |
| SEA-DIVE-R16 | 入水点 = 海面点的同 XZ 正下方，仅在结构占位时就近避让：候选环 16..30 米（`entry_search_radius=30`）内、12 角度、路面 +6/8/10/12 米四层，须满足 ① 半径 12 米球形净空（排除贴墙）、② 头顶 16 米内无楼板（排除基座内腔）、③ 某方向存在 18~38 米楼体（排除空广场），取目标 26 米最接近者作初始朝向。**碰撞延迟提交**是硬前置：先 `enter` 阶段占点，等垂直向下确实打到海床（<119/120 米）才算物理就绪，再选点；否则射线全为“无遮挡”，会选中基座内部。找不到满足条件的点逐级放宽，最终保底“有净空即可下水”，不把玩家卡在海面。 |
| SEA-DIVE-R17 | 家园海底复用 `sunroom_region.tscn` 全部内容（旧城 50 组件 388 实例、4 区海床、原基座、8 群 138 鱼、32 珊瑚、24 设施灯、192 气泡、200 悬尘、10 条软射光），水位 Y=1.12、旧城根 43.487442、240×240 城域、1024×1024 海床、最深 63.12 米均不变。在 F6 预览之外追加潜水契约：`begin_dive(surface_point)->bool`、`enter/swim/exit` 三阶段（exit 0.55 秒可见上浮）、`swim_to/cancel_navigation/toggle_lamp/surface/abort_to_surface`、`depth_changed/zone_changed/air_changed/message/exited`；阻挡沿用 R14 的 758 精确代理与 ≤0.75 米分段扫掠；氧气共享 `DiveAir`，入水固定水面下 6 米以越过 5 米换气带；本地 HUD 显示「家园海底 · 氧气 · 水深」，无宝箱时不显示发现计数。 |
| SEA-DIVE-R18 | 家园海底无宝箱，`to_dict()` 仍返回 v4 的 `{found:[],opened:[]}`，不新增存档键、不扩字段、不改根版本；返回海面走同一 `DiveSession._commit_return`，恢复原 Main 实例、船人姿态、相机与环境。长潜水后返回时只重连仍存活且尚未连接的脚本信号，Terrain3D 原生信号随重新进树自动恢复不重复连接。 |
| SEA-DIVE-R19 | 默认范围断言随开放更新：`PlayScope.command_enabled` 允许 `dive/lamp/rise/descend`，HUD 潜水按钮不再置灰，角落菜单在最小循环也保留潜水入口；`minimum-loop` 只断言入口可用与其余入口仍锁定，实际下潜/返回由 `dive-maps` 覆盖。`minimum-loop` 不再断言“潜水命令锁死”。 |

最终实测（`D:/projects/sea-work/verification/20261108-055128-dive-home-seabed-signed2-00d74f/report.json`，九入口全部 exit0/PASS、无 unexpected，合计 1270 项 0 失败）：dive-maps 323/0、visual-dive-maps 335/0、framework-integration 52/0、minimum-loop 148/0、modules 31/0、click 39/0、sunroom-underwater 78/0、sunroom-collision 264/0、save-seed PASS。真实渲染的入水画面已目检：旧城楼房、街道、翻倒车辆与远处街区可见，镜头不贴墙、不落在空广场、不陷入基座内腔。[完整机制与踩坑记录](../../development/2026-11-08_home_seabed_and_dive_reopen.md)。低端设备、连续性能、全路线人工探索、用户美术终审仍未签；家园海底无宝箱/无独立奖励，不宣称新增收集内容。

## 2026-11-08 家园海底第三人称、独立布局与 35 米深度

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R20 | 进入家园海底不再是第一人称：独立 `DiverVisual` 复用 `res://src/player/character.gd` 的程序化角色、`build()`、`set_diving(true)` 与 `res://src/player/animation/swimming_action.gd`；角色只负责表现，`ViewerBody` 仍是唯一移动/碰撞权威。角色跟随真实 ViewerBody 速度和朝向，潜水装备/潜水镜可见；第三人称相机距角色 5.5m、高度 1.0m、射线避障，F6 非潜水预览不接管相机。 |
| SEA-DIVE-R21 | 家园海底作为独立可编辑布局：`sunken_city_layout.tscn`、`sunken_seabed_layout.tscn`、`solar_cabin_submerged_base_layout.tscn` 均由 shared 包装复制为本地 TSCN；`sunroom_region.tscn` 只引用这三份本地布局，Main 仍引用 shared 场景，用户可在本地布局里移动/增删旧城实例和基座而不改海面 Main。旧城 GLB 组件引用保持 shared，Terrain3D 数据暂仍为 `res://terrain/sunken_seabed`，metadata 明确 `shared_terrain_data_pending=true`，没有伪造新高度图。 |
| SEA-DIVE-R22 | 家园海底的可游深度契约目标为 35m：水面 Y=1.12，Viewer 最低中心 `viewer_min_y=-33.88`，胶囊离海床 0.8m，局部参考 `lowest_seabed_y=-34.68`，运行时移动夹限以本地契约为准；低于边界的旧城几何保留为视觉，直到独立海床高度图正式制作。`sunken_seabed_layout.tscn` 的共享 Terrain3D 数据边界仍是 pending，不把 export 改值冒充真实新海床。 |
| SEA-DIVE-R23 | 家园海底局部表现优化：深度/角色深度驱动水色与吸收；单一 `Camera/WaterFogPass` 做连续分层雾，避免 Environment fog 与屏幕雾双重抹黑；本地 palette 加深度吸收与轻焦散；beam 采用 16 步深度挡墙积分、上下软边、远景 fade；原确定性 192 气泡/200 悬尘/10 射光保留，未修改共享水材质、WorldEnvironment、原9图。网络技术参考 Godot 官方 Volumetric Fog/FogVolume、GPUParticles3D、Sky shader 与水体深度/Fresnel/caustics 资料；本轮选择低风险本地通道，未无条件开启高成本体积雾。 |

最终专项回归：`D:/projects/sea-work/verification/20261108-123311-home-seabed-thirdperson-final-d703fe/report.json` 九入口全 PASS/exit0、无 unexpected，合计 1241 项 0 失败：dive-maps 326/0、visual-dive-maps 338/0、framework-integration 52/0、minimum-loop 112/0、modules 31/0、click 39/0、sunroom-underwater 79/0、sunroom-collision 264/0、save-seed PASS。第三人称实拍已目检：角色、潜水装备、楼房、翻倒巴士、街道与射光均可见；真实布局姿态检查通过，35m 深度契约与本地 TSCN 布局检查通过。注意：`sunken_seabed_layout.tscn` 仍共享高度数据，35m 是当前可游边界契约，不是全新 Terrain3D 高度图验收。
## 2026-11-08 水面抬高 50 米与雾/环境对齐旧九图（现行）

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R24 | 家园海底按用户要求再下探 50 米，实现方式为**抬高水面、不动几何**：`water_level` 1.12→51.12，`Water` Mesh Y 同步 51.12，旧城根 43.487442、388 实例、4 区海床、基座原矩阵、138 鱼、32 珊瑚、24 灯全部保持原值，Main／原 9 图／catalog 未改。旧城街面 Y≈-18 由约 19 米水深变为 69 米，头顶到水面为连续水柱。深度契约：`target_depth_m` 35→85，`viewer_min_y` 仍 −33.88（既等于 51.12−85，也等于 `lowest_seabed_y` −34.68+0.8，双重校验成立），运行时中心最高点 51.12−0.82=50.30；海床实测最低 −62、最大深 113.12 米，低于 −33.88 的旧城几何仍只作视觉。metadata 记 `depth_basis=sea_surface_raised_50m_geometry_unchanged`、`city_deepened_by_m=50`、`water_level=51.12`，asset_version v002→v003。 |
| SEA-DIVE-R25 | 入水占位改按旧城街面而非水面：新增 `entry_street_y=-18`、`entry_rise=10`，`begin_dive` 占位取 (x, −8, z)，`_entry_spot` 的路面搜索同引用该常量。水面抬高后若仍用「水面下 6 米」（=45.12）占位，碰撞提交前的若干帧镜头会停在 51 米空白水柱里、再瞬移 50 米落到街上，观感等于切错场景。选区判据（16~30 米环、12 角度、路面 +6/8/10/12、半径 12 米球形净空、头顶 16 米无楼板、某方向 18~38 米楼体、取 26 米最接近者）全部保留，不因变深放宽。 |
| SEA-DIVE-R26 | 家园海底雾与环境改为与 zone1 逐行同源，替换此前自算模型（公式、参数与取舍见 SEA-AMBIENT-R26）。`region_fog_amount` 由 `pow(smoothstep(6,110,d),1.3)` 改为 `1−exp(−(d×density)^1.8)`，30 米处浓度 0.08→0.48；背景／水面／终端雾统一 `uw_gradient_display(SCREEN_UV, 深度)`，删除方向渐变、水平分层、XZ 448..500 米边缘吸收三处叠加；环境光改回 SKY 半球双色并按 `1.9/π×(1−deep×0.6)` 衰减；glow／SSAO 关闭、两条方向光归零、FOV 68→55。不改共享水材质、`world_env.tres`、原 9 图。 |
| SEA-DIVE-R27 | 家园海底布局用同一批旧城组件搭「回字型深沟」：**沿矩形四边直线摆放**，外框半宽 112 m（每边 7 个／间距 37.33 m，共 24 个）、内框半宽 72 m（每边 5 个／间距 36.00 m，共 16 个），合计 40 栋，沟宽 40 m；引用 `sunken_city_tall` 的 v008 封闭组件，尺度 2.0 倍。每条边上的楼 X 或 Z 必须完全相同，朝向只允许 0/90/180/270 且朝框内，不加随机抖动。楼基取最近地面组件顶面，行内相邻楼体平面重叠不得超过 1 m。**新增实例不得删除或改动任何已有实例**——位置归用户，重叠处由用户手工取舍。 |
| SEA-DIVE-R28 | 沟壁节点（`tall_*`）不参与生态接地：`_build_surface_index` 必须跳过它们，珊瑚与设施灯只能贴在旧城街面与坡地上，不得被抬到塔身或塔顶。 |
| SEA-DIVE-R29 | 家园海底水面 = 上街面 + **120.0 m**，当前 `water_level = 101.587442`（上街面 −18.412558）。**「底部」一律指上街面**，不取最低海床台面。`target_depth_m` = 120.0，`viewer_min_y = water_level − 120.0 = lowest_seabed_y + 0.8`，两项必须同时成立。改水面时 Water 节点、atmosphere 的 `WATER_LEVEL` 与深度契约必须同步。 |
| SEA-DIVE-R30 | 入水点停在**水面下 1.0 m**（`entry_depth_below_surface`），不再落在街面层。因为 `DiveAir` 的换气带是 5 m、会让入水点永远满氧，家园海底必须把可覆盖的 `surface_depth` 设成 0.5 m；其它地图保持默认 5.0。浅水层被占满时才允许回退到原街面搜索。 |
| SEA-DIVE-R31 | 雾密度曲线只按前 85 m 水深取密度（`min(region_view_depth, 85.0)`），深水不得比浅水更稀，否则远景海床会从雾里浮出。 |

本地专项 `tests/test_sunroom_underwater_region.gd` 已按新契约改写（水面 51.12、最深 113.12 米、target 85 米、viewer_min −33.88），结果为 80 项 0 失败；真实渲染器加载本场景无着色器编译错误。**九入口批量回归未在本轮重跑**，低端设备、持续性能、全路线人工探索与用户美术终审仍未签署，本轮不据此宣称全工程绿。深度仍以 `lowest_seabed_y=-34.68` 这一共享海床引用为参照，独立 Terrain3D 高度图继续 pending。

## 2026-11-08 统一潜水 3C（最终口径覆盖，验收 PENDING）

本节覆盖前文“家园与旧九图分别拥有阶段/输入/氧气/相机”及旧 5.5m/FOV55 等 3C 口径；历史条款和结果保留，不重新签署。R27/R28 已用于高楼布局/生态排除，本次从 R29 连续新增，不借用或重编号旧 ID。功能仍为 `partial`。开发与验收回填见 [统一潜水 3C 记录](../../development/2026-11-08_unified_dive_3c.md)。

| 条款 ID | 目标规则 / 应验证的行为 |
|---|---|
| SEA-DIVE-R29 | 海面/陆地共用一套独立 `ActorController`；潜水共用另一套独立 **Shared DiveRuntimeController**，实际脚本 `godot/src/diving/dive_runtime_controller.gd`。家园 + 旧九图均使用同一 `surface → enter → swim → exit → surface` 生命周期，不是海面/家园/旧图三套状态机，也不是每图复制一份潜水逻辑。两域只经 DiveSession 挂起/恢复交接，不同时推进。 |
| SEA-DIVE-R30 | Map 适配只提供内容、入口、位置、碰撞执行、route、camera_clip、env、explore：`dive_begin/entry_tick/exit_begin/exit_tick/end`、`dive_position/set_position/move/water_level`、`dive_route/cancel_content/content_tick/camera_clip/zone_label`。控制器唯一解释潜水输入、推进阶段/运动意图、潜水耗氧、相机姿态和角色表现；Map 不再独立 tick 潜水输入/氧气/相机。`phase/phase_machine` 仅兼容旧测试并转发当前控制器；无控制器夹具的兼容对象不得变成生产第二状态机。旧 enter/surface/finish_exit/swim/camera/diver_pose actions 及旧阶段驱动不得继续运行；`search_action` 仅可作为 explore 内容搜索执行，不得接管 3C。 |
| SEA-DIVE-R31 | `DiveSession` 保持事务切图：preflight/setup 失败回滚；挂起并恢复**同一 Main 身份**及原船人姿态/模式/相机/环境，不 free/rebuild/read-save 代替恢复。active/switching 的直接写盘门禁继续有效。根 v4 `dive:{found:int[],opened:int[]}` 不变，固定宝箱 ID、未知 ID 与未加载图进度保留，from_dict 全量替换；奖励通过 give_rewards 原子提交，满包不部分发奖/不标开启。共享 DiveAir 由稳定 Session 持有；潜水控制器推进潜水耗氧，Session 仅在海面推进换气/cooldown，切图或卸载不得重置冷却、不建立第二份 air。 |
| SEA-DIVE-R32 | InputMap 使用 `dive_left/right/forward/back/up/down/sprint`：A/D/W/S + 对应方向键；Q 或 Ctrl 下潜，E 或 Space 上升，Shift 加速。巡航 4.2m/s、加速 7m/s；ACCEL_TAU=0.22s、BRAKE_TAU=0.16s、反向 tau=0.13s，为指数平滑时间常数而非精确到速/停止时长。WASD 无需右键；右键只环视，不是游动使能键。手动输入取消自动路线。 |
| SEA-DIVE-R33 | 自动游动仅在左键 release 时判定：按下至释放位移 ≤8px 且期间未超过 8px 才作短点击；拖拽不误触。目标经 Map.dive_route 拒绝不可达路径，不退化为穿墙直线；受阻停止并反馈。滚轮调整第三人称距离 4..13m，默认 7.5m。 |
| SEA-DIVE-R34 | 潜水广角 FOV72°、加速渐变至78°；pitch 限 [-1.1,1.15] 弧度，yaw 平滑 tau=0.07s。镜头直接继承主体位移，速度前视 0.10s，避免阻尼追赶角色；无镜头滚转。防墙调用半径 0.32m 的 camera_clip：收回立即、离墙缓出，插值后再做最终 clip，不能用平滑跨越阻挡。Map 提供空间裁剪，不拥有第二套镜头状态。 |
| SEA-DIVE-R35 | 复用 Character 模型/骨骼，但潜水创建**独立实例**，不挪用或改写海面角色实例。动画消费碰撞后的实际速度，不以按键/期望速度假游；float / cruise / sprint 连续混合，垂直速度驱动上升/下降 pitch，转向驱动 turnbank。hat/mask 由潜水装备生命周期切换：入水保存帽子可见性、隐藏 hat/显示 mask，退出还原；海面 idle/walk/rowing 等动画不改，模型表现不写位移/奖励。 |
| SEA-DIVE-R36 | 家园与旧九图统一 `godot/src/diving/dive_map_hud.gd`：海底墨绿半透明板 + 奶油按钮；氧气 bar/百分比、深度、地图/游动状态、键位 hint、头灯及消息统一展示，30%/15% 告警不回退；无宝箱不展示虚假发现总数。Esc 打开暂停菜单，暂停不耗氧，可继续或上浮；UI 只读状态并经 Session 发命令，不直接改 air/phase/位置。 |
| SEA-DIVE-R37 | 本批只改 3C 文档，不改家园水面 51.12m、可游深度 85m、viewer_min_y=-33.88，也不动用户手摆 layout、Base2（SolarCabinBase2）与现有 40 栋高楼。位置/数量以当前 TSCN 为准，历史“388 实例”仅为当时快照，不作当前固定断言；不得为通过测试回退手摆布局。真正独立的 Terrain3D 海床高度数据仍 pending，不把包装或移动边界当独立海床验收。 |
| SEA-DIVE-R38 | 当前统一 3C 验收独立登记，不能借旧 PASS：behaviour 暂报 [403 或 396]/0，准确入口名/批次/计数由主线程最终回填；初批 dive-maps326/0、click39/0、framework-integration52/0 虽断言零失败，但 resource leak 导致批次 FAIL、修复中，不宣称通过。curved collision 3448/42 为必须保留的 FAIL 历史，未获本轮精确复测不得签通过。最终报告、exit/unexpected/leak、截图审阅和全局检查分别 PENDING。 |

主线程唯一最终运行签署位置：[开发记录第 5 节](../../development/2026-11-08_unified_dive_3c.md#unified-dive-3c-acceptance)。本分支只作源码核对和文档追加，不执行 Godot，不升级历史结果；真实 3C 手感、全十图、设备/连续性能及用户终审仍须按实测签署。

## 2026-11-08 统一潜水 3C 最终验收结果

本批已按 SEA-DIVE-R29–R38 完成隔离回归与真实渲染验收。最终报告：`D:/projects/sea-work/verification/20261108-202515-dive-unified-final-edbd96/report.json`。

| 入口 | 结果 |
|---|---:|
| dive-control | 396/0 |
| dive-maps | 326/0 |
| visual-dive-maps | 338/0，真实渲染 |
| sunroom-underwater | 83/0 |
| sunroom-collision | 3313/0 |
| click | 39/0 |
| framework-integration | 52/0 |
| minimum-loop | 112/0 |
| modules | 31/0 |
| keyboard-control | 30/0 |
| control-feel | 31/0 |
| character-motor | 42/0 |

上述入口均 exit0、无 unexpected。操控专项实际验证了十张海底地图共用同一控制器、WASD 无需右键、点击游/拖拽区分、4.2/7m/s、加速/刹停/反向、FOV72/78、4..13m镜头距离、相机防墙、实际氧气一次消耗、float/cruise/sprint 动画、角色正Z朝运动方向、hat/mask 生命周期和 HUD。真实输出位于该 run_dir 的 `project/outputs`，包含 home/zone1 等运行画面与 `dive-control-report.json`。

边界仍保持：低端 GPU、连续运行性能、全路线人工探索、用户美术终审和独立 Terrain3D 海床高度图未签；旧 `curved collision 3448/42` 失败报告保留为历史证据，不被本批 3313/0 覆盖或抹除。

## 2026-11-08 统一潜水3C最后修正与签署

以`D:/projects/sea-work/verification/20261108-205037-dive-unified-signed-2f2292/report.json`为当前有效证据，覆盖前述中间批次和PENDING状态但不删除历史。13个计数入口合计5196/0，另save-seed前置PASS；报告14项全部exit0/PASS、无unexpected。dive-control为396/0，visual-dive-control为403/0（真实渲染增加7项），dive-maps326/0、visual-dive-maps338/0、sunroom-underwater83/0、sunroom-collision3313/0及海面/基础回归均通过。

家园入水保底点不再放进基座内腔或仅以“净空”跳到空水柱；按真实街面与净空在落水XZ附近搜索，允许水平避让，不承诺XZ零偏移。实际生产入水图显示旧城街区而非封闭窗墙内腔。水面51.12、可游85m、viewer_min-33.88与用户手摆布局保持，操控统一不改城市或Main的布局。

实测巡航约4.20m/s、冲刺约6.99m/s，当前固定步工况冲刺松键刹停约1.06m；广角72°至78°、镜头4..13m、动画按碰撞后实际速度、HUD/暂停/返回行为已验。海面ActorController独立，家园与旧九图只使用同一潜水控制器。低端设备、持续性能、全路线人工体验、用户美术终审与独立海床仍未签，功能总体仍partial。完整逐项签署见[开发记录第8节](../../development/2026-11-08_unified_dive_3c.md#8-最后修正后签署当前有效结果覆盖第5节待填和第7节中间批次)。

## 2026-11-08 水下光学与双向无文字圆幕（本轮规则，验收 PENDING）

先只读核对功能归属复用，再实施仰视海面、深度暗光/阳光、双向黑圈遮加载及呼气/环境泡增鱼。历史已有 R29–R31 的重复语义，本轮保留、不重编号，核对最大 R38 后从 R39 续写。家园采用最新 120m 口径，旧 51.12/85m/街景入水与旧 5196/0 仅为历史，不证明本轮通过；功能保持 `partial`。

| 条款 ID | 目标规则 / 应验证的行为 |
|---|---|
| SEA-DIVE-R39 | 稳定 DiveSession 拥有双向切图装配事务；Main 注入既有 SleepCurtain，复用 SEA-SLEEP-R05 / SEA-UI-R24 的像素圆幕和 cover_blank/uncover_blank，不造第二套幕或睡眠流程。关 0.85s、开 1.05s，全程无文字、不跳日。生产 request_dive(point,source)->bool 仅表示请求接受，结果经 transition_started/transition_phase/transition_completed/transition_failed 反馈；重入拒绝，低级同步 dive/enter_map 保留给原测试/工具，不冒充生产过场。 |
| SEA-DIVE-R40 | 合拢后等待真实 RenderingServer.frame_post_draw 已绘制全黑，才允许 load_threaded_request/get、instantiate、建树与碰撞装配；入口 verified（地图提供时）及共享控制器 swim 就绪，再提交角色/环境/相机准备帧才展开。上浮/缺氧返回亦先全黑再卸载 runtime、恢复 Main。headless process_frame 只算逻辑屏障，不签真实全黑；加载/校验/准备失败须在遮黑事务内回滚，不露半初始化场景。 |
| SEA-DIVE-R41 | switching 从接受至完全展开全程有效：锁玩法输入、点击游/镜头操作、耗氧与海面换气/cooldown推进、保存及日期/经营；黑幕内只放行必要 entry 物理准备。直接 SaveGame.write 与 SnapshotRegistry.capture 同受 busy 门禁。返回/失败恢复同一 Main 及原 curtain 的身份、parent/index、focus_query、处理模式、船人姿态/模式、相机/环境和 Economy ticking；不 free/rebuild/read-save、不重跑 Main._ready，不残留 runtime/借幕。 |
| SEA-DIVE-R42 | 家园保持 water_level=101.587442、target_depth_m=120.0、viewer_min_y=-18.412558、lowest_seabed_y=-19.212558、clearance=0.8，满足 water−120=viewer_min=lowest+0.8。入水优先水面下 1.0m、surface_depth=0.5m；仅浅层无净空才沿原安全搜索兜底，不回退常规街景入水。Water/氛围/材质消费同一水位；九图保留各自水位/换气带。用户 Main/ExistingModels/Base2 及原手摆布局不动，不用旧参考位/历史实例数修测试。 |
| SEA-DIVE-R43 | 本轮只记源码已接入与验收 PENDING；已存在入口 dive-transition、visual-dive-transition、underwater-experience、visual-underwater-experience 分列实测。transition 初始 Parse black、Main 子类引用 Autoload Zones 编译阻断、visual timeout，以及水下体验真实视觉 195/8、195/4 均保留 FAIL 历史；后续修复正在跑，不预签 PASS。最终报告/计数/exit/unexpected/leak、全黑与展开截图及人工审阅由主线程回填开发记录第 5 节，不借旧签署。 |

共享光学归 SEA-OCEAN-R26–R29；环境泡、呼气和鱼归 SEA-AMBIENT-R28–R31，不新增 Air 或玩法所有者。[本轮开发记录与最终待填](../../development/2026-11-08_underwater_optics_and_transition.md#underwater-optics-transition-acceptance)。

主线程最终结果已另追加至记录第7节：双向圆幕真实149/0、行为226/0，光学生态真实195/0/行为65/0；地图329/0、3C396/0、家园85/0、碰撞2824/0、切日42/0、房间112/0等通过。本轮请求功能专项完成，但框架第二代写盘52/1独立复跑仍失败，全局sync69/只读70资源门禁未过，不能宣称全批全绿。历史PENDING为委派阶段，不覆盖当前签署；低端/持续性能/历史远雾边界/独立海床等未签范围仍见记录。

## 2026-11-10 圆幕展开后可见入水（现行设计，运行验收 PENDING）

用户明确要求更新设计。本节核对既有最大 R43 后从 **R44** 连续追加，历史重复编号、原文及 PASS/FAIL 均保留；本节覆盖旧 R30/R42 的「水面下 1.0m」与 R40 等「必须 swim 才开幕」要求，不把旧批次通过视为本轮通过。功能仍为 `partial`，证据与主线程运行回填位置为 [入水表现开发记录](../../development/2026-11-10_dive_entry_splash.md)（主线程创建）。

| 条款 ID | 现行规则 / 应验证的行为 |
|---|---|
| SEA-DIVE-R44 | 复用同一无文字圆幕，cover **0.85s**；合拢并经真实 `RenderingServer.frame_post_draw` 确认全黑已绘制后，才加载、实例化、建树及准备碰撞/选点。控制器处于 **prepared enter**，且地图提供 `entry_verified` 时该值必须为真，即可准备初始角色、环境和镜头，再以 **1.05s** uncover；不再等待 swim 或完成下沉。整个 opening 角色位置与 Air 仍冻结，不能边开幕边下沉。圆幕必须彻底 `idle` 且不可见，随后 Session `transition_phase` 进入 `entering`，调用 `controller.release_entry` 才启动可见入水；不是新增控制器状态。headless 帧屏障不算真实 post-draw 证据。 |
| SEA-DIVE-R45 | 家园正常浅层入水：中心从水面下 **1.6m → 4.8m**，时长 **1.65s**。`u=clamp(t/1.65,0,1)`，统一 ease-out：`f=1-(1-u)^3`；向下位移 `s=3.2*f` 米，向下速率 `v=3*3.2/1.65*(1-u)^2` 米/秒，末速为 0。实际移动必须经 `move_viewer` 与胶囊完整段扫掠安全检查，不用视觉插值或位置直写穿墙；曲线是安全路径上的目标，受阻不能强制到点。横向避让/候选切换只在黑幕准备时发生，可见段不得横跳重选。浅层完整下沉段不通时保留原街面安全搜索兜底，不强迫浅层穿透或取消兜底。 |
| SEA-DIVE-R46 | 旧九图保留 **2.2s** 入水时长、终点世界 **Y=-10** 及完整入水段预检，仅统一为 `f=1-(1-u)^3` 的 ease-out（`u=clamp(t/2.2,0,1)`），末速为 0；实际移动仍走原地图碰撞执行端口。不能套用家园 1.6→4.8m 改掉旧图终点、水位或默认 5m 换气带。 |
| SEA-DIVE-R47 | Shared DiveRuntimeController 仍唯一拥有 `surface/enter/swim/exit` 四态，不增加 Splash FSM。Map 提供 `dive_entry_ready` 准备查询与 `dive_entry_progress` 进度查询；`dive_entry_tick` 执行已释放的入水段并反馈完成。控制器提供 `entry_is_prepared`、`release_entry`、`set_entry_view`：Session 只查询准备、设置初始视图并在原幕彻底退场后释放；prepared 是 enter 内握手，不是第五态。Map 不拥有第二份相机/输入/耗氧状态，Session 的 `entering` 仅为事务阶段。 |
| SEA-DIVE-R48 | 入水动画由碰撞后**实际位置差/dt** 驱动 velocity 与角色运动表现，不能直接消费期望曲线速率假游。进入 swim 的边界清零入水残速/运动历史，不把下沉末端惯性带入普通游泳；相机保持当前连续姿态，不能在 swim 切换时 snap 重置。opening 时实际位移为 0，角色不得提前播放由假速度产生的游动。 |
| SEA-DIVE-R49 | 入水镜头仍由同一 Shared DiveRuntimeController 拥有，消费同一 entry 进度：距离 **6.3→7.5m**、FOV **76→72°**、初始略仰逐步回基础 pitch；单次 heave 最大 **0.08m**，无 roll。初始视图在黑幕内准备、opening 保持，release 后才推进。沿用 **0.32m** camera_clip 的候选裁剪与插值后最终裁剪，立即收回/离墙缓出；不能为入水取消双 clip。普通游泳 FOV72°、冲刺78°、滚轮距离4..13m不动。跨链见 [SEA-CAMERA-R17](../camera/spec.md#2026-11-10-潜水入水镜头跨链现行设计运行验收-pending)：登记表现关系，不改 OrbitCam owner 或海面参数。 |
| SEA-DIVE-R50 | 一次性入水气泡为纯表现，池预算 **40**、本次发射 **16 颗**，复用既有气泡 shader；世界空间尾迹不粘在角色上，不重复触发成持续喷泡。入水结束/切到 swim 后已有尾迹继续更新至自然回收，不在状态边界截断。它不写氧气、不参与物理、不发奖励、不写存档，不替代既有环境泡或常规呼气；卸载仍按地图表现生命周期清理。 |
| SEA-DIVE-R51 | `switching` 与 `transition_frozen` 从接受请求持续到控制器到达 **swim** 才解除，不能在 uncover 结束即解除。整个 entry 的玩法输入（含导航/镜头操作）、save/capture、日期/经营、潜水耗氧及海面 Air 换气/cooldown 均冻结；释放后只放行入水运动/镜头/一次性表现，不放行普通游泳或耗氧。返回、缺氧、取消/失败仍走同 Main/原 curtain 恢复事务，不重建、不读档、不改身份及原处理模式。根 v4 与 `dive:{found:int[],opened:int[]}` 不改，用户 TSCN/手摆布局不动，家园120m与水位101.587442保持。 |

### 本轮预计验证入口与未签范围

- 已存在的 `dive-transition`：预计验证 prepared enter/verified 握手、opening 零位移与 Air 冻结、幕 idle 且不可见后才进入 entering/release、到 swim 才解锁；家园与旧九图的时长/ease-out/终点、完整胶囊扫掠与浅层失败兜底、实际速度动画、重复/失败/返回、直接 save/capture 门禁及同 Main/原 curtain 身份恢复。
- 已存在的 `visual-dive-transition`：预计验证真实全黑 post-draw 先于加载、1.05s opening 全程不下沉、彻底退幕后可见入水、镜头6.3→7.5m/76→72°/pitch/heave/无roll、双 clip 与 swim 无 snap、16颗世界尾迹到自然回收。静帧不替代连续时序/动画验收。
- 按影响范围预计复跑既有 `dive-control`、`visual-dive-control`、`dive-maps`、`visual-dive-maps`、`sunroom-underwater`、`sunroom-collision`、`framework-integration`；具体命令、批次、计数、退出码、unexpected/leak、截图与逐项审阅由主线程按真实结果回填。
- **当前运行测试 PENDING，不预签 PASS**。本次仅更新上述设计及承接文档，未运行 Godot、runner、sync；未创建开发记录、不改 GDD、代码、场景或其他文档。低端设备、持续性能、全路线人工体验、用户终审及独立海床的历史未签边界继续保留。

### 2026-11-10 主线程最终验收（覆盖上方委派阶段 PENDING）

R44–R51已实现并完成当前专项：`20261110-233501-dive-entry-polish-core-cc526e`中transition500/0、maps857/0、control396/0、collision2824/0；`20261110-233501-dive-entry-polish-visual-6a99e7`真实transition404/0、control403/0。`20261110-233926-dive-entry-final-integration-222f98`中水下体验179/0、家园85/0、海面camera14/0、modules31/0、minimum112/0、framework52/0及3个存档入口通过。12个计数入口5857/0，15项均exit0/PASS、unexpected=[]；报告均在工程外verification目录，完整命令/报告/失败历史见[开发记录第5节](../../development/2026-11-10_dive_entry_splash.md#5-最终运行验收)。

最终家园基础俯角0.16rad，起始偏移−0.22rad；21张真实帧覆盖1.6667s，实际终点水深4.799905m。opening相机固定、可见入水/实际速度/完整胶囊段、swim首帧连续与尾迹归零、readiness及释放后失败遮黑回滚均验；未改TSCN或v4存档。全局sync79/只读81问题未过，含本轮改动脚本的待定向哈希签署与其它登记漂移，不批量重签；功能整体partial，设备/长时/独立海床/用户终审未签。

## 2026-11-14 3–5分钟水下体验、打捞拍照捕鱼与3A向3C规划（planned）

本节承接既有最大条款 R51，落实用户提出的潜水体验深化，但**只做设计登记，不代表代码、资源或运行效果已经完成**。详细路线、现状内容基线、氧气预算候选、舒适性和实施验收要求见 [3–5分钟水下体验主方案](underwater_experience_plan.md)；本轮记录见 [开发记录](../../development/2026-11-14_underwater_experience_plan.md)。新增 R52–R75 与 SEA-CAMERA-R18/R19、SEA-MOVE-R32、SEA-SAVE-R20/R21 跨功能承接；功能状态继续为 `partial`，新增条款运行状态为 `pending`。

| 条款 ID | 规划规则 / 应验证的行为 |
|---|---|
| SEA-DIVE-R52 | 单次有效水下窗口目标为 **180–300秒**，从 `swim` 解锁到请求结束潜水计算；三条首发路线定为 **210/225/240秒**。主动沿地图安全路径游回浅层仍属于 `swim`，计入窗口并耗氧；正式 `exit` 表演、入水/加载/圆幕不计时，照片异步不阻塞或另加窗口时间。打捞、拍照、捕鱼是可选活动，可提前结束，不设强制倒计时、体力条或氧气存档字段。 |
| SEA-DIVE-R53 | 入口继续使用现有来源海域与家园海底映射，经 `DiveSession` 事务接受/拒绝；重复请求、无来源或地图前置不满足时拒绝，不回退第二地图。 |
| SEA-DIVE-R54 | 电影化入水复用无文字圆幕、真实全黑 `frame_post_draw`、prepared enter、uncover 和 `release_entry`；opening 零位移、Air冻结，圆幕完全 idle 且不可见后才开始可见下沉，仍由 Shared DiveRuntimeController 驱动。 |
| SEA-DIVE-R55 | 水下移动、自动路线取消、碰撞挡停和安全路径沿现有 Controller/Map 端口；踢蹼滑行、悬停、倒游、侧移、刹停、转身和返程姿态均消费碰撞后的实际速度，不按期望速度假动作。 |
| SEA-DIVE-R56 | 潜水镜头承接 SEA-CAMERA-R18：候选默认距离9.5m、距离5..16m、vFOV74°/冲刺80°、显式 `KEEP_HEIGHT`、0.32m双clip、无roll；镜头只归 Shared DiveRuntimeController，海面 OrbitCam/R16 不变，目标交互不抢手动镜头。 |
| SEA-DIVE-R57 | 轻潜水镜承接 SEA-CAMERA-R19：中心55%不扭，边缘默认位移不超过短边1.5%、可调上限3%并可归零；在世界雾和透明合成后、HUD/圆幕前呈现；标签正向投影与点击逆映射共享，零强度等价。 |
| SEA-DIVE-R58 | 打捞、拍照和鱼群目标使用稳定内容 ID；发现、观察、可交互、已耗尽是内容状态，不把玩家位置、相机、Air或中途动作写入 durable save。 |
| SEA-DIVE-R59 | 打捞使用短时、可取消、一次性 token；完成前不消耗目标，完成时整份奖励原子提交；满包、重复、过期、非法目标或切换态不得发部分奖励或改变耗尽状态。 |
| SEA-DIVE-R60 | 捕鱼使用抄网表现和内容端口，成功必须由实际接触/命中确认；不因持续按键、镜头锁定或假命中发奖，不改海面捕鱼规则，不让装饰鱼节点成为物品写者。 |
| SEA-DIVE-R61 | 拍照记录稳定 `photo_id`、最佳构图摘要、首次日期和可选本地图片相对引用；图片异步失败不删除观察记录，也不回滚已完成的奖励。 |
| SEA-DIVE-R62 | 照片图片保留水下雾、光线与可选镜片效果，不含 HUD/圆幕；构图摘要只保存目标几何和可见性指标，雾影响可见度，但雾颜色、材质等渲染资源不入存档。取景不强制转向、不抢手动镜头；HUD字形不扭，标签锚点经轻潜水镜正向映射对齐世界，点击使用对应逆映射，零强度等价。 |
| SEA-DIVE-R63 | 潜水 HUD 只读 Controller/Session，显示深度、Air、活动提示、打捞/拍照/捕鱼反馈和剩余日配额；不直接写位置、Air、Inventory或存档，暂停继续沿既有规则冻结。 |
| SEA-DIVE-R64 | 电影化出水复用同一 `DiveSession`、Controller和圆幕；请求时取消活动 token，`switching/transition_frozen` 锁玩家输入、奖励、Air、保存、日期与经营，但对白名单内、受 Session 返回令牌授权的同一 Controller `exit` 表现 tick 放行。仅实碰撞安全末段 **4–6m、1.2–1.8秒**可见上浮，随后 cover→真实全黑 `frame_post_draw`→卸 runtime→恢复同 Main/uncover；深处请求、无安全短路径或缺氧救援禁止线性穿楼到水面，改为原位抬头气泡 **0.3–0.6秒**后遮黑，叙事压缩返程。随时可跳镜头，不跳遮黑与恢复事务；主动完整上浮可在 `swim` 沿地图路径返回并获返程气量提示，不强制深处锁输入游40秒。 |
| SEA-DIVE-R65 | 出水完成后恢复同一 Main 身份、原船/角色姿态与模式、海面 OrbitCam、WorldEnvironment、GroundSpace、UI信号和处理模式；不 free/rebuild/read-save，不残留潜水 Character、Map tick、镜头或 HUD。 |
| SEA-DIVE-R66 | Air详设候选为 `A=100`、`rate=(1/3)*(1+0.15*clamp(depth/120,0,1))*M+tool`，`M=1/1.08/1.35` 分别对应悬停/巡航/冲刺，灯耗气0；`tool=0.02/s` 仅实际打捞/收网时叠加，其余为0。首版无水下换气，稳定 `swim` 推进耗氧，返回同 Main 后再补气，保留 **6秒**救援 cooldown；潜水时海面 WorldClock 与换气/cooldown 暂停，切换/正式exit的Air冻结。**35%/15%**提醒叠加按安全路径余量提前返程提示；这是游戏化预算，不作为现实潜水指导。`dive.expedition` 不保存氧气、位置、当前动作或中途相机，数值效果待实现实测。 |
| SEA-DIVE-R67 | `active/switching/transition_frozen` 的 save busy 禁止 `SnapshotRegistry.capture`、`SaveGame.write` 与 restore，不禁止稳定 `swim` 的内存观察/奖励。活动准入必须 `active && swim && !switching && !transition_frozen`，另设独立 `content_busy` 与单次 token 锁，提交无 `await`，不以UI禁用替代。切换/取消/过期照片异步回调不得回写已卸载会话；已提交内存观察保留，文件成功且 Session 归属仍有效才挂相对引用。 |
| SEA-DIVE-R68 | 打捞/捕鱼奖励、耗尽、日配额与观察状态在无 `await` 的内容事务内提交，Inventory 是唯一物品写者。先预检整份 capacity、稳定ID、token、epoch与配额，再同线程提交库存和 Session 耗尽/配额，全部成功后最终广播，失败回滚。现有 `Inventory.add_all` 内部先广播会让外部观察到不一致，未来必须扩展现事务的抑制/延后广播及回滚入口；不能宣称已具备跨 owner 原子提交，承接 SEA-SAVE-R21。 |
| SEA-DIVE-R69 | 首版家园 **5个新资源稳定目标**产出合计 `wood2/rope1/parts1/glass1/pearl1`；所有地图新增资源合计共享同一每日配额 `wood2/rope1/parts1/glass1/pearl1`，捕鱼 `fish2`。按注入 WorldClock 的 **07:00 epoch** 刷新，同 session、切图、返回重入和重复请求不刷新；目标耗尽和当日产量不能靠重进恢复。与旧九图23个宝箱的 `opened` 奖励分账，不设置单次宝箱/摄影/抄网硬上限，由内容和全局日配额约束经济。 |
| SEA-DIVE-R70 | 持久化承接 SEA-SAVE-R20：root v4 与 `dive:{found:int[],opened:int[]}` 保持，原未知整数宝箱ID继续保留；新增可选 `dive.expedition` 由 DiveSession 唯一输出。仅缺整个 expedition 时明确迁移为空；存在 `version:1` 必须包含合法的 version、resource_epoch、consumed、daily_yield、photos 全部必填字段，照片记录必填字段也须完整。 |
| SEA-DIVE-R71 | 读取 expedition 严格校验全部必填字段、类型、未来版本/晨次、重复稳定ID、非法计数和照片相对路径遍历；未知稳定ID保留。已有 version1 缺字段或 `consumed` 损坏必须拒绝，不能补空使资源刷新；失败不改现场、不覆盖有效备份，不与缺整个模块的迁移混淆。 |
| SEA-DIVE-R72 | 照片 JSON 不写二进制、绝对路径、雾颜色或渲染资源；图片异步成功且校验 Session 归属有效后，才向已提交观察挂受控相对引用，切换/取消/过期回调不回写已卸载会话。图片缺失/删除/生成失败不删除已提交的 `photo_id`、构图摘要与首次日期观察；迟到的有效引用仅入内存，等下次普通save，不逐图强写。 |
| SEA-DIVE-R73 | 每次返回同一 Main 且所有 busy 解锁后，仅向现有 `SaveGame.write` 发起一次返回保存请求，仍受禁存、`nosave`、坏档保护与当前保存意愿约束；写盘失败不重发奖励、不撤销已得内存资源，只提示重试。图片迟到仅挂经归属校验的内存引用，等待下次普通save，不增加本次返回请求或为每图强写。 |
| SEA-DIVE-R74 | 验收覆盖3–5分钟连续体验、提前出水、重复/取消/满包/过期 token、跨07:00日配额、坏档/未来版本、照片成功/失败/缺图、捕鱼/打捞奖励、进出水录像、5体型与30/60/120FPS、16:9/16:10/21:9/Compatibility；headless不替代真实渲染、输入和图片链路。 |
| SEA-DIVE-R75 | 本轮仅规划和账本登记；实现前联动 SEA-CAMERA-R18/R19、SEA-MOVE-R32、SEA-SAVE-R20/R21，并扩展既有潜水、过场、水下体验和存档入口；不得新增假测试入口、借历史 PASS 或提前升级运行状态。 |

### 本轮设计基线与未签边界

当前家园海底仍是观赏内容，没有宝箱、可打捞奖励或可捕捉鱼；旧九图的23个宝箱继续使用既有 `opened` 进度和奖励链路；现有水下鱼群全部为视觉组件，不能直接视为捕鱼产量；正式工程也尚无玩家摄影收集系统。首版路线、返程方式、无水下换气、资源/捕鱼配额与摄影奖励取舍等产品选择已由主方案锁定。P0已将候选耗氧、镜头候选值、显式KEEP_HEIGHT、浅层安全出水末段/深处压缩返回接入代码并完成专项验证；内容ID落地、打捞/捕鱼/摄影系统、跨owner事务、舒适性镜片和3–5分钟真实完整路线仍待实现与验收。

本轮预计扩展既有 `dive-control`、`visual-dive-control`、`dive-transition`、`visual-dive-transition`、`underwater-experience`、`visual-underwater-experience` 及存档/事务入口；不新增 verification 名称。低端 GPU、持续运行、全路线人工体验、独立海床高度图、用户美术终审及全局契约门禁继续保持未签。

### 2026-11-14 本轮口径收口与委派边界

以上R52–R75仍全部 `planned/pending`，只修订本轮新增规划，不改历史规则、历史签署或登记头；主方案详设由主线程补齐。稳定swim内容提交与save busy分离，正式exit仅以Session授权白名单推进表现，不开放玩家操作或耗氧。委派写作阶段未运行全局checker/sync或Godot，仅做四文件diff-check与条款对应静态核对；主线程最终checker/sync静态结果见[开发记录](../../development/2026-11-14_underwater_experience_plan.md)，不据此预签运行通过。

<a id="dive-swim-feel-design"></a>
## 2026-11-19 潜水游感与障碍缓冲（现行）

本节细化 R35/R48/R54/R55 的游动与表现，不替换已有出入水生命周期或前轮玩法规划。与 [SEA-MOVE-R33–R36 角色表现](../move/spec.md#move-dive-swim-feel-design) 配套，逐条承接见[本功能账本](ledger.md#dive-swim-feel-ledger)，参考转化、复查步骤及待签项见[本轮开发记录](../../development/2026-11-19_dive_swim_feel.md)。

| 条款 ID | 设计规则 / 应验证的行为 |
|---|---|
| SEA-DIVE-R76 | 正式十图（家园海底＋旧九图）共享 `DiveRuntimeController`，复用各图独立的潜水 `Character` 实例与现有 21 骨蒙皮。Controller 决定运动意图、姿态上下文和混合；Map 提供净空并执行原碰撞/滑移，实际位移是驱动游动幅度和踢蹼节拍的依据。Character 只消费上下文，不写玩法根位移；无逐图 3C 分叉或第二套潜水状态机。 |
| SEA-DIVE-R77 | 正式入水的 prepared enter 与整个 opening 保持零位移、静态预备姿势和 Air 冻结；同一圆幕完全退场、既有 `release_entry` 后才播放可见的头先下潜：上身快速转向下方 → 腿跟随抬起 → 流线／小幅踢蹼 → 回到水平。稳定 `swim` 中 Q 下潜依据实际下行速度连续混合到头先流线姿态，不重播专用于入水的折身段；松开、受阻或切回水平移动时连续收势。动作不改变既有安全下沉路径、时序或门禁；实际未前进时不继续假踢。 |
| SEA-DIVE-R78 | 开阔水域前游有推进与滑行；依旧按原输入映射请求移动，不重绑键位。按 S、且角色水平正面与当前操控参考前向对齐时，保持朝向并向后移动，表现为倒蹼。侧向或其他反向意图仍可自由转身，不将所有反向运动固定为倒游，也不因倒游突然翻转朝向。保留原点击路线与手动接管。 |
| SEA-DIVE-R79 | 按拟移动方向作只读净空查询，并以向下净空区分海床接近；用当前实际碰撞体/阻挡规则，而非中心射线、视觉网格距离或动画脚尖猜测。家园使用玩家实际胶囊对现有代理与地形扫掠；旧九图沿用现有实体/地形判阻与路径子步近似净空，不换碰撞体，不提供或伪造精确表面法线。探测不移动角色、不改变地图数据；最终仍由原 Map 执行碰撞。 |
| SEA-DIVE-R80 | 朝墙逼近时，按净空渐进收掉撞墙方向的推进并收手臂；斜擦墙保留可走的切向运动，是否及如何滑移由原地图碰撞决定。近海床以收腿、抬脚、收蹼和保持躯干水平为主，不用上推角色或强制回弹替代净空判定。完全挡停时禁止持续假踢；掉头或撤离后缓慢淡出防护姿态并连续恢复常态，不因仅处在墙边而惩罚远离方向。 |
| SEA-DIVE-R81 | 无强制弹开、震屏、伤害或新增碰撞惩罚；不改存档结构/门禁、正式场景/用户手摆、Session 事务、切图、Air 或过场生命周期。验收按可复现路线和实际参与阻挡的胶囊/代理或旧判阻范围分别记录；角色或脚蹼的网格观感抽样不等于全地图、全网格零穿透保证。阈值、幅度、混合时长等待后续调校和实测，本轮不定未确认常量。 |
| SEA-DIVE-R86 | 水下远处水体保持明亮青绿，不随水深沉成近黑；雾、天空、粒子和海面背面远端共用同一随深度与日照连续变化的水色梯度。只调显示色与水色深度衰减，不改雾密度曲线、光柱、粒子、水面波纹、建筑或潜水规则。以 60 米平视远景上半幅亮度与绿-红差、家园与旧海域同机位截图验收，不声称覆盖全部深度与全部点位。 |

<a id="dive-atlas"></a>

## 2026-12-03 潜水海底图册

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R82 | 正式潜水目录中的十个场景分别导出独立垂直正交底图及坐标索引。用正式 Main 已装配且默认启用的泊位和潜水目录交集区分默认来源与仅目录保留的场景；家园海底按阳光房实际锚点及 60 米优先范围单列。图册用诊断照明，隐藏水面和遮蔽地形的水雾，不代替玩家镜头，也不凭图推断水深、碰撞或连通性。不改正式场景、潜水规则或存档。 |

[打开海面／潜水切换图册](../../../web/sea-surface-grid.html#dive) · [底图索引](atlas/v01/index.json)。两类图均使用 50 米 X/Z 经纬网格，上北为 −Z；保留网格开关再切图。家园海底 X/Z 与海面对齐，其他图使用局部坐标，不能和海面直接叠合。虚线圆表示选择家园海底的海面优先范围，不是水下围栏。地图点位包含区域地标、固定入水点或宝箱（若存在），不是存档中已发现标记。

在仓库根目录以 `GODOT=/Applications/Godot.app/Contents/MacOS/Godot python3 scripts/run_verification.py visual-dive-atlas --label dive-atlas` 导出。`Evidence:` 对应目录下的 `project/outputs/dive-atlas/` 包含 JPG 和 `index.json`。确认后再更新 `atlas/v01/` 的快照，运行 `python3 web/tools/build_sea_surface_web.py` 重打包网页。开发中也可通过 `--dive-art` 和 `--output` 指定批次和输出，不需覆盖正式快照。

<a id="dive-grid-routing"></a>

## 2026-12-03 正式潜水格网

以下覆盖 R06 的最近泊位／岸上区块选图、R15 的家园 60 米归属圈，以及 R82 图册中的旧来源圆。旧图固定 `spawn_point` 仅供预览及兼容测试；R44–R51 的过场、垂直入水时长、碰撞和上浮事务保持。

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R83 | 正式请求按海面 X/Z 定格，岸上取角色、船上取船。每格 50×50 米，A1 从既有 V03 格网西北角起算，向东字母递增、向南数字递增。网格原点固定，不跟随裁图或设施。区间含低边、不含高边。只查显式矩形格表，不按最近泊位、不按岸上区块、不做圆形优先；未登记格拒绝。 |
| SEA-DIVE-R84 | 请求接受时锁定同名格及格内水平比例；家园保留世界 X/Z；其他已映射的独立图将整片海面格矩形按列、行等分到浅盆地入口窗，对应子格不重叠、不共用固定出生点。无阻挡时保留格内相对位置；若需避障，只在同名格内找通过完整入水段检查的点。无安全候选则回海面，不跨格、换图或跳到旧出生点；不改正常潜水游动边界、场景摆位或存档。 |
| SEA-DIVE-R85 | 离线图册从正式格表导出范围并允许同名格往返对照；旧测绘格和底图仍可读，不把图册投影当成玩家地图，不在 HUD 中显示。 |

| 海面格范围（含两端） | 水下地图 |
|---|---|
| A1–B7 | 牧场岩阶 |
| C1–D3 | 浅湾珊瑚园 |
| C4–D5 | 家园海底 |
| C6–D7 | 家园礁盘 |
| E1–H3 | 北境裂谷 |
| E4–H4 | 霓虹沉街花园 |
| E5–H7 | 补给站沉箱水域 |

以 `godot/src/diving/dive_grid.gd` 的显式配置为准。矩形是潜水映射，不是建筑摆位或自然航行边界。

## 2026-12-03 远雾跟随水下海面色卡

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R87 | P 面板的自定义「顶部蓝色／底部蓝色」只派生远雾、远背景和水面淡出终值的色调，不增加或写回面板参数。近景雾色保留原值，几何雾在约 24–95 米之间平滑接入新色，远景下部留有较暗层次；雾密度、深度和日照衰减、环境辐照、粒子以及水面波纹、高光和淡出控件值保持。未改色或恢复默认回到原有雾色。以同一水面配置、机位、深度和光照做远雾开关实拍，家园与旧海域均验。 |
| SEA-DIVE-R88 | 约 43 米的中层远景仍呈清透青蓝，优先抬起水面下方容易显暗的远景色带；60 米以内不切入深色，60–72 米连续过渡，之后保留原深水远雾。强日照下减弱额外提亮，保留仰视透射光的层次。这里的 60 米指潜水深度，不是视线距离；既有雾量、近景、光束、波场、预设和潜水状态不变。验收含家园 43/60/66/72 米同向实拍，以及固定视口的远雾与背景接色。 |

## 2026-12-07 海底泥土与种子采集

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R89 | 家园海底的地面可采集物只做世界陈设，拾取得的是既有海上物品（泥土堆 → `soil`，种子袋 → `seed`），不新增背包 ID、品相或第二套库存。每处按稳定 key 每天一次：当天采过的不再刷新，进入次日或潜水快照复位后才重新出现。采集走与宝箱相同的原子奖励事务，背包装不下时整份拒绝、模型留在原地、不消耗当天名额。提示与收藏品共用同一行 HUD，按键沿用 `G`，只在稳定游泳态、无遮挡且距离内响应。拒绝拾取，不提供收回或丢出；采集点不写入 `keepsakes` 记录，只随远征快照保存当天已采 key。 |

<a id="dive-bag-oxygen-20261207"></a>
## 2026-12-07 潜水电包、上浮门禁与深度耗氧

承接 R18/R30/R44/R64/R66/R89；本节只增加下潜期间的携带、返航与耗氧规则，不改切图事务、入水过场、存档根 v4、地图目录或既有氧气/警告阈值。电包是本次潜水的临时视图，不是第二份库存。

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R90 | 潜水期间拾取的收藏品与采集的泥土/种子先记入独立 **8 格潜水电包**；同一物品按既有 `stack` 合堆，满 8 格后拒绝新的整件拾取，不消耗目标、不写第二份库存。电包只在本次潜水有效，返回海面即清空，物品仍由 Inventory 唯一持有。HUD 在潜水内固定显示 8 个格子、件数和选中状态，不新增海面背包页。 |
| SEA-DIVE-R91 | 电包中的物品可以从 HUD 明确选中后丢弃：先从同一 Inventory 扣除对应件数，再把收藏品实体留在当前海域（材料只扣除）。不能把丢弃做成只清 HUD 记录或只删实体；丢弃不产生奖励、不改每日采集记录。 |
| SEA-DIVE-R92 | 氧气耗尽强制返航时，电包按件数只保留不超过一半（向下取整），后获得的一半从 Inventory 扣除并提示“遗落在海里”；正常上浮不扣。无电包记录时不产生额外惩罚。 |
| SEA-DIVE-R93 | 玩家主动“上浮”永不瞬移：深处点击后，角色先沿地图可通路线自动向水面游动（每段约 6 米重算，正上方被平台或礁体挡住时改试横向偏移），进入水面约 6 米范围后自动交接同一 `exit` 阶段，播放真实碰撞的可见上浮。自动上浮只使用与手动游动相同的移动与碰撞入口；玩家重新推杆即交还手动控制，路线被挡时明确停下并提示绕开，不静默穿墙。氧气耗尽强制返航、失败回滚与地图层适配端口不受该流程限制。 |
| SEA-DIVE-R94 | 耗氧随深度分档：50 米以内不额外加成；从 50 米起每再下 20 米增加一档，每档在基础消耗上叠加 30%，与原有连续深度系数、移动/冲刺系数共同生效。档位只影响数值，不在 HUD 显示档位文字。 |

| SEA-DIVE-R95 | 水下 HUD 只保留「上浮」一枚命令按钮，不再并排“上游/下潜/头灯/取消游动”；键盘与点击水面仍保留原有游动、头灯与取消能力。右下“操控提示”面板移除。上浮入口始终可点、不按深度调暗，自动上浮期间按钮文字显示「上浮中」。 |

本节对应 `dive-bag` 实现：`godot/src/diving/dive_bag.gd`、`DiveSession` 的公开电包查询/丢弃、`dive_map_hud.gd` 的 8 格面板与单枚上浮入口、`dive_air.gd` 的 `depth_steps()`、`DiveRuntimeController.request_auto_surface()`。

<a id="dive-sunroom-ambience-20261210"></a>
## 2026-12-10 家园海底氛围三件套：鱼群路线发射器 / 海草 / 沙层

本节承接 R05（鱼群是潜水表现层装饰，不接管鱼类资源与存档）与 R86（水色梯度），只增加家园海底的观赏内容；不改潜水规则、Air、存档结构、切图事务、镜头、既有生态与碰撞。逐条承接见[本功能账本](ledger.md#dive-sunroom-ambience-ledger-20261210)，实施细节与证据见[开发记录](../../development/2026-12-10_sunroom_ambience.md)。

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R96 | 家园海底的水下鱼群用「路线 + 范围发射器」布置：每群鱼绑在一条 `Curve3D` 上，路线本身就是鱼群路径，不把鱼群的动态与路径烘成一个文件。路线带曲线、可在编辑器里直接拖控制点与手柄。鱼沿曲线切线前进、朝向取切线；每条鱼在路线包络内有一个随机偏移（横向 / 竖向半宽 + 沿路径前后错开），所以一群鱼是围绕路线的一束而不是排成一列。`loop` 关闭时鱼在两端淡出淡入，表现成持续出鱼的发射器；`spawn_span` < 1 时鱼只从路线前段随机出发。验收按「路线有长度、每条鱼都在包络内、鱼朝自己面对的方向前进」逐项断言。 |
| SEA-DIVE-R105 | 鱼必须成「群」而不是沿路线均匀撒开的散兵：发射器按 `school_size` 把总数切成若干群，每群共用一个出发位置与游速（个体游速差会让同群在 60 秒后拉开 20 米以上），群心可用范围从路线包络里扣掉 `school_radius` 所以整群不顶出包络。同群任意两条鱼的鱼身**不得交叠**：群内位置用拒绝采样，按平行盒子的分离轴检测判定——盒子取近景模型实测包围盒并叠加着色器的摆尾与起伏位移，间距还要扣掉两条鱼各自的游走量。验收用与发射器判据互相独立的世界空间 15 轴 SAT 实测，同群交叠必须为 0；只看「平均最近邻」会漏掉少数几条贴在一起的情况。 |
| SEA-DIVE-R97 | 鱼群以「单条鱼的模型 + 动画」为单位做成一份 FBX，并配套完整的 Blender 源、蒙皮与动画文件：骨骼与蒙皮权重归一、至少两套（实做三套）自然向前游动的动画。资产侧必须齐备，缺了就没法改回骨骼动画。运行时摆尾由 GPU 着色器按 UV.x 的脊椎参数计算，着色器的游动曲线常量与 Blender 生成脚本同名同值，改一处必须同时改两边。三档 LOD 网格同在一份资产里。 |
| SEA-DIVE-R98 | 鱼群三档 LOD 按「鱼到相机的距离」切，近 / 中 / 远各一个 MultiMesh、逐档一个 draw call；每条鱼在同一帧只属于一档，切档不出现数量抖动。相机在远处时整群按路线包围盒裁剪。验收不用 `MultiMesh.get_instance_transform()`——headless 是 dummy renderer，读回恒为恒等变换，会把朝向与缩放误判成全错——改用发射器按同一套算式直接给出的实例变换。LOD 验收必须看**指定那条鱼自己**落在哪一档，不能看整条路线的档位多数：一条 260 米的路线上同时有好几个群，相机贴近焦点鱼时其余的群本就在中远景。 |
| SEA-DIVE-R106 | 鱼群路线必须对着**当前真实碰撞体**验证通畅，不能只在初始摆点时验一次：headless 下碰撞体装配会丢光旋转与缩放（MultiMesh 读回恒为恒等变换），早期跑在错误碰撞体上的扫掠结论是假的。路线被建筑挡住时用栅格 A* 在真实碰撞体上重解，航点必须吸附到最大连通域——街区里散着十几个互不连通的小天井，只找「最近的可通行格」会把航点吸进口袋，A* 必然无路可走。结构断言证明不了「鱼长得像不像鱼」，所以另有一套带渲染的实拍验收：同一机位开 / 关鱼群的像素差证明鱼真的被渲染，逐条球体查询证明没有鱼穿进建筑。 |
| SEA-DIVE-R99 | 家园海底原有的旧水下装饰鱼群从区域场景中移除、换成路线发射器，不保留两套并存。海面装饰用的鱼群组件不属于本节范围，不动。 |
| SEA-DIVE-R100 | 海草用「面片 + 贴图」制作，不建模型：一株 = 一对交叉面片，贴图取自一张图集（多列形态 × 三行 LOD）。动态由一个水下扭动着色器承担（整株按高度参数摆动并扭转），不写 ALPHA、走 alpha 截断与不透明深度，避免被水面着色器当成「水下空白」抹掉。近景与中景档面对阳光时有植物透光感，透射项不重复乘基础色。面片竖向分段按档位递减，远景档不分段。 |
| SEA-DIVE-R101 | 海草只种在「看得见的沙」上：接地打真实碰撞，不用地形高度（实测城市范围内地形沙面露出 0 处）。株位脚下必须同时满足三条——着色器不在该点丢沙、沙面不低于株位地面、沙面不高出过多——否则草会读成「直接长在铺装上」或被埋在沙里。LOD 按块切，实例变换只写一次，运行时不做逐株重排。 |
| SEA-DIVE-R102 | 海床沙层是叠在地表之上、与地表一致的独立网格，离线烘焙落盘，不在运行时遍历城市网格（城市全部三角面约 290 万，运行时接地要几十秒）。沙层纯视觉、不建碰撞，玩家踩的仍是城市铺装；不写 ALPHA，走边缘 discard。沙斑形状走一张距离场贴图而不是顶点属性，轮廓由噪声与距离场决定，不由网格边界决定。 |
| SEA-DIVE-R103 | 沙面着色器给出沙粒感：颗粒是离散圆点，不是「格子值 + 格内噪声」。踩踏的「软」由三层叠出，缺一层就只是硬地——跟随潜水员的压痕窗口图（按压痕梯度给坑的明暗、压实处变暗、颗粒对比度降低）、贴底移动时脚边扬沙、贴底时更深的印章。压痕不消失（深海沙没有潮水回填），只在窗口滑走时自然丢在身后；预览机位不留下脚印。 |
| SEA-DIVE-R104 | 家园海底既有珊瑚簇只做盘点与落点协调，不改珊瑚模型、摆位与碰撞。盘点结论（珊瑚几乎全在沙斑边缘）作为海草落点规则的前提：海草靠放大种植半径 + 只种在沙里，从沙斑内部一路铺到珊瑚脚下，两种东西才读成同一片礁区。 |

### 鱼种与规模扩充（同日第二轮）

用户要求「鱼群的种类需要多一些，主要是色彩和大小。还有范围大小。可以在海底多布置一些」。承接 R96 / R105 / R106，只加观赏内容，不改潜水规则、存档与碰撞。

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R107 | 鱼种必须在**色彩**与**大小**两个维度都真的拉开，缺一个就等于没扩充：鱼种表的体长跨度至少 6 倍（实做 0.13–1.16 m，约 8.9 倍），色相铺满黄 / 橙 / 红 / 玫红 / 紫 / 蓝 / 青 / 绿 / 银白 / 深蓝黑。验收断言全部鱼种出场且体长跨度达标——否则哪天有人把鱼种表改回清一色 0.3 m 也没人知道。 |
| SEA-DIVE-R108 | 全部鱼共用**同一份网格**（体长归一 1 m，实测已是偏高的雀鲷体型），所以「胖瘦高矮」必须靠 `shape` 这个**非等比缩放**（体侧 / 背腹 / 体长）做出来：修长 0.5–0.7、 标准 1.0、高身 1.3、圆胖 1.1。体长轴 z 恒为 1.0，体长才有唯一口径。缩放必须是**局部**的（`look * Basis.from_scale`），`Basis.scaled` 是全局缩放、非等比会把鱼身扭歪。体型必须同时进间距判据的盒子半长与中心：按等比算会把高身鱼判成「不穿插」而实际叠在一起。 |
| SEA-DIVE-R109 | 群内游走幅度与摆尾频率都按体长缩放：固定米数会让 0.13 m 的小鱼晃 ±43% 体长（群散成一团）、1.16 m 的大鱼只晃 ±14%（像冻住）；摆尾频率按体长的 -0.6 次方下降，只改 `swim_period`、不多出动画。 |
| SEA-DIVE-R110 | 鱼群规模分四档（迷你 5–7 条 / 小 8–12 / 中 14–20 / 大 28–40，半径 0.5–2.6 m），不是每条路线同一个规模。大鱼的 `school_radius` 必须跟着体长放大，否则间距约束放不下，采样会报 `school_overlaps > 0`。 |
| SEA-DIVE-R111 | 暖色鱼（红 / 玫红 / 橙 / 黄）只放浅水层：红光在水里被吸收得最狠，深水层会被洗成暗褐或整只读不出来（实测柠檬灯鱼放 y=-17 色相漂移 120°、金花鮨放 y=-8 饱和度只剩 5%）。冷色（蓝 / 绿 / 银 / 深色）才下到街区那一层 —— 既合物理，也分出了层次。 |
| SEA-DIVE-R112 | 暖色鱼靠着色器的 `color_preserve`（逐鱼种固有色保持，`fish_species.gd` 的 `glow`）保住色相与饱和度，冷色给 0 —— 冷色本来就读得清，再加会变成不受环境影响的发光体、失去体积感。这是卡通口径，不是物理写实；`glow` 超过 1 鱼就成了发光体，逆光面也亮。 |
| SEA-DIVE-R113 | 鱼身色彩必须用**像素量化**验收，不能靠肉眼、也不能靠结构断言：同一机位开 / 关鱼群拍两张，像素差里的鱼身像素就是「这条鱼在屏上长什么样」。量的是**主色像素**（色相离固有色近、且不是灰白的那部分），不是整条鱼的平均色——鱼身是背色 + 白腹 + 鳍色 + 条纹 + 黑眼的拼合，白腹占掉将近一半面积，平均下来饱和度天然被稀释一半。统计前必须做一次腐蚀去掉抗锯齿边缘。 |

本节对应实现：`godot/src/diving/fish_path_emitter.gd`、`fish_mesh_library.gd`、`fish_species.gd`、`seaweed_patch.gd`、`seabed_sand.gd`，着色器 `godot/shaders/fish_swim.gdshader`、`seaweed_card.gdshader`、`seabed_sand.gdshader`、`sand_puff.gdshader`，装配 `godot/scenes/underwater/sunroom_region/{fish_paths,seaweed_layout}.tscn` 与 `SeabedSand` 节点，烘焙工具 `godot/tools/build_seabed_sand.gd`、`godot/tools/build_fish_paths.gd`，实拍验收 `godot/tools/_probe_fish_schools.gd`、`godot/tools/_probe_fish_color.gd`。

### 巨群档与海草扩种（同日第三轮）

用户要求「海底的鱼群，可以有一部分是非常多的那种，可以更加大胆一些。海草也可以种植进去，从建筑、海底都可以出来。可以多一些，让海底生态更加鲜活生动」。承接 R96 / R105 / R107 / R110 / R100 / R101，只加观赏内容，不改潜水规则、Air、存档结构与既有碰撞。

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R114 | 鱼群必须有一批「一眼看上去很多」的巨群档，不能每条路线都是十几条的小群：路线规模上限放宽到单条 160 条、群规模上限放宽到 40 条（实做 ChromisCloud 160 / RoseCloud 120 / SilverRush 120 / SunsetShoal 96 / LemonDart 90 / ShallowDrift 80，合计 22 条路线 1241 条鱼、17 鱼种）。巨群同样受 R105 的同群间距约束约束——规模放宽不等于可以穿插，交叠必须仍为 0。 |
| SEA-DIVE-R115 | 海草除街面沙地外，还要种上**屋顶 / 露台**与**建筑立面**两类丛（实做沙地 8 丛 758 株 + 屋顶 11 丛 612 株 + 墙面 6 丛 314 株 = 25 丛 1684 株）。「屋顶 / 露台」与「街面」的真正区别**不是高度而是有没有沙**：沙层只铺在街面那一层，判据是「株位脚下没有沙层网格」，用高度阈值会把街面也选进去。屋顶丛必须开同层硬约束——圆盘边缘会溢出屋顶外沿往下掉到街面沙里，那种株位读不出归属。 |
| SEA-DIVE-R116 | 墙面附着丛的株位必须过**三道外侧净空判据**，缺一道就会把草种进「屋里」：街区网格是单面 `underwater_culled.gdshader`，从建筑内部往外看墙是透的，「种在屋里」的草会透过墙被玩家看见；而碰撞体是 `ConcavePolygonShape3D` + `backface_collision = true`，引擎把背面命中的法线翻向射线来向，**法线分不出外墙和内墙**，所以只能靠净空判据分。A 命中点外侧球体净空（挡薄片 / 建筑内部构件）、B 外侧水平 2 m 净空（挡墙角 / 柱子背面）、C 外侧 45° 上行 60 m 净空（挡「屋里」，是主力判据）。株位还必须落在种植圆盘内，否则水平射线会一路吸到 40 m 外那面墙上。 |
| SEA-DIVE-R117 | 净空球体**不能与墙面相切**：球心离墙等于半径时命中与否纯看数值噪声。实测这类球在平整外墙上假阳性 60.2%，而墙面丛的就绪判据要在 8 方向 × 4 高度上各试一次，32 次尝试每次 40% 存活率会让整丛被直接放弃。球心必须比半径离墙更远；贴着墙面那一层任何不碰墙自身的球都查不到，几何上做不到，不为此加第二枪。 |
| SEA-DIVE-R118 | 墙面草读成「从墙里探出来」还是「躺在平台上」，取决于**生长方向**而不是命中面法线：`up_dir = UP.lerp(outward, wall_lean)`，纯竖直墙上仰角 = atan((1 − lean) / lean)。验收必须量**实例基的 Y 轴**并要求仰角不低于 45°——实测 lean = 0.55 时全部株位仰角只有 39°、实拍读成躺在平台上，而那些株位的命中面倾角全部 ≥ 45°，只量命中面法线查不出这类问题。lean 0.35（仰角 62°）是实拍 A/B 标定的档位。 |
| SEA-DIVE-R119 | 墙面丛的验收必须**沿株位外法线退后正对着墙拍**，不能复用地面丛那套「目标上下左右五条视线都通」的机位——墙面丛的目标就在墙上，从墙上往四周看必然被墙挡，每丛都会落到「全组合被挡、硬拍」。验收三层判据缺一不可：开 / 关草的像素差证明真被渲染、逐株穿模球体查询、逐株生长仰角。种植器的净空球必须**严格包住**验收的球，否则验收红的是探针比种植器严，不是种植器漏了。 |

本节对应实现：`godot/src/diving/seaweed_patch.gd`（`wall_attach` / `require_same_level` / `wall_clearance` / `wall_min_tilt` / `wall_lean` 导出与 `_collect_wall_rows()` / `_wall_at()` / `_lean_basis()`），装配 `godot/scenes/underwater/sunroom_region/seaweed_layout.tscn`（25 丛），选点探针 `godot/tools/_probe_roof_sites.gd` / `_probe_wall_patch_sites.gd`，验收 `godot/tools/_probe_seaweed_layout.gd` / `_probe_wall_visible.gd`（已注册进 runner 为 `visual-sunroom-seaweed-wall`），诊断探针 `godot/tools/_probe_wall_clearance.gd` / `_probe_wall_growth.gd` / `_probe_wall_tilt.gd` / `_probe_wall_sites.gd`。

<a id="dive-kelp-moss-20261211"></a>
### 宽叶巨藻与贴地苔藓（2026-12-11）

用户要求「海草是那种长的海带一样的海草……这个也可以保留，但是我需要的是那种（宽叶巨藻 / 贴地苔藓）」「高的海草至少 20 米起步，不然感受不出来」「海带林参考这个感受，尽量叶子向上飘，不要往两边炸开」。原有长海带保留不动，新增两种形态共用同一个种植器（`kind` 决定图集 / 网格 / 生长方向 / 着色器参数）。只加观赏内容，不改潜水规则、Air、存档结构与既有碰撞。

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R120 | 巨藻株高必须**至少 20 米起步**（实做 20–32 m，6 丛 52 株），低于这个量级在沉没城市里读不出「海带林」的存在感。种植器必须同时满足：株高导出上限放到 40 m、`headroom` 上限放到 60 m、每一株头顶净空实测 ≥ 株高上限（街面上方有骑楼 / 桥面 / 阳台底板，巨藻会直接穿进去，实拍读成「草从天花板里长出来」）。丛位由实测选定：街面采样点里头顶净空 ≥ 34 m 的只占 18.4%，四周水平净空也够的更少，取格内**某个实测合格点**而不是合格点的重心 —— 重心可能落在头顶有骑楼的位置上，那是聚类算出来的点，不是射线验过的点。 |
| SEA-DIVE-R121 | 巨藻叶片必须**向上飘**，整株读成一根窄而高的柱子；叶片往下耷拉读成蕨叶、往两侧平伸读成「炸开」。叶片中线按切线角积分成弧线（初始仰角 28°–36° → 末端角 78°–86°），两个角的差值就是「先向外伸、再向上卷」的弧度：差值小于 40° 叶片全贴着主茎往上窜，株宽只有格子的三分之一，读成一根带鳞片的棍子。气囊在**叶柄基部**（紧挨主茎）而不是叶尖 —— 画到叶尖外侧实拍读成「叶尖上挂着一圈小黄点」。叶片按随机深度排序后叠印，亮的（靠前）后画压在暗的上面；自下而上按顺序画会读成「一层压一层」。叶柄基部半宽系数要够宽，否则主茎两侧的叶片靠基部盖不住中线，整株中间露一条贯穿首尾的缝。 |
| SEA-DIVE-R122 | 巨藻与长海带**不是同一量级**，下面五项必须按形态分流，改其中任何一项都要问一句「另一种形态会不会被连累」：① 网格分段（长海带 8 / 4 / 1，巨藻 **24 / 12 / 4**）—— 20 m 的株用 8 段会折成硬折线；② 摆幅按株高等比放大 —— 着色器摆幅是**世界空间的米数**不是比例，0.34 m 对 20 m 只有 1.7%，实拍读成一根不动的柱子；③ 压低系数除回 scale² —— 着色器 `drop = |bend|² × sway_drop` 是**二次**的，摆幅放大 10 倍压低量会放大 100 倍，写死会让 20–32 m 的株一摆就缩水 16%；④ 逆光透射色 —— 着色器默认亮绿是长海带标定的，巨藻图集本身是橄榄褐黄，被亮绿一乘实拍读成亮黄绿；⑤ 上方净空判据（见 R120）。摆幅换算以长海带的标定株高为参考量级，透射色与压低系数都按同一参考换算。 |
| SEA-DIVE-R123 | 贴地苔藓的株位必须**完全贴着命中面**：生长方向 == 命中面法线（夹角余弦 ≥ 0.999），法线跟面走、不摆动、根部压暗、四边透明毛边。⚠️ 苔藓**豁免**立生海草的「生长仰角 ≥ 45°」判据 —— 它本来就该平躺，仰角必然接近 0°，拿立生海草的判据去量它就是把正确的东西判红（实测 3 丛墙面苔藓 178 / 180 株被判「偏横」）。苔藓改查「完全贴着面」。苔藓三档 LOD 恒为 2 个三角面（平躺四边形不随距离减面），所以「三档三角面递减」的样本丛必须挑立生海草。 |
| SEA-DIVE-R124 | 沙地苔藓的根必须落在**沙面**上，不是铺装上：沙层浮在铺装之上 0.08–0.29 m（实测中位 0.090 m），而着色器的防 z-fight 抬升近处只有 0.03 m —— 贴在铺装上的苔藓会被沙整片埋掉。实测 4 丛 360 株里 357 株近处被沙埋，表现是「实拍里大片沙斑上没有苔藓，只有沙斑边缘的铺装上有几块」。⚠️ 验收探针查不出这个：它查的是「脚下有没有看得见的沙」（gap ≥ -0.02），苔藓贴着铺装、沙在它头顶 0.09 m 时那一项是绿的。所以必须单独读种植器自记的**实例根位置**（沙地苔藓的根在沙面上而不在株位地面上），并断言「根不低于沙面」。 |
| SEA-DIVE-R125 | 苔藓的验收机位必须**沿株位自己的法线退开**（沙地苔藓从上往下俯拍、屋顶苔藓从正上方、墙面苔藓沿外法线正对墙），不能复用立生海草那套平视机位：苔藓贴在面上、只有 0.5–1.4 m 大，9 m 平视机位被珊瑚 / 墙一挡就只剩一角，实测出现过「整张图是一整面墙」和「机位落在墙背面、拍到墙背与窗洞」两种废图。墙面苔藓取**离丛心最近的那一株**再沿它自己的法线退开，不能取株位重心 —— 墙面丛的株位散布在立面上，重心可能悬在河道 / 空地上。 |

本节对应实现：`godot/src/diving/seaweed_patch.gd`（`kind` 分流 / `_card_mesh()` / `_moss_mesh()` / `_apply_motion()` / `_plant_roots`），着色器 `godot/shaders/seaweed_card.gdshader`（`sway_drop` uniform），图集 `godot/assets/textures/vegetation/{kelp_atlas,moss_atlas}.png` 与生成脚本 `tools/blender/underwater_seaweed/{make_kelp_atlas,make_moss_atlas}.py`，装配 `godot/scenes/underwater/sunroom_region/seaweed_layout.tscn`（41 丛 2486 株），选点探针 `godot/tools/_probe_kelp_sites.gd` / `_probe_kelp_trial.gd`，诊断探针 `godot/tools/_probe_moss_bury.gd`，验收 `godot/tools/_probe_kinds.gd`（`visual-sunroom-seaweed-kinds`）/ `_probe_seaweed_layout.gd`（`visual-sunroom-seaweed-layout`）/ `_probe_wall_visible.gd`（`visual-sunroom-seaweed-wall`）。


## 2026-12-13 家园单鱼、鲸鳐和声贝遗迹

| 编号 | 当前行为 |
| --- | --- |
| SEA-DIVE-R126 | 历史方案，观赏路径限制由 [R139](#dive-scenic-schools) 取消，巨兽投放由 R138 取消。现行规则：六条普通鱼和三只奇异生物各自独立移动、瞄准和结算。景观鱼群只负责表现。 |
| SEA-DIVE-R127 | 泡泡环抓单只，大潮网可以同时收获多条普通鱼。收网时逐条检查距离、遮挡、是否已捕获和是否进入网口，整网一次入包。回声铃用于安抚、打断和解谜。未装备时可安静观察鲸鳐。 |
| SEA-DIVE-R128 | 巨兽为蓝灰背、灰青珊瑚和浅腹的珊瑚鲸鳐。潮冲按预警时的位置结算，横向离开或用铃打断，随后用网和泡泡环配合。月、翼、冠三枚声贝按珍珠数解锁，错序保留进度，背包拒收可重试。 |
| SEA-DIVE-R129 | 三工具与双瓶背包用原角色骨架及手部挂点。渔获和宝箱通过 DiveSession 进入现有库存和八格潜水电包，按资源日去重。地图退出、暂停或自动上浮禁止新交互。 |

## 2026-12-13 原地拾取与潜次补给

| 编号 | 生效行为 |
| --- | --- |
| SEA-DIVE-R130 | 家园命中后停止原地等待，覆盖 R127 的直接入包。击晕 40 秒后苏醒，网住的鱼留在原地。多鱼逐条靠近按 G 拾取。声贝宝箱也需要近取。动画结束时再次校验交互距离、遮挡与目标状态，只有领取成功才记入电包和当日记录。 |
| SEA-DIVE-R131 | C 循环定位补给。每潜次有四处有限供氧点和六个补给箱。G 开箱后 G 取出，H 使用氧气瓶。装备不进入永久库存，不带到海面。耗尽氧气后不能再补氧。 |
| SEA-DIVE-R132 | 按实际碰撞面、下降速度和距离切换收腿、缓冲、停驻及蹬离。无支撑的深度下限不触发落地。拾取、开箱、补氧动作与原游泳骨架配合。 |

## 2026-12-13 潜水界面与点选

| 编号 | 生效行为 |
| --- | --- |
| SEA-DIVE-R133 | 独立潜水地图共用氧气、水深、头灯、背包、暂停和上浮界面。工具与场景标记使用深蓝剪影，电包以单色外形区分物种，选中格使用黄底深蓝剪影。氧气 30% 及以下进入橙色提醒，15% 及以下红色提醒。补充 R95，独立上浮栏以外提供可点的图标操作，不恢复常驻全套文字说明。 |
| SEA-DIVE-R134 | 家园下潜可用鼠标点选工具、声呐、补给和氧气瓶，保留原键盘操作。底部动作随目标和距离变化。远处点渔获或补给标记由潜水控制器规划靠近路线，近处再点或按 G 交互。目标遮挡、距离和领取校验沿用 R130。 |
| SEA-DIVE-R135 | 点击包图标或按 B、Tab 展开电包，Esc 可关闭或暂停。打开面板时停止游动和耗氧并隐藏场景提示。八格展示对应库存，点击图标可看物品和数量。丢弃先选格再二次确认，变更选择、库存变化或关闭电包都会撤销确认。 |

<a id="dive-simple-catch"></a>
## 2026-12-13 游向与家园单次命中

| 编号 | 生效行为 |
| --- | --- |
| SEA-DIVE-R136 | 细化 R76–R81 和 SEA-MOVE-R34、R35。以碰撞后实际游向带动躯干和面罩。手持工具时，斜潜、垂直下潜转平游、上游、横游和急转均连续，不继承上一帧的翻身。对齐视角按 S 仍面朝前倒蹼，点击路线或自动上浮接管后不继续倒游。装备与接触动作不写胶囊位移。 |
| SEA-DIVE-R137 | 家园的九只可捕目标都只需一次有效命中，不要求安抚、破壳或换工具。空手点鱼或对准按 J 默认出泡泡环；点空水仍导航。环、网、铃射程依次为 14、10.5、17 米，出手用时 0.38、0.52、0.34 秒。命中复核视线、射程和资源日。环和铃击晕单只，网住单只或同时网住网口内可达的普通鱼（以普通鱼为主目标，半径 3.6 米，扩网后 5 米）。命中有独立提示音、逐只闪圈和动作：青花鱼摆身、金鳞鲷低头侧翻、拟刺尾鲷翻滚、灯笼兔鱼仰头、螺壳河豚鼓起、极光狮鬃水母收伞。提示和拾取标记避开主体，显示位置与点选一致。按 R130 逐只近取，击晕 40 秒苏醒，网住不自行苏醒。 |
| SEA-DIVE-R138 | 覆盖 R126–R128 的巨兽、连用工具及整网入包规则。家园可捕获目标仅为六条独立普通鱼和三只奇异生物，声呐另含三声贝遗迹。取消家园鲸鳐生成、追踪、潮冲、额外扣氧和奖励；保留组件供其他海域后续使用，本次不在其他地图投放。观赏路径见 R139。回声铃保留声贝解谜，珍珠仍须近取。保留 R129–R135 的装备、八格电包、资源日去重、补给、触地与剪影界面。 |

<a id="dive-scenic-schools"></a>
## 2026-12-14 家园景观鱼群与可捕获单鱼

| 编号 | 生效行为 |
| --- | --- |
| SEA-DIVE-R139 | 取消 R126、R138 对观赏路径的单尾限制。`FishPaths` 保留入水鱼群、分层鱼流、街巷与珊瑚鱼带、屋顶双旋和海龟窗带。沿用 R96、R98、R105、R106、R110、R113、R114 的分群、间距、朝向、净空、主色实拍和分档要求。以日光版取代 R111 的暖色仅限浅层、R112 的常亮补色及早期 160 尾的单路上限：46 路、17 种、442 群共 4,188 尾，按实际水深、日照、遮挡和头灯受光，不用自发光。非循环路段允许在端点淡出。观赏鱼不参与声呐、点选、命中、入网、拾取和存档；R137 的单体判定及大潮网多目标只针对可捕获生物。 |

<a id="dive-surface-icons"></a>
## 2026-12-14 潜水图标与海面一致

| 编号 | 生效行为 |
| --- | --- |
| SEA-DIVE-R140 | 取代 R133 的深蓝剪影和黄底选中格。常态潜水镜、头灯、背包、暂停与家园工具以海面背包为准：同一画布下圆底直径 68、剪影框 42 个逻辑单位，跟随海面缩放，搭配奶油色细内圈和轻投影。工具用青绿底，选中换暖金底；场景交互标记用较小的浅色剪影，电包选中格为青绿底白剪影。常驻圆钮悬停才显示键位和说明，数量、底部当前动作及低氧提示不依赖悬停。只缩图案，不缩按钮和场景标记的点击范围。保留 R133 两档低氧预警及 R134、R135 的键鼠操作、暂停和确认规则。 |

<a id="dive-first-catch"></a>
## 2026-12-14 主泊位首潜与飞鱼渔枪

| 编号 | 生效行为 |
| --- | --- |
| SEA-DIVE-R141 | 取代 R137 的泡泡环入口。每次进入家园海底，第一格默认选中飞鱼渔枪。点鱼或对准按 J 即可捕捉一只，不需蓄力或组合；按 X 可以收起，空手点鱼或按 J 仍可直接出手，点空水保留导航。沿用原第一格的范围、时间、遮挡和资源日判定。角色游动时低持，出手时抬臂，飞出一颗带短尾迹的泡泡后收势。命中反应和近取提示优先于下一条鱼的标记。击晕后原地等待 40 秒，按 R130、R134 游近再取。保留大潮网、回声铃和 R140 的图标比例与点击范围。 |
| SEA-DIVE-R142 | 更新 R137、R138 的生物数量。以正式主泊位交还后下潜的自然视角为准，首屏分散可见一条青花鱼、一条金鳞鲷和一条拟刺尾鲷；它们在固定水域巡游，不跟随玩家刷新。保留原六条普通鱼和三只奇异生物，家园合计九条普通鱼、三只奇异生物，声呐另含三声贝遗迹。三种普通鱼每种每天最多收三条，逐只记录，重复下水不重领。不改 R139 的 46 路观赏鱼群，不增家园 Boss，不改其他地图。 |

<a id="dive-entry-surface-optics-20261216"></a>
## 2026-12-16 入水水面背面与逐层透光

本节承接 R45–R51、R86、R139–R142，专门收口「刚潜入水下时头顶海面发闷」的视觉问题。水面背面继续使用海上真实波场、法线、太阳方向、地图水位和已有光学时钟；不新增 Splash 状态、第二套海水时钟或第二个水雾通道。实现与实测见[入水水面与水下光学开发记录](../../development/2026-12-16_underwater_entry_surface_optics.md)。

| 条款 ID | 设计规则 / 应验证的行为 |
|---|---|
| SEA-DIVE-R143 | 家园与旧海域的潜水海面背面必须从静态青色平面变成可读的浅层水体：共享函数继续采样 `ocean_sample_at()` 与 `large_wave_normals.gb`，在自然第三人称近水平视角下用移动细法线、Snell 透射窗口和波面 facet/fold 产生连续的青绿色透光与局部明暗。近水层按实际相机水深、视线距离、太阳方向和日照强度衰减，背光不铺满屏白色亮带；不改海上波场、船只吃水、地图水位或潜水玩法。 |
| SEA-DIVE-R144 | 家园一次性入水 wake 只消费既有 `elapsed` 和 `dive_entry_progress()`：碰撞解析后的 `_entry_start.xz` 是波纹中心，只有 readiness 已验证且可见入水段开始后才显示，进度到 1 后自然结束且不重播。wake 是表现层输入，不拥有位置、速度、状态机、氧气或第二个时钟；旧海域仍传零值。 |
| SEA-DIVE-R145 | 入水后的水下层次必须连续：唯一 `WaterFogPass` 使用真实水位、真实不透明深度和折射太阳方向，Forward+ 采样 12 步并对浅层近端加稳定抖动与权重；零日照关闭光束和浅层 skylight。水下建筑焦散只改变局部 `ALBEDO`，不以整面 `EMISSION` 造成平面发光；小型漂浮粒子保留既有数量与世界空间运动，仅改善亚像素抗锯齿。 |

### 本轮实现与边界

- 家园海面背面经共享浅层函数补出主浪与短波的连续动态；原有太阳方向高光仍保留为窄窗口，未恢复已否定的虚线、warp 贴膜、无差别白色高光。
- `uw_irradiance_gain()` 与 `uw_depth_light()` 的浅层衰减从 5m 提前到 2m，使 5m→10m 仍能测到逐层减光；深水终值、零日照规则和现有远雾边界不变。
- 本轮专项已实测；同日补录[主泊位至深街的连续实机视频](../../development/2026-12-16_dive_pickup_spacing.md#video)。低端设备、连续长时性能、完整路线人工体验和用户最终美术确认仍未签署。

<a id="pickup-spacing"></a>

## 2026-12-16 海底拾取点分区

| 条款 ID | 设计规则 / 应验证的行为 |
|---|---|
| SEA-DIVE-R146 | 同一独立潜水图内，按水平 X/Z 投影合算所有楼层。与地图轴平行、可任意平移的 16×16 米方区内最多两处，边界计入；任意两处水平直线距离至少 6 米。合算固定与每日收藏品、泥土堆、种子袋、补给箱、氧气裂缝、声贝宝箱及旧图宝箱。每个落点计一次，不按奖励数量或声贝数计；游动生物、玩家抛出或丢弃物不计。固定点通过调整本图摆位达标，不靠隐藏物件；须验证承托和近取，保留原收取键、奖励与交互。分区不改变海面选图网格、建筑、碰撞或通行。每日槽见 [收藏品 R23](../keepsakes/spec.md#pickup-spacing)。 |

## 2026-12-16 · 拾取对象与返航保留清单

| 条款 ID | 现行规则与验收标准 |
|---|---|
| SEA-DIVE-R147 | 水下 G 在下一物理帧只重验提示中的同一件旧物。其他物体漂近不替换目标，已失效、出界或受遮挡不得顺带拿别的。成功合并返航只在缺氧损失后、临时包清空前通知保留清单；抛出、丢弃、遗失和撤销切图不写假带回。 |


## 2026-12-16 · 潮汐通信与第一畦菜

| 条款 ID | 现行规则与验收标准 |
|---|---|
| SEA-DIVE-R148 | 初级、加固、深潜上限为 96、110、225 米，耗氧倍率 1、0.8、0.6，仍受地图限制。按潜次锁定，临时节氧器另计。升级分别扣 16 瓶盖与 1 零件、32 瓶盖与 2 零件。 |
| SEA-DIVE-R149 | 100 米起有深水梭鱼；不足 100 米只在外海 zone5、远海断街 zone4 有鲨鱼。预警 2.4 秒后冲向原位，接触分别扣氧 16、12，冷却 10 秒。 |
| SEA-DIVE-R150 | 复用家园屋顶补给箱，初级可达。C 定位，G 开盖、取临时瓶、采泥，每游戏日一份，满包不耗名额。只有返航保留的实物触发对应信件。 |


## 2026-12-16 · 长海带轻摆与沙面受光一致

| 条款 ID | 现行规则与验收标准 |
|---|---|
| SEA-DIVE-R151 | 家园长海带（`Kind.RIBBON`）的 `sway_speed` 为原标定 0.62 的 0.43 倍（实测 0.2666），摆幅、压低、扭转、网格、株位与互动不变；宽叶巨藻和贴地苔藓维持原节奏（0.62），不得被速度调整连带。 |
| SEA-DIVE-R152 | 家园海底沙面必须接受与同层建筑一致的真实场景光，不再额外叠加一份头灯自发光，也不在头灯命中时改抬反照率。沙面反照率增益、色带及微弱散射按当前深水同层铺装实测重标；沙粒、沙纹、踩痕、扬沙、承托与轮廓保持。共享 `uw_emission` 对其它水下实体的原行为不变。 |

## 家园浅海的漂藻

[实现与验证](../../development/2026-12-19_harbor_life.md)

| 条款 ID | 现行规则与验收 |
|---|---|
| SEA-DIVE-R153 | 在 D4、C4 浅海漂藻上增加三条海虫，深约 11、13、15 米。沿用家园固定材料的距离、遮挡、日耗损、物品、电包和上浮结算。同一处每天只能取得一条。 |

## 2026-12-20 · 在旧码头找海虫

小满想给守巢的海鸟捎三条海虫。初级潜水装备就能在同一层找到三条。以下条款取代 R153 的漂藻位置、数量和交互距离，旧记录保留供存档兼容核对。

| 条款 ID | 现行规则与验收 |
|---|---|
| SEA-DIVE-R154 | 家园海底共六处。旧码头约 51.6 米的海草边有三处，码头和楼房的竖墙各一处，约深 58.6 米、88.6 米，另有一处在约 117.3 米的深水沙床。每处按锚点计入 R146 的间距和密度。海虫沿真实支撑面爬行，腹部贴面，身体分节起伏，细足轮流划动，停下时探头、摆动触须。竖墙沿面移动，沙床贴合沙面高度。 |
| SEA-DIVE-R155 | 稳定游泳时，距离虫身中部不超过 3.6 米且无遮挡，显示「[G] 抓海虫」。按一次 G 直接抓取，无需瞄准、装备工具或等待出手时机。其他固定材料仍为 2.6 米。沿用 R89–R92，每处每日一条 `sea_worm`，满包保留实体和次数。正常返航可在海岛笔记的生活页给小满寄三条，同一委托只能交一次。 |

<a id="far-seas"></a>
## 2026-12-20 · 四方远海与深潜调查（规划）

[远海设计稿](far_seas.md) · [核对与验收计划](../../development/2026-12-20_far_seas.md)

| 条款 ID | 目标与验收要求 |
|---|---|
| SEA-DIVE-R156 | 沿用 R83–85。二级船起可进入新海格，仍检查潜水资格与安全入水。固定原点和 A1–H7，不平移旧图。扩展有符号格索引和四向显式矩形，允许北、西负格并给出唯一离线标识。新图各用自己的浅层入口窗，格内比例和同格避障不变。空格、权限不足、无安全点均留在原海面。 |
| SEA-DIVE-R157 | 南北西东各设三处沿途海域，分别引导辨路、绕行和试缆。三级潜具在任一前哨完成试缆且正常上浮，四张特殊图可配耐压服。只在特殊图覆盖 R94、R148 的深度阶梯与限深，保持真实水深。升降缆双向可控、全程耗气。普通装备和旧图数值不改。 |
| SEA-DIVE-R158 | 沿用 R52、R90–93。一张目的地图内跨楼层、出入舱室、换缆均共用一个会话和电包。上浮可先向下绕行，经打开的门窗与双向缆回到浅层。允许手动接管，失败明确提示，不穿墙。室内与撤离通道不刷危险鱼。拾取按 R146 跨层合算。 |
| SEA-DIVE-R159 | 南线顺铁塔下至约 300 米深的沉默之城，城心大图书馆为穹顶中庭和五层环廊。查目录后航线片、潮时片可任意顺序完成。观测室对齐两片取得潮汐索引。中庭可游，隔墙、门和回程窗真实生效。 |
| SEA-DIVE-R160 | 北线约 500 米海沟中的巨轮以倾斜舞厅连接船首客舱、船尾轮机室和海图室。走纸图与传动轮可先做任一项，合并读取测深记录。船首窗与船尾轴道可从内部开通并复访。 |
| SEA-DIVE-R161 | 西线古籍石板露出海面。约 400 米无人古城主动敲钟才触发古代海怪 Boss。用石柱避冲击、引向石台并按页纹回应。离场停止追击，不叠加梭鱼。首次平息记残篇，西城不作为东沟与家园前置。家园和旧图不增加 Boss。 |
| SEA-DIVE-R162 | 东沟约 500 米首层可先探索。南北两份核心调查正常返航后自动校准深海探测器。在首层启用后才可进入约 1,000 米的海底城市。深海海怪可绕行。接通渡口归航灯并正常返航完成东线。更南随抹香鲸前往南极城市仅作备忘，不登记内容入口。 |
| SEA-DIVE-R163 | 调查由 DiveSession 持有，与电包实物分开。正常返航合并已完成事项，缺氧仅保留已开捷径和已完成分支，未确认的终点、试缆与挑战可重试。原有永久进度不丢，切图失败不写新增进度。沿用 R92、R147 的实物损失与带回通知。 |

<a id="far-seas-fauna"></a>
## 2026-12-20 · 外海奇幻生态与景观巨兽（规划）

[分区造型与出场设计](far_seas.md#ecology)

| 条款 ID | 目标与验收要求 |
|---|---|
| SEA-DIVE-R164 | 从沿途浅水遗址、异常地貌、蜕皮与鱼群分流，到外海完整巨兽，随航程提高奇幻元素的比重。轻度美式卡通，保留可信骨架与运动，以清晰大形、有限蓝灰色系和局部强调色表现。保持家园景观鱼群与原有风格。 |
| SEA-DIVE-R165 | 穹顶鳐、长脊海蛇、负碑兽、帷幕兽沿独立路线游动。靠近、跟随、照灯或使用工具均不攻击、不追逐、不额外扣氧，不参与捕捉、声呐、阻挡、掉落与进度。保留通路、返程视线和玩家镜头控制。 |
| SEA-DIVE-R166 | 用实体对照、缓慢遮光、低沉水声和鱼群让路表达压迫感。遮光需与实际光源对应，景观生物不关灯、不发攻击预警。与 R161、R162 的战斗和巡游威胁分开调度，静音及灰度画面下能辨别危险。 |

## 2026-12-20 · 先给菜搭个家

[跨系统设计](../../systems/garden_to_home.md) · [实施与验收](../../development/2026-12-20_garden_home.md)

| 条款 | 规则与验收要求 |
|---|---|
| SEA-DIVE-R167 | 现有家园屋顶营养箱保持原有点位、次数、奖励与补给操作。只有返航后实际带回的营养泥才能触发阿海旧屋图来信。图纸不额外占电包，不消耗泥，已得小满拓本时不再投递。 |

<a id="ocean-regions"></a>
## 2026-12-20 · 总海域范围与鱼类设计（规划）

[海域总图和分区表](ocean_regions.md)

| 条款 ID | 目标与验收 |
|---|---|
| SEA-DIVE-R168 | 以阳光小屋为中心规划半径 1,500 米的连续海域。家园一片、四个正向各四片、四个斜向各两片。分区无空隙或重复，外沿为设计范围。实际入水仍依 R83–85、R156 登记，同格避障，保留七片原来源。 |
| SEA-DIVE-R169 | 每个分区注明玩法、探索水深和代表生物。可按 80 项鱼竿图鉴查选材。开阔海面物种对应推荐分区，近岸水道和栈桥边物种对应局部环境。保留钓鱼 R17 与现有潜捕、景观鱼群及巨兽的职责。 |

<a id="expedition-kit"></a>
## 2026-12-20 · 远航与随身装备（规划）

[整备与成长设计](../dive/expedition_loadout.md) · [设计核对](../../development/2026-12-20_expedition_kit.md)

| 条款 | 规则与验收 |
|---|---|
| SEA-DIVE-R170 | 替代 R156–157 的统一二级与试缆门槛。按实际船程抵达，基础潜具可探浅水，普通三档仍 96、110、225 米。试缆可略过，配套潜钟额定 520 米、深潜艇额定 1,020 米，载具与游泳共用氧气及返航。 |
| SEA-DIVE-R171 | 更新 R162–163。东沟下段需深潜艇实装探测器。家园材料台架装调或南北调查免费装调，任一途径等效。记录本身不授予能力，离开后可重返。 |
| SEA-DIVE-R172 | 新旅程按实际取得和携带显示至多三个手持位，覆盖 R141 的固定首格。飞鱼渔枪、大潮网、回声铃、脉冲矛、驱离器及拆卸钳各有用途。缺少特定工具只影响对应目标，普通通路和上浮不依赖武器。 |
| SEA-DIVE-R173 | 水下行为分潜捕、手取、观察、危险四类。开甲时脉冲矛才能取松叶蟹、帝王蟹和龙虾。景观不写入库存，按既有电包、日额与实物清单验收。 |

<a id="offshore-whiteboxes"></a>
## 2026-12-20 · 远海白盒与正式下潜入口

[经纬与各图入口窗](whitebox_routes.md) · [整备与成长](expedition_loadout.md) · [实施与验收](../../development/2026-12-20_offshore_whiteboxes.md)

| 条款 | 规则与验收 |
|---|---|
| SEA-DIVE-R174 | 覆盖 R06–07、R83–85、R156、R168 中旧图投放及选图部分。阳光房原图保留 C4–D5 及原世界坐标。旧九图退出正式选图和现行目录，旧存档键保留。离家 300 米内其余位置与 1,500 米外无图。 |
| SEA-DIVE-R175 | 水平半径大于 300 米至 1,500 米按落水点选 24 个扇区。半径归内圈，角度归顺时针开始的一侧。原点与每格 50 米不变，允许有符号格。角度比例决定当地 X，径向比例决定 Z。胶囊复核整段入水，失败回原船，不跨区替换坐标。 |
| SEA-DIVE-R176 | 24 张独立场景各自持有水面、地形、辨向物、地标与碰撞。沿用会话、普通装备限深、氧气、上浮与镜头。远海白盒不挂旧箱、日常收藏和危险鱼。南馆五层、北船多舱、西城祭庭、东沟两层须可单独检查。 |

<a id="sea-grid-framework"></a>
## 2026-12-21 · 经纬大格真实构架与阳光房大格区（规划）

[构架规范与格表](../../development/2026-12-21_sea_grid_framework.md) · [交互构架图](../../../sea-work/far-seas/grid/grid-map.html) · [阳光房大格块](../../../sea-work/far-seas/grid/sunroom-blocks.html)

圆形分区图（`ocean.html`）保留为设计图；真实构架改用 50 米经纬大格。以下条款已接入运行代码与海图；覆盖 R174–R175 的选图判定部分。

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R177 | 海面潜水选图以 50 米经纬大格归属判定：大格与半径 2,200 米圆有交即入图（6,258 格），每格唯一归属 29 区之一，A1–F6 共 36 格固定为家园 H，其余以格心方位角与半径归入各扇区；300 米圆内、A1–F6 外的格心按方位归入该方向第一段海域，外缘超圆心 2,200 米的边界格归入该方位最外段。参考站位格不得与分区错位。 | |
| SEA-DIVE-R178 | 家园真实潜水区为 A1–F6（世界 X,Z ∈ [−150, 150]，300 × 300 米，世界坐标与海面同 X/Z）。海面该 36 格内下潜均进入家园海底同名格，不缩放、不改写落点；其余格按既有投影进入对应外海潜图。现行 C4–D5 四格登记待实现时改为 A1–F6，现有阳光房水下布局保持不动。 |
| SEA-DIVE-R179 | 海上大格与海底大格按同名对齐：海面某格归入某区，其内容出现在该区水下场景的本地同名大格；家园 1:1 同世界坐标，外海 28 区沿用同一 A1 原点与 50 米编号。后续扩充直接在对应本地大格内布置。 |
| SEA-DIVE-R180 | 设计圆形（半径 300 / 800 / 1150 / 1550 / 2200 米与 8 扇区）作玩法、生态与航程叙述；现行运行以 R183–R184 的 29 区半径与海图为准。保留存档键与玩家界面坐标显示，不改海面航行 300 米劝返手感。 |

<a id="outer-rings-2000"></a>
## 2026-12-21 · 外圈海域放大至 2,000 米（已接入）

[构架规范](../../development/2026-12-21_sea_grid_framework.md) · [白盒图纸](whitebox_routes.md)

保留家园 H 半径 300 米不变；外海各环同心放大到外沿 2,000 米，海图、选图、白盒场景同步。

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R181（历史，由 R183–R184 取代） | 海面分区半径改为正向 300 / 800 / 1150 / 1350 / 2000 米、斜向 300 / 1150 / 2000 米，方位角与 25 区名称、鱼种、水深不变；参考站位按环比平移（N1 550、N2 1000、N3 1300、N4 1600；E4 1850、S4 1500、W4 1700；斜向内 700、外 1550 米）。海图 `ocean.html`、`ocean-square.html`、`grid-map.html` 同步重绘为 4 km 范围。 |
| SEA-DIVE-R182（历史，由 R183–R184 取代） | 24 张外海白盒场景随环带水平放大 4/3（X/Z 坐标与截面尺寸，水深和垂直结构高度保持），入口窗投影与航行限界保持比例；家园场景不缩放。船只航程 2000 米，深海巨沟风暴门槛内沿移至 1340 米；`test_offshore_grid`、`test_fleet_nav` 同步新坐标。 |

<a id="outer-rings-2200"></a>
## 2026-12-21 · 外圈再放大至 2,200 米与斜向三段过渡（已接入）

[构架规范](../../development/2026-12-21_sea_grid_framework.md) · [白盒图纸](whitebox_routes.md)

在 R181–R182 基础上把第三圈加宽到 400 米、外沿扩到 2,200 米；四个斜向各新增 1 个中段过渡海域，总分区 29 个，海面、环境、天气与海底白盒同步。

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R183 | 正向半径分界 300 / 800 / 1150 / 1550 / 2200 米；斜向分 300 / 1150 / 1550 / 2200 米三段；正向第三圈宽 400 米。四个斜向中段为 NE2 石笛回廊、SE2 折光长廊、SW2 沙堤浅湾、NW2 锚影峡口，原外段顺延为 NE3 / SE3 / SW3 / NW3。海面 29 区与 50 米大格图、圆图、方图同步。 |
| SEA-DIVE-R184 | 28 张外海白盒（含 4 张新中段）随外沿 2200 米水平放大 22/15，新增中段场景提供过渡地标与浅层辨向构件；入口窗与航行限界保持比例。三级船航程 2200 米，巨沟风暴门槛内沿 1540 米；天气、环境生物和测试同步 29 区。 |

<a id="blueprint-inspiration-dive"></a>
## 2026-12-21 · 海底建筑见闻与取证点（历史规划，已被 12-22 六地域方案替代）

> 本节 R185–R187 为历史方案，现行取证与特殊任务见 [2026-12-22 · 六地域海底遗迹取证与水下特殊任务](#blueprint-cultures-dive)。

[海图地标关联](ocean_regions.md#blueprint-inspiration) · [建筑图纸规则](../building/spec.md#blueprint-inspiration-building) · [任务](../quest/spec.md#blueprint-inspiration-tasks)

本节只登记未来海底取证点，属于规划，未接入正式场景节点、交互提示或玩家摄影入口。现有白盒的地标描述作为落位依据，具体坐标和模型版本须在接入时核对正式场景。

| 条款 ID | 目标规则与验收 |
|---|---|
| SEA-DIVE-R185 | 在 `ocean_regions.md` 列出的关联特殊建筑附近设置稳定灵感目标，包含 `landmark_id`、可拾取残页的 `fragment_id` 与摄影观察的 `photo_id`；同一地标可服务一张或多张图纸，但每个目标只绑定明确的图纸线索。目标随所属潜图加载，不新增潜图路由、深度、耗氧或第二套会话；正式落位前保持规划登记，不把白盒地标文字当作已实现的取证节点。 |
| SEA-DIVE-R186 | 摄影观察沿用 SEA-DIVE-R61/R62/R72：玩家在有效水下观察点拍摄关联地标，记录稳定 `photo_id`、构图摘要、目标可见性与首次日期，图片不含 HUD／圆幕并能异步补挂受控相对引用；图片失败不删除已提交观察。照片只有在目标地标清晰可见且属于该图纸时才可作为木头叔的证据；空拍、遮挡、非关联地标或只看见普通鱼群不算。拾取残页沿用 R90 的 8 格电包、近距 G 交互与容量预检；残页是建筑任务物品，不是收藏品，不参与修复、出货、陈设或首批 20 件纪念品统计。残页按现有上浮与缺氧保留规则处理；正常回岸后由潜水会话发出持有事实，不在水下直接解锁图纸。 |
| SEA-DIVE-R187 | 残页点、观察点与既有宝箱、收藏品、泥土/种子采集、补氧点保持可达与退路，不改变建筑碰撞、通路、鱼类和景观巨兽调度；若属于可拾取落点，接入 R146 水平分区检查，不挤占既有固定点与每日槽。残页与摄影证据不进入 R69 的每日资源配额，不产生第二套货币奖励；重复拍摄同一 `photo_id` 只更新照片摘要／最佳记录，不重复解锁图纸。旧档无见闻目标记录按未发现处理，不影响原有潜水存档字段。 |

<a id="sunroom-seabed-600m"></a>
## 2026-12-22 · 阳光房海底直径 600 米城市规划扩展与邻近色配色

[开发与验收记录](../../development/2026-12-22_sunroom_seabed_600m.md)

| 条款 ID | 规则与验收 |
|---|---|
| SEA-DIVE-R188 | 覆盖 R174/R178 中家园海底范围限制：对齐总海图 H 阳光小屋 离中心半径 300 米（直径 600 米）圆域，dive_grid.gd 对 r <= 300 米全域返回世界坐标 1:1 对齐的 home_seabed，r > 300 米无缝进入八向第一环外海扇区；sunroom_region 的 city_bounds 扩为 Rect2(-300, -300, 600, 600)。内城 r <= 125 米保持 120 米街面下界与收藏品往返耗氧预算，外圈随海床斜坡平滑加深至 150 米，外圈海床与深渊废墟延伸至 163.6 米。 |
| SEA-DIVE-R189 | 保留内城 ExistingModels/SunkenCity 全部 423 处实例、手摆位置与 27 栋可进入室内不动；通过 ExistingModels/OuterCity 由内向外模拟城市规划扩展至直径 600 米：包含紧贴内城外沿的过渡街坊、顺地形坡度延伸的环射街道网、5 条连续跨谷并在外圈断落坍塌的高架桥线、5 处禁建高楼的开阔公共广场与海草礁坪空地，以及向外逐渐稀疏、倾斜沉降直至深海叠合倒塌的废墟带，全部接入 RegionCollision 精确双面三角网格碰撞。 |
| SEA-DIVE-R190 | 沉没建筑共用色板采用海雾蓝—粉岩蓝—浅海青邻近色统一色调并收敛明暗反差与顶点接触压暗，鲜艳色相集中于珊瑚与观赏鱼群；珊瑚礁架、海扇海绵、发光水母、海床草甸、20 米以上宽叶巨藻林及景观鱼群路线同步铺展至直径 600 米外圈，提供实机 2048² 正交顶视图、海图对应总平面图与实机漫游验收视频。 |


<a id="blueprint-cultures-dive"></a>
## 2026-12-22 · 六地域海底遗迹取证与水下特殊任务（规划）

[海图关联](ocean_regions.md#blueprint-cultures) · [建筑规则](../building/spec.md#blueprint-cultures-building) · [任务](../quest/spec.md#blueprint-cultures-tasks) · [设计记录](../../development/2026-12-22_blueprint_cultures.md)

本节为规划，未在正式潜图落位新遗迹模型、观察点、交互或任务分段；取代 12-21 的 R185–R187 首批六图取证（旧条款保留为历史，实施以 R191–R196 为准）。

| 条款 ID | 目标规则与验收 |
|---|---|
| SEA-DIVE-R191 | 六处地域遗迹分别规划在：东北 NE1–NE3 的鸟居遗迹（日本）；西 W1–W4 的柱廊神庙遗迹（希腊）；北 N1–N4 的洋葱顶教堂遗迹（俄罗斯）；南 S4 塔下图书馆内的南太平洋草屋特殊任务；东 E1–E4 的沉船遗迹（船艺）；东 E4 深海巨沟下城与西 W4 无人古城外城的中式门楼/石阙遗迹（中国武侠风貌）。遗迹为规划新建内容，不承诺挪动现有白盒地标或改变既有生存/巨兽规则。 |
| SEA-DIVE-R192 | 四个拍摄取证点（东北鸟居、西侧神庙、北侧教堂、东侧沉船任务证据）各设稳定 `landmark_id` 与摄影观察 `photo_id`；玩家在有效观察点拍摄目标清晰可见的照片，记录构图摘要、目标可见性与首次日期，正常回岸后可作为木头叔解锁依据。空拍、遮挡、错地标、普通鱼群不算。 |
| SEA-DIVE-R193 | 南太平洋草屋走水下特殊任务：在 S4 塔下图书馆（现有五层环廊）嵌入独立任务分段，需按馆内线索完成指定环廊步骤或取得任务凭证；不得绕过馆内现有门墙、层间路线与潮汐索引流程另开捷径，也不新增第二套氧气或地图路由。 |
| SEA-DIVE-R194 | 武侠客栈小楼走水下特殊任务：在东 E4 深海巨沟下城与西 W4 无人古城外城嵌入中式门楼/石阙遗迹，任务分段可跨两处取证或解谜；不得改变既有古城可选 Boss 挑战的主动权与离场规则，也不强制完成 Boss 才给普通主线奖励。 |
| SEA-DIVE-R195 | 遗迹和观察点须与既有宝箱、收藏品、泥土/种子、补氧点、鱼群路线、巨兽与白盒通路保持可达和退路；不挤占每日资源配额或第二份货币；已取得证据重复拍摄只更新摘要不重复解锁。 |
| SEA-DIVE-R196 | 旧 12-21 六图（回音石亭等）对应的残页/照片灵感点不再作为现行规划取证点；如旧档未来存在相关记录按历史保留，不迁移成地域蓝图。当前无新场景节点、模型或资产，均属规划。 |

<a id="coastal-city"></a>

## 2026-12-27 · 四向近海的沉没街区

| 条款 | 设计约定 |
|---|---|
| SEA-DIVE-R197 | W1 石刻滩以现代滨海公园接沉降大道，三件石页雕塑指向美术馆架空层。保留球场、住宅和人行步道。 |
| SEA-DIVE-R198 | S1 钟楼街将同刻的钟设在轻轨站与图书馆还书口，经空中连廊和下沉广场连接。 |
| SEA-DIVE-R199 | E1 双音礁在高架下用单环与双环管珊瑚、一次与两次发光指向双峰标牌。 |
| SEA-DIVE-R200 | N1 浮箱湾以编号浮箱标示下潜方向，经缺口游进登船廊和轮渡客舱，船尾舷窗外可见锚链。 |

本次只落地场景和游线。海图投影、深度上限、潜水控制、氧气、任务与存档接口保持原约定。

<a id="coastal-lod"></a>

## 2026-12-27 · 近海四区水下精修与分级模型

| 条款 | 设计约定 |
|---|---|
| SEA-DIVE-R201 | 近海四区各设置七条景观鱼路线。观察主入口、地标和游线时，抽查鱼群间距与建筑穿插。 |
| SEA-DIVE-R202 | 建筑随相机距离切换三级模型，门洞、主通路与物理碰撞保持一致。 |

<a id="underwater-optics"></a>

## 2026-12-28 · 独立潜水关卡水深与光影

[制作标准](../../standards/underwater-lighting.md) · [四区实测](../../development/2026-12-28_underwater_optics.md)

| 条款 | 设计约定 |
|---|---|
| SEA-DIVE-R203 | 正式独立潜水区按本区水位计算观察水深与物体水深，沿用阳光房接收的海面太阳、波场和法线。主光与阴影共用同一曲线，水雾只合成一次。允许局部色相差异，禁止为单区增加恒亮补光。 |
| SEA-DIVE-R204 | 按同日照和同观察条件逐区核对 5、25、50 米与连续下潜，再对照弱光、零日照、头灯、遮挡、模型换档及换区。最深可达点不足 50 米时记录实际测点。 |

<a id="coastal-reef-reuse"></a>

## 2026-12-28 · 近海四区复用阳光房海底生态

[植被标准](../../standards/植被视效制作规范.md#coastal-reef-reuse) · [四区实测](../../development/2026-12-28_coastal_reef_reuse.md)

| 条款 | 设计约定 |
|---|---|
| SEA-DIVE-R205 | W1、S1、E1、N1 按本区水位和实体表面布置阳光房生态，保留原游线和景观鱼。巨藻留出通行空间，低矮植被沿街布置，附着物贴合墙面。 |

<a id="subsea-workflow"></a>
## 2026-12-29 · 独立潜水关卡逐区交付

[海底场景制作流程](../../standards/海底场景制作流程.md) · [建筑标准](../asset/spec.md#subsea-damage)

| 条款 | 设计约定 |
|---|---|
| SEA-DIVE-R206 | 一区一份工作单。从海图和选案核对入口、深度、装备、游线、主景与通用楼，再验破损、分级、导入、光影和生态。实际往返、景观表现、可交互对象和可结算收获分开记录。要求采集时逐项验点位、真实获取、满包失败、上浮、再入、换日与存读。未做、未测及不适用分列。交付顶视、45° 解析图和水下实录。 |

<a id="coastal-waterlife"></a>

## 2026-12-29 · 近海水下气泡、浮游生物与悬沙

[场景制作流程](../../standards/海底场景制作流程.md#water-effects) · [环境表现](../ambient/spec.md#coastal-waterlife)

| 条款 | 设计约定 |
|---|---|
| SEA-DIVE-R207 | W1、S1、E1、N1 按本区实际水位、视点水深和阳光房的日照、雾衰减布置水下粒子。气泡从实物或海床升起，检查完整上升空间。水面以上和关卡解析视图隐藏，切图释放。保留原有鱼路、入口、游线与提示的可读性。景观不产生碰撞、供氧、采集、伤害或谜题事件。 |

<a id="reef-spacing"></a>

## 2026-12-29 · 海草与珊瑚分片留白

[植被规范](../../standards/植被视效制作规范.md#reef-spacing) · [四区实测](../../development/2026-12-29_garden_spacing.md)

| 条款 | 设计约定 |
|---|---|
| SEA-DIVE-R208 | 海草沿坡岸成带，珊瑚依礁台成群，中间露出连续底面。小花坛和窄台只放其中一类。合查旧场景和动态种植，在顶视、近景、侧游和回望中检查完整摆动及视线。 |

<a id="road-collapse"></a>

## 2026-12-30 · 近海断路与斜搭废墟

[制作与验收](../../standards/海底场景制作流程.md#road-collapse) · [实测记录](../../development/2026-12-30_road_falls.md)

| 条款 | 设计约定 |
|---|---|
| SEA-DIVE-R209 | 道路塌陷要切开路面和对应路基，在长短不同的完整路段间布置。保留原限深与主游线。逐处查坑底、斜板、断边碰撞及上下净空，复查植被与鱼路。 |

<a id="road-shallows"></a>

## 2026-12-30 · 道路浅沉降与支承

[制作与验收](../../standards/海底场景制作流程.md#road-collapse) · [四区实测](../../development/2026-12-30_road_shallows.md)

| 条款 | 设计约定 |
|---|---|
| SEA-DIVE-R210 | 道路塌陷先核查地图用途。景观宽大浅陷，四区本版采用 0.45–1.20 米，从邻接完好路面起算。仅在明确要求下潜入口或分层通路时使用深坑，另验进入、返程、余氧和安全退出。 |

<a id="road-debris"></a>

## 2026-12-30 · 海底残块分组与留白

[制作与验收](../../standards/海底场景制作流程.md#debris) · [四区复核](../../development/2026-12-30_road_debris.md)

| 条款 | 设计约定 |
|---|---|
| SEA-DIVE-R211 | 每处突出一个破口，倒塌方向明确，主游线和交互周围保持留白。四区景观断口保留包含中心线且贯穿全长的空带，宽度至少为断口宽度的 20%。从顶视、45° 和贴地视角复查，杂乱或遮挡时删减后复拍。 |
