extends SceneTree
## 从 coffehouse 的实际几何派生角色实体与船体接触碰撞。
##
## 与 probe_surface_collision_authoring.gd 同一做法：扫可见网格三角形 ->
## ConcavePolygonShape3D -> 存 .scn。碰撞不塞进 GLB，由装配场景拥有。
##
## 为什么不能用「逐对象 AABB 出盒子」：这栋建筑的舷墙是曲线船舷，一个 bulwark 对象的
## AABB 横跨整个船宽；绳栏/栏杆的横杆 AABB 会把整圈包成实心块。逐对象盒子要么把甲板
## 堵死，要么挡不住人。所以这里按 asset_key 的**几何语义**选三角形：
##
##   - 整件参与（墙、舱体、吧台、家具、甲板面）：全部三角形
##   - 只取「立柱 + 横杆」（绳栏、护栏）：跳过绳索与细交叉件，避免上百个细碎面
##   - 船壳：只取水线以上到舷墙顶这一段，避免整片船底
##
## 悬挂件（顶棚、布幔、旗、吊灯、灯笼、咖啡豆袋、吊杯）、枝叶、台面小件、
## 船外侧挂件全部排除 —— 判据是下沿高于 甲板面 + BODY_HEIGHT (2.24 m)。
##
## 用法：godot --headless --path godot --script res://tools/author_coffehouse_collision.gd

const LAYOUT := "res://scenes/components/surface_collision/coffehouse_layout.json"
const OUT_DIR := "res://scenes/components/surface_collision/"
const ACTOR_LAYER := 8192
const HULL_LAYER := 4096
const BODY_RADIUS := 0.22
const BODY_HEIGHT := 1.30

## 参与角色实体碰撞的构件 -> 参与方式。
##   "all"    整件全部三角形（实心围护、大件家具、支撑面）
##   "posts"  只取立柱与横杆（栏杆/绳栏/木架，跳过绳索与细交叉件）
const ACTOR_SOLID := {
	# 支撑面
	"deck_floor": "all", "boarding_platform": "all",
	# 实心围护
	"back_wall": "all", "cabin_shell": "all", "cabin_front": "all",
	"cabin_door": "all", "cabin_window": "all", "roof_slab": "all",
	# 栏杆与木架：只取柱与杆
	"bow_rail": "posts", "roof_rail": "posts", "pergola_frame": "posts",
	# 大件陈设
	"bar_counter": "all", "bar_stool": "all", "side_table": "all",
	"bow_bench": "all", "awning_pole": "all",
	"bed": "all", "bedside_lamp": "all",
	# water_purifier 已于第四轮按用户要求挂到船尾横梁外侧（船外、无可行走面），
	# 不再进角色碰撞 —— 留着只会在船外生成实体三角面。船壳本身已挡住来船。
	# 屋顶陈设
	"roof_planter_box": "all", "roof_crate": "all", "bean_sack": "all",
	"watering_can": "all",
	# hull_shell 单独处理（见 HULL_BAND）：舷墙是曲线，要按高度带裁。
}
## 船壳参与角色实体的部分：甲板面以上到舷墙顶。
## 舷墙顶实测 z 1.36（船头段）/ 1.18（船尾段），gunwale cap 顶 1.47/1.29。
## 取到 1.50 让整圈舷墙都挡住胶囊；船底与水线以下不取。
const HULL_ACTOR_BAND := Vector2(0.90, 1.50)
## 船体接触（layer 4096）：水线以上 1.6 m。船底以下不取。
const HULL_CONTACT_BAND := Vector2(0.0, 1.6)

## 船体接触参与构件。
const HULL_SOLID := {"hull_shell": true, "boarding_platform": true}

