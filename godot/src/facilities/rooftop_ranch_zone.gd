@tool
extends "res://src/world/zone_scene.gd"

signal repair_finished(area: StringName)

const LAYOUT := preload("res://scenes/components/facilities/rooftop_ranch/v012/repair_layout.json")
const ConstructionAnimation := preload("res://src/building/construction_animation.gd")
# The v012 rectangular rails would seal the v016 promenade. The five
# tracks that straightened damaged sections have no remaining targets.
const RETIRED_RAILS := ["Rail_Section_009_090", "Rail_Section_011_094", "Rail_Section_012_096",
	"Rail_Section_014_100", "Rail_Section_015_102"]
const CONSTRUCTION := &"construction"
const ACTOR_SOLID := 8192
const FPS := 30.0
const SAFETY_GUARD_HEIGHT := 1.10
const SAFETY_GUARD_THICKNESS := 0.16
const SAFETY_GUARD_BELOW := 0.40 # Reach the lower side of the raised west terrace.

@onready var _player: AnimationPlayer = $BuildingAnimation
@onready var _ground: Node3D = $WalkAreas/Walk_rooftop_ranch_access
var repair_allowed: Callable
var _done := {}
var _running := &""
var _parts: Dictionary = {}
var _damaged: Dictionary = {}
var _floors: Array[CollisionShape3D] = []
var _guards_by_area: Dictionary = {}

func _ready() -> void:
	if Engine.is_editor_hint():
		super._ready()
		return
	for floor in $Models.find_children("Floor", "CollisionShape3D", true, false):
		if floor.get_meta("walk_surface", false):
			_floors.append(floor)
	_make_safety_guards()
	var library := AnimationLibrary.new()
	for area: String in LAYOUT.data.clips:
		var window: Array = LAYOUT.data.clips[area].frames
		var clip := Animation.new()
		var start := int(window[0]) - 1
		var end := int(window[1])
		clip.length = (end - start) / FPS
		clip.step = 1.0 / FPS
		# A cracked screed conceals the displaced tiles until the upward
		# stroke brings the new surface level. Support remains clip-owned.
		var fracture: Node3D = $Models/RoundHome.fractured_floor(area)
		if fracture != null:
			var remove := _discrete(clip, NodePath(str(get_path_to(fracture)) + ":visible"))
			clip.track_insert_key(remove, 0.0, true)
			clip.track_insert_key(remove, 13.0 / FPS, false)
		var growth := _ruin_growth(area)
		if growth != null:
			var clear := _discrete(clip, NodePath(str(get_path_to(growth)) + ":visible"))
			clip.track_insert_key(clear, 0.0, true)
			clip.track_insert_key(clear, minf(7.0 / FPS, clip.length), false)
		var parts: Array[Node3D] = []
		for part: Dictionary in LAYOUT.data.placements:
			if part.area != area or part.node in RETIRED_RAILS:
				continue
			var node := get_node(NodePath("Models/" + part.node)) as Node3D
			parts.append(node)
			# Store the ruin pose before the original visibility tracks take
			# over. Do not overwrite the grove's missing-brick Visual child.
			if fracture != null and str(part.key).begins_with("deck_"):
				node.hide()
			elif fracture != null and part.key == "rubble":
				# Old freestanding debris is replaced by fragments on the broken face.
				node.get_node("Visual").hide()
			var body := node.get_node_or_null("Solid") as StaticBody3D
			_damaged[node] = {"pose": node.transform, "visible": node.visible,
				"layer": body.collision_layer if body != null else 0}
			if area == CONSTRUCTION:
				_add_construction(clip, node, part.states, start)
				continue
			var reveal := 0.0
			if fracture != null and str(part.key).begins_with("deck_"):
				reveal = 9.0 / FPS
			_add_tracks(clip, node, part.states, start, reveal)
			# Solids on installed pieces join the roof when the clip completes.
			# Clearing debris leaves its own solid in place until it disappears.
			if not part.states.back()[4]:
				var solid := node.get_node_or_null("Solid") as StaticBody3D
				if solid != null:
					var track := _discrete(clip, NodePath(str(get_path_to(solid)) + ":collision_layer"))
					clip.track_insert_key(track, 0.0, solid.collision_layer)
					clip.track_insert_key(track, (int(part.states.back()[0]) - start) / FPS, 0)
		_parts[area] = parts
		library.add_animation(StringName(area), clip)
	_player.add_animation_library(&"", library)
	_player.animation_finished.connect(_finish_repair)
	_update_walk_surface()
	super._ready()

