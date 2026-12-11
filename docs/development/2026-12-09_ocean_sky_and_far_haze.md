# 带云天空与远海大气雾

交付日期：2026-12-09。范围：把纯渐变的天空换成带云 + 海平线霾带的天空着色器，远海加一层由近及远渐浓的大气透视雾，让海与天在海平线处收口成同一个颜色。

## 需求

用户给了参考图（1200×600 横向海景），要求两件事：

1. 天空的感觉做成参考图那样 —— 头顶饱满钴蓝，往下被暖白/奶油色霾洗淡，海平线处有一层明显的大气雾带把海和天缝在一起，积云暖白受光。
2. 远海的海平面效果也处理，带有一层大气雾。

第二轮用户补充「我相信你的审美」，所以参数与实现方案由本轮自行判断，不逐项确认。

参考图量化（`/tmp/sea_ref/ref_rot.png`）：天空顶约 `#2aa5c6`、海平线处约 `#d8cfa8`（暖奶油色霾）、海面约 `#4f9bb5`；海天交界 y=302→306 有柔和过渡。

## 交付内容

### 新增

| 文件 | 作用 |
|---|---|
| `godot/shaders/ocean_sky.gdshader` | `shader_type sky`。钴蓝→地平线渐变 + 海平线暖霾带 + 五层 value-noise fbm 积云。cubemap pass 走无云渐变，避免一朵亮云把整个场景的环境光带偏。 |
| `godot/src/rendering/ocean_sky_material.gd` | `OceanSkyMaterial`（`extends ShaderMaterial`）。属性桥接适配层，见下文「为什么需要适配层」。 |
| `godot/tools/probe_horizon.gd` | 4 机位海平线探针，打印 10 个取样点 RGB。 |
| `godot/tools/probe_sky_smoke.gd` | 天空着色器编译冒烟测试。 |
| `godot/tools/probe_sky_adapter.gd` | 适配层 37 项断言，含「桥接表与 `DaylightRig.SKY_EXTRA_KEYS` 对齐」双向检查。 |
| `godot/tools/probe_sky_variants.gd` | 一次启动内对比多组天空参数。 |

### 修改

- `godot/assets/materials/ocean_sky.tres`：`ProceduralSkyMaterial` → `ShaderMaterial` + `ocean_sky_material.gd`。`uid` 保持不变（`world_env.tres` 引用它）。原文件备份为 `ocean_sky.tres.bak-procedural`。
- `godot/shaders/water.gdshader`：新增 `group_uniforms atmosphere`（`haze_enabled` / `haze_color` / `haze_start` / `haze_falloff` / `haze_strength`）。雾应用放在泡沫合成**之后**：远海的浪花白沫同样该被空气吃掉，不能在雾里还亮着。
- `godot/assets/materials/water.tres`：新增对应 5 行参数。
- `godot/src/rendering/daylight_rig.gd`：认新材质；云/霾随时段走；水面雾色与天空霾色同步。
- `godot/src/rendering/color_grade_panel.gd`：`_sky` 声明类型放宽到 `Material`，`_ensure_sky()` 认 `OceanSkyMaterial`。
- `godot/tools/check_light_params.gd`：`probe_sky` 从另建临时实例改为读真实场景材质。
- `godot/tools/probe_light_panel.gd`：天空断言不再硬 cast `ProceduralSkyMaterial`。
- `godot/src/bootstrap/main.gd`：`_process` 推进 `cloud_time`。

## 为什么需要适配层

`daylight_rig.gd`、`color_grade_panel.gd`、`tools/check_light_params.gd` 三处都用 `is ProceduralSkyMaterial` 判断能不能调天空，并按引擎属性名读写（`sky_top_color` 等）。直接换成 `ShaderMaterial`，这三处会**静默失效** —— 不报错，天空不再随时段变色、面板滑块不动、检查脚本报「读不到出厂值」。

所以 `OceanSkyMaterial` 把着色器 uniform 用同名属性暴露出来：`get`/`set` 拦下这些名字转成 `get_shader_parameter`/`set_shader_parameter`，其余照常走父类。面板与昼夜装置读写的还是「属性」。

`_get_property_list()` 只声明 `PROPERTY_USAGE_EDITOR`、不给 `STORAGE`，所以落盘仍由 `ShaderMaterial` 自己写 `shader_parameter/*` 行，桥接属性不会被另存一份。

### ⭐ 适配层必须桥接「昼夜装置会写的每一个键」

