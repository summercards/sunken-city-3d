extends RefCounted
## 钓鱼的表现层：抛竿 / 持竿等待 / 咬钩提竿 / 收鱼举鱼，四段全程序化。
##
## 分层与 rowing 完全同构：
##   · 规则（现在到哪一步、这一竿钓到什么）在 fishing_service.gd，本文件不知道任何玩法；
##   · 阶段与进度经 `state_query` 注入（返回 Dictionary），本文件不 import 玩法模块；
##   · 鱼竿、钓线、浮漂、渔获由 fishing_rig.gd 拥有，本文件只读它的挂点去摆双手 IK，
##     竿的姿态由本文件按姿势表插值后**提交**给 rig，rig 不反向写手臂。
##
## 坐标约定（角色局部）：**+X 右、+Y 上、+Z 前**。
## 依据：`avatar_visual.carry_front_clearance()` 把「身前净空」算在 +Z，`rowing_action`
## 的桨握点也在 +Z 侧 —— 整套既有动作都以 +Z 为前。写成 -Z 会让握点落到背后、
## 竿指向背后、落水点抛到船尾（第一版就是这么错的，探针抓到左手臂横穿胸口才暴露）。
##
## 鱼竿模型原点 = 右手握点，竿身沿 +Y，绕线轮与导环朝 -Z（工作侧）。
##
## 姿势表的几何约束（踩过才知道，改表前先读）：
##   1. 双手握距由模型固定 —— 左手在竿上 0.28 m。所以竿一律**朝左偏**（dir.x < 0）：
##      左手握点才会靠近左肩。竿一旦朝右偏，左手就要横跨整个胸口（实测插进衬衫 11 cm）。
##   2. 蓄力不能靠「竿梢后摆」——竿指向身后时左手握点会落到躯干侧面甚至身体里。
##      蓄力是「举高 + 竿梢略偏后」，握点留在胸前。
##   3. 举鱼必须举到**身侧**，不能举在正前方：跟随相机在角色后上方约 38° 俯视，
##      1.9 m 高的身体会挡掉身前约 2.4 m 内的低处物体。竿梢朝左前上方，
##      鱼挂在身体左侧外，俯视才看得见。

const Dimensions = preload("res://src/avatar/avatar_dimensions.gd")
const Rowing = preload("res://src/player/animation/rowing_action.gd")

## 握点可达余量。IK 拉直也够不到时手会停在半路、竿看起来脱手，
## 所以先把竿整体拉到 96% 臂展以内，再解 IK。
const REACH_MARGIN := 0.96

## 竿身净空求解用：头骨半轴（参考体型，未乘 SCALE）与放大余量。
const HeadRadii := Vector3(0.258, 0.25, 0.253)
const HEAD_MARGIN := 1.25
## 竿长与采样。v002 竿身沿握点 2.44 m，握把以下（-0.16）那截在手里，不参与净空判定。
## 1.70 是 v001 的旧值 —— 竿加长到 2.44 之后用它采样，净空求解器只管得到竿的下半截，
## 竿梢那头会擦着头发过去（正是 `_clear_head` 存在的理由）。
const ROD_LENGTH := 2.44
const ROD_SAMPLE_START := 0.10
const ROD_SAMPLES := 28

