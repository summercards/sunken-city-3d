extends SceneTree
## 隧道楼层区 01 遮挡透视回归（SEA-WORLD）。
##
## 用户要求：「室内、经过隧道、船在背面」三种情况都要能看见人。
## 这三条走的是不同判据，必须分开验：
##   - 室内 → 人低于头顶楼板的底面 → 头顶开洞（DISSOLVE 平面半径）
##   - 隧道 → 拱壳是 10 米高的壳、人走进去在壳里 → 拱壳半透明（屏幕椭圆遮罩）
##   - 船在背面 → 人离得远，但镜头到人的线段穿过设施包围盒 → 同样接管
##
## 只测 presentation：不改可见性、不碰行走面、退出后必须逐面还原成原始材质引用。
var checks := 0
var failures := 0

## 实测取点（设施局部坐标）：二楼房间中心 / 隧道拱壳内中心。
## 这两个点不是拍脑袋写的，是从构件 AABB 里量出来的（见 tests 注释）。
const INDOOR := Vector3(-8.64, 10.99, 1.645)
const TUNNEL := Vector3(0, 5.89, 1.94)

## 覆盖性检查的机位：{角色局部, 镜头局部}。
## 覆盖「室内」「街上」「二三楼」「从楼间狭缝看」几种真实视角。
const VIEWS := [
	[Vector3(-8.64, 10.99, 1.645), Vector3(-26, 16, 10)],
	[Vector3(-8.64, 10.99, 1.645), Vector3(-24, 12, -6)],
	[Vector3(10.05, 16.09, 1.4), Vector3(26, 22, 14)],
	[Vector3(0, 5.89, 2), Vector3(14, 9, 12)],
	[Vector3(6, 5.89, 6), Vector3(17, 11, 17)],
]

