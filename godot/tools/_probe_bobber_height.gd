extends SceneTree
## 量浮漂 / 落水点 / 鱼影 / 水花到底落在水面的上面还是下面。
##
## 2026-12-11 用户反馈「浮标不要到水下去。应该在水面跟着水面一起动」。
## 怀疑对象：`fishing_rig.surface_height()` 直接返回 `water.sample_surface().x`，
## 而那是**波高位移**（0 附近），不是绝对水高（水面节点 y = WATER_LEVEL = 1.12）。
## 鱼群黑影 `fish_school_visual` 踩过同一个坑并已修（见其 animate() 注释），
## 这里量的是钓鱼这一侧有没有跟着修。
##
## 用法：Godot --headless --path godot --script res://tools/_probe_bobber_height.gd


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var water: MeshInstance3D = main.water_node
	var rig = main.fishing_rig
	print("[bob] 水面节点 y=%.4f  sample_surface().x=%.4f" % [
		water.global_position.y, water.sample_surface(Vector2(0.0, 0.0)).x])
	print("[bob] rig.water 已接线=%s" % str(rig.water != null))
	var probe := Vector2(main.boat.global_position.x + 6.0, main.boat.global_position.z + 6.0)
	var wave: float = water.sample_surface(probe).x
	var absolute := water.global_position.y + wave
	print("[bob] 该点：位移 %.4f / 绝对浪面 %.4f" % [wave, absolute])
	print("[bob] rig.surface_height() = %.4f  ← 与绝对浪面差 %.4f m"
		% [rig.surface_height(probe.x, probe.y), rig.surface_height(probe.x, probe.y) - absolute])

	# 浮漂几何：原点在哪、上下各到哪。
	var top_y := 0.0
	var bottom_y := 0.0
	for child in rig.bobber.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = child
		var aabb := m.get_aabb()
		var y0 := m.position.y + aabb.position.y * m.scale.y
		var y1 := m.position.y + (aabb.position.y + aabb.size.y) * m.scale.y
		top_y = maxf(top_y, y1)
		bottom_y = minf(bottom_y, y0)
		print("[bob]   %s 本地 y %.4f..%.4f" % [String(m.name), y0, y1])
	print("[bob] 浮漂几何：原点下 %.4f m ~ 原点上 %.4f m（漂身 + 漂尾）" % [-bottom_y, top_y])

	# 落水后浮漂实际站在哪。
	var anchor := Vector3(probe.x, rig.surface_height(probe.x, probe.y), probe.y)
	var float_pos: Vector3 = rig.bobber_float_position(anchor, 0.0)
	print("[bob] 落水点 anchor.y=%.4f  浮漂原点 y=%.4f" % [anchor.y, float_pos.y])
	print("[bob] 浮漂漂身最低点 = %.4f  最高点 = %.4f" % [float_pos.y + bottom_y, float_pos.y + top_y])
	print("[bob] 相对**绝对浪面** %.4f：最低点 %+.3f m，最高点 %+.3f m"
		% [absolute, float_pos.y + bottom_y - absolute, float_pos.y + top_y - absolute])
	print("[bob] 相对**水面网格底板**（节点 y %.2f）：最低点 %+.3f m，最高点 %+.3f m"
		% [water.global_position.y, float_pos.y + bottom_y - water.global_position.y,
			float_pos.y + top_y - water.global_position.y])

	# 咬钩下压后还有多少露在上面。
	var bite: Vector3 = rig.bobber_float_position(anchor, 1.0)
	print("[bob] 咬钩 sink=1：最高点相对绝对浪面 %+.3f m" % [bite.y + top_y - absolute])

	main.queue_free()
	await process_frame
	await process_frame
	quit()
