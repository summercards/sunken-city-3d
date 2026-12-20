extends Node3D
## SEA-DIVE：十张地图唯一的潜水状态/输入/运动意图/第三人称镜头/角色/氧气所有者。
## 地图只提供入口、碰撞、路线、环境和探索内容；海面 ActorController 不参与本运行时。
const Machine = preload("res://src/core/state_machine.gd")
const CharacterScript = preload("res://src/player/character.gd")
const AirScript = preload("res://src/diving/dive_air.gd")
const BreathBubbles = preload("res://src/ambient/diver_breath_bubbles.gd")
const EntryEffect = preload("res://src/diving/dive_entry_effect.gd")
const CRUISE_SPEED := 4.2
const SPRINT_SPEED := 7.0
## P0水下镜头：竖直FOV；水平FOV由Camera3D按宽高比计算，不在代码中混用。
const FOV := 74.0
const ENTRY_FOV := 78.0
const ENTRY_START_DISTANCE := 7.8
const ENTRY_HEAVE := 0.04
const ENTRY_PITCH_LIFT := -0.18
const SPRINT_FOV := 80.0
const ZOOM_MIN := 5.0
const ZOOM_MAX := 16.0
const DEFAULT_DISTANCE := 9.5
const ACCEL_TAU := 0.22
const BRAKE_TAU := 0.16
const TURN_TAU := 0.14
const REVERSE_SPEED := 2.7
const WALL_LOOKAHEAD := 1.65
const BOTTOM_LOOKAHEAD := 1.32
## 进入 exit 的可见上浮只在水面约 6 米内生效（旧九图胶囊最近也只能到水面下 5.92 米）。
## 更深处点「上浮」不会瞬移，而是先自动往水面游，到范围内自动交接 exit。缺氧强制返航不受此限。
const SURFACE_RANGE := 6.0
## 自动上浮每次只把目标抬高这么多米，逐段按地图路线重算，避免一步顶到水面。
const AUTO_SURFACE_STEP := 6.0
## 自动上浮的航线终点至少离水面这么远，不把目标塞进水面禁游带。
const AUTO_SURFACE_GAP := 1.2
## 正上方被平台/礁体挡住时，按这些水平偏移另找一条能往上走的路。
const AUTO_SURFACE_LATERALS := [Vector3.ZERO, Vector3(7, 0, 0), Vector3(-7, 0, 0),
	Vector3(0, 0, 7), Vector3(0, 0, -7), Vector3(5, 0, 5), Vector3(-5, 0, -5)]
const INPUT_ACTIONS := {
	"dive_left": [KEY_A, KEY_LEFT], "dive_right": [KEY_D, KEY_RIGHT],
	"dive_forward": [KEY_W, KEY_UP], "dive_back": [KEY_S, KEY_DOWN],
	"dive_up": [KEY_E, KEY_SPACE], "dive_down": [KEY_Q, KEY_CTRL],
	"dive_sprint": [KEY_SHIFT]}

class DiveState extends RefCounted:
	var machine
	var _owner: WeakRef
	var context:
		get: return _owner.get_ref() if _owner != null else null
		set(value): _owner = weakref(value) if value != null else null
	var id: String
	func _init(value: String) -> void: id = value
	func enter(payload: Dictionary) -> void: context._state_enter(id, payload)
	func exit() -> void: pass
	func tick(dt: float) -> void: context._state_tick(id, dt)
	func handle(_event: String, _payload: Dictionary) -> bool: return false

var machine = Machine.new()
var character: Character
var breath_bubbles: Node3D
var entry_effect: Node3D
var velocity := Vector3.ZERO
var yaw := 0.0
## 正值是俯看；负值抬头。镜头永不滚转。
var pitch := 0.14
var distance := DEFAULT_DISTANCE
var sprinting := false
var route: Array = []
var air = AirScript.new()
var danger: Node3D
var map: Node3D
var camera: Camera3D
var _drag := false
var _left_pressed := false
var _left_origin := Vector2.ZERO
var _left_moved := false
var _session_started := false
var _air_emit := 0.0
var _root_height := -0.78
var _look_yaw := 0.0
var _look_pitch := 0.14
var _boom_length := 7.5
var _camera_target := Vector3.ZERO
var _last_subject := Vector3.ZERO
var _camera_valid := false
var _facing := 0.0
var _entry_released := false
var _entry_view_locked := false
var _entry_yaw := 0.0
var _entry_pitch := -0.03
var _entry_effect_started := false
var _turn_ratio := 0.0
var _reverse_requested := false
var _reverse_swim := false
var _wall_clearance := WALL_LOOKAHEAD
var _bottom_clearance := BOTTOM_LOOKAHEAD
var _wall_brace := 0.0
var _bottom_trim := 0.0
var _brake_pose := 0.0
var _blocked_seconds := 0.0
var _test_input_enabled := false
var _test_axis := Vector3.ZERO
var _test_sprint := false
## 由内容适配器在真实工具动作期间置位；默认 false，不按按钮意图耗气。
var tool_active := false
var motion := "悬浮"
## 玩家点了「上浮」后正在自动往水面游；玩家重新操作、点击水面或路线被挡时解除。
var _auto_surface := false
## 只由 Session 控制过场冻结；默认 false 保持预览与旧测试行为。
var transition_frozen := false:
	set(value):
		transition_frozen = value
		if value: reset_pointer()
