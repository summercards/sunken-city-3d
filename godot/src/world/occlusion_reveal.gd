extends Node3D
## SEA-WORLD 遮挡透视：街区级设施在「镜头看不被它挡住的人」时开一个透视区。
##
## 参考礼品商店的两套机制（`roof_reveal.gd` + `shop_sightline.gd`），但街区不是
## 单间店铺，所以做了三处必要的泛化：
##
## 1. **不按固定 asset_id 白名单选件**，改按 `SEA-SCENE-<设施>-<类别>` 的类别后缀匹配。
##    街区有 66 种组件、452 个实例，逐个列 ID 既写不完也会随重导失效。
## 2. **顶部构件的溶解判据改成几何**：玩家 XZ 落在构件的水平范围内、且低于它的底面，
##    就算「人在它下面」。这样室内（楼顶）、隧道（拱顶）、露台棚（遮阳）用同一条规则，
##    不用为每层手写一个空间盒 —— 那种写法一旦用户挪了楼或改了层高就全错位。
## 3. **激活不再要求「人在屋里」**：船开到背面时人不在任何房间里，但船确实被楼挡住，
##    也要看得到。所以靠近设施就接管，是否真的开洞交给 near_side / in_front 两条几何闸门。
##
## 表现层专用：只临时换表面材质，不碰可见性、碰撞、行走面、存档。
const MASK = preload("res://shaders/shop_sightline.gdshader")
const DISSOLVE = preload("res://shaders/roof_reveal.gdshader")
const Dimensions = preload("res://src/avatar/avatar_dimensions.gd")

## 顶部平顶/天花板：玩家在它们正下方时，在玩家头顶开一个局部洞。
##
## 这套街区里「室内的天花板」并不是建模上的 roof，而是**上层楼板**（deck）。
## 所以 deck 类必须一起进来 —— 只放 ROOF-* 的话，玩家站在二层平台上，
## 头顶那块 8×8 的 deck 完全不溶，人就死死压在两层板之间（第一版实测如此）。
##
## 判据是「人低于它的底面」，因此**玩家自己踩着的那块不会溶**：脚底板的底面
## 比他低，`local.y < b.position.y` 不成立。只有他头顶的上一层才会开洞。
##
## 仍不进来的两类：
## **拱顶（ARCH-VAULT / ARCH-PORTAL）是 10 米高的隧道壳**，玩家走进去是在壳里面，
## 整块溶解等于把隧道拆了；**雨棚（AWNING）**是薄悬挑板，整块删会在立面上留洞。
## 它们走下面那条「半透明透视」。
const ROOF_SUFFIXES := [
	"-ROOF-LEFT", "-ROOF-RIGHT", "-ROOF-REAR", "-WEST-ROOF", "-ROOF-SERVICE",
	"-DECK-PLAIN", "-DECK-CORE-LEFT", "-DECK-CORE-RIGHT", "-STREET-DECK", "-WEST-DECK",
]
## 故意**永不**接管的类别：地面铺装与水下残街。
##
## 这两类不是漏项，是设计取舍：
## - 地面铺装（GROUND-*）是玩家踩着的东西。让它半透明会像踩空，比被它挡住更糟。
## - 水下残街（DEEP-*）在水面以下，玩家在水上时它本来就不在视线里；
##   真潜下去时它又成了「地面」，同理不能透。
##
## 单独列出来是为了让覆盖性检查有据可依 —— 否则测试只能靠白名单硬排除，
## 下次再漏别的类别也发现不了。
const PASSIVE_SUFFIXES := [
	"-GROUND-ROAD", "-GROUND-SQUARE", "-GROUND-PATCH", "-GROUND-RING",
	"-DEEP-STREET", "-DEEP-FACADE", "-DEEP-RELICS",
]

