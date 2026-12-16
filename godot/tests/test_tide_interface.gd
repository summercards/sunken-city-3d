extends "res://tests/test_reef_trip.gd"
## 正式家园潜水 HUD。鼠标事件由视口命中控件，菜单打开时保持世界暂停。

var hud
var actions: Dictionary
var navigating := false


func allowed_fixture() -> bool:
	var user_dir := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	if not bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		or not user_dir.begins_with("sea-verification/") or ".." in user_dir.split("/") \
		or user_dir.get_file() != "visual-tide-interface":
		return false
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--load" or arg.begins_with("--load=") or arg.begins_with("--savepath=") or arg == "--saveshot":
			return false
	return true


func _click(button: BaseButton) -> void:
	var point := button.get_global_rect().get_center()
	if check(button.is_visible_in_tree() and not button.disabled and root.get_visible_rect().has_point(point),
			"可见且可点 " + str(button.name)):
		_click_at(point)


# 同一窗口、同一画布取海面真实角标，不用另一套设置过 content_scale_size 的截屏来推算。
var surface_diameter := 0.0
var surface_rim := 0


# Measure the inner edge of the cream rim in the rendered middle scanline, not the hit rect.
func _rim_span(image: Image, button: Button) -> int:
	var scale := Vector2(image.get_size()) / root.get_visible_rect().size
	var center := Vector2i(button.get_global_rect().get_center() * scale)
	var radius := surface_diameter * scale.x / 2.0
	var span := 0
	for side in [-1, 1]:
		var hit := 0
		for offset in range(roundi(radius * 0.68), ceili(radius + 1)):
			var pixel := image.get_pixel(center.x + side * offset, center.y)
			if minf(pixel.r, minf(pixel.g, pixel.b)) > 0.65:
				hit = offset
				break
		if not hit: return 0
		span += hit
	return span