第一版只桥了与 `ProceduralSkyMaterial` 同名的七项，云/霾那四项留在 uniform 接口上。后果有两处，**都不报错**：

1. `DaylightRig._write_base()` 用 `set()` 把基准铺回场景，而 07:00–11:00 走的正是 `apply()` 的早退分支 —— 云/霾四项写不进去被静默丢弃，于是**夜里的霾色和云色一路带到第二天上午，09:00 永远回不到 authored 基准**。
2. `tests/test_daylight_rig.gd` 用 `obj.get(key)` 逐项核对基准，拿到 null 后协程直接中断、进程挂满超时（exit 124）—— 一个「测试没跑起来」而不是「断言红」的失败。

修复：`EXTRA_KEYS` 桥上这四项，并在 `probe_sky_adapter.gd` 里断言它与 `DaylightRig.SKY_EXTRA_KEYS` 双向对齐（漂移的写法是「改了装置忘了改适配层」或反过来，两边都不报错）。

## 霾色随时段的公式（三版）

| 版本 | 公式 | 问题 |
|---|---|---|
| 一 | `haze_base.lerp(horizon, 0.7)` 无条件 | 09:00 时 warm=night=0，地平线色本身偏蓝 `(0.62,0.80,0.88)`，混完霾变蓝灰 —— 参考图里那圈暖奶油色整天都不在。**之前探针量出来是对的，纯属写回被静默丢弃的意外。** |
| 二 | `haze_base + (horizon - horizon_base) * 0.7` 纯位移 | 白天逐位回到基准了，但深夜地平线只位移 −0.5 左右，奶油底色几乎原样留着 —— 实测夜里霾 `(0.505,0.376,0.249)`，比第一版还亮（`0.309`）。 |
| 三（现行） | `haze_base.lerp(horizon, 0.7 * max(warm, night))` | 白天权重 0 → 霾就是 authored 的奶油色；黄昏/深夜按 0.7 跟着地平线走。09:00 回到基准由 `apply()` 早退分支 + `_write_base` 保证。 |

另外 `_write_haze()` 单独抽出来：07:00–11:00 不进 `_apply_sky`，不同步的话水面会留着黎明/深夜那一版的雾色整整一个上午，海平线上下对不上。

## 调参过程中踩过的坑

- **云阈值**：第一版写 `1 - coverage`，0.42 覆盖率得阈值 0.58，而五层 fbm 实测 p80 分位才 0.59 —— 整片天都被判成云，糊成灰白。改 `mix(0.62, 0.34, coverage)`，软边收窄到 0.14（fbm 实测分布：min 0.103 / max 0.859 / 中位 0.480，40k 采样）。
- **太阳光晕**：第一版 `pow(sun_amount, 1/sun_curve*0.08)` 指数算出来只有 0.67，是一条铺满整个天球的曲线，在正天顶也贡献约 0.25 亮度。实测逐句拆解：A（只输出天顶色）`#0084d9` → B（加渐变）`#67a3dd` → C（加光晕）`#afc6e4`。改 `pow(sun_amount, 220.0)`，增益 0.25→0.12。
- **云内暗斑**：`towards_sun = fbm(uv + sun_uv) - field` 在云团内部会出现大负值，直接乘 2.6 用作受光量，打出 `#2a3e68`（比天顶还暗）。改 `clamp(±0.05) * 4.0`，受光量下限 0.30。
- **云被染成肉色**：`cloud = mix(haze_color, cloud, ...)` 把暖霾色混进了**每一朵**云 —— 霾是贴海平线那一圈的东西，不该爬到头顶。改混天空自身在该方向的颜色。
- **远海雾过浓**：第一版 `haze_start=120, falloff=190, strength=0.92`，300 m 外海面全白，海的蓝色只剩近处一条。改 `260 / 260 / 0.86`。
- **云静止不动**：`cloud_time` 全工程无任何代码推进。接到 `main.gd._process`，用真实时间 `_t`（不受游戏时钟暂停影响）。float32 精度：连续运行 1000 小时最细 fbm 层 ULP = 0.0312，仍小于 0.05 阈值，未加取模保护。

## 实测

改前基线：天空天顶 `#4691d0` → 地平线 `#d4e7ec`（纯渐变，无云）；**海平线硬边** y=468 `(169,206,214)` → y=472 `(85,154,183)`，一个像素完成切换。

改后（`probe_horizon.gd`，10:00，1600×900）：

