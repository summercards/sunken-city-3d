extends RefCounted
## Sole owner of surface actor control. Scene/UI depend on commands and snapshots.
signal state_changed(previous: String, current: String)
signal mode_changed(mode: int)
const Machine = preload("res://src/core/state_machine.gd")
## 玩家步频倍率。R29「移动动画加快一倍」定为 2.0；R30「再加快 10%」定为 2.0×1.1=2.2。
## 只写表现层相位，不改坐标、碰撞与地速；NPC 走 `Character.walk_phase_scale` 的默认 1.0。
const PLAYER_WALK_PHASE_SCALE := 2.2
var machine = Machine.new()
var actor: Node3D
var vessel: Node3D
var world: Node3D
var interactor: Node
var ports: Dictionary
var interaction_target: Node3D
var stride = preload("res://src/player/actions/free_walk_action.gd").new()
var board = preload("res://src/player/actions/board_action.gd").new()
var disembark = preload("res://src/player/actions/disembark_action.gd").new()
var climb_action = preload("res://src/player/actions/climb_ladder_action.gd").new()
var climb_from := Vector3.ZERO
var climb_to := Vector3.ZERO
var climb_progress := 0.0
var climb_subject: Node3D
## 键盘移动意图（世界 xz 方向，已归一化；零 = 没按键）。由 Main 每帧写入，
## 这里只负责「能不能转成一次行走」，不读键盘也不读镜头。
var move_intent := Vector3.ZERO
## 当前行走速度（世界 m/s）。
## 镜头前视、步频、测试都只读这一个量，不再各自猜速度。
var move_velocity := Vector3.ZERO
## Shift 小跑只改变岸上自由行走的目标速度；不读键，Main 每帧写入。
var sprint_held := false
var _bar_seat: Marker3D
var _bar_stand: Marker3D
var _bar_entry_feet := Vector3.INF
var _bar_support = preload("res://src/navigation/berth_transfer.gd").new()

func configure(body: Node3D, boat: Node3D, root: Node3D, interaction: Node, boundary: Dictionary) -> void:
	actor = body
	actor.set_scene_ground(true)
	if "walk_phase_scale" in body:
		body.walk_phase_scale = PLAYER_WALK_PHASE_SCALE
	vessel = boat
	world = root
	interactor = interaction
	ports = boundary
	var nodes := {
		"sleeping":preload("res://src/player/states/sleeping.gd").new(),
		"climbing":preload("res://src/player/states/climbing.gd").new(),
		"ashore_idle":preload("res://src/player/states/ashore_idle.gd").new(),
		"strolling":preload("res://src/player/states/strolling.gd").new(),
		"bar_seated":preload("res://src/player/states/bar_seated.gd").new(),
		"interacting":preload("res://src/player/states/interacting.gd").new(),
		"boarding":preload("res://src/player/states/boarding.gd").new(),
		"boat_idle":preload("res://src/player/states/boat_idle.gd").new(),
		"sailing":preload("res://src/player/states/sailing.gd").new(),
		"diving":preload("res://src/player/states/diving.gd").new()}
	var edges := {
		"sleeping":["ashore_idle"],
		"climbing":["ashore_idle"],
		"ashore_idle":["strolling","boarding","diving","interacting","climbing","bar_seated"],
		"strolling":["ashore_idle","strolling","boarding"],
		"interacting":["ashore_idle","boarding","diving"],
		"bar_seated":["ashore_idle"],
		"boarding":["boat_idle"], "boat_idle":["sailing","diving","boarding"],
		"sailing":["boat_idle"], "diving":["boat_idle","ashore_idle"]}
	machine.transitioned.connect(_transitioned)
	machine.configure(self, nodes, edges, "boat_idle")

