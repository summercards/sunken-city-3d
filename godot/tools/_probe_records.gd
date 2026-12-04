extends SceneTree
## 临时探针：列出主场景里可上镜的新内容（花屋、香樟、005）与全局包围盒。

func _init() -> void:
	call_deferred("run")


func bbox(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for mi in _meshes(n):
		var b: AABB = mi.global_transform * mi.get_aabb()
		if first:
			box = b
			first = false
		else:
			box = box.merge(b)
	return box


func _meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D and n.visible:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out


func run() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main._autosave_on = false
	for i in 20:
		await process_frame
	print("=== SeaStructures ===")
	var host: Node = main.get_node("World/SeaStructures")
	for c in host.get_children():
		if c is Node3D:
			var b := bbox(c)
			print("%-32s pos=%s size=%s" % [c.name, str((c as Node3D).global_position), str(b.size)])
	print("=== Camphor ===")
	for n in _find(main, "Camphor"):
		var b2 := bbox(n)
		print("%-40s parent=%s pos=%s size=%s" % [n.name, n.get_parent().name, str((n as Node3D).global_position), str(b2.size)])
	print("=== World children ===")
	for c in main.get_node("World").get_children():
		print(c.name, " ", c.get_class(), " ", c.get_script() != null)
	quit(0)


func _find(n: Node, prefix: String) -> Array:
	var out: Array = []
	if str(n.name).begins_with(prefix):
		out.append(n)
	for c in n.get_children():
		out.append_array(_find(c, prefix))
	return out
