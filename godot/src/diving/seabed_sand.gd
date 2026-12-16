extends Node3D
## 家园海底沙层：加载离线烘焙的沙层网格（和地表一致），并维护「踩踏压痕」与扬沙。
##
## 为什么网格是烘焙的：城市全部三角面 2,903,296，可行走地面 119,110 面 / 148,259 m²，
## 运行时遍历城市网格接地要几十秒。烘焙脚本 `tools/build_seabed_sand.gd` 一次算好落盘：
## 13,936 三角面（城市的 0.48%）、36 块、覆盖 32,931 m²。
##
## 踩踏的「软」由三层叠出来，缺一层就只是硬地：
##   1. 压痕图：角色贴底时往一张跟随潜水员的世界空间窗口图里盖软印章，
##      着色器按压痕梯度扰动法线做出坑的明暗，压实处变暗（湿沙）、颗粒对比度降低。
##      压痕不消失（深海沙没有潮水回填），只在窗口滑走时自然丢在身后。
##   2. 扬沙：贴底移动时从脚边扬起一小团沙尘，悬浮颗粒慢慢沉下去。
##   3. 沉陷感：角色贴底时身体略微下沉并压低重心（由 DiveRuntimeController 的贴底收蹼
##      姿势承担，这里只在压痕上盖一个更深的章）。
##
## 沙层纯视觉：不建碰撞（玩家踩的还是城市铺装），不写 ALPHA（走边缘 discard）。

const SHADER := preload("res://shaders/seabed_sand.gdshader")
const MATERIAL_LIB := preload("res://src/diving/uw_materials.gd")
const BAKED_BIN := "res://assets/baked/seabed_sand.bin"
const BAKED_JSON := "res://assets/baked/seabed_sand.json"
const BAKED_MASK := "res://assets/baked/seabed_sand_mask.bin"
const MAGIC := 0x53414E44

## 压痕窗口边长（米）。512² 贴图 → 每格 12.5 cm，脚印半径约 4 格，够圆。
@export var stamp_extent := 64.0
@export var stamp_resolution := 512
## 盖章半径（米）：一个脚印的宽度。
@export_range(0.1, 2.0, 0.05) var stamp_radius := 0.42
## 每盖一个章的压实强度上限。反复踩同一处会叠深，但封顶。
@export_range(0.0, 1.0, 0.05) var stamp_strength := 0.78
## 两次盖章的最小间隔（秒）/ 最小位移（米）：避免站着不动把沙踩成实心坑。
@export var stamp_interval := 0.16
@export var stamp_step := 0.34
## 贴底距离阈值（米）：角色离地比它更近才算「踩在沙上」。
@export_range(0.05, 3.0, 0.05) var contact_height := 0.72

@export_group("扬沙")
@export var puffs_enabled := true
@export_range(1, 96, 1) var puff_pool := 40
@export_range(0.2, 4.0, 0.05) var puff_size := 1.15
@export_range(0.5, 6.0, 0.05) var puff_lifetime := 2.6
## 每秒最多扬起几团。
@export_range(0.0, 20.0, 0.5) var puff_rate := 5.0
@export var puff_color := Color(0.80, 0.74, 0.58, 0.34)
## 区域水位与当前视角深度：由区域每帧推过来（扬沙材质走屏幕水雾，要同一口径）。
var water_level := 101.587442
var view_depth := 10.0