## Session在正式出水期间只授予同一Controller的表现tick白名单；不解除输入、奖励或Air门禁。
var exit_presentation_granted := false
## 正式返回时，exit表现完成只表示“可以遮黑”，不能在黑幕前提前切到surface。
var exit_presentation_finished := false

func grant_exit_presentation() -> void:
	if machine.current == "exit": exit_presentation_granted = true

func revoke_exit_presentation() -> void:
	exit_presentation_granted = false

func complete_exit_presentation() -> void:
	if machine.current != "exit": return
	exit_presentation_granted = false
	# Session在真实黑帧之后调用；非正常超时也必须收束到唯一surface状态。
	machine.change("surface", {}, true)

func _ready() -> void:
	ensure_input_actions()
	machine.configure(self, {
		"surface": DiveState.new("surface"), "enter": DiveState.new("enter"),
		"swim": DiveState.new("swim"), "exit": DiveState.new("exit")}, {
		"surface": ["enter"], "enter": ["swim", "exit"],
		"swim": ["exit"], "exit": ["surface"]}, "surface")

static func ensure_input_actions() -> void:
	for action in INPUT_ACTIONS:
		if not InputMap.has_action(action): InputMap.add_action(action)
		for code in INPUT_ACTIONS[action]:
			var exists := false
			for event in InputMap.action_get_events(action):
				if event is InputEventKey and event.physical_keycode == code: exists = true
			if not exists:
				var key := InputEventKey.new()
				key.physical_keycode = code
				InputMap.action_add_event(action, key)

func configure(p_map: Node3D, p_camera: Camera3D, visual_parent: Node3D, visual_name: String) -> void:
	map = p_map
	camera = p_camera
	air = map.get("air")
	character = CharacterScript.new()
	character.name = visual_name
	visual_parent.add_child(character)
	character.build()
	character.set_grounded_motion(false)
	character.visible = false
	character.set_process(false)
	breath_bubbles = BreathBubbles.new()
	breath_bubbles.name = "DiverBreathBubbles"
	add_child(breath_bubbles)
	breath_bubbles.configure(character, float(map.call("dive_water_level")))
	entry_effect = EntryEffect.new()
	entry_effect.name = "DiveEntryEffect"
	add_child(entry_effect)
	entry_effect.configure(character, float(map.call("dive_water_level")))
	camera.fov = FOV
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.near = 0.12
	yaw = camera.rotation.y

func begin(payload: Dictionary = {}) -> bool:
	if map == null or machine.current != "surface" or not air.can_dive(): return false
	# Rebind the session-injected model; maps may also be previewed without a session.
	air = map.get("air")
	_session_started = true
	route.clear()
	velocity = Vector3.ZERO
	sprinting = false
	exit_presentation_finished = false
	_entry_released = not transition_frozen
	_entry_view_locked = false
	_entry_yaw = yaw
	_entry_pitch = -0.03
	_entry_effect_started = false
	tool_active = false
	_camera_valid = false
	_drag = false
	_left_pressed = false
	air.refill()
	if air.gear_level > 0 and (not map.has_method("dive_danger_enabled") or map.call("dive_danger_enabled")):
		danger = preload("res://src/diving/dive_danger.gd").new()
		danger.name = "DiveDanger"
		add_child(danger)
		danger.setup(map, camera)
	map.call("dive_begin", payload)
	# 正式潜水不在水下续气；回到 surface 状态后才由同一 Air 实例恢复。
	air.surface_refill_enabled = false
	machine.change("enter", payload)
	if _entry_released: _start_entry_effect()
	_emit_air()
	return true

func surfacing_depth() -> float:
	if map == null: return 0.0
	return maxf(0.0, float(map.call("dive_water_level")) - _map_position().y)


