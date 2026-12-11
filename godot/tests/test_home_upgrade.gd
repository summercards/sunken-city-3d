extends SceneTree

const Save = preload("res://src/save/save_game.gd")
const Snapshot = preload("res://src/keepsakes/keepsake_snapshot.gd")
const Body = preload("res://src/keepsakes/keepsake_body.gd")
const Items = preload("res://src/inventory/item_db.gd")
const LAND_LAYER := 8192
const LV3_SLOT := "user://home-upgrade-lv3.json"
const PENDING_SLOT := "user://home-upgrade-test.json"
const SITE := "home_cabin"
const BUILDER := "npc_nan_zhi"
const RESTART_SLOT := "user://home-upgrade-restart.json"
const RESTART_MANIFEST := "user://home-upgrade-restart-expected.json"
var main: Node
var economy: Node
var phase := "suite"
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--home-upgrade-phase="):
			phase = arg.trim_prefix("--home-upgrade-phase=")
	if not _check(phase in ["suite", "seed", "restart"], "住宅升级阶段仅允许 suite/seed/restart"):
		await _finish()
		return
	economy = root.get_node("Economy")
	if phase == "restart":
		_check(economy.construction.site_level(SITE) == 1 and not economy.construction.is_building(SITE),
			"冷启动挂载 Main 前的 Autoload 仍是默认施工状态")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	await physics_frame
	await process_frame
	await physics_frame
	await process_frame
	var room: Node3D = main.room
	var construction = economy.construction
	var bag = economy.inventory
	var panel = main.npc_career_panel
	if phase == "restart":
		await _run_restart(room)
		await _finish()
		return
	var bed: Vector3 = main.room_service.bed_position
	var entry: Vector3 = room.entry_position()
	var base_room_pose := room.global_transform
	var first_area: Rect2 = room.decoration_surfaces().floor.area
	var base_furniture := _fixed_furniture(room.get_node("Furnishings"))
	await 	await _check_lv1_window(room)
	bag.set_count("coins", 80)
	bag.set_count("wood", 20)
	bag.set_count("parts", 12)
	_check_unreleased_orders([4, 5], "Lv1 越级")
	bag.set_count("coins", 19)
	if not _open_builder():
		await _finish()
		return
	var view: Dictionary = panel.panel_snapshot().view
	_check(view.cost == {"coins":20, "wood":4, "parts":2} and view.coins == 19 and "瓶盖" in view.reason, "quote and shortfall use the real wallet")
	var blocked := _button("prepare")
	_check(blocked != null and blocked.disabled and not construction.is_building(SITE), "insufficient currency cannot order construction")
	bag.set_count("coins", 80)
	_press("refresh")
	_press("prepare")
	_check(panel.panel_snapshot().confirming and bag.count("coins") == 80, "opening confirmation does not charge")
	await _shot("01_quote")
	_press("cancel")
	_check(not panel.panel_snapshot().confirming and bag.count("coins") == 80, "cancel does not charge")
	_press("prepare")
	bag.set_count("coins", 19)
	_press("confirm")
	_check(not construction.is_building(SITE) and bag.count("wood") == 20 and bag.count("parts") == 12, "recheck funds on confirmation with no partial payment")
	bag.set_count("coins", 80)
	_press("refresh")
	_press("prepare")
	var button := _button("confirm")
	if button == null:
		await _finish()
		return
	var callback: Callable = button.pressed.get_connections()[0].callable
	_press("confirm")
	callback.call()
	_check(bag.count("coins") == 60 and bag.count("wood") == 16 and bag.count("parts") == 10, "double submit deducts exactly one quote")
	_check(construction.site_level(SITE) == 1 and construction.is_building(SITE) and room.decoration_surfaces().floor.area == first_area, "space only expands on completion")
	_check(not main._npc_career_command("building", {"id":"upgrade_home", "npc_id":BUILDER, "expected_level":1}).ok, "standalone career command cannot order")
	panel.close()
	var before: float = construction.site_work_left(SITE)
	await create_timer(0.25).timeout
	_check(construction.site_work_left(SITE) < before, "default scope ticks while dialogue is closed")
	_check(Save.write(PENDING_SLOT, main).ok, "in-progress construction writes via the official save")
	var pending: Dictionary = Save.read(PENDING_SLOT, main.save_registry)
	_check(pending.ok and Save.restore(main, pending.snapshot).ok and construction.is_building(SITE) and bag.count("coins") == 60, "restore resumes paid work without charging again")
	main.room_controller.enter(true)
	await physics_frame
	var player_position: Vector3 = main.player.global_position
	economy.tick_sites(60.0)
	_check(construction.site_level(SITE) == 2 and not construction.is_building(SITE), "completion installs level 2")
	_check(main.player.global_position.distance_to(player_position) < 0.05, "completion while inside does not move the player")
	await _check_room(room, first_area, 0.75, -2.85, -3.25)
	await _check_rear_wing_collision_closed(room, "Lv2 室内", false)
	var legacy_item: Dictionary = await _place_fixture("floor", Vector2(1.55, -2.85))
	var legacy_rows: Array = main.keepsakes.to_dict().land.duplicate(true)
	_check(legacy_item.get("ok", false) and legacy_rows.size() == 1, "existing Lv2 decoration placed before expansion")
	await _shot("02_bedroom_lv2")
	main.room_controller.exit(true)
	await physics_frame
	if not _open_builder():
		await _finish()
		return
	view = panel.panel_snapshot().view
	_check(view.home_level == 2 and view.cost == {"coins":45, "wood":9, "parts":5}, "following tier has its own quote")
	_check(not construction.begin_site_upgrade(SITE, 1).ok and bag.count("coins") == 60, "stale level quote is rejected without charging")
	_press("prepare")
	_press("confirm")
	_check(construction.is_building(SITE) and bag.count("coins") == 15, "second tier is also paid")
	panel.close()
	economy.tick_sites(60.0)
	main.room_controller.enter(true)
	await _check_room(room, first_area, 1.5, -3.55, -4.0)
	await _check_rear_wing(room)
	_check(main.keepsakes.to_dict().land == legacy_rows, "upgrade preserves existing decoration records")
	await _check_quick_place(room)
	for id: String in ["reading_floor", "craft_floor"]:
		var surface: Dictionary = room.decoration_surfaces()[id]
		var center: Vector2 = surface.area.get_center()
		var item := Items.keepsake_id("keepsake_mug", "intact") if id == "reading_floor" else Items.keepsake_id("keepsake_mug", "worn")
		var yaw := PI / 4.0 if id == "reading_floor" else -PI / 4.0
		var placed: Dictionary = await _place_fixture(id, center, item, yaw)
		_check(placed.get("ok", false), "actual decoration committed in " + id + " " + str(placed))
		var denied: Dictionary = await _place_fixture(id, Vector2(center.x, -4.55))
		_check(not denied.get("ok", false), "doorway placement rejected in " + id)
	_check(room.global_transform.is_equal_approx(base_room_pose) and room.entry_position() == entry and main.room_service.bed_position == bed, "room root, doorway and original layout remain in place")
	await _shot("03_bedroom_lv3")
	var complete := Save.encode(main)
	var expected_rows: Array = complete.keepsakes.land
	_check(expected_rows.size() == 3, "Lv3 JSON 包含原卧室、阅读室、手作间各一件陈设")
	var sizes := _check_room_entities(room, expected_rows, {}, "写盘前")
	var fixed := _fixed_furniture(room.get_node("RearWing/Furnishings"))
	_check(base_furniture == _fixed_furniture(room.get_node("Furnishings")) and fixed.size() == 7
		and fixed.has("ReadingTeaTable") and fixed.has("ReadingStool") and fixed.has("CraftWorkbench"),
		"保留原家具；阅读室有茶几和木凳，手作间有工作台，两间均有柜和灯")
	for id: String in ["ReadingTeaTable", "ReadingStool", "CraftWorkbench"]:
		var body := room.get_node("RearWing/Furnishings/" + id + "Solid") as StaticBody3D
		var point := room.to_local(body.global_position)
		_check(_land_ray(room, point + Vector3.UP, point).get("collider") == body, id + " has actual furniture collision")
	var slot := RESTART_SLOT if phase == "seed" else LV3_SLOT
	var saved := Save.write(slot, main)
	var disk := Save.read(slot, main.save_registry)
	if not _check(saved.ok and disk.ok and int(disk.version) == 4 and not disk.migrated,
		"Lv3 经官方 v4 JSON 写盘与完整注册表读回：" + str(disk.get("reason", ""))):
		await _finish()
		return
	_check(disk.snapshot.keepsakes == _json(complete.keepsakes)
		and disk.snapshot.economy.inventory == _json(complete.economy.inventory), "磁盘完整保留收藏品记录与背包")
	_check_unreleased_orders([3], "Lv3 未开放工单")
	_check_unreleased_snapshots(disk.snapshot)
	await _check_legacy_lv3_fixture(room, disk.snapshot)
	_check(main.load_game(slot).ok and main.room_service.inside and construction.site_level(SITE) == 3,
		"从磁盘恢复完整 Lv3，替换历史夹具而非叠加实体")
	await physics_frame
	await process_frame
	_check_completed_state(room, disk.snapshot, sizes, "Lv3 JSON 恢复")
	_check(base_furniture == _fixed_furniture(room.get_node("Furnishings")) and fixed == _fixed_furniture(room.get_node("RearWing/Furnishings")),
		"磁盘恢复后新旧固定陈设的实际局部姿态和尺寸不变")
	if phase == "seed" and failures == 0: _write_restart_manifest(disk.snapshot, sizes)
	main.room_controller.exit(true)
	await _check_rear_wing_collision_closed(room, "Lv3 室外", true)
	if _open_builder():
		_check(_button("prepare") == null and not bool(panel.panel_snapshot().view.can_execute), "no charge at max level")
		panel.close()
	_check(pending.ok and Save.restore(main, pending.snapshot).ok and room.decoration_surfaces().floor.area == first_area, "older and uncompleted levels do not retain the enlarged shell")
	await _finish()

