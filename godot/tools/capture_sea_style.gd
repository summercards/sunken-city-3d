extends SceneTree
## Native visual evidence; run through scripts/run_verification.py.
var main: Node
var failures := 0
const FishVisual = preload("res://src/pickups/fish_school_visual.gd")
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", message)
func _init() -> void:
	call_deferred("run")
func shot(label: String, target: Vector3, distance: float) -> void:
	main.cam.target = target
	main.cam.distance = distance
	main.cam.refresh()
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://outputs/sea-style-" + label + ".png")
func run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on = false
	root.get_node("Economy").ticking = false
	main.hud.hide()
	main.markers.hide()
	main.cam.suspend_follow()
	main.cam.orbit_dir = Vector3(-0.6, 0.8, 0.7)
	await shot("harbor", Vector3(0, 1.12, 4), 43.0)
	await shot("channel", Vector3(-8, 1.12, 2), 45.0)
	await shot("aqua", Vector3(29, 1.12, 15), 24.0)
	var school: Dictionary = main.props.nearest_school(Vector3(0, 1.12, 4), 200.0)
	# 黑影沉到 3–5 m 之后，镜头要对着**鱼群自己的高度**；对着水面只会拍到一片水。
	var school_center: Vector3 = (school.root as Node3D).global_position - Vector3.UP * FishVisual.anchor_drop()
	await shot("fish", school_center, 12.0)
	var positions: Array[Vector3] = []
	# ⚠️ 旧断言是 `schools.size() == 7`（写死）。`main.props.ocean_enabled = true`（HEAD 就有）之后
	# 钓点走 `sync_population()` 流式生成，数量随船所在格变化（实测 18），写死 7 必然红。
	# 这条断言在 HEAD 从没被执行过 —— 那时工具因字面 `/r/n` 与不存在的 `main.ribbon` 根本跑不起来。
	# 有意义的判据是「不少于声明的 school_count」，不是「正好 7」。
	check(main.props.schools.size() >= main.props.school_count,
		"钓点数不少于声明值（%d，声明 %d）" % [main.props.schools.size(), main.props.school_count])
	for s in main.props.schools:
		check(s.fish.size() >= 3 and s.fish.size() <= 6, "web school size 3–6")
		check(main.props._school_water(Vector2(s.base.x, s.base.z)), "school in navigable water")
		for fish in s.fish: positions.append(fish.position)
		print("[sea-style] school=",s.base," fish=",s.fish.size())
	for i in 90: await process_frame
	await shot("fish-later", school_center, 12.0)
	var n := 0
	for s in main.props.schools:
		for fish in s.fish:
			check(fish.position.distance_to(positions[n]) > 0.04, "every fish participates in animation")
			n += 1
	# Legacy batch pads/rings must not enter the shoreline atlas again.
	# 2026-11-04：旧环境烘焙（249136 实例）已从 environment.tscn 删除，
	# 节点不存在时这条历史检查自动失效，不能硬取导致工具崩。
	var batch := main.get_node_or_null("World/Environment/StaticBatch")
	if batch != null:
		for child in batch.get_children():
			check(int(child.get_meta("source_geometry", -1)) not in batch.retired_geometries, "no baked fish duplicates")
	print("[sea-style] animated_fish=", n, " failures=", failures)
	print("[sea-style] complete")
	main.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