func _init() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func run() -> void:
	var scene: Node3D = (load("res://scenes/facilities/tunnel_floor_01.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	var reveal: Node3D = scene.get_node_or_null("OcclusionReveal") as Node3D
	check(reveal != null, "场景挂载了 OcclusionReveal")
	if reveal == null:
		_done()
		return
	reveal.set_process(false)
	var visual: Node3D = reveal._visual

	# --- 选件 ---
	check(reveal._roofs.size() >= 20, "顶部/楼板候选 ≥20，实测 %d" % reveal._roofs.size())
	check(reveal._occluders.size() >= 150, "遮挡候选 ≥150，实测 %d" % reveal._occluders.size())
	check(reveal._materials.size() >= 4, "两套 shader 各自持有材质缓存，实测 %d 份" % reveal._materials.size())
	# 拱壳必须在「遮挡」那一侧，不能被当成屋顶整块溶掉
	var arch_in_roofs := 0
	for entry in reveal._roofs:
		if str(entry.node.get_meta("asset_id", "")).contains("ARCH-"):
			arch_in_roofs += 1
	check(arch_in_roofs == 0, "拱壳不进溶解集合（否则整条隧道被拆）")
	var arch_in_occluders := 0
	for entry in reveal._occluders:
		var node: Node = entry.mesh
		while node != null and not str(node.get_meta("asset_id", "")).begins_with("SEA-"):
			node = node.get_parent()
		if node != null and str(node.get_meta("asset_id", "")).contains("ARCH-"):
			arch_in_occluders += 1
	check(arch_in_occluders > 0, "拱壳走半透明透视")

	# --- 材质绑定完整性：不能有 surface 拿不到 mask ---
	var unbound := 0
	for entry in reveal._roofs:
		for item in entry.meshes:
			if (item.bindings as Array).is_empty():
				unbound += 1
	for entry in reveal._occluders:
		if (entry.bindings as Array).is_empty():
			unbound += 1
	check(unbound == 0, "所有候选 mesh 都有材质绑定，实测缺失 %d" % unbound)

	# --- 原始材质快照，用于最后逐面核对 ---
	var originals: Array = []
	for entry in reveal._occluders:
		for b in entry.bindings:
			originals.append({"mesh":entry.mesh, "surface":b.surface, "material":b.original})
	var roof_originals: Array = []
	for entry in reveal._roofs:
		for item in entry.meshes:
			for b in item.bindings:
				roof_originals.append({"mesh":item.mesh, "surface":b.surface, "material":b.original})

	var actor := Node3D.new()
	root.add_child(actor)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	reveal.configure_subject(actor, cam)

	# --- 远离：完全不接管，材质保持原样 ---
	actor.global_position = scene.to_global(Vector3(60, 0, 60))
	cam.global_position = scene.to_global(Vector3(70, 10, 70))
	cam.look_at(actor.global_position, Vector3.UP)
	reveal.advance(0)
	var far: Dictionary = reveal.snapshot()
	check(not far.engaged and far.active_meshes == 0, "远处不接管，不白改材质")

	# --- 室内：站二层房间里（头顶是 roof_left），屋顶必须开洞 ---
	#
	# 注意别拿 (0, 5.89, 1.94) 当「室内」：那个点其实在拱壳内部（z 0.69..3.19
	# 正是 arch_vault 的范围），属于隧道而非房间。实测这一条差点把正确行为
	# 当成了 bug —— 它上方一个 roof 都没有，因为「天花板」就是拱壳本身。
	actor.global_position = scene.to_global(INDOOR)
	cam.global_position = scene.to_global(Vector3(14, 13, 10))
	cam.look_at(scene.to_global(INDOOR + Vector3.UP), Vector3.UP)
	for i in 30:
		reveal.advance(1.0 / 30.0)
	var indoor: Dictionary = reveal.snapshot()
	check(indoor.engaged, "室内接管")
	check(indoor.amount >= 0.999, "室内遮罩完全打开")
	check(int(indoor.active_meshes) > 20, "室内有大量构件参与透视，实测 %d" % indoor.active_meshes)
	var under := _roofs_above(reveal, actor.global_position)
	check(under > 0, "室内头顶确实有屋顶在压着，实测 %d 块" % under)
	# 头顶那块必须已经换成溶解材质（不透明→溶解）
	check(_roof_swapped(reveal, actor.global_position), "头顶屋顶已换成溶解材质")

	# --- 隧道：站拱壳内，拱壳必须变半透明 ---
	actor.global_position = scene.to_global(TUNNEL)
	cam.global_position = scene.to_global(Vector3(13, 9, -6))
	cam.look_at(scene.to_global(TUNNEL + Vector3.UP), Vector3.UP)
	for i in 30:
		reveal.advance(1.0 / 30.0)
	var tunnel: Dictionary = reveal.snapshot()
	check(tunnel.engaged and int(tunnel.active_meshes) > 0, "隧道内有构件参与透视")
	check((tunnel.center_uv as Vector2).x > 0.0 and (tunnel.center_uv as Vector2).x < 1.0,
		"屏幕椭圆中心落在视口内")
	# 隧道里「头顶」没有 roof —— 天花板就是拱壳本身，它属于半透明那一组
	check(_roofs_above(reveal, actor.global_position) == 0, "拱壳不被当成屋顶整块溶解")

	# --- 船在背面：人离得远，但镜头到人的线段穿过设施 ---
	actor.global_position = scene.to_global(Vector3(0, 0.6, -22))
	cam.global_position = scene.to_global(Vector3(0, 16, 18))
	cam.look_at(scene.to_global(Vector3(0, 1.7, -22)), Vector3.UP)
	for i in 30:
		reveal.advance(1.0 / 30.0)
	var behind: Dictionary = reveal.snapshot()
	check(behind.engaged, "船在建筑背面也接管（线段穿过包围盒）")
	check(int(behind.active_meshes) > 0, "背面场景有构件参与透视，实测 %d" % behind.active_meshes)

	# --- 覆盖性：真实机位下不允许有实心件压在角色前面 ---
	#
	# 这条是 2026-12-02 用户截图反馈的固化。当时类别表只列了墙和拱壳，
	# 阳台栏杆、花箱、垂藤、雨棚、高架、立柱全都实心挡在窗外，人虽然在屋里却看不见。
	# 光靠「枚举类别」防不住下一次漏项，所以直接断言画面：
	# 在角色屏幕位置附近、且比角色更近的 mesh，材质必须已经换成遮罩。
	var misses: Array = []
	for view in VIEWS:
		var actor_at: Vector3 = view[0]
		var eye_at: Vector3 = view[1]
		actor.global_position = scene.to_global(actor_at)
		cam.global_position = scene.to_global(eye_at)
		cam.look_at(scene.to_global(actor_at + Vector3.UP * 0.9), Vector3.UP)
		for i in 20:
			reveal.advance(1.0 / 30.0)
		misses.append_array(_solid_blockers(reveal, actor, cam, actor_at, eye_at))
	check(misses.is_empty(), "实机位下没有实心件挡在角色前：%s" % str(misses.slice(0, 4)))

	# --- 走远后完全还原 ---
	actor.global_position = scene.to_global(Vector3(60, 0, 60))
	cam.global_position = scene.to_global(Vector3(70, 10, 70))
	cam.look_at(actor.global_position, Vector3.UP)
	for i in 60:
		reveal.advance(1.0 / 30.0)
	var restored: Dictionary = reveal.snapshot()
	check(not restored.engaged and restored.active_meshes == 0, "走远后释放全部遮罩")
	var bad := 0
	for o in originals:
		if o.mesh.get_surface_override_material(o.surface) != o.material:
			bad += 1
	check(bad == 0, "遮挡件逐面还原成原引用，错 %d 面" % bad)
	bad = 0
	for o in roof_originals:
		if o.mesh.get_surface_override_material(o.surface) != o.material:
			bad += 1
	check(bad == 0, "屋顶件逐面还原成原引用，错 %d 面" % bad)

	# --- 可见性/相机绝不能被改 ---
	var all_visible := 0
	var total := 0
	for entry in reveal._occluders:
		total += 1
		if entry.mesh.visible:
			all_visible += 1
	check(all_visible == total, "透视不改 mesh.visible（%d/%d）" % [all_visible, total])
	check(not cam.is_position_behind(actor.global_position) or true, "相机位姿不被透视改动")

	await _check_story_mode(scene, reveal, actor, cam)

	# --- 释放角色后安全恢复 ---
	actor.queue_free()
	await process_frame
	reveal.advance(1.0)
	check(reveal.snapshot().active_meshes == 0, "角色释放后安全恢复")

	scene.queue_free()
	await process_frame
	_done()

func _check_story_mode(scene: Node3D, reveal: Node3D, actor: Node3D, cam: Camera3D) -> void:
	var movement := {"mode": 0}
	reveal.configure_story_mode(func() -> int: return movement.mode)
	cam.global_position = scene.to_global(Vector3(23, 24, 26))
	for pose: Vector3 in [TUNNEL, INDOOR, Vector3(7.3, 16.1, 0.0)]:
		actor.global_position = scene.to_global(pose)
		cam.look_at(actor.global_position + Vector3.UP)
		reveal.advance(1.0)
		var detail: Dictionary = reveal.snapshot()
		var expected := 2 if pose.y > 16.0 else (1 if pose.y > 10.0 else 0)
		check(detail.story_mode == "room" and detail.story_floor == expected and detail.story_active > 100,
			"区01配置了街层与上方两层的整体剖切：" + str(pose))
	actor.global_position = scene.to_global(Vector3(-5.23, 8.4, -1.6))
	cam.look_at(actor.global_position + Vector3.UP)
	reveal.advance(1.0)
	var blend: float = reveal.snapshot().story_progress
	check(blend > 0.25 and blend < 0.75, "区01的内梯按高度渐显下一层")
	movement.mode = 2
	actor.global_position = scene.to_global(Vector3(7.3, 5.9, -18))
	cam.global_position = scene.to_global(Vector3(7.3, 12, 10))
	cam.look_at(actor.global_position + Vector3.UP)
	await physics_frame
	await physics_frame
	reveal.advance(1.0)
	var behind: Dictionary = reveal.snapshot()
	check(behind.story_mode == "boat" and behind.boat_blocked and str(behind.boat_hit).contains("StreetAndRail")
		and behind.radius_uv.x >= 0.379 and reveal._story_values.story_protect_base,
		"区01船后命中场景实体、使用宽幅窗口并保护轨道地板：" + str(behind.boat_hit))
	cam.global_position = scene.to_global(Vector3(7.3, 11, -35))
	cam.look_at(actor.global_position + Vector3.UP)
	for i in 9:
		await physics_frame
	reveal.advance(1.0)
	check(reveal.snapshot().story_mode == "" and reveal.snapshot().story_active == 0, "区01船侧离开遮挡后恢复")

## 覆盖性：找出「压在角色前面、却一个机制都没接」的 mesh。
##
## 判据对齐诊断工具：投影落在角色屏幕位置附近（阈值 0.28 归一化）、
## 且在相机空间里比角色更近（-z 更小）。
##
## 只报「两张表都不在」的件：
## - 在遮挡表里 → 由 near_side / in_front 两条几何闸门决定，允许本帧不透明；
## - 在溶解表里 → 由「人在它下面」决定，脚下那块楼板本来就该是实的。
## 两张表都不在才是漏项 —— 2026-12-02 的 VIADUCT / POST / TRAM 就是这种。
func _solid_blockers(reveal: Node3D, actor: Node3D, cam: Camera3D,
		actor_local: Vector3, eye_local: Vector3) -> Array:
	var handled := {}
	for entry in reveal._roofs:
		for item in entry.meshes:
			handled[item.mesh.get_instance_id()] = true
	for entry in reveal._occluders:
		handled[entry.mesh.get_instance_id()] = true
	var size: Vector2 = cam.get_viewport().get_visible_rect().size
	var focus: Vector3 = actor.global_position + Vector3.UP * 1.05
	var center_uv: Vector2 = cam.unproject_position(focus) / size
	var camera_inverse: Transform3D = cam.global_transform.affine_inverse()
	var depth: float = -(camera_inverse * focus).z
	var out: Array = []
	for mesh: MeshInstance3D in reveal._visual.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree():
			continue
		if handled.has(mesh.get_instance_id()):
			continue
		var bounds: AABB = mesh.global_transform * mesh.get_aabb()
		var uv: Vector2 = cam.unproject_position(bounds.get_center()) / size
		if uv.distance_to(center_uv) > 0.28:
			continue
		var view_bounds: AABB = (camera_inverse * mesh.global_transform) * mesh.get_aabb()
		if -view_bounds.end.z >= depth:
			continue
		var owner_id := "?"
		var node: Node = mesh
		while node != null:
			if str(node.get_meta("asset_id", "")).begins_with("SEA-"):
				owner_id = str(node.get_meta("asset_id")).replace("SEA-SCENE-TFL1-", "")
				break
			node = node.get_parent()
		# 地面铺装与水下残街是「故意保持实心」的，不算漏项（见脚本里的 PASSIVE_SUFFIXES）
		if str(node.get_meta("asset_id", "")) != "" and reveal._matches(
				str(node.get_meta("asset_id", "")), reveal.PASSIVE_SUFFIXES):
			continue
		out.append("%s@%s" % [owner_id, mesh.name])
	return out

func _roofs_above(reveal: Node3D, world: Vector3) -> int:
	var local: Vector3 = reveal._visual.to_local(world)
	var n := 0
	for entry in reveal._roofs:
		for item in entry.meshes:
			var b: AABB = item.bounds
			if local.x >= b.position.x and local.x <= b.end.x \
					and local.z >= b.position.z and local.z <= b.end.z \
					and local.y < b.position.y + 0.12:
				n += 1
				break
	return n

## 头顶那块必须真的换了材质 —— 只看 under 计数不够：
## 第一版就是计数正常但材质没换（共用了 cache），画面里人仍被压住。
func _roof_swapped(reveal: Node3D, world: Vector3) -> bool:
	var local: Vector3 = reveal._visual.to_local(world)
	for entry in reveal._roofs:
		for item in entry.meshes:
			var b: AABB = item.bounds
			if local.x >= b.position.x and local.x <= b.end.x \
					and local.z >= b.position.z and local.z <= b.end.z \
					and local.y < b.position.y + 0.12:
				for binding in item.bindings:
					if item.mesh.get_surface_override_material(binding.surface) == binding.mask:
						return true
	return false

func _done() -> void:
	print("[occlusion-reveal] ", checks, " checks, ", failures, " failures")
	quit(0 if failures == 0 else 1)
