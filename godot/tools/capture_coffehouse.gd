extends SceneTree
## 只拍正式 main.tscn，保留设施世界变换；通过隔离 runner 传 --skip-title --nosave（需要真实渲染）。

const Verify = preload("res://tools/verify_coffehouse_scene.gd")
const Transfer = preload("res://src/navigation/berth_transfer.gd")
const Barista = preload("res://src/npc/coffehouse_barista.gd")
const Breeze = preload("res://src/ambient/coffehouse_breeze.gd")
const OLD_HULL := "res://assets/models/facilities/coffehouse/hull_shell/v002/hull_shell.glb"
const OUT_DIR := "res://outputs/coffehouse"
const BREEZE_FPS := 24
const BREEZE_FRAMES := 96
const SITE := "World/SeaStructures/coffehouse"

var main: Node
var checks := 0
var errors := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> bool:
	checks += 1
	print(("  OK   " if ok else "  FAIL ") + label)
	if not ok:
		errors += 1
	return ok


func _frame(site: Node3D, target: Vector3, offset: Vector3, fov: float) -> void:
	var cam := main.cam as Camera3D
	cam.suspend_follow()
	cam.set_process(false)
	cam.fov = fov
	cam.target = site.to_global(target)
	cam.global_position = site.to_global(target + offset)
	cam.look_at(cam.target, Vector3.UP)
	cam.reset_physics_interpolation()
	main.water_node.update_surface(main._t, main.boat, cam.target)
	for i in 8:
		await process_frame


func _shot(tag: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not _check(image != null and not image.is_empty(), "抓到真实渲染 " + tag):
		return null
	var path := "%s/%s.png" % [OUT_DIR, tag]
	var result := image.save_png(path)
	_check(result == OK, "写入 %s（%dx%d）：%s" % [path, image.get_width(), image.get_height(), error_string(result)])
	return image


func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


func _tap_e() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_E
		event.physical_keycode = KEY_E
		event.pressed = pressed
		root.push_input(event, true)
		await _physics_frames(2)


func _run() -> void:
	if not _check(DisplayServer.get_name() != "headless", "截图需要非 headless 渲染"):
		_finish()
		return
	if not _check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR)) == OK, "截图输出目录可写"):
		_finish()
		return
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	# 隔离录像由脚本送按键。其他实窗获得系统焦点时，回放窗口仍应接收自己的输入。
	root.focus_exited.disconnect(main._on_surface_focus_exited)
	root.focus_entered.emit()
	await _physics_frames(8)
	var site := main.get_node_or_null(SITE) as Node3D
	var data := Verify.layout()
	if not _check(not main.get("_title_active") and not main.room_service.inside
			and site != null and site.is_visible_in_tree() and data.has("dock_outer_z")
			and site.get_meta("asset_version", "") == "v003" and Verify.has_v002_ramp(data), "全新室外开局，正式 v003 咖啡屋可见"):
		_finish()
		return
	_check(absf(site.global_position.y - Boat.WATER_LEVEL) <= 0.001, "设施原点等于水线")
	_check(site.get_node_or_null("Visual/Structure/pergola_canopy_018") == null, "顶部布幔已按用户要求移除")
	main.world_clock.paused = true
	main.world_clock.seconds = 12.0 * 3600.0
	main.daylight_rig.set_preview(12.0)
	main.hud.hide()
	main.hover.hide()
	main.prompt.hide()
	main.set_process(false)
	if OS.get_environment("SEA_CFH_NIGHT_CLIP") == "1":
		await _record_evening(site)
		_finish()
		return
	var bounds := Verify.mesh_bounds(site.get_node("Visual") as Node3D, site)
	var center := bounds.get_center()
	var deck := float(data.deck_top)
	var ramp_z := Verify.ramp_z(data)
	var berth := Vector3(float(data.dock_center_x), float(data.platform_top) + 0.5,
		(ramp_z.x + float(data.dock_outer_z)) * 0.5)
	var barista := site.get_node_or_null("BaristaStand") as Marker3D
	var bar := site.to_local(barista.global_position) if barista != null else Vector3(0.0, deck, 0.0)
	var roof := Verify.mesh_bounds(Verify.component(site, "roof_slab"), site)
	var roof_target := Vector3(roof.get_center().x, roof.end.y + 0.7, roof.get_center().z)
	var front := Vector3(center.x, deck + 1.3, center.z)
	var views := [
		["01_overview", center, Vector3(-22.0, 14.0, 25.0), 50.0],
		["02_front", front, Vector3(0.0, 3.0, 27.0), 48.0],
		["03_bar_close", bar + Vector3(0.0, 0.9, 2.4), Vector3(-8.0, 3.0, 10.0), 52.0],
		["04_berth", berth, Vector3(8.0, 5.2, 13.0), 50.0],
		["05_roof_garden", roof_target, Vector3(-7.0, 14.0, 11.0), 46.0],
		["06_stern", center, Vector3(24.0, 5.0, 9.0), 50.0],
	]
	for view: Array in views:
		await _frame(site, view[1], view[2], view[3])
		await _shot(view[0])
	await _capture_restyle(site)
	var selection := OS.get_environment("SEA_NPC_CLIP")
	if selection == "1" or selection.begins_with("npc_"):
		await _record_residents(selection)
	await _barista_at_work(site, barista)
	if OS.get_environment("SEA_CFH_SEAT_CLIP") == "1": await _record_seats(site)
	await _seated(site, barista)
	_finish()


