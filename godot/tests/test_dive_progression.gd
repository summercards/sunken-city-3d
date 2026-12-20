extends "res://tests/test_home_seabed_keepsakes.gd"
## Reuse the production Main/curtain fixture, never bypass the runner's isolated user directory.
const Session = preload("res://src/diving/dive_session.gd")
const Danger = preload("res://src/diving/dive_danger.gd")
const Air = preload("res://src/diving/dive_air.gd")
const LEGACY_ZONE5 := Vector3(150,1.12,-75)
var _level := 1


func allowed_fixture() -> bool:
	var project := ProjectSettings.globalize_path("res://").replace("\\", "/").trim_suffix("/")
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	return ProjectSettings.get_setting("application/config/use_custom_user_dir", false) \
		and project.ends_with("/project") and user == "sea-verification/" + project.get_base_dir().get_file() + "/dive-progression" \
		and OS.get_cmdline_user_args() == PackedStringArray(["--skip-title"])


func _profiles() -> void:
	var air := Air.new()
	check(is_inf(air.max_depth) and air.gear_level == 0, "未装配工具没有额外限深")
	for i in range(1,4):
		var profile := Session.gear_profile(i)
		air.gear_level = i
		check(profile.max_depth == [96.0,110.0,225.0][i-1] and profile.max_depth == air.max_depth, "装备限深 %d" % i)
		check(is_equal_approx(air.seconds_left(0,false,false), [300.0,375.0,500.0][i-1]), "静止续航 %d" % i)
		var cost := air.drain_rate(90,true,true)
		check(cost > air.drain_rate(49,true,false), "冲刺、深度档保留")
		air.regulator = true
		check(is_equal_approx(air.drain_rate(90,true,true), cost*0.74), "潜次节氧器叠乘")
		air.regulator = false
	air.air = 12.0
	air.surface_refill_enabled = false
	check(air.update(0.05, 11.12, false, false, false, 12.0) == "empty" and air.emptied and not air.can_dive() and air.replenish(10.0) == 0.0, "接触损氧走同一耗尽、冷却和禁止续命路径")
	for id in ["home_seabed","zone1","zone2","zone3","zone4","zone5","rooftop_ranch","sea_supply","resident_harbor","neon_garden_quarter"]:
		check(Danger.species("dive_"+id,99.99) == ("shark" if id in ["zone4","zone5"] else ""), id+" 浅水范围")
		check(Danger.species("dive_"+id,100) == "hunter", id+" 深水分界")


func _roof() -> void:
	var trip = map.get_node("ReefTrip")
	var s = trip.salvage
	var box: Node3D = s.roof_case
	if not check(is_instance_valid(box) and s.stations.size() == 10, "沿用十处补给，屋顶箱不增占位"): return
	var pos := box.global_position
	var stand := pos + Vector3.UP * 1.15
	print("[dive-progression] roof ",pos," depth ",map.dive_water_level() - pos.y)
	check(not ray(stand,pos-Vector3.UP*0.1).is_empty() and is_finite(route_length(map.dive_position(),stand)), "屋顶箱承托与游路")
	for i in s.stations.size():
		trip.command(KEY_C)
		if trip.tracking == box:
			print("[dive-progression] C x",i+1," from ",map.dive_position())
			break
	check(trip.tracking == box and s.label(box) == "屋顶营养箱", "C 循环能找到专名箱")
	var before := bag.count("nutrient_mud")
	check(not session.collect_material(HOME,"soil_lower","nutrient_mud",1).ok and not session.collect_material(HOME,"soil_roof","soil",1).ok and not session.collect_material(HOME,"soil_roof","nutrient_mud",2).ok, "不能借其他点、替换产物或多领")
	map.debug_teleport(stand)
	for i in 3:
		s.advance(1.1)
		if i == 2:
			check(s.reserve == 1 and s.prompt().contains("采营养泥") and is_instance_valid(s._mud), "瓶后显示箱底营养泥和 G 提示")
			var prepare: Callable = session.reward_prepare
			session.reward_prepare = func(_reward: Dictionary) -> Dictionary: return {"ok":false, "reason":"背包已满"}
			trip.command(KEY_G)
			s.advance(1.1)
			session.reward_prepare = prepare
			check(not session.material_taken(HOME,"soil_roof") and s.available(box) and is_instance_valid(s._mud) and bag.count("nutrient_mud") == before, "满包保留模型与名额")
			s.advance(0.05)
		if not check(s.near == box and trip.command(KEY_G), "G 交互 %d" % i): return
		s.advance(1.1)
	check(bag.count("nutrient_mud") == before + 1 and session.material_taken(HOME,"soil_roof") and not s.available(box), "实际奖励和日限")
	check(not session.collect_material(HOME,"soil_roof","nutrient_mud",1).ok, "当日不可重领")


