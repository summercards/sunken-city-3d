extends SceneTree
## sea 实机巡游 2 分钟（120.0 s / 3600 帧 @30fps）
##
##   godot --path <project> --resolution 1920x1080 --fixed-fps 30 \
##         --write-movie <abs>/frame.png --script res://tools/record_world_2min.gd
##
## 时间轴（秒）
##    0– 6  家园高空，慢推
##    6–18  下到船上，划出去（尾迹）
##   18–33  回到甲板：播种 → 浇水 → 生长延时 → 收成
##   33–46  小镇甲板，两棵香樟
##   46–62  005 水岸楼（新外棱）
##   62–78  两栋花屋，贴水面推进
##   78–92  家园海底：楼顶、下潜、抬头看天光
##   92–96  过渡到夜
##   96–114 夜里亮灯的家
##  114–120 拉远收尾
##
## 相机意图每帧重申，任何跟随逻辑/面板 tween 都抢不走镜头。

const TOTAL := 3600
const FPS := 30
const DAY_HOUR := 9.5
const NIGHT_HOUR := 20.8
const HOME_BERTH := Vector3(3.066625, 1.12, 20.53675)

var main: Node
var cam: Camera3D
var fade: ColorRect
var fade_layer: CanvasLayer
var f := 0
var marks: Array = []

var want_lock := false
var want_target := Vector3.ZERO
var want_dist := 0.0
var want_dir := Vector3.FORWARD

# 追随船的动态机位
var chase_on := false
var chase_back := 13.0
var chase_up := 4.4
var chase_side := 0.0

# 海底：直接控 region 相机
var uw_hold := false
var uw_eye := Vector3.ZERO
var uw_yaw := 0.0
var uw_pitch := 0.0
var uw_fov := 72.0
var uw_cam: Camera3D
var dive_runtime: Node


func _init() -> void:
	call_deferred("run")


func sec(s: float) -> int:
	return int(round(s * FPS))


