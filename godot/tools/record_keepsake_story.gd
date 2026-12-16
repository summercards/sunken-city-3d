extends SceneTree
## visual-keepsake-story-video。实窗菜单入水预卷；从交还游泳到八幅问候、回信和咖啡屋回访连续录制。
## 只给隔离档补扩屋差额。壶和出货的杯子都从手摆槽取，不写剧情、关系或结算状态。
const TAG := "[keepsake-story-video]"
const OUTPUT := "res://outputs/keepsake-story"
const FPS := 24
const Items = preload("res://src/inventory/item_db.gd")
const Snapshot = preload("res://src/keepsakes/keepsake_snapshot.gd")
const Ticket = preload("res://src/goals/return_ticket.gd")
const Gifts = preload("res://src/npc/npc_keepsake_gifts.gd")
const Schedule = preload("res://src/time/day_schedule.gd")
const WORN := "keepsake_tea_kettle_worn"
const FIXED := "keepsake_tea_kettle_repaired"
const CARGO := "keepsake_mug"
const SAILOR := "npc_ji_chen"
const BUILDER := "npc_nan_zhi"
const HOME := "home_cabin"
const SUPPLIES := {"wood": 1, "parts": 1}

var main
var dive
var economy
var bag
var clock
var world
var panel
var career
var checks := 0
var failures := 0
var errors: Array[String] = []
var stage := "preroll"
var marks := {}
var evidence := {}
var conditions := {}
var cuts: Array[Dictionary] = []
var shots: Array[Dictionary] = []
var size := Vector2i.ZERO
var elapsed := 0.0

func _init() -> void:
	_run.call_deferred()

func _isolated() -> bool:
	var project := ProjectSettings.globalize_path("res://").replace("\\", "/").trim_suffix("/")
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	return ProjectSettings.get_setting("application/config/use_custom_user_dir", false) \
		and project.ends_with("/project") and user == "sea-verification/" + project.get_base_dir().get_file() + "/visual-keepsake-story-video" \
		and OS.get_cmdline_user_args() == PackedStringArray(["--skip-title", "--nosave"]) \
		and DisplayServer.get_name() != "headless"

func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		errors.append("%d %s: %s" % [shots.size(), stage, label])
		print(TAG, " FAIL ", errors.back())
	return ok

func _mark(label: String, facts := {}) -> void:
	stage = label
	marks[label] = shots.size()
	if not facts.is_empty(): evidence[label] = facts.duplicate(true)
	print(TAG, " frame=", shots.size(), " ", label)

func _cut(kind: String, data: Dictionary) -> void:
	cuts.append({"frame": shots.size(), "kind": kind, "data": data.duplicate(true)})

func _xyz(p: Vector3) -> Array:
	return [p.x, p.y, p.z]

# 画面和状态取自同一个 post_draw。跳场地不关掉采集，也不补帧或另画字幕。
func _capture() -> void:
	if failures: return
	var index := shots.size()
	var drawn := Engine.get_frames_drawn()
	if index > 0 and drawn != shots.back().drawn + 1:
		_check(false, "绘制帧不连续：%d → %d" % [shots.back().drawn, drawn])
		return
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		_check(false, "无法读回视口")
		return
	if index == 0: size = image.get_size()
	if image.get_size() != size or image.save_jpg(OUTPUT.path_join("%05d.jpg" % index), 0.97) != OK:
		_check(false, "画幅变化或写帧失败")
		return
	elapsed += root.get_process_delta_time()
	var row := {"frame": index, "drawn": drawn, "stage": stage, "day": clock.day, "seconds": clock.seconds,
		"coins": bag.count("coins"), "wood": bag.count("wood"), "parts": bag.count("parts"),
		"worn": bag.count(WORN), "repaired": bag.count(FIXED), "mug": bag.count(CARGO),
		"home_level": economy.construction.site_level(HOME), "work_left": economy.construction.site_work_left(HOME)}
	var region = dive.runtime
	if is_instance_valid(region) and region.is_inside_tree():
		row.merge({"phase": region.phase, "depth": region.dive_water_level() - region.dive_position().y,
			"air": dive.air.ratio(), "dive_bag": dive.dive_bag_total()})
	elif main.is_inside_tree():
		row.merge({"inside": main.room_service.inside, "pending": economy.daily.query().expected})
	shots.append(row)

func _watch(frames: int) -> void:
	for i in frames:
		if failures: return
		await process_frame

func _until(ready: Callable, limit: int, label: String) -> bool:
	for i in limit:
		if failures: return false
		if ready.call(): return true
		await process_frame
	return not failures and _check(ready.call(), "等待超时：" + label)

