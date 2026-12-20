extends SceneTree
## 手动复核：家园 D4 下潜，绕旧码头约 52 米深的屋顶找海草丛，在顶面就能抓齐三条。
## 三处各按 G 一次，检查电包为海虫 ×3。正常返航后当天重入应为空，隔天再看三处。

const Grid = preload("res://src/diving/dive_grid.gd")
const DiveBag = preload("res://src/diving/dive_bag.gd")

const TAG := "[seabed-materials]"
const SAVE_PATH := "user://seabed-materials-fixture.json"
const HOME := "dive_home_seabed"
const ENTRY := Vector3(13.0, 1.12, 22.0)
const STATIC_MASK := 1
const WORMS := ["worm_inlet", "worm_current", "worm_west"]
const FILM_WORMS := ["worm_current", "worm_wall", "worm_sand"]
# key -> [item_id, amount]
const NODES := {
	"soil_lower": ["soil", 2], "soil_east": ["soil", 1], "soil_north": ["soil", 1],
	"seed_bridge": ["seed", 2], "seed_bridge_east": ["seed", 1], "seed_far": ["seed", 2],
	"worm_inlet": ["sea_worm", 1], "worm_current": ["sea_worm", 1], "worm_west": ["sea_worm", 1],
	"worm_quay": ["sea_worm", 1], "worm_wall": ["sea_worm", 1], "worm_sand": ["sea_worm", 1],
}

var checks := 0
var failures := 0
var images := 0
var film_frame := 0
var film_tick := 0
const FILM_DIR := "res://outputs/sea-worm"
var main
var bag
var session
var map
var runtime: Node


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
		or user_dir.get_file() not in ["seabed-materials", "visual-seabed-materials"]:
		return false
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--load" or arg.begins_with("--load=") or arg.begins_with("--savepath=") or arg == "--saveshot":
			return false
	return true


func enter() -> bool:
	if not check(Grid.resolve(ENTRY).get("source", "") == "home_seabed", "正式水面格路由到家园"):
		return false
	if not check(session.request_dive(ENTRY), "Main 接受家园入水"):
		return false
	var deadline := Time.get_ticks_msec() + 45000
	while session.switching and Time.get_ticks_msec() < deadline:
		await process_frame
	map = session.runtime
	runtime = session.material_runtime()
	if not check(session.active and not session.switching and is_instance_valid(map) and is_instance_valid(runtime)
		and str(map.map_id) == HOME and str(map.phase) == "swim", "进入正式游泳态：家园海底"):
		return false
	for i in 120:
		if runtime.fixture_state().ready: break
		await physics_frame
	return check(runtime.fixture_state().ready, "采集点装配完成")


func exit_dive() -> bool:
	var previous: Node3D = map
	var mover: Node = map.dive_controller
	mover.set_process(true)
	# exit 的可见上浮只在水面约 6 米内生效：先游回入水点那条已验证的开阔水柱。
	map.debug_teleport(Vector3(ENTRY.x, float(map.dive_water_level()) - 2.0, ENTRY.z))
	await frames(3)
	if not check(session.surface(), "水面附近接受真实上浮命令"):
		return false
	check(not bool(map.get("_exit_compressed")), "上浮走可见上游泳姿，不是瞬移回岸")
	var deadline := Time.get_ticks_msec() + 30000
	while (session.active or session.switching) and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame
	var ok := check(not session.active and main.is_inside_tree() and not is_instance_valid(previous),
		"上浮返回同一个 Main 并卸载水下地图")
	map = null
	runtime = null
	return ok


func prop_for(key: String) -> Node3D:
	for body in runtime.get_children():
		if body is Node3D and str(body.get_meta("material_key", "")) == key: return body
	return null


