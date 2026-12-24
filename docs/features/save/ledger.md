# SEA-SAVE · 存档与恢复 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-save) · [功能文档](spec.md)

## 登记头

以下为本功能状态的唯一编辑源；主文档状态摘要与机器索引由工具读取本页汇总。`partial` 不代表失败，`planned` 不代表已有实现。

```json
{
  "feature_id": "SEA-SAVE",
  "status": "partial",
  "owner": "SaveGame / SnapshotRegistry / 各模块快照",
  "code_paths": [
    "godot/src/save"
  ],
  "verification": [
    "season-festivals",
    "canopy", "grove-season",
    "first-days",
    "return-ticket",
    "onboarding",
    "management",
    "framework-modules",
    "framework-integration",
    "save-protection",
    "save-boundaries",
    "building-save-compat",
    "visual-building-save-compat",
    "minimum-loop",
    "visual-plot-shipping",
    "sleep-cycle",
    "wood-bundles",
    "save-reset",
    "visual-save-reset",
    "fishery-environment",
    "visual-fishery-environment",
    "coffehouse-gameplay"
  ]
}
```

## 设计承接与实施条目

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-SAVE-R01 | tmp读回、有效备份、旧版迁移/未来版保护；跨进程专项通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-SAVE-R02 | 全量模块恢复/相对冷却，旧内容按所属模块过滤；selftest与拾取恢复通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-SAVE-R03 | 潜水/收线拒绝中途档；Autoload前隔离，selftest/runner通过 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-SAVE-R04 | SaveGame只访问注册表；恢复与UI刷新经公开适配接口 | [2026-10-27实测](../../development/2026-10-27_modular_framework.md) |
| SEA-SAVE-R05 | 已实现并专项核验 | [框架交付记录](../../development/2026-10-27_modular_framework.md)；[模块接口约定](../../architecture/module_contracts.md) |
| SEA-SAVE-R06 | 已实现并专项核验 | [边界补强记录](../../development/2026-10-27_framework_boundary_hardening.md) |
| SEA-SAVE-R07 | 本轮实现；正式最小范围与独立专项验证 | [本轮交付](../../development/2026-10-27_minimum_loop_and_title.md) |
| SEA-SAVE-R08 | 已实现，场景点击与存读专项验证 | [本轮证据](../../development/2026-10-27_plot_shipping_loop.md) |

## 2026-10-30 海域日历与冷却存读

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-SAVE-R11 | 已实现；v4可选ocean扩展，远处资源/截止时间磁盘往返、旧缺失数量迁移、负冷却和坏槽位恢复前拒绝 | `ocean-pickups`43项通过；[本轮交付](../../development/2026-10-30_ocean_pickups.md) |

## 2026-11-02 浮木数量存读

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-SAVE-R12 | 已实现并本轮专项通过：v4／ocean版本1可选wood_amount、harvested、wood_yields；旧束按3并保留回访，含无ocean旧档；校验范围空档/类型/槽位/缓存冲突且恢复前拒绝，磁盘恢复规范化未加载槽位的整数缓存 | `wood-bundles`33项、`wood-density`16项、`ocean-pickups`48项0失败；[交付](../../development/2026-11-02_wood_bundles.md) |

## 资源与调用入口

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-SAVE-R13 | 已实现；旧档布局坐标和作物保留，新贴边木板显式坐标经正式SaveGame磁盘往返；布尔标记与有限数值严格校验 | [兼容修复与实测](../../development/2026-11-02_building_save_compatibility.md) |

- [godot/src/save](../../../godot/src/save)

资产记录见 [资产总入口](../../../assets/registry/README.md)。共用资产按 AssetID 引用；未取得生产 AssetID 的旧运行资源通过路径定位并标注补登，不自动认定正式资产验收完成。

## 当前接口清单

encode / write / read / decode / restore；SnapshotRegistry.register / capture / validate / restore / clear；restored；ok/reason/recovered/future 结果。

[模块接口约定](../../architecture/module_contracts.md) 给出跨功能依赖、状态机和持久化契约；兼容字段仅供已有调试工具，不作为新增业务写入口。

## 验证记录

当前入口：`python3 scripts/run_verification.py selftest management framework-modules framework-integration save-protection`。

2026-10-23 历史实测结果见 [工程拆分记录](../../development/2026-10-23_feature_split.md)，该记录标明每项测试、退出码、日志与未执行项。历史验证不自动升级为本次通过。与本功能目标相关但未被现有测试覆盖的条款仍保持待核验。

- 2026-10-23 验证：主文档、条款承接、路径与资产结构检查通过。 核心专项 selftest、management 本轮均退出 0；测试覆盖范围以[验证摘要](../../development/2026-10-23_verification_summary.json)为准。

