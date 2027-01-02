extends SceneTree

const Grid = preload("res://src/diving/dive_grid.gd")
const DIRECTIONS := {"w1": Vector2.LEFT, "s1": Vector2.DOWN, "e1": Vector2.RIGHT, "n1": Vector2.UP}
var failures := 0
var recording := ""
var ticks := 0


func capture_frame() -> void:
	if recording.is_empty():
		return
	# 验证器以 60 Hz 运行本项，每两帧保存一张。
	ticks += 1
	if ticks % 2 != 0:
		return
	var frame := root.get_texture().get_image()
	var path := recording.path_join("%05d.jpg" % (ticks >> 1))
	if not require(frame != null and not frame.is_empty() and frame.save_jpg(path, 0.94) == OK, "frame"):
		recording = ""


func _init() -> void:
	call_deferred("run")


func wait_frames(count: int) -> void:
	for _i in count:
		await process_frame


func require(ok: bool, label: String) -> bool:
	if not ok:
		printerr("[roundtrip] FAIL ", label)
		failures += 1
	return ok


func run() -> void:
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var zones := OS.get_environment("SEA_ROUNDTRIP_ZONES").split(",", false)
	var strict := OS.get_environment("SEA_ROUNDTRIP_PICKUPS") == "1"
	if not require(user.begins_with("sea-verification/") and DisplayServer.get_name() != "headless", "isolated GUI"):
		quit(1)
		return
	if not require(not zones.is_empty(), "missing zones"):
		quit(1)
		return
	print("[roundtrip] zones=", zones, " require_pickups=", strict, " pickup_settlement=untested")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var session = main.dive
	session.transition_failed.connect(func(reason): require(false, str(reason)))
	await wait_frames(20)
	if main.actor_controller.mode() == 0:
		main.actor_controller.board_player()
	var boat = main.boat
	var output := OS.get_environment("SEA_ROUNDTRIP_FRAMES")
	if not output.is_empty():
		RenderingServer.frame_post_draw.connect(capture_frame)
	var returns := 0
	for zone in zones:
		if not require(DIRECTIONS.has(zone), "unknown zone " + zone):
			break
		if not output.is_empty():
			var folder := output.path_join(zone)
			if not require(DirAccess.make_dir_absolute(folder) == OK, zone + " frames directory"):
				break
			ticks = 0
			recording = folder
		if not await visit(main, session, boat, zone, strict):
			break
		returns += 1
		await wait_frames(35)
		if not recording.is_empty():
			print("[roundtrip] ", zone, " frames=", ticks >> 1)
		recording = ""
	if not output.is_empty():
		RenderingServer.frame_post_draw.disconnect(capture_frame)
	session.dispose()
	current_scene = null
	main.free()
	await wait_frames(3)
	print("[roundtrip] returns=", returns, " failures=", failures)
	quit(0 if returns == zones.size() and failures == 0 else 1)


func visit(main, session, boat, zone: String, strict: bool) -> bool:
	if not require(main.actor_controller.mode() == 1 and main.player.get_parent() == boat, zone + " boarding"):
		return false
	# 只预置船位。下潜和上浮走主场景及潜水会话，不直接实例化海底区。
	var p: Vector2 = Grid.CENTER + DIRECTIONS[zone] * 550.0
	boat.global_position = Vector3(p.x, boat.global_position.y, p.y)
	await wait_frames(18)
	var start: Vector3 = boat.global_position
	var source := "offshore_" + zone
	print("[roundtrip] ", zone, " start=", start, " source=", main._dive_source_at(start))
	if not require(main._dive_source_at(start) == source, zone + " chart"):
		return false
	main._on_dive()
	if not require(session.switching, zone + " main action"):
		return false
	for _i in 800:
		if not session.switching:
			break
		await process_frame
	if not require(session.active and not session.switching and session.source_id == source
			and session.runtime.phase == "swim", zone + " control"):
		return false

	var map = session.runtime
	var point: Vector2 = Grid.resolve(start).point
	var entry := Vector3(point.x, -4.8, point.y)
	require(map.diver_pos.distance_to(entry) < 0.1, zone + " projected entry")
	require(map.has_node("HomeReef"), zone + " reef")
	var materials: bool = session.material_runtime() != null
	var keepsakes: bool = session.keepsake_runtime() != null
	var chests: int = session.chest_count()
	var trip = map.get_node_or_null("ReefTrip")
	var trip_points: int = trip.pickup_positions().size() if trip and trip.has_method("pickup_positions") else 0
	print("[roundtrip] ", zone, " entry=", map.diver_pos, " reef=", map.has_node("HomeReef"),
			" materials=", materials, " keepsakes=", keepsakes, " chests=", chests,
			" ReefTrip=", trip != null, " trip_points=", trip_points, " danger=", map.dive_controller.danger != null)
	if strict:
		# 缺组件也继续返船及后续区域，汇总后统一失败。
		require(materials or keepsakes or chests > 0 or trip_points > 0, zone + " no pickup component")
	if not require(map.swim_to(entry + Vector3(0, 0, -8)), zone + " move"):
		return false
	await wait_frames(96)
	require(map.diver_pos.z < entry.z - 1, zone + " swim")
	print("[roundtrip] ", zone, " moved=", map.diver_pos)
	if not require(session.surface(), zone + " surface"):
		return false
	for _i in 800:
		if not session.active and not session.switching:
			break
		await process_frame
	if not require(current_scene == main and not session.active and not session.switching
			and main.boat == boat and main.player.get_parent() == boat, zone + " return to boat"):
		return false
	var back: Vector3 = boat.global_position
	print("[roundtrip] ", zone, " back=", back)
	return require(Vector2(back.x, back.z).distance_to(Vector2(start.x, start.z)) < 0.1, zone + " return XZ")