func aim_at(body: Node3D) -> bool:
	var target := body.global_position + Vector3.UP * 0.22
	var camera: Camera3D = map.dive_controller.camera
	for direction: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]:
		var diver := target + direction * 1.45 + Vector3.UP * 0.95
		if map.has_method("blocked") and map.blocked(diver): continue
		map.debug_teleport(diver)
		camera.global_position = diver + direction * 1.1 + Vector3.UP * 0.55
		camera.look_at(target, Vector3.UP)
		await frames(7)
		if runtime.fixture_state().near and str(runtime.fixture_state().near_key) == str(body.get_meta("material_key", "")):
			return true
	return false


func keepsake_markers() -> Array[Vector3]:
	var layout: Node = map.find_child("KeepsakeLayout", true, false)
	var points: Array[Vector3] = []
	if layout == null: return points
	for group in layout.get_children():
		for child in group.get_children():
			if child is Marker3D: points.append((child as Marker3D).global_position)
	return points


func on_ground(body: Node3D) -> bool:
	var hit: Dictionary = map.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(body.global_position + Vector3.UP * 0.7,
			body.global_position - Vector3.UP * 0.9, STATIC_MASK))
	if hit.is_empty(): return false
	return absf(float(hit.position.y) - body.global_position.y) <= 0.06


func shown_span(body: Node3D) -> float:
	var visual := body.get_node_or_null("Visual") as Node3D
	if visual == null: return 0.0
	var box := AABB()
	var found := false
	for child in visual.get_children():
		var node := child as MeshInstance3D
		if node == null or node.mesh == null: continue
		box = node.mesh.get_aabb() if not found else box.merge(node.mesh.get_aabb())
		found = true
	if not found: return 0.0
	var scaled := box.size * visual.scale
	return maxf(scaled.x, maxf(scaled.y, scaled.z))


func capture(name: String) -> void:
	# headless 没有渲染帧，等 frame_post_draw 会永久挂住。
	if DisplayServer.get_name() == "headless": return
	images += 1
	await frames(4)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null: return
	image.convert(Image.FORMAT_RGBA8)
	image.save_png("res://outputs/seabed-materials-%s.png" % name)
	print(TAG, " PNG ", name)


func verify_layout() -> void:
	var state: Dictionary = runtime.fixture_state()
	check(state.keys.size() == NODES.size(), "六处街面材料和六处海虫全部出现：%s" % str(state.keys))
	var keep := keepsake_markers()
	for key: String in NODES:
		var body := prop_for(key)
		if not check(body != null, "存在采集物：" + key):
			continue
		var expected := str(NODES[key][0])
		check(str(body.get_meta("material_item", "")) == expected, "%s 产出既有物品 %s" % [key, expected])
		if expected == "sea_worm":
			var depth := float(map.dive_water_level()) - body.global_position.y
			check(depth >= 40 and depth <= (120 if key == "worm_sand" else 96), "%s 真实水深 %.1fm" % [key,depth])
			check(body.has_node("Visual/CoralBristleWorm") and body.is_visible_in_tree(), "%s 独立爬行海虫" % key)
			var normal := body.global_basis.y
			var front := body.global_position + normal * 1.8
			var start := Vector3(front.x, map.dive_water_level()-4.8,front.z)
			map.debug_teleport(start)
			check(not map.dive_route(front).is_empty(), "可从上方水柱游近 " + key)
			var start_pos: Vector3 = body.pickup_position()
			var on_surface := true
			var sand := preload("res://src/diving/seaweed_patch.gd").new()
			if key == "worm_sand": sand._load_sand_mask()
			for j in 12:
				var angle := TAU*j/12
				var p: Vector3 = body.to_global(Vector3(.52*cos(angle),0,.52*sin(angle)))
				var hit := body.get_world_3d().direct_space_state.intersect_ray(
					PhysicsRayQueryParameters3D.create(p + normal*.7, p - normal*.3, STATIC_MASK))
				on_surface = on_surface and not hit.is_empty() and normal.dot(hit.normal) > .99
				if key == "worm_sand":
					on_surface = on_surface and absf(sand._sand_height_at(p.x,p.z)-p.y)<.03 and sand._sand_depth_at(p.x,p.z) > 0.0
				else:
					on_surface = on_surface and p.distance_to(hit.position) < .03
				body._process(.18)
				on_surface = on_surface and absf(body.to_local(body.pickup_position()).y - .068) < .001
			sand.free()
			check(start_pos.distance_to(body.pickup_position()) > .04 and on_surface, "爬行全圈贴合支撑面 " + key)
		else:
			check(on_ground(body), "%s 落地，不悬空也不埋进地面" % key)
		var clearance := INF
		for point in keep:
			clearance = minf(clearance, Vector2(body.global_position.x - point.x,
				body.global_position.z - point.z).length())
		check(clearance >= 2.5, "%s 与收藏品定点保持 %.2f m 间距" % [key, clearance])
		check(not body.is_in_group("interactable"), "%s 不走海面泛用交互，由潜水输入独占" % key)
		if expected == "sea_worm": continue
		var span := float(body.get_meta("display_span", 0.0))
		check(is_equal_approx(span, {"soil":1.04, "seed":.76}[expected]) and absf(shown_span(body) - span) <= 0.02,
			"%s 海底实例等比缩放到 %.2f m 仍可辨认（实测 %.2f m）" % [key, span, shown_span(body)])


