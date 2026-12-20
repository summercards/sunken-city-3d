extends SceneTree
## 收藏品专项：目录能力、陆/水物理，以及真实主场景和潜水会话的交互。

const Items = preload("res://src/inventory/item_db.gd")
const Bag = preload("res://src/inventory/inventory.gd")
const Body = preload("res://src/keepsakes/keepsake_body.gd")
const DiveKeepsakes = preload("res://src/keepsakes/dive_keepsakes.gd")
const Catalog = preload("res://src/diving/dive_map_catalog.gd")
const Grid = preload("res://src/diving/dive_grid.gd")
const Save = preload("res://src/save/save_game.gd")
const WET_MASK := 1
const LAND_MASK := 8192 | 256
const CONDITIONS := ["worn", "broken", "intact", "repaired"]
const CLOCK_BASE := "keepsake_alarm_clock"
const USE_COMMAND := "keepsake_use"

var checks := 0
var failures := 0
var main
var inventory


func _init() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("[keepsakes] FAIL ", label)
	return ok


func steps(count: int) -> void:
	for i in count:
		await physics_frame


func verify_catalog() -> void:
	var bases: Array = Items.keepsake_ids()
	check(bases.size() >= 20, "收藏品目录至少保留原有规模，实得 %d 个基项" % bases.size())
	var known := {}
	var prefab_paths := {}
	for id: String in ["lettuce_seed", "keepsake_unknown"]:
		check(not Items.is_keepsake(id) and not Items.collectible_can(id, "place_room")
			and not Items.collectible_can(id, "throw") and Items.collectible_mount(id) == "none"
			and Items.collectible_action(id, "room_use").is_empty()
			and Items.collectible_action(id, "held_use").is_empty(), id + " 不是收藏品，也不暴露收藏品能力")
	for base: String in bases:
		var variants := {}
		var labels := {}
		var prices := {}
		var models := {}
		var base_def: Dictionary = Items.get_item(base)
		var model := str(base_def.get("model", ""))
		var prefab_path := str(base_def.get("prefab", ""))
		prefab_paths[prefab_path] = true
		var prefab := load(prefab_path) as PackedScene if ResourceLoader.exists(prefab_path, "PackedScene") else null
		if check(prefab != null, base + " 有正式 Prefab"):
			var instance := prefab.instantiate()
			var collision := instance.get_node_or_null("PhysicsCollision") as CollisionShape3D
			var anchor := instance.get_node_or_null("HoldAnchor") as Marker3D
			var grip_ok := Items.collectible_mount(base) != "right_hand" or (anchor != null and anchor.position.is_finite())
			check(instance.get_node_or_null("Visual") is Node3D and grip_ok
				and collision != null and collision.shape != null and collision.shape.get_debug_mesh().get_aabb().get_volume() > 0.0,
				base + " Prefab 包含视觉、所需握点和非退化的实体形状")
			instance.free()
		var bag := Bag.new(CONDITIONS.size() + 1)
		for condition: String in CONDITIONS:
			var id: String = Items.keepsake_id(base, condition)
			var definition: Dictionary = Items.get_item(id)
			var label: String = Items.label(id)
			var item_context := "%s / %s (%s)" % [base, condition, id]
			check(not id.is_empty() and not variants.has(id) and not known.has(id) and Items.is_keepsake(id), item_context + " 有唯一有效 ID")
			variants[id] = true
			known[id] = true
			labels[label] = true
			prices[condition] = int(definition.get("sell", -1))
			check(str(definition.get("base_id", "")) == base and str(definition.get("condition", "")) == condition
				and Items.stack_limit(id) == 1 and definition.get("prefab", "") == prefab_path
				and definition.get("electronic", false) == base_def.get("electronic", false),
				item_context + " 归属基项、保留品相和电子属性且不可堆叠")
			models[str(definition.get("model", ""))] = true
			var body: RigidBody3D = Body.make(id, false)
			if check(is_instance_valid(body), item_context + " 可实例化刚体包装"):
				var shape_found := false
				for child in body.get_children():
					if child is CollisionShape3D and child.shape != null and not child.disabled:
						shape_found = true
				check(shape_found and float(body.call("height")) > 0.0 and body.collision_mask == LAND_MASK,
					item_context + " 有可用刚体形状、模型高度和陆地遮罩")
				body.call("set_near", true)
				body.call("set_near", false)
				body.free()
			check(bool(bag.add(id, 1).get("ok", false)), item_context + " 能占用独立背包格")
		check(labels.size() == CONDITIONS.size() and not labels.has(""), "%s 四种品相的玩家可见名不同：%s" % [base, labels.keys()])
		check(not model.is_empty() and models.size() == 1 and models.has(model), base + " 四种品相共用基项声明的包装模型")
		check(prices.broken >= 1 and prices.broken <= prices.worn and prices.worn <= prices.intact and prices.repaired == prices.intact,
			"%s 品相折价不高于更完好的同款：%s" % [base, prices])
		check(bag.slots_used() == CONDITIONS.size(), base + " 四个品相各占一格")
		var worn: String = Items.keepsake_id(base, "worn")
		check(bag.add(worn, 1).ok and bag.count(worn) == 2 and bag.slots_used() == CONDITIONS.size() + 1,
			worn + " 同品相的第二件也要新占一格")
		check(not bag.add(worn, 1).ok and bag.count(worn) == 2,
			worn + " 满五格时拒绝加入第三件")
	check(known.size() == bases.size() * CONDITIONS.size(), "每个基项生成四个无冲突的品相 ID，实得 %d" % known.size())
	check(prefab_paths.size() == bases.size(), "每个基项对应一份独立包装 Prefab")
	verify_catalog_actions()

	var maps := [str(Catalog.get_map("home_seabed").get("map_id", ""))]
	for source: String in Catalog.retired_ids():
		maps.append(str(Catalog.preview_map(source).get("map_id", "")))
	var signatures := {}
	var clock_conditions := {}
	var electronic_conditions := {}
	check(maps.size() == 10, "九张旧海图加家园共十张海图")
	for source: String in Catalog.source_ids():
		check(not DiveKeepsakes.has_pool(str(Catalog.get_map(source).map_id)), "白盒不套用旧图权重池：" + source)
	for map_id: String in maps:
		check(DiveKeepsakes.has_pool(map_id), "家园与旧档保留各自的权重池：" + map_id)
		var days: Array = []
		var seen := {}
		var observed_electronic := 0
		var observed_intact := 0
		var invalid: Array[String] = []
		for day in range(1, 33):
			var draws: Array[String] = []
			for slot in 10:
				var id: String = DiveKeepsakes.slot_item(map_id, day, slot)
				draws.append(id)
				seen[id] = true
				var definition: Dictionary = Items.get_item(id)
				var electronic := bool(definition.get("electronic", false))
				var condition := str(definition.get("condition", ""))
				var intact := condition == "intact"
				observed_electronic += int(electronic)
				observed_intact += int(intact)
				if electronic:
					electronic_conditions[condition] = true
				if id == Items.keepsake_id(CLOCK_BASE, condition):
					clock_conditions[condition] = true
				if not known.has(id) or condition == "repaired" or (electronic and intact):
					invalid.append("day=%d slot=%d id=%s" % [day, slot, id])
			for slot in range(9, -1, -1):
				if draws[slot] != DiveKeepsakes.slot_item(map_id, day, slot):
					invalid.append("day=%d slot=%d 重抽不一致" % [day, slot])
			days.append(str(draws))
		check(DiveKeepsakes.has_pool(map_id) and invalid.is_empty(), "%s 的 32×10 槽可重放且不生成修复件或完好电子品：%s" % [map_id, invalid.slice(0, 5)])
		check(seen.size() > 10 and observed_electronic > 0 and observed_intact > 0
			and days[0] != days[1], "%s 不是常量池，含旧电子物和完整的非电子物" % map_id)
		signatures[days[0]] = true
	check(signatures.size() == 10, "首日十张海图序列彼此区分")
	check(electronic_conditions.size() == 2 and electronic_conditions.has("worn") and electronic_conditions.has("broken"),
		"抽样中的电子件只有老旧与破损")
	check(clock_conditions.size() == 3 and clock_conditions.has("intact"), "机械闹钟仍可自然刷出三种品相")
	check(DiveKeepsakes.slot_item("dive_zone1", 1, -1).is_empty()
		and DiveKeepsakes.slot_item("dive_zone1", 1, 10).is_empty()
		and not DiveKeepsakes.has_pool("unknown") and DiveKeepsakes.slot_item("unknown", 1, 0).is_empty(), "拒绝无效海图或槽位")


