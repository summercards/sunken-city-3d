extends SceneTree

const GullFlockScript = preload("res://src/ambient/building_gull_flock.gd")
const GullGroupScript = preload("res://src/ambient/gull_flock_group.gd")
const REPORT := "res://outputs/sea-fauna.json"

var checks := 0
var failures := 0
var main: Node

func _init() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func nodes(root_node: Node) -> Array:
	var result: Array = [root_node]
	for child in root_node.get_children():
		result.append_array(nodes(child))
	return result

func gull_flocks() -> Array:
	var result: Array = []
	for node in nodes(main.get_node("World")):
		if node.has_method("set_hour") and node.get_script() == GullFlockScript:
			result.append(node)
	return result

func gull_groups() -> Array:
	var result: Array = []
	for node in nodes(main.get_node("World")):
		if node.has_method("set_hour") and node.get_script() == GullGroupScript:
			result.append(node)
	return result

func set_hour(hour: float) -> void:
	main.world_clock.seconds = hour * 3600.0
	main.world_clock.changed.emit(main.world_clock.query())

func run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main._autosave_on = false
	main.world_clock.paused = true
	main.weather_service.paused = true
	root.add_child(main)
	main.boat.set_process(false)
	main.boat.set_physics_process(false)
	for _i in 8:
		await process_frame

	var school_root: Node3D = main.get_node("World/Environment/Animals/SolarCabinFishSchools")
	var cabin: Node3D = main.get_node("World/Zones/Zone1HomeHarbor/Models/太阳能木屋")
	var base: Node3D = cabin.get_node("太阳能木屋-海下基座")
	var base_footprint: Rect2 = main._subtree_xz_bounds(base)
	check(base_footprint.has_area(), "基座真实几何范围可读取")
	var expected := [3, 4, 4]
	for index in expected.size():
		var school: Node = school_root.get_child(index)
		check(school.members.size() == expected[index] and school.count == expected[index], "solar cabin fish variant count %d" % expected[index])
		check(school.get("_water") == main.water_node, "fish group receives the real water sampler")
		var first: Array = school.transforms.duplicate()
		school.sample(0.0)
		var t0: Transform3D = school.transforms[0]
		school.sample(0.7)
		var t1: Transform3D = school.transforms[0]
		check(not t0.is_equal_approx(t1), "fish body animation changes variant %d" % expected[index])
		check(school._seabed and school.get_node_or_null("Body") != null and school.get_node_or_null("Fin") == null, "surface school uses seabed fish mesh and swim shader %d" % expected[index])
		var material: ShaderMaterial = (school.get_node("Body") as MultiMeshInstance3D).material_override as ShaderMaterial
		check(material != null and material.shader != null and material.shader.resource_path.ends_with("fish_surface_ornament.gdshader"), "surface school renders with seabed swim shader %d" % expected[index])
		var body_mm: MultiMesh = (school.get_node("Body") as MultiMeshInstance3D).multimesh
		school.sample(0.2)
		var phase_ok: bool = body_mm.use_custom_data and not is_zero_approx(float(school.members[0]["phase"]))
		check(phase_ok, "tail phase custom data prepared %d" % expected[index])
		var half_length := 0.5 * float(school.members[0]["scale"])
		# 个体椭圆会旋转，X/Z 都须用长轴包络，不能把短轴当作 Z 上限。
		var orbit_bound := maxf(float(school.orbit_radius.x), float(school.orbit_radius.y)) * float(school.size_scale) * 1.26
		var bound_x := orbit_bound + float(school.spread_radius) + half_length + 0.1
		var bound_z := bound_x
		var center: Vector3 = school.global_position
		var envelope := Rect2(Vector2(center.x - bound_x, center.z - bound_z), Vector2(bound_x * 2.0, bound_z * 2.0))
		check(not envelope.intersects(base_footprint), "鱼群完整轨迹包络避开真实基座 %d" % expected[index])
		for member_index in school.transforms.size():
			var transform: Transform3D = school.transforms[member_index]
			var delta := transform.origin
			check(absf(delta.x) <= bound_x and absf(delta.z) <= bound_z, "fish variant %d stays within orbit+spread placement bound" % expected[index])
			var surface: Vector3 = main.water_node.sample_surface(Vector2(school.global_position.x + delta.x, school.global_position.z + delta.z))
			var member: Dictionary = school.members[member_index]
			var expected_y: float = school.submerged_y(surface.x, float(member.depth), float(member.scale))
			check(absf(transform.origin.y - expected_y) < 0.001, "fish variant %d follows wave depth" % expected[index])
			check(float(member.depth) >= 1.2 and float(member.depth) <= 3.0, "fish variant %d sits deeper underwater (%.2f m)" % [expected[index], float(member.depth)])
		check(first.size() == expected[index], "fish transform buffer has declared count %d" % expected[index])

	var flocks := gull_flocks()
	var groups := gull_groups()
	check(flocks.size() == 7, "solar/ranch/tunnel/three horizon flocks and passing gull are registered (actual %d)" % flocks.size())
	check(groups.size() == 1, "one distant-sea gull group owns the three horizon flocks")
	var flock_names := []
	var orbit_flocks: Array = []
	var passing_flocks: Array = []
	var parent_names := {
		"SolarCabinGulls": "太阳能木屋",
		"RooftopRanchGulls": "rooftop_ranch",
		"TunnelRoofGulls": "tunnel_floor_01",
		"NorthHorizonGulls": "SeaHorizonGulls",
		"WestHorizonGulls": "SeaHorizonGulls",
		"SouthHorizonGulls": "SeaHorizonGulls",
		"PassingGull": "Animals",
	}
	for flock in flocks:
		flock_names.append(String(flock.name))
		check(parent_names.has(String(flock.name)) and String(flock.get_parent().name) == parent_names[String(flock.name)], "gull flock %s has its declared parent" % flock.name)
		check(flock.get_meta("visual_only", false), "gull flock is visual-only")
		check(not String(flock.instance_id).is_empty(), "gull flock has a stable instance id")
		if flock.get("flyover") == true:
			passing_flocks.append(flock)
		else:
			orbit_flocks.append(flock)
	check(orbit_flocks.size() == 6 and passing_flocks.size() == 1, "six orbiting flocks plus one solo passing gull")
	var plumages := {}
	var shapes := {}
	var sizes := []
	for flock in orbit_flocks:
		for gull in flock.get_children():
			plumages[String(gull.get("plumage"))] = true
			shapes[String(gull.get("shape"))] = true
			sizes.append(float(gull.get("wing_scale")))
	check(plumages.size() >= 5 and shapes.size() >= 4, "gulls offer multiple plumages and body shapes (%d/%d)" % [plumages.size(), shapes.size()])
	check(sizes.max() - sizes.min() > 0.5, "gull body sizes vary visibly")
	# 隧道楼层区01 屋顶最高点约 y=24.96（世界），屋顶大范围鸥群应覆盖屋顶上空并留净空。
	var tunnel: Node3D = main.get_node("World/SeaStructures/tunnel_floor_01")
	var tunnel_bounds := AABB()
	var tunnel_first := true
	for mesh in tunnel.get_node("StreetAndRail").find_children("*", "MeshInstance3D", true, false):
		if mesh is MeshInstance3D and (mesh as MeshInstance3D).mesh != null:
			var b: AABB = (mesh as MeshInstance3D).global_transform * (mesh as MeshInstance3D).mesh.get_aabb()
			if tunnel_first:
				tunnel_bounds = b
				tunnel_first = false
			else:
				tunnel_bounds = tunnel_bounds.merge(b)
	var tunnel_flock: Node3D = tunnel.get_node("TunnelRoofGulls")
	check(int(tunnel_flock.count) >= 12 and float(tunnel_flock.radius.x) >= 30.0 and float(tunnel_flock.radius.y) >= 20.0, "tunnel roof flock is larger and wider")
	check(float(tunnel_flock.altitude) > tunnel_bounds.end.y + 1.0, "tunnel roof flock base altitude clears the real roof")
	check(tunnel_flock.get_parent() == tunnel, "tunnel roof flock lives inside the tunnel building scene")
	var horizon_root: Node3D = main.get_node("World/Environment/Animals/SeaHorizonGulls")
	check(horizon_root.get_child_count() == 3, "exactly three distant-sea horizon flocks")
	var horizon_count := 0
	var horizon_bearings := []
	for child in horizon_root.get_children():
		horizon_count += int(child.count)
		horizon_bearings.append(Vector2(child.global_position.x, child.global_position.z).normalized())
		check(int(child.count) >= 14 and float(child.radius.x) >= 28.0, "horizon flock %s is populated and wide" % child.name)
	check(horizon_count >= 45, "distant horizon flocks hold more gulls than near buildings (actual %d)" % horizon_count)
	var bearing_ok := true
	for a in horizon_bearings.size():
		for b in range(a + 1, horizon_bearings.size()):
			if absf((horizon_bearings[a] as Vector2).dot(horizon_bearings[b])) > 0.8:
				bearing_ok = false
	check(bearing_ok, "horizon flocks sit on three separate bearings")
	# 单只掠过：只在路径窗口内可见，其余时间隐藏，直线前向。
	var passing: Node3D = passing_flocks[0]
	var passer: Node3D = passing.get_child(0)
	passer.set_process(false)
	passer.sample(0.0)
	check(not passer.visible, "passing gull waits hidden before its flyover window")
	passer.sample(float(passing.path_delay) + float(passing.path_seconds) * 0.5)
	check(passer.visible and passer.global_position.y > main.water_node.global_position.y + 1.0, "passing gull crosses the sky inside its window")
	var fly_tangent: Vector3 = (passing.path_end - passing.path_start).normalized()
	var fly_nose: Vector3 = (passer.get_child(0).global_transform.basis * Vector3(0, 1, 0)).normalized()
	check(fly_nose.dot(fly_tangent) > 0.9, "passing gull nose points along its flyover path")
	passer.sample(float(passing.path_delay) + float(passing.path_seconds) + 1.0)
	check(not passer.visible, "passing gull hides after passing")
	set_hour(9.0)
	for flock in flocks:
		if flock.get("flyover") != true:
			check(flock.visible and flock.is_visible_in_tree(), "gull flock visible at 09:00")
			var bird: Node3D = flock.get_child(0)
			bird.set_process(false)
			bird.sample(0.0)
			var before_rotation := bird.rotation
			var before_wing: Transform3D = bird.get_child(1).transform
			bird.sample(0.25)
			check(not before_rotation.is_equal_approx(bird.rotation), "gull orientation changes %s" % flock.name)
			check(not before_wing.is_equal_approx(bird.get_child(1).transform), "gull wing flap changes %s" % flock.name)
		check(flock.global_basis.is_equal_approx(Basis.IDENTITY), "海鸥飞行平面不继承建筑旋转缩放")
		for gull: Node3D in flock.get_children():
			gull.set_process(false)
			for step in 49:
				gull.sample(float(step) * 0.5)
				var surface: Vector3 = main.water_node.sample_surface(Vector2(gull.global_position.x, gull.global_position.z))
				check(gull.global_position.y > main.water_node.global_position.y + surface.x + 1.0, "真实父变换下海鸥全轨迹高于海面 %s" % flock.name)
	for hour in [5.5, 6.0, 17.99, 18.0, 18.5]:
		set_hour(hour)
		var daytime: bool = hour >= 6.0 and hour < 18.0
		for group in groups:
			check(group.visible == daytime and group.is_visible_in_tree() == daytime, "WorldClock 控制远海鸥群时段 %.2f" % hour)
		for flock in flocks:
			check(flock.visible == daytime and flock.is_visible_in_tree() == daytime, "WorldClock 控制海鸥时段 %.2f %s" % [hour, flock.name])
			for gull in flock.get_children():
				check(gull.is_processing() == daytime, "昼夜同时切换海鸥动画 %s" % flock.name)
	set_hour(9.0)
	main.room_controller._hide_outdoor(true)
	set_hour(9.0)
	for flock in flocks:
		check(flock.visible and not flock.is_visible_in_tree(), "ancestor-hidden gull cannot restore tree visibility indoors")
	for group in groups:
		check(not group.is_visible_in_tree(), "ancestor-hidden horizon group cannot restore tree visibility indoors")
	main.room_controller._hide_outdoor(false)
	for flock in flocks:
		check(flock.is_visible_in_tree(), "gull flock returns with outdoor parent")
	for group in groups:
		check(group.is_visible_in_tree(), "horizon group returns with outdoor parent")

	var fauna_roots: Array = flocks.duplicate()
	for group in groups:
		fauna_roots.append(group)
	fauna_roots.append(main.bird_root)
	fauna_roots.append(school_root)
	fauna_roots.append(main.get_node("World/Environment/Animals/ScenicSeaFishSchools"))
	# 既有的 neon_garden_quarter/Visual/StairFoot 带 visual_only 标记但内含腿脚碰撞/交互区，
	# 不属于鸟类或鱼群装饰；保持原覆盖范围，只检查本次涉及与既有海鸥/鱼群子树。
	for fauna in fauna_roots:
		if fauna != main.bird_root:
			check(fauna.get_meta("visual_only", false), "fauna root is visual-only %s" % fauna.name)
		check(not (fauna is Area3D or fauna is CollisionObject3D or fauna is NavigationObstacle3D), "fauna has no collision/area/navigation node %s" % fauna.name)
		check(not (fauna.has_method("request_interaction") and fauna.is_in_group("interactable")), "fauna has no interaction endpoint %s" % fauna.name)
		for child in nodes(fauna):
			check(not (child is Area3D or child is CollisionObject3D or child is NavigationObstacle3D), "fauna subtree remains pure visual %s" % fauna.name)

	var report := {"checks": checks, "failures": failures, "flocks": flock_names, "fish_counts": expected}
	FileAccess.open(REPORT, FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	print("[sea-fauna] %d checks, %d failures" % [checks, failures])
	main.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