func verify_collect() -> void:
	var body := prop_for("soil_lower")
	if not check(body != null, "泥土堆仍在场景中"): return
	if not check(await aim_at(body), "真实潜到泥土堆旁并显示提示"):
		return
	var hint := str(runtime.fixture_state().hint)
	check(hint.contains("[G]") and hint.contains("土壤"), "提示写明按键与实际产出：%s" % hint)
	var before: Dictionary = bag.to_dict()
	bag.from_dict({"capacity": 1, "counts": {"lettuce_seed": 1}})
	var full: Dictionary = bag.to_dict()
	# 背包只有一格且已占：满包必须拒绝，且不消耗节点。
	check(runtime.queue_key(KEY_G), "满包也能提交 G，交给实际交易判定")
	await frames(3)
	check(bag.to_dict() == full and is_instance_valid(body), "背包装不下时不入包、不移除采集物")
	bag.from_dict(before)
	var soil_before: int = bag.count("soil")
	check(runtime.queue_key(KEY_G) and bag.count("soil") == soil_before, "G 在物理帧才结算")
	await frames(3)
	check(bag.count("soil") == soil_before + 2, "一次采集得到 2 份既有土壤")
	check(not is_instance_valid(body), "采集成功后移除同一件模型")
	check(not bool(runtime.fixture_state().near), "采集后提示收起")
	check(session.material_taken(HOME, "soil_lower"), "记录当天已采")
	check(bag.to_dict() != before, "背包确实变化（对照满包拒绝）")