var _shelf_material: ShaderMaterial
var _meadow_material: ShaderMaterial
var _reef_material: ShaderMaterial
var _material: ShaderMaterial
var _stamp: Image
var _stamp_texture: ImageTexture
var _stamp_dirty := false
var _stamp_center := Vector2.ZERO
var _stamp_origin := Vector2.INF
var _last_stamp_time := -100.0
var _last_stamp_position := Vector3.INF
var _clock := 0.0
var _puffs: Array[Dictionary] = []
var _puff_multimesh: MultiMesh
var _puff_index := 0
var _puff_cooldown := 0.0
var _chunks: Array[MeshInstance3D] = []
var _stats: Dictionary = {}
var _ready_done := false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_stamp = Image.create(stamp_resolution, stamp_resolution, false, Image.FORMAT_R8)
	_stamp.fill(Color(0.0, 0.0, 0.0, 1.0))
	_stamp_texture = ImageTexture.create_from_image(_stamp)
	_material.set_shader_parameter("stamp_map", _stamp_texture)
	_material.set_shader_parameter("stamp_extent", stamp_extent)
	_material.set_shader_parameter("stamp_enabled", false)
	MATERIAL_LIB.register_external(_material)
	_load_baked()
	_load_mask()
	_build_tidepool()
	_meadow_material=ShaderMaterial.new()
	_meadow_material.shader=preload("res://shaders/meadow.gdshader")
	_shelf_material=ShaderMaterial.new()
	_shelf_material.shader=preload("res://shaders/lagoon_reef.gdshader")
	_plant_colonies("res://assets/baked/meadow.json",preload("res://assets/models/underwater/meadow.glb"),
		_meadow_material,["MeadowGrass","MeadowFan","MeadowKelp","MeadowReef"])
	_plant_colonies("res://assets/baked/lagoon_reef.json",preload("res://assets/models/underwater/lagoon_reef.glb"),
		_shelf_material,["ShelfRose","BranchPeach","DeepShelf","SeaBloom"])
	var crabs := preload("res://src/diving/shore_crabs.gd").new()
	crabs.name = "ShoreCrabs"
	add_child(crabs)
	if puffs_enabled:
		_build_puffs()


## 读边缘遮罩（1 m 分辨率的「到非平坦区距离」场）并交给着色器。
## ⚠️ 沙斑形状走贴图而不是顶点属性：1 m 的距离场经 2 m 顶点插值，等值线必然沿网格走，
## 出来就是大段直线和直角。贴图采样与网格无关，轮廓完全由噪声 + 距离场决定。
func _load_mask() -> void:
	if not FileAccess.file_exists(BAKED_MASK):
		push_warning("沙层边缘遮罩缺失：先跑 tools/build_seabed_sand.gd")
		return
	var bytes := FileAccess.get_file_as_bytes(BAKED_MASK)
	if bytes.size() < 12:
		push_warning("沙层边缘遮罩文件头不完整")
		return
	var header := bytes.slice(0, 12).to_int32_array()
	if header[0] != MAGIC:
		push_warning("沙层边缘遮罩文件头不匹配")
		return
	var cells: int = header[2]
	if bytes.size() != 12 + cells * cells * 4:
		push_warning("沙层边缘遮罩字节数对不上：%d ≠ %d" % [bytes.size(), 12 + cells * cells * 4])
		return
	var body := bytes.slice(12).to_float32_array()
	# 距离按米存（R = 米 / 16，够覆盖 0–16 m；再远就是「内部」，饱和即可）。
	var image := Image.create(cells, cells, false, Image.FORMAT_RF)
	for z in cells:
		for x in cells:
			image.set_pixel(x, z, Color(body[z * cells + x], 0.0, 0.0, 1.0))
	var texture := ImageTexture.create_from_image(image)
	_material.set_shader_parameter("mask_map", texture)
	_material.set_shader_parameter("mask_half", float(cells) * 0.5)


func _exit_tree() -> void:
	if _shelf_material != null:
		MATERIAL_LIB.unregister_external(_shelf_material)
	if _meadow_material != null:
		MATERIAL_LIB.unregister_external(_meadow_material)
	if _reef_material != null:
		MATERIAL_LIB.unregister_external(_reef_material)
	if _material != null:
		MATERIAL_LIB.unregister_external(_material)


