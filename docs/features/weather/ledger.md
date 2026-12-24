# SEA-WEATHER · 天气 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-weather) · [功能文档](spec.md)

## 登记头

```json
{
  "feature_id": "SEA-WEATHER",
  "status": "implemented",
  "owner": "WeatherService / WeatherPresenter",
  "code_paths": [
    "godot/src/weather",
    "godot/assets/data/weather.json",
    "godot/shaders/sea_rain.gdshader",
    "godot/tests/test_sea_weather.gd",
    "godot/tools/record_sea_weather.gd"
  ],
  "verification": [
    "framework-modules",
    "framework-integration",
    "daylight",
    "sea-weather",
    "visual-sea-weather",
    "visual-weather"
  ]
}
```

## 设计承接与实施条目

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-WEATHER-R01 | 已实现 | [本轮专项记录](../../development/2026-10-27_modular_framework.md) |
| SEA-WEATHER-R02 | 模块确定性与跨进程恢复通过 | [本轮专项记录](../../development/2026-10-27_modular_framework.md) |
| SEA-WEATHER-R03 | 真实渲染晴天/雨夜及接口检查通过 | [本轮专项记录](../../development/2026-10-27_modular_framework.md) |
| SEA-WEATHER-R04 | 本阶段只提供查询，不施加生产效果 | [本轮专项记录](../../development/2026-10-27_modular_framework.md) |
| SEA-WEATHER-R05 | 屏幕夜色退役，真实光照接管 | [本轮实测](../../development/2026-10-28_daylight_sleep.md) |

## 当前接口清单

`configure(config)` 设置 duration_seconds（默认240秒）与 seed（默认3701）；`tick(delta)` 推进；`set_weather(kind)->bool` 拒绝未知类型；`query()` 返回 kind/label/rain/cloud/remaining；`changed(snapshot)` 通知；`paused` 由会话暂停管理。WeatherPresenter.present 消费数值并绘制。

快照 `weather` 包含 kind、remaining、seed、duration。使用确定性随机序列，剩余时间不会读取系统墙钟。WeatherPresenter 仅绘制屏幕氛围；天气规则不访问 Farm、Inventory、Main、HUD 或海水材质。

## 资源归属

本次使用程序绘制氛围，未新增或虚构美术 AssetID。后续天气贴图、声音从[资产总入口](../../../assets/registry/README.md)登记相应分账本。

## 遗留与下一步

已提供基础天气系统和晴/云/雨氛围；体积云、粒子风雨、季节、风浪和生产效果属于后续内容。本阶段 implemented 不表示跨平台视觉已完整验收。

## 变更记录

- 2026-10-27：从时间/天气规划拆分独立所有者、配置、快照和验证入口；原时间 R01–R03 保持条款承接；新增天气 FeatureID。
- 2026-10-27：模块测试、跨进程存档和真实渲染证据见[交付记录](../../development/2026-10-27_modular_framework.md)。
- 2026-10-27：屏幕氛围层重做（R05）。旧实现 `(1-daylight)×0.32` 线性曲线配 `Color(0.08,0.15,0.30)` 蓝色叠加，开局 08:00 即有 0.16 压暗、18:00 后一路 0.32、雨天再叠 0.06，整幅画面永久带一层发蓝的灰。改为三次方曲线 + 近黑色偏 + 上限 0.24，白天严格归零；阴云项改为只乘 daylight。新增 `weather-tint` 专项把数值契约变成会失败的断言。详见[本轮记录](../../development/2026-10-27_weather_screen_tint.md)。
- 2026-10-28：天气成为光照调参的配置分类（R06）。`daylight_rig.set_scene_context(season, weather)` 由 `weather_service.changed` 驱动，三种天气各存一套分时段偏移。天气规则、种子、剩余时间与生产效果均未改。详见[本轮记录](../../development/2026-10-28_daypart_lighting_panel.md)。
- 2026-10-28：面板可在游戏天气为晴时预览多云/雨那一套偏移（R07）。修的是「点多云画面不变、滑杆像死的」——`_apply_offsets` 原来只读游戏实际天气，而 `weather.json` 是 `mode=fixed`，`cloudy|rain` 的 offsets 在游戏里永远读不到。现在面板经 `DaylightRig.set_preview(hour, season, weather)` 接管渲染上下文，`WeatherService` 一个字不改，关面板一次放掉三项。详见[本轮记录](../../development/2026-10-28_weather_preview_context.md)。

