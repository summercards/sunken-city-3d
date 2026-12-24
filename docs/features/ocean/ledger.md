# SEA-OCEAN · 水面与光照渲染 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-ocean) · [功能文档](spec.md)

## 登记头

以下为本功能状态的唯一编辑源；主文档状态摘要与机器索引由工具读取本页汇总。`partial` 不代表失败，`planned` 不代表已有实现。

```json
{
  "feature_id": "SEA-OCEAN",
  "status": "partial",
  "owner": "WaterSurface / ShaderMaterial",
  "code_paths": [
    "godot/src/rendering",
    "godot/shaders",
    "godot/assets/materials"
  ],
  "verification": [
    "visual-submerged-water-light",
    "ocean",
    "visual-sea-style",
    "lighting-params",
    "lighting-panel",
    "daylight",
    "visual-weather",
    "visual-home-lighting",
    "visual-atmosphere",
    "visual-boat-lamp",
    "boat-water-contact",
    "visual-boat-water-contact",
    "visual-underwater-experience",
    "visual-dive-transition",
    "visual-dive-entry-video",
    "water-params"
  ]
}
```

## 设计承接与实施条目

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-OCEAN-R01 | 部分实现，按下方边界核验 | 当前代码入口与本轮验证记录；不以历史通过签署本条完成 |
| SEA-OCEAN-R02 | 本机双后端实测通过，两套水各自拟合，目标设备未覆盖 | 后端差异集中在 `src/rendering/render_flags.gd`；2026-10-24 按重做后的着色器重测 `water_emission_gain()`，原版开阔水面 Forward+ `1/105/147` 对 gl_compatibility `10/102/146`（误差 4.21，旧系数下为 140.7）。2026-10-25 吸收式水面加入后系数按方案分开，吸收式 `24/185/196` 对 `20/184/194`（误差 2.75，共用 1.26 时为 65.4）。均为真实渲染图像比对，非无头逻辑测试。 [测量记录](../../development/2026-10-24_water_backend_parity.md) / [方案分开](../../development/2026-10-25_water_scheme_gain.md) |
| SEA-OCEAN-R03 | 部分实现，按下方边界核验 | 当前代码入口与本轮验证记录；不以历史通过签署本条完成 |
| SEA-OCEAN-R04 | 本轮表现与专项通过 | 岸线双环开放波纹弧线与3层动态外扩涟漪、柔和半兰伯特光影与清晰投射阴影标定完成；Metal Forward+ 实机目视验证与 ocean 回归通过。 [交付记录](../../development/2026-10-23_sea_visual_style.md) |
| SEA-OCEAN-R05 | 本轮表现与专项通过 | 交接带改由 `shaders/contact_foam.gdshaderinc` 承担（移植 stylized_water_prod 的 ContactFoam），旧的 `shore_rim`/`shore_foam` 已移除；Forward+ 与 gl_compatibility 双后端实机目视通过，条纹纹理授权待补。 [交付记录](../../development/2026-10-23_water_contact_foam_port.md) |
| SEA-OCEAN-R06 | 本轮实现，Forward+ 真实渲染实测通过 | 新增 `relief` 段（5 项）：`relief_light` 亮部提亮、`relief_shade` 暗部压暗、`relief_gain` 对比、`relief_color` 迎光色、`relief_enabled` 开关。驱动量是**各向异性噪声**（`add_relief`），不是解析波场 —— 用 `wave.x` 或用单条正弦的相位都会在海面产生平行斜纹（两版实测均被肉眼识别）。只改颜色，`ocean_sample` / `bow_height` / 船吃水 / `shore_distance` 全未变；双后端无 SHADER ERROR，`ocean` 专项退出 0。 [交付记录](../../development/2026-10-26_water_look_and_panel_dim.md) |
| SEA-OCEAN-R07 | 定版：绿通道 107.3（参考 109.8）、标准差 5.08（参考 5.06） | `body_deep` → `(0.031, 0.588, 0.788)`、`exposure_comp` → `0.230`；等距俯视 46 m 开阔水面实测 `0/106/151`，参考帧 `0/108/153`；起伏 p5 103 / p95 115 与参考完全一致。**统计口径**：只算 32×32 格内 100% 是水的区域（整幅画均值会被建筑与白沫污染，把 std 抬高约一倍，本轮据此误调过一次）。探针 `tools/probe_water_stats.gd` / `tools/probe_water_look.gd`。 [交付记录](../../development/2026-10-26_water_look_and_panel_dim.md) |
| SEA-OCEAN-R08 | 本轮实现并实测 | P 面板打开时 HUD 遮罩 `visible=false`、`strength=0`，开阔水面像素与关闭态一致（`0/105/152`）；背包作为对照仍为 `13/90/124`。见 SEA-UI-R17。 [交付记录](../../development/2026-10-26_water_look_and_panel_dim.md) |
| SEA-OCEAN-R09 | 本轮实现并实测 | 新增 `src/rendering/light_params.gd`（30 项：环境 19 + 太阳 11）作为清单唯一源，`color_grade_panel.gd` 增加「光照」页；`tools/check_light_params.gd` 172 项对账（属性存在、出厂值落在范围内、控件覆盖）通过，`tools/probe_light_panel.gd` 22 项端到端通过（写入落到 `Environment` / `Sun`、朝向两轴互不覆盖、关面板后重开恢复、滤镜页不再冲掉光照存档、复位回到场景值）。`visual-paper-fit` 与 `verify_island_ui`（126 项 / 0 失败）回归通过。 [交付记录](../../development/2026-10-26_light_param_panel.md) |
| SEA-OCEAN-R10 | 本轮实现，两套方案实测通过 | 焦散画在水面材质里、采样水下几何体的世界坐标（`bed_world`），不另开 pass 也不动 300+ 个 toon 实例。踩掉两个坑：采样坐标用 `bed_world.xz` 会在竖墙上退化成竖向拉丝（改为三轴互质混合）；`on_geometry` 的 Reverse-Z 判据写反会把该亮的墙全挡掉。图案用双层值噪声（不用正弦，避免规则条纹）。近景 16 m 水下墙面绿通道增量：原版 mean 9.23 / p95 34.0 / 覆盖 34.4%，吸收式 mean 8.10 / p95 34.0 / 覆盖 32.9%，两套观感一致。两套出厂强度统一为 0.35，采样坐标与浅端渐变带宽同源，同一机位下落点与颗粒感对齐。`check_water_params` 原版 73 项 / 吸收式 40 项通过，`ocean` 与 `visual-sea-style` 退出 0，双后端无 SHADER ERROR。 [OCEAN_RENDERING](../../../godot/OCEAN_RENDERING.md) |

## 资源与调用入口

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-OCEAN-R21 | 双方案使用同一张稀疏卡通十字灰度贴图，取消宽噪声斑驳；8时段真实渲染核验 | [十字贴图修订](../../development/2026-10-28_cartoon_cross_ripple.md)；2026-10-29最新136项专项、68项夜景、141项波场及双方案参数清单均通过，图像明显增亮区域不足1%，保留源建筑、波场与既有分时光照数值；[前版记录](../../development/2026-10-28_submerged_neighborhood.md)保留追溯 |

