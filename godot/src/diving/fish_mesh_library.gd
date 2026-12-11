extends RefCounted
## 家园海底鱼群的网格库：从导入的 FBX 取出近 / 中 / 远三档 LOD，烘焙成可直接进 MultiMesh 的 ArrayMesh。
##
## 为什么不能直接用导入场景里的 mesh：
##   FBX 按厘米写，Godot 在骨架节点上挂 100 倍缩放来还原单位（同时把鱼头转到 -Z）。
##   MultiMesh 取的是 mesh 资源本身，拿到的是局部空间里缩小 100 倍、且朝向未转正的网格。
##   所以这里沿父链累乘变换把顶点烘焙到「路径空间同构」的米制帧：体侧 = X、背 = +Y、吻端 = -Z。
##
## 蒙皮通道在这里剥掉：运行时鱼群不走骨骼，摆尾由 fish_swim.gdshader 按脊椎参数 s 做，
## 而 s 存在 UV.x（与 FBX 的蒙皮权重同源），所以动画口径不会和骨骼分叉。

const SOURCE := "res://assets/models/underwater/fish/sea_fish.fbx"
const LOD_NODE_NAMES: Array[String] = ["fish_lod0", "fish_lod1", "fish_lod2"]
const LOD_LABELS: Array[String] = ["近", "中", "远"]

## 水下黑影的剪影色与着色器。
##
## 为什么放在网格库而不是各自一份：钓点区域的黑影（`fish_school_visual.gd`）与咬钩前
## 游来的那条影子（`fishing_shadow.gd`）**必须是同一种东西** —— 之前两边各写一个
## `#0a2731` 常量、靠注释「同值」互相约束，谁改一边另一边就悄悄分叉。
## 现在颜色、着色器、材质实例都只有这一处，两处影子拿到的就是同一个对象。
const SILHOUETTE_SHADER := preload("res://shaders/fish_silhouette.gdshader")
const SILHOUETTE_COLOR := Color("#0a2731")

static var _cache: Dictionary = {}
static var _stats: Dictionary = {}
static var _bounds: Array = []
static var _silhouette: ShaderMaterial


## 全项目唯一的一份黑影剪影材质。
##
## 必须是**不透明**（着色器不写 ALPHA + depth_draw_opaque）：水面 shader 读屏幕与
## 深度纹理做折射与吸收，透明物体不写深度会被当「水下空白」整片抹掉。
static func silhouette_material() -> ShaderMaterial:
	if _silhouette == null:
		_silhouette = ShaderMaterial.new()
		_silhouette.shader = SILHOUETTE_SHADER
		_silhouette.set_shader_parameter("silhouette_color", SILHOUETTE_COLOR)
	return _silhouette


static func mesh(index: int) -> ArrayMesh:
	if not _cache.has(index):
		_cache[index] = _bake(LOD_NODE_NAMES[index])
	return _cache[index]


## 近景模型的实测包围盒（体长 1 m）：`[中心, 半尺寸]`，两者都在网格局部空间里。
##
## ⚠️ 中心**不一定在原点**：烘焙后的帧只保证吻端在 -Z、背在 +Y、体长 1 m，
## 网格原点未必落在几何中心。所以判断两条鱼穿插时必须用「盒子中心」而不是「实例原点」，
## 否则两条体长不同的鱼会被算错半个身位。
static func body_bounds() -> Array:
	if _bounds.is_empty():
		var arrays := mesh(0).surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var min_v := Vector3(INF, INF, INF)
		var max_v := Vector3(-INF, -INF, -INF)
		for v in vertices:
			min_v = min_v.min(v)
			max_v = max_v.max(v)
		_bounds = [(min_v + max_v) * 0.5, (max_v - min_v) * 0.5]
	return _bounds


static func triangle_counts() -> Dictionary:
	if _stats.is_empty():
		for i in LOD_NODE_NAMES.size():
			var baked := mesh(i)
			var total := 0
			for surface in baked.get_surface_count():
				var arrays := baked.surface_get_arrays(surface)
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				total += (indices.size() if indices.size() > 0 else arrays[Mesh.ARRAY_VERTEX].size()) / 3
			_stats[LOD_NODE_NAMES[i]] = total
	return _stats


static func clear_cache() -> void:
	_cache.clear()
	_stats.clear()
	_silhouette = null


## 沿父链累乘到场景根，得到 mesh 局部 → 场景根的变换。
## 不入树，所以不能用 global_transform（未入树节点上是未定义值）。
static func _accumulated_transform(node: Node) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current: Node = node
	while current is Node3D:
		result = (current as Node3D).transform * result
		current = current.get_parent()
	return result


static func _bake(node_name: String) -> ArrayMesh:
	var scene := (load(SOURCE) as PackedScene).instantiate()
	var instance := scene.find_child(node_name, true, false) as MeshInstance3D
	if instance == null or instance.mesh == null:
		scene.free()
		push_error("鱼 FBX 里找不到 %s，资产需要重新生成" % node_name)
		return ArrayMesh.new()

	var xform := _accumulated_transform(instance)
	var out := ArrayMesh.new()
	for surface in instance.mesh.get_surface_count():
		var arrays := instance.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var baked_vertices := PackedVector3Array()
		baked_vertices.resize(vertices.size())
		for i in vertices.size():
			baked_vertices[i] = xform * vertices[i]
		var baked_normals := PackedVector3Array()
		baked_normals.resize(normals.size())
		for i in normals.size():
			baked_normals[i] = (xform.basis * normals[i]).normalized()

		var baked := []
		baked.resize(Mesh.ARRAY_MAX)
		baked[Mesh.ARRAY_VERTEX] = baked_vertices
		baked[Mesh.ARRAY_NORMAL] = baked_normals
		# UV.x = 脊椎参数 s、UV.y = 绕体一周的相位；顶点色 r = AO、g = 分区。
		# 这两组是着色器摆尾与配色的唯一输入，必须原样带过来。
		baked[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_TEX_UV]
		baked[Mesh.ARRAY_COLOR] = arrays[Mesh.ARRAY_COLOR]
		baked[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, baked)

	scene.free()
	return out


## 烘焙结果的帧约定自检：吻端在 -Z、背在 +Y、体长约 1 m。返回空串表示合格。
static func frame_error() -> String:
	var arrays := mesh(0).surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	if vertices.is_empty() or uvs.size() != vertices.size():
		return "顶点或 UV 缺失"
	var min_z := INF
	var max_z := -INF
	var nose_z := 0.0
	var nose_count := 0
	var tail_z := 0.0
	var tail_count := 0
	var max_y := -INF
	for i in vertices.size():
		var v := vertices[i]
		min_z = minf(min_z, v.z)
		max_z = maxf(max_z, v.z)
		max_y = maxf(max_y, v.y)
		if uvs[i].x < 0.02:
			nose_z += v.z
			nose_count += 1
		elif uvs[i].x > 0.95:
			tail_z += v.z
			tail_count += 1
	if nose_count == 0 or tail_count == 0:
		return "UV.x 里没有脊椎参数（吻端 / 尾端都取不到）"
	nose_z /= nose_count
	tail_z /= tail_count
	if nose_z >= tail_z:
		return "吻端没有朝向 -Z（nose_z=%.3f tail_z=%.3f）" % [nose_z, tail_z]
	var length := max_z - min_z
	if absf(length - 1.0) > 0.05:
		return "体长 %.3f m 不是 1.0（单位没烘焙对）" % length
	if max_y < 0.05:
		return "背鳍没有朝 +Y（max_y=%.3f）" % max_y
	return ""
