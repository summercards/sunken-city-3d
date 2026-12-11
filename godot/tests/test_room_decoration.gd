extends SceneTree
## SEA-ROOM-R18–R21：正式 Main、视口输入、物理帧、背包事务与 v4 磁盘往返。

const Items = preload("res://src/inventory/item_db.gd")
const Body = preload("res://src/keepsakes/keepsake_body.gd")
const Save = preload("res://src/save/save_game.gd")
const Snapshot = preload("res://src/keepsakes/keepsake_snapshot.gd")
const SAVE_PATH := "user://room-decoration-fixture.json"
const FLOOR_POINT := Vector3(0.90, 0.0, -0.50)
const CABINET_POINT := Vector3(2.215, 0.78, -0.54)
const CABINET_EDGE := Vector3(2.215, 0.78, -0.93)
const DOOR_POINT := Vector3(0.0, 0.0, 2.10)
# 房间在世界高处，转回局部 y 会有少量 Float32 消减误差；局部两份记录单独用更严的容差。
const LOCAL_EPS := 0.000002
const WORLD_TO_LOCAL_EPS := 0.000020

var checks := 0
var failures := 0
var png_count := 0
var main
var room: Node3D
var camera: Camera3D
var decoration: Node
var bag
var worn := Items.keepsake_id("keepsake_mug", "worn")
var intact := Items.keepsake_id("keepsake_mug", "intact")
var pointer := Vector2.ZERO


func _init() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("[room-decoration] FAIL ", message)
	return ok


func steps(count := 4) -> void:
	for i in count:
		await physics_frame
	await process_frame


func mouse_motion(at: Vector2, mask := 0) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = at - pointer
	event.button_mask = mask
	pointer = at
	root.push_input(event, true)


