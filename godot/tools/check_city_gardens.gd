extends RefCounted
## Independent world-space canopy audit. X is the maximum horizontal radius
## across LODs and animation, Y the height above the root (metres).
const Seaweed = preload("res://src/diving/seaweed_patch.gd")
const GAP := 1.0
const SIZE := {
	"meadowkelp": Vector2(.56, 1.60), "meadowfan": Vector2(.52, .70), "meadowreef": Vector2(.60, .65),
	"e1_single": Vector2(2.8, 5.3), "e1_double": Vector2(2.8, 6), "e1_peaks": Vector2(3.55, 4.2),
	"shelfrose": Vector2(1.55, 1.8), "branchpeach": Vector2(1.27, 2),
	"deepshelf": Vector2(2.62, 3), "seabloom": Vector2(.77, 1),
	"sunfan": Vector2(1.29, 1.89), "bellsponge": Vector2(1.41, 1.59),
	"shellbank": Vector2(1.08, .23), "meadowgrass": Vector2(.43, .45),
}

class Crown:
	var label: String
	var point: Vector3
	var radius: float
	var top: float

	func _init(tag: String, root: Vector3, size: Vector2) -> void:
		label = tag
		point = root
		radius = size.x
		top = root.y + size.y


static func _cards(patch: Seaweed, grass: Array[Crown]) -> void:
	if patch.kind == Seaweed.Kind.MOSS:
		return
	var height := maxf(patch.height_max, patch.height_min)
	# The shader adds perpendicular waves in world space, with per-plant gain <= 1.28.
	var bend := Vector2(1.2 * patch.sway_amplitude, patch.twist_amplitude).length() * 1.28
	if patch.kind == Seaweed.Kind.KELP:
		bend *= maxf(1, .5 * (patch.height_max + patch.height_min) / Seaweed.SWAY_REFERENCE_HEIGHT)
	var size := Vector2(.5 * height * patch.width_ratio + bend, height)
	for root: Vector3 in patch.statistics().plant_roots:
		grass.append(Crown.new(str(patch.name), root, size))


static func _colony(label: String, pose: Transform3D, grass: Array[Crown], coral: Array[Crown]) -> bool:
	var key := label.to_lower().replace(" ", "")
	if not SIZE.has(key):
		return false
	var size: Vector2 = SIZE[key] * pose.basis.x.length()
	if key in ["meadowgrass", "meadowkelp", "meadowfan"]:
		size.x += {"meadowgrass": .07, "meadowkelp": .37, "meadowfan": .14}[key] # meadow.gdshader bends after applying the instance scale.
		grass.append(Crown.new(label, pose.origin, size))
	else:
		coral.append(Crown.new(label, pose.origin, size))
	return true


static func check(region: Node3D, zone: String, verify: Callable) -> void:
	var grass: Array[Crown] = []
	var coral: Array[Crown] = []
	for group in ["Reef", "OuterReef", "Landmarks"]:
		for part: Node3D in region.get_node(group).get_children():
			var key := part.scene_file_path.get_file().get_basename()
			verify.call(key not in ["garden", "kelp", "meadow"], "no legacy reef mesh " + str(part.name))
			if part.is_visible_in_tree() and SIZE.has(key):
				coral.append(Crown.new(str(part.name), part.global_position, SIZE[key]))

	var reef := region.get_node("HomeReef") as Node3D
	var valid := true
	var colonies := 0
	var submitted := 0
	var headless := DisplayServer.get_name() == "headless"
	for child in reef.get_children():
		if child is Seaweed:
			_cards(child, grass)
		elif child is MultiMeshInstance3D:
			var mm: MultiMesh = child.multimesh
			submitted += mm.instance_count
			if not headless:
				var label := str(child.name).get_slice("_", 1)
				for i in mm.instance_count:
					var pose: Transform3D = child.global_transform * mm.get_instance_transform(i)
					valid = _colony(label, pose, grass, coral) and valid
					colonies += 1
	if headless:
		# The dummy renderer cannot read transforms back. Use the submitted roots.
		var data: Dictionary = reef.get("_placements")
		for pack: Dictionary in data.values():
			for label: String in pack:
				for row: Array in pack[label]:
					var pose := Transform3D(Basis.from_scale(Vector3.ONE * float(row[3])), Vector3(row[0], row[1], row[2]))
					valid = _colony(label, reef.global_transform * pose, grass, coral) and valid
					colonies += 1
	var nearest := INF
	var pair := ""
	var conflicts := 0
	for a in grass:
		for b in coral:
			if a.top < b.point.y - .3 or b.top < a.point.y - .3:
				continue
			var delta := a.point - b.point
			var gap := Vector2(delta.x, delta.z).length() - a.radius - b.radius
			if gap < GAP:
				conflicts += 1
			if gap < nearest:
				nearest = gap
				pair = "%s %s / %s %s" % [a.label, a.point, b.label, b.point]
	var summary := "[%s] garden grass=%d coral=%d colonies=%d/%d gaps<1m=%d closest=%.3fm %s" % [
		zone, grass.size(), coral.size(), colonies, submitted, conflicts, nearest, pair]
	print(summary)
	verify.call(valid and colonies == submitted and colonies > 0 and is_finite(nearest) and conflicts == 0, summary)
