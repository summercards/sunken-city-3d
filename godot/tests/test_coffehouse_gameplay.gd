extends SceneTree

const Catalog = preload("res://src/npc/npc_catalog.gd")
const Gameplay = preload("res://src/interaction/coffehouse_gameplay.gd")
const NpcActor = preload("res://src/npc/npc_actor.gd")
const Barista = preload("res://src/npc/coffehouse_barista.gd")
const Footing = preload("res://src/navigation/berth_transfer.gd")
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
		var map: RID = ground._map
		var a := NavigationServer3D.map_get_closest_point(map, actual_start)
		var b := NavigationServer3D.map_get_closest_point(map, goal)
		var path := NavigationServer3D.map_get_path(map, a, b, true, 1)
		printerr("[cafe-route] endpoint gaps=", a.distance_to(actual_start), ", ", b.distance_to(goal),
			" local endpoints=", site.to_local(a), " → ", site.to_local(b),
			" last reachable=", site.to_local(path[-1]) if not path.is_empty() else Vector3.INF)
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

func _visual_height(actor: Node3D) -> float:
	var lo := INF
	var hi := -INF
	for node in actor.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		lo = minf(lo, box.position.y)
		hi = maxf(hi, box.end.y)
	return hi - lo if hi > lo else 0.0

func set_barista_world(hour: float, weather := "clear") -> void:
	main.world_clock.paused = true
	main.world_clock.seconds = hour * 3600.0
	main.weather_service.set_weather(weather)

func wait_dialogue(page: String, phase: String) -> bool:
	var matches := func() -> bool:
		var state: Dictionary = main.coffehouse_gameplay.dialogue_snapshot()
		return state.get("phase") == phase and state.get("page", {}).get("id") == page
	return await wait_for(matches, 220)

func verify_npc_ownership(facility: Node3D, barista: Barista) -> void:
	var presenter: Node3D = main.npc_world_presenter
	var ids: Array = Catalog.ids().duplicate()
	ids.append(Barista.ID)
	ids.append(preload("res://src/npc/npc_world_presenter.gd").GARDENER_ID)
	var found := 0
	for node in main.find_children("*", "CharacterBody3D", true, false):
		if node is NpcActor:
			found += 1
			check(node.get_parent() == presenter and ids.has(node.npc_id) and presenter.actor(node.npc_id) == node
				and node.global_basis.get_scale().is_equal_approx(Vector3.ONE)
				and node.get_node("BodyCollision").global_basis.get_scale().is_equal_approx(Vector3.ONE),
				"%s 由 NPC 系统统一持有，人物与胶囊为世界单位尺度" % node.display_name)
	check(found == ids.size(), "场景树包含七名居民、咖啡师和园丁，人数与登记一致")
	var marker := facility.get_node("BaristaStand") as Marker3D
	presenter.set_barista_station(null)
	check(not barista.visible and presenter.actor(Barista.ID) == barista, "解绑岗位仍保留 NPC 实例")
	presenter.set_barista_station(marker)
	var original := marker.transform
	var pose := barista.global_transform
	marker.position += Vector3(0.2, 0.3, 0.4)
	marker.rotate_y(0.5)
	marker.scale *= 1.8
	check(barista.global_transform.is_equal_approx(pose), "改动站点位置、旋转、缩放不会拖动或拉伸店员")
	marker.transform = original
	facility.remove_child(marker)
	check(is_instance_valid(barista) and barista.is_inside_tree() and not barista.visible,
		"撤下站点时 NPC 留在系统内并暂停工作")
	facility.add_child(marker)
	check(presenter.actor(Barista.ID) == barista and barista.is_visible_in_tree()
		and barista.global_position.is_equal_approx(marker.global_position),
		"站点重新入场时复用同一角色，并按实摆位置落脚")