func verify_catalog_actions() -> void:
	var mug: String = Items.keepsake_id("keepsake_mug", "worn")
	check(Items.collectible_can(mug, "place_room") and Items.collectible_can(mug, "throw")
		and not Items.collectible_can(mug, "unknown") and Items.collectible_mount(mug) == "right_hand",
		"普通收藏品可摆放、可丢出、挂右手，未知能力返回否")
	for context: String in ["room_use", "held_use"]:
		check(Items.collectible_action(mug, context).is_empty(), "普通摆件没有使用动作：" + context)
		for condition: String in CONDITIONS:
			var id: String = Items.keepsake_id(CLOCK_BASE, condition)
			var action: Dictionary = Items.collectible_action(id, context)
			if condition == "broken":
				check(action.is_empty(), "破损闹钟没有使用动作：" + context)
			else:
				var allowed: Array = action.get("conditions", [])
				check(action.get("id") == "read_clock" and not str(action.get("label", "")).is_empty()
					and allowed.has("intact" if condition == "repaired" else condition) and not allowed.has("broken"), id + " 返回有效的读时定义：" + context)
	check(Items.collectible_action(Items.keepsake_id(CLOCK_BASE, "worn"), "unknown").is_empty(), "闹钟不响应未知使用场景")


func verify_physics() -> void:
	var id: String = Items.keepsake_id("keepsake_mug", "worn")
	var fixture := Node3D.new()
	root.add_child(fixture)
	var impact := [-1, -1]
	var bodies: Array[RigidBody3D] = []
	for i in 2:
		var layer := LAND_MASK if i == 0 else WET_MASK
		var floor_layer := 8192 if i == 0 else WET_MASK
		var x := -5.0 if i == 0 else 5.0
		var floor_body := StaticBody3D.new()
		floor_body.collision_layer = floor_layer
		floor_body.collision_mask = 0
		floor_body.position = Vector3(x, -0.25, 0.0)
		var shape := CollisionShape3D.new()
		var slab := BoxShape3D.new()
		slab.size = Vector3(6.0, 0.5, 6.0)
		shape.shape = slab
		floor_body.add_child(shape)
		fixture.add_child(floor_body)
		var body: RigidBody3D = Body.make(id, i == 1)
		if not check(is_instance_valid(body), "物理夹具可创建 %s（wet=%s）" % [id, i == 1]):
			fixture.queue_free()
			return
		check(body.collision_mask == layer and not body.freeze, "物理夹具遮罩正确且非冻结 wet=%s" % (i == 1))
		body.position = Vector3(x, 3.0, 0.0)
		body.contact_monitor = true
		body.max_contacts_reported = 8
		body.body_entered.connect(func(other: Node):
			if other == floor_body and impact[i] < 0:
				impact[i] = Engine.get_physics_frames())
		fixture.add_child(body)
		bodies.append(body)
	var land := bodies[0]
	var wet := bodies[1]
	check(wet.gravity_scale > 0.0 and wet.gravity_scale < land.gravity_scale and wet.linear_damp > land.linear_damp,
		"水下使用正重力但更弱、阻力更大：g=%s/%s damp=%s/%s" % [land.gravity_scale, wet.gravity_scale, land.linear_damp, wet.linear_damp])
	await steps(22)
	var sample := "land y=%.3f vy=%.3f / wet y=%.3f vy=%.3f" % [land.position.y, land.linear_velocity.y, wet.position.y, wet.linear_velocity.y]
	print("[keepsakes] 下落采样 ", sample)
	check(land.linear_velocity.y < wet.linear_velocity.y - 0.1 and wet.linear_velocity.y < -0.02, "两种介质真实下落，水下更慢：" + sample)
	check(wet.position.y > land.position.y + 0.05 and wet.position.y < 2.99 and impact == [-1, -1], "首次碰撞前陆地下落更远：" + sample)
	for i in 400:
		if impact[0] >= 0 and impact[1] >= 0: break
		await physics_frame
	check(impact[0] >= 0 and impact[1] > impact[0], "实际碰撞信号先陆后水：%s" % str(impact))
	await steps(45)
	for body in bodies:
		check(body.position.y > -0.2 and body.position.y < float(body.call("height")) + 0.35
			and absf(body.linear_velocity.y) < 0.25,
			"未穿过真实支撑且已静止 mask=%d y=%.4f vy=%.4f" % [body.collision_mask, body.position.y, body.linear_velocity.y])
	fixture.queue_free()
	await process_frame


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "res://outputs/keepsakes-%s.png" % name
	if check(image != null and not image.is_empty() and image.save_png(path) == OK, "真实场景截图 " + path):
		print("[keepsakes] %s PNG: %s" % [name, ProjectSettings.globalize_path(path)])


