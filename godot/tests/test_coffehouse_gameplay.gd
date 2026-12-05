extends SceneTree

const Catalog = preload("res://src/npc/npc_catalog.gd")
const Gameplay = preload("res://src/interaction/coffehouse_gameplay.gd")
const Save = preload("res://src/save/save_game.gd")
const Verify = preload("res://tools/verify_coffehouse_scene.gd")
const Motor = preload("res://src/player/character_motor.gd")
const SLOT := "user://coffehouse_gameplay_test.json"
const BLOCKED_SLOT := "user://coffehouse_blocked_test.json"
const MISSING_SLOT := "user://coffehouse_missing.json"
const ZONE := "World/SeaStructures/coffehouse"
const MOVE_KEYS := [KEY_W, KEY_S, KEY_A, KEY_D]
var main
var checks := 0
var failures := 0
var held: Dictionary = {}

func _initialize() -> void: call_deferred("_run")

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [coffehouse-gameplay] ", label)
	return ok

func frames(count := 3) -> void:
	for i in count:
		await physics_frame
		await process_frame

func key(code: Key, pressed: bool, continuous := false, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	event.echo = echo
	if continuous:
		if pressed:
			held[code] = true
		else:
			held.erase(code)
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	else:
		root.push_input(event, true)

func tap(code: Key, continuous := false) -> void:
	key(code, true, continuous)
	await frames()
	key(code, false, continuous)
	await frames()

func wait_for(predicate: Callable, limit := 45) -> bool:
	for i in limit:
		if predicate.call():
			return true
		await frames(1)
	return bool(predicate.call())

func click_button(button: Button, description: String) -> void:
	if not check(await wait_for(func() -> bool: return button.is_visible_in_tree() and not button.disabled), description):
		return
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.pressed = pressed
		root.push_input(event, true)
		await frames()

func _move_keys(desired: Array) -> void:
	for code: Key in MOVE_KEYS:
		if held.has(code) and not desired.has(code):
			key(code, false, true)
	for code: Key in desired:
		if not held.has(code):
			key(code, true, true)

func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)

## 导航只负责提供方向；每一步都由正式键盘输入、CharacterMotor 和实际碰撞执行。
func walk_trip(site: Node3D, start: Vector3, goal: Vector3, label: String) -> bool:
	var actual_start: Vector3 = main.player.global_position
	if not check(actual_start.distance_to(start) <= 0.20 and main.player.is_on_floor(), label + " 从实际起点出发"):
		return false
	var ground: Node3D = site.ground_space
	var route: Array[Vector3] = ground.native_route(actual_start, goal)
	if not check(route.size() >= 2, label + " 有完整导航路线"):
		return false
	var ramp: Node3D = site.get_node(Verify.RAMP)
	var saw_ramp := false
	var saw_walk := false
	for index in range(1, route.size()):
		var waypoint := route[index]
		var tolerance := 0.075 if index == route.size() - 1 else 0.10
		var best := INF
		var stalled := 0
		for tick in 420:
			var at: Vector3 = main.player.global_position
			var offset := _flat(waypoint - at)
			var distance := offset.length()
			if distance <= tolerance or main.actor_controller.mode() != 0:
				break
			if distance < best - 0.015:
				best = distance
				stalled = 0
			else:
				stalled += 1
				if stalled > 60:
					break
			var forward := _flat(-main.cam.global_basis.z).normalized()
			var right := Vector2(-forward.y, forward.x)
			var desired: Array[Key] = []
			var u := offset.dot(right)
			var v := offset.dot(forward)
			if absf(u) > distance * 0.40:
				desired.append(KEY_D if u > 0.0 else KEY_A)
			if absf(v) > distance * 0.40:
				desired.append(KEY_W if v > 0.0 else KEY_S)
			# 临近狭窄转角或目标时先松键刹车，避免角色惯性把脚带出可走域。
			var velocity: Vector3 = main.actor_controller.move_velocity
			if _flat(velocity).dot(offset.normalized()) * 0.055 >= distance - tolerance * 0.5:
				desired.clear()
			_move_keys(desired)
			await frames(1)
			var feet: Vector3 = main.player.global_position
			saw_walk = saw_walk or main.actor_controller.strolling()
			var support: Vector3 = ramp.surface_point(feet)
			var low := minf(start.y, goal.y)
			var high := maxf(start.y, goal.y)
			saw_ramp = saw_ramp or (main.player.is_on_floor() and support.is_finite()
				and absf(support.y - feet.y) < 0.14 and feet.y > low + 0.20 and feet.y < high - 0.20)
		var actual: Vector3 = main.player.global_position
		if _flat(waypoint - actual).length() > tolerance or main.actor_controller.mode() != 0:
			_move_keys([])
			return check(false, "%s 在航点 %d/%d 受阻：当前位置 %s，目标 %s，路线 %s" % [label, index, route.size() - 1, actual, waypoint, route])
	_move_keys([])
	var stopped := await wait_for(func() -> bool: return main.actor_controller.state_id() == "ashore_idle" and main.player.is_on_floor())
	var end: Vector3 = main.player.global_position
	return check(stopped and saw_walk and saw_ramp and _flat(end - goal).length() <= 0.18 and absf(end.y - goal.y) <= 0.08,
		"%s 靠实体步行经过坡面并停稳：实际 %s，目标 %s，坡面=%s" % [label, end, goal, saw_ramp])

