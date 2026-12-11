extends SceneTree
## 摸底：沉没城市的**立面**上，哪些命中点适合长海草。
##
## 与 `_probe_roof_sites.gd`（朝上的顶面）互补 —— 用户要「海草从建筑里出来」，
## 立面附着是其中另一类。墙面株位要过三道判据，这支探针把每一道的通过率量出来：
##
##   A 命中点外侧净空 —— 球体查询（`_probe_wall_normals.gd` 实测 35% 的命中属于
##     「退回去就撞」= 薄片 / 建筑内部构件，草会长在屋里）。
##   B 外侧水平净空 —— 从命中点外侧沿法线打 2 m，被挡就是贴着墙角 / 柱子背面。
##   C 外侧上行净空 —— 从命中点外侧沿「法线水平分量 + 上」45° 打 60 m。
##     **这是区分外墙和空心建筑内墙的关键**：沉没城市的碰撞体是
##     `ConcavePolygonShape3D` + `backface_collision = true`，射线会打到背面，
##     而引擎把背面命中的法线翻向射线来向（实测 427/427 恒迎着射线）——
##     所以法线**分不出**外墙和内墙。空心建筑的内墙外侧是「屋里有天花板」，
##     上行射线必被挡；临街外墙外侧是开阔水柱，一路通到水面。
##
## ⚠️ 街区网格是**单面** `underwater_culled.gdshader`：从建筑内部往外看，墙是透的。
## 所以「种在屋里」的草会**透过墙被玩家看见**，必须靠 C 判据挡掉，不能只靠 A。
##
## 用法：Godot --headless --path godot --script res://tools/_probe_wall_sites.gd

const REGION := "res://scenes/underwater/sunroom_region.tscn"
const OUT := "res://outputs/_probe_wall_sites"

const REACH := 84.0
const GRID := 6.0
const DIRECTIONS := 8
const HEIGHTS: Array[float] = [0.8, 2.0, 4.0, 7.0, 11.0]
const RAY_REACH := 40.0
const CLEARANCE := 0.2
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

	var hits := 0
	var missed := 0
	var no_ground := 0
	var pass_a := 0
	var pass_ab := 0
	var pass_abc := 0
	var tilt_rejected := 0
	## 通过三道判据的命中点，按「离墙根的高度」分档统计。
	var by_height := {}
	## 通过三道判据的命中点，按法线水平朝向分 8 档（看是不是四面墙都覆盖到）。
	var by_facing := {}
	## C 判据挡掉的命中点里，A 判据已经通过的（= 真正的「屋里」候选）。
	var interior_only := 0
	var examples: Array[Dictionary] = []

	var steps := int(REACH / GRID)
	for gz in range(-steps, steps + 1):
		for gx in range(-steps, steps + 1):
			var x := float(gx) * GRID
			var z := float(gz) * GRID
			var ground := _ground_at(Vector3(x, -20.0, z), 30.0, 30.0)
			if ground.is_empty():
				no_ground += 1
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
						missed += 1
						continue
					hits += 1
					var normal: Vector3 = hit["normal"]
					var point: Vector3 = hit["position"]
					# ⚠️ 实测法线恒迎着射线，所以 normal 本身就是朝外的方向。
					var outward := normal if normal.dot(direction) <= 0.0 else -normal
					var tilt := rad_to_deg(acos(clampf(outward.y, -1.0, 1.0)))
					if tilt > 90.0 or tilt < 25.0:
						tilt_rejected += 1
						continue
					if not _sphere_clear(point + outward * (CLEARANCE + 0.02), CLEARANCE):
						continue
					pass_a += 1
					if not _ray_clear(point + outward * 0.3, outward, SIDE_REACH):
						continue
					pass_ab += 1
					var flat := Vector3(outward.x, 0.0, outward.z)
					if flat.length() < 0.01:
						continue
					flat = flat.normalized()
					if not _ray_clear(point + outward * 0.3, (flat + Vector3.UP).normalized(), SKY_REACH):
						interior_only += 1
						continue
					pass_abc += 1
					var band := int(height)
					by_height[band] = int(by_height.get(band, 0)) + 1
					var sector := int(round(fposmod(atan2(flat.z, flat.x), TAU) / (TAU / 8.0))) % 8
					by_facing[sector] = int(by_facing.get(sector, 0)) + 1
					if examples.size() < 24:
						examples.append({
							"point": point, "outward": outward, "root_y": root.y,
							"height": height, "tilt": tilt,
						})

	print("[wall] 网格 %d×%d（%.0f m），方向 %d，高度档 %d"
		% [steps * 2 + 1, steps * 2 + 1, GRID, DIRECTIONS, HEIGHTS.size()])
	print("[wall] 无地面 %d，射线打空 %d，命中 %d" % [no_ground, missed, hits])
	print("[wall] 倾角拒绝（>90° 或 <25°）%d" % tilt_rejected)
	print("[wall] A 命中点外侧净空（球体 %.2f m）通过 %d" % [CLEARANCE, pass_a])
	print("[wall] B 外侧水平净空（%.1f m）通过 %d" % [SIDE_REACH, pass_ab])
	print("[wall] C 外侧 45° 上行净空（%.0f m）通过 %d（挡掉 %d —— 屋里 / 屋檐下）"
		% [SKY_REACH, pass_abc, interior_only])
	var line := ""
	var bands: Array = by_height.keys()
	bands.sort()
	for band: int in bands:
		line += " h=%d:%d" % [band, int(by_height[band])]
	print("[wall] 通过三道判据的命中点按离墙根高度分档%s" % line)
	line = ""
	for sector in 8:
		line += " %d:%d" % [sector, int(by_facing.get(sector, 0))]
	print("[wall] 按外侧水平朝向分 8 档（0 = +X，逆时针）%s" % line)
	for i in examples.size():
		var row: Dictionary = examples[i]
		var point: Vector3 = row["point"]
		var outward: Vector3 = row["outward"]
		print("[wall] #%02d 点=(%.1f, %.1f, %.1f) 离墙根 %.1f m 倾角 %.0f° 外侧=(%.2f, %.2f, %.2f)"
			% [i + 1, point.x, point.y, point.z, point.y - float(row["root_y"]),
			float(row["tilt"]), outward.x, outward.y, outward.z])

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	quit(0)