func verify_worms() -> void:
	var art := preload("res://src/ui/illustrated_icons.gd").texture("sea_worm")
	check(art != null and art.get_width() >= 96, "海虫有独立彩色口袋图标")
	check(not session.collect_material(HOME, "soil_lower", "sea_worm", 1).ok
		and not session.collect_material(HOME, "worm_inlet", "soil", 1).ok
		and not session.collect_material(HOME, "worm_inlet", "sea_worm", 2).ok
		and not session.collect_material(HOME, "worm_fake", "sea_worm", 1).ok, "拒绝冒领其他采集点或额外海虫")
	var before: int = bag.count("sea_worm")
	check(session.air.gear_level == 1, "用初级装备取齐三条")
	var previous := Vector3(ENTRY.x, map.dive_water_level() - 4.8, ENTRY.z)
	for key: String in WORMS:
		var body := prop_for(key)
		if not check(body != null, "未采海虫 " + key): return
		map.debug_teleport(previous)
		var next := body.global_position + Vector3.UP*3.0
		check(not map.dive_route(next).is_empty(), "从上站可游至 " + key)
		previous = next
		map.debug_teleport(next)
		await frames(4)
		if not check(runtime.pickup_hint().contains("抓海虫"), "三米外无需瞄准 " + key): return
		if key == "worm_inlet":
			await frame_and_capture(body, "sea-worm")
			var saved: Dictionary = bag.to_dict()
			bag.from_dict({"capacity": 1, "counts": {"lettuce_seed": 1}})
			check(runtime.queue_key(KEY_G), "满包也可尝试采集")
			await frames(3)
			check(is_instance_valid(body) and not session.material_taken(HOME,key) and session.dive_bag_slots() == 0,
				"满包不吞海虫，不记已采，不记电包")
			bag.from_dict(saved)
		check(runtime.queue_key(KEY_G), "提交 G 采集 " + key)
		await frames(4)
		check(not is_instance_valid(body) and session.material_taken(HOME,key)
			and not session.collect_material(HOME,key,"sea_worm",1).ok, "海虫成功后消失且不可重领 " + key)
	var entries: Array = session.dive_bag_entries()
	check(bag.count("sea_worm") == before + 3 and entries.size() == 1
		and entries[0].id == "sea_worm" and entries[0].count == 3, "海虫背包与电包合堆一致")


func verify_bag_capacity() -> void:
	# 纯状态夹具：8 格上限、合堆与缺氧对半都不碰场景。
	var bag_state = DiveBag.new()
	check(bag_state.capacity() == 8 and bag_state.slots_used() == 0, "电包空态固定 8 格")
	check(bag_state.add("soil", 40) and bag_state.slots_used() == 1, "同一物品按 stack 合堆，只占一格")
	check(bag_state.add("seed", 20) and bag_state.slots_used() == 2, "不同物品各占一格")
	for id: String in ["wood", "rope", "parts", "glass", "pearl", "fish"]:
		bag_state.add(id, 1)
	check(bag_state.slots_used() == 8, "八种物品占满 8 格")
	check(not bag_state.can_add("lettuce_seed", 1) and not bag_state.add("lettuce_seed", 1),
		"8 格占满后拒绝尚未持有的新物品")
	check(bag_state.add("fish", 1) and bag_state.slots_used() == 8, "已有未满堆仍可续装，不另开格")
	var total := bag_state.total_items()
	var lost: Array = bag_state.halve()
	var kept := bag_state.total_items()
	var dropped := 0
	for row: Dictionary in lost: dropped += int(row.count)
	check(kept + dropped == total and kept <= dropped and kept == total / 2,
		"缺氧只保留不超过一半：总计 %d，留 %d / 丢 %d" % [total, kept, dropped])


func verify_bag() -> void:
	verify_bag_capacity()
	check(session.dive_bag_capacity() == 8, "潜水电包固定 8 格")
	var entries: Array = session.dive_bag_entries()
	check(session.dive_bag_slots() == 1 and str(entries[0].get("id", "")) == "soil",
		"采集先记进电包：%s" % str(entries))
	var hud: Node = map.get_node_or_null("DiveMapHUD")
	var slots: Array = hud.find_children("DiveBagSlot*", "Button", true, false) if hud != null else []
	check(slots.size() == 8, "HUD 包裹栏显示 8 个格子")
	await verify_command_bar(hud)
	await capture("bag-hud")
	var soil_before: int = bag.count("soil")
	var result: Dictionary = session.discard_bag_entry(0)
	check(result.get("ok", false) and session.dive_bag_slots() == 0
		and bag.count("soil") == soil_before - 2, "丢弃包裹格从同一背包扣除并释放格子")


