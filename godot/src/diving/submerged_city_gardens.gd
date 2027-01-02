extends "res://src/diving/outer_reef_landscape.gd"
## Use the home's living assets. Only the planting sites belong to each city.
## All authored Y values are metres above the local seabed, as in the route.
const Seaweed = preload("res://src/diving/seaweed_patch.gd")

# The home's baked sand mask is in a different world coordinate system.
# Use the city's existing collision surfaces and preserve the swimming lane.
class CityPatch extends "res://src/diving/seaweed_patch.gd":
	var route: PackedVector2Array
	var floor_body: StaticBody3D

	func _apply_tint() -> void:
		super._apply_tint()
		if _material != null:
			_material.set_shader_parameter("coastal_wash", .74 if kind == Kind.RIBBON else .58)

	func _load_sand_mask() -> void:
		pass

	func _ground_at(space: PhysicsDirectSpaceState3D, point: Vector3, reach_up: float, reach_down: float) -> Dictionary:
		var hit := super._ground_at(space, point, reach_up, reach_down)
		if hit.is_empty() or (floor_body != null and hit.collider != floor_body):
			return {}
		var here := Vector2(point.x, point.z)
		var clear := 4.0 if kind == Kind.KELP else 1.6
		return hit if clear_of_route(here, route, clear) else {}

	static func clear_of_route(point: Vector2, route: PackedVector2Array, clearance: float) -> bool:
		for i in range(1, route.size()):
			var a := route[i-1]
			var b := route[i]
			if point.distance_to(a if a == b else Geometry2D.get_closest_point_to_segment(point, a, b)) < clearance:
				return false
		return true


# Forest sites are on sand. Raised beds and quays have a specific elevation.
# Keep the three stone plaques, library return, acoustic pipes and ferry visible.
const SITES := {
	"w1": {
		"groves":[Vector2(-19,52),Vector2(-10,52),Vector2(13,47),Vector2(18,53)],
		"grass":[Vector3(-25,2.1,9),Vector3(-14,2.1,-26.4),Vector3(-10,2.1,-26.4),
			Vector3(16,2.1,-6),Vector3(16,2.1,4)],
		"coral":[Vector3(-25,2.1,-21),Vector3(0,2.1,9),Vector3(17,2.1,-16.5)],
		"ledges":[["w1_gallery_001",Vector3(-18,1.06,-32.5)],["w1_gallery_001",Vector3(14,1.06,-32.4)]],
		"views":[[[-12,7.7,17],[-24,4.5,7]],[[1,12,74],[-2,10,12]]],
	},
	"s1": {
		"groves":[Vector2(-14,47),Vector2(19,47),Vector2(29,49),Vector2(34,45)],
		"grass":[Vector3(-21,.48,4),Vector3(-19,.48,5.4),Vector3(-35,.48,9),Vector3(-19,.48,34)],
		"coral":[Vector3(-41,.48,6),Vector3(-31,.48,4),Vector3(-15,.48,12)],
		"ledges":[["s1_library_001",Vector3(-45.6,.48,4.4)],["s1_library_001",Vector3(-24,.48,3.8)]],
		"views":[[[-28,4.3,10],[-27,2.1,1]],[[7,16,68],[12,12,6]]],
	},
	"e1": {
		"groves":[Vector2(-27,45),Vector2(-23,52),Vector2(25,30),Vector2(26,37),Vector2(27,-12)],
		"grass":[Vector3(6.12,.18,9.2),Vector3(6.2,.18,17),Vector3(-6.3,.18,14)],
		"coral":[Vector3(-9.45,.34,-17),Vector3(-9.45,.34,39),Vector3(9.45,.34,-10)],
		"ledges":[["e1_lab_001",Vector3(-27.8,5.285,-31.27)],["e1_lab_002",Vector3(30.1,5.285,-31.38)]],
		"views":[[[1,3.5,15],[-5,2.0,0]],[[1,13,59],[7,9,14]]],
	},
	"n1": {
		"groves":[Vector2(17,22),Vector2(14,30),Vector2(25,31),Vector2(30,-8),Vector2(29,-32),Vector2(27,-44)],
		"grass":[Vector3(1,6.3,24),Vector3(39,6.3,-5),Vector3(2,6.3,-30),
			Vector3(3,6.3,3),Vector3(3,6.3,12)],
		"coral":[Vector3(39,6.3,-19),Vector3(39,6.3,13),Vector3(2,6.3,-7)],
		"ledges":[["n1_terminal_001",Vector3(-12,18.39,-3.1)],["n1_hangar_001",Vector3(-74,18.02,52.6)]],
		"views":[[[11,10,16],[2,7,6]],[[8,15,50],[5,10,-8]]],
	}
}