func verify_land() -> void:
	var item_id: String = Items.keepsake_id("keepsake_mug", "worn")
	var second_id: String = Items.keepsake_id("keepsake_globe", "broken")
	var owner = main.keepsakes
	var rejected: Dictionary = owner.equip(item_id)
	check(not rejected.get("ok", false) and not str(rejected.get("reason", "")).is_empty()
		and owner.held_id() == "", "背包没有时拒绝装备且说明原因：%s" % rejected)
	check(inventory.add(item_id, 1).ok and inventory.add(second_id, 1).ok, "陆地交易种子进入真实背包")
	var afloat: Dictionary = owner.equip(item_id)
	check(not afloat.get("ok", false) and owner.held_id().is_empty(), "桨位不能新拿出收藏品")
	main.restore_world_state({"zone": "zone1", "landing": "main", "mode": 0,
		"player": [8.35, 1.38, 10.6], "far_sea": false})
	await steps(5)
	print("[keepsakes] 室外释放夹具 player=", main.player.global_position, " state=", main.actor_controller.state_id())
	main.hud.open_tab("bag")
	var options: Array = main.hud._pocket_options(item_id)
	check(options.size() >= 1 and options[0].get("id", "") == "keepsake_hold"
		and not options[0].get("disabled", false), "正式口袋显示拿在手上，不暴露售价")
	main.hud._pocket_command(item_id, "keepsake_hold")
	if not check(owner.held_id() == item_id and inventory.count(item_id) == 1 and not main.hud.is_panel_open(),
		"背包指令只装备、不消费并关闭面板"): return
	await steps(3)
	var socket: Node3D = main.player.item_socket
	check(socket != null and socket.get_parent() is BoneAttachment3D and socket.get_parent().bone_name == "arm.R.tip"
		and socket.get_node_or_null("HeldKeepsake") is Node3D, "实际人物右手骨挂载独立收藏品视觉")
	if DisplayServer.get_name() != "headless":
		var before_cam: Transform3D = main.cam.global_transform
		main.cam.set_process(false)
		var shoulder: Vector3 = socket.global_position
		main.cam.global_position = shoulder + main.player.global_basis.x * 1.65 + main.player.global_basis.z * 1.65 + Vector3.UP * 0.52
		main.cam.look_at(shoulder - Vector3.UP * 0.05)
		await capture("hand")
		main.cam.global_transform = before_cam
		main.cam.set_process(true)
	key(KEY_T, true)
	key(KEY_T, false)
	check(owner.held_id() == item_id and inventory.count(item_id) == 1, "丢出在下一物理帧才结算")
	await steps(8)
	var state: Dictionary = owner.fixture_state()
	check(state.world.size() == 1 and state.room.is_empty() and state.held == "" and inventory.count(item_id) == 0,
		"主场景丢出：背包→独立室外刚体，world=%d room=%d held=%s" % [state.world.size(), state.room.size(), state.held])
	var outdoor_at := Vector3.ZERO
	if state.world.size() == 1:
		var outdoor: RigidBody3D = state.world[0]
		outdoor.contact_monitor = true
		outdoor.max_contacts_reported = 5
		var reached_ground := false
		for i in 156:
			await physics_frame
			for other in outdoor.get_colliding_bodies():
				if other is StaticBody3D and other.collision_layer & LAND_MASK: reached_ground = true
			if reached_ground and outdoor.sleeping: break
		outdoor_at = outdoor.global_position
		check(reached_ground and outdoor.collision_mask == LAND_MASK and outdoor_at.is_finite() and outdoor_at.y > 1.10
			and outdoor_at.y < 1.8 and absf(outdoor.linear_velocity.y) < 0.28, "室外刚体被甲板接住并稳定：contact=%s pose=%s vy=%s" % [reached_ground, outdoor_at, outdoor.linear_velocity.y])
	main.room_controller.enter(true)
	await steps(5)
	if not check(main.room_service.inside and main.room.visible, "进入真实房间场景"): return
	# The entry position deliberately falls in the protected front-door lane.
	# Face a clear patch of bedroom floor so this fixture checks a legal V placement.
	var room_point: Vector3 = main.room.to_global(Vector3(1.15, 0, 0.45))
	main.actor_controller.restore_pose({"mode": 0, "player": [room_point.x, room_point.y, room_point.z]})
	await steps(3)
	var heading: Vector3 = main.room.global_basis * Vector3.FORWARD
	main.player.body_pivot.global_rotation.y = atan2(heading.x, heading.z)
	var equip_room: Dictionary = owner.equip(second_id)
	check(equip_room.get("ok", false), "装备室内收藏品：%s" % equip_room)
	print("[keepsakes] 房间放下夹具 player=", main.player.global_position)
	key(KEY_V, true)
	key(KEY_V, false)
	await steps(10)
	state = owner.fixture_state()
	if not check(state.room.size() == 1 and state.held == "" and inventory.count(second_id) == 0,
		"真实房间支撑上放下：room=%d held=%s" % [state.room.size(), state.held]):
		main.room_controller.exit(true)
		return
	var planted: RigidBody3D = state.room[0]
	await steps(30)
	var planted_at := planted.global_position
	check(main.room.is_ancestor_of(planted) and planted.is_visible_in_tree() and planted.collision_mask == LAND_MASK
		and str(planted.get("item_id")) == second_id, "放置物在房间可见且保留成色与陆上碰撞：%s" % planted_at)
	if DisplayServer.get_name() != "headless":
		main.cam.target = planted_at + Vector3.UP * 0.22
		main.cam.distance = 3.0
		main.cam.refresh()
		main.cam.apply_pose()
		await steps(8)
		await capture("room")
	var expected: Dictionary = owner.to_dict()
	var snapshot := Save.encode(main)
	check(snapshot.get("keepsakes", {}) == expected and not expected.is_empty(), "主快照注册收藏品状态")
	var save_path := "user://keepsakes-fixture-%d.json" % OS.get_process_id()
	var written := Save.write(save_path, main)
	if not check(written.get("ok", false), "房间内隔离存档写盘：%s" % written.get("reason", "")):
		main.room_controller.exit(true)
		return
	var decoded := Save.read(save_path, main.save_registry)
	if not check(decoded.get("ok", false), "通过正式 registry 读回隔离存档：%s" % decoded.get("reason", "")):
		main.room_controller.exit(true)
		return
	check(expected.get("land", []).any(func(row: Dictionary) -> bool: return row.item_id == second_id and row.placed)
		and planted.get_node_or_null("PickupTrigger") == null and planted.get_node_or_null("UseTrigger") == null,
		"V 生成已摆放的普通收藏品，不注册 E 拾取或使用入口")
	main.room_decoration.open()
	if not check(main.room_decoration.is_open(), "先打开正式装饰模式再收回已摆物"):
		main.room_controller.exit(true)
		return
	var reclaimed: Dictionary = owner.reclaim_room_decoration(planted)
	main.room_decoration.close()
	await steps(3)
	check(reclaimed.get("ok", false) and inventory.count(second_id) == 1 and owner.fixture_state().room.is_empty()
		and not is_instance_valid(planted), "装饰收回准确品相至背包并移除同一实体：%s" % reclaimed)
	main.room_controller.exit(true)
	await steps(3)
	check(not main.room_service.inside and not main.room.visible, "读档前确认已离开真实房间")
	check(owner.equip(second_id).get("ok", false), "读档前刻意保留选中态")
	var restored := Save.restore(main, decoded.snapshot)
	if not check(restored.get("ok", false), "主快照正式恢复：%s" % restored): return
	await steps(6)
	state = owner.fixture_state()
	check(main.room_service.inside and state.room.size() == 1 and inventory.count(second_id) == 0 and state.held == "",
		"读档恢复室内物而不复制库存，瞬态手持清空")
	if state.room.size() == 1:
		check(state.room[0].global_position.distance_to(planted_at) < 0.15, "室内放置世界坐标往返：%s → %s" % [planted_at, state.room[0].global_position])
	if outdoor_at != Vector3.ZERO:
		check(state.world.size() == 1 and state.world[0].global_position.distance_to(outdoor_at) < 0.35,
			"同档独立保留室外落点：%s" % outdoor_at)
	if state.room.size() == 1 and state.world.size() == 1:
		check(state.room[0].get("item_id") == second_id and state.world[0].get("item_id") == item_id,
			"读档保留室内外物品的具体成色")
	owner.from_dict(decoded.snapshot.keepsakes)
	await steps(3)
	state = owner.fixture_state()
	check(state.world.size() == 1 and state.room.size() == 1 and state.held == "",
		"同一收藏品快照二次应用替换状态，不追加落物")
	main.room_controller.exit(true)
	await steps(3)
	if state.room.size() == 1 and is_instance_valid(state.room[0]):
		check(not state.room[0].is_visible_in_tree(), "出门后已恢复的室内收藏品不显示在外面")

	var old_snapshot := Save.encode(main)
	old_snapshot.erase("keepsakes")
	var legacy := Save.decode(JSON.stringify(old_snapshot))
	if not check(legacy.get("ok", false), "缺少可选块的 v4 快照仍能解码：%s" % legacy.get("reason", "")):
		return
	var migrated := Save.restore(main, legacy.snapshot)
	await steps(3)
	state = owner.fixture_state()
	check(migrated.get("ok", false) and state.world.is_empty() and state.room.is_empty() and state.held == "",
		"旧 v4 快照恢复空收藏品状态，不保留当前场景的落物：%s" % migrated.get("reason", ""))