## 水面约 6 米内才能直接进入 exit；更深处由 request_auto_surface() 先自动上浮。
func can_request_surface() -> bool:
	return machine.current != "swim" or surfacing_depth() <= SURFACE_RANGE


## 进入 exit 阶段；exit 的地图实现会播一段真实碰撞的可见上浮，而不是瞬移。
## force 仅供氧气耗尽等强制返航使用，不开放给普通输入。
func request_surface(force := false) -> bool:
	if machine.current not in ["enter", "swim"]: return false
	if not force and machine.current == "swim" and surfacing_depth() > SURFACE_RANGE:
		_emit_message("离水面 %.0f 米 · 先游到 6 米以内再上浮" % surfacing_depth())
		return false
	exit_presentation_granted = false
	exit_presentation_finished = false
	machine.change("exit")
	return true

func surface() -> bool:
	return request_auto_surface()

func auto_surfacing() -> bool:
	return _auto_surface

## 玩家点「上浮」的唯一入口：浅水直接进 exit；深处先自动往水面游，
## 进入水面约 6 米范围后由同一 tick 自动交接 exit 的可见上浮。
func request_auto_surface() -> bool:
	if machine.current not in ["enter", "swim"]: return false
	if machine.current != "swim": return request_surface()
	if surfacing_depth() <= SURFACE_RANGE:
		_auto_surface = false
		return request_surface()
	if _auto_surface: return true
	if not _start_auto_surface(): return false
	_emit_message("自动上浮 · 正在游向水面 · 还差 %.0f 米" % maxf(0.0, surfacing_depth() - SURFACE_RANGE))
	return true

func abort_to_surface() -> void:
	if machine.current == "surface": return
	_auto_surface = false
	exit_presentation_granted = false
	exit_presentation_finished = false
	machine.change("surface", {}, true)

func cancel_navigation() -> void:
	_auto_surface = false
	route.clear()
	_blocked_seconds = 0.0
	if map != null: map.call("dive_cancel_content")

func _within_limit(point: Vector3) -> bool:
	return point.y >= minf(_map_position().y, float(map.call("dive_water_level")) - air.max_depth) - 0.0001

func _route_allowed(points: Array) -> bool:
	for point in points:
		if not (point is Vector3) or not point.is_finite() or not _within_limit(point): return false
	return true

func swim_to(dest: Vector3) -> bool:
	if transition_frozen or machine.current != "swim" or not dest.is_finite(): return false
	if not _within_limit(dest):
		_emit_message("超出装备限深 %d 米 · 升级后再试" % air.max_depth)
		return false
	var points: Array = map.call("dive_route", dest)
	if points.is_empty():
		_emit_message("前方没有安全路线，请换个目标或手动绕行")
		return false
	cancel_navigation()
	return navigate_path(points)

func navigate_path(points: Array) -> bool:
	if transition_frozen or machine.current != "swim" or points.is_empty(): return false
	if not _route_allowed(points): return false
	route = points.duplicate()
	_blocked_seconds = 0.0
	return true

## 自动上浮的一次选点：优先正上方，正上方被平台挡住时按水平偏移另找一条上行路线。
func _auto_surface_aim() -> Array:
	if map == null or not map.has_method("dive_route"): return []
	var here := _map_position()
	var ceiling := float(map.call("dive_water_level")) - AUTO_SURFACE_GAP
	for offset: Vector3 in AUTO_SURFACE_LATERALS:
		var aim := here + offset
		aim.y = minf(here.y + AUTO_SURFACE_STEP, ceiling)
		if aim.y <= here.y + 0.05: continue
		var points: Array = map.call("dive_route", aim)
		if not points.is_empty() and _route_allowed(points): return points
	return []

func _start_auto_surface() -> bool:
	var points := _auto_surface_aim()
	if points.is_empty():
		_emit_message("上方没有通路 · 请手动绕开后再上浮")
		return false
	_auto_surface = true
	route = points
	_blocked_seconds = 0.0
	return true

## 返回 true 表示本帧已经进入 exit，调用方必须停止游泳结算。
func _auto_surface_tick() -> bool:
	if can_request_surface():
		_auto_surface = false
		route.clear()
		_emit_message("已到水面 · 正在上浮")
		request_surface()
		return true
	if not route.is_empty(): return false
	var points := _auto_surface_aim()
	if points.is_empty():
		_auto_surface = false
		_emit_message("上方没有通路 · 已停止自动上浮，请手动绕开")
		return false
	route = points
	_blocked_seconds = 0.0
	return false

