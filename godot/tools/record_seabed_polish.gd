extends SceneTree
## visual-seabed-polish-video：隔离实窗连续录制长海带摆动、宽叶巨藻对照、海底沙面与同层铺装。
## 只读正式场景，不写存档、不改材质参数；画面和状态来自同一绘制帧。
const TAG := "[seabed-polish-video]"
const OUTPUT := "res://outputs/seabed-polish"
const FPS := 24
var region
var camera: Camera3D
var shots: Array[Dictionary] = []
var marks := {}
var stage := "prepare"
var size := Vector2i.ZERO
var checks := 0
var failures := 0
var probe_ribbon
var probe_kelp
var probe_moss
var sand_material: ShaderMaterial

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr(TAG, " FAIL ", label)
	return ok

func _isolated() -> bool:
	var project := ProjectSettings.globalize_path("res://").replace("\\", "/").trim_suffix("/")
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	return ProjectSettings.get_setting("application/config/use_custom_user_dir", false) \
		and project.ends_with("/project") and user == "sea-verification/" + project.get_base_dir().get_file() + "/visual-seabed-polish-video" \
		and OS.get_cmdline_user_args() == PackedStringArray(["--skip-title", "--nosave"]) \
		and DisplayServer.get_name() != "headless"

func _mark(label: String) -> void:
	stage = label
	marks[label] = shots.size()
	print(TAG, " frame=", shots.size(), " ", label)

func _capture() -> void:
	if failures: return
	var image := root.get_texture().get_image()
	if shots.is_empty(): size = image.get_size()
	var index := shots.size()
	if image.get_size() != size or image.save_jpg(OUTPUT.path_join("%05d.jpg" % index), 0.97) != OK:
		_check(false, "画幅变化或写帧失败 %d" % index)
		return
	var row := {"frame": index, "drawn": Engine.get_frames_drawn(), "stage": stage}
	shots.append(row)
	if sand_material != null:
		var speed := float(probe_ribbon.get("_material").get_shader_parameter("sway_speed")) if probe_ribbon != null else 0.0
		var tint: Variant = sand_material.get_shader_parameter("tint_gain")
		if tint == null:
			tint = RenderingServer.shader_get_parameter_default(sand_material.shader.get_rid(), "tint_gain")
		row.merge({"ribbon_speed": speed, "kelp_speed": float(probe_kelp.get("_material").get_shader_parameter("sway_speed")) if probe_kelp != null else 0.0,
			"moss_speed": float(probe_moss.get("_material").get_shader_parameter("sway_speed")) if probe_moss != null else 0.0,
			"tint_gain": [float(tint[0]), float(tint[1]), float(tint[2])] if tint != null else [],
			"clock": region.get("_clock")})

func _watch(frames: int) -> void:
	for i in frames:
		if failures: return
		await process_frame

func _angle_distance(a: float, b: float) -> float:
	return absf(angle_difference(a, b))

func _look(at: Vector3, from: Vector3, fov: float) -> void:
	camera.global_position = from
	camera.look_at(at, Vector3.UP)
	camera.fov = fov