## 可见踏步只负责表现：连续斜坡由包装场景的 _ramp() 提供，踏步实体不进角色碰撞。
## 踏步踢面实测 0.25 m（踏台 0.35 -> 低踏 0.60）与 0.30 m（低踏 -> 高踏 0.90），
## 竖直面会让胶囊被挡在踏台上，坡面再连续也走不上去。
const ACTOR_EXCLUDE := {"boarding_platform": ["step"]}

## 栏杆类构件里，只保留名字含这些词的三角形来源对象。
const POST_WORDS := ["post", "bar", "column", "beam", "leg", "pillar", "stanchion", "rail"]

var _layout: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	# Generation is only allowed in the external, reviewable project copy.
	if not FileAccess.file_exists("res://.sea-generation-candidate"):
		push_error("[coffehouse-collision] use a generation candidate, not the live project")
		quit(2)
		return
	_layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	if _layout.is_empty():
		push_error("[coffehouse-collision] 无法读取 %s" % LAYOUT)
		quit(2)
		return
	var packed := load("res://scenes/facilities/coffehouse.tscn") as PackedScene
	if packed == null:
		push_error("[coffehouse-collision] 无法加载装配场景")
		quit(2)
		return
	var scene := packed.instantiate() as Node3D
	var visual := scene.get_node("Visual")

	var actor_faces := PackedVector3Array()
	var hull_faces := PackedVector3Array()
	var per_key := {}
	for entry: Dictionary in _layout["instances"]:
		var key: String = entry["asset_key"]
		var node := visual.get_node_or_null("%s/%s" % [entry["group"], entry["node"]]) as Node3D
		if node == null:
			push_error("[coffehouse-collision] 缺实例 %s" % entry["node"])
			continue
		if key == "hull_shell":
			var all := _faces(node, [])
			var enlarged: bool = _layout.get("version", "v001") == "v002"
			var band := _clip_band(all, 1.48 if enlarged else HULL_ACTOR_BAND.x, 2.60 if enlarged else HULL_ACTOR_BAND.y)
			actor_faces.append_array(band)
			hull_faces.append_array(_clip_band(all, HULL_CONTACT_BAND.x, HULL_CONTACT_BAND.y))
			per_key[key] = band.size() / 3
			continue
		if ACTOR_SOLID.has(key):
			var mode: String = ACTOR_SOLID[key]
			var faces := _faces(node, [] if mode == "all" else POST_WORDS)
			if ACTOR_EXCLUDE.has(key):
				# 踏步只负责表现：把台阶实体从角色碰撞里剔掉，连续坡面由 _ramp() 提供。
				faces = _reject(faces, _faces(node, ACTOR_EXCLUDE[key]))
			actor_faces.append_array(faces)
			per_key[key] = faces.size() / 3
		# The stern-mounted purifier remains outside the player's walk domain, but
		# its enlarged projecting geometry must stop a real boat in the water band.
		if HULL_SOLID.has(key) or (key == "water_purifier" and _layout.get("version", "v001") == "v002"):
			hull_faces.append_array(_clip_band(_faces(node, []), HULL_CONTACT_BAND.x, HULL_CONTACT_BAND.y))
			per_key[key + "@hull"] = _faces(node, []).size() / 3

	# 登船踏台两级台阶 -> 一条连续斜坡（规范：可见踏步只负责表现，包装场景负责连续斜坡）。
	# 实测台阶 low x[0.80,1.90] z[2.16,2.50] 顶 0.60；high z[1.84,2.16] 顶 0.90；
	# 平台面 0.35（z 2.50 起）、甲板面 0.94（z 1.84 起，甲板前缘实测 1.79/1.77）。
	# 坡面从 (z=2.50, y=0.35) 升到 (z=1.84, y=0.94)：升高 0.59 / 水平 0.66 ≈ 41.8°，
	# 低于 CharacterMotor.floor_max_angle 48°，胶囊能走上去。
	actor_faces.append_array(_ramp())
	per_key["@ramp"] = 8

	scene.free()
	if actor_faces.is_empty() or hull_faces.is_empty():
		push_error("[coffehouse-collision] 几何为空 actor=%d hull=%d"
			% [actor_faces.size(), hull_faces.size()])
		quit(2)
		return
	var suffix: String = _layout.get("collision_suffix", "")
	if not _save("coffehouse_actor_collision" + suffix, actor_faces, ACTOR_LAYER) or not _save("coffehouse_hull_collision" + suffix, hull_faces, HULL_LAYER):
		quit(2)
		return
	var keys := per_key.keys()
	keys.sort()
	var parts: PackedStringArray = []
	for k: String in keys:
		parts.append("%s=%d" % [k, per_key[k]])
	print("[coffehouse-collision] actor tris=%d hull tris=%d"
		% [actor_faces.size() / 3, hull_faces.size() / 3])
	print("[coffehouse-collision] per key: %s" % ", ".join(parts))
	quit(0)


