extends SceneTree
## visual-surface-ripple-off-video：正式家园海面关闭贴图等高线波纹网络（ripple network）后的近景→中景→远景拉远。
## 仅隔离工程、真实渲染器；连续读取绘制帧并另存 JPG，由外部编码为 MP4。
const TAG := "[surface-ripple-off-video]"
const OUTPUT := "res://outputs/surface-ripple-off-video"
const FPS := 24
var main
var camera: Camera3D
var checks := 0
var failures := 0
var frames := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		print(TAG, " FAIL ", label)
	return ok

func _isolated() -> bool:
	var project := ProjectSettings.globalize_path("res://").replace("\\", "/").trim_suffix("/")
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	return project.ends_with("/project") and user.ends_with("/visual-surface-ripple-off-video") \
		and OS.get_cmdline_user_args() == PackedStringArray(["--skip-title", "--nosave"]) \
		and DisplayServer.get_name() != "headless"

func _settings() -> Dictionary:
	# 关掉 HUD、标题、调色面板等 GUI 节点，只留场景与海面。
	return {
		"hud": main.get("hud"),
		"markers": main.get("markers"),
		"grade": main.get("grade"),
	}

func _hold(eye: Vector3, target: Vector3, frame_index: int) -> void:
	camera.global_position = eye
	camera.look_at(target, Vector3.UP)
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		_check(false, "帧读取失败 %d" % frame_index)
		return
	if image.save_jpg(OUTPUT.path_join("%05d.jpg" % frame_index), 0.95) != OK:
		_check(false, "写帧失败 %d" % frame_index)
		return
	frames += 1

func _run() -> void:
	if not _check(_isolated(), "仅隔离工程、真实渲染器"):
		_finish()
		return
	var dir_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	if not _check(dir_error == OK, "新建独立帧目录"):
		_finish()
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main.set("_autosave_on", false)
	main.world_clock.paused = true
	main.weather_service.paused = true
	main.world_clock.seconds = 9.0 * 3600.0
	main.world_clock.changed.emit(main.world_clock.query())
	main.weather_service.set_weather("clear")
	for i in 24:
		await process_frame
	if main._title_active:
		main.title_camera.finish(main.cam)
		main._resume_after_avatar_or_title()
	for i in 18:
		await process_frame
	main.set("_autosave_on", false)
	var ui := _settings()
	for key in ui:
		var node = ui[key]
		if node != null and node is CanvasLayer:
			node.hide()
		elif node != null and node is Control:
			node.hide()
	main.cam.set_process(false)
	main.cam.follow_enabled = false
	main.set_process(false)
	for node in main.get_children():
		if node is CanvasLayer:
			node.hide()
	var mat := main.water_node.current_material() as ShaderMaterial
	if not _check(mat != null and not bool(mat.get_shader_parameter("ripples_enabled")), "正式水面材质出厂关闭波纹网络（ripples_enabled=false）"):
		_finish()
		return
	_check(main.water_node.is_visible_in_tree(), "正式水面保持可见")
	camera = Camera3D.new()
	camera.name = "SurfaceRippleOffVideoCamera"
	camera.fov = 46.0
	camera.near = 0.1
	camera.far = 1200.0
	root.add_child(camera)
	camera.make_current()
	# 以家园阳光房码头外海面为观察中心，镜头从近景约 12m 平滑拉到远景约 72m，再缓慢环绕。
	var target: Vector3 = main.boat.global_position + Vector3(0.0, 0.6, 0.0)
	var index := 0
	var total := 240
	for i in total:
		var t := float(i) / float(max(total - 1, 1))
		var dist: float = lerpf(12.0, 72.0, smoothstep(0.0, 1.0, t))
		var a: float = lerpf(-0.55, 0.55, t)
		var eye: Vector3 = target + Vector3(-0.55, 0.78, 0.32).normalized().rotated(Vector3.UP, a) * dist
		await _hold(eye, target, index)
		index += 1
	_check(frames == index, "连续绘制帧 %d/%d" % [frames, index])
	_finish()

func _finish() -> void:
	print(TAG, " %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