## 读烘焙产物并建 36 块沙层网格。
func _load_baked() -> void:
	if not FileAccess.file_exists(BAKED_JSON) or not FileAccess.file_exists(BAKED_BIN):
		push_warning("沙层烘焙产物缺失：先跑 tools/build_seabed_sand.gd")
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BAKED_JSON))
	if not parsed is Dictionary:
		push_warning("沙层烘焙索引解析失败")
		return
	var index: Dictionary = parsed
	var bytes := FileAccess.get_file_as_bytes(BAKED_BIN)
	var header := bytes.slice(0, 12).to_int32_array()
	if header[0] != MAGIC:
		push_warning("沙层烘焙文件头不匹配")
		return
	var chunk_count: int = header[2]
	var rows: Array = index.get("chunks", [])
	if rows.size() != chunk_count:
		push_warning("沙层烘焙块数不一致：索引 %d / 文件 %d" % [rows.size(), chunk_count])
		return
	var triangles := 0
	var vertices := 0
	for row: Dictionary in rows:
		var vertex_count: int = int(row["vertex_count"])
		var index_count: int = int(row["index_count"])
		var offset: int = int(row["offset"])
		var size: int = int(row["bytes"])
		if size != (vertex_count * 6 + vertex_count * 4 + index_count) * 4:
			push_warning("沙层块 %s 字节数对不上" % str(row["key"]))
			continue
		var body := bytes.slice(offset, offset + size).to_float32_array()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var cursor := 0
		for i in vertex_count:
			v.append(Vector3(body[cursor], body[cursor + 1], body[cursor + 2]))
			cursor += 3
		for i in vertex_count:
			n.append(Vector3(body[cursor], body[cursor + 1], body[cursor + 2]))
			cursor += 3
		for i in vertex_count:
			c.append(Color(body[cursor], body[cursor + 1], body[cursor + 2], body[cursor + 3]))
			cursor += 4
		for i in vertex_count:
			uv.append(Vector2(c[i].r, c[i].g))
			uv2.append(Vector2(c[i].b, 1.0))
		var idx := PackedInt32Array()
		idx.resize(index_count)
		for i in index_count:
			idx[i] = int(body[cursor + i])
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var node := MeshInstance3D.new()
		var key: Array = row["key"]
		node.name = "Sand_%d_%d" % [int(key[0]), int(key[1])]
		node.mesh = mesh
		node.material_override = _material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		node.set_meta("visual_only", true)
		add_child(node)
		_chunks.append(node)
		triangles += index_count / 3
		vertices += vertex_count
	_stats = {"chunks": _chunks.size(), "triangles": triangles, "vertices": vertices,
		"area_m2": float(index.get("area_m2", 0.0)), "source": BAKED_BIN}
	_ready_done = true


## 烘焙落点在实际沙层三角形上。按四个象限分批，避免用全城包围盒。
## 造型与布点源在 art_source/underwater/，四类共享材质，不参与碰撞。
func _build_tidepool() -> void:
	var layout: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/baked/tidepool.json"))
	if not layout is Dictionary:
		push_warning("海床礁园布点缺失，需重跑 lay_tidepool.py")
		return
	var source := preload("res://assets/models/underwater/tidepool.glb").instantiate()
	_reef_material = ShaderMaterial.new()
	_reef_material.shader = preload("res://shaders/tidepool.gdshader")
	MATERIAL_LIB.register_external(_reef_material)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5295
	var types := ["SunFan", "BellSponge", "ShellBank", "MoonDrifter"]
	for kind in types.size():
		var label: String = types[kind]
		var visual := source.find_child(label, true, false) as MeshInstance3D
		if visual == null:
			push_error("海床模型缺少 " + label)
			continue
		var sectors := [[], [], [], []]
		for site: Array in layout[label]:
			var index := int(site[0] >= 0.0) + 2 * int(site[2] >= 0.0)
			sectors[index].append(site)
		for quadrant in sectors.size():
			var sites: Array = sectors[quadrant]
			if sites.is_empty():
				continue
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.use_custom_data = true
			batch.mesh = visual.mesh
			batch.instance_count = sites.size()
			for i in sites.size():
				var p: Array = sites[i]
				var orientation := Basis(Vector3.UP, p[4]).scaled(Vector3.ONE * float(p[3]))
				batch.set_instance_transform(i, Transform3D(orientation, Vector3(p[0], p[1], p[2])))
				batch.set_instance_custom_data(i, Color(float(kind) / 3.0, rng.randf(), rng.randf(), rng.randf()))
			var node := MultiMeshInstance3D.new()
			node.name = "%s_%d" % [label, quadrant]
			node.multimesh = batch
			node.material_override = _reef_material
			node.extra_cull_margin = 1.4
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			node.set_meta("visual_only", true)
			add_child(node)
	source.free()


