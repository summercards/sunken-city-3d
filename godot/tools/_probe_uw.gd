extends SceneTree
## 临时探针：海底构图（强制机位，每帧覆盖）。

var main: Node
var f := 0
var rt: Node
var cam: Camera3D


func _init() -> void:
	call_deferred("run")


var hold_pos := Vector3.ZERO
var hold_rot := Vector3.ZERO
var holding := false


func _hold() -> void:
	if holding and cam != null and is_instance_valid(cam):
		cam.global_position = hold_pos
		cam.rotation = hold_rot


func w(n := 1) -> void:
	for i in n:
		await RenderingServer.frame_pre_draw
		_hold()
		f += 1


func hide_ui() -> void:
	for n in main.get_children():
		if n is CanvasLayer:
			n.visible = false
	for n in root.get_children():
		if n is CanvasLayer:
			n.visible = false


func grab(name: String) -> void:
	hide_ui()
	await RenderingServer.frame_post_draw
	_hold()
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://outputs/probe_v5/%s.png" % name)
	print("[p] shot ", name, " diver=", rt.diver_pos)


func look(eye: Vector3, yaw: float, pitch: float, fov := 72.0) -> void:
	hold_pos = eye
	hold_rot = Vector3(pitch, yaw, 0.0)
	holding = true
	cam.fov = fov


func run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main._autosave_on = false
	await w(6)
	main._resume_after_avatar_or_title()
	await w(4)
	hide_ui()
	main._on_dive()
	var s := f
	while not (main.dive.active and not main.dive.switching) and f - s < 1200:
		await w(1)
	await w(90)
	rt = main.dive.runtime
	cam = rt.get_node("Camera")
	rt.toggle_lamp()
	hide_ui()
	# 1) 旧沟位：x=-34, z=92, 9m 深，沿 +X 看
	rt.debug_teleport(Vector3(-40.0, 92.0, 92.0))
	await w(30)
	look(Vector3(-40.0, 93.0, 92.0), -1.5708, 0.03)
	await w(24)
	await grab("uw_d_canyon")
	look(Vector3(-40.0, 93.0, 92.0), -1.5708, -0.35)
	await w(20)
	await grab("uw_e_canyon_up")
	# 2) 城内另一侧，深一点
	rt.debug_teleport(Vector3(40.0, 70.0, -40.0))
	await w(24)
	look(Vector3(40.0, 71.0, -40.0), 0.6, 0.10)
	await w(20)
	await grab("uw_f_city")
	# 3) 海底仰视
	rt.debug_teleport(Vector3(0.0, -20.0, 0.0))
	await w(24)
	look(Vector3(0.0, -19.0, 0.0), 0.0, 0.42)
	await w(20)
	await grab("uw_g_seabed")
	quit(0)
