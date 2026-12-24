extends SceneTree
## 用正式 Boat 与物理扫掠测试航程、抗浪和定向巡航，独立于背包与等级数据。

const Vessel = preload("res://src/navigation/boat.gd")
const HOME = preload("res://src/diving/dive_grid.gd").CENTER
const SKIFF := {"id":"skiff", "range_m":300.0, "speed":1.0, "resistance":0.0, "cruise":false}
const SAIL := {"id":"sail", "range_m":1000.0, "speed":1.0, "resistance":0.5, "cruise":true}
const OCEAN := {"id":"ocean", "range_m":0.0, "speed":1.15, "resistance":1.0, "cruise":true}
const DT := 1.0 / 60.0
var boat := Vessel.new()
var hints: Array[String] = []
var impacts := 0
var checks := 0
var failures := 0

class SlopingWater extends MeshInstance3D:
	func sample_surface(point: Vector2) -> Vector3:
		return Vector3(0.1 * point.x + 0.15 * point.y, 0.1, 0.15)

func _init() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[fleet-nav] FAIL ", label)

func place(offset: Vector2, heading := Vector2.UP) -> void:
	boat.place_at(Vector3(HOME.x + offset.x, Vessel.WATER_LEVEL, HOME.y + offset.y),
		atan2(-heading.x, -heading.y))

func distance_home() -> float:
	return Vector2(boat.position.x, boat.position.z).distance_to(HOME)

func step(frames: int) -> void:
	for i in frames: boat._physics_process(DT)

func _range() -> void:
	boat.configure_vessel(SKIFF, HOME)
	check(not boat.toggle_cruise() and not boat.driving() and hints.size() == 1,
		"manual boat rejects cruise")
	hints.clear()
	for spec: Dictionary in [SKIFF, SAIL]:
		var limit: float = spec.range_m
		boat.configure_vessel(spec, HOME)
		place(Vector2.UP * (limit - 0.7))
		boat.set_drive(Vector2.UP, true)
		step(180)
		check(absf(distance_home() - limit) < 0.001 and boat.is_still(), "Shift stops at %d m" % limit)
		check(hints.size() == 1 and hints[0].contains("船老大"), "one reminder despite held input")
		if spec == SKIFF:
			check(not hints.is_empty() and hints[0].contains("太远了，还是回去吧。"), "home boat reminder")
		place(Vector2.UP * limit, Vector2.RIGHT)
		boat.set_drive(Vector2.RIGHT)
		step(120)
		check(boat.position.x > HOME.x + 3.0 and distance_home() <= limit + 0.001, "slide along edge")
		place(Vector2.UP * (limit - 19.0))
		boat.set_drive(Vector2.UP, true)
		step(300)
		check(hints.size() == 1, "nineteen metres does not rearm the reminder")
		place(Vector2.UP * (limit - 21.0))
		var diagonal := Vector2(0.6, 0.8)
		place(diagonal * (limit - 1.0), diagonal)
		boat.set_drive(diagonal, true)
		step(120)
		check(absf(distance_home() - limit) < 0.001 and hints.size() == 2, "diagonal bound after return")
		hints.clear()
	# 松桨时尚未到边，后续惯性同样要收住。
	boat.configure_vessel(SKIFF, HOME)
	place(Vector2.UP * 293.0)
	boat.set_drive(Vector2.UP, true)
	step(120)
	check(distance_home() < 300.0 and boat.velocity.length() > 5.0, "power stroke before boundary")
	boat.release_drive()
	step(180)
	check(absf(distance_home() - 300.0) < 0.001 and not boat.driving(), "coasting cannot pass the limit")
	# 已在界外的旧档保留坐标。先尝试出界，再直接掉头回家。
	place(Vector2.UP * 304.0)
	boat.set_drive(Vector2.UP)
	step(100)
	check(absf(distance_home() - 304.0) < 0.001, "outside save stays put without snapping or extending range")
	boat.set_drive(Vector2.DOWN, true)
	step(300)
	check(distance_home() < 299.0, "outside save can turn around and return")
	boat.configure_vessel(OCEAN, HOME)
	place(Vector2.UP * 2199.0)
	boat.set_drive(Vector2.UP)
	step(120)
	check(distance_home() > 2200.0, "open world continues beyond chart")

func _weather() -> void:
	place(Vector2.ZERO)
	boat.configure_vessel(SKIFF, HOME)
	boat.set_drive(Vector2.UP)
	step(140)
	check(absf(boat.velocity.length() - 3.9) < 0.01, "ordinary speed")
	boat.set_storm(1.0)
	step(140)
	check(absf(boat.velocity.length() - 3.9 * 0.6) < 0.01, "storm slows unprotected boat")
	boat.configure_vessel(SAIL, HOME)
	step(140)
	check(absf(boat.velocity.length() - 3.9 * 0.8) < 0.01, "partial resistance")
	boat.configure_vessel(OCEAN, HOME)
	step(140)
	check(absf(boat.velocity.length() - 3.9 * 1.15) < 0.01, "speed multiplier and full resistance")
	place(Vector2.ZERO)
	boat.water_surface = SlopingWater.new()
	boat.add_child(boat.water_surface)
	boat.configure_vessel(SKIFF, HOME)
	for i in 120: boat._process(DT)
	var pitch := absf(boat._wave_pitch)
	var roll := absf(boat._wave_roll)
	var draft := boat._visual_heave
	boat.configure_vessel(OCEAN, HOME)
	for i in 120: boat._process(DT)
	check(pitch > 0.1 and roll > 0.05 and absf(boat._wave_pitch) < pitch * 0.6
		and absf(boat._wave_roll) < roll * 0.6, "storm-resistant hull rocks less")
	check(is_equal_approx(boat._visual_heave, draft) and is_equal_approx(boat.position.y, Vessel.WATER_LEVEL),
		"resistance preserves draft and physical waterline")
	boat.set_storm(0.0)

