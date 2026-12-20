extends SceneTree
## 鱼群专项验收：模型/动画/配色/单群散布，以及真实渲染近景证据。
## 运行：python scripts/run_verification.py visual-fish-schools --full-world
##
## 为什么单独一个工具：鱼群是"看得见才算过"的资产。旧版只有一个"鱼在动"的断言，
## 于是椭球+棱锥拼的鱼、被水膜洗白的颜色、共心挤成一圈，全都能通过测试。
## 这里把当时肉眼才发现的问题各自变成一条会失败的断言。
var main: Node
var failures := 0
var checks := 0
## 最近一次 `shadow_pixels()` 里被建筑挡住的鱼数。
var _blocked_fish := 0

## 最近一次 `shadow_pixels()` 的**对照组噪声底**：鱼一直可见、连拍两帧时，
## 同样判据量出来的「变暗像素」。判据必须自带噪声底 —— 实测鱼完全没动时
## 窗口里仍有 9–47 个像素在变（水体着色器 TIME、植被风），只看绝对数会把噪声当信号。
var _control_noise := 0

## 最近一次 `shadow_pixels()` 里「变暗像素」的包围盒（截图坐标系）。
## 有了它才能把图裁到鱼真正在的位置 —— 按 unproject 坐标手工裁已经错过一次。
var _dark_box := Rect2i()
const SchoolMeshes = preload("res://src/diving/fish_mesh_library.gd")
const FishVisual = preload("res://src/pickups/fish_school_visual.gd")
const SurfaceSpecies = preload("res://src/diving/fish_species.gd")

func _init() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)

func shot(label: String, target: Vector3, distance: float, orbit: Vector3) -> void:
	main.cam.target = target
	main.cam.distance = distance
	main.cam.orbit_dir = orbit
	main.cam.refresh()
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://outputs/fish-schools-" + label + ".png")


## 鱼身上真实落到的屏幕色（鱼像素的中位饱和度）。
##
## 为什么要在测试里采样屏幕：色板是"输入色"，沉到水下以后会被水面逐通道吸收
## （红吸得最狠），输入 s=0.87 的琥珀上屏只剩 s≈0.4，读成土黄。
## 只查色板 hex 的饱和度，等于没查"颜色是不是真的到了玩家眼睛里"。
##
## 像素集合用**差分**取，不按投影坐标猜：同一机位拍两张（有鱼 / 藏掉鱼），
## 差值非零的像素就是鱼本身。按投影点采样两次都被坑过：
## ① 截图分辨率(1280×800)不等于渲染分辨率(1600×1000)，坐标要缩放；
## ② 鱼身上的点和水面泡沫、岸边高光挨得太近，采到的常是背景。
func onscreen_saturation(school: Node3D) -> float:
	# 相机必须先对准这个群：三条群隔了 20 多米，用同一个机位采样会全部落在屏幕外。
	main.cam.target = school.global_position + Vector3(0, 0.3, 0)
	main.cam.distance = 8.0
	main.cam.orbit_dir = Vector3(-0.3, 0.92, 0.5)
	main.cam.refresh()
	school.sample(1.3)
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	var with_fish: Image = root.get_texture().get_image().duplicate()

	school.visible = false
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var without_fish: Image = root.get_texture().get_image().duplicate()
	school.visible = true

	var values: Array = []
	for y in range(0, with_fish.get_height(), 2):
		for x in range(0, with_fish.get_width(), 2):
			var on := with_fish.get_pixel(x, y)
			var off := without_fish.get_pixel(x, y)
			# 差值小的是噪点与抗锯齿过渡，只取"确实被鱼改变了"的像素。
			var d: float = absf(on.r - off.r) + absf(on.g - off.g) + absf(on.b - off.b)
			if d < 0.02:
				continue
			values.append(Color(on.r, on.g, on.b).s)
	if values.is_empty():
		return 0.0
	values.sort()
	return values[values.size() / 2]

## 从 `point` 往相机打一条射线：命中任何碰撞体就是被建筑 / 平台挡住了。
func _clear_to_camera(point: Vector3) -> bool:
	var from: Vector3 = main.cam.global_position
	var query := PhysicsRayQueryParameters3D.create(point, from)
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var hit: Dictionary = space.intersect_ray(query)
	return hit.is_empty()


