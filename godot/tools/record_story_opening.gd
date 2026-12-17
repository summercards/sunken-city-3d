extends "res://tools/record_keepsake_story.gd"
## MS-00 不用上班了。真实标题→开始游戏→旅人登记→开篇纸页、起床出门、晨景和三句独白。
## 只在隔离用户目录录制，使用真实渲染窗口和实际按钮/按键；不调用私有演出跳页。
const OPEN_TAG := "[story-opening-video]"

func _isolated() -> bool:
	var project := ProjectSettings.globalize_path("res://").replace("\\", "/").trim_suffix("/")
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	return project.ends_with("/project") and user.ends_with("/visual-story-opening-video") \
		and OS.get_cmdline_user_args() == PackedStringArray(["--nosave"]) \
		and DisplayServer.get_name() != "headless"

func _run() -> void:
	# 不调用父类：父类固定 --skip-title 的隔离路径，本入口以正常标题启动。
	if not _check(_isolated(), "仅隔离工程、正常标题入口、无存档、真实渲染器") or not _check(
			DirAccess.make_dir_absolute(ProjectSettings.globalize_path(OUTPUT)) == OK, "新建独立帧目录"):
		_finish(); return
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main); current_scene = main
	dive = main.dive; economy = root.get_node("Economy"); bag = economy.inventory
	clock = main.world_clock; world = main.npc_world_presenter; panel = world.panel; career = main.npc_career_panel
	dive.transition_failed.connect(func(reason): _check(false, reason))
	if await _preroll():
		await _route()
		RenderingServer.frame_post_draw.disconnect(_capture)
		if not failures: _review()
	else:
		if RenderingServer.frame_post_draw.is_connected(_capture): RenderingServer.frame_post_draw.disconnect(_capture)
	_report(); current_scene = null
	if is_instance_valid(dive): dive.dispose()
	if is_instance_valid(main): main.free()
	await process_frame; await RenderingServer.frame_post_draw; await process_frame
	_finish()

