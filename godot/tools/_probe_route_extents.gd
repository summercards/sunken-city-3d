extends SceneTree
## 一次性：从**真实烘焙曲线**读每条鱼群路线的包围范围（不是控制点）。
##
## ⚠️ 之前用正则从生成脚本里抠 `Vector3(...)` 抠错了：每条路线写的是
## [位置, 入手柄, 出手柄] 三元组，正则把手柄偏移也当成了控制点（y 出现 0.0 / -0.4 就是它）。
## 路线是否冲突只能问真实的曲线，不能靠解析脚本文本。
##
## 用完即删。

const PATH := "res://scenes/underwater/sunroom_region.tscn"


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	var paths := scene.get_node("FishPaths")
	for route in paths.get_children():
		var path := route as Path3D
		if path == null or path.curve == null:
			continue
		var curve: Curve3D = path.curve
		var length := curve.get_baked_length()
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		var steps := maxi(8, int(length / 2.0))
		for i in steps + 1:
			var p := curve.sample_baked(length * float(i) / float(steps))
			lo = lo.min(p)
			hi = hi.max(p)
		print("[ext] %-16s 长 %6.1f  x[%6.0f,%6.0f] y[%6.1f,%6.1f] z[%6.0f,%6.0f]" % [
			route.name, length, lo.x, hi.x, lo.y, hi.y, lo.z, hi.z])
	quit(0)