func _stop_auto_surface() -> void:
	_auto_surface = false

func swim_to_screen(screen: Vector2) -> bool:
	if machine.current != "swim": return false
	var origin := camera.project_ray_origin(screen)
	var direction := camera.project_ray_normal(screen)
	var current := _map_position()
	var t := 22.0
	if absf(direction.y) > 0.01:
		var plane_t := (current.y - origin.y) / direction.y
		if plane_t > 0.0: t = minf(plane_t, 65.0)
	var destination := origin + direction * t
	if current.distance_to(destination) > 45.0:
		destination = current + (destination - current).normalized() * 45.0
	return swim_to(destination)

func debug_teleport(p: Vector3) -> void:
	if map == null or not p.is_finite(): return
	cancel_navigation()
	map.call("dive_set_position", p)
	velocity = Vector3.ZERO
	_reset_swim_response()
	if machine.current != "swim": machine.change("swim", {}, true)
	update_character(0.0)
	update_camera(0.0, true)

## 同一个运动入口供真实 InputMap 与隔离固定步测试使用，不提供位置写入旁路。
func set_motion_input(axis: Vector3, fast := false) -> void:
	_test_input_enabled = true
	_test_axis = axis.limit_length(1.0)
	_test_sprint = fast

func clear_motion_input() -> void:
	_test_input_enabled = false
	_test_axis = Vector3.ZERO
	_test_sprint = false

func entry_is_prepared() -> bool:
	if map == null: return false
	return bool(map.call("dive_entry_ready")) if map.has_method("dive_entry_ready") else true

func release_entry() -> void:
	if machine.current != "enter" or not entry_is_prepared(): return
	if _entry_released: return
	_entry_released = true
	_start_entry_effect()

func set_entry_view(direction: Vector3, pitch_value: float = -0.03) -> void:
	if not direction.is_finite(): return
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() < 0.0001: return
	_entry_yaw = atan2(-flat.x, -flat.z)
	_entry_pitch = clampf(pitch_value if is_finite(pitch_value) else -0.03, -1.1, 1.15)
	yaw = _entry_yaw
	pitch = _entry_pitch
	_entry_view_locked = true
	_facing = yaw + PI
	update_character(0.0)
	if machine.current == "enter" and entry_is_prepared() and not _entry_released:
		update_camera(0.0, true)

func _start_entry_effect() -> void:
	if _entry_effect_started or not entry_is_prepared(): return
	_entry_effect_started = true
	if entry_effect != null: entry_effect.begin_entry()

func _entry_progress() -> float:
	if map == null: return 0.0
	if map.has_method("dive_entry_progress"):
		return clampf(float(map.call("dive_entry_progress")), 0.0, 1.0)
	return 1.0

func _motion_input() -> Vector3:
	if _test_input_enabled: return _test_axis
	if not _drag and get_viewport().gui_get_focus_owner() is LineEdit: return Vector3.ZERO
	return Vector3(Input.get_axis("dive_left", "dive_right"),
		Input.get_axis("dive_down", "dive_up"), Input.get_axis("dive_forward", "dive_back")).limit_length(1.0)