func _run() -> void:
	if not check(str(ProjectSettings.get_setting("application/config/custom_user_dir_name", "")).begins_with("sea-verification/"), "隔离用户数据"):
		_finish()
		return
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	await frames(12)
	var facility := main.get_node_or_null(ZONE) as Node3D
	if not check(facility != null and is_instance_valid(main.coffehouse_gameplay), "主场景绑定咖啡屋"):
		_finish()
		return
	var state := root.get_node("GameState")
	var landing := facility.landing_point("main") as Node3D
	if not check(not main.get("_title_active") and not main.room_service.inside and landing != null
			and facility.ground_space != null, "新开局在室外，咖啡屋泊位与导航齐备"):
		_finish()
		return
	var park := landing.get_node_or_null("BoatPark") as Marker3D
	if not check(park != null, "主泊位有停船挂点"):
		_finish()
		return
	# 只布置初始船位。由实际 E 交接上岸，不注入玩家位置或朝向。
	main.boat.place_at(park.global_position, park.global_rotation.y)
	if not check(await wait_for(func() -> bool: return main._near_action().get("node") == landing),
			"靠泊后 E 仲裁选中真实上岸点"):
		_finish()
		return
	await tap(KEY_E)
	var dock := landing.global_position
	if not check(await wait_for(func() -> bool: return main.actor_controller.state_id() == "ashore_idle" and main.player.is_on_floor())
			and state.current_zone == facility.zone_id and main.player.global_position.distance_to(dock) <= 0.12,
			"E 真实上岸并停在低位踏台"):
		_finish()
		return
	var barista := facility.get_node_or_null("BaristaStand/Barista") as Character
	var talk := facility.get_node_or_null("BaristaStand/TalkInteraction") as Interactable
	if not check(barista != null and talk != null, "复用闲置站立咖啡师"):
		_finish()
		return
	var barista_start := barista.global_transform
	var registered: Dictionary = main.npc_service.to_dict()
	check(Catalog.ids().size() == 7 and not registered.graph.met.has(Gameplay.BARISTA_ID), "咖啡师不进入居民目录或快照")
	var all_spots: Array[Node] = []
	for spot in get_nodes_in_group("interactable"):
		if facility.is_ancestor_of(spot) and spot.get_meta("coffehouse_action", false): all_spots.append(spot)
	check(all_spots.size() == 5, "仅四凳加咖啡师有咖啡玩法入口")
	for i in Gameplay.STOOLS.size():
		var path: String = "Visual/Furnishings/" + Gameplay.STOOLS[i]
		var seat := facility.get_node_or_null(path + "/Seat") as Marker3D
		var stand := facility.get_node_or_null(path + "/Stand") as Marker3D
		var spot := facility.get_node_or_null(path + "/SeatInteraction") as Interactable
		if not check(seat != null and stand != null and spot != null, path + " 独立锚点与交互"):
			continue
		if not await walk_trip(facility, dock, stand.global_position, path + " 去程"):
			_finish()
			return
		check(state.current_zone == facility.zone_id and main.player.is_on_floor(), path + " 站位有实体承托")
		check(not talk.can_interact() and not main.hud.dialogue.panel.visible, path + " 站立时不开放交谈")
		check(await wait_for(func() -> bool: return main.interactor.candidates().has(spot)), path + " 实际近距传感器发现座位")
		# 来时的朝向由真实移动决定。若多个目标都够得着，用正式 Q 选择，不直接改焦点。
		for attempt in Gameplay.STOOLS.size():
			if main._near_action().get("node") == spot:
				break
			await tap(KEY_Q)
		var correct_prompt := await wait_for(func() -> bool:
			return main._near_action().get("node") == spot and main.prompt.visible and main.prompt.shortcut.begins_with("坐下"))
		check(correct_prompt, path + " E 提示锁定正确坐点")
		var approach: Vector3 = main.player.global_position
		if i == 0:
			key(KEY_E, true, true)
			await frames(8)
			key(KEY_E, true, true, true)
			await frames(4)
			check(Input.is_action_pressed("interact") and not main.hud.dialogue.panel.visible, "同一次 E 长按及 echo 不进入对话")
			key(KEY_E, false, true)
			await frames()
		elif i == 2:
			await click_button(main.hover._near_icon, "坐下使用既有世界交互图标")
		else:
			await tap(KEY_E)
		var controller = main.actor_controller
		if not check(controller.bar_seat() == seat, path + " 坐在对应的独立凳面"):
			_finish()
			return
		var seated_at: Vector3 = main.player.global_position
		check(seated_at.distance_to(seat.global_position) < 0.07 and main.player.global_basis.z.dot(seat.global_basis.z) > 0.998, path + " 朝向吧台且贴近坐垫")
		check(main.player.animation_state() == "bar_seated" and main.player.left_leg.rotation.x < -1.0 and main.player.collision_mask == 0 and main.player.collision_layer == 0, path + " 屈膝坐姿且禁用站立碰撞")
		var capsule := main.player.get_node("BodyCollision") as CollisionShape3D
		var fit := PhysicsShapeQueryParameters3D.new()
		fit.shape = capsule.shape
		fit.transform = capsule.global_transform
		fit.collision_mask = Motor.SCENE_GROUND_LAYER
		check(capsule.get_world_3d().direct_space_state.intersect_shape(fit, 1).is_empty(), path + " 坐姿胶囊没有与座位实体重叠")
		check(not main.input_blocked() and not controller.transfer_berth(false), path + " 就座非模态且不上船")
		await tap(KEY_ALT)
		await tap(KEY_K)
		check(not main.quick_tools.is_open() and not main.building_controller.active, path + " 坐姿不切换工具")
		check(seated_at.distance_to(main.player.global_position) < 0.005 and main.prompt.shortcut.contains("交谈"), path + " 坐姿固定并优先交谈")
		if i == 0:
			var failed_load: Dictionary = main.load_game(MISSING_SLOT)
			check(not failed_load.ok and controller.bar_seat() == seat, "失败读档不清坐姿")
		if i == 1:
			await tap(KEY_Q)
			check(main.prompt.shortcut.begins_with("起身"), "未对话时 Q 可以选择起身")
			await tap(KEY_Q)
		if i == 2:
			await click_button(main.hover._near_icon, "点击近距图标与咖啡师交谈")
		else:
			await tap(KEY_E)
		var talked := await wait_for(func() -> bool:
			return main.coffehouse_gameplay.is_talking() and main.hud.dialogue.panel.is_visible_in_tree())
		check(talked and main.hud.dialogue.speaker_label.text.contains("咖啡师") and controller.bar_seat() == seat,
			path + " 交谈打开既有面板且仍就座")
		if i == 1:
			key(KEY_RIGHT, true, true)
			await frames()
			check(main.input_blocked() and controller.bar_seat() == seat, "对话中方向键不触发起身")
		if i == 3:
			var saved: Dictionary = main.save_game(SLOT, true)
			var doc: Dictionary = Save.read(SLOT)
			var p: Array = doc.get("snapshot", {}).get("game", {}).get("player", [])
			check(saved.ok and p.size() == 3 and Vector3(p[0], p[1], p[2]).distance_to(stand.global_position) < 0.04, "坐姿存档落在安全站点")
			check(controller.bar_seat() == seat and seated_at.distance_to(main.player.global_position) < 0.005, "保存不改变实时坐姿")
			check(main.load_game(SLOT).ok, "经正式读取恢复站姿")
			await frames(8)
			check(not main.hud.dialogue.panel.visible and not main.coffehouse_gameplay.is_talking(), "实际恢复关闭本地对话")
		else:
			if i == 2:
				await click_button(main.hud.dialogue.close_button, "点击实际对话关闭按钮")
			else:
				await tap(KEY_E)
			check(not main.hud.dialogue.panel.visible and main.prompt.shortcut.begins_with("起身"), path + " 结束后选中起身而不重开")
			if i == 1:
				check(controller.bar_seat() == seat and Input.is_action_pressed("move_right"), "对话期间按住的方向键不会在关闭时触发起身")
				key(KEY_RIGHT, false, true)
				await frames()
			if i == 0:
				var blocker := StaticBody3D.new()
				blocker.collision_layer = Motor.SCENE_GROUND_LAYER
				var box := BoxShape3D.new()
				# 同时覆盖指定 Stand 和真实来路脚点；后者也是合法的起身回退点。
				var separation := (stand.global_position - approach).abs()
				box.size = Vector3(separation.x + 0.40, 0.80, separation.z + 0.40)
				var shape := CollisionShape3D.new()
				shape.shape = box
				blocker.add_child(shape)
				facility.add_child(blocker)
				blocker.global_position = (stand.global_position + approach) * 0.5 + Vector3.UP * 0.50
				await frames()
				await tap(KEY_E)
				check(controller.bar_seat() == seat and main.player.collision_mask == 0, "全部起身脚点被堵时保持坐姿且不启用碰撞")
				check(not main.save_game(BLOCKED_SLOT, true).ok and not FileAccess.file_exists(BLOCKED_SLOT), "没有安全站位时不写入坐垫上的位置")
				blocker.queue_free()
				await frames()
			if i == 1:
				await tap(KEY_RIGHT, true)
			elif i == 2:
				await click_button(main.hover._near_icon, "点击近距图标起身")
			else:
				await tap(KEY_E)
			await frames(4)
		check(not controller.is_bar_seated() and main.player.animation_state() == "idle" and not talk.can_interact() and not main.hud.dialogue.panel.visible, path + " 起身清理对话和坐姿")
		if not check(main.player.collision_mask != 0 and main.player.is_on_floor()
				and main.player.global_position.distance_to(stand.global_position) < 0.05, path + " 恢复实体步行和站点支撑"):
			_finish()
			return
		if not await walk_trip(facility, stand.global_position, dock, path + " 返程"):
			_finish()
			return
	check(barista.global_transform.is_equal_approx(barista_start) and barista.animation_state() == "idle", "咖啡师始终原位站立")
	check(main.npc_service.to_dict() == registered, "四次对话不写居民关系")
	check(await wait_for(func() -> bool: return main._near_action().get("kind") == "boat_board"), "走回低踏台可用 E 返船")
	await tap(KEY_E)
	check(await wait_for(func() -> bool: return main.actor_controller.state_id() == "boat_idle"), "真实 E 返船")
	_finish()

func _finish() -> void:
	for code: Key in held.keys():
		key(code, false, true)
	print("[coffehouse-gameplay] %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
