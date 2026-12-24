extends RefCounted
## 天气共用一个周期。海区和周期种子共同决定当地预报，进出区域不推进随机流。
signal changed(snapshot: Dictionary)

const KINDS := ["clear", "cloudy", "rain"]
const LABELS := {"clear":"晴", "cloudy":"多云", "rain":"雨"}
const SNAPSHOT_VERSION := 2
const HOME := "home_seabed"
const TYPES := ["clear", "cloudy", "fog", "rain", "gale", "tempest"]
const NAMES := {"clear":"晴", "cloudy":"多云", "fog":"海雾", "rain":"阵雨", "gale":"大风浪", "tempest":"暴风雨"}
const FIELDS := ["swell", "wind", "rain", "cloud", "mist", "tempest"]
const PRESETS := {
	"clear":   [0.15, 0.20, 0.00, 0.00, 0.00, 0.0],
	"cloudy":  [0.30, 0.32, 0.00, 0.65, 0.10, 0.0],
	"fog":     [0.20, 0.14, 0.00, 0.75, 0.88, 0.0],
	"rain":    [0.48, 0.59, 1.00, 0.92, 0.30, 0.0],
	"gale":    [0.86, 0.92, 0.38, 1.00, 0.42, 0.0],
	"tempest": [1.00, 1.00, 1.00, 1.00, 0.70, 1.0],
}
var kind := "clear"
var remaining := 240.0
var seed_value := 3701
var duration := 240.0
var fixed := false
var fixed_kind := "clear"
var paused := false
var region := HOME

var _regions: Dictionary = {}
var _initial_seed := 3701
var _transition_seconds := 16.0
var _crossing_seconds := 5.0
var _current: Dictionary = {}
var _following: Dictionary = {}
var _manual: Dictionary = {}
var _restored_kind := ""
var _blend_start: Dictionary = {}
var _blend_seconds := 0.0
var _blend_elapsed := 0.0
var _dragging := false

func configure(config: Dictionary) -> void:
	duration = clampf(float(config.get("duration_seconds", 240)), 10.0, 86400.0)
	seed_value = clampi(int(config.get("seed", 3701)), 1, 2147483646)
	_initial_seed = seed_value
	remaining = duration
	var mode := str(config.get("mode", "fixed"))
	fixed = mode == "fixed"
	var wanted := str(config.get("fixed_kind", "clear"))
	fixed_kind = wanted if wanted in KINDS else "clear"
	_regions = config.get("regions", {}).duplicate(true) if mode == "regional" else {}
	_transition_seconds = maxf(0.0, float(config.get("transition_seconds", 16.0)))
	_crossing_seconds = maxf(0.0, float(config.get("crossing_seconds", 5.0)))
	region = HOME
	_restored_kind = ""
	_manual.clear()
	_blend_start.clear()
	_refresh(fixed_kind if fixed else "clear")

func tempest_chance() -> int:
	if not _regions.has(region): return 0
	return int(_regions[region].weights[TYPES.find("tempest")])

func dense_fog_area() -> bool:
	return bool(_regions.get(region,{}).get("dense_fog",false))

func preset(name: String) -> Dictionary:
	if not PRESETS.has(name): return {}
	var values := {}
	for i in FIELDS.size():
		values[FIELDS[i]] = PRESETS[name][i]
	if name == "fog" and dense_fog_area(): values.mist = 1.0
	return values

func _next_seed(value: int) -> int:
	return (value * 48271) % 2147483647

func _classic(value: String) -> Dictionary:
	var result := preset(value)
	result.merge({"kind":value, "label":LABELS[value], "wind_dir":Vector2.RIGHT})
	result.cloud = 0.0 if value == "clear" else 1.0
	return result

func _forecast(seed_id: int) -> Dictionary:
	var climate: Dictionary = _regions[region]
	var random := RandomNumberGenerator.new()
	random.seed = (seed_id << 32) | region.hash()
	var ticket := random.randi_range(0, 99)
	var weather := "clear"
	for i in mini(TYPES.size(), climate.weights.size()):
		ticket -= int(climate.weights[i])
		if ticket < 0:
			weather = TYPES[i]
			break
	# 在新旅程开头保留阳光小屋的晴天。外海第一周期仍有各自的天气。
	if region == HOME and seed_id == _initial_seed: weather = "clear"
	var result := preset(weather)
	result.label = "大雾" if weather == "fog" and dense_fog_area() else NAMES[weather]
	result.kind = _category(weather)
	result.swell = minf(1.0, result.swell * float(climate.swell))
	result.wind = minf(1.0, result.wind * float(climate.wind))
	var bearing := float(climate.bearing) + random.randf_range(-24.0, 24.0)
	result.wind_dir = Vector2.UP.rotated(deg_to_rad(bearing))
	return result

func _refresh(fallback: String) -> void:
	if _regions.has(region):
		_current = _forecast(seed_value)
		_following = _forecast(_next_seed(seed_value))
	else:
		_current = _classic(fallback)
		_following = {}
	kind = _current.kind

func _restore_forecast(saved: String) -> void:
	_refresh(saved)
	if _current.kind != saved and tempest_chance() != 100:
		_current = _classic(saved)
		kind = saved

## Main 传入 DiveGrid.resolve 的 source；家园未开潜的水面及图外均回到家园气候。
func set_region(source: String, immediate := false) -> void:
	var next := source if _regions.has(source) else HOME
	# 读档时天气先于船位恢复。只在首次同步船位时保留存档指定的类型。
	var saved := _restored_kind if immediate else ""
	_restored_kind = ""
	if region == next:
		if immediate: _blend_start.clear()
		return
	_begin_blend(0.0 if immediate else _crossing_seconds)
	region = next
	if tempest_chance() == 100 or (_manual.get("tempest",0.0) > 0.0 and tempest_chance() == 0):
		_manual.clear()
	if not saved.is_empty():
		_restore_forecast(saved)
		return # from_dict 已发出过一次 changed。
	_refresh(kind)
	_notify()