## 水下命令栏只留「上浮」，右下操控提示整块撤掉；深处点上浮先自动游向水面。
func verify_command_bar(hud: Node) -> void:
	if not check(hud != null, "潜水 HUD 存在"): return
	var surface_button: Button = hud.get("_surface_button")
	check(surface_button != null and surface_button.is_visible_in_tree(), "HUD 保留可见的上浮按钮")
	var buttons: Dictionary = hud.get("command_buttons")
	var keys: Array = buttons.keys()
	check(keys.size() == 1 and str(keys[0]) == "surface", "水下命令栏只剩上浮一个入口：%s" % str(keys))
	var bar: Node = hud.find_child("DiveCommandPanel", true, false)
	var bar_buttons: Array = bar.find_children("*", "Button", true, false) if bar != null else []
	check(bar_buttons.size() == 1 and str(bar_buttons[0].text) == "上浮", "命令栏实际只有一枚「上浮」按钮")
	check(hud.find_children("*", "Label", true, false).all(func(node: Node) -> bool:
		return not str(node.get("text")).contains("操控提示")), "右下操控提示面板已移除")
	# 深处点「上浮」不瞬移：先自动往水面游，按钮改显示「上浮中」。
	var mark: Vector3 = session.runtime.diver_pos
	session.runtime.debug_teleport(Vector3(mark.x, float(map.dive_water_level()) - 18.0, mark.z))
	await frames(2)
	check(session.surface() and session.auto_surfacing() and str(map.phase) == "swim",
		"深处点「上浮」进入自动上浮而不是瞬移")
	await frames(3)
	check(str(surface_button.text) == "上浮中", "自动上浮期间按钮显示「上浮中」")
	session.cancel_navigation()
	await frames(2)
	check(not session.auto_surfacing() and str(surface_button.text) == "上浮", "取消后按钮回到「上浮」")


func verify_oxygen_penalty() -> bool:
	for key: String in ["soil_east", "seed_bridge"]:
		var body := prop_for(key)
		if not check(body != null, "缺氧测试采集点存在：" + key): return false
		if not check(await aim_at(body), "缺氧测试锁定：" + key): return false
		check(runtime.queue_key(KEY_G), "缺氧测试提交 G：" + key)
		await frames(4)
	var entries: Array = session.dive_bag_entries()
	var total := 0
	for row: Dictionary in entries: total += int(row.count)
	if not check(total >= 2 and session.dive_bag_slots() == 2, "电包里有两格共 %d 件" % total): return false
	var soil: int = bag.count("soil")
	var seed: int = bag.count("seed")
	# 后获得的一半从尾部丢弃：两格是 soil×1 + seed×2，只保留最早的 1 件 soil。
	session.air.air = 0.001
	var deadline := Time.get_ticks_msec() + 30000
	while (session.active or session.switching) and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame
	if not check(not session.active and main.is_inside_tree() and session.dive_bag_slots() == 0,
		"氧气耗尽强制返回海面并清空电包"): return false
	check(bag.count("soil") == soil and bag.count("seed") == seed - 2,
		"只保留不超过一半：soil %d→%d / seed %d→%d" % [soil, bag.count("soil"), seed, bag.count("seed")])
	map = null
	runtime = null
	return true


func verify_state() -> void:
	var data: Dictionary = session.to_dict()
	check(session.validate_snapshot(data, main.world_clock.query()) == "", "含采集记录的潜水快照通过校验")
	# 篡改要被抓到：节点名非法、日期非法。
	var broken := data.duplicate(true)
	broken.expedition.materials["../bad"] = 3
	check(session.validate_snapshot(broken) != "", "拒绝非法采集节点名")
	var bad_day := data.duplicate(true)
	bad_day.expedition.materials["soil_lower"] = 0
	check(session.validate_snapshot(bad_day) != "", "拒绝非法采集日期")
	check(session.from_dict(data), "同进程读回采集记录")
	for key: String in WORMS:
		check(session.material_taken(HOME, key), "读档保留海虫耗损 " + key)
	check(session.material_taken(HOME, "soil_lower") and not session.material_taken(HOME, "seed_far"),
		"读档后已采节点仍为已采，未采的仍可采")


