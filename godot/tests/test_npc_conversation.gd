extends "res://tests/test_npc_integration.gd"
## 默认正式Main，实际走近/点击/Interactor/底部壳/功能路由；仅隔离runner执行。
var visual := false
var shots: Array[String] = []

func run() -> void:
	marker = "npc-conversation"
	visual = DisplayServer.get_name() != "headless"
	if not await boot():
		await finish(); return
	check(world.panel.dialogue_view == main.hud.dialogue, "复用HUD原底部对话框实例")
	if not landing_fixture("rooftop_ranch"):
		await finish(); return
	await frames(3)
	if not await walk_to(roof_hub(), "沿正式折返梯进入牧场"):
		await finish(); return
	if not await settle_schedules("七人日程落位", 45.0):
		await finish(); return
	for id in ["npc_ji_chen", "npc_nan_zhi", "npc_bai_shi", "npc_hua_yi", "npc_bao_he"]:
		section("交谈 " + str(id))
		await contact(id)
	for id in [Ticket.GARDENER, Ticket.CAPTAIN]:
		section("隔水喊话 " + id)
		await hail_resident(id)
	await stories()
	await persistence_and_chance()
	await cancellation()
	await layout_sizes()
	if visual: print("[npc-conversation-render] %d PNG" % shots.size())
	await finish()

func contact(id: String) -> void:
	if not await click_resident(id, true): return
	var body = world.actor(id)
	var opening: Dictionary = main.npc_service.dialogue_state()
	if not check(opening.active and opening.dialogue_id == id + "_intro" and opening.total == 3 and opening.typing,
		"初见直接开始三页介绍 " + id): return
	check(main.hud.dialogue.panel.visible and not world.panel._paper.visible
		and not main.shop_panel.is_open() and not main.npc_career_panel.is_open(), "只有底部台词，没有资料/功能面板 " + id)
	check(main.hud.dialogue.choice_buttons.is_empty(), "介绍期间不提前出现服务选项 " + id)
	var serial: int = main.npc_service.dialogue_state().session_id
	var page: int = main.npc_service.dialogue_state().index
	await key(KEY_ENTER)
	check(main.npc_service.dialogue_state().session_id == serial and main.npc_service.dialogue_state().index == page
		and not main.npc_service.dialogue_state().typing and not main.npc_service.has_talked(id),
		"首确认只补全当前句 " + id)
	await create_timer(0.3).timeout
	var to_player: Vector3 = main.player.global_position - body.global_position
	to_player.y = 0
	check(body.global_basis.z.normalized().dot(to_player.normalized()) > 0.98, "NPC朝向玩家 " + id)
	await capture(id + "-intro")
	if not await finish_dialogue(): return
	check(main.npc_service.npc_snapshot(id).runtime.last_talk_day == main.world_clock.day, "介绍读完才记忆并结算 " + id)
	var greeting: String = main.npc_service.welcome(id)
	check(main.hud.dialogue.panel.visible and not main.npc_service.dialogue_state().active
		and not greeting.is_empty() and main.hud.dialogue.line_label.text.begins_with(greeting),
		"台词结束显示本人当前功能问候 " + id)
	var choices: Array = main.hud.dialogue.choice_buttons
	var resident: Dictionary = Catalog.get_npc(id)
	check(choices.size() == 2 and choices[0].get_meta("npc_action") == ("vendor" if resident.has("shop_id") else "function")
		and choices[1].get_meta("npc_action") == "chat" and choices[1].text == "聊聊"
		and choices[0].text == resident.service_label, "无委托只列本人服务和聊聊 " + id)
	check(main.hud.dialogue.footer_buttons[0].text == "邻居小记" and main.hud.command_buttons.close.is_visible_in_tree(), "小记与关闭不挤占回应 " + id)
	await capture(id + "-choices")
	var before: Vector3 = main.player.global_position
	send(KEY_W, true, true)
	await frames(4)
	send(KEY_W, false, true)
	check(main.player.global_position.distance_to(before) < 0.05, "对话时世界输入不穿透 " + id)
	if Catalog.get_npc(id).has("shop_id"):
		await npc_press("vendor")
		check(main.shop_panel.is_open() and not world.is_modal() and not main.hud.dialogue.panel.visible,
			"选择商店后才进入独立商店 " + id)
		await capture(id + "-shop")
	else:
		await npc_press("function")
		check(main.npc_career_panel.is_open() and not world.is_modal() and not main.hud.dialogue.panel.visible,
			"选择职业后才打开功能 " + id)
	await close_modals()
	await key_resident(id)
	await close_modals()

