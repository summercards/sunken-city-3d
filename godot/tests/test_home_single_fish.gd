extends SceneTree
## 旧入口 visual-home-single-fish 保留。单尾指每条观赏鱼只提交到一档，不是每条路线只有一尾。
func _init() -> void:
	call_deferred("run")

func run() -> void:
	var paths := preload("res://scenes/underwater/sunroom_region/fish_paths.tscn").instantiate()
	root.add_child(paths)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	await process_frame
	var errors := 0
	var samples := 0
	for path in paths.get_children():
		var emitter := path.get_node("Emitter")
		emitter.autonomous = false
		var seen_school := false
		for t in [0.0, 2.0, 3.7, 13.8, 45.0, 120.0]:
			# 非循环路线的整群鱼会在终点淡出，不能当作漏提交。
			var fish: PackedVector3Array = emitter.agent_world_positions(t)
			if fish.size() > emitter.count or (emitter.loop and fish.size() != emitter.count):
				errors += 1
			seen_school = seen_school or fish.size() > 1
			var point: Vector3 = fish[0] if not fish.is_empty() else path.global_position
			for distance in [3.0, 26.0, 140.0]:
				camera.global_position = point + Vector3.BACK * distance
				camera.look_at(point)
				emitter.sample(t)
				var expected := [0, 0, 0]
				for position in fish:
					var d := position.distance_to(camera.global_position)
					expected[0 if d < emitter.near_distance else (1 if d < emitter.mid_distance else 2)] += 1
				for lod in 3:
					var batch := emitter.get_node("FishLod%d" % lod) as MultiMeshInstance3D
					if batch.multimesh.visible_instance_count != expected[lod] or batch.is_visible_in_tree() != (expected[lod] > 0):
						printerr("FAIL %s t=%s distance=%s LOD%d expected=%d" % [path.name, t, distance, lod, expected[lod]])
						errors += 1
				samples += 1
		if not seen_school or emitter.school_size <= 1: errors += 1
	if paths.get_child_count()!=46: errors += 1
	print("[home-single-fish] %d routes, %d samples, %d failures" % [paths.get_child_count(),samples,errors])
	quit(1 if errors else 0)