func click_pocket_button(button: BaseButton) -> void:
	var at := button.get_global_transform_with_canvas() * (button.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event, true)
		await process_frame


func open_pocket_actions(id: String) -> bool:
	main.hud.close_card()
	main.hud.open_tab("bag")
	await process_frame
	for slot: Button in main.hud.pockets.slots:
		if slot.get_meta("item_id", "") == id:
			await click_pocket_button(slot)
			return check(main.hud.pockets.selected_id == id and main.hud.pockets.actions.is_visible_in_tree(),
				"实际点击打开指定收藏品的口袋菜单：" + id)
	return check(false, "口袋网格没有找到收藏品：" + id)


func pocket_button(command: String) -> Button:
	for button: Button in main.hud.pockets.action_buttons():
		if button.get_meta("item_action", "") == command and button.is_visible_in_tree(): return button
	return null


func reject_pocket_use(id: String, label: String) -> void:
	var before: Dictionary = inventory.to_dict()
	var held: String = main.keepsakes.held_id()
	# 不经 UI 的拒绝分支：即使直接提交被藏起或禁用的命令，也不能绕过门禁。
	var result: Dictionary = main.hud.keepsake_command.call(id, USE_COMMAND)
	check(not result.get("ok", false) and not str(result.get("reason", "")).is_empty()
		and inventory.to_dict() == before and main.keepsakes.held_id() == held, label + "：%s" % result)