- [godot/src/rendering](../../../godot/src/rendering)
- [godot/shaders](../../../godot/shaders)
- [godot/assets/materials](../../../godot/assets/materials)

资产记录见 [资产总入口](../../../assets/registry/README.md)。共用资产按 AssetID 引用；未取得生产 AssetID 的旧运行资源通过路径定位并标注补登，不自动认定正式资产验收完成。

## 当前接口清单

以下是拆分时的代码事实快照，便于定位公开命令、查询和事件；不等于允许直接访问所有内部字段。变更接口时同步本页与功能文档。

- `godot/src/rendering/boat_wake.gd`：命令/查询 `update_wake(t: float, boat: Node3D, surface: MeshInstance3D)`；事件 `无`。
- `godot/src/rendering/color_grade_panel.gd`：命令/查询 `set_open(open: bool), set_tab(id: String), set_values(exposure: float, brightness: float, contrast: float, saturation: float), set_water_scheme(id: String)`；事件 `无`。`set_tab` 接受 `filter` / `light` / `water`。
- `godot/src/rendering/light_params.gd`：命令/查询 `flat() -> Dictionary, keys() -> Array[String], section_of(target: String) -> String`；事件 `无`。这是 P 面板「光照」页的唯一参数清单，`target` 取 `env` / `sun`。
- `godot/src/rendering/render_flags.gd`：命令/查询 `reverse_z(), water_emission_gain()`；事件 `无`。
- `godot/src/rendering/shore_distance.gd`：命令/查询 `rebuild(roots: Array, level: float, resolution := RESOLUTION, region := Rect2(), bind(mat: ShaderMaterial), distance_at(p: Vector2)`；事件 `无`。
- `godot/src/rendering/water_surface.gd`：命令/查询 `sample_surface(p: Vector2, at_time: float = -1.0), update_surface(t: float, boat: Node3D, focus: Vector3), emit_ripple(p: Vector2, strength := 1.0), rebuild_shoreline(roots: Array, region := Rect2()`；事件 `无`。

- `godot/shaders/contact_foam.gdshaderinc`：`sample_contact_foam(p: Vector2, d: float, width: float, t: float) -> float`；输入为 `shore_distance` 距离图的米制距离与该实体的尺寸系数，返回 0..1 的交接泡沫覆盖。`contact_foam_pattern` 为空（1×1）时自动退回 `contact_foam_procedural`。艺术参数见 `assets/materials/water.tres` 的 `contact_foam_*`。

## 验证记录

入口：`python3 scripts/run_verification.py ocean`。光照页另有两项：`python3 scripts/run_verification.py lighting-params lighting-panel`。

本轮实测结果统一见 [工程拆分记录](../../development/2026-10-23_feature_split.md)，该记录标明每项测试、退出码、日志与未执行项。历史验证不自动升级为本次通过。与本功能目标相关但未被现有测试覆盖的条款仍保持待核验。

- 2026-10-23 验证：主文档、条款承接、路径与资产结构检查通过。 核心专项 ocean 本轮均退出 0；测试覆盖范围以[验证摘要](../../development/2026-10-23_verification_summary.json)为准。
- 2026-10-26 光照页验证：`lighting-params` 退出 0（172 checks / 0 failures），`lighting-panel` 退出 0（22 checks / 0 failures），`ocean` / `visual-paper-fit` 退出 0，`verify_island_ui` 126 项 / 0 失败。未执行：`visual-sea-style` 本轮未重跑（本轮不涉及画面定版参数）；gl_compatibility 后端未单独复验（光照页只改引擎属性，不新增着色器）。

## 遗留与下一步

保留拆分前水面修改。本机 Forward+ 与 gl_compatibility 的双后端水色已按像素实测对齐（见 R02）；目标设备（Web 实机、移动端）仍需专项验证。网页原型 `web/water.js` 未同步本轮参数与着色模型。`foam_line.png` / `large_waves.png` / `ripple_pattern.png` 的第三方授权登记仍为 pending。

## 变更记录

- 2026-10-23：从主文档和现有工程建立本功能独立文档、账本与代码入口；目标设计完整保留，未修改玩法数值。

- 2026-10-23 画面优化：替换细碎噪声切边，限制深度边界抗锯齿宽度；Metal Forward+ 实机目视验证与 ocean 回归通过。 [独立验证与截图记录](../../development/2026-10-23_sea_visual_style.md)。

- 2026-10-23 交接泡沫移植：`shore_rim` / `shore_foam` 移除，改由 `shaders/contact_foam.gdshaderinc`（移植 stylized_water_prod 的 ContactFoam）驱动，新增 `foam_line.png` 条带与 `contact_foam_*` 参数；双后端无 SHADER ERROR，visual-sea-style / ocean / selftest 全部退出 0。 [交付记录](../../development/2026-10-23_water_contact_foam_port.md)。

- 2026-10-24 体色硬边修复：`swell` / `wave_light` / `facet` 三处阈值带放宽，输出前加 1 LSB 静态抖动（新 uniform `dither_strength`）；解决俯视水面的硬直角色块与 8 bit 色带。同机位 A/B 真实渲染截图对照通过。 [交付记录](../../development/2026-10-24_water_banding_seam.md)。

- 2026-10-24 体色图案根源修复：`broad()` 由值噪声改为梯度噪声（Perlin，quintic fade，逐倍频旋转 36.87° / 73.7°，幅度校准 0.89），消除值噪声等值线的长直边与共轴格边；`web/water.js` 同步梯度噪声、宽阈值与抖动。双后端真实渲染验证通过。 [交付记录](../../development/2026-10-24_water_value_noise_panels.md)。

- 2026-10-24 水面按生产包重做：`water.gdshader` 整体重写为「法线贴图 + 解析天空反射 + 太阳滤波高光 + 深度透射 + 波纹等高线网络」，保留工程自有的波场顶点位移、尾迹、船桨涟漪、岸线与交界泡沫；体色改用垂直水柱以保住掠射角下的沉没城市可读性。新增 `large_waves.png` / `ripple_pattern.png`（均登记为第三方授权待补）。 [交付记录](../../development/2026-10-24_water_rebuild_prod_package.md)。

- 2026-10-24 水面参数进 P 面板：新增 `src/rendering/water_params.gd` 作为可调参数的唯一清单（按着色器 group 分组，范围照抄 `hint_range`），`color_grade_panel.gd` 扩成「滤镜 / 水面」两页，支持即时生效、复位、复制、逐行写回 `water.tres`，值记在 `user://water.cfg`。`foam_color` 原本声明但未接线，本次一并接上；`source_color` 的 vec3 颜色在资源里统一改为 `Color` 存储。CozyUI 新增 `cozy_skip` 豁免。新增 `tools/check_water_params.gd` 静态核对与 `tools/capture_water_panel.gd` 截图工具。 [交付记录](../../development/2026-10-24_water_param_panel.md)。

