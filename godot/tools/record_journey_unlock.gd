extends SceneTree
## visual-journey-unlock-video：主线随行解锁与测试页一键解锁实机录像。
## 仅隔离工程、真实渲染器；连续读取绘制帧并另存 JPG，由外部编码为 MP4。
const TAG := "[journey-video]"
const OUTPUT := "res://outputs/journey-unlock-video"
const FPS := 24
var main
var checks := 0
var failures := 0
var frames := 0
var stage := "preroll"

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
	return project.ends_with("/project") and user.ends_with("/visual-journey-unlock-video") \
		and OS.get_cmdline_user_args() == PackedStringArray(["--skip-title", "--nosave"]) \
		and DisplayServer.get_name() != "headless"

func _watch(count: int) -> void:
	for i in count:
		await process_frame

func _capture() -> void:
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		_check(false, "帧读取失败 %d" % frames)
		return
	if image.save_jpg(OUTPUT.path_join("%05d.jpg" % frames), 0.95) != OK:
		_check(false, "写帧失败 %d" % frames)
		return
	frames += 1

func _hold(count: int) -> void:
	for i in count:
		await process_frame
		await RenderingServer.frame_post_draw
		_capture()

func _click(button: Control) -> bool:
	if not _check(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled, "可见可用按钮 " + str(button.name)):
		return false
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	await _watch(2)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await _watch(2)
	return true

func _run() -> void:
	if not _check(_isolated(), "仅隔离工程、真实渲染器"):
		_finish()
		return
	var dir_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	if not _check(dir_error == OK, "新建独立帧目录"):
		_finish()
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.world_clock.paused = true
	main.weather_service.paused = true
	main.world_clock.seconds = 9.0 * 3600.0
	main.world_clock.changed.emit(main.world_clock.query())
	main.weather_service.set_weather("clear")
	await _watch(30)
	if main._title_active:
		main.title_camera.finish(main.cam)
		main._resume_after_avatar_or_title()
	await _watch(12)

	# 新旅程建档夹具：与首次保存走同一条 first_save（重置解锁集合并落盘）。
	main._place_new_traveler()
	var draft: Dictionary = main.avatar_profile.query()
	draft.name = "青苗"
	_check(main.avatar_profile.commit(draft).ok, "旅人建档")
	if not _check(main.avatar_session.first_save.call(main.avatar_session.save).get("ok", false), "首次保存落盘"):
		_finish()
		return
	main.first_days.begin_life()
	await _watch(10)
	if not _check(not main.journey.all_unlocked() and main.journey.unlocked_count() == 0, "新旅程初始全部未解锁"):
		_finish()
		return

	# 1) 家园 HUD：未解锁的成长入口按钮不显示（只留基础生活入口）。
	stage = "locked_home"
	await _hold(48)
	_check(not main.hud.corner.buttons.craft.visible and not main.hud.corner.buttons.shop.visible and not main.hud.corner.buttons.storage.visible and not main.hud.corner.buttons.dive.visible, "未解锁的成长入口按钮不显示")
	_check(main.hud.corner.buttons.bag.visible and main.hud.corner.buttons.notes.visible and main.hud.corner.buttons.shipping.visible, "基础生活入口保留")

	# 2) 未解锁入口即使被调用也拒绝，并给出下一步线索。
	stage = "blocked_craft"
	main._on_click_command("craft")
	await _watch(8)
	_check(not main.building_controller.active and main.hud.toast_snapshot().text.contains("尚未解锁"), "未解锁时建造手册被拒并提示线索")
	await _hold(56)

	# 3) 与船老大首次问候：解锁钓鱼与小船升级（公开事件驱动），入口按钮随即出现并弹出入门小任务。
	stage = "npc_unlock"
	_check(main.npc_service.talk("npc_luo_yan").ok, "船老大首次交谈")
	await _watch(8)
	_check(main.journey.is_unlocked("fishing") and main.journey.is_unlocked("ship_upgrade"), "问候解锁钓鱼与小船升级")
	_check(main.hud.toast_snapshot().text.contains("解锁"), "解锁提示出现")
	var task: Dictionary = main.journey.active_task()
	_check(not task.is_empty() and task.get("feature", "") == "fishing", "解锁后出现钓鱼入门小任务")
	_check(main.hud._journey_task_card.is_visible_in_tree() and main.hud._journey_task_label.text.contains("小任务"), "HUD 出现入门小任务卡片")
	await _hold(84)

	# 4) 笔记总目录也有同一张小任务卡。
	stage = "notebook_task"
	main._on_click_command("notes")
	await _watch(10)
	var book = main.hud.notebook
	book.show_category("overview")
	await _watch(8)
	var task_index := -1
	for i in book.entries.size():
		if str(book.entries[i].id) == "journey_tasks": task_index = i
	if _check(task_index >= 0, "笔记总目录含小任务卡片"):
		var target_page := task_index / 6
		for P in target_page:
			book.turn_page(1)
			await _watch(4)
		book.select_card(task_index % 6)
		await _watch(8)
		_check(book.detail_title.text == "小任务" and book.detail_body.text.contains("鱼影"), "小任务卡显示钓鱼指引")
	await _hold(84)
	main.hud.close_card()
	await _watch(8)

	# 5) 完成钓鱼小任务（真实钓起事件）后卡片自动换到下一项。
	stage = "task_complete"
	main.journey.complete_task("fishing")
	await _watch(8)
	_check(main.journey.task_done("fishing") and main.journey.active_task().get("feature", "") == "coffeehouse", "完成后自动换下一项小任务")
	await _hold(60)

	# 6) P 面板 → 测试页：一键解锁全部成长功能。
	stage = "test_page"
	main.grade.set_open(true)
	main.grade.set_tab("test")
	await _watch(8)
	var page = main.grade.test_tools()
	if not _check(page != null and page._journey_button != null, "测试页解锁按钮已装配"):
		_finish()
		return
	_check(page._journey_button.is_visible_in_tree(), "测试页解锁按钮可见")
	await _hold(60)
	stage = "one_click_unlock"
	await _click(page._journey_button)
	await _watch(10)
	_check(main.journey.all_unlocked() and main.journey.unlocked_count() == main.journey.FEATURES.size(), "一键解锁全部成长功能")
	_check(main.journey.pending_tasks().is_empty(), "全部解锁后不再排小任务")
	await _hold(60)
	main.grade.set_open(false)
	await _watch(12)

	# 7) 解锁后全部入口按钮出现，建造手册可打开。
	stage = "unlocked_craft"
	_check(main.hud.corner.buttons.craft.visible and main.hud.corner.buttons.shop.visible and main.hud.corner.buttons.storage.visible and main.hud.corner.buttons.dive.visible, "解锁后全部成长入口按钮出现")
	_check(not main.hud._journey_task_card.visible, "全部解锁后小任务卡片收起")
	main._on_click_command("craft")
	await _watch(10)
	_check(main.building_controller.active, "解锁后建造手册可打开")
	await _hold(54)
	main.building_controller.close()
	await _watch(10)
	stage = "home"
	await _hold(30)
	_finish()

func _finish() -> void:
	print(TAG, " %d checks, %d failures frames=%d" % [checks, failures, frames])
	quit(0 if failures == 0 else 1)