func _cruise() -> void:
	boat.configure_vessel(SAIL, HOME)
	place(Vector2.ZERO, Vector2.RIGHT)
	check(boat.toggle_cruise() and boat.cruising, "start cruise")
	for i in 150:
		boat.release_drive()
		boat._physics_process(DT)
	check(boat.position.x > HOME.x + 4.0 and absf(boat.position.z - HOME.y) < 0.01, "cruise holds heading")
	boat.set_drive(Vector2.UP, true)
	check(not boat.cruising and boat.drive_dir == Vector2.UP, "manual input takes over immediately")
	step(120)
	check(boat.velocity.z < -1.0, "manual steering changes course")
	boat.toggle_cruise()
	check(not boat.toggle_cruise() and boat.drive_dir == Vector2.ZERO, "second press releases throttle")
	boat.toggle_cruise()
	boat.cancel_cruise()
	step(240)
	check(not boat.cruising and not boat.driving(), "loss of control cancels cruise and settles")
	boat.toggle_cruise()
	place(Vector2.UP * 999.0)
	check(not boat.cruising and not boat.driving(), "restoring a pose clears cruise")
	boat.toggle_cruise()
	step(140)
	check(not boat.cruising and boat.is_still() and absf(distance_home() - 1000.0) < 0.001,
		"cruise stops at sailing range")
	place(Vector2.ZERO)
	var wall := StaticBody3D.new()
	wall.collision_layer = 4096
	wall.collision_mask = 0
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 4, 0.5)
	collider.shape = box
	wall.add_child(collider)
	root.add_child(wall)
	wall.position = boat.position + Vector3.FORWARD * 5.0
	for i in 3: await physics_frame
	boat.toggle_cruise()
	step(180)
	check(impacts == 1 and not boat.cruising and boat.is_still() and boat.position.z > wall.position.z
		and boat.hull_clear(), "real hull collision cancels cruise without crossing the wall")
	wall.queue_free()

func _tempest() -> void:
	var ships = preload("res://src/ship/vessel_catalog.gd").SHIPS
	boat.set_storm(1.0)
	for id: String in ["skiff", "sail", "work", "swift", "cargo", "storm"]:
		var spec: Dictionary = ships[id].duplicate()
		spec.id = id
		boat.configure_vessel(spec, HOME)
		place(Vector2.ZERO)
		boat.set_tempest(0.49)
		if spec.cruise: boat.toggle_cruise()
		else: boat.set_drive(Vector2.UP, true)
		step(40)
		check(not boat.stormbound() and boat.velocity.length() > 0.1, id + " can sail during ordinary gales")
		var at := boat.position
		boat.set_tempest(0.5)
		if id == "storm":
			boat.set_tempest(1.0)
			step(40)
			check(not boat.stormbound() and boat.cruising and boat.position != at, "rescue boat keeps heading in tempest")
			boat.set_drive(Vector2.RIGHT, true)
			step(150)
			check(boat.velocity.x > 0.1 and not boat.cruising, "rescue boat remains steerable")
		else:
			check(boat.stormbound() and not boat.cruising and not boat.driving() and boat.is_still(), id + " stops immediately")
			boat.set_drive(Vector2.UP, true)
			step(60)
			check(not boat.toggle_cruise() and boat.position == at and not boat.driving(), id + " cannot restart during tempest")
			boat.set_tempest(0.0)
			step(15)
			check(boat.position == at and not boat.cruising, id + " stays put until new input")
			boat.set_drive(Vector2.UP)
			step(30)
			check(boat.position != at, id + " resumes after clearance")
	boat.configure_vessel(SKIFF, HOME)
	check(boat.stormbound() and boat.is_still(), "changing away from rescue boat stops propulsion")
	boat.set_tempest(0.0)
	boat.set_storm(0.0)

func _trench() -> void:
	for id in ["cargo","storm"]:
		boat.configure_vessel({"id":id,"range_m":2200.0,"speed":1.2,"cruise":true},HOME)
		place(Vector2.RIGHT * 1549.7, Vector2.RIGHT)
		boat.toggle_cruise()
		step(80)
		if id == "storm":
			check(distance_home()>1550.0 and boat.cruising,"rescue enters trench")
		else:
			check(distance_home()<=1550.5 and not boat.cruising,"ordinary boats stop before permanent storm")
			boat.set_drive(Vector2.LEFT)
			step(180)
			check(distance_home()<1549.0,"turn home before permanent storm")

func run() -> void:
	var hull := CollisionShape3D.new()
	hull.name = "HullCollision"
	hull.shape = BoxShape3D.new()
	boat.collision_layer = 2048
	boat.collision_mask = 4096
	boat.add_child(hull)
	root.add_child(boat)
	boat.set_physics_process(false)
	boat.set_process(false)
	boat.configure_formal_hull()
	boat.voyage_hint.connect(func(message: String) -> void: hints.append(message))
	boat.navigation_blocked.connect(func() -> void: impacts += 1)
	await physics_frame
	_range()
	_weather()
	_tempest()
	_trench()
	await _cruise()
	boat.queue_free()
	await process_frame
	print("[fleet-nav] %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