func _reference(label: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	print(TAG, " ", label, " viewport=", root.get_visible_rect().size, " image=", image.get_size())
	check(image.save_png(output.get_base_dir().path_join(label + ".png")) == OK, "保存对照 " + label)
	return image


func _surface_reference() -> void:
	var corner = main.hud.corner
	var button = corner.buttons.bag
	_move_to(root.get_visible_rect().size * 0.5)
	corner.set_expanded(true)
	button.release_focus()
	for i in 6: await process_frame
	check(button.is_visible_in_tree() and not button.hovered, "海面背包处于非悬停状态")
	surface_diameter = 68.0 * button.get_global_transform().get_scale().x
	print(TAG, " surface bag=", button.get_global_rect(), " diameter=", surface_diameter)
	var image := await _reference("surface")
	surface_rim = _rim_span(image, button)
	check(surface_rim > 0, "海面背包实拍中可见两侧奶油内圈")
	corner.set_expanded(false)


func _shot(label: String, count: int) -> void:
	named += 1
	print(TAG, " ", frame, " ", label)
	for i in count:
		await process_frame
		if not paused and subject != null:
			if navigating:
				ctrl.step_swim(DT)
				var pos: Vector3 = map.dive_position()
				var dir: Vector3 = pos.direction_to(subject.global_position)
				var right: Vector3 = dir.cross(Vector3.UP).normalized()
				camera.global_position = pos - dir * 3.28 - right * 2.74 + Vector3.UP * 1.16
				camera.look_at(subject.global_position.lerp(pos, 0.48) - right * 0.85)
			else: pose()
			trip._process(DT)
			trip.visual.sample_presentation(DT)
		if full:
			cues()
			var voice = hud._voice
			if voice.playing:
				if last_clip.get(voice) != voice.stream:
					sounds.append([frame, voice.volume_db, voice.stream])
					last_clip[voice] = voice.stream
			else: last_clip.erase(voice)
		await RenderingServer.frame_post_draw
		if full or i == count - 1:
			var file := "%05d.jpg" % frame if full else "%02d_%s.jpg" % [named, label]
			var result := root.get_texture().get_image().save_jpg(output.path_join(file), 0.94)
			if result == OK:
				images += 1
			else:
				check(false, "保存失败 " + file)
		frame += 1


func _fish() -> bool:
	var fish: Node3D = trip.animals.silver
	travel(fish, 7.0)
	_click(actions.sonar)
	await _shot("sonar", 22)
	check(trip.tracking == fish, "声呐定位青花鱼")
	for tool in ["net", "bell", "speargun"]:
		_click(actions[tool])
		await _shot(tool, 16)
		check(trip.gear == ["speargun", "net", "bell"].find(tool) and actions[tool].selected and
				not trip.casting, "按钮高亮、切换工具且不穿透 " + tool)
	_click(actions.speargun)
	await _shot("stow", 8)
	check(trip.gear == -1 and hud.presentation_snapshot().action == KEY_J and actions.interact.icon_id == "speargun",
			"空手也能直接用渔枪")
	_click_at(root.get_visible_rect().size * Vector2(0.28, 0.55))
	check(trip.gear == -1 and not trip.casting and not ctrl.route.is_empty(), "空手点空水只导航")
	ctrl.cancel_navigation()
	_click_at(camera.unproject_position(fish.global_position))
	if not check(trip.gear == 0 and trip.casting == fish and ctrl.route.is_empty(), "空手点鱼自动使用渔枪，不触发导航"): return false
	await _shot("capture", 12)
	check(fish.landed and fish.reaction_progress() < 1.0, "一次点击即出现命中反馈")
	await _shot("landed", 14)
	if not check(fish.landed and session.dive_bag_total() == 0, "命中后仍须靠近拾取"): return false
	var pin := camera.unproject_position(fish.global_position)
	var badge: Vector2 = trip.hud.badge_position(fish, pin, map.dive_position().distance_to(fish.global_position))
	check(badge.distance_to(pin) > 34.0, "手形标记避开鱼身，点标记不会误中鱼身热区")
	_click_at(badge)
	check(not ctrl.route.is_empty() and not trip.salvage.active, "点远处拾取标记只靠近")
	navigating = true
	await _shot("approach", 56)
	navigating = false
	check(session.dive_bag_total() == 0, "抵达后仍等待拾取")
	if not check(trip.salvage.near == fish and hud.presentation_snapshot().action == KEY_G,
			"游近青花鱼出现拾取入口"): return false
	_click(actions.interact)
	await _shot("pickup", 12)
	check(trip.salvage.active == fish, "拾取动作进行中")
	await _shot("reward", 17)
	await _shot("stowed", 25)
	return check(fish.retired and session.dive_bag_total() == 1 and session._bag.count("fish_mackerel") == 1,
			"鼠标拾取一条青花鱼并入包")


func _jelly_click() -> void:
	key(KEY_X)
	var jelly: Node3D = trip.animals.jelly
	travel(jelly, 5.6)
	await _shot("jelly", 18)
	var top := camera.unproject_position(jelly.global_position + Vector3.UP * 0.87)
	_click_at(top)
	if not check(trip.casting == jelly and trip.gear == 0 and ctrl.route.is_empty(), "空手点水母伞部直接使用渔枪"): return
	await _shot("jelly_hit", 14)
	var pin := camera.unproject_position(jelly.global_position)
	var badge: Vector2 = trip.hud.badge_position(jelly, pin, map.dive_position().distance_to(jelly.global_position))
	check(jelly.landed and absf(badge.x - pin.x) > jelly.screen_radius(camera, pin), "水母拾取标记让开收伞动作")
	_click_at(badge)
	check(not ctrl.route.is_empty() and not trip.salvage.active and session.dive_bag_total() == 1, "水母侧标可点，只靠近不结算")
	ctrl.cancel_navigation()


func _supply() -> void:
	key(KEY_X)
	var s = trip.salvage
	closeup = true
	subject = s.stations.keys()[1]
	map.debug_teleport(subject.global_position + Vector3(-0.55, 1.05, 1.24))
	await _shot("supply", 18)
	_click(actions["case"])
	await _shot("locate", 14)
	check(trip.tracking == subject and s.near == subject, "补给声呐定位身边的氧气瓶箱")
	_click_at(camera.unproject_position(s.point(subject)) + Vector2(44,-42))
	await _shot("opening", 16)
	check(s.active == subject and s.action == "open", "实机开箱")
	await _shot("contents", 39)
	check(s.stations[subject].open and s.reserve == 0, "开箱后物品仍在箱内")
	_click(actions.interact)
	await _shot("bottle", 27)
	check(s.reserve == 1 and session.dive_bag_total() == 1, "取出补给，临时氧气瓶不占电包")
	map.air.air = 28.0
	await _shot("oxygen_warning", 18)
	var warn: Dictionary = hud.presentation_snapshot()
	check(warn.oxygen > 0.15 and warn.oxygen <= 0.30 and warn.color == Color("e08b4a") and
			"氧气偏低" in warn.text and actions.bottle.amount == "1", "橙色提醒保留可用氧气瓶数量")
	map.air.air = 13.0
	await _shot("low_oxygen", 31)
	var state: Dictionary = hud.presentation_snapshot()
	check(state.oxygen > 0 and state.oxygen < 0.15 and state.color == Color("d4573f") and s.low_ping and "氧气危急" in state.text,
			"HUD 与场内低氧预警一致")
	_click(actions.bottle)
	await _shot("breathing", 17)
	check(s.using_bottle, "鼠标使用氧气瓶")
	await _shot("recovered", 28)
	check(s.reserve == 0 and hud.presentation_snapshot().oxygen > 0.35, "氧气恢复并消耗一次补给")


func _inventory() -> void:
	# 第一格是上一段正式取得的鱼。其余七格只供隔离展示，绝不提交丢弃。
	for item in ["fish_bream", "fish_football", "fish_puffer", "fish_sea_butterfly", "soil", "fish_surgeon", "pearl"]:
		check(session._bag.add(item), "电包预览 " + item)
	var original: String = session.dive_bag_signature()
	var oxygen: float = map.air.air
	_click(actions.bag)
	await _shot("bag", 34)
	if not check(paused and hud._bag_panel.visible and not hud._menu.visible and
			session.dive_bag_slots() == 8 and hud._bag_buttons.size() == 8, "点击电包暂停并显示八格"): return
	var items: Array = session.dive_bag_entries()
	for i in items.size():
		var slot = hud._bag_buttons[i]
		check(slot.is_visible_in_tree() and not slot.disabled and root.get_visible_rect().encloses(slot.get_global_rect())
				and slot.icon_id == items[i].id and slot.amount == str(items[i].count), "格内图标与数量 " + str(items[i].label))
	_click(hud._bag_buttons[5])
	await _shot("selected", 26)
	check(hud._bag_selected == 5 and items[5].id == "soil", "点击第六格查看海底土壤")
	var before: String = hud._bag_discard.text
	_click(hud._bag_discard)
	await _shot("confirm", 28)
	check(hud.confirming and hud._bag_discard.text != before and session.dive_bag_signature() == original,
			"首次丢弃只请求确认")
	check(is_equal_approx(oxygen, map.air.air), "查看电包期间不扣氧")
	key(KEY_TAB)
	await process_frame
	check(not paused and not hud._bag_panel.visible and session.dive_bag_signature() == original, "Tab 取消确认并返回潜水")
	key(KEY_B)
	await process_frame
	check(paused and hud._bag_panel.visible and not hud.confirming, "B 打开电包，已清除上次丢弃确认")
	key(KEY_B)
	await process_frame
	check(not paused and not hud._bag_panel.visible, "B 关闭电包")
	# Only discard the real item, never one of the seven display fixtures.
	var real_before: int = bag.count("fish_mackerel")
	key(KEY_B)
	for i in 9: await process_frame
	_click(hud._bag_buttons[0])
	_click(hud._bag_discard)
	check(hud.confirming and bag.count("fish_mackerel") == real_before, "确认前保留实际渔获")
	_click(hud._bag_discard)
	check(not hud.confirming and session.dive_bag_slots() == 7 and bag.count("fish_mackerel") == real_before - 1,
			"二次确认从电包和真实库存各移除一尾")
	key(KEY_B)
	await process_frame


func _pause_menu() -> void:
	key(KEY_ESCAPE)
	await _shot("pause", 38)
	check(paused and hud._menu.visible and hud.menu_buttons.surface.is_visible_in_tree(), "Esc 暂停并提供上浮")
	_click(hud.menu_buttons.resume)
	await process_frame
	check(not paused and not hud._menu.visible, "鼠标继续潜水")
	_click(actions.pause)
	await process_frame
	check(paused and hud._menu.visible, "鼠标暂停")
	key(KEY_ESCAPE)
	await _shot("resume", 19)
	check(not paused and not hud._menu.visible, "Esc 继续潜水")
	for dims in [Vector2i(960,540),Vector2i(1024,768),Vector2i(1280,720)]:
		root.size = dims
		for j in 3: await process_frame
		for id in ["speargun","net","bell","sonar","case","lamp","bottle","bag","pause"]:
			var button = actions[id]
			var target: Rect2 = button.get_global_rect()
			check(root.get_visible_rect().encloses(target),"分辨率 %s 控件 %s" % [dims,id])
			var diameter: float = 68.0 * button.icon_scale * button.get_global_transform().get_scale().x
			check(is_equal_approx(diameter, surface_diameter) and diameter <= target.size.x,
					"常驻圆与同画布海面背包等径且不超出热区 " + id)
			var side := 74 if id in ["speargun", "net", "bell"] else 60
			check(button.size == Vector2.ONE * side, "原生点击区域不缩小 " + id)
		await _reference("dive-%dx%d" % [dims.x, dims.y])
	_click(hud._surface_button)
	await process_frame
	check(session.auto_surfacing(), "深处点击上浮开始返程")


func verify() -> void:
	root.size = Vector2i(1280, 720)
	output = OS.get_environment("WILD_OUT")
	if output.is_empty(): output = "res://outputs"
	output = output.path_join("frames")
	DirAccess.make_dir_recursive_absolute(output)
	await _surface_reference()
	if not await enter(): return
	trip = map.get_node("ReefTrip")
	ctrl = map.dive_controller
	camera = trip.camera
	hud = map.get_node("DiveMapHUD")
	actions = hud.action_buttons
	for id in ["bag", "pause", "speargun", "net", "bell", "sonar", "case", "bottle", "interact", "lamp"]:
		if not check(actions.get(id) is BaseButton, "动作按钮 " + id): return
	await _shot("swim", 34)
	check(trip.gear == 0 and actions.speargun.selected and not actions.bell.selected and not actions.net.selected,
			"家园入水时只选中飞鱼渔枪")
	var image := await _reference("swim")
	for id in ["bag", "speargun", "net", "bell"]:
		var rim := _rim_span(image, actions[id])
		print(TAG, " ", id, " inner rim px=", rim, " surface=", surface_rim)
		check(rim > 0 and absi(rim - surface_rim) <= 2, "实拍内圈与海面相差不超过两个像素 " + id)
	var light_before: bool = map.air.lamp
	_click(actions.lamp)
	await _shot("lamp", 17)
	check(map.air.lamp != light_before and hud.presentation_snapshot().lamp_on == map.air.lamp, "点击头灯切换实际照明状态")
	var lamp: Rect2 = actions.lamp.get_global_rect()
	var edge := Vector2(lamp.position.x + 2, lamp.get_center().y)
	check(edge.distance_to(lamp.get_center()) > surface_diameter / 2, "点位在新圆外、原按钮内")
	_click_at(edge)
	await process_frame
	check(map.air.lamp == light_before, "圆外留白仍可点击头灯")
	# 之后沿用家园实拍的固定步长与跟拍镜头，输入和结算仍走正式链路。
	ctrl.set_process(false)
	ctrl.set_physics_process(false)
	trip.set_process(false)
	trip.visual.set_process(false)
	if not await _fish(): return
	await _jelly_click()
	await _supply()
	await _inventory()
	await _pause_menu()
	paused = false
	check(images == (frame if full else named), "逐帧输出或每个视角一张图")
	if full: write_cues()
	print(TAG, " frames=", frame, " images=", images, " bag=", session.dive_bag_signature())
