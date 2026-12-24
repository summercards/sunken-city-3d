extends SceneTree
## 正式 Main 入水及回程；仅在隔离夹具内定位角色和取景，不替代拾取、碰撞或存读档。

const Items = preload("res://src/inventory/item_db.gd")
const Bag = preload("res://src/inventory/inventory.gd")
const Grid = preload("res://src/diving/dive_grid.gd")
const DiveKeepsakes = preload("res://src/keepsakes/dive_keepsakes.gd")
const Body = preload("res://src/keepsakes/keepsake_body.gd")
const Swim = preload("res://src/diving/dive_runtime_controller.gd")
const Save = preload("res://src/save/save_game.gd")
const Snapshot = preload("res://src/keepsakes/keepsake_snapshot.gd")

const TAG := "[home-seabed-keepsakes]"
const SAVE_PATH := "user://home-seabed-keepsakes-fixture.json"
const HOME := "dive_home_seabed"
const HOME_ENTRY := Vector3(13.0, 1.12, 22.0)
const LEGACY_ENTRY := Vector3(2320.0, 1.12, 125.0)
const QUESTION := "keepsake_question_box_worn"
const GROUPS := {"StreetCorner": 6, "Neighborhood": 6, "LowerPlaza": 8}
const STATIC_MASK := 1
const REACH := 2.6
## 深海有耗氧阶梯后，整段来回按真实巡航速度估算；耗氧仍取冲刺最坏值。
const BUDGET_SWIM_SPEED := 4.2
# Small finds must span at least 16 px at 400 px height, excluding sparkles.
const READABLE_VIEW_FRACTION := 0.040

var checks := 0
var failures := 0
var images := 0
var main
var bag: Bag
var session
var map
var runtime: DiveKeepsakes


func _init() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr(TAG, " FAIL ", label)
	return ok


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func allowed_fixture() -> bool:
	var user_dir := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	if not bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false)) \
		or not user_dir.begins_with("sea-verification/") or ".." in user_dir.split("/") \
		or user_dir.get_file() not in ["home-seabed-keepsakes", "visual-home-seabed-keepsakes"]:
		return false
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--load" or arg.begins_with("--load=") or arg.begins_with("--savepath=") or arg == "--saveshot":
			return false
	return true


func enter(point: Vector3, source: String, map_id: String, legacy_preview := false) -> bool:
	var before: Dictionary = bag.to_dict()
	if legacy_preview:
		if not check(Grid.resolve(point).is_empty() and not session.request_dive(point) and not session.switching,
			"旧海面点在正式入口拒绝：" + source): return false
		if not check(session.request_map_preview(point, source), "显式预览旧图：" + source): return false
	else:
		if not check(Grid.resolve(point).get("source", "") == source, "正式水面格路由：" + source): return false
		if not check(session.request_dive(point), "Main 接受潜水请求：" + source): return false
	var deadline := Time.get_ticks_msec() + 45000
	while session.switching and Time.get_ticks_msec() < deadline:
		await process_frame
	map = session.runtime
	runtime = session.keepsake_runtime()
	if not check(session.active and not session.switching and is_instance_valid(map) and is_instance_valid(runtime)
		and session.source_id == source and str(map.map_id) == map_id and current_scene == map
		and not main.is_inside_tree() and str(map.phase) == "swim", "进入正式游泳态：" + source):
		return false
	for i in 90:
		if runtime.fixture_state().ready:
			break
		await physics_frame
	return check(runtime.fixture_state().ready and bag.to_dict() == before, "装配完成且未先发收藏品：" + source)


func surface() -> bool:
	var previous: Node3D = map
	var mover: Node = map.dive_controller
	mover.set_process(true)
	# 夹具可停在任何深度，仍走同一返回事务；玩家命令另有 5 米门禁。
	session.debug_surface()
	var deadline := Time.get_ticks_msec() + 30000
	while (session.active or session.switching) and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame
	var ok := check(not session.active and not session.switching and main.is_inside_tree() and current_scene == main
		and session.runtime == null and not is_instance_valid(previous) and not is_instance_valid(runtime),
		"正式上浮恢复同一个 Main，并卸载水下地图和收藏品节点")
	map = null
	runtime = null
	return ok


func ray(start: Vector3, end: Vector3) -> Dictionary:
	var scene: Node3D = map
	return scene.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start, end, STATIC_MASK))


func inside_swim_bounds(point: Vector3) -> bool:
	var bounds: Rect2 = map.terrain_bounds.grow(-1.0)
	return point.is_finite() and bounds.has_point(Vector2(point.x, point.z)) \
		and point.y >= float(map.viewer_min_y) and point.y <= float(map.dive_water_level()) - 0.82