func verify_barista_work(facility: Node3D, body: Barista) -> void:
	var footing := Footing.new()
	var marker := facility.get_node("BaristaStand") as Marker3D
	for shift: Array in [[8.0, "prep"], [13.0, "cups"], [20.0, "closing"]]:
		set_barista_world(shift[0])
		var seen_step := false
		var safe_path := true
		var worked := false
		var max_step := 0.0
		# A rendered frame can group several motor steps. Sample each physics tick.
		var previous := body.global_position
		for i in 720:
			await physics_frame
			var current := marker.to_local(body.global_position)
			var motion := _flat(body.global_position - previous).length()
			previous = body.global_position
			max_step = maxf(max_step, motion)
			seen_step = seen_step or (motion > 0.001 and body.animation_state() == "walking")
			if motion > 0.001:
				safe_path = safe_path and body.ground_contact and current.x >= -0.02 and current.x <= 0.47 and absf(current.z) < 0.02
			if body.animation_state() == Barista.WORK_POSE[shift[1]] and seen_step:
				worked = true
				break
		check(worked and marker.to_local(body.global_position).x >= 0.39 and footing.safe_feet(body, body.global_position, 0.08, 0.08).is_finite(),
			"%s 到实际工作点播放独立动作（%s / %s）" % [shift[1], marker.to_local(body.global_position), body.behavior_snapshot()])
		check(seen_step and safe_path and max_step <= Barista.WALK_SPEED / Engine.physics_ticks_per_second + 0.001, "%s 使用实体步行而非重设坐标（最大步幅 %.4f m）" % [shift[1], max_step])
		check(await wait_for(func() -> bool: return body.behavior_snapshot().state == "idle" and marker.to_local(body.global_position).x < 0.035, 340),
			"%s 工作完成后走回站位" % shift[1])
	# A raised temporary obstruction blocks the real capsule, not the deck support.
	var block := StaticBody3D.new()
	block.collision_layer = Motor.SCENE_GROUND_LAYER
	var box := BoxShape3D.new()
	box.size = Vector3(0.08, 0.5, 0.20)
	var shape := CollisionShape3D.new()
	shape.shape = box
	block.add_child(shape)
	facility.add_child(block)
	block.global_position = marker.to_global(Vector3(0.36, 0.43, 0.0))
	var blocked := await wait_for(func() -> bool: return body.behavior_snapshot().state == "blocked", 620)
	check(blocked and marker.to_local(body.global_position).x < 0.17 and body.action_playback().is_empty(), "咖啡师遇堵原地停步，不穿障碍、不空播工作动作")
	block.queue_free()
	check(await wait_for(func() -> bool: return body.behavior_snapshot().state == "idle" and marker.to_local(body.global_position).x < 0.035, 285),
		"让开通路后返回服务站位")
	check(body.collision_layer == 0 and body.collision_mask == (Motor.SCENE_GROUND_LAYER | Motor.DECOR_LAYER),
		"店员使用场景地面与陈设实体承托但不挡玩家")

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
	var barista := main.npc_world_presenter.actor(Barista.ID) as Barista
	var talk := barista.get_node_or_null("TalkInteraction") as Interactable if barista != null else null
	if not check(barista != null and talk != null, "NPC 系统提供阿汐与交谈热区"):
		_finish()
		return
	verify_npc_ownership(facility, barista)
	check(barista.npc_id == Gameplay.BARISTA_ID and talk.id == barista.npc_id and barista.display_name == "阿汐"
		and talk.label == "阿汐 · 咖啡师", "模型和交互标签共用稳定身份及显示名")
	var registered: Dictionary = main.npc_service.to_dict()
	check(Catalog.ids().size() == 7 and not registered.graph.met.has(Gameplay.BARISTA_ID), "咖啡师不进入居民目录或快照")
	var all_spots: Array[Node] = []
	for spot in get_nodes_in_group("interactable"):
		if spot.get_meta("coffehouse_action", false): all_spots.append(spot)
	check(talk.interaction_trigger().global_basis.get_scale().is_equal_approx(Vector3.ONE), "交谈热区使用 NPC 尺度")
	check(all_spots.size() == 5, "仅四凳加咖啡师有咖啡玩法入口")
	# 用户在 Main 手摆中把咖啡屋放大（当前 1.435）；阿汐是人物，不是建筑，
	# 世界尺寸应与玩家一致，不能被设施父级缩放一起放大。
	var barista_scale: Vector3 = (barista as Node3D).global_transform.basis.get_scale()
	var player_scale: Vector3 = (main.player as Node3D).global_transform.basis.get_scale()
	var barista_height := _visual_height(barista)
	check(barista_scale.is_equal_approx(Vector3.ONE) and player_scale.is_equal_approx(Vector3.ONE)
		and barista_height > 1.7 and barista_height < 2.3,
		"阿汐世界缩放为 1.0 且与玩家同尺度（缩放 %s，身高 %.3f m）" % [barista_scale, barista_height])
	check(facility.get_node_or_null("Visual/Structure/pergola_canopy_018") == null,
		"按用户要求移除的顶部布幔不在正式咖啡屋")
	await verify_barista_work(facility, barista)
	var game = main.coffehouse_gameplay
	var dialogue = main.hud.dialogue
	var stale_option: Dictionary = {}
	for i in Gameplay.STOOLS.size():
		set_barista_world([8.0, 20.0, 13.0, 17.0][i], "rain" if i == 2 else "clear")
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
		check(seated_at.distance_to(main.player.global_position) < 0.005 and main.prompt.shortcut.contains("与阿汐交谈"), path + " 坐姿固定、提示显示店员姓名")
		var facing := func() -> bool:
			var direction := _flat(seat.global_position - barista.global_position).normalized()
			return _flat(barista.global_basis.z).normalized().dot(direction) > 0.99
		check(await wait_for(facing, 65) and barista.behavior_snapshot().state == "greeting", path + " 入座后停止工作并朝向该座位")
		check(talk.focus_position().is_equal_approx(barista.global_position + talk.focus_offset), path + " 对话锚点跟随角色")
		var barista_at_seating := barista.global_position
		if i == 0:
			var failed_load: Dictionary = main.load_game(MISSING_SLOT)
			check(not failed_load.ok and controller.bar_seat() == seat, "失败读档不清坐姿")
		if i == 1:
			await tap(KEY_Q)
			check(main.prompt.shortcut.begins_with("起身"), "未对话时 Q 可以选择起身")
			await tap(KEY_Q)
		if i == 0:
			key(KEY_E, true, true)
			await frames(4)
			key(KEY_E, true, true) # A duplicated press without echo must also be ignored.
			key(KEY_E, true, true, true)
			check(await wait_dialogue("hello", "WAIT_INPUT"), "开聊的按键持续按住仍只停在欢迎页")
			key(KEY_E, false, true)
			await frames()
		elif i == 2:
			await click_button(main.hover._near_icon, "点击近距图标与阿汐交谈")
		else:
			await tap(KEY_E)
		var talked := await wait_dialogue("hello", "WAIT_INPUT")
		check(talked and dialogue.panel.is_visible_in_tree() and dialogue.speaker_label.text.contains("阿汐") and controller.bar_seat() == seat,
			path + " 正式对白显示名字且仍就座")
		var greeting: String = dialogue.line_label.text
		if i == 0: check(greeting.contains("豆子") and greeting.contains("阿汐"), "初见说出名字及早间豆子")
		if i == 1: check(greeting.begins_with("又见面了"), "同一游戏日完成交谈后再次来坐会被认出")
		if i == 2:
			check(greeting.contains("雨"), "雨天开场有专门问候")
			set_barista_world(20.0, "clear") # Changes now must not replace the current session's context.
		await tap(KEY_E)
		var show_available: bool = i > 0
		if not check(await wait_dialogue("topics", "WAIT_CHOICE") and dialogue.choice_buttons.size() == (5 if show_available else 4)
			and (not show_available or dialogue.choice_buttons[4].text.contains("听声辨船")), path + " 四个原话题不变，再访多一场听声辨船"):
			_finish()
			return
		var coffee_payload: Dictionary = dialogue.choice_buttons[1].get_meta("npc_payload")
		if i == 0:
			# Clicking the paper invokes 'advance', not a topic.
			var press := InputEventMouseButton.new()
			press.button_index = MOUSE_BUTTON_LEFT
			press.position = (dialogue.panel as Control).get_global_rect().position + Vector2(10, 10)
			press.pressed = true
			root.push_input(press, true)
			press = press.duplicate() as InputEventMouseButton
			press.pressed = false
			root.push_input(press, true)
			await frames()
			check(game.dialogue_snapshot().phase == "WAIT_CHOICE", "点击台词纸不会替玩家选择话题")
			stale_option = coffee_payload.duplicate(true)
			await tap(KEY_E)
			check(await wait_dialogue("ferry", "WAIT_INPUT") and dialogue.line_label.text.contains("修理学徒"), "键盘进入渡船来历分支")
			await tap(KEY_E)
			check(await wait_dialogue("ferry_end", "WAIT_INPUT") and dialogue.line_label.text.contains("吧台"), "渡船分支有后续身世页")
		elif i == 1:
			dialogue.conversation_option.emit(Gameplay.CHOICE_ACTION, stale_option)
			await frames()
			check(game.dialogue_snapshot().phase == "WAIT_CHOICE", "上一段对话的旧按钮无效")
			await tap(KEY_DOWN)
			check(root.gui_get_focus_owner() == dialogue.choice_buttons[1], "方向键确实切换到咖啡话题")
			await tap(KEY_E)
			check(await wait_dialogue("beans", "WAIT_INPUT") and dialogue.line_label.text.contains("末班渡船"), "晚间咖啡话题为收台版")
			key(KEY_RIGHT, true, true)
			await frames()
			check(main.input_blocked() and controller.bar_seat() == seat, "对话中方向键不触发起身")
		elif i == 2:
			await click_button(dialogue.choice_buttons[2], "点击真实海风话题按钮")
			check(await wait_dialogue("tide", "WAIT_INPUT") and dialogue.line_label.text.contains("遇上雨"), "天气切换后仍用开聊时的雨天内容")
		else:
			await click_button(dialogue.choice_buttons[3], "点击就坐一会儿")
			check(await wait_dialogue("quiet", "WAIT_INPUT") and dialogue.line_label.text.contains("不用找话说"), "可以选择安静坐着")
		check(barista.global_position.is_equal_approx(barista_at_seating) and barista.behavior_snapshot().state == "talking"
			and barista.action_playback().is_empty() and facing.call(), path + " 聊天期间不走动或重启工作")
		if i == 3:
			var branch: Dictionary = game.dialogue_snapshot()
			check(not main.load_game(MISSING_SLOT).ok and game.dialogue_snapshot() == branch and controller.bar_seat() == seat,
				"不存在的槽位不会中断当前分支")
			var saved: Dictionary = main.save_game(SLOT, true)
			var doc: Dictionary = Save.read(SLOT)
			var snapshot: Dictionary = doc.get("snapshot", {})
			var p: Array = snapshot.get("game", {}).get("player", [])
			check(saved.ok and p.size() == 3 and Vector3(p[0], p[1], p[2]).distance_to(stand.global_position) < 0.04, "坐姿存档落在安全站点")
			check(controller.bar_seat() == seat and seated_at.distance_to(main.player.global_position) < 0.005 and game.dialogue_snapshot() == branch,
				"保存不改变实时坐姿或对白分支")
			check(not JSON.stringify(snapshot).contains(Gameplay.BARISTA_ID), "原 v4 快照不记录咖啡师工作、关系或会话")
			check(snapshot.cafe.next_story == 1, "只有完整听过的故事推进进度，其他话题不跳篇")
			set_barista_world(8.0)
			check(main.load_game(SLOT).ok, "经正式读取恢复站姿")
			await frames(8)
			check(not dialogue.panel.visible and not game.is_talking() and barista.behavior_snapshot().shift == "closing",
				"实际恢复关闭本地对话，并按存档日程重算工作")
		else:
			if i == 2:
				await click_button(dialogue.close_button, "点击实际对话关闭按钮")
			else:
				await tap(KEY_E)
			check(not dialogue.panel.visible and main.prompt.shortcut.begins_with("起身"), path + " 结束后选中起身而不重开")
			if i == 2:
				await tap(KEY_Q)
				await tap(KEY_E)
				check(await wait_dialogue("hello", "WAIT_INPUT"), "同一座位可以重新交谈")
				await tap(KEY_ESCAPE)
				check(not game.is_talking() and controller.bar_seat() == seat, "ESC 只关闭对白，不让玩家起身或打开菜单")
				await tap(KEY_Q)
				await tap(KEY_E)
				check(await wait_dialogue("hello", "WAIT_INPUT"), "隐藏验证前的实际对话已开启")
				facility.hide()
				await frames()
				check(not game.is_talking() and not dialogue.panel.visible and not barista.is_visible_in_tree(), "设施隐藏暂停岗位并清理对白")
				facility.show()
				await frames(10)
				check(not game.is_talking() and not dialogue.panel.visible and barista.is_visible_in_tree() and controller.bar_seat() == seat, "重显不复活旧对白，不强制起身")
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
	var lane := (facility.get_node("BaristaStand") as Marker3D).to_local(barista.global_position)
	check(barista.behavior_snapshot().state in ["idle", "to_work", "turning_to_work", "working", "returning"]
		and lane.x >= -0.02 and lane.x <= 0.47 and absf(lane.z) < 0.02,
		"无人时继续吧台工作，不离开自己的通道")
	check(main.npc_service.to_dict() == registered, "四次对话不写原居民关系")
	check(await wait_for(func() -> bool: return main._near_action().get("kind") == "boat_board"), "走回低踏台可用 E 返船")
	await tap(KEY_E)
	check(await wait_for(func() -> bool: return main.actor_controller.state_id() == "boat_idle"), "真实 E 返船")
	await verify_seat_approaches()
	await verify_evening()
	_finish()

