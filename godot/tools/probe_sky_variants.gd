extends SceneTree
## 天空多变体探针：一次启动内对比若干组天空参数，避免每改一个数就重跑引擎。
##
## 用法（必须带渲染上下文）：
##   Godot --path godot --resolution 1600x900 --script res://tools/probe_sky_variants.gd
##
## 每个变体写一张「抬头看天」和一张「平视海平线」，并打印天顶/地平线取样，
## 便于横向比较哪一组更接近参考图。参数写在 VARIANTS 里，是**临时试验值**，
## 定稿后要抄回 ocean_sky.tres 与着色器默认值。

var main: Node
var out_dir := ""


func _init() -> void:
	out_dir = OS.get_environment("SEA_SHOT_DIR")
	if out_dir == "":
		out_dir = "user://"
	call_deferred("run")


## 每组：名字 + 天空材质要覆盖的参数。
var VARIANTS := [
	{
		"tag": "v0_bare",
		"params": {"clouds_enabled": false, "haze_strength": 0.0},
	},
	{
		"tag": "v1_haze_only",
		"params": {"clouds_enabled": false, "haze_strength": 0.55, "haze_height": 0.10},
	},
	{
		"tag": "v2_full",
		"params": {"clouds_enabled": true, "haze_strength": 0.55, "haze_height": 0.10,
			"cloud_coverage": 0.34},
	},
	{
		"tag": "v3_full_rich",
		"params": {"clouds_enabled": true, "haze_strength": 0.50, "haze_height": 0.08,
			"cloud_coverage": 0.30, "sky_top_color": Color(0.03, 0.30, 0.70),
			"sky_horizon_color": Color(0.62, 0.80, 0.88)},
	},
]


func _hide_ui() -> void:
	for layer in root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	if main.get("start_screen") != null:
		main.start_screen.visible = false
		main.start_screen.process_mode = Node.PROCESS_MODE_DISABLED
	main._title_active = false
	if main.get("hud") != null:
		main.hud.visible = false


func _sample(img: Image, tag: String) -> void:
	var rows := {
		"sky_top": Vector2(0.5, 0.03),
		"sky_upper": Vector2(0.5, 0.15),
		"sky_mid": Vector2(0.5, 0.30),
		"sky_low": Vector2(0.5, 0.42),
		"sky_horizon": Vector2(0.5, 0.485),
		"sea_far": Vector2(0.5, 0.53),
	}
	for key in rows:
		var p: Vector2 = rows[key]
		var x := clampi(int(p.x * img.get_width()), 0, img.get_width() - 1)
		var y := clampi(int(p.y * img.get_height()), 0, img.get_height() - 1)
		var c := img.get_pixel(x, y)
		print("  [%s] %-12s #%s" % [tag, key, c.to_html(false)])


func _shot(tag: String, eye: Vector3, target: Vector3, fov: float) -> void:
	var cam := main.cam as Camera3D
	cam.fov = fov
	cam.global_position = eye
	cam.look_at(target, Vector3.UP)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(tag + ".png"))
	_sample(img, tag)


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
	if main.get("world_clock") != null:
		main.world_clock.seconds = 10.0 * 3600.0
		if main.get("daylight_rig") != null:
			main.daylight_rig.set_preview(10.0)
	for i in 12:
		await process_frame
	_hide_ui()

	var env: Environment = main.world_env.environment
	var mat := env.sky.sky_material as ShaderMaterial
	if mat == null:
		print("[variants] FAIL 环境挂的不是 ShaderMaterial")
		quit(1)
		return
	# 昼夜装置每帧会重写天空色；先暂停它，试验参数才不会被时变覆盖。
	var rig = main.get("daylight_rig")
	if rig != null:
		rig.suspend()

	var saved := {}
	for key in ["clouds_enabled", "haze_strength", "haze_height", "cloud_coverage",
			"sky_top_color", "sky_horizon_color"]:
		saved[key] = mat.get_shader_parameter(key)

	for v in VARIANTS:
		# 先恢复默认，再叠这一组的覆盖项。
		for key in saved:
			if saved[key] != null:
				mat.set_shader_parameter(key, saved[key])
		var params: Dictionary = v.params
		for key in params:
			mat.set_shader_parameter(String(key), params[key])
		for i in 6:
			await process_frame
		var tag := String(v.tag)
		await _shot(tag + "_up", Vector3(-40, 9, 40), Vector3(-200, 60, -120), 55.0)
		await _shot(tag + "_level", Vector3(-40, 9, 40), Vector3(-240, 9, -160), 31.0)
		print("[variants] ", tag, " done")

	if rig != null:
		rig.resume()
	main.queue_free()
	await process_frame
	quit()