## 姿势表。`at` = 右手握点：x / z 是绝对米（**正 z = 身前**），y 是髋与肩之间的 0..1 插值，
## 跟着角色体型走；`dir` = 竿身方向（未归一）；`bend` = 弯竿量（正 = 被往下拽弯）；
## `lean` = 上身前倾（绕 X，负 = 后仰）。
const POSES := {
	# 收竿待机：竿斜抱在身前，竿梢朝左上。
	"rest":   {"at": Vector3(0.10, 0.46, 0.225), "dir": Vector3(-0.10, 0.92, 0.38), "bend": 0.00, "lean": 0.03},
	# 蓄力：举高，竿梢从头左侧略往后压。握点仍在胸前。竿梢滞后于手（负 bend）。
	"back":   {"at": Vector3(0.26, 0.48, 0.26), "dir": Vector3(-0.40, 0.91, -0.12), "bend": -0.14, "lean": -0.08},
	# 满弓：蓄力到底 —— 竿梢压到接近水平、身体后仰到顶。这一格是「甩竿」读不读得出的关键：
	# 没有它，蓄力→甩出之间只是姿势插值，看不出「憋了一下」。
	"windup": {"at": Vector3(0.28, 0.54, 0.22), "dir": Vector3(-0.34, 0.80, -0.46), "bend": -0.30, "lean": -0.16},
	# 甩出：竿压到身前近乎放平，竿梢指向落水点。竿梢仍滞后于手。
	"out":    {"at": Vector3(0.08, 0.58, 0.215), "dir": Vector3(-0.10, 0.42, 0.90), "bend": -0.20, "lean": 0.17},
	# 压竿：出手之后竿继续往下压一截、竿梢朝落水点探出去，上身前倾到顶。
	# 真甩竿的竿梢是「甩过头再弹回来」的，没有这一格线就已经飞出去了。
	"follow": {"at": Vector3(0.06, 0.52, 0.26), "dir": Vector3(-0.14, 0.22, 0.96), "bend": 0.10, "lean": 0.24},
	# 持竿等口。
	"hold":   {"at": Vector3(0.08, 0.52, 0.22), "dir": Vector3(-0.18, 0.62, 0.76), "bend": 0.03, "lean": 0.07},
	# 咬钩：竿梢被点下去。
	"bite":   {"at": Vector3(0.08, 0.50, 0.22), "dir": Vector3(-0.18, 0.54, 0.82), "bend": 0.24, "lean": 0.10},
	# 提竿：举高，竿被鱼拽弯。
	"strike": {"at": Vector3(0.10, 0.62, 0.20), "dir": Vector3(-0.14, 0.88, 0.45), "bend": 0.46, "lean": -0.07},
	# 举鱼：竿近乎竖直、竿梢朝左外侧探出，鱼挂在竿梢下的长线上，正好落在身体左外侧。
	#
	# 为什么必须举到身侧而不是身前：跟随相机在角色后上方约 38° 俯视，1.9 m 高的身体
	# 会挡掉身前约 2.4 m 内的低处物体 —— 举在胸前正中，俯视看过去鱼就在身体背后，
	# 玩家完全看不到自己钓到了什么。
	"show":   {"at": Vector3(0.10, 0.66, 0.26), "dir": Vector3(-0.52, 0.80, 0.30), "bend": 0.14, "lean": 0.02},
}

## 抛竿：出手占 CASTING 时长的这一段起（0.52 处竿已甩到身前），其余时间是飞行。
##
## 2026-12-09 用户要求「甩竿的动画要长一些、完整一些」。v001 的三段是
## 蓄力 0.34 → 甩出 0.60 → 落定，之后就结束，抛竿动作一闪而过。
## 现在是四段：蓄力 → 满弓（憋住）→ 甩出 → 压竿（甩过头）→ 回稳。
## 满弓那一格把蓄力和出手拉开，玩家才看得出「先憋一下再甩」。
const CAST_RELEASE := 0.52
## 落水点：身前 CAST_REACH、左侧 CAST_SIDE，按真实浪面取高度。
##
## 人在船上**面朝船尾**（桨在座位 +Z 侧，划船本来就是背对船头），所以「身前」是船尾方向。
## 船尾凳在 z=1.50、船半宽约 1.1 m、桨在 x=±1.10 —— 落点取 z=3.4 / x=-1.6，
## 是在船尾外 1.9 m、左舷外 0.5 m 的开阔水面，线不会搭在船板或桨上。
## 放左侧是因为竿朝左偏（见上）。
const CAST_REACH := 3.4
const CAST_SIDE := -1.6
## 浮漂飞行时长（秒）。放慢到 0.62：浮漂是一道抛物线飞出去，
## 0.42 秒时它快到玩家跟不上，线也来不及读。
const CAST_FLIGHT := 0.62