| 位置 | 改前 | 改后 |
|---|---|---|
| 天空（平视顶部） | `#4691d0` | `#a3c3e5`（含云） |
| 抬头看天 | 纯渐变 | `#94b7e4` ~ `#cfd8ea`，云白、无暗斑、无肉色 |
| 海平线上方 | `#d4e7ec` | `#e3e9ea` ~ `#e7ebea`（奶油霾） |
| 海平线 y=476 | 硬切 | `#c7cdca` 渐变 |
| 近海 | `(84,154,182)` | `#799fac`（未受影响） |

## 验证

| 检查 | 结果 |
|---|---|
| `daylight` | **PASS**（修复前 FAIL exit=124） |
| `lighting-params` | **PASS** |
| `probe_sky_adapter.gd` | **37 checks, 0 failures** |
| `check_material_params.py` | OK — 10 份登记材质、71 份材质文件 |
| `lighting-panel` | 66 checks, **1 failures** —— 既有基线，见下 |
| `visual-atmosphere` / `visual-home-lighting` | 既有基线，见下 |

### 既有基线（隔离工作树 `git worktree add` 到 HEAD `be00d554` 实测对照确认）

- `lighting-panel`：`FAIL 状态栏说清了改动存在 light_slots.cfg（写回结果不像资源文本，已还原原文件）`。根因是 `_on_water_save` 的兜底自检把「文件里含 `shader_parameter/u_ripples`」当成夹带运行时参数的证据，而这一行在 HEAD 的 `water.tres` 第 18 行就有 → 必然误判还原。**与本轮改动无关。**
- `visual-atmosphere` / `visual-home-lighting`：同样 3 项 FAIL + 同样 `Invalid access to property or key 'ribbon'`（`main.gd` 在 HEAD 就没有这个属性）。**与本轮改动无关。**

## 清理

本轮自建的 7 个临时排查脚本 `godot/tools/_sky_color_test{..7}.gd`（23:34–23:40 创建，未跟踪，无任何引用）已删除。

---

## 2026-12-10 重制：夏日厚积云群、清新远海海平线与全天时段联动

### 复盘上一版翻车原因

玩家贴出实机 22° 俯视截图后，直接暴露出上一版四个根本问题：

1. **顶部过曝发白**：`world_env.tres` 固定了 `tonemap_exposure = 1.17`、`adjustment_brightness = 1.11`，叠加 `haze_color = (0.90, 0.88, 0.76)` 与 `haze_height = 0.085`，在玩家日常 22° 俯角只能看到的低空 `elev ∈ 0°..3.5°` 区间，整片天空被打成死白过曝的亮带。
2. **游戏里看不到云**：平面投影云在 `up < 0.16` 做了淡出，且只能画头顶薄片，画不出参考图那种从海平线尽头拔地而起的「厚积云群」。
3. **海平面太近且接缝发暗**：`OrbitCam.cam_far = 600 m` 过早截断了半径 2048 m 的水面网格；且水面最终输出乘 `exposure_comp = 0.66`，直接把天空 `haze_color` 塞进水面 `color` 会比紧邻的海平线天空暗一截。
4. **夜晚太黑**：`Presets` 在深夜把 `background_energy_multiplier` 压到 `0.16`，原夜空色 `(0.012, 0.020, 0.055)` 再乘 `0.16` 后几乎纯黑，与可读的月光蓝海面脱节。

### 本轮重制设计

- **`godot/shaders/ocean_sky.gdshader`**（彻底重写）：
  - **1:1 等比例角度空间 + 圆球弧冠轮廓（`dome_ridge_tile`）**：以半圆弧包络拼接大/中积云头，数学上单值连续，既彻底消除横向扁条、孤立浮蛋和云内针孔，又避免普通 1D 噪声拉出三角雪山尖峰。
  - **三层前后叠压厚积云群**（远景巨型主云塔 + 中景蓬松云群 + 低空远海云脚），配合 2D 等比例多尺度泡状鼓包法线照明 + 凹缝环境遮蔽，雕出 `cloud_lit`（干净微暖白亮顶）→ `cloud_mid`（清透浅灰蓝腰）→ `cloud_shade`（沉稳青蓝暗腹）三层厚涂立体感。
  - **天空与海平线清新标定**：反向补偿 `exposure=1.17` + `brightness=1.11`，海平线雾带压薄到 `haze_height = 0.014`、`haze_color = (0.48, 0.74, 0.79)`，抬头不再过曝；太阳盘收窄为约 1.2° 精致亮盘。
  - **深夜星空**：新增 `star_strength` uniform，夜晚按 `background_energy_multiplier = 0.16` 补偿输出柔和闪烁星光。
