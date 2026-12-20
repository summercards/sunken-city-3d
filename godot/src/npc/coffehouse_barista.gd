extends "res://src/npc/npc_actor.gd"
## 岗位 NPC。由 NPC 系统持有，工作路线使用世界坐标，不写入居民关系存档。
const Visits = preload("res://src/npc/npc_visits.gd")
const ID := Visits.BARISTA
const DISPLAY_NAME := "阿汐"
const ROLE := "咖啡师"
const OPEN_HOUR := 6.0
const CLOSE_HOUR := 21.0
const HOURS := "06:00–21:00"
# 标题、上半段、下半段。按顺序讲完一轮再从第一篇开始。
const STORIES := [
	["渡船钥匙", "我原先在渡船上当修理学徒。这条船退役那天，船长把旧钥匙塞给我，说船不跑了，也能留人歇脚。",
		"我用修船剩下的木料搭了吧台，舷上那道旧擦痕没磨掉。以前过海的人扶过它，现在来喝咖啡的人也能扶。"],
	["第七盏灯", "挂灯那晚，我数来数去，船头总多出一盏。解开缆绳一看，那盏灯还跟着船走。",
		"原来是个划小船的孩子，举着一瓶萤火虫。他说，等他把我送到家，就拧开瓶盖，让它们也回家。"],
	["两张半票", "有个小姑娘每周都买两张半票。她坐靠窗那边，另一张就压在一盆小番茄底下。",
		"夏天她没再来。倒是有天清早，售票窗前搁了两颗番茄。底下那张纸条写着，乘客长大了，补全票。"],
	["水壶合奏", "我第一把壶嘴磕扁了，水一开就吹出两个音。每回它一响，码头那头准有个人跟着吹。",
		"换了新壶，那个人找上门来了。是位调琴师。他拎着小锤子问我，今天怎么不合奏啦？"],
	["那把黄伞", "船上有把黄伞，放了三年也没人领。每逢大雨，最后一个下船的人总能在舷梯边找到它。",
		"我有回赶上末班船，自己也借了一次。伞柄上密密地刻了小字，全是不同笔迹的‘明天还’。"],
	["盐罐家书", "老船长把信都藏在盐罐里。我问他是不是怕潮，他说，你伸手进去摸一封看看。",
		"只有一沓菜谱。每张最后都写着‘别再放盐了’。那是他妈妈的字，我照着做过，真的刚刚好。"],
	["四十分钟", "有位卖面包的师傅，天天坐头班船睡觉。到站我一碰他的肩，他就塞给我一个热面包。",
		"后来我才知道，他家就在上船的码头。他买张来回票，只为在浪里安安稳稳睡上四十分钟。"],
	["蓝色线团", "那阵子船尾总拖着一截蓝毛线。我一路收，一直收到最后一排，才看见一位奶奶在拆围巾。",
		"她孙女说自己长高了。奶奶嫌带来的线不够，就把自己的也拆了。下回我见到她俩，戴的是同一条。"],
	["一片晴天", "连着下了十天雨，船上那个画招牌的人在舱顶画了个天窗。里面有白云，还有一小块蓝天。",
		"有天真放晴了，大伙儿却挤在舱里抬头看。原来画里那朵白云上，多了一只伸懒腰的猫。"],
	["慢五分钟", "候船室那只钟总慢五分钟。我爬梯子调了三次，每次第二天去看，它又慢回去了。",
		"第四次我在梯子上碰见了船长。他朝桥上指了指。放学的孩子正背着书包，一路小跑赶末班船。"],
	["一杯星星", "有个常客总让我把咖啡倒进黑碟子里。我怕他烫着，给他拿了把勺，他又轻轻推回来。",
		"他把碟子端到甲板上，等涟漪停了才叫我过去。你猜那天的北斗七星，勺柄正好指着谁？"],
	["橘子籽", "从前冬天跑船，大家轮着剥橘子。最后那颗没人肯拿，一路滚进了我的工具箱。",
		"春天我收拾扳手，发现橘子早叫人拿走了。箱底躺着一小袋橘子籽，袋上写着，明年一人一棵。"],
	["打烊的铃", "刚开店时，我把渡船的旧铃挂在门边。九点一摇，码头上等船的人全都跑了过来。",
		"那晚我又煮了一壶，听他们讲完各自要去的地方。后来我把铃舌摘了。风一吹，它就轻轻摇个头。"]
]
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

