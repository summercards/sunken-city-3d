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
	"n1": [Vector2(6.158, -548.187), Vector2i(3, -8), 34.0],
	"n2": [Vector2(6.158, -973.187), Vector2i(3, -17), 34.0],
	"n3": [Vector2(6.158, -1348.187), Vector2i(3, -24), 34.0],
	"n4": [Vector2(6.158, -1873.187), Vector2i(3, -35), 34.0],
	"e1": [Vector2(556.158, 1.813), Vector2i(14, 3), 34.0],
	"e2": [Vector2(981.158, 1.813), Vector2i(22, 3), 34.0],
	"e3": [Vector2(1356.158, 1.813), Vector2i(30, 3), 34.0],
	"e4": [Vector2(1881.158, 1.813), Vector2i(40, 3), 34.0],
	"s1": [Vector2(6.158, 551.813), Vector2i(3, 14), 34.0],
	"s2": [Vector2(6.158, 976.813), Vector2i(3, 22), 34.0],
	"s3": [Vector2(6.158, 1351.813), Vector2i(3, 30), 34.0],
	"s4": [Vector2(6.158, 1876.813), Vector2i(3, 40), 34.0],
	"w1": [Vector2(-543.842, 1.813), Vector2i(-8, 3), 34.0],
	"w2": [Vector2(-968.842, 1.813), Vector2i(-17, 3), 34.0],
	"w3": [Vector2(-1343.842, 1.813), Vector2i(-24, 3), 34.0],
	"w4": [Vector2(-1868.842, 1.813), Vector2i(-35, 3), 34.0],
	"ne1": [Vector2(518.81, -510.839), Vector2i(13, -8), 34.0],
	"ne2": [Vector2(960.752, -952.781), Vector2i(22, -17), 34.0],
	"ne3": [Vector2(1331.983, -1324.012), Vector2i(29, -24), 34.0],
	"se1": [Vector2(518.81, 514.465), Vector2i(13, 13), 34.0],
	"se2": [Vector2(960.752, 956.407), Vector2i(22, 22), 34.0],
	"se3": [Vector2(1331.983, 1327.638), Vector2i(29, 29), 34.0],
	"sw1": [Vector2(-506.494, 514.465), Vector2i(-8, 13), 34.0],
	"sw2": [Vector2(-948.436, 956.407), Vector2i(-16, 22), 34.0],
	"sw3": [Vector2(-1319.667, 1327.638), Vector2i(-24, 29), 34.0],
	"nw1": [Vector2(-506.494, -510.839), Vector2i(-8, -8), 34.0],
	"nw2": [Vector2(-948.436, -952.781), Vector2i(-16, -17), 34.0],
	"nw3": [Vector2(-1319.667, -1324.012), Vector2i(-24, -24), 34.0],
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

func _projection(sea: Vector2, code: String, cell: Vector2i, _expected: Vector2) -> void:
	var route := _resolve(sea)
	if not check(route.get("source", "") == "offshore_" + code, code + " source at " + str(sea)): return
	check(route.get("cell") == cell, code + " signed cell at " + str(sea))
	if not check(route.get("point") is Vector2 and route.get("bounds") is Rect2, code + " entry shape"): return
	var point: Vector2 = route.point
	var bounds: Rect2 = route.bounds
	check(bounds.has_point(point), code + " entry inside its search bounds")
	check(Grid.resolve(Vector3(sea.x, -80.0, sea.y)) == route, code + " ignores height")