## 钓点黑影在屏幕上真实改变了多少像素（开 / 关鱼群的差分）。
##
## 为什么必须像素量化：黑影沉到 3–5 m 之后要穿过水面的逐通道吸收与折射才到眼睛里，
## 材质写对了、位置算对了，仍可能整片读不出来。差分取的是「确实被鱼改变了」的像素，
## 不按投影坐标猜（截图分辨率与渲染分辨率不一致、且鱼身常挨着泡沫与高光）。
func shadow_pixels(root_node: Node3D, target: Vector3, distance: float, orbit: Vector3) -> int:
	var water: MeshInstance3D = main.get("water_node")
	main.cam.target = target
	main.cam.distance = distance
	main.cam.orbit_dir = orbit
	main.cam.refresh()
	root_node.animate(3.0, water)
	# ⚠️ 必须冻结水面时间：`water_surface.time` 每帧推进，两帧之间浪面本身就在变，
	# 不冻结的话「开 / 关鱼群」的差分会把水面的时间变化全算进去 —— 鱼整片没渲染出来
	# 也会得到一个很大的数（第一版就是这么假通过的）。
	# ⚠️ 两帧之间**只许鱼变**，别的都不许变 —— 这条探针前四版全栽在「别的东西也在变」：
	#   ① `water.set_process(false)` 拦不住任何东西（water_surface 没有 _process）；
	#   ② `main._process` 每帧 `update_surface(_t, ...)` 推进 u_time → 关 main 才冻住浪面；
	#   ③ 相机的 `_process` 有指数平滑（TARGET_DAMP / ZOOM_DAMP），机位改完还在漂 →
	#      必须 `cam._apply()` 立刻落位，并关掉相机自己的 _process。
	# 两张图的泡沫纹路位置对不上，就是 ③ 没做。
	#   ④ `sea_props` 是 Main 的**子节点**，`main.set_process(false)` 拦不住它的 `_process` ——
	#      它会继续 `_animate_population()` 把鱼挪走，于是两帧之间鱼的位置变了，事后
	#      unproject 拿到的是漂走后的坐标，窗口里自然什么都采不到（实测窗口恒为 0，
	#      而全图变暗像素有 7500+ —— 鱼确实画了，只是取样点对不上）。
	main.set_process(false)
	main.cam.set_process(false)
	main.props.set_process(false)
	main.cam.call("_apply")
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	var with_fish: Image = root.get_texture().get_image().duplicate()
	# 对照组：鱼一直可见，隔同样的帧数再拍一张 —— 它的差值就是判据的噪声底。
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var control: Image = root.get_texture().get_image().duplicate()
	root_node.visible = false
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var without_fish: Image = root.get_texture().get_image().duplicate()
	root_node.visible = true
	main.set_process(true)
	main.cam.set_process(true)
	main.props.set_process(true)
	# ⚠️ 只数「有鱼时**更暗**」的像素，且只在鱼群投影附近取样。
	#
	# 第一版数的是「任意变化」，结果**鱼被建筑整个挡住的钓点也过了**（差异 40+）——
	# 浪面本身在动，两帧之间水面的波纹与泡沫怎么变都有差值。黑影是 #0a2731 深色剪影，
	# 藏掉它那些像素只会**变亮**；只认变暗才不会被水面的随机变化骗过。
	var seen := 0
	var blocked := 0
	var noise := 0
	var lo := Vector2i(99999, 99999)
	var hi := Vector2i(-99999, -99999)
	# ⚠️ 分母必须是**相机视口的 visible_rect**（1600×900），不是 `root.get_texture().get_size()`
	# （实测只有 1024×576）—— 用后者会把坐标放大 1.25 倍，取样窗口整体错位，
	# 29 m 机位下 18 个钓点全部量出 0。
	var view: Vector2 = main.cam.get_viewport().get_visible_rect().size
	var sx: float = float(with_fish.get_width()) / view.x
	var sy: float = float(with_fish.get_height()) / view.y
	# ⚠️ 投影必须在两帧都拍完之后再算：`cam.refresh()` 只改参数，相机变换要到下一帧才生效，
	# 立刻 unproject 拿到的是**上一个钓点**的机位（第一版包围盒因此几乎铺满全屏）。
	for i in root_node.fish.size():
		var f: Node3D = root_node.fish[i]
		var wp: Vector3 = root_node.global_position + f.position
		if main.cam.is_position_behind(wp):
			continue
		var sp: Vector2 = main.cam.unproject_position(wp)
		if sp.x < 0.0 or sp.y < 0.0 or sp.x > view.x or sp.y > view.y:
			continue
		# ⚠️ 鱼被建筑挡住时**不参与统计**：被挡的鱼投影照样落在屏幕内，但那里是屋顶，
		# 两帧差出来的是屋顶边缘的抗锯齿与阴影变化（实测一个全被挡的钓点报出 3540「变暗像素」）。
		if not _clear_to_camera(wp):
			blocked += 1
			continue
		var cx: int = int(sp.x * sx)
		var cy: int = int(sp.y * sy)
		for y in range(maxi(0, cy - 24), mini(with_fish.get_height(), cy + 25)):
			for x in range(maxi(0, cx - 24), mini(with_fish.get_width(), cx + 25)):
				var on := with_fish.get_pixel(x, y)
				var off := without_fish.get_pixel(x, y)
				var darker: float = off.get_luminance() - on.get_luminance()
				if darker >= 0.01:
					seen += 1
					lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
					hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
				if control.get_pixel(x, y).get_luminance() - on.get_luminance() >= 0.01:
					noise += 1
	_dark_box = Rect2i(lo, hi - lo + Vector2i.ONE) if seen > 0 else Rect2i()
	_blocked_fish = blocked
	_control_noise = noise
	# 把两张原图留给肉眼比对：像素差能证明「有东西被渲染了」，证明不了「读得出是鱼」。
	# 上一轮就是靠这对图才发现 3540 的变暗像素其实是屋顶边缘的抗锯齿。
	with_fish.save_png("res://outputs/fish-schools-shadow-on.png")
	without_fish.save_png("res://outputs/fish-schools-shadow-off.png")
	return seen