## 遮挡构件：挡在镜头与玩家之间时变半透明。
##
## 这份名单要的是「挡视线的实体」，不是「有碰撞的东西」。实测漏项会直接被用户看到：
## 第一版只列了墙和拱壳，结果阳台栏杆、花箱、垂藤、雨棚全都实心挡在窗外，
## 人虽然在屋里，画面里还是看不进去。
##
## 所以外立面的一切「挂件」都要进来：栏杆（GUARD/FENCE）、阳台板（BALCONY）、
## 花箱与花、垂藤、雨棚、招牌、空调、外挂楼梯。
##
## 不进名单的：
## - **拱顶与平屋顶/楼板**（`ARCH-*`、`ROOF-*`、`DECK-*`）走上面的溶解组 —— 它们是「头顶的板」，
##   整块变半透明会让整栋楼看起来是空的。
## - **水下部分**（PIER / QUAYSIDE / DOCK / FENDER）：在水面以下，不在视线里。
## - **地面铺装**（GROUND-*、STREET-LAMP）：平铺在地，半透明会让人以为踩空了。
const OCCLUDER_SUFFIXES := [
	# 墙与洞
	"-WALL-MINT", "-WALL-SAND", "-WALL-SHOP", "-WALL-SIDE", "-WALL-STUCCO",
	"-WALL-UTILITY", "-REAR-WALL-BACK", "-REAR-WALL-BAY", "-REAR-WALL-FRONT",
	"-WEST-SHOP", "-WEST-UPPER", "-PARTITION",
	# 拱壳与雨棚
	"-ARCH-VAULT", "-ARCH-PORTAL", "-AWNING-BLUE", "-AWNING-ROSE",
	# 阳台与栏杆（用户 2026-12-02 指出这几个最挡视线）
	"-BALCONY", "-GUARD", "-FENCE", "-PLANTER", "-FLOWERS", "-VINE",
	# 结构构架：高架、立柱、桥、电车、码头构件
	# 实测诊断（2026-12-02）：站在街上时 VIADUCT 在镜头与角色之间有 6 个、POST 1 个，
	# 全是实心 —— 它们不属于「墙」但确实挡住了整片画面，必须一起接管。
	"-VIADUCT", "-POST", "-BRIDGE", "-TRAM", "-STREET-LAMP",
	"-QUAYSIDE", "-DOCK", "-PIER", "-FENDER", "-WEST-PLINTH", "-TANK",
	# 楼梯
	"-STAIR-CORE", "-STAIR-LINK", "-RAIL-ACCESS-STAIR", "-RAIL-CROSSING",
	# 室内家具与挂件
	"-LIVING", "-KITCHEN", "-BEDROOM", "-STUDY", "-SHELF", "-WORKBENCH",
	"-CAFE-COUNTER", "-SIGN-BLADE", "-SIGN-CAFE", "-SIGN-ROOF", "-AIRCON",
]

## 扫描起点。默认取父节点 —— 本节点挂在设施根下当兄弟，自己子树里什么都没有。
## 注意 `.` 会解析成自己（Godot 的 get_node 语义），写成 `.` 会扫到空集合。
@export var visual_path := NodePath("..")
## Imported palette assembly: mask its visual meshes, except the permanent base
## and any tagged floor the actor is currently standing on or above.
@export var palette_shell := false
const PALETTE_SHADERS := ["res://shaders/sunny_palette.gdshader", "res://shaders/sunny_palette_gloss.gdshader"]
const PALETTE_WINDOW := """
uniform vec2 window_center;
uniform vec2 window_radius;
uniform float focus_depth;
uniform float reveal_amount;
uniform float feather;
uniform float ghost_opacity;
varying float window_depth;
"""
const PALETTE_CUT := """
 float ellipse = length((SCREEN_UV - window_center) / max(window_radius, vec2(0.001)));
 float aperture = 1.0 - smoothstep(1.0 - feather, 1.0, ellipse);
 float foreground = 1.0 - smoothstep(focus_depth - 0.08, focus_depth + 0.08, window_depth);
 ALPHA *= mix(1.0, ghost_opacity, aperture * foreground * reveal_amount);
"""
var _palette_variants := {}

