extends "res://src/npc/npc_actor.gd"
## A facility actor, not an eighth NpcService resident. Only this script drives her feet and work poses.
const Visits = preload("res://src/npc/npc_visits.gd")
const ID := Visits.BARISTA
const DISPLAY_NAME := "阿汐"
const ROLE := "咖啡师"
const PROFILE := {"id": ID, "display_name": DISPLAY_NAME, "appearance": {
	"hair_style": "low_braid", "hair_color": "cocoa", "top": "vest", "top_color": "cream",
	"bottom": "trousers", "bottom_color": "navy", "hat": "none"}}
# +X runs along the service counter. Both points are on the same supported deck strip.
const WORK_OFFSET := Vector3(0.45, 0.0, 0.0)
const ARRIVAL := 0.018
const WALK_SPEED := 0.56
const CLOCK_POLL := 0.35
const WORK_POSE := {"prep": "barista_prep", "cups": "barista_cups", "closing": "barista_closing"}
const WORK_YAW := {"prep": -0.55, "cups": -0.15, "closing": 0.32}
const IDLE_TIME := {"prep": 3.4, "cups": 5.2, "closing": 7.0}
const GESTURE_TIME := 1.45
const GREET_TIME := 0.80
const FLOOR_PROBE := 0.08
const FLOOR_RANGE := 0.045

var _station: Marker3D
var _read_world: Callable
var _enabled: Callable
var _guest: Marker3D
var _talking := false
var _present := false
var _shift := "prep"
var _state := "idle"
var _wait := 1.3
var _clock_left := 0.0

func bind(world_query: Callable, enabled_query: Callable) -> void:
	_station = get_parent() as Marker3D
	_read_world = world_query
	_enabled = enabled_query
	configure(PROFILE)
	set_scene_ground(true)
	set_grounded_motion(true)
	# Use the scene as support, but do not insert a new obstruction for visitors.
	collision_layer = 0
	for task: String in WORK_POSE:
		register_action(WORK_POSE[task], CounterGesture.new(task, GESTURE_TIME), GESTURE_TIME)
	register_action("barista_greet", CounterGesture.new("greet", GREET_TIME), GREET_TIME)
	_refresh_clock()

static func shift_for(hour: float) -> String:
	if hour >= 6.0 and hour < 11.0: return "prep"
	if hour >= 11.0 and hour < 17.0: return "cups"
	return "closing"

func _refresh_clock() -> void:
	var world: Dictionary = _read_world.call()
	_shift = shift_for(float(world.get("hour", 7.0)))
	_clock_left = CLOCK_POLL

func set_guest(seat: Marker3D, talking: bool) -> void:
	var was_serving := _state in ["greeting", "talking"]
	if _guest == seat and _talking == talking and (seat != null or not was_serving): return
	_guest = seat
	_talking = talking
	if is_instance_valid(seat):
		_stop_walking()
		if not was_serving or talking: cancel_action("barista_guest_priority")
		_state = "talking" if talking else "greeting"
		if not was_serving and not talking:
			play_action("barista_greet")
	elif was_serving:
		cancel_action("barista_guest_left")
		_state = "returning"
		_wait = 1.8

func pause_work() -> void:
	_guest = null
	_talking = false
	_present = false
	_stop_walking()
	cancel_action("barista_inactive")
	_state = "idle"
	_wait = 1.3
	_clock_left = 0.0

func refresh_after_restore() -> void:
	pause_work()
	_refresh_clock()

## Read-only diagnostics; this local brain never enters a save snapshot.
func behavior_snapshot() -> Dictionary:
	return {"state": _state, "shift": _shift, "animation": animation_state(), "local_position": position}

