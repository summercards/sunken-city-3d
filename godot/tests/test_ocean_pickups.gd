extends SceneTree
const Population = preload("res://src/pickups/ocean_population.gd")
const Save = preload("res://src/save/save_game.gd")
var checks := 0
var failures := 0
var main: Node
func _init() -> void: call_deferred("run")
func check(value: bool, label: String) -> void:
	checks += 1
	print("[ocean-pickups] ","PASS " if value else "FAIL ",label)
	if not value: failures += 1

func sync(day: int, hour: float, point := Vector3(400,1.12,400)) -> void:
	main.boat.place_at(point,0)
	main.world_clock.from_dict({"day":day,"seconds":hour*3600,"day_length":1200})
	main.props.sync_population(main.world_clock.query(),point)

func has_slot(slot: String, fish := false) -> bool:
	for item in (main.props.schools if fish else main.props.crates):
		if item.slot == slot: return true
	return false

func run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on = false
	main.set_process(false)
	main.props.set_process(false)
	main.boat.set_process(false)
	main.world_clock.paused = true
	var economy = root.get_node("Economy")
	economy.set_process(false)
	var props = main.props
	check(props.ocean_enabled and not props.spawn_area.has_area(),"formal world no longer confines resources to HOME_WATER")
	for point in [Vector3(400,1.12,400),Vector3(-400,1.12,400),Vector3(-400,1.12,-400),Vector3(400,1.12,-400),Vector3(1400,1.12,1400)]:
		sync(1,7,point)
		check(props.crates.size()>=8 and props.crates.size()<=9 and props.schools.size()==18,"30 percent offshore wood and halved fish populate distant water at "+str(point))
		var spread := {}
		var clear := true
		for item in props.crates+props.schools:
			var p := Vector2(item.base.x,item.base.z)
			spread[Population.cell_at(p)] = true
			clear = clear and main.navigation.is_open_water(p.x,p.y)
		check(spread.size()==9 and clear,"resources occupy all nine cells and clear the actual navigation geometry")
		await process_frame

	sync(1,7)
	var crate: Dictionary = props.crates[0]
	var wood_slot: String = crate.slot
	var before: int = economy.count("wood")
	var amount: int = crate.wood_amount
	check(not props.collect_crate(crate).is_empty() and economy.count("wood")==before+amount,"wood commits its displayed yield once and emits reward")
	check(props.collect_crate(crate).is_empty() and economy.count("wood")==before+amount,"stale crate cannot pay twice")
	var due: float = props.ocean.missing[wood_slot]
	check(due>=13 and due<=17,"wood waits 6-10 GAME hours, not wall seconds")
	props._process(90)
	check(not has_slot(wood_slot),"90 real animation seconds do not bypass the world clock")
	var school: Dictionary = props.schools[0]
	var fish_slot: String = school.slot
	# 2026-12-10 起钓点不再有「采集」那条链：`deplete_school` 只消费实体，不入账也不发信号。
	check(props.deplete_school(school),"fish spot is consumed by one rod")
	check(not props.deplete_school(school),"consumed spot cannot be taken twice")
	var second: Dictionary = props.crates[0]
	props.collect_crate(second)
	check(not is_equal_approx(due,float(props.ocean.missing[second.slot])),"bundles draw independent random replenishment times")

	sync(1,8,Vector3(-400,1.12,-400))
	sync(1,8)
	check(not has_slot(wood_slot) and not has_slot(fish_slot,true),"leaving and revisiting a cell preserves depletion")
	sync(1,due-0.001)
	check(not has_slot(wood_slot),"wood absent immediately before its deadline")
	sync(1,due+0.001)
	check(has_slot(wood_slot) and not has_slot(fish_slot,true),"wood returns at deadline, fish remains depleted")
	sync(2,6.999)
	check(not has_slot(fish_slot,true),"midnight and 06:00 wake do not add a second fish refresh")
	sync(2,7)
	check(has_slot(fish_slot,true) and props.crates.size()>=8 and props.crates.size()<=9 and props.schools.size()==18,"07:00 renews reduced wood population and halved fish once")
	var positions: Array = props.to_dict().schools
	sync(2,7)
	check(props.to_dict().schools==positions,"reobserving the same morning does not reroll resources")

	# Save at a distant location: live nodes plus unloaded depletion must roundtrip.
	main.boat.place_at(Vector3(1400,1.12,1400),0)
	sync(2,8,main.boat.position)
	crate=props.crates[0]; school=props.schools[0]
	wood_slot=crate.slot; fish_slot=school.slot
	props.collect_crate(crate); props.deplete_school(school)
	var captured: Dictionary = Save.encode(main)
	check(Save.write("user://ocean-pickups.json",main).ok,"distant population and game-hour deadlines write to disk")
	var loaded: Dictionary = Save.read("user://ocean-pickups.json")
	check(loaded.ok and Save.restore(main,loaded.snapshot).ok,"disk restore validates and applies the new optional pickup state")
	check(JSON.stringify(props.ocean.to_dict())==JSON.stringify(captured.pickups.ocean),"restore keeps exact deadlines and daily watermark")
	check(not has_slot(wood_slot) and not has_slot(fish_slot,true),"restore does not regenerate collected targets")
	var damaged: Dictionary = captured.duplicate(true)
	damaged.pickups.ocean.missing[wood_slot] = -1
	var state_before: Dictionary = props.to_dict()
	check(not Save.restore(main,damaged).ok and props.to_dict()==state_before,"negative cooldown rejects transaction without mutation")
	damaged=captured.duplicate(true)
	damaged.pickups.ocean.missing["bad-slot"] = props.ocean.now+7
	check(not Save.restore(main,damaged).ok,"malformed slot rejects before restoration")
	damaged=captured.duplicate(true)
	damaged.pickups.ocean.cycle = int(captured.time.day)+1
	check(not Save.restore(main,damaged).ok,"future daily watermark rejects")
	damaged=captured.duplicate(true)
	damaged.pickups.pending=[3.0]
	check(not Save.restore(main,damaged).ok,"mixed legacy seconds and calendar cooldowns reject")
	# A legacy save has seconds-based missing counts. Explicitly migrate rather
	# than turning a missing bundle/fish into a free immediate replacement.
	var legacy: Dictionary = captured.duplicate(true)
	legacy.pickups.erase("ocean")
	legacy.pickups.crates = legacy.pickups.crates.slice(0,5)
	legacy.pickups.schools = legacy.pickups.schools.slice(0,3)
	for item in legacy.pickups.crates+legacy.pickups.schools: item.erase("slot")
	var landing: Dictionary = root.get_node("Zones").landing("zone1","main")
	legacy.game.boat = [landing.boatPark[0],landing.boatPark[1],landing.boatPark[2],landing.boatYaw]
	var migrated: Dictionary = Save.restore(main,legacy)
	check(migrated.ok,"legacy save without ocean fields migrates: "+str(migrated.get("reason","")))
	check(props.ocean.missing.has("0:0:wood:5") and props.ocean.missing.has("0:0:fish:3"),"legacy collected slots remain depleted with new schedule")
	Save.restore(main,captured)
	# 满包只对**打捞**生效：钓点已经不看背包了（那一竿成不成由 FishingService 决定）。
	economy.inventory.from_dict({"capacity":1,"counts":{"wood":999}})
	var count_before: int = props.crates.size()
	var missing_before: Dictionary = props.ocean.missing.duplicate(true)
	main.pickup_progress.clear()
	check(props.collect_crate(props.crates[0]).is_empty() and props.crates.size()==count_before and props.ocean.missing==missing_before,"full bag preserves target and refresh state")
	check(main.pickup_progress.rewards.is_empty(),"failed receipt produces no floating reward")
	Save.restore(main,captured)
	main.pickup_progress.clear()
	props.collect_crate(props.crates[0])
	check(main.pickup_progress.rewards.size()==1,"successful receipt creates exactly one item effect")
	main.pickup_progress.tick(0.2)
	var row: Control = main.pickup_progress.rewards[0].node
	var at := row.position.y
	main.pickup_progress.tick(0.6)
	check(row.position.y<at and row.modulate.a<1,"reward rises and fades above the progress anchor")
	main.pickup_progress.complete()
	main.pickup_progress.tick(0.51)
	check(not main.pickup_progress.bar.visible and main.pickup_progress.rewards.size()==1,"reward outlasts progress bar hold")
	main.pickup_progress.tick(1)
	check(main.pickup_progress.rewards.is_empty(),"completed effect cleans itself up")
	main.pickup_progress.receive({"wood":3})
	main._cancel_pending_pick()
	check(main.pickup_progress.rewards.is_empty(),"cancel clears old item effects")
	# The morning's replacement must also cancel a live gathering target.
	sync(3,6.9)
	crate=props.crates[0]
	main.boat.place_at(crate.base+Vector3(1.2,0,0),0)
	main._pending_pick = {"type":"crate","item":crate}
	main._begin_pick_gather()
	main._update_pickup_progress(0)
	check(main._pick_phase==main.PICK_PHASE_GATHERING,"stationary nearby target enters gathering")
	main.world_clock.from_dict({"day":3,"seconds":7*3600,"day_length":1200})
	main._update_pickup_progress(0.1)
	check(main._pick_phase==main.PICK_PHASE_IDLE and not main.pickup_progress.bar.visible,"daily replacement cancels gathering of retired target")
	# 从北向转向东侧浮木。固定步长推进手划、松桨滑行和停船打捞。
	# (400,400) 的外海用二级帆舟，保留木舟的船速与未安装绞盘的打捞距离。
	economy.ship.from_dict({"ship_level": 2})
	sync(3,7)
	main.actor_controller.restore_pose({"mode":1})
	var boat = main.boat
	var water = main.water_node
	boat.set_physics_process(false)
	var dt := 1.0 / 60.0
	crate = props.crates[0]
	var target: Vector3 = crate.root.position
	var pick := {"type":"crate","item":crate}
	before = economy.count("wood")
	amount = crate.wood_amount
	wood_slot = crate.slot
	boat.place_at(target - Vector3.RIGHT * 6.0, 0.0)
	main._handle_prop_click(pick)
	check(not boat.driving() and main._pick_phase == main.PICK_PHASE_IDLE, "远点浮木不会自动行船或打捞")
	boat.set_drive(Vector2.RIGHT * 0.30)
	for i in 480:
		boat._physics_process(dt)
		if boat.position.x >= target.x - 1.2: break
	check(boat.driving() and not boat.is_still() and props.nearest_crate(boat.position, props.PICKUP_RADIUS) == crate,
		"手动转向并划入浮木打捞范围")
	main._handle_prop_click(pick)
	main._start_idle_pick()
	check(main._pick_phase == main.PICK_PHASE_IDLE and economy.count("wood") == before, "行船中经过浮木不会直接结算或开始打捞")
	boat.release_drive()
	for i in 180:
		boat._physics_process(dt)
		if not boat.driving(): break
	var stopped_at: Vector3 = boat.position
	var arrive_yaw: float = boat.rotation.y
	check(boat.is_still() and not boat.driving() and absf(angle_difference(arrive_yaw, -PI * 0.5)) < 0.05,
		"松桨后滑行至停稳，船头朝东")
	main._start_idle_pick()
	check(main._pick_phase == main.PICK_PHASE_GATHERING and main._pending_pick.get("item") == crate
		and economy.count("wood") == before, "停在浮木旁才进入打捞，完成前不入包")
	water.set_sea_state({"swell":0.65,"wind":0.7}, Vector2.RIGHT)
	var low := INF
	var high := -INF
	var yaw_error := 0.0
	var float_error := 0.0
	for i in 180:
		water.time = float(i) * dt
		boat._physics_process(dt)
		boat._process(dt)
		if main._pick_phase == main.PICK_PHASE_GATHERING:
			props._float_crate(crate)
			var p: Vector3 = crate.root.position
			var height: float = props.WATER_LEVEL + water.sample_surface(Vector2(p.x, p.z)).x
			float_error = maxf(float_error, absf(height - p.y))
		main._update_pickup_progress(dt)
		yaw_error = maxf(yaw_error, absf(angle_difference(arrive_yaw, boat.rotation.y)))
		if i >= 30:
			low = minf(low, boat.model.position.y)
			high = maxf(high, boat.model.position.y)
	check(not has_slot(wood_slot) and economy.count("wood") == before + amount and main._pick_phase == main.PICK_PHASE_IDLE,
		"停船打捞完成后只领取目标浮木的实际产量")
	check(float_error < 0.001 and high - low > 0.02, "打捞中的浮木贴合采样浪面，停船后船模持续起伏")
	check(boat.position.is_equal_approx(stopped_at) and yaw_error < 0.01, "打捞和随浪起伏全程不改变船位与航向")
	print("[ocean-pickups] %d checks, %d failures" % [checks,failures])
	main.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