func _build_puffs() -> void:
	_puff_multimesh = MultiMesh.new()
	_puff_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_puff_multimesh.use_colors = true
	_puff_multimesh.use_custom_data = true
	_puff_multimesh.mesh = _puff_mesh()
	_puff_multimesh.instance_count = puff_pool
	for i in puff_pool:
		_puff_multimesh.set_instance_transform(i, _parked())
		_puff_multimesh.set_instance_color(i, Color(1, 1, 1, 0))
		_puff_multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))
		_puffs.append({"age": puff_lifetime, "position": Vector3.ZERO, "velocity": Vector3.ZERO, "size": puff_size, "seed": 0.0})
	var node := MultiMeshInstance3D.new()
	node.name = "SandPuffs"
	node.multimesh = _puff_multimesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.set_meta("visual_only", true)
	var puff_shader := ShaderMaterial.new()
	puff_shader.shader = preload("res://shaders/sand_puff.gdshader")
	puff_shader.set_shader_parameter("tint", puff_color)
	puff_shader.set_shader_parameter("water_level", water_level)
	node.material_override = puff_shader
	add_child(node)
	_puff_material = puff_shader


var _puff_material: ShaderMaterial


## 空闲实例：缩到 1 mm 并沉到世界底下，不参与绘制也不占像素。
func _parked() -> Transform3D:
	return Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3(0.0, -9999.0, 0.0))


