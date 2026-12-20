extends SceneTree
## visual-surface-fish-video：真实主水与海面观赏鱼群（海底鱼网格 + 鲜艳双色 + GPU 摆尾）。
## 仅隔离工程、真实渲染器；连续读取绘制帧并另存 JPG，由外部编码为 MP4。
const TAG := "[surface-fish-video]"
const OUTPUT := "res://outputs/surface-fish-video"
const FPS := 24
const DURATION := 8.0
var main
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
	return project.ends_with("/project") and user.ends_with("/visual-surface-fish-video") \
		and OS.get_cmdline_user_args() == PackedStringArray(["--skip-title", "--nosave"]) \
		and DisplayServer.get_name() != "headless"

func _run() -> void:
	if not _check(_isolated(), "仅隔离工程、真实渲染器"): _finish(); return
	var dir_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	if not _check(dir_error == OK, "新建独立帧目录"): _finish(); return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main.set("_autosave_on", false)
	main.world_clock.paused = true
	main.weather_service.paused = true
	main.world_clock.seconds = 9.0 * 3600.0
	main.world_clock.changed.emit(main.world_clock.query())
	main.weather_service.set_weather("clear")
	for i in 24: await process_frame
	if main._title_active:
		main.title_camera.finish(main.cam)
		main._resume_after_avatar_or_title()
	for i in 18: await process_frame
	main.set("_autosave_on", false)
	main.hud.hide()
	main.markers.hide()
	if main.has_method("_hide_ribbon") or "ribbon" in main: pass
	main.cam.set_process(false)
	main.cam.follow_enabled = false
	main.set_process(false)
	for node in main.get_children():
		if node is CanvasLayer: node.hide()
	var group: Node3D = main.get_node_or_null("World/Environment/Animals/SolarCabinFishSchools")
	if not _check(group != null, "阳光房观赏鱼群存在"): _finish(); return
	var school: Node3D = group.get_node_or_null("NearSchool")
	if not _check(school != null and school.get("_seabed") == true, "已改用海底鱼网格与鲜艳摆尾材质"): _finish(); return
	var camera := Camera3D.new()
	camera.name = "SurfaceFishVideoCamera"
	camera.fov = 46.0
	camera.near = 0.1
	camera.far = 600.0
	root.add_child(camera)
	var center: Vector3 = school.global_position + Vector3(0.0, -1.2, 0.0)
	camera.global_position = center + Vector3(-0.42, 0.78, 0.62).normalized() * 9.5
	camera.look_at(center, Vector3.UP)
	camera.make_current()
	var total := int(DURATION * FPS)
	for index in total:
		# 缓慢环绕，展示鱼群游动与颜色。
		var a := float(index) / float(total) * TAU * 0.18
		var offset := Vector3(-0.42, 0.78, 0.62).normalized().rotated(Vector3.UP, a) * 9.5
		camera.global_position = center + offset
		camera.look_at(center, Vector3.UP)
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image == null or image.is_empty():
			_check(false, "帧读取失败 %d" % index)
			break
		var path: String = OUTPUT.path_join("%05d.jpg" % index)
		if image.save_jpg(path, 0.95) != OK:
			_check(false, "写帧失败 %d" % index)
			break
		frames += 1
	_check(frames == total, "连续绘制帧 %d/%d" % [frames, total])
	_check(group.visible and school.is_visible_in_tree(), "观赏鱼群保持可见")
	_finish()

func _finish() -> void:
	print(TAG, " %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
