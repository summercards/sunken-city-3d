extends SceneTree
## 家园海底捕捉和三声贝。隔离存档，正式 Main、碰撞、装备、渔获事务与逐帧实拍。

const Grid = preload("res://src/diving/dive_grid.gd")

const TAG := "[reef-trip]"
const SAVE_PATH := "user://reef-trip-fixture.json"
const HOME := "dive_home_seabed"
const ENTRY := Vector3(13.0, 1.12, 22.0)
var checks := 0
var failures := 0
var images := 0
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
		or user_dir.get_file() not in ["visual-reef-trip"]:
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
	return true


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
				await verify()
			if is_instance_valid(session):
				session.dispose()
			current_scene = null
			if is_instance_valid(main):
				main.free()
			await process_frame
	print(TAG, " %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

var trip
var ctrl
var camera: Camera3D
var subject: Node3D
var drift := 0.0
var output := ""
var full := OS.get_environment("FULL") == "1"
var frame := 0
var sounds: Array = []
var last_clip: Dictionary = {}
var named := 0
const DT := 1.0/24.0


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)


func _move_to(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)


func _click_at(point: Vector2) -> void:
	_move_to(point)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event, true)


var walking := false
var descend := Vector3.ZERO
var stages := {}
var closeup := false
var approach := false


func pose() -> void:
	if walking:
		ctrl.set_motion_input(descend)
		ctrl.step_swim(DT)
		var pos: Vector3 = map.dive_position()
		camera.global_position = pos + Vector3(2.82,0.93,-2.64)
		camera.look_at(pos + Vector3.UP * 0.16)
		camera.fov = 44
		return
	if approach:
		var destination: Vector3 = subject.global_position
		var travel_dir: Vector3 = destination - map.dive_position()
		map.dive_move(travel_dir.limit_length(minf(0.16, maxf(0, travel_dir.length() - 1.42))))
	if closeup:
		var p: Vector3 = map.dive_position()
		var goal: Vector3 = trip.salvage.point(subject)
		camera.global_position = p + Vector3(-3.38,1.24,1.03)
		camera.look_at(p.lerp(goal, 0.57) + Vector3.UP * 0.22)
		camera.fov = 44
		ctrl.velocity = (goal - p).normalized() * 0.23
		ctrl.update_character(DT)
		map.dive_content_tick(DT)
		map.air.update(DT, map.depth, false, false)
		ctrl.sample_effects(DT)
		return
	var pos: Vector3 = map.dive_position()
	var at := subject.global_position
	var dir := (at - pos).normalized()
	var right := dir.cross(Vector3.UP).normalized()
	drift += DT * 0.72
	var side := -2.82 + 0.4 * sin(drift)
	camera.global_position = pos - dir * 3.28 + right * side + Vector3.UP * (1.13 + cos(drift) * 0.32)
	camera.look_at(at.lerp(pos, 0.48) + right * -0.85)
	camera.fov = 51
	ctrl.velocity = dir * (3.45 if approach else 0.33)
	ctrl.update_character(DT)
	map.dive_content_tick(DT)
	map.air.update(DT, map.depth, true, false, ctrl.tool_active)
	ctrl.sample_effects(DT)


# Capture the individual native WAV cues with their simulation timestamps.
# The renderer can run much faster or slower than the audio device.
func cues() -> void:
	for voice in [trip._chime] + trip.echoes._tones:
		if not voice.playing:
			last_clip.erase(voice)
			continue
		if last_clip.get(voice) == voice.stream: continue
		last_clip[voice] = voice.stream
		sounds.append([frame, voice.volume_db, voice.stream])


func write_cues() -> void:
	var timeline := FileAccess.open(output.path_join("cues.txt"), FileAccess.WRITE)
	for i in sounds.size():
		var audio: AudioStreamWAV = sounds[i][2]
		audio.save_to_wav(output.path_join("%d.wav" % i))
		timeline.store_line("%d %f %d" % [sounds[i][0], sounds[i][1], i])
	timeline.close()


func take(count: int) -> void:
	named += 1
	for i in count:
		await process_frame
		pose()
		trip._process(DT)
		trip.visual.sample_presentation(DT)
		if walking: stages[trip.visual.dive_pose_state().phase] = true
		if full: cues()
		await RenderingServer.frame_post_draw
		if full or i == count/2 or i == count - 1:
			var file := "%05d.jpg" % frame if full else "%02d_%d.jpg" % [named, 1 if i == count/2 else 2]
			var result := root.get_texture().get_image().save_jpg(output.path_join(file), 0.94)
			if result != OK: failures += 1
			images += 1
		frame += 1