## 渔获挂在竿梢下的线长：刚出水时短（贴着竿梢），举鱼时放长到身侧。
##
## 刚出水时鱼贴着竿梢，线长固定 0.30 m。
const HANG_DROP := 0.30
## 渔获被线拎着时的姿态（鼻尖朝上）。举到手里之后改用 `HELD_BASIS`。
##
## ⚠️ 右乘 `Basis(UP, PI)` 是**换模型**带来的：2026-12-11 起渔获换成海底鱼模型，
## 它的吻端在 **-Z**（旧 animal_mesh 是 +Z）。在旧基准的右侧补半圈，正好把新模型的
## 帧转回旧帧 —— 下面两张姿势表在屏幕上的朝向与旧版完全一致，不用逐格重调。
const MODEL_FRAME := Basis(Vector3.UP, PI)
const HANG_BASIS := Basis(Vector3.RIGHT, -PI * 0.5) * MODEL_FRAME

## landing 阶段的时间轴（占 landing 进度的比例）。
##   · 0 → EMERGE：鱼在水下被往水面提（**实体渔获**已经在钩上，线从竿尖垂进水里）；
##   · EMERGE：出水那一下（水花 + 涟漪）；
##   · EMERGE → RISE：鱼从水面被拎到竿梢下；
##   · RISE → 1.0：线放长，鱼落到身侧举着。
##
## 2026-12-10 用户要求「从出水开始，鱼钩上都是鱼的模型」：v001/v002 在 EMERGE 之前
## 由影子接手、实体渔获藏着，现在全程都是实体模型（影子在提竿开始就隐藏）。
const LANDING_EMERGE := 0.30
const LANDING_RISE := 0.66

## 收竿单手拿鱼（hold 阶段）。竿与钓线全部收起，左手拎着鱼举在身侧。
##
## 2026-12-10 用户要求「上来后收起鱼竿，单手拿着鱼」。
## 为什么是**左手**：v002 的举鱼姿势把鱼挂在身体左外侧（跟随相机在角色后上方约 38° 俯视，
## 1.9 m 高的身体会挡掉身前约 2.4 m 内的低处物体），换成手拿之后鱼必须还在那一侧才看得见。
## 竿收起来之后右手空出来，自然垂在身侧。
const HELD_AT := Vector3(-0.34, 0.78, 0.30)
## 举在手里时鱼身相对手的朝向：嘴朝上（被拎着），再朝外（左侧）斜出去，
## 鱼身才落在身体轮廓之外 —— 俯视机位下贴着身体会被 1.9 m 高的躯干挡掉。
const HELD_BASIS := Basis(Vector3.BACK, -0.35) * Basis(Vector3.RIGHT, -PI * 0.36) * MODEL_FRAME
## 空着的那只手垂在身侧的位置（body_pivot 局部；x / z 绝对米，y 是髋↔肩的 0..1 插值）。
const REST_AT := Vector3(0.24, 0.16, 0.08)
## 收竿动作用多久把竿收起来（秒，纯表现）：竿压回身前的同时鱼从线上换到手上。
const STOW_SECONDS := 0.35
## 提竿刚出水时鱼嘴在水面下多深（米）。与 fishing_shadow 的 SUBMERGE 同一量级，
## 这样「影子在的位置」和「实体鱼被拎上来的起点」对得上，不会凭空跳一截。
const EMERGE_DEPTH := 0.45

var rig: Node3D
## 返回 {"phase","progress","bob_depth","hooked","caught"}；见 fishing_service.gd。
var state_query: Callable

var _ik := Rowing.new()
var _t := 0.0
var _phase := ""
var _pose := {}
var _anchor := Vector3.ZERO
var _launched := false
var _retired := false
## 当前体型的髋 / 肩高度（body_pivot 局部空间），由 sample() 每帧从真身记录。
## 初始值是标准体型，只在隔离渲染 / 单测这种「没有角色」的场景才会真的用到。
var _hip_y := Dimensions.HIP_Y
var _shoulder_y := Dimensions.SHOULDER_Y
## 进入 hold 之后过了多久（秒）。收竿过渡与「鱼从线上换到手上」按它推进。
var _hold_time := 0.0
## hold 阶段把渔获从「线上」换到「手上」的那一截进度（0..1）。
var _hold_blend := 0.0


