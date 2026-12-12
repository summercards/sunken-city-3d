extends SceneTree
## 量每条鱼群路线「还能把包络撑到多宽」—— 第五轮让鱼铺满水体的依据。
##
## ⚠️ 为什么要这支探针：实拍（`player_midwater.png`）里鱼是**一颗孤立的小球 + 远处几个淡点**，
## 中间全是空水。根因不是鱼不够多，而是**鱼全住在细管里** ——
## 25 条路线的 `spread_width` 只有 2.6 m（半宽），而且多数是绕着中央建筑群走的环。
## 参考图 C 的鱼是**铺满整个水体体积**的，前后层叠交错。
##
## ⚠️⚠️ 现有扫掠只查横向：`tools/_probe_fish_sweep.gd` 的扫掠球半径 =
## `spread_width + 0.6`，**完全没算 `spread_height`**。所以竖向撑开是没人验过的。
## 本探针把包络当成一个**球**（半径 = max(宽, 高) + 0.6）沿曲线扫，
## 读出每条路线「最大还能撑到多大仍全程通畅」—— 竖向与横向共用这一个数，最保守。
##
## 用法：Godot --headless --path godot --script res://tools/_probe_fish_envelope_room.gd

const PATH := "res://scenes/underwater/sunroom_region.tscn"
const STEP := 0.5
## 鱼身余量：与 `_probe_fish_sweep.gd` / `_probe_fish_solve_routes.gd` 的 CLEARANCE 同值。
const CLEARANCE := 0.6
## 扫描半径（米）。由大到小，第一个全程通畅的就是可用上限。
const RADII: Array[float] = [12.0, 10.0, 8.0, 6.0, 5.0, 4.0, 3.2, 2.6, 2.0, 1.6, 1.2]


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 8:
		await physics_frame
	var space := scene.get_world_3d().direct_space_state
	var paths := scene.get_node("FishPaths")

	var shape := SphereShape3D.new()
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1

	print("[room] 每条路线「包络球」的最大通畅半径（半径 = max(spread_width, spread_height) + %.1f）" % CLEARANCE)
	print("[room] 竖向可用半高 = 该半径 − %.1f；现值是当前 spread_width / spread_height" % CLEARANCE)
	for route in paths.get_children():
		var path := route as Path3D
		var emitter: Node = route.get_node_or_null("Emitter")
		if path == null or emitter == null or path.curve == null:
			continue
		var curve: Curve3D = path.curve
		var length := curve.get_baked_length()
		var width := float(emitter.get("spread_width"))
		var height := float(emitter.get("spread_height"))
		var steps := int(length / STEP)

		var best := -1.0
		var first_blocked := ""
		for radius in RADII:
			shape.radius = radius
			var blocked := 0
			for i in steps + 1:
				var world: Vector3 = path.global_transform * curve.sample_baked(length * float(i) / float(steps))
				query.transform = Transform3D(Basis.IDENTITY, world)
				if not space.intersect_shape(query, 1).is_empty():
					blocked += 1
			if blocked == 0:
				best = radius
				break
			if first_blocked == "":
				first_blocked = "r%.1f 挡 %d 处" % [radius, blocked]
		print("[room] %-14s 长 %6.1f m  现值 宽 %.1f / 高 %.1f  最大通畅半径 %s  → 竖向半高可到 %s%s" % [
			route.name, length, width, height,
			("r%.1f" % best) if best > 0.0 else "无",
			("%.1f m" % (best - CLEARANCE)) if best > 0.0 else "—",
			("  （%s）" % first_blocked) if first_blocked != "" else ""])
	quit(0)