func capsule_line(start: Vector3, end: Vector3) -> bool:
	if not inside_swim_bounds(start) or not inside_swim_bounds(end):
		return false
	var viewer: CharacterBody3D = map.collision_runtime.viewer
	var collider := viewer.get_node("ViewerCapsule") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = collider.shape
	query.collision_mask = viewer.collision_mask
	query.exclude = [viewer.get_rid()]
	var space := viewer.get_world_3d().direct_space_state
	for endpoint: Vector3 in [start, end]:
		query.transform = Transform3D(Basis.IDENTITY, endpoint)
		if not space.intersect_shape(query, 1).is_empty():
			return false
	if start.is_equal_approx(end):
		return true
	query.transform = Transform3D(Basis.IDENTITY, start)
	query.motion = end - start
	var hit := space.cast_motion(query)
	return hit.size() == 2 and hit[0] >= 0.999


func route_length(start: Vector3, stand: Vector3) -> float:
	if not inside_swim_bounds(stand):
		return INF
	var route: Array = map.dive_route(stand)
	if not route.is_empty():
		var length := 0.0
		var point := start
		var valid := true
		for next: Vector3 in route:
			if not capsule_line(point, next) or not capsule_line(next, point):
				valid = false
				break
			length += point.distance_to(next)
			point = next
		if valid and point.is_equal_approx(stand):
			return length
	# 直降能覆盖自动寻路只试局部绕行的情形；两段都从真实入水点开始用实体胶囊扫掠。
	var above := Vector3(stand.x, start.y, stand.z)
	if capsule_line(start, above) and capsule_line(above, start) and capsule_line(above, stand) and capsule_line(stand, above):
		return start.distance_to(above) + above.distance_to(stand)
	# Swim down an open neighbouring column, then take the actual street under the bridges.
	# A route only counts if every segment clears in BOTH directions.
	var shortest := INF
	for radius: float in [3.0, 5.0, 8.0, 12.0]:
		for step in 8:
			var offset := Vector3.RIGHT.rotated(Vector3.UP, float(step) * TAU / 8.0) * radius
			for lift: float in [0.0, 1.5, 3.5, 6.0]:
				var side := stand + offset + Vector3.UP * lift
				var top := Vector3(side.x, start.y, side.z)
				var length := start.distance_to(top) + top.distance_to(side) + side.distance_to(stand)
				if length >= shortest or not capsule_line(side, stand) or not capsule_line(stand, side): continue
				if capsule_line(start, top) and capsule_line(top, start) and capsule_line(top, side) and capsule_line(side, top):
					shortest = length
	return shortest


func authored_rows() -> Array:
	var rows: Array = runtime.fixture_state().items
	return rows.filter(func(row: Dictionary) -> bool: return int(row.slot) == Snapshot.AUTHORED_SLOT)


func group_rows(rows: Array, group: String) -> Array:
	return rows.filter(func(row: Dictionary) -> bool: return str(row.get("group", "")) == group)


func row_for(rows: Array, id: String) -> Dictionary:
	for row: Dictionary in rows:
		if str(row.item_id) == id:
			return row
	return {}


func fixture_signature(rows: Array) -> Dictionary:
	var signature := {}
	for row: Dictionary in rows:
		var body: RigidBody3D = row.body
		signature[str(row.get("authored_key", ""))] = [str(row.item_id), str(row.get("group", "")), body.global_transform]
	return signature


