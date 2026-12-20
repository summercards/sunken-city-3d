extends SceneTree
## visual-gull-flocks-video：真实主场景海鸥群——隧道房上空大鸥群、单只掠过、远海三方位鸥群。
## 仅隔离工程、真实渲染器；连续读取绘制帧并另存 JPG，由外部编码为 MP4。
const TAG := "[gull-video]"
const OUTPUT := "res://outputs/gull-flocks-video"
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
	return project.ends_with("/project") and user.ends_with("/visual-gull-flocks-video") \
		and OS.get_cmdline_user_args() == PackedStringArray(["--skip-title", "--nosave"]) \
		and DisplayServer.get_name() != "headless"

func _hold(camera_pos: Vector3, target: Vector3, frame_index: int) -> void:
	camera.global_position = camera_pos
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
	main.hud.hide()
	main.markers.hide()
	main.cam.set_process(false)
	main.cam.follow_enabled = false
	main.set_process(false)
	for node in main.get_children():
		if node is CanvasLayer:
			node.hide()

	var tunnel_gulls: Node3D = main.get_node_or_null("World/SeaStructures/tunnel_floor_01/TunnelRoofGulls")
	var horizon: Node3D = main.get_node_or_null("World/Environment/Animals/SeaHorizonGulls")
	var passing: Node3D = main.get_node_or_null("World/Environment/Animals/PassingGull")
	if not _check(tunnel_gulls != null and horizon != null and passing != null, "三套新鸥群已挂入正式主场景"):
		_finish()
		return
	_check(tunnel_gulls.get_child_count() >= 12, "隧道房上空大鸥群有足够个体")
	_check(horizon.get_child_count() == 3, "远海三方位三组鸥群")
	var passer: Node3D = passing.get_child(0)
	passer.set_process(false)

	camera = Camera3D.new()
	camera.name = "GullVideoCamera"
	camera.fov = 46.0
	camera.near = 0.1
	camera.far = 1200.0
	root.add_child(camera)
	camera.make_current()

	var index := 0
	# 1) 隧道房上空大范围鸥群（96 帧 = 4 秒，缓慢环绕）
	var tunnel_center := Vector3(tunnel_gulls.global_position.x, float(tunnel_gulls.altitude) + 2.5, tunnel_gulls.global_position.z)
	var tunnel_dir := Vector3(-0.55, 0.42, 0.72).normalized()
	for i in 96:
		var a := float(i) / 96.0 * 0.35
		var eye := tunnel_center + tunnel_dir.rotated(Vector3.UP, a) * 64.0
		await _hold(eye, tunnel_center, index)
		index += 1

	# 2) 单只海鸥从上空飞过（72 帧 = 3 秒，沿其真实航线采样）
	var t_start := float(passing.path_delay) + 1.0
	for i in 72:
		var t := t_start + float(i) / float(FPS)
		passer.sample(t)
		var bird_pos: Vector3 = passer.global_position
		var eye := bird_pos + Vector3(0.28, 0.22, 0.93).normalized() * 14.0
		await _hold(eye, bird_pos, index)
		index += 1

	# 3) 远海三个方位各一组（各 40 帧，共 120 帧 = 5 秒）
	for child in horizon.get_children():
		var center := Vector3(child.global_position.x, float(child.altitude) + 3.0, child.global_position.z)
		var eye := center + Vector3(0.42, 0.24, 0.86).normalized() * 62.0
		for i in 40:
			var drift := Vector3(0.0, 0.0, float(i) / 40.0 * 8.0)
			await _hold(eye + drift, center, index)
			index += 1

	_check(frames == index, "连续绘制帧 %d/%d" % [frames, index])
	_check(main.water_node.is_visible_in_tree(), "正式水面保持可见")
	_check(tunnel_gulls.is_visible_in_tree() and horizon.is_visible_in_tree(), "鸥群白天保持可见")
	_finish()

func _finish() -> void:
	print(TAG, " %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