func _depth(limit: float, xz: Vector2) -> void:
	var c = map.dive_controller
	var target := Vector3(xz.x,map.dive_water_level()-limit,xz.y)
	map.debug_teleport(target+Vector3.UP*0.6)
	c.set_motion_input(Vector3.DOWN,true)
	for i in 40: c.step_swim(0.05)
	c.clear_motion_input()
	print("[dive-progression] depth ",c.surfacing_depth()," at ",map.dive_position()," gear ",session.gear_status())
	check(absf(c.surfacing_depth()-limit)<0.01, "手动冲刺到达且不越过 %.1f" % limit)
	if limit < 120.0:
		check(not session.swim_to(target+Vector3.DOWN) and not c.navigate_path([target+Vector3.DOWN,target+Vector3.UP]), "点击和途经点不能越限")
	check(c.request_auto_surface(), "限深处可自动上浮")
	c.cancel_navigation()


func _tick(seconds: float) -> void:
	for i in roundi(seconds*20): map.dive_controller.step_swim(0.05)


func _shark() -> void:
	if not await enter(LEGACY_ZONE5,"zone5","dive_zone5",true): return
	var c = map.dive_controller
	c.set_physics_process(false)
	var start: Vector3 = map.dive_position()
	_tick(0.1)
	var d: Dictionary = session.danger_status()
	print("[dive-progression] offshore ", start, " ",d)
	if not check(d.kind == "shark" and d.phase == "warning" and d.remaining > 1.5, "外海鲨鱼先预警"): return
	var before: float = session.air.air
	c.transition_frozen = true
	_tick(1)
	check(session.danger_status() == d and is_equal_approx(session.air.air,before), "切图冻结危险鱼和耗氧")
	c.transition_frozen = false
	c.set_motion_input(Vector3.RIGHT,true)
	_tick(0.65)
	c.clear_motion_input()
	_tick(3.5)
	check(not session.danger_status().hit and session.air.air > before-3, "横移避开锁定冲刺")
	map.debug_teleport(start)
	for i in 250:
		_tick(0.05)
		if session.danger_status().phase == "warning": break
	d = session.danger_status()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(4,4,0.08)
	wall.add_child(shape)
	map.add_child(wall)
	wall.global_position = start.lerp(d.position,0.5)
	wall.look_at(start)
	await frames(2)
	before = session.air.air
	_tick(4)
	var blocked: Dictionary = session.danger_status()
	check(blocked.phase == "cooldown" and not blocked.hit and blocked.position.distance_to(start) > 4.5 and session.air.air > before-2, "预警后插入薄墙，鱼未穿过、无接触扣氧")
	wall.queue_free()
	await frames(2)
	for i in 260:
		_tick(0.05)
		if session.danger_status().phase == "charge": break
	before = session.air.air
	_tick(1.4)
	check(session.danger_status().hit and is_equal_approx(before-session.air.air,12.0+session.air.drain_rate(map.depth,false,false)*1.4), "接触单扣 12，保留自然耗氧")
	before = session.air.air
	_tick(6)
	check(session.danger_status().phase == "cooldown" and before-session.air.air < 3.0, "冷却不连扣")
	c.set_physics_process(true)
	await surface()


func verify_game() -> void:
	_profiles()
	main.journey.begin_new_journey()
	main.journey.grant(["diving"])
	session.gear_query = func() -> int: return _level
	if not await enter(HOME_ENTRY,"home_seabed",HOME): return
	_level = 2
	check(session.gear_status().level == 1 and map.get_node("DiveMapHUD").gear.level == 1, "入水锁定等级和 HUD")
	await _roof()
	check(not main.journey.has_plan(), "拿到泥仍在水下，不提前发旧屋图")
	var reachable := 0
	for row in authored_rows():
		var target: Vector3 = row.body.focus_point()
		if map.dive_water_level() - target.y <= 96.0 and is_finite(route_length(map.dive_position(),target+Vector3.UP*1.15)):
			reachable += 1
	print("[dive-progression] starter keepsakes ",reachable)
	check(reachable > 0 and reachable < 20, "初级可达部分屋顶收藏")
	_depth(96,Vector2(-90,0))
	_tick(4)
	check(session.danger_status().kind == "", "家园浅水无攻击")
	var under := Vector3(-90,map.dive_water_level()-98.0,0)
	map.debug_teleport(under)
	map.dive_move(Vector3.DOWN)
	check(map.dive_position().is_equal_approx(under), "限深外恢复不穿墙回拉，也不再下潜")
	if not await surface(): return
	check(main.journey.has_plan() and main.tide_post.has_mail("plan_salt") and not main.journey.is_unlocked("craft"), "带泥浮上海面，先留图，再认识木头叔")
	if not await enter(HOME_ENTRY,"home_seabed",HOME): return
	check(session.material_taken(HOME,"soil_roof"), "同日再次下水不刷新泥")
	_depth(110,Vector2(-90,0))
	var d: Dictionary = session.danger_status()
	print("[dive-progression] hunter ",d)
	check(d.kind == "hunter" and d.phase == "warning", "家园深处出现梭鱼")
	var before: float = session.air.air
	_tick(2.0)
	check(session.danger_status().hit and before-session.air.air > 16 and before-session.air.air < 19, "梭鱼接触扣 16")
	if not await surface(): return
	_level = 3
	if not await enter(HOME_ENTRY,"home_seabed",HOME): return
	_depth(120,Vector2(-65.7,-35.7))
	if not await surface(): return
	await _shark()
	print("[dive-progression] %d checks, %d failures" % [checks, failures])