func verify_layout(rows: Array, entry: Vector3) -> void:
	var layout: Node = map.find_child("KeepsakeLayout", true, false)
	if not check(layout is Node3D, "正式潜水场景装入 KeepsakeLayout"):
		return
	var markers := {}
	for group_name: String in GROUPS:
		var group := layout.get_node_or_null(NodePath(group_name))
		if not check(group is Node3D, "有手摆组 " + group_name):
			continue
		var count := 0
		for marker: Node in group.get_children():
			if not check(marker is Marker3D and marker.has_meta("item_id"), group_name + " 包含有物品 ID 的 Marker3D：" + str(marker.name)):
				continue
			var id := str(marker.get_meta("item_id"))
			check(Items.is_keepsake(id) and not markers.has(id), "手摆标记引用唯一有效的收藏品品相：" + id)
			markers[id] = {"node": marker, "group": group_name}
			count += 1
		check(count == int(GROUPS[group_name]) and group_rows(rows, group_name).size() == count,
			"组 %s 的 Marker 数和运行数量均为 %d" % [group_name, GROUPS[group_name]])
	check(layout.get_child_count() == GROUPS.size() and markers.size() == 20
		and rows.size() == 20 and int(runtime.fixture_state().supports) == 0,
		"家园加载手摆的三组 6/6/8，复用真地形而非代用支撑")
	verify_daily(HOME, int(runtime.fixture_state().day))
	var keys := {}
	var verified_markers := {}
	var viewer: CharacterBody3D = map.collision_runtime.viewer
	var air: DiveAir = map.air
	var water: float = map.dive_water_level()
	var safe_seconds: float = air.air / air.drain_rate(water - float(map.viewer_min_y), true, true)
	var farthest := 0.0
	var focal_pieces := 0
	for row: Dictionary in rows:
		var id := str(row.item_id)
		var key := str(row.get("authored_key", ""))
		var definition := Items.get_item(id)
		var base := str(definition.get("base_id", ""))
		var condition := str(definition.get("condition", ""))
		var authored: Dictionary = markers.get(id, {})
		var label := "%s/%s [%s]" % [row.get("group", ""), key, id]
		var matches_marker := check(not base.is_empty() and key == base and not keys.has(key)
			and not authored.is_empty() and authored.get("group") == str(row.get("group", ""))
			and Items.keepsake_id(base, condition) == id, label + " 唯一布局键、确切组及收藏品品相")
		keys[key] = true
		if bool(definition.get("electronic", false)):
			check(condition in ["worn", "broken"], label + " 水下电子件不完好")
		var body := row.get("body") as RigidBody3D
		if not check(is_instance_valid(body) and body.is_visible_in_tree() and str(body.get("item_id")) == id, label + " 存在可见的确切品相实体"):
			continue
		check(body.freeze and not body.top_level and body.collision_mask == STATIC_MASK
			and body.collision_layer != 0 and (body.collision_layer & viewer.collision_mask) == 0
			and (body.collision_layer & STATIC_MASK) == 0, label + " 固定、有承托遮罩但不占玩家实体层")
		if not authored.is_empty():
			var marker: Marker3D = authored.node
			var delta := body.global_position - marker.global_position
			if check(Vector2(delta.x, delta.z).length() <= 0.06, label + " 实例 XZ 随手摆 Marker，而非随机落点") and matches_marker:
				verified_markers[id] = true
		if verify_size(body, label) >= 1.18: focal_pieces += 1
		var envelope: Dictionary = body.call("placement_envelope")
		var bounds: AABB = envelope.bounds
		for footprint: Vector2 in [Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.end.x, bounds.position.z),
				Vector2(bounds.position.x, bounds.end.z), Vector2(bounds.end.x, bounds.end.z),
				Vector2(bounds.get_center().x, bounds.get_center().z)]:
			# The bottom corners lie on the tilted street, not on the minimum world AABB y.
			var foot := body.global_transform * Vector3(footprint.x, bounds.position.y, footprint.y)
			var hit := ray(foot + Vector3.UP * 0.18, foot + Vector3.DOWN * 0.22)
			var support := hit.get("collider") as StaticBody3D
			var hit_at: Vector3 = hit.get("position", Vector3.INF)
			var normal: Vector3 = hit.get("normal", Vector3.ZERO)
			var room_name := str(authored.node.get_meta("room", ""))
			var required := "city_road" if room_name.is_empty() else "city_structure"
			check(is_instance_valid(support) and support.get_meta("collision_role", "") == required
				and (room_name.is_empty() or str(support.get_meta("proxy_assembly_path", "")).get_file() == room_name)
				and normal.y > 0.86 and absf(foot.y - hit_at.y) <= 0.11,
				"%s 轮廓底缘由指定街道或室内楼板承托：%s" % [label, foot])
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = envelope.shape
		query.transform = body.global_transform.translated_local(bounds.get_center())
		query.collision_mask = STATIC_MASK | Body.ITEM_LAYER
		query.exclude = [body.get_rid()]
		check(body.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty(), label + " 完整新包络不穿地且不重叠其他物件")
		var stand: Vector3 = row.get("stand", Vector3.INF)
		var focus: Vector3 = body.call("focus_point")
		check(inside_swim_bounds(stand) and stand.distance_to(focus) < REACH and ray(stand, focus).is_empty(),
			"%s 安全 stand 在真实游泳上下限内、视线通且距离 < %.1f（stand=%s focus=%s）" % [label, REACH, stand, focus])
		var length := route_length(entry, stand)
		if is_finite(length): farthest = maxf(farthest, length)
		# 取低于巡航的 2 m/s，并按最大深度冲刺耗气估算来回，另留拾取与减速余量。
		check(is_finite(length) and length * 2.0 / BUDGET_SWIM_SPEED + 8.0 < safe_seconds,
			"%s 入水至 stand 有真实胶囊路线且来回留氧（单程 %.2fm，氧气预算 %.1fs，stand=%s）" % [label, length, safe_seconds, stand])
	check(focal_pieces == 7, "大件形成层次，其余小件保持统一可读下限")
	print(TAG, " stand routes: max %.2f m one way; conservative full-leg budget %.1f s" % [farthest, safe_seconds])
	# 布局只负责自己的手摆标记；经济目录可独立增加收藏品。
	for id: String in markers:
		check(verified_markers.has(id), "正式手摆标记有原组、原位、原品相的实体：" + id)
	var before := fixture_signature(rows)
	await frames(24)
	check(fixture_signature(authored_rows()) == before, "24 个物理帧后 20 件刚体姿态仍不漂移")