func mouse_button(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = button
	event.button_mask = (1 << (button - 1)) if down else 0
	event.pressed = down
	root.push_input(event, true)


func click_at(at: Vector2) -> void:
	mouse_motion(at)
	mouse_button(at, true)
	await process_frame
	mouse_button(at, false)
	await steps()


func click_button(button: BaseButton) -> void:
	await click_at(button.get_global_transform_with_canvas() * (button.size * 0.5))


func key_event(code: Key, down: bool, use_input_state := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	if use_input_state:
		# E 和移动查询全局 Input 状态；视口 push_input 只投递事件，不改变该状态。
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	else:
		root.push_input(event, true)


func tap(code: Key, use_input_state := false, hold := 3) -> void:
	key_event(code, true, use_input_state)
	await steps(hold)
	key_event(code, false, use_input_state)
	await steps()


func aim(local: Vector3) -> Dictionary:
	var at := camera.unproject_position(room.to_global(local))
	check(root.get_visible_rect().has_point(at), "房间局部点投影在屏幕内：%s → %s" % [local, at])
	mouse_motion(at)
	await steps()
	return decoration.call("presentation")


func item_button(id: String) -> BaseButton:
	var button := main.find_child("DecorationItem" + id, true, false) as BaseButton
	if button != null and button.is_visible_in_tree():
		return button
	for panel in main.find_children("*", "Control", true, false):
		if panel.has_method("item_button"):
			button = panel.call("item_button", id) as BaseButton
			if button != null and button.is_visible_in_tree():
				return button
	return null


func is_open() -> bool:
	return bool(decoration.call("is_open"))


func select_item(id: String, launcher: BaseButton) -> bool:
	if not is_open():
		await click_button(launcher)
	var button := item_button(id)
	if not check(button != null, "正式列表有可点击条目：" + id):
		return false
	await click_button(button)
	var state: Dictionary = decoration.call("presentation")
	return check(is_open() and str(state.get("item_id", "")) == id, "真实列表点击选中准确品相：%s" % state)


func restore_actor(local: Vector3) -> void:
	var world := room.to_global(local)
	main.actor_controller.restore_pose({"mode": 0, "player": [world.x, world.y, world.z]})
	await steps(6)


func room_bodies() -> Array:
	return main.keepsakes.fixture_state().room


func land_records() -> Array:
	return main.keepsakes.to_dict().land


func matching_pose(actual: Transform3D, expected: Transform3D, position_epsilon := LOCAL_EPS) -> bool:
	return actual.origin.distance_to(expected.origin) <= position_epsilon \
		and actual.basis.orthonormalized().x.distance_to(expected.basis.orthonormalized().x) <= LOCAL_EPS \
		and actual.basis.orthonormalized().y.distance_to(expected.basis.orthonormalized().y) <= LOCAL_EPS \
		and actual.basis.orthonormalized().z.distance_to(expected.basis.orthonormalized().z) <= LOCAL_EPS


func body_matches(body: Node3D, id: String, expected: Transform3D) -> bool:
	return is_instance_valid(body) and room.is_ancestor_of(body) and str(body.get("item_id")) == id \
		and matching_pose(room.global_transform.affine_inverse() * body.global_transform, expected, WORLD_TO_LOCAL_EPS)


func reject_at(local: Vector3, label: String) -> void:
	var before: Dictionary = bag.to_dict()
	var records := land_records()
	var state := await aim(local)
	check(not state.get("valid", true) and not str(state.get("reason", "")).is_empty(), label + "：虚影无效且说明原因：%s" % state)
	await click_at(pointer)
	check(bag.to_dict() == before and land_records() == records, label + "：左键不扣库存、不另寻位置")


func capture(suffix: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await steps(5)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "res://outputs/room-decoration-%s.png" % suffix
	if check(image != null and not image.is_empty() and image.save_png(path) == OK and FileAccess.file_exists(path), "真实渲染写入 " + suffix):
		png_count += 1
		print("[room-decoration] PNG: ", ProjectSettings.globalize_path(path))


func verify_room(launcher: BaseButton, exit_button: BaseButton, save_path: String) -> void:
	check(not launcher.is_visible_in_tree() and not exit_button.is_visible_in_tree() and not is_open(), "室外隐藏室内装饰和出门入口")
	main.room_controller.enter(false)
	if check(main.room_controller.busy, "正常进屋过场开启统一输入门禁"):
		await click_button(launcher)
		check(not is_open() and not main.save_game(save_path, true).ok and not FileAccess.file_exists(save_path), "过场不能打开装饰，也不允许存档")
		var deadline := Time.get_ticks_msec() + 6000
		while main.room_controller.busy and Time.get_ticks_msec() < deadline:
			await process_frame
	if not check(main.room_service.inside and room.is_visible_in_tree(), "正式进屋完成"):
		return
	await restore_actor(Vector3(-0.35, 0, 1.45))
	check(not room.get_node("Shell/WallDoor").visible, "角色已进卧室，前墙正常剖切")
	check(launcher.is_visible_in_tree() and exit_button.is_visible_in_tree() and launcher.get_parent() == exit_button.get_parent(), "室内 HUD 同时给出装饰与出门")

	# 仅夹具通过背包入口改初始库存，游戏中的选物、摆放、拾回均由输入驱动。
	bag.from_dict({"capacity": 12, "counts": {"lettuce_seed": 3}})
	var no_items: Dictionary = bag.to_dict()
	await click_button(launcher)
	check(is_open() and item_button("lettuce_seed") == null and item_button(worn) == null and bag.to_dict() == no_items, "空装饰列表不纳入材料，也不自动发放纪念品")
	var explains_source := false
	for node in main.hud.find_children("*", "Label", true, false):
		if node.is_visible_in_tree() and (node.text.contains("潜水") or node.text.contains("打捞")):
			explains_source = true
	check(explains_source, "无可用道具时可见文案说明从哪里获得纪念品")
	await tap(KEY_ESCAPE)
	check(not is_open(), "Esc 关闭空列表")
	await tap(KEY_B)
	if check(main.hud.is_panel_open(), "B 通过正常入口打开背包模态"):
		await click_button(launcher)
		check(not is_open() and main.hud.is_panel_open(), "背包模态阻止打开装饰")
		await tap(KEY_ESCAPE)
		if main.hud.is_panel_open():
			await tap(KEY_ESCAPE)
	if not check(bag.add(worn, 2).ok and bag.add(intact, 1).ok, "夹具种入同一模型的两种品相（2 件旧、1 件完整）"):
		return
	await click_button(launcher)
	var worn_button := item_button(worn)
	var intact_button := item_button(intact)
	if check(is_open() and worn_button != null and intact_button != null and item_button("lettuce_seed") == null, "实际列表按品相分条，过滤材料"):
		check(worn_button.text.is_empty() and intact_button.text.is_empty()
			and absf(worn_button.size.x - worn_button.size.y) < 0.1
			and absf(intact_button.size.x - intact_button.size.y) < 0.1,
			"左侧目录使用无文字的方形物品图标")
		check(int(worn_button.get("amount")) == 2 and int(intact_button.get("amount")) == 1, "方形图标保留件数角标")
	await capture("01-list")
	if not await select_item(worn, launcher):
		return

	var floor_state := await aim(FLOOR_POINT)
	if not check(floor_state.get("valid", false), "空地板可预览：%s" % floor_state):
		return
	var before_actor: Vector3 = main.player.global_position
	var initial_camera := camera.global_basis.z
	var orbit_start := pointer
	mouse_button(orbit_start, true, MOUSE_BUTTON_RIGHT)
	mouse_motion(orbit_start + Vector2(22, 0), MOUSE_BUTTON_MASK_RIGHT)
	mouse_button(pointer, false, MOUSE_BUTTON_RIGHT)
	await steps()
	check(camera.global_basis.z.distance_to(initial_camera) > 0.01, "装饰预览时右键拖动仍能环视")
	floor_state = await aim(FLOOR_POINT)
	var old_yaw := float(floor_state.get("yaw", INF))
	await tap(KEY_R)
	var rotated: Dictionary = decoration.call("presentation")
	check(absf(absf(angle_difference(old_yaw, float(rotated.get("yaw", INF)))) - PI / 4.0) < LOCAL_EPS, "R 旋转一个 45° 步进：%s" % rotated)
	await tap(KEY_RIGHT, true, 12)
	var nudged: Dictionary = decoration.call("presentation")
	check(nudged.get("valid", false) and nudged.get("pose") != rotated.get("pose"), "方向键微调有效候选：%s → %s" % [rotated, nudged])
	check(main.player.global_position.distance_to(before_actor) < 0.01, "方向键在装饰中不驱动角色走路")
	await tap(KEY_E, true)
	await tap(KEY_T, true)
	check(land_records().is_empty() and room_bodies().is_empty() and bag.count(worn) == 2, "装饰中的普通 E/T 不拾取、丢出或扣库存")
	await tap(KEY_ESCAPE)
	check(not is_open() and land_records().is_empty() and bag.count(worn) == 2, "Esc 丢弃候选且不扣库存")

	if not await select_item(worn, launcher):
		return
	await aim(FLOOR_POINT)
	root.focus_exited.emit() # 合成窗口信号，不夺取操作系统焦点。
	await steps()
	check(not is_open() and land_records().is_empty() and bag.count(worn) == 2, "窗口失焦丢弃候选且不扣库存")
	root.focus_entered.emit()
	await steps()
	if not await select_item(worn, launcher):
		return
	var bed: Vector3 = main.room_service.bed_position
	await reject_at(bed + Vector3(0, 0.44, 0), "床铺")
	await reject_at(DOOR_POINT, "保留门道")
	await reject_at(CABINET_EDGE, "柜面边缘（轮廓越界）")
	await reject_at(room.to_local(main.player.global_position) + Vector3.UP * 0.45, "角色占位")
	var before_stock_change: Dictionary = bag.to_dict()
	var stocked_preview := await aim(FLOOR_POINT)
	check(stocked_preview.get("valid", false), "库存竞争前已有有效预览")
	check(bag.exchange({worn: 2}, {}).ok, "夹具在预览与提交之间拿走同品相库存")
	await click_at(pointer)
	check(land_records().is_empty() and bag.count(worn) == 0 and bag.count(intact) == 1, "确认重验库存失败，不消耗其它品相、不生成实体")
	if is_open():
		await tap(KEY_ESCAPE)
	bag.from_dict(before_stock_change)
	if not await select_item(worn, launcher):
		return
	floor_state = await aim(FLOOR_POINT)
	await tap(KEY_R)
	floor_state = decoration.call("presentation")
	if not check(floor_state.get("valid", false) and is_equal_approx(absf(float(floor_state.get("yaw", INF))), PI / 4.0), "旋转后空地板仍有可提交预览：%s" % floor_state):
		return
	await capture("02-valid-preview")
	var at := pointer
	for i in 3:
		mouse_button(at, true)
		mouse_button(at, false)
	await steps(10)
	var rows := land_records()
	if not check(rows.size() == 1 and room_bodies().size() == 1 and bag.count(worn) == 1 and bag.count(intact) == 1 and bag.count("lettuce_seed") == 3,
		"同帧连点只提交一次，只扣所选旧品相一件：%s" % str(rows)):
		return
	var floor_pose := Snapshot.unpack_pose(rows[0].pose)
	check(rows[0].space == "room" and rows[0].item_id == worn and rows[0].placed \
		and Vector2(floor_pose.origin.x, floor_pose.origin.z).distance_to(Vector2(FLOOR_POINT.x, FLOOR_POINT.z)) < 0.0001 \
		and absf(angle_difference(floor_pose.basis.get_euler().y, float(floor_state.yaw))) < LOCAL_EPS,
		"地板提交采用指到的局部坐标和预览角度，不另寻位置：%s" % rows[0])
	var body: RigidBody3D = room_bodies()[0]
	check(body.freeze and body.is_visible_in_tree() and body_matches(body, worn, floor_pose), "提交生成稳定且可见的正式实体")
	# 房间陈设与家园海底共用同一展示尺寸，不另缩一件。
	var span := Items.collectible_display_span(worn)
	var shown: Vector3 = body.call("visual_bounds").size
	check(span >= 1.699 and absf(maxf(shown.x, maxf(shown.y, shown.z)) - span) <= 0.002,
		"房间实体使用家园海底的展示尺寸：悬空 %.3f m / 配置 %.3f m" % [maxf(shown.x, maxf(shown.y, shown.z)), span])

	# 若提交后仍保留候选，以 Esc 回到入口；不规定产品提交后的列表关闭策略。
	if is_open():
		await tap(KEY_ESCAPE)
	if not await select_item(intact, launcher):
		return
	await reject_at(FLOOR_POINT, "已摆纪念品占位")
	# 放大到海底尺寸后，矮柜台面装不下整件摆件；不静默缩小，改为提示改放地面。
	var cabinet_state := await aim(CABINET_POINT)
	check(not cabinet_state.get("valid", true) and str(cabinet_state.get("reason", "")).contains("矮柜台面"),
		"海底尺寸的摆件不再挤上矮柜台面并说明原因：%s" % cabinet_state)
	await click_at(pointer)
	check(land_records().size() == 1 and bag.count(intact) == 1, "柜面无效点不扣库存、不生成实体")
	var second_point := Vector3(1.2, 0, 0.9)
	var second_state := await aim(second_point)
	if not check(second_state.get("valid", false), "空地板仍可放下第二件同尺寸摆件：%s" % second_state):
		return
	await click_at(pointer)
	rows = land_records()
	if not check(rows.size() == 2 and room_bodies().size() == 2 and bag.count(worn) == 1 and bag.count(intact) == 0,
		"第二块地板提交增加一个完整品相实体，只扣同品相一件：%s" % str(rows)):
		return
	var cabinet_pose := Snapshot.unpack_pose(rows[1].pose)
	check(Vector2(cabinet_pose.origin.x, cabinet_pose.origin.z).distance_to(Vector2(second_point.x, second_point.z)) < 0.0001,
		"第二件实体落在地板指定点，而不是另寻位置：%s" % cabinet_pose)

	if is_open():
		await tap(KEY_ESCAPE)
	if not await select_item(worn, launcher):
		return
	var candidate := await aim(Vector3(-0.4, 0, 0.3))
	check(candidate.get("valid", false), "另留一个有效的未确认候选用于存档排除：%s" % candidate)
	await tap(KEY_F5)
	check(is_open() and FileAccess.file_exists(save_path), "装饰候选打开时，真实 F5 走正式存档而不关闭预览")
	var on_disk := Save.read(save_path, main.save_registry)
	if not check(on_disk.get("ok", false), "隔离文件经正式 registry 校验可读：%s" % on_disk.get("reason", "")):
		return
	var snapshot: Dictionary = on_disk.snapshot
	var disk_rows: Array = snapshot.keepsakes.land
	if not check(int(snapshot.version) == 4 and snapshot.room.inside and disk_rows.size() == 2 and bag.count(worn) == 1,
		"v4 keepsakes.land 只有两件已提交实体，未确认候选既不保存也不消耗"):
		return
	check(disk_rows[0].space == "room" and disk_rows[1].space == "room" and disk_rows[0].item_id == worn and disk_rows[1].item_id == intact \
		and matching_pose(Snapshot.unpack_pose(disk_rows[0].pose), floor_pose) \
		and matching_pose(Snapshot.unpack_pose(disk_rows[1].pose), cabinet_pose), "磁盘按房间局部精度保留两件摆设的 ID、品相、位置和朝向")
	main.room_controller.exit(true)
	await steps()
	check(not main.room_service.inside and not is_open() and not body.is_visible_in_tree(), "离房清除候选，已提交实体在室外不显示")
	main.room_controller.enter(true)
	await steps()
	check(body.is_visible_in_tree() and body_matches(body, worn, floor_pose) and room_bodies().size() == 2, "重进房间原位显示已提交实体")
	await verify_reload_and_pickup(launcher, save_path, disk_rows, floor_pose, cabinet_pose)
	await verify_pedestal_and_block(launcher)


## 已摆陈设阻挡角色；容器类摆件当底座，其他摆件可以放在它的顶面上。
func verify_pedestal_and_block(launcher: BaseButton) -> void:
	await restore_actor(Vector3(-0.35, 0, 1.45))
	if is_open(): await tap(KEY_ESCAPE)
	var pedestal_id := Items.keepsake_id("keepsake_question_box", "intact")
	var top_id := Items.keepsake_id("keepsake_compass", "intact")
	check(Items.collectible_supports(pedestal_id) and not Items.collectible_supports(worn),
		"总表只把容器类摆件登记成底座")
	if not check(bag.add(pedestal_id, 1).ok and bag.add(top_id, 1).ok, "夹具种入底座与上层摆件"):
		return
	var base_spot := Vector3.INF
	if not await select_item(pedestal_id, launcher):
		return
	for candidate: Vector3 in [Vector3(-1.5, 0, 1.0), Vector3(-1.2, 0, 0.2), Vector3(1.5, 0, -0.6),
			Vector3(0.2, 0, -1.4), Vector3(-1.9, 0, 1.8)]:
		var state := await aim(candidate)
		if state.get("valid", false) and str(state.get("surface", "")) == "floor":
			base_spot = candidate
			break
	if not check(base_spot.is_finite(), "找到可放底座的开阔地面"):
		return
	var before := room_bodies().size()
	await click_at(pointer)
	var bases := room_bodies()
	var pedestal: RigidBody3D = null
	for candidate in bases:
		if str(candidate.get("item_id")) == pedestal_id: pedestal = candidate
	if not check(bases.size() == before + 1 and is_instance_valid(pedestal), "底座已作为正式陈设生成"):
		return
	check((pedestal.collision_layer & (1 << 19)) != 0, "已摆底座进入角色阻挡层")
	var motor: CharacterBody3D = main.actor_controller.actor
	check((motor.collision_mask & (1 << 19)) != 0, "角色移动掩码包含陈设阻挡层")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = motor.collision_mask
	query.transform = Transform3D(Basis.IDENTITY, pedestal.global_position + Vector3.UP * 0.8)
	check(not room.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty(),
		"角色胶囊与已摆摆件真实相交，不能再穿过去")

	if not await select_item(top_id, launcher):
		return
	var envelope: Dictionary = pedestal.placement_envelope()
	var bounds: AABB = envelope.bounds
	var top_point: Vector3 = pedestal.global_transform * Vector3(bounds.get_center().x, bounds.end.y, bounds.get_center().z)
	var on_top := await aim(room.to_local(top_point + Vector3.UP * 0.01))
	check(on_top.get("valid", false) and str(on_top.get("surface", "")) == "pedestal"
		and str(on_top.get("target", "")).contains("顶面"), "指向底座顶面得到可叠放的候选：%s" % on_top)
	await click_at(pointer)
	var rows := land_records()
	var stacked: Dictionary = {}
	var stacked_body: RigidBody3D = null
	for row: Dictionary in rows:
		if str(row.item_id) == top_id: stacked = row
	for candidate in room_bodies():
		if str(candidate.get("item_id")) == top_id: stacked_body = candidate
	if not check(not stacked.is_empty() and rows.size() == before + 2 and is_instance_valid(stacked_body),
		"上层摆件独立提交为第二件陈设：%d" % rows.size()):
		return
	var sb: AABB = stacked_body.placement_envelope().bounds
	var pedestal_top := (pedestal.global_transform * Vector3(bounds.get_center().x, bounds.end.y, bounds.get_center().z)).y
	var shown_bottom := (stacked_body.global_transform * Vector3(sb.get_center().x, sb.position.y, sb.get_center().z)).y
	check(absf(shown_bottom - pedestal_top) < 0.05, "上层摆件底面落在底座顶面：%.3f vs %.3f" % [shown_bottom, pedestal_top])
	await capture("04-pedestal")

	# 有摆件压着时不能收回底座；先收上层，再收底座。
	await restore_actor(Vector3(0.0, 0, 1.95))
	if is_open(): await tap(KEY_ESCAPE)
	await click_button(launcher)
	var pedestal_screen := camera.unproject_position(pedestal.call("focus_point"))
	await click_at(pedestal_screen)
	var reclaim_button := main.find_child("ReclaimDecoration", true, false) as BaseButton
	var body_count := room_bodies().size()
	if check(reclaim_button != null and reclaim_button.is_visible_in_tree(), "装饰模式可以选中底座"):
		await click_button(reclaim_button)
		check(room_bodies().size() == body_count and is_instance_valid(pedestal), "底座上有摆件时拒绝收回")
	# 收回上层后再收底座。
	if is_instance_valid(stacked_body):
		if is_open(): await tap(KEY_ESCAPE)
		await click_button(launcher)
		var stacked_before := room_bodies().size()
		var stacked_screen := camera.unproject_position(stacked_body.call("focus_point"))
		await click_at(stacked_screen)
		var again := main.find_child("ReclaimDecoration", true, false) as BaseButton
		if again != null and again.is_visible_in_tree(): await click_button(again)
		check(room_bodies().size() == stacked_before - 1 and not is_instance_valid(stacked_body),
			"上层摆件可以单独收回")
	if is_instance_valid(pedestal):
		if is_open(): await tap(KEY_ESCAPE)
		await click_button(launcher)
		await click_at(camera.unproject_position(pedestal.call("focus_point")))
		var final_button := main.find_child("ReclaimDecoration", true, false) as BaseButton
		if final_button != null and final_button.is_visible_in_tree(): await click_button(final_button)
	check(room_bodies().size() == before and not is_instance_valid(pedestal), "上层收走后底座可以正常收回")
	if is_open(): await tap(KEY_ESCAPE)


func verify_reload_and_pickup(launcher: BaseButton, save_path: String, disk_rows: Array, floor_pose: Transform3D, cabinet_pose: Transform3D) -> void:
	await restore_actor(Vector3(-0.35, 0, 1.45))
	if not await select_item(worn, launcher):
		return
	await aim(Vector3(-0.4, 0, 0.3))
	var restored: Dictionary = main.load_game(save_path)
	await steps()
	if not check(restored.get("ok", false) and not is_open() and main.room_service.inside and room_bodies().size() == 2,
		"正常读档关闭候选并回到有两件实体的卧室：%s" % restored.get("reason", "")):
		return
	var bodies := room_bodies()
	check(bodies[0].is_visible_in_tree() and bodies[1].is_visible_in_tree() \
		and body_matches(bodies[0], worn, floor_pose) and body_matches(bodies[1], intact, cabinet_pose), "读档后实际模型在房间局部同位同向")
	await restore_actor(Vector3(-0.35, 0, 1.45))
	if DisplayServer.get_name() != "headless":
		var old_distance := float(camera.get("distance"))
		camera.call("set_distance", old_distance * 0.82)
		camera.call("apply_pose")
		await capture("03-restored-room")
	var again: Dictionary = main.load_game(save_path)
	await steps()
	var again_rows := land_records()
	if not check(again.get("ok", false) and again_rows.size() == 2 and room_bodies().size() == 2 \
		and bag.count(worn) == 1 and bag.count(intact) == 0, "同一正式存档重复恢复不追加实体或库存"):
		return
	for i in 2:
		check(int(again_rows[i].uid) == int(disk_rows[i].uid) and again_rows[i].item_id == disk_rows[i].item_id \
			and matching_pose(Snapshot.unpack_pose(again_rows[i].pose), Snapshot.unpack_pose(disk_rows[i].pose)), "重复恢复不漂移或更换 UID：%d" % i)

	var target: RigidBody3D = room_bodies()[0]
	await restore_actor(Vector3(floor_pose.origin.x, 0, floor_pose.origin.z + 0.57))
	var toward := target.global_position - Vector3(main.player.global_position.x, target.global_position.y, main.player.global_position.z)
	main.player.set_preview_yaw(atan2(toward.x, toward.z))
	await steps(5)
	main.interactor.refresh_now()
	check(target.get_node_or_null("PickupTrigger") == null and not main.interactor.candidates().has(target),
		"关闭装饰后普通摆件没有拾取入口")
	var before: Dictionary = bag.to_dict()
	bag.from_dict({"capacity": 1, "counts": {"lettuce_seed": 1}})
	var full: Dictionary = bag.to_dict()
	check(bag.slots_used() == bag.capacity(), "收回夹具实际占满背包")
	await tap(KEY_E, true, 12)
	check(bag.to_dict() == full and room_bodies().size() == 2 and is_instance_valid(target) \
		and body_matches(target, worn, floor_pose), "装饰关闭后走近摆件按 E 不拾取")
	bag.from_dict(before)
	await click_button(launcher)
	check(is_open(), "从房间重新打开装饰以收回已摆物")
	var target_screen := camera.unproject_position(target.global_position + Vector3.UP * 0.18)
	await click_at(target_screen)
	var reclaim_button := main.find_child("ReclaimDecoration", true, false) as BaseButton
	check(reclaim_button != null and reclaim_button.is_visible_in_tree(), "装饰模式点击已摆物进入收回操作，而不是关闭后拾取")
	bag.from_dict({"capacity": 1, "counts": {"lettuce_seed": 1}})
	var reclaim_full: Dictionary = bag.to_dict()
	await click_button(reclaim_button)
	check(bag.to_dict() == reclaim_full and room_bodies().size() == 2 and is_instance_valid(target), "装饰模式收回遇到满包时保留原实体")
	bag.from_dict(before)
	await click_button(reclaim_button)
	check(bag.count(worn) == 2 and room_bodies().size() == 1 and not is_instance_valid(target),
		"装饰模式按钮收回正确品相并移除实体：bag=%s bodies=%d target=%s reclaim=%s" % [bag.to_dict(), room_bodies().size(), is_instance_valid(target), reclaim_button.visible])
	var shelf_item: RigidBody3D = room_bodies()[0]
	await restore_actor(Vector3(cabinet_pose.origin.x - 1.30, 0, cabinet_pose.origin.z))
	main.player.set_preview_yaw(PI * 0.5)
	await steps()
	check(shelf_item.get_node_or_null("PickupTrigger") == null, "柜面摆件关闭后也不注册普通拾取")
	if is_open(): await tap(KEY_ESCAPE)
	check(not is_open(), "收回后可正常关闭装饰")


func verify_cold_start() -> void:
	var bodies := room_bodies()
	var records := land_records()
	if not check(main.room_service.inside and room.is_visible_in_tree() and not main.room_controller.busy \
			and not is_open() and records.size() == 2 and bodies.size() == 2, "新进程由 Main 启动读档恢复卧室与两件陈设"):
		return
	check(bag.count(worn) == 1 and bag.count(intact) == 0 and bag.count("lettuce_seed") == 3, "冷启动恢复库存，未确认候选没有消耗")
	var saved := Save.read(SAVE_PATH, main.save_registry)
	if not check(saved.ok and saved.snapshot.keepsakes.land.size() == 2, "冷启动使用同一个完整的 v4 存档"):
		return
	for i in 2:
		var disk: Dictionary = saved.snapshot.keepsakes.land[i]
		var local := Snapshot.unpack_pose(disk.pose)
		check(disk.space == "room" and disk.placed and int(records[i].uid) == int(disk.uid) \
			and bodies[i].freeze and bodies[i].is_visible_in_tree() and body_matches(bodies[i], disk.item_id, local),
			"冷启动实际实体保持品相、UID、房间局部位置和角度：%s" % disk.item_id)


func run() -> void:
	var cold := OS.get_cmdline_user_args().has("--room-decoration-restart")
	var user_dir := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var isolated := bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		and user_dir.begins_with("sea-verification/") and not ".." in user_dir.split("/") \
		and user_dir.get_file() in ["room-decoration", "visual-room-decoration"]
	for arg in OS.get_cmdline_user_args():
		if arg == "--load" or arg.begins_with("--load=") or arg.begins_with("--savepath=") or arg == "--saveshot":
			isolated = false
	if check(isolated, "仅允许 runner 隔离目录，不接受用户存档覆盖路径"):
		if not check(FileAccess.file_exists(SAVE_PATH) == cold, "只有冷启阶段才能消费隔离种档"):
			quit(1)
			return
		var scene := load("res://scenes/main.tscn") as PackedScene
		if check(scene != null, "加载正式 Main 场景"):
			main = scene.instantiate()
			main._autosave_on = false
			main._save_path = SAVE_PATH
			root.add_child(main)
			var economy := root.get_node("Economy")
			economy.set_process(false)
			bag = economy.inventory
			await steps(9)
			room = main.room
			camera = main.cam
			decoration = main.get("room_decoration") as Node
			var launcher := main.hud.command_buttons.get("room_decorate") as BaseButton
			var exit_button := main.hud.command_buttons.get("room_exit") as BaseButton
			if check(decoration != null and decoration.has_method("is_open") and decoration.has_method("presentation") \
				and launcher != null and exit_button != null, "Main 装配正式装饰控制器与两个 HUD 按钮"):
				if cold: verify_cold_start()
				else: await verify_room(launcher, exit_button, SAVE_PATH)
			main.queue_free()
			await process_frame
	if DisplayServer.get_name() != "headless":
		check(png_count == 4, "必须有列表、有效虚影、恢复后的房间、底座叠放四张实拍")
		print("[room-decoration] %d PNG" % png_count)
	print("[room-decoration] %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
