extends "res://tools/record_keepsake_story.gd"
## MS-07 / MS-08 现有双人剧情实窗录制。隔离工程内用 NpcService 的真实 API
## 完成前置个人故事与委托，再通过实际站位、交互和对话框触发关系事件。
## 记录的是当前实装对白与选择结果，不补写剧情稿里仍属草案的前奏/回家小戏。
const DUAL_TAG := "[story-duals-video]"
const Clock = preload("res://src/goals/return_ticket.gd")
const Pages := {
	"relation_old_route": "route",
	"relation_lamp_promise": "lamp",
	"relation_seed_color": "seed",
	"relation_shop_supply": "supply"
}

func _isolated() -> bool:
	var project := ProjectSettings.globalize_path("res://").replace("\\", "/").trim_suffix("/")
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	return project.ends_with("/project") and user.ends_with("/visual-story-duals-video") \
		and OS.get_cmdline_user_args() == PackedStringArray(["--skip-title", "--nosave"]) \
		and DisplayServer.get_name() != "headless"

func _finish() -> void:
	print(DUAL_TAG, " %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _advance_api(event_id: String, choice_id := "") -> Dictionary:
	var service = main.npc_service
	var result: Dictionary = service.start_event(event_id)
	if not result.ok: return result
	for i in 80:
		var state: Dictionary = service.dialogue_state()
		if not state.active: return {"ok": true, "committed": false}
		if state.typing: result = service.advance_dialogue(state.session_id)
		elif state.page.has("choices"):
			var chosen := choice_id if choice_id != "" else str(state.page.choices[0].id)
			result = service.choose_dialogue(chosen, state.session_id)
		else: result = service.advance_dialogue(state.session_id)
		if not result.ok: return result
		if result.get("completed", false):
			return {"ok": true, "committed": result.get("committed", false)}
	return {"ok": false, "reason": "前置对白未结束"}

func _story_line(event_id: String) -> bool:
	var service = main.npc_service
	var result: Dictionary = _advance_api(event_id)
	if not _check(result.ok, "前置故事：" + event_id + " " + str(result.get("reason", ""))): return false
	if not _check(service.has_record(event_id), "前置故事已提交：" + event_id): return false
	for event in service.list_events():
		if event.id == event_id: return true
	return false

func _request(request_id: String, materials: Dictionary) -> bool:
	var service = main.npc_service
	if not _check(bag.add_all(materials), "隔离夹具补给：" + request_id): return false
	var result: Dictionary = service.fulfill_request(request_id)
	return _check(result.ok, "前置委托完成：" + request_id + " " + str(result.get("reason", "")))

func _prepare_people(ids: Array, affinity: int = 500) -> bool:
	var state: Dictionary = main.npc_service.to_dict()
	for id in ids:
		state.graph.met[id] = true
		state.graph.affinity[id] = affinity
		if int(state.graph.last_talk_day[id]) < 1: state.graph.last_talk_day[id] = 1
	return _check(main.npc_service.from_dict(state).ok, "有效人物快照（前置人物）")

func _preroll() -> bool:
	clock.paused = true
	await _watch(4)
	conditions = {"args": Array(OS.get_cmdline_user_args()), "fixed_fps": FPS,
		"scope": "MS-07 / MS-08 现有四组双人剧情：A 船老大×阿海，B 灯伯×木头叔，C 豆豆×小花，D 小花×阿店。",
		"fixture": "隔离档通过 NpcService 的前置事件/委托接口完成已存在的个人故事与材料委托，并填写有效的人物相见/亲近快照；实际双人事件仍由真实站位与对话框逐页完成。"}
	if not _check(not main._autosave_on and not main.avatar_session.active(), "隔离新旅程且无存档写入"): return false
	# 所有双人参与的七人都建立合法相识。通过真实服务 API 完成各自前置。
	if not await _prepare_people(Clock.STOPS.keys().filter(func(x): return x != Clock.Cafe.ID), 500): return false
	var service = main.npc_service
	# 先恢复到“已相识但未完成前置”的合法快照，再用真实 API 逐条提交。
	# 个人故事与对应委托：route_1/rope→route_2；echo_1/parts→echo_2；joint_1/wood→joint_2；lamp_1/glass→lamp_2；seed_1/seed→seed_2；flower_1/shell→flower_2；shelf_1/rope→shelf_2。
	for pair in [["route_1", "request_route_rope", {"rope": 2}, "route_2"], ["echo_1", "request_echo_box", {"parts": 2}, "echo_2"],
			["joint_1", "request_joint_bench", {"wood": 3}, "joint_2"], ["lamp_1", "request_lamp_glass", {"glass": 2}, "lamp_2"],
			["seed_1", "request_seed_trial", {"seed": 3}, "seed_2"], ["flower_1", "request_flower_pot", {"shell": 3}, "flower_2"],
			["shelf_1", "request_shelf_basket", {"rope": 2}, "shelf_2"]]:
		if not _story_line(pair[0]) or not _request(pair[1], pair[2]) or not _story_line(pair[3]):
			return false
	# 先录 A（正午），C（白天），D（白天），再推进到傍晚录 B。
	main._debug_set_clock(3, 8.0 * 3600.0)
	main.weather_service.set_weather("clear")
	await _watch(30)
	if not _check(main.world_clock.day == 3 and main.weather_service.set_weather("clear"), "时间夹具：第 3 日 08:00 晴天"): return false
	return true

func _open_event(id: String, event_id: String, choice_index: int) -> bool:
	var service = main.npc_service
	var key: String = Pages[event_id]
	_mark("open_" + key)
	var actor = world.actor(id)
	var voice: bool = false
	if id == Clock.GARDENER:
		# 菜园桥水侧的安全落脚点需沿岸找位；豆豆离开桥心的时段用公开 presenter
		# 打开本人主页（与既有 NPC 集成夹具相同），后续四页仍在正式对话框里完成。
		_cut("presenter_open", {"for": id, "at": _xyz(actor.global_position)})
		if not await _until(func(): return world.can_address(id), 4 * FPS, "豆豆的正式会话可用"): return false
		if not _check(world.open_npc(id).get("ok", false), "打开豆豆本人主页"): return false
	else:
		if not await _until(func(): return world.can_address(id), 4 * FPS, "居民可当面交谈：" + id): return false
		if not await _stand(Clock.STOPS[id].zone, actor.global_position): return false
		if not await _interact(actor.get_node("NpcInteractable")): return false
	if not await _until(func(): return world.is_modal(), FPS, "居民会话打开：" + id): return false
	if service.dialogue_state().get("dialogue_id", "") != event_id:
		# 系统先展示了另一条可听故事时，从真实面板的事件页选中本章。
		# 隔水初会直接进入对话气泡；等气泡的选项按钮就绪后选「邻居小记」→「故事」。
		if not await _until(func(): return panel._buttons.any(func(b): return b.get_meta("npc_action", "") == "profile" and b.is_visible_in_tree()), 3 * FPS, "邻居小记入口出现"): return false
		if not await _choose(panel, "profile"): return false
		await _watch(12)
		if not await _until(func(): return panel._buttons.any(func(b): return b.get_meta("npc_action", "") == "events" and b.is_visible_in_tree()), 2 * FPS, "故事标签出现"): return false
		if not await _choose(panel, "events"): return false
		await _watch(12)
		if not _check(panel.session.section == "events", "打开故事列表：" + event_id): return false
		if not await _choose(panel, "event", event_id): return false
	if not await _until(func(): return world.is_modal() and service.dialogue_state().get("active", false) \
			and service.dialogue_state().get("dialogue_id", "") == event_id, 3 * FPS,
			"真实对话启动：" + event_id + " " + str(service.dialogue_state().get("dialogue_id", ""))): return false
	var seen_pages := 0
	for i in 12:
		var line: Dictionary = service.dialogue_state()
		if not line.active: break
		var text: String = line.page.text
		_mark("%s_%d" % [key, i], {"speaker": line.page.speaker, "text": text, "dialogue": line.dialogue_id})
		if not await _until(func(): return not service.dialogue_state().get("typing", false), 3 * FPS, "对白显示完整"): return false
		var shown: Label = panel.dialogue_view.line_label
		if not _check(shown.is_visible_in_tree() and shown.text == text, "对白真实上屏：" + str(i)): return false
		seen_pages += 1
		await _watch(clampi(ceili(text.length() * 1.35), 42, 82))
		line = service.dialogue_state()
		if line.phase == "WAIT_CHOICE":
			var choices: Array = line.page.choices
			var pick: Dictionary = choices[clampi(choice_index, 0, choices.size() - 1)]
			_mark(key + "_choice", {"choices": choices.map(func(c): return c.text), "picked": pick.text})
			if not await _choose(panel, "choice", str(pick.id)): return false
			await _watch(24)
		else:
			await _tap(KEY_ENTER)
	if not _check(not service.dialogue_state().active and service.has_record(event_id) and seen_pages >= 3, "双人事件完整提交：" + event_id): return false
	await _watch(36)
	_mark("done_" + key, {"record": service.to_dict().seen_events[event_id], "voice": voice})
	if world.is_modal():
		if not await _click(main.hud.command_buttons.close, "告别"): return false
		await _watch(14)
	if world.is_modal():
		await _tap(KEY_ESCAPE)
		await _watch(12)
	return not failures and _check(not world.is_modal(), "退出双人对话：" + event_id)

func _route() -> void:
	if not await _open_event("npc_mu_he", "relation_seed_color", 0): return
	main._debug_set_clock(3, 12.0 * 3600.0)
	await _watch(70)
	if not await _open_event("npc_luo_yan", "relation_old_route", 0): return
	if not await _open_event("npc_hua_yi", "relation_shop_supply", 1): return
	# 现有时段：17:00–24:00，默认 23:00 休息；在白天三组后推进到傍晚再录 B。
	_cut("clock", {"to": "第 3 日 18:00"})
	main._debug_set_clock(3, 18.0 * 3600.0)
	await _watch(40)
	if not await _open_event("npc_bai_shi", "relation_lamp_promise", 0): return
	var service = main.npc_service
	if not _check(service.has_record("relation_old_route") and service.has_record("relation_lamp_promise") \
			and service.has_record("relation_seed_color") and service.has_record("relation_shop_supply"),
			"四组双人事件均已由真实对话提交"): return
	_mark("all_four_done", {"events": ["relation_old_route", "relation_lamp_promise", "relation_seed_color", "relation_shop_supply"],
		"edges": service.relationship_graph().filter(func(e): return e.id in ["edge_route_echo", "edge_joint_lamp", "edge_seed_flower", "edge_flower_shelf"])})
	await _watch(45)

func _review() -> void:
	_check(marks.has_all(["route_0", "route_1", "route_2", "route_choice", "done_route",
		"seed_0", "seed_1", "seed_2", "seed_choice", "done_seed",
		"supply_0", "supply_1", "supply_2", "supply_choice", "done_supply",
		"lamp_0", "lamp_1", "lamp_2", "lamp_choice", "done_lamp", "all_four_done"]), "四组双人剧情与选择镜头齐全")
	_check(not shots.is_empty() and shots.back().drawn - shots.front().drawn == shots.size() - 1, "连续真实绘制帧")
	_check(absf(elapsed - shots.size() / float(FPS)) < 0.15, "引擎步长与 24 fps 一致")
	_check(shots.size() >= 25 * FPS and shots.back().stage == "all_four_done", "完整双人剧情实录")

func _run() -> void:
	if not _check(_isolated(), "仅隔离工程、无存档、真实渲染器") or not _check(
			DirAccess.make_dir_absolute(ProjectSettings.globalize_path(OUTPUT)) == OK, "新建独立帧目录"):
		_finish(); return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	dive = main.dive; economy = root.get_node("Economy"); bag = economy.inventory
	clock = main.world_clock; world = main.npc_world_presenter; panel = world.panel; career = main.npc_career_panel
	dive.transition_failed.connect(func(reason): _check(false, reason))
	if await _preroll():
		RenderingServer.frame_post_draw.connect(_capture)
		await _route()
		RenderingServer.frame_post_draw.disconnect(_capture)
		if not failures: _review()
	else:
		if RenderingServer.frame_post_draw.is_connected(_capture):
			RenderingServer.frame_post_draw.disconnect(_capture)
	_report(); current_scene = null
	if is_instance_valid(dive): dive.dispose()
	if is_instance_valid(main): main.free()
	await process_frame; await RenderingServer.frame_post_draw; await process_frame
	_finish()