func smooth(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


func _all(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_all(c))
	return out


func _hide_ui() -> void:
	for n in _all(root):
		if n is CanvasLayer and n != fade_layer:
			n.visible = false


## 每帧压 UI：陆地标记、HUD、海底 HUD 都会被玩法逻辑重新点亮。
func _quiet_ui() -> void:
	var markers = main.get("markers")
	if markers is CanvasLayer and markers.visible:
		markers.visible = false
	if main.hud != null and main.hud.visible:
		main.hud.visible = false
	if dive_runtime != null and is_instance_valid(dive_runtime):
		for c in dive_runtime.get_children():
			if c is CanvasLayer and c.visible:
				c.visible = false


func _quiet() -> void:
	if main == null or not is_instance_valid(main):
		return
	if main.hud != null:
		main.hud._zoom_left = 0.0
		if main.hud._zoom != null:
			main.hud._zoom.visible = false
		main._zoom_seen = main.cam.distance
	if main.prompt != null and main.prompt._panel != null:
		main.prompt._panel.visible = false
	_quiet_ui()
	if uw_hold and is_instance_valid(uw_cam):
		uw_cam.global_position = uw_eye
		uw_cam.rotation = Vector3(uw_pitch, uw_yaw, 0.0)
		uw_cam.fov = uw_fov
		return
	if chase_on and is_instance_valid(main.boat):
		var yaw: float = main.boat.rotation.y
		var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var right := Vector3(-fwd.z, 0.0, fwd.x)
		var off: Vector3 = -fwd * chase_back + right * chase_side + Vector3.UP * chase_up
		pose_force(main.boat.global_position + Vector3.UP * 0.95, off.length(), off)
		return
	if want_lock and is_instance_valid(cam):
		if cam.target.distance_to(want_target) > 0.01 \
				or absf(cam.distance - want_dist) > 0.01 \
				or cam.dir.distance_to(want_dir) > 0.002:
			_apply_pose()


func _apply_pose() -> void:
	cam.follow_enabled = false
	cam.pose_lock = true
	cam.orbit_only = false
	cam.target = want_target
	cam.distance = want_dist
	cam.orbit_dir = want_dir
	cam.dir = want_dir
	cam._cur_target = want_target
	cam._cur_distance = want_dist
	cam._update_pose()


func pose_force(t: Vector3, d: float, dir: Vector3) -> void:
	want_lock = true
	want_target = t
	want_dist = maxf(0.2, d)
	want_dir = dir.normalized()
	_apply_pose()


func pose(t: Vector3, d: float, dir: Vector3) -> void:
	chase_on = false
	pose_force(t, d, dir)


func w(n := 1) -> void:
	for i in n:
		await RenderingServer.frame_pre_draw
		_quiet()
		f += 1


func till(t: int) -> void:
	while f < t:
		await w(1)


func glide(t0: Vector3, t1: Vector3, d0: float, d1: float,
		dir0: Vector3, dir1: Vector3, n: int) -> void:
	for i in n:
		var k := smooth(float(i + 1) / float(n))
		pose(t0.lerp(t1, k), lerpf(d0, d1, k), dir0.lerp(dir1, k))
		await w(1)


func fade_to(a: float, n: int) -> void:
	var a0: float = fade.color.a
	for i in n:
		fade.color.a = lerpf(a0, a, float(i + 1) / float(n))
		await w(1)


func mark(tag: String) -> void:
	marks.append({"tag": tag, "frame": f, "t": float(f) / FPS})
	print("[mark] %s f=%d t=%.2f" % [tag, f, float(f) / FPS])


func uw_look(eye: Vector3, yaw: float, pitch: float, fov := 72.0) -> void:
	uw_eye = eye
	uw_yaw = yaw
	uw_pitch = pitch
	uw_fov = fov
	uw_hold = true
	_quiet()


func uw_glide(from: Vector3, to: Vector3, yaw: float, pitch: float, n: int) -> void:
	for i in n:
		var k := smooth(float(i + 1) / float(n))
		uw_look(from.lerp(to, k), yaw, pitch)
		await w(1)


func run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main._autosave_on = false
	cam = main.cam
	fade = ColorRect.new()
	fade.color = Color(0.012, 0.045, 0.065, 1.0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer = CanvasLayer.new()
	fade_layer.layer = 200
	main.add_child(fade_layer)
	fade_layer.add_child(fade)

	await w(6)
	main._resume_after_avatar_or_title()
	await w(6)
	_hide_ui()
	if main.get("world_clock") != null:
		main.world_clock.paused = true
	main._debug_set_clock(1, DAY_HOUR * 3600.0)
	var eco := root.get_node("Economy")
	eco.give({"wood": 60, "soil": 20, "glass": 8, "parts": 12, "coins": 900, "fish": 12})
	main.boat.speed_multiplier = func() -> float: return 3.0
	var plot: Node3D = main.farm_field.find("home_plot")
	print("[rec] plot=", plot.global_position if plot != null else "null")
	await w(8)

	# ── A 家园高空 ────────────────────────────────────────────────
	mark("A")
	pose(Vector3(0.0, 3.4, 5.0), 96.0, Vector3(-0.50, 0.34, 0.80))
	await fade_to(0.0, 34)
	await glide(Vector3(0.0, 3.4, 5.0), Vector3(0.4, 3.0, 5.6), 96.0, 80.0,
		Vector3(-0.50, 0.34, 0.80), Vector3(-0.46, 0.31, 0.83), 140)
	await till(sec(6.0))

	# ── B 下到船上，划出去 ───────────────────────────────────────
	mark("B")
	await glide(Vector3(0.4, 3.0, 5.6), Vector3(0.6, 2.4, 6.6), 80.0, 34.0,
		Vector3(-0.46, 0.31, 0.83), Vector3(-0.30, 0.24, 0.92), 140)
	await glide(Vector3(0.6, 2.4, 6.6), Vector3(0.8, 2.2, 7.2), 34.0, 23.0,
		Vector3(-0.30, 0.24, 0.92), Vector3(-0.22, 0.20, 0.95), 50)
	# 切到船的追尾机位，按住 W 让船自己划出去。
	chase_on = true
	chase_back = 12.5
	chase_up = 4.2
	Input.action_press("move_forward")
	await w(18)
	await w(120)
	Input.action_release("move_forward")
	chase_on = false
	await w(16)
	print("[rec] boat=", main.boat.global_position, " mode=", main.actor_controller.mode())
	await till(sec(18.0))

	# ── C 种植闭环 ────────────────────────────────────────────────
	mark("C")
	await fade_to(1.0, 12)
	main.boat.stop_drive()
	main.actor_controller.restore_pose({"mode": 0,
		"player": [1.35, 1.38, 9.70]})
	var box: Vector3 = plot.global_position + Vector3(0, 0.46, 0)
	pose(Vector3(0.05, 1.72, 8.35), 5.4, Vector3(-0.35, 0.78, 0.55))
	await w(8)
	await fade_to(0.0, 12)
	await w(10)
	print("[rec] plant=", plot.perform("plant", "lettuce"))
	await w(40)
	print("[rec] water=", plot.perform("water", ""))
	await w(30)
	for step in 10:
		eco.farm.debug_set_growth("home_plot", 0.9 - 0.9 * float(step) / 9.0, true)
		if step % 3 == 0:
			pose(Vector3(0.05, 1.72, 8.35), maxf(4.4, want_dist - 0.14), want_dir)
		await w(9)
	eco.farm.debug_set_growth("home_plot", 0.0, true)
	print("[rec] phase=", eco.farm.phase("home_plot"))
	await w(8)
	pose(Vector3(0.02, 1.60, 8.35), 4.4, Vector3(-0.32, 0.70, 0.64))
	await w(12)
	print("[rec] harvest=", plot.perform("harvest", ""))
	await w(30)
	# 收完不要停在空箱上：缓慢退回甲板，把家重新带进画面。
	await glide(Vector3(0.02, 1.60, 8.35), Vector3(0.35, 1.85, 8.55), 4.4, 12.5,
		Vector3(-0.32, 0.70, 0.64), Vector3(-0.30, 0.55, 0.78), 110)
	await till(sec(30.0))

	# ── D 小镇甲板与香樟 ─────────────────────────────────────────
	mark("D")
	await fade_to(1.0, 12)
	pose(Vector3(101.0, 4.5, 117.0), 46.0, Vector3(-0.365, 0.487, 0.804))
	await fade_to(0.0, 12)
	await glide(Vector3(101.0, 4.5, 117.0), Vector3(101.0, 4.2, 116.5), 46.0, 42.0,
		Vector3(-0.365, 0.487, 0.804), Vector3(-0.28, 0.44, 0.85), 190)
	await glide(Vector3(101.0, 4.2, 116.5), Vector3(100.0, 4.0, 115.0), 42.0, 40.0,
		Vector3(-0.28, 0.44, 0.85), Vector3(-0.10, 0.38, 0.92), 140)
	await till(sec(46.0))

	# ── E 005 水岸楼 ─────────────────────────────────────────────
	mark("E")
	# 海底地图几百兆，等到下潜那一刻才加载会让画面黑掉三四秒。
	ResourceLoader.load_threaded_request("res://scenes/underwater/sunroom_region.tscn", "PackedScene")
	await fade_to(1.0, 12)
	pose(Vector3(147.1, 11.0, 111.4), 52.0, Vector3(-0.686, 0.332, -0.65))
	await fade_to(0.0, 12)
	await glide(Vector3(147.1, 11.0, 111.4), Vector3(147.1, 10.4, 111.4), 52.0, 48.0,
		Vector3(-0.686, 0.332, -0.65), Vector3(-0.45, 0.24, -0.86), 240)
	await glide(Vector3(147.1, 10.4, 111.4), Vector3(147.1, 9.6, 111.4), 48.0, 44.0,
		Vector3(-0.45, 0.24, -0.86), Vector3(-0.10, 0.18, -0.98), 170)
	await w(30)
	await till(sec(64.0))

	# ── F 花屋 ───────────────────────────────────────────────────
	mark("F")
	await fade_to(1.0, 12)
	pose(Vector3(220.0, 6.0, 144.0), 78.0, Vector3(-0.69, 0.27, -0.67))
	await fade_to(0.0, 14)
	await glide(Vector3(220.0, 6.0, 144.0), Vector3(220.5, 5.4, 143.5), 78.0, 70.0,
		Vector3(-0.69, 0.27, -0.67), Vector3(-0.48, 0.22, -0.85), 210)
	await glide(Vector3(220.5, 5.4, 143.5), Vector3(221.0, 4.6, 143.0), 70.0, 64.0,
		Vector3(-0.48, 0.22, -0.85), Vector3(-0.18, 0.16, -0.97), 140)
	await w(26)
	await till(sec(78.0))

	# ── G 海底 ───────────────────────────────────────────────────
	mark("G")
	await fade_to(1.0, 14)
	main._debug_teleport("zone1")
	await w(8)
	main._on_dive()
	var s0 := f
	while not (main.dive.active and not main.dive.switching) and f - s0 < 900:
		await w(1)
	dive_runtime = main.dive.runtime
	uw_cam = dive_runtime.get_node("Camera") as Camera3D
	dive_runtime.toggle_lamp()
	dive_runtime.debug_teleport(Vector3(36.0, 74.0, -44.0))
	await w(24)
	_hide_ui()
	_quiet_ui()
	uw_look(Vector3(40.0, 74.0, -40.0), 0.60, 0.10)
	await fade_to(0.0, 16)
	print("[rec] dive f=", f, " pos=", dive_runtime.diver_pos)
	await uw_glide(Vector3(40.0, 74.0, -40.0), Vector3(27.0, 69.0, -59.0),
		0.60, 0.06, 190)
	await w(30)
	uw_look(Vector3(27.0, 69.0, -59.0), 0.60, 0.46)
	await w(50)
	uw_look(Vector3(27.0, 69.0, -59.0), 0.60, 0.62)
	await w(34)
	await till(sec(95.0))

	# ── H 过渡到夜 ───────────────────────────────────────────────
	mark("H")
	uw_hold = false
	await fade_to(1.0, 12)
	main.dive.debug_surface()
	var s1 := f
	while main.dive.active and f - s1 < 600:
		await w(1)
	main._debug_set_clock(1, NIGHT_HOUR * 3600.0)
	main.boat.place_at(HOME_BERTH, 0.0)
	await w(20)
	_hide_ui()
	pose(Vector3(0.0, 3.4, 5.0), 66.0, Vector3(-0.52, 0.40, 0.75))
	await w(12)
	await fade_to(0.0, 20)
	await till(sec(99.0))

	# ── I 夜色里的家 ─────────────────────────────────────────────
	mark("I")
	await glide(Vector3(0.0, 3.4, 5.0), Vector3(0.5, 2.8, 6.0), 66.0, 34.0,
		Vector3(-0.52, 0.40, 0.75), Vector3(-0.34, 0.28, 0.90), 200)
	await glide(Vector3(0.5, 2.8, 6.0), Vector3(0.8, 2.6, 6.6), 34.0, 26.0,
		Vector3(-0.34, 0.28, 0.90), Vector3(-0.24, 0.22, 0.94), 110)
	await glide(Vector3(0.8, 2.6, 6.6), Vector3(1.8, 3.2, 5.4), 26.0, 33.0,
		Vector3(-0.24, 0.22, 0.94), Vector3(-0.36, 0.30, 0.88), 110)
	await till(sec(114.0))

	# ── J 收尾 ───────────────────────────────────────────────────
	mark("J")
	await glide(Vector3(1.8, 3.2, 5.4), Vector3(0.2, 3.8, 3.6), 33.0, 96.0,
		Vector3(-0.36, 0.30, 0.88), Vector3(-0.62, 0.44, 0.65), 130)
	await w(10)
	await fade_to(1.0, 36)
	await till(TOTAL)
	mark("END")
	print("[rec] marks=", marks)
	quit(0)