func _begin_blend(seconds: float) -> void:
	_blend_start = query() if seconds > 0.0 else {}
	_blend_seconds = seconds
	_blend_elapsed = 0.0
	_dragging = false

func _mix(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var state := b.duplicate()
	for key in FIELDS:
		state[key] = lerpf(a[key], b[key], t)
	var start: Vector2 = a.wind_dir
	var finish: Vector2 = b.wind_dir
	state.wind_dir = Vector2.from_angle(lerp_angle(start.angle(), finish.angle(), t))
	return state

func tick(delta: float) -> void:
	if paused or not is_finite(delta) or delta <= 0.0: return
	_restored_kind = ""
	if not _blend_start.is_empty():
		_blend_elapsed += delta
		if _blend_elapsed >= _blend_seconds: _blend_start.clear()
	if fixed: return
	remaining -= delta
	while remaining <= 0.0:
		seed_value = _next_seed(seed_value)
		remaining += duration
		_refresh(KINDS[seed_value % KINDS.size()])
		_notify()

## 兼容旧命令：立即切换到指定类型并重置周期，清除面板的临时覆盖。
func set_weather(next: String) -> bool:
	if not next in KINDS or tempest_chance() == 100: return false
	_restored_kind = ""
	_manual.clear()
	_blend_start.clear()
	_current = _classic(next)
	remaining = duration
	_notify()
	return true

func override_conditions(values: Dictionary) -> void:
	if tempest_chance() == 100: return
	if tempest_chance() == 0 and float(values.get("tempest",0.0)) > 0.0: return
	var settings := {}
	for key in FIELDS:
		var value: Variant = values.get(key)
		if value is float or value is int:
			if is_finite(value): settings[key] = clampf(value, 0.0, 1.0)
	var direction: Variant = values.get("wind_dir")
	if direction is Vector2 and direction.is_finite() and not direction.is_zero_approx():
		settings.wind_dir = direction.normalized()
	if settings == _manual: return
	_restored_kind = ""
	# 进入或离开手调时渐变一秒。拖动中从当前值线性跟随，避免每帧都从零速度起步。
	var dragging: bool = not _manual.is_empty() and not settings.is_empty() \
		and _manual.get("tempest", 0.0) == settings.get("tempest", 0.0)
	_begin_blend(0.1 if dragging else 1.0)
	_dragging = dragging
	_manual = settings
	_notify()

## 存档、居民与日照仍用旧三类。暴风雨由地区与周期种子复现。
func _category(weather: String) -> String:
	if weather == "tempest": return "rain"
	return "cloudy" if weather in ["fog", "gale"] else weather

func _manual_name(values: Dictionary) -> String:
	if values.tempest >= 0.5: return "tempest"
	if values.wind >= 0.8 or values.swell >= 0.8: return "gale"
	if values.rain >= 0.1: return "rain"
	if values.mist >= 0.55: return "fog"
	return "cloudy" if values.cloud >= 0.35 else "clear"

func _notify() -> void:
	var snapshot := query()
	kind = snapshot.kind
	changed.emit(snapshot)

func query() -> Dictionary:
	if _current.is_empty(): _current = _classic(kind)
	var state := _current.duplicate()
	# 在周期末转向下一个已知预报。读档仅凭种子、周期和剩余时间即可复原曲线。
	var span := minf(duration, _transition_seconds)
	if remaining < span and not _following.is_empty():
		state = _mix(_current, _following, smoothstep(0.0, 1.0, 1.0 - remaining / span))
		state.kind = _current.kind
		state.label = _current.label
	if not _manual.is_empty():
		state.merge(_manual, true)
		var name := _manual_name(state)
		state.label = "大雾" if name=="fog" and dense_fog_area() and state.mist >= 0.95 else NAMES[name]
		state.kind = _category(name)
	if not _blend_start.is_empty():
		var t := _blend_elapsed / _blend_seconds
		state = _mix(_blend_start, state, t if _dragging else smoothstep(0.0, 1.0, t))
	# Keep five seconds of visual blending while respecting the chart at the exact boundary.
	var chance := tempest_chance()
	state.front = state.tempest
	if chance == 100: state.tempest = 1.0
	elif chance == 0: state.tempest = 0.0
	state.tempest_chance = chance
	state.dense_fog_area = dense_fog_area()
	# 预报过渡期间，暴风雨名称与航行限制同时生效或解除。
	if state.tempest >= 0.5:
		state.label = NAMES.tempest
	elif state.label == NAMES.tempest:
		state.label = NAMES[_manual_name(state)]
	state.remaining = remaining
	state.region = region
	state.manual = not _manual.is_empty()
	return state

func to_dict() -> Dictionary:
	# 调试旋钮与切区渐变不写入玩家存档，区域随实际船位恢复。
	return {"version":SNAPSHOT_VERSION, "kind":_current.get("kind", kind),
		"remaining":remaining, "seed":seed_value, "duration":duration}

func from_dict(data: Dictionary) -> void:
	_manual.clear()
	_blend_start.clear()
	duration = clampf(float(data.get("duration", 240)), 10.0, 86400.0)
	remaining = clampf(float(data.get("remaining", 240)), 0.0, duration)
	seed_value = clampi(int(data.get("seed", 3701)), 1, 2147483646)
	var saved := str(data.get("kind", "clear"))
	if saved not in KINDS: saved = "clear"
	if fixed and int(data.get("version", 1)) < SNAPSHOT_VERSION: saved = fixed_kind
	_restored_kind = saved
	_restore_forecast(saved)
	_notify()