func visible_span(body: RigidBody3D) -> float:
	var bounds: AABB = body.call("visual_bounds")
	return bounds.size[bounds.get_longest_axis_index()]


func uses_original_span(body: RigidBody3D) -> bool:
	var original := Body.make(str(body.get("item_id")), false)
	if original == null: return false
	var same := is_equal_approx(visible_span(body), visible_span(original))
	original.free()
	return same


func verify_size(body: RigidBody3D, label: String) -> float:
	var id := str(body.get("item_id"))
	var original := Body.make(id, false)
	if not check(is_instance_valid(original), label + " 保留原始陆上包装"):
		return 0.0
	var span := visible_span(body)
	var raw := visible_span(original)
	var instance_visual := body.get_node("Visual") as Node3D
	var original_visual := original.get_node("Visual") as Node3D
	var shape := body.get_node_or_null("PhysicsCollision") as CollisionShape3D
	var base_shape := original.get_node("PhysicsCollision") as CollisionShape3D
	var expected := DiveKeepsakes.find_span(id)
	var factor := span / maxf(raw, 0.001)
	check(raw > 0.001 and factor > 0.0 and span >= .68 and span <= 1.5 and absf(span - expected) < 0.001
		and instance_visual.scale.is_equal_approx(original_visual.scale * factor),
		"%s 实际模型等比缩放，配置 %.2fm，实测 %.2fm（陆上 %.2fm）" % [label, expected, span, raw])
	check(shape != null and not shape.disabled and shape.shape != base_shape.shape
		and body.global_basis.get_scale().is_equal_approx(Vector3.ONE) and shape.scale.is_equal_approx(Vector3.ONE)
		and shape.shape.get_debug_mesh().get_aabb().size.is_equal_approx(base_shape.shape.get_debug_mesh().get_aabb().size * factor),
		label + " 碰撞资源独立且与模型同比例，刚体节点不缩放")
	original.free()
	return span


func key_press(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release)


func aim(row: Dictionary, home: bool) -> bool:
	var body: RigidBody3D = row.body
	var target: Vector3 = body.call("focus_point")
	var mover: Node = map.dive_controller
	var camera: Camera3D = mover.camera
	mover.set_process(false) # 只接管镜头；真实水下控制器和拾取继续跑物理帧。
	for axis: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT,
		Vector3(1, 0, 1).normalized(), Vector3(-1, 0, 1).normalized(),
		Vector3(1, 0, -1).normalized(), Vector3(-1, 0, -1).normalized()]:
		var stand: Vector3 = row.get("stand", Vector3.INF) if home else target + axis * 1.25 + Vector3.UP * 1.05
		if not home and map.blocked(stand):
			continue
		if home and (not capsule_line(stand, stand) or stand.distance_to(target) >= REACH):
			continue
		var pos := stand + axis * 1.55 + Vector3.UP * 0.86
		if not ray(pos, target).is_empty():
			continue
		map.debug_teleport(stand)
		camera.global_position = pos
		camera.look_at(target)
		await frames(7)
		var cue: Dictionary = runtime.fixture_state()
		if cue.near == body and str(cue.hint) == "[G] 拾取 · " + Items.label(str(row.item_id)):
			return true
	mover.set_process(true)
	return false