var review_views: Array
var _route := PackedVector2Array()
var _depth: float
var _random := RandomNumberGenerator.new()
var supported_beds := 0
var _placements := {"lagoon_reef":{}, "tidepool":{}, "meadow":{}}


func _ready() -> void:
	var city := get_parent()
	var zone := str(city.get("map_id")).trim_prefix("dive_offshore_")
	var sites: Dictionary = SITES[zone]
	review_views = sites.views
	_random.seed = hash(zone)
	_depth = float(city.get_meta("review").depth)
	for point: Array in city.get_meta("review").route:
		_route.append(Vector2(point[0], point[2]))
	# One use per bed. Leave the bare deck between beds visible.
	for point: Vector2 in sites.groves:
		var bed := Vector3(point.x, 0, point.y)
		_patch("Canopy", bed, Seaweed.Kind.KELP, 4.8, 5 + get_child_count() % 3, 20, 32)
		_patch("Skirt", bed, Seaweed.Kind.RIBBON, 5.8, 34, 1.2, 3.2)
	for bed: Vector3 in sites.grass:
		_patch("Fringe", bed, Seaweed.Kind.RIBBON, 1.43, _random.randi_range(12,16), .58, 1.78)
	# Anchor to a named slab. Broad facade rays also hit glass and trim.
	for ledge: Array in sites.ledges:
		var slab := city.get_node_or_null("Landmarks/%s/Structure" % ledge[0]) as StaticBody3D
		if slab != null:
			_patch("Ledge", ledge[1], Seaweed.Kind.RIBBON, .92, 12, .46, 1.48, slab)
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	for bed: Vector3 in sites.grass:
		# A low edge of blades. No fans, sponges or coral in a grass bed.
		var offset := _random.randf_range(0, TAU)
		for i in 17:
			var yaw := offset + i*2.4 + _random.randf_range(-.2,.2)
			var spread := sqrt((i+.5)/17.0)
			var p := bed + Vector3(cos(yaw)*1.66,0,sin(yaw)*1.32)*spread
			_plant(space, p, "meadow", "MeadowGrass", _random.randf_range(1.15,1.64)-spread*.24)
	for bed: Vector3 in sites.coral:
		# One main silhouette, a smaller off-centre accent and a low shell.
		var angle := _random.randf_range(0, TAU)
		var direction := Vector3.RIGHT.rotated(Vector3.UP, angle)
		var hero: String = ["ShelfRose","BranchPeach"][_random.randi_range(0,1)]
		_plant(space, bed, "lagoon_reef", hero, _random.randf_range(.86,1.04))
		var accent := "SunFan" if _random.randf() < .5 else "BellSponge"
		_plant(space, bed + direction*1.46, "tidepool", accent, .68)
		_plant(space, bed - direction.rotated(Vector3.UP, .69)*1.34, "lagoon_reef", "SeaBloom", .78)
		_plant(space, bed + direction.rotated(Vector3.UP, 1.25)*1.55, "tidepool", "ShellBank", .66)
	# Low meadow at the roots, using the same home MultiMesh batch. Keep
	# this pass last so its random rotations cannot move any other gardens.
	for ledge: Array in sites.ledges:
		var slab := city.get_node_or_null("Landmarks/%s/Structure" % ledge[0]) as StaticBody3D
		if slab == null:
			continue
		for i in 11:
			var angle := i * 2.4
			var spread := sqrt((i + .5) / 11.0)
			var p: Vector3 = ledge[1] + Vector3(1.18*cos(angle), 0, .62*sin(angle))*spread
			_plant(space, p, "meadow", "MeadowGrass", 1.28 - .5*spread, slab)
	_seed_existing_beds(space, city)
	populate(_placements)
	_meadow_material.set_shader_parameter("coastal_wash", .62)