func _check_lv1_window(room: Node3D) -> void:
	main.room_controller.enter(true)
	await _check_rear_wing_collision_closed(room, "Lv1 室内", false)
	var pane := room.get_node_or_null("Shell/WallWindow/Visual/窗玻璃") as MeshInstance3D
	var wall := room.get_node("Shell/WallCollision")
	var sun := room.get_node("Lights/WindowSun") as SpotLight3D
	if _check(pane != null and pane.mesh != null and pane.is_visible_in_tree(), "Lv1 后窗玻璃是可见的正式网格"):
		var glass := pane.get_active_material(0) as ShaderMaterial
		_check(glass != null and bool(glass.get_shader_parameter("interior_glass"))
			and float(glass.get_shader_parameter("alpha_value")) < 0.2, "Lv1 后窗采用透明室内玻璃")
		var center := room.to_local(pane.to_global(pane.get_aabb().get_center()))
		var opening := _land_ray(room, center + Vector3.BACK * 0.3, center + Vector3.FORWARD * 0.3)
		var sill := center - Vector3.UP * 0.95
		_check(opening.is_empty() and _land_ray(room, sill + Vector3.BACK * 0.3, sill + Vector3.FORWARD * 0.3).get("collider") == wall,
			"Lv1 窗洞射线穿过开口，但窗台下方命中实体后墙")
	main.daylight_rig.set_preview(9.0)
	await process_frame
	await process_frame
	_check(sun.is_visible_in_tree() and sun.light_energy > 0.5, "Lv1 白天后窗有真实定向日光")
	await _shot("04_bedroom_lv1_window")
	main.daylight_rig.clear_preview()
	main.room_controller.exit(true)
	await physics_frame