func can_repair(area: StringName) -> bool:
	if _running != &"" or _done.has(area) or not _player.has_animation(area):
		return false
	if repair_allowed.is_valid() and not repair_allowed.call():
		return false
	return area != CONSTRUCTION or _done.size() == LAYOUT.data.clips.size() - 1

func repairing() -> bool:
	return _running != &""

func play_repair(area: StringName) -> bool:
	if not can_repair(area):
		return false
	_running = area
	_player.play(area)
	_player.advance(0.0)
	return true

func repair_progress(area: StringName) -> StringName:
	if _done.has(area):
		return &"complete"
	return &"playing" if area == _running else &"ready"

## Reproject an already validated save, including a slot switch during a clip.
## Sample only the end pose, without elapsed playback or repair_finished events.
func restore_repairs(completed: Array) -> void:
	var target := {}
	for area in completed:
		target[StringName(area)] = true
	if _running == &"" and target == _done:
		return
	_player.stop(true)
	_running = &""
	_done = target
	for area: String in _parts:
		if _done.has(area):
			# Use the actual animation mixer for correct nonuniform scale on
			# both rotation tracks (masonry) and scale-only drops (plants).
			_player.assigned_animation = area
			_player.seek(_player.get_animation(area).length, true, true)
			_player.stop(true)
			_settle_area(area)
			continue
		var growth := _ruin_growth(area)
		if growth != null:
			growth.show()
		for node: Node3D in _parts[area]:
			var original: Dictionary = _damaged[node]
			node.transform = original.pose
			node.visible = original.visible
			var body := node.get_node_or_null("Solid") as StaticBody3D
			if body != null:
				body.collision_layer = original.layer
				body.force_update_transform()
	_make_safety_guards()
	_update_walk_surface()
	rebuild_ground(_ground)

func _state_pose(state: Array) -> Transform3D:
	var p: Array = state[1]
	var q: Array = state[2]
	var s: Array = state[3]
	return Transform3D(Basis(Quaternion(q[0], q[1], q[2], q[3]).normalized())
		.scaled_local(Vector3(s[0], s[1], s[2])), Vector3(p[0], p[1], p[2]))

## The v016 roof overlaps the new one, so checking support alone can leave
## a player ashore with the boat eight metres away from the boarding trigger.
## Match the former berth only. A freely sailing boat never enters this branch.
func relocate_v016(data: Dictionary) -> Dictionary:
	if int(data.get("mode", 1)) != 0 or data.get("landing", "main") != "main":
		return data
	var boat: Array = data.get("boat", [])
	var feet: Array = data.get("player", [])
	if boat.size() != 4 or feet.size() != 3:
		return data
	var park := landing_point("main").get_node("BoatPark") as Marker3D
	var shift := global_position - Vector3(-76.98195, -79.10853, 6.712494)
	var previous := park.global_position - shift
	if Vector2(boat[0], boat[2]).distance_to(Vector2(previous.x, previous.z)) > 0.05:
		return data
	var moved := data.duplicate()
	moved.boat = [park.global_position.x, boat[1], park.global_position.z, park.global_rotation.y]
	moved.player = [feet[0] + shift.x, feet[1] + shift.y, feet[2] + shift.z]
	return moved

## Snapshot validation precedes restoration. Test only the candidate's settled
## deck triangles; the actor capsule is checked again after applying the save.
func supports_saved(point: Vector3, completed: Array) -> bool:
	if not point.is_finite() or completed.is_empty():
		return false
	var above := point + Vector3.UP * 0.45
	var below := point - Vector3.UP * 0.45
	for part: Dictionary in LAYOUT.data.placements:
		if part.area not in completed or not str(part.key).begins_with("deck_tile_"):
			continue
		var settled: Array = part.states.back()
		if not settled[4]:
			continue
		var floor := $Models.get_node(NodePath(str(part.node) + "/Solid/Floor")) as CollisionShape3D
		var solid := floor.get_parent() as StaticBody3D
		var pose: Transform3D = $Models.global_transform * _state_pose(settled) * solid.transform * floor.transform
		var faces := (floor.shape as ConcavePolygonShape3D).get_faces()
		for i in range(0, faces.size(), 3):
			var a := pose * faces[i]
			var b := pose * faces[i + 1]
			var c := pose * faces[i + 2]
			if absf((b - a).cross(c - a).normalized().y) < 0.94:
				continue
			if Geometry3D.segment_intersects_triangle(above, below, a, b, c) != null:
				return true
	return false