func _run() -> void:
	if not _check(_isolated(), "仅限隔离工程与真实渲染器") or not _check(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(OUTPUT)) == OK, "新建独立帧目录"):
		quit(1)
		return
	region = (load("res://scenes/underwater/sunroom_region.tscn") as PackedScene).instantiate()
	root.add_child(region)
	camera = region.get_node("Camera")
	camera.make_current()
	region.get_node("RegionHUD").hide()
	region._diving = true
	region.air.lamp = true
	for i in 20:
		await process_frame
		await physics_frame
	var sand: Node = region.get_node_or_null("SeabedSand")
	if not _check(sand != null, "正式沙层存在"): return
	for child in sand.get_children():
		var mi := child as MeshInstance3D
		if mi != null and mi.material_override is ShaderMaterial:
			sand_material = mi.material_override
			break
	if not _check(sand_material != null, "找到沙层材质"): return
	var layout: Node = region.get_node_or_null("SeaweedLayout")
	if not _check(layout != null and layout.get_child_count() == 41, "正式海草布局存在"): return
	# 取正式长海带、巨藻、苔藓各一丛做同帧读数；不增删物种或修改参数。
	for patch: Node3D in layout.get_children():
		match int(patch.get("kind")):
			0:
				if probe_ribbon == null and bool(patch.get("sand_only")): probe_ribbon = patch
			1:
				if probe_kelp == null: probe_kelp = patch
			2:
				if probe_moss == null and bool(patch.get("sand_only")): probe_moss = patch
	if not _check(probe_ribbon != null and probe_kelp != null and probe_moss != null, "找到长海带 / 巨藻 / 苔藓样本"):
		return
	_check(absf(float(probe_ribbon.get("_material").get_shader_parameter("sway_speed")) - 0.2666) < 0.001,
		"长海带速度 0.2666")
	_check(absf(float(probe_kelp.get("_material").get_shader_parameter("sway_speed")) - 0.62) < 0.001,
		"巨藻速度保持 0.62")
	_check(absf(float(probe_moss.get("_material").get_shader_parameter("sway_speed")) - 0.62) < 0.001,
		"苔藓材质速度参数保持 0.62")
	# 采用站内实拍校验过、无遮挡的街道和海床机位：长海带在沙地上方，巨藻完整入镜，沙面与铺装同框。
	var ribbon_target := Vector3(-8.0, -21.2, -64.0)
	var kelp_center: Vector3 = probe_kelp.global_transform * probe_kelp.center
	# 记录真实光源、完整场景（不做环境冻结）。关闭自动上浮/移动，只固定机位观察。
	region.dive_controller.set_process(false)
	region.dive_controller.set_physics_process(false)
	region.dive_controller.character.hide()
	RenderingServer.frame_post_draw.connect(_capture)
	_mark("ribbon")
	_look(ribbon_target, Vector3(-5.764244, -21.21342, -47.66272), 60.0)
	await _watch(8 * FPS)
	_mark("kelp")
	_look(kelp_center + Vector3(0.0, 13.0, 0.0), Vector3(-7.980503, -21.02, -65.71638), 60.0)
	await _watch(4 * FPS)
	_mark("sand")
	# 用沙层密集点上方、邻近铺装同框的玩家俯视机位。
	var sand_target := Vector3(-105.3, -17.5, 45.3)
	_look(sand_target, sand_target + Vector3(0.0, 8.4, -3.3), 65.0)
	await _watch(4 * FPS)
	RenderingServer.frame_post_draw.disconnect(_capture)
	_review()
	var report := FileAccess.open(OUTPUT.path_join("capture.json"), FileAccess.WRITE)
	if _check(report != null, "保存同步帧记录"):
		report.store_string(JSON.stringify({"fps": FPS, "width": size.x, "height": size.y, "marks": marks,
			"checks": checks, "failures": failures, "frames": shots}, "\t"))
		report.close()
	region.queue_free()
	await process_frame
	print(TAG, " %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _review() -> void:
	_check(marks.has_all(["ribbon", "kelp", "sand"]), "完整三机位")
	if shots.size() < (8 + 4 + 4) * FPS:
		return
	_check(shots.back().drawn - shots.front().drawn == shots.size() - 1, "无跳绘制帧")
	var ribbon := shots.filter(func(r): return r.stage == "ribbon")
	var kelp := shots.filter(func(r): return r.stage == "kelp")
	_check(ribbon.size() >= 8 * FPS and kelp.size() >= 4 * FPS, "连续拍摄时长")
	_check(ribbon.any(func(r): return float(r.clock) > float(ribbon.front().clock) + 4.0), "水下时钟真实推进")
	_check(ribbon.all(func(r): return absf(float(r.ribbon_speed) - 0.2666) < 0.001 and absf(float(r.kelp_speed) - 0.62) < 0.001), "长海带减速而巨藻不减速")
	_check(ribbon.all(func(r): return r.has("tint_gain") and Vector3(r.tint_gain).distance_to(Vector3(0.60, 0.72, 0.82)) < 0.001), "沙面使用校准后的反照率")
