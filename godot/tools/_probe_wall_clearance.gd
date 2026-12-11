extends SceneTree
## 实测：墙面净空球体查询的**真假阳性**，以及 6 个墙面丛站点的拒绝原因分布。
##
## 起因：上一轮（2026-12-10）加了「贴墙球体」那一枪后，WallWest / WallEast 整丛 0 株、
## WallNorthHigh 只剩 3 株，但全局倾角扫描说 35° 只损失 2.6% —— 两个数互相矛盾，
## 而 `_probe_wall_tilt.gd` 是**用旧判据**（没有贴墙球体）扫的，量不到它的影响。
##
## 这支探针分两部分：
##   1. **平整外墙上的假阳性率**：取「过了 B 水平净空 + C 45° 上行净空、且倾角在
##      80°~100°（纯竖直）」的命中点 —— 这些点几乎肯定是空旷的临街外墙。
##      在它们上面分别量三种球体配置报「撞到」的比例：
##        · A  外侧球（球心 r+0.02，半径 0.2）—— 上一轮之前就有
##        · H  贴墙球（球心 = 半径 = 0.10）—— 上一轮加的，**与墙面相切**
##        · H' 贴墙球（球心 = 半径 + 0.02）—— 本轮修正
##      平整外墙上「撞到」的比例越高 = 假阳性越严重。
##   2. **6 个正式站点的拒绝原因分布**：用生产种植器在每个站点试种，
##      分别开 / 关贴墙球体、min_tilt 0 / 35，打印 `wall_reasons`。
##
## 用法：Godot --headless --path godot --script res://tools/_probe_wall_clearance.gd

const REGION := "res://scenes/underwater/sunroom_region.tscn"
const PATCH_SCRIPT := "res://src/diving/seaweed_patch.gd"

const REACH := 84.0
const GRID := 6.0
const DIRECTIONS := 8
const HEIGHTS: Array[float] = [0.8, 2.0, 4.0, 7.0, 11.0]
const RAY_REACH := 40.0
const SIDE_REACH := 2.0
const SKY_REACH := 60.0
const GAP := 0.02

## 与 seaweed_layout.tscn 里 6 个墙面丛一致的站点（名字, 位置, 半径, seed, count）。
const SITES: Array = [
	["WallCentre", Vector3(6, -22.62, -24), 5.5, 7105, 54],
	["WallWest", Vector3(-54, -21.41, -18), 5.5, 7107, 52],
	["WallEast", Vector3(48, -17.81, -24), 5.5, 7106, 52],
	["WallSouth", Vector3(18, -22.61, 30), 5.5, 7109, 52],
	["WallNorthHigh", Vector3(-24, -1.39, -54), 5.5, 7103, 52],
	["WallSouthWest", Vector3(-48, -22.61, 48), 5.5, 7110, 52],
]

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


func _sphere_hit(center: Vector3, radius: float) -> bool:
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = sphere
	probe.collision_mask = 1
	probe.transform = Transform3D(Basis.IDENTITY, center)
	return not _space.intersect_shape(probe, 1).is_empty()


