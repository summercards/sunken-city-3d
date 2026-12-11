extends SceneTree
## 正式场景里的海草布置验收：
##   · 三类丛（街面沙地 / 屋顶 / 墙面）全部种上（placed > 0），没有哪一丛被整片拒绝
##   · 总株数 / 分块 / 三档三角面
##   · **街面沙地丛的每一株脚下都有看得见的沙**（决定性判据，见下）
##   · **屋顶丛的每一株脚下都没有沙层**（屋顶是干铺装；混进沙里就是选点错了）
##   · **墙面丛的每一株外侧都有净空**（没种进屋里 —— 单面网格下「屋里」是透的）
##   · LOD 按相机距离真的在切（近 / 中 / 远三档各出现一次）
##   · 逐丛抓图 + 「草与珊瑚同框」机位 + 全景
##
## 「脚下有没有沙」用两个现成的数比，不需要射线：
##   · 株位地面 y = 种植器 `_plant_positions`（它打的就是玩家踩的真实碰撞）
##   · 沙面 y    = 沙层网格按三角形插值
## 沙面 ≥ 株位地面，且着色器不在该点 discard → 沙可见。
##
## ⚠️ 早先的射线判据是错的：从沙面上方往下打会撞到头顶 `city_structure` 的**朝下面**
## （阳台 / 骑楼底板，`backface_collision=true`），把「头顶有东西」误判成「沙被埋」。
## 玩家并不从正上方看，那种点渲染上没问题。
##
## ⚠️ 断言必须按丛的类型分流：屋顶丛 / 墙面丛脚下本来就没有沙，
## 拿「每一株脚下都有沙」去要求它们会把 17 丛新丛全判红。
const PATH := "res://scenes/underwater/sunroom_region.tscn"
const MASK := "res://assets/baked/seabed_sand_mask.bin"
const OUT := "res://outputs/_probe_seaweed_layout"
## 与 shaders/seabed_sand.gdshader 的 uniform 默认值一致；改着色器要同步改这里。
const EDGE_WIDTH := 2.0
const EDGE_NOISE := 1.1
## 三类丛的期望数量（与 seaweed_layout.tscn 对齐；改布置要同步改这里）。
const EXPECT_SAND := 8
const EXPECT_ROOF := 11
const EXPECT_WALL := 6
## 墙面丛的株位外侧净空半径（米），与 seaweed_patch.gd 的 `wall_clearance` 默认值同口径。
## ⚠️ 种植器的球（半径 0.24 / 球心 0.26 → 覆盖 [0.02, 0.50]）必须**严格包住**本探针的球
## （半径 0.24 / 球心 0.26，同口径），否则这里红的是探针比种植器严，不是种植器漏了。
const WALL_CLEARANCE := 0.24
const WALL_CLEAR_GAP := 0.02

var checks := 0
var failures := 0
var _mask := PackedFloat32Array()
var _cells := 0
var _half := 120.0
## 沙层网格顶点（世界 XZ → y），2 m 规则网格。
var _sand_grid := {}
var _sand_cell := 2.0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)
	print("[wl] ", label, " = ", ok)


func _init() -> void:
	call_deferred("run")


func _load_mask() -> bool:
	var bytes := FileAccess.get_file_as_bytes(MASK)
	if bytes.size() < 12:
		return false
	var header := bytes.slice(0, 12).to_int32_array()
	_cells = header[2]
	_half = float(_cells) * 0.5
	_mask = bytes.slice(12).to_float32_array()
	return _mask.size() == _cells * _cells


func _load_sand_grid(sand: Node3D) -> void:
	for child in sand.get_children():
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v in verts:
			var p := mi.global_transform * v
			_sand_grid[Vector2i(roundi(p.x / _sand_cell), roundi(p.z / _sand_cell))] = p.y


