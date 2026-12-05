# SEA-SAVE · 存档与恢复

2026-10-29 移动框架适配：SEA-SAVE-R08的“吸附当前地面”按已保存XYZ选择0.5m内最近表面，再吸附该表面，不再只按XZ首个地面覆盖Y。game.player原XYZ、version4、模块恢复顺序和坏档事务保留，不新增必填字段。动态平台候选布局仍由BuildingWorld校验。见[本轮交付](../../development/2026-10-29_character_physics_framework.md)。

[主文档中控](../../../GDD_V1.0.md#sea-save) · [本功能账本](ledger.md)

设计修订：r1（2026-10-23 工程拆分，未更改玩法数值）。所属系统：基础。
范围来源：主文档保留的全局设计、拆分前文档与当前代码核对；下面明确区分目标与实现边界。

## 功能目的与边界

正式或规划入口：F5、F9、自动存档及启动读档。

本功能以这一玩家行为或工程交付闭环为管理粒度，内部操作作为设计条款逐项承接；不按脚本数量拆功能。跨功能前置和关系由主文档本行统一维护。

## 设计条款与验收标准

| 条款 ID | 目标规则 / 应验证的行为 |
|---|---|
| SEA-SAVE-R01 | 写入采用临时文件校验后替换；新版本档拒绝，旧档按版本迁移。 |
| SEA-SAVE-R02 | 冷却保存相对剩余时间；模块恢复应全量复位，未知内容 ID 容错。 |
| SEA-SAVE-R03 | 潜水或收线中拒绝不完整快照；测试在 Autoload 前隔离存档目录。 |
| SEA-SAVE-R04 | 恢复不能长期依赖 UI 或主场景的私有字段，应通过各功能恢复接口交接。 |
| SEA-SAVE-R05 | 版本2缺少模块或必填字段拒绝；旧版仅经明确迁移补默认值。写入与恢复先校验结构和世界位置；失败不改变状态，不覆盖有效备份。 |
| SEA-SAVE-R06 | 完整校验嵌套记录和直接恢复版本；恢复期间屏蔽中间事件及写盘，完成后发布统一通知；仅有未来版本备份也受保护。 |
| SEA-SAVE-R07 | 根快照升级v3，economy.daily_loop必填，含货箱、晨次和收据；v0-v2明确迁移为空箱并对齐当前日历。v3缺失/截断字段、未来晨次拒绝；结算与恢复期间拒绝中间快照写盘。 |

| SEA-SAVE-R08 | 种植格ID、coins ID及货箱快照不因摆位/显示名变化而改动；初始六格首次存档显式登记，旧档缺空格仅补空，已有作物/水分/生长/续茬不重置。合法旧岸上位置恢复时吸附当前地面高度，平台升高后不得埋入木板。07:00结算后的快照可正常写读且不重复付款。 |

## 所有者、接口与数据

状态/交付所有者：**SaveGame / SnapshotRegistry / 各模块快照**。正式代码和资源入口：

- [godot/src/save](../../../godot/src/save)

读取上述所有者的公开查询，修改通过其命令或交互入口；事件由拥有该状态的对象发出。具体公开方法、信号和持久化字段见本账本的接口清单。原有稳定 ContentID、场景 ID 和存档键保持不变，重命名须另做迁移。

共享资源的所有权以被依赖功能为准。本功能引用它们，不复制背包数值、资产记录或其他功能规则。规划中的接口尚无实现时必须先补契约再编码。

## 当前实现与待完成边界

SaveGame 仅依赖 host.save_registry；版本2全模块先验证后恢复，启动读默认档，损坏回退上个有效备份，未来版本保护不覆盖。真实断电、磁盘故障及发行平台文件系统尚未实测。

2026-10-27 接口：encode / write / read / decode / restore；SnapshotRegistry.register / capture / validate / restore / clear；restored；ok/reason/recovered/future 结果。

详细所有权、状态转换与扩展方法见 [模块接口约定](../../architecture/module_contracts.md)；实测范围见 [框架交付记录](../../development/2026-10-27_modular_framework.md)。原目标中尚未实现的内容保持登记，不因架构拆分自动升级完成度。

## 验收入口

通过主文档定位本功能后执行账本列出的检查。正常、拒绝、取消/重复、存档恢复均按适用范围记录；真实渲染、听验和设备项单列。本次使用统一 runner 的隔离存档项目，不能直接拿玩家存档做测试。

## 来源与交付记录

- [拆分前完整主文档](../../archive/pre_split_20261023/GDD_V1.0.md)
- [拆分前功能计划](../../archive/pre_split_20261023/功能重做计划.md)
- [本次工程拆分记录](../../development/2026-10-23_feature_split.md)

## 2026-10-27 查询与恢复边界补强

SnapshotRegistry.event_sources、is_restoring 与 restored；结构/语义坏档、未来备份、事件观察一致性与重入存盘专项通过。

[本轮实测记录](../../development/2026-10-27_framework_boundary_hardening.md)。

## 2026-10-27 当前最小循环与开始画面

本节及本轮修改条款优先于下方保留的历史范围。默认发布配置只开放家园生活循环；旧全功能验证须显式 `--full-world`，不能代替最小版本验收。接口、迁移及实测见[交付记录](../../development/2026-10-27_minimum_loop_and_title.md)。

## 2026-10-27 场景点击经营循环

最新规则见本轮新增条款；07:00结算和瓶盖命名优先于历史引用。[交付与实测](../../development/2026-10-27_plot_shipping_loop.md)。

## 2026-10-28 补充契约

| 条款 ID | 规则 |
|---|---|
| SEA-SAVE-R09 | 睡眠过渡busy查询阻止保存；醒来06:00的time/game/cargo状态可往返，07:00不提前或重复收货。 |

## 2026-10-29 家园建造接入

| 条款 ID | 规则 |
|---|---|
| SEA-SAVE-R10 | 根快照v4的building版本1保留；删除54实例上限，完整校验全部板后再校验摆件支撑/重叠，允许搬移后引用后创建的板。布局4MiB/整档8MiB技术预算在建造扣费前检查，包含未完工摆件未来Farm记录。动态登陆ID与远处船/角色位置有效恢复，旧板边站位校验后就近移入安全地面；坏档不改现场，不重复收费，不离线推进 |

[交付与实测](../../development/2026-10-28_building_delivery.md)。

## 2026-10-30 海域资源日历扩展

| 条款 ID | 规则 |
|---|---|
| SEA-SAVE-R11 | v4保持，pickups新增可选ocean版本1及实体slot，保留资源日次、游戏小时截止时间和已采集槽位；旧无ocean记录显式迁移，不按离线时间补货。当前记录出现ocean就必须完整且类型正确：拒绝负/超长冷却、未来水位线、重复/已耗尽的活槽位、混入旧秒计时；全部在恢复前校验，失败不改变现场。实体坐标接受当前远海位置，活跃实体上限按九格预算校验。 |

[本轮存读与迁移证据](../../development/2026-10-30_ocean_pickups.md)。

## 2026-11-02 浮木数量与补货代次

| 条款 ID | 规则 |
|---|---|
| SEA-SAVE-R12 | 根快照v4和ocean版本1保持。planks实体新增可选wood_amount，只接受整数2–3／7–9／12–16，旧缺失按原3处理；其他漂流物不得携带该字段。ocean新增可选harvested（木槽位→正整数补货代次）及wood_yields（含已卸载槽位的当前数量），07:00清空，收取时只递增对应木槽代次、清掉其数量，截止后重新抽取。拒绝非法数量/类型/槽位、数量与实体不一致、已采槽位仍缓存数量；校验在恢复前，失败不改现场。旧无扩展字段正常迁移，保留库存和截止时间，已有3根浮木回访不重抽；离线不推进。 |

[设计与实测](../../development/2026-11-02_wood_bundles.md)。

## 2026-11-02 建造坐标兼容

| 条款 ID | 规则 |
|---|---|
| SEA-SAVE-R13 | 根快照v4、building版本1保持；新贴边木板可带布尔`positioned=true`，其`px/pz`是有限实际坐标，仍保存稳定ID与剩余工期。旧缺省或false木板继续按原整数`x/z`恢复，不根据旧`px/pz=0`改动位置；原浮台/摆件不挪位。布局校验、模型、行走、船阻挡、登陆和回收统一使用同一实际矩形；拒绝非法标记、重叠、无支撑与孤儿作物，失败保持现场。旧档恢复不重新收费，不丢失作物；混合坐标布局经正式写盘/读盘/注册表恢复验证。 |

[原因与当前实测](../../development/2026-11-02_building_save_compatibility.md)。

## 2026-11-02 渔场地面随候选升级状态校验

| 条款 ID | 规则与验收 |
|---|---|
| SEA-SAVE-R15 | 存档v4与可选economy.fishery保持（本次产鱼扩展见R16），不新增模型字段。整档验证时按候选unlocked查询渔场岸坪与围网水域，不以当前世界显隐误拒绝/放行另一状态的角色或船。恢复economy后、角色复位前先建立对应支持面；原升级旧档在旧支持域内但落入新岸边/陈设的点就近移入新岸坪。无fishery字段恢复为旧木板；不重复扣料、创建模型或产出物品；坏水域位置恢复前拒绝。 |

[存读与实测](../../development/2026-11-02_wild_fishery.md)。

## 2026-11-02 重置存档

| 条款 ID | 规则 |
|---|---|
| SEA-SAVE-R14 | 暂停菜单提供「重新开始（重置存档）」，走独立确认页，默认焦点在「再想一想」上（Enter 连按不会误触）。重置=**归档 + 回开局 + 立刻写新档**三步，顺序不可换：①主档与 `.bak` 一起改名归档为 `<槽位名>_pre_reset-<时间戳>.json`，不删除、不占用 `.bak` 回滚位，归档失败则整件事取消并回滚已挪动的文件；②用注册表装配时抓下的 `defaults()` 走同一条 `SnapshotRegistry.restore()` 回开局，不用「重载场景」代替（Economy / GameState 是 Autoload，重载主场景不会重建）；③立刻写一份开局档，否则重置完退出、下次启动又读回旧进度。重置须自行撤掉读档失败留下的 `_save_protected` 与自动存档暂停。旧进度必须仍能用同一个 `SaveGame.read()` 打开；内存回开局或归档任一失败时不清空现场。潜水与结算/过场期间拒绝。 |

[交付与实测](../../development/2026-11-02_save_reset.md)。

| SEA-SAVE-R16 | economy.fishery v2保存unlocked/pending/observed_hour/next_hour，根存档仍为v4；v1和无功能记录按兼容规则恢复，已升级旧档从恢复时刻开新周期且无补发。类型、0–24容量、下一周期范围和与唯一世界时钟的一致性在恢复前校验；截断/坏档不修改任何现场。恢复后同钟点不重复产鱼或收获。 |

## 2026-11-02 新旅程与角色档案

| 条款 ID | 规则 |
|---|---|
| SEA-SAVE-R17 | 根快照v4可选profile版本1；decode与直接restore在缺失时明确迁移为completed=true默认旅人，存在但截断/类型错误/不支持版本则拒绝。独立注册表参与全模块先验后恢复，角色档案、DIY引用与整局原子写入；取消不写盘、写失败保留可重试草稿。重置默认档案为未完成，旧档案随原重置归档保留。 |
| SEA-SAVE-R18 | 根v4 `building` 版本1与既有必填schema保持不变；2.8m旧结构与5.086335m实际平面可在同一布局混合保存/恢复。旧档原数据、旧deck/结构定义ID、尺寸与坐标无需迁移，不因新5m recipe改写；新增可选定义由目录识别。校验失败必须在恢复/写盘前拒绝且不改变现场、不覆盖有效备份、不重复收费。已由`building-save-compat`37/0及`save-protection`通过验证。 |

## 2026-11-07 多潜水地图进度兼容与写盘门禁

| 条款 ID | 规则与验收 |
|---|---|
| SEA-SAVE-R19 | 根快照仍v4，原键 `dive` 仍为 `{found:int[],opened:int[]}`，不换key、不增加map_id等必填扩展。SnapshotRegistry注册稳定DiveSession为唯一潜水快照所有者；zone1原ID 0..4不动，其余来源固定百位100..800加各自局部子集，全局唯一，不重编号；未知ID在会话保存/未加载地图往返时保留。from_dict先清空全局进度再全量应用，读旧档不能叠加现场其它地图进度；地图返回只合并当前图增量，不重发已开启奖励。潜水active或switching均由registry.busy_query拒绝capture/restore及直接SaveGame.write，不能仅在F5/UI拦截；上浮恢复同一Main后才允许正常写盘，切图不是读档。氧气、冷却、中途动作及当前map_id不新增持久字段，读档仍恢复稳定海面。 |

本条对 `dive` 的未知ID保留约束优先于历史通用“按内容表过滤”描述，不改变其他模块策略。功能仍 `partial`；旧v4/多图隔离/未知ID/全量覆盖/磁盘往返与直接写盘拒绝的运行证据 pending，待父线程补充。[完整机制与验证表](../../development/2026-11-07_dive_map_switch.md)。

## 2026-11-14 B2 现行澄清（覆盖旧阶段，不新增编号）

- **SEA-SAVE-R14现行覆盖**：旧“先改名归档→恢复→普通写盘且顺序不可换”仅为11-02历史。正式重置改为prepare staging并读回校验→持久化intent→复制并SHA校验主档/bak原字节为唯一归档→Registry apply defaults→按实际restored完成态再次stage并更新intent→replace主槽及移除原槽旧bak→commit→清理。独立确认与默认取消焦点不变；不以重载场景重置Autoload，不把旧archive辅助API误认为现行reset流程。
- 失败恢复：apply失败由Registry回滚且不发restored；apply后磁盘失败由reset恢复前持久态与可选非持久runtime memento。磁盘未提交intent回滚旧字节，已提交校验新主档/归档后收尾；坏intent/缺恢复来源保留证据并拒绝普通写入，报告rollback_ok/recovery_required。启动即便只有pending intent且无主档/bak也进入read_recoverable；空槽恢复有明确defaults路径。
- 存储边界为单进程单写者、同文件系统rename；没有跨进程锁或设备断电承诺。flush/读回/SHA校验不是目录fsync，进程SIGKILL测试不代表真实断电、磁盘满或所有平台文件系统可靠。
- R01/R05/R14的失败保护与自动保存意愿分离：启动失败仅暂时保护槽位并冻结倒计时；成功显式load/reset只撤临时保护并接管成功target为当前槽，不能自动覆回原坏槽；不得开启用户/nosave/capture/测试明确禁用的_autosave_on。
- R05/R06：decode与公开restore复用缺room等可选模块迁移（S10在B1已实现，本批复用）；存在但截断的模块仍拒绝，Registry保持严格。apply可为旧void、bool或含bool ok的字典；显式失败整件回滚、恢复原信号屏蔽状态且不发restored，回滚自身失败不得伪报成功。可选capture_runtime/restore_runtime只服务同进程失败恢复，不入wire/schema，成功restore清理旧会话。业务busy覆盖库存/跨owner结算，拒绝中间capture/write/restore。
- R04/R06：成功恢复后主动刷新鸟群、光照天气、雨层与日历纯消费者，不靠重播clock/weather业务事件。既有晨次/产鱼由各owner水位线维护，不能另建结算真值。

根v4和现行模块字段不变；逻辑实证、旧保护断言exit1、视觉/跨进程/最终门禁占位见[B2主记录](../../development/2026-11-13_engine_deep_audit.md#b2-业务事务与空间修复最终回填2026-11-14)，不升级verified。

## 2026-11-14 潜水远征、照片与采集存读（设计规划，planned）

承接 [3–5分钟潜水主方案](../dive/underwater_experience_plan.md)、[SEA-DIVE-R52–R75](../dive/underwater_experience_plan.md#4-r52r75-设计条款) 与 [本轮开发记录](../../development/2026-11-14_underwater_experience_plan.md)。以下只扩展可选 `dive.expedition`，当前 root v4、既有 `dive:{found:int[],opened:int[]}` wire 与登记头均不改；实现和运行状态均为 planned/pending。

| 条款 ID | 目标规则 / 应验证的行为 |
|---|---|
| SEA-SAVE-R20 | **planned**：当前 root v4 与 wire 本轮不改；未来在现有 `dive` 下增加可选 `expedition={version:1,resource_epoch,consumed:稳定字符串ID[],daily_yield:物品计数,photos:稳定photo_id最佳构图/首次日期/可选本地图片相对引用记录[]}`，`DiveSession` 为唯一 durable owner。仅缺整个 expedition 时明确迁移为空；存在 version1 必须严格校验 version/resource_epoch/consumed/daily_yield/photos 及照片记录全部必填字段，拒绝缺字段、类型错误、未来版本/晨次、重复ID、非法计数和路径遍历，不能将损坏 consumed 补空刷资源。未知稳定ID与原 found/opened 未知整数宝箱ID均保留；失败不改现场、不覆盖有效备份。刷新和全图新增资源日配额按注入 WorldClock 的 **07:00 epoch**，潜水海面钟停、重入不刷新；配额为wood2/rope1/parts1/glass1/pearl1、fish2，与23旧宝箱opened奖励分账。照片摘要只存目标几何/可见性指标（雾影响可见度），JSON不存雾颜色/渲染资源、二进制或绝对路径，也不存位置/Air/中途动作；图片本身保留雾/光线/可选镜片效果但排除HUD/圆幕。 |
| SEA-SAVE-R21 | **planned**：区分 save busy 与 content busy：active/switching/transition_frozen 禁止 capture/write/restore，不禁止稳定swim的内存观察/奖励；活动必须active且swim且非switching/frozen，使用独立content_busy及单次token锁。先预检整份capacity/稳定ID/token/epoch/配额→无await同线程提交Inventory库存+Session耗尽/日配额/观察→最终广播，失败回滚，满包/重复/过期不消耗目标；Inventory唯一物品写者。现有add_all内部先广播会造成外部观察不一致，未来须扩展现事务的抑制/延后广播和回滚入口，不能宣称已具备跨owner原子性。请求出水取消活动token；照片异步的切换/取消/过期回调不得回写已卸载会话，已提交内存观察不丢，文件成功且Session归属校验有效后才挂相对引用。每次返回同Main、所有busy解锁后仅请求既有SaveGame.write一次，并尊重禁存/nosave/坏档保护/保存意愿；写盘失败不重发奖励、不撤销内存资源，只提示重试。迟到有效图片引用只挂内存待下次普通save，不逐图强写；缺图仍保观察，不承诺图片文件与JSON跨文件原子提交。 |

本轮委派写作阶段未运行 checker、Godot 或 sync；主线程最终checker/sync静态结果见[开发记录](../../development/2026-11-14_underwater_experience_plan.md)。不把B2历史PASS或本次静态核对外推为R20/R21运行通过。

### 2026-11-14 本轮口径收口与委派边界

R20/R21及对应潜水24条仍为 `planned/pending`，首版产品选择已由主方案锁定，余项为实现实测而非待用户决策。缺整个模块的迁移与已有version1的损坏拒绝分开验证，内容提交与save busy分开验证；跨owner广播一致性与回滚须未来实现，不借历史事务PASS代签。本次仅修订本轮规划、末尾补充并做四文件diff-check/条款对应静态核对，不改历史、登记头、代码或主方案。

### 2026-11-14 P1协议实现状态（不升级条款）

当前工作区已将本规划的一部分落到代码，但本节只做实施状态追加，不把条款改成 verified：

1. `DiveSession` 已成为 `dive.expedition` 的唯一运行时/持久化 owner，包含 version1、resource_epoch、consumed、daily_yield、photos；缺整个模块迁移为空，已有模块按严格结构与语义校验拒绝损坏数据。
2. `SaveSchema` 已识别可选 expedition，Main 注册表和跨模块校验使用候选存档时钟；07:00 epoch 与照片日期不读取现场恢复前时钟。
3. Inventory 已提供静默预留、最终广播、回滚三段式端口，Session 只有在 token、目标动作/地图归属、配额和容量均通过后才提交固定奖励；旧 `found/opened` 与旧宝箱奖励链路不改。
4. 协议级照片记录已限制为稳定摘要、最佳分数、首次日期与受控相对引用；实际图片异步生成/验证/迟到回调仍未接入。

当前证据为 `dive-maps` 873/0、`b2-pickup-transactions` 191/0、`save-seed` exit0、`save-corrupt-seed` exit0、`save-protection` exit0、`framework-integration` 52/0。真实地图目标、UI、跨07:00多潜路线、返回单次保存意愿、图片文件链路及全套R20/R21验收仍为 planned/pending。

## 2026-11-19 最小入口不读写旧存档

| 条款 ID | 规则与验收 |
|---|---|
| SEA-SAVE-R22 | 默认最小入口不注册旧存档模块或 UI，不读写旧档，坡脚复位只是临时角色状态。旧入口保留原路径、槽和存读规则；外部备份及所有验证均使用隔离用户目录。 |

[开发与证据](../../development/2026-11-19_minimal_main.md)。

## 2026-11-21 正式海面位置存读

| 条款 ID | 规则与验收 |
|---|---|
| SEA-SAVE-R23 | 存档沿用现有字段。正式船位置检查船壳净空，岸上位置检查实体支撑。加载前先等待场景碰撞生效，尚未装配的建造与升级状态使用候选布局校验。 |

## 2026-11-23 制造区泊位兼容

| 条款 ID | 规则与验收 |
|---|---|
| SEA-SAVE-R24 | 起始结构由场景持有，自建码头使用已有建造记录。旧边缘泊位 ID 在读档时映射到初始泊位。连通平台上的角色保留站位，船回到初始泊位。停在孤立旧平台上的角色恢复到旧档船只。 |

## 2026-11-23 起始种植区与四轮胎护舷

| 条款 ID | 规则与验收 |
|---|---|
| SEA-SAVE-R25 | 培养土随布局只初始化一次，拆卸结果跨存读保持；旧档既有组件保留原位置。在旧起始木台已撤去的站位，角色随起始区平移，旧初始泊船位迁入新版泊位。 |

## 2026-11-23 培养土贴边排列

| 条款 ID | 规则与验收 |
|---|---|
| SEA-SAVE-R26 | 旧档仍在原默认位置的初始培养土在目标区空闲时迁入贴边布局，保留培养土 ID、作物与浇水状态。手动移动、拆除和占用目标区的摆位继续按存档恢复。 |

## 2026-11-24 小镇早期试装存档

| 条款 ID | 规则与验收 |
|---|---|
| SEA-SAVE-R27 | 原 `town` 存档使用隧道楼层区01泊位时，迁到设施自身区块并按原位置验收船位及角色落脚。使用旧小镇西码头的岸上档从存档船位恢复到船上，由起始区承接旧区块 ID。 |

## 2026-12-04 设施位移后的世界姿态修复

| 条款 ID | 规则与验收 |
|---|---|
| SEA-SAVE-R28 | 主场景手工搬动设施后，旧档保存的角色站位可能落在已不存在的地面上。整档校验只对 `Saved player is outside walkable ground`（角色不在可行走面）和 `Saved boat intersects a structure`（船壳与结构相交）两类错误开放宿主修复：在同 `zone` 的现存泊位中优先取原 `landing`，该泊位自身不安全时取同区第一个真正可站立/可停船的泊位；角色落到 `landStand`，船随同一次迁移停到同一 `boatPark`，其余模块与进度原样保留。修复后仍执行完整注册表校验，其他结构/语义错误不得借此放行；成功后立即把修复姿态写回槽位（旧文件轮换为 `.bak`），下一次普通写盘不再把可修复的旧文件当坏档拒绝。 |
| SEA-SAVE-R29 | v4 之前的迁移把 `building` 置为空快照时，必须同时丢弃 `economy.farm.plots` 中的 `dynamic/*` 格——这些格的宿主建造件在旧版本中不存在。普通种植格原样保留，不能把旧档判成孤儿作物。 |

R28 的修复范围只覆盖「场景改动导致姿态失效」，不覆盖缺模块、坏字段、未来版本或主备均损坏；这些仍按 R05/R06 拒绝并保护原档。修复结果通过 `repaired` / `repair_note` 报告给界面，失败不改变现场。

## 2026-12-05 咖啡屋落座存读

| 条款 ID | 规则与验收 |
|---|---|
| SEA-SAVE-R30 | 岸上就座与咖啡师对白只属即时会话，不新增存档字段。保存时由角色控制器查询有实体承托和胶囊净空的起身点，写入原 `game.player` 站立姿态而不让实时角色起身；没有安全落点就拒绝写盘。成功恢复原 v4 快照时清除坐席和对白并恢复站姿，失败读档不清现场坐姿。保留原七人 `npc` 快照和其他模块字段。 |
