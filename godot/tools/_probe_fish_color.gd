extends SceneTree
## 量化「鱼身的固有色在实拍里保住了多少」—— 用户要的是**色彩**，
## 结构断言（全绿）完全不能说明这件事：12-10 实拍里深红笛鲷读成暗红褐、
## 琥珀雀鲷读成暗橙、落日蝶鱼读成芥末黄，而全部结构断言都是绿的。
##
## 口径：同一机位开 / 关鱼群拍两张，像素差里的鱼身像素就是「这条鱼在屏上长什么样」。
## 在鱼身像素里只挑**主色像素**（色相离固有色近、且不是灰白的那部分），拿它的平均色相 /
## 饱和度和鱼种表里的固有色比：
##   · 饱和度保持率 = 主色像素饱和度 / 固有色饱和度
##   · 色相差 = 主色像素色相 − 固有色色相（度，环上最短距离）
##   · 主色占比 = 主色像素数 / 鱼身像素数（防止「只剩一小块颜色」也算过）
##
## ⚠️ 口径**不能**是整条鱼的平均色：鱼身是背色 + 白腹 + 鳍色 + 条纹 + 黑眼的拼合，
## 白腹占掉将近一半面积，平均下来饱和度天然被稀释一半 —— 12-10 实拍里金花鮨
## （黄身紫鳍）肉眼读得非常清楚，整鱼平均却只有 32% 保持率，于是被判红。
## 和「成群度不能只量平均最近邻」是同一个坑：**平均值抹掉了分布**。
##
## ⚠️ 只对**暖色**鱼做硬判据：依据鱼种的身体底色识别暖色，不依赖材质亮度。
## 而且冷色的固有色饱和度本来就很低（银白 0.34），饱和度保持率对它们没意义。

const PATH := "res://scenes/underwater/sunroom_region.tscn"
const OUT := "res://outputs/_probe_fish_color"
const FREEZE_TIME := 3.7
const CLOSE_DISTANCE := 4.0
const PIXEL_EPSILON := 0.02
const SpeciesLib = preload("res://src/diving/fish_species.gd")

## 暖色鱼的硬判据：主色饱和度保持率下限、主色占比下限。
const MIN_SATURATION_KEEP := 0.55
const MIN_BODY_SHARE := 0.20
## 主色像素的样本下限：0.13–0.15 m 的小鱼在 4 m 处只有几十像素，样本太少不做判据。
const MIN_BODY_PIXELS := 40
## 「主色像素」的定义：色相离固有色不超过 HUE_WINDOW_DEG，
## 且饱和度不低于固有色的 SATURATION_FLOOR_RATIO 倍（排除白腹 / 灰鳍 / 条纹）。
const HUE_WINDOW_DEG := 45.0
const SATURATION_FLOOR_RATIO := 0.35

var checks := 0
var failures := 0
var _scene: Node3D
var _camera: Camera3D
var _paths: Node3D
var _emitters: Array = []
var _space: PhysicsDirectSpaceState3D


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)
	print("[fish-color] ", label, " = ", ok)


func _init() -> void:
	call_deferred("run")


func _freeze_recursive(node: Node) -> void:
	node.set_process(false)
	node.set_physics_process(false)
	for child in node.get_children():
		_freeze_recursive(child)


func _freeze_world() -> void:
	_freeze_recursive(_scene)
	var atmosphere := _scene.get_node_or_null("Atmosphere")
	if atmosphere != null:
		atmosphere.set("autonomous", false)
		atmosphere.call("sample", 0.001)
	_scene.call("sample_underwater_optical_time", FREEZE_TIME)
	preload("res://src/diving/uw_materials.gd").freeze_time(FREEZE_TIME)


func _visible_world(emitter: Node) -> Array[Transform3D]:
	var agents: Array = emitter.get("_agents")
	var local: Array[Transform3D] = emitter.call("agent_transforms", FREEZE_TIME)
	var out: Array[Transform3D] = []
	for i in mini(agents.size(), local.size()):
		if float(emitter.call("_fade", agents[i], FREEZE_TIME)) <= 0.0:
			continue
		out.append(emitter.global_transform * local[i])
	return out


func _clear_eye(target: Vector3, preferred: Vector3, distance: float) -> Vector3:
	var clearance := SphereShape3D.new()
	clearance.radius = 1.2
	var flat := Vector3(preferred.x, 0.0, preferred.z)
	if flat.length() < 0.001:
		flat = Vector3(0.0, 0.0, 1.0)
	var direction := flat.normalized()
	for attempt: int in 24:
		var candidate: Vector3 = target \
			+ direction.rotated(Vector3.UP, deg_to_rad(15.0 * attempt)) * distance \
			+ Vector3(0.0, 0.6, 0.0)
		var probe := PhysicsShapeQueryParameters3D.new()
		probe.shape = clearance
		probe.transform = Transform3D(Basis.IDENTITY, candidate)
		probe.collision_mask = 1
		if not _space.intersect_shape(probe, 1).is_empty():
			continue
		var ray := PhysicsRayQueryParameters3D.create(candidate, target, 1)
		if not _space.intersect_ray(ray).is_empty():
			continue
		return candidate
	return Vector3(INF, INF, INF)