func verify_clock() -> void:
	var owner = main.keepsakes
	var bag_before: Dictionary = inventory.to_dict()
	var land_before: Dictionary = owner.to_dict()
	var time_before: Dictionary = main.world_clock.to_dict()
	main.room_controller.enter(true)
	await steps(5)
	if check(main.room_service.inside, "闹钟接受性使用同一隔离 Main 的正式房间"):
		await verify_clock_inputs()
	main.interactor.set_process(false)
	main.interactor.active = false
	main.hud.close_card()
	main.room_decoration.close()
	main.room_controller.exit(true)
	check(owner.from_dict(land_before), "闹钟夹具清理后恢复原有收藏品状态")
	inventory.from_dict(bag_before)
	main.world_clock.from_dict(time_before)
	await steps(3)


func verify_clock_inputs() -> void:
	var clock: String = Items.keepsake_id(CLOCK_BASE, "worn")
	var broken: String = Items.keepsake_id(CLOCK_BASE, "broken")
	var mug: String = Items.keepsake_id("keepsake_mug", "worn")
	var owner = main.keepsakes
	owner.stow()
	if not check(inventory.add(clock, 1).ok and inventory.add(broken, 1).ok and inventory.add(mug, 1).ok,
		"种入可用闹钟、破损闹钟和普通摆件"):
		return
	check(owner.has_use_action(clock) and not owner.has_use_action(broken) and not owner.has_use_action(mug),
		"服务只为可用品相闹钟暴露使用动作")
	var before: Dictionary = inventory.to_dict()
	if not await open_pocket_actions(clock): return
	var use := pocket_button(USE_COMMAND)
	check(use == null or use.disabled, "未手持的可用闹钟没有可点的使用入口")
	reject_pocket_use(clock, "口袋正式命令拒绝未手持的闹钟")
	var hold := pocket_button("keepsake_hold")
	if not check(hold != null and not hold.disabled, "闹钟有可点击的拿在手上入口"): return
	await click_pocket_button(hold)
	if not check(owner.held_id() == clock and inventory.to_dict() == before, "实际点击拿起闹钟，不扣背包库存"): return
	if not await open_pocket_actions(clock): return
	use = pocket_button(USE_COMMAND)
	var action: Dictionary = Items.collectible_action(clock, "held_use")
	if not check(use != null and not use.disabled and use.text == action.get("label", ""), "手持菜单出现总表定义的读时按钮"): return
	var test_time: Dictionary = main.world_clock.to_dict()
	test_time.seconds = 13 * 3600 + 27 * 60
	main.world_clock.from_dict(test_time)
	var held_time: String = main.world_clock.query().text
	main.hud.toast("")
	await click_pocket_button(use)
	check(str(main.hud.toast_snapshot().text).contains(held_time) and inventory.to_dict() == before and owner.held_id() == clock,
		"实际口袋点击读当前 WorldClock，库存及手持不变：" + held_time)
	if DisplayServer.get_name() != "headless": await capture("clock-held")
	main.hud.close_card()

	# 用真实口袋持有普通摆件和破损闹钟，确认拒绝并非仅因为未手持。
	for id: String in [mug, broken]:
		if not await open_pocket_actions(id): return
		hold = pocket_button("keepsake_hold")
		if not check(hold != null and not hold.disabled, "仍可以拿在手上：" + id): return
		await click_pocket_button(hold)
		if not check(owner.held_id() == id, "已真实手持待测品相：" + id): return
		if not await open_pocket_actions(id): return
		use = pocket_button(USE_COMMAND)
		check(use == null if id == mug else (use == null or use.disabled), "手持普通摆件或破损闹钟不可用：" + id)
		reject_pocket_use(id, "口袋正式命令拒绝使用 " + id)
		main.hud.close_card()
	check(inventory.to_dict() == before, "使用/拒绝流程均未扣减库存")

	# 只安排房间夹具的站位与摆点，近距使用仍由真实 E 和 Interactor 仲裁。
	var start: Vector3 = main.room.to_global(Vector3(-0.35, 0.0, 1.45))
	main.actor_controller.restore_pose({"mode": 0, "player": [start.x, start.y, start.z]})
	await steps(5)
	main.room_decoration.open()
	if not check(main.room_decoration.is_open(), "打开装饰以安排两个闹钟的实体摆点"): return
	await steps(2)
	var placed: Dictionary = owner.place_room_decoration(clock, "floor", Vector2(0.90, -0.50), 0.0)
	var placed_broken: Dictionary = owner.place_room_decoration(broken, "floor", Vector2(0.80, 0.55), 0.0)
	main.room_decoration.close()
	var rooms: Array = owner.fixture_state().room
	if not check(placed.get("ok", false) and placed_broken.get("ok", false) and rooms.size() == 2,
		"房间摆入两个确切品相：%s / %s" % [placed, placed_broken]): return
	var working: RigidBody3D
	var damaged: RigidBody3D
	for body: RigidBody3D in rooms:
		if body.get("item_id") == clock: working = body
		if body.get("item_id") == broken: damaged = body
	if not check(working != null and damaged != null, "fixture_state 返回两个确切品相实体"): return
	check(damaged.get_node_or_null("UseTrigger") == null and damaged.get_node_or_null("PickupTrigger") == null,
		"破损闹钟摆到房间后也不注册使用或拾取入口")
	var trigger := working.get_node_or_null("UseTrigger") as Node3D
	if not check(trigger != null and working.get_node_or_null("PickupTrigger") == null,
		"可用闹钟只注册使用入口，不注册普通拾取"): return
	var near_clock: Vector3 = main.room.to_global(Vector3(0.9, 0.0, -1.12))
	main.actor_controller.restore_pose({"mode": 0, "player": [near_clock.x, near_clock.y, near_clock.z]})
	main.interactor.set_interaction_context("room")
	main.interactor.active = true
	main.interactor.set_process(true)
	await steps(5)
	# Interactor clears require_release in _process, not in a physics step.
	await process_frame
	await process_frame
	main.interactor.refresh_now()
	var candidates: Array = main.interactor.candidates()
	if not check(candidates.has(trigger), "角色站在真实使用热区内，闹钟进入近距仲裁"): return
	for i in candidates.size():
		if main.interactor.target == trigger: break
		key(KEY_Q, true)
		key(KEY_Q, false)
	if not check(main.interactor.target == trigger, "近距提示锁定可用闹钟"): return
	test_time.seconds = 17 * 3600 + 43 * 60
	main.world_clock.from_dict(test_time)
	var room_time: String = main.world_clock.query().text
	var placed_stock: Dictionary = inventory.to_dict()
	var placed_state: Dictionary = owner.to_dict()
	main.hud.toast("")
	key(KEY_E, true)
	for frame in 12:
		await process_frame
		if str(main.hud.toast_snapshot().text).contains(room_time): break
	key(KEY_E, false)
	var shown := str(main.hud.toast_snapshot().text)
	check(room_time != held_time and shown.contains(room_time), "近距 E 显示更新后的 WorldClock %s，实际 %s" % [room_time, shown])
	check(inventory.to_dict() == placed_stock, "看闹钟不改变库存")
	check(owner.to_dict() == placed_state, "看闹钟不改变收藏品记录")
	check(owner.held_id().is_empty(), "看闹钟后保持空手")
	if DisplayServer.get_name() != "headless":
		main.cam.target = working.global_position + Vector3.UP * 0.45
		main.cam.distance = 6.0
		main.cam.apply_pose()
		await capture("clock-room")