var _home: Vector3
var _work: Vector3
var _forward: Vector3
var _home_yaw: float
var _read_world: Callable
var _enabled: Callable
var _guest: Marker3D
var _talking := false
var _present := false
var _station_visible := false
var _on_duty := false
var _shift := "prep"
var _state := "idle"
var _wait := 1.3
var _clock_left := 0.0

func bind(world_query: Callable, enabled_query: Callable) -> void:
	hide()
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

## 仅在站点入场时读取落脚点、工作目标和朝向。路线端点按实际吧台布局换算，
## 角色、胶囊和步速始终使用世界单位。
func assign_station(frame: Transform3D) -> void:
	pause_work()
	_home = frame.origin
	_work = frame * WORK_OFFSET
	_home_yaw = atan2(frame.basis.z.x, frame.basis.z.z)
	_forward = Vector3.BACK.rotated(Vector3.UP, _home_yaw)
	global_position = _home
	global_rotation.y = _home_yaw
	reset_physics_interpolation()

func leave_station() -> void:
	_station_visible = false
	pause_work()
	hide()

func enter_station() -> void:
	_station_visible = true
	visible = _on_duty

func set_on_duty(value: bool) -> void:
	if _on_duty == value: return
	_on_duty = value
	if not value:
		pause_work()
		_shift = "closed"
	else:
		_refresh_clock()
	visible = value and _station_visible

static func is_open(hour: float) -> bool:
	return hour >= OPEN_HOUR and hour < CLOSE_HOUR

static func shift_for(hour: float) -> String:
	if not is_open(hour): return "closed"
	if hour < 11.0: return "prep"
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
	return {"state": _state, "shift": _shift, "animation": animation_state(), "world_position": global_position}

func _physics_process(delta: float) -> void:
	if not is_visible_in_tree() or not _enabled.call():
		if _present: pause_work()
		return
	if not _present:
		_present = true
		_refresh_clock()
		if not is_instance_valid(_guest) and Vector2(global_position.x - _home.x, global_position.z - _home.z).length() > ARRIVAL:
			_state = "returning"
	_clock_left -= delta
	if _clock_left <= 0.0: _refresh_clock()
	if is_instance_valid(_guest) and _guest.is_visible_in_tree():
		_face(_guest.global_position - global_position, delta, 7.0)
		return
	if _shift == "closed": return
	if _state in ["greeting", "talking"]: set_guest(null, false)
	match _state:
		"idle", "blocked":
			_face(_forward, delta)
			_wait -= delta
			if _wait <= 0.0:
				_state = "returning" if _state == "blocked" else "to_work"
		"to_work":
			if _walk_to(_work, delta): _state = "turning_to_work"
		"turning_to_work":
			var yaw := _home_yaw + float(WORK_YAW[_shift])
			global_rotation.y = rotate_toward(global_rotation.y, yaw, delta * 5.0)
			if absf(angle_difference(global_rotation.y, yaw)) <= 0.015:
				play_action(WORK_POSE[_shift])
				_state = "working"
		"working":
			if action_playback().is_empty(): _state = "returning"
		"returning":
			if _walk_to(_home, delta):
				_state = "idle"
				_wait = float(IDLE_TIME[_shift])

func _face(direction: Vector3, delta: float, speed := 5.0) -> void:
	if Vector2(direction.x, direction.z).length_squared() > 0.00001:
		global_rotation.y = rotate_toward(global_rotation.y, atan2(direction.x, direction.z), delta * speed)