func _capture(eye: Vector3, target: Vector3, file_name: String) -> Image:
	_camera.global_position = eye
	_camera.look_at(target)
	_camera.make_current()
	_scene.call("_update_underwater_view")
	for emitter in _emitters:
		emitter.call("sample", FREEZE_TIME)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image != null and not image.is_empty() and file_name != "":
		image.save_png(OUT + "/" + file_name + ".png")
	return image


## 鱼身像素的统计结果：
##   · `all_count`  —— 腐蚀后的鱼身像素总数
##   · `body_color` —— **主色像素**的平均色（色相离固有色近、且不是灰白的那部分）
##   · `body_count` —— 主色像素数
##
## ⚠️ 口径不能是「整条鱼的平均色」：鱼身是背色 + 白腹 + 鳍色 + 条纹 + 黑眼的拼合，
## 白腹占掉将近一半面积，平均下来饱和度天然被稀释一半 —— 12-10 实拍里金花鮨
## （黄身紫鳍）肉眼读得非常清楚，整鱼平均却只有 32% 保持率，于是被判红。
## 和「成群度不能只量平均最近邻」是同一个坑：**平均值抹掉了分布**。
##
## ⚠️ 必须做**一次腐蚀**：只看「自己与上下左右四邻都在鱼身里」的像素。
## 抗锯齿边缘那一圈像素是鱼与水色的混合色，饱和度天然很低；
## 0.13–0.20 m 的小鱼在 4 m 处只有 35–48 px，边缘像素能占到三分之一以上，
## 不腐蚀的话量出来的饱和度是「边缘有多窄」而不是「鱼身颜色保住多少」。
func _fish_pixels(on_image: Image, off_image: Image, body: Color) -> Dictionary:
	var empty := {"all_count": 0, "body_color": Color(0, 0, 0, 0), "body_count": 0}
	if on_image == null or off_image == null or on_image.is_empty():
		return empty
	var left := on_image.duplicate() as Image
	var right := off_image.duplicate() as Image
	left.convert(Image.FORMAT_RGBA8)
	right.convert(Image.FORMAT_RGBA8)
	var width := left.get_width()
	var height := left.get_height()
	var da := left.get_data()
	var db := right.get_data()
	if da.size() != db.size():
		return empty
	var threshold := int(PIXEL_EPSILON * 255.0)
	# 第一遍：哪些像素「开了鱼群才有」。
	var mask := PackedByteArray()
	mask.resize(width * height)
	for y in height:
		for x in width:
			var i := (y * width + x) * 4
			if absi(int(da[i]) - int(db[i])) > threshold \
					or absi(int(da[i + 1]) - int(db[i + 1])) > threshold \
					or absi(int(da[i + 2]) - int(db[i + 2])) > threshold:
				mask[y * width + x] = 1
	# 第二遍：只统计四邻也都在鱼身里的像素（去掉抗锯齿边缘），
	# 并在其中分出「主色像素」。
	var saturation_floor := body.s * SATURATION_FLOOR_RATIO
	var all_count := 0
	var body_count := 0
	var sum := Vector3.ZERO
	for y in range(1, height - 1):
		for x in range(1, width - 1):
			var k := y * width + x
			if mask[k] == 0:
				continue
			if mask[k - 1] == 0 or mask[k + 1] == 0 \
					or mask[k - width] == 0 or mask[k + width] == 0:
				continue
			all_count += 1
			var i := k * 4
			var pixel := Color(float(da[i]), float(da[i + 1]), float(da[i + 2])) / 255.0
			# 主色判据：色相在窗口内，且饱和度没掉到灰白（白腹 / 灰鳍 / 黑眼都排除）。
			if pixel.s >= saturation_floor \
					and _hue_gap(pixel.h * 360.0, body.h * 360.0) <= HUE_WINDOW_DEG:
				sum += Vector3(pixel.r, pixel.g, pixel.b)
				body_count += 1
	if all_count == 0 or body_count == 0:
		return {"all_count": all_count, "body_color": Color(0, 0, 0, 0), "body_count": body_count}
	return {
		"all_count": all_count,
		"body_color": Color(sum.x / body_count, sum.y / body_count, sum.z / body_count, 1.0),
		"body_count": body_count,
	}


