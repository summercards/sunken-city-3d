extends SceneTree
## 三种植被形态的**实拍 A/B**：确认巨藻与苔藓真的被渲染、真的读得出形态。
##
## ⚠️ 为什么要有这支：结构断言全绿时正式场景可以一张实拍都没有。
## 上一轮「墙面草躺在平台上」就是实拍抓到的 —— 生长仰角 62° 结构上完全合格，
## 拍出来却是「堆在窗台上」。形态改造（换图集 / 换网格 / 换着色器开关）尤其容易出
## 「断言全绿但屏幕上什么都没有」，所以必须拍。
##
## 做法：在正式场景里临时插入三丛（沙地长海带 / 沙地巨藻 / 墙面苔藓），同机位开 / 关各拍一张。
##   · 像素差证明真的被渲染（不是空 MultiMesh）；
##   · 人眼看图确认形态读得出来（巨藻是主茎 + 大叶，苔藓是贴面的斑）。
##
## ⚠️ 不能带 --headless：`await RenderingServer.frame_post_draw` 在 headless 下永远等不到 → exit 137。

const PATH := "res://scenes/underwater/sunroom_region.tscn"
const OUT := "res://outputs/_probe_kinds"
const Weed := preload("res://src/diving/seaweed_patch.gd")

## 沙地上的长海带参考丛（已存在于正式布置里的位置，用来和巨藻同框对比）。
const RIBBON_SITE := Vector3(-8, -22.30, -64)
## 巨藻丛：下层北侧大沙斑（NorthPlazaMeadow 旁边），上方要空。
##
## ⚠️ 位置由 `tools/_probe_kelp_sites.gd` 实测选定：街面 2511 个采样点里
## 头顶净空 ≥ 34 m 的 462 个（18.4%），四周水平净空也 ≥ 4.5 m 的 232 个；
## 本点头顶净空 60 m（打到 60 m 上限都没碰到东西）。
const KELP_SITE := Vector3(0, -22.62, -40)
## 苔藓丛：墙面（贴 WallCentre 的节点位置），贴墙。
## ⚠️ 必须用**节点 position** 而不是拍摄机位：WallCentre 的节点在 (6, -22.62, -24)，
## 而它的实拍机位在 (6.14, -16.79, -28.79) —— 拿机位当节点位置会四周打空、整丛 0 株。
const MOSS_SITE := Vector3(6, -22.62, -24)

var _checks := 0
var _failures := 0


func check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL ", label)
	print("[kinds] ", label, " = ", ok)


func _init() -> void:
	call_deferred("run")


func _wait_frames(count: int) -> void:
	for i in count:
		await process_frame
	for i in 6:
		await physics_frame


func _make_patch(parent: Node, patch_name: String, site: Vector3, config: Dictionary) -> Node3D:
	var patch: Node3D = Weed.new()
	patch.name = patch_name
	patch.position = site
	for key: String in config:
		patch.set(key, config[key])
	parent.add_child(patch)
	return patch


func _shoot(eye: Vector3, target: Vector3, file_name: String) -> Image:
	# ⚠️ 进度走 printerr（stderr 不缓冲）：进程被超时杀掉时 stdout 的缓冲会整段丢掉，
	# 上一轮挂住时日志里只剩最后一行，根本看不出卡在哪一步。
	printerr("[kinds] 拍 %s …" % file_name)
	var camera := Camera3D.new()
	camera.fov = 60.0
	root.add_child(camera)
	camera.look_at_from_position(eye, target, Vector3.UP)
	camera.current = true
	await _wait_frames(4)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(OUT + "/%s.png" % file_name)
	camera.queue_free()
	return image


func _diff(a: Image, b: Image) -> int:
	var total := 0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.06:
				total += 1
	return total