- 2026-10-24 出厂参数定版 + 收藏预设：手工调好的 25 项参数与节点波幅（`wave_scale` 1.2）成为新出厂值，方向是「浅滩近青白 + 深色混入更慢 + 中频关掉 + 高光收成小亮点 + 整体压暗」；三个压住滑杆端点的范围（`normal_repeat_metres` / `sun_glossiness` / `sun_lobe_gain`）同步放宽。P 面板水面页顶部新增「收藏」下拉：整套存 / 切 / 删，数据在 `user://water_presets.cfg`，首项「出厂」现读资源且不可删；另有内置预设「参考包初版」只记差异项、套用时其余复归出厂。`user://water.cfg` 增加 `water.tres` 的 md5 指纹，出厂值一换旧存档自动作废。`wave_scale` 的出厂值改写在 `water_surface.gd` 的导出默认值上（场景覆盖被编辑器重写丢过一次）。双后端退出 0，预设全链路探针通过。 [交付记录](../../development/2026-10-24_water_presets.md)。

- 2026-10-24 水面光点进面板：建筑附近水面漂动的小白点（`facility-vicinity water glints` 段）原本全是硬编码常量，抽成 `glints` 组 10 个参数（开关 / 颜色 / 强度 / 密度 / 大小 / 速度 / 漂移 / 明灭锐度 / 内外边界）。环带两端改成按半径比例淡入淡出，系数取 `0.95/2.2` 与 `6.2/11.8` 的精确比值，默认值下与改动前逐像素一致。参数总数 50 → 60，`check_water_params.gd` PASS。 [交付记录](../../development/2026-10-24_water_glints_params.md)。

- 2026-10-24 调参工具整体丢失后的恢复与收尾验证：工作区被还原成 HEAD 后，按内容特征从文件历史里恢复 `water.gdshader`（含 `glints` 组）、两页面板 `color_grade_panel.gd`、`water_params.gd`、`water.tres`（68 项）、`cozy_ui.gd` 的祖先链豁免与 `--water` 启动参数；补回内置预设「参考包初版」。顺手修 `scripts/run_verification.py`：Windows 上 `symlink_to` 无权限时不报错而是留空目录，导致隔离工程读不到 `res://assets` 全线假红，改用 junction 并复制兜底。判定 `ocean_sky.tres` / `world_env.tres` 的哈希漂移为 CRLF 行尾幻影，还原行尾而非重算哈希。core 9 项 PASS，双后端无 SHADER ERROR，`check_feature_contracts.py` 只剩 `main.gd:1928` 一条历史遗留。 [交付记录](../../development/2026-10-24_water_restore_verification.md)。

- 2026-10-24 双后端水色重新对齐：水面重做后 `gl_compatibility` 的水被旧增益 (3.8, 3.8, 2.7) 推到接近削顶（开阔水面 170/241/236，Forward+ 是 1/103/147），本机 GL 端整片水面发白、海底连带被冲淡。按 gain 0.3~3.8 逐档真实渲染 + 开阔水面像素均值拟合，`water_emission_gain()` 改为 1.26，误差 140.7 → 4.0；红通道有约 +9 的色调映射地板，任何增益都压不到 0。新增可复跑工具 `tools/capture_water_gain_probe.gd` 与 `scripts/measure_water_backend_parity.py`。 [测量记录](../../development/2026-10-24_water_backend_parity.md)。

- 2026-10-24 第二套水面（吸收式）：照 Absorption Based Stylized Water 新增 `shaders/water_absorption.gdshader` 与 `assets/materials/water_absorption.tres`，与原方案并存；P 面板水面页顶部加「原版 / 吸收式」方案开关，切换只换 `material_override`（网格、波场、尾迹、桨环、岸线图共用），两套各有独立参数清单（37 / 60）与独立存档段（`[water]` / `[water_absorption]`）。坚持用垂直水深、`depth_distance` 出厂 14 m，是为了保住掠射角下沉没城市的可读性——参考实现的池子尺度会把水下的废墟整片涂掉。原版着色器、材质与场景零改动，core 九项与双后端验证通过。 [交付记录](../../development/2026-10-24_water_absorption_scheme.md)。

- 2026-10-25 两套水面的发光增益分开：吸收式的发光量级比原版亮一档多（Forward+ 水色 `24/185/196` 对 `1/105/147`），共用 `water_emission_gain()` 的 1.26 会让它在 `gl_compatibility` 下掉到 `11/75/123`（误差 65.4）。改为按方案返回：吸收式 `(2.5, 2.8, 2.0)` 逐通道，原版维持 1.26；`main.gd` 注册方案时把 id 传进 `_runtime_water_params()`。端到端误差 原版 4.21 / 吸收式 2.75。 [交付记录](../../development/2026-10-25_water_scheme_gain.md)。

- 2026-10-26 水色按参考帧定版 + 俯视立体明暗 + P 面板去遮罩：新增 `relief` 段（`relief_light` / `relief_shade` / `relief_gain` / `relief_color` / `relief_enabled`），只改颜色，不动顶点位移、共享波场、船吃水与岸线距离图。驱动量用各向异性噪声：先用 `wave.x`、再用单条 4.9 m 波相位，两版都在海面留下平行斜纹，已改掉。`body_deep` → `(0.031, 0.588, 0.788)`、`exposure_comp` → `0.230`；纯水格实测绿通道 107.3 / 标准差 5.08，参考帧 109.8 / 5.06。P 面板不再铺 HUD 的压暗遮罩（见 SEA-UI-R17）。`ocean` / `visual-sea-style` 退出 0；`selftest` 仍 535 通过 2 失败，两项在未改动代码上同样存在（背包格子容器、zone1 共享材质），非本轮引入。 [交付记录](../../development/2026-10-26_water_look_and_panel_dim.md)。

- 2026-10-26 光照参数进 P 面板：新增 `src/rendering/light_params.gd` 作为「光照」页的唯一清单（环境 19 项 + 太阳 11 项），`color_grade_panel.gd` 由两页扩成「滤镜 / 光照 / 水面」三页。太阳朝向以相对海平面的高度角/方位角表达（`look_at` 反算基），不让玩家在欧拉角上换算。写入分两条路：环境走 `ResourceSaver`（并还原被它改成 LF 的 CRLF 行尾，避免整文件 diff 幻影），太阳按行改 `main.tscn` 的 Sun 节点块（实测只动 2 行，节点数与 unique_id 原样保留）。同时修掉一个会丢存档的坑：`_save_cfg()` 原来新建 ConfigFile 直接 save，会把同文件的 `[environment]` / `[sun]` 段抹掉，现改为先 load。新增 `tools/check_light_params.gd`（172 项）、`tools/probe_light_panel.gd`（22 项），并登记进 `scripts/run_verification.py` 的 `lighting-params` / `lighting-panel`。[交付记录](../../development/2026-10-26_light_param_panel.md)。

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R11 | 已实现，逐属性与时段连续性专项 | [本轮实测](../../development/2026-10-28_daylight_sleep.md) |

## 2026-10-28 分时段光照修订

| 对应设计条款 | 实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R12 | 预设、太阳/补光/环境/天空/两套水面同源，当前专项通过 | [分时段实测](../../development/2026-10-28_thin_cabin_and_dayparts.md)，07–11点严格恢复09点；19点后日光与海面提亮归零；逐时段真实Vulkan截图与参数/边界断言 |

## 2026-10-28 家园箱子与夜灯修复

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R13 | 已实现；真实渲染和相关集成检查通过，设备边界单列 | [本轮实测](../../development/2026-10-28_home_lighting_recovery.md) |