## 收竿：隐藏竿、浮漂、渔获并复位内部状态。
##
## 幂等 —— 主场景有三条路径会走到这里（ESC 取消、读档、睡觉），
## 重复调用不能把浮漂再抛一次或让线重新挂上去。
func retire() -> void:
	if _retired:
		return
	_retired = true
	_phase = ""
	_pose = {}
	_launched = false
	if rig != null and is_instance_valid(rig):
		rig.hide_bobber()
		rig.hide_catch()
		rig.set_catch("")
		rig.clear_effects()
		rig.visible = false


## 重新开竿前清掉收竿标记并把竿亮出来。抛竿入口调用。
func resume() -> void:
	_retired = false
	if rig != null and is_instance_valid(rig):
		rig.visible = true


func sample(a, delta: float) -> void:
	if rig == null or not is_instance_valid(rig):
		return
	if _retired:
		# 已收竿：不再摆姿势、不再动竿。宿主的 cancel_action 会在同一帧接走。
		rig.visible = false
		return
	_t += delta
	var state := _state()
	var phase := str(state.get("phase", "idle"))
	var progress := clampf(float(state.get("progress", 0.0)), 0.0, 1.0)
	var sink := clampf(float(state.get("bob_depth", 0.0)), 0.0, 1.0)
	var caught := str(state.get("caught", ""))
	var mood := str(state.get("mood", ""))
	var thrash := clampf(float(state.get("thrash", 0.0)), 0.0, 1.0)
	if phase != _phase:
		_enter(a, phase, str(state.get("hooked", "")), caught, float(state.get("length_cm", 0.0)))
		_phase = phase
	var holding := phase == "hold"
	if holding:
		_hold_time += delta
		_hold_blend = clampf(_hold_time / STOW_SECONDS, 0.0, 1.0)
		rig.set_stow(_hold_blend)
	else:
		_hold_time = 0.0
		_hold_blend = 0.0
	var target := _target(phase, progress, caught)
	_pose = _ease_pose(_pose, target, 1.0 - exp(-delta / 0.06))
	_seat(a, float(_pose.lean))
	# 记下当前体型的髋 / 肩高度。body_pivot 局部 → 世界必须走 global_transform
	# （坐姿下沉 + 前倾都在里面），单手拿鱼的位置也按它插值。
	_hip_y = float(a._avatar_factors.hip_y)
	_shoulder_y = a.avatar_shoulder(1).y
	rig.global_transform = a.body_pivot.global_transform * _rod_transform(a, _pose)
	# 弯竿方向不写死在表里：正 bend = 竿梢被「下方的拉力」拽弯（咬钩 / 提竿），
	# 负 bend = 竿梢滞后于手的甩动（蓄力 / 甩出）。方向用世界空间给，rig 自己判符号。
	var bend_amount := float(_pose.bend)
	rig.set_bend(absf(bend_amount), Vector3.DOWN if bend_amount >= 0.0 else -_pose_dir_world(a, _pose))
	if holding:
		# 单手拿鱼：左手捏着鱼嘴举在身侧，右手空出来垂着。
		var hand := _held_hand(a)
		_ik.pose_arm(a.left_arm, a.left_elbow, a.body_pivot.to_local(hand), -1, float(a._avatar_factors.arm_length))
		_ik.pose_arm(a.right_arm, a.right_elbow, _rest_hand(a), 1, float(a._avatar_factors.arm_length))
	else:
		_ik.pose_arm(a.right_arm, a.right_elbow, a.body_pivot.to_local(rig.grip_target_right()), 1, float(a._avatar_factors.arm_length))
		_ik.pose_arm(a.left_arm, a.left_elbow, a.body_pivot.to_local(rig.grip_target_left()), -1, float(a._avatar_factors.arm_length))
	if phase == "casting":
		_maybe_launch(progress)
	_place_catch(a, phase, progress, caught)
	# 鱼影从「背离船的一侧」游过来：人在船上面朝船尾，落水点在船尾外，
	# 所以「背离船」= 竿的反方向在水平面上的投影。取不到竿方向时退化成角色正前方。
	var away := Vector3.FORWARD
	var rod_dir := (rig.global_basis.y as Vector3)
	rod_dir.y = 0.0
	if rod_dir.length_squared() > 0.001:
		away = rod_dir.normalized()
	var temper: Variant = state.get("temper", {})
	rig.sync_geometry(delta, _anchor, sink, _bob_visible(phase, progress), phase, progress, away, mood,
		thrash, temper if temper is Dictionary else {}, int(state.get("nibbles_left", 0)))