func step_swim(dt: float) -> void:
	if transition_frozen: return
	if machine.current != "swim" or map == null or dt <= 0.0 or not is_finite(dt): return
	if bool(map.get_meta("underwater_surface_debug_open", false)):
		cancel_navigation()
		velocity = Vector3.ZERO
		motion = "调试面板"
		update_character(0.0)
		return
	var axis := _motion_input()
	var desired := Vector3.ZERO
	_reverse_requested = false
	# 自动上浮期间不接受鼠标改向：玩家重新推杆即交还手动控制，不弹提示打断。
	if _auto_surface:
		if axis.length_squared() > 0.001:
			_stop_auto_surface()
		elif _auto_surface_tick():
			return
	sprinting = (_test_sprint if _test_input_enabled else Input.is_action_pressed("dive_sprint")) and axis.length_squared() > 0.001
	if axis.length_squared() > 0.001:
		cancel_navigation()
		var basis := camera.global_basis
		var camera_forward := Vector3(-basis.z.x, 0.0, -basis.z.z).normalized()
		var facing := Vector3(sin(_facing), 0.0, cos(_facing))
		# A short retreat while facing into the view is a back kick, not a camera turn.
		# Off-axis/back input still turns naturally and follows the original world-space path.
		_reverse_requested = axis.z > 0.15 and absf(axis.x) < axis.z * 0.45 and absf(axis.y) < axis.z * 0.45 \
			and camera_forward.dot(facing) > (0.50 if _reverse_swim else 0.74)
		if _reverse_requested: sprinting = false
		desired = basis * Vector3(axis.x, 0.0, axis.z) + Vector3.UP * axis.y
		var target_speed := REVERSE_SPEED if _reverse_requested else (SPRINT_SPEED if sprinting else CRUISE_SPEED)
		desired = desired.limit_length(1.0) * target_speed
	elif not route.is_empty():
		var to_target: Vector3 = route[0] - _map_position()
		if to_target.length() <= 0.30:
			route.pop_front()
		else:
			desired = to_target.normalized() * minf(CRUISE_SPEED, to_target.length() * 2.4)
	var tau := ACCEL_TAU if desired.length_squared() > 0.001 else BRAKE_TAU
	if desired.dot(velocity) < 0.0: tau = 0.13
	var approach := desired if desired.length_squared() > 0.001 else velocity
	var horizontal := Vector3(approach.x, 0.0, approach.z)
	_wall_clearance = _probe_clearance(horizontal, WALL_LOOKAHEAD)
	_bottom_clearance = _probe_clearance(Vector3.DOWN, BOTTOM_LOOKAHEAD)
	# Shape the approach before sweeping. Keep enough inward intent for the map's
	# own contact/slide solver; never replace the solve with a teleport or bounce.
	var wall_limit := lerpf(0.70, SPRINT_SPEED, smoothstep(0.04, WALL_LOOKAHEAD, _wall_clearance))
	var down_limit := lerpf(0.46, SPRINT_SPEED, smoothstep(0.03, BOTTOM_LOOKAHEAD, _bottom_clearance))
	var next := velocity.lerp(desired, 1.0 - exp(-dt / tau))
	var flat_next := Vector3(next.x, 0.0, next.z)
	if horizontal.dot(flat_next) > 0.0:
		flat_next = flat_next.limit_length(wall_limit)
	next = flat_next + Vector3.UP * maxf(next.y, -down_limit)
	if desired == Vector3.ZERO and next.length() < 0.035: next = Vector3.ZERO
	var moved: Vector3 = map.call("dive_move", next * dt)
	velocity = moved / dt
	var toward_wall := horizontal.normalized()
	var wall_amount := 1.0 - smoothstep(0.11, 1.41, _wall_clearance)
	var clipped_wall := next.dot(toward_wall) - velocity.dot(toward_wall) > 0.10
	var brace_target := wall_amount * smoothstep(0.06, 1.55, horizontal.length())
	if _reverse_requested: brace_target *= 0.42 # retreat from the face; no reaching backwards
	if clipped_wall and _wall_clearance < 0.25 and not _reverse_requested: brace_target = 1.0
	var bottom_target := 1.0 - smoothstep(0.07, BOTTOM_LOOKAHEAD, _bottom_clearance)
	_wall_brace = lerpf(_wall_brace, brace_target, 1.0 - exp(-dt / (0.07 if brace_target > _wall_brace else 0.21)))
	_bottom_trim = lerpf(_bottom_trim, bottom_target, 1.0 - exp(-dt / 0.10))
	var braking := desired.length_squared() < 0.01 or desired.dot(next) < 0.0
	_brake_pose = lerpf(_brake_pose, smoothstep(0.12, 2.0, next.length()) if braking else 0.0, 1.0 - exp(-dt / 0.10))
	# Keep retreat facing while there is actual reverse motion, including coasting after release.
	var face := Vector3(sin(_facing), 0.0, cos(_facing))
	var backward_speed := -velocity.dot(face)
	var aligned_recovery := axis.z < -0.15 and desired.normalized().dot(face) > 0.72
	# A click route or automatic ascent also has zero input, but isn't coasting.
	var coasting := axis.length_squared() < 0.001 and route.is_empty() and not _auto_surface
	_reverse_swim = (_reverse_requested or (_reverse_swim and (coasting or aligned_recovery))) and backward_speed > 0.10
	# No dash FOV or extra oxygen while motion is reduced to a near-wall squeeze.
	if sprinting and (velocity.length() < 0.12 or (velocity.length() < CRUISE_SPEED \
			and (_wall_clearance < 0.90 or (next.y < -0.01 and _bottom_clearance < 0.65)))):
		sprinting = false
	if not route.is_empty() and desired.length() > 0.5 and velocity.length() < 0.12:
		_blocked_seconds += dt
		if _blocked_seconds > 0.7:
			var auto_blocked := _auto_surface
			_auto_surface = false
			cancel_navigation()
			_emit_message("上方被挡住了 · 已停止自动上浮，请手动绕开" if auto_blocked
				else "前方被挡住了，已停止自动游动")
	else:
		_blocked_seconds = 0.0
	_sync_depth()
	var loss: float = danger.advance(dt, _map_position()) if is_instance_valid(danger) else 0.0
	var event: String = air.update(dt, float(map.get("depth")), velocity.length() > 0.20, sprinting, tool_active, loss)
	if event == "empty":
		_emit_message("氧气耗尽 · 正在上浮")
		request_surface(true)
	elif event == "crit": _emit_message("氧气危急 · 请上浮返回海面")
	elif event == "low": _emit_message("余气不多了 · 注意返程")
	_air_emit -= dt
	if _air_emit <= 0.0:
		_air_emit = 0.15
		_emit_air()
	motion = "加速游动" if sprinting else ("自动游动" if not route.is_empty() else ("游动" if velocity.length() > 0.2 else "悬浮"))
	if _auto_surface: motion = "自动上浮"
	if _reverse_swim: motion = "倒游"
	if _wall_brace > 0.40: motion = "沿壁缓行" if velocity.length() > 0.25 else "靠墙收势"
	elif _bottom_trim > 0.56 and velocity.y < 0.30: motion = "贴底收蹼"
	update_character(dt)