func restored_footing(saved_point: Vector3, actor: CharacterBody3D) -> Vector3:
	var transfer := preload("res://src/navigation/berth_transfer.gd").new()
	var footing := transfer.safe_feet(actor, saved_point, 0.45, 0.45)
	if footing.is_finite():
		return footing
	var berth := landing_point("main")
	var shifted := saved_point + Vector3.DOWN * float(get_meta("lowered_m", 0.0))
	if _ground.contains_position(shifted, 0.18):
		footing = transfer.safe_feet(actor, shifted, 0.13, 0.13)
		if footing.is_finite() and not ground_space.native_route(footing, berth.global_position).is_empty():
			return footing
	return transfer.safe_feet(actor, berth.global_position, 0.25, 0.25)

func _ruin_growth(area: StringName) -> Node3D:
	return get_node_or_null(NodePath("Models/RuinVegetation/Regions/" + area)) as Node3D

## Damaged roof tiles are visible but have no floor collider until repaired. Keep a
## low-profile perimeter guard at their authored final footprint so the capsule
## cannot step into the missing tile and fall through the roof. The guard is
## removed only when that tile's repair clip finishes; it never fills the hole or
## changes the authored walk surface.
func _make_safety_guards() -> void:
	var holder := get_node_or_null("DamagedRoofSafetyGuards") as Node3D
	if holder == null:
		holder = Node3D.new()
		holder.name = "DamagedRoofSafetyGuards"
		# Use Models coordinates without putting the guards in the water-blocker scan.
		holder.transform = $Models.transform
		add_child(holder)
	for part: Dictionary in LAYOUT.data.placements:
		var settled: Array = part.states.back()
		if not str(part.key).begins_with("deck_tile_") or not settled[4]:
			continue
		if holder.has_node(NodePath(part.node)):
			continue
		var floor := $Models.get_node(NodePath(str(part.node) + "/Solid/Floor")) as CollisionShape3D
		var solid := floor.get_parent() as StaticBody3D
		if solid.collision_layer != 0:
			continue
		var pose := _state_pose(settled) * solid.transform * floor.transform
		var faces := (floor.shape as ConcavePolygonShape3D).get_faces()
		var bounds := AABB(pose * faces[0], Vector3.ZERO)
		for vertex in faces:
			bounds = bounds.expand(pose * vertex)
		var guard := StaticBody3D.new()
		guard.name = str(part.node)
		guard.collision_layer = ACTOR_SOLID
		guard.collision_mask = 0
		guard.set_meta("repair_area", StringName(part.area))
		guard.position = bounds.get_center()
		guard.position.y += (SAFETY_GUARD_HEIGHT - SAFETY_GUARD_BELOW) * 0.5
		holder.add_child(guard)
		var thickness := SAFETY_GUARD_THICKNESS
		var height := SAFETY_GUARD_HEIGHT + SAFETY_GUARD_BELOW
		var along_x := Vector3(bounds.size.x + thickness, height, thickness)
		var along_z := Vector3(thickness, height, bounds.size.z)
		_add_guard_shape(guard, "PositiveZ", along_x, Vector3.BACK * bounds.size.z * 0.5)
		_add_guard_shape(guard, "NegativeZ", along_x, Vector3.FORWARD * bounds.size.z * 0.5)
		_add_guard_shape(guard, "PositiveX", along_z, Vector3.RIGHT * bounds.size.x * 0.5)
		_add_guard_shape(guard, "NegativeX", along_z, Vector3.LEFT * bounds.size.x * 0.5)
		var area := StringName(part.area)
		if not _guards_by_area.has(area):
			_guards_by_area[area] = []
		_guards_by_area[area].append(guard)

func _add_guard_shape(body: StaticBody3D, name: String, size: Vector3, offset: Vector3) -> void:
	var shape_node := CollisionShape3D.new()
	shape_node.name = name
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	shape_node.position = offset
	body.add_child(shape_node)

func _disable_safety_guards(area: StringName) -> void:
	for guard: StaticBody3D in _guards_by_area.get(area, []):
		guard.collision_layer = 0
		guard.get_parent().remove_child(guard)
		guard.queue_free()
	_guards_by_area.erase(area)