## Authored in facility-local space. Levels contain walkable floor tops;
## roof/uppermost ceiling can be the final, non-walkable stop. A room volume
## opts in to the cutaway; a stair volume also blends in the next storey.
@export var story_levels := PackedFloat32Array()
@export var story_rooms: Array[AABB] = []
@export var story_stairs: Array[AABB] = []
@export var story_visual_path := NodePath()
@export var story_slab_depth := 0.25
@export var boat_window_min := Vector2(0.38, 0.46)
## Real building collision, and optional visual meshes without a gameplay shape.
@export var boat_occluder_root_path := NodePath()
@export var boat_occluder_mesh_paths: Array[NodePath] = []
const SCENE_SOLID_LAYER := preload("res://src/player/character_motor.gd").SCENE_GROUND_LAYER
const CAMERA_OCCLUDER_LAYER := 1 << 16
const BOAT_RELEASE_GRACE := 0.10
const BOAT_REVEAL_IN_SECONDS := 0.12
const BOAT_RAY_OFFSETS := [Vector2.ZERO, Vector2(0.28, 0), Vector2(-0.28, 0), Vector2(0, 0.38), Vector2(0, -0.28)]
var _boat_occluder_root: Node3D
var _boat_mesh_body: StaticBody3D
var _boat_ray := PhysicsRayQueryParameters3D.new()
var _boat_blocked := false
var _boat_hold := 0.0
var _boat_hit := NodePath()
const STORY_UNIFORMS := """
uniform vec2 story_center;
uniform vec2 story_radius;
uniform vec4 story_floors;
uniform vec3 story_plane;
uniform float story_plane_offset;
uniform vec3 story_actor;
uniform vec3 story_toward_camera;
uniform float story_depth;
uniform float story_amount;
uniform bool story_boat;
uniform bool story_protect_base;
varying vec3 story_world;
varying float story_view_depth;
float story_opacity(vec2 screen_uv) {
 float height = dot(story_plane, story_world) + story_plane_offset;
 float ellipse = length((screen_uv - story_center) / max(story_radius, vec2(0.001)));
 float softness = story_boat ? 0.22 : 0.20;
 float aperture = 1.0 - smoothstep(1.0 - softness, 1.0, ellipse);
 if (story_boat) return story_protect_base && height <= story_floors.x ? 1.0 : 1.0 - story_amount * aperture;
 if (height >= story_floors.z) return 1.0 - story_amount;
 if (height <= story_floors.x) return 1.0;
 float front = 1.0 - smoothstep(story_depth - 0.12, story_depth + 0.12, story_view_depth);
 float near_side = smoothstep(-0.45, 0.1, dot(story_world - story_actor, story_toward_camera));
 float front_cut = aperture * front * near_side;
 float visibility = height >= story_floors.y ? story_floors.w : 1.0;
 return mix(1.0, visibility * (1.0 - front_cut), story_amount);
}
"""
const STORY_VERTEX := """
 story_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
 story_view_depth = -(VIEW_MATRIX * vec4(story_world, 1.0)).z;
"""
var _story_root: Node3D
var _story_bounds := AABB()
var _story_entries: Array[Dictionary] = []
var _story_materials: Array[ShaderMaterial] = []
var _story_mode_query: Callable
var _story_mode := ""
var _story_strength := 0.0
var _story_floor := -1
var _story_progress := 0.0
var _story_values := {}
var _story_active := 0
## 玩家离设施包围盒外扩这么多米以内就接管。超出后完全停手，不遍历、不改材质。
@export var engage_margin := 18.0
@export var horizontal_radius := 3.1
@export var vertical_radius := 2.8
@export var feather := 0.22
@export var ghost_opacity := 0.1
@export var transition_seconds := 0.3
## 顶部构件的溶解半径（米，设施局部）。
##
## 不能按「到构件最远角」算：街区一块屋顶有 8×8 米甚至 12×8 米，按最远角算
## 等于把整块屋顶删掉，立面上直接缺一层（第一版实测就是这样，整栋楼的顶全没了）。
## 固定一个小半径，只在玩家头顶开洞，屋顶其余部分照常压着。
@export var dissolve_radius := 4.2
## 洞穴边缘的过渡宽度。
@export var dissolve_padding := 1.4

var _subject: Node3D
var _camera: Camera3D
var _visual: Node3D
## 顶部构件：{node, meshes:[{mesh, bindings}], bounds:AABB(local)}
var _roofs: Array = []
## 遮挡构件：{mesh, bindings, local_bounds:AABB, active}
var _occluders: Array = []
var _materials: Array[ShaderMaterial] = []
var _amount := 0.0
var _focus_local := Vector3.ZERO
var _center := Vector2.ZERO
var _radius := Vector2.ZERO
var _depth := 0.0
var _near_direction := Vector2.ZERO
var _active_meshes := 0
var _engaged := false
var _facility_bounds := AABB()
var _has_bounds := false

func _ready() -> void:
	# 在角色/相机位移之后跑，避免用上一帧的位置算椭圆。
	process_priority = 60
	_visual = get_node_or_null(visual_path) as Node3D
	if _visual == null:
		return
	_collect()
	if story_levels.size() >= 2:
		_story_root = get_node_or_null(story_visual_path) as Node3D if not story_visual_path.is_empty() else _visual
		_collect_story()
		_setup_boat_occluders()
	process_physics_priority = 60
	set_physics_process(false)

## 建一次性缓存：候选 mesh、原始材质引用、本地包围盒。
## 运行时只做 AABB 变换和材质切换，不再碰字符串，也不查节点树。
##
## 两个 shader 各用一个 cache：它们是不透明的两套材质（DISSOLVE 按平面半径开洞、
## MASK 按屏幕椭圆抠），同一个源材质在两边必须得到不同的 ShaderMaterial。
## 共用一份 cache 会让先建的那份顶掉后建的那份，屋顶拿着屏幕遮罩的计算方式去算，
## 结果就是屋顶一直不透明或者整块消失。
func _collect() -> void:
	if palette_shell:
		_collect_palette_shell()
		return
	var roof_nodes: Array = []
	var occluder_nodes: Array = []
	for node in _visual.find_children("*", "Node3D", true, false):
		var asset_id := str(node.get_meta("asset_id", ""))
		if asset_id.is_empty():
			continue
		if _matches(asset_id, ROOF_SUFFIXES):
			roof_nodes.append(node)
		elif _matches(asset_id, OCCLUDER_SUFFIXES):
			occluder_nodes.append(node)
	var roof_cache := {}
	var mask_cache := {}
	for node in roof_nodes:
		var meshes: Array = []
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh == null:
				continue
			var local_bounds: AABB = _visual.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
			meshes.append({"mesh":mesh, "bindings":_bindings_for(mesh, roof_cache, DISSOLVE), "bounds":local_bounds})
		if not meshes.is_empty():
			_roofs.append({"node":node, "meshes":meshes})
	for node in occluder_nodes:
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh == null:
				continue
			_occluders.append({
				"mesh":mesh,
				"bindings":_bindings_for(mesh, mask_cache, MASK),
				"local_bounds":_visual.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb(),
				"active":false,
			})
	for entry in _roofs:
		for item in entry.meshes:
			if not _has_bounds:
				_facility_bounds = item.bounds
				_has_bounds = true
			else:
				_facility_bounds = _facility_bounds.merge(item.bounds)
	for entry in _occluders:
		var b: AABB = entry.local_bounds
		if not _has_bounds:
			_facility_bounds = b
			_has_bounds = true
		else:
			_facility_bounds = _facility_bounds.merge(b)