func verify_persistence() -> void:
	var amount: int = bag.count("sea_worm")
	if not await exit_dive(): return
	check(bag.count("sea_worm") == amount and amount >= 3, "正常返航保留海虫")
	if not await enter(): return
	for key: String in WORMS:
		check(prop_for(key) == null, "当天不再生成海虫 " + key)
	check(prop_for("soil_lower") == null, "当天重入不再刷新已采的泥土堆")
	check(prop_for("seed_bridge") != null and prop_for("soil_east") != null, "当天重入仍刷新未采的采集点")
	if not await exit_dive(): return
	main.world_clock.tick(float(main.world_clock.day_length))
	if not await enter(): return
	for key: String in WORMS:
		check(prop_for(key) != null, "换天后海虫恢复 " + key)
	check(prop_for("soil_lower") != null, "次日重新出现同一处泥土堆")
	check(str(runtime.fixture_state().keys).contains("soil_lower"), "次日状态与当天一致")


func frame_and_capture(body: Node3D, name: String) -> void:
	# 取景只动相机与角色可见性；提示与采集仍走真实站位与输入。
	if not await aim_at(body): return
	var camera: Camera3D = map.dive_controller.camera
	var target := body.global_position + Vector3.UP * 0.30
	var was: bool = bool(map.dive_controller.character.visible)
	var running: bool = map.dive_controller.is_processing()
	# 相机沿「角色→物体」的方向再退开，保证机位留在开阔通道里而不是贴墙。
	var away: Vector3 = (target - map.dive_position()).normalized()
	if away.is_zero_approx(): away = Vector3.BACK
	var eye := target + away * 2.20 + Vector3.UP * 0.85
	var hit: Dictionary = map.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(target, eye, STATIC_MASK))
	if not hit.is_empty(): eye = target + away * (maxf(float(target.distance_to(hit.position)) - 0.25, 0.6)) + Vector3.UP * 0.55
	# 潜水相机会每帧拉回角色身后；取景期间只冻结这一帧的表现，不动移动与结算。
	map.dive_controller.set_process(false)
	map.dive_controller.character.hide()
	camera.global_position = eye
	camera.look_at(target, Vector3.UP)
	await capture(name)
	map.dive_controller.character.visible = was
	map.dive_controller.set_process(running)


func verify_capture() -> void:
	var soil := prop_for("soil_north")
	if soil != null: await frame_and_capture(soil, "soil")
	for key: String in ["seed_bridge", "seed_far", "seed_bridge_east"]:
		var seed := prop_for(key)
		if seed != null:
			await frame_and_capture(seed, "seed")
			break