func run() -> void:
	var scene: Node3D = (load(REGION) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 8:
		await physics_frame
	_space = scene.get_world_3d().direct_space_state

	# —— 第一部分：平整外墙上的假阳性率 ——
	# 只看倾角 80°~100°（纯竖直）且过了 B / C 的命中点 —— 空旷的临街外墙。
	var open_walls := 0
	var a_hit := 0
	var h_tangent_hit := 0
	var h_gapped_hit := 0
	# 同一个命中点往法线方向再退一点点看「离墙多远才稳定」—— 用来定位相切区间。
	var tangent_by_gap := {}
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
					var tilt := rad_to_deg(acos(clampf(outward.y, -1.0, 1.0)))
					if tilt < 80.0 or tilt > 100.0:
						continue
					var flat := Vector3(outward.x, 0.0, outward.z)
					if flat.length() < 0.01:
						continue
					if not _ray_clear(point + outward * 0.3, outward, SIDE_REACH):
						continue
					if not _ray_clear(point + outward * 0.3, (flat.normalized() + Vector3.UP).normalized(), SKY_REACH):
						continue
					open_walls += 1
					if _sphere_hit(point + outward * (0.2 + GAP), 0.2):
						a_hit += 1
					if _sphere_hit(point + outward * 0.10, 0.10):
						h_tangent_hit += 1
					if _sphere_hit(point + outward * (0.10 + GAP), 0.10):
						h_gapped_hit += 1
					# 半径 0.10 的球，球心离墙 d 从 0.10 扫到 0.16，看假阳性随 d 怎么掉。
					for step in 7:
						var d2 := 0.10 + 0.01 * float(step)
						if _sphere_hit(point + outward * d2, 0.10):
							tangent_by_gap[step] = int(tangent_by_gap.get(step, 0)) + 1

	print("[clr] 平整外墙命中点（倾角 80°~100°，过了 B 水平 / C 上行净空）%d" % open_walls)
	if open_walls > 0:
		print("[clr] A  外侧球（球心 0.22 / 半径 0.20）撞到 %d（%.1f%%）"
			% [a_hit, 100.0 * float(a_hit) / float(open_walls)])
		print("[clr] H  贴墙球（球心 0.10 / 半径 0.10，相切）撞到 %d（%.1f%%）"
			% [h_tangent_hit, 100.0 * float(h_tangent_hit) / float(open_walls)])
		print("[clr] H' 贴墙球（球心 0.12 / 半径 0.10，留缝）撞到 %d（%.1f%%）"
			% [h_gapped_hit, 100.0 * float(h_gapped_hit) / float(open_walls)])
		for step in 7:
			var d2 := 0.10 + 0.01 * float(step)
			var count := int(tangent_by_gap.get(step, 0))
			print("[clr]   半径 0.10 的球，球心离墙 %.2f → 撞到 %d（%.1f%%）"
				% [d2, count, 100.0 * float(count) / float(open_walls)])

	# —— 第二部分：6 个正式站点的拒绝原因分布 ——
	var script: GDScript = load(PATCH_SCRIPT)
	print("[clr] —— 站点试种（count=52，尝试倍数 24）——")
	for row: Array in SITES:
		var label: String = row[0]
		var position: Vector3 = row[1]
		var radius: float = row[2]
		var seed_value: int = row[3]
		var wanted: int = row[4]
		# ⚠️ 上一轮（2026-12-10）加的「贴墙球」已从种植器删除 —— 它球心 = 半径与墙面
		# 相切，平整外墙假阳性 60.2%（实测 3604 / 5989），留缝后又被 A 球内切包住恒冗余。
		# 所以这里改扫 `wall_clearance`（A 球半径），量它在平整外墙上的假阳性。
		for config: Array in [
			["A球0.00 min_tilt=0 ", 0.0, 0.0],
			["A球0.20 min_tilt=0 ", 0.2, 0.0],
			["A球0.24 min_tilt=0 ", 0.24, 0.0],
			["A球0.24 min_tilt=35", 0.24, 35.0],
			["A球0.30 min_tilt=35", 0.30, 35.0],
		]:
			var trial := Node3D.new()
			trial.set_script(script)
			trial.position = position
			trial.set("radius", radius)
			trial.set("count", wanted)
			trial.set("seed_value", seed_value)
			trial.set("sand_only", false)
			trial.set("wall_attach", true)
			trial.set("wall_min_height", 0.6)
			trial.set("wall_max_height", 9.0)
			trial.set("wall_max_tilt", 90.0)
			trial.set("wall_min_tilt", config[2])
			trial.set("wall_sky_reach", 60.0)
			trial.set("wall_side_reach", 2.0)
			trial.set("wall_lean", 0.55)
			trial.set("wall_clearance", config[1])
			scene.add_child(trial)
			trial.call("rebuild")
			var stats: Dictionary = trial.call("statistics")
			var placed := int(stats["placed"])
			var reasons: Dictionary = stats["wall_reasons"]
			var positions: PackedVector3Array = stats["plant_positions"]
			var normals: PackedVector3Array = stats["plant_normals"]
			# ⚠️ 自检：读回来的净空参数必须等于设进去的值。
			# 「贴墙球关」与「贴墙球 0.10」两档输出曾逐字节相同 —— 参数没生效，
			# 这样量出来的对比是假的。
			if not is_equal_approx(float(trial.get("wall_clearance")), float(config[1])):
				print("[clr] ⚠️ %s A 球参数没生效：设 %.2f 读回 %.2f"
					% [label, float(config[1]), float(trial.get("wall_clearance"))])
			var line := ""
			for key: String in ["miss", "tilt_min", "tilt_max", "a_blocked",
					"b_blocked", "c_blocked", "off_radius", "off_height", "spacing", "pass"]:
				var value := int(reasons.get(key, 0))
				if value > 0:
					line += " %s=%d" % [key, value]
			# 株位的倾角分布：朝上的面（窗台 / 屋檐沿）到底有多少。
			var upright := 0
			var min_tilt_seen := 180.0
			for i in normals.size():
				var tilt := rad_to_deg(acos(clampf(normals[i].y, -1.0, 1.0)))
				min_tilt_seen = minf(min_tilt_seen, tilt)
				if tilt < 35.0:
					upright += 1
			print("[clr] %-14s %s 株 %2d/%-2d |%s | 倾角<35° %d 株 最小 %.0f°"
				% [label, config[0], placed, wanted, line, upright, min_tilt_seen])
			trial.queue_free()
	quit(0)
