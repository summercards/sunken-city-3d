extends SceneTree
## 临时探针：泊位点与海底区域坐标。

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
	main._resume_after_avatar_or_title()
	await w(4)
	print("[p] boat=", main.boat.global_position, " mode=", main.actor_controller.mode())
	for key in main.get("_zone_nodes"):
		var zone = main.get("_zone_nodes")[key]
		if zone.has_method("landing_points"):
			for point in zone.landing_points():
				var park = point.get_node_or_null("BoatPark")
				print("[p] zone=%s landing=%s point=%s park=%s" % [key, point.landing_id,
					str((point as Node3D).global_position), str((park as Node3D).global_position) if park else "-"])
	quit(0)