func aim_at_item(map: Node, runtime: Node, only_id := "") -> Dictionary:
	var mover = map.dive_controller
	mover.set_physics_process(false)
	mover.set_process(false)
	var camera: Camera3D = mover.camera
	for row: Dictionary in runtime.fixture_state().items:
		if not only_id.is_empty() and row.item_id != only_id: continue
		var body: RigidBody3D = row.body
		var target := body.global_position + Vector3.UP * float(body.call("height")) * 0.52
		for direction: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]:
			var diver := target + direction * 1.45 + Vector3.UP * 1.05
			if map.has_method("blocked") and map.blocked(diver): continue
			map.debug_teleport(diver)
			camera.global_position = diver + direction * 1.2 + Vector3.UP * 0.7
			camera.look_at(target, Vector3.UP)
			await steps(7)
			var state: Dictionary = runtime.fixture_state()
			if state.near == body and not str(state.hint).is_empty():
				print("[keepsakes] 潜水拾取夹具 slot=%d item=%s diver=%s body=%s" % [row.slot, row.item_id, diver, body.global_position])
				return row
	return {}


func finish_dive() -> void:
	var map = main.dive.runtime
	if not is_instance_valid(map): return
	# 夹具不走玩家 5 米上浮门禁，直接收束到唯一 surface 状态。
	if map.has_method("abort_to_surface"):
		map.abort_to_surface()
	else:
		var controller: Node = map.get("dive_controller")
		if controller != null: controller.abort_to_surface()
	map.phase_machine.tick(map.ENTER_TIME)
	await steps(4)
	check(main.is_inside_tree() and not main.dive.active, "正常上浮返回原主场景")


