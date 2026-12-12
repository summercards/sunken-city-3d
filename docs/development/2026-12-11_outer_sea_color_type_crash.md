# 开游戏抛 `assign Vector3 to Color`：外海色参数的读回类型

2026-12-11 · 关联 SEA-WEATHER（`DaylightRig`）、`99b696b2` 外海深蓝

## 现象

启动游戏（标题层 `_begin_title` 与读档 `load_game` 两条路）各抛一次：

```
SCRIPT ERROR: Trying to assign value of type 'Vector3' to a variable of type 'Color'.
   at: DaylightRig._apply_water (res://src/rendering/daylight_rig.gd:989)
   [1] apply (daylight_rig.gd:794)
   [2] _sync_restored_consumers (main.gd:4319) / _suspend_for_avatar_or_title (main.gd:4510)
```

进程退出码仍是 0，画面也出得来，所以容易被当成「游戏开不起来」而找不到入口。
实际后果是 `_apply_water` 在第 989 行中断：浅水/深水/外海三种体色的时段染色与
`illum` 收口全都没写进去，`_apply_offsets` 也没轮到，于是开游戏就看到一串红字，
水面停在基准色。07:00–11:00 走 `apply()` 早退分支，不进 `_apply_water`，所以只有
部分时段发作 —— 这也是它一直没被逮住的原因。

## 根因

`99b696b2` 给 `shaders/water.gdshader` 新增了 `uniform vec3 outer_sea_color`
（不带 `source_color`），同时把它加进 `WATER_KEYS` 与 `_apply_water` 的

```gdscript
"body_shallow", "body_deep", "outer_sea_color":
    var body: Color = value
```

同一个分支里两个键的读回载体不一样：

| uniform | hint | `get_shader_parameter()` 返回 |
|---|---|---|
| `body_shallow` / `body_deep` | `source_color` | `Color` |
| `outer_sea_color` | 无（加了会被二次转线性，深蓝压成墨黑，见 `OCEAN_RENDERING.md`） | `Vector3` |

`var body: Color = value` 对 `Vector3` 是硬类型转换，运行时直接抛错，不给 `null`。
`_base[TARGET_WATER]` 由 `_sync_water_material()` 逐键 `get_shader_parameter()` 抄来，
所以这个 `Vector3` 一定进得去。

## 修法

`godot/src/rendering/daylight_rig.gd`：新增 `static func _as_colour(value) -> Color`，
`Color` 原样返回、`Vector3` 按 RGB 收口成不透明色、其余回落白色；第 989 行改为
`var body := _as_colour(value)`。写回方向不用改 —— `set_shader_parameter` 对 `vec3`
接受 `Vector3` 也接受 `Color`。

## 验证

- 真实渲染启动 `--quit-after 150`：修前 2 处 `SCRIPT ERROR`，修后 0 处，exit 0。
- `run_verification.py daylight water-layer` PASS；`lighting-panel` 66 项 1 失败与
  2026-12-05 分诊记录的是同一处（`light_slots.cfg` 写回不像资源文本），stash 掉本次
  改动跑基线核对，同为 66/1，不是本次引入。
- `water-params` FAIL 17 条（`outer_sea_*` 5 项、`haze_*` 5 项等「着色器里有、清单里没有」）
  在未改动的 HEAD 上同样 FAIL，属 `99b696b2` 的遗留：新 uniform 没登记进
  `water_params.gd` 的面板清单。补清单会新增面板控件、牵动布局验收，另开一轮处理，
  本次不动。

证据：`sea-work/verification/20261211-112411-fix-outer-sea-color-fdedc9/`，
基线对照 `20261211-112533-baseline-water-params-ab652d/`、`*-baseline-lighting-panel*`。