## 举鱼时捏着鱼嘴的那只手的世界位置。跟随体型走髋↔肩插值，再按身体朝向换到世界。
func _held_hand(a) -> Vector3:
	var sway := Vector3(0.0, 0.012 * sin(_t * 5.2), 0.008 * sin(_t * 3.7))
	var local := Vector3(HELD_AT.x, lerpf(_hip_y, _shoulder_y, HELD_AT.y), HELD_AT.z) + sway
	return a.body_pivot.global_transform * local


## 空着的那只手垂在身侧的位置（body_pivot 局部）。
func _rest_hand(a) -> Vector3:
	return Vector3(REST_AT.x, lerpf(_hip_y, _shoulder_y, REST_AT.y), REST_AT.z)


func _state() -> Dictionary:
	if not state_query.is_valid():
		return {}
	var data: Variant = state_query.call()
	return data if data is Dictionary else {}


## 阶段切换：一次性把「这一段才有的东西」准备好。
func _enter(a, phase: String, hooked: String, caught: String, length_cm := 0.0) -> void:
	match phase:
		"casting":
			_launched = false
			_anchor = _cast_anchor(a)
			rig.set_catch("")
			rig.set_held(false)
			rig.hide_bobber()
		"waiting", "biting", "landing":
			# 体长一起给：举在手里的渔获按它缩放，同一鱼种里大个的那条要看得出来。
			# waiting 期也挂上（此时渔获仍是隐藏的），这样咬钩前的水下鱼影才能按同一
			# 份体长缩放 —— 影子大小与真钓上来的那条对得上。
			rig.set_catch(hooked, length_cm)
			rig.set_held(false)
		"hold":
			# 渔获已出水：竿与钓线收起来，改成单手拎着鱼（用户 2026-12-10 要求）。
			rig.set_catch(hooked, length_cm)
			rig.set_held(true)
			_hold_time = 0.0
		"done":
			rig.hide_bobber()
			if caught == "":
				rig.hide_catch()
			rig.set_held(false)
		_:
			rig.hide_bobber()
			rig.hide_catch()
			rig.set_catch("")
			rig.set_held(false)


func _target(phase: String, progress: float, caught: String) -> Dictionary:
	match phase:
		"casting":
			# 蓄力 → 满弓 → 甩出 → 压竿 → 回稳。五格各自缓入缓出，
			# 出手（CAST_RELEASE = 0.52）正好落在「甩出」走完的那一刻。
			if progress < 0.22:
				return _mix("rest", "back", smoothstep(0.0, 0.22, progress))
			if progress < 0.38:
				return _mix("back", "windup", smoothstep(0.22, 0.38, progress))
			if progress < 0.52:
				return _mix("windup", "out", smoothstep(0.38, 0.52, progress))
			if progress < 0.72:
				return _mix("out", "follow", smoothstep(0.52, 0.72, progress))
			return _mix("follow", "hold", smoothstep(0.72, 1.0, progress))
		"waiting":
			# 持竿等口：只做极小幅的呼吸起伏，不能有「在动」的感觉。
			var idle := _pose_of("hold").duplicate()
			var idle_dir: Vector3 = idle.dir
			idle.dir = idle_dir + Vector3(0.0, 0.018 * sin(_t * 1.25), 0.012 * sin(_t * 0.9))
			idle.bend = float(idle.bend) + 0.015 * sin(_t * 1.25 + 0.6)
			return idle
		"biting":
			# 咬钩：竿梢被点得一下一下往下拽。
			var bite := _pose_of("bite").duplicate()
			var tug := absf(sin(_t * 9.0))
			var bite_dir: Vector3 = bite.dir
			bite.bend = float(bite.bend) * (0.55 + 0.45 * tug)
			bite.dir = bite_dir + Vector3(0.0, -0.05 * tug, 0.0)
			return bite
		"landing":
			# 提竿三段：咬钩 → 举高（竿被拽弯）→ 举鱼。
			# 0.26 / 0.62 是 v001 的分界；现在 LAND_TIME 已放慢到 2.25 秒，
			# 前段（出水）留 0.30：鱼从水下被拎到竿梢这一程要有足够时间让玩家看清。
			if progress < LANDING_EMERGE:
				return _mix("bite", "strike", smoothstep(0.0, LANDING_EMERGE, progress))
			if progress < LANDING_RISE:
				return _pose_of("strike")
			return _mix("strike", "show", smoothstep(LANDING_RISE, 1.0, progress))
		"hold":
			# 竿已经收起来了：竿的姿势只是给「收竿过渡」用，竿本身不显示。
			return _pose_of("rest")
		"done":
			if caught == "":
				return _pose_of("rest")
			var show := _pose_of("show").duplicate()
			# 举着的时候手还在轻微晃，鱼才像刚出水。
			show.bend = float(show.bend) * (0.8 + 0.2 * sin(_t * 6.0))
			return show
	return _pose_of("rest")