func verify_dive() -> void:
	if not check(main.dive.enter_map("zone1"), "进入真实旧海图 zone1"): return
	var map = main.dive.runtime
	var runtime: Node = main.dive.keepsake_runtime()
	if not check(is_instance_valid(runtime), "主会话公开真实水下收藏品节点"):
		await finish_dive()
		return
	var entering: Dictionary = runtime.fixture_state()
	check(not entering.ready and entering.items.is_empty() and not runtime.queue_key(KEY_G) and not runtime.queue_key(KEY_T),
		"入水过场不刷新，也不接受拾取或丢出")
	map.phase_machine.tick(map.ENTER_TIME)
	for i in 45:
		if runtime.fixture_state().ready: break
		await physics_frame
	var state: Dictionary = runtime.fixture_state()
	check(state.ready and state.pending.is_empty() and int(state.day) > 0 and int(state.supports) > 0 and state.items.size() in range(1, 11),
		"zone1 完成装配且实刷 1 至 10 槽（允许跳过无安全落点槽）：day=%d supports=%d items=%d" % [state.day, state.supports, state.items.size()])
	var slots := {}
	for row: Dictionary in state.items:
		check(not slots.has(row.slot) and row.item_id == DiveKeepsakes.slot_item(map.map_id, state.day, row.slot)
			and row.body is RigidBody3D and row.body.collision_mask == WET_MASK,
			"zone1 物理槽 %d 与当天目录一致：%s" % [row.slot, row.item_id])
		slots[row.slot] = true
	var row: Dictionary = await aim_at_item(map, runtime)
	if not check(not row.is_empty(), "真实海图区有可到达、在相机内且显示提示的刚体"):
		await finish_dive()
		return
	check(str(runtime.fixture_state().hint).contains("[G]"), "实际潜水拾取提示包含键位")
	if DisplayServer.get_name() != "headless":
		var camera: Camera3D = map.dive_controller.camera
		var before_cam := camera.global_transform
		var target: Vector3 = row.body.call("focus_point")
		var character: Node3D = map.dive_controller.character
		var was_visible := character.visible
		character.hide() # Asset closeup only; the targeting and HUD still use the actual diver.
		camera.global_position = target + (camera.global_position - target).normalized() * 1.60 + Vector3.RIGHT * 0.48
		camera.look_at(target + Vector3.UP * 0.19)
		await steps(18)
		await capture("dive")
		character.visible = was_visible
		camera.global_transform = before_cam
		await steps(7)
	var bag_before: Dictionary = inventory.to_dict()
	inventory.from_dict({"capacity": 1, "counts": {"lettuce_seed": 1}})
	var bag_full: Dictionary = inventory.to_dict()
	check(runtime.queue_key(KEY_G), "满包时仍可提交 G，由实际交易拒绝")
	await steps(3)
	check(inventory.to_dict() == bag_full and runtime.fixture_state().items.size() == state.items.size()
		and is_instance_valid(row.body), "满包失败不消耗每日槽或移除刚体")
	inventory.from_dict(bag_before)
	var before: int = inventory.count(row.item_id)
	check(runtime.queue_key(KEY_G) and inventory.count(row.item_id) == before, "G 在物理帧才结算")
	await steps(3)
	check(inventory.count(row.item_id) == before + 1 and not is_instance_valid(row.body)
		and runtime.fixture_state().items.size() == state.items.size() - 1, "G 拾取一次，移除同一刚体")
	var auto_held: bool = main.keepsakes.held_id() == row.item_id
	check(auto_held, "潜水首次拾取自动选中且保留入包数量")
	var thrown := false
	if auto_held:
		check(runtime.queue_key(KEY_T) and inventory.count(row.item_id) == before + 1, "水下 T 在物理帧才结算")
		await steps(3)
		var drops: Array = runtime.fixture_state().items.filter(func(entry: Dictionary): return entry.slot == -1)
		thrown = drops.size() == 1 and drops[0].item_id == row.item_id
		check(thrown and main.keepsakes.held_id() == "" and inventory.count(row.item_id) == before,
			"水下 T 转为独立非每日槽刚体：drops=%d held=%s" % [drops.size(), main.keepsakes.held_id()])
		if thrown:
			var drop: RigidBody3D = drops[0].body
			check(not drop.freeze and drop.collision_mask == WET_MASK and drop.linear_velocity.length() > 0.1,
				"水下丢出获得真实刚体速度：%s" % drop.linear_velocity)
	await finish_dive()
	if thrown:
		check(main.ninth_picture.to_dict().landed == "", "G 拾到又用 T 丢掉，上浮不能记成带回")
		var slot_path := "user://keepsakes-submerged-%d.json" % OS.get_process_id()
		var written := Save.write(slot_path, main)
		if check(written.ok and written.snapshot.keepsakes.submerged.get("dive_zone1", []).size() == 1,
			"上浮后正式写盘保留水下丢出物"):
			var readback := Save.read(slot_path, main.save_registry)
			check(readback.ok and main.keepsakes.from_dict(preload("res://src/keepsakes/keepsake_snapshot.gd").empty())
				and Save.restore(main, readback.snapshot).ok, "清空运行态后用隔离磁盘档恢复水下落物和耗损")
	if not check(main.dive.enter_map("zone1"), "同日重入 zone1"): return
	map = main.dive.runtime
	runtime = main.dive.keepsake_runtime()
	map.phase_machine.tick(map.ENTER_TIME)
	for i in 45:
		if runtime.fixture_state().ready: break
		await physics_frame
	var revisited: Dictionary = runtime.fixture_state()
	var daily: Array = revisited.items.filter(func(entry: Dictionary): return entry.slot >= 0)
	var drops_on_revisit: Array = revisited.items.filter(func(entry: Dictionary): return entry.slot == -1)
	check(revisited.ready and revisited.day == state.day and daily.size() == state.items.size() - 1
		and not daily.any(func(entry: Dictionary): return entry.slot == row.slot), "同日重入不重复刷已拾取槽")
	if thrown:
		check(drops_on_revisit.size() == 1 and drops_on_revisit[0].item_id == row.item_id,
			"读盘后重入仍能找到独立的水下丢出物")
	await finish_dive()

func verify_home() -> void:
	var entry := Vector3(13.0, 1.12, 22.0)
	check(Grid.resolve(entry).get("source", "") == "home_seabed", "正式家园海底格入口")
	if not check(main.dive.request_dive(entry), "正式过场接受家园潜水请求"): return
	for i in 570:
		if not main.dive.switching: break
		await physics_frame
	var runtime: Node = main.dive.keepsake_runtime()
	if not check(main.dive.active and not main.dive.switching and is_instance_valid(runtime), "完成正式家园入水过场并装配收藏品"): return
	for i in 45:
		if runtime.fixture_state().ready: break
		await physics_frame
	var state: Dictionary = runtime.fixture_state()
	check(state.ready and state.supports == 0 and not state.items.is_empty(),
		"家园复用真实海床并有自然刷新：%d 个" % state.items.size())
	for row: Dictionary in state.items:
		check(row.body.collision_mask == WET_MASK and row.body.collision_layer != WET_MASK,
			"家园刚体不进入角色净空/海床探测层")
	main.dive.debug_surface()
	for i in 570:
		if not main.dive.switching: break
		await physics_frame
	check(main.is_inside_tree() and not main.dive.active and not is_instance_valid(runtime), "正式家园上浮卸载所有收藏品实体")