func _physics_process(delta: float) -> void:
	if _station == null: return
	if not is_visible_in_tree() or not _enabled.call():
		if _present: pause_work()
		return
	if not _present:
		_present = true
		_refresh_clock()
		if not is_instance_valid(_guest) and Vector2(position.x, position.z).length() > ARRIVAL:
			_state = "returning"
	_clock_left -= delta
	if _clock_left <= 0.0: _refresh_clock()
	if is_instance_valid(_guest) and _guest.is_visible_in_tree():
		_face(_station.to_local(_guest.global_position) - position, delta, 7.0)
		return
	if _state in ["greeting", "talking"]: set_guest(null, false)
	match _state:
		"idle", "blocked":
			_face(Vector3.BACK, delta)
			_wait -= delta
			if _wait <= 0.0:
				_state = "returning" if _state == "blocked" else "to_work"
		"to_work":
			if _walk_to(WORK_OFFSET, delta): _state = "turning_to_work"
		"turning_to_work":
			var yaw := float(WORK_YAW[_shift])
			rotation.y = rotate_toward(rotation.y, yaw, delta * 5.0)
			if absf(angle_difference(rotation.y, yaw)) <= 0.015:
				play_action(WORK_POSE[_shift])
				_state = "working"
		"working":
			if action_playback().is_empty(): _state = "returning"
		"returning":
			if _walk_to(Vector3.ZERO, delta):
				_state = "idle"
				_wait = float(IDLE_TIME[_shift])

func _face(direction: Vector3, delta: float, speed := 5.0) -> void:
	if Vector2(direction.x, direction.z).length_squared() > 0.00001:
		rotation.y = rotate_toward(rotation.y, atan2(direction.x, direction.z), delta * speed)

func _walk_to(target: Vector3, delta: float) -> bool:
	var offset := target - position
	offset.y = 0.0
	if offset.length() <= ARRIVAL:
		_stop_walking()
		return true
	_face(offset, delta, 8.5)
	if absf(angle_difference(rotation.y, atan2(offset.x, offset.z))) > 0.22:
		_stop_walking()
		return false
	var step := offset.limit_length(WALK_SPEED * delta)
	var next := _station.to_global(Vector3(position.x + step.x, 0.0, position.z + step.z))
	# Footing checks for spawning/berthing require a flat five-point patch. A
	# moving capsule can cross this deck's supported 45° edge bevels instead.
	if not _has_lane_support(next):
		_block_work_route()
		return false
	var world_step := next - global_position
	world_step.y = 0.0
	var motion := move_ground(world_step, delta)
	var actual: Vector3 = motion.moved
	if motion.blocked or not motion.grounded or Vector2(actual.x, actual.z).length() < 0.0001:
		_block_work_route()
		return false
	walk_speed_ratio = 0.52
	if not _walking: set_walking(true)
	return false

