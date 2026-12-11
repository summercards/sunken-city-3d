extends SceneTree
## 临时：核验鱼 FBX 导入 Godot 后，蒙皮骨架与三套动画是否真的在。
## 用户明确要求「完整的 blender 模型 + 蒙皮文件 + 动画文件」，所以资产侧必须齐，
## 即使运行时走 shader 摆尾、不逐条跑骨骼。
const SOURCE := "res://assets/models/underwater/fish/sea_fish.fbx"


func _init() -> void:
	call_deferred("run")


func _dump(node: Node, depth: int) -> void:
	var extra := ""
	if node is Node3D:
		var t := (node as Node3D).transform
		extra = " pos=%s scale=%s" % [str(t.origin), str(t.basis.get_scale())]
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		extra += " surfaces=%d" % (mi.mesh.get_surface_count() if mi.mesh != null else -1)
		var skin := mi.skin
		extra += " skin=%s" % ("有(%d 个 bind)" % skin.get_bind_count() if skin != null else "无")
	if node is Skeleton3D:
		extra += " bones=%d" % (node as Skeleton3D).get_bone_count()
	if node is AnimationPlayer:
		var ap := node as AnimationPlayer
		extra += " anims=%s" % str(ap.get_animation_list())
	print("[fish] %s%s (%s)%s" % ["  ".repeat(depth), node.name, node.get_class(), extra])
	for child in node.get_children():
		_dump(child, depth + 1)


func run() -> void:
	var packed := load(SOURCE) as PackedScene
	if packed == null:
		printerr("[fish] 读不到 %s" % SOURCE)
		quit(1)
		return
	var scene := packed.instantiate()
	print("[fish] 场景根=%s 类型=%s" % [scene.name, scene.get_class()])

	# 节点树（缩进打印，看骨架挂在哪）。
	_dump(scene, 0)

	# 动画明细：时长、轨道数、是否循环。
	for node in scene.find_children("*", "AnimationPlayer", true, false):
		var player := node as AnimationPlayer
		for anim_name in player.get_animation_list():
			var anim := player.get_animation(anim_name)
			print("[fish] 动画 %-14s 时长=%.3f s  轨道=%-3d  循环=%s" % [
				anim_name, anim.length, anim.get_track_count(), str(anim.loop_mode)])

	# 蒙皮权重是否真的存在（ARRAY_BONES / ARRAY_WEIGHTS）。
	for lod_name in ["fish_lod0", "fish_lod1", "fish_lod2"]:
		var instance := scene.find_child(lod_name, true, false) as MeshInstance3D
		if instance == null or instance.mesh == null:
			printerr("[fish] 找不到 %s" % lod_name)
			continue
		var arrays := instance.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: Variant = arrays[Mesh.ARRAY_BONES]
		var weights: Variant = arrays[Mesh.ARRAY_WEIGHTS]
		var uvs: Variant = arrays[Mesh.ARRAY_TEX_UV]
		var colors: Variant = arrays[Mesh.ARRAY_COLOR]
		print("[fish] %-10s 顶点=%-4d 蒙皮权重=%s  UV=%s  顶点色=%s" % [
			lod_name, verts.size(),
			"有(%d 条)" % (bones as PackedInt32Array).size() if bones != null else "无",
			"有" if uvs != null else "无",
			"有" if colors != null else "无"])
		if bones != null:
			var bone_array := bones as PackedInt32Array
			var weight_array := weights as PackedFloat32Array
			var bad := 0
			for i in verts.size():
				var total := 0.0
				for k in 4:
					total += weight_array[i * 4 + k]
				if absf(total - 1.0) > 0.01:
					bad += 1
			print("[fish]   权重和≠1 的顶点=%d（0 = 蒙皮正常）" % bad)

	scene.free()
	quit(0)