SEA-OCEAN-R09/R11：修复面板key与引擎prop不一致造成基准读写旁路的问题；光照保存/恢复/重置与跨夜基准实测通过。

[交付记录](../../development/2026-10-28_home_lighting_recovery.md)。

## 2026-10-28 面板预览上下文

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R14 | 已实现；季节/天气/时段三键既是偏移分组也是预览上下文，游戏状态不改，关面板一次放掉 | `lighting-panel` 61项（44→61，含「点多云立刻切过去 / 游戏天气没被改 / 关面板回实际」）+ `lighting-params` 221项 + `daylight` 194项 + 真实渲染 `visual-home-lighting` 114项 |

修复背景：`_apply_offsets` 只读游戏实际那一组，而 `weather.json` 是 `mode=fixed`（晴）、季节固定春 —— 面板点「多云 / 夏」写进去的偏移没有任何代码读得到，表现为滑杆拖了没反应。

[交付记录](../../development/2026-10-28_weather_preview_context.md)。

## 2026-10-28 清晨、下午与温暖夜海

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R15 | 已实现；清晨低角度朝阳、明亮下午、双方案连续深蓝夜海，真实渲染通过 | [本轮记录](../../development/2026-10-28_cozy_daypart_atmosphere.md) |
| SEA-OCEAN-R16 | 已实现；凹入玻璃发光、暖色灯芯、引擎真实灯直接照亮水面；船灯开关像素对照通过 | 同上，visual-atmosphere与visual-home-lighting |
| SEA-OCEAN-R17 | 已实现；09:00基准、面板61项、配置保全及四季×三天气预览核验 | 同上，daylight/lighting-panel/配置哈希 |

R12/R13的旧全暗夜景已被R15–R17替代。新增world_night全局与WaterMoon真实方向灯只由DaylightRig写入；最终版本没有water_lamps数组或额外模拟倒影。复用灯笼AssetID的授权pending保持原记录，本轮不变更资产哈希或制作源。

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R18 | 已实现；夜间零自发光PBR水面、真实月光/船灯/普通灯受光；普通灯开关、移动与全暗对照为本轮真实渲染门禁 | [本轮记录](../../development/2026-10-28_cozy_daypart_atmosphere.md) |

上午/正午/夕阳的原关键帧逐项冻结核验；夜海深浅材质色、深水距离、浅水不透明度与粗糙度五项加入双方案参数清单与分时段可调范围。用户配置仅只读复制到验证目录，开发期间发现实际夜间配置有更新时保留最新文件，不用旧备份覆盖。

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R19 | 已实现；水深重建、浅水透明、深水吸收与水下轮廓恢复，双水方案分别进行受控深浅物体对照 | [本轮记录](../../development/2026-10-28_cozy_daypart_atmosphere.md) |

## 2026-10-28 外舷夜航照水灯

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R20 | 已实现；外舷短杆与下照暖色实灯，双方案纯水区域开关差分、远近衰减与随船转向/离开验证 | [设计与本轮验收](../../development/2026-10-28_boat_navigation_lamp.md) |

船灯由Omni改为Spot，捕获按Light3D基类筛选home_lamps/boat_lamps分组；仍只有一个船灯，未新增灯光强度写入者。沿用原灯笼资产与boat/furnishing/bow_lantern实例ID；木杆为Boat运行包装内置几何配件。未改灯笼制作源、GLB或授权pending状态。

## 2026-10-29 吃水碎浪与桨叶水花

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R21 | 已实现；船体水线由真实船壳三角形在 y=0 切片求凸包，桨叶水花走独立 uniform 通道，双方案真实渲染通过 | [本轮交付](../../development/2026-10-29_boat_water_contact.md)。画法经三轮返工才定稿：闭合圆环读成"掉石子"、V 形臂读成"箭头图标"、细弧线读成"贴纸描边"，最终采用与海面泡沫同源的阈值噪声碎斑。 |

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R22 | 已实现；64块新板不触发旧24断言，近景合并预算与真实独立海上平台渲染通过 | [本轮交付](../../development/2026-10-29_open_ocean_building.md) |

## 2026-10-29 调色面板的写入与落盘

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R23 | 已实现；水面页差值随拖动/关面板落进 `light_slots.cfg`，两页写入按钮按文件实际变化回报，状态栏回报不再被每帧常规提示覆盖 | [本轮交付](../../development/2026-10-29_grade_panel_write_persist.md)，lighting-panel 67 checks / 0 failures |

三个根因都不是这条新加的行为，而是旧实现的漏：`_water_write` 走偏移却只置 `_water_dirty`（`_save_light_cfg` 被 `_light_dirty` 卡着）；`_on_water_save` 对时段项写的是未被动过的 09:00 基准（文件逐字节相同却报「已写入 N 项」）；`_process` 每帧调 `_set_tab`，把状态栏回报碾掉。`water.cfg` 回放时也不再拿基准当目标值反算差值，避免每次非 9 点启动凭空给当前时段加一截偏移。

## 2026-11-01 漂浮结构吃水线

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R24 | 已实现；`World/SeaStructures` 的占地轮廓并入岸线距线图（只播并集外沿），浮店外沿吃水线实测 d<0.6m、甲板内部 d>2m、远处海面 d>4m | [本轮交付](../../development/2026-11-01_energy_fishery_and_join.md)（`ocean` +6 项、`floating-shop` +4 项，0 失败） |

## 2026-11-07 柔和泛光基准

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R25 | 已接入，视觉定版待用户确认 | 环境资源提供基准；P 面板新增泛光扩散滑杆。验证及限制见 [记录](../../development/2026-11-07_soft_glow.md)。 |

## 2026-11-08 水下共享光学与深度暗光承接（partial / PENDING）

登记头status/owner保留；共享shader/include仍归 WaterSurface / ShaderMaterial，Map与Session只装配/注入，不新增光照时钟。

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-OCEAN-R26 | 已读uw_water_color共享uw_surface_optics、家园surface及旧ceiling：水到空气Snell窗/内反射、随波太阳盘与碎光 | 近法线/掠视及time0/2真实像素和目检PENDING，不因shader已实现签观感 |
| SEA-OCEAN-R27 | 已读两类单一WaterFogPass、Environment fog关闭、水面方向弱吸收、显示色/HDR转换及深度环境减光 | 深浅实体/背景亮度、仰视水窗、远雾接缝、日照/头灯分离真实验收PENDING；历史far-fog-edge失败不抹除 |
| SEA-OCEAN-R28 | 家园注入绝对水位101.587442及实际view/dive depth；MaterialLib缓存set_water_level/set_depth与晚创建继承已接 | 旧图使用自身水位；85m只夹密度曲线，不夹120m真实深度。水位变化/跨图/新材质及全通道参数实测PENDING |
| SEA-OCEAN-R29 | Session读取Main现有Sun方向/颜色/能量快照，configure_underwater_light传两类Map，再传材质/天空/表面/beam | 无新时钟/日期推进，不反写Sun；白天/零日照、深度减光和局部灯可读性PENDING |

