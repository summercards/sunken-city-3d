extends SceneTree
## Full Main > S1 > Main loop at an injected boat position. Then one orbit per whitebox.
const Catalog = preload("res://src/diving/dive_map_catalog.gd")
const Grid = preload("res://src/diving/dive_grid.gd")
const OUT := "res://outputs/offshore"
const FPS := 24
const TAG := "[offshore-video]"
var checks := 0
var failures := 0
var frames := 0
var marks := {}
var caption := Label.new()

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, info: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr(TAG, " FAIL ", info)
	return ok

func _mark(key: String) -> void:
	marks[key] = frames
	print(TAG, " ", frames, " ", key)

func _capture() -> void:
	if failures: return
	var shot := root.get_texture().get_image()
	if shot == null or shot.is_empty() or shot.save_jpg(OUT.path_join("%05d.jpg" % frames), 0.94) != OK:
		_check(false, "save frame %d" % frames)
		return
	frames += 1

func _watch(count: int) -> void:
	for i in count:
		if failures: return
		await process_frame

func _voyage(main, session) -> void:
	await _watch(16)
	if main.actor_controller.mode() == 0: main.actor_controller.board_player()
	var boat: Node3D = main.boat
	if not _check(main.actor_controller.mode() == 1 and main.player.get_parent() == boat, "boarding"): return
	boat.global_position = Vector3(6.158, boat.global_position.y, 451.813)
	await _watch(12)
	var from: Vector3 = boat.global_position
	if not _check(main._dive_source_at(from) == "offshore_s1", "S1 boat position %s" % from): return
	RenderingServer.frame_post_draw.connect(_capture)
	_mark("S1-boat")
	await _watch(20)
	main._on_dive()
	if not _check(session.switching, "Main dive action"): return
	_mark("S1-dive")
	for i in 450:
		if failures or not session.switching: break
		await process_frame
	if not _check(session.active and not session.switching and session.source_id == "offshore_s1" and session.runtime.phase == "swim", "S1 control"): return
	var map = session.runtime
	var entry: Vector2 = Grid.resolve(from).point
	var start := Vector3(entry.x, -4.8, entry.y)
	if not _check(map.diver_pos.distance_to(start) < 0.1, "entry %s expected %s" % [map.diver_pos, start]): return
	_check(session.keepsake_runtime() == null and map.dive_controller.danger == null, "no legacy pickups or enemies")
	_mark("S1-swim")
	if not _check(map.swim_to(start + Vector3(0, 0, -8)), "swim command"): return
	await _watch(64)
	_check(map.diver_pos.z < start.z - 1.0, "actual movement %s" % map.diver_pos)
	_mark("S1-return")
	if not _check(session.surface(), "surface accepted"): return
	for i in 450:
		if failures or not (session.active or session.switching): break
		await process_frame
	if not _check(current_scene == main and not session.active and not session.switching and main.boat == boat, "return to Main"): return
	var back: Vector3 = boat.global_position
	_check(Vector2(back.x, back.z).distance_to(Vector2(from.x, from.z)) < 0.1 and main.player.get_parent() == boat, "same boat and XZ")
	await _watch(24)