func _tap(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		if code == KEY_E: # 岸上 Interactor 轮询物理动作，不能只发一次视口事件。
			Input.parse_input_event(event)
			Input.flush_buffered_events()
		else:
			root.push_input(event, true)
		await _watch(4 if code == KEY_E and down else 2)

func _click(button: Button, label: String) -> bool:
	if failures or not _check(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled,
			"可见可用按钮：" + label): return false
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	if not _check(button.size.x > 0 and button.size.y > 0 and root.get_visible_rect().has_point(point),
			"按钮位于视口内：" + label): return false
	var hover := InputEventMouseMotion.new()
	hover.position = point
	hover.global_position = point
	root.push_input(hover, true)
	await _watch(2)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		if down: event.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(event, true)
		await _watch(1 if down else 3)
	return not failures

func _preroll() -> bool:
	clock.paused = true
	await _watch(16)
	conditions = {"args": Array(OS.get_cmdline_user_args()), "fixed_fps": FPS, "initial_bag": bag.all(),
		"first_days_active": main.first_days.active(), "supplies": SUPPLIES, "cargo": CARGO,
		"clock": "除跨过 07:00 外冻结日历，不暂停场景；施工仅快进中段。",
		"camera": "拾取近景仅接管潜水相机，岸上使用跟随机位；不移动商品、场景或居民。",
		"preroll": "从正式家园入口点击菜单潜水，地图就绪后开始连续写帧。"}
	if not _check(not main._autosave_on and Items.is_keepsake(FIXED) and bag.count(WORN) == 0 \
			and bag.count(FIXED) == 0 and bag.count(CARGO) == 0 and economy.daily.query().items.is_empty() \
			and economy.construction.site_level(HOME) == 1 and not economy.construction.is_building(HOME),
			"无存档、无预置收藏品和货物、未扩屋"): return false
	# 扩屋差额在仓库，阿海不拿仓库零件。这样能看到缺料页和打捞后随身余量的变化。
	conditions.supplies_location = "warehouse"
	if not _check(economy.warehouse.add_all(SUPPLIES) and bag.count("parts") == 0, "只在仓库预备一块木板、一个零件"): return false
	var entry: Vector3 = main.player.global_position if main.actor_controller.mode() == 0 else main.boat.global_position
	conditions.entry = _xyz(entry)
	if not _check(main._dive_source_at(entry) == "home_seabed" and not main.input_blocked(), "实际家园入口可用"): return false
	var corner = main.hud.corner
	if not await _click(corner.menu_button, "菜单"): return false
	await _watch(10)
	if not await _click(corner.buttons.dive, "潜水"): return false
	if not await _until(func(): return not dive.switching, 60 * FPS, "家园海底切图"): return false
	if not _check(dive.active and is_instance_valid(dive.runtime) and dive.runtime.map_id == Snapshot.HOME_MAP_ID \
			and dive.runtime.phase == "swim" and is_instance_valid(dive.keepsake_runtime()), "正式家园地图交还游泳"): return false
	await _tap(KEY_X)
	return await _until(func(): return dive.keepsake_runtime().fixture_state().ready, FPS * 5, "固定物装配")

# 从固定点的真实安全站位向侧面选一个胶囊可达的位置，让潜水员不挡住壶。
# 狭窄室内退回原 stand；两种构图都必须通过真实 G 提示和下一物理帧的重新仲裁。
func _closeup(row: Dictionary) -> Dictionary:
	var region = dive.runtime
	var finds = dive.keepsake_runtime()
	var focus: Vector3 = row.body.focus_point()
	var stand: Vector3 = row.stand
	for offset: float in [1.35, -1.35, 0.0]:
		for i in 12:
			var back := Vector3.BACK.rotated(Vector3.UP, TAU * i / 12.0)
			var side := Vector3.UP.cross(back) * offset
			var at := stand + side
			if not finds._stand_clear(at) or not region._dive_segment_clear(stand, at): continue
			if not finds._static_ray(at, focus).is_empty(): continue
			var eye := stand + back * (3.1 if offset != 0.0 else 1.55) + side * 0.35 + Vector3.UP * 0.86
			if not finds._static_ray(eye, focus).is_empty(): continue
			if region.dive_camera_clip(focus, eye, 0.14).distance_to(eye) > 0.025: continue
			return {"at": at, "eye": eye, "focus": focus}
	return {}

func _pickup(id: String, name: String, lead: int, hold: int) -> bool:
	var region = dive.runtime
	var finds = dive.keepsake_runtime()
	var hud = region.get_node("DiveMapHUD")
	var row := {}
	for candidate in finds.fixture_state().items:
		if candidate.slot == Snapshot.AUTHORED_SLOT and candidate.item_id == id:
			row = candidate
			break
	if not _check(not row.is_empty() and is_instance_valid(row.body) and not main.keepsakes.dive_taken(
			region.map_id, row.slot, row.authored_key), "尚未领取的家园固定槽：" + id): return false
	var pose := _closeup(row)
	if not _check(not pose.is_empty(), "找到无遮挡近景：" + id): return false
	_cut("dive_position", {"item_id": id, "from": _xyz(region.dive_position()), "to": _xyz(pose.at),
		"eye": _xyz(pose.eye), "focus": _xyz(pose.focus), "authored_key": row.authored_key})
	_mark("near_" + name)
	var mover = region.dive_controller
	var camera: Camera3D = mover.camera
	mover.set_process(false)
	region.debug_teleport(pose.at)
	camera.global_position = pose.eye
	camera.look_at(pose.focus)
	camera.reset_physics_interpolation()
	await _watch(lead)
	var hint := "[G] 拾取 · " + Items.label(id)
	if not _check(finds.fixture_state().near == row.body and finds.pickup_hint() == hint and hud.material_hint == hint \
			and hud.action_buttons.interact.is_visible_in_tree() and camera.is_position_in_frustum(pose.focus),
			"固定物和水下 HUD 都锁定 " + hint): return false
	var total: int = dive.dive_bag_total()
	_mark("collect_" + name, {"item_id": id, "hint": hint})
	await _tap(KEY_G)
	var notice: Label = hud._notice
	if not _check(not is_instance_valid(row.body) and bag.count(id) == 1 and dive.dive_bag_total() == total + 1 \
			and dive.dive_bag_entries().any(func(entry): return entry.id == id and entry.count == 1) \
			and main.keepsakes.dive_taken(region.map_id, row.slot, row.authored_key) \
			and notice.is_visible_in_tree() and notice.text.contains(Items.label(id)), "G 拾取、入包、固定槽耗损及可见通知：" + id): return false
	evidence[stage].notice = notice.text
	await _watch(hold)
	return not failures

func _surface(shallow: Vector3) -> bool:
	var region = dive.runtime
	var hud = region.get_node("DiveMapHUD")
	_cut("return_route", {"from": _xyz(region.dive_position()), "to": _xyz(shallow), "destination": "本次交还游泳处"})
	_mark("shallows", {"bag": dive.dive_bag_entries()})
	region.dive_controller.set_process(true)
	region.debug_teleport(shallow)
	await _watch(16)
	if not _check(region.phase == "swim" and dive.can_surface() and not dive.air.emptied and dive.air.ratio() > 0.0,
			"浅水正常上浮条件满足"): return false
	var depth: float = region.dive_water_level() - region.dive_position().y
	_mark("surface")
	if not await _click(hud.command_buttons.surface, "上浮"): return false
	if not await _until(func(): return not dive.active and not dive.switching and current_scene == main,
			12 * FPS, "可见上浮和正式回程"): return false
	await _watch(5)
	if not _check(shots.any(func(frame): return frame.get("phase") == "exit" and frame.depth < depth - 0.3) \
			and dive.runtime == null and not dive.air.emptied and dive.dive_bag_total() == 0 and bag.count(WORN) == 1 \
			and bag.count(CARGO) == 1 and main.ninth_picture.to_dict().landed == WORN, "正常上浮，原包保留壶和杯，首件带回的是壶"): return false
	_mark("ashore", {"notice": main.hud.toast_snapshot().text, "landed": main.ninth_picture.to_dict().landed})
	await _watch(16)
	return not failures

# 跨区只恢复旅人和船的姿态。位置由当班居民/设施、真实地面和泊位提供。
func _stand(zone: String, target: Vector3, preferred := Vector3.INF) -> bool:
	var berth := zone if zone == "tunnel_floor_01" else "main"
	var dock = main._zone_nodes[zone].landing_point(berth)
	if not _check(is_instance_valid(dock) and dock.has_node("BoatPark"), "运行时泊位：" + zone): return false
	var park: Node3D = dock.get_node("BoatPark")
	var pos := park.global_position
	var feet := Vector3.INF
	if preferred.is_finite(): feet = main._berth_transfer.safe_feet(main.player, preferred, 0.45, 0.45)
	for radius: float in [1.05, 1.45, 1.85]:
		if feet.is_finite(): break
		for i in 16:
			var anchor := target + Vector3.BACK.rotated(Vector3.UP, TAU * i / 16.0) * radius
			feet = main._berth_transfer.safe_feet(main.player, anchor, 0.45, 0.45)
			if feet.is_finite(): break
	if not _check(feet.is_finite(), "附近有可落脚的实体地面：" + zone): return false
	var pose := {"zone": zone, "landing": berth, "mode": 0, "far_sea": false, "player": _xyz(feet),
		"boat": [pos.x, pos.y, pos.z, park.global_rotation.y]}
	var reason: String = main.validate_world_state(pose)
	if not _check(reason.is_empty(), "站位与船位合法：" + reason): return false
	_cut("shore_travel", {"from": _xyz(main.player.global_position), "target": _xyz(target), "pose": pose})
	main.restore_world_state(pose)
	main.player.rotation.y = atan2(target.x - feet.x, target.z - feet.z)
	main.cam.restore_follow(main.player)
	main.cam.set_distance(maxf(main.cam.zoom_min, 10.0))
	await _watch(21)
	return _check(main.actor_controller.state_id() == "ashore_idle" and main.player.is_on_floor() \
		and root.get_node("GameState").current_zone == zone, "在目标区站稳：" + zone)

func _interact(spot: Node3D) -> bool:
	for i in 12:
		if main._near_action().get("node") == spot: break
		await _tap(KEY_Q)
	if not _check(main._near_action().get("node") == spot and main.interactor.is_within_reach(spot),
			"E 实际近距目标：" + str(spot.name)): return false
	await _tap(KEY_E)
	var menu = main.hud.world_actions
	if menu.active:
		await _watch(6)
		for button in menu.buttons:
			if button.get_meta("action_id", "") == "interact": return await _click(button, "交互气泡")
		return _check(false, "交互菜单中没有该设施的操作")
	return not failures

func _facility(id: String) -> bool:
	var spot = main._sunroom_facility(id)
	if not _check(is_instance_valid(spot), "木屋设施：" + id): return false
	var preferred: Vector3 = main.room_controller.exit_position if id == "RoomDoor" else Vector3.INF
	if not await _stand("zone1", spot.focus_position(), preferred): return false
	return await _interact(spot)

# 每次重绘后重新读取按钮，特别是维修单不能按第一行选（还有公用壶）。
func _option(sheet, command: String, item := "") -> Button:
	for button in sheet._buttons:
		if sheet == career:
			if button.get_meta("career_command", "") != command: continue
			if item != "" and button.get_meta("career_event", {}).get("item_id") != item: continue
		else:
			if button.get_meta("npc_action", "") != command: continue
			if item != "" and button.get_meta("npc_payload", {}).get("id") != item: continue
		return button
	return null

func _choose(sheet, command: String, item := "") -> bool:
	var button := _option(sheet, command, item)
	if button != null and sheet._scroll.is_ancestor_of(button):
		sheet._scroll.ensure_control_visible(button)
		await _watch(2)
	return await _click(button, command + " " + item)

func _shown(sheet, text: String) -> bool:
	if text.is_empty(): return false
	for child in sheet._body.get_children():
		if child is Label and child.is_visible_in_tree() and child.text.contains(text):
			return sheet._scroll.get_global_rect().grow(2.0).encloses(child.get_global_rect())
	return false

func _feedback(sheet, label: String, expected: String, frames: int) -> bool:
	var text: String = sheet.panel_snapshot().get("feedback", "")
	if not _check(text.contains(expected) and _shown(sheet, text), "纸面反馈可见：%s %s" % [label, text]): return false
	_mark(label, {"feedback": text})
	await _watch(frames)
	return not failures and _check(_shown(sheet, text), "反馈停留至读完：" + label)

func _talk(id: String, first: bool, voice := false) -> bool:
	var service = main.npc_service
	var prefix := ("intro_" if first else "return_") + id
	_mark(prefix)
	if not await _until(func(): return world.can_address(id), 2 * FPS, "可面对面交谈：" + id): return false
	var actor = world.actor(id)
	if first and not _check(not service.has_talked(id), "未预置问候：" + id): return false
	if voice:
		if not await _until(func(): return main._can_hail(id), 6 * FPS, "实船停稳，能隔水问候"): return false
		await _tap(KEY_J if id == Ticket.CAPTAIN else KEY_H)
	else:
		if first and not await _stand(Ticket.STOPS[id].zone, actor.global_position): return false
		if not await _interact(actor.get_node("NpcInteractable")): return false
	if not await _until(func(): return world.is_modal(), FPS, "居民会话：" + id): return false
	var chat = panel.session
	if not _check(chat.npc_id == id and not chat.in_relay(), "眼前居民本人：" + id): return false
	if first and not _check(service.dialogue_state().get("dialogue_id") == id + "_intro", "初见对白：" + id): return false
	for i in 12:
		var line: Dictionary = service.dialogue_state()
		if not line.active: break
		var text: String = line.page.text
		_mark(prefix + "_%d" % i, {"dialogue": line.dialogue_id, "text": text})
		if not await _until(func(): return not service.dialogue_state().get("typing", false), 3 * FPS, "对白逐字显示"): return false
		var shown: Label = panel.dialogue_view.line_label
		if not _check(shown.is_visible_in_tree() and shown.text == text, "真实对白已显示"): return false
		await _watch(18 if marks.has("ninth_picture") else clampi(ceili(text.length() * 1.15), 36, 54))
		line = service.dialogue_state()
		if line.phase == "WAIT_CHOICE":
			if not await _choose(panel, "choice", line.page.choices[0].id): return false
		else:
			await _tap(KEY_ENTER)
	if voice:
		return _check(service.has_talked(id) and not world.is_modal(), "隔水读完整段后关掉会话：" + id)
	if not _check(service.has_talked(id) and not service.dialogue_state().active and chat.npc_id == id \
			and chat.section == "home" and not chat.in_relay(), "读完问候并进入本人主页：" + id): return false
	_mark(prefix + "_home", {"greeting": panel.dialogue_view.line_label.text})
	await _watch(16)
	return not failures

func _job(id: String, action: String) -> bool:
	if not await _talk(id, true): return false
	if not await _choose(panel, "function"): return false
	var state: Dictionary = career.panel_snapshot()
	return _check(state.open and state.npc_id == id and state.action_id == action and state.view.get("can_execute", false),
		"打开真实职业服务：%s %s" % [id, state.view.get("reason", "")])

func _changed_by(before: Dictionary, amounts: Dictionary, sign: int) -> bool:
	for id in amounts:
		if bag.count(id) != int(before.get(id, 0)) + sign * int(amounts[id]): return false
	return not amounts.is_empty()

func _salvage_and_repair() -> bool:
	if not await _job(SAILOR, "salvage"): return false
	var before: Dictionary = bag.all()
	if not await _choose(career, "repairs"): return false
	if not await _choose(career, "repair_quote", WORN): return false
	var blocked := _option(career, "repair_confirm")
	if not _check(blocked != null and blocked.disabled and _shown(career, "还缺：") and _shown(career, Items.label("parts")), "仓库零件不代扣，缺料可看不可修"): return false
	_mark("short_parts", {"bag": before})
	await _watch(54)
	if not await _choose(career, "cancel") or not await _choose(career, "repair_back"): return false
	if not _check(bag.all() == before and main.ninth_picture.to_dict().repaired.is_empty(), "取消不扣料或推进"): return false
	_mark("salvage_offer", {"bag": before})
	await _watch(22)
	if not await _choose(career, "prepare"): return false
	if not _check(career.panel_snapshot().confirming and bag.all() == before, "委托尚未入账"): return false
	await _watch(21)
	if not await _choose(career, "confirm"): return false
	var result: Dictionary = economy.salvage.last_result()
	if not _check(result.get("ok", false) and result.added.get("parts", 0) > 0 and _changed_by(before, result.added, 1),
			"阿海按真实打捞结果入包"): return false
	if not await _feedback(career, "salvaged", Items.label("parts"), 47): return false
	evidence.salvaged.added = result.added
	if not await _choose(career, "repairs"): return false
	_mark("repairs")
	await _watch(22)
	before = bag.all()
	if not await _choose(career, "repair_quote", WORN): return false
	var state: Dictionary = career.panel_snapshot()
	var quote := {}
	for offer in state.view.get("repairs", []):
		if offer.item_id == WORN: quote = offer
	if not _check(state.confirming and state.repair_id == WORN and not quote.is_empty() and quote.can_execute \
			and quote.output == FIXED and quote.cost.get("parts", 0) > 0 and bag.all() == before \
			and _shown(career, quote.inspect) and _shown(career, quote.stock), "本人旧壶的检查和用料可见，报价不扣料"): return false
	_mark("repair_quote", quote)
	await _watch(73)
	if not await _choose(career, "repair_confirm"): return false
	state = career.panel_snapshot()
	if not _check(state.open and not state.confirming and _option(career, "repair_back") != null \
			and _changed_by(before, quote.cost, -1) and bag.count(WORN) == 0 and bag.count(FIXED) == 1 \
			and main.ninth_picture.to_dict().repaired.has(FIXED), "只扣一次用料和旧壶，修好后留在列表"): return false
	if not await _feedback(career, "repaired", quote.reply, 120): return false
	if not await _choose(career, "close"): return false
	await _watch(10)
	return _check(not career.is_open(), "离开打捞台")

func _gift() -> bool:
	if not await _talk(SAILOR, false): return false
	var before: int = main.npc_service.npc_snapshot(SAILOR).runtime.affinity
	if not await _choose(panel, "gifts"): return false
	_mark("gifts")
	await _watch(19)
	if not await _choose(panel, "gift", FIXED): return false
	var pending: Dictionary = panel.session.confirmation
	if not _check(pending.get("kind") == "gift" and pending.id == FIXED and bag.count(FIXED) == 1 \
			and main.npc_service.npc_snapshot(SAILOR).runtime.affinity == before, "正常礼物确认页尚未成交"): return false
	_mark("gift_confirm", {"item": pending.id, "recipient": panel.session.npc_id, "affinity": before})
	await _watch(26)
	if not await _choose(panel, "confirm"): return false
	var after: int = main.npc_service.npc_snapshot(SAILOR).runtime.affinity
	var memory: Dictionary = main.ninth_picture.to_dict()
	var feedback: String = panel.session.feedback
	if not _check(bag.count(FIXED) == 0 and bag.count(CARGO) == 1 and after - before == 40 \
			and memory.keepsake == FIXED and memory.destination == "gift" and memory.recipient == SAILOR \
			and feedback.contains("亲近度") and feedback.contains("+40") and panel._identity.is_visible_in_tree() \
			and panel._identity.text.contains("亲近度 %d" % after), "阿海本人收到修好的壶，亲近度实际 +40 且显示增量与总值"): return false
	if not await _feedback(panel, "gift_reply", Gifts.reply(SAILOR, FIXED, false), 96): return false
	evidence.gift_reply.affinity = after
	if not await _click(main.hud.command_buttons.close, "结束会面"): return false
	await _watch(6)
	return _check(not world.is_modal(), "结束送礼会话")

func _slot(pool: int) -> Button:
	for button in main.hud.services.slots[pool]:
		if button.get_meta("item_id", "") == CARGO: return button
	return null

func _shipping() -> bool:
	_mark("shipping_box")
	if not await _facility("ShippingBox"): return false
	var view = main.hud.services
	if not await _until(func(): return main.hud._tab == "shipping" and view.is_visible_in_tree(), 3 * FPS, "出货箱口袋"): return false
	var coins: int = bag.count("coins")
	await _watch(17)
	if not await _click(_slot(0), "随身的" + Items.label(CARGO)): return false
	_mark("shipping_price", {"item": CARGO, "coins": coins, "unit_price": Items.sell_price(CARGO)})
	await _watch(31)
	var deposit: Button
	for button in view.action_buttons():
		if button.get_meta("service_action", "") == "deposit" and button.get_meta("amount", 0) == 1:
			deposit = button
			break
	if not await _click(deposit, "放入 1"): return false
	var pending: Dictionary = economy.daily.query()
	var amount: int = pending.expected
	if not _check(pending.items.size() == 1 and pending.items.get(CARGO) == 1 and bag.count(CARGO) == 0 \
			and amount == Items.sell_price(CARGO) and amount > 0 and bag.count("coins") == coins \
			and _slot(1) != null and _slot(1).is_visible_in_tree() and view.caption.text.contains("07:00") \
			and view.total.is_visible_in_tree() and view.total.text.contains("待收 %d" % amount), "出货箱实物和待收可见，装箱不加钱"): return false
	_mark("packed", {"items": pending.items, "total": view.total.text})
	await _watch(44)
	await _tap(KEY_ESCAPE)
	if not _check(not main.hud.is_panel_open(), "收起出货箱"): return false
	var tomorrow: int = clock.day + 1
	var dawn := {"day": tomorrow, "seconds": Schedule.MORNING_SECONDS - 24.0, "day_length": clock.day_length}
	_cut("overnight", {"from": clock.to_dict(), "to": dawn})
	clock.from_dict(dawn)
	_mark("before_seven")
	await _watch(16)
	var corner = main.hud.corner
	if not _check(corner.clock_label.is_visible_in_tree() and corner.clock_label.text.contains("06:59") \
			and economy.daily.query().items == pending.items and bag.count("coins") == coins, "次日 06:59 原货仍在、还没收钱"): return false
	# 只跳到收货前。由 Main → SleepCycle → WorldClock.changed 自然跨过 07:00。
	clock.paused = false
	var crossed := await _until(func(): return clock.seconds >= Schedule.MORNING_SECONDS, 3 * FPS, "自然走到 07:00")
	clock.paused = true
	if not crossed: return false
	await _watch(4)
	var daily: Dictionary = economy.daily.query()
	var receipt: Dictionary = daily.receipt
	var toast: Dictionary = main.hud.toast_snapshot()
	if not _check(daily.items.is_empty() and receipt.get("day") == tomorrow and receipt.items == pending.items \
			and receipt.income == amount and bag.count("coins") == coins + amount and corner.clock_label.text.contains("07:00") \
			and corner.balance.is_visible_in_tree() and corner.balance.text.contains(str(coins + amount)) \
			and main.hud._toast.is_visible_in_tree() and toast.alpha > 0.9 and toast.text.contains("瓶盖 +%d" % amount),
			"07:00 真实收据、收入提示和钱包增量一致"): return false
	_mark("income", {"receipt": receipt, "notice": toast.text, "balance": corner.balance.text})
	await _watch(60)
	return _check(bag.count("coins") == coins + amount and main.ninth_picture.to_dict().destination == "gift",
		"只结算一件杯子，不改壶的去向")

# 同一扇门、同一机位各进一次，先拍出一级主卧供对照。
func _before_room() -> bool:
	_mark("first_door")
	if not await _facility("RoomDoor"): return false
	if not await _until(func(): return main.room_service.inside and not main.room_controller.busy, 6 * FPS, "第一次推门"): return false
	var floor_area: Rect2 = main.room.decoration_surfaces().floor.area
	if not _check(main.room.is_visible_in_tree() and economy.construction.site_level(HOME) == 1 and main.ninth_picture.to_dict().place == "", "扩屋前进门不算待客位置"): return false
	_mark("room_before", {"floor": str(floor_area)})
	await _watch(50)
	if not await _click(main.hud.command_buttons.room_exit, "出门"): return false
	return await _until(func(): return not main.room_service.inside and not main.room_controller.busy, 6 * FPS, "出门回到屋前")

func _build() -> bool:
	if not await _job(BUILDER, "building"): return false
	var construction = economy.construction
	var first: Rect2 = main.room.decoration_surfaces().floor.area
	var quote: Dictionary = career.panel_snapshot().view
	var before: Dictionary = bag.all()
	var reserve: Dictionary = economy.warehouse.all()
	var paid := func() -> bool:
		for item in quote.cost:
			if economy.construction_count(item) != int(before.get(item, 0)) + int(reserve.get(item, 0)) - int(quote.cost[item]): return false
		return not quote.cost.is_empty()
	if not _check(quote.home_level == 1 and quote.cost.get("coins", 0) > 0 and quote.cost == construction.site_next_cost(HOME),
			"木头叔首次扩屋实价"): return false
	_mark("home_quote", {"level": quote.home_level, "cost": quote.cost, "seconds": quote.seconds, "bag": before, "warehouse": reserve})
	await _watch(33)
	if not await _choose(career, "prepare"): return false
	if not _check(career.panel_snapshot().confirming and not construction.is_building(HOME) and bag.all() == before and economy.warehouse.all() == reserve,
			"报价确认前未开工、未支付"): return false
	await _watch(41)
	if not await _choose(career, "confirm"): return false
	if not _check(construction.is_building(HOME) and construction.site_level(HOME) == 1 and paid.call() \
			and main.room.decoration_surfaces().floor.area == first and career.panel_snapshot().view.working,
			"按报价实付瓶盖与材料，施工中房间未扩大"): return false
	if not await _feedback(career, "building", "开工", 40): return false
	var left: float = construction.site_work_left(HOME)
	var skipped := maxf(0.0, left - 1.0)
	_cut("construction", {"site": HOME, "seconds_left": left, "advance_seconds": skipped})
	construction.tick_sites(skipped, HOME)
	if not await _until(func(): return not construction.is_building(HOME) and not career.panel_snapshot().view.working,
			4 * FPS, "施工自然走完最后一秒并刷新职业页"): return false
	await _watch(3)
	if not _check(construction.site_level(HOME) == 2 and paid.call(), "竣工升到二级且没有二次扣费"): return false
	if not await _feedback(career, "completed", "做完了", 42): return false
	if not await _choose(career, "close"): return false
	_mark("door")
	if not await _facility("RoomDoor"): return false
	if not await _until(func(): return main.room_service.inside and not main.room_controller.busy, 6 * FPS, "经房门圆幕回屋"): return false
	var expanded: Rect2 = main.room.decoration_surfaces().floor.area
	if not _check(main.room.is_visible_in_tree() and main.hud.is_room_mode() and expanded.get_area() > first.get_area() and str(first) == evidence.room_before.floor \
			and main.ninth_picture.to_dict().place == "home", "竣工后实际进入扩大的房间并记下回访"): return false
	_mark("room", {"floor_before": str(first), "floor_after": str(expanded)})
	await _watch(63)
	return not failures

func _picture() -> bool:
	var book = main.hud.notebook
	_mark("notebook")
	await _tap(KEY_N)
	if not _check(book.is_visible_in_tree() and main.hud._tab == "notes", "N 打开正式笔记"): return false
	await _watch(10)
	if not await _click(book.categories.overview, "总目录"): return false
	var card: Button
	for page in book.page_count():
		for button in book.cards:
			if button.is_visible_in_tree() and button.get_meta("entry_id", "") == "ninth_picture":
				card = button
				break
		if card != null or book.next.disabled: break
		if not await _click(book.next, "总目录下一页"): return false
	await _watch(13)
	if not await _click(card, "第九幅画"): return false
	if not _check(book.category == "overview" and book.selected == "ninth_picture" and book.detail_title.text == "第九幅画",
			"选中第九幅画，不依赖卡片序号"): return false
	# --skip-title 不补开场或八人问候。只有旧档邀请页才按一次可见按钮，绝不代写回信。
	if book._action == "story:open":
		if not _check(not main._ticket_snapshot().active and book.action_button.text == "翻开旧船票", "旧船票邀请"): return false
		_mark("open_ticket", {"body": book.detail_body.text, "button": book.action_button.text})
		await _watch(44)
		if not await _click(book.action_button, "翻开旧船票"): return false
		await _watch(4)
	var ticket: Dictionary = main._ticket_snapshot()
	var note: Dictionary = ticket.picture
	var memory: Dictionary = main.ninth_picture.to_dict()
	if not _check(ticket.active and ticket.count == 2 and book.selected == "ninth_picture" and book._action != "story:open" \
			and book.detail_body.is_visible_in_tree() and book.detail_body.text == note.body and note.body.contains("阿海") \
			and note.body.contains("木头叔") and book.detail_facts.text == "\n".join(PackedStringArray(note.facts)) \
			and memory.keepsake == FIXED and memory.destination == "gift" and memory.recipient == SAILOR \
			and memory.place == "home" and memory.letter.is_empty(), "当下便笺呈现本人收壶、木屋回访和实际问候进度"): return false
	_mark("ninth_picture", {"title": book.detail_title.text, "body": book.detail_body.text,
		"facts": book.detail_facts.text, "memory": memory, "greetings": ticket.count})
	await _watch(120)
	return _check(book.is_visible_in_tree() and book.selected == "ninth_picture" and book.detail_body.text == note.body,
		"完整停留在当下便笺")

func _leave_room() -> bool:
	if not await _click(main.hud.command_buttons.close, "合起手记"): return false
	if not await _click(main.hud.command_buttons.room_exit, "离开木屋"): return false
	return await _until(func(): return not main.room_service.inside and not main.room_controller.busy, 6 * FPS, "回到屋外")

func _other_greetings() -> bool:
	# 按真实两人当前位置寻找同时听得见又能停船的水面，不改任何交谈或好感数据。
	var captain: Node3D = world.actor(Ticket.CAPTAIN)
	var gardener: Node3D = world.actor(Ticket.GARDENER)
	var water := Vector3.INF
	for i in 32:
		var at := captain.global_position + Vector3.BACK.rotated(Vector3.UP, TAU * i / 32.0) * 13.0
		at.y = main.boat.WATER_LEVEL
		if at.distance_to(gardener.global_position) < 30.0 and main.navigation.is_geometric_water(at.x, at.z) \
				and main.boat.hull_clear_at(Transform3D(Basis.IDENTITY, at)) and main.props.nearest_crate(at, main.props.PICKUP_RADIUS).is_empty():
			water = at
			break
	if not _check(water.is_finite(), "两人都能听见的空水面"): return false
	_mark("two_voices")
	_cut("boat_travel", {"to": _xyz(water)})
	main.actor_controller.restore_pose({"mode": 1})
	main.boat.place_at(water, 0.0)
	main.cam.restore_follow(main.player)
	main.cam.set_distance(21.0)
	main.cam.apply_pose()
	await _watch(30)
	for id in [Ticket.CAPTAIN, Ticket.GARDENER]:
		if not await _talk(id, true, true): return false
		await _watch(8)
	for id in ["npc_bai_shi", "npc_hua_yi", "npc_bao_he"]:
		if not await _talk(id, true): return false
		if not await _click(main.hud.command_buttons.close, "道别"): return false
	return _check(main._ticket_snapshot().count == 7, "七位邻居的问候来自七次完整初见")

func _cafe(reply: bool) -> bool:
	var cafe = main.coffehouse_gameplay
	var stand: Node3D = cafe.counter_destination()
	var prefix := "reply" if reply else "last_guest"
	_mark(prefix + "_seat")
	if not await _stand(Ticket.STOPS[Ticket.Cafe.ID].zone, stand.global_position, stand.global_position): return false
	main.player.rotation.y = stand.global_rotation.y
	if not await _interact(stand.get_parent().get_node("SeatInteraction")): return false
	if not await _until(func(): return main.actor_controller.is_bar_seated(), 2 * FPS, "实际坐上吧凳"): return false
	await _watch(15)
	if main._near_action().get("kind") == "coffee_stand": await _tap(KEY_Q)
	await _tap(KEY_E)
	var hello: String = main.ninth_picture.cafe_line()
	for page in ["hello", "topics", "quiet"]:
		if not await _until(func(): return cafe.is_talking() and cafe.dialogue_snapshot().page.id == page and not cafe.dialogue_snapshot().typing, 4 * FPS, "阿汐：" + page): return false
		var label: Label = main.hud.dialogue.line_label
		if not _check(label.is_visible_in_tree() and label.text == cafe.dialogue_snapshot().page.text, "咖啡屋对白可见"): return false
		if reply and page == "hello" and not _check(not hello.is_empty() and label.text == hello, "真实回音与所选回信一致"): return false
		_mark(prefix + "_" + page, {"text": label.text})
		await _watch(78 if (reply and page == "hello") or (not reply and page == "topics") else 30)
		if page == "topics":
			var quiet: Button
			for button in main.hud.dialogue.choice_buttons:
				if button.text.contains("就坐一会儿"): quiet = button
			if not await _click(quiet, "就坐一会儿"): return false
		else: await _tap(KEY_ENTER)
	if not _check(not cafe.is_talking() and main._ticket_snapshot().count == 8 and main.ninth_picture.to_dict().heard == reply, "完成分支才记下这次对话"): return false
	if main._near_action().get("kind") != "coffee_stand": await _tap(KEY_Q)
	await _tap(KEY_E)
	await _watch(12)
	return _check(not main.actor_controller.is_bar_seated(), "离开咖啡屋座位")

func _select_entry(id: String) -> bool:
	var book = main.hud.notebook
	for card in book.cards:
		if card.is_visible_in_tree() and card.get_meta("entry_id", "") == id:
			if not await _click(card, id): return false
			return _check(book.selected == id and book.detail_body.get_rect().end.y < book.detail_facts.position.y \
				and book.detail_facts.get_rect().end.y < book.action_button.position.y, "文字区无重叠：" + id)
	return _check(false, "没有找到纸页：" + id)

func _letter() -> bool:
	_mark("return_home")
	if not await _facility("RoomDoor"): return false
	if not await _until(func(): return main.room_service.inside and not main.room_controller.busy, 6 * FPS, "推门回家写信"): return false
	await _tap(KEY_N)
	var book = main.hud.notebook
	if not await _click(book.categories.overview, "总目录") or not await _select_entry("return_ticket"): return false
	if not _check(book.detail_body.text == Ticket.CLOSING, "八个人仍有自己的结尾"): return false
	_mark("eight", {"closing": book.detail_body.text})
	await _watch(88)
	if not await _select_entry("ninth_picture"): return false
	await _watch(48)
	if not await _click(book.action_button, "查看回信草稿"): return false
	if not _check(book.category == "letters" and book.entries.size() == 4 and main.ninth_picture.to_dict().letter.is_empty(), "三种回信与晚点写，没有默认提交"): return false
	_mark("drafts")
	await _watch(52)
	if not await _select_entry("letter/stool"): return false
	_mark("stool", {"draft": book.detail_body.text})
	await _watch(56)
	if not await _click(book.action_button, "写下这句话"): return false
	if not _check(book.selected == "ninth_picture" and main.ninth_picture.to_dict().letter == "stool" and book.detail_body.text.contains("今天换我等"), "写完能重读"): return false
	_mark("letter", {"body": book.detail_body.text})
	await _watch(84)
	return await _leave_room()

func _epilogue() -> void:
	if not await _leave_room() or not await _other_greetings(): return
	if not await _cafe(false) or not await _letter() or not await _cafe(true): return
	await _tap(KEY_N)
	var book = main.hud.notebook
	if not await _click(book.categories.overview, "总目录") or not await _select_entry("ninth_picture"): return
	if not _check(book.detail_facts.text.contains(evidence.reply_hello.text) and main.ninth_picture.cafe_line().is_empty() \
			and main._ticket_snapshot().count == 8 and bag.count("coins") == evidence.home_quote.bag.coins - evidence.home_quote.cost.coins, "回音可再读，不再结算"): return
	_mark("echo", {"body": book.detail_body.text, "facts": book.detail_facts.text})
	await _watch(96)

func _route() -> void:
	var shallow: Vector3 = dive.runtime.dive_position()
	_mark("swim")
	await _watch(16)
	if not await _pickup(WORN, "kettle", 43, 31): return
	if not await _pickup(CARGO, "mug", 29, 25): return
	if not await _surface(shallow): return
	if not await _salvage_and_repair(): return
	if not await _gift(): return
	if not await _shipping(): return
	if not await _before_room(): return
	if not await _build(): return
	if await _picture(): await _epilogue()

func _review() -> void:
	_check(marks.has_all(["collect_kettle", "collect_mug", "surface", "ashore", "salvaged", "repair_quote", "repaired",
		"gift_reply", "packed", "before_seven", "income", "room_before", "short_parts", "building", "completed", "room", "ninth_picture",
		"last_guest_topics", "eight", "drafts", "stool", "letter", "reply_hello", "echo"]), "关键镜头齐全")
	_check(not shots.is_empty() and shots.back().drawn - shots.front().drawn == shots.size() - 1, "连续真实绘制帧")
	_check(absf(elapsed - shots.size() / float(FPS)) < 0.15, "引擎步长与 24 fps 一致")
	_check(shots.size() >= 45 * FPS and shots.back().stage == "echo", "完整流程和手记末镜")

func _report() -> void:
	var report := FileAccess.open(OUTPUT.path_join("capture.json"), FileAccess.WRITE)
	if not _check(report != null, "创建同步帧记录"): return
	var data := {"fps": FPS, "width": size.x, "height": size.y, "duration": shots.size() / float(FPS),
		"engine_seconds": elapsed, "conditions": conditions, "cuts": cuts, "marks": marks, "evidence": evidence,
		"checks": checks, "failures": failures, "errors": errors, "frames": shots}
	report.store_string(JSON.stringify(data, "\t"))
	report.flush()
	if report.get_error() != OK: _check(false, "写入同步帧记录失败")
	report.close()

func _finish() -> void:
	print(TAG, " %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _run() -> void:
	if not _check(_isolated(), "仅隔离工程、无存档、真实渲染器") or not _check(
			DirAccess.make_dir_absolute(ProjectSettings.globalize_path(OUTPUT)) == OK, "新建独立帧目录"):
		_finish()
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	dive = main.dive
	economy = root.get_node("Economy")
	bag = economy.inventory
	clock = main.world_clock
	world = main.npc_world_presenter
	panel = world.panel
	career = main.npc_career_panel
	dive.transition_failed.connect(func(reason): _check(false, reason))
	if await _preroll():
		RenderingServer.frame_post_draw.connect(_capture)
		await _route()
		RenderingServer.frame_post_draw.disconnect(_capture)
		if not failures: _review()
	_report()
	current_scene = null
	if is_instance_valid(dive): dive.dispose()
	if is_instance_valid(main): main.free()
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	_finish()