func _land_ray(room: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	return room.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(room.to_global(from), room.to_global(to), LAND_LAYER))

func _check_rear_wing_collision_closed(room: Node3D, label: String, built: bool) -> void:
	await physics_frame
	await process_frame
	var wing := room.get_node("RearWing") as Node3D
	var bodies := wing.find_children("*", "StaticBody3D", true, false)
	var surfaces: Dictionary = room.decoration_surfaces()
	_check(wing.is_visible_in_tree() == (built and main.room_service.inside)
		and surfaces.has("reading_floor") == built and surfaces.has("craft_floor") == built,
		label + "：后翼不可见，承托登记与竣工状态一致")
	var active: Array[String] = []
	for body: StaticBody3D in bodies:
		if body.collision_layer != 0: active.append(str(body.name))
	_check(not bodies.is_empty() and active.is_empty(), label + "：所有后翼地板、墙体和家具碰撞层关闭 " + str(active))
	for id in ["reading_floor", "craft_floor"]:
		var floor := wing.get_node("FloorSupport/" + id) as StaticBody3D
		var point := room.to_local(floor.global_position)
		_check(_land_ray(room, point + Vector3.UP * 0.55, point - Vector3.UP * 0.25).is_empty(),
			label + "：物理射线不命中 " + id)
	var divider := wing.get_node("WallBodies/DividerBody") as StaticBody3D
	var mid := room.to_local(divider.global_position)
	_check(_land_ray(room, mid + Vector3.LEFT * 0.65, mid + Vector3.RIGHT * 0.65).is_empty(),
		label + "：物理射线穿过关闭的隔墙")

