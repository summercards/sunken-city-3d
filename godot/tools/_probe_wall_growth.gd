extends SceneTree
## 实测：墙面草的**实际生长方向**，以及 `wall_lean` 对「读成躺在平台上」的影响。
##
## 起因：修掉相切贴墙球后 6 丛全部种满（314 株、穿模 0、像素差 126366），
## 但实拍（`tools/_probe_wall_visible.gd` 的 WallNorthHigh）底部那排草仍然读成
## **躺在平台上** —— 而探针证明这些株位的命中面倾角全部 ≥ 45°，没有一株打在朝上的面上。
##
## ⚠️ 结论先行：读成「躺在平台上」的不是命中面，是**生长方向**。
## `up_dir = UP.lerp(outward, wall_lean)`，wall_lean = 0.55 时纯竖直墙上的
## 仰角只有 atan(0.45 / 0.55) ≈ 39° —— 草比墙还「横」，贴着墙根看就是躺在地上。
## 所以验收必须量**实例基的 Y 轴**（种植器现在记在 `plant_up_dirs` 里），不是命中面法线。
##
## 这支探针做两件事：
##   1. 逐丛打印生长方向仰角分布（< 45° 算「偏横」），以及株位脚下最近朝上面的距离；
##   2. 对 `wall_lean` 做 A/B 实拍（同一机位、同一丛），直接看哪一档读成「从墙里探出来」。
##
## 用法：Godot --path godot --resolution 1600x900 --script res://tools/_probe_wall_growth.gd -- --skip-title
## ⚠️ 不能带 --headless：要抓图。

const PATH := "res://scenes/underwater/sunroom_region.tscn"
const OUT := "res://outputs/_probe_wall_growth"
## A/B 的 wall_lean 档位。第一档是布置值（seaweed_layout.tscn 里写的是 0.35）。
const LEANS: Array[float] = [0.55, 0.35, 0.18]
## 仰角低于它算「偏横」（度）。45° 以上才读成「往上长」。
const FLAT_ELEVATION := 45.0

var _space: PhysicsDirectSpaceState3D


func _init() -> void:
	call_deferred("run")


func _ground_below(point: Vector3, reach: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(point, point - Vector3(0.0, reach, 0.0), 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hit := _space.intersect_ray(query)
	if hit.is_empty():
		return {}
	if (hit["normal"] as Vector3).y < 0.85:
		return {}
	return hit


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 20:
		await physics_frame
		await process_frame

	var layout := scene.get_node_or_null("SeaweedLayout")
	if layout == null:
		printerr("没有 SeaweedLayout")
		quit(1)
		return
	var wall_patches: Array = []
	for patch: Node3D in layout.get_children():
		if bool(patch.get("wall_attach")):
			wall_patches.append(patch)
	_space = scene.get_world_3d().direct_space_state

	var camera: Camera3D = scene.get_node("Camera")
	scene.set_process(false)
	var atmosphere: Node = scene.get_node("Atmosphere")
	atmosphere.set("autonomous", false)
	atmosphere.call("sample", 0.001)
	scene.call("sample_underwater_optical_time", 0.001)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))

	# —— 第一部分：当前布置的生长方向 ——
	print("[wg] —— 生长方向仰角（当前布置值）——")
	for patch: Node3D in wall_patches:
		var stats: Dictionary = patch.statistics()
		var positions: PackedVector3Array = stats["plant_positions"]
		var normals: PackedVector3Array = stats["plant_normals"]
		var ups: PackedVector3Array = stats["plant_up_dirs"]
		if positions.is_empty():
			print("[wg] %-14s 无株位" % patch.name)
			continue
		var flat_count := 0
		var min_elevation := 90.0
		var sum_elevation := 0.0
		var near_ledge := 0
		var min_ledge := INF
		for i in positions.size():
			var elevation := rad_to_deg(asin(clampf(ups[i].y, -1.0, 1.0)))
			min_elevation = minf(min_elevation, elevation)
			sum_elevation += elevation
			if elevation < FLAT_ELEVATION:
				flat_count += 1
			# 株位外侧脚下最近的朝上面：离它很近 = 读成「长在平台上」。
			var below := _ground_below(positions[i] + normals[i] * 0.3, 30.0)
			if not below.is_empty():
				var gap := positions[i].y - (below["position"] as Vector3).y
				min_ledge = minf(min_ledge, gap)
				if gap < 1.2:
					near_ledge += 1
		print("[wg] %-14s 株=%-3d 仰角 最小 %.0f° 平均 %.0f°  偏横(<%.0f°) %d 株  脚下最近朝上面 %.2f m（<1.2 m 的 %d 株）"
			% [patch.name, positions.size(), min_elevation, sum_elevation / float(positions.size()),
			FLAT_ELEVATION, flat_count, min_ledge, near_ledge])

	# —— 第二部分：wall_lean 的 A/B 实拍 ——
	print("[wg] —— wall_lean A/B 实拍 ——")
	for patch: Node3D in wall_patches:
		var base_stats: Dictionary = patch.statistics()
		var positions: PackedVector3Array = base_stats["plant_positions"]
		var normals: PackedVector3Array = base_stats["plant_normals"]
		if positions.is_empty():
			continue
		var centroid := Vector3.ZERO
		var mean_normal := Vector3.ZERO
		for i in positions.size():
			centroid += positions[i]
			mean_normal += normals[i]
		centroid /= float(positions.size())
		mean_normal /= float(positions.size())
		var flat := Vector3(mean_normal.x, 0.0, mean_normal.z)
		if flat.length() < 0.01:
			continue
		flat = flat.normalized()
		var eye := centroid + flat * 7.0 + Vector3(0.0, 1.2, 0.0)
		camera.global_position = eye
		camera.look_at(centroid)
		camera.make_current()
		for lean: float in LEANS:
			patch.set("wall_lean", lean)
			patch.call("rebuild")
			for node in wall_patches:
				(node as Node3D).set_process(true)
			for i in 8:
				await process_frame
			patch.call("_update_lod", true)
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if image != null and not image.is_empty():
				image.save_png(OUT + "/%s_lean%02d.png" % [patch.name, int(round(lean * 100.0))])
			var stats: Dictionary = patch.statistics()
			var ups: PackedVector3Array = stats["plant_up_dirs"]
			var flat_count := 0
			var sum_elevation := 0.0
			for i in ups.size():
				var elevation := rad_to_deg(asin(clampf(ups[i].y, -1.0, 1.0)))
				sum_elevation += elevation
				if elevation < FLAT_ELEVATION:
					flat_count += 1
			print("[wg] %-14s lean=%.2f 株=%-3d 仰角平均 %.0f°  偏横 %d 株"
				% [patch.name, lean, ups.size(), sum_elevation / float(maxi(ups.size(), 1)), flat_count])
		# 恢复布置值，别把场景改脏。
		patch.set("wall_lean", 0.35)
		patch.call("rebuild")
	quit(0)