func _bob_visible(phase: String, progress: float) -> bool:
	match phase:
		"waiting", "biting":
			return true
		"landing":
			# 鱼被提出水之后漂跟着线一起收走。
			return progress < LANDING_EMERGE
	return false


func _pose_of(id: String) -> Dictionary:
	return POSES[id]


## 姿势表里的竿方向换到世界空间。甩竿时竿梢「滞后」是指朝手的反方向弯，
## 也就是沿竿方向的负向 —— 用世界向量给 rig 判符号。
func _pose_dir_world(a, pose: Dictionary) -> Vector3:
	var dir: Vector3 = pose.dir
	return (a.body_pivot.global_basis * dir).normalized()


func _mix(from_id: String, to_id: String, t: float) -> Dictionary:
	var a: Dictionary = POSES[from_id]
	var b: Dictionary = POSES[to_id]
	var a_at: Vector3 = a.at
	var b_at: Vector3 = b.at
	var a_dir: Vector3 = a.dir
	var b_dir: Vector3 = b.dir
	return {
		"at": a_at.lerp(b_at, t),
		"dir": a_dir.lerp(b_dir, t),
		"bend": lerpf(float(a.bend), float(b.bend), t),
		"lean": lerpf(float(a.lean), float(b.lean), t),
	}


func _ease_pose(current: Dictionary, target: Dictionary, k: float) -> Dictionary:
	if current.is_empty():
		return target.duplicate()
	var c_at: Vector3 = current.at
	var c_dir: Vector3 = current.dir
	var t_at: Vector3 = target.at
	var t_dir: Vector3 = target.dir
	return {
		"at": c_at.lerp(t_at, k),
		"dir": c_dir.lerp(t_dir, k),
		"bend": lerpf(float(current.bend), float(target.bend), k),
		"lean": lerpf(float(current.lean), float(target.lean), k),
	}


