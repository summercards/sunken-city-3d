extends SceneTree
## 临时探针：验证录制要用的交互入口在当前版本仍可用。

var main: Node
var f := 0


func _init() -> void:
	call_deferred("run")


func w(n := 1) -> void:
	for i in n:
		await RenderingServer.frame_pre_draw
		f += 1


func run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main._autosave_on = false
	await w(6)
	print("[probe] title_active=", main._title_active, " zone=", main.get("zone_id"))
	main._resume_after_avatar_or_title()
	await w(4)
	print("[probe] mode=", main.actor_controller.mode())
	# 种植
	var plot: Node3D = main.farm_field.find("home_plot")
	print("[probe] plot=", plot)
	if plot != null:
		print("[probe] plant=", plot.perform("plant", "lettuce"))
		await w(4)
		print("[probe] water=", plot.perform("water", ""))
		await w(4)
	# 航行
	main._select_landing({"zone": "sea_supply", "landing": "main"})
	var s := f
	while main.actor_controller.mode() != 2 and f - s < 400:
		await w(1)
	print("[probe] sailing mode=", main.actor_controller.mode(), " f=", f, " boat=", main.boat.global_position)
	var s2 := f
	while not main.boat.starts_sailing() and f - s2 < 1200:
		await w(1)
	print("[probe] docked? f=", f, " boat=", main.boat.global_position, " zone=", main.get("zone_id"))
	# 下潜
	main._debug_teleport("zone1")
	await w(6)
	main._on_dive()
	var s3 := f
	while not (main.dive.active and not main.dive.switching) and f - s3 < 900:
		await w(1)
	print("[probe] dive active=", main.dive.active, " f=", f, " map=", main.dive.map_id)
	await w(30)
	var rt = main.dive.runtime
	print("[probe] rt=", rt, " pos=", rt.get("diver_pos") if rt != null else "null")
	main.dive.surface()
	var s4 := f
	while main.dive.active and f - s4 < 900:
		await w(1)
	print("[probe] surfaced f=", f)
	print("[probe] done")
	quit(0)
