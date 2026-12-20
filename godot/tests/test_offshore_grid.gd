extends SceneTree
## Off-tree contract checks. Expected samples come from whitebox_routes.md, not the router.
const Grid = preload("res://src/diving/dive_grid.gd")
const Catalog = preload("res://src/diving/dive_map_catalog.gd")
const Session = preload("res://src/diving/dive_session.gd")
const CENTER := Vector2(6.158, 1.813)
const HEADINGS := ["n", "ne", "e", "se", "s", "sw", "w", "nw"]
const STARTS := [335.0, 25.0, 65.0, 115.0, 155.0, 205.0, 245.0, 295.0]
# Surface XZ, signed chart cell, expected entry Z (entry X is zero).
const STATIONS := {
	"n1": [Vector2(6.158, -448.187), Vector2i(3, -6), 34.0],
	"n2": [Vector2(6.158, -748.187), Vector2i(3, -12), 37.2],
	"n3": [Vector2(6.158, -948.187), Vector2i(3, -16), 39.33],
	"n4": [Vector2(6.158, -1198.187), Vector2i(3, -21), 30.8],
	"e1": [Vector2(456.158, 1.813), Vector2i(12, 3), 34.0],
	"e2": [Vector2(756.158, 1.813), Vector2i(18, 3), 37.2],
	"e3": [Vector2(956.158, 1.813), Vector2i(22, 3), 39.33],
	"e4": [Vector2(1406.158, 1.813), Vector2i(31, 3), 43.6],
	"s1": [Vector2(6.158, 451.813), Vector2i(3, 12), 34.0],
	"s2": [Vector2(6.158, 751.813), Vector2i(3, 18), 37.2],
	"s3": [Vector2(6.158, 951.813), Vector2i(3, 22), 39.33],
	"s4": [Vector2(6.158, 1101.813), Vector2i(3, 25), 24.4],
	"w1": [Vector2(-443.842, 1.813), Vector2i(-6, 3), 34.0],
	"w2": [Vector2(-743.842, 1.813), Vector2i(-12, 3), 37.2],
	"w3": [Vector2(-943.842, 1.813), Vector2i(-16, 3), 39.33],
	"w4": [Vector2(-1243.842, 1.813), Vector2i(-22, 3), 34.0],
	"ne1": [Vector2(395.067, -387.096), Vector2i(10, -5), 32.55],
	"ne2": [Vector2(819.331, -811.360), Vector2i(19, -14), 32.77],
	"se1": [Vector2(395.067, 390.722), Vector2i(10, 10), 32.55],
	"se2": [Vector2(819.331, 814.986), Vector2i(19, 19), 32.77],
	"sw1": [Vector2(-382.751, 390.722), Vector2i(-5, 10), 32.55],
	"sw2": [Vector2(-807.015, 814.986), Vector2i(-14, 19), 32.77],
	"nw1": [Vector2(-382.751, -387.096), Vector2i(-5, -5), 32.55],
	"nw2": [Vector2(-807.015, -811.360), Vector2i(-14, -14), 32.77],
}

var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)
	return ok

func _sea(degrees: float, radius: float) -> Vector2:
	var radians := deg_to_rad(degrees)
	return CENTER + Vector2(sin(radians), -cos(radians)) * radius

func _resolve(sea: Vector2) -> Dictionary:
	return Grid.resolve(Vector3(sea.x, 1.12, sea.y))

func _expect(sea: Vector2, code: String, label: String) -> void:
	var route := _resolve(sea)
	if code.is_empty():
		check(route.is_empty(), label + " should reject " + str(sea))
	else:
		check(route.get("source", "") == "offshore_" + code,
			"%s %s expected %s, got %s" % [label, sea, code, route.get("source", "none")])