func _check_unreleased_orders(levels: Array, label: String) -> void:
	var construction = economy.construction
	for level: int in levels:
		var before: Dictionary = main.save_registry.capture()
		var result: Dictionary = construction.begin_site_upgrade(SITE, level)
		_check(not result.ok and main.save_registry.capture() == before,
			"%s：拒绝 expected_level=%d，库存、施工、布局和陈设不变" % [label, level])

func _check_unreleased_snapshots(complete: Dictionary) -> void:
	var before: Dictionary = main.save_registry.capture()
	for level in [4, 5, 3]:
		var invalid := complete.duplicate(true)
		# 夹带合法的库存变更，避免部分恢复仍被误判为原子拒绝。
		invalid.economy.inventory.counts.coins = int(invalid.economy.inventory.counts.coins) + 9
		if level == 3:
			invalid.economy.site_work[SITE] = {"left": 10.0, "total": 18.0}
		else:
			invalid.economy.site_levels[SITE] = level
		var label := "Lv3 未开放工单" if level == 3 else "伪造 Lv%d 竣工" % level
		_check(not Save.decode(JSON.stringify(invalid)).ok and not Save.restore(main, invalid).ok
			and main.save_registry.capture() == before, label + "：拒绝 v4 JSON 和整档恢复，状态不变")

func _check_legacy_lv3_fixture(room: Node3D, complete: Dictionary) -> void:
	if not _check(not complete.keepsakes.land.is_empty(), "历史夹具有真实旧卧室陈设作为模板"): return
	var fixture := complete.duplicate(true)
	var row: Dictionary = fixture.keepsakes.land[0].duplicate(true)
	# 旧三级主卧已到 -4.0；当时没有后翼门道。保留实际地面摆件高度，挪到现今的右后门净空内。
	var point := Vector2(1.25, -3.48)
	row.pose[0] = point.x
	row.pose[2] = point.y
	row.safe[0] = point.x
	row.safe[2] = point.y
	fixture.keepsakes.land = [row]
	var body := Body.make(str(row.item_id), false, Body.display_span(str(row.item_id)))
	var envelope: AABB = body.placement_envelope().bounds
	body.free()
	var scale: float = room.uniform_scale()
	var footprint := Rect2(point + Vector2(envelope.position.x, envelope.position.z) / scale,
		Vector2(envelope.size.x, envelope.size.z) / scale)
	var clearances: Array = room.room_door_clearances()
	_check(Rect2(-2.42, -3.92, 4.84, 6.34).encloses(footprint)
		and clearances.size() == 3 and clearances[2].intersects(footprint), "历史摆件完整位于旧三级地板，但与新增后门净空重叠")
	if not _check(Save.restore(main, fixture).ok, "加载历史Lv3后沿摆件夹具而不改存档版本"): return
	await physics_frame
	await process_frame
	var denied := await _place_fixture("floor", point, str(row.item_id))
	_check(not denied.ok and "门口通道" in str(denied.reason), "相同位置拒绝新摆放，但不应重验旧陈设")
	var path := "user://home-upgrade-legacy-lv3.json"
	if not _write_json(path, fixture): return
	var disk := Save.read(path, main.save_registry)
	if not _check(disk.ok and int(disk.version) == 4 and not disk.migrated and main.load_game(path).ok,
		"历史三级后沿夹具通过原版号 v4 正式读档"): return
	await physics_frame
	await process_frame
	_check_completed_state(room, disk.snapshot, {}, "历史 Lv3 后沿摆件")

func _fixed_furniture(parent: Node) -> Dictionary:
	var result := {}
	for node: Node3D in parent.get_children():
		if node.find_children("*", "MeshInstance3D", true, false).is_empty(): continue
		result[str(node.name)] = node.transform
	return result

