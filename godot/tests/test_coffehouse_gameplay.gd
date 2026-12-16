extends SceneTree

const Catalog = preload("res://src/npc/npc_catalog.gd")
const Gameplay = preload("res://src/interaction/coffehouse_gameplay.gd")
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

func set_barista_world(hour: float, weather := "clear") -> void:
	main.world_clock.paused = true
	main.world_clock.seconds = hour * 3600.0
	main.weather_service.set_weather(weather)

func wait_dialogue(page: String, phase: String) -> bool:
	var matches := func() -> bool:
		var state: Dictionary = main.coffehouse_gameplay.dialogue_snapshot()
		return state.get("phase") == phase and state.get("page", {}).get("id") == page
	return await wait_for(matches, 220)

func verify_barista_work(facility: Node3D, body: Barista) -> void:
	var footing := Footing.new()
	for shift: Array in [[8.0, "prep"], [13.0, "cups"], [20.0, "closing"]]:
		set_barista_world(shift[0])
		var seen_step := false
		var safe_path := true
		var worked := false
		var max_step := 0.0
		# A rendered frame can group several motor steps. Sample each physics tick.
		var previous := body.position
		for i in 720:
			await physics_frame
			var current := body.position
			var motion := _flat(current - previous).length()
			previous = current
			max_step = maxf(max_step, motion)
			seen_step = seen_step or (motion > 0.001 and body.animation_state() == "walking")
			if motion > 0.001:
				safe_path = safe_path and body.ground_contact and current.x >= -0.02 and current.x <= 0.47 and absf(current.z) < 0.02
			if body.animation_state() == Barista.WORK_POSE[shift[1]] and seen_step:
				worked = true
				break
		check(worked and body.position.x >= 0.39 and footing.safe_feet(body, body.global_position, 0.08, 0.08).is_finite(),
			"%s 到实际工作点播放独立动作（%s / %s）" % [shift[1], body.position, body.behavior_snapshot()])
		check(seen_step and safe_path and max_step < 0.024, "%s 使用实体步行而非重设坐标（最大步幅 %.4f m）" % [shift[1], max_step])
		check(await wait_for(func() -> bool: return body.behavior_snapshot().state == "idle" and body.position.x < 0.035, 340),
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
	block.global_position = (body.get_parent() as Node3D).to_global(Vector3(0.36, 0.43, 0.0))
	var blocked := await wait_for(func() -> bool: return body.behavior_snapshot().state == "blocked", 620)
	check(blocked and body.position.x < 0.17 and body.action_playback().is_empty(), "咖啡师遇堵原地停步，不穿障碍、不空播工作动作")
	block.queue_free()
	check(await wait_for(func() -> bool: return body.behavior_snapshot().state == "idle" and body.position.x < 0.035, 285),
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
	var barista := facility.get_node_or_null("BaristaStand/Barista") as Barista
	var talk := facility.get_node_or_null("BaristaStand/TalkInteraction") as Interactable
	if not check(barista != null and talk != null, "正式设施实例化阿汐和动态交互点"):
		_finish()
		return
	check(barista.npc_id == Gameplay.BARISTA_ID and talk.id == barista.npc_id and barista.display_name == "阿汐"
		and talk.label == "阿汐 · 咖啡师", "模型和交互标签共用稳定身份及显示名")
	var registered: Dictionary = main.npc_service.to_dict()
	check(Catalog.ids().size() == 7 and not registered.graph.met.has(Gameplay.BARISTA_ID), "咖啡师不进入居民目录或快照")
	var all_spots: Array[Node] = []
	for spot in get_nodes_in_group("interactable"):
		if facility.is_ancestor_of(spot) and spot.get_meta("coffehouse_action", false): all_spots.append(spot)
	check(all_spots.size() == 5, "仅四凳加咖啡师有咖啡玩法入口")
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
				check(not game.is_talking() and not dialogue.panel.visible, "设施隐藏立即清理对白")
				facility.show()
				await frames(10)
				check(not game.is_talking() and not dialogue.panel.visible and controller.bar_seat() == seat, "重显不复活旧对白，不强制起身")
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
	check(barista.behavior_snapshot().state in ["idle", "to_work", "turning_to_work", "working", "returning"]
		and barista.position.x >= -0.02 and barista.position.x <= 0.47 and absf(barista.position.z) < 0.02,
		"无人时继续吧台工作，不离开自己的通道")
	check(main.npc_service.to_dict() == registered, "四次对话不写原居民关系")
	check(await wait_for(func() -> bool: return main._near_action().get("kind") == "boat_board"), "走回低踏台可用 E 返船")
	await tap(KEY_E)
	check(await wait_for(func() -> bool: return main.actor_controller.state_id() == "boat_idle"), "真实 E 返船")
	_finish()

func _finish() -> void:
	for code: Key in held.keys():
		key(code, false, true)
	print("[coffehouse-gameplay] %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