func _projection(sea: Vector2, code: String, cell: Vector2i, expected: Vector2) -> void:
	var route := _resolve(sea)
	if not check(route.get("source", "") == "offshore_" + code, code + " source at " + str(sea)): return
	check(route.get("cell") == cell, code + " signed cell at " + str(sea))
	if not check(route.get("point") is Vector2 and route.get("bounds") is Rect2, code + " entry shape"): return
	var point: Vector2 = route.point
	var bounds: Rect2 = route.bounds
	check(point.distance_to(expected) < 0.01, "%s entry %s expected %s" % [code, point, expected])
	check(bounds.has_point(point), code + " entry inside its search bounds")
	check(Grid.resolve(Vector3(sea.x, -80.0, sea.y)) == route, code + " ignores height")

func _edges() -> void:
	# Bearing seams are inclusive on the clockwise side. At 450 m all eight are band 1.
	for i in HEADINGS.size():
		var heading: String = HEADINGS[i]
		var start: float = STARTS[i]
		var previous: String = HEADINGS[posmod(i - 1, HEADINGS.size())]
		_expect(_sea(start - 0.01, 450.0), previous + "1", "before bearing")
		_expect(_sea(start, 450.0), heading + "1", "on bearing")
		_expect(_sea(start + 0.01, 450.0), heading + "1", "after bearing")
		var diagonal := heading.length() == 2
		var width := 40.0 if diagonal else 50.0
		var radii: Array = [300, 850, 1500] if diagonal else [300, 600, 850, 1000, 1500]
		for j in radii.size():
			var radius: float = radii[j]
			var inner := "" if j == 0 else heading + str(j)
			var outer := "" if j == radii.size() - 1 else heading + str(j + 1)
			_expect(_sea(i * 45.0, radius - 0.05), inner, "inside radius")
			_expect(_sea(i * 45.0, radius), inner, "on radius")
			_expect(_sea(i * 45.0, radius + 0.05), outer, "outside radius")
			if j == 0: continue
			# Two off-axis entries in every sector, at different depths along its radius.
			for fraction in [Vector2(0.25, 0.75), Vector2(0.75, 0.25)]:
				var sea := _sea(start + width * fraction.x, lerpf(radii[j - 1], radius, fraction.y))
				var cell := Vector2i((sea / 50.0).floor()) + Vector2i(3, 3)
				_projection(sea, inner, cell, Vector2(48.0 * fraction.x - 24.0, 18.0 + 32.0 * fraction.y))
	for degrees in [-0.001, 0.0, 0.001]:
		_expect(_sea(degrees, 1200.0), "n4", "north wrap")
	for invalid in [Vector3(INF, 0, 0), Vector3(0, NAN, 0), Vector3(0, 0, -INF)]:
		check(Grid.resolve(invalid).is_empty(), "non-finite point rejected")

func _home() -> void:
	var home := Catalog.get_map("home_seabed")
	check(home.get("map_id") == "dive_home_seabed" and home.get("world_aligned", false)
		and home.get("scene_path") == "res://scenes/underwater/sunroom_region.tscn", "original home entry")
	for x in [2, 3]:
		for z in [3, 4]:
			var cell := Vector2i(x, z)
			var rect := Rect2(Vector2(cell - Vector2i(3, 3)) * 50.0, Vector2(50, 50))
			for offset in [Vector2.ZERO, Vector2(25, 25), Vector2(49.99, 49.99)]:
				var point := rect.position + Vector2(offset)
				var route := _resolve(point)
				check(route.get("source") == "home_seabed" and route.get("cell") == cell
					and route.get("point") == point and route.get("bounds") == rect, "home XZ at " + str(point))
	for point in [Vector2(-50.01, 25), Vector2(50, 25), Vector2(0, -0.01), Vector2(0, 100),
			Vector2(-125, 5), Vector2(125, -25), Vector2(125, 25), Vector2(175, 75)]:
		_expect(point, "", "retired or unconfigured")
	# A single 50 m cell can straddle 300 m. The sea point, not the cell center, decides.
	_expect(Vector2(305, CENTER.y), "", "inside former coastal chart")
	_expect(Vector2(307, CENTER.y), "e1", "same cell beyond 300 m")

