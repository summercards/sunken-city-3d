extends SceneTree
## 实测：墙面丛的命中点倾角分布。
##
## `wall_min_tilt` 到底该设多少，不能靠猜。第一版设 35° 就把 WallWest / WallEast 整丛打空、
## WallNorthHigh 打到只剩 3 株 —— 说明 35° 挡掉的不只是「窗台」这种朝上的面。
##
## 这支探针按倾角分档统计通过 A/B/C 三道净空判据的命中点，
## 并单独量「tilt < 阈值」那些点在实拍里到底长什么样（外法线 y 分量 / 离墙根高度）。
##
## 用法：Godot --headless --path godot --script res://tools/_probe_wall_tilt.gd

const REGION := "res://scenes/underwater/sunroom_region.tscn"

const REACH := 84.0
const GRID := 6.0
const DIRECTIONS := 8
const HEIGHTS: Array[float] = [0.8, 2.0, 4.0, 7.0, 11.0]
const RAY_REACH := 40.0
const CLEARANCE := 0.2
const HUG_CLEARANCE := 0.1
const SIDE_REACH := 2.0
const SKY_REACH := 60.0

var _space: PhysicsDirectSpaceState3D


func _init() -> void:
	call_deferred("run")


func _ground_at(point: Vector3, reach_up: float, reach_down: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		point + Vector3(0.0, reach_up, 0.0), point - Vector3(0.0, reach_down, 0.0), 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hit := _space.intersect_ray(query)
	if hit.is_empty():
		return {}
	if (hit["normal"] as Vector3).y < 0.85:
		return {}
	return hit


func _ray_clear(from: Vector3, direction: Vector3, reach: float) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * reach, 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	return _space.intersect_ray(query).is_empty()


func _sphere_clear(center: Vector3, radius: float) -> bool:
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = sphere
	probe.collision_mask = 1
	probe.transform = Transform3D(Basis.IDENTITY, center)
	return _space.intersect_shape(probe, 1).is_empty()


func run() -> void:
	var scene: Node3D = (load(REGION) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 8:
		await physics_frame
	_space = scene.get_world_3d().direct_space_state

	# 倾角分档（度）：0-10 / 10-20 / ... / 80-90 / 90-180。
	var buckets := {}
	var total := 0
	# 每个倾角档里，株位「外法线 y 分量」的平均值与「离墙根高度」的平均值。
	var y_sum := {}
	var above_sum := {}
	var above_count := {}

	var steps := int(REACH / GRID)
	for gz in range(-steps, steps + 1):
		for gx in range(-steps, steps + 1):
			var x := float(gx) * GRID
			var z := float(gz) * GRID
			var ground := _ground_at(Vector3(x, -20.0, z), 30.0, 30.0)
			if ground.is_empty():
				continue
			var root: Vector3 = ground["position"]
			for height: float in HEIGHTS:
				for d in DIRECTIONS:
					var yaw := TAU * float(d) / float(DIRECTIONS)
					var direction := Vector3(cos(yaw), 0.0, sin(yaw))
					var from := Vector3(x, root.y + height, z)
					var query := PhysicsRayQueryParameters3D.create(from, from + direction * RAY_REACH, 1)
					query.collide_with_bodies = true
					query.collide_with_areas = false
					var hit := _space.intersect_ray(query)
					if hit.is_empty():
						continue
					var normal: Vector3 = hit["normal"]
					var point: Vector3 = hit["position"]
					var outward := normal if normal.dot(direction) <= 0.0 else -normal
					if not _sphere_clear(point + outward * (CLEARANCE + 0.02), CLEARANCE):
						continue
					if not _sphere_clear(point + outward * HUG_CLEARANCE, HUG_CLEARANCE):
						continue
					var flat := Vector3(outward.x, 0.0, outward.z)
					if flat.length() < 0.01:
						continue
					if not _ray_clear(point + outward * 0.3, outward, SIDE_REACH):
						continue
					if not _ray_clear(point + outward * 0.3, (flat.normalized() + Vector3.UP).normalized(), SKY_REACH):
						continue
					var tilt := rad_to_deg(acos(clampf(outward.y, -1.0, 1.0)))
					var band := int(tilt / 10.0) * 10
					if tilt >= 90.0:
						band = 90
					buckets[band] = int(buckets.get(band, 0)) + 1
					y_sum[band] = float(y_sum.get(band, 0.0)) + outward.y
					total += 1
					var below := _ground_at(point + outward * 0.3, 0.0, 30.0)
					if not below.is_empty():
						above_sum[band] = float(above_sum.get(band, 0.0)) + point.y - (below["position"] as Vector3).y
						above_count[band] = int(above_count.get(band, 0)) + 1

	print("[tilt] 通过 A/B/C 三道净空判据的命中点合计 %d" % total)
	var bands: Array = buckets.keys()
	bands.sort()
	var cumulative := 0
	for band: int in bands:
		cumulative += int(buckets[band])
		var count := int(buckets[band])
		var mean_y := float(y_sum[band]) / float(count)
		var mean_above := float(above_sum.get(band, 0.0)) / float(maxi(int(above_count.get(band, 0)), 1))
		print("[tilt] 倾角 %3d°~%-3d°  %6d 株  累计 %6d  外法线 y 平均 %+.3f  离墙根平均 %.1f m"
			% [band, band + 10, count, cumulative, mean_y, mean_above])
	# 各候选阈值下会保留多少。
	for threshold: int in [0, 10, 20, 25, 30, 35, 45, 60]:
		var kept := 0
		for band: int in bands:
			if band >= threshold:
				kept += int(buckets[band])
		print("[tilt] wall_min_tilt = %2d° → 保留 %6d 株（%.1f%%）"
			% [threshold, kept, 100.0 * float(kept) / float(maxi(total, 1))])
	quit(0)