func _has_lane_support(next: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var cross_lane := _station.global_basis.z.normalized() * BODY_RADIUS * 0.65
	for point: Vector3 in [next, next + cross_lane, next - cross_lane]:
		var probe := PhysicsRayQueryParameters3D.create(point + Vector3.UP * FLOOR_PROBE,
			point - Vector3.UP * FLOOR_PROBE, SCENE_GROUND_LAYER)
		var hit := space.intersect_ray(probe)
		if hit.is_empty() or hit.normal.y < cos(floor_max_angle) or absf(hit.position.y - next.y) > FLOOR_RANGE:
			return false
	return true

func _stop_walking() -> void:
	velocity = Vector3.ZERO
	walk_speed_ratio = 0.0
	set_walking(false)

func _block_work_route() -> void:
	_stop_walking()
	_state = "blocked"
	_wait = 1.4

static func conversation(world: Dictionary, revisiting: bool) -> Array:
	var shift := shift_for(float(world.get("hour", 7.0)))
	var intro := "来得正好。豆子刚磨开，我叫%s。" % DISPLAY_NAME
	var cup := "早潮这杯我烘得浅，闻起来有点像晒过的橘皮。以前修船赶早班，我就靠这个味道醒神。"
	match shift:
		"cups":
			intro = "坐吧，这边有棚挡着，不晒。叫我%s就好。" % DISPLAY_NAME
			cup = "午后我常留一小壶冷下来的咖啡。把苦味喝慢了，还有点像烤面包边。"
		"closing":
			intro = "我在收台，不过靠外那把凳还留着。叫我%s就好。" % DISPLAY_NAME
			cup = "傍晚我不再开新一锅。以前守末班渡船也是这样，快收工了，也总得给赶路的人留个座。"
	if world.get("knows_barista", false):
		intro = "糖早就化了，你那把凳子还在。今天听不听我出个声音谜语？"
	if revisiting:
		intro = "又见面了。你坐你的，我把手上的事先放一放。"
	var tide := "海风不大的时候，屋顶的豆子会跟着船一起晃。我给花箱多钉了一道木条，才没让它们滚出去。"
	if str(world.get("weather", "clear")) == "rain":
		intro = "回来啦，往篷里坐，别让雨淋着。" if revisiting else "往篷里坐吧，我叫%s。雨打在棚布上，跟旧船靠岸的声儿很像。" % DISPLAY_NAME
		tide = "遇上雨，我就听棚布上的水声辨风向。窗边先响，就去船尾看看吊绳有没有松。"
	if world.get("letter_reply", "") != "": intro = world.letter_reply
	var invitation := "我习惯留一把空凳。你想聊两句，还是就坐一会儿？"
	if not revisiting and world.get("unread_ticket", false):
		invitation = "船票上那只杯子是我画的。你外婆给了我一颗糖，说你下了末班船，准想找个地方坐坐。这把凳一直空着呢。"
	# 初见先听船票；再访多一个节目，原四项（包括静坐）顺序不变。
	var pages := [
		{"id":"hello", "speaker":DISPLAY_NAME, "text":intro, "next":"topics"},
		{"id":"topics", "speaker":DISPLAY_NAME, "text":invitation, "choices":[
			{"id":"boat", "text":"这船有故事吗？", "next":"ferry"},
			{"id":"coffee", "text":"今天这杯是什么？", "next":"beans"},
			{"id":"wind", "text":"聊聊海上的日子", "next":"tide"},
			{"id":"rest", "text":"就坐一会儿", "next":"quiet"}]},
		{"id":"ferry", "speaker":DISPLAY_NAME, "text":"我原先在渡船上当修理学徒。这条船退役那天，船长把旧钥匙塞给我，说船不跑了，也能留人歇脚。", "next":"ferry_end"},
		{"id":"ferry_end", "speaker":DISPLAY_NAME, "text":"我用修船剩下的木料搭了吧台，舷上那道旧擦痕没磨掉。以前过海的人扶过它，现在来喝咖啡的人也能扶。", "next":""},
		{"id":"beans", "speaker":DISPLAY_NAME, "text":cup, "next":""},
		{"id":"tide", "speaker":DISPLAY_NAME, "text":tide, "next":""},
		{"id":"quiet", "speaker":DISPLAY_NAME, "text":"那就不聊。海风够响了，你不用找话说。", "next":""},
	]
	if revisiting or world.get("knows_barista", false):
		pages[1].choices.append({"id":"program", "text":Visits.line(ID, "program"), "next":"show"})
		pages.append_array(Visits.program(ID, DISPLAY_NAME, int(world.get("day", 1))))
	return pages

class CounterGesture extends RefCounted:
	var task: String
	var duration: float

	func _init(id: String, seconds: float) -> void:
		task = id
		duration = seconds

	func sample(actor, delta: float) -> void:
		var t := clampf(actor.action_progress() + delta / duration, 0.0, 1.0)
		var lift := sin(PI * t)
		var sweep := sin(TAU * t * 2.0) * lift
		if task == "greet":
			actor.head_pivot.rotation.x = 0.18 * lift
			actor.right_arm.rotation.x = -0.22 * lift
			actor.right_elbow.rotation.x = -0.44 * lift
			return
		actor.body_pivot.rotation.x = 0.045 * lift
		actor.head_pivot.rotation.x = 0.17 * lift
		match task:
			"prep":
				actor.right_arm.rotation.x = -0.43 * lift
				actor.right_elbow.rotation.x = -0.55 * lift - 0.15 * sweep
				actor.left_elbow.rotation.x = -0.32 * lift
			"cups":
				actor.left_arm.rotation.x = -0.32 * lift + 0.12 * sweep
				actor.right_arm.rotation.x = -0.32 * lift - 0.12 * sweep
				actor.left_elbow.rotation.x = -0.49 * lift
				actor.right_elbow.rotation.x = -0.49 * lift
			"closing":
				actor.right_arm.rotation.x = -0.56 * lift
				actor.right_arm.rotation.y = 0.20 * sweep
				actor.right_elbow.rotation.x = -0.36 * lift