func _finish() -> void:
	print(OPEN_TAG, " %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _review() -> void:
	_check(marks.has_all(["title", "editor_name", "editor_outfit", "editor_card", "office", "inheritance_letter",
		"wake", "rise", "walk", "door", "closing", "porch", "behind", "house", "sea", "birds", "reaction",
		"monologue_1", "monologue_2", "monologue_3", "life_started"]), "开篇关键镜头齐全")
	_check(not shots.is_empty() and shots.back().drawn - shots.front().drawn == shots.size() - 1, "连续真实绘制帧")
	_check(absf(elapsed - shots.size() / float(FPS)) < 0.15, "引擎步长与 24 fps 一致")
	_check(shots.size() >= 16 * FPS and shots.back().stage == "life_started", "真实开场足长并交还生活")

func _route() -> void:
	conditions = {"args": Array(OS.get_cmdline_args()), "fixed_fps": FPS,
		"scope": "真实标题、开始游戏、旅人登记、梦境家信、自家床上起身、日常视角步行推门、门外晨景、三句开场独白、自由生活交接；无跳时与快进。",
		"entry": "无存档隔离工程，正常标题入口。", "name": "小满", "hair_style": "side_part"}
	if not await _until(func(): return main._title_active and is_instance_valid(main.start_screen) \
			and main.start_screen.start_button.is_visible_in_tree(), 6 * FPS, "标题出现"): return
	RenderingServer.frame_post_draw.connect(_capture)
	_mark("title")
	await _watch(38)
	if not await _click(main.start_screen.start_button, "开始游戏"): return
	if not await _until(func(): return main.avatar_session.phase == "editing" and main.avatar_session.editor != null,
			8 * FPS, "旅人登记页"): return
	var editor = main.avatar_session.editor
	_mark("editor_name")
	await _watch(22)
	editor.name_input.text = "小满"
	editor.name_input.text_changed.emit("小满")
	await _watch(22)
	if not _check(not editor.next_button.disabled and editor.draft.name == "小满", "登记称呼生效"): return
	if not await _click(editor.next_button, "下一步：外貌"): return
	if not await _check(editor.step == 1, "进入外貌与穿搭"): return
	_mark("editor_outfit")
	await _watch(16)
	if not await _click(editor.buttons["group/hair"], "发型分类"): return
	await _watch(8)
	if not await _click(editor.buttons["hair_style/side_part"], "侧分发型"): return
	await _watch(22)
	if not _check(main.player.get_meta("avatar_appearance").hair_style == "side_part", "穿搭实时预览生效"): return
	if not await _click(editor.next_button, "下一步：旅人登记证"): return
	if not await _check(editor.step == 2, "进入旅人登记证"): return
	_mark("editor_card")
	await _watch(28)
	if not await _click(editor.next_button, "盖章回家"): return
	if not await _until(func(): return main.arrival_flow.story != null and main.arrival_flow.story.beat == "office",
			12 * FPS, "开篇办公室纸页"): return
	var story = main.arrival_flow.story
	_mark("office")
	if not await _until(func(): return story.beat == "office" and story.next_button.visible \
			and story.next_button.text.begins_with("拆开家书"), 20 * FPS, "办公室文字读完"): return
	await _watch(18)
	if not await _click(story.next_button, "拆开家书"): return
	if not await _until(func(): return story.beat == "letter", FPS, "继承信纸页"): return
	_mark("inheritance_letter")
	if not await _until(func(): return story.next_button.visible and story.next_button.text.begins_with("笑醒"),
			25 * FPS, "继承信读完"): return
	await _watch(18)
	if not await _click(story.next_button, "笑醒"): return
	if not await _until(func(): return story.beat == "wake", FPS, "卧室醒来"): return
	_mark("wake")
	if not await _until(func(): return story.next_button.visible and story.next_button.text.begins_with("去门口看看"),
			16 * FPS, "床边文字读完"): return
	await _watch(18)
	if not await _click(story.next_button, "去门口看看"): return
	if not await _until(func(): return story.beat == "rise", FPS, "从枕上坐起"): return
	_mark("rise")
	if not await _until(func(): return story.beat == "walk", 4 * FPS, "起床出门"): return
	_mark("walk")
	var ordered := ["door", "closing", "opening", "behind", "house", "sea", "birds", "reaction"]
	var seen: Array = ["walk"]
	var reached := await _until(func():
		var b: String = story.beat
		if b in ordered and not seen.has(b):
			seen.append(b)
			_mark("porch" if b == "opening" else b)
		return b == "lines", 95 * FPS, "日常视角出门")
	if not reached: return
	_mark("monologue_1")
	var dlg = main.hud.dialogue
	for i in 3:
		_mark("monologue_" + str(i + 1))
		if not await _until(func(): return dlg.panel.visible and dlg.line_label.visible_ratio >= 0.999,
				5 * FPS, "第 %d 句独白读全" % (i + 1)): return
		await _watch(50)
		if not _check(dlg.line_label.text.length() > 0, "独白真实显示"): return
		await _tap(KEY_ENTER)
		await _watch(5)
	if not await _until(func(): return not main._title_active and main.first_days.active() and main.hud.visible \
			and not main.hud.narrative_active() and not main.dive.active, 8 * FPS, "开局交还自由生活"): return
	if not _check(main.avatar_profile.query().completed and main.avatar_profile.query().name == "小满" \
			and main.avatar_profile.query().appearance.hair_style == "side_part" \
			and root.get_node("Economy").inventory.count("lettuce_seed") == 3 \
			and root.get_node("Economy").inventory.count("coins") == 80, "登记、外观和初始行囊真实保留"): return
	_mark("life_started", {"name": main.avatar_profile.query().name, "first_days": main.first_days.to_dict()})
	await _watch(60)

func _preroll() -> bool:
	clock.paused = false
	await _watch(2)
	return _check(main._title_active and not main._autosave_on and not main.avatar_profile.query().completed,
		"正常新旅程标题；无旧档、未跳过开场")