func _capture_restyle(site: Node3D) -> void:
	var breeze := site.get_node_or_null("Visual/Breeze") as Breeze
	var hull := Verify.component(site, "hull_shell")
	var old := load(OLD_HULL) as PackedScene
	if not _check(breeze != null and hull != null and old != null, "配色对照使用真船壳和正式风动"):
		return
	breeze.set_process(false)
	breeze.sample_at(0.0, 0.0)
	var current := hull.get_node("Visual") as Node3D
	var previous := old.instantiate() as Node3D
	previous.transform = current.transform
	hull.add_child(previous)
	current.hide()
	await _frame(site, Vector3(0.0, 4.35, 0.78), Vector3(-9.6, 6.9, 16.8), 45.0)
	var lighter := await _shot("12_hull_v002_before")
	previous.free()
	current.show()
	for i in 8: await process_frame
	var coffee := await _shot("13_hull_v003_coffee")
	_check(_pixel_changes(lighter, coffee, Vector2(0.5, 0.67), Vector2(0.35, 0.25)) > 350,
		"同机位同日光，仅替换船壳有可见配色差")

	await _frame(site, Vector3(-4.12, 4.94, 2.13), Vector3(-1.4, 0.3, 5.65), 36.0)
	var cam := main.cam as Camera3D
	var lantern_focus := cam.unproject_position(site.to_global(Vector3(-5.628, 5.05, 2.10))) / root.get_visible_rect().size
	var flag_focus := cam.unproject_position(site.to_global(Vector3(-3.10, 4.95, 2.28))) / root.get_visible_rect().size
	breeze.sample_at(0.2)
	for i in 4: await process_frame
	var close_a := await _shot("14_lantern_flag_a")
	breeze.sample_at(2.25)
	for i in 4: await process_frame
	var close_b := await _shot("15_lantern_flag_b")
	_check(_pixel_changes(close_a, close_b, lantern_focus, Vector2(0.11, 0.18)) > 70, "灯笼下沿有实际像素位移")
	_check(_pixel_changes(close_a, close_b, flag_focus, Vector2(0.12, 0.18)) > 35, "咖啡豆幡有实际像素形变")
	await _frame(site, Vector3(1.85, 7.63, -0.58), Vector3(-3.8, 5.35, 8.65), 43.0)
	var garden_a := await _shot("16_roof_breeze_a")
	breeze.sample_at(4.1)
	for i in 4: await process_frame
	var garden_b := await _shot("17_roof_breeze_b")
	_check(_pixel_changes(garden_a, garden_b, Vector2(0.50, 0.44), Vector2(0.48, 0.39)) > 100,
		"同机位实际看到屋顶树和叶簇风动（布幔已移除）")

	if OS.get_environment("SEA_CFH_BREEZE_CLIP") == "1":
		await _record_breeze(site, breeze, "bow", Vector3(-4.12, 4.94, 2.13), Vector3(-1.4, 0.3, 5.65), 36.0)
		await _record_breeze(site, breeze, "bar", Vector3(-1.23, 4.00, 0.88), Vector3(-2.55, 1.59, 7.95), 43.0)
		await _record_breeze(site, breeze, "roof", Vector3(1.85, 7.63, -0.58), Vector3(-3.8, 5.35, 8.65), 43.0)
	breeze.set_process(true)


