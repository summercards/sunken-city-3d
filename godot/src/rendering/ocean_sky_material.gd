extends ShaderMaterial
class_name OceanSkyMaterial
## 带云的海面天空材质，接口与 `ProceduralSkyMaterial` 兼容。
##
## 为什么需要这一层：`daylight_rig.gd`、`color_grade_panel.gd`、
## `tools/check_light_params.gd` 三处都用「是不是 ProceduralSkyMaterial」
## 判断能不能调天空，并按引擎属性名读写（`sky_top_color` 等）。
## 直接换成 ShaderMaterial，这三处会**静默失效** —— 不报错，天空不再随时段
## 变色、面板滑块不动、检查脚本报「读不到出厂值」。那是最难查的一类坏法。
##
## 做法：把着色器 uniform 用同名属性暴露出来。`get` / `set` 拦下这些名字，
## 转成 `get_shader_parameter` / `set_shader_parameter`；其余属性照常走父类。
## 面板与昼夜装置读写的还是「属性」，一行都不用改。
##
## 落盘时 `ResourceSaver` 写的是 `shader_parameter/*` 行（着色器 uniform 在
## .tres 里就是这个名字）—— 下面 `_get_property_list` 只声明 `PROPERTY_USAGE_EDITOR`，
## 没有 STORAGE，所以桥接出来的属性不会被另存一份，.tres 保持原样。
##
## ## 必须桥接「昼夜装置会写的每一个键」，不能只桥兼容名
##
## 第一版只桥了与 ProceduralSkyMaterial 同名的七项，云/霾那四项留在 uniform
## 接口上。后果有两处，都不报错：
##
##   1. `DaylightRig._write_base()` 用 `set()` 把基准铺回场景，07:00–11:00 走
##      的正是这条早退分支 —— 云/霾四项写不进去被静默丢弃，于是夜里的霾色和
##      云色一路带到第二天上午，09:00 永远回不到 authored 基准。
##   2. `tests/test_daylight_rig.gd` 用 `obj.get(key)` 逐项核对基准，拿到 null
##      后协程直接中断、进程挂满超时（exit 124）—— 一个「测试没跑起来」而不是
##      「断言红」的失败。
##
## 所以 `EXTRA_KEYS` 要和 `DaylightRig.SKY_EXTRA_KEYS` 对齐。漂移由
## `tools/probe_sky_adapter.gd` 的断言守着，不靠人记。

## 与 ProceduralSkyMaterial 同名的七项。昼夜装置的 SKY_KEYS 与面板「天空盒」
## 分组都碰这些名字。
const COMPAT_KEYS := [
	"sky_top_color", "sky_horizon_color",
	"ground_bottom_color", "ground_horizon_color",
	"sky_curve", "sun_curve", "sun_angle_max",
]

## 带云天空多出来的、昼夜装置也要随时段走的六项（霾色/霾量、三层厚云体积色、星光）。
## **必须与 `DaylightRig.SKY_EXTRA_KEYS` 逐项一致**（probe_sky_adapter.gd 会断言）。
const EXTRA_KEYS := [
	"haze_color", "haze_strength", "cloud_lit", "cloud_mid", "cloud_shade", "star_strength",
]

## 全部走属性桥接的名字。
const BRIDGED_KEYS := COMPAT_KEYS + EXTRA_KEYS

## 着色器里的出厂值。必须与 `shaders/ocean_sky.gdshader` 的 uniform 默认值逐项
## 一致 —— 改着色器默认值时记得改这里，否则面板显示的基准会骗人。
const DEFAULTS := {
	"sky_top_color": Color(0.02, 0.36, 0.72, 1.0),
	"sky_horizon_color": Color(0.24, 0.66, 0.86, 1.0),
	"ground_bottom_color": Color(0.02, 0.14, 0.28, 1.0),
	"ground_horizon_color": Color(0.32, 0.64, 0.78, 1.0),
	"sky_curve": 0.28,
	"sun_curve": 0.12,
	"sun_angle_max": 5.0,
	"haze_color": Color(0.46, 0.72, 0.84, 1.0),
	"haze_strength": 0.30,
	"cloud_lit": Color(0.95, 0.93, 0.84, 1.0),
	"cloud_mid": Color(0.52, 0.68, 0.83, 1.0),
	"cloud_shade": Color(0.30, 0.46, 0.68, 1.0),
	"star_strength": 0.0,
}


## 和 cloud_time 一样，天气是运行时输入，不进入时段面板的颜色基准。
func set_sea_weather(weather: Vector4, drift: Vector2) -> void:
	var previous: Variant = get_shader_parameter("sea_weather")
	if weather == Vector4.ZERO:
		if previous is Vector4 and previous != Vector4.ZERO:
			set_shader_parameter("sea_weather", null)
			set_shader_parameter("weather_offset", null)
		return
	if not (previous is Vector4) or previous != weather:
		set_shader_parameter("sea_weather", weather)
	set_shader_parameter("weather_offset", drift)


func _get(property: StringName) -> Variant:
	if BRIDGED_KEYS.has(String(property)):
		var value: Variant = get_shader_parameter(String(property))
		# 材质里没显式写过这一项时 `get_shader_parameter` 返回 null，而不是着色器
		# 的默认值。面板拿 null 当「读不到」，滑杆就停在端点、看着像坏了；昼夜
		# 装置抓基准时拿到 null，那一项整天都不再随时段变化。回落到默认值。
		if value == null:
			return DEFAULTS.get(String(property))
		return value
	return null


func _set(property: StringName, value: Variant) -> bool:
	if BRIDGED_KEYS.has(String(property)):
		set_shader_parameter(String(property), value)
		return true
	return false


func _get_property_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key in BRIDGED_KEYS:
		# 只给 EDITOR，不给 STORAGE：落盘仍由 ShaderMaterial 自己写
		# `shader_parameter/*` 行，桥接属性不会被另存一份。
		var usage := PROPERTY_USAGE_EDITOR
		if key.ends_with("color") or key in ["cloud_lit", "cloud_mid", "cloud_shade"]:
			# 天空/云色不透明：与 water.tres 里那批 `source_color` 一致，用 NO_ALPHA。
			out.append({"name": key, "type": TYPE_COLOR,
				"hint": PROPERTY_HINT_COLOR_NO_ALPHA, "hint_string": "", "usage": usage})
		elif key == "sun_angle_max":
			out.append({"name": key, "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE,
				"hint_string": "0,90,0.1", "usage": usage})
		else:
			out.append({"name": key, "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE,
				"hint_string": "0,1,0.01", "usage": usage})
	return out