func _collect_palette_shell() -> void:
	var cache := {}
	var inverse := _visual.global_transform.affine_inverse()
	for mesh: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or mesh.get_meta("sightline_exclude", false):
			continue
		var bindings: Array = []
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.get_active_material(surface) as ShaderMaterial
			if source == null or source.shader == null or source.shader.resource_path not in PALETTE_SHADERS:
				continue
			if not cache.has(source):
				var path := source.shader.resource_path
				if not _palette_variants.has(path):
					var variant := Shader.new()
					var code := source.shader.code.strip_edges()
					code = code.replace("render_mode cull_disabled;", "render_mode cull_disabled, depth_prepass_alpha;")
					code = code.replace("void vertex() {", PALETTE_WINDOW + "\nvoid vertex() { window_depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;")
					if path == PALETTE_SHADERS[0]:
						code = code.replace("void fragment() {", "void fragment() { ALPHA = 1.0;")
					variant.code = code.left(code.length() - 1) + PALETTE_CUT + "\n}"
					_palette_variants[path] = variant
				var material := source.duplicate() as ShaderMaterial
				material.shader = _palette_variants[path]
				for info in source.shader.get_shader_uniform_list():
					var value: Variant = source.get_shader_parameter(info.name)
					if value != null:
						material.set_shader_parameter(info.name, value)
				cache[source] = material
				_materials.append(material)
			bindings.append({"surface":surface, "original":mesh.get_surface_override_material(surface), "mask":cache[source]})
		if bindings.is_empty():
			continue
		var bounds := (inverse * mesh.global_transform) * mesh.get_aabb()
		_occluders.append({"mesh":mesh, "bindings":bindings, "local_bounds":bounds, "active":false})
		_facility_bounds = _facility_bounds.merge(bounds) if _has_bounds else bounds
		_has_bounds = true


func _collect_story() -> void:
	if _story_root == null:
		return
	var inverse := _visual.global_transform.affine_inverse()
	var shaders := {}
	var cache := {}
	var standard_cache := {}
	var standard_shader := Shader.new()
	standard_shader.code = MASK.code.replace("varying vec2 world_xz;", STORY_UNIFORMS + "\nvarying vec2 world_xz;") \
		.replace("void vertex() {", "void vertex() {" + STORY_VERTEX) \
		.replace("ALPHA = tint.a * mix(1.0, ghost_opacity, cut);", "ALPHA = tint.a * story_opacity(SCREEN_UV); if (ALPHA <= 0.004) discard;")
	for mesh: MeshInstance3D in _story_root.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		var bounds := (inverse * mesh.global_transform) * mesh.get_aabb()
		if _story_bounds.has_volume():
			_story_bounds = _story_bounds.merge(bounds)
		else:
			_story_bounds = bounds
		if mesh.get_meta("sightline_exclude", false) or (not palette_shell and bounds.end.y <= story_levels[0] + 0.02):
			continue
		var bindings: Array = []
		if not palette_shell:
			var old_count := _materials.size()
			bindings = _bindings_for(mesh, standard_cache, standard_shader)
			for i in range(old_count, _materials.size()):
				_story_materials.append(_materials[i])
			_materials.resize(old_count)
		else:
			for surface in mesh.mesh.get_surface_count():
				var source := mesh.get_active_material(surface) as ShaderMaterial
				if source == null or source.shader == null or source.shader.resource_path not in PALETTE_SHADERS:
					continue
				if not cache.has(source):
					var path := source.shader.resource_path
					if not shaders.has(path):
						var variant := Shader.new()
						var code := source.shader.code.strip_edges().replace("render_mode cull_disabled;", "render_mode cull_disabled, depth_prepass_alpha;")
						code = code.replace("void vertex() {", STORY_UNIFORMS + "\nvoid vertex() {" + STORY_VERTEX)
						if path == PALETTE_SHADERS[0]:
							code = code.replace("void fragment() {", "void fragment() { ALPHA = 1.0;")
						variant.code = code.left(code.length() - 1) + "\nALPHA *= story_opacity(SCREEN_UV); if (ALPHA <= 0.004) discard;\n}"
						shaders[path] = variant
					var material := ShaderMaterial.new()
					material.shader = shaders[path]
					for info in source.shader.get_shader_uniform_list():
						var value: Variant = source.get_shader_parameter(info.name)
						if value != null:
							material.set_shader_parameter(info.name, value)
					cache[source] = material
					_story_materials.append(material)
				bindings.append({"surface":surface, "original":mesh.get_surface_override_material(surface), "mask":cache[source]})
		if not bindings.is_empty():
			_story_entries.append({"mesh":mesh, "bindings":bindings, "bounds":bounds})


