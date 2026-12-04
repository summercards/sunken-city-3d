extends SceneTree

const ShoreDistance = preload("res://src/rendering/shore_distance.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.set_process(false)
	main.set_physics_process(false)
	var facility := main.get_node("World/SeaStructures/tunnel_floor_01") as Node3D
	var geometry: Node3D = main._structure_shore_geometry(facility)
	_check(geometry == facility.get_node("StreetAndRail"), "formal shoreline uses the visible waterline model, not walk areas")
	if geometry != null:
		var atlas = _slice(geometry, main.water_node.global_position.y)
		var live = main.water_node.shoreline
		_check(atlas.segments.size() > 20 and live.segments.has(atlas.segments[0]), "geometry seeds actually reach the live water atlas")
		var false_rail := Rect2(-1.78, -19.59, 3.56, 29.42)
		var phantom := Vector2(facility.global_position.x + false_rail.position.x, facility.global_position.z + false_rail.position.y + 5.0)
		_check(_distance_to_segments(phantom, live.segments) > 1.0, "obsolete unrotated navigation edge has no foam seeds")
		var old := facility.global_transform
		facility.global_transform = Transform3D(Basis(Vector3.UP, 0.72).scaled(Vector3(1.30, 1.0, 1.30)), Vector3(70, 0, -40)) * old
		var moved = _slice(geometry, main.water_node.global_position.y)
		_check(moved.segments.size() == atlas.segments.size(), "reslicing retains the same water-contact topology after a new placement")
		var changed := facility.global_transform * old.affine_inverse()
		var aligned: bool = not moved.segments.is_empty()
		for i in mini(moved.segments.size(), atlas.segments.size()):
			var old_line: Vector4 = atlas.segments[i]
			var new_line: Vector4 = moved.segments[i]
			var a := changed * Vector3(old_line.x, 1.12, old_line.y)
			var b := changed * Vector3(old_line.z, 1.12, old_line.w)
			if Vector2(a.x, a.z).distance_to(Vector2(new_line.x, new_line.y)) > 0.01 or Vector2(b.x, b.z).distance_to(Vector2(new_line.z, new_line.w)) > 0.01:
				aligned = false
				break
		_check(aligned, "shoreline endpoints follow translation, rotation and scale within 1 cm")
		facility.global_transform = old
		if DisplayServer.get_name() != "headless":
			for child in main.get_children():
				if child is CanvasLayer:
					child.visible = false
			main.cam.set_process(false)
			main.cam.suspend_follow()
			main.cam.global_position = facility.to_global(Vector3(24, 20, 29))
			main.cam.look_at(facility.to_global(Vector3(0, 5.7, 3)))
			for i in 10:
				await process_frame
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png("res://outputs/tunnel-shoreline.png") == OK, "captured live water and assembled model")
	current_scene = null
	main.free()
	print("[tunnel-shoreline] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _slice(geometry: Node3D, height: float) -> RefCounted:
	var atlas := ShoreDistance.new()
	atlas.cache_enabled = false
	atlas.rebuild([geometry], height, 96)
	return atlas

func _distance_to_segments(point: Vector2, segments: Array[Vector4]) -> float:
	var distance := INF
	for line: Vector4 in segments:
		var closest := Geometry2D.get_closest_point_to_segment(point, Vector2(line.x, line.y), Vector2(line.z, line.w))
		distance = minf(distance, point.distance_to(closest))
	return distance

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", label)
