extends SceneTree
## 海平线 / 天空 / 远海雾探针：一次抓多个机位，量化天空与海天交界。
##
## 用法（必须带渲染上下文，不能 --headless）：
##   Godot --path godot --resolution 1600x900 --script res://tools/probe_horizon.gd
##
## 输出到 SEA_SHOT_DIR（默认 user://）。同时打印关键像素取样，供调参前后对照。

var main: Node
var out_dir := ""


func _init() -> void:
	out_dir = OS.get_environment("SEA_SHOT_DIR")
	if out_dir == "":
		out_dir = "user://"
	call_deferred("run")


func _arg(name: String, fallback: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="):
			return arg.substr(name.length() + 3)
	return fallback


func _hide_ui() -> void:
	for layer in root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	if main.get("start_screen") != null:
		main.start_screen.visible = false
		main.start_screen.process_mode = Node.PROCESS_MODE_DISABLED
	main._title_active = false
	if main.get("hud") != null:
		main.hud.visible = false


func _sample(img: Image, label: String, points: Dictionary) -> void:
	for key in points:
		var p: Vector2 = points[key]
		var x := clampi(int(p.x * img.get_width()), 0, img.get_width() - 1)
		var y := clampi(int(p.y * img.get_height()), 0, img.get_height() - 1)
		var c := img.get_pixel(x, y)
		print("  [%s] %-14s (%4d,%4d) rgb=%3d/%3d/%3d  #%s" % [
			label, key, x, y, int(round(c.r * 255)), int(round(c.g * 255)),
			int(round(c.b * 255)), c.to_html(false)])


func _shot(tag: String, eye: Vector3, target: Vector3, fov: float) -> void:
	var cam := main.cam as Camera3D
	cam.fov = fov
	cam.global_position = eye
	cam.look_at(target, Vector3.UP)
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var path := out_dir.path_join(tag + ".png")
	img.save_png(path)
	print("[probe] %s %dx%d" % [path, img.get_width(), img.get_height()])
	# 天空自上而下、海天交界上下两侧各取一列。
	_sample(img, tag, {
		"sky_top": Vector2(0.5, 0.03),
		"sky_upper": Vector2(0.5, 0.15),
		"sky_mid": Vector2(0.5, 0.28),
		"sky_low": Vector2(0.5, 0.40),
		"sky_horizon": Vector2(0.5, 0.47),
		"sea_far": Vector2(0.5, 0.53),
		"sea_mid": Vector2(0.5, 0.70),
		"sea_near": Vector2(0.5, 0.95),
		"left_horizon": Vector2(0.08, 0.49),
		"right_horizon": Vector2(0.92, 0.49),
	})


func run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main._autosave_on = false
	main.set_process(false)
	main.set_physics_process(false)
	main.cam.set_process(false)
	main.cam.suspend_follow()
	if main.get("world_clock") != null:
		main.world_clock.paused = true
	_hide_ui()
	for i in 40:
		await process_frame
	var hour := float(_arg("hour", "10"))
	if main.get("world_clock") != null:
		main.world_clock.seconds = hour * 3600.0
		if main.get("daylight_rig") != null:
			main.daylight_rig.set_preview(hour)
	for i in 12:
		await process_frame
	_hide_ui()

	# 1) 用户实机同款 22° 俯角（fov 46°，天空占顶部 ~15%，看抬头是否过曝与远海云墙）
	#    相机在太阳房西南方向往东北看，正对家园与远处游船和开阔远海。
	var home_target := Vector3(0.45, 1.75, -0.65)
	if main.get("cam") != null:
		home_target = main.cam._cur_target
	var pitch_rad := deg_to_rad(22.0)
	var yaw_rad := deg_to_rad(-135.0)
	var game_eye := home_target + Vector3(
		sin(yaw_rad) * cos(pitch_rad), sin(pitch_rad), cos(yaw_rad) * cos(pitch_rad)
	) * 29.0
	await _shot("game_play_22deg", game_eye, home_target, 46.0)
	# 2) 平视海平线：眼高 9m，朝开阔海面，海平线落在画面正中。
	await _shot("horizon_level", Vector3(-40, 9, 40), Vector3(-240, 9, -160), 38.0)
	# 3) 略俯视：海平线抬到画面上三分之一，看远海雾带与厚积云墙的宽度。
	await _shot("horizon_down", Vector3(-40, 14, 40), Vector3(-240, 2, -160), 38.0)
	# 4) 抬头看天：厚积云塔到天顶的过渡。
	await _shot("sky_up", Vector3(-40, 9, 40), Vector3(-200, 60, -120), 55.0)
	# 5) 远海半径 200m 渐变验收：从家园中心外侧 160m 处望向 200m–600m 外海深蓝与海平线。
	await _shot("outer_sea_200m", Vector3(-110, 26, -110), Vector3(-360, 0, -360), 46.0)
	# 6) 高空俯瞰 200m 半径内外色变：中心近海青绿 vs 200m 外深蓝大海。
	await _shot("outer_sea_aerial", Vector3(-60, 140, 60), Vector3(-240, 0, -240), 50.0)
	main.queue_free()
	await process_frame
	quit()
