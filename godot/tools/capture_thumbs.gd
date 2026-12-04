extends SceneTree
## 批量缩略图：读 sea-work/tmp/thumb_targets.json，逐个实例化场景并出图。
##   Godot --path godot --resolution 640x480 --script res://tools/capture_thumbs.gd
##
## 取景用「渲染结果」自适配：先按包围盒给初值，再抓一帧量出非背景像素的真实范围，
## 按超出比例拉远机位，最多迭代 7 次。只靠 AABB 算距离会漏掉实际画得更大的件。

const TARGETS := "/Users/zyq/work/sea/sea-work/tmp/thumb_targets.json"
const OUT_DIR := "/Users/zyq/work/sea/outputs/thumbs"

var env_node: WorldEnvironment


func _init() -> void:
	call_deferred("run")


func setup_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#1a2330")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#93a9c4")
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env_node = WorldEnvironment.new()
	env_node.environment = env
	root.add_child(env_node)


func add_light(dir: Vector3, energy: float, color: Color) -> void:
	var light := DirectionalLight3D.new()
	light.light_energy = energy
	light.light_color = color
	light.shadow_enabled = false
	var node := Node3D.new()
	node.rotation = dir
	node.add_child(light)
	root.add_child(node)


func belongs(box: AABB, crop: String, split_y: float) -> bool:
	"""crop=above/below 用世界 Y 判：整栋的 origin 可能不在水平面上。"""
	if crop == "all":
		return true
	# 用「主体在水的哪一侧」判，而不是「有没有碰到水面」：
	# 建筑05 的水下基座顶面正好压在 Y=0，用 end.y 判会把它算成水上件。
	if crop == "above":
		return box.position.y > split_y - 0.5
	return box.end.y < split_y + 0.5


func hide_outside(inst: Node3D, crop: String, split_y := INF) -> int:
	"""按裁剪面实际隐藏网格：只改包围盒不隐藏的话，水面另一侧还是会出现在图里。"""
	if crop == "all":
		return 0
	var cut: float = split_y if split_y != INF else inst.global_transform.origin.y
	var hidden := 0
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is VisualInstance3D:
			var b = box_of(n)
			if b != null and not belongs(b, crop, cut):
				n.visible = false
				hidden += 1
		stack.append_array(n.get_children())
	return hidden


func box_of(n: Node) -> Variant:
	"""MeshInstance3D / MultiMeshInstance3D 都会返回世界 AABB；其它节点返回 null。
	花草等散布件是 MultiMesh，只认 MeshInstance3D 会整片漏掉。"""
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		return mi.global_transform * mi.get_aabb() if mi.mesh else null
	if n is MultiMeshInstance3D:
		var mm := n as MultiMeshInstance3D
		return mm.global_transform * mm.get_aabb() if mm.multimesh else null
	return null


func bounds_of(inst: Node3D) -> Array:
	var low := Vector3(1e9, 1e9, 1e9)
	var high := Vector3(-1e9, -1e9, -1e9)
	var found := false
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.visible:
			var b = box_of(n)
			if b != null:
				low = low.min(b.position)
				high = high.max(b.position + b.size)
				found = true
		stack.append_array(n.get_children())
	if not found:
		return [Vector3.ZERO, Vector3.ZERO]
	return [low, high]


func content_box(img: Image) -> Rect2:
	"""非背景像素的外接框。背景取左上角像素作基准，逐点比较颜色差。"""
	var w := img.get_width()
	var h := img.get_height()
	var bg := img.get_pixel(0, 0)
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var c := img.get_pixel(x, y)
			if absf(c.r - bg.r) + absf(c.g - bg.g) + absf(c.b - bg.b) > 0.06:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	if max_x < 0:
		return Rect2()
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))