## 坐姿：与 rowing 同一份座位挂点与反算，只把前倾量换成钓鱼自己的。
##
## 没有划船挂点时（隔离渲染 / 单测）退化成站姿：body_pivot 不下沉、腿不折，
## 这样脱离小船单独看动作也是对的。正式玩法只在船上钓鱼，走不到这一支。
## 退化分支必须保留调用方已经设好的朝向（`set_preview_yaw` 之类）——
## 直接赋 basis 会把 yaw 抹成 0，角色转了而竿不转，手和竿就脱开了。
func _seat(a, lean: float) -> void:
	if not a.rowing_pose_query.is_valid():
		var yaw: float = a.body_pivot.rotation.y
		a.body_pivot.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lean)
		a.body_pivot.position = Vector3.ZERO
		a.head_pivot.rotation.x = -lean * 0.6
		return
	var seat: Transform3D = a.rowing_pose_query.call().seat
	var local_seat: Transform3D = a.global_transform.affine_inverse() * seat
	var body_basis := local_seat.basis * Basis(Vector3.RIGHT, lean)
	var hip_height: float = a._avatar_factors.hip_y
	a.body_pivot.basis = body_basis
	a.body_pivot.position = local_seat.origin + local_seat.basis * Vector3(0, 0.05 * Dimensions.SCALE, 0) - body_basis * Vector3(0, hip_height, 0)
	for pair in [[a.left_leg, a.left_knee], [a.right_leg, a.right_knee]]:
		pair[0].rotation = Vector3(-1.50 - lean, 0, 0)
		pair[1].rotation = Vector3(1.52, 0, 0)
	a.head_pivot.rotation.x = -lean * 0.6


## 竿在 body_pivot 局部空间的变换。握点高度按髋↔肩插值。
func _rod_transform(a, pose: Dictionary) -> Transform3D:
	var at: Vector3 = pose.at
	var hip: float = a._avatar_factors.hip_y
	var shoulder_y: float = a.avatar_shoulder(1).y
	var xf := Transform3D(_rod_basis(pose.dir), Vector3(at.x, lerpf(hip, shoulder_y, at.y), at.z))
	return _fit_reach(a, _clear_head(a, xf))