## 扫实例子树的可见网格三角形，换算到装配根局部空间。
## name_filter 非空时只取对象名含任一关键词的网格（栏杆类用来跳过绳索与细交叉件）。
##
## 起点 pose 必须是 node 自身的 transform —— 与 probe_surface_collision_authoring.gd
## 的 _pose(root, node) 同一约定（从 node 自身向上累乘）。用 IDENTITY 起会丢掉实例
## 摆位，把所有非零 origin 的实例几何塌到原点：甲板面会掉到 0.24 而不是 0.94，
## 净水桶/吧凳/吧台处自然什么都打不到。
func _faces(node: Node3D, name_filter: Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	var stack: Array = [[node, node.transform]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var current: Node3D = item[0]
		var pose: Transform3D = item[1]
		if current is MeshInstance3D:
			var mi := current as MeshInstance3D
			if mi.mesh != null and mi.is_visible_in_tree() and _accept(str(mi.name), name_filter):
				var local := mi.mesh.get_faces()
				for i in range(0, local.size() - 2, 3):
					var a := pose * local[i]
					var b := pose * local[i + 1]
					var c := pose * local[i + 2]
					if (b - a).cross(c - a).length_squared() < 1e-10:
						continue
					result.append_array(PackedVector3Array([a, b, c]))
		for child in current.get_children():
			if child is Node3D:
				stack.append([child, pose * (child as Node3D).transform])
	return result


func _accept(name: String, name_filter: Array) -> bool:
	if name_filter.is_empty():
		return true
	var lower := name.to_lower()
	for word: String in name_filter:
		if lower.contains(word):
			return true
	return false


## 从 all 里剔除 drop 里出现过的三角形（按量化后的顶点三元组比对）。
## 台阶与平台板在同一个组件里，不能靠 name_filter 一次分清，所以先整件取回再减。
func _reject(all: PackedVector3Array, drop: PackedVector3Array) -> PackedVector3Array:
	if drop.is_empty():
		return all
	var keys := {}
	for i in range(0, drop.size() - 2, 3):
		keys[_tri_key(drop[i], drop[i + 1], drop[i + 2])] = true
	var result := PackedVector3Array()
	for i in range(0, all.size() - 2, 3):
		if not keys.has(_tri_key(all[i], all[i + 1], all[i + 2])):
			result.append_array(PackedVector3Array([all[i], all[i + 1], all[i + 2]]))
	return result


## 三角形键：顶点量化到 0.1 mm，绕序归一化（绕序不同也算同一面）。
func _tri_key(a: Vector3, b: Vector3, c: Vector3) -> String:
	var qa := a.snapped(Vector3.ONE * 0.0001)
	var qb := b.snapped(Vector3.ONE * 0.0001)
	var qc := c.snapped(Vector3.ONE * 0.0001)
	var sa := "%s|%s|%s" % [qa.x, qa.y, qa.z]
	var sb := "%s|%s|%s" % [qb.x, qb.y, qb.z]
	var sc := "%s|%s|%s" % [qc.x, qc.y, qc.z]
	var parts: Array[String] = [sa, sb, sc]
	parts.sort()
	return "/".join(parts)


## 连续斜坡：顶段平板 + 鼻线坡面，带 0.20 厚度，坡面朝上。
##
## 几何来自 tools/build_coffehouse_scene.py（与 analyze_walkable.py 裁出的两条共边线
## 同源），三处必须一致：
##   顶段平板 z 1.78..2.12 @ y=0.94   填掉甲板前缘到高踏之间的缺口
##   鼻线坡面 z 2.12..2.79，y 0.94->0.35  过两个踏步外沿，41.4° < 48°
##   顶边 x 0.98..1.74（甲板可达走廊整条边）/ 坡脚 x 0.80..1.90（台阶 footprint）
##
## 为什么不能走 (2.50,0.35)->(1.84,0.94)：那条坡面低于可见踏步顶面，
## 角色脚会陷进踏步最多 0.25 m（低踏顶 0.60、高踏顶 0.90）。
func _ramp() -> PackedVector3Array:
	var low_y: float = _layout["platform_top"]
	var high_y: float = _layout["deck_top"]
	var spec: Dictionary = _layout["ramp"]
	# Nav uses capsule-centre clearance; the real supporting slab extends
	# to the full tread width, with independent solid rail geometry at its sides.
	var tx: Array = spec.get("physical_x", spec["top_x"])
	var fx: Array = spec.get("physical_x", spec["foot_x"])
	var tx0: float = tx[0]
	var tx1: float = tx[1]
	var fx0: float = fx[0]
	var fx1: float = fx[1]
	var z_top: float = spec["z_top"]
	var z_flat: float = spec["z_flat"]
	var z_foot: float = spec["z_foot"]
	var k: float = (z_flat - z_top) / (z_foot - z_top)
	var mx0: float = lerpf(tx0, fx0, k)
	var mx1: float = lerpf(tx1, fx1, k)
	var a := Vector3(tx0, high_y, z_top)
	var b := Vector3(tx1, high_y, z_top)
	var c := Vector3(mx1, high_y, z_flat)
	var d := Vector3(mx0, high_y, z_flat)
	var e := Vector3(fx0, low_y, z_foot)
	var f := Vector3(fx1, low_y, z_foot)
	var down := Vector3(0, -float(spec["thickness"]), 0)
	return PackedVector3Array([
		# 顶面：平板两个三角形 + 坡面两个三角形
		a, d, c, a, c, b,
		d, e, f, d, f, c,
		# 底面（反向绕序），给坡面体一个厚度，胶囊不会从背面穿进去
		a + down, c + down, d + down, a + down, b + down, c + down,
		d + down, f + down, e + down, d + down, c + down, f + down,
	])


## 把三角形裁到 [lo, hi] 的高度带内（与 probe 脚本同一手法）。
func _clip_band(faces: PackedVector3Array, lo: float, hi: float) -> PackedVector3Array:
	var result := PackedVector3Array()
	for i in range(0, faces.size() - 2, 3):
		var section := PackedVector3Array([faces[i], faces[i + 1], faces[i + 2]])
		section = Geometry3D.clip_polygon(section, Plane(Vector3.DOWN, -lo))
		section = Geometry3D.clip_polygon(section, Plane(Vector3.UP, hi))
		for j in range(1, section.size() - 1):
			result.append_array(PackedVector3Array([section[0], section[j], section[j + 1]]))
	return result


func _save(label: String, faces: PackedVector3Array, layer: int) -> bool:
	var body := StaticBody3D.new()
	body.name = label.to_pascal_case()
	body.collision_layer = layer
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.name = "Mesh"
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	collider.shape = shape
	body.add_child(collider)
	collider.owner = body
	var packed := PackedScene.new()
	packed.pack(body)
	var result := ResourceSaver.save(packed, OUT_DIR + label + ".scn", ResourceSaver.FLAG_COMPRESS)
	body.free()
	return result == OK