func _walk_to(target: Vector3, delta: float) -> bool:
	var offset := target - global_position
	offset.y = 0.0
	if offset.length() <= ARRIVAL:
		_stop_walking()
		return true
	_face(offset, delta, 8.5)
	if absf(angle_difference(global_rotation.y, atan2(offset.x, offset.z))) > 0.22:
		_stop_walking()
		return false
	var step := offset.limit_length(WALK_SPEED * delta)
	var next := global_position + step
	next.y = _home.y
	# Footing checks for spawning/berthing require a flat five-point patch. A
	# moving capsule can cross this deck's supported 45° edge bevels instead.
	if not _has_lane_support(next):
		_block_work_route()
		return false
	var motion := move_ground(step, delta)
	var actual: Vector3 = motion.moved
	if motion.blocked or not motion.grounded or Vector2(actual.x, actual.z).length() < 0.0001:
		_block_work_route()
		return false
	walk_speed_ratio = 0.52
	if not _walking: set_walking(true)
	return false

func _has_lane_support(next: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var cross_lane := _forward * BODY_RADIUS * 0.65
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

static func conversation(world: Dictionary, revisiting: bool, story_index := 0) -> Array:
	var story: Array = STORIES[story_index % STORIES.size()]
	var shift := shift_for(float(world.get("hour", 7.0)))
	var intro := "来得正好。豆子刚磨开，我叫%s。" % DISPLAY_NAME
	var cup := "早潮这杯我烘得浅，闻起来有点像晒过的橘皮。以前修船赶早班，我就靠这个味道醒神。"
	match shift:
		"cups":
			intro = "坐吧，这边有棚挡着，不晒。叫我%s就好。" % DISPLAY_NAME
			cup = "午后我常留一小壶冷下来的咖啡。把苦味喝慢了，还有点像烤面包边。"
		"closing":
			intro = "灯底下暖和，坐近些吧。我叫%s，今晚开到九点。" % DISPLAY_NAME
			cup = "晚上这杯加了点热牛奶。以前赶末班渡船的人总捧着它，手暖了，才肯慢慢喝。"
	if world.get("knows_barista", false):
		intro = "糖早就化了，你那把凳子还在。今天听不听我出个声音谜语？"
	if revisiting:
		intro = "又见面了。你坐你的，我把手上的事先放一放。"
	var tide := "海风不大的时候，屋顶的豆子会跟着船一起晃。我给花箱多钉了一道木条，才没让它们滚出去。"
	if str(world.get("weather", "clear")) == "rain":
		intro = "回来啦，往篷里坐，别让雨淋着。" if revisiting else "往篷里坐吧，我叫%s。雨打在棚布上，跟旧船靠岸的声儿很像。" % DISPLAY_NAME
		tide = "遇上雨，我就听棚布上的水声辨风向。窗边先响，就去船尾看看吊绳有没有松。"
	if world.get("season","")=="spring" and int(world.get("season_day",0)) in [1,2,3]:
		intro = "新年好！我多包了两盘饺子，留着晚上带去楼顶。你也来坐坐吧。"
	if world.get("letter_reply", "") != "": intro = world.letter_reply
	var invitation := "我习惯留一把空凳。你想聊两句，还是就坐一会儿？"
	if shift == "closing":
		invitation = "外头起风了。趁杯子还暖，听我讲讲《%s》？" % story[0]
	if float(world.get("hour", 7.0)) >= 20.5:
		invitation = "九点打烊。别急，《%s》这段我慢慢讲，你听完再走。" % story[0]
	if not revisiting and world.get("unread_ticket", false):
		invitation = "船票上那只杯子是我画的。你外婆给了我一颗糖，说你下了末班船，准想找个地方坐坐。这把凳一直空着呢。"
	# 初见先听船票；再访多一个节目，原四项（包括静坐）顺序不变。
	var pages := [
		{"id":"hello", "speaker":DISPLAY_NAME, "text":intro, "next":"topics"},
		{"id":"topics", "speaker":DISPLAY_NAME, "text":invitation, "choices":[
			{"id":"boat", "text":"听故事 · %s" % story[0], "next":"ferry"},
			{"id":"coffee", "text":"今天这杯是什么？", "next":"beans"},
			{"id":"wind", "text":"聊聊海上的日子", "next":"tide"},
			{"id":"rest", "text":"就坐一会儿", "next":"quiet"}]},
		{"id":"ferry", "speaker":DISPLAY_NAME, "text":story[1], "next":"ferry_end"},
		{"id":"ferry_end", "speaker":DISPLAY_NAME, "text":story[2], "next":""},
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