func _probe_clearance(direction: Vector3, reach: float) -> float:
	if direction.length_squared() < 0.0025 or not map.has_method("dive_motion_clearance"): return reach
	return clampf(float(map.call("dive_motion_clearance", direction, reach)), 0.0, reach)

func _reset_swim_response() -> void:
	_reverse_requested = false
	_reverse_swim = false
	_wall_clearance = WALL_LOOKAHEAD
	_bottom_clearance = BOTTOM_LOOKAHEAD
	_wall_brace = 0.0
	_bottom_trim = 0.0
	_brake_pose = 0.0

func update_character(dt: float) -> void:
	if character == null or map == null: return
	character.global_position = _map_position() + Vector3(0.0, _root_height, 0.0)
	var horizontal := Vector2(velocity.x, velocity.z)
	_turn_ratio = 0.0
	if horizontal.length() > 0.12 and not (_reverse_swim or _reverse_requested):
		var wanted := atan2(velocity.x, velocity.z)
		var difference := wrapf(wanted - _facing, -PI, PI)
		_turn_ratio = clampf(difference / 0.8, -1.0, 1.0)
		_facing = lerp_angle(_facing, wanted, 1.0 if dt <= 0.0 else 1.0 - exp(-dt / TURN_TAU))
	character.rotation.y = _facing
	var speed := velocity.length()
	var trim := 0.0
	if speed > 0.05:
		# Straight Q reads as a near-vertical dive; a shallow camera-directed glide
		# stays shallow. The trim also relaxes as the real movement stops.
		trim = velocity.y / speed * smoothstep(0.08, 1.9, speed)
	if _reverse_swim: trim *= 0.55
	var entry := _entry_progress() if machine.current == "enter" and _entry_released and entry_is_prepared() else -1.0
	character.set_swim_style(trim, smoothstep(0.10, 1.40, speed) if _reverse_swim else 0.0,
		_wall_brace, _bottom_trim, _brake_pose, entry)
	character.set_swim_motion(speed / CRUISE_SPEED,
		clampf(velocity.y / CRUISE_SPEED, -1.0, 1.0), _turn_ratio, sprinting)