func _setup_boat_occluders() -> void:
	_boat_occluder_root = get_node_or_null(boat_occluder_root_path) as Node3D if not boat_occluder_root_path.is_empty() else null
	_boat_ray.collision_mask = SCENE_SOLID_LAYER | CAMERA_OCCLUDER_LAYER
	_boat_ray.collide_with_areas = false
	_boat_ray.hit_from_inside = true
	for path in boat_occluder_mesh_paths:
		var source := get_node_or_null(path) as MeshInstance3D
		if source == null or source.mesh == null:
			continue
		var shape := source.mesh.create_trimesh_shape()
		if shape == null:
			continue
		# Only a camera query sees this shape: it does not add a walkable roof
		# or change the hull. Keep it on the same local transform as its source.
		if _boat_mesh_body == null:
			_boat_mesh_body = StaticBody3D.new()
			_boat_mesh_body.name = "CameraSightlineShapes"
			_boat_mesh_body.collision_layer = CAMERA_OCCLUDER_LAYER
			_boat_mesh_body.collision_mask = 0
			add_child(_boat_mesh_body)
		var proxy := CollisionShape3D.new()
		proxy.shape = shape
		_boat_mesh_body.add_child(proxy)
		proxy.transform = _boat_mesh_body.global_transform.affine_inverse() * source.global_transform


## Inject the real movement mode without coupling the effect to GameState.
func configure_story_mode(query: Callable) -> void:
	if _story_mode_query.is_valid() and not query.is_valid():
		_reset_story()
	_story_mode_query = query
	set_physics_process(_story_root != null and query.is_valid())


func _physics_process(delta: float) -> void:
	var camera := _camera if is_instance_valid(_camera) else get_viewport().get_camera_3d()
	var mode: int = _story_mode_query.call() if _story_mode_query.is_valid() else -1
	_boat_blocked = false
	_boat_hit = NodePath()
	if not mode in [1, 2] or not is_instance_valid(_subject) or not is_instance_valid(camera) or not camera.current:
		_boat_hold = 0.0
		return
	var focus := _subject.global_position + Vector3.UP * Dimensions.CAMERA_FOCUS
	if not camera.is_position_behind(focus):
		_boat_hit = _boat_occluder_hit(camera, focus)
		_boat_blocked = not _boat_hit.is_empty()
	_boat_hold = BOAT_RELEASE_GRACE if _boat_blocked else maxf(0.0, _boat_hold - delta)


func _boat_occluder_hit(camera: Camera3D, focus: Vector3) -> NodePath:
	if not is_instance_valid(_boat_occluder_root) and not is_instance_valid(_boat_mesh_body):
		return NodePath()
	var inverse := _visual.global_transform.affine_inverse()
	# Cut off the protected deck band before querying. Skipping an entire
	# collider for a floor hit would also skip its wall (005 shares a body).
	var min_height := story_levels[0] + 0.065
	var right := camera.global_basis.x.normalized()
	var space := get_world_3d().direct_space_state
	for offset: Vector2 in BOAT_RAY_OFFSETS:
		var target := focus + right * offset.x + Vector3.UP * offset.y
		var eye := camera.project_ray_origin(camera.unproject_position(target))
		var start_y := (inverse * eye).y
		var end_y := (inverse * target).y
		if maxf(start_y, end_y) <= min_height:
			continue
		if start_y < min_height:
			eye = eye.lerp(target, inverse_lerp(start_y, end_y, min_height))
		elif end_y < min_height:
			target = eye.lerp(target, inverse_lerp(start_y, end_y, min_height))
		_boat_ray.from = eye
		_boat_ray.to = target
		var excluded: Array[RID] = []
		# Each facility can reveal itself even with another building in front.
		# Limit recasts through unrelated bodies; the majority end on the first ray.
		for attempt in 12:
			_boat_ray.exclude = excluded
			var hit := space.intersect_ray(_boat_ray)
			if hit.is_empty():
				break
			var collider := hit.get("collider") as Node3D
			if collider != null and collider.is_visible_in_tree() and (collider == _boat_mesh_body or collider == _boat_occluder_root or (is_instance_valid(_boat_occluder_root) and _boat_occluder_root.is_ancestor_of(collider))):
				return collider.get_path()
			excluded.append(hit.rid)
	return NodePath()


func _room_contains(regions: Array[AABB], point: Vector3) -> bool:
	for region in regions:
		if region.grow(0.08 if _story_mode == "room" else 0.0).has_point(point):
			return true
	return false