## 2026-10-28 天气作为光照调参分类

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-WEATHER-R06 | 已实现；`changed` 订阅在 `main._setup_daylight`，天气切换只换偏移不换规则 | `daylight` 194项 + `visual-weather` 真实渲染 |
| SEA-WEATHER-R07 | 已实现；面板点选即切渲染上下文，游戏天气状态不被改写，关面板恢复 | `lighting-panel` 61项（44→61）+ `lighting-params` 221项（天气 id 表三处对账） |


## 2026-10-28 天气固定为晴

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-WEATHER-R07 | 已实现；`mode=fixed`，`fixed_kind=clear`，`tick` 不轮换 | `dock-seed` 1 项断言（固定不变、无雨线） |
| SEA-WEATHER-R08 | 已实现；旧档雨不沿用，v2 存档可恢复显式天气 | `dock-seed` 2 项断言 |

接口变化：`configure` 新增 `mode` / `fixed_kind`；`to_dict` 增加 `version`。其余查询与信号未改，`framework-modules` 的 tick 分段/恢复断言仍通过。

[本轮记录](../../development/2026-10-28_dock_seed_weather_asset_fix.md)。

## 2026-11-11无损性能优化第一批

承接 SEA-WEATHER-R02/R03/R05 及固定晴天条款；登记 JSON、status、原天气规则和历史保持。

- Weather 晴天停止表现层 process 与重复重绘，不停止 WeatherService 模拟，也不丢失表现相位。
- Main 通过 `advance_time(delta)` 推进天气表现相位，不读取墙钟；室内不提交室外 zone/water 表现时，weather 模拟相位与 `water.time` 仍保持推进。
- 固定晴天配置、轮换与存读确定性、离线冻结、会话暂停和天气不暗中影响生产的边界不变。
- 主线程已提供 `performance-equivalence` 19/0；本次只回填该批结果，不新增测试或复跑，不借旧 `visual-weather` 结果预签本批雨线/昼夜画面。

[主记录](../../development/2026-11-11_performance_optimization.md)由主线程建立；最终视觉、存档及经营回归仍处理中，本节不预签。

## 2026-12-05 `verified` 评估（未通过）

承接 R01–R08。为签 `verified` 实跑当前基线：`framework-modules`、`framework-integration`、
`daylight`、`visual-weather`（真实渲染）、`lighting-params` 全部通过（2026-12-05 01:58，exit 0）。
两项未过：

- `lighting-panel` 66 项 1 失败：状态栏写回结果不像资源文本（`light_slots.cfg` 写回后已还原原文件）。
- `dock-seed` 崩在 `undefined function _update_walk`——R08「旧档雨不沿用 / v2 显式天气」的唯一证据在这条套件里。
  该函数随 `36f9803c` 的管线替换被删，见[退役接口分诊](../../development/2026-12-05_verified_readiness.md)。

因此登记头保持 `implemented`，不升 `verified`；要件见分诊记录「签署前置条件」。

## 2026-12-11 外海色读回类型中断 `_apply_water`（修复）

承接 SEA-WEATHER-R06 的渲染消费端。`99b696b2` 给水面着色器新增
`uniform vec3 outer_sea_color`（不带 `source_color`）并把它接进 `_apply_water` 的
体色分支，而该分支写死 `var body: Color = value` —— 无 hint 的 `vec3` 读回是
`Vector3`，标题层与读档各抛一次 `assign Vector3 to Color`，整段体色染色连同
`_apply_offsets` 被中断（进程仍 exit 0，表现为「开游戏一片红字、水色不对」）。
改为经 `_as_colour()` 收口后，真实渲染启动 0 处脚本错误。

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-WEATHER-R06 | 已修复；`body_*`（`Color`）与 `outer_sea_color`（`Vector3`）统一按 RGB 收口，写回方向不变 | `daylight` PASS + `water-layer` PASS + 真实渲染启动 `--quit-after 150` 0 `SCRIPT ERROR` |