func _check_room_entities(room: Node3D, rows: Array, sizes: Dictionary, label: String) -> Dictionary:
	var bodies: Array = main.keepsakes.fixture_state().room
	_check(bodies.size() == rows.size(), label + "：实际房间实体数量与 JSON 一致")
	var actual_sizes := {}
	for row: Dictionary in rows:
		var uid := str(int(row.uid))
		var found: RigidBody3D = null
		for body: RigidBody3D in bodies:
			if int(body.get_meta("keepsake_uid", 0)) == int(row.uid):
				found = body
				break
		if not _check(is_instance_valid(found), label + "：存在实际实体 UID=" + uid): continue
		var expected := Snapshot.unpack_pose(row.pose)
		var actual_basis := room.global_basis.orthonormalized().inverse() * found.global_basis
		var shape := found.get_node_or_null("PhysicsCollision") as CollisionShape3D
		_check(found.get_parent() == main.keepsakes.room_root and found.is_visible_in_tree() and found.freeze
			and (found.collision_layer & Body.DECOR_LAYER) != 0 and shape != null and shape.shape != null and not shape.disabled
			and str(found.item_id) == str(row.item_id) and row.space == "room" and bool(row.placed)
			and room.to_local(found.global_position).distance_to(expected.origin) < 0.00002 and actual_basis.is_equal_approx(expected.basis),
			label + "：实体的品相、局部位置、朝向与物理状态一致，UID=" + uid)
		var bounds: AABB = found.visual_bounds()
		var size := bounds.size
		actual_sizes[uid] = Snapshot.pack_vector(size)
		_check(size[size.max_axis_index()] > 0.0 and (sizes.is_empty()
			or (sizes.has(uid) and size.is_equal_approx(Snapshot.unpack_vector(sizes[uid])))), label + "：实体尺寸不变，UID=" + uid)
	return actual_sizes

func _check_completed_state(room: Node3D, expected: Dictionary, sizes: Dictionary, label: String) -> void:
	var captured := Save.encode(main)
	var surfaces: Dictionary = room.decoration_surfaces()
	_check(economy.construction.site_level(SITE) == 3 and not economy.construction.is_building(SITE)
		and main.room_service.inside and room.is_visible_in_tree() and surfaces.has("reading_floor") and surfaces.has("craft_floor"),
		label + "：恢复已竣工的 Lv3 室内布局")
	_check(_json(captured.economy.inventory) == _json(expected.economy.inventory)
		and _json(captured.economy.warehouse) == _json(expected.economy.warehouse) and _json(captured.room) == _json(expected.room),
		label + "：背包、仓库与房间记录不变")
	var keepsakes: Dictionary = _json(captured.keepsakes)
	var actual_rows: Array = keepsakes.land
	var expected_rows: Array = expected.keepsakes.land
	keepsakes.erase("land")
	var metadata: Dictionary = expected.keepsakes.duplicate(true)
	metadata.erase("land")
	_check(keepsakes == metadata and actual_rows.size() == expected_rows.size(), label + "：收藏品元数据与记录数完整")
	for index in mini(actual_rows.size(), expected_rows.size()):
		var actual: Dictionary = actual_rows[index].duplicate(true)
		var wanted: Dictionary = expected_rows[index].duplicate(true)
		var pose := Snapshot.unpack_pose(actual.pose)
		var wanted_pose := Snapshot.unpack_pose(wanted.pose)
		var safe := Snapshot.unpack_vector(actual.safe)
		var wanted_safe := Snapshot.unpack_vector(wanted.safe)
		for key in ["pose", "safe"]:
			actual.erase(key)
			wanted.erase(key)
		_check(actual == wanted and pose.origin.distance_to(wanted_pose.origin) < 0.00002
			and pose.basis.is_equal_approx(wanted_pose.basis) and safe.distance_to(wanted_safe) < 0.00002,
			label + "：恢复后序列化的全部陈设字段一致，UID=" + str(wanted.uid))
	_check_room_entities(room, expected_rows, sizes, label)

func _json(value: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(value))

func _write_json(path: String, data: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null, "写入隔离测试夹具 " + path): return false
	file.store_string(JSON.stringify(data))
	file.close()
	return true

func _write_restart_manifest(snapshot: Dictionary, sizes: Dictionary) -> void:
	_write_json(RESTART_MANIFEST, {"seed_pid": OS.get_process_id(), "slot_sha256": FileAccess.get_sha256(RESTART_SLOT),
		"pending_sha256": FileAccess.get_sha256(PENDING_SLOT), "snapshot": snapshot, "sizes": sizes})
	print("[home-upgrade-seed] pid=", OS.get_process_id(), " slot=", ProjectSettings.globalize_path(RESTART_SLOT))