- **`godot/src/camera/orbit_camera.gd`**：`cam_far` 从 `600.0` 提升到 `1600.0`，让远海自然延展至真正海平线。
- **`godot/shaders/water.gdshader` + `godot/assets/materials/water.tres`**：
  - `haze_start = 220` / `haze_falloff = 620` / `haze_strength = 0.90`，950–1520 m 做 `horizon_seal` 收口；
  - 将天空 `haze_color` 除以 `exposure_comp` 对齐渲染亮度，白天冷蓝霾时中远海加清透水青过渡、清晨/黄昏暖霞时直接顺滑衔接晚霞海天，彻底消除海平线暗缝。
- **`godot/src/rendering/ocean_sky_material.gd` + `godot/src/rendering/daylight_rig.gd`**：
  - `EXTRA_KEYS` 与 `SKY_EXTRA_KEYS` 扩充至 6 项：`haze_color` / `haze_strength` / `cloud_lit` / `cloud_mid` / `cloud_shade` / `star_strength`；
  - 全天六时段完整联动：清晨（蜜桃金亮顶 + 淡薰衣草云腰 + 蓝紫晨空）、上午（夏日清透青蓝 + 暖白厚云）、正午（略压云顶与加深天顶蓝防 `sky_energy=1.18` 过曝）、黄昏（暖橘晚霞云冠 + 玫紫暗腹 + 紫橙天幕）、深夜（抬升夜间基准以补偿 `0.16` 能量倍率，呈现丝绒月光深蓝夜空 + 繁星 + 柔和夜云轮廓）。

### 验证（2026-12-10）

- 5 时段渲染实测（06:00 / 10:00 / 13:00 / 17:30 / 22:00，1600×900，涵盖玩家同款 22° 俯角、平视海平线、抬头视角），0 shader 报错，全时段无过曝、无浮蛋、无针孔、海天无缝衔接。
- `probe_sky_adapter.gd`：**45 checks, 0 failures**
- `check_material_params.py`：**OK**（10 份登记材质、71 份材质文件）
- `check_test_api.py`：**PASS**（0 problems）
- `run_verification.py daylight lighting-params --label sky-v8-final`：**daylight PASS / lighting-params PASS**（证据 `sea-work/verification/20261210-114631-sky-v8-final-ace297`）

---

## 2026-12-10 升级：`gemini-nano-banana-3` 实绘厚积云贴图 + 法线图 + 深度图实时重光照

### 升级动机

纯程序化噪声/弧冠包络虽解决了过曝与结构问题，但大块积云的细腻花椰菜笔触与绘画级美感仍不及参考图。按用户指示，将本地 `sofunny-image` 技能更新至 `v1.6.0`（支持 `gemini-nano-banana-3`），基于原始江之电参考图直接生成两组互补的 4:1 全景厚积云贴图，并配套生成像素对齐的 OpenGL 切线空间**法线图（Normal Map）**与**光学深度/厚度图（Depth/Thickness Map）**。

### 新增云彩资产（`godot/assets/textures/sky/`，统一打包为 2048×512 PNG + 360° 无缝羽化 + 4 轮透明边缘色扩张）

| 资产 | 用途 |
|---|---|
| `cumulus_a_albedo.png` / `cumulus_a_normal.png` / `cumulus_a_depth.png` | 远层巨型夏日积云塔（仰角 0°–23°，绕地平线 2 组视差慢漂） |
| `cumulus_b_albedo.png` / `cumulus_b_normal.png` / `cumulus_b_depth.png` | 中近层远海厚积云群（仰角 -0.2°–13.5°，错开相位与缩放，绕地平线 3 组视差慢漂） |

### 着色器与昼夜联动（`godot/shaders/ocean_sky.gdshader` + `ocean_sky.tres`）

- **切线空间实时动态法线光照**：在天球每像素构建 `(tangent_right, bitangent_up, -EYEDIR)` 切线基，将真实太阳方向 `LIGHT0_DIRECTION` 投影到切线空间与 `cloud_*_normal` 做 Half-Lambert 体积包裹光计算，叠加天穹顶光（`n_ts.y`）与原贴图细微笔触明度。
- **深度/厚度图双驱动**：
  - 厚实云底（高 depth 且低相对高度）自然压出沉稳体积腹影；
  - 纤薄云缘（低 depth）结合朝向太阳的前向散射，产生柔和次表面透光银边（`cloud_sss_strength = 0.42`）。