func place_at_counter(point: Vector3) -> void:
	main.actor_controller.restore_pose({"mode": 0, "player": [point.x, point.y + 0.01, point.z]})
	await frames(6)
	main.interactor.refresh_now()

## 四次完整往返后再单独布置边界位置，以便精确复现松键帧、相邻座位和板缝。
func verify_seat_approaches() -> void:
	var spots: Array = main.coffehouse_gameplay._seats
	var ctrl = main.actor_controller
	if not check(spots.size() == 4, "四个座位均可独立选择"): return
	for spot in spots:
		await place_at_counter(spot.stand_marker.global_position)
		_move_keys([KEY_W])
		await frames(4)
		_move_keys([])
		check(ctrl.walking() and main._near_action().get("node") == spot, spot.id + " 收步时能选中")
		key(KEY_E, true, true)
		key(KEY_E, false, true)
		await frames(5)
		check(ctrl.bar_seat() == spot.seat_marker and not main.hud.dialogue.panel.visible,
			spot.id + " 松键同帧按 E 一次即坐下")
		ctrl.stand_from_bar()

	var first: Vector3 = spots.front().stand_marker.global_position
	var last: Vector3 = spots.back().stand_marker.global_position
	for i in 3:
		await place_at_counter(first.lerp(last, (i + 0.5) / 3.0))
		var pair := [spots[i], spots[i + 1]]
		var initial: Node3D = main._near_action().get("node")
		check(main._boat_shortcut_text().contains("Q 切换座位"), "双席可选时提示 Q 切换")
		await tap(KEY_Q)
		var other: Node3D = main._near_action().get("node")
		check(initial in pair and other in pair and initial != other, "第 %d 处间隙能用 Q 切换两侧座位" % (i + 1))
		await tap(KEY_E)
		check(other in pair and ctrl.bar_seat() == other.seat_marker, "从间隙坐到所选凳面")
		ctrl.stand_from_bar()

	# 只堵通向第一席的路，角色和两处 Stand 本身都有净空。
	var gap := first.lerp(last, 0.16)
	await place_at_counter(gap)
	var blocker := StaticBody3D.new()
	blocker.collision_layer = Motor.SCENE_GROUND_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.08, 0.8, 0.08)
	shape.shape = box
	blocker.add_child(shape)
	main.add_child(blocker)
	blocker.global_position = first.lerp(gap, 0.5) + Vector3.UP * 0.5
	await frames()
	check(not spots[0].can_interact() and main.coffehouse_gameplay.approach_seat(main.interactor) == spots[1],
		"近席通路受阻时不穿障碍，仍可选另一席")
	blocker.queue_free()
	await frames()

	# 每个座间距等分 16 份，覆盖实摆甲板的三条低接缝，沿整排不得出现交互空档。
	var missed: Array[int] = []
	for sample in range(-3, 49):
		main.player.global_position = first.lerp(last, sample / 48.0) + Vector3.UP * 0.01
		if main.coffehouse_gameplay.approach_seat(main.interactor) == null:
			missed.append(sample)
	check(missed.is_empty(), "沿吧台站位连续可坐，遗漏采样点 %s" % [missed])
	main.player.global_position = first + Vector3.UP * 0.6
	check(not spots.front().can_interact(), "悬空不能坐下")
	await place_at_counter(first)
	check(main._boat_shortcut_text() == "坐下 · 吧台座位", "只有一席时不提示换座")
	var journey: Dictionary = main.journey.to_dict()
	main.journey.begin_new_journey()
	check(not spots.front().can_interact() and main._land_reach_reason(spots.front()) == main.journey.lock_reason("coffeehouse"),
		"未解锁时说明来信条件，不能入座")
	main.journey.from_dict(journey)
	_move_keys([KEY_W])
	await frames(4)
	await tap(KEY_E, true)
	await frames(6)
	check(ctrl.bar_seat() == spots.front().seat_marker, "按住移动键入座不会立即弹起")
	_move_keys([])
	await frames(3)
	await tap(KEY_S, true)
	check(not ctrl.is_bar_seated() and main.player.is_on_floor(), "松开后重新按方向键可安全起身")

	# 录像中第一席斜向靠近时，脚下采样会依次落在板面、倒角和缝底。
	var site := main.get_node(ZONE) as Node3D
	var cam := main.cam as Camera3D
	cam.suspend_follow()
	cam.set_process(false)
	cam.global_position = site.to_global(site.to_local(first) + Vector3(2.1, 2.0, 3.8))
	cam.look_at(first, Vector3.UP)
	var start := first + site.global_basis.z.normalized() * 0.8
	await place_at_counter(start)
	_move_keys([KEY_W])
	missed.clear()
	for tick in 24:
		await frames(1)
		if main._near_action().get("node") != spots.front(): missed.append(tick)
	_move_keys([])
	check(main.player.global_position.distance_to(start) > 0.6 and missed.is_empty(),
		"斜向走过板缝不丢座位，遗漏物理帧 %s" % [missed])