func _pixel_changes(a: Image, b: Image, center: Vector2, extent: Vector2) -> int:
	if a == null or b == null or a.get_size() != b.get_size(): return 0
	var dimensions := Vector2(a.get_size())
	var start := Vector2i(((center - extent * 0.5) * dimensions).max(Vector2.ZERO))
	var end := Vector2i(((center + extent * 0.5) * dimensions).min(dimensions))
	var changed := 0
	for y in range(start.y, end.y, 2):
		for x in range(start.x, end.x, 2):
			var q := a.get_pixel(x, y)
			var p := b.get_pixel(x, y)
			if maxf(absf(q.r - p.r), maxf(absf(q.g - p.g), absf(q.b - p.b))) > 0.045:
				changed += 1
	return changed


func _record_breeze(site: Node3D, breeze: Breeze, tag: String, target: Vector3, offset: Vector3, fov: float) -> void:
	var directory := "%s/breeze_%s" % [OUT_DIR, tag]
	if not _check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory)) == OK, "可写的 PNG 序列：" + tag):
		return
	await _frame(site, target, offset, fov)
	var written := 0
	for i in BREEZE_FRAMES:
		breeze.sample_at(float(i) / BREEZE_FPS + 0.15)
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image == null or image.is_empty() or image.save_png("%s/frame_%04d.png" % [directory, i]) != OK:
			break
		written += 1
	_check(written == BREEZE_FRAMES, "%s 实拍 %d 帧 / %d fps" % [tag, written, BREEZE_FPS])


# visual-coffehouse 固定 60 Hz；每两帧取一张，保留正式角色、场景、动作和实摆。
func _record_residents(selection: String) -> void:
	var presenter: Node3D = main.npc_world_presenter
	for id in preload("res://src/npc/npc_catalog.gd").ids():
		if selection != "1" and selection != id: continue
		var body := presenter.actor(id) as Node3D
		if not _check(body != null and body.get_parent() == presenter and body.is_visible_in_tree()
				and body.global_basis.get_scale().is_equal_approx(Vector3.ONE), "独立居民 " + id): continue
		# 豆豆正前方有爬藤架，从种植行的侧上方看过去。
		var offset := Vector3(0.55, 0.92, 3.65)
		if id == "npc_mu_he": offset = Vector3(1.75, 2.65, 1.85)
		await _frame(body, Vector3.UP * 1.05, offset, 42.0)
		await _record_clip(id, 45)

func _record_clip(tag: String, count: int, step := Callable()) -> void:
	var directory := "%s/%s" % [OUT_DIR, tag]
	if not _check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory)) == OK, "录像目录 " + tag):
		return
	for i in count:
		if step.is_valid(): step.call(i)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image == null or image.is_empty() or image.save_png("%s/%04d.png" % [directory, i]) != OK:
			_check(false, "录像写入失败 " + tag)
			return
	_check(true, "%s 实拍 %d 帧 / 30 fps" % [tag, count])