## 扬沙面片：一张水平的圆盘（俯视看到的沙尘团），由着色器按相机距离朝相机倾斜。
func _puff_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var segments := 12
	vertices.append(Vector3.ZERO)
	uvs.append(Vector2(0.5, 0.5))
	for i in segments:
		var angle := TAU * float(i) / float(segments)
		vertices.append(Vector3(cos(angle), 0.0, sin(angle)))
		uvs.append(Vector2(0.5 + cos(angle) * 0.5, 0.5 + sin(angle) * 0.5))
	for i in segments:
		indices.append_array(PackedInt32Array([0, 1 + (i + 1) % segments, 1 + i]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## 每帧由区域调用：推进时钟、盖章、扬沙、更新压痕窗口。
## `position` 是潜水员世界位置，`contact` 是离下方地面的距离（米，越小越贴底）。
func update_sand(delta: float, position: Vector3, contact: float, moving_speed: float) -> void:
	if not _ready_done:
		return
	_clock += delta
	var grounded := contact <= contact_height
	if grounded:
		var moved := position.distance_to(_last_stamp_position) if _last_stamp_position != Vector3.INF else INF
		if moved >= stamp_step and _clock - _last_stamp_time >= stamp_interval:
			_stamp_at(position, clampf(0.45 + moving_speed * 0.10, 0.45, 1.0))
			_last_stamp_time = _clock
			_last_stamp_position = position
			if puffs_enabled and moving_speed > 0.35:
				_emit_puff(position, moving_speed)
	else:
		_last_stamp_position = Vector3.INF
	_update_puffs(delta)
	_update_window(position)
	if _stamp_dirty:
		_stamp_texture.update(_stamp)
		_stamp_dirty = false


## 在世界坐标处盖一个软边印章。窗口不在身边时先把它挪过来（不搬旧内容，旧的自然丢在身后）。
func _stamp_at(position: Vector3, strength: float) -> void:
	var local := Vector2(position.x, position.z)
	if _stamp_origin == Vector2.INF or local.distance_to(_stamp_origin) > stamp_extent * 0.5:
		_recenter(local)
	var uv: Vector2 = (local - _stamp_center) / stamp_extent + Vector2(0.5, 0.5)
	var cx: float = uv.x * float(stamp_resolution)
	var cz: float = uv.y * float(stamp_resolution)
	var radius_cells := stamp_radius / stamp_extent * float(stamp_resolution)
	var x0 := maxi(0, int(floor(cx - radius_cells - 1.0)))
	var x1 := mini(stamp_resolution - 1, int(ceil(cx + radius_cells + 1.0)))
	var z0 := maxi(0, int(floor(cz - radius_cells - 1.0)))
	var z1 := mini(stamp_resolution - 1, int(ceil(cz + radius_cells + 1.0)))
	var peak := stamp_strength * strength
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(float(x) + 0.5 - cx, float(z) + 0.5 - cz).length() / radius_cells
			if d >= 1.0:
				continue
			# 软边：中心最深，边缘平滑归零，避免出现一圈生硬的印。
			var falloff := 1.0 - smoothstep(0.35, 1.0, d)
			var current := _stamp.get_pixel(x, z).r
			var value := maxf(current, peak * falloff)
			if value <= current:
				continue
			_stamp.set_pixel(x, z, Color(value, 0.0, 0.0, 1.0))
	_stamp_dirty = true


func _recenter(center: Vector2) -> void:
	_stamp_center = center
	_stamp_origin = center
	_stamp.fill(Color(0.0, 0.0, 0.0, 1.0))
	_stamp_dirty = true
	_material.set_shader_parameter("stamp_center", _stamp_center)
	_material.set_shader_parameter("stamp_enabled", true)


## 压痕图窗口跟随潜水员（带滞回，避免每帧搬移）。
func _update_window(position: Vector3) -> void:
	if _stamp_origin == Vector2.INF:
		return
	var local := Vector2(position.x, position.z)
	if local.distance_to(_stamp_origin) > stamp_extent * 0.38:
		_recenter(local)


func _emit_puff(position: Vector3, speed: float) -> void:
	if _puff_cooldown > 0.0 or _puffs.is_empty():
		return
	_puff_cooldown = 1.0 / maxf(puff_rate, 0.1)
	var slot: Dictionary = _puffs[_puff_index]
	_puff_index = (_puff_index + 1) % _puffs.size()
	var angle := randf() * TAU
	slot["age"] = 0.0
	slot["position"] = position + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(0.15, 0.45) + Vector3(0.0, -0.25, 0.0)
	slot["velocity"] = Vector3(cos(angle) * 0.25, randf_range(0.25, 0.55), sin(angle) * 0.25)
	slot["size"] = puff_size * randf_range(0.75, 1.25) * clampf(0.7 + speed * 0.09, 0.7, 1.4)
	slot["seed"] = randf()


func _update_puffs(delta: float) -> void:
	if _puff_multimesh == null:
		return
	_puff_cooldown = maxf(0.0, _puff_cooldown - delta)
	for i in _puffs.size():
		var slot: Dictionary = _puffs[i]
		var age: float = float(slot["age"])
		if age >= puff_lifetime:
			if age != puff_lifetime:
				slot["age"] = puff_lifetime
				_puff_multimesh.set_instance_transform(i, _parked())
				_puff_multimesh.set_instance_color(i, Color(1, 1, 1, 0))
			continue
		age += delta
		slot["age"] = age
		var velocity: Vector3 = slot["velocity"]
		# 扬起的沙尘：先被搅起来，再慢慢沉下去。
		velocity.y -= 0.32 * delta
		velocity *= exp(-1.6 * delta)
		var position: Vector3 = (slot["position"] as Vector3) + velocity * delta
		slot["velocity"] = velocity
		slot["position"] = position
		var life := age / puff_lifetime
		var size: float = float(slot["size"]) * (0.55 + 0.75 * sqrt(life))
		_puff_multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(size, size, size)), position))
		_puff_multimesh.set_instance_color(i, Color(1.0, 1.0, 1.0, clampf(1.0 - life, 0.0, 1.0) * minf(life * 8.0, 1.0)))
		_puff_multimesh.set_instance_custom_data(i, Color(float(slot["seed"]), 0.0, 0.0, 0.0))


