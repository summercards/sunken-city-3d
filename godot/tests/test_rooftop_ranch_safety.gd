extends SceneTree

const Ranch := preload("res://scenes/facilities/rooftop_ranch.tscn")
const Motor := preload("res://src/player/character_motor.gd")
const Transfer := preload("res://src/navigation/berth_transfer.gd")
const Layer := Motor.SCENE_GROUND_LAYER
const FLOOR_REPAIRS := [&"west", &"center", &"east", &"greenhouse_floor", &"tower_floor"]
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var ranch := Ranch.instantiate() as Node3D
	# Exercise the formal asset with a rotated/scaled parent; no Main or save fixture.
	ranch.transform = Transform3D(Basis(Vector3.UP, 0.31).scaled(Vector3.ONE * 1.4), Vector3(-15, -79, 6))
	root.add_child(ranch)
	var actor := Motor.new()
	root.add_child(actor)
	actor.set_scene_ground(true)
	actor.set_grounded_motion(true)
	await physics_frame
	await physics_frame

	var models := ranch.get_node("Models") as Node3D
	var holder := ranch.get_node("DamagedRoofSafetyGuards") as Node3D
	var floors := {}
	for tile in models.get_children():
		if not str(tile.get_meta("component_key", "")).begins_with("deck_tile_"):
			continue
		var solid := tile.get_node("Solid") as StaticBody3D
		if solid.collision_layer == 0:
			floors[tile.name] = solid
	_check(floors.size() == 49 and holder.get_child_count() == floors.size(), "one guard per unsupported tile")
	var bodies := ranch.find_children("*", "StaticBody3D", true, false)
	var groups := {}
	for guard: StaticBody3D in holder.get_children():
		# Adjacent guards intentionally overlap. Isolate each body's own edge coverage.
		var excluded: Array[RID] = []
		for body: StaticBody3D in bodies:
			if body != guard:
				excluded.append(body.get_rid())
		_check(floors.has(guard.name) and guard.collision_layer == Layer and guard.collision_mask == 0,
			"actor-only guard for " + str(guard.name))
		var area: StringName = guard.get_meta("repair_area")
		groups[area] = int(groups.get(area, 0)) + 1
		for side in guard.get_children():
			var shape := side as CollisionShape3D
			var outward := shape.position.normalized()
			var tangent := outward.cross(Vector3.UP)
			var size := (shape.shape as BoxShape3D).size
			var extent := absf(size.dot(tangent)) * 0.5
			# Probe each long edge near both joins and the middle, from below the terrace lip.
			for offset: float in [-extent + 0.03, 0.0, extent - 0.03]:
				var local := shape.position + tangent * offset + Vector3.DOWN * 0.65
				var q := PhysicsRayQueryParameters3D.create(guard.to_global(local - outward * 0.18),
					guard.to_global(local + outward * 0.18), Layer, excluded)
				var hit := root.world_3d.direct_space_state.intersect_ray(q)
				_check(hit.get("collider") == guard, "%s edge %s offset %.2f" % [guard.name, side.name, offset])

	var animation := ranch.get_node("BuildingAnimation") as AnimationPlayer
	var berth: Node3D = ranch.landing_point("main")
	var walk: Node3D = berth.ground()
	var center_guard := holder.get_node("Paving_06_02_172") as StaticBody3D
	var center_floor: StaticBody3D = floors[center_guard.name]
	var approach := models.to_global(Vector3(-5.375, 10.23, 5.0))
	var target := models.to_global(Vector3(-5.375, 10.23, 3.435))
	_check(not walk.surface_point(target).is_finite(), "hole is not fake walking surface")
	_check(_collider(actor, approach, target) == center_guard, "real character capsule stops at the hole")
	var central := ranch.get_node("RepairPrompts/center") as Node3D
	_check(central.interact(actor).is_empty() and ranch.repair_progress(&"center") == &"playing",
		"normal repair prompt starts the center repair")
	animation.pause()
	animation.seek(animation.get_animation(&"center").length * 0.5, true, true)
	await physics_frame
	await physics_frame
	_check(center_floor.collision_layer == 0 and _collider(actor, approach, target) == center_guard,
		"capsule still blocked halfway through the clip")
	_finish(animation, &"center")
	await physics_frame
	await physics_frame
	_check(center_floor.collision_layer == Layer and not is_instance_valid(center_guard),
		"real floor replaces its temporary guard at completion")
	_check(_collider(actor, approach, target) == null and _collider(actor, target, approach) == null,
		"real capsule can cross the repaired edge in both directions")
	var supported := Transfer.new().safe_feet(actor, target, 0.12, 0.12)
	_check(supported.is_finite() and walk.surface_point(target).is_finite(), "repaired tile has physical support and a walk surface")
	for area: StringName in FLOOR_REPAIRS:
		var prompt: Node3D = ranch.get_node("RepairPrompts/" + area)
		var safe := Transfer.new().safe_feet(actor, prompt.global_position, 0.25, 0.20)
		_check(safe.is_finite() and not ranch.ground_space.native_route(berth.global_position, prompt.global_position).is_empty(),
			"safe repair access from the dock for " + str(area))
		if area == &"center":
			continue
		var before := holder.get_child_count()
		_check(ranch.play_repair(area), "start " + str(area))
		_finish(animation, area)
		await physics_frame
		await physics_frame
		_check(holder.get_child_count() == before - groups.get(area, 0), "remove only the completed region " + str(area))
	_check(holder.get_child_count() == 0 and floors.values().all(func(body: StaticBody3D) -> bool:
		return body.collision_layer == Layer), "all 49 repaired floors enabled with no stale guards")
	actor.queue_free()
	ranch.queue_free()
	await process_frame
	print("[rooftop-ranch-safety] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _collider(actor: CharacterBody3D, from: Vector3, to: Vector3) -> Object:
	var contact := KinematicCollision3D.new()
	return contact.get_collider() if actor.test_move(Transform3D(Basis.IDENTITY, from), to - from, contact) else null

func _finish(animation: AnimationPlayer, area: StringName) -> void:
	animation.play(area)
	animation.advance(animation.get_animation(area).length + 0.04)

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)