func pickup(row: Dictionary, home: bool, full_probe := false) -> bool:
	var id := str(row.item_id)
	if not check(await aim(row, home), "在合法 stand 锁定目标并显示真实 [G]：" + id):
		return false
	var body: RigidBody3D = row.body
	var before: Dictionary = bag.to_dict()
	if full_probe:
		bag.from_dict({"capacity": 1, "counts": {"lettuce_seed": 1}})
		var full := bag.to_dict()
		var old_marks: Dictionary = main.keepsakes.to_dict()
		key_press(KEY_G)
		await frames(5)
		var hud: Node = map.get_node("DiveMapHUD")
		var notice: Label = hud.get("_notice")
		check(bag.slots_used() == bag.capacity() and bag.to_dict() == full and is_instance_valid(body)
			and row_for(authored_rows(), id).get("body") == body and main.keepsakes.to_dict() == old_marks
			and notice != null and notice.text.contains("背包"), "真实 G 满包拒绝并反馈，不消耗或替换手摆物：" + id)
		bag.from_dict(before)
	var count := bag.count(id)
	var slots := bag.slots_used()
	key_press(KEY_G)
	check(bag.count(id) == count, "G 在物理帧结算而非输入回调：" + id)
	await frames(5)
	return check(bag.count(id) == count + 1 and bag.slots_used() == slots + 1 and not is_instance_valid(body),
		"真实 G 拾回同一品相，立即多占一整格且原实体卸载：" + id)


func throw_question(stand: Vector3) -> bool:
	if not check(main.keepsakes.held_id() == QUESTION, "首次拾回后正常选中问号箱，可用真实 T 丢出"):
		return false
	var camera: Camera3D = map.dive_controller.camera
	for i in 8:
		var axis := Vector3.RIGHT.rotated(Vector3.UP, float(i) * TAU / 8.0)
		var origin := stand + Vector3.UP * 0.45
		if not capsule_line(origin, origin):
			continue
		map.debug_teleport(origin)
		camera.look_at(camera.global_position + axis - Vector3.UP * 0.1)
		key_press(KEY_T)
		await frames(5)
		if bag.count(QUESTION) == 0:
			break
	var drops := rows_with_slot(-1)
	return check(drops.size() == 1 and drops[0].item_id == QUESTION and bag.count(QUESTION) == 0
		and not drops[0].body.freeze and uses_original_span(drops[0].body) and str(drops[0].get("authored_key", "")).is_empty(),
		"真实 T 把原品相变成独立、原尺寸、可动的玩家落物（slot=-1，不是新的手摆物）")


func rows_with_slot(slot: int) -> Array:
	var rows: Array = runtime.fixture_state().items
	return rows.filter(func(row: Dictionary) -> bool: return int(row.slot) == slot)


func verify_daily(map_id: String, day: int) -> void:
	var rows: Array = runtime.fixture_state().items
	var daily := rows.filter(func(row: Dictionary) -> bool: return int(row.slot) >= 0)
	check(daily.size() in range(1, 11), "家园固定物之外仍有独立的自然日槽（%d）" % daily.size())
	var ids := {}
	for row: Dictionary in daily:
		var slot := int(row.slot)
		check(slot < 10 and not ids.has(slot) and row.item_id == DiveKeepsakes.slot_item(map_id, day, slot),
			"每日随机槽未被手摆布置替换：%d" % slot)
		if map_id == HOME: verify_size(row.body, "家园自然槽 %d" % slot)
		ids[slot] = true


func check_home_state(state: Dictionary, base_ids: Array, legacy_taken: Dictionary, drop: bool, label: String) -> bool:
	var home_ids: Array = state.get("home_taken", []).duplicate()
	var expected := base_ids.duplicate()
	home_ids.sort()
	expected.sort()
	var submerged: Dictionary = state.get("submerged", {})
	var home_drops: Array = submerged.get(HOME, [])
	var drop_ok: bool = submerged.is_empty() if not drop else (submerged.size() == 1 and home_drops.size() == 1
		and home_drops[0].get("item_id") == QUESTION)
	var taken: Dictionary = state.get("taken", {})
	var daily_ok := taken.size() == legacy_taken.size()
	# JSON numbers re-enter as floats. Compare the contractual integral values.
	for source: String in legacy_taken:
		var record: Dictionary = taken.get(source, {})
		daily_ok = daily_ok and int(record.get("day", -1)) == int(legacy_taken[source].day) \
			and int(record.get("mask", -1)) == int(legacy_taken[source].mask)
	return check(home_ids == expected and daily_ok and drop_ok,
		"%s：home_taken=%s / taken=%s / submerged=%s" % [label, home_ids, taken, submerged])


