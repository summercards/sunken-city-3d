extends SceneTree

var main: Node
var cam: Camera3D
var f := 0

func _init() -> void:
	call_deferred("run")

func w(n := 1) -> void:
	for i in n:
		await RenderingServer.frame_pre_draw
		_quiet()
		f += 1

func _quiet() -> void:
	var yaw: float = main.boat.rotation.y
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var off := -fwd * 13.0 + Vector3.UP * 4.6
	cam.follow_enabled = false
	cam.pose_lock = true
	cam.target = main.boat.global_position + Vector3.UP * 0.9
	cam.distance = off.length()
	cam.dir = off.normalized()
	cam.orbit_dir = cam.dir
	cam._cur_target = cam.target
	cam._cur_distance = cam.distance
	cam._update_pose()

func run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main._autosave_on = false
	cam = main.cam
	await w(6)
	main._resume_after_avatar_or_title()
	await w(10)
	main.boat.speed_multiplier = func() -> float: return 3.0
	Input.action_press("move_forward")
	var start: Vector3 = main.boat.global_position
	for i in 210:
		await w(1)
	print("[p] moved=", main.boat.global_position.distance_to(start), " mode=", main.actor_controller.mode(),
		" driving=", main.boat.driving())
	for n in main.get_children():
		if n is CanvasLayer:
			n.visible = false
	await w(4)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("res://outputs/probe_v5/boat_chase.png")
	Input.action_release("move_forward")
	print("[p] shot")
	quit(0)