func _press(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _seat_step(frame: int, index: int, spot: Node3D) -> void:
	var walking := index == 0 or index == 3
	if walking and frame == 8: _press(KEY_W, true)
	if walking and frame > 8 and frame < 20:
		_check(main.prompt.visible and main.prompt.shortcut.begins_with("坐下")
			and main._near_action().get("node") == spot, "第 %d 席接近帧 %d 仍可入座" % [index + 1, frame])
	if index == 1 and frame == 10:
		_check(main._near_action().get("node") != spot and main.prompt.shortcut.contains("Q 切换座位"),
			"从相邻凳面按 Q 切换到第二席")
		_press(KEY_Q, true)
		_press(KEY_Q, false)
	if frame == 20:
		if index == 0: _press(KEY_W, false)
		_check(main._near_action().get("node") == spot, "入座前选中目标凳面")
		if walking: _check(main.actor_controller.walking(), "在行走或减速时入座")
	if frame in [20, 22]:
		if index == 2:
			var icon: Button = main.hover._near_icon
			var click := InputEventMouseButton.new()
			click.position = icon.get_global_rect().get_center()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = frame == 20
			root.push_input(click, true)
		else:
			_press(KEY_E, frame == 20)
	if index == 3 and frame == 44: _press(KEY_W, false)
	if frame == 60:
		_check(main.actor_controller.bar_seat() == spot.seat_marker and not main.hud.dialogue.panel.visible,
			"坐在指定座位，未连触发交谈")
	if frame in [69, 72]: _press(KEY_S, frame == 69)

func _record_seats(site: Node3D) -> void:
	main.set_process(true)
	main.hover.show()
	var spots: Array = main.coffehouse_gameplay._seats
	for i in spots.size():
		var spot: Node3D = spots[i]
		var start: Vector3 = spot.stand_marker.global_position
		if i == 0 or i == 3: start += site.global_basis.z.normalized() * 0.80
		if i == 1: start = start.lerp(spots[0].stand_marker.global_position, 0.55)
		var feet := Transfer.new().safe_feet(main.player, start, 0.14, 0.14, true)
		if not _check(feet.is_finite(), "第 %d 席的接近起点有承托" % (i + 1)): continue
		main.actor_controller.restore_pose({"mode": 0, "player": [feet.x, feet.y, feet.z]})
		main.player.global_rotation.y = spot.seat_marker.global_rotation.y
		main.player.reset_physics_interpolation()
		var focus := site.to_local(spot.seat_marker.global_position) + Vector3(0, 0.20, 0.23)
		await _frame(site, focus, Vector3(2.1 if i < 2 else -2.1, 2.0, 3.8), 44.0)
		await _physics_frames(10)
		await _record_clip("seat_%d" % (i + 1), 90, _seat_step.bind(i, spot))
		_check(not main.actor_controller.is_bar_seated() and main.player.is_on_floor(), "方向键起身并站稳")
	main.hover.hide()

func _barista_at_work(site: Node3D, marker: Marker3D) -> void:
	var body := main.npc_world_presenter.actor(Barista.ID) as Barista
	if not _check(marker != null and body != null and body.display_name == "阿汐", "正式咖啡屋有具名店员阿汐"):
		return
	var focus := site.to_local(marker.global_position) + Vector3(0.24, 0.86, 0.0)
	await _frame(site, focus, Vector3(1.65, 1.58, 2.95), 44.0)
	if OS.get_environment("SEA_NPC_CLIP") == "1":
		for i in 720:
			if body.behavior_snapshot().state == "to_work": break
			await process_frame
		await _record_clip("npc_barista", 135)
	var sampled := false
	for i in 620:
		await _physics_frames(1)
		if body.animation_state() == "barista_cups" and body.action_progress() >= 0.44 and body.action_progress() <= 0.70:
			sampled = true
			break
	if _check(sampled and marker.to_local(body.global_position).x > 0.38, "阿汐实际走到工作处、在午间理杯动作中取景"):
		await _shot("09_barista_at_work")


func _wait_dialogue(page: String, phase: String) -> bool:
	for i in 210:
		var state: Dictionary = main.coffehouse_gameplay.dialogue_snapshot()
		if state.get("phase") == phase and state.get("page", {}).get("id") == page:
			return true
		await _physics_frames(1)
	return false


func _seated(site: Node3D, barista: Marker3D) -> void:
	var stool := "Visual/Furnishings/" + String(Verify.STOOLS[1])
	var seat := site.get_node_or_null(stool + "/Seat") as Marker3D
	var stand := site.get_node_or_null(stool + "/Stand") as Marker3D
	var spot := site.get_node_or_null(stool + "/SeatInteraction") as Interactable
	if not _check(seat != null and stand != null and spot != null and barista != null
			and is_instance_valid(main.coffehouse_gameplay), "实际场景附带咖啡师及可用座位"):
		return
	# 仅此截图夹具定位角色。坐下、交谈仍走 E 输入和实际 HUD，不伪造姿态或面板。
	var feet := Transfer.new().safe_feet(main.player, stand.global_position, 0.14, 0.14)
	if not _check(feet.is_finite(), "截图起点有真实站立支撑"):
		return
	main.actor_controller.restore_pose({"mode": 0, "player": [feet.x, feet.y, feet.z]})
	main.player.global_rotation.y = seat.global_rotation.y
	main.player.reset_physics_interpolation()
	main.set_process(true)
	await _physics_frames(16)
	if not _check(main._near_action().get("node") == spot, "实际交互仲裁选中截图座位"):
		return
	await _tap_e()
	if not _check(main.actor_controller.bar_seat() == seat, "正式角色通过 E 坐到实际座位"):
		return
	var focus := site.to_local(seat.global_position.lerp(barista.global_position, 0.5)) + Vector3.UP * 0.70
	await _frame(site, focus, Vector3(-4.5, 1.9, 5.4), 49.0)
	await _shot("07_seated")
	if OS.get_environment("SEA_CFH_NIGHT_CLIP") == "1": await _record_clip("seated", 54)
	if OS.get_environment("SEA_NPC_CLIP") == "1": await _record_clip("npc_seat", 45)
	main.hud.show()
	await _tap_e()
	if not _check(await _wait_dialogue("hello", "WAIT_INPUT") and main.hud.dialogue.panel.is_visible_in_tree()
			and main.hud.dialogue.speaker_label.text.contains("阿汐") and main.actor_controller.bar_seat() == seat,
			"显示阿汐自我介绍，玩家仍坐在吧凳"):
		return
	if OS.get_environment("SEA_CFH_NIGHT_CLIP") == "1":
		await _frame(site, focus - Vector3.UP * 0.55, Vector3(2.85, 2.12, 5.9), 47.0)
	else:
		await _frame(site, focus - Vector3.UP * 0.6, Vector3(-5.4, 2.3, 6.6), 49.0)
	await _shot("08_barista_dialogue")
	if OS.get_environment("SEA_NPC_CLIP") == "1": await _record_clip("npc_talk", 75)
	await _tap_e()
	if not _check(await _wait_dialogue("topics", "WAIT_CHOICE"), "真实输入进入四个话题"):
		return
	var view: CanvasLayer = main.hud.dialogue
	var paper: Control = view.panel
	var choices: Control = view.choice_panel
	var viewport := root.get_visible_rect()
	if _check(view.choice_buttons.size() == 4 and choices.is_visible_in_tree()
			and viewport.encloses(choices.get_global_rect()) and viewport.encloses(paper.get_global_rect())
			and not choices.get_global_rect().intersects(paper.get_global_rect()), "话题和台词纸均完整入镜、互不重叠"):
		await _shot("10_barista_topics")
	await _tap_e()
	if _check(await _wait_dialogue("ferry", "WAIT_INPUT") and view.line_label.text.contains("修理学徒"),
			"实际选择听她讲退役渡船的来历"):
		await _shot("11_barista_story")


func _night_time(hour: float) -> void:
	main.world_clock.seconds = hour * 3600.0
	main.daylight_rig.set_preview(hour)
	await _physics_frames(8)

func _record_evening(site: Node3D) -> void:
	var cafe = main.coffehouse_gameplay
	var shop: Node3D = cafe.get_node("EveningLights/Counter")
	var path: Node3D = cafe.get_node("EveningLights/Landing")
	var barista: Node3D = main.npc_world_presenter.actor(Barista.ID)
	var exterior := Vector3(0, 3.7, 0)
	var offset := Vector3(9.8, 5.4, 16)
	await _night_time(20.0)
	await _frame(site, exterior, offset, 44)
	_check(shop.is_visible_in_tree() and barista.is_visible_in_tree(), "晚八点营业、亮灯")
	await _record_clip("open", 75)
	await _frame(site, Vector3(0,3.45,1.25), Vector3(3.2,2.4,8.7), 44)
	await _record_clip("counter", 60)
	await _seated(site, site.get_node("BaristaStand"))
	if errors > 0: return
	await _record_clip("first", 102)
	await _tap_e()
	if not _check(await _wait_dialogue("ferry_end", "WAIT_INPUT"), "听完渡船往事"): return
	await _record_clip("wood", 114)
	await _tap_e()
	await _night_time(20.99)
	if main._near_action().get("kind") == "coffee_stand":
		_press(KEY_Q, true)
		_press(KEY_Q, false)
		await _physics_frames(4)
	await _tap_e()
	if not _check(await _wait_dialogue("hello", "WAIT_INPUT"), "九点前再次和阿汐说话"): return
	await _tap_e()
	if not _check(await _wait_dialogue("topics", "WAIT_CHOICE")
			and main.hud.dialogue.choice_buttons[0].text.contains("第七盏灯"), "换到第二篇"): return
	await _record_clip("next", 84)
	await _tap_e()
	if not _check(await _wait_dialogue("ferry", "WAIT_INPUT"), "第二篇开头"): return
	await _record_clip("lamp", 108)
	await _night_time(21.0)
	await _tap_e()
	if not _check(await _wait_dialogue("ferry_end", "WAIT_INPUT") and shop.is_visible_in_tree()
			and main.hud.dialogue.line_label.text.contains("萤火虫"), "打烊仍能听完故事"): return
	await _record_clip("firefly", 132)
	await _tap_e()
	await _physics_frames(5)
	_check(not shop.visible and path.visible and not barista.visible, "听完熄灯，保留引路灯")
	await _tap_e()
	await _physics_frames(10)
	_check(not main.actor_controller.is_bar_seated(), "打烊后实际起身")
	_check(main.prompt.visible and main.prompt.unavailable_hint.contains("21:00"), "离开吧凳后显示营业时间")
	await _record_clip("hours", 48)
	main.hud.hide()
	main.hover.hide()
	main.prompt.hide()
	main.set_process(false)
	await _frame(site, exterior, offset, 44)
	await _record_clip("closed", 72)


func _finish() -> void:
	print("[capture-cfh] checks=%d errors=%d" % [checks, errors])
	quit(0 if errors == 0 else 1)