func _story_frame(camera: Camera3D, delta: float, local: Vector3, focus: Vector3) -> void:
	var mode: int = _story_mode_query.call()
	var wanted := ""
	var on_stairs := false
	if not camera.is_position_behind(focus):
		if mode == 0:
			on_stairs = _room_contains(story_stairs, local)
			if on_stairs or _room_contains(story_rooms, local):
				wanted = "room"
		elif mode in [1, 2] and camera.current and (_boat_blocked or _boat_hold > 0.0):
			wanted = "boat"
	if not wanted.is_empty():
		_story_mode = wanted
		var size := camera.get_viewport().get_visible_rect().size
		if size.x <= 0 or size.y <= 0:
			return
		var screen := camera.unproject_position(focus) / size
		var radius := Vector2(0.24, 0.32)
		var near_camera := camera.global_position - focus
		near_camera.y = 0.0
		_story_floor = 0
		for i in range(1, story_levels.size()):
			if local.y >= story_levels[i] - 0.10:
				_story_floor = i
		var next := INF
		var following := INF
		var progress := 0.0
		if _story_floor + 1 < story_levels.size():
			var top := story_levels[_story_floor + 1]
			next = top - story_slab_depth
			if on_stairs and _story_floor + 2 < story_levels.size():
				progress = smoothstep(0.08, 0.96, inverse_lerp(story_levels[_story_floor], top, local.y))
				following = story_levels[_story_floor + 2] - story_slab_depth
		_story_progress = progress
		_center = screen
		_radius = radius
		if wanted == "boat":
			_project_boat_window(camera, size, screen)
		var inverse := _visual.global_transform.affine_inverse()
		var height_axis := inverse.basis.transposed().y
		_story_values = {
			"story_center": _center, "story_radius": _radius,
			"story_floors": Vector4(story_levels[0] + 0.025 if wanted == "boat" else story_levels[_story_floor] + 0.025, minf(next, 10000.0), minf(following, 10000.0), progress),
			"story_plane": height_axis, "story_plane_offset": inverse.origin.y,
			"story_actor": focus, "story_toward_camera": near_camera.normalized(),
			"story_depth": -(camera.global_transform.affine_inverse() * focus).z,
			"story_boat": wanted == "boat",
			# 05 has separate, explicitly excluded support meshes. The tunnel
			# also has mixed structure meshes at the waterline; preserve their base.
			"story_protect_base": not palette_shell,
		}
	var blend_time := BOAT_REVEAL_IN_SECONDS if wanted == "boat" else transition_seconds
	_story_strength = move_toward(_story_strength, 0.0 if wanted.is_empty() else 1.0, delta / maxf(blend_time, 0.01))
	if _story_strength <= 0.000001:
		if _story_active > 0 or not _story_mode.is_empty():
			_reset_story()
		return
	if _story_active == 0:
		for entry in _story_entries:
			_apply(entry.mesh, entry.bindings, true, "_story_bound")
		_story_active = _story_entries.size()
	for material in _story_materials:
		for parameter in _story_values:
			material.set_shader_parameter(parameter, _story_values[parameter])
		material.set_shader_parameter("story_amount", _story_strength)


func _project_boat_window(camera: Camera3D, size: Vector2, subject_uv: Vector2) -> void:
	var area := Rect2(subject_uv, Vector2.ZERO)
	# Include the roof as well as the platform. Fitting only the first storey
	# leaves an unsupported roof above the ellipse at low camera pitches.
	for x in [_story_bounds.position.x, _story_bounds.end.x]:
		for z in [_story_bounds.position.z, _story_bounds.end.z]:
			for y in [story_levels[0], _story_bounds.end.y]:
				var point := _visual.to_global(Vector3(x, y, z))
				if not camera.is_position_behind(point):
					area = area.expand(camera.unproject_position(point) / size)
	_center = area.get_center()
	# Rect corners must land inside the fully transparent core, not on its
	# feathered edge. The shader only touches this building's own mesh surfaces.
	_radius = (area.size * (0.5 * sqrt(2.0) / 0.78) + Vector2(0.02, 0.02)).max(boat_window_min)


func _reset_story() -> void:
	if _story_active > 0:
		for entry in _story_entries:
			_apply(entry.mesh, entry.bindings, false, "_story_bound")
	_story_active = 0
	_story_strength = 0.0
	_story_mode = ""
	_story_floor = -1
	_story_progress = 0.0


static func _matches(asset_id: String, suffixes: Array) -> bool:
	for suffix: String in suffixes:
		if asset_id.ends_with(suffix):
			return true
	return false