# 隔离档从岸上手持原件开始。真实交换、T 抛下、G 拾回，最终仅剩一件时缺氧归零。
func verify_repaired_drop() -> void:
	var worn := "keepsake_tea_kettle_worn"
	var fixed := "keepsake_tea_kettle_repaired"
	var owner = main.keepsakes
	var session = main.dive
	main._place_new_traveler()
	await steps(4)
	if not check(inventory.add_all({worn: 1, "parts": 1}) and owner.equip(worn).ok, "岸上手持老旧壶"): return
	await steps(3)
	if not check(main.keepsake_repairs.commit(worn).ok, "修理手上那件旧壶"): return
	await steps(3)
	check(owner.held_id().is_empty() and main.player.item_socket.get_node_or_null("HeldKeepsake") == null, "修完原件不留手持残影")
	if not check(owner.equip(fixed).ok and session.enter_map("zone1"), "带自己的修后壶下水"): return
	var map = session.runtime
	var runtime: Node = session.keepsake_runtime()
	map.phase_machine.tick(map.ENTER_TIME)
	for i in 60:
		if runtime.fixture_state().ready: break
		await physics_frame
	var anchor := await aim_at_item(map, runtime)
	if not check(not anchor.is_empty(), "找一处可达水下站位"):
		await finish_dive(); return
	# 旧图的抛出需通过地面支撑和玩家通路两道检查，沿已知可达站位朝物件方向投出。
	if not check(runtime.queue_key(KEY_T), "从可达站位抛下修复件"):
		await finish_dive(); return
	await steps(14)
	var personal: Array = runtime.fixture_state().items.filter(func(row: Dictionary): return row.slot == -1 and row.item_id == fixed)
	if not check(personal.size() == 1 and inventory.count(fixed) == 0, "真实生成一只个人修好壶并扣原件：%s" % main.hud.toast_snapshot().text):
		await finish_dive(); return
	var dropped := await aim_at_item(map, runtime, fixed)
	if not check(not dropped.is_empty() and dropped.slot == -1 and runtime.queue_key(KEY_G), "对真实个人落物按 G"):
		await finish_dive(); return
	await steps(5)
	await process_frame
	check(not is_instance_valid(dropped.body) and inventory.count(fixed) == 1 and session.dive_bag_total() == 1
		and session.dive_bag_entries()[0].id == fixed, "回收保留修复品相并且只入账一次：%s，壶数 %d" % [session.dive_bag_entries(), inventory.count(fixed)])
	var receipts := []
	session.catch_returned.connect(func(rows: Array): receipts.append(rows), CONNECT_ONE_SHOT)
	session.air.air = 0.001
	check(session.air.update(0.1, 20.0, false, false) == "empty", "模拟耗尽最后一口气")
	await finish_dive()
	check(receipts == [[]] and inventory.count(fixed) == 0 and main.ninth_picture.to_dict().landed == "", "仅一件时向下取整全失，返航后不虚记带回")

func verify_rotor() -> void:
	# 地球仪：球体独立网格、绕自身倾轴转动，底座和半环不动。
	var span := Items.collectible_display_span("keepsake_globe")
	check(absf(span - 2.25) < 0.001, "地球仪海底展示最长边 2.25 m：%.3f" % span)
	var body := Body.make("keepsake_globe", false, span)
	if not check(body != null, "可载入地球仪并放大到展示尺寸"): return
	body.freeze = true
	root.add_child(body)
	check(bool(body.call("has_rotor")) and Body.rotor_node(body) != null, "包装声明了独立可转球体")
	var rotor := Body.rotor_node(body)
	var base := body.get_node("Visual").get_node("globe_Matte") as MeshInstance3D
	var ring := body.get_node("Visual").get_node("globe_Metal") as MeshInstance3D
	if not check(rotor != null and base != null and ring != null, "球体、底座与半环是三个独立网格"):
		body.free()
		return
	var body_pose := body.global_transform
	var base_pose := base.transform
	var ring_pose := ring.transform
	var before := rotor.transform * rotor.get_aabb().get_center()
	check(bool(body.call("spin", 1.2)), "可转动球体")
	var after := rotor.transform * rotor.get_aabb().get_center()
	check(rotor.transform != Transform3D.IDENTITY and base.transform == base_pose and ring.transform == ring_pose,
		"只有球体转动，底座和半环保持原位")
	check(body.global_transform == body_pose, "转动不改刚体姿态")
	check(after.distance_to(before) < 0.004, "球体绕球心转动，球心不漂移")
	var local_center: Vector3 = body.get_meta("rotor_center_m")
	check((rotor.transform * local_center).distance_to(local_center) < 0.0001, "旋转轴穿过登记的球心")
	check(not Items.collectible_action("keepsake_globe", "room_use").is_empty(),
		"完好的地球仪登记了房间内转动")
	check(Items.collectible_action("keepsake_globe_broken", "room_use").is_empty(),
		"破损地球仪不提供转动入口")
	body.free()


func run() -> void:
	# 在启动 Main 之前拦截误用；runner 为每次执行建立独立的 user://。
	var user_dir := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	var args := OS.get_cmdline_user_args()
	var has_slot_override := false
	for arg in args:
		if arg == "--load" or arg.begins_with("--load=") or arg.begins_with("--savepath=") or arg == "--saveshot":
			has_slot_override = true
	if check(bool(ProjectSettings.get_setting("application/config/use_custom_user_dir", false))
		and user_dir.begins_with("sea-verification/") and not ".." in user_dir.split("/")
		and user_dir.get_file() in ["keepsakes", "visual-keepsakes"] and not has_slot_override,
		"只允许隔离验证器的专项目录，拒绝覆盖存档路径"):
		verify_catalog()
		verify_rotor()
		await verify_physics()
		var scene: PackedScene = load("res://scenes/main.tscn")
		if check(scene != null, "主场景可加载"):
			main = scene.instantiate()
			main._save_path = "user://keepsakes-fixture-%d.json" % OS.get_process_id()
			main._autosave_on = false
			root.add_child(main)
			main.set_process(false)
			main.interactor.set_process(false)
			var economy := root.get_node("Economy")
			economy.set_process(false)
			inventory = economy.inventory
			await steps(4)
			if check(is_instance_valid(main.get("keepsakes")), "Main 将收藏品运行时接入真实场景"):
				await verify_land()
				await verify_clock()
				await verify_dive()
				if main.is_inside_tree() and not main.dive.active: await verify_home()
				if main.is_inside_tree() and not main.dive.active: await verify_repaired_drop()
			if is_instance_valid(main):
				if is_instance_valid(main.dive): main.dive.dispose()
				current_scene = null
				if is_instance_valid(main): main.free()
			main = null
			inventory = null
			await process_frame
			if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw
			await process_frame
	print("[keepsakes] %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
