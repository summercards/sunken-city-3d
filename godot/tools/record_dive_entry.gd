extends SceneTree
## visual-dive-entry-video：菜单、鼠标、游泳和 G 键。只录制连续视口帧与状态，另行编码。
const TAG := "[dive-entry-video]"
const OUTPUT := "res://outputs/dive-entry"
const FPS := 24
var main
var session
var checks := 0
var failures := 0
var shots: Array[Dictionary] = []
var marks := {}
var stage := "berth"
var size := Vector2i.ZERO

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
	return ProjectSettings.get_setting("application/config/use_custom_user_dir", false) \
		and project.ends_with("/project") and user == "sea-verification/" + project.get_base_dir().get_file() + "/visual-dive-entry-video" \
		and OS.get_cmdline_user_args() == PackedStringArray(["--skip-title", "--nosave"]) \
		and DisplayServer.get_name() != "headless"

func _mark(label: String) -> void:
	stage = label
	marks[label] = shots.size()
	print(TAG, " frame=", shots.size(), " ", label)

# 只在绘制完成后读画面和同帧状态；换场、输入和退出都留在 process_frame。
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
	var region = session.runtime
	if not is_instance_valid(region) or not region.is_inside_tree() or not region.dive_entry_ready(): return
	var controller = region.dive_controller
	var state: Dictionary = controller.snapshot()
	var pos: Vector3 = region.dive_position()
	var camera: Camera3D = controller.camera
	var level: float = region.dive_water_level()
	var water: ShaderMaterial = region.get_node("Water").material_override
	var wake: Vector3 = water.get_shader_parameter("entry_wake")
	row.merge({"phase": state.phase, "progress": state.entry_progress, "released": state.entry_released,
		"xz": [pos.x, pos.z], "wake": [wake.x, wake.y, wake.z], "bubbles": state.entry_effect.get("active_count", 0),
		"depth": level - pos.y, "camera_depth": level - camera.global_position.y,
		"look_y": -camera.global_basis.z.y, "fov": camera.fov, "air": state.air, "speed": state.speed})

func _watch(frames: int) -> void:
	for i in frames:
		if failures: return
		await process_frame