func verify_evening() -> void:
	var cafe = main.coffehouse_gameplay
	var ctrl = main.actor_controller
	var barista: Barista = main.npc_world_presenter.actor(Barista.ID)
	var spot: Node3D = cafe._seats[1]
	var first: Vector3 = spot.stand_marker.global_position
	var shop: Node3D = cafe.get_node("EveningLights/Counter")
	var landing: Node3D = cafe.get_node("EveningLights/Landing")
	var fixtures: Node3D = cafe.get_node("EveningLights/ShelfLamps")
	var glass: StandardMaterial3D
	for batch: MultiMeshInstance3D in fixtures.get_children():
		if batch.multimesh.instance_count == 2 and batch.material_override.emission_enabled:
			glass = batch.material_override
	if not check(glass != null, "后柜豆罐架有两盏带灯罩的暖灯"): return
	set_barista_world(5.99)
	await place_at_counter(first)
	check(not cafe.is_open() and not barista.visible and not spot.can_interact() and not shop.visible, "开店前不接客")
	set_barista_world(6.0)
	await frames()
	check(cafe.is_open() and barista.visible and spot.can_interact() and not shop.visible, "六点开店，日间不亮灯")
	check(fixtures.is_visible_in_tree() and glass.emission_energy_multiplier == 0.0, "白天保留后柜灯具但不发光")
	# 先回到晚间再取快照，避免测试倒拨时间造成渔场时钟领先。
	set_barista_world(17.5)
	await frames()
	var lamp: OmniLight3D = landing.get_child(0)
	var half := lamp.light_energy
	var dusk := glass.emission_energy_multiplier
	check(shop.visible and landing.visible and half > 0.0, "傍晚檐下和台阶渐亮")
	set_barista_world(20.9)
	await frames()
	check(is_equal_approx(lamp.light_energy, half * 2.0), "入夜后灯光达到全亮")
	check(dusk > 0.0 and is_equal_approx(glass.emission_energy_multiplier, dusk * 2.0), "后柜灯随暮色渐亮")
	var old := Save.encode(main)
	old.erase("cafe")
	var broken := old.duplicate(true)
	broken.cafe = {"next_story": -1}
	check(not Save.restore(main, broken).ok, "故事进度不能为负")
	var legacy := Save.restore(main, old)
	if not check(legacy.ok and cafe.story_progress().next_story == 0, "旧档从第一篇开始 " + legacy.reason): return
	set_barista_world(20.99)
	await place_at_counter(first)
	check(shop.visible and landing.visible and barista.visible and spot.can_interact(), "临近九点灯亮，仍能坐下")
	await tap(KEY_E)
	if not check(ctrl.is_bar_seated(), "打烊前坐下"): return
	var titles := {}
	for i in Barista.STORIES.size():
		var pages := Barista.conversation({"hour":20.0}, true, i)
		var title: String = pages[1].choices[0].text
		check(not titles.has(title) and Gameplay.DialogueRunner.validate_pages(pages).is_empty()
			and pages[2].text == Barista.STORIES[i][1] and pages[3].text == Barista.STORIES[i][2],
			"故事独立且分支可达 " + title)
		titles[title] = true
	for attempt in 3:
		if main._near_action().get("kind") == "coffee_stand": await tap(KEY_Q)
		await tap(KEY_E)
		if not check(await wait_dialogue("hello","WAIT_INPUT"),"可向阿汐听故事"): return
		await tap(KEY_E)
		if not check(await wait_dialogue("topics","WAIT_CHOICE"),"故事选项可用"): return
		var index := 1 if attempt == 2 else 0
		check(main.hud.dialogue.choice_buttons[0].text.contains(Barista.STORIES[index][0]),"显示将要听到的故事名")
		await tap(KEY_E)
		check(await wait_dialogue("ferry","WAIT_INPUT") and main.hud.dialogue.line_label.text == Barista.STORIES[index][1], "讲出选定的上半篇")
		if attempt == 0:
			await tap(KEY_ESCAPE)
			check(cafe.story_progress().next_story == 0, "中断不跳篇")
			continue
		if attempt == 2:
			set_barista_world(21.0)
			await frames()
			check(not cafe.is_open() and cafe.is_talking() and barista.visible and shop.visible, "九点停止新接待，当前对话保留灯光和店主")
			check(glass.emission_energy_multiplier > 0.0, "跨过九点仍在交谈时，后柜灯保持点亮")
		await tap(KEY_E)
		check(await wait_dialogue("ferry_end","WAIT_INPUT") and main.hud.dialogue.line_label.text == Barista.STORIES[index][2], "故事前后篇一致")
		await tap(KEY_E)
		check(not cafe.is_talking() and cafe.story_progress().next_story == index + 1, "听完才换篇")
	check(not shop.visible and landing.visible and not barista.visible and ctrl.is_bar_seated(), "故事结束熄灯，栈桥引路灯保留")
	check(glass.emission_energy_multiplier == 0.0, "打烊后后柜灯泡随店内一起熄灭")
	await tap(KEY_Q)
	check(main._near_action().get("kind") == "coffee_stand" and cafe._talk().get("blocked") == Gameplay.CLOSED, "打烊后只允许起身")
	await tap(KEY_E)
	check(not ctrl.is_bar_seated() and not spot.can_interact() and main._land_reach_reason(spot).contains("21:00")
		and main.prompt.visible and main.prompt.unavailable_hint.contains("21:00"), "闭店后不能再入座，显示营业时间")
	var saved := Save.encode(main)
	check(saved.cafe.next_story == 2 and Save.restore(main,old).ok and cafe.story_progress().next_story == 0, "旧档清空故事序号")
	check(Save.restore(main,saved).ok and cafe.story_progress().next_story == 2 and not barista.visible, "恢复故事进度和闭店状态")
	set_barista_world(6.0)
	await frames()
	check(barista.visible and cafe.is_open() and not shop.visible, "次日开门复用原店员")

func _finish() -> void:
	for code: Key in held.keys():
		key(code, false, true)
	print("[coffehouse-gameplay] %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
