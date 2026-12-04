extends SceneTree
## 遮挡透视验收抓图：把玩家和图区放到指定设施局部坐标，手动推进遮罩。
##   --script res://tools/capture_occlusion.gd -- --name=x --zone=tunnel_floor_01
##     --actor=0,5.9,3 --eye=18,14,18 --fov=50 --hour=11
## --actor/--eye 都是**设施局部坐标**的偏移量，工具内部换算成世界坐标，
## 这样设施被用户挪过也不会拍错地方。

var main: Node
var reveal: Node3D
var actor: Node3D
var scene: Node3D


func _init() -> void:
	call_deferred("run")


func parse_vec(text: String, fallback: Vector3) -> Vector3:
	if text == "":
		return fallback
	var parts := text.split(",")
	if parts.size() != 3:
		return fallback
	return Vector3(float(parts[0]), float(parts[1]), float(parts[2]))


func run() -> void:
	var shot := "occlusion"
	var zone_id := "tunnel_floor_01"
	var actor_local := Vector3(0, 5.9, 3)
	var eye_offset := Vector3(18, 14, 18)
	var fov := 50.0
	var hour := 11.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--name="):
			shot = arg.substr(7)
		elif arg.begins_with("--zone="):
			zone_id = arg.substr(7)
		elif arg.begins_with("--actor="):
			actor_local = parse_vec(arg.substr(8), actor_local)
		elif arg.begins_with("--eye="):
			eye_offset = parse_vec(arg.substr(6), eye_offset)
		elif arg.begins_with("--fov="):
			fov = float(arg.substr(6))
		elif arg.begins_with("--hour="):
			hour = float(arg.substr(7))
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	if main.get("_autosave_on") != null:
		main._autosave_on = false
	for i in 20:
		await process_frame
	scene = main._zone_nodes.get(zone_id) as Node3D
	if scene == null:
		print("[oc] 没有区块 ", zone_id)
		quit(1)
		return
	reveal = scene.get_node_or_null("OcclusionReveal") as Node3D
	actor = main.get("player") as Node3D
	var cam := main.get("cam") as Camera3D
	main.set_process(false)
	main.set_physics_process(false)
	cam.set_process(false)
	if cam.has_method("suspend_follow"):
		cam.suspend_follow()
	if main.get("world_clock") != null:
		main.world_clock.paused = true
		main.world_clock.seconds = hour * 3600.0
		if main.get("daylight_rig") != null:
			main.daylight_rig.set_preview(hour)
	var target := scene.to_global(actor_local)
	# 必须走 restore_pose：它会把 Explorer 从 Boat 下摘到 World 并切到 ashore_idle。
	# 直接写 global_position 会在下一物理帧被行船状态机拉回船上（Explorer 是 Boat 子节点）。
	main.actor_controller.restore_pose({"mode":0, "player":[target.x, target.y, target.z]})
	for i in 6:
		await physics_frame
	print("[oc] 场景世界位=%s 目标=%s 玩家实位=%s mode=%s" % [
		scene.global_position, target, actor.global_position, main.actor_controller.mode()])
	# 相机也交给同一套注入，不然 reveal 会去拿 viewport 的默认相机。
	reveal.set_process(false)
	if reveal.has_method("configure_subject"):
		reveal.configure_subject(actor, cam)
	cam.fov = fov
	cam.global_position = scene.to_global(actor_local + eye_offset)
	cam.look_at(target + Vector3.UP * 0.9, Vector3.UP)
	# 推进到稳态：transition 0.3s，1/60 步长 30 帧足够走完。
	for i in 30:
		reveal.advance(1.0 / 60.0)
		await process_frame
	for node in main.get_children():
		if node is CanvasLayer:
			node.visible = false
			node.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var path := "res://outputs/%s.png" % shot
	img.save_png(path)
	var s: Dictionary = reveal.snapshot()
	print("[oc] %s amount=%.2f roofs=%d occluders=%d active=%d" % [
		path, s.amount, s.roofs, s.occluders, s.active_meshes])
	quit(0)
