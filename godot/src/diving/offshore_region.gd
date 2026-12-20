extends Node3D
## 远海白盒共用的局部地图。入口由海面扇区投影，水面始终为本图 Y=0。
## 场景自带第 1 层实体。输入、角色、镜头、氧气与阶段仍由共享控制器推进。

signal depth_changed(depth: float)
signal zone_changed(label: String)
signal air_changed(ratio: float, lamp_on: bool, found: int, total: int)
signal message(text: String)
signal exited

@export var map_id: String
@export var label: String
@export var max_depth_m: float

const Controller = preload("res://src/diving/dive_runtime_controller.gd")
const Air = preload("res://src/diving/dive_air.gd")
const LIMIT := 180.0
const SHALLOW_Y := -0.82
const ENTRY_START := 1.6
const ENTRY_END := 4.8
const ENTRY_SECONDS := 1.65
const EXIT_SECONDS := 1.5

var chest_id_base := 0
var give_resource: Callable
var give_rewards: Callable
var air = Air.new()
var dive_controller: Controller
var map_label: String:
	get: return label
var phase_machine:
	get: return dive_controller.machine
var phase: String:
	get: return str(dive_controller.machine.current)
var diver_pos: Vector3:
	get: return _body.global_position
var depth := 0.0
var entry_verified := false
var _entry_start: Vector3
var _entry_target: Vector3
var _exit_start: Vector3
var _elapsed := 0.0
var _rescue := false
var _body: CharacterBody3D
var _lamp: SpotLight3D
var _camera_probe := PhysicsShapeQueryParameters3D.new()
var _camera_sphere := SphereShape3D.new()


func _ready() -> void:
	_body = CharacterBody3D.new()
	_body.name = "ViewerBody"
	_body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_body.collision_layer = 0
	_body.collision_mask = 1
	_body.safe_margin = 0.001
	add_child(_body)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.6
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	_body.add_child(collider)
	_camera_probe.shape = _camera_sphere
	_camera_probe.collision_mask = 1
	_lamp = SpotLight3D.new()
	_lamp.name = "DiveLamp"
	_lamp.light_color = Color(1.0, 0.93, 0.78)
	_lamp.light_energy = 2.2
	_lamp.spot_range = 26.0
	_lamp.spot_angle = 40.0
	_lamp.hide()
	$Camera.add_child(_lamp)
	dive_controller = Controller.new()
	dive_controller.name = "DiveRuntimeController"
	add_child(dive_controller)
	dive_controller.configure(self, $Camera, $DiverVisual, "DiverCharacter")


func begin_dive(point: Vector3, _cell := Rect2()) -> bool:
	if phase != "surface" or not air.can_dive() or not point.is_finite(): return false
	if not is_finite(max_depth_m) or max_depth_m < ENTRY_END: return false
	if absf(point.x) > 24.001 or point.z < 17.999 or point.z > 50.001: return false
	_entry_start = Vector3(point.x, -ENTRY_START, point.z)
	_entry_target = Vector3(point.x, -ENTRY_END, point.z)
	_elapsed = 0.0
	entry_verified = false
	dive_set_position(_entry_start)
	if not dive_controller.begin(): return false
	_verify_entry()
	return true


func _verify_entry() -> void:
	# 场景装配后等待静态形状提交，按同一胶囊检测初始重叠与整个下沉段。
	await get_tree().physics_frame
	await get_tree().physics_frame
	if phase != "enter": return
	if not _clear(_entry_start, _entry_target):
		message.emit("入水通道被挡住了，已返回海面")
		abort_to_surface()
		return
	entry_verified = true
	dive_controller.set_entry_view(Vector3.FORWARD, 0.18)
	dive_content_tick(0.0)


func dive_begin(_payload: Dictionary) -> void:
	$Camera.make_current()
	zone_changed.emit(label)
	_lamp.visible = air.lamp


func dive_danger_enabled() -> bool:
	return false


func dive_entry_ready() -> bool:
	return entry_verified


func dive_entry_progress() -> float:
	return clampf(_elapsed / ENTRY_SECONDS, 0.0, 1.0)


func dive_entry_tick(dt: float) -> bool:
	_elapsed += dt
	var u := dive_entry_progress()
	var target := _entry_start.lerp(_entry_target, 1.0 - pow(1.0 - u, 3.0))
	dive_move(target - diver_pos)
	if u < 1.0: return false
	if diver_pos.distance_to(_entry_target) <= 0.08: return true
	message.emit("下沉时遇到阻挡，已返回海面")
	abort_to_surface()
	return false


func dive_exit_begin() -> void:
	_exit_start = diver_pos
	_elapsed = 0.0
	_rescue = depth > Controller.SURFACE_RANGE


