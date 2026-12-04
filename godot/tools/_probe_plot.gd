extends SceneTree
## 临时探针：菜地从种到收的三种状态画面。

var main: Node
var f := 0


func _init() -> void:
	call_deferred("run")


func w(n := 1) -> void:
	for i in n:
		await RenderingServer.frame_pre_draw
		f += 1


func hide_ui() -> void:
	for c in _all(main):
		if c is CanvasLayer:
			c.visible = false


func _all(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_all(c))
	return out


func grab(name: String) -> void:
	hide_ui()
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://outputs/probe_v5/%s.png" % name)
	print("[p] ", name)


func run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main._autosave_on = false
	await w(6)
	main._resume_after_avatar_or_title()
	await w(6)
	main._debug_set_clock(1, 9.5 * 3600.0)
	var eco := root.get_node("Economy")
	var plot: Node3D = main.farm_field.find("home_plot")
	main.actor_controller.restore_pose({"mode": 0, "player": [plot.global_position.x + 1.35, plot.global_position.y, plot.global_position.z + 1.35]})
	var cam: Camera3D = main.cam
	cam.follow_enabled = false
	cam.pose_lock = true
	cam.target = Vector3(0.05, 1.72, 8.35)
	cam.distance = 5.4
	cam.dir = Vector3(-0.35, 0.78, 0.55).normalized()
	cam.orbit_dir = cam.dir
	cam._cur_target = cam.target
	cam._cur_distance = cam.distance
	cam._update_pose()
	cam.fov = 38.0
	await w(40)
	print("[p] plant=", plot.perform("plant", "lettuce"))
	await w(10)
	await grab("plot_a_sprout")
	eco.farm.debug_set_growth("home_plot", 0.0, true)
	await w(46)
	await grab("plot_b_grown")
	print("[p] harvest=", plot.perform("harvest", ""))
	await w(20)
	await grab("plot_c_after")
	quit(0)