func _button(point: Vector2, which: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = which
	if down and which == MOUSE_BUTTON_LEFT: event.button_mask = MOUSE_BUTTON_MASK_LEFT
	if down and which == MOUSE_BUTTON_RIGHT: event.button_mask = MOUSE_BUTTON_MASK_RIGHT
	event.pressed = down
	root.push_input(event, true)

func _click(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	var hover := InputEventMouseMotion.new()
	hover.position = point
	hover.global_position = point
	root.push_input(hover, true)
	await _watch(4)
	_button(point, MOUSE_BUTTON_LEFT, true)
	await _watch(2)
	_button(point, MOUSE_BUTTON_LEFT, false)

func _drag(delta: Vector2, frames: int) -> void:
	var start := root.get_visible_rect().get_center() - delta * 0.5
	var point := start
	_button(start, MOUSE_BUTTON_RIGHT, true)
	for i in frames:
		if failures: break
		var event := InputEventMouseMotion.new()
		event.position = start + delta * smoothstep(0.0, 1.0, float(i + 1) / frames)
		event.global_position = event.position
		event.relative = event.position - point
		event.button_mask = MOUSE_BUTTON_MASK_RIGHT
		point = event.position
		root.push_input(event, true)
		await process_frame
	_button(point, MOUSE_BUTTON_RIGHT, false)

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event)

func _look(yaw: float, pitch: float, frames: int) -> void:
	var ctrl = session.runtime.dive_controller
	await _drag(Vector2(-angle_difference(ctrl.yaw, yaw) / 0.004, (pitch - ctrl.pitch) / 0.003), frames)

func _axis(negative: StringName, positive: StringName, amount: float) -> void:
	Input.action_release(negative)
	Input.action_release(positive)
	if absf(amount) > 0.001:
		Input.action_press(negative if amount < 0 else positive, minf(absf(amount), 1.0))

# Convert the desired direction to the player's camera-relative analog controls.
# The production controller still handles acceleration, clipping, oxygen and braking.
func _swim(goal: Vector3, seconds: float) -> bool:
	var region = session.runtime
	var ctrl = region.dive_controller
	for i in ceili(seconds * FPS):
		var offset: Vector3 = goal - region.dive_position()
		if failures or offset.length() < 0.28: break
		var basis: Basis = ctrl.camera.global_basis
		var back := Vector3(basis.z.x, 0, basis.z.z)
		var direction := (offset * 0.58).limit_length(1.0)
		var z := direction.dot(back) / back.length_squared()
		_axis("dive_left", "dive_right", direction.dot(basis.x))
		_axis("dive_forward", "dive_back", z)
		_axis("dive_down", "dive_up", direction.y - z * basis.z.y)
		if offset.length() > 4.0: Input.action_press("dive_sprint")
		else: Input.action_release("dive_sprint")
		await process_frame
	for action in ["dive_left", "dive_right", "dive_forward", "dive_back", "dive_down", "dive_up", "dive_sprint"]:
		Input.action_release(action)
	await _watch(12)
	var pos: Vector3 = region.dive_position()
	return _check(pos.distance_to(goal) < 0.55, "%s 游到 %s，实际 %s" % [stage, goal, pos])

func _collect(marker: Marker3D) -> bool:
	var id: String = marker.get_meta("item_id")
	var owner = session.keepsake_runtime()
	var before: int = session.dive_bag_total()
	await _watch(FPS)
	if not _check(not owner.pickup_hint().is_empty(), "靠近可见收藏品，显示拾取提示：" + id): return false
	_mark("collect_" + marker.name)
	_key(KEY_G)
	await _watch(FPS + 10)
	return _check(session.dive_bag_total() == before + 1 and session.dive_bag_entries().any(
		func(row): return row.id == id), "原品相收入潜水电包：" + id)

func _route() -> void:
	var corner = main.hud.corner
	var entry: Vector3 = main.player.global_position if main.actor_controller.mode() == 0 else main.boat.global_position
	if not _check(main._dive_source_at(entry) == "home_seabed" and not main.input_blocked() \
			and corner.menu_button.is_visible_in_tree(), "实际泊位有家园入口，菜单可用"): return
	_mark("berth")
	await _watch(FPS)
	await _click(corner.menu_button)
	_mark("menu")
	await _watch(16)
	if not _check(corner.expanded and corner.buttons.dive.is_visible_in_tree(), "菜单展开，显示潜水"): return
	await _click(corner.buttons.dive)
	if not _check(session.switching, "点击潜水触发正式切图"): return
	var deadline := Time.get_ticks_msec() + 65000
	while session.switching and Time.get_ticks_msec() < deadline and not failures:
		await process_frame
	if not _check(session.active and not session.switching and is_instance_valid(session.runtime) \
			and session.runtime.map_id == "dive_home_seabed" and session.runtime.phase == "swim", "交还家园游泳"): return
	_mark("swim")
	await _watch(FPS)
	_mark("tilt_up")
	var region = session.runtime
	var supplies = region.get_node("ReefTrip").salvage
	var box: Node3D = supplies.stations.keys()[1]
	var street = region.get_node("KeepsakeLayout/StreetCorner")
	var player: Vector3 = region.dive_position()
	_key(KEY_X)
	for i in 4:
		_button(root.get_visible_rect().get_center(), MOUSE_BUTTON_WHEEL_UP, true)
		await _watch(3)
	await _swim(player + Vector3.UP * 2.5, 2.0)
	if failures: return
	await _look(-0.22, -0.46, 36)
	_mark("surface")
	await _watch(3 * FPS)
	if not _check(shots.back().look_y > 0.4 and shots.back().camera_depth < 6.0, "正常右拖抬头看向浅水波面"): return
	_mark("descent")
	Input.action_press("dive_down")
	await _look(-1.16, 0.78, 3 * FPS)
	Input.action_release("dive_down")
	if not await _swim(box.global_position + Vector3(-1.4, 1.16, -0.25), 10.0): return
	_mark("rooftop")
	await _look(-0.83, 0.50, 20)
	await _watch(FPS)
	if not _check(supplies.near == box and not supplies.stations[box].open, "游近屋顶补给箱"): return
	_mark("open")
	_key(KEY_G)
	await _watch(60)
	if not _check(supplies.stations[box].open and supplies.near == box and supplies.reserve == 0, "开箱后可见氧气瓶，未自动领取"): return
	_mark("take")
	_key(KEY_G)
	await _watch(39)
	if not _check(supplies.reserve == 1 and supplies.stations[box].left == 0, "G 取出一瓶补给"): return
	_mark("edge")
	await _look(-1.48, 0.30, 30)
	var mp3: Marker3D = street.get_node("MP3")
	var column := Vector3(mp3.global_position.x, box.global_position.y + 3.0, mp3.global_position.z + 1.0)
	if not await _swim(column, 5.0): return
	_mark("deeper")
	Input.action_press("dive_down")
	await _look(-1.82, 0.88, 40)
	Input.action_release("dive_down")
	if not await _swim(mp3.global_position + Vector3(-0.45, 1.48, 1.26), 13.0): return
	_mark("street")
	await _look(-1.33, 0.71, 20)
	if not await _collect(mp3): return
	var question: Marker3D = street.get_node("QuestionBox")
	_mark("next_site")
	await _look(-1.96, 0.42, 25)
	if not await _swim(question.global_position + Vector3(-1.13, 1.78, 0.8), 5.0): return
	if not await _collect(question): return
	_mark("arrival")
	await _watch(FPS)

func _review() -> void:
	_check(marks.has_all(["closing", "preparing", "opening", "entering", "swim", "arrival"]), "完整圆幕与切图")
	var entry: Array = shots.filter(func(row): return row.stage == "entering" and row.has("depth"))
	var swim: Array = shots.filter(func(row): return row.get("phase") == "swim")
	if not _check(entry.size() > FPS and swim.size() > 8 * FPS, "可见下沉和自由游泳连续实拍"): return
	_check(shots.back().drawn - shots.front().drawn == shots.size() - 1, "无跳绘制帧")
	_check(entry.front().depth < 2.1 and absf(swim.front().depth - 4.8) < 0.15, "从浅水下沉至正常交还深度")
	_check(entry.any(func(row): return row.released and row.progress > 0.25 and row.progress < 0.75 \
		and absf(row.wake[2] - row.progress) < 0.04 and row.bubbles > 0 \
		and Vector2(row.wake[0], row.wake[1]).distance_to(Vector2(row.xz[0], row.xz[1])) < 0.01), "可见入水气泡与同源扰动")
	_check(swim.all(func(row): return row.wake[2] >= 0.999 and row.camera_depth > 0.0), "游泳时扰动不重播、相机不穿面")
	_check(swim.back().depth > 110.0 and swim.back().air < swim.front().air, "真实下潜经过浅水、屋顶、深街并耗氧")
	_check(marks.has_all(["rooftop", "open", "take", "edge", "street", "collect_MP3", "collect_QuestionBox"]) \
		and session.dive_bag_total() == 2, "开补给箱后游到两个独立旧物点，各拾取一次")

func _run() -> void:
	if not _check(_isolated(), "仅限隔离工程、无存档、真实渲染器") or not _check(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(OUTPUT)) == OK, "新建独立帧目录"):
		quit(1)
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	session = main.dive
	session.transition_phase.connect(_mark)
	session.transition_failed.connect(func(reason): _check(false, reason))
	await _watch(16)
	RenderingServer.frame_post_draw.connect(_capture)
	await _route()
	RenderingServer.frame_post_draw.disconnect(_capture)
	if not failures: _review()
	var report := FileAccess.open(OUTPUT.path_join("capture.json"), FileAccess.WRITE)
	if _check(report != null, "保存同步帧记录"):
		report.store_string(JSON.stringify({"fps": FPS, "width": size.x, "height": size.y, "marks": marks,
			"checks": checks, "failures": failures, "frames": shots}, "\t"))
		report.close()
	current_scene = null
	if is_instance_valid(session): session.dispose()
	if is_instance_valid(main): main.free()
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	print(TAG, " %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