func dive_exit_tick(dt: float) -> bool:
	_elapsed += dt
	# 深处缺氧的救援由 Session 收尾，不从舱内穿墙直升。
	if _rescue: return _elapsed >= 0.45
	var target_y := lerpf(_exit_start.y, SHALLOW_Y, smoothstep(0.0, EXIT_SECONDS, _elapsed))
	dive_move(Vector3.UP * (target_y - diver_pos.y))
	return _elapsed >= EXIT_SECONDS


func dive_end() -> void:
	_lamp.hide()
	entry_verified = false
	exited.emit()


func dive_water_level() -> float: return 0.0
func dive_zone_label() -> String: return label
func dive_position() -> Vector3: return diver_pos


func dive_set_position(point: Vector3) -> void:
	if not point.is_finite(): return
	_body.global_position = _bounded(point, -max_depth_m)
	depth = -diver_pos.y


func _bounded(p: Vector3, floor_y: float) -> Vector3:
	return p.clamp(Vector3(-LIMIT, floor_y, -LIMIT), Vector3(LIMIT, SHALLOW_Y, LIMIT))


func _floor_y() -> float:
	# 处在装备限深以下的验收点只准横移或上行，不把角色拉穿顶部。
	return minf(diver_pos.y, -minf(max_depth_m, air.max_depth))


func dive_move(displacement: Vector3) -> Vector3:
	if not displacement.is_finite(): return Vector3.ZERO
	var start := diver_pos
	var floor_y := _floor_y()
	var remaining := displacement
	for _slide in 5:
		remaining = _bounded(diver_pos + remaining, floor_y) - diver_pos
		if remaining.length_squared() < 0.00000001: break
		var before := diver_pos
		var hit := _body.move_and_collide(remaining, false, _body.safe_margin)
		if diver_pos.distance_to(_bounded(diver_pos, floor_y)) > 0.0001:
			_body.global_position = before
			break
		if hit == null: break
		remaining = hit.get_remainder().slide(hit.get_normal())
	return diver_pos - start


func dive_motion_clearance(direction: Vector3, distance: float) -> float:
	var hit := KinematicCollision3D.new()
	var axis := direction.normalized()
	if not _body.test_move(_body.global_transform, axis * distance, hit, _body.safe_margin):
		return distance
	return clampf(hit.get_travel().dot(axis), 0.0, distance)


func _clear(a: Vector3, b: Vector3) -> bool:
	var pose := Transform3D(Basis.IDENTITY, a)
	return not _body.test_move(pose, b - a, null, _body.safe_margin, true)


func dive_route(dest: Vector3) -> Array:
	if not dest.is_finite() or _bounded(dest, _floor_y()) != dest: return []
	var start := diver_pos
	if _clear(start, dest): return [dest]
	# 先沿平台边缘平移或略微下潜，再绕回目标。逐段扫掠，失败交还手动。
	for rise in [0.0, -4.0, 4.0]:
		for side in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var via: Vector3 = start + side * 8.0 + Vector3.UP * rise
			if _bounded(via, _floor_y()) != via: continue
			if _clear(start, via) and _clear(via, dest): return [via, dest]
	return []


func dive_camera_clip(target: Vector3, desired: Vector3, radius: float) -> Vector3:
	if target.is_equal_approx(desired): return desired
	_camera_sphere.radius = radius
	_camera_probe.transform = Transform3D(Basis.IDENTITY, target)
	_camera_probe.motion = desired - target
	var cast := get_world_3d().direct_space_state.cast_motion(_camera_probe)
	if cast.size() != 2 or cast[0] >= 1.0: return desired
	return target.lerp(desired, maxf(0.0, cast[0] - 0.02))


func dive_content_tick(_dt: float) -> void:
	_lamp.visible = air.lamp and phase != "surface"
	depth_changed.emit(depth)


func dive_cancel_content() -> void: pass
func to_dict() -> Dictionary: return {"found": [], "opened": []}
func from_dict(_data: Dictionary) -> void: pass
func chest_count() -> int: return 0
func discovered_count() -> int: return 0
func opened_chests() -> int: return 0
func uses_underwater_environment() -> bool: return phase != "surface"
func swim_to(dest: Vector3) -> bool: return dive_controller.swim_to(dest)
func swim_to_screen(point: Vector2) -> bool: return dive_controller.swim_to_screen(point)
func navigate_path(points: Array) -> bool: return dive_controller.navigate_path(points)
func cancel_navigation() -> void: dive_controller.cancel_navigation()
func toggle_lamp() -> void: dive_controller.toggle_lamp()
func surface() -> bool: return dive_controller.request_surface(true)
func abort_to_surface() -> void: dive_controller.abort_to_surface()
func debug_teleport(point: Vector3) -> void: dive_controller.debug_teleport(point)
func snapshot() -> Dictionary: return dive_controller.snapshot()