func _edges() -> void:
	# Cell ownership: chart cell decides region; block samples cover seams and radius boundaries.
	var axis_samples := [
		[Vector2(25, -475), "n1"], [Vector2(25, -775), "n1"], [Vector2(25, -925), "n2"],
		[Vector2(25, -1225), "n3"], [Vector2(25, -1600), "n4"], [Vector2(25, -1840), "n4"],
		[Vector2(575, 25), "e1"], [Vector2(925, 25), "e2"], [Vector2(1325, 25), "e3"],
		[Vector2(1575, 25), "e4"], [Vector2(1875, 25), "e4"],
		[Vector2(-575, 25), "w1"], [Vector2(-925, 25), "w2"], [Vector2(-1325, 25), "w3"],
		[Vector2(-1575, 25), "w4"], [Vector2(-1875, 25), "w4"],
		[Vector2(25, 575), "s1"], [Vector2(25, 925), "s2"], [Vector2(25, 1325), "s3"],
		[Vector2(25, 1575), "s4"], [Vector2(25, 1875), "s4"]]
	for row in axis_samples:
		_expect(row[0], row[1], "band cell")
	# Six diagonal bands of three segments each.
	for row in [[Vector2(375, -375), "ne1"], [Vector2(825, -825), "ne2"], [Vector2(1325, -1325), "ne3"],
			[Vector2(375, 375), "se1"], [Vector2(825, 825), "se2"], [Vector2(1325, 1325), "se3"],
			[Vector2(-375, 375), "sw1"], [Vector2(-825, 825), "sw2"], [Vector2(-1325, 1325), "sw3"],
			[Vector2(-375, -375), "nw1"], [Vector2(-825, -825), "nw2"], [Vector2(-1325, -1325), "nw3"]]:
		_expect(row[0], row[1], "diagonal band cell")
	# Chart boundary: a cell whose nearest corner is beyond 2200 m is out; inside boundary remains.
	_expect(Vector2(25, -2075), "n4", "outer edge cell")
	_expect(Vector2(25, -2275), "", "beyond chart")
	# Cell center determines sector ownership; within-cell point keeps relative entry projection.
	var sea := Vector2(25, -475)
	var route := _resolve(sea)
	var cell := Grid.chart_cell(sea)
	check(route.get("source", "") == "offshore_n1", "n1 source at cell")
	check(route.get("cell") == cell, "signed cell at sample")
	check(route.get("bounds") is Rect2 and route.get("bounds") == Grid.ENTRY, "entry bounds")
	var point: Vector2 = route.get("point", Vector2.INF)
	check(Grid.ENTRY.has_point(point), "entry point inside window")
	check(Grid.resolve(Vector3(sea.x, -80.0, sea.y)) == route, "ignores height")
	for degrees in [-0.001, 0.0, 0.001]:
		_expect(Vector2(6.158 + sin(deg_to_rad(degrees)) * 1875.0, 1.813 - cos(deg_to_rad(degrees)) * 1875.0), "n4", "north wrap")
	for invalid in [Vector3(INF, 0, 0), Vector3(0, NAN, 0), Vector3(0, 0, -INF)]:
		check(Grid.resolve(invalid).is_empty(), "non-finite point rejected")

func _home() -> void:
	var home := Catalog.get_map("home_seabed")
	check(home.get("map_id") == "dive_home_seabed" and home.get("world_aligned", false)
		and home.get("scene_path") == "res://scenes/underwater/sunroom_region.tscn", "original home entry")
	for x in range(6):
		for z in range(6):
			var cell := Vector2i(x, z)
			var rect := Rect2(Vector2(cell - Vector2i(3, 3)) * 50.0, Vector2(50, 50))
			for offset in [Vector2.ZERO, Vector2(25, 25), Vector2(49.99, 49.99)]:
				var point := rect.position + Vector2(offset)
				var route := _resolve(point)
				check(route.get("source") == "home_seabed" and route.get("cell") == cell
					and route.get("point") == point and route.get("bounds") == rect, "home XZ at " + str(point))
	for point in [Vector2(-175, 25), Vector2(175, 25), Vector2(25, 175), Vector2(25, -175),
			Vector2(-210, -140), Vector2(220, 130)]:
		var r := _resolve(point)
		check(r.get("source", "") == "home_seabed" and r.get("point") == point, "inside 600m diameter home circle " + str(point))
	# Beyond 300 m radius (diameter 600 m) transitions directly to each direction's first band.
	_expect(Vector2(335, 25), "e1", "east beyond 300m home radius")
	_expect(Vector2(-325, 25), "w1", "west beyond 300m home radius")
	_expect(Vector2(25, 335), "s1", "south beyond 300m home radius")
	_expect(Vector2(25, -325), "n1", "north beyond 300m home radius")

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
	check(ids.size() == STATIONS.size() and not ids.has("home_seabed"), "28 offshore sources plus home")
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
