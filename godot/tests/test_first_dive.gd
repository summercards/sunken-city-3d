extends "res://tests/test_reef_trip.gd"
## Start at the authored Arrival, never at the fixed review waypoint used by ReefTrip.

const SHOAL := ["inlet", "sunbeam", "drift"]
var shore: Vector3
var mooring: Vector3
var first_swim: Vector3


func allowed_fixture() -> bool:
	var path := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	if not ProjectSettings.get_setting("application/config/use_custom_user_dir", false) or not path.begins_with("sea-verification/") or ".." in path.split("/") or path.get_file() != "visual-first-dive":
		return false
	return OS.get_cmdline_user_args().is_empty() and DisplayServer.get_name() != "headless"


func _journey() -> bool:
	if not check(main._title_active and not main.avatar_profile.query().completed, "空档从标题开始"): return false
	main._enter_game()
	for i in 240:
		if main.avatar_session.phase == "editing": break
		await process_frame
	if not check(main.avatar_session.phase == "editing", "旅人登记"): return false
	var editor = main.avatar_session.editor
	editor.name_input.text = "小海"
	editor.name_input.text_changed.emit("小海")
	for i in 3: editor.advance()
	for i in 240:
		if is_instance_valid(main.arrival_flow.story): break
		await process_frame
	if not check(is_instance_valid(main.arrival_flow.story), "已进入可跳过的序章"): return false
	main.arrival_flow.story.skip()
	for i in 8: await process_frame
	var arrival: Marker3D = main._current_landing().get_node("Arrival")
	var entry: Vector3 = main.player.global_position
	var route := Grid.resolve(entry)
	print(TAG, " dock=", entry, " cell=", Grid.label(route.cell), " boat=", main.boat.global_position, " source=", route.source)
	if not check(main.first_days.active() and not main.input_blocked() and main.actor_controller.mode() == 0 and entry.distance_to(arrival.global_position) < 0.1, "自由活动在主泊位交还"): return false
	if not check(route.source == "home_seabed", "新旅程泊位下方是家园海底"): return false
	shore = entry
	mooring = main.boat.global_position
	await _watch(20, "dock")
	main._on_dive()
	return await _arrive()


func _arrive() -> bool:
	var deadline := Time.get_ticks_msec() + 45000
	while session.switching and Time.get_ticks_msec() < deadline: await _watch(1)
	map = session.runtime
	if not check(session.active and not session.switching and is_instance_valid(map) and map.map_id == HOME and map.phase == "swim", "进入家园游泳态"): return false
	trip = map.get_node("ReefTrip")
	ctrl = map.dive_controller
	camera = trip.camera
	await _watch(6)
	return check(trip.available(), "入水点可操作")


# The game clock, camera, controller and animals all run normally. No review pose or teleport.
func _watch(count: int, label := "") -> void:
	for i in count:
		await process_frame
		await RenderingServer.frame_post_draw
		if full:
			if is_instance_valid(trip): cues()
			if root.get_texture().get_image().save_jpg(output.path_join("%05d.jpg" % frame), 0.96) == OK: images += 1
		frame += 1
	if not label.is_empty():
		print(TAG, " frame=", frame, " ", label)
		check(root.get_texture().get_image().save_png("res://outputs/" + label + ".png") == OK, "实拍 " + label)


func _opening() -> bool:
	first_swim = map.dive_position()
	var view := root.get_visible_rect().size
	var pins: Array[Vector2] = []
	var hud = trip.overlay
	if not check(trip.gear == 0 and hud.action_buttons.speargun.selected and hud.presentation_snapshot().action == KEY_J,
			"默认持飞鱼渔枪，首屏直接有发射动作"): return false
	if not check(trip.focus != null and trip.focus.kind in SHOAL and trip.reachable(trip.focus), "不转镜头即有可操作的普通鱼"): return false
	for name in SHOAL:
		var fish = trip.animals[name]
		var p: Vector3 = fish.global_position
		var pin := camera.unproject_position(p)
		print(TAG, " ", name, " m=", first_swim.distance_to(p), " screen=", pin / view, " focus=", trip.focus.kind)
		check(fish.ordinary and trip.reachable(fish) and trip._select(pin, true) == fish and
				Rect2(view * 0.08, view * 0.84).has_point(pin), "可见、可点且无遮挡 " + name)
		for other in pins: check(other.distance_to(pin) > view.y * 0.12, "三鱼首屏分散，不挤成一个点击点")
		pins.append(pin)
	return true