func _run_restart(room: Node3D) -> void:
	if not _check(FileAccess.file_exists(RESTART_SLOT) and FileAccess.file_exists(PENDING_SLOT)
		and FileAccess.file_exists(RESTART_MANIFEST), "冷启动共享种子进程写出的隔离档与期望文件"): return
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(RESTART_MANIFEST))
	if not _check(manifest is Dictionary and manifest.has_all(["seed_pid", "slot_sha256", "pending_sha256", "snapshot", "sizes"]),
		"冷启动期望文件完整"): return
	_check(int(manifest.seed_pid) != OS.get_process_id(), "冷启动确实发生在不同进程")
	_check(not main._save_protected and main._save_path == RESTART_SLOT, "Main 启动时读取正式 Lv3 槽位，无需测试手动恢复")
	_check_completed_state(room, manifest.snapshot, manifest.sizes, "冷启动 Lv3")
	for id in ["reading_floor", "craft_floor"]:
		var floor := room.get_node("RearWing/FloorSupport/" + id) as StaticBody3D
		var point := room.to_local(floor.global_position) + Vector3.FORWARD * 0.8
		_check(_land_ray(room, point + Vector3.UP * 0.25, point - Vector3.UP * 0.25).get("collider") == floor,
			"冷启动恢复后翼真实楼板：" + id)
	var pending := Save.read(PENDING_SLOT, main.save_registry)
	if not _check(pending.ok and main.load_game(PENDING_SLOT).ok, "新进程也能读取已付款未竣工的 v4 档"): return
	var construction = economy.construction
	_check(construction.site_level(SITE) == 1 and construction.is_building(SITE)
		and is_equal_approx(construction.site_work_left(SITE), float(pending.snapshot.economy.site_work[SITE].left))
		and _json(economy.inventory.to_dict()) == pending.snapshot.economy.inventory,
		"新进程恢复旧档的已付款工单及剩余工时，不补收材料或费用")
	_check(FileAccess.get_sha256(RESTART_SLOT) == str(manifest.slot_sha256)
		and FileAccess.get_sha256(PENDING_SLOT) == str(manifest.pending_sha256), "冷启动不回写种子存档")
	print("[home-upgrade-restart] seed_pid=", manifest.seed_pid, " restart_pid=", OS.get_process_id())

func _check_quick_place(room: Node3D) -> void:
	var id := Items.keepsake_id("keepsake_mug", "worn")
	var bag = economy.inventory
	var previous: Array = main.keepsakes.to_dict().land.duplicate(true)
	bag.set_count(id, 1)
	await _quick_place_from(room, Vector3(-1.25, 0.0, -3.48), Vector3.FORWARD, id)
	_check(bag.count(id) == 1 and main.keepsakes.held_id() == id and main.keepsakes.to_dict().land == previous,
		"V at the rear doorway leaves both the carried item and inventory unchanged")
	await _quick_place_from(room, Vector3(-1.25, 0.0, -5.52), Vector3.FORWARD, id)
	var bodies: Array = main.keepsakes.fixture_state().room
	if _check(bag.count(id) == 0 and bodies.size() == previous.size() + 1, "V places on a clear reading room floor"):
		var body: RigidBody3D = bodies.back()
		var at := room.to_local(body.global_position)
		var area: Rect2 = room.decoration_surfaces().reading_floor.area
		_check(body.freeze and area.has_point(Vector2(at.x, at.z)), "V creates a fixed item actually inside the new room")
		main.room_decoration.open()
		await physics_frame
		_check(main.keepsakes.reclaim_room_decoration(body).ok and bag.count(id) == 1,
			"quick placement can be reclaimed in the usual editor")
		main.room_decoration.close()
	var clear := room.to_global(Vector3(0.25, 0, -3.40))
	main.actor_controller.restore_pose({"mode": 0, "player": [clear.x, clear.y, clear.z]})
	for frame in 4: await physics_frame