## 每个表面生成一个遮罩材质，按源材质的 instance id 去重（街区只有几种配色）。
## 玻璃（cull_disabled）走镜像着色器，否则会看到背面缺失。
func _bindings_for(mesh: MeshInstance3D, cache: Dictionary, shader: Shader) -> Array:
	var bindings: Array = []
	var glass_shader: Shader = null
	for surface in mesh.mesh.get_surface_count():
		var source := mesh.get_active_material(surface) as StandardMaterial3D
		if source == null:
			continue
		var key := source.get_instance_id()
		if not cache.has(key):
			if glass_shader == null:
				glass_shader = Shader.new()
				glass_shader.code = shader.code.replace("cull_back", "cull_disabled")
			var material := ShaderMaterial.new()
			material.shader = glass_shader if source.cull_mode == BaseMaterial3D.CULL_DISABLED else shader
			material.set_shader_parameter("palette", source.albedo_texture)
			material.set_shader_parameter("tint", source.albedo_color)
			material.set_shader_parameter("surface_roughness", source.roughness)
			material.set_shader_parameter("surface_metallic", source.metallic)
			material.set_shader_parameter("glow_tint", source.emission if source.emission_enabled else Color.BLACK)
			material.set_shader_parameter("glow_energy", source.emission_energy_multiplier if source.emission_enabled else 0.0)
			cache[key] = material
			_materials.append(material)
		bindings.append({"surface":surface, "original":mesh.get_surface_override_material(surface), "mask":cache[key]})
	return bindings

## 由 Main 注入。拿不到时（编辑器、单测直接实例化）保持全关。
func configure_subject(actor: Node3D, camera: Camera3D = null) -> void:
	if actor != _subject or camera != _camera:
		_boat_blocked = false
		_boat_hold = 0.0
		_boat_hit = NodePath()
	_subject = actor
	_camera = camera

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	if not is_instance_valid(_visual) or not is_finite(delta) or delta < 0.0:
		return
	var camera := _camera if is_instance_valid(_camera) else get_viewport().get_camera_3d()
	if not is_instance_valid(_subject) or not is_instance_valid(camera):
		if _story_active > 0:
			_reset_story()
		if _amount > 0.0:
			_amount = 0.0
			_release_all()
		return
	if _story_root != null and _story_mode_query.is_valid():
		if _amount > 0.0:
			_amount = 0.0
			_release_all()
		var actor_position := _subject.global_position
		_story_frame(camera, delta, _visual.to_local(actor_position), actor_position + Vector3.UP * Dimensions.CAMERA_FOCUS)
		return
	var wanted := _should_engage(camera)
	_engaged = wanted
	var was_active := _amount > 0.000001
	_amount = move_toward(_amount, 1.0 if wanted else 0.0, delta / maxf(transition_seconds, 0.01))
	if _amount <= 0.000001:
		if was_active:
			_release_all()
		return
	var actor_pos: Vector3 = (_subject as Node3D).global_position
	var focus := actor_pos + Vector3.UP * Dimensions.CAMERA_FOCUS
	_focus_local = _visual.to_local(focus)
	_dissolve_roofs(actor_pos)
	if not is_instance_valid(camera):
		return
	_dissolve_occluders(camera)

## 什么时候接管。两条任一成立：
##
## 1. 玩家在设施附近（包围盒外扩 engage_margin）—— 室内、隧道、甲板上。
## 2. **镜头到玩家的线段穿过设施包围盒** —— 船开到建筑背面时人离得很远，
##    但楼正好压在镜头和人之间，这时同样要能看见他。只靠第 1 条的话，
##    「船在背面被楼挡住」这个场景完全不会触发。
##
## 不用射线查碰撞：水面、远景地形、其他楼都会拦下射线，判据会变得取决于
## 玩家当时站在哪，反而不稳定。包围盒是纯几何，成本也低。
func _should_engage(camera: Camera3D) -> bool:
	if not is_instance_valid(_subject) or not is_instance_valid(camera):
		return false
	if not _has_bounds:
		return false
	if camera.is_position_behind(_subject.global_position):
		return false
	var local := _visual.to_local(_subject.global_position)
	if _facility_bounds.grow(engage_margin).has_point(local):
		return true
	var world_bounds: AABB = _visual.global_transform * _facility_bounds
	# intersects_segment 返回 Variant（未命中时是 null），不能直接当 bool 返回。
	var hit: Variant = world_bounds.intersects_segment(camera.global_position, _subject.global_position)
	return hit != null and bool(hit)

## 顶部平顶：玩家水平位置落在它的投影里、且人低于它的底面 → 人在它下面，开洞。
func _dissolve_roofs(actor_pos: Vector3) -> void:
	var local := _visual.to_local(actor_pos)
	for entry in _roofs:
		var under := false
		for item in entry.meshes:
			var b: AABB = item.bounds
			if local.x >= b.position.x and local.x <= b.end.x \
					and local.z >= b.position.z and local.z <= b.end.z \
					and local.y < b.position.y + 0.12:
				under = true
				break
		var amount := _amount if under else 0.0
		for item in entry.meshes:
			var mesh: MeshInstance3D = item.mesh
			if not is_instance_valid(mesh):
				continue
			var active: bool = amount > 0.000001
			_apply(mesh, item.bindings, active, "_mask_bound")
			if active:
				for binding in item.bindings:
					var mat := binding.mask as ShaderMaterial
					mat.set_shader_parameter("facility_inverse", _visual.global_transform.affine_inverse())
					mat.set_shader_parameter("reveal_center", Vector2(local.x, local.z))
					mat.set_shader_parameter("reveal_amount", amount)
					mat.set_shader_parameter("reveal_reach", dissolve_radius)
					mat.set_shader_parameter("feather_width", dissolve_padding)