- **全天六时段无缝重映射**：最终光影系数映射到 `DaylightRig` 实时驱动的 `cloud_shade → cloud_mid → cloud_lit` 三层体积色，实现清晨粉紫蜜桃金、上午/正午清透暖白蓝灰、黄昏炽橘玫紫晚霞、深夜月光银蓝繁星的完整动态变化。

### 验证（2026-12-10 14:15）

- 5 时段渲染目检（06:00 清晨 / 10:00 上午 / 13:00 正午 / 17:30 黄昏 / 22:00 深夜，覆盖 22° 游玩俯角、平视海平线、抬头视角）：0 shader 报错；云彩层次饱满、轮廓细腻无黑边/接缝，早晚霞光与深夜月光星云均自然立体。
- `probe_sky_adapter.gd`：**45 checks, 0 failures**
- `check_material_params.py`：**OK**（10 份登记材质、71 份材质文件）
- `check_test_api.py`：**PASS**（0 problems）
- `run_verification.py daylight lighting-params --label sky-nb3-final`（证据 `sea-work/verification/20261210-141300-sky-nb3-final-3adbcb`）：
  - `lighting-params`：**PASS**
  - `daylight`：**237 checks, 0 failures**（exit=0；runner 标注一条与本轮无关的工作树其他模块日志 `SeaProps.fish_collected`）

---

## 2026-12-11 定稿：Marble 动画厚涂积云 + 中心 200 m 外深蓝海域

### 需求

按用户提供的新参考图（Marble 晴空海景）重制白天海平面与云层效果，并新增：**以世界中心 `(0, 0)` 往外半径 200 m 以外的海水颜色平滑渐变为参考图浓郁深蓝色**。

### 改动明细

- **动画厚涂云资产重制（`godot/assets/textures/sky/cumulus_{a,b}_{albedo,normal,depth}.png`）**：
  - 用裁剪后的 Marble 参考图驱动 `gemini-nano-banana-3` 生成两组互补的吉卜力/皮克斯厚涂风格 4:1 全景积云（A 组不对称双云塔、B 组居中宏大主云团 + 低矮侧翼，彻底消除构图重复），配对生成像素对齐法线图与深度图，打包 2048×512 PNG + 无缝羽化 + 4 轮透明边色扩张。
  - 修复 `ocean_sky.gdshader` 中 `fract(u)` 接缝处自动 mip 采样产生的 1px 细竖线：改为显式 `textureLod(..., 0.0)`。
- **天空色彩与海平线微光（`ocean_sky.gdshader` / `ocean_sky.tres` / `ocean_sky_material.gd` / `daylight_rig.gd`）**：
  - 白天对标参考图明澈钴青蓝天幕（`sky_top_color=(0.02,0.36,0.72)`、`sky_horizon_color=(0.24,0.66,0.86)`、`haze_color=(0.46,0.72,0.84)`、`haze_height=0.013`），云体积色为暖奶油白 + 长春花灰蓝影；早晚与深夜全时段联动保持同步更新。
- **半径 200 m 外深蓝海域（`godot/shaders/water.gdshader` / `water.tres` / `daylight_rig.gd`）**：
  - 新增 `outer_sea_enabled` / `outer_sea_center=(0,0)` / `outer_sea_radius=200.0` / `outer_sea_transition=120.0` / `outer_sea_color=(0.001,0.048,0.210)` / `outer_sea_strength=1.0`。
  - 200 m 以内保持原家园清透浅水/深水色不动；200 m 往外按 `smoothstep(200, 320, length(p - center))` 平滑过渡为浓郁深海钴蓝，并在外海适度衰减浅青掠射反射（`×0.42`）避免深海被 screen-blend 洗灰；`outer_sea_color` 接入 `DaylightRig.WATER_KEYS` 随时段联动变暗转暖。
  - 远海雾推远至 `haze_start=640` / `haze_falloff=720` / `haze_strength=0.68` 并加掠射门控，只在极远海平线收出一线清亮天际光，不把外海深蓝提前洗白。

### 验证（2026-12-11）

- 实机渲染目检（`outputs/sky_marble/01..07*.png`）：1px 接缝竖线彻底消除；200 m 半径内外水色径向过渡自然饱满；白天、清晨、黄昏、深夜四时段云层法线光影与海平线衔接均达标。
- `probe_sky_adapter.gd`：**45 checks, 0 failures**
- `check_material_params.py`：**OK**（10 份登记材质、71 份材质文件）
- `run_verification.py daylight lighting-params --label sky-marble-final`：**daylight PASS / lighting-params PASS**（证据 `sea-work/verification/20261211-010613-sky-marble-final-ff6e1c`）