func travel(obj: Node3D, dist: float) -> void:
	subject = obj
	var origin: Vector3 = obj.position if obj == trip.echoes else obj.home
	map.debug_teleport(origin + Vector3(-1, -0.24, dist))
	pose()


func use(which: Key, wait: int, mouse := false) -> void:
	key(which)
	await take(wait)
	if mouse:
		var e := InputEventMouseButton.new()
		e.position = camera.unproject_position(subject.global_position)
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		root.push_input(e, true)
		e = e.duplicate()
		e.pressed = false
		root.push_input(e, true)
	else:
		key(KEY_J)
	check(trip.casting == subject, "瞄准 %s · %s" % [subject.name, trip.notice])
	await take(ceili(trip.TIMES[trip.gear] * 24) + 2)


func collect(obj: Node3D) -> void:
	var previous: int = session.dive_bag_total()
	subject = obj
	var hit := obj.global_position
	await take(9)
	check(obj.global_position.distance_to(hit) < 0.01 and session.dive_bag_total() == previous, "命中停在原位且未发奖")
	var delta: Vector3 = hit - map.dive_position()
	if delta.length() > 2:
		approach = true
		await take(ceili((delta.length() - 1.4) / 0.16))
		approach = false
	await take(7)
	check(trip.salvage.near == obj, "靠近后锁定 " + str(obj.name))
	key(KEY_G)
	await take(25)
	check(session.dive_bag_total() == previous + 1, "确认拾取才入包 " + str(obj.name))


func supplies() -> void:
	var s = trip.salvage
	check(s.stations.size() == 10, "四处裂缝与六处补给箱")
	key(KEY_X)
	key(KEY_C)
	check(trip.tracking in s.stations, "补给声呐")
	key(KEY_X)
	var before: int = session.dive_bag_total()
	walking = true
	map.debug_teleport(Vector3(0,55.5,12))
	descend = Vector3.DOWN
	await take(54)
	descend = Vector3.ZERO
	await take(26)
	descend = Vector3.UP
	await take(22)
	walking = false
	ctrl.clear_motion_input()
	print("LANDING ", stages)
	for state in ["prepare","land","rest","push"]: check(stages.has(state), state)
	closeup = true
	map.air.air = 34.0
	var vent: Node3D = s.stations.keys()[0]
	subject = vent
	map.debug_teleport(vent.global_position + Vector3(-0.52,1.05,1.33))
	await take(23)
	key(KEY_G)
	await take(21)
	check(s.active == vent and map.air.air > 40, "裂缝逐帧补氧")
	key(KEY_X)
	var partial: float = s.stations[vent].left
	await take(9)
	check(s.stations[vent].left == partial, "中断保留余量")
	key(KEY_G)
	await take(67)
	check(not vent.is_flowing() and s.stations[vent].left == 0.0, "裂缝耗尽停止冒泡")
	var baseline: float = map.air.drain_rate(60, true, false)
	for i in [1,2,3]:
		subject = s.stations.keys()[i]
		map.debug_teleport(subject.global_position + Vector3(-0.55,1.05,1.24))
		await take(18)
		key(KEY_G)
		await take(54)
		check(s.stations[subject].open and s.stations[subject].left == 1, "开箱只展示物品")
		key(KEY_G)
		await take(29)
		check(s.stations[subject].left == 0, "取出装备")
		if i == 1:
			check(s.reserve == 1, "保留氧气瓶")
			var old: float = map.air.air
			key(KEY_H)
			await take(38)
			check(map.air.air > old + 14 and s.reserve == 0, "氧气瓶使用一次")
	check(s.extended and is_equal_approx(map.air.drain_rate(60, true, false), baseline * 0.74), "扩网与节氧")
	check(session.dive_bag_total() == before, "补给不进潜水电包")
	closeup = false