func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var file := FileAccess.open(TARGETS, FileAccess.READ)
	if file == null:
		print("[thumb] 读不到 ", TARGETS)
		quit(1)
		return
	var data: Array = JSON.parse_string(file.get_as_text())
	file.close()
	setup_world()
	add_light(Vector3(deg_to_rad(-52), deg_to_rad(34), 0), 2.1, Color("#fff2dd"))
	add_light(Vector3(deg_to_rad(-16), deg_to_rad(-38), 0), 0.75, Color("#9dc2ea"))
	var ok := 0
	for row in data:
		var path: String = row["scene"]
		if not ResourceLoader.exists(path):
			print("[thumb] 缺场景 ", row.get("key", "?"), " ", path)
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			print("[thumb] 载入失败 ", path)
			continue
		var inst := packed.instantiate() as Node3D
		root.add_child(inst)
		# 脚本驱动的装配要几十帧才把网格建完
		for i in 45:
			await process_frame
		# 有些设施根节点默认 visible=false（渔场要由玩法恢复后才显示），
		# 出图前先整棵树打开，否则截出来是纯背景。
		if bool(row.get("force_show", true)):
			inst.visible = true
			var stack0: Array[Node] = [inst]
			while not stack0.is_empty():
				var n0: Node = stack0.pop_back()
				if n0 is Node3D:
					(n0 as Node3D).visible = true
				stack0.append_array(n0.get_children())
			await process_frame
		# 住所类场景带 Label3D 铭牌（NPC 名字），出图时去掉，只留建筑本体
		if bool(row.get("hide_labels", true)):
			var stackL: Array[Node] = [inst]
			while not stackL.is_empty():
				var nL: Node = stackL.pop_back()
				if nL is Label3D:
					(nL as Label3D).visible = false
				stackL.append_array(nL.get_children())
		var crop: String = row.get("crop", "all")
		hide_outside(inst, crop, float(row.get("split_y", INF)))
		await process_frame
		var pair := bounds_of(inst)
		var low: Vector3 = pair[0]
		var high: Vector3 = pair[1]
		if (high - low).length() < 0.05:
			print("[thumb] SKIP 该裁剪面没有几何 ", row["key"])
			inst.queue_free()
			await process_frame
			continue

		var center := (low + high) * 0.5
		var size := high - low
		print("[thumb] bounds %s low=%s high=%s size=%s" % [row["key"], low, high, size])
		var fov := float(row.get("fov", 32.0))
		var vp := root.get_viewport().get_visible_rect().size
		var aspect: float = vp.x / maxf(vp.y, 1.0)
		var tan_v: float = tan(deg_to_rad(fov) * 0.5)
		var tan_h: float = tan_v * aspect
		var half_w: float = maxf(size.x, size.z) * 0.5
		var half_h: float = size.y * 0.5
		var dist: float = maxf(maxf(half_w / tan_h, half_h / tan_v), 0.6) * float(row.get("dist", 1.12))

		var azim := deg_to_rad(float(row.get("azim", -38.0)))
		var elev := deg_to_rad(float(row.get("elev", 20.0)))
		var dir := Vector3(sin(azim) * cos(elev), sin(elev), cos(azim) * cos(elev))
		var cam := Camera3D.new()
		cam.fov = fov
		cam.far = 4000.0
		root.add_child(cam)
		cam.current = true

		var want := float(row.get("fill", 0.78))
		var img: Image = null
		for attempt in 12:
			cam.near = maxf(dist * 0.01, 0.05)
			cam.global_position = center + dir * dist
			cam.look_at(center, Vector3.UP)
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			img = root.get_viewport().get_texture().get_image()
			var box := content_box(img)
			if box.size == Vector2.ZERO:
				break
			var vs := Vector2(img.get_width(), img.get_height())
			var ratio: float = maxf(box.size.x / vs.x, box.size.y / vs.y)
			# 反投影下「画面占比」近似与机位距离成反比，按需要放大的倍数一次拉到位；
			# 只按 ratio/want 微调会在贴边时收敛太慢（曾出现底部只剩 0.6 像素余量）。
			var need: float = ratio / want
			var margin := 8.0
			if need <= 1.0 and box.position.y > margin and vs.y - box.end.y > margin \
					and box.position.x > margin and vs.x - box.end.x > margin:
				break
			dist *= maxf(need, 1.06)
		var out := "%s/%s.png" % [OUT_DIR, row["key"]]
		img.save_png(out)
		print("[thumb] %s dist=%.1f -> %s" % [row["key"], dist, out])
		ok += 1
		cam.queue_free()
		inst.queue_free()
		await process_frame
	print("[thumb] 完成 %d 张" % ok)
	quit(0)