func _add_construction(clip: Animation, node: Node3D, states: Array, start: int) -> void:
	var first: Array = states.front()
	var final: Array = states.back()
	var path := get_path_to(node)
	var reveal := _discrete(clip, NodePath(str(path) + ":visible"))
	clip.track_insert_key(reveal, 0.0, false)
	for state: Array in states:
		if state[4]:
			var time := (int(state[0]) - start) / FPS
			var target := Vector3(final[1][0], final[1][1], final[1][2])
			var scale := Vector3(final[3][0], final[3][1], final[3][2])
			var height := float(first[1][1]) - target.y
			ConstructionAnimation.add_drop_tracks(clip, path, time, target, scale, height)
			clip.track_insert_key(reveal, time, true)
			break

func _settle_area(area: StringName) -> void:
	var growth := _ruin_growth(area)
	if growth != null:
		growth.hide()
	for node: Node3D in _parts[area]:
		var solid := node.get_node_or_null("Solid") as StaticBody3D
		if solid != null:
			solid.collision_layer = ACTOR_SOLID if node.visible else 0
			# The next snapshot owner checks the player capsule in this same frame.
			solid.force_update_transform()
	_disable_safety_guards(area)

func _finish_repair(area: StringName) -> void:
	if area != _running:
		return
	_settle_area(area)
	_done[area] = true
	_update_walk_surface()
	rebuild_ground(_ground)
	_running = &""
	repair_finished.emit(area)

func _update_walk_surface() -> void:
	$Models/RoundHome.restore_shell(_done)
	var faces := PackedVector3Array()
	for floor in _floors:
		var body := floor.get_parent() as StaticBody3D
		if body.collision_layer != ACTOR_SOLID:
			continue
		var placement := body.get_parent() as Node3D
		# Keep navigation outside the standing house. Its open doorway and
		# walls are still available to the player through physical movement.
		var p := placement.position
		if str(placement.get_meta("component_key", "")).begins_with("deck_tile_") \
				and p.x < -7.0 and p.z < 0.1:
			continue
		var pose := _ground.global_transform.affine_inverse() * floor.global_transform
		var surface: PackedVector3Array = floor.get_meta("walk_faces") if floor.has_meta("walk_faces") \
				else (floor.shape as ConcavePolygonShape3D).get_faces()
		faces.append_array(pose * surface)
	_ground.surface_triangles = faces

func _add_tracks(clip: Animation, node: Node3D, states: Array, start: int, reveal: float) -> void:
	var path := str(get_path_to(node))
	var movement := clip.add_track(Animation.TYPE_POSITION_3D)
	var rotation := clip.add_track(Animation.TYPE_ROTATION_3D)
	var sizing := clip.add_track(Animation.TYPE_SCALE_3D)
	clip.track_set_path(movement, NodePath(path))
	clip.track_set_path(rotation, NodePath(path))
	clip.track_set_path(sizing, NodePath(path))
	var visibility := _discrete(clip, NodePath(path + ":visible"))
	var previous: Array = []
	for state: Array in states:
		var frame := int(state[0])
		if not previous.is_empty() and int(previous[0]) < frame - 1:
			_transform_keys(clip, movement, rotation, sizing, maxf((frame - 1 - start) / FPS, 0.0), previous)
		var time := maxf((frame - start) / FPS, 0.0)
		_transform_keys(clip, movement, rotation, sizing, time, state)
		if previous.is_empty() or state[4] != previous[4]:
			if previous.is_empty() and reveal > 0.0:
				clip.track_insert_key(visibility, 0.0, false)
			clip.track_insert_key(visibility, maxf(time, reveal), state[4])
		previous = state

func _discrete(clip: Animation, path: NodePath) -> int:
	var track := clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(track, path)
	clip.value_track_set_update_mode(track, Animation.UPDATE_DISCRETE)
	return track

func _transform_keys(clip: Animation, movement: int, rotation: int, sizing: int, time: float, state: Array) -> void:
	var p: Array = state[1]
	var q: Array = state[2]
	var s: Array = state[3]
	clip.position_track_insert_key(movement, time, Vector3(p[0], p[1], p[2]))
	clip.rotation_track_insert_key(rotation, time, Quaternion(q[0], q[1], q[2], q[3]).normalized())
	clip.scale_track_insert_key(sizing, time, Vector3(s[0], s[1], s[2]))