func verify() -> void:
	session.gear_query = func(): return 1
	if not await enter(): return
	await verify_layout()
	await verify_collect()
	await verify_bag()
	await verify_worms()
	await verify_state()
	await verify_capture()
	await verify_persistence()
	await verify_oxygen_penalty()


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
			root.get_node("Economy").set_process(false)
			bag = root.get_node("Economy").inventory
			session = main.dive
			await frames(5)
			if check(is_instance_valid(session) and bag != null, "Main 已装配 DiveSession 与真实背包"):
				if OS.get_environment("SEA_WORM_FILM") == "1":
					await verify_worm_parcel()
					if RenderingServer.frame_post_draw.is_connected(_film_frame):
						RenderingServer.frame_post_draw.disconnect(_film_frame)
					paused = false
				else:
					await verify()
			if is_instance_valid(session):
				session.dispose()
			current_scene = null
			if is_instance_valid(main):
				main.free()
			await process_frame
	if DisplayServer.get_name() != "headless":
		check(images >= 2, "真实渲染应产生泥土与种子两张实拍")
		print(TAG, " %d PNG" % images)
	print(TAG, " %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


# SEA_WORM_FILM=1 + visual-seabed-materials. Capture 24 fps from the runner's
# 60 Hz render clock. Scene transitions and paused menus both use this clock.
func _film_frame() -> void:
	film_tick += 24
	if film_tick < 60: return
	film_tick -= 60
	var image := root.get_texture().get_image()
	if image == null or image.save_jpg(FILM_DIR.path_join("%05d.jpg" % film_frame), 0.95) != OK:
		check(false, "海虫短片写帧失败")
		RenderingServer.frame_post_draw.disconnect(_film_frame)
		return
	film_frame += 1


func _hold(ticks: int) -> void:
	for i in (5 if DisplayServer.get_name() == "headless" else ticks): await process_frame


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _click(button: Button) -> bool:
	if not check(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled, "寄信按钮可见且可点"): return false
	var at := button.get_global_transform_with_canvas() * (button.size * .5)
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	await _hold(9)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await _hold(3)
	return true


func verify_worm_parcel() -> void:
	# Seed only the date and the completed nesting stage. All three worms
	# must come from the actual dive. No grant, direct send or inventory edit.
	main.world_clock.paused = true
	main.weather_service.paused = true
	main.weather_service.set_weather("clear")
	main.world_clock.from_dict({"day":18,"seconds":500.0})
	main.journey.unlock_for_npc("npc_xiaoman")
	session.gear_query = func(): return 3
	var service = main.ranch.service
	var state: Dictionary = service.empty()
	state.completed = service.AREAS + ["construction"]
	state.grove = {"stage":3,"since":16,"batches":0}
	service.from_dict(state)
	if not check(service.grove_visible() and not service.grove().sent and bag.count("sea_worm") == 0, "守巢期尚未给小满寄海虫"): return
	if not await enter(): return
	var mover: Node = map.dive_controller
	var camera: Camera3D = mover.camera
	mover.set_process(false)
	mover.character.hide()
	for index in FILM_WORMS.size():
		var key: String = FILM_WORMS[index]
		var body := prop_for(key)
		if not check(is_instance_valid(body), "找到海虫 " + key): return
		var point := body.global_position
		var normal := body.global_basis.y
		var target := point + normal*.10
		var side: Vector3 = [Vector3(.80,.96,.31),Vector3(.35,.20,-1.10),Vector3(-.40,.92,.71)][index]
		map.debug_teleport(point + side*1.55)
		camera.global_position = target + side*1.58
		camera.look_at(target,Vector3.UP)
		camera.fov = 48
		await frames(7)
		if not check(runtime.pickup_hint().contains("海虫"), "当前站位显示海虫提示 " + key): return
		if index == 0 and DisplayServer.get_name() != "headless":
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FILM_DIR))
			RenderingServer.frame_post_draw.connect(_film_frame)
		await _hold(165)
		await capture(key)
		_key(KEY_G)
		await frames(4)
		if not check(bag.count("sea_worm") == index+1 and not is_instance_valid(body), "实际 G 入包 " + key): return
		await _hold(38)
	_key(KEY_B)
	await _hold(110)
	check(paused and session.dive_bag_entries()[0].count == 3, "打开水下电包，三条同堆")
	if paused: _key(KEY_B)
	mover.character.show()
	camera.fov = 74
	if not await exit_dive(): return
	await _hold(70)
	if not check(bag.count("sea_worm") == 3 and service.grove().blocked == "", "正常上浮可直接寄三条海虫"): return
	main.hud.open_tab("notes")
	var notes = main.hud.notebook
	notes.show_category("life")
	await _hold(88)
	if not check(notes.selected == "ranch", "海岛笔记生活页选中来信"): return
	if not await _click(notes.action_button): return
	var book = main.building_controller.book
	if not check(book.grove_active, "海岛笔记直达小满来信"): return
	await _hold(165)
	await capture("worm-letter")
	if not await _click(book.find_child("GroveSubmit", true, false)): return
	check(service.grove().sent and service.grove_stage() == 3 and bag.count("sea_worm") == 0, "一次扣除三条，守巢状态留待次日")
	await _hold(147)
	await capture("worm-receipt")
	print(TAG," sea-worm frames ",film_frame)
	main.building_controller.close()