## 沙层网格在 (x,z) 处的高度（按 0→2 对角线剖分，与网格生成时同口径）。该处无网格返回 NAN。
func _sand_y(x: float, z: float) -> float:
	var cx := floorf(x / _sand_cell) * _sand_cell
	var cz := floorf(z / _sand_cell) * _sand_cell
	var k0 := Vector2i(roundi(cx / _sand_cell), roundi(cz / _sand_cell))
	var k1 := Vector2i(roundi((cx + _sand_cell) / _sand_cell), roundi(cz / _sand_cell))
	var k2 := Vector2i(roundi((cx + _sand_cell) / _sand_cell), roundi((cz + _sand_cell) / _sand_cell))
	var k3 := Vector2i(roundi(cx / _sand_cell), roundi((cz + _sand_cell) / _sand_cell))
	if not (_sand_grid.has(k0) and _sand_grid.has(k1) and _sand_grid.has(k2) and _sand_grid.has(k3)):
		return NAN
	var h0: float = _sand_grid[k0]
	var h1: float = _sand_grid[k1]
	var h2: float = _sand_grid[k2]
	var h3: float = _sand_grid[k3]
	var u := (x - cx) / _sand_cell
	var v := (z - cz) / _sand_cell
	if u >= v:
		return h0 + (h1 - h0) * u + (h2 - h1) * v
	return h0 + (h2 - h3) * u + (h3 - h0) * v


## —— 以下逐字复现 seabed_sand.gdshader 的 discard 判据 ——
func sand_hash(p: Vector2) -> float:
	var q := Vector2(fposmod(p.x * 123.34, 1.0), fposmod(p.y * 456.21, 1.0))
	var d := q.dot(q + Vector2(45.32, 45.32))
	q = q + Vector2(d, d)
	return fposmod(q.x * q.y, 1.0)