func stories() -> void:
	await close_modals()
	# 岸上验证阿海本人的条件剧情；左楼顶的船老大没有可走通路。
	var id := "npc_ji_chen"
	var points := approach_points(id)
	if points.is_empty() or not landing_fixture(Ticket.STOPS[id].zone, points.far): return
	await frames(3)
	if not await walk_to(world.actor(id).global_position + points.near_offset, "走到剧情说话人身边"): return
	aim(world.actor(id).global_position, 13.0)
	var saved: Dictionary = main.npc_service.to_dict()
	saved.graph.affinity.npc_ji_chen = 200
	saved.graph.last_talk_day.npc_ji_chen = 1
	check(main.npc_service.from_dict(saved).ok, "有效进度前置开启剧情")
	if not await key_resident(id): return
	check(main.npc_service.dialogue_state().dialogue_id == "echo_1", "条件剧情优先于功能问候")
	await npc_press("advance")
	await capture("story-before-service")
	await key(KEY_ESCAPE)
	check(not world.is_modal() and not main.npc_service.to_dict().seen_events.has("echo_1"), "剧情中取消不提交")
	if not await key_resident(id): return
	check(main.npc_service.dialogue_state().get("dialogue_id") == "echo_1", "取消后剧情可重试")
	var captured_choice := false
	for step in 120:
		var dialogue: Dictionary = main.npc_service.dialogue_state()
		if not dialogue.active: break
		if not dialogue.typing and dialogue.page.has("choices"):
			if not captured_choice:
				await capture("story-branch")
				captured_choice = true
			if not await npc_press("choice", dialogue.page.choices[0].id): return
		else:
			if not await npc_press("advance"): return
	check(captured_choice, "剧情真实分支在右侧展示并可选择")
	check(main.hud.dialogue.choice_buttons.size() == 3 and main.hud.dialogue.choice_buttons[2].get_meta("npc_action") == "requests"
		and main.npc_service.list_events(id).any(
		func(event): return event.id == "echo_1" and event.completed),
		"剧情完成才回功能选项，事件单次提交")
	await capture("story-completed-service")
	await close_modals()