## 从 `from` 沿 `direction` 一直打，返回打中前的距离；打不到返回 200。
func _reach(space: PhysicsDirectSpaceState3D, from: Vector3, direction: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * 200.0, 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return 200.0
	return from.distance_to(hit["position"])


## 从 `target` 沿 `direction` 退到**视线无遮挡**为止，返回机位。
##
## ⚠️ 为什么不能写死机位：家园海底是沉没城市，「头顶净空够」和「视线通畅」是两回事 ——
## 上一版把机位写成 `KELP_SITE + (24, 6, 20)`，那个点在一栋楼里面，
## 实拍出来是一整面棕色墙，像素差只有 314（巨藻一株都看不见）。
## 所以机位必须**沿射线退到撞墙之前**，同时把退到的距离打出来，
## 距离太短说明这个方向本身就没空位，得换一个方向。
func _clear_eye(space: PhysicsDirectSpaceState3D, target: Vector3, direction: Vector3,
		max_distance: float, min_distance: float) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(target, target + direction * max_distance, 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hit := space.intersect_ray(query)
	var reach := max_distance
	if not hit.is_empty():
		reach = target.distance_to(hit["position"])
	var back := maxf(min_distance, reach - 1.5)
	print("[kinds]   机位方向 %s 可退 %.1f m（取 %.1f m）" % [str(direction.snapped(Vector3(0.1, 0.1, 0.1))), reach, back])
	return target + direction * back


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	await _wait_frames(8)

	var layout := scene.get_node_or_null("SeaweedLayout")
	check(layout != null, "正式场景里挂了 SeaweedLayout")
	if layout == null:
		print("[kinds] %d checks, %d failures" % [_checks, _failures])
		quit(1)
		return

	# 巨藻丛：20–32 m 高（用户口径「至少 20 米起步」），头顶要 34 m 净空。
	# ⚠️ `headroom` 必须 ≥ 株高上限 + 2：开小了叶片照样穿进头顶的骑楼 / 桥面。
	var kelp := _make_patch(layout, "_ProbeKelp", KELP_SITE, {
		"kind": 1, "radius": 7.0, "count": 9, "seed_value": 9101,
		"height_min": 20.0, "height_max": 32.0, "width_ratio": 0.26,
		"forms": PackedInt32Array([0, 1, 2]), "sand_only": false, "headroom": 34.0,
		"min_spacing": 3.2,
	})
	# 苔藓丛：墙面贴附，斑块直径 0.5–1.3 m。
	var moss := _make_patch(layout, "_ProbeMoss", MOSS_SITE, {
		"kind": 2, "radius": 5.0, "count": 26, "seed_value": 9202,
		"height_min": 0.5, "height_max": 1.3, "width_ratio": 1.0,
		"forms": PackedInt32Array([0, 1, 2, 3]), "sand_only": false, "wall_attach": true,
		"wall_min_height": 0.4, "wall_max_height": 6.0,
	})
	# 沙地苔藓：同一形态长在沙面上（三种地方都要能种）。
	var moss_sand := _make_patch(layout, "_ProbeMossSand", RIBBON_SITE + Vector3(6.0, 0.0, 6.0), {
		"kind": 2, "radius": 3.5, "count": 22, "seed_value": 9303,
		"height_min": 0.5, "height_max": 1.2, "width_ratio": 1.0,
		"forms": PackedInt32Array([0, 2, 3]), "sand_only": false,
	})
	await _wait_frames(30)

	var kelp_stats: Dictionary = kelp.statistics()
	var moss_stats: Dictionary = moss.statistics()
	var moss_sand_stats: Dictionary = moss_sand.statistics()
	print("[kinds] 巨藻 placed=%d rejected_headroom=%d tris=%s"
		% [int(kelp_stats["placed"]), int(kelp_stats["rejected_no_headroom"]), str(kelp_stats["triangles_per_plant"])])
	print("[kinds] 墙面苔藓 placed=%d rejected_wall=%d tris=%s"
		% [int(moss_stats["placed"]), int(moss_stats["rejected_wall"]), str(moss_stats["triangles_per_plant"])])
	print("[kinds] 沙地苔藓 placed=%d tris=%s"
		% [int(moss_sand_stats["placed"]), str(moss_sand_stats["triangles_per_plant"])])

	check(int(kelp_stats["placed"]) >= 4, "巨藻丛真的种上了（≥ 4 / %d）" % int(kelp_stats["placed"]))
	# 巨藻近景档必须是 24 段（2 对面片 × 24 段 × 2 三角面 = 96）。
	# 8 段的话 20–32 m 的株会折成硬折线，实拍读成「塑料片」。
	check(int(kelp_stats["triangles_per_plant"][0]) == 96,
		"巨藻近景档 24 段（96 三角面/株，实测 %d）" % int(kelp_stats["triangles_per_plant"][0]))
	check(int(moss_stats["placed"]) >= 12, "墙面苔藓丛真的种上了（≥ 12 / %d）" % int(moss_stats["placed"]))
	check(int(moss_sand_stats["placed"]) >= 10, "沙地苔藓丛真的种上了（≥ 10 / %d）" % int(moss_sand_stats["placed"]))
	# 苔藓每株只要 2 个三角面（平躺四边形，不分段）。
	check(int(moss_stats["triangles_per_plant"][0]) == 2,
		"苔藓每株只要 2 个三角面（实测 %d）" % int(moss_stats["triangles_per_plant"][0]))
	# 苔藓的生长方向就是命中面法线（完全贴面），不是 wall_lean 混合出来的斜向。
	var moss_ups: PackedVector3Array = moss_stats["plant_up_dirs"]
	var moss_normals: PackedVector3Array = moss_stats["plant_normals"]
	var flush := 0
	for i in mini(moss_ups.size(), moss_normals.size()):
		if moss_ups[i].dot(moss_normals[i]) > 0.999:
			flush += 1
	check(flush == moss_ups.size() and flush > 0,
		"墙面苔藓完全贴着面（生长方向 == 命中面法线，%d / %d）" % [flush, moss_ups.size()])

	# —— 诊断：株位外侧到底有多空 ——
	# 实拍里苔藓有一部分出现在**窗洞内的屋里墙上**（透过窗洞能看见）。
	# 三道判据（A 球 / B 水平 2 m / C 45° 上行 60 m）本来应该挡住「屋里」——
	# 这里逐株位量实际可达距离，看是判据没生效还是这些位置真的露天。
	var space := moss.get_world_3d().direct_space_state
	var side_reach: Array[float] = []
	var sky_reach: Array[float] = []
	var moss_positions_all: PackedVector3Array = moss_stats["plant_positions"]
	for i in moss_positions_all.size():
		var p := moss_positions_all[i]
		var n := moss_normals[i]
		var flat := Vector3(n.x, 0.0, n.z)
		if flat.length() < 0.01:
			continue
		flat = flat.normalized()
		var from := p + n * 0.3
		side_reach.append(_reach(space, from, flat))
		sky_reach.append(_reach(space, from, (flat + Vector3.UP).normalized()))
	if not side_reach.is_empty():
		side_reach.sort()
		sky_reach.sort()
		print("[kinds] 墙面苔藓外侧水平可达 中位 %.1f m / 最小 %.1f m；45° 上行可达 中位 %.1f m / 最小 %.1f m"
			% [side_reach[side_reach.size() / 2], side_reach[0], sky_reach[sky_reach.size() / 2], sky_reach[0]])
		var shallow := 0
		for r in side_reach:
			if r < 6.0:
				shallow += 1
		print("[kinds] 外侧水平净空 < 6 m 的株位 %d / %d（这些最可能是窗洞内壁 / 屋里）"
			% [shallow, side_reach.size()])

	# —— 实拍 A/B：巨藻 ——
	# 20–32 m 的株要退到 30 m 外才装得下整株。机位必须**沿射线退到撞墙之前** ——
	# 沉没城市里「头顶净空够」不等于「四周有地方站」（上一版机位在楼里，拍到一整面墙）。
	var kelp_space := kelp.get_world_3d().direct_space_state
	var kelp_target := KELP_SITE + Vector3(0.0, 13.0, 0.0)
	var kelp_eye := _clear_eye(kelp_space, kelp_target, Vector3(0.77, 0.19, 0.64).normalized(), 46.0, 30.0)
	var kelp_on := await _shoot(kelp_eye, kelp_target, "kelp_on")
	kelp.visible = false
	var kelp_off := await _shoot(kelp_eye, kelp_target, "kelp_off")
	kelp.visible = true
	var kelp_diff := _diff(kelp_on, kelp_off)
	check(kelp_diff >= 2500, "巨藻开/关像素差够大（%d ≥ 2500）" % kelp_diff)
	# 仰视机位：站在丛边、贴地往上看（玩家在海底的真实视角，参考图就是这个角度）。
	var up_eye := _clear_eye(kelp_space, KELP_SITE + Vector3(0.0, 1.6, 0.0), Vector3(0.76, 0.0, 0.65).normalized(), 16.0, 8.0)
	var up_target := KELP_SITE + Vector3(-2.0, 22.0, -3.0)
	var kelp_up_on := await _shoot(up_eye, up_target, "kelp_lookup_on")
	kelp.visible = false
	var kelp_up_off := await _shoot(up_eye, up_target, "kelp_lookup_off")
	kelp.visible = true
	var kelp_up_diff := _diff(kelp_up_on, kelp_up_off)
	check(kelp_up_diff >= 2500, "巨藻仰视开/关像素差够大（%d ≥ 2500）" % kelp_up_diff)

	# —— 实拍 A/B：墙面苔藓 ——
	var moss_positions: PackedVector3Array = moss_stats["plant_positions"]
	var moss_normals_world: PackedVector3Array = moss_stats["plant_normals"]
	var moss_target := MOSS_SITE + Vector3(0.0, 2.0, 0.0)
	if not moss_positions.is_empty():
		var sum := Vector3.ZERO
		for p in moss_positions:
			sum += p
		moss_target = sum / float(moss_positions.size())
	# ⚠️ 必须沿株位外法线的水平分量退后正对着墙看 —— 与 _probe_wall_visible.gd 同口径。
	var away := Vector3(0.0, 0.0, 1.0)
	if not moss_normals_world.is_empty():
		var sum_n := Vector3.ZERO
		for n in moss_normals_world:
			sum_n += Vector3(n.x, 0.0, n.z)
		if sum_n.length() > 0.01:
			away = sum_n.normalized()
	var moss_eye := moss_target + away * 9.0 + Vector3(0.0, 0.6, 0.0)
	var moss_on := await _shoot(moss_eye, moss_target, "moss_wall_on")
	moss.visible = false
	var moss_off := await _shoot(moss_eye, moss_target, "moss_wall_off")
	moss.visible = true
	var moss_diff := _diff(moss_on, moss_off)
	check(moss_diff >= 400, "墙面苔藓开/关像素差够大（%d ≥ 400）" % moss_diff)

	# —— 实拍 A/B：沙地苔藓 ——
	var sand_target := RIBBON_SITE + Vector3(6.0, 0.1, 6.0)
	var sand_eye := sand_target + Vector3(5.0, 3.2, 5.0)
	var sand_on := await _shoot(sand_eye, sand_target, "moss_sand_on")
	moss_sand.visible = false
	var sand_off := await _shoot(sand_eye, sand_target, "moss_sand_off")
	moss_sand.visible = true
	var sand_diff := _diff(sand_on, sand_off)
	check(sand_diff >= 300, "沙地苔藓开/关像素差够大（%d ≥ 300）" % sand_diff)

	print("[kinds] %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