func _patch(label: String, site: Vector3, form: int, reach: float, amount: int, low: float, high: float, support: StaticBody3D = null) -> void:
	var patch := CityPatch.new()
	patch.name = "%s_%02d" % [label, get_child_count()]
	patch.route = _route
	patch.position = site + Vector3.UP * (0.4-_depth)
	patch.kind = form
	patch.floor_body = support
	patch.seed_value = _random.randi_range(1, 999999)
	patch.radius = reach
	patch.count = amount
	patch.height_min = low
	patch.height_max = high
	patch.sand_only = false
	patch.require_same_level = true
	patch.level_tolerance = .14
	patch.probe_up = .8
	patch.probe_down = 1.5
	patch.headroom = high+.4
	if site.y == 0.0 and support == null:
		patch.floor_body = get_parent().get_node("Floor")
	if form == Seaweed.Kind.KELP:
		patch.min_spacing = 2.7
		patch.forms = PackedInt32Array([0,1,2])
		patch.width_ratio = .13
		patch.mid_distance = 125.0
	elif form == Seaweed.Kind.RIBBON:
		patch.min_spacing = .38 if support != null else .57
		if support != null:
			patch.width_ratio = .48
	add_child(patch)


func _plant(space: PhysicsDirectSpaceState3D, site: Vector3, group: String, species: String, size: float, support: StaticBody3D = null, yaw: float = NAN) -> bool:
	var centre := site - Vector3.UP*_depth
	var ray := PhysicsRayQueryParameters3D.create(centre + Vector3.UP*.55, centre - Vector3.UP*.55, 1)
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < .92 or absf(hit.position.y-centre.y) > .19:
		return false
	if support != null and hit.collider != support:
		return false
	if not CityPatch.clear_of_route(Vector2(site.x,site.z), _route, 2.5):
		return false
	var height: float = {"MeadowKelp":1.6, "MeadowFan":.70, "MeadowGrass":.45,
		"MeadowReef":.65, "BranchPeach":2.0, "DeepShelf":3.0, "SunFan":1.89}.get(species, 0.0)
	if height > 0.0:
		var above := PhysicsRayQueryParameters3D.create(hit.position + Vector3.UP * .06,
			hit.position + Vector3.UP * height * size, 1)
		if not space.intersect_ray(above).is_empty():
			return false
	var entries: Dictionary = _placements[group]
	if not entries.has(species):
		entries[species] = []
	entries[species].append([centre.x,hit.position.y-.035,centre.z,size,yaw if is_finite(yaw) else _random.randf_range(0,TAU)])
	return true


# Preserve editor positions, including elevated beds. Reject missing support
# instead of dropping a rooftop colony all the way down to the sea floor.
func _seed_existing_beds(space: PhysicsDirectSpaceState3D, city: Node) -> void:
	supported_beds = 0
	var sites := 0
	for group in ["Reef", "OuterReef"]:
		for marker in city.get_node(group).get_children():
			if not marker.has_meta("habitat") or not marker.is_visible_in_tree():
				continue
			sites += 1
			var pose: Transform3D = global_transform.affine_inverse() * marker.global_transform
			var bed := pose.origin + Vector3.UP * (_depth + .08)
			var yaw := pose.basis.get_euler().y
			# A fixed seed per site keeps neighbours intact when a bed is removed.
			_random.seed = hash([group, marker.name])
			var size := _random.randf_range(.86, 1.0)
			match marker.get_meta("habitat"):
				"garden":
					var crown := "DeepShelf" if _random.randf() < .45 else "BranchPeach"
					if _plant(space, bed, "lagoon_reef", crown, size, null, yaw):
						supported_beds += 1
						var side := pose.basis.x * (2.32 if crown == "DeepShelf" else 1.54)
						_plant(space, bed + side, "tidepool", "SunFan", .56)
						_plant(space, bed - side, "meadow", "MeadowReef", .92)
				"kelp", "meadow":
					var tall: bool = marker.get_meta("habitat") == "kelp"
					if _plant(space, bed, "meadow", "MeadowKelp" if tall else "MeadowFan",
							size * (3.84 if tall else 2.37), null, yaw):
						supported_beds += 1
						if _random.randf() < .43:
							continue
						var side := pose.basis.x * (1.88 if tall else 1.06)
						_plant(space, bed + side, "meadow", "MeadowGrass", size * 1.67)
						if _random.randf() < .48:
							_plant(space, bed - side, "meadow", "MeadowKelp", size * (2.1 if tall else 1.23))
	print("[city beds] supported=", supported_beds, "/", sites)
