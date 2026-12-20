extends "res://tests/test_home_seabed_keepsakes.gd"
## Check actual spawned objects, independently of the allocator's buckets.
const Spacing = preload("res://src/diving/dive_pickup_spacing.gd")
const Catalog = preload("res://src/diving/dive_map_catalog.gd")
const PREFIX := "[pickup-spacing]"

func allowed_fixture() -> bool:
	var project := ProjectSettings.globalize_path("res://").replace("\\", "/").trim_suffix("/")
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	return ProjectSettings.get_setting("application/config/use_custom_user_dir", false) \
		and project.ends_with("/project") and user == "sea-verification/" + project.get_base_dir().get_file() + "/dive-pickup-spacing" \
		and OS.get_cmdline_user_args() == PackedStringArray(["--skip-title"])

func _boundaries() -> void:
	var grid := Spacing.new()
	grid.reserve(Vector2(-16, -1))
	check(not grid.allows(Vector2(-16, 4.99)) and grid.allows(Vector2(-16, 5)), "最短间距含 6 米")
	grid.reserve(Vector2(-8, 7))
	check(not grid.allows(Vector2(0, 15)), "负坐标跨三格，含边界 16×16 内拒绝第三件")
	check(grid.allows(Vector2(0.01, 15)), "跨出滑动窗口即可放置")
	var far_pair := Spacing.new()
	far_pair.reserve(Vector2(-11, 0))
	far_pair.reserve(Vector2(11, 0))
	check(far_pair.allows(Vector2.ZERO), "分别靠近两处但三者不能落入同一窗口，不误拒绝")

func _measure(label: String, fixed: PackedVector3Array) -> Dictionary:
	var points := PackedVector2Array()
	for p in fixed: points.append(Vector2(p.x, p.z))
	var daily := {}
	var state := runtime.fixture_state()
	for row: Dictionary in state.items:
		if row.slot < 0: continue
		var p: Vector3 = row.body.global_position
		check(not daily.has(row.slot) and row.item_id == DiveKeepsakes.slot_item(map.map_id, state.day, row.slot), label + " 日槽品相与槽号")
		daily[row.slot] = p
		points.append(Vector2(p.x, p.z))
	check(state.ready and daily.size() in range(1, 11), label + " 非空且至多十个自然槽")
	var gap := INF
	var peak := 0
	# Any densest sliding window can be shifted until its left and bottom edges touch sites.
	for i in points.size():
		for j in points.size():
			if j > i: gap = minf(gap, points[i].distance_to(points[j]))
			var count := 0
			for p in points:
				if p.x >= points[i].x and p.x <= points[i].x + 16.0 and p.y >= points[j].y and p.y <= points[j].y + 16.0:
					count += 1
			peak = maxi(peak, count)
	print(PREFIX, " %s fixed=%d daily=%d min=%.3f peak=%d" % [label, fixed.size(), daily.size(), gap, peak])
	check(gap >= 6.0 and peak <= 2, label + " 实际物件合算 6 米间隔与任意 16 米方区上限")
	return daily

func _home_sites() -> PackedVector3Array:
	var fixed := PackedVector3Array()
	for row in authored_rows(): fixed.append(row.body.global_position)
	check(fixed.size() == 20, "20 件手摆实物不因限密消失")
	var materials = session.material_runtime()
	for body in materials._bodies: fixed.append(body.global_position)
	check(fixed.size() == 32, "六个材料点及六处海虫按物件数而非奖励量计")
	var trip = map.get_node("ReefTrip")
	var vents := 0
	for obj: Node3D in trip.salvage.stations:
		var p := obj.global_position
		fixed.append(p)
		if trip.salvage.stations[obj].item == "vent": vents += 1
		var hit := ray(p + Vector3.UP * 0.55, p - Vector3.UP * 0.2)
		var stand := p + Vector3.UP * 1.15
		var target: Vector3 = trip.salvage.point(obj)
		check(not hit.is_empty() and p.distance_to(hit.position) < 0.06, "补给有支撑：%s 落点 %s" % [p, hit.get("position")])
		check(capsule_line(stand, stand), "补给箱上方有角色净空：" + str(p))
		check(stand.distance_to(target) <= 1.95 and ray(stand, target).is_empty(), "补给拾取无遮挡：" + str(p))
		var length := route_length(map.dive_position(), stand)
		var air: DiveAir = map.air
		var seconds: float = air.air / air.drain_rate(map.dive_water_level() - float(map.viewer_min_y), true, true)
		check(is_finite(length) and 2.0 * length / BUDGET_SWIM_SPEED + 8.0 < seconds, "补给往返有余氧：%s 单程 %.2fm" % [p, length])
	fixed.append(trip.echoes.global_position)
	check(vents == 4 and fixed.size() == 43 and trip.shells.size() == 3, "四处裂缝、六个补给箱、三声贝只计一箱")
	return fixed

func _home() -> void:
	if not await enter(HOME_ENTRY, "home_seabed", HOME): return
	await frames(30)
	var fixed := _home_sites()
	var today: int = runtime.fixture_state().day
	var original := _measure("home", fixed)
	if original.is_empty(): return
	var slot: int = original.keys().min()
	var selected: Dictionary = rows_with_slot(slot).front()
	# Use the real transaction; no test save mask and no planted replacement body.
	var target: Vector3 = selected.body.call("focus_point")
	selected.stand = runtime._authored_stand(target)
	if not check(selected.stand.is_finite() and await aim(selected, true) and runtime.queue_key(KEY_G), "在每日首槽旁提交实际拾取"): return
	await frames(6)
	check(main.keepsakes.dive_taken(HOME, slot), "当日首槽已耗损")
	if not await surface() or not await enter(HOME_ENTRY, "home_seabed", HOME): return
	await frames(30)
	var revisit := _measure("home-revisit", _home_sites())
	check(runtime.fixture_state().day == today and revisit.size() == original.size() - 1 and not revisit.has(slot), "同日不回填耗损槽")
	for key in original:
		if key == slot: continue
		check(revisit.has(key) and original[key].distance_to(revisit[key]) < 0.05, "同日其余自然槽不换点：" + str(key))
	if not await surface(): return
	main.world_clock.tick(float(main.world_clock.day_length))
	if not await enter(HOME_ENTRY, "home_seabed", HOME): return
	await frames(30)
	var tomorrow := _measure("home-next-day", _home_sites())
	check(runtime.fixture_state().day == today + 1 and not main.keepsakes.dive_taken(HOME, slot) and tomorrow != original, "次日按新日期重排，不沿用耗损")
	await surface()

func _legacy() -> void:
	var ids := {}
	for source in Catalog.retired_ids():
		if not check(session.enter_map(source), "旧海域 " + source): return
		map = session.runtime
		runtime = session.keepsake_runtime()
		map.phase_machine.tick(map.ENTER_TIME)
		await frames(40)
		var fixed := PackedVector3Array()
		for chest in map._chests:
			check(not ids.has(chest.id), "旧箱 ID 唯一")
			ids[chest.id] = true
			fixed.append(chest.node.global_position)
		_measure(source, fixed)
		map.dive_controller.request_surface(true)
		map.phase_machine.tick(map.ENTER_TIME)
		await frames(4)
		check(not session.active and main.is_inside_tree(), "旧图按图卸载预留位置")
	check(ids.size() == 23, "九图保留原 23 个宝箱")

func verify_game() -> void:
	_boundaries()
	await _home()
	if not session.active: await _legacy()
	print(PREFIX, " %d checks, %d failures" % [checks, failures])