func _scene(code: String, session: Node) -> void:
	var source := "offshore_" + code
	var entry := Catalog.get_map(source)
	var path := "res://scenes/underwater/offshore/" + code + ".tscn"
	if not check(entry.get("map_id") == "dive_" + source and entry.get("scene_path") == path,
		code + " independent catalog path"): return
	var packed := load(path) as PackedScene
	if not check(packed != null, code + " loads"): return
	var scene := packed.instantiate() as Node3D
	if not check(scene != null, code + " instantiates"): return
	check(not scene.is_inside_tree() and scene.get("map_id") == entry.map_id, code + " off-tree identity")
	check(session._validate_candidate(scene, entry), code + " DiveSession preflight")
	check(scene.get_node_or_null("Camera") is Camera3D and scene.get_node_or_null("WorldEnvironment") is WorldEnvironment,
		code + " local camera and environment")
	var water := scene.get_node_or_null("Water") as MeshInstance3D
	check(water != null and water.mesh != null and is_zero_approx(water.position.y), code + " local sea level")
	check(scene.get_node_or_null("DiverVisual") is Node3D, code + " diver")
	var eye := scene.get_node_or_null("ReviewEye") as Node3D
	var target := scene.get_node_or_null("ReviewTarget") as Node3D
	check(eye != null and target != null and eye.position.distance_to(target.position) > 1.0, code + " review framing")
	check(not scene.has_node("Chests") and not scene.has_node("ReefTrip"), code + " no legacy rewards")
	_geometry(scene, code)
	scene.free()

func _geometry(scene: Node3D, code: String) -> void:
	var count := 0
	var deepest := 0.0
	var clear := true
	# No World3D or physics stepping. Accumulate local transforms for the shallow water column.
	var window := AABB(Vector3(-24, -5.5, 18), Vector3(48, 5.5, 32))
	for node in scene.find_children("*", "CollisionShape3D", true, false):
		var collision := node as CollisionShape3D
		var body := collision.get_parent() as StaticBody3D
		if body == null or body.collision_layer == 0 or collision.disabled or collision.shape == null: continue
		var pose := collision.transform
		var parent := collision.get_parent()
		while parent != scene:
			if parent is Node3D: pose = parent.transform * pose
			parent = parent.get_parent()
		var bounds := pose * collision.shape.get_debug_mesh().get_aabb()
		if not bounds.has_volume(): continue
		count += 1
		deepest = maxf(deepest, -bounds.position.y)
		if window.intersects(bounds): clear = false
	check(count > 0, code + " active positive-volume static collisions")
	check(clear, code + " unobstructed entry window")
	var depth: float = scene.get("max_depth_m")
	check(depth > 0 and deepest >= depth - 5.0, "%s geometry reaches %s m, expected %s m" % [code, deepest, depth])

func run() -> void:
	check(Grid.validate().is_empty(), "grid validates")
	check(Catalog.validate().is_empty(), "catalog validates")
	var ids := Catalog.source_ids()
	check(ids.size() == STATIONS.size() and not ids.has("home_seabed"), "24 offshore sources plus home")
	for retired in ["zone1", "zone2", "zone3", "zone4", "zone5", "sea_supply",
			"neon_garden_quarter", "rooftop_ranch", "resident_harbor", "unknown"]:
		check(Catalog.get_map(retired).is_empty(), "not in production catalog: " + retired)
	_home()
	_edges()
	var session := Session.new()
	for code: String in STATIONS:
		var row: Array = STATIONS[code]
		check(ids.has("offshore_" + code), "source registered: " + code)
		_projection(row[0], code, row[1], Vector2(0, row[2]))
		_scene(code, session)
	session.free()
	print("[offshore-grid] %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