func update_camera(dt: float, snap := false) -> void:
	if camera == null or map == null or machine.current == "surface": return
	var subject := _map_position()
	var entry_view: bool = machine.current == "enter"
	var entry_progress := _entry_progress() if entry_view else 1.0
	var view_yaw := _entry_yaw if _entry_view_locked and entry_view else yaw
	var view_pitch := pitch
	var view_distance := distance
	var view_fov := SPRINT_FOV if sprinting else FOV
	var heave := 0.0
	if entry_view:
		# 准备阶段也先写入入水构图；只有 release 后才加入动态镜头。
		view_pitch = lerpf(_entry_pitch + ENTRY_PITCH_LIFT, pitch, entry_progress)
		view_distance = lerpf(ENTRY_START_DISTANCE, distance, entry_progress)
		view_fov = lerpf(ENTRY_FOV, FOV, entry_progress)
		if _entry_released:
			heave = sin(entry_progress * PI) * ENTRY_HEAVE
	var k := 1.0 if snap or dt <= 0.0 else 1.0 - exp(-dt / 0.07)
	_look_yaw = lerp_angle(_look_yaw, view_yaw, k)
	_look_pitch = lerpf(_look_pitch, clampf(view_pitch, -1.1, 1.15), k)
	var forward := Vector3(-sin(_look_yaw), 0.0, -cos(_look_yaw))
	var lead := Vector3.ZERO if entry_view else velocity.limit_length(CRUISE_SPEED) * 0.10
	var target := subject + Vector3.UP * (0.40 + heave) + lead
	# target 与臂端同时在水下，clip/短臂缓出得到的中间点才也满足水面限制。
	target.y = minf(target.y, float(map.call("dive_water_level")) - 0.35)
	if not _camera_valid or snap:
		_camera_target = target
		_boom_length = view_distance
		_camera_valid = true
	else:
		# 主体位移直接继承，阻尼仅吃掉前视/方向变化，不让镜头拖着追游泳者。
		_camera_target += subject - _last_subject
		_camera_target = _camera_target.lerp(target, 1.0 - exp(-dt / 0.16))
	_last_subject = subject
	var orbit := Vector3(-forward.x * cos(_look_pitch), sin(_look_pitch), -forward.z * cos(_look_pitch)).normalized()
	var desired := _camera_target + orbit * clampf(view_distance, ZOOM_MIN, ZOOM_MAX)
	desired.y = minf(desired.y, float(map.call("dive_water_level")) - 0.3)
	var safe: Vector3 = map.call("dive_camera_clip", _camera_target, desired, 0.32)
	var safe_length := _camera_target.distance_to(safe)
	# 贴墙立即收回；离墙缓出，任何插值后再复验，禁止镜头插值穿过障碍。
	_boom_length = safe_length if snap or safe_length < _boom_length else lerpf(_boom_length, safe_length, k)
	var pose := _camera_target + (_camera_target.direction_to(safe) * minf(_boom_length, safe_length))
	pose = map.call("dive_camera_clip", _camera_target, pose, 0.32)
	camera.global_position = pose
	if camera.global_position.distance_to(_camera_target) > 0.01: camera.look_at(_camera_target, Vector3.UP)
	camera.fov = lerpf(camera.fov, view_fov, k * 0.4 if not snap else 1.0)

func snapshot() -> Dictionary:
	return {"phase": machine.current, "motion": motion, "position": _map_position(),
		"velocity": velocity, "speed": velocity.length(), "speed_ratio": velocity.length() / CRUISE_SPEED,
		"yaw": yaw, "pitch": pitch, "distance": distance, "sprinting": sprinting,
		"navigation": not route.is_empty(), "route": route.duplicate(), "camera_fov": camera.fov if camera != null else FOV,
		"entry_progress": _entry_progress(), "entry_released": _entry_released,
		"entry_ready": entry_is_prepared(), "entry_effect": entry_effect.snapshot() if entry_effect != null else {},
		"swim_response": {"wall_clearance": _wall_clearance, "bottom_clearance": _bottom_clearance,
			"brace": _wall_brace, "bottom": _bottom_trim, "brake": _brake_pose, "reverse": _reverse_swim},
		"air": air.ratio(), "lamp": air.lamp, "state_owner": "shared_dive_runtime"}

func toggle_lamp() -> void:
	if transition_frozen: return
	air.lamp = not air.lamp
	_emit_message("头灯 " + ("开启" if air.lamp else "关闭"))
	_emit_air()

func reset_pointer() -> void:
	_drag = false
	_left_pressed = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: reset_pointer()

func _exit_tree() -> void:
	# Core FSM states hold machine references. Break the graph on map unload.
	for state in machine.states.values():
		state.machine = null
		state.context = null
	machine.states.clear()
	machine.context = null

func _physics_process(dt: float) -> void:
	if not Engine.is_editor_hint():
		machine.tick(minf(dt, 0.1))
		sample_effects(dt)

## Pure ambient presentation: does not advance FSM, motion or oxygen.
func sample_effects(dt: float) -> void:
	if map == null: return
	if entry_effect != null and _entry_released and machine.current in ["enter", "swim"] \
			and (not transition_frozen or machine.current == "enter"):
		entry_effect.update_entry(dt, true)
	if transition_frozen and not (machine.current == "enter" and _entry_released): return
	if breath_bubbles == null or machine.current != "swim": return
	breath_bubbles.update_breath(dt, true, velocity.length() / CRUISE_SPEED,
		maxf(0.0, float(map.call("dive_water_level")) - _map_position().y))

