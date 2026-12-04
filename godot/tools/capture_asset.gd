extends SceneTree
## 定点抓图（隐藏全部 UI CanvasLayer），用于资产接入验收。
##   --script res://tools/capture_asset.gd -- --eye=x,y,z --target=x,y,z --name=shot --fov=50 --hour=12

var main: Node


func _init() -> void:
	call_deferred("run")


func parse_vec(text: String, fallback: Vector3) -> Vector3:
	if text == "":
		return fallback
	var parts := text.split(",")
	if parts.size() != 3:
		return fallback
	return Vector3(float(parts[0]), float(parts[1]), float(parts[2]))


func hide_ui() -> void:
	# 标题屏、HUD、交互提示都是 CanvasLayer；整层关掉，只留 3D。
	for node in main.get_children():
		if node is CanvasLayer:
			node.visible = false
			node.process_mode = Node.PROCESS_MODE_DISABLED
	if main.get("hud") != null:
		main.hud.visible = false
	if main.get("start_screen") != null:
		main.start_screen.visible = false


func run() -> void:
	var eye := Vector3(0, 20, 30)
	var target := Vector3.ZERO
	var name := "asset"
	var fov := 50.0
	var hour := 12.0
	var hide: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--eye="):
			eye = parse_vec(arg.substr(6), eye)
		elif arg.begins_with("--target="):
			target = parse_vec(arg.substr(9), target)
		elif arg.begins_with("--name="):
			name = arg.substr(7)
		elif arg.begins_with("--fov="):
			fov = float(arg.substr(6))
		elif arg.begins_with("--hour="):
			hour = float(arg.substr(7))
		elif arg.begins_with("--hide="):
			hide = arg.substr(7).split(",", false)
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	if main.get("_autosave_on") != null:
		main._autosave_on = false
	main.set_process(false)
	main.set_physics_process(false)
	var cam := main.get("cam") as Camera3D
	cam.set_process(false)
	if cam.has_method("suspend_follow"):
		cam.suspend_follow()
	if main.get("world_clock") != null:
		main.world_clock.paused = true
	for i in 30:
		await process_frame
	if main.get("world_clock") != null:
		main.world_clock.seconds = hour * 3600.0
		if main.get("daylight_rig") != null:
			main.daylight_rig.set_preview(hour)
	for key in hide:
		var node := main.get_node_or_null(key)
		if node is Node3D:
			(node as Node3D).visible = false
	hide_ui()
	for i in 10:
		await process_frame
	cam.fov = fov
	cam.global_position = eye
	cam.look_at(target, Vector3.UP)
	for i in 12:
		await process_frame
	hide_ui()
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var path := "res://outputs/%s.png" % name
	img.save_png(path)
	print("[shot] ", path, " ", img.get_width(), "x", img.get_height())
	quit(0)