func verify() -> void:
	root.size = Vector2i(1280,720)
	output = OS.get_environment("WILD_OUT")
	if output.is_empty(): output = "res://outputs"
	output = output.path_join("frames")
	DirAccess.make_dir_recursive_absolute(output)
	if not await enter(): return
	trip = map.get_node_or_null("ReefTrip")
	if not check(trip != null and trip.animals.size() == 12 and trip.shells.size() == 3, "十二只独立生物和三声贝"): return
	check(not trip.animals.has("giant") and not trip.has_node("giant") and trip.sites.size() == 13,
			"家园不装配巨兽，声呐只有十二只生物与遗迹")
	check(trip.gear == 0, "家园下水已选中飞鱼渔枪")
	key(KEY_X)
	ctrl = map.dive_controller
	camera = trip.camera
	ctrl.set_process(false)
	ctrl.set_physics_process(false)
	trip.set_process(false)
	trip.visual.set_process(false)
	var a = trip.animals
	travel(a.silver, 7.0)
	# Exercise rejection with real inventory callbacks restored before the recorded route.
	var original_prepare: Callable = session.reward_prepare
	session.reward_prepare = func(_reward): return {"ok": false, "reason": "容量不足"}
	check(not trip._award({a.silver.key: "fish_mackerel", a.passing.key: "fish_bream"}), "背包拒绝奖励")
	check(not session.reef_taken(a.silver.key) and not session.reef_taken(a.passing.key) and not session.content_state().busy, "容量不足可重试")
	session.reward_prepare = original_prepare
	trip.hold = 0
	map.debug_teleport(a.silver.home + Vector3(0,0,24))
	trip._cast(a.silver)
	check(not trip.casting and trip.gear == -1 and trip.notice.contains("14.0"), "距离过远拒绝且不自动装备")
	travel(a.silver, 7.0)
	trip._process(DT)
	key(KEY_J)
	check(trip.casting == a.silver and trip.gear == 0, "空手按 J 对准鱼直接使用渔枪")
	map.debug_teleport(a.silver.home + Vector3(0,0,24))
	trip._process(DT)
	check(not trip.casting and not ctrl.tool_active and not a.silver.retired, "脱离距离中断")
	travel(a.silver, 7.0)
	key(KEY_X)
	trip.hold = 0
	await take(14)
	key(KEY_V)
	check(trip.tracking == a.silver, "首个声呐航标")
	await take(16)
	check(trip.net_targets(a.silver).size() == 1, "未装备大网只锁定单鱼")
	for fish in a.values():
		if fish.ordinary: check(fish.body.multimesh.instance_count == 1, "一条独立鱼 " + fish.kind)
	await use(KEY_2, 28, true)
	check(a.silver.landed and a.passing.landed and session.dive_bag_total() == 0, "大网命中不自动拾取")
	check(trip._chime.stream == trip._tones[4] and trip.notice.contains("网住 2 条"), "双鱼命中有独立于出手和入包的提示音与数量")
	check(absf(a.silver._rest_pose.x.dot(a.silver.body.basis.z)) > 0.25, "青花鱼被网住后快速摆身")
	check(a.passing._rest_pose.y.dot(-a.passing.body.basis.z) < -0.30, "同网的金鳞鲷低头侧翻")
	key(KEY_G)
	check(not trip.salvage.active, "远处不能收取")
	await collect(a.silver)
	await collect(a.passing)
	check(a.silver.retired and a.passing.retired and session.dive_bag_total() == 2, "大潮网一次捕获两条路径交叉的单鱼")
	await take(22)
	key(KEY_X)
	travel(a.hare, 4.7)
	await use(KEY_1, 32, true)
	check(a.hare.landed and a.hare.body.basis.z.normalized().y > 0.30, "渔枪命中兔鱼后立刻仰头")
	await collect(a.hare)
	check(a.hare.retired, "鼠标捕获灯笼兔鱼")
	await take(22)
	travel(a.puffer, 5.4)
	await use(KEY_1, 24)
	check(a.puffer.landed and a.puffer.body.scale.x > 2.3 * 1.20, "渔枪命中河豚就鼓起，无需先摇铃")
	await collect(a.puffer)
	check(a.puffer.retired, "渔枪单独捕获河豚")
	await take(21)
	travel(a.jelly, 5.6)
	key(KEY_X)
	var pin := camera.unproject_position(a.jelly.global_position)
	var bell := camera.unproject_position(a.jelly.global_position + Vector3.UP * 0.87)
	check(pin.distance_to(bell) > 32 and trip._select(bell, true) == a.jelly, "空手点水母伞部也能选中")
	check(trip._select(pin + Vector2(0, -1.2 * a.jelly.screen_radius(camera, pin)), true) != a.jelly, "伞外的空水不会选中水母")
	await use(KEY_3, 34)
	check(a.jelly.landed and a.jelly.body.scale.x < a.jelly.body.scale.y * 0.85, "水母中铃收伞，无需再换工具")
	await collect(a.jelly)
	check(a.jelly.retired, "回声铃单独捕获水母")
	await take(25)
	key(KEY_X)
	# A tool near the old encounter must neither start a warning nor charge attack oxygen.
	map.debug_teleport(Vector3(-24,46,12))
	key(KEY_3)
	var air_before: float = map.air.air
	for i in 96: trip._process(DT)
	check(map.air.air == air_before and not ctrl.tool_active and not trip.notice.contains("潮冲"), "原海域持具停留不触发战斗")
	travel(trip.echoes, 6.5)
	for i in [1,0,1,2]:
		subject = trip.shells[i]
		await use(KEY_3, 21, true)
		if i == 1: check(not trip.echoes.is_solved(), "声贝未提前开启")
	subject = trip.echoes
	await take(53)
	check(trip.salvage.vault_ready and not trip.claimed, "开盖后还需领取")
	await collect(trip.echoes)
	check(trip.claimed and session.reef_taken("reef_echo"), "宝箱奖励到账")
	check(not session.settle_reef({"reef_echo":"pearl"}).ok and not session.content_state().busy, "重复结算拒绝并解锁")
	travel(a.gold, 6.7)
	await take(4)
	key(KEY_1)
	key(KEY_J)
	key(KEY_X)
	check(not ctrl.tool_active and not a.gold.retired, "取消不消耗目标")
	await use(KEY_1, 12)
	await collect(a.gold)
	travel(a.blue, 6.3)
	await use(KEY_2, 18)
	check(a.blue.landed and a.blue._rest_pose.y.dot(a.blue.body.basis.x) > 0.45, "拟刺尾鲷中网翻滚")
	await collect(a.blue)
	check(a.blue.retired and not a.west.retired and not a.outer.retired, "网内只有一只，远处鱼不受影响")
	await take(30)
	check(session.dive_bag_slots() == 7 and session.dive_bag_total() == 8 and session._bag.count("fish_bream") == 2,
			"七条渔获加一颗珍珠，两条金鳞鲷合堆")
	check(session.validate_snapshot(session.to_dict()).is_empty(), "日限额通过存档校验")
	# Test capacity on a separate bag; do not give the player a substitute for the ray.
	var packed := preload("res://src/diving/dive_bag.gd").new()
	for row in session.dive_bag_entries(): packed.add(row.id, row.count)
	check(packed.add("soil") and packed.slots_used() == 8 and not packed.add("wood"), "潜水电包第九格拒绝")
	key(KEY_V)
	check(trip.tracking == a.outer, "跳过已捕获，追踪下一条散鱼")
	await supplies()
	a.outer.immobilize(false)
	check(a.outer.advance(39.9, a.outer.home, false) == "" and a.outer.landed, "击晕不足四十秒仍可拾取")
	check(a.outer.advance(0.2, a.outer.home, false) == "wake" and not a.outer.landed and not a.outer.retired,
			"未拾取的击晕鱼苏醒")
	a.west.immobilize(true)
	a.west.advance(41.0, a.west.home, false)
	check(a.west.landed and not session.reef_taken(a.west.key), "网住的鱼不自行苏醒，也不提前结算")
	trip._refresh()
	check(trip.claimed and a.silver.retired and a.passing.retired and a.hare.retired and a.puffer.retired
			and a.jelly.retired and a.gold.retired and a.blue.retired, "同一资源日重建不会刷新已领渔获和珍珠")
	check(not a.outer.retired and not a.west.retired and not a.west.landed, "同日重建只恢复未领目标")
	# Complete the ordinary roster through the same pickup transaction. A new site
	# must not lock an existing one out of the daily allowance, in either order.
	for fish in [a.inlet, a.outer, a.sunbeam, a.west, a.drift]:
		var id: String = trip.Encounter.SPOTS[fish.kind][2]
		check(trip.sites.has(fish) and session.settle_reef({fish.key:id}).ok, "独立位置可结算 " + fish.kind)
	trip._refresh()
	for id in ["fish_bream", "fish_surgeon", "fish_mackerel"]:
		check(session._bag.count(id) == 3 and session.content_state().remaining[id] == 0, "三条可收齐且用尽配额 " + id)
	check(session.dive_bag_total() == 13 and session.dive_bag_slots() == 7, "十二只生物和一颗珍珠仍合堆")
	var saved: Dictionary = session.to_dict()
	check(a.inlet.retired and a.drift.retired and a.sunbeam.retired and session.validate_snapshot(saved).is_empty(),
			"三种普通鱼全部领取后，同日不再出现且可存档")
	var overflow := saved.duplicate(true)
	overflow.expedition.daily_yield.fish_bream = 4
	check(not session.validate_snapshot(overflow).is_empty(), "仍拒绝第四条同种鱼的无效存档")
	if full: write_cues()
	print(TAG, " frames=", frame, " images=", images, " bag=", session.dive_bag_entries())
