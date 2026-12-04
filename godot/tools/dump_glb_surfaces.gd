extends SceneTree
## 导出 GLB 导入后的真实节点路径与表面材质名，供预制体生成器读取（不猜名字）。
##   --script res://tools/dump_glb_surfaces.gd -- --scene=<res://...glb> --out=<绝对路径.json>

var lines: Array = []


func _init() -> void:
	call_deferred("run")


func walk(node: Node, path: String) -> void:
	var here := str(node.name) if path == "" else path + "/" + str(node.name)
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var surfaces: Array = []
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(i)
				surfaces.append(mat.resource_name if mat else "")
		lines.append({"path": here, "surfaces": surfaces})
	for child in node.get_children():
		walk(child, here)


func run() -> void:
	var target := ""
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			target = arg.substr(8)
		elif arg.begins_with("--out="):
			out = arg.substr(6)
	var scene := (load(target) as PackedScene).instantiate()
	# 只取实例根的子树：实例化成 "Visual/Above" 后，GLB 场景根名会被替换掉，
	# 因此路径必须相对根节点，不能带 GLB 内部那层场景名。
	for child in scene.get_children():
		walk(child, "")
	var payload := JSON.stringify({"scene": target, "nodes": lines}, "  ")
	var handle := FileAccess.open(out, FileAccess.WRITE)
	handle.store_string(payload)
	handle.close()
	print("[dump] %d 节点 → %s" % [lines.size(), out])
	scene.free()
	quit(0)