func _transitioned(previous: String, current: String) -> void:
	if is_instance_valid(actor) and actor.has_method("set_boat_seated"):
		actor.set_boat_seated(current in ["boat_idle","boarding","sailing"])
	if is_instance_valid(actor) and actor.has_method("set_grounded_motion"):
		actor.set_grounded_motion(current in ["ashore_idle","strolling","interacting","sleeping"])
	if is_instance_valid(actor) and actor.has_method("set_climbing"):
		actor.set_climbing(current == "climbing")
	if current != "strolling": sprint_held = false
	if is_instance_valid(actor) and actor.has_method("set_sprinting"):
		actor.set_sprinting(sprint_held)
	mode_changed.emit(mode())
	state_changed.emit(previous, current)

func mode() -> int:
	if machine.current == "diving": return 3
	if machine.current == "sailing": return 2
	return 1 if machine.current in ["boat_idle","boarding"] else 0

func walking() -> bool: return machine.current == "strolling"
## Read-only compatibility alias for older verification callers.
func strolling() -> bool: return walking()
func climbing() -> bool: return machine.current == "climbing"
func state_id() -> String: return machine.current
func bar_seat() -> Marker3D: return _bar_seat if machine.current == "bar_seated" else null
func is_bar_seated() -> bool: return machine.current == "bar_seated"

const BAR_ENTRY_RADIUS := 0.65
const BAR_FOOTING_TOLERANCE := 0.14

func bar_entry_feet(seat: Marker3D, stand: Marker3D) -> Vector3:
	if machine.current != "ashore_idle" or not is_instance_valid(seat) or not is_instance_valid(stand): return Vector3.INF
	if actor.global_position.distance_to(stand.global_position) > BAR_ENTRY_RADIUS: return Vector3.INF
	var outward := stand.global_position - seat.global_position
	var approach := actor.global_position - seat.global_position
	if Vector2(outward.x, outward.z).normalized().dot(Vector2(approach.x, approach.z)) < 0.20: return Vector3.INF
	var tolerance := BAR_FOOTING_TOLERANCE
	var feet: Vector3 = _bar_support.safe_feet(actor, stand.global_position, tolerance, tolerance)
	var entry: Vector3 = _bar_support.safe_feet(actor, actor.global_position, tolerance, tolerance)
	if not feet.is_finite() or not entry.is_finite() or absf(feet.y - entry.y) > 0.06: return Vector3.INF
	var offset := feet - entry
	var from := Transform3D(actor.global_basis, entry + Vector3.UP * 0.02)
	if offset.length() > 0.015 and actor.test_move(from, offset, null, 0.002): return Vector3.INF
	return entry

func sit_at_bar(seat: Marker3D, stand: Marker3D) -> bool:
	var entry := bar_entry_feet(seat, stand)
	if not entry.is_finite(): return false
	clear_interaction()
	move_intent = Vector3.ZERO
	move_velocity = Vector3.ZERO
	_bar_entry_feet = entry
	_bar_seat = seat
	_bar_stand = stand
	actor.set_grounded_motion(false)
	actor.global_transform = Transform3D(seat.global_basis.orthonormalized(), seat.global_position + Vector3.UP * 0.02)
	actor.reset_physics_interpolation()
	return machine.change("bar_seated")

func bar_standing_feet() -> Vector3:
	if not is_bar_seated(): return Vector3.INF
	var tolerance := BAR_FOOTING_TOLERANCE
	if is_instance_valid(_bar_stand):
		var feet: Vector3 = _bar_support.safe_feet(actor, _bar_stand.global_position, tolerance, tolerance)
		if feet.is_finite(): return feet
	if _bar_entry_feet.is_finite():
		return _bar_support.safe_feet(actor, _bar_entry_feet, tolerance, tolerance)
	return Vector3.INF

func stand_from_bar() -> bool:
	if not is_bar_seated(): return false
	var feet := bar_standing_feet()
	if not feet.is_finite(): return false
	actor.global_position = feet
	actor.reset_physics_interpolation()
	_clear_bar_markers()
	return machine.change("ashore_idle")

func _clear_bar_markers() -> void:
	_bar_seat = null
	_bar_stand = null
	_bar_entry_feet = Vector3.INF