## 竿的 basis：+Y 沿竿身；工作侧（模型的 -Z，绕线轮与导环）尽量朝前上 ——
## 竿放平指前时工作侧朝上（导环在竿上方，鱼线才不会从竿下面穿出去），
## 竿竖起来时工作侧朝前（人看得见绕线轮）。
static func _rod_basis(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var reference := Vector3(0.0, 0.7071, 0.7071)
	var working := reference - y * reference.dot(y)
	if working.length_squared() < 0.0001:
		working = Vector3.UP
	working = working.normalized()
	var z := -working
	var x := y.cross(z).normalized()
	return Basis(x, y, z)


## 竿身净空：把竿绕握点转开，直到整根竿都不进头（含头发余量）。
##
## 姿势表是按标准体型手调的，但头像有 `head_size` / `head_width` 两个变形，
## 换个体型同一张表就可能从头顶擦过去 —— 蓄力姿势实测擦到 4 cm。
## 所以这里不做「表里再挪一点」，而是按当前体型的真实头骨尺寸自动把竿转开，
## 姿势表只管「大致朝哪」，净空交给求解器。
func _clear_head(a, xf: Transform3D) -> Transform3D:
	var center: Vector3 = a.head_pivot.position
	var head: float = float(a._avatar_factors.head)
	var wide: float = float(a._avatar_factors.head_width)
	var s := Dimensions.SCALE
	# 头骨半轴（body 空间）乘 1.25：头发与帽子比头骨大一圈，探针只判头骨会漏。
	var radii := Vector3(HeadRadii.x * s * head * wide, HeadRadii.y * s * head, HeadRadii.z * s * head) * HEAD_MARGIN
	var origin := xf.origin
	var dir := xf.basis.y
	for _pass in 6:
		var worst := 1.0
		var worst_at := 0.0
		for i in ROD_SAMPLES:
			var along := ROD_SAMPLE_START + (ROD_LENGTH - ROD_SAMPLE_START) * float(i) / float(ROD_SAMPLES - 1)
			var p := origin + dir * along
			var q := Vector3((p.x - center.x) / radii.x, (p.y - center.y) / radii.y, (p.z - center.z) / radii.z)
			if q.length() < worst:
				worst = q.length()
				worst_at = along
		if worst >= 1.0:
			break
		# 把竿朝「离头心更远」的方向掰一点。轴 = 竿方向 × 逃逸方向，转角按穿透深度给。
		var p := origin + dir * worst_at
		var escape := (p - center)
		escape = escape - dir * escape.dot(dir)
		if escape.length_squared() < 0.000001:
			escape = Vector3.LEFT
		var axis := dir.cross(escape.normalized())
		if axis.length_squared() < 0.000001:
			break
		var angle := minf(0.16, (1.0 - worst) * 1.4 + 0.02)
		dir = dir.rotated(axis.normalized(), angle).normalized()
	return Transform3D(_rod_basis(dir), origin)


## 把竿整体平移到两只手都够得着的位置。两只手的约束近似独立，迭代三轮足够收敛。
func _fit_reach(a, xf: Transform3D) -> Transform3D:
	var reach: float = (Dimensions.UPPER_ARM + Dimensions.LOWER_ARM) * float(a._avatar_factors.arm_length) * REACH_MARGIN
	var right_shoulder: Vector3 = a.avatar_shoulder(1)
	var left_shoulder: Vector3 = a.avatar_shoulder(-1)
	var inset: float = float(rig.PALM_INSET)
	var right_local := Vector3(0.0, inset, 0.0)
	var left_local := Vector3(0.0, 0.28 + inset, 0.0)
	for _pass in 3:
		var right_point := xf * right_local
		var left_point := xf * left_local
		var over_right := right_point.distance_to(right_shoulder) - reach
		var over_left := left_point.distance_to(left_shoulder) - reach
		if over_right <= 0.0 and over_left <= 0.0:
			break
		var shift := Vector3.ZERO
		if over_right > 0.0:
			shift += (right_shoulder - right_point).normalized() * over_right
		if over_left > 0.0:
			shift += (left_shoulder - left_point).normalized() * over_left
		xf.origin += shift
	return xf


## 落水点：角色前方 CAST_REACH、左侧 CAST_SIDE，按真实浪面取高度。
func _cast_anchor(a) -> Vector3:
	var origin: Vector3 = a.global_position
	var basis: Basis = a.global_basis
	var p := origin + basis.z * CAST_REACH + basis.x * CAST_SIDE
	return Vector3(p.x, rig.surface_height(p.x, p.z), p.z)


## 渔获轨迹：水下 → 出水 → 挂在竿梢下 → 落到身侧等左手来接。
##
## 2026-12-09 用户要求「需要有完整可见的拉钩动画」：v001 在 0.30 之前直接藏鱼，
## 0.30 那一帧鱼凭空出现在半空 —— 拉钩的中间那一程完全看不到。
## 2026-12-10 用户进一步要求「从出水开始，鱼钩上都是鱼的模型」：现在**提竿那一刻起
## 实体渔获就在钩上**（水下鱼影在提竿开始就隐藏），全程连续、没有「换模型」的一帧。
func _place_catch(a, phase: String, progress: float, _caught: String) -> void:
	if rig.catch_item() == "":
		return
	if phase == "landing":
		if progress < LANDING_EMERGE:
			# 还在水下：鱼嘴从落水点正下方一路被提到水面。
			var lift := smoothstep(0.0, LANDING_EMERGE, progress)
			var under := _anchor - Vector3.UP * EMERGE_DEPTH
			rig.place_catch(under.lerp(_anchor + Vector3.UP * 0.05, lift), HANG_BASIS)
			return
		if progress < LANDING_RISE:
			var rise := smoothstep(LANDING_EMERGE, LANDING_RISE, progress)
			rig.place_catch((_anchor + Vector3.UP * 0.05).lerp(rig.catch_position(HANG_DROP), rise), HANG_BASIS)
			return
		# 提竿到位后左手松开竿去接鱼嘴：鱼从竿梢下往身侧落，朝向同时转成「拎着」。
		var pull := smoothstep(LANDING_RISE, 1.0, progress)
		rig.place_catch(rig.catch_position(HANG_DROP).lerp(_held_hand(a), pull), HANG_BASIS.slerp(HELD_BASIS, pull))
		return
	if phase == "hold":
		rig.place_catch(_held_hand(a), HELD_BASIS)
		return
	rig.hide_catch()


## 抛竿出手：竿甩过 CAST_RELEASE 那一刻把浮漂抛出去。
func _maybe_launch(progress: float) -> void:
	if _launched or progress < CAST_RELEASE:
		return
	_launched = true
	rig.launch_bobber(rig.tip_position(), _anchor, CAST_FLIGHT)