## 遮挡构件：沿用礼品商店的两条几何闸门（近侧 + 比人更靠镜头），
## 只把屏幕空间椭圆换成以角色躯干为心的窗口。
func _dissolve_occluders(camera: Camera3D) -> void:
	var focus := _visual.to_global(_focus_local)
	var size := camera.get_viewport().get_visible_rect().size
	_center = camera.unproject_position(focus) / size
	var right := camera.global_basis.x.normalized() * horizontal_radius
	var up := camera.global_basis.y.normalized() * vertical_radius
	_radius = Vector2(
		absf((camera.unproject_position(focus + right) / size).x - _center.x),
		absf((camera.unproject_position(focus + up) / size).y - _center.y))
	var camera_inverse := camera.global_transform.affine_inverse()
	_depth = -(camera_inverse * focus).z
	var delta_xz := Vector2(camera.global_position.x - focus.x, camera.global_position.z - focus.z)
	_near_direction = delta_xz.normalized() if delta_xz.length() > 0.15 else Vector2.ZERO
	_active_meshes = 0
	for entry in _occluders:
		var mesh: MeshInstance3D = entry.mesh
		if not is_instance_valid(mesh):
			continue
		var bounds: AABB = mesh.global_transform * mesh.get_aabb()
		var nearest_xz := Vector2(
			bounds.end.x if _near_direction.x >= 0.0 else bounds.position.x,
			bounds.end.z if _near_direction.y >= 0.0 else bounds.position.z)
		var near_side: bool = (nearest_xz - Vector2(focus.x, focus.z)).dot(_near_direction) > -0.35
		var view_bounds: AABB = (camera_inverse * mesh.global_transform) * mesh.get_aabb()
		# in_front：构件在相机空间里确实压在人前面（-z 是朝镜头方向）。
		var on_or_above_floor: bool = palette_shell and mesh.get_meta("sightline_floor", false) and _focus_local.y - Dimensions.CAMERA_FOCUS / _visual.global_basis.y.length() >= entry.local_bounds.end.y - 0.12
		var on_view_side := palette_shell or (_near_direction != Vector2.ZERO and near_side)
		var active: bool = mesh.is_visible_in_tree() and not on_or_above_floor and on_view_side and -view_bounds.end.z < _depth + 0.18 and _amount > 0.000001
		_apply(mesh, entry.bindings, active, "_mask_bound")
		entry.active = active
		if active:
			_active_meshes += 1
	for material in _materials:
		material.set_shader_parameter("window_center", _center)
		material.set_shader_parameter("window_radius", _radius)
		material.set_shader_parameter("reveal_amount", _amount)
		material.set_shader_parameter("feather", feather)
		material.set_shader_parameter("ghost_opacity", ghost_opacity)
		material.set_shader_parameter("focus_xz", Vector2(focus.x, focus.z))
		material.set_shader_parameter("near_direction", _near_direction)
		material.set_shader_parameter("focus_depth", _depth)

## 只在状态翻转时换材质。逐表面还原成**原始引用**（不是重建的等价材质），
## 否则会把源场景里特意留空的 override 变成硬材质，等于偷偷改了资产。
func _apply(mesh: MeshInstance3D, bindings: Array, active: bool, key: String) -> void:
	if not is_instance_valid(mesh) or bool(mesh.get_meta(key, false)) == active:
		return
	mesh.set_meta(key, active)
	for binding in bindings:
		mesh.set_surface_override_material(binding.surface, binding.mask if active else binding.original)

func _release_all() -> void:
	_engaged = false
	_active_meshes = 0
	for entry in _occluders:
		_apply(entry.mesh, entry.bindings, false, "_mask_bound")
		entry.active = false
	for entry in _roofs:
		for item in entry.meshes:
			_apply(item.mesh, item.bindings, false, "_mask_bound")

func snapshot() -> Dictionary:
	return {
		"engaged":_engaged, "amount":_amount, "roofs":_roofs.size(),
		"occluders":_occluders.size(), "active_meshes":_active_meshes,
		"materials":_materials.size(), "center_uv":_center, "radius_uv":_radius,
		"focus_depth":_depth, "near_direction":_near_direction,
		"bounds":_facility_bounds,
		"story_mode": _story_mode, "story_floor": _story_floor,
		"story_progress": _story_progress, "story_strength": _story_strength,
		"story_active": _story_active, "boat_blocked": _boat_blocked,
		"boat_hit": _boat_hit,
	}

func _exit_tree() -> void:
	_reset_story()
	_release_all()