遗留（不计入本次修复）：`water-params` 17 条「着色器里有、清单里没有」在未改动的
HEAD 上同样失败，属 `99b696b2` 新增 `outer_sea_*` / `haze_*` 未登记进面板清单；
`lighting-panel` 66 项 1 失败与 2026-12-05 分诊记录同源。两者均已 stash 基线对照确认。

[本轮记录](../../development/2026-12-11_outer_sea_color_type_crash.md)。


## 2026-12-20 · 分区天气与海浪

[海况与调节](../weather/sea_regions.md) · [核验记录](../../development/2026-12-20_sea_weather.md)

| 条款 ID | 实施与证据 |
|---|---|
| SEA-WEATHER-R09 | 已接入。sea-weather 覆盖 29 区、分步、读档、切区与风向。 |
| SEA-WEATHER-R10 | 已接入。visual-sea-weather 检查自动过渡、切区、海雾、船位和夜雨。 |

<a id="fleet"></a>
## 2026-12-20 · 风浪与船型抗浪

[本轮实现与验证](../../development/2026-12-20_fleet.md)

| 条款 | 实施与核对 |
|---|---|
| SEA-WEATHER-R11 | Main 从当地天气计算风浪强度，ShipService 合并船型和器械抗浪值，Boat 应用于航速和摇摆。不同船沿用同一片海面的波高。 |

<a id="voyage"></a>
## 2026-12-20 · 暴风雨与大风浪

[总设计](../../../GDD_V1.0.md) · [实机验证](../../development/2026-12-20_voyage.md)

| 条款 | 实施与验收 |
|---|---|
| SEA-WEATHER-R12 | WeatherService 以本地预报混合暴风雨强度，气象名称与停航同步。P 页可选暴风雨，恢复自动后回到当地预报。旧档继续用原天气类别和周期种子恢复。 |

```ledger-update
{
  "feature_id": "SEA-WEATHER",
  "from_status": "implemented",
  "status": "implemented",
  "code_paths": [
    "godot/src/weather/weather_service.gd",
    "godot/src/weather/weather_presenter.gd",
    "godot/src/debug/sea_weather_page.gd",
    "godot/src/rendering/daylight_rig.gd"
  ],
  "verification": [
    "sea-weather",
    "daylight",
    "visual-voyage"
  ]
}
```

<a id="cape"></a>
## 2026-12-20 · 东边的风暴和南北大雾

[总设计](../../../GDD_V1.0.md) · [验证记录](../../development/2026-12-20_cape.md)

| 条款 | 实施与验收 |
|---|---|
| SEA-WEATHER-R13 | 29 区气候表、区域切换、旧档天气复原和 P 页均执行同一范围。巨沟不能调晴。大雾 16 米后增强，48 米外遮蔽远景。 |

```ledger-update
{
  "feature_id": "SEA-WEATHER",
  "from_status": "implemented",
  "status": "implemented",
  "code_paths": [
    "godot/src/weather/weather_service.gd",
    "godot/src/debug/sea_weather_page.gd",
    "godot/assets/data/weather.json",
    "godot/shaders/ocean_sky.gdshader",
    "godot/shaders/sea_rain.gdshader"
  ],
  "verification": [
    "sea-weather",
    "daylight",
    "visual-cape"
  ]
}
```

<a id="squall"></a>
## 2026-12-20 · 船、海面和雨线

[总设计](../../../GDD_V1.0.md) · [验证记录](../../development/2026-12-20_squall.md)

| 条款 | 实施与验证 |
|---|---|
| SEA-WEATHER-R14 | 海面先绘制并写入深度，后绘制的雨体保留深度测试。实机在两个方案各冻结同一帧切换雨体，比较画面下部的雨线变化。 |

```ledger-update
{
  "feature_id": "SEA-WEATHER",
  "from_status": "implemented",
  "status": "implemented",
  "code_paths": [
    "godot/shaders/storm_sky.gdshaderinc"
  ],
  "verification": [
    "visual-cape"
  ]
}
```