func persistence_and_chance() -> void:
	if not await click_resident("npc_bao_he", true): return
	await close_modals()
	var saved: Dictionary = main.npc_service.to_dict()
	var file := FileAccess.open("user://conversation-roundtrip.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(saved)); file.close()
	check(main.npc_service.from_dict(JSON.parse_string(FileAccess.get_file_as_string("user://conversation-roundtrip.json"))).ok,
		"旧v1结构文件往返恢复")
	check(world.open_npc("npc_bao_he").ok, "恢复后再找阿店")
	check(main.npc_service.dialogue_state().get("dialogue_id", "") != "npc_bao_he_intro", "读档不重播已听完的初见")
	await close_modals()
	var daily := 0
	var greeting := 0
	var daily_day := 0
	var greeting_day := 0
	for day in range(2, 22):
		main.world_clock.day = day
		var result: Dictionary = main.npc_service.start_conversation("npc_bao_he")
		check(result.ok, "正常日常概率分流")
		var first: Dictionary = main.npc_service.dialogue_state()
		if first.active:
			daily += 1
			if not daily_day: daily_day = day
		else:
			greeting += 1
			if not greeting_day: greeting_day = day
		main.npc_service.close_dialogue()
		main.npc_service.start_conversation("npc_bao_he")
		check(main.npc_service.dialogue_state().get("dialogue_id", "") == first.get("dialogue_id", ""), "同日重开不刷概率")
		main.npc_service.close_dialogue()
	if check(daily > 0 and greeting > 0, "既有偶发日常，也有直接功能问候"):
		for day in [daily_day, greeting_day]:
			main.world_clock.day = day
			check(main.npc_service.from_dict(saved).ok, "同一起点验证日常分流")
			await check_daily_visit(day == daily_day)
			await close_modals()
	main.world_clock.day = 1
	check(main.npc_service.from_dict(saved).ok, "恢复测试前进度")

func check_daily_visit(automatic: bool) -> void:
	var id := "npc_bao_he"
	var service = main.npc_service
	var before: Dictionary = service.to_dict()
	if not await open_npc(id): return
	check(service.dialogue_state().active == automatic, "入场日常或直接问候")
	if not automatic:
		if not await npc_press("chat"): return
		check(service.dialogue_state().active and main.hud.dialogue.choice_buttons.is_empty(), "主动聊聊直接听一句")
		await key(KEY_ESCAPE)
		check(world.panel.session.section == "home" and service.to_dict() == before, "没读完不计交谈")
		if not await npc_press("chat"): return
	if not await finish_dialogue(): return
	var heard: Dictionary = service.to_dict()
	check(heard.graph.affinity[id] == before.graph.affinity[id] + 16 and heard.graph.last_talk_day[id] == main.world_clock.day, "今日首次读完只加一次")
	if not automatic and not await npc_press("back"): return
	if not await npc_press("chat"): return
	check(not service.dialogue_state().active and world.panel.session.section == "chat" and service.to_dict() == heard
		and main.hud.dialogue.choice_buttons.size() == 2, "本次见面已听日常，直接给邀请，不重复说或加分")

func cancellation() -> void:
	for reason in ["paused", "sleeping", "player_indoors", "dialogue_active"]:
		await close_modals()
		check(world.open_npc("npc_bao_he").ok, "打开后模拟取消 " + reason)
		var clock: Dictionary = main._npc_world_query()
		clock[reason] = true
		world.notify_world(clock)
		# Force the same tick to pull a new clock without the interruption.
		world._sync_elapsed = world.SYNC_INTERVAL
		world._physics_process(0.01)
		check(not world.is_modal() and not main.hud.dialogue.panel.visible
			and not main.hud.dialogue.choice_panel.visible and not main.npc_service.dialogue_state().active,
			"外部状态完整清理台词/选项/会话 " + reason)
		world.notify_world(main._npc_world_query())
	await close_modals()
	main.hud.show_dialogue_sequence([{"speaker":"我", "text":"普通开场第一句。"}, {"speaker":"我", "text":"普通开场第二句。"}])
	check(main.hud.narrative_active() and not main.hud.dialogue.conversation_mode, "原开场多句仍阻断世界")
	main.hud.dialogue.close_line()

func layout_sizes() -> void:
	for size in [Vector2i(1280,800), Vector2i(1600,1000), Vector2i(1920,1080)]:
		await close_modals()
		root.size = size
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		check(world.open_npc("npc_bao_he").ok, "适配视口打开会话")
		await finish_dialogue()
		await frames(3)
		var view = main.hud.dialogue
		var screen := root.get_visible_rect()
		print("[conversation-layout] window=", root.size, " viewport=", screen,
			" dialogue=", view.panel.get_global_rect(), " menu=", view.choice_panel.get_global_rect())
		check(screen.encloses(view.panel.get_global_rect()) and screen.encloses(view.choice_panel.get_global_rect())
			and not view.panel.get_global_rect().intersects(view.choice_panel.get_global_rect()), "对话与菜单完整且不重叠 " + str(size))
		await capture("layout-%dx%d" % [size.x, size.y])
		if not await npc_press("chat") or not await finish_dialogue(): return
		await frames(2)
		check(view.choice_buttons.size() == 2 and view.footer_buttons.size() == 1 and view.footer_buttons[0].text == "返回"
			and screen.encloses(view.choice_panel.get_global_rect()) and view.panel.get_global_rect().encloses(view.footer_buttons[0].get_global_rect()),
			"邀约只给两个回应，返回收进对白框 " + str(size))
		await capture("chat-%dx%d" % [size.x, size.y])
		if not await npc_press("topics"): return
		await frames(2)
		check(view.choice_buttons.size() == 4 and screen.encloses(view.choice_panel.get_global_rect())
			and not view.choice_panel.get_global_rect().intersects(view.panel.get_global_rect()), "四个具体话题独立且不出屏 " + str(size))
		await capture("topics-%dx%d" % [size.x, size.y])
	await close_modals()

func capture(label: String) -> void:
	if not visual: return
	await frames(2)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://outputs/npc-conversation")
	var path := "res://outputs/npc-conversation/" + label + ".png"
	check(root.get_texture().get_image().save_png(path) == OK, "真实PNG " + label)
	shots.append(path)
