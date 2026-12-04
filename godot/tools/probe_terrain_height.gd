extends SceneTree
## 读取海床真实高度，用于给海上建筑选落点。
##   --script res://tools/probe_terrain_height.gd -- --at=210,178 --at=150,175
## 只加载海床场景，不加载 main 脚本及其玩法依赖。

const SEABED := "res://scenes/world/sunken_seabed.tscn"


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var points: Array[Vector2] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--at="):
			var f := arg.substr(5).split(",")
			points.append(Vector2(float(f[0]), float(f[1])))
	if points.is_empty():
		points = [Vector2(210, 178), Vector2(175, 175), Vector2(150, 175),
				Vector2(204, 176), Vector2(230, 150), Vector2(120, 190)]
	var bed := (load(SEABED) as PackedScene).instantiate()
	root.add_child(bed)
	for i in 10:
		await process_frame
	var data = bed.get("data")
	if data == null:
		print("[probe] Terrain3D data unavailable")
		quit(1)
		return
	var region_size: float = 0.0
	if data.get("region_size") != null:
		region_size = float(data.region_size)
	print("[probe] region_size=", region_size)
	for p in points:
		var h := float(data.get_height(Vector3(p.x, 0.0, p.y)))
		print("[probe] x=%.1f z=%.1f  seabed_y=%.2f  clearance_to_water=%.2f m"
				% [p.x, p.y, h, 1.12 - h])
	quit(0)