func _catch(fish, mouse: bool) -> bool:
	var outfit = trip.visual._outfit
	var actor: Character = ctrl.character
	var start: Vector3 = map.dive_position()
	var before: int = session.dive_bag_total()
	var id: String = trip.Encounter.SPOTS[fish.kind][2]
	var previous: int = bag.count(id)
	var label := "click" if mouse else "key"
	var rest := actor.right_arm.rotation.x
	print(TAG, " ", label, " ", fish.kind, " m=", start.distance_to(fish.global_position))
	if mouse: _click_at(camera.unproject_position(fish.global_position))
	else: key(KEY_J)
	if not check(trip.casting == fish and trip.gear == 0 and ctrl.route.is_empty(), "一次输入启动单鱼捕捉 " + label): return false
	await _watch(5, label + "_lift")
	check(outfit._event == "cast" and absf(actor.right_arm.rotation.x - rest) > 0.32 and not fish.landed, "真实角色抬手，尚未命中")
	await _watch(2, label + "_pearl")
	await _watch(5, label + "_hit")
	if not check(fish.landed and fish.recover_in > 39 and outfit._event == "reel" and not ctrl.tool_active, "单次命中并开始收势"): return false
	var landed := 0
	for animal in trip.animals.values():
		if animal.landed: landed += 1
	check(landed == 1 and trip.tracking == fish and trip.focus == null, "命中反馈期间不跳到另一条鱼")
	var hit: Vector3 = fish.global_position
	key(KEY_G)
	await _watch(20, label + "_wait")
	check(not trip.salvage.active and outfit._event.is_empty() and fish.global_position.is_equal_approx(hit) and
			session.dive_bag_total() == before and bag.count(id) == previous and not session.reef_taken(fish.key),
			"远处按 G 不结算，鱼留在命中位置，角色已收手")
	var pin := camera.unproject_position(hit)
	var badge: Vector2 = trip.hud.badge_position(fish, pin, start.distance_to(hit))
	_click_at(badge)
	if not check(not ctrl.route.is_empty() and not trip.salvage.active, "点手形启动正常游动，不直接收获"): return false
	for i in 160:
		if trip.salvage.near == fish: break
		await _watch(1)
	await _watch(9, label + "_near")
	if not check(trip.salvage.near == fish and trip.overlay.presentation_snapshot().action == KEY_G and
			map.dive_position().distance_to(hit) <= 1.95 and session.dive_bag_total() == before, "游近后才出现拾取入口"): return false
	if mouse: _click_at(trip.overlay.action_buttons.interact.get_global_rect().get_center())
	else: key(KEY_G)
	await _watch(10, label + "_reach")
	check(trip.salvage.active == fish and not outfit._grip.visible and session.dive_bag_total() == before, "收起渔枪伸手，等待拾取结束")
	await _watch(32, label + "_reward")
	if not check(fish.retired and session.reef_taken(fish.key) and session.dive_bag_total() == before + 1 and
			bag.count(id) == previous + 1 and outfit._grip.visible, "只增加一份渔获并恢复手持"): return false
	return check(not session.settle_reef({fish.key:id}).ok and bag.count(id) == previous + 1, "同一条不能重复领取")


# Review-only cutaway after the actual second entry. The original gameplay
# camera remains bound to controls, selection and range/visibility checks.
func _side_view() -> void:
	var actor: Character = ctrl.character
	var pos: Vector3 = map.dive_position()
	var eye := Camera3D.new()
	map.add_child(eye)
	eye.environment = camera.environment
	eye.fov = 38.0
	eye.global_position = map.dive_camera_clip(pos, pos + actor.global_basis * Vector3(2.12, 1.20, 1.85), 0.24)
	eye.look_at(pos + actor.global_basis * Vector3(0.15, 0.07, 0.3))
	eye.make_current()
	trip.overlay.hide()
	trip.hud.get_parent().hide()
	await _watch(26, "side_hold")
	var target = trip.focus
	key(KEY_J)
	check(target != null and trip.casting == target, "侧拍仍由原镜头选中的普通鱼触发")
	await _watch(5, "side_raise")
	await _watch(3, "side_release")
	await _watch(7, "side_return")
	await _watch(24, "side_rest")
	check(target != null and target.landed and session.dive_bag_total() == 0 and pos.is_equal_approx(map.dive_position()),
			"特写动作不驱动位移，不直接入包")
	camera.make_current()
	trip.hud.get_parent().show()
	trip.overlay.show()
	eye.queue_free()