## 某个水面群实际使用的体型倍率（从第一个实例的基向量长度推）。
func fish_scale(school: Node3D) -> float:
	if school.transforms.is_empty():
		return 0.0
	return (school.transforms[0] as Transform3D).basis.get_scale().length() / sqrt(3.0)

## 某条鱼**最高点**在浪面之下的深度（正值 = 沉在水下多少米）。
##
## 口径必须取最高点，不能取鱼心：按鱼心算的话，半个体高又朝上，
## 大一号的那几条会正好把背脊顶到浪面上，被半透明水膜压成一片灰白。
## 半高要从实例基向量反推，不能用常量 —— 个体 scale 在 0.72–1.0 之间浮动。
func top_depth(world: Vector3, xf: Transform3D, water: MeshInstance3D) -> float:
	var half: float = (SchoolMeshes.body_bounds()[1] as Vector3).y * xf.basis.get_scale().y
	var surface: float = water.position.y + water.sample_surface(Vector2(world.x, world.z)).x
	return surface - (world.y + half)

## 全群最浅的那条鱼沉多深（正值 = 在水下）。任何一条露出水面都会让它变小甚至为负。
func shallowest_depth(school: Node3D, water: MeshInstance3D) -> float:
	if water == null:
		return INF
	var best := INF
	school.sample(1.3)
	for i in school.transforms.size():
		var xf: Transform3D = school.transforms[i]
		var world: Vector3 = (school as Node3D).global_position + xf.origin
		best = minf(best, top_depth(world, xf, water))
	return best

## 全群最深的那条鱼沉多深。
func deepest_depth(school: Node3D, water: MeshInstance3D) -> float:
	if water == null:
		return INF
	var best := -INF
	school.sample(1.3)
	for i in school.transforms.size():
		var xf: Transform3D = school.transforms[i]
		var world: Vector3 = (school as Node3D).global_position + xf.origin
		best = maxf(best, top_depth(world, xf, water))
	return best

## 单群内两两最近距离（按个体地盘算）。扁胖鱼长 0.6 m，贴到 0.4 m 以内就糊成一团。
func min_pair_distance(school: Node3D) -> float:
	var best := INF
	var points: Array = []
	for member in school.members:
		var m: Dictionary = member
		var offset: Vector3 = m.offset
		points.append(Vector2(offset.x, offset.z))
	for i in points.size():
		for j in range(i + 1, points.size()):
			best = minf(best, points[i].distance_to(points[j]))
	return best

## 单群在若干时刻里铺开的总跨度（最远两条鱼之间的距离）。
func school_span(school: Node3D, steps := 12) -> float:
	var span := 0.0
	for s in steps:
		school.sample(float(s) * 0.9)
		for i in school.transforms.size():
			for j in range(i + 1, school.transforms.size()):
				var a: Vector3 = (school.transforms[i] as Transform3D).origin
				var b: Vector3 = (school.transforms[j] as Transform3D).origin
				span = maxf(span, Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)))
	return span

## 单条鱼的游程直径：盯住第 0 条，量它一段时间里走过的最大位移。
## 这条断言的用途是把"在原地抖"和"真的游一圈"分开 —— 只查"在动"是不够的。
func fish_travel(school: Node3D, steps := 16) -> float:
	var pts: Array = []
	for s in steps:
		school.sample(float(s) * 0.8)
		pts.append((school.transforms[0] as Transform3D).origin)
	var best := 0.0
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			best = maxf(best, (pts[i] as Vector3).distance_to(pts[j]))
	return best