已核实统一runner中 `underwater-experience`、`visual-underwater-experience` 存在，追加关联但不改登记头。195/8、195/4为本轮真实视觉FAIL历史，修复后运行中，不能预签PASS或借旧5196/0。最终报告/计数/exit/unexpected/leak、像素差分、逐图审阅由主线程填[开发记录第5节](../../development/2026-11-08_underwater_optics_and_transition.md#underwater-optics-transition-acceptance)。本分支未运行测试/sync/check，设备/连续性能/全局门禁另列PENDING。

### 本轮主线程最终验收

SEA-OCEAN-R26–R29专项通过：`D:/projects/sea-work/verification/20261109-030908-underwater-breath-contact-db6f99/report.json`，visual-underwater-experience195/0、exit0、无unexpected；行为65/0在`20261109-031605-underwater-regression-final-2513b4`通过。启用Water、共享Snell窗/内反射/低频波纹与太阳；水面time0/2、sun1/0、water显隐真实像素对照均通过。修正首版过密波纹与天空辐照不随ambient_light_energy衰减的问题，按真实深度缩放cubemap：中性灰实体5/30/70/115m亮度0.09120/0.08082/0.04239/0.01040，水面ROI0.30625/0.25882/0.21393/0.12002，均单调变暗；单fogpass且无Environment fog、无新增白蒙层或volumetric fog。相机水柱只用于表面光学，Air仍按真实角色深度。

旧195/8、195/4、195/1与timeout/exit-1保留失败历史；本轮未重新签历史far-fog-edge阈值、完整昼夜天气、低端/持续性能或用户终审。框架写盘52/1与全局资源门禁sync69/只读70问题独立保留，不称全工程通过。[完整签署](../../development/2026-11-08_underwater_optics_and_transition.md)。

## 2026-11-09 OceanR30+ 水下中层可见性承接（partial / PENDING）

登记头、owner、验证入口与既有 R26–R29 历史保持不变；本节只追加 OCEAN 渲染事实，不改登记 JSON、不运行 sync。

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-OCEAN-R30 | 源码已核对 sky cubemap 深度增益、CPU `2.6/PI` 恒定环境基准；不重复深度日照、不改曝光 | `underwater_world.gd:210-235`、`sunroom_region.gd:165-181`、`uw_water_color.gdshaderinc:28-36`；10/20m暗水、灰样板>0.1及深层递减待新批真实图 |
| SEA-OCEAN-R31 | surface match 0.22–0.32m连续，140–190m收口；Forward reverse-Z sky epsilon `1e-7`，兼容反判保留；普通建筑指数雾 | `uw_fog.gdshader:26-51`、`sunroom_underwater_fog.gdshader:19-40`；41m建筑切边、220/400m黑盒远fog待主线程回填 |
| SEA-OCEAN-R32 | 透明雾统一85m密度封顶，实际深度不截断 | `uw_common.gdshaderinc:127-131`、`sunroom_underwater_color.gdshaderinc:25-29`、`sunroom_underwater_particles.gdshader:48-52`；待真实画面确认连续性 |
| SEA-OCEAN-R33 | `uw_surface_optics` 保留兼容函数名，当前产品口径为统一屏幕水色底、低频波纹、柔和日光；不再宣称完整物理折射窗 | `uw_water_color.gdshaderinc:79-137`；旧 R26 强窗口读法由本条覆盖，10/20/41/80m四 yaw与水面切边待签 |
| SEA-OCEAN-R34 | 设计验收矩阵已写入：四深度×四 yaw、0.5m移动 world position、72° FOV、泡尘开关分列 | 新批 `D:/projects/sea-work/verification/20261109-145508-underwater-targeted-depth-5b715a` 为179/32与436/35失败；旧195/0不继承，本轮新批仍运行 |
| SEA-OCEAN-R35 | 保持 `partial` / PENDING | 4096水面尺寸试验无效，已恢复1280；夹具box错配、节点入树前global赋值、远sky epsilon已修；低端/长期性能/用户终审未签 |

`run_verification.py:392-396` 已使用临时文件后 `os.replace` 处理 Windows `PermissionError`；safe-delete 拒绝保留无删除。全局已知框架写盘与哈希问题不作为本轮成功。最终签署见 [开发记录第8节](../../development/2026-11-09_underwater_middepth_visibility.md)。

### 本轮最终回填

SEA-OCEAN-R30–R35专项通过，功能总体partial。报告`D:/projects/sea-work/verification/20261109-151955-underwater-middepth-signed-e09520/report.json`：8入口4834/0、全部exit0/PASS、unexpected=[]。真实光学436/0、行为179/0；10/20m灰样板0.157101/0.153103，41/70/115m为0.128497/0.080820/0.018255，浅层提亮而深层递减。220/400m黑box与water−0.68m样板在家园peak0.003922、旧图0.0，符合<0.025；reverse-Z天空阈值误判远建筑已修。水面尺寸恢复1280，取消强Snell/反射圆盖，采用同屏水色低频波纹柔光；不再宣称完整物理折射。正常视野10/20/41m、低角远景、仰视与十图生产图已审阅，近层浪纹仍有低对比分界，不扩展为所有角度色差绝对清零。原179/32、436/35及195/1失败保留；低端、持续性能、全昼夜、用户终审及全工程门禁未签。最新sync70/只读71个资源登记问题阻断派生索引，不改未知hash来隐藏漂移。

## 2026-11-09 水下共享水上波场复用承接（SEA-OCEAN-R36–R39，partial / FINAL PENDING）

登记头、owner、验证入口和 R26–R35 历史保持不变；本节只追加水下表面复用事实，不改登记 JSON，不运行 sync，不改代码以外的账本或布局。官方资产参考 [BoujieMIT Asset Library #2070](https://godotengine.org/asset-library/asset/2070) 已查阅；因本地已有相同基础，不下载、不安装，商业 4.7 方案不引入，仍以 Godot 4.6.3 为准。

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-OCEAN-R36 | 已核对共享波场入口：`ocean_sample_at(p, clock)` 为显式时钟入口，原 `ocean_sample(p)` 仍走 `u_time` wrapper；波公式、CPU浮力和水上材质口径不变 | `godot/shaders/ocean_waves.gdshaderinc:8-35`；不得以函数存在替代最终视觉签署 |
| SEA-OCEAN-R37 | `uw_surface_shared.gdshaderinc` 复用水上波场、`wave_scale` 与既有 `large_wave_normals`；约28m纹理使用 G/B 居中法线、双滚动，R均值约0.995不作RG | `godot/shaders/uw_surface_shared.gdshaderinc:1-20,35-42`；不直接复用岸线/SSR/深度吸收，材质/纹理细节仍待主线程最终录制 |
| SEA-OCEAN-R38 | 波脊由共享波场导数的正向阈值生成，颜色干净蓝、亮纹仅加亮；水上同源导数过滤太阳 lobe，无硬Snell圆窗；`underside_wave_light`/`underside_sun_light` 分开供 A/B | `godot/shaders/uw_surface_shared.gdshaderinc:22-80`；初法线切岛视觉不合格与波包473/2历史保留，不回填为通过 |
| SEA-OCEAN-R39 | Surface profile 只读注入 `ocean_waves`/`wave_scale`/`large_wave_normals`，不共享liveMat、不动Main/shore/布局/air/FSM；单fogpass、140–190m收口、泡/鱼、120m水深与水下1m入水边界保持 | 主线程装配与最终录制待填；低端长时、用户终审、完整物理折射、全局资源门禁不由本包签署 |

最新专项包：`D:/projects/sea-work/verification/20261109-183519-underwater-surface-packets-verified-0cd7f3`，headless179/0、visual473/0。失败历史包括初夹具类型 Parse、`CAMERA_POSITION_WORLD` helper 全局不可用后改为参数传入、法线切岛密集初版473/0但目检不合格、波包版473/2（shader字符串过窄并污染同ROI深度亮纹）；测试改为关闭wave/sun验基准衰减，同时保留动态独立 A/B。最终整合/录制签署位置：[开发记录第6节](../../development/2026-11-09_underwater_surface_wave_reuse.md)。

### SEA-OCEAN-R36–R39 本轮最终回填

主报告`D:/sea-visual-check/verification/20261109-185449-underwater-surface-reuse-signed-6d7336/report.json`，真实475/0、行为179/0、sunroom85/0、3C396/0、maps338/0、transition226/0、visual-maps350/0；伴随原水上海面实机报告`D:/projects/sea-work/verification/20261109-185519-surface-wave-compatibility-683760/report.json`为ocean147/0。8入口2197/0、exit0/PASS、unexpected=[]。11份运行/测试文件与签署快照一致，未改水上波公式/CPU浮力/岸线/Main布局/Air/FSM。

55m实际水面mean0.433972，亮纹14.23%、71.46%的亮纹位于太阳中心以外，white_fraction0；clock0→4变化385573像素，wave独立开关210469像素/peak0.49804、sun开关231473/0.58431。FlatNormal与真实GB纹理差分及恢复图通过，水位/深度/单fog/远边界/原泡尘回归保留。固定表现时钟72帧/18fps/4秒实机MP4已产出并目检，不称玩家操作录像。

用户美术终审、低端持续性能、全昼夜和完整物理折射未签。sync69/只读69资源登记问题仍失败，未批量重签未知hash。初Parse、helper内建变量、纸片岛初版和波包473/2保留为失败/返工过程。交付`D:/projects/sea-work/outputs/underwater-surface-reuse-20261109/`。

## 2026-11-09 P键水下海面调试工具承接（SEA-OCEAN-R40–R43）

登记头、owner 与水上参数页保持不变；本节只追加水下调试工具事实。

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-OCEAN-R40 | 已实现；DiveSession 创建独立 `UnderwaterSurfaceDebug`，P/Esc只在活动水下地图打开/关闭，打开时通过 runtime meta 暂停游动、自动路线和输入 | 家园 Water 与旧图 `UwDeco._ceiling` 都暴露活动 ShaderMaterial；水下调试面板不让海面 ColorGradePanel 在脱树地图后误开 |
| SEA-OCEAN-R41 | 已实现；`underwater_surface_params.gd` 当前48项，按波场/波脊/颜色/太阳/边界分组；即时写入活动材质，水位/深度/太阳运行时真值只读 | `underwater_surface_debug.gd` 按清单生成 float/color/vec2 控件；共享 shader uniform 与清单逐项断言 |
| SEA-OCEAN-R42 | 已实现；保存/加载/恢复默认/复制参数，独立 `user://underwater_surface.cfg` `[underwater_surface]` | `tests/test_underwater_surface_debug.gd` 110/0；不写 `water.tres`、`water.cfg`、Main 场景、玩家存档、`light_slots.cfg` |
| SEA-OCEAN-R43 | 已实现并完成整合回归；参数化显示色去掉额外 `source_color` 转换，保持签署默认亮度与深度递减 | 主批`D:/sea-visual-check/verification/20261109-213426-underwater-surface-debug-signed-82ad44/report.json`：调试110/0、真实水下475/0、行为179/0、过场226/0、操控396/0、地图338/0、原海面ocean147/0；全部exit0/PASS、unexpected=[]。低端/长时/完整物理折射/用户终审/全局资源门禁未签 |

本轮新增源码/测试文件：`godot/src/rendering/underwater_surface_params.gd`、`godot/src/rendering/underwater_surface_debug.gd`、`godot/tests/test_underwater_surface_debug.gd`；runner新增入口`underwater-surface-debug`。真实水下初次参数化批次曾出现`zone1 41m`背景单调减光断言失败，原因是 `source_color` 对默认显示色再次转换；已改为原始显示色uniform并复跑通过，未放宽断言。

## 2026-11-11无损性能优化第一批

承接 SEA-OCEAN-R01/R02/R03/R05/R24；登记 JSON、status、原波场/岸线/渲染条款和历史保持。

- WaterSurface 的静态 waves/scale 按 dirty 更新，Main 为动态参数唯一写入者，避免重复提交；室内不提交 zone/water 表现更新，但 `water.time` 与 weather 模拟相位继续推进。
- BakeStore 对同一 `t` 只推送一次共享时间；本批不改波场公式、CPU 浮力或岸线算法。
- `shore_distance` 采用版本化单 slot、20 MiB 上限、SHA256 校验的最终 RGF 缓存；仍为 1536 分辨率与原算法。headless 单测通过；真实 1536 冷 1384.704 ms→热 70.763 ms，输出字节相等，后续最终数据由主线程回填，不以降分辨率或近似结果冒充无损。
- 主线程已提供 cache 通过（不填写未经确认的精确项数）、`ocean`、`boat-water-contact` 通过及 `performance-equivalence` 19/0。本次仅回填，不新增测试或本地复跑，不以 headless 通过代签真实渲染。
- `boat.gd` 已还原，不宣称本批修改船实现；`roof_reveal`、`shop_sightline` 门控尝试已撤回。海面收益波动，不承诺稳定帧耗时改善。

[主记录](../../development/2026-11-11_performance_optimization.md)由主线程建立；最终视觉、存档及经营回归仍处理中，本节不预签完整验收。

## 2026-11-14 B4 Q03 材质槽位治理

两份共享SunnyPalette shader的instance uniform已显式统一槽位：主shader保留0–8布局，Gloss shader共享参数使用0/3/7；不改变默认值、材质实例、GLB或用户场景。纯文本槽位负例与tooling总回归通过，visual-gift-kiosk与visual-room退出0；此前同名instance uniform冲突未再出现。导航体素半径警告仍独立保留，不归因于材质槽位，登记头partial保持。

## 2026-11-14 B4 Q03 最新视觉证据分层收尾

承接SEA-OCEAN-R02/R03：Q03只完成共享instance槽位治理，不新增水面、波场、材质默认值或位置真值；功能登记头partial不变。[审计收尾与批次索引](../../development/2026-11-13_engine_deep_audit.md#2026-11-14-b3b4-文档收尾与最新工程外证据)区分历史通过、首轮失败与独立复测。

- 早批114407的room/gift/workshop各入口exit0，quick历史261/20尺寸失败保留；122154尺寸夹具修复为266/0、engine0/runner0。最新工程外`/Users/zyq/work/sea-work/b4-validation-closeout-20261114/b4-validation-summary.{md,json}`记录tooling87/87、材质10份登记/51文件及Q04六入口exit0，但这些静态/headless项不是全海面视觉验收。
- 最新123153首轮visual整批runner1：quick102/2、engine1、0PNG；room engine124、未完成、仅outside/door两图。独立124023 quick为266/0、engine0/runner0、30PNG，124128 room为engine0/runner0、8PNG；首轮与独立各核2835源文件差异0，只能记无改动复测通过，不抹首轮、不签已修复稳定性。
- 同首轮gift入口engine0、53/0、marker=true、30PNG，整批runner1仍保留；用户另补充后续独立视觉通过，摘要未附对应独立report/退出码，本次按补充证据登记，不杜撰路径或以旧批冒充。所引视觉日志未检出Q03同名uniform槽位冲突，但agent_radius/zone2_glass及2D MSAA警告保留，不签零警告。摘要已有审图范围不扩张，本次不重新目检，也不把请求分辨率标签当原生大分辨率验收。
- D05只读闭包与A08证据协议均只是安全子集；无发行输入、无真实生命周期采样的检查各为UNEXECUTED/exit2，实际发行包/许可、设备/跨平台、长期生命周期/性能仍未完成，不签零泄漏。当前重置矩阵unit0、五seed engine-9/runner1预期SIGKILL、五recover0只证明进程中断恢复，不是设备断电。

B3已有10逻辑入口、management双profile、治理31/31、架构25/0、摆位6/0和diff-check exit0均按原批登记；最近契约实跑仍sync535/check536 issues、均exit1，本次未重跑。审计无B5，不晋升verified、不刷hash、不删事务文件；本次只追加文档，未改shader/材质/生产代码/测试/runner/资产、未启动Godot或sync。

## 2026-11-19 家园海底光学试做（Abyssal Garden）

| 对应设计条款 | 当前实施状态 | 证据 / 验证边界 |
|---|---|---|
| SEA-OCEAN-R44 | 家园单合成内做真实路径 RGB 消光、同色归雾和掠视时提前淡出波面 | 保留原 20/55m 仰视、灰卡和远黑盒检查；旧区域三处局部远景连续性需单列，不能被黑盒样板代签。 |
| SEA-OCEAN-R45 | 家园唯一 `WaterFogPass` 加入有界日光步进；关旧代理绘制、保留预览与开关 | 由 20m 光束开关、1m 不透明挡片及无日照 A/B 验证；未实现逐采样太阳阴影、半分辨率上采样或性能分档的实机标定。 |
| SEA-OCEAN-R46 | 现有局部调色板材质叠加投影焦散，统一折射方向并使用同一显式时钟 | 审阅浅层焦散样板及城市实拍；不修改导入资产或旧地图。 |

[已执行的渲染、退出码与剩余限制](../../development/2026-11-09_underwater_middepth_visibility.md#2026-11-19-abyssal-garden-参考试做)。登记头继续 `partial`。


## 2026-11-19 最小入口保留静态白天海面

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-OCEAN-R47 | 最小入口范围内已实现并验证；既有功能条款状态不变 | 真实渲染 42/0 含海面显隐 A/B 像素检查，目视审阅三图；原水面材质及旧时段不改。 [开发与证据](../../development/2026-11-19_minimal_main.md)。 |


## 2026-11-19 最小海面入口：海上 3C

| 对应设计条款 | 当前实施与证据 |
|---|---|
| SEA-OCEAN-R48 | 专项分别验证物理船壳水线与可见模型波动；Metal Forward+ 真窗口截图可见水面和木船。 |

[开发与验证](../../development/2026-11-19_minimal_sea_3c.md)。

## 2026-11-20 白盒复用原版白天水面表现

| 对应设计条款 | 当前实施与证据 |
|---|---|
| SEA-OCEAN-R49 | 白盒保留原水、天空与波场，并补固定上午光照、可见岸线图和船壳接触。实窗 26/0，反射、波相、岸沫和船壳分别通过出图对照；旧船接水 41/0，白盒航行/陆地回归通过。旧 zone1 单独取证通过，不代表白盒已接线。 |

[基线、相近机位实窗及未验项](../../development/2026-11-20_minimal_surface_visual_reuse.md)。

## 2026-11-20 正式世界总集成门禁

R05/R06/R47–R49：保留完整入口与白盒现有渲染所有者；旧完整入口实拍 zone1 和海面恢复，白盒视觉用上游交付、不复制材质，不签白盒出入水。 部署状态不变，结果及未验边界见[开发与证据](../../development/2026-11-20_formal_world_integration.md)。

## 2026-11-22 船体泡沫的远端边界

| 条款 ID | 当前实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R50 | 两套水面共用的着色器在半径分支之前计算泡沫抗锯齿宽度。 | 水面逻辑专项 41/0，双方案实窗 58/0，均退出 0。标题画面与泊位均出图。[开发与验证](../../development/2026-11-22_boat_ring_sunroom_upper_deck.md)。 |

## 2026-12-02 隧道楼层区01水线

| 条款 ID | 当前实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R51 | 区01声明 `StreetAndRail` 为几何采样根，取模型与水面的截线，排除旧步行矩形及沉水观赏树。两套水面仍用同一张运行距离图。 | 实窗 6/0，距离图缓存回归 119/0，均退出 0；旧导航边缘无种子，模型平移、旋转及缩放后重切的端点误差小于 1 cm。[实测与边界](../../development/2026-11-30_town_building_05_v002_import.md#2026-12-02-隧道楼层区01水花)。 |

## 2026-12-03 潜水仰视：水雾衔接与局部波光

| 条款 ID | 当前实施状态 | 证据 |
|---|---|---|
| SEA-OCEAN-R52 | 家园引用 `region_water_display`；旧海域水面接同一潜水员深度与 `uw_gradient_display`。真实视线距离与掠视角仅控制海面背面的色差消退。 | [渲染和验收数据](../../development/2026-11-09_underwater_surface_wave_reuse.md#2026-12-03-潜水仰视水面优化) |
| SEA-OCEAN-R53 | 折射日光方向限制亮纹范围；共享波包经非等比、弯曲采样形成短波峰，保留抗锯齿和显式时钟。 | [亮纹覆盖、动态与玩家机位实拍](../../development/2026-11-09_underwater_surface_wave_reuse.md#2026-12-03-潜水仰视水面优化) |

同日 R53 微调：不更换或细分网格、不缩小波纹。只增亮原折射高光，在受光中心为透射青光加入既有波包的动态高度/坡度调制。[受光中心与同机位复测](../../development/2026-11-09_underwater_surface_wave_reuse.md#2026-12-03-局部日光二次微调)。

同日 R53 后续：水面背面补连续主浪与错相短浪，原法线和波包负责小纹与细闪；透射青光跟随主浪。28/58m 偏轴机位加波光显隐连续性测量，[实拍及验收结果](../../development/2026-11-09_underwater_surface_wave_reuse.md#2026-12-03-连续主浪与分层波纹)。

同日 R53 定稿：分层版及后续虚线/warp 波带探索经用户验收不合格，全部回退。现行实现 = 第一版波形（R53 原始细长弯曲亮波峰）+ 第二版颜色（sun_light 1.05、波包驱动透射青光、波峰增益 0.83），与第二版快照逐字节一致，实窗 531/0。[回退过程与证据](../../development/2026-11-09_underwater_surface_wave_reuse.md#2026-12-03-回退分层波纹定稿第一版波形--第二版颜色)。

## 2026-12-16 入水水面背面与逐层透光

| 条款 ID | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-OCEAN-R54 | 已实现：`uw_surface_shared.gdshaderinc` 继续复用海上真实波场与 `large_wave_normals.gb`，补移动细法线、Snell 透射窗口和 facet/fold 浅层动态；不增加水上网格、波场或海水时钟。 | `water-entry-depth-curve` 的 `visual-underwater-experience` 629/0，覆盖家园与旧海域浅层动态、波光开关、零日照关闭和深度递减；不签低端/长时/用户终审。 |
| SEA-OCEAN-R55 | 已实现：家园 `sunroom_underwater_surface.gdshader` 的 wake 接收既有 elapsed 与入水进度，`sunroom_region.gd` 传入碰撞解析后的 `_entry_start.xz`；未验证阶段为零，phase=1 后停止，旧海域传零。 | 同批 `visual-dive-transition` 414/0；surface contrast 首帧/中段/末帧 0.0531/0.0900/0.0809，wake 中段约 0.505，末帧 1.0；不改水位、船只吃水和 FSM。 |
| SEA-OCEAN-R56 | 已实现：唯一 `WaterFogPass` 采用真实水位、透明深度和折射太阳方向；Forward+ 12 步、浅层抖动/权重；焦散集中调 `ALBEDO`；粒子数量与世界空间运动不变并补亚像素抗锯齿；零日照关闭光束和 skylight。 | `water-entry-optics-integration` 中 `underwater-surface-debug`、`sunroom-underwater`、`visual-sunroom-underwater`、`sunroom-collision` PASS/exit0。`water-params` FAIL 为既有原版16项、吸收式5项调参清单差异，不归本轮实现。 |

[入水水面与水下光学开发记录](../../development/2026-12-16_underwater_entry_surface_optics.md)。

## 2026-12-16 · 新布局下的水下光学复测与录像

承接 SEA-OCEAN-R54–R56。`20261216-165056-pickup-maps-and-optics-736e60` 实窗 `visual-dive-transition` 414 项、`visual-underwater-experience` 629 项，均 exit 0。家园 1.35 / 3 / 10 / 20 米浅层附加透光依次为 0.14983 / 0.12784 / 0.04132 / 0。`visual-dive-entry-video` 实窗 28 项、exit 0，录到入水气泡及扰动、抬头看浪面与穿过楼群至深街的连续明暗变化。[视频与复测记录](../../development/2026-12-16_dive_pickup_spacing.md#video)。本次未改水上波场，不代签调参面板、船水接触或设备性能。

## 2026-12-18 关闭海面贴图等高线波纹网络

| 条款 ID | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-OCEAN-R57 | 原版 `godot/assets/materials/water.tres` 出厂 `ripples_enabled=false`，`water.gdshader` 默认值与 `shader_param_contract.json` 同步关闭；参数清单与 P 面板开关保留，贴图资源不删。 | `ocean` PASS/exit 0；`visual-sea-style` 实窗 PASS/exit 0；`visual-surface-ripple-off-video` 5/0、240 帧实窗（`sea-work/ripple-off-1218/surface-ripple-off-20261218.mp4`）；`check_material_params.py` PASS/exit 0；`water-params` 仅剩既有原版 16 项、吸收式 5 项清单差异（退出 1，不属本轮）。详见[开发记录](../../development/2026-12-18_surface_ripple_off.md)。 |

## 2026-12-20 · 分区天气与海浪

[海况与调节](../weather/sea_regions.md) · [核验记录](../../development/2026-12-20_sea_weather.md)

| 条款 ID | 实施与证据 |
|---|---|
| SEA-OCEAN-R58 | 已接入。两套水面在实机视频分别展示，昼夜回归另测。 |
| SEA-OCEAN-R59 | 已接入。ocean 连续 180 帧比较采样与船身，ocean-pickups 检查漂流物和停船。 |

## 风浪运动与水色

| 条款 ID | 实施与证据 |
|---|---|
| SEA-OCEAN-R60 | `water_surface.gd` 与 `ocean_waves.gdshaderinc` 同步长涌包络、非对称波形和坡度。ocean 覆盖风暴差分、微转风、避风和还原。 |
| SEA-OCEAN-R61 | 两套水面共用 `ocean_weather.gdshaderinc` 的短波、天空反射和浪尖破碎。见[同机位录像和复查位置](../../development/2026-12-20_wave_motion.md)。 |

<a id="cape"></a>
## 2026-12-20 · 风暴水面和动态船壳

[总设计](../../../GDD_V1.0.md) · [验证记录](../../development/2026-12-20_cape.md)

| 条款 | 实施与验收 |
|---|---|
| SEA-OCEAN-R62 | 两套水面共用浪涌、雷光与起雾数据，船与着色器取同一波场。换船后重取视觉船壳交水线，按新船长宽采样艏艉和两舷。雾和外海水色与昼夜面板分工校验。 |

```ledger-update
{
  "feature_id": "SEA-OCEAN",
  "from_status": "partial",
  "status": "partial",
  "code_paths": [
    "godot/src/rendering/boat_water_contact.gd",
    "godot/src/rendering/water_surface.gd",
    "godot/src/rendering/water_params.gd",
    "godot/shaders/ocean_weather.gdshaderinc",
    "godot/shaders/ocean_waves.gdshaderinc"
  ],
  "verification": [
    "water-params",
    "ocean",
    "visual-cape"
  ]
}
```

<a id="squall"></a>
## 2026-12-20 · 迎浪时的遮挡和反射

[总设计](../../../GDD_V1.0.md) · [验证记录](../../development/2026-12-20_squall.md)

| 条款 | 实施与验证 |
|---|---|
| SEA-OCEAN-R63 | 两方案在透明通道写入水面深度。共用闪电方位、事件序号和时序。局部反射读取不透明物体颜色与深度，缺少对应画面时回退至环境光。 |

```ledger-update
{
  "feature_id": "SEA-OCEAN",
  "from_status": "partial",
  "status": "partial",
  "code_paths": [
    "godot/shaders/storm_reflection.gdshaderinc"
  ],
  "verification": [
    "visual-cape"
  ]
}
```

## 2026-12-21 · 鲸鱼接水

| 条款 | 实施与核验 |
|---|---|
| SEA-OCEAN-R64 | 原版水面读取两条鲸鱼的水平投影，按距离衰减细物体接触白边。visual-wild 检查跨区清空。两方案 water-params 通过。[验收记录](../../development/2026-12-21_pelagic_review.md) |

## 2026-12-21 · 飞鱼出水与抹香鲸下潜

[实机记录](../../development/2026-12-21_breach.md)

| 条款 | 实施与核验 |
|---|---|
| SEA-OCEAN-R65 | 原版及吸收式共享鲸身局部穿水距离和折射采样，按实际水下交点取范围。两方案实机切换并回看。 |

```ledger-update
{"feature_id":"SEA-OCEAN","from_status":"partial","status":"partial","code_paths":["godot/shaders/whale_water.gdshaderinc"],"verification":["water-params","visual-wild"]}
```