func verify() -> void:
	root.size = Vector2i(1280, 720)
	output = "res://outputs/first_dive"
	DirAccess.make_dir_recursive_absolute(output)
	if not await _journey(): return
	await _watch(1, "arrival")
	if not _opening(): return
	await _watch(23, "swim")
	var first = trip.focus
	if not check(first != null and first.kind in SHOAL and trip.reachable(first), "停留后仍能直接按 J"): return
	if not await _catch(first, false): return
	var taken: Array[String] = [first.kind]
	key(KEY_X)
	await _watch(12, "stowed")
	var other = null
	for name in SHOAL:
		var candidate = trip.animals[name]
		if trip.reachable(candidate) and map.dive_position().distance_to(candidate.global_position) > 3:
			other = candidate
			break
	if not check(other != null and trip.gear == -1, "收起后另一条鱼仍可点选"): return
	if not await _catch(other, true): return
	taken.append(other.kind)
	key(KEY_B)
	await _watch(29, "bag")
	check(paused and trip.overlay.presentation_snapshot().bag_open and session.dive_bag_total() == 2, "电包中正好两条")
	key(KEY_B)
	await _watch(8)
	_click_at(trip.overlay._surface_button.get_global_rect().get_center())
	var deadline := Time.get_ticks_msec() + 45000
	while (session.switching or session.active) and Time.get_ticks_msec() < deadline: await _watch(1)
	await _watch(18, "back")
	if not check(not session.active and not session.switching and main.actor_controller.mode() == 0 and
			main.player.global_position.distance_to(shore) < 0.1 and main.boat.global_position.distance_to(mooring) < 0.1,
			"正常上浮回到原泊位，人船均未挪动"): return
	print(TAG, " first journey frames=", frame, " cues=", sounds.size(), " taken=", taken)
	var snapshot: Dictionary = session.to_dict()
	check(session.dive_bag_total() == 0 and session.validate_snapshot(snapshot).is_empty() and session.from_dict(snapshot), "回岸清电包并回读潜水存档")
	if not check(session.request_dive(mooring), "从实测船位复潜"): return
	if not await _arrive(): return
	await _watch(1, "boat")
	for name in SHOAL:
		var fish = trip.animals[name]
		check(fish.retired == (name in taken) and session.reef_taken(fish.key) == (name in taken), "复潜只留下未领取的目标 " + name)
	if not check(trip.gear == 0 and trip.focus != null and trip.focus.ordinary and trip.reachable(trip.focus), "船位入水也能直接捕普通鱼"): return
	await _side_view()
	if full:
		write_cues()
		check(images == frame and not sounds.is_empty(), "录像连续且有捕捉音效")
	print(TAG, " frames=", frame, " images=", images, " cues=", sounds.size())
	_check_patrols()


# Run separate swimmers with the actual motion code, after all inputs and filming.
# No full-tree pause, no write to the live roster. Five laps cover the slower bob too.
func _check_patrols() -> void:
	var probe_start := first_swim
	for name in SHOAL:
		var sample := preload("res://src/diving/expedition/reef_encounter.gd").new()
		map.add_child(sample)
		sample.spawn(name)
		var clear := true
		var furthest := 0.0
		var n := 0
		while sample.phase < 5 * TAU and n < 1500:
			sample.advance(0.06, probe_start, false)
			clear = clear and map._wide_clearance(sample.global_position, 0.85)
			furthest = maxf(furthest, probe_start.distance_to(sample.global_position))
			n += 1
		print(TAG, " patrol ", name, " samples=", n, " clear=", clear, " max m=", furthest)
		check(clear and sample.phase >= 5 * TAU and furthest < trip.REACH[0], "五圈巡游位置净空与首潜距离 " + name)
		sample.free()