## 区域每帧推水位与视角深度；扬沙材质与其它水下粒子同口径。
func set_view(depth: float, level: float) -> void:
	view_depth = depth
	water_level = level
	if _puff_material != null:
		_puff_material.set_shader_parameter("region_view_depth", depth)
		_puff_material.set_shader_parameter("water_level", level)


## 验收用：当前沙层与压痕状态。
func statistics() -> Dictionary:
	var stamped := 0
	var deepest := 0.0
	if _stamp != null:
		for z in stamp_resolution:
			for x in stamp_resolution:
				var value := _stamp.get_pixel(x, z).r
				if value > 0.01:
					stamped += 1
					deepest = maxf(deepest, value)
	var active := 0
	for slot in _puffs:
		if float(slot["age"]) < puff_lifetime:
			active += 1
	var out := _stats.duplicate()
	out["stamp_extent"] = stamp_extent
	out["stamp_resolution"] = stamp_resolution
	out["stamp_center"] = [_stamp_center.x, _stamp_center.y]
	out["stamp_cells"] = stamped
	out["stamp_deepest"] = deepest
	out["puffs_active"] = active
	out["clock"] = _clock
	return out


## 验收用：压痕图里某个世界坐标处的压实强度。
func stamp_at(world: Vector3) -> float:
	if _stamp == null:
		return 0.0
	var uv: Vector2 = (Vector2(world.x, world.z) - _stamp_center) / stamp_extent + Vector2(0.5, 0.5)
	if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
		return 0.0
	return _stamp.get_pixel(int(uv.x * float(stamp_resolution)), int(uv.y * float(stamp_resolution))).r


## 验收用：把压痕图整体读出来（给抓图工具画分布用）。
func stamp_image() -> Image:
	return _stamp

## Batch by species and 32 m grid so distant meadows do not pay for all blades.
func _plant_colonies(path:String,packed:PackedScene,mat:ShaderMaterial,types:Array) -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var source := packed.instantiate()
	MATERIAL_LIB.register_external(mat)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5197
	for kind in types.size():
		var label: String = types[kind]
		var visual := source.find_child(label,true,false) as MeshInstance3D
		var cells := {}
		for place: Array in layout[label]:
			var key := Vector2i(floori(float(place[0])/32.),floori(float(place[2])/32.))
			if not cells.has(key): cells[key]=[]
			cells[key].append(place)
		for key: Vector2i in cells:
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.use_custom_data = true
			batch.mesh = visual.mesh
			batch.instance_count = cells[key].size()
			for i in batch.instance_count:
				var p: Array = cells[key][i]
				var rot := Basis(Vector3.UP,p[4]).scaled(Vector3.ONE*float(p[3]))
				batch.set_instance_transform(i,Transform3D(rot,Vector3(p[0],p[1],p[2])))
				batch.set_instance_custom_data(i,Color(kind/3.,rng.randf(),rng.randf(),1.))
			var node := MultiMeshInstance3D.new()
			node.name = "%s_%d_%d" % [label,key.x,key.y]
			node.multimesh=batch
			node.material_override=mat
			node.extra_cull_margin=.66
			node.visibility_range_end=48. if kind<2 else 68.
			node.visibility_range_end_margin=4.
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if mat==_shelf_material else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.set_meta("visual_only",true)
			add_child(node)
	source.free()