## 遗留与下一步

SaveGame 仅依赖 host.save_registry；版本2全模块先验证后恢复，启动读默认档，损坏回退上个有效备份，未来版本保护不覆盖。真实断电、磁盘故障及发行平台文件系统尚未实测。

## 变更记录

SEA-SAVE-R08初始六格修订：首次快照显式包含六格，旧单格档补齐空格且保留作物字段；玩家档只读副本通过正式decode/restore后逐格可达、接近并取消，固定及DIY作物记录不变。schema/version/恢复顺序不改，未写入玩家档。[实测](../../development/2026-10-29_initial_six_planters.md)。

2026-10-29 SEA-SAVE-R08：只在世界姿态适配层改为按XYZ选层吸附，SaveGame/SnapshotRegistry及存档格式未改。动态建造恢复、坏档/跨进程专项见[本轮交付](../../development/2026-10-29_character_physics_framework.md)。

- 2026-10-23：从主文档和现有工程建立本功能独立文档、账本与代码入口；目标设计完整保留，未修改玩法数值。

## 2026-10-26 功能与健康审计

SEA-SAVE-R01/R02/R03/R04：selftest 存档子段24项通过，但隔离跨进程复现默认重启未读档、自动存档将98765瓶盖覆盖为80；空JSON被迁移接受，恢复将12345瓶盖清零；负船级/负容量/未知建筑键被接受。恢复仍访问Main/HUD私有字段。列为P1修复项，不能判健康；最终观测退出0仅表示复现完成。

[本轮审计与证据](../../development/2026-10-26_feature_architecture_save_3c_audit.md)。本轮只审计和登记，未修改玩法实现。

## 2026-10-27 模块框架落地

SaveGame 仅依赖 host.save_registry；版本2全模块先验证后恢复，启动读默认档，损坏回退上个有效备份，未来版本保护不覆盖。真实断电、磁盘故障及发行平台文件系统尚未实测。

新增条款 SEA-SAVE-R05 已接入独立文件和公开接口。本次结果见 [框架交付记录](../../development/2026-10-27_modular_framework.md)；此前审计是历史观测，已修复项以本次实测为准，未覆盖目标保持原状态。

## 2026-10-27 查询与恢复边界补强

SnapshotRegistry.event_sources、is_restoring 与 restored；结构/语义坏档、未来备份、事件观察一致性与重入存盘专项通过。

[本轮实测记录](../../development/2026-10-27_framework_boundary_hardening.md)。

## 2026-10-27 当前最小循环与开始画面

本节及本轮修改条款优先于下方保留的历史范围。默认发布配置只开放家园生活循环；旧全功能验证须显式 `--full-world`，不能代替最小版本验收。接口、迁移及实测见[交付记录](../../development/2026-10-27_minimum_loop_and_title.md)。

2026-10-27 场景点击循环：07:00收货、瓶盖、木土种植格及码头出货箱；[本轮记录](../../development/2026-10-27_plot_shipping_loop.md)。

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-SAVE-R09 | 已实现，写盘与往返验证 | [本轮实测](../../development/2026-10-28_sleep_cycle_delivery.md) |

## 2026-10-28 开始界面时间连续性

开始背景改为读取已恢复的同一WorldClock时刻，不修改存档格式、时间字段或07:00晨次。开始期间继续冻结时钟，入场后恢复计时；白天/夜间/清晨真实存档冷启动验证见[本轮记录](../../development/2026-10-28_title_composition_saved_time.md)。

## 2026-10-29 家园建造接入

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-SAVE-R10 | 已实现；65实例含带作物搬移的独立海上平台70+8项跨进程恢复，旧档边缘迁移5+11项通过 | [本轮交付](../../development/2026-10-29_open_ocean_building.md) |

## 2026-11-02 渔场空间与存读

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-SAVE-R15 | 已接入候选升级状态、岸坪支持与围网水域投影；39项逻辑/43项真实渲染通过，真实胶囊/原泊位/坏档拒绝及新旧档往返已实测 | [本轮交付](../../development/2026-11-02_wild_fishery.md)；fishery-environment |

## 2026-11-02 重置存档

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-SAVE-R14 | 已实现；暂停菜单独立确认页 → 归档 → 注册表回开局 → 立即写新档；旧档归档为 `_pre_reset-<时间戳>.json` | `save-reset` 27项、`visual-save-reset` 5项0失败；[交付](../../development/2026-11-02_save_reset.md) |

新增接口：`SaveGame.archive(path, stamp)`（改名归档，返回 `files`/`mark`，失败整体回滚）；
`Main.reset_save(path := "")`（归档 → `save_registry.defaults()` + `restore()` → `save_game()`）。
命令 `reset` 走既有的 `_on_click_command` 路由，暂停菜单确认页负责防误触。
存档格式、版本号与迁移链**未改**：重置产出的就是一份普通 v4 开局档，仍然走 `SaveGame.read()`。

