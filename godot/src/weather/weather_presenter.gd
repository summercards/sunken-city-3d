extends Node2D
## 屏幕氛围层。只剩雨线 —— 它画的是「天上落下来的东西」，不是「盖在画面上的东西」。
##
## ## 为什么这里不许再画全屏矩形
##
## 2026-10-27 之前这里有一张全屏半透明色块，按日照时间叠深蓝，用来伪造夜晚。
## 结果整个游戏像蒙了一层脏玻璃：叠加式混合（`c' = c·(1-a) + tint·a`）不会压暗
## 暗部，只会把它们抬到 `tint×a`，纯黑永远回不去；而且它和真实光照无关 ——
## 影子方向、水面高光、天空颜色在「夜里」全都还是正午。
##
## 现在时段由 `DaylightRig` 驱动真实光照（太阳、环境光、天空、雾、水面反射、
## 水面高光）。这一层再叠一张纸，就等于在真实光照上又盖一层假的，观感互相打架、
## 数值也没法调。所以：**本文件不得出现覆盖全屏的填充绘制**，违反即视为回退，
## `test_daylight_rig.gd` 会当场报红。
##
## 代价是天气的云量不再直接压暗画面。这是有意的：阴天该由天光变暗，不该由一张
## 半透明纸来冒充；云量仍然通过 `WeatherService.query()` 公开给装配层，
## 需要时由 `DaylightRig` 作为参数吃进去，而不是在屏幕层私自动手。

var volume: MultiMeshInstance3D
var _rain_mat: ShaderMaterial
var _drift := Vector3.ZERO
var _breeze := Vector2.ZERO
var _tempest := 0.0
var daylight := 1.0
var rain := 0.0
var clouds := 0.0
var submerged := false
var elapsed := 0.0
## Main supplies simulation delta even when no rain is drawn. Never use wall time:
## pauses/fixed-step verification must not alter the rain phase.
var _external_time := false
var _rain_active := false
var _queue_redraw_count := 0

func _ready() -> void:
	set_process(false)

## Production rendering is depth-tested in the surface world. The standalone
## presenter retains the lightweight 2D fallback for isolated UI previews.
func mount_surface(host: Node3D, level: float) -> void:
	if is_instance_valid(volume): return
	volume = MultiMeshInstance3D.new()
	volume.name = "SeaRain"
	volume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	volume.visible = false
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = QuadMesh.new()
	mesh.instance_count = 11520
	# The shader distributes INSTANCE_ID over a camera-relative volume.
	# Use a single draw even when the boat has moved off the coastal chart.
	mesh.custom_aabb = AABB(Vector3(-4096, -512, -4096), Vector3(8192, 1024, 8192))
	for i in mesh.instance_count:
		mesh.set_instance_transform(i, Transform3D.IDENTITY)
	volume.multimesh = mesh
	_rain_mat = ShaderMaterial.new()
	# Both sea materials draw at 2 and write the closest displaced surface.
	# Render rain afterward, with hardware depth testing against hull and waves.
	_rain_mat.render_priority = 4
	_rain_mat.shader = preload("res://shaders/sea_rain.gdshader")
	_rain_mat.set_shader_parameter("sea_level", level)
	volume.material_override = _rain_mat
	host.add_child(volume)

func advance_time(delta: float) -> void:
	if not is_finite(delta) or delta < 0.0: return
	_external_time = true
	elapsed += delta
	if _rain_active and is_instance_valid(volume):
		_drift += Vector3(_breeze.x, -15.0 - 6.0 * _tempest, _breeze.y) * delta
		_drift = _drift.posmodv(Vector3(50, 46, 50))
		_rain_mat.set_shader_parameter("drift", _drift)

func present(clock: Dictionary, weather: Dictionary, underwater: bool, simulation_delta: float = -1.0) -> void:
	daylight = float(clock.daylight)
	var next_rain := float(weather.rain)
	var next_submerged := underwater
	var was_visible := _rain_active and not submerged
	rain = next_rain
	_tempest = clampf(float(weather.get("tempest", 0.0)), 0.0, 1.0)
	clouds = float(weather.cloud)
	submerged = next_submerged
	var rain_visible := rain > 0.0 and not submerged
	if simulation_delta >= 0.0 and is_finite(simulation_delta):
		advance_time(simulation_delta)
	_rain_active = rain_visible
	if is_instance_valid(volume):
		volume.visible = rain_visible
		if rain_visible:
			var direction: Vector2 = weather.get("wind_dir", Vector2.LEFT)
			_breeze = direction * (float(weather.get("wind", 0.3)) * (10.0 + 6.0 * _tempest))
			_rain_mat.set_shader_parameter("tempest", _tempest)
			_rain_mat.set_shader_parameter("density", rain)
			_rain_mat.set_shader_parameter("breeze", _breeze)
			# 暴雨里只保留微弱的冷色反光，近景雨线不遮住掌舵人。
			_rain_mat.set_shader_parameter("light_level", clampf(daylight, 0.0, 1.0) * (1.0 - 0.78 * _tempest))
		return
	set_process(rain_visible)
	if was_visible != rain_visible:
		_request_redraw()

func _process(delta: float) -> void:
	if not _external_time: elapsed += delta
	_request_redraw()

func _request_redraw() -> void:
	_queue_redraw_count += 1
	queue_redraw()

func _draw() -> void:
	if submerged: return
	if rain <= 0.0: return
	var size := get_viewport_rect().size
	for i in 100:
		var x := fposmod(i*137.1-elapsed*70.0,size.x)
		var y := fposmod(i*83.7+elapsed*550.0,size.y)
		draw_line(Vector2(x,y),Vector2(x-5,y+18),Color(0.65,0.8,0.95,0.24),1.0,true)