func tick(delta: float) -> void:
	if is_bar_seated() and is_instance_valid(_bar_seat):
		actor.global_transform = Transform3D(_bar_seat.global_basis.orthonormalized(), _bar_seat.global_position + Vector3.UP * 0.02)
	if actor.grounded_motion_enabled and machine.current in ["ashore_idle", "interacting"]:
		actor.move_on_scene(Vector3.ZERO, delta)
	machine.tick(delta)

## 仅标题暂停中的开场可以提交逐物理帧指令。不读按键、不存目的地，
## 与正常行走共用状态、加减速、地面碰撞和步态；没有演出端口时拒绝。
func story_step(direction: Vector3, speed_limit: float, delta: float) -> bool:
	if not ports.has("story_active") or not ports.story_active.call(): return false
	if machine.current not in ["ashore_idle", "strolling"]: return false
	move_intent = Vector3(direction.x, 0, direction.z).normalized()
	if move_intent != Vector3.ZERO and not walking():
		if not machine.change("strolling"): return false
	if walking(): stride.step(self, delta, clampf(speed_limit, 0.0, stride.SPEED))
	return true

func story_face(direction: Vector3) -> void:
	if not ports.has("story_active") or not ports.story_active.call(): return
	if machine.current != "ashore_idle": return
	actor.global_rotation = Vector3(0, atan2(direction.x, direction.z), 0)
	actor.set_preview_yaw(0.0)

func climb_ladder(start: Vector3, end: Vector3, subject: Node3D) -> Dictionary:
	if is_bar_seated(): return {"blocked": "请先从吧凳起身"}
	if subject == null or not is_instance_valid(subject):
		return {"blocked": "梯子已经不在了"}
	if mode() != 0 or (ports.has("input_blocked") and bool(ports.input_blocked.call())):
		return {"blocked": "现在不能爬梯子"}
	var from := Vector3(actor.global_position.x, start.y, actor.global_position.z)
	var to := end
	var prepared := climb_action.prepare(self, from, to, subject)
	if not bool(prepared.get("ok", false)):
		return {"blocked": "梯子位置不适合攀爬"}
	clear_interaction()
	return {"event": "ladder_climb_started", "ok": machine.change("climbing", prepared, true)}

func notify(text: String) -> void: ports.notify.call(text)
## 键盘移动的唯一写入口（SEA-MOVE-R20）。
##
## `dir` 是**世界**方向（Main 已按镜头朝向折算），长度只用于判「按没按」。
## 规则：
##   · 只有岸上（mode 0）能走；船上/潜水/入睡一律清零，船由 SEA-NAV 手动驾驶；
##   · 面板、过场、模态打开时不接管（`ports.input_blocked`）；
##   · 非零 → 从站立进入 strolling；
##   · 归零 → 只清意图，**不立刻换状态**：让 strolling 把速度收到 0 再回站定
##     （SEA-MOVE-R23）。立刻切状态会让减速那几帧没有任何人驱动，
##     表现为「松手瞬停」。
## 不做「按一下走一段」的节流：键盘是持续按住，速度由物理帧决定。
func set_sprint_held(on: bool) -> void:
	var blocked := ports.has("input_blocked") and bool(ports.input_blocked.call())
	sprint_held = on and not blocked and move_intent != Vector3.ZERO and mode() == 0 and machine.current == "strolling"
	if is_instance_valid(actor) and actor.has_method("set_sprinting"):
		actor.set_sprinting(sprint_held)

func set_move_intent(dir: Vector3) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	move_intent = flat.normalized() if flat.length_squared() > 0.000001 else Vector3.ZERO
	if not is_instance_valid(actor):
		return
	if move_intent == Vector3.ZERO:
		set_sprint_held(false)
		return
	if mode() != 0 or machine.current in ["diving","sleeping","boarding","interacting","climbing","bar_seated"]:
		move_intent = Vector3.ZERO
		set_sprint_held(false)
		return
	if ports.has("input_blocked") and bool(ports.input_blocked.call()):
		move_intent = Vector3.ZERO
		set_sprint_held(false)
		return
	if machine.current in ["ashore_idle","strolling"]:
		clear_interaction()
		machine.change("strolling")