func check_revisit(expected: Dictionary, day: int, label: String) -> void:
	var drops := rows_with_slot(-1)
	check(int(runtime.fixture_state().day) == day and authored_rows().size() == 18
		and fixture_signature(authored_rows()) == expected
		and drops.size() == 1 and drops[0].item_id == QUESTION and str(drops[0].get("authored_key", "")).is_empty(),
		label + "：只重建原位原品相的 18 件未拾固定物；被拾过的问号箱只作为落物出现")
	verify_daily(HOME, day)


func capture(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "res://outputs/home-seabed-keepsakes-%s.png" % name
	if check(image != null and not image.is_empty() and image.save_png(path) == OK, "正式实窗截图：" + name):
		images += 1
		print(TAG, " PNG: ", ProjectSettings.globalize_path(path))


func projected_rect(camera: Camera3D, vertices: PackedVector3Array) -> Rect2:
	var rect := Rect2(camera.unproject_position(vertices[0]), Vector2.ZERO)
	for point in vertices:
		rect = rect.expand(camera.unproject_position(point))
	return rect


func world_vertices(body: Node3D) -> PackedVector3Array:
	var vertices := PackedVector3Array()
	for mesh: MeshInstance3D in body.get_node("Visual").find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null: continue
		var pose := mesh.global_transform
		for surface in mesh.mesh.get_surface_count():
			var points: PackedVector3Array = mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for point in points: vertices.append(pose * point)
	return vertices


func swim_view(row: Dictionary, prefer_company := false) -> Dictionary:
	var body: RigidBody3D = row.body
	var focus: Vector3 = body.call("focus_point")
	var stand: Vector3 = row.stand
	var camera: Camera3D = map.dive_controller.camera
	var saved := camera.global_transform
	var frame := root.get_visible_rect()
	var view_height := frame.size.y
	var vertices := world_vertices(body)
	if vertices.is_empty() or view_height < 1.0: return {}
	var bounds: AABB = body.call("visual_bounds")
	var world_bounds := body.global_transform * bounds
	var others: Array[Vector3] = []
	if prefer_company:
		for nearby: Dictionary in group_rows(authored_rows(), row.group):
			if nearby.body != body: others.append(nearby.body.call("focus_point"))
	var best := {"score": -INF, "fraction": 0.0}
	for i in 12:
		var yaw := float(i) * TAU / 12.0
		var back := Vector3(sin(yaw), 0.0, cos(yaw))
		var right := Vector3(back.z, 0.0, -back.x)
		for skew: float in [-1.85, -1.35, 1.35, 1.85]:
			for fore: float in [-0.55, 0.60]:
				var origin := focus + right * skew + back * fore
				origin.y = maxf(stand.y - 0.32, float(map.viewer_min_y) + 0.08)
				if origin.distance_to(focus) >= REACH - 0.05 or world_bounds.grow(0.15).has_point(origin + Vector3.DOWN * 0.5): continue
				if not ray(origin, focus).is_empty() or not capsule_line(stand, origin): continue
				for pitch: float in [0.38, 0.68, 0.94, 1.10]:
					var pivot := origin + Vector3.UP * 0.4
					var pos := pivot + (back * cos(pitch) + Vector3.UP * sin(pitch)) * Swim.DEFAULT_DISTANCE
					var safe: Vector3 = map.dive_camera_clip(pivot, pos, 0.32)
					if pos.distance_to(safe) > 0.025 or not ray(pos, focus).is_empty(): continue
					camera.global_transform = Transform3D(Basis.looking_at(pivot - pos), pos)
					var rect := projected_rect(camera, vertices)
					var fraction := maxf(rect.size.x, rect.size.y) / view_height
					if not frame.grow(-0.075 * view_height).encloses(rect): continue
					var count := 0
					for target in others:
						if camera.is_position_in_frustum(target) and ray(pos, target).is_empty(): count += 1
					var score := fraction + (float(count) * 0.026 if fraction >= READABLE_VIEW_FRACTION else 0.0)
					if score > float(best.score):
						best = {"score": score, "fraction": fraction, "origin": origin, "yaw": yaw, "pitch": pitch, "company": count}
	camera.global_transform = saved
	return best if best.has("origin") else {}


func capture_swim_view(name: String, row: Dictionary) -> bool:
	var view := swim_view(row, true)
	if not check(not view.is_empty(), "普通潜水镜头有可用构图：" + name): return false
	var mover: Node = map.dive_controller
	var camera: Camera3D = mover.camera
	mover.yaw = view.yaw
	mover.pitch = view.pitch
	mover.distance = Swim.DEFAULT_DISTANCE
	map.debug_teleport(view.origin)
	camera.reset_physics_interpolation()
	await frames(10)
	var orbit: float = camera.global_position.distance_to(map.dive_position() + Vector3.UP * 0.4)
	var bounds := projected_rect(camera, world_vertices(row.body))
	var share := maxf(bounds.size.x, bounds.size.y) / root.get_visible_rect().size.y
	check(absf(orbit - Swim.DEFAULT_DISTANCE) < 0.06 and is_equal_approx(camera.fov, Swim.FOV)
		and mover.character.is_visible_in_tree() and share >= READABLE_VIEW_FRACTION,
		"普通 %.1fm / %.0f° 跟拍实测 %s，模型占画高 %.1f%%、同组入镜 %d 件" % [orbit, camera.fov, name, share * 100.0, int(view.company) + 1])
	print(TAG, " ordinary-camera ", name, " silhouette=%.1f%%, distance=%.2fm" % [share * 100.0, orbit])
	var hud: Node = map.get_node("DiveMapHUD")
	var panel: Control = hud.get("_keepsake_panel")
	var cue: bool = panel != null and panel.is_visible_in_tree() and runtime.fixture_state().near == row.body
	await capture(name)
	return cue


func verify_game() -> void:
	for id: String in bag.all():
		check(not Items.is_keepsake(id), "初始随身包不先发收藏品：" + id)
	check(main.keepsakes.held_id().is_empty() and main.find_child("KeepsakeLayout", true, false) == null,
		"海面 Main 没有手摆布局或选中的收藏品")
	if not await enter(HOME_ENTRY, "home_seabed", HOME):
		return
	var entry: Vector3 = map.dive_position()
	var water: float = map.dive_water_level()
	var entry_xz := Vector2(entry.x, entry.z)
	check(entry_xz.distance_to(Vector2(HOME_ENTRY.x, HOME_ENTRY.z)) <= 6.0
		and absf(water - entry.y - float(map.entry_depth_below_surface)) <= 0.10
		and capsule_line(entry, entry), "正式入水用附近浅层视角和真实净空，而非传送至海床：%s" % entry)
	var entry_air: float = map.air.air
	var day := int(main.world_clock.day)
	var rows := authored_rows()
	await frames(8)
	check(not map.air.surface_refill_enabled and float(map.air.air) > 0.0 and float(map.air.air) < entry_air,
		"正式入水后真实物理帧消耗氧气，浅层不续气")
	await verify_layout(rows, entry)
	var question := row_for(rows, QUESTION)
	var lower := group_rows(rows, "LowerPlaza")
	if not check(not question.is_empty() and not lower.is_empty(), "有问号箱老旧态和 LowerPlaza 正样例"):
		return
	# 选下沉最深、仍有安全 stand 的非问号箱；避免只检验不触及深度边界的物件。
	var deep := {}
	var lowest := INF
	for row: Dictionary in lower:
		var body: RigidBody3D = row.body
		if row.item_id != QUESTION and body.global_position.y < lowest:
			deep = row
			lowest = body.global_position.y
	if not check(not deep.is_empty(), "LowerPlaza 有独立深层拾取样例"):
		return
	if DisplayServer.get_name() != "headless":
		var smallest := INF
		for row: Dictionary in rows:
			var view := swim_view(row)
			var fraction := float(view.get("fraction", 0.0))
			smallest = minf(smallest, fraction)
			check(fraction >= READABLE_VIEW_FRACTION, "%s 有标准 9.5m/74° 近距视角，轮廓最长边占画高 %.1f%%" % [row.item_id, fraction * 100.0])
		print(TAG, " standard camera silhouette minimum: %.1f%% of view height" % (smallest * 100.0))
		var hud_captured := false
		for spec: Array in [["street-corner", QUESTION], ["neighborhood", "keepsake_globe_worn"],
				["lower-plaza", "keepsake_watering_can_broken"], ["small-find", "keepsake_compass_worn"]]:
			var row := row_for(rows, spec[1])
			if check(not row.is_empty(), "实拍物件已进入正式地图：" + str(spec[1])):
				if await capture_swim_view(spec[0], row): hud_captured = true
		check(hud_captured, "至少一张普通潜水实窗图保留确切物件的正式 G 提示")
	var question_base := str(Items.get_item(QUESTION).base_id)
	var deep_id := str(deep.item_id)
	var deep_base := str(Items.get_item(deep_id).base_id)
	if not await pickup(question, true, true) or not await throw_question(question.stand):
		return
	if not await pickup(deep, true):
		return
	var remaining := fixture_signature(authored_rows())
	if not await surface():
		return
	var consumed := [question_base, deep_base]
	check_home_state(main.keepsakes.to_dict(), consumed, {}, true, "第一次上浮仅两基 ID 永久耗损，玩家落物单列")
	if not await enter(HOME_ENTRY, "home_seabed", HOME):
		return
	check_revisit(remaining, day, "同日重入")
	if not await surface():
		return

	if not await enter(LEGACY_ENTRY, "zone1", "dive_zone1", true):
		return
	var daily: Array = runtime.fixture_state().items
	check(map.find_child("KeepsakeLayout", true, false) == null and daily.size() in range(1, 11),
		"旧海图没有家园布局，继续使用最多十个日槽")
	var occupied := {}
	for row: Dictionary in daily:
		var slot := int(row.slot)
		check(slot >= 0 and slot < 10 and not occupied.has(slot) and str(row.item_id) == DiveKeepsakes.slot_item("dive_zone1", day, slot)
			and uses_original_span(row.body) and str(row.get("authored_key", "")).is_empty(),
			"旧图 slot=%d 仍按当日随机流生成且保持原大小" % slot)
		occupied[slot] = true
	var legacy_pick := {}
	for row: Dictionary in daily:
		if await aim(row, false):
			legacy_pick = row
			break
	if not check(not legacy_pick.is_empty(), "旧图有可锁定的真实日槽") or not await pickup(legacy_pick, false):
		return
	if not await surface():
		return
	var legacy_taken := {"dive_zone1": {"day": day, "mask": 1 << int(legacy_pick.slot)}}
	check_home_state(main.keepsakes.to_dict(), consumed, legacy_taken, true, "旧图真实 G 只更新自己的日槽掩码")

	main.world_clock.tick(float(main.world_clock.day_length))
	check(int(main.world_clock.day) == day + 1, "海面时钟跨至下一日")
	var written := Save.write(SAVE_PATH, main)
	if not check(written.get("ok", false), "上浮后走正式 Save.write：" + str(written.get("reason", ""))):
		return
	var read := Save.read(SAVE_PATH, main.save_registry)
	if not check(read.get("ok", false), "通过正式 registry 读回盘上的 v4 快照：" + str(read.get("reason", ""))):
		return
	check_home_state(read.snapshot.keepsakes, consumed, legacy_taken, true, "盘上三类状态互不混淆")
	var old_snapshot: Dictionary = read.snapshot.duplicate(true)
	old_snapshot.keepsakes.erase("home_taken")
	var old := Save.decode(JSON.stringify(old_snapshot))
	if check(old.get("ok", false), "旧 v4 已有 keepsakes 但无 home_taken 仍可解码"):
		if check(Save.restore(main, old.snapshot).get("ok", false), "旧 v4 快照可用正式 restore"):
			check_home_state(main.keepsakes.to_dict(), [], legacy_taken, true, "旧档默认无家园耗损，旧日槽和落物不丢")
	var restored := Save.restore(main, read.snapshot)
	if not check(restored.get("ok", false) and int(main.world_clock.day) == day + 1 and bag.count(deep_id) >= 1,
		"完整盘档替换恢复次日、固定耗损和确切拾回品相：" + str(restored.get("reason", ""))):
		return
	check_home_state(main.keepsakes.to_dict(), consumed, legacy_taken, true, "读盘恢复后永久耗损按基 ID 保留")
	if await enter(HOME_ENTRY, "home_seabed", HOME):
		check_revisit(remaining, day + 1, "跨日、读盘后重入")
		await surface()


func run() -> void:
	if check(allowed_fixture(), "仅允许统一 runner 的隔离 user:// 目录"):
		var scene := load("res://scenes/main.tscn") as PackedScene
		if check(scene != null, "能加载正式 Main"):
			main = scene.instantiate()
			main._save_path = SAVE_PATH
			main._autosave_on = false
			root.add_child(main)
			current_scene = main
			main.set_process(false)
			main.interactor.set_process(false)
			var economy := root.get_node("Economy")
			economy.set_process(false)
			bag = economy.inventory
			session = main.dive
			await frames(5)
			if check(is_instance_valid(session) and is_instance_valid(main.keepsakes) and bag != null, "Main 已装配 DiveSession、收藏品服务和真实背包"):
				await verify_game()
			if is_instance_valid(session):
				session.dispose()
			current_scene = null
			if is_instance_valid(main):
				main.free()
			await process_frame
	if DisplayServer.get_name() != "headless":
		check(images == 4, "真实渲染应产生三组和小件比例共四张默认视角图")
		print(TAG, " %d PNG" % images)
	print(TAG, " %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
