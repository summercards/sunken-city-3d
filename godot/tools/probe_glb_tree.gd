extends SceneTree
## 打印 GLB 导入后的节点路径、surface 数与材质名，用于生成预制体的 override 路径。
##   --script res://tools/probe_glb_tree.gd -- --scene=res://assets/models/facilities/water_building_005/water_building_005_above_water.glb

func _init() -> void:
	call_deferred("run")


func walk(node: Node, path: String, lines: Array) -> void:
	var here := path if path != "" else "."
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mesh := mi.mesh
		var names: Array[String] = []
		if mesh:
			for i in mesh.get_surface_count():
				var mat := mesh.surface_get_material(i)
				names.append(mat.resource_name if mat else "?")
		lines.append("%s|%d|%s" % [here, mesh.get_surface_count() if mesh else -1, ",".join(names)])
	for child in node.get_children():
		walk(child, here + "/" + str(child.name) if path != "" else str(child.name), lines)


func run() -> void:
	var target := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			target = arg.substr(8)
	if target == "":
		print("[tree] missing --scene")
		quit(1)
		return
	var scene := (load(target) as PackedScene).instantiate()
	var lines: Array = []
	walk(scene, "", lines)
	print("[tree] %s  nodes=%d" % [target, lines.size()])
	for line in lines:
		print("[tree] ", line)
	scene.free()
	quit(0)