func _quick_place_from(room: Node3D, local: Vector3, facing: Vector3, id: String) -> void:
	var start := room.to_global(local)
	main.actor_controller.restore_pose({"mode": 0, "player": [start.x, start.y, start.z]})
	for frame in 4: await physics_frame
	var direction := room.global_basis * facing
	var pivot: Node3D = main.player.body_pivot
	pivot.global_rotation.y = atan2(direction.x, direction.z)
	_check(main.keepsakes.equip(id).ok and main.actor_controller.state_id() == "ashore_idle", "equip at a grounded V fixture")
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_V
		event.keycode = KEY_V
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	for frame in 5: await physics_frame

func _place_fixture(surface: String, point: Vector2, id := "keepsake_mug_worn", yaw := 0.0) -> Dictionary:
	var bag = economy.inventory
	bag.set_count(id, 1)
	main.room_decoration.open()
	await physics_frame
	var result: Dictionary = main.keepsakes.place_room_decoration(id, surface, point, yaw)
	_check(bag.count(id) == (0 if result.get("ok", false) else 1), "placement inventory is atomic: " + surface)
	main.room_decoration.close()
	await physics_frame
	return result

func _check_room(room: Node3D, base: Rect2, extra: float, rear_z: float, wall_z: float) -> void:
	await physics_frame
	await process_frame
	var area: Rect2 = room.decoration_surfaces().floor.area
	_check(is_equal_approx(area.size.y, base.size.y + extra) and is_equal_approx(area.end.y, base.end.y), "new back strip is an actual decorating surface")
	var goal_x := 0.25
	var goal := room.to_global(Vector3(goal_x, 0, rear_z))
	var space := room.get_world_3d().direct_space_state
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(goal + Vector3.UP * 0.5, goal - Vector3.UP * 0.35, 8192))
	_check(floor_hit.get("collider") == room.get_node("Shell/Floor/RoomFloorCollision"), "new back strip has real footing")
	var wall_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(goal + Vector3.UP, room.to_global(Vector3(0.25, 0.45, wall_z - 0.2)), 8192))
	var back_wall_ok: bool = wall_hit.get("collider") == room.get_node("Shell/WallCollision") and room.to_local(wall_hit.get("position", Vector3.ZERO)).z < -2.5
	if extra > 1.0:
		var rear_walls: Array = room.decoration_surfaces().wall_bodies
		back_wall_ok = (wall_hit.get("collider") == room.get_node("Shell/WallCollision") or wall_hit.get("collider") in rear_walls) and room.to_local(wall_hit.get("position", Vector3.ZERO)).z < -3.85
	_check(back_wall_ok, "back wall collider moved with the shell")
	var walk_start: Vector3 = room.to_global(Vector3(0.25, 0, 1.5))
	_check(not room.ground_space.native_route(walk_start, goal).is_empty(), "native ground route enters the expansion")
	var actor: CharacterBody3D = main.player
	main.set_physics_process(false)
	main.actor_controller.restore_pose({"mode":0, "player":[walk_start.x, walk_start.y, walk_start.z]})
	await physics_frame
	var delta := 1.0 / Engine.physics_ticks_per_second
	for frame in 260:
		var offset := goal - actor.global_position
		offset.y = 0.0
		if offset.length() < 0.13: break
		main.actor_controller.set_move_intent(offset.normalized())
		main.actor_controller.tick(delta)
		if frame % 8 == 0: await physics_frame
	main.actor_controller.set_move_intent(Vector3.ZERO)
	main.set_physics_process(true)
	print("[home-walk] target=", room.to_local(goal), " final=", room.to_local(actor.global_position), " grounded=", actor.ground_contact, " state=", main.actor_controller.state_id(), " route=", room.ground_space.native_route(walk_start, goal).size())
	_check(actor.ground_contact and actor.global_position.distance_to(goal) < 0.18, "player capsule actually walks into the expansion")