## 色相环上两个角度的最短距离（度）。
static func _hue_gap(a: float, b: float) -> float:
	var gap: float = fposmod(absf(a - b), 360.0)
	return gap if gap <= 180.0 else 360.0 - gap


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_scene = (load(PATH) as PackedScene).instantiate()
	root.add_child(_scene)
	for i in 8:
		await process_frame
	for i in 6:
		await physics_frame
	_paths = _scene.get_node_or_null("FishPaths")
	_camera = _scene.get_node("Camera")
	if _paths == null:
		check(false, "正式场景里挂了 FishPaths")
		_finish()
		return
	for i in 30:
		await physics_frame
		await process_frame
	_freeze_world()
	_space = _scene.get_world_3d().direct_space_state
	for route in _paths.get_children():
		var emitter := route.get_node_or_null("Emitter")
		if emitter != null:
			emitter.set("autonomous", false)
			_emitters.append(emitter)

	var warm_checked := 0
	var worst_keep := 1.0
	var worst_drift := 0.0
	var worst_route := ""
	for emitter in _emitters:
		var route_name: String = emitter.get_parent().name
		var species_id := String(emitter.get("species"))
		var species: Dictionary = SpeciesLib.get_species(species_id)
		var body: Color = species["body"]
		var warm := body.r > body.b and body.r >= body.g and body.s > 0.35
		var world: Array[Transform3D] = _visible_world(emitter)
		if world.is_empty():
			continue
		var centroid := Vector3.ZERO
		for xform in world:
			centroid += xform.origin
		centroid /= float(world.size())
		var focus := world[0]
		for xform in world:
			if xform.origin.distance_to(centroid) < focus.origin.distance_to(centroid):
				focus = xform
		var heading := -focus.basis.z.normalized()
		var side := heading.cross(Vector3.UP)
		if side.length() < 0.001:
			side = Vector3(1.0, 0.0, 0.0)
		var eye := _clear_eye(focus.origin, side.normalized(), CLOSE_DISTANCE)
		if is_inf(eye.x):
			continue
		var on_image := await _capture(eye, focus.origin, "%s_on" % route_name)
		# 邻近路线可能是不同鱼种；只切换当前发射器，避免把其他鱼色算进分母。
		emitter.hide()
		var off_image := await _capture(eye, focus.origin, "")
		emitter.show()
		var stats: Dictionary = _fish_pixels(on_image, off_image, body)
		var all_count: int = stats["all_count"]
		var body_count: int = stats["body_count"]
		if all_count < 20:
			print("[fish-color] %s 鱼身像素太少（%d），跳过" % [route_name, all_count])
			continue
		var shot: Color = stats["body_color"]
		var colored_share := float(body_count) / float(all_count)
		var keep := shot.s / maxf(body.s, 0.001)
		var drift := _hue_gap(shot.h * 360.0, body.h * 360.0)
		print("[fish-color] %-16s %-18s 固有色 h=%3.0f s=%.2f | 主色 h=%3.0f s=%.2f 保持 %.0f%% 漂移 %4.1f° | 主色占 %3.0f%% | 像素=%d/%d" % [
			route_name, species_id, body.h * 360.0, body.s, shot.h * 360.0, shot.s,
			keep * 100.0, drift, colored_share * 100.0, body_count, all_count])
		# 冷色鱼只记录、不设硬判据：它们的固有色饱和度本来就很低（银白 0.34），
		# 饱和度保持率对它们没有意义。
		if not warm:
			continue
		warm_checked += 1
		if keep < worst_keep:
			worst_keep = keep
			worst_route = route_name
		worst_drift = maxf(worst_drift, drift)
		# 两条判据各管一种失败：
		#   · 主色占比 —— 色相被洗偏（黄读成青）时窗口里几乎没有像素，占比塌到 0；
		#   · 饱和度保持 —— 主色还在但被水色冲淡（读成灰）。
		# 色相漂移不再单列判据：主色像素本身就是按「色相在窗口内」挑出来的，
		# 窗口内漂移必然 ≤ HUE_WINDOW_DEG，单列只会重复计一条恒真的检查。
		check(body_count >= MIN_BODY_PIXELS and colored_share >= MIN_BODY_SHARE,
			"%s 屏上读得出固有色（主色占 %.0f%% ≥ %.0f%%，%d 像素）" % [
				route_name, colored_share * 100.0, MIN_BODY_SHARE * 100.0, body_count])
		check(keep >= MIN_SATURATION_KEEP,
			"%s 暖色饱和度保得住（%.0f%% ≥ %.0f%%）" % [route_name, keep * 100.0, MIN_SATURATION_KEEP * 100.0])

	check(warm_checked >= 5, "至少 5 条暖色路线被量化（%d）" % warm_checked)
	print("[fish-color] 暖色最差：%s 饱和度保持 %.0f%%，最大色相漂移 %.1f°" % [
		worst_route, worst_keep * 100.0, worst_drift])
	_finish()


func _finish() -> void:
	print("[fish-color] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