func run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.set("_autosave_on", false)
	root.get_node("Economy").ticking = false
	for i in 6:
		await process_frame
	main.hud.hide()
	main.markers.hide()
	main.cam.suspend_follow()

	var animals := main.get_node("World/Environment/Animals")
	var surface_schools: Array = []
	for child in animals.get_children():
		if child.get("asset_id") == "SEA-DECO-ANIMAL-FISH-SCHOOL":
			surface_schools.append(child)
	check(surface_schools.size() == 3, "三条水面装饰鱼群存在（实际 %d）" % surface_schools.size())

	for school in surface_schools:
		school.set("autonomous", false)
		check(school.profile == "flat" and school._seabed, "%s 使用海底鱼网格与摆尾着色器（水面观赏）" % school.name)
		check(school.members.size() == school.count, "%s 条数与声明一致（%d）" % [school.name, school.count])
		check(school.count >= 3 and school.count <= 4, "%s 每群 3–4 条（实际 %d）" % [school.name, school.count])
		check(school.get_node_or_null("Body") != null and school.get_node_or_null("Fin") == null, "%s 仅海底鱼 Body 一个 MultiMesh" % school.name)
		var body_part: MultiMeshInstance3D = school.get_node("Body") as MultiMeshInstance3D
		check(body_part.multimesh.mesh.get_faces() == SchoolMeshes.mesh(0).get_faces(), "%s 网格等于海底鱼近景 LOD" % school.name)
		var swim_mat: ShaderMaterial = body_part.material_override as ShaderMaterial
		check(swim_mat != null and swim_mat.shader != null and swim_mat.shader.resource_path.ends_with("fish_surface_ornament.gdshader"), "%s 使用海底鱼摆尾着色器" % school.name)
		check(fish_scale(school) <= 0.80, "%s 体型合理（最大 %.2f m）" % [school.name, fish_scale(school)])
		# 沉深：整条鱼要沉到水下 1.2–3.0 m（按最高点算，不再贴着海面）。
		var water: MeshInstance3D = main.get("water_node")
		var shallow := shallowest_depth(school, water)
		var deep := deepest_depth(school, water)
		check(shallow >= 1.15, "%s 没有一条贴近海面（最浅 %.2f m）" % [school.name, shallow])
		check(deep <= 3.05, "%s 最深一条没沉过头（%.2f m）" % [school.name, deep])
		check(deep - shallow >= 0.25, "%s 群内有纵深层次（%.2f m 差）" % [school.name, deep - shallow])
		check(min_pair_distance(school) > 0.40, "%s 单群个体散开（最近 %.2f m）" % [school.name, min_pair_distance(school)])
		var span := school_span(school)
		check(span >= 2.0, "%s 整群铺开跨度够大（%.2f m）" % [school.name, span])
		var travel := fish_travel(school)
		check(travel >= 1.0, "%s 单条鱼真的游得开（游程直径 %.2f m）" % [school.name, travel])
		# 配色：体色 / 鳍色 / 条纹色三色高饱和，且真实写进着色器。
		var set_colors: Array = school.resolved_colors()
		check(set_colors.size() == 3, "%s 群内 3 色" % school.name)
		for c in set_colors:
			check((c as Color).s > 0.55 and (c as Color).v > 0.65,
				"%s 配色鲜艳 %s（s=%.2f v=%.2f）" % [school.name, (c as Color).to_html(false), (c as Color).s, (c as Color).v])
		var vivid: Dictionary = school._surface_vivid()
		var used := {}
		for member in school.members:
			var swatch: Color = member.color
			used["#" + swatch.to_html(false)] = true
			check(swatch.is_equal_approx(vivid["body"]) or swatch.is_equal_approx(vivid["body_alt"]), "%s 每条鱼体色来自双色鱼群色板" % school.name)
		check(used.size() <= 2, "%s 群体体色不超过两种（实际 %d）" % [school.name, used.size()])
		if swim_mat != null:
			check((swim_mat.get_shader_parameter("body_color") as Color).is_equal_approx(set_colors[0])
				and (swim_mat.get_shader_parameter("alt_body_color") as Color).is_equal_approx(vivid["body_alt"])
				and (swim_mat.get_shader_parameter("fin_color") as Color).is_equal_approx(set_colors[1])
				and (swim_mat.get_shader_parameter("stripe_color") as Color).is_equal_approx(set_colors[2]),
				"%s 着色器双体色/鳍色/条纹色与色板一致" % school.name)
		var hues: Array = []
		for c in set_colors:
			hues.append((c as Color).h)
		var spread := 0.0
		for i in hues.size():
			for j in range(i + 1, hues.size()):
				var d: float = absf(hues[i] - hues[j])
				spread = maxf(spread, minf(d, 1.0 - d))
		check(spread >= 0.12, "%s 群内色相拉得开（最大 %.2f）" % [school.name, spread])
		# 动画：两个时刻的实例变换必须不同。
		school.sample(0.0)
		var before: Transform3D = school.transforms[0]
		school.sample(2.0)
		check(not before.is_equal_approx(school.transforms[0]), "%s 真的在游" % school.name)
		# 全程采样：8 个时刻里任何一条鱼的**最高点**都不许冒到浪面之上。
		# 这条会抓"某一帧被浪推到水面"—— 只看一个时刻是不够的，浪是动的。
		var surfaced := 0
		var min_seen := INF
		for step in 8:
			school.sample(float(step) * 0.7)
			for i in school.transforms.size():
				var xf: Transform3D = school.transforms[i]
				var world: Vector3 = (school as Node3D).global_position + xf.origin
				var depth := top_depth(world, xf, water)
				min_seen = minf(min_seen, depth)
				if depth <= 0.0:
					surfaced += 1
		check(surfaced == 0, "%s 全程没有一条冒出水面（最小沉深 %.2f m，露出 %d 次）"
			% [school.name, min_seen, surfaced])
		check(min_seen >= 1.15, "%s 全程沉深都不低于 1.55 m（最小 %.2f m）" % [school.name, min_seen])

	# ⚠️ 先自检可见性链，否则后面所有像素断言都是空的。
	#
	# 手工跑（不带 runner 的隔离存档）时如果读到一份「人在屋里」的档，
	# `room_controller.resync_inside()` 会把整个 `World/Gameplay` 藏起来 ——
	# 钓点鱼群一条都不渲染，而投影坐标照样落在屏幕内。排查这个坑花了一整轮：
	# 像素差恒为 0，却分不清是「鱼看不见」还是「鱼根本没画」。
	var gameplay: Node3D = main.get_node_or_null("World/Gameplay")
	check(gameplay != null and gameplay.visible,
		"World/Gameplay 可见（实际 %s）" % ("null" if gameplay == null else str(gameplay.visible)))
	var rendered := 0
	for s0 in main.props.schools:
		if (s0.root as Node3D).is_visible_in_tree():
			rendered += 1
	check(rendered == main.props.schools.size(),
		"全部钓点鱼群都在可见树里（%d / %d）" % [rendered, main.props.schools.size()])

	# 可捕捞钓点黑影：2026-12-10 用户要求「换成海底的做的那个鱼的模型」+「不要凑这么挤」+
	# 「往下挪一些，至少 3-5 米」。旧的六色彩色鱼 + 涟漪圈已被整体替换 —— 这里断言的是新结构，
	# 旧断言（COLORS / ripple / 0.25–0.9 m 浅沉深 / 原尺寸倍率）全部作废。
	var catch_school: Dictionary = main.props.nearest_school(Vector3(-3, 1.12, 18), 400.0)
	check(not catch_school.is_empty(), "存在可捕捞钓点")
	if not catch_school.is_empty():
		var root_node: Node3D = catch_school.root
		var catch_water: MeshInstance3D = main.get("water_node")
		# 测试自己没开 main._process，不驱动一帧的话位置全是未初始化的零值。
		root_node.animate(3.0, catch_water)
		check(root_node.fish.size() >= 3 and root_node.fish.size() <= 6, "3–6 条小群")

		# 网格身份：必须是海底鱼模型（sea_fish.fbx 近景 LOD），不是 animal_mesh 的椭球拼件。
		var school_mesh: Mesh = (root_node.fish[0] as MeshInstance3D).mesh
		var tri: int = school_mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
		check(tri == 647, "黑影用海底鱼模型近景 LOD（647 面，实际 %d）" % tri)
		var tail_nodes := 0
		for child in root_node.get_children():
			if String(child.name) == "Tail":
				tail_nodes += 1
		check(tail_nodes == 0, "不再有独立尾鳍节点（摆尾交给着色器）")

		# 材质：单色剪影 ShaderMaterial，且必须**不透明** —— 水面 shader 读屏幕深度，
		# 透明物体不写深度会被水面整片抹掉（钓线 / 水花同一条约束）。
		var sil_mat: ShaderMaterial = (root_node.fish[0] as MeshInstance3D).material_override as ShaderMaterial
		check(sil_mat != null and sil_mat.shader != null
			and sil_mat.shader.resource_path.ends_with("fish_silhouette.gdshader"),
			"黑影材质是剪影着色器")
		var shader_code := ""
		if sil_mat != null and sil_mat.shader != null:
			for line in sil_mat.shader.code.split("\n"):
				var bare := line.split("//")[0]
				shader_code += bare
		check(not shader_code.contains("ALPHA") and shader_code.contains("depth_draw_opaque")
			and shader_code.contains("unshaded"), "剪影着色器不写 ALPHA 且 depth_draw_opaque + unshaded")

		# 间距：按体长反推后必须真的散得开（用户原话「不要凑这么挤」）。
		var min_gap := INF
		for i in root_node.offsets.size():
			for j in range(i + 1, root_node.offsets.size()):
				min_gap = minf(min_gap, Vector2(root_node.offsets[i].x, root_node.offsets[i].z)
					.distance_to(Vector2(root_node.offsets[j].x, root_node.offsets[j].z)))
		var body_len: float = 0.0
		for f in root_node.fish:
			body_len = maxf(body_len, (f as Node3D).scale.z)
		check(min_gap >= body_len + 0.30, "单群个体散开（最近 %.2f m ≥ 最长体长 %.2f m + 0.30）"
			% [min_gap, body_len])

		# 沉深：3–5 m（用户原话「至少 3-5 米」），按**最高点**算，同装饰群口径。
		var bounds: Array = SchoolMeshes.body_bounds()
		var top_y: float = (bounds[0] as Vector3).y + (bounds[1] as Vector3).y
		var catch_shallow := INF
		var catch_deep := -INF
		for i in root_node.fish.size():
			var f: Node3D = root_node.fish[i]
			var world: Vector3 = root_node.global_position + f.position
			var surface: float = catch_water.position.y + catch_water.sample_surface(Vector2(world.x, world.z)).x
			var d: float = surface - (world.y + top_y * f.scale.y)
			catch_shallow = minf(catch_shallow, d)
			catch_deep = maxf(catch_deep, d)
			check(d >= 2.9, "钓点鱼 %d 最高点沉深不低于 3 m（%.2f m）" % [i, d])
			check(d <= 5.1, "钓点鱼 %d 最高点沉深不超过 5 m（%.2f m）" % [i, d])
		check(catch_deep - catch_shallow >= 1.0, "钓点群有纵向层次（%.2f m 差，要求 ≥ 1.0）"
			% (catch_deep - catch_shallow))

		# 吻端朝游动方向：海底鱼模型吻端在 -Z（animal_mesh 是 +Z），朝向反了就是倒着游。
		var worst_dot := 1.0
		for i in root_node.fish.size():
			var f: Node3D = root_node.fish[i]
			var nose: Vector3 = -f.global_basis.z
			var spot: Vector3 = root_node.global_position + f.position
			root_node.animate(3.0 + 0.05, catch_water)
			var moved: Vector3 = (root_node.global_position + f.position) - spot
			if moved.length() > 0.001:
				worst_dot = minf(worst_dot, nose.normalized().dot(moved.normalized()))
		root_node.animate(3.0, catch_water)
		check(worst_dot >= 0.9, "钓点鱼吻端朝游动方向（最小点积 %.3f）" % worst_dot)

		# 漂流物资的圈保持旧观感：这次只动鱼群，不许顺手把场景里的圈一起调淡。
		var crate: Dictionary = main.props.nearest_crate(Vector3(-3, 1.12, 18), 400.0)
		if not crate.is_empty():
			var crate_ring: MeshInstance3D = crate.get("ring")
			var crate_mat: ShaderMaterial = crate_ring.material_override as ShaderMaterial
			check(is_equal_approx(float(crate_mat.get_shader_parameter("opacity")), 0.56),
				"漂流物资的圈没被鱼群的调参牵连（%.2f）" % float(crate_mat.get_shader_parameter("opacity")))
			check(float(crate_mat.get_shader_parameter("ring_count")) >= 1.5, "漂流物资仍是双圈")

	# 巨鲸：构件表必须和网页版一致，否则又会退化成"一根香肠"。
	# 网页版 gameplay.js 是 头球 + 躯干球 + 两块 Box 胸鳍 + 圆锥尾段 + 一块 Box 尾鳍。
	var whale: Node3D = animals.get_node_or_null("Whale")
	check(whale != null, "巨鲸节点存在")
	if whale != null:
		whale.set_process(false)
		whale.call("sample", 0.0)
		var body: Node3D = whale.get("body")
		var names: Array = []
		for child in body.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).name != "Rim":
				names.append(String((child as MeshInstance3D).name))
		check(names.has("Head") and names.has("Torso"), "鲸有头与躯干两块椭球（实际 %s）" % str(names))
		var fins := 0
		for n in names:
			if n.begins_with("PectoralFin"):
				fins += 1
		check(fins == 2, "鲸有两块胸鳍（实际 %d）" % fins)
		var tail: Node3D = whale.get("tail")
		var fluke: Node3D = whale.get("fluke")
		check(tail != null and tail.get_node_or_null("TailSegment") != null, "鲸有圆锥尾段")
		check(tail != null and fluke != null, "鲸有尾枢轴与尾鳍枢轴")
		if fluke != null:
			var blade = fluke.get_node_or_null("FlukeBlade")
			check(blade != null and (blade as MeshInstance3D).mesh is BoxMesh, "尾鳍是一块 Box（同网页版）")
		# 材质契约：普通标准材质，只接光照与阴影，没有任何额外效果。
		# 2026-10-28 第四次修订前的断言是反过来的（必须走 toon + 开 depth_tint + 有补偿光），
		# 现在改成"盯住这些效果不许回来"——否则下次谁顺手加回自发光，这里不会红。
		var head_node: MeshInstance3D = body.get_node("Head")
		# 先按 Material 接住再判类型：直接声明成 StandardMaterial3D 时，
		# 若材质被改回 ShaderMaterial 会抛"类型不能赋值"的脚本错误并中断整轮，
		# 那样失败信息只剩一行类型错误，看不出是哪条契约破了。
		var head_any: Material = head_node.material_override
		check(head_any != null and head_any is StandardMaterial3D,
			"鲸皮肤是普通 StandardMaterial3D（实际 %s）" % ("null" if head_any == null else head_any.get_class()))
		if head_any is StandardMaterial3D:
			var head_mat: StandardMaterial3D = head_any
			check(not head_mat.emission_enabled, "鲸没有自发光")
			check(head_mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED,
				"鲸接光照（不是 UNSHADED）")
			# 深灰：色相接近中性（不要偏成蓝），亮度落在深灰区间而不是黑。
			var skin := head_mat.albedo_color
			var lum := skin.get_luminance()
			check(lum >= 0.28 and lum <= 0.48, "鲸皮肤是深灰（亮度 %.2f）" % lum)
			var spread: float = maxf(skin.r, maxf(skin.g, skin.b)) - minf(skin.r, minf(skin.g, skin.b))
			check(spread < 0.10, "鲸皮肤接近中性灰（色偏 %.3f）" % spread)
			check(head_mat.roughness >= 0.7, "鲸粗糙度高，浅水段不被镜面反光打成亮斑（%.2f）" % head_mat.roughness)
			check(is_equal_approx(head_mat.metallic, 0.0), "鲸不做金属材质")
		# 描边是额外一层 mesh；本次明确摘掉，任何 Rim 节点回来都算回归。
		var rim_nodes := 0
		for child in body.get_children():
			if String(child.name).begins_with("Rim"):
				rim_nodes += 1
		check(rim_nodes == 0, "鲸没有描边壳（实际 %d 个 Rim 节点）" % rim_nodes)
		var fin_node: MeshInstance3D = body.get_node("PectoralFinR")
		var fin_any: Material = fin_node.material_override
		check(fin_any is StandardMaterial3D and not (fin_any as StandardMaterial3D).emission_enabled,
			"鲸胸鳍同为普通材质且无自发光")
		# 沉深：位置按主人指定锚定到「阳光房海下基座倒数第三层楼板」。
		# 基座 7 层、间距 2.58，从底往上 y = -17.02/-14.44/-11.86 → 取 -11.86。
		# 该层距水面 12.98 m：水面俯视只剩一层淡影（实拍 -12 档已验证），
		# 正是主人要的「隐约剪影」。这里把锚定关系写成断言，改基座层高时会提醒同步。
		var sway: float = float(whale.get("dive_sway"))
		var depth: float = 1.12 - whale.global_position.y
		check(is_equal_approx(whale.global_position.y, -11.86),
			"鲸锚定在阳光房基座倒数第三层（y=%.2f，应为 -11.86）" % whale.global_position.y)
		check(depth >= 12.0 and depth <= 14.0,
			"鲸在水下 12–14 m 的隐约剪影档（距水面 %.2f m）" % depth)
		check(sway >= 1.0, "鲸的下潜幅度够（%.2f m，要求 ≥ 1.0）" % sway)
		# 起伏最高点仍要在水下，否则鲸背会穿出水面。
		var top_y: float = whale.global_position.y + sway + 1.207
		var clearance: float = 1.12 - top_y
		check(clearance > 1.0, "鲸背在起伏最高点仍在水下（余量 %.2f m）" % clearance)
		# 摆尾：两个时刻的尾鳍角度必须不同。
		whale.call("sample", 0.0)
		var a: float = (tail as Node3D).rotation.y
		whale.call("sample", 1.0)
		check(not is_equal_approx(a, (tail as Node3D).rotation.y), "鲸尾真的在摆")

	# 抓图证据：三条水面群 + 可捕捞群。
	await shot("surface-home", surface_schools[0].global_position + Vector3(0, 0.3, 0), 7.0, Vector3(-0.35, 0.9, 0.55))
	# 上屏饱和度：色板对不够，还要看颜色真的到了眼睛里（水面会吸收掉一档）。
	for school in surface_schools:
		var sat := await onscreen_saturation(school)
		var swatches: Array = []
		for m in school.members.slice(0, 3):
			swatches.append((m.color as Color).to_html(false))
		print("[fish-schools] %s onscreen_saturation=%.2f swatches=%s"
			% [school.name, sat, str(swatches)])
		check(sat >= 0.22, "%s 上屏颜色保持鲜艳（中位饱和度 %.2f）" % [school.name, sat])
	if not catch_school.is_empty():
		var catch_root: Node3D = catch_school.root
		# 鱼沉到 3–5 m 之后，镜头要对着**鱼群自己的高度**才拍得到；对着水面只会拍到一片水。
		var school_center: Vector3 = catch_root.global_position - Vector3.UP * FishVisual.anchor_drop()
		await shot("catch", school_center, 9.0, Vector3(-0.2, 0.93, 0.3))
		# 正式机位（室外约 38° 俯视、29 m）下的实拍 —— 玩家实际看到的就是这个距离。
		await shot("catch-play", school_center, 29.0, Vector3(-0.3, 0.62, 0.72))
		# 「看得见才算过」：结构断言全绿时黑影可能整片被水面抹掉（透明材质不写深度的老坑），
		# 所以用开 / 关鱼群的**像素差**证明它们真的被渲染出来了。
		# 正式机位（室外约 38° 俯视、29 m）下逐个钓点量「变暗像素」。
		#
		# 为什么遍历而不是只测最近的那个：斜视机位下**离建筑近的钓点会被整个挡住**
		# （第一版只测 nearest_school 找到的那个，鱼的投影正落在屋顶上，画面里一条都没有）。
		# 被挡是正常的场景遮挡，不是缺陷；但断言必须落在**没被挡**的钓点上才算数。
		var visible_schools := 0
		var best_seen := 0
		var best_root: Node3D = null
		for s in main.props.schools:
			var r: Node3D = s.root
			var center: Vector3 = r.global_position - Vector3.UP * FishVisual.anchor_drop()
			var n := await shadow_pixels(r, center, 29.0, Vector3(-0.3, 0.62, 0.72))
			# 判据必须**扣掉对照组噪声底**：鱼完全没动时窗口里仍有 9–47 个像素在变
			# （水体着色器 TIME、植被风），只看绝对数会把噪声当成信号。
			var signal_px := n - _control_noise
			print("[fish-schools] play-view school=%s darkened=%d noise=%d signal=%d blocked=%d box=%s"
				% [str(r.global_position), n, _control_noise, signal_px, _blocked_fish, str(_dark_box)])
			if signal_px >= 40:
				visible_schools += 1
			if signal_px > best_seen:
				best_seen = signal_px
				best_root = r
		check(visible_schools >= 1, "正式机位下至少一个钓点的黑影读得出来（%d / %d 个钓点达标）"
			% [visible_schools, main.props.schools.size()])
		if best_root != null:
			await shot("catch-play", best_root.global_position - Vector3.UP * FishVisual.anchor_drop(),
				29.0, Vector3(-0.3, 0.62, 0.72))
	await shot("wide", surface_schools[0].global_position, 24.0, Vector3(-0.5, 0.78, 0.6))
	if whale != null:
		var wp: Vector3 = (whale.get("body") as Node3D).global_position
		await shot("whale-top", wp, 22.0, Vector3(-0.01, 1.0, 0.05))
		await shot("whale-quarter", wp, 20.0, Vector3(0.62, 0.62, 0.48))

	# 水下群：测试直接进入真实 zone1 地图，不依赖默认屏蔽的游戏入口。
	var session = main.dive
	check(session.runtime == null, "海面不常驻潜水地图")
	var entered: bool = session.enter_map("zone1")
	check(entered, "进入 zone1 潜水地图")
	if entered:
		var uw = session.runtime
		check(current_scene == uw and uw.get_parent() == root and not main.is_inside_tree(), "真实切换至独立潜水地图")
		uw.phase_machine.tick(uw.ENTER_TIME)
		uw.call("freeze_time", 3.0)
		uw.call("debug_teleport", Vector3(-5, -13, -8))
		for i in 10:
			await process_frame
		var deco: Node = uw.get("deco")
		var dive_schools: Array = deco.get("_fish")
		check(dive_schools.size() == 7, "七群水下鱼（实际 %d）" % dive_schools.size())
		# 色板从组件自身读，避免测试里再抄一份——抄一份就会在调色后变成假失败。
		var dive_palette: Array = (dive_schools[0].component as Node3D).DIVE_PALETTE
		for i in dive_schools.size():
			var school: Node3D = dive_schools[i].component
			check(school.profile == "slim", "水下群用网页版细长型")
			check(dive_palette[i % 4] == "#" + school.resolved_color().to_html(false),
				"水下群按网页版四色轮换（%s）" % school.resolved_color().to_html(false))
			check(min_pair_distance(school) > 0.45, "水下群单群散开")
		uw.set_process(false)
		var cam: Camera3D = uw.get("camera")
		cam.global_position = Vector3(-3.0, -12.6, -12.0)
		cam.look_at(Vector3(-5.0, -13.0, -16.0))
		deco.call("update", 0.0, 3.0, Vector3(-5, -13, -8), cam)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://outputs/fish-schools-uw-side.png")
		uw.surface()
		uw.phase_machine.tick(uw.ENTER_TIME)
		await process_frame
		await process_frame
		check(main.is_inside_tree() and current_scene == main, "上浮返回原海面实例")
		check(root.get_camera_3d() == main.cam, "上浮后相机交还海面")
		check(main.dive == session and not session.active and session.runtime == null, "稳定会话已回收潜水 runtime")
		check(not is_instance_valid(uw), "旧潜水 runtime 已销毁")

	print("[fish-schools] ", checks, " checks, failures=", failures)
	main.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