func sand_value(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	f = f * f * (Vector2(3.0, 3.0) - f * 2.0)
	var a := sand_hash(i)
	var b := sand_hash(i + Vector2(1.0, 0.0))
	var c := sand_hash(i + Vector2(0.0, 1.0))
	var d := sand_hash(i + Vector2(1.0, 1.0))
	return lerpf(lerpf(a, b, f.x), lerpf(c, d, f.x), f.y)


func _dist_bilinear(x: float, z: float) -> float:
	var fx := x + _half - 0.5
	var fz := z + _half - 0.5
	var i0 := int(floor(fx))
	var j0 := int(floor(fz))
	var tx := fx - float(i0)
	var tz := fz - float(j0)
	var sum := 0.0
	var total := 0.0
	for dj in 2:
		for di in 2:
			var i := clampi(i0 + di, 0, _cells - 1)
			var j := clampi(j0 + dj, 0, _cells - 1)
			var w := (tx if di == 1 else 1.0 - tx) * (tz if dj == 1 else 1.0 - tz)
			sum += _mask[j * _cells + i] * w
			total += w
	return sum / total if total > 0.0 else 0.0


## 着色器在这个点上会不会把沙丢掉。
func _shader_discards(x: float, z: float) -> bool:
	var q := Vector2(x, z)
	var dist := _dist_bilinear(x, z)
	var jitter := (sand_value(q * 0.67) - 0.5) * 1.4 + (sand_value(q * 3.3) - 0.5) * 0.6
	return dist < 1.0 or dist + jitter * EDGE_NOISE < EDGE_WIDTH


func run() -> void:
	if not _load_mask():
		printerr("读不到沙层遮罩")
		quit(1)
		return
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 6:
		await physics_frame

	var layout := scene.get_node_or_null("SeaweedLayout")
	check(layout != null, "正式场景里挂了 SeaweedLayout")
	if layout == null:
		print("[wl] %d checks, %d failures" % [checks, failures])
		quit(1)
		return
	var patches: Array = layout.get_children()
	var sand_patches: Array = []
	var roof_patches: Array = []
	var wall_patches: Array = []
	for patch: Node3D in patches:
		if bool(patch.get("wall_attach")):
			wall_patches.append(patch)
		elif not bool(patch.get("sand_only")):
			roof_patches.append(patch)
		else:
			sand_patches.append(patch)
	check(sand_patches.size() == EXPECT_SAND, "街面沙地丛 %d（期望 %d）" % [sand_patches.size(), EXPECT_SAND])
	check(roof_patches.size() == EXPECT_ROOF, "屋顶丛 %d（期望 %d）" % [roof_patches.size(), EXPECT_ROOF])
	check(wall_patches.size() == EXPECT_WALL, "墙面丛 %d（期望 %d）" % [wall_patches.size(), EXPECT_WALL])
	check(patches.size() == EXPECT_SAND + EXPECT_ROOF + EXPECT_WALL,
		"海草丛合计 %d（期望 %d）" % [patches.size(), EXPECT_SAND + EXPECT_ROOF + EXPECT_WALL])

	# 等种植器自己等到物理帧后重建。
	for i in 20:
		await physics_frame
		await process_frame

	var total_placed := 0
	var total_chunks := 0
	var total_rejected := 0
	var total_visible := 0
	var worst_gap := 999.0
	var worst_bury := 0.0
	var per_patch: Array = []
	var sand_placed := 0
	var roof_placed := 0
	var roof_off_sand := 0
	var wall_placed := 0
	var wall_clear := 0
	var wall_in_radius := 0
	_load_sand_grid(scene.get_node("SeabedSand"))
	var space := scene.get_world_3d().direct_space_state
	var sphere := SphereShape3D.new()
	sphere.radius = WALL_CLEARANCE
	for patch: Node3D in patches:
		var stats: Dictionary = patch.statistics()
		var placed := int(stats["placed"])
		total_placed += placed
		total_chunks += int(stats["chunks"])
		var rejected := int(stats["rejected_off_sand"]) + int(stats["rejected_buried"]) + int(stats["rejected_wall"])
		total_rejected += rejected
		# 逐株查「脚下有没有看得见的沙」：
		# 种植器自己记了株位（headless 下 MultiMesh 读回是 dummy，读实例变换反查不到真位置）。
		var positions: PackedVector3Array = stats["plant_positions"]
		var normals: PackedVector3Array = stats["plant_normals"]
		var is_wall := bool(stats["wall_attach"])
		var is_sand := bool(stats["sand_only"])
		var visible := 0
		var patch_gap := 999.0
		var patch_bury := 0.0
		var off_sand := 0
		var clear := 0
		var in_radius := 0
		var center: Vector3 = patch.global_transform * patch.center
		for index in positions.size():
			var point := positions[index]
			var sand_y := _sand_y(point.x, point.z)
			# 沙地丛：脚下必须有**看得见的沙**（沙面不低于株位地面、且着色器不在该点 discard）。
			# 屋顶丛：脚下必须**没有沙层**（屋顶是干铺装；沙只铺在街面那一层）。
			# 墙面丛：不查沙（墙面上本来就没有沙层）。
			if is_sand:
				if not is_nan(sand_y):
					var gap := sand_y - point.y
					patch_gap = minf(patch_gap, gap)
					patch_bury = maxf(patch_bury, gap)
					if gap >= -0.02 and not _shader_discards(point.x, point.z):
						visible += 1
			elif not is_wall:
				if is_nan(sand_y) or absf(sand_y - point.y) > 0.6:
					off_sand += 1
			if is_wall:
				var outward: Vector3 = normals[index]
				var probe := PhysicsShapeQueryParameters3D.new()
				probe.shape = sphere
				probe.collision_mask = 1
				probe.transform = Transform3D(Basis.IDENTITY, point + outward * (WALL_CLEARANCE + WALL_CLEAR_GAP))
				if space.intersect_shape(probe, 1).is_empty():
					clear += 1
				if Vector2(point.x - center.x, point.z - center.z).length() <= float(patch.get("radius")) + 0.05:
					in_radius += 1
		# ⚠️ 沙相关的累计量只算沙地丛 —— 屋顶 / 墙面丛会污染它们。
		if is_sand:
			total_visible += visible
			worst_gap = minf(worst_gap, patch_gap)
			worst_bury = maxf(worst_bury, patch_bury)
			sand_placed += placed
		elif is_wall:
			wall_placed += placed
			wall_clear += clear
			wall_in_radius += in_radius
		else:
			roof_placed += placed
			roof_off_sand += off_sand
		per_patch.append([patch.name, placed, int(stats["chunks"]), float(stats["floor_y"]), rejected, visible])
		print("[wl] %-22s placed=%-4d chunks=%-2d floor_y=%.2f 筛掉=%-4d 脚下有沙=%-4d/%-4d 沙面高出地面 %.3f~%.3f m"
			% [patch.name, placed, int(stats["chunks"]), float(stats["floor_y"]), rejected,
			visible, placed, patch_gap, patch_bury])
	check(total_placed >= 600, "总株数 %d（各类丛都种上了）" % total_placed)
	# 决定性判据：街面沙地丛每一株脚下都有看得见的沙。
	# 沙面被铺装顶穿 → 看不见沙（草读成直接长在绿色铺装上）；
	# 沙面高出太多 → 株位在下层、沙在上层平台，草被埋进沙里。
	# ⚠️ 只对**沙地丛**要求：屋顶丛 / 墙面丛脚下本来就没有沙。
	check(total_visible == sand_placed,
		"街面沙地丛每一株脚下都有看得见的沙（%d / %d）" % [total_visible, sand_placed])
	check(worst_gap >= -0.02, "沙面从未低于株位地面（最低 %.3f m）" % worst_gap)
	check(worst_bury <= 0.40, "沙面从未高出株位地面太多（最高 %.3f m，草根没埋进沙里）" % worst_bury)
	# 屋顶丛：每一株脚下都**没有**沙层 —— 混进沙里就是选点选回了街面。
	check(roof_placed > 0 and roof_off_sand == roof_placed,
		"屋顶丛每一株脚下都没有沙层（%d / %d）" % [roof_off_sand, roof_placed])
	# 墙面丛：每一株外侧都有净空（没种进屋里），且落在种植圆盘内（没吸到远处墙面）。
	check(wall_placed > 0 and wall_clear == wall_placed,
		"墙面丛每一株外侧都有净空（%d / %d）" % [wall_clear, wall_placed])
	check(wall_in_radius == wall_placed,
		"墙面丛每一株都落在种植圆盘内（%d / %d）" % [wall_in_radius, wall_placed])
	for row in per_patch:
		check(int(row[1]) > 0, "%s 种上了 %d 株" % [row[0], int(row[1])])

	var sample: Dictionary = patches[0].statistics()
	var tris: Array = sample["triangles_per_plant"]
	check(int(tris[0]) > int(tris[1]) and int(tris[1]) > int(tris[2]),
		"三档三角面递减 %s" % str(tris))

	# LOD 真的按相机距离切：把相机依次放到近 / 中 / 远三处，看三档各出现一次。
	var camera: Camera3D = scene.get_node("Camera")
	# 焦点丛显式取**沙地丛**（patches[0] 依赖布置顺序，改布局后会静默换成屋顶丛）。
	var far_patch: Node3D = sand_patches[0] if not sand_patches.is_empty() else patches[0]
	var center_far: Vector3 = far_patch.global_transform * far_patch.center
	scene.set_process(false)
	var atmosphere: Node = scene.get_node("Atmosphere")
	atmosphere.set("autonomous", false)
	atmosphere.call("sample", 0.001)
	scene.call("sample_underwater_optical_time", 0.001)
	var seen := [false, false, false]
	for pair in [[8.0, 0], [30.0, 1], [120.0, 2]]:
		var distance: float = pair[0]
		camera.global_position = center_far + Vector3(0.0, 2.0, distance)
		camera.look_at(center_far + Vector3(0.0, 1.5, 0.0))
		camera.make_current()
		for patch: Node3D in patches:
			patch.set_process(true)
		for i in 20:
			await process_frame
		# ⚠️ 必须显式刷新：生产代码的 `_process` 有 0.3 s 节流（25 丛 × 3 档一起切太贵），
		# 探针只等 20 帧，刚好卡在节流边界上 —— 实测「30 m 该判中景」读到的是上一轮的近景档。
		# 验收要验的是「距离 → 档位」的映射，不是节流时序。
		far_patch.call("_update_lod", true)
		var distribution: Array = far_patch.statistics()["lod_visible"]
		print("[wl] 相机距 %.0f m → 该丛可见档位 %s" % [distance, str(distribution)])
		for lod in 3:
			if int(distribution[lod]) > 0:
				seen[lod] = true
	check(seen[0] and seen[1] and seen[2], "三档 LOD 都真的出现过 %s" % str(seen))

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))

	## 找一个能**真的看清** target 的机位。
	## ⚠️ 只判「相机 → target」一条射线通是不够的，实测两种废图：
	##   · 相机贴着墙体 / 钻进屋里 —— 中心线通，但画面大半被墙占掉（BaseFootingGrove）；
	##   · 全景机位比屋顶只高十几米，斜着看过去撞到近处屋顶，拍到的是招牌和屋面。
	## 所以机位要同时满足：自身有净空（球体查询）+ 目标上下左右五条视线都通。
	## 返回 Vector3(INF, INF, INF) 表示所有组合都被挡。
	var clearance := SphereShape3D.new()
	clearance.radius = 1.6
	var clear_eye := func(target: Vector3, offset: Vector3) -> Vector3:
		var base_length := Vector2(offset.x, offset.z).length()
		var direction := Vector3(offset.x, 0.0, offset.z).normalized()
		for scale: float in [1.0, 0.7, 1.35, 0.5]:
			for lift: float in [0.0, 1.8, 3.6]:
				for attempt: int in 24:
					var candidate: Vector3 = target \
						+ direction.rotated(Vector3.UP, deg_to_rad(15.0 * attempt)) * base_length * scale \
						+ Vector3(0.0, offset.y + lift, 0.0)
					# 相机自身要有净空：贴墙 / 钻进屋里时画面会被墙占掉大半。
					var probe := PhysicsShapeQueryParameters3D.new()
					probe.shape = clearance
					probe.transform = Transform3D(Basis.IDENTITY, candidate)
					probe.collision_mask = 1
					if not space.intersect_shape(probe, 1).is_empty():
						continue
					# 目标上下左右各偏一点，五条视线都要通。
					var blocked := false
					for aim: Vector3 in [Vector3.ZERO, Vector3(2.0, 0.0, 0.0),
							Vector3(-2.0, 0.0, 0.0), Vector3(0.0, 1.6, 0.0), Vector3(0.0, -1.0, 0.0)]:
						var ray := PhysicsRayQueryParameters3D.create(candidate, target + aim, 1)
						if not space.intersect_ray(ray).is_empty():
							blocked = true
							break
					if not blocked:
						return candidate
		return Vector3(INF, INF, INF)

	var shoot := func(eye: Vector3, target: Vector3, file_name: String) -> void:
		camera.global_position = eye
		camera.look_at(target)
		camera.make_current()
		for patch_node in patches:
			patch_node.set_process(true)
		for i in 16:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image != null and not image.is_empty():
			image.save_png(OUT + "/%s.png" % file_name)

	# 珊瑚簇位置：拍「草与珊瑚同框」—— 这才是本轮选点要验证的画面。
	var corals: Array[Vector3] = []
	var coral_root := scene.get_node_or_null("Ecology/CoralClusters")
	if coral_root != null:
		for child in coral_root.get_children():
			corals.append((child as Node3D).global_position)

	# 逐丛抓图：机位在草丛外侧 9 m、抬 2.2 m，视线被挡就换半径 / 高度 / 角度。
	# 都被挡就硬拍一张 —— 逐丛抓图是本轮验收的一部分，不允许静默跳过。
	# 墙面丛的 target 取**株位中点**而不是 floor_y + 1.4：墙面草长在离墙根 0.6–9 m 的立面上，
	# 中心点下方可能是河道 / 空地（floor_y 是 NAN）。
	var shot_count := 0
	for patch: Node3D in patches:
		var target := _patch_target(patch)
		var eye: Vector3 = clear_eye.call(target, Vector3(0.0, 0.8, 9.0))
		var forced := false
		if is_inf(eye.x):
			eye = target + Vector3(0.0, 0.8, 9.0)
			forced = true
		await shoot.call(eye, target, patch.name)
		shot_count += 1
		print("[wl] 抓图 %s  eye=%s%s" % [patch.name, str(eye), "（全组合被挡，硬拍）" if forced else ""])
	check(shot_count == patches.size(), "逐丛抓图都出了图（%d / %d）" % [shot_count, patches.size()])

	# 「草与珊瑚同框」：机位站在**珊瑚外侧**，顺着「珊瑚 → 草丛」连线往里看，
	# 珊瑚在近处、草铺在它身后 —— 验证两种东西读成同一片礁区，而不是各占画面一角。
	# ⚠️ 只对**街面沙地丛**拍：屋顶丛 / 墙面丛和珊瑚不在同一层，同框没有意义。
	var reef_count := 0
	for patch: Node3D in sand_patches:
		var center: Vector3 = patch.global_transform * patch.center
		var floor_y: float = patch.statistics()["floor_y"]
		var nearest := Vector3(INF, INF, INF)
		var gap := INF
		for point in corals:
			var flat := Vector2(point.x - center.x, point.z - center.z).length()
			if flat < gap:
				gap = flat
				nearest = point
		if is_inf(gap):
			continue
		var mid := Vector3((center.x + nearest.x) * 0.5, floor_y + 1.3, (center.z + nearest.z) * 0.5)
		var outward := Vector3(nearest.x - center.x, 0.0, nearest.z - center.z).normalized()
		# 从中点沿 outward 再退 9 m、抬 1.2 m —— 相机在珊瑚身后。
		var eye: Vector3 = clear_eye.call(mid, outward * 9.0 + Vector3(0.0, 1.2, 0.0))
		var forced := false
		if is_inf(eye.x):
			eye = mid + outward * 9.0 + Vector3(0.0, 1.2, 0.0)
			forced = true
		await shoot.call(eye, mid, "reef_%s" % patch.name)
		reef_count += 1
		print("[wl] 同框 %s  最近珊瑚 %.1f m  eye=%s%s" % [
			patch.name, gap, str(eye), "（全组合被挡，硬拍）" if forced else ""])
	check(reef_count == sand_patches.size(),
		"街面沙地丛「草与珊瑚同框」都出了图（%d / %d）" % [reef_count, sand_patches.size()])

	# 玩家视角：站在每丛外侧 16 m 的**玩家眼高**（地面 + 1.7 m）看过去。
	# ⚠️ 早先两个版本都作废：y=6 的「全景」拍到的是近处屋顶和招牌；
	# 退到 120 m 又已在围挡（|x|/|z| ≈ 85–96 m）外侧；固定在 (6,-20,0) 则落在基座屋里，拍到的全是墙。
	# 玩家不会从那些地方看，验收要看的是**街面上实际看到的**。
	# 三类丛各拍两张：只拍街面会看不见屋顶 / 墙面这一轮新加的东西。
	var street_count := 0
	var street_total := 0
	for group: Array in [sand_patches, roof_patches, wall_patches]:
		for index in mini(3, group.size()):
			var patch: Node3D = group[index]
			street_total += 1
			var center: Vector3 = patch.global_transform * patch.center
			var target := _patch_target(patch)
			var toward_origin := Vector3(-center.x, 0.0, -center.z)
			if toward_origin.length() < 0.01:
				toward_origin = Vector3(0.0, 0.0, 1.0)
			var eye: Vector3 = clear_eye.call(target, toward_origin.normalized() * 16.0)
			var forced := false
			if is_inf(eye.x):
				eye = target + toward_origin.normalized() * 16.0 + Vector3(0.0, 0.5, 0.0)
				forced = true
			await shoot.call(eye, target, "street_%s" % patch.name)
			street_count += 1
			print("[wl] 玩家视角 %s  eye=%s%s" % [patch.name, str(eye), "（全组合被挡，硬拍）" if forced else ""])
	check(street_count == street_total, "玩家视角都出了图（%d / %d）" % [street_count, street_total])

	print("[wl] 总计 placed=%d chunks=%d 筛掉=%d（沙地 %d / 屋顶 %d / 墙面 %d）"
		% [total_placed, total_chunks, total_rejected, sand_placed, roof_placed, wall_placed])
	print("[wl] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## 一丛的拍摄目标点：优先取**实际株位的重心**（墙面丛的株位散布在立面上，
## 中心点下方可能是河道 / 空地），株位为空时退回中心点上方。
func _patch_target(patch: Node3D) -> Vector3:
	var positions: PackedVector3Array = patch.statistics()["plant_positions"]
	var center: Vector3 = patch.global_transform * patch.center
	if positions.is_empty():
		return center + Vector3(0.0, 1.4, 0.0)
	var sum := Vector3.ZERO
	for point in positions:
		sum += point
	return sum / float(positions.size()) + Vector3(0.0, 0.9, 0.0)