func interact_here(target: Node3D, command := Callable()) -> bool:
	if mode() != 0 or is_bar_seated() or not interactor.candidates().has(target): return false
	clear_interaction()
	if not machine.change("interacting", {}, true): return false
	interaction_target = target
	interactor.preferred_target = target
	interactor.refresh_now()
	interactor.queue_command(target, command)
	interactor.auto_hold = true
	return true

func transfer_berth(afloat: bool) -> bool:
	if not ports.has("berth") or ((mode() not in [1, 2]) if afloat else mode() != 0): return false
	if not afloat and "boarding" not in machine.edges.get(machine.current, []): return false
	var result: Dictionary = ports.berth.call(afloat)
	if not result.has("point"): return false
	move_intent = Vector3.ZERO
	move_velocity = Vector3.ZERO
	if afloat:
		# The hull trigger is the interaction condition. Once accepted, finish the
		# short berth handoff at the authored park pose before releasing the rider.
		if result.has("dock_position"):
			vessel.place_at(result.dock_position, float(result.get("dock_yaw", vessel.rotation.y)))
		else:
			vessel.stop_drive()
		disembark.execute(self, result.point)
		machine.change("ashore_idle", {}, true)
	elif not machine.change("boarding"):
		return false
	if ports.has("berth_completed"): ports.berth_completed.call(afloat, result)
	return true

func clear_interaction() -> void:
	interaction_target = null
	if interactor != null:
		interactor.cancel()

func cancel() -> void:
	if is_instance_valid(actor) and actor.has_method("cancel_action"): actor.cancel_action("cancelled")
	clear_interaction()
	move_intent = Vector3.ZERO
	sprint_held = false
	move_velocity = Vector3.ZERO
	if is_instance_valid(actor):
		actor.walk_speed_ratio = 0.0
		if actor.has_method("set_sprinting"): actor.set_sprinting(false)
	# 通用取消（开背包、尝试读档）不是实际起身或恢复。
	if mode() == 3 or is_bar_seated(): return
	if mode() == 2: vessel.stop_drive()
	machine.change("ashore_idle" if mode()==0 else "boat_idle",{},true)

func reconcile_mode(value: int) -> void:
	# Compatibility projection for old debug/test entry points; normal commands own transitions.
	if value == mode(): return
	if is_bar_seated():
		mode_changed.emit(mode())
		return
	var next: String = ["ashore_idle","boat_idle","sailing","diving"][clampi(value,0,3)]
	machine.change(next,{},true)

func request_mode(value: int) -> bool:
	if value == mode(): return true
	if value == 1 and machine.current == "diving":
		board.execute(self)
	var next: String = ["ashore_idle","boat_idle","sailing","diving"][clampi(value,0,3)]
	return machine.change(next)

func complete_interaction() -> void:
	clear_interaction()
	if machine.current == "interacting": machine.change("ashore_idle")

func begin_sleep() -> void:
	cancel()
	# 清净空被临时堵住时，保留坐姿直到黑幕中的 restore_pose。
	if is_bar_seated() and not stand_from_bar(): return
	machine.change("sleeping",{},true)

func snapshot() -> Dictionary:
	return {"state":state_id(),"mode":mode(),"walking":walking()}

func restore_pose(data: Dictionary) -> void:
	cancel()
	var pos: Array = data.get("player",[])
	var ashore := int(data.get("mode",1)) == 0 and pos.size()==3
	if ashore:
		if actor.get_parent()!=world: actor.reparent(world,true)
		actor.global_position = Vector3(pos[0],pos[1],pos[2])
	else:
		board.execute(self)
	_clear_bar_markers()
	actor.set_diving(false)
	machine.change("ashore_idle" if ashore else "boat_idle",{},true)
	actor.reset_physics_interpolation()