func _process(dt: float) -> void:
	if not Engine.is_editor_hint() and machine.current != "surface": update_camera(dt)

func _unhandled_input(event: InputEvent) -> void:
	if transition_frozen or Engine.is_editor_hint() or machine.current != "swim": return
	if map != null and bool(map.get_meta("underwater_surface_debug_open", false)):
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_drag = event.pressed
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_left_origin = event.position
				_left_pressed = true
				_left_moved = false
			elif _left_pressed:
				_left_pressed = false
				if not _left_moved and event.position.distance_to(_left_origin) <= 8.0: swim_to_screen(event.position)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			distance = clampf(distance + (-0.8 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8), ZOOM_MIN, ZOOM_MAX)
		else: return
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if _left_pressed and event.position.distance_to(_left_origin) > 8.0: _left_moved = true
		if _drag:
			yaw -= event.relative.x * 0.004
			pitch = clampf(pitch + event.relative.y * 0.003, -1.1, 1.15)
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		if code == KEY_F: toggle_lamp()
		elif code == KEY_R:
			yaw = _facing + PI
			pitch = 0.14
		else: return
		get_viewport().set_input_as_handled()

func _state_enter(id: String, _payload: Dictionary) -> void:
	match id:
		"surface":
			if is_instance_valid(danger):
				danger.queue_free()
				danger = null
			_auto_surface = false
			velocity = Vector3.ZERO
			_reset_swim_response()
			sprinting = false
			exit_presentation_granted = false
			exit_presentation_finished = false
			if air != null: air.surface_refill_enabled = true
			reset_pointer()
			if character != null:
				character.set_diving(false)
				character.visible = false
				character.set_process(false)
			if _session_started:
				_session_started = false
				map.call("dive_end")
		"enter":
			_auto_surface = false
			character.set_diving(true)
			character.visible = true
			character.set_process(true)
			_facing = yaw + PI
			update_character(0.0)
			update_camera(0.0, true)
			if _entry_released: _start_entry_effect()
		"swim":
			velocity = Vector3.ZERO
			if velocity.length_squared() < 0.01: _facing = yaw + PI
			update_character(0.0)
			# 不在状态切换瞬间重置相机；下一帧沿入水终点连续回到基础镜头。
		"exit":
			cancel_navigation()
			_reset_swim_response()
			reset_pointer()
			map.call("dive_exit_begin")
			# Production session starts its iris immediately for manual/oxygen exit.
			# Low-level preview/test maps without a session retain the normal exit action.
			if map.has_meta("request_surface_transition"):
				var transition: Callable = map.get_meta("request_surface_transition")
				if transition.is_valid(): transition.call()

func _state_tick(id: String, dt: float) -> void:
	if map == null: return
	if transition_frozen and id != "enter" and not (id == "exit" and exit_presentation_granted): return
	match id:
		"enter":
			var ready := entry_is_prepared()
			if ready and (not transition_frozen or _entry_released):
				_start_entry_effect()
				var before := _map_position()
				var done: bool = map.call("dive_entry_tick", dt)
				velocity = (_map_position() - before) / maxf(dt, 0.001)
				if done:
					velocity = Vector3.ZERO
					machine.change("swim")
			_sync_depth()
			update_character(dt)
			map.call("dive_content_tick", 0.0)
		"swim":
			step_swim(dt)
			map.call("dive_content_tick", dt)
		"exit":
			var before := _map_position()
			var done: bool = map.call("dive_exit_tick", dt)
			velocity = (_map_position() - before) / maxf(dt, 0.001)
			_sync_depth()
			update_character(dt)
			map.call("dive_content_tick", 0.0)
			# 正式 Session 会在真实黑帧后调用 complete_exit_presentation()；
			# 这里不自动进入 surface，否则 exit 完成的第一帧就会隐藏地图/角色，
			# 而幕布尚未遮黑，造成明场闪变。无 Session 的旧预览/专项夹具仍保留原行为。
			if done:
				if map.has_meta("request_surface_transition"):
					exit_presentation_finished = true
				else:
					machine.change("surface")

func _sync_depth() -> void:
	map.set("depth", maxf(0.0, float(map.call("dive_water_level")) - _map_position().y))

func _map_position() -> Vector3:
	return map.call("dive_position") if map != null else Vector3.ZERO

func _emit_air() -> void:
	if map != null:
		map.emit_signal("air_changed", air.ratio(), air.lamp, int(map.call("discovered_count")), int(map.call("chest_count")))

func _emit_message(text: String) -> void:
	if map != null: map.emit_signal("message", text)