func _review(source: String) -> void:
	var spec := Catalog.get_map(source)
	var scene = load(spec.scene_path).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	# Test the entry capsule in the active physics world, with the production script.
	for x in [-24, 0, 24]:
		for z in [18, 34, 50]:
			_check(scene._clear(Vector3(x,-1.6,z), Vector3(x,-4.8,z)), source + " entry column")
	_check(scene.label == spec.label, "title " + source)
	var eye: Vector3 = scene.get_node("ReviewEye").global_position
	var target: Vector3 = scene.get_node("ReviewTarget").global_position
	var camera := Camera3D.new()
	camera.far = 1800.0
	camera.fov = 56.0
	scene.add_child(camera)
	camera.make_current()
	var id := source.trim_prefix("offshore_").to_upper()
	caption.text = "%s    %s    /    %s m      ·      白盒巡览" % [id, spec.label, "500 + 1000" if id == "E4" else str(int(scene.max_depth_m))]
	if id == "E4":
		await _orbit(camera, "E4-upper", "E4    深海巨沟    /    500 m    脊拱与断崖", Vector3(15,-463,18), Vector3(0,-490,-65), 66)
		caption.text = "E4    深海巨沟    /    1000 m    下城渡口"
	if id == "S4":
		eye = Vector3(34, -237, 49)
		target = Vector3(0, -273, -60)
	if id == "W4": caption.text = "W4    无人古城    /    400 m    祭庭与石钟"
	await _orbit(camera, id, caption.text, eye, target, 72 if id.ends_with("4") else 40)
	if id == "S4":
		await _orbit(camera, "S4-hall", "S4    大图书馆    /    五层环廊与穹顶", Vector3(9,-267,-51), Vector3(-7,-280,-66), 86)
	if id == "N4":
		var liner: Node3D = scene.get_node("Liner")
		await _orbit(camera, "N4-deck", "N4    巨轮内部    /    倾斜甲板与舱间通道", liner.to_global(Vector3(-10, 12, -1)), liner.to_global(Vector3(12, 12, 6)), 70)
	# Exercise each scene with the production diver. Keep these checks off the orbit reel.
	scene.air.gear_level = 1
	_check(scene.begin_dive(Vector3(12, 0, 35)), source + " enters at an offset")
	await physics_frame
	await physics_frame
	await physics_frame
	_check(scene.dive_entry_ready(), source + " capsule accepted")
	_check(scene.dive_controller.danger == null, source + " no danger")
	for step in 420:
		scene.dive_move(Vector3.DOWN * 0.25)
	var limit := minf(float(scene.max_depth_m), float(scene.air.max_depth))
	var reached: float = -scene.dive_position().y
	_check(reached <= limit + 0.01 and reached >= limit - 1.0, source + " depth %s at %s m limit" % [reached, limit])
	current_scene = null
	scene.free()

func _orbit(camera: Camera3D, id: String, title: String, eye: Vector3, target: Vector3, duration: int) -> void:
	caption.text = title
	_mark(id)
	for i in duration:
		var t := float(i) / (duration - 1)
		var turn := 0.06 if id == "N4-deck" else 0.16
		camera.global_position = target + (eye - target).rotated(Vector3.UP, lerpf(-turn, turn, t))
		camera.look_at(target)
		await RenderingServer.frame_post_draw
		_capture()
		await process_frame
		if failures: break

func _run() -> void:
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	if not _check(user.begins_with("sea-verification/") and user.ends_with("/visual-offshore") and DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--nosave"), "isolated real renderer") or not _check(DirAccess.make_dir_recursive_absolute(OUT) == OK, "output folder"):
		quit(1)
		return
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var session = main.dive
	session.transition_failed.connect(func(reason): _check(false, reason))
	await _voyage(main, session)
	if RenderingServer.frame_post_draw.is_connected(_capture):
		RenderingServer.frame_post_draw.disconnect(_capture)
	current_scene = null
	session.dispose()
	if is_instance_valid(main): main.free()
	await process_frame
	var overlay := CanvasLayer.new()
	root.add_child(overlay)
	overlay.add_child(caption)
	caption.position = Vector2(36, 26)
	caption.add_theme_font_size_override("font_size", 28)
	caption.add_theme_constant_override("outline_size", 7)
	caption.add_theme_color_override("font_outline_color", Color("092739"))
	for id in Catalog.source_ids():
		if failures: break
		await _review(id)
	overlay.free()
	await process_frame
	_check(marks.size() == 31 and frames > 1100, "complete voyage and 24 reviews")
	var report := FileAccess.open(OUT.path_join("capture.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify({"fps": FPS, "frames": frames, "marks": marks, "checks": checks, "failures": failures}, "\t"))
	report.close()
	print(TAG, " %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