func _check_rear_wing(room: Node3D) -> void:
	var surfaces: Dictionary = room.decoration_surfaces()
	for id in ["reading_floor", "craft_floor"]:
		_check(surfaces.has(id), "Lv3 exposes independent decoration surface " + id)
		var floor: Dictionary = surfaces.get(id, {})
		var center: Vector2 = (floor.get("area", Rect2()) as Rect2).get_center()
		var target := room.to_global(Vector3(center.x, 0.0, center.y))
		var hit := room.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(target + Vector3.UP * 0.5, target - Vector3.UP * 0.35, 8192))
		_check(hit.get("collider") == floor.get("body"), "independent real support " + id)
		_check(not room.ground_space.native_route(room.to_global(Vector3(0, 0, -3.0)), target).is_empty(), "route to " + id)
	var doors: Array = room.room_door_clearances()
	_check(doors.size() == 3, "two rear door clearances plus front door")
	for id in ["reading_floor", "craft_floor"]:
		var area: Rect2 = surfaces[id].area
		_check(not doors[1].has_point(area.get_center()) and not doors[2].has_point(area.get_center()), "door clearance leaves room center free: " + id)
		var center := area.get_center()
		var near := room.to_global(Vector3(center.x, 0, -3.40))
		var target := room.to_global(Vector3(center.x, 0, center.y))
		var actor: CharacterBody3D = main.player
		main.set_physics_process(false)
		# Start in the old bedroom; walk via its clear center and then the actual doorway.
		var start := room.to_global(Vector3(0.25, 0, -3.40))
		main.actor_controller.restore_pose({"mode":0, "player":[start.x,start.y,start.z]})
		await physics_frame
		await _walk_segment(near)
		await _walk_segment(target)
		_check(actor.ground_contact and actor.global_position.distance_to(target) < 0.18, "physical entry into " + id)
		await _walk_segment(near)
		await _walk_segment(start)
		_check(actor.ground_contact and actor.global_position.distance_to(start) < 0.18, "physical return from " + id)
		main.set_physics_process(true)
	var space := room.get_world_3d().direct_space_state
	var divider := space.intersect_ray(PhysicsRayQueryParameters3D.create(room.to_global(Vector3(-1,0.45,-5.5)), room.to_global(Vector3(1,0.45,-5.5)), 8192))
	_check(divider.get("collider") in surfaces.wall_bodies, "solid partition separates the two rooms")

func _walk_segment(goal: Vector3) -> void:
	var actor: CharacterBody3D = main.player
	for frame in 260:
		var offset := goal - actor.global_position
		offset.y = 0
		if offset.length() < 0.12: break
		main.actor_controller.set_move_intent(offset.normalized())
		main.actor_controller.tick(1.0 / Engine.physics_ticks_per_second)
		if frame % 8 == 0: await physics_frame
	main.actor_controller.set_move_intent(Vector3.ZERO)
	print("[wing walk] goal=", main.room.to_local(goal), " arrived=", main.room.to_local(actor.global_position))

func _open_builder() -> bool:
	var world = main.npc_world_presenter
	var tunnel: Node3D = main.get_node("World/SeaStructures/tunnel_floor_01")
	world.sync_world({"day": int(main.world_clock.day), "hour": 8.0, "weather": "clear"}, true)
	var builder: Node3D = world.actor(BUILDER)
	var near := builder.global_position + tunnel.global_basis.x.normalized()
	root.get_node("GameState").enter_zone("tunnel_floor_01")
	main.actor_controller.restore_pose({"mode":0, "player":[near.x, near.y, near.z]})
	var spot := builder.get_node("NpcInteractable")
	var result: Dictionary = spot.interact(main.player)
	if not _check(result.get("event") == "npc_requested" and world.is_modal(), "talk through the formal tunnel builder interaction"):
		return false
	for step in 24:
		var line: Dictionary = main.npc_service.dialogue_state()
		if not line.active: break
		var action := "choice" if not line.typing and line.page.has("choices") else "advance"
		var payload := {"session_id": line.session_id}
		if action == "choice": payload.id = line.page.choices[0].id
		world.panel.session.command(action, payload)
	for choice: Button in main.hud.dialogue.choice_buttons:
		if choice.text == "造房子":
			choice.pressed.emit()
			return _check(main.npc_career_panel.is_open() and not world.is_modal(), "direct dialogue option opens the real quote")
	return _check(false, "造房子 dialogue option is visible")

func _button(id: String) -> Button:
	for candidate: Button in main.npc_career_panel._buttons:
		if candidate.get_meta("career_command") == id: return candidate
	return null

func _press(id: String) -> void:
	var button := _button(id)
	if _check(button != null and not button.disabled, "enabled career button " + id): button.pressed.emit()

func _shot(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://outputs/home_upgrade")
	DirAccess.make_dir_recursive_absolute(dir)
	_check(root.get_texture().get_image().save_png(dir.path_join(label + ".png")) == OK, "real renderer screenshot " + label)

func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)
	return ok

func _finish() -> void:
	main.queue_free()
	await process_frame
	print("[home-upgrade] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