| SEA-SAVE-R16 | 已接入周期储量与下次产鱼时刻，v1兼容、v2坏档拒绝与重复钟点由fishery-production专项核验 | [本轮交付](../../development/2026-11-02_fishery_production.md) |

## 2026-11-02 新旅程与角色档案

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-SAVE-R17 | 已接入，专项与回归以本轮记录为准 | `avatar / avatar-restart / onboarding / save-reset / save-protection`；[交付](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-SAVE-R18 | 已实现并实测通过；根v4/building版本1和必填schema不变，旧档原数据保留且无需迁移，支持2.8m旧结构与5.086335m实际平面混合；校验失败不改现场、不覆盖有效备份、不重复收费 | `building-save-compat`37/0来自`D:/projects/sea-work/verification/20261106-222059-building-5m-release-signed-2a186b/report.json`；`save-protection`来自`D:/projects/sea-work/verification/20261106-211435-building-5m-final-816d34/report.json`，exit0且日志`ok=true protected=true unchanged=true separate=true`；[建筑5m与UI开发记录](../../development/2026-11-06_building_5m_and_ui.md) |

2026-11-06 R18最终安全补记：Service以rooted支撑修复高空孤台/循环支撑save绕过；无支持的新旧高空布局均拒绝，地面历史孤立合法。根v4/building版本1、旧ID/尺寸/坐标/py原数据及失败不改现场原则保持，未修改玩家真实存档。`building-5m-rules`446/0、`building-5m-experience`589/0及`building-save-compat`37/0在222059 release-signed报告中均通过；211435中`character-space-save`10/0和`save-protection`通过补充恢复与保护证据。不因此宣称断电/所有平台文件系统已验收。

## 2026-11-07 多潜水地图进度兼容与写盘门禁

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-SAVE-R19 | 源码注册稳定DiveSession为原 `dive` 所有者；根v4与 `{found:int[],opened:int[]}`不变，不增map_id必填字段。固定全局宝箱ID、未知ID保留与from_dict全量覆盖已接入；registry.busy_query包含active/switching，直接SaveGame.write同样拒绝中间快照 | `DiveSession.to_dict / from_dict`、`Main._setup_save_registry`、`SnapshotRegistry.is_busy`、`SaveGame.write`；`dive-maps`运行 **pending，待父线程补充** |

本条覆盖潜水数据的旧“未知内容过滤”概述；其他模块规则不变。初填pending为过程，最终R19由`20261107-190643-dive-map-switch-signed-451501`签署：dive-maps312/0、framework52/0、save-seed/save-corrupt-seed/save-protection均exit0且无非预期错误，覆盖旧ID/未知ID、跨图隔离、全量恢复、磁盘往返和潜水直接写盘拒绝；满包奖励原子结算亦通过。未升级根v4、未改dive wire字段、未触玩家真实档。断电/低端设备与所有文件系统未测，状态保持partial。[完整机制与最终结果](../../development/2026-11-07_dive_map_switch.md#10-最终实测与签署)。

## 2026-11-13 存档深度审计（未修复）

补充现行存档校验/保护/恢复/归档/忙门禁条款的反例，不覆写旧验收。基线94ec42e0；动态确认S01候选二楼依当前sunroom现场误收/误拒、S02语义坏主档不回退且可污染bak、S03同root未来NPC模块可覆盖、S04macOS同stamp归档覆盖、S05畸形economy七例脚本异常、S06weather未来版降存、S07未来grow_day冻结、S08房间过场存读允许、S09疲劳窗口可存且新进程不续接强制睡眠。二楼真实攀梯双进程等扩展未执行，不夸大为全平台已复现。

S10–S16为迁移/投影/autosave/reset失败/跨owner事务等静态或待验条目。现有save-protection/reset/framework-integration通过不反驳新增反例；诊断wrapper exit1保留错误，未改生产/根v4/玩家正式档/哈希。优先B1候选上下文、完整可恢复备份择优、模块future、唯一归档及统一稳定态busy，B2再收口事务。逐项位置、方案、验收和真实report见[深度审计记录](../../development/2026-11-13_engine_deep_audit.md)及工程外issues.json。登记头保持partial，不预签修复。

## 2026-11-13 B1 存档保护实施回填

承接上方审计反例，记录本轮实际修复：decode在economy解引用前做基础守卫；Schema.future_error传播root/模块未来版本并区分普通坏类型；weather/profile版本、NPC日期、farm/grow_day水位线纳入验证；v0/v1旧农田日次迁移；语义读档通过完整SnapshotRegistry择优，坏主档不污染有效bak；archive固定stamp生成唯一后缀并检查回滚；Main.load_game使用read_recoverable。根v4与既有模块字段保持。

新增`save-boundaries`独立runner，覆盖畸形economy回退、未来模块主/bak保护、旧迁移、天气版本、农田水位线、NPC日期、缺room一致性、语义坏档/bak与归档唯一性。首次挂在save-reset造成exit124，拆分后报告 `/Users/zyq/work/sea-work/verification/20261113-163754-b01-save-boundaries-20261113-c5098f` **exit0**。save-corrupt-seed/save-protection/save-reset/save-seed/framework-integration及B0/B1最终合批均exit0。

未执行：真实断电/磁盘满/跨平台文件系统、全量模块未来矩阵以外的发行包、跨进程零体力恢复、并发写同槽；不能以本批headless通过签署这些边界。B1未改玩家正式档、根v4、资产哈希或main.tscn。全局契约在当前工作区仍exit1/531（sync）与exit1/532（check），不预签SEA-SAVE整体verified。

## 2026-11-14 B2 业务事务与空间修复承接

承接SEA-SAVE-R01/R04/R05/R06/R09/R14及room兼容：S10复用B1共用迁移；S11恢复纯消费者不重放clock/weather事件；S12临时保护与自动保存意愿分离、成功显式load接管替代槽，不开启nosave/capture/测试禁用。S14现行reset为staging→intent→复制SHA校验旧字节归档→apply→按实际完成态再stage→replace→commit，不再先改名移走原槽。pending启动恢复、空槽intent、失败磁盘/内存回滚与可选非持久memento、单写者/同文件系统及非断电保证按spec文末现行覆盖。

S15/S16：Registry识别apply显式失败，回滚后不发restored；业务busy拒绝中间capture/write/restore，NPC.to_dict纯读不取消会话，成功restore清会话、失败还原memento，不新增wire。专项A五项PASS/exit0，reset-atomic98/0、transactions103/0；集成B save-boundaries168/0、save-reset195/0、framework52/0，但save-protection旧断言仍exit1，新断言补跑待父。早批五SIGKILL必须保留引擎-9/runner1，不签memento修订后当前字节跨进程。视觉、最终契约均待父追加；登记头partial原样。

[主记录：11项代码、报告与未决占位](../../development/2026-11-13_engine_deep_audit.md#b2-业务事务与空间修复最终回填2026-11-14)。本次只在文末回填，不执行Godot/checker/sync，不重签资源哈希。

### B2 最终状态（2026-11-14）· [主记录](../../development/2026-11-13_engine_deep_audit.md#b2-最后复测与签署范围2026-11-14)
- 005436生产5项全PASS/exit0；相关transactions103/0、reset98/0，005741 save-boundaries168/0、save-reset195/0、framework52/0均exit0；010438修订save-protection实际保护/倒计时冻结行为门禁PASS/exit0，旧失败保留。
- 当前字节012203重置矩阵unit0、五seed引擎-9/runner1为预期SIGKILL、五recover0、外层0，详见`/Users/zyq/work/sea-work/b2-reset-atomic-results.json`；仅签同机进程中断。契约sync532/check533 issues均exit1，未写派生/刷hash；设备断电、磁盘满、并发写未签，登记头不变。

## 2026-11-14 潜水远征、照片与采集存读（planned）

承接 [SEA-SAVE-R20/R21](spec.md#2026-11-14-潜水远征照片与采集存读设计规划planned)、[SEA-DIVE-R52–R75](../dive/underwater_experience_plan.md#4-r52r75-设计条款) 与 [本轮开发记录](../../development/2026-11-14_underwater_experience_plan.md)。登记头 `status=partial`、owner、root v4 与既有 verification 原样保留；本轮只登记设计，不运行。

| 对应设计条款 | 当前实施状态 | 证据 / 待验证要求 |
|---|---|---|
| SEA-SAVE-R20 | planned；可选expedition version1、Session唯一durable owner；仅缺整个模块迁移空，已有version1须完整校验version/resource_epoch/consumed/daily_yield/photos及照片必填字段，缺字段/损坏consumed拒绝不补空刷资源；严格校验类型/未来版本/晨次/重复ID/计数/路径遍历，未知稳定ID与原未知整数宝箱ID保留，失败不改现场/有效备份；WorldClock 07:00刷新，全图新增资源共享wood2/rope1/parts1/glass1/pearl1、fish2日配额，与23旧宝箱opened分账，潜水停钟/重入不刷新；摘要仅目标几何/可见性（含雾影响），不存雾颜色/渲染资源/二进制/绝对路径/位置/Air/中途动作，图片保留雾/光线/可选镜片但不含HUD/圆幕 | 待缺整个模块迁移、version1逐字段损坏拒绝、坏档/备份保护、跨图未知ID、总日配额与照片专项；当前无运行报告，planned/pending |
| SEA-SAVE-R21 | planned；save busy禁active/switching/frozen时capture/write/restore，不禁稳定swim观察/奖励；活动须active且swim且非switching/frozen，独立content_busy/单次token锁；整份capacity/稳定ID/token/epoch/配额预检→无await同线程库存+Session耗尽/配额/观察提交→最终广播，失败回滚、满包/重复/过期不耗目标；Inventory唯一写者，现add_all内部先广播，须未来扩展现事务的抑制/延后广播及回滚入口，不能宣称已有跨owner原子性；出水取消活动token，切换/取消/过期照片回调不回写卸载会话，已提交观察保留，文件成功且Session归属有效才挂相对引用；每次返同Main全busy解锁后仅一次save请求，尊重禁存/nosave/坏档保护/保存意愿，失败不重发/不撤内存资源，迟到引用等下次普通save而非逐图强写，缺图保观察、不承诺跨文件原子 | 待两类busy、外部观察一致性、回滚/重入、保存意愿/写失败和照片异步生命周期矩阵；不得借历史PASS，planned/pending |

本轮不新增 verification 名称，不改 root v4、wire、代码、场景或现有存档；委派写作阶段未执行Godot、checker、sync，主线程最终checker/sync静态结果见[开发记录](../../development/2026-11-14_underwater_experience_plan.md)。

### 2026-11-14 本轮口径收口与委派边界

R20/R21一一对应spec，状态仍 `planned/pending`；首版产品选择已由主方案锁定，余项待实现实测，不列为待用户决策闸门。已提交内存观察与异步图片引用分离，返回保存只请求一次，未来跨owner事务能力必须单独实现验收。本次只修订本轮新增规划及末尾补充，保留历史与登记头；仅做四文件diff-check和条款对应静态核对，不以主线程后续静态结果代签运行通过。

P0复审只改动共享潜水Air/Controller/Session的耗气与退出表现边界，未接入 `dive.expedition`、照片、日配额、跨owner奖励事务或任何root v4/wire字段。退出补验确认真实黑帧前runtime仍保留，但SEA-SAVE-R20/R21的持久化与内容事务仍为planned/pending。

### 2026-11-14 P1协议实现回填（当前工作区）

上方“未接入”是 P0 阶段历史口径；当前追加记录不删除历史。`SEA-SAVE-R20/R21` 仍不升级为 verified，原因是正式内容目标、异步图片、返回保存意愿与完整坏档矩阵尚未签署。

- `DiveSession` 已输出可选 `dive.expedition` version1，并在 `SaveSchema` 中加入可选结构；缺整个模块仍迁移为空，已有模块缺字段或损坏不补空。`Main._validate_building_world` 使用候选快照的 `time` 校验 resource epoch 和照片日期，避免与恢复前现场时钟比较。
- 07:00 epoch 使用 `WorldClock.to_dict()` 的 `day/seconds`，不再错误读取 `query()` 的不存在 `seconds`；`to_dict()` 不再推进晨次或清空配额。稳定swim内存内容仍允许结算，active/switching/transition_frozen 仍受存读 busy 门禁。
- Inventory 新增静默预留/提交/回滚端口，Session 以目标固定奖励、容量和日配额为前置，跨owner提交失败会恢复 expedition 并回滚库存；旧库存/海面拾取事务回归未受影响。
- 已补 `dive-maps` P1夹具：873/0，验证旧档迁移、目标地图/动作归属、token并发/取消/过期、配额、照片摘要/受控引用和磁盘往返。另有 `b2-pickup-transactions` 191/0、`save-seed`、`save-corrupt-seed`、`save-protection`、`framework-integration` 均 exit0。

仍未实现/未签：真实5个打捞目标、2个捕鱼代理、6个摄影观察点及UI；距离/LOS/动作中断/捕鱼命中；真实图片异步生产、Session代次回调与图片文件缺失处理；返回后尊重自动保存意愿的单次写盘；跨07:00多潜实测、坏档备份保护专项中的 expedition 组合矩阵。

## 2026-11-19 最小入口不读写旧存档

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-SAVE-R22 | 最小入口范围内已实现并验证；既有功能条款状态不变 | 启动、走动、出界复位均未在隔离 `user://` 创建旧存档或调参配置；未读写玩家真实档。 [开发与证据](../../development/2026-11-19_minimal_main.md)。 |


## 2026-11-19 白盒海上 3C 复验

SEA-SAVE-R22 不变：陆地、登离船、海上移动与失败拒绝均不注册持久化服务。两项新专项在独立 `user://` 结束后仍无旧存档或水面配置；不读写用户真档，不跑旧档兼容。见[开发与验证](../../development/2026-11-19_minimal_sea_3c.md)。

## 2026-11-20 正式世界总集成门禁

R02/R03/R22：隔离生成存档、跨进程和潜水期间写入拒绝复验通过；正式槽位和白盒不注册持久化的边界不变。 部署状态不变，结果及未验边界见[开发与证据](../../development/2026-11-20_formal_world_integration.md)。


## 2026-11-20 正式 Main 手动海上 3C

R02/R03/R22：正式船保持 `boat` `[x,y,z,yaw]` 与模式口径，未改 schema 或真实槽。共享 `save-boundaries` 168/0；旧白盒存档隔离不变。 [实窗、碰撞来源和未覆盖范围](../../development/2026-11-20_formal_manual_sea.md)。

## 2026-11-21 正式 Main 存档位置复核

R08：实际写隔离槽位时，实体有支撑的家园甲板样点仍被旧 WalkArea 拒绝，船壳无碰撞的水面样点仍被旧水域轮廓拒绝。`save-boundaries` 依旧退出 0，范围差异另以正式 Main 探针复现。[审计与证据](../../development/2026-11-21_main_3c_audit.md)。

## 2026-11-21 正式海面位置存读

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-SAVE-R23 | 实体甲板与分层存档 11 项、旧建造档 37 项、跨进程存档种子及总集成 52 项通过。 [开发与验证](../../development/2026-11-21_main_native_facilities.md)。 |

## 2026-11-23 制造区泊位兼容

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-SAVE-R24 | 新码头及旧边缘泊位兼容均通过专项，旧档扩建、拆除及存读回归 46/0。 [交付及验证](../../development/2026-11-23_workshop_dock.md)。 |

## 2026-11-23 起始种植区与四轮胎护舷

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-SAVE-R25 | 旧档副本的两块自建木台与两面墙原位置通过核对。专项覆盖旧泊位、旧站位及拆除后重载。 [交付和验证](../../development/2026-11-23_workshop_dock.md#起始种植区与四轮胎护舷)。 |

## 2026-11-23 培养土贴边排列

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-SAVE-R26 | 旧布局迁移、作物接续、手动搬移与拆除记录通过码头专项。原始玩家档副本和冷启动读档通过。[交付和验证](../../development/2026-11-23_workshop_dock.md#培养土贴边排列)。 |

## 2026-11-24 小镇早期试装存档

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-SAVE-R27 | 设施专项通过两种旧 `town` 存档的恢复。原隧道泊位继续保留船位与角色落脚，旧白盒西码头的岸上档恢复到存档船位的船上。存档边界专项中六项历史格式断言在变更前后结果相同。[交付与验证](../../development/2026-11-24_tunnel_floor_01_independent.md)。 |

## 2026-12-04 设施位移后的世界姿态修复

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-SAVE-R28 | `SaveGame.read` / `read_recoverable` / `write` 增加可选宿主修复钩子；`Main._repair_world_pose` 只处理两类世界姿态错误，在同区现存泊位内迁移角色与船，修复后仍走完整注册表校验并立即写回槽位。真实玩家槽副本（第 159 天、`tunnel_floor_01`、80 瓶盖、10 建造件、7 种植格）恢复成功且进度不变；`save-boundaries` 180/0、`save-reset` 207/0。 [交付与验证](../../development/2026-12-04_save_pose_repair.md)。 |
| SEA-SAVE-R29 | `decode` 在 `version<4` 的空建造快照迁移中同步丢弃 `dynamic/*` 农田格；v0–v3 迁移用例转绿，普通种植格保留由同专项断言。 [同记录](../../development/2026-12-04_save_pose_repair.md)。 |

## 2026-12-05 咖啡屋就座存读与安全站点

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-SAVE-R30 | `Main.capture_world_state()` 就座时借 `ActorController.bar_standing_feet()` 写原 `game.player` 安全站立坐标，不把坐垫标高或瞬态对白写入 v4。无安全站点时保存入口明确拒绝且不生成槽位；成功从真实磁盘槽读取后恢复站姿、关闭对话，失败读取保留坐姿。`coffehouse-gameplay` 115/0（含隔离槽实写、实际读档、受阻不写、读档失败和居民快照不变）、`character-space-save` 11/0，退出码均为 0。未改玩家正常存档文件或根 schema。旧 `npc-save` 381/28、退出 1，与改前同失败标签及脚本错误，不算通过。 [验证及未覆盖范围](../../development/2026-12-04_coffehouse.md#第六轮放大加宽四座位与咖啡师)。 |

## 2026-12-05 阿汐会话与时段重算

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-SAVE-R31 | 隔离槽实测不保存工作状态或分支，保存不改变座位及对白；不存在的槽位保留当前页；成功读 v4 档恢复原安全站姿、释放本地对白、用恢复时刻重新决定工作时段。`coffehouse-gameplay` 165/0、`character-space-save` 11/0、`save-boundaries` 180/0，退出均 0。未改保存格式、注册表或正式玩家槽位；不重新签署旧 NPC 存档或所有恢复故障。[验证与范围](../../development/2026-12-04_coffehouse.md#第七轮咖啡师阿汐)。 |

## 2026-12-13 · 新旅程与旧档

| 对应设计条款 | 当前实施状态 | 实测入口 |
|---|---|---|
| SEA-SAVE-R32 | `SaveGame`、`SaveSchema`、`SnapshotRegistry` 接入 `first_days` v1。缺模块按 inactive 恢复；真实旧档可补默认档案，已有 story/life 却缺档案则拒绝。确认建档失败回滚、未来模块保护、奖励进行中拒存、重复读档不补发及归档重置。 | `first-days`、`save-boundaries`、`save-reset`、`save-corrupt-seed` / `save-protection` |

[隔离报告、实拍、失败修复与未测范围](../../development/2026-12-13_homecoming.md)。仅承接本轮条款，不升级整个功能的验收状态。

## 2026-12-14 · 问候进度与开场检查点

| 对应设计条款 | 实施与边界 | 证据 |
|---|---|---|
| SEA-SAVE-R33 | 开场未完成仍从已提交的 story 重进；`FirstDays` 只扩展成功事件白名单，拒绝 false 或非法补给。业务提交后再处理提示和自动保存，读档清现场提示。 | `save-boundaries` 190/0、`first-days` 97/0、`return-ticket` 239/0、`save-protection` exit 0；[记录](../../development/2026-12-14_morning.md) |

## 2026-12-14 · 逐字与门口状态不进档

承接 SEA-SAVE-R33。根 v4、首程 v1 不变。加载未完成的 `story` 从加班页重播，使用已登记姓名；不持久化纸片时钟、显示字数、卧室脚位、临时门件或对白。完成和跳过均沿用 `life` 交接，不复制问候进度。日常回归 `save-boundaries` 190/0、`return-ticket` 239/0；动态版 `first-days` 185/0，另在 `visual-avatar` 隔离读档重测鼠标与少动态。见[实测记录](../../development/2026-12-14_papercut.md)。

## 2026-12-14 · 问好之后

| 条款 ID | 实施与实测 |
|---|---|
| SEA-SAVE-R34 | 根 v4、npc v1 和 first_days v1 不变。实测读档不会重开捎信；档案异选不重写原决定。`npc-save` 786/0、seed 557/0、restart 319/0、`save-boundaries` 190/0、`b2-transactions` 165/0；验证目录已隔离。 |

[本轮实现、实际报告与未测范围](../../development/2026-12-14_neighbors.md)

## 2026-12-16 · 可选手记与收礼记忆

| 对应设计条款 | 本版实施状态 | 证据 |
|---|---|---|
| SEA-SAVE-R35 | `SaveGame` 补旧档，`SaveSchema` 与 `NpcSaveCodec` 校验，`SnapshotRegistry` 原子恢复。真实重启、复读后仍是已赠修后壶、亲近 56、房屋二级、60 瓶盖（此专项未卖杯），阿汐中断可再听。 | `ninth-picture` 32/0、seed 56/0、restart 12/0；`npc-save` 778/0、seed 549/0、restart 319/0；`save-boundaries` 190/0、`save-protection` 保护通过。本轮退出 0；[验证记录](../../development/2026-12-16_keepsake_story.md#checks)（`8851844a` + 工作区）。 |


## 2026-12-16 · 潮汐通信与第一畦菜

| 对应设计条款 | 本版实施 | 验证入口 |
|---|---|---|
| SEA-SAVE-R36 | SaveGame 补缺，SaveSchema 校验；反序列化归一整数。同进程写读复验余额、升级、施泥、顺序，手记另做跨进程重启。 | `tide-post`, `ninth-picture-restart`, `save-boundaries`, `save-protection` |

[实录、退出码、失败复测及未测范围](../../development/2026-12-16_tide_post.md#checks)。仅承接上述增量。

```ledger-update
{
  "feature_id": "SEA-SAVE",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "tide-post",
    "ninth-picture-restart",
    "save-boundaries",
    "save-protection"
  ]
}
```

## 2026-12-19 · 家园牧场

| 条款 | 实施与依据 |
|---|---|
| SEA-SAVE-R37 | ranch-life、save-reset。[本次范围与实测](../../development/2026-12-19_ranch_life.md) |

## 2026-12-19 · 家园培育与自建屋顶

[接入范围、实测与录像](../../development/2026-12-19_home_projects.md)

| 条款 | 实施与依据 |
|---|---|
| SEA-SAVE-R38 | SaveSchema 先校验建筑布局，再调用 validate_host。home-projects、save-reset、building-save-compat |

## 海上乐园五期工程

[实测与录像](../../development/2026-12-19_sea_paradise.md)

| 条款 | 实施与依据 |
|---|---|
| SEA-SAVE-R39 | canopy 五次真实磁盘往返、坏档拒绝和扣款回调重入校验。 |
| SEA-SAVE-R40 | RanchService.validate 与 Main 注册顺序保证树苗按本档日号恢复。canopy 覆盖当天与次日双向读档、未来日和非法组合拒绝。[实测](../../development/2026-12-19_first_nest.md) |

<a id="night-cafe-20261219"></a>
## 2026-12-19 · 咖啡故事进度

| 对应设计条款 | 实施与边界 | 证据 |
|---|---|---|
| SEA-SAVE-R41 | `save_schema.gd` 校验 `cafe.next_story`，`save_game.gd` 给旧档补零，Main 向快照注册表提供咖啡屋读写方法。恢复时序号按故事总数取余，重新按时钟展示店员和灯。 | coffehouse-gameplay、save-reset。[实测与限制](../../development/2026-12-19_night_cafe.md) |

## 屋顶寄件和修缮日

[实现与验证](../../development/2026-12-19_harbor_life.md)

| 条款 ID | 实现与证据 |
|---|---|
| SEA-SAVE-R42 | RanchService.schema、validate 与主快照注册，canopy、grove-season、save-reset。 |

<a id="far-seas"></a>
## 2026-12-20 · 远海调查与旧船位（规划）

[远海设计稿](../dive/far_seas.md) · [核对与验收计划](../../development/2026-12-20_far_seas.md)。仅登记设计，实施状态保持 partial。

| 对应设计条款 | 实施状态 | 后续验收 |
|---|---|---|
| SEA-SAVE-R43 | 规划中，未实现 | 待验旧档、缺字段、未来版本、未知键、前置矛盾、跨档与失败回滚。 |
| SEA-SAVE-R44 | 规划中，未实现 | 待验船级与旧标志不一致、界外回航、忙态、救援与正常返航。 |

<a id="expedition-kit"></a>
## 2026-12-20 · 远航与随身装备（规划）

[整备与成长设计](../dive/expedition_loadout.md) · [设计核对](../../development/2026-12-20_expedition_kit.md)

| 条款 | 实施状态与后续核对 |
|---|---|
| SEA-SAVE-R45 | 规划，尚未接入。后续按[整备反例](../dive/expedition_loadout.md#ownership)核验本条，设计页不作为实机证据。 |

## 2026-12-20 · 海上的四季

| 规则 | 实施与验证 |
|---|---|
| SEA-SAVE-R46 | 已实现。SaveSchema、SaveGame、SnapshotRegistry 与 SeasonFestivals，验证旧档、往返、坏档与取消。[四季验收](../../development/2026-12-20_four_seasons.md) |

## 2026-12-20 · 从摆桌到散席

| 规则 | 实施与验证 |
|---|---|
| SEA-SAVE-R47 | 已实现。SaveSchema 校验字段类型范围，SeasonFestivals 校验配对、节日和日期。[实机与回归](../../development/2026-12-20_festival_tables.md) |

<a id="fleet"></a>
## 2026-12-20 · 船队与舱内物资

[本轮实现与验证](../../development/2026-12-20_fleet.md)

| 条款 | 实施与核对 |
|---|---|
| SEA-SAVE-R48 | SaveSchema 与 VesselCatalog 复核 economy.fleet 版本 1，ShipService 恢复状态。Main 以目标船型校验船位和修复泊位。 |

<a id="voyage"></a>
## 2026-12-20 · 远洋物资与每日打捞

[总设计](../../../GDD_V1.0.md) · [实机验证](../../development/2026-12-20_voyage.md)

| 条款 | 实施与验收 |
|---|---|
| SEA-SAVE-R49 | SaveSchema 和 VesselCatalog 校验结构、日期、船型。ShipService 只保留已收货的日期并恢复为整数。小屋位置、镜头、吊钩进度及自动前进不存档。 |

```ledger-update
{
  "feature_id": "SEA-SAVE",
  "from_status": "partial",
  "status": "partial",
  "code_paths": [
    "godot/src/save/save_schema.gd",
    "godot/src/ship/vessel_catalog.gd",
    "godot/src/ship/ship_service.gd"
  ],
  "verification": [
    "voyage",
    "save-boundaries",
    "visual-voyage"
  ]
}
```
