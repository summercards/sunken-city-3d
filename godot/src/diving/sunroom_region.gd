@tool
extends Node3D
## Independent authored scene, not a replacement for any of the nine dive maps.
## 水面 = 上街面(−18.412558) + 120 m。这个值让 119.32 m 的最高塔顶落在水面下 0.68 m，
## 于是「海面到底部 120 m」和「最高处贴着水面下方」两件事同时成立。
@export var water_level := 101.587442
@export var city_bounds := Rect2(-300,-300,600,600)
@export var terrain_bounds := Rect2(-512,-512,1024,1024)
@export_category("Local depth contract")
## Collision runtime keeps a 0.8m capsule clearance above this terrain reference.
@export var lowest_seabed_y := -19.212558
@export var outer_lowest_seabed_y := -49.212558
@export var viewer_min_y := -18.412558
@export var outer_viewer_min_y := -48.412558
## 2026-11-08 第二轮：水面再抬到 101.587442，上街面到水面变成 120 米整。
@export var target_depth_m := 120.0
@export var outer_target_depth_m := 150.0
@export var viewer_floor_clearance := 0.8
var grounding_results: Array = []
var _surfaces: Array = []
var _mesh_cache := {}
var _clock := 0.0
var _yaw := 0.0
var _pitch := -0.12
var _drag := false
var _notice: Label
const RegionCollision = preload("res://src/diving/sunroom_region_collision.gd")
const DiveAirScript = preload("res://src/diving/dive_air.gd")
const DiveControllerScript = preload("res://src/diving/dive_runtime_controller.gd")
const MaterialLib = preload("res://src/diving/uw_materials.gd")
const DAY_SUN_DIRECTION := Vector3(0.5191, 0.7787, -0.3523)
const DAY_SUN_COLOR := Color(1.0, 0.955, 0.8)
var _sun_direction := DAY_SUN_DIRECTION.normalized()
var _sun_color := DAY_SUN_COLOR
var _sun_strength := 1.0
var _enamel: ShaderMaterial
var _palette_materials: Array[ShaderMaterial] = []
var _surface_material: ShaderMaterial
var _sky_material: ShaderMaterial
var _fog_material: ShaderMaterial
var _projection_ior := -1.0
var _environment: Environment
var collision_runtime: RegionCollision
var dive_controller: Node
var _compat_phase_machine = preload("res://src/core/state_machine.gd").new()
var phase_machine:
	get: return dive_controller.machine if is_instance_valid(dive_controller) else _compat_phase_machine
var phase: String:
	get:
		var current: String = phase_machine.current
		return current if not current.is_empty() else "surface"
	set(value): phase_machine.change(value)
var _exit_start := Vector3.ZERO
var _exit_surface := Vector3.ZERO
var _exit_elapsed := 0.0
var _exit_compressed := false
const EXIT_PRESENT_SECONDS := 1.5

## 家园海底：与海面共用世界坐标，因此没有固定出生点，只有下水点换算。
@export var map_id := "dive_home_seabed"
@export var chest_id_base := 900
@export var map_label := "家园海底"
## 入水深度要越过换气层（DiveAir 的 5 m 水面带），否则一入水就一直满氧。
@export var entry_drop := 6.0
## 可见入水从水下 1.6m 开始，惯性下沉至 4.8m；完整轨迹必须通过胶囊扫掠。
@export var entry_depth_below_surface := 4.8
const ENTRY_START_DEPTH := 1.6
const ENTRY_SECONDS := 1.65
var _entry_start := Vector3.ZERO
var _entry_target := Vector3.ZERO
var _entry_elapsed := 0.0
## 旧城上街面高度（= water_level - 120）。仅浅层无完整净空时保留安全兜底。
@export var entry_street_y := -18.412558
@export var entry_rise := 10.0
@export var entry_search_radius := 60.0
@export var swim_speed := 4.2
@export var exit_seconds := 0.55

signal depth_changed(depth: float)
signal zone_changed(label: String)
signal air_changed(ratio: float, lamp_on: bool, found: int, total: int)
signal message(text: String)
signal exited

var air = DiveAirScript.new()
## 正式潜水关闭水下换气；保留与通用Air一致的6m兼容阈值供预览/状态快照使用。
const LOCAL_SURFACE_DEPTH := DiveAirScript.SURFACE_DEPTH
## 潜水会话的通用注入点；家园海底没有宝箱，保留空接口以免会话写属性报错。
var give_resource: Callable
var give_rewards: Callable
var diver_pos := Vector3.ZERO
var depth := 0.0
var _diving := false
var _exit_left := -1.0
var _lamp: SpotLight3D
## 入水点是否已在物理提交后复核过净空；Terrain3D 碰撞是延后提交的。
var entry_verified := false
var _surface_entry := Vector3.ZERO
var _entry_cell := Rect2()
var _entry_face := Vector3.ZERO

func _ready() -> void:
	if Engine.is_editor_hint(): return
	air.surface_depth = LOCAL_SURFACE_DEPTH
	_build_surface_index()
	_ground_ecology()
	_localize_underwater_materials()
	_environment = $WorldEnvironment.environment
	_surface_material = $Water.material_override as ShaderMaterial
	MaterialLib.configure_underside(_surface_material)
	_sky_material = _environment.sky.sky_material as ShaderMaterial
	_environment.sky.process_mode = Sky.PROCESS_MODE_REALTIME
	_build_water_fog()
	$Atmosphere.configure_water(water_level)
	$Atmosphere.use_screen_shafts()
	$Atmosphere/LightShafts.visibility_changed.connect(_update_shaft_visibility)
	_update_shaft_visibility()
	_apply_underwater_light()
	$Water.show()
	collision_runtime = RegionCollision.new()
	collision_runtime.name = "RegionCollision"
	add_child(collision_runtime)
	collision_runtime.setup(self)
	dive_controller = DiveControllerScript.new()
	dive_controller.name = "DiveRuntimeController"
	add_child(dive_controller)
	dive_controller.configure(self, $Camera, $DiverVisual, "DiverCharacter")
	air = dive_controller.air
	_verify_depth_contract()
	var camera: Camera3D = $Camera
	_yaw = camera.rotation.y
	_pitch = camera.rotation.x
	_update_underwater_view()
	var label := Label.new()
	label.text = "阳光房下沉没旧城 · 独立水下区域"
	label.position = Vector2(24,20)
	label.add_theme_font_size_override("font_size",24)
	label.add_theme_font_override("font",preload("res://src/ui/ui_font.gd").embedded())
	$RegionHUD.add_child(label)
	_notice = Label.new()
	_notice.position = Vector2(24,55)
	_notice.add_theme_font_size_override("font_size",18)
	_notice.add_theme_font_override("font",preload("res://src/ui/ui_font.gd").embedded())
	$RegionHUD.add_child(_notice)

func _verify_depth_contract() -> void:
	var expected_viewer_min := water_level - target_depth_m
	var configured_viewer_min := lowest_seabed_y + viewer_floor_clearance
	var valid := is_equal_approx(viewer_min_y,expected_viewer_min) and is_equal_approx(viewer_min_y,configured_viewer_min)
	set_meta("depth_contract", "viewer_min_y=%.2fm; target_depth=%.1fm; lower_geometry_visual_only" % [viewer_min_y,target_depth_m])
	set_meta("viewer_min_y",viewer_min_y)
	set_meta("target_depth_m",target_depth_m)
	set_meta("lower_geometry_visual_only",true)
	if not valid:
		push_error("sunroom depth contract mismatch: viewer_min_y=%.3f expected=%.3f configured=%.3f" % [viewer_min_y,expected_viewer_min,configured_viewer_min])

## 日光注入：direction 是指向太阳的世界方向；缺省键恢复白天配置。
func underwater_surface_debug_materials() -> Array:
	return [_surface_material] if is_instance_valid(_surface_material) else []

func underwater_far_fog_materials() -> Array[ShaderMaterial]:
	return [_fog_material, _sky_material]

func underwater_surface_debug_runtime() -> Dictionary:
	var viewer_y: float = dive_position().y if _diving else $Camera.global_position.y
	return {"map": map_label, "water_level": water_level,
		"view_depth": maxf(0.0, water_level - viewer_y), "sun_strength": _sun_strength}

func configure_underwater_light(profile: Dictionary) -> void:
	var direction: Vector3 = profile.get("direction", DAY_SUN_DIRECTION)
	_sun_direction = direction.normalized() if direction.is_finite() and direction.length_squared() > 0.000001 else DAY_SUN_DIRECTION.normalized()
	_sun_color = profile.get("color", DAY_SUN_COLOR)
	var strength: float = profile.get("strength", 1.0)
	_sun_strength = clampf(strength, 0.0, 1.0) if is_finite(strength) else 0.0
	if not profile.get("surface", {}).is_empty(): set_meta("underside_surface_profile", profile.surface.duplicate())
	if Engine.is_editor_hint() or _surface_material == null: return
	_apply_underwater_light()
	_update_underwater_view()

func _apply_underwater_light() -> void:
	if has_meta("underside_surface_profile"):
		MaterialLib.configure_underside(_surface_material, get_meta("underside_surface_profile"))
	for mat in [_surface_material, _sky_material, _fog_material]:
		mat.set_shader_parameter("water_level", water_level)
		mat.set_shader_parameter("sun_direction", _sun_direction)
		mat.set_shader_parameter("sun_color", _sun_color)
		mat.set_shader_parameter("sun_strength", _sun_strength)
	for mat in _palette_materials:
		mat.set_shader_parameter("water_level", water_level)
		mat.set_shader_parameter("sun_direction", _sun_direction)
		mat.set_shader_parameter("sun_color", _sun_color)
		mat.set_shader_parameter("sun_strength", _sun_strength)
	# Align directional shadows with the shaft axis. Keep this light out of the sky pass.
	var lateral := Vector2(_sun_direction.x, _sun_direction.z) / 1.333
	var toward := Vector3(lateral.x, sqrt(maxf(0.01,1.0-lateral.length_squared())),lateral.y)
	$SunRays.global_basis = Basis.looking_at(-toward, Vector3.FORWARD if toward.y>0.995 else Vector3.UP)
	$Atmosphere.set_sunlight(_sun_strength)

func _update_shaft_visibility() -> void:
	_fog_material.set_shader_parameter("shaft_gain", 1.0 if $Atmosphere/LightShafts.is_visible_in_tree() else 0.0)

func sample_underwater_optical_time(time: float) -> void:
	_surface_material.set_shader_parameter("elapsed", time)
	_fog_material.set_shader_parameter("elapsed", time)
	for mat in _palette_materials:
		mat.set_shader_parameter("elapsed", time)


## 鱼群路径发射器（FishPaths 下的每个 Path3D/Emitter）。
## 材质已由发射器自己向 MaterialLib 登记，这里只负责推进时钟与统一取样。
func fish_emitters() -> Array:
	var out: Array = []
	var paths := get_node_or_null("FishPaths")
	if paths == null:
		return out
	for path in paths.get_children():
		var emitter := path.get_node_or_null("Emitter")
		if emitter != null:
			out.append(emitter)
	return out


## 把所有鱼群冻结在指定时刻（逐帧比对、截图与测试用）。
func sample_fish(time: float) -> void:
	for emitter in fish_emitters():
		emitter.sample(time)


## 海床沙层（SeabedSand）。网格是离线烘焙产物，这里只负责推进压痕与扬沙。
func seabed_sand() -> Node:
	return get_node_or_null("SeabedSand")

func _update_underwater_view() -> void:
	var viewer_y: float = dive_position().y if _diving else $Camera.global_position.y
	var view_depth := maxf(0.0, water_level - viewer_y)
	# Resolved only after the collision sweep. The held opening stays at zero.
	var phase := dive_entry_progress() if _diving and entry_verified else 0.0
	_surface_material.set_shader_parameter("entry_wake", Vector3(_entry_start.x, _entry_start.z, phase))
	# ShaderMaterial can return null for implicit shader defaults (notably headless).
	var ior_override: Variant = _surface_material.get_shader_parameter("underside_sun_ior")
	var active_ior: float = 1.333 if ior_override == null else float(ior_override)
	if not is_equal_approx(active_ior, _projection_ior):
		_projection_ior = active_ior
		_fog_material.set_shader_parameter("surface_ior", _projection_ior)
		for mat in _palette_materials:
			mat.set_shader_parameter("surface_ior", _projection_ior)
	for mat in [_surface_material, _sky_material, _fog_material]:
		mat.set_shader_parameter("view_depth", view_depth)
		mat.set_shader_parameter("region_view_depth", view_depth)
		mat.set_shader_parameter("dive_depth", view_depth)
	$Atmosphere.set_view_depth(view_depth)
	var sand := seabed_sand()
	if sand != null:
		sand.set_view(view_depth, water_level)
	# 天空 cubemap 已经乘 uw_depth_light 与 sun_strength；环境能量只保留一次固定的浅层基准。
	# 不在 CPU 侧重复乘深度/夜间系数，避免 10–20m 被二次压暗；曝光、头灯和设施灯不变。
	_environment.ambient_light_energy = 2.16 / PI
	var daylight := _sun_strength * smoothstep(.01,.2,_sun_direction.y)
	var attenuation := smoothstep(5.0,120.0,view_depth)
	# 上层保留一束有方向的暖白日光。建筑材质按自己的高度校正这项相机近似。
	var shallows := 1.0 - smoothstep(5.0, 72.0, view_depth)
	# Keep the real directional source present in the shallow layer, but do not
	# amplify the same 5→10m ambient sample that the sky irradiance already owns.
	# A short, bounded lift preserves readable near-surface geometry without
	# reversing the depth attenuation of neutral material.
	var beam := lerpf(.82, .33, attenuation) + 0.55 * shallows
	$SunRays.light_energy = beam * daylight
	$SunRays.shadow_opacity = .73 + .22 * shallows
	$SunRays.light_color = Color(1.0, .94, .82).lerp(Color(.72, .91, 1.), attenuation) * _sun_color
	if _enamel != null:
		_enamel.set_shader_parameter("observer_beam", beam)
	var camera: Camera3D = $Camera
	$Atmosphere.set_observer(camera.global_position)
	# 仅活动地图更新共享缓存，不向海面鱼群替换材质。
	MaterialLib.set_depth(view_depth)
	MaterialLib.set_water_level(water_level)
	MaterialLib.set_sun(_sun_direction, _sun_color, _sun_strength)
	MaterialLib.set_lamp(_diving and air.lamp, $Camera.global_position, -$Camera.global_basis.z)

func _build_water_fog() -> void:
	_environment.fog_enabled = false
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2,2)
	var pass_node := MeshInstance3D.new()
	pass_node.name = "WaterFogPass"
	pass_node.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/sunroom_underwater_fog.gdshader")
	mat.render_priority = -128
	pass_node.material_override = mat
	_fog_material = mat
	pass_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pass_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	pass_node.extra_cull_margin = 16384.0
	$Camera.add_child(pass_node)
	pass_node.position.z = -1.0

func _localize_underwater_materials() -> void:
	# Overrides belong only to this independent scene. Do not modify imported Mesh
	# surface materials or the shared dive cache used by the nine existing maps.
	var local_materials := {}
	for node in find_children("*","MeshInstance3D",true,false):
		if not $ExistingModels.is_ancestor_of(node): continue
		for surface in node.mesh.get_surface_count():
			var old: Material = node.get_active_material(surface)
			if not old is StandardMaterial3D: continue
			var key := old.get_instance_id()
			if not local_materials.has(key):
				var mat := ShaderMaterial.new()
				mat.shader = preload("res://shaders/sunroom_underwater_palette.gdshader")
				if old.normal_enabled and old.normal_texture != null and old.resource_path == "res://assets/models/tideward/enamel.tres":
					mat.shader = preload("res://shaders/tideward.gdshader")
					mat.set_shader_parameter("enamel_normal", old.normal_texture)
					_enamel = mat
				mat.set_shader_parameter("has_palette",old.albedo_texture!=null)
				if old.albedo_texture!=null: mat.set_shader_parameter("palette",old.albedo_texture)
				mat.set_shader_parameter("base_color",old.albedo_color)
				mat.set_shader_parameter("vertex_color",old.vertex_color_use_as_albedo)
				mat.set_shader_parameter("roughness_value",old.roughness)
				mat.set_shader_parameter("metallic_value",old.metallic)
				local_materials[key]=mat
				_palette_materials.append(mat)
			node.set_surface_override_material(surface,local_materials[key])
	# 珊瑚也按源材质复用本地副本，不改旧地图共享缓存中的材质。
	for cluster in $Ecology/CoralClusters.get_children():
		var visual: MeshInstance3D = cluster.get_node("Visual")
		for surface in visual.mesh.get_surface_count():
			var old: ShaderMaterial = visual.get_active_material(surface)
			var key := old.get_instance_id()
			if not local_materials.has(key):
				var mat := ShaderMaterial.new()
				mat.shader = preload("res://shaders/sunroom_underwater_palette.gdshader")
				mat.set_shader_parameter("has_palette",false)
				var linear: Color = old.get_shader_parameter("albedo_color")
				mat.set_shader_parameter("base_color",linear.linear_to_srgb())
				mat.set_shader_parameter("roughness_value",old.get_shader_parameter("roughness"))
				mat.set_shader_parameter("metallic_value",old.get_shader_parameter("metallic"))
				local_materials[key] = mat
				_palette_materials.append(mat)
			visual.set_surface_override_material(surface,local_materials[key])

func _is_canyon_ring(node: Node) -> bool:
	# 2026-11-08 回字型沟壁（tall_*）是新增的墙，不参与生态接地。
	# 珊瑚与设施灯属于旧城街面，若把塔身当成支撑面，会被抬到楼顶甚至水面以上。
	var current := node
	while current != null:
		if String(current.name).begins_with("tall_"):
			return true
		current = current.get_parent()
	return false


func _build_surface_index() -> void:
	_surfaces.clear()
	var base := get_node_or_null("ExistingModels/SolarCabinBase")
	if base == null:
		base = get_node_or_null("ExistingModels/SolarCabinBase2")
	for owner_node in [$ExistingModels/SunkenCity, get_node_or_null("ExistingModels/OuterCity"), base]:
		if owner_node == null: continue
		for raw in owner_node.find_children("*","MeshInstance3D",true,false):
			var mi := raw as MeshInstance3D
			if mi.mesh == null: continue
			if _is_canyon_ring(mi): continue
			_surfaces.append({"node":mi,"bounds":mi.global_transform*mi.mesh.get_aabb()})
		for raw in owner_node.find_children("*","MultiMeshInstance3D",true,false):
			var mi := raw as MultiMeshInstance3D
			if mi.multimesh == null: continue
			if _is_canyon_ring(mi): continue
			for i in mi.multimesh.instance_count:
				var pose := mi.global_transform*mi.multimesh.get_instance_transform(i)
				_surfaces.append({"node":mi,"mesh":mi.multimesh.mesh,"pose":pose,"bounds":pose*mi.multimesh.mesh.get_aabb()})

func surface_height(x: float,z: float,expected: float,up := 3.0,down := 5.0) -> float:
	var best := NAN
	var difference := INF
	for record in _surfaces:
		var box: AABB = record.bounds
		if x<box.position.x-0.001 or x>box.end.x+0.001 or z<box.position.z-0.001 or z>box.end.z+0.001: continue
		if box.position.y>expected+up or box.end.y<expected-down: continue
		var node: Node3D = record.node
		var mesh: Mesh = record.get("mesh",node.mesh if node is MeshInstance3D else null)
		var pose: Transform3D = record.get("pose",node.global_transform)
		var key: int = mesh.get_instance_id()
		if not _mesh_cache.has(key):
			var triangles := TriangleMesh.new()
			triangles.create_from_faces(mesh.get_faces())
			_mesh_cache[key]=triangles
		var inverse := pose.affine_inverse()
		var origin := inverse*Vector3(x,expected+up+0.001,z)
		var direction := inverse.basis*Vector3.DOWN
		var hit: Dictionary = _mesh_cache[key].intersect_ray(origin,direction.normalized())
		if hit.is_empty(): continue
		var point: Vector3 = pose*hit.position
		if point.y>expected+up or point.y<expected-down: continue
		if absf(point.y-expected)<difference:
			difference=absf(point.y-expected)
			best=point.y
	return best

func _ground_ecology() -> void:
	grounding_results.clear()
	for group in [$Ecology/CoralClusters,$Ecology/FacilityLights]:
		for node in group.get_children():
			var expected: float = node.position.y
			var up: float = node.get_meta("grounding_search_up",5.0)
			var down: float = node.get_meta("grounding_search_down",12.0)
			var height := surface_height(node.position.x,node.position.z,expected,up,down)
			if not is_finite(height):
				# A guessed terrace may not exist at this XZ. Prefer another real
				# model support before falling back below the road to terrain.
				height = surface_height(node.position.x,node.position.z,expected,80.0,80.0)
			if not is_finite(height):
				height = $ExistingModels/SunkenSeabed.data.get_height(Vector3(node.position.x,0,node.position.z))
			var offset := 0.015 if group.name=="CoralClusters" else 0.01
			var ok := is_finite(height) and height+offset<water_level
			if ok: node.position.y=height+offset
			grounding_results.append({"node":str(node.get_path()),"expected_y":expected,"height":height,"ok":ok,"position":[node.position.x,node.position.y,node.position.z]})

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_visible_in_tree(): return
	_clock+=delta
	_update_underwater_view()
	_update_seabed_sand(delta)
	if _notice != null:
		var viewer_y: float = dive_position().y if _diving else $Camera.global_position.y
		_notice.text="水深 %.1f 米 · 旧城 240 × 240 米" % maxf(0.0,water_level-viewer_y)
	sample_underwater_optical_time(_clock)

## 世界对齐入水：海面 XZ 原样保留，只在水面下方找一处真实净空。
## 刚进树时物理空间还没有这座旧城的碰撞体，此刻选点等于闭眼——先占住水面点，
## 等碰撞提交后再真正定位，然后再开放游动与耗氧。
func begin_dive(surface_point: Vector3, entry_cell := Rect2()) -> bool:
	if _diving or dive_controller == null: return false
	_entry_cell = entry_cell
	_surface_entry = surface_point
	_diver_reset_for_entry(surface_point)
	if not dive_controller.begin({"surface_point": surface_point}):
		_diving = false
		return false
	_diving = true
	$RegionHUD.hide()
	zone_changed.emit(map_label)
	_resolve_entry.call_deferred()
	return true

func _diver_reset_for_entry(surface_point: Vector3) -> void:
	_exit_left = -1.0
	entry_verified = false
	_entry_elapsed = 0.0
	# 选点、水平避让全部发生在黑幕内；可见段不再跳位置。
	diver_pos = Vector3(surface_point.x, water_level - ENTRY_START_DEPTH, surface_point.z)
	if collision_runtime != null:
		collision_runtime.set_viewer_position(diver_pos)
	if _lamp == null: _build_dive_lamp()
	_lamp.visible = air.lamp
	air_changed.emit(air.ratio(), air.lamp, 0, 0)

func dive_water_level() -> float:
	return water_level

func dive_begin(_payload: Dictionary) -> void:
	_diving = true
	$Water.show()
	_update_underwater_view()

func dive_entry_ready() -> bool:
	return entry_verified

func dive_entry_progress() -> float:
	return clampf(_entry_elapsed / ENTRY_SECONDS, 0.0, 1.0)

func dive_entry_tick(dt: float) -> bool:
	if not entry_verified: return false
	_entry_elapsed = minf(_entry_elapsed + maxf(dt, 0.0), ENTRY_SECONDS)
	var progress := dive_entry_progress()
	# 入水已有向下惯性，先快后慢：s=1-(1-u)^3；末速自然为零，无回弹。
	var blend := 1.0 - pow(1.0 - progress, 3.0)
	var desired := _entry_start.lerp(_entry_target, blend)
	dive_move(desired - dive_position())
	if progress >= 1.0 and dive_position().distance_to(_entry_target) > 0.08:
		message.emit("入水通道被挡住了，已返回海面")
		surface()
		return false
	return progress >= 1.0

func dive_exit_begin() -> void:
	_exit_left = 0.0
	_exit_elapsed = 0.0
	_exit_start = dive_position()
	# A visible exit is only allowed to reach the real capsule-safe shallow bound.
	_exit_surface = Vector3(_exit_start.x, water_level - 0.82, _exit_start.z)
	_exit_compressed = true
	if _exit_start.y >= _exit_surface.y - 6.0 and _exit_start.y <= _exit_surface.y + 0.05 \
			and _dive_segment_clear(_exit_start, _exit_surface):
		_exit_compressed = false

func dive_exit_tick(dt: float) -> bool:
	_exit_elapsed += maxf(dt, 0.0)
	if _exit_compressed:
		return _exit_elapsed >= 0.45
	var progress := clampf(_exit_elapsed / EXIT_PRESENT_SECONDS, 0.0, 1.0)
	var blend := smoothstep(0.0, 1.0, progress)
	var target := _exit_start.lerp(_exit_surface, blend)
	var before := dive_position()
	var moved := dive_move(target - before)
	if moved.length_squared() < 0.000001 and progress > 0.05 and progress < 0.95:
		_exit_compressed = true
		_exit_elapsed = 0.0
		return false
	return progress >= 1.0

func dive_end() -> void:
	$Water.hide()
	_finish_dive()

func dive_position() -> Vector3:
	return diver_pos

func dive_set_position(p: Vector3) -> void:
	if not p.is_finite(): return
	diver_pos = p
	if collision_runtime != null and collision_runtime.viewer != null:
		collision_runtime.set_viewer_position(p)

func dive_move(displacement: Vector3) -> Vector3:
	if collision_runtime == null: return Vector3.ZERO
	# 恢复/调试位置可能已在限深以下；只准上行或横移，不把位置硬拉过天花板。
	var floor_y := minf(diver_pos.y, water_level - air.max_depth)
	var moved := collision_runtime.move_viewer(displacement, floor_y)
	diver_pos = collision_runtime.viewer.global_position
	return moved

func dive_motion_clearance(direction: Vector3, distance: float) -> float:
	if not is_instance_valid(collision_runtime) or (_diving and not entry_verified):
		return 0.0 if is_nan(distance) else maxf(0.0, distance)
	return collision_runtime.viewer_motion_clearance(direction, distance)

func dive_route(dest: Vector3) -> Array:
	if collision_runtime == null or not dest.is_finite():
		return []
	var start := dive_position()
	if not _dive_point_in_bounds(dest):
		return []
	if _dive_segment_clear(start, dest):
		return [dest]
	var offsets := [
		Vector3(8, 0, 0), Vector3(-8, 0, 0), Vector3(0, 0, 8), Vector3(0, 0, -8),
		Vector3(8, 4, 0), Vector3(-8, 4, 0), Vector3(0, 4, 8), Vector3(0, 4, -8),
		Vector3(8, -4, 0), Vector3(-8, -4, 0), Vector3(0, -4, 8), Vector3(0, -4, -8)]
	for offset in offsets:
		var waypoint: Vector3 = start + offset
		if _dive_point_in_bounds(waypoint) and _dive_segment_clear(start, waypoint) and _dive_segment_clear(waypoint, dest):
			return [waypoint, dest]
	return []

func viewer_floor_at(x: float, z: float) -> float:
	var col := Vector2(x, z)
	if not city_bounds.has_point(col):
		return viewer_min_y
	var r := col.distance_to(Vector2(6.158, 1.813))
	if r > 300.0:
		return viewer_min_y
	return lerpf(viewer_min_y, outer_viewer_min_y, smoothstep(125.0, 235.0, r))

func _dive_point_in_bounds(point: Vector3) -> bool:
	return point.y >= viewer_floor_at(point.x, point.z) - 0.0001 and point.y <= water_level - 0.82 \
		and terrain_bounds.has_point(Vector2(point.x, point.z))

func _dive_segment_clear(start: Vector3, end: Vector3) -> bool:
	if not _dive_point_in_bounds(start) or not _dive_point_in_bounds(end):
		return false
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, start)
	query.motion = end - start
	query.collision_mask = 1
	query.collide_with_bodies = true
	query.collide_with_areas = false
	if collision_runtime.viewer != null:
		query.exclude = [collision_runtime.viewer.get_rid()]
	var cast := get_world_3d().direct_space_state.cast_motion(query)
	return cast.is_empty() or float(cast[0]) >= 0.999

func dive_cancel_content() -> void:
	pass

func dive_content_tick(_dt: float) -> void:
	diver_pos = dive_position()
	depth = maxf(0.0, water_level - diver_pos.y)
	depth_changed.emit(depth)
	zone_changed.emit(map_label)
	if _lamp != null:
		_lamp.visible = air.lamp and _diving
	air_changed.emit(air.ratio(), air.lamp, 0, 0)

func dive_camera_clip(target: Vector3, desired: Vector3, radius: float) -> Vector3:
	var distance_to_target := target.distance_to(desired)
	if distance_to_target <= 0.001 or collision_runtime == null:
		return desired
	var shape := SphereShape3D.new()
	shape.radius = maxf(0.05, radius)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, target)
	query.motion = desired - target
	query.collision_mask = 1
	query.collide_with_bodies = true
	query.collide_with_areas = false
	if collision_runtime.viewer != null:
		query.exclude = [collision_runtime.viewer.get_rid()]
	var cast := get_world_3d().direct_space_state.cast_motion(query)
	if cast.is_empty() or float(cast[0]) >= 0.999:
		return desired
	return target.lerp(desired, maxf(0.0, float(cast[0]) - 0.02))

func dive_zone_label() -> String:
	return map_label

## 等 Terrain3D 与逐 Mesh 碰撞真正提交后，再按「能站、能看、离得近」选入水点。
func _resolve_entry() -> void:
	# 判据必须确定：正常情形下从水面垂直向下一定能打到海床。打不到就说明碰撞
	# 还没进物理空间，此时选点等于闭眼——射线全返回「无遮挡」，会选中楼体内部。
	var space := get_world_3d().direct_space_state
	var probe := Vector3(_surface_entry.x,water_level-0.2,_surface_entry.z)
	var ready := false
	# 水面到上街面现在是 120 米整，射线长度必须留出余量，否则永远等不到碰撞就绪。
	for attempt in 24:
		await get_tree().physics_frame
		if not _diving or dive_controller == null or dive_controller.machine.current != "enter": return
		if _ray_distance(space,probe,Vector3.DOWN,220.0) < 215.0:
			ready = true
			break
	if not ready:
		message.emit("海底碰撞未就绪，已返回海面")
		surface()
		return
	for attempt in 6:
		var spot := _entry_spot(_surface_entry)
		var start := Vector3(spot.x, minf(water_level - ENTRY_START_DEPTH, spot.y + entry_depth_below_surface - ENTRY_START_DEPTH), spot.z)
		if spot.is_finite() and _dive_segment_clear(start, spot) \
				and collision_runtime.try_set_viewer_position(spot) and collision_runtime.try_set_viewer_position(start):
			_entry_start = start
			_entry_target = spot
			_entry_elapsed = 0.0
			dive_set_position(start)
			entry_verified = true
			_face_city()
			depth_changed.emit(maxf(0.0,water_level-start.y))
			air_changed.emit(air.ratio(),air.lamp,0,0)
			return
		await get_tree().physics_frame
	message.emit("这段水下没有可入水的空间，已返回海面")
	surface()

## 水面下 4.8 米的稳定点。除终点净空外，还要求从水下 1.6 米至终点的
## 完整胶囊扫掠无阻挡；不能只检查终点就穿过楼顶/横梁。
func _entry_column_allowed(column: Vector2) -> bool:
	return city_bounds.has_point(column) and (not _entry_cell.has_area() or _entry_cell.has_point(column))

func _entry_spot_below_surface(surface_point: Vector3) -> Vector3:
	var entry_y: float = water_level - float(entry_depth_below_surface)
	var space := get_world_3d().direct_space_state
	var radii: Array = [0.0, 3.0, 6.0, 10.0, 15.0, 22.0, 30.0, 40.0, 52.0, float(entry_search_radius)]
	for radius in radii:
		var steps: int = 1 if float(radius) == 0.0 else 12
		for step in steps:
			var angle := TAU * float(step) / 12.0
			var column := Vector2(surface_point.x, surface_point.z) + Vector2(cos(angle), sin(angle)) * float(radius)
			if not _entry_column_allowed(column): continue
			var candidate := Vector3(column.x, entry_y, column.y)
			if _ray_distance(space, candidate, Vector3.UP, 3.0) < 2.0: continue
			if not collision_runtime.try_set_viewer_position(candidate): continue
			var start := Vector3(column.x, water_level - ENTRY_START_DEPTH, column.y)
			if not collision_runtime.try_set_viewer_position(start) or not _dive_segment_clear(start, candidate): continue
			# 朝向沟心：一入水就能看到对面的楼墙，而不是贴着一面墙。
			var inward := Vector3(-column.x, 0.0, -column.y)
			_entry_face = inward.normalized() if inward.length() > 1.0 else Vector3(0.0, 0.0, -1.0)
			if OS.get_environment("SEA_DIVE_TRACE") == "1":
				print("[entry] shallow r=", radius, " pos=", candidate, " depth=", water_level - candidate.y)
			return candidate
	return Vector3(0, NAN, 0)


func _entry_spot(surface_point: Vector3) -> Vector3:
	# 优先浅层的完整下沉通道；稳定点不再让放大后的角色头顶接水面。
	var shallow := _entry_spot_below_surface(surface_point)
	if shallow.is_finite(): return shallow
	# 兜底：浅水层被楼体占住时，落回旧城街面层，复用原有净空/顶空判据。
	var search := float(entry_search_radius)
	var radii: Array = [16.0,18.0,20.0,24.0,28.0,36.0,44.0,52.0,search]
	var best := Vector3(0,NAN,0)
	var best_score := -INF
	var space := get_world_3d().direct_space_state
	for radius in radii:
		for step in 12:
			var angle := TAU*float(step)/12.0
			var column := Vector2(surface_point.x,surface_point.z)+Vector2(cos(angle),sin(angle))*float(radius)
			if not _entry_column_allowed(column): continue
			var road := surface_height(column.x,column.y,entry_street_y,9.0,46.0)
			if not is_finite(road) or road > -8.0: continue
			# 楼层之间：比路面高 6~12 米，低于屋顶，视线正好平着看街道两侧。
			for rise in [12.0,10.0,8.0,6.0]:
				var candidate := Vector3(column.x,road+rise,column.y)
				if candidate.y > water_level-float(entry_drop): continue
				# 真正的街景必须头顶是水：向上看不到楼板/屋檐。
				if _ray_distance(space,candidate,Vector3.UP,18.0) < 16.0: continue
				if not collision_runtime.try_set_viewer_position(candidate) or not _entry_path_clear(candidate): continue
				# 只检查「胶囊不重叠」会放过贴着楼面的点：胶囊很细，站得下但镜头贴墙。
				# 这里用一个半径 12 米的球做净空检查，等价于「站在街心/广场，四周有余地」。
				if not _wide_clearance(candidate,12.0): continue
				# 朝向要有一栋 18~38 米的楼：贴墙会顶满画面，纯广场又只剩空水面，
				# 中景才有「沉没街区」的纵深。
				var face := Vector3.ZERO
				var best_gap := INF
				for index in 24:
					var angle2 := TAU*float(index)/24.0
					var direction := Vector3(cos(angle2),0.0,sin(angle2))
					var distance := _ray_distance(space,candidate,direction,42.0)
					if distance < 18.0 or distance > 38.0: continue
					if absf(distance-26.0) < absf(best_gap-26.0):
						best_gap = distance
						face = direction
				if face == Vector3.ZERO: continue
				var score: float = -absf(best_gap-26.0)*0.8 + float(rise)*1.2 - float(radius)*0.3
				if OS.get_environment("SEA_DIVE_TRACE")=="1":
					print("[entry] street r=",radius," pos=",candidate," road=",road," gap=",best_gap," score=",score)
				if score>best_score:
					best_score = score
					best = candidate
					_entry_face = face
		if best.is_finite(): break
	if best.is_finite(): return best
	# 没有街景支撑时也不能把人放在水面下 6m：那会把角色留在阳光房
	# 基座的空腔或屋顶下。保底仍落到旧城街面层，并复用同一净空/顶空判据；
	# 找不到真正开阔的街面就拒绝这次入水，由会话安全返回海面，不把坏取景当成功。
	for radius in radii:
		for step in 12:
			var angle := TAU*float(step)/12.0
			var column := Vector2(surface_point.x,surface_point.z)+Vector2(cos(angle),sin(angle))*float(radius)
			if not _entry_column_allowed(column): continue
			var road := surface_height(column.x,column.y,entry_street_y,9.0,46.0)
			var fallback_y := road + entry_rise if is_finite(road) else entry_street_y + entry_rise
			var candidate := Vector3(column.x,fallback_y,column.y)
			if candidate.y > water_level-float(entry_drop): continue
			if _ray_distance(space,candidate,Vector3.UP,18.0) < 16.0: continue
			if not collision_runtime.try_set_viewer_position(candidate) or not _entry_path_clear(candidate): continue
			# The authored city can be denser than the ideal cinematic ring. The
			# capsule and ceiling tests above are the hard safety contract; the
			# shared camera clip handles a close lateral wall and the player can
			# immediately swim into wider water.
			return candidate
	# Last bounded fallback: a real street-level capsule with open headroom is
	# preferable to failing the dive; the shared camera clip handles the close
	# lateral wall and the player can immediately swim into wider water.
	for radius in radii:
		for step in 12:
			var angle := TAU * float(step) / 12.0
			var column := Vector2(surface_point.x, surface_point.z) + Vector2(cos(angle), sin(angle)) * float(radius)
			if not _entry_column_allowed(column): continue
			var road := surface_height(column.x, column.y, entry_street_y, 80.0, 80.0)
			var candidate := Vector3(column.x, road + entry_rise if is_finite(road) else entry_street_y + entry_rise, column.y)
			if candidate.y > water_level - float(entry_drop): continue
			if _ray_distance(space, candidate, Vector3.UP, 18.0) < 16.0: continue
			if collision_runtime.try_set_viewer_position(candidate) and _entry_path_clear(candidate): return candidate
	return Vector3(0,NAN,0)

## 街面保底也必须在候选循环内排除不完整通道，不能反复选中同一坏终点。
func _entry_path_clear(target: Vector3) -> bool:
	var start := Vector3(target.x, minf(water_level - ENTRY_START_DEPTH,
		target.y + entry_depth_below_surface - ENTRY_START_DEPTH), target.z)
	return _dive_segment_clear(start, target) and collision_runtime.try_set_viewer_position(start)

func _ray_distance(space: PhysicsDirectSpaceState3D,point: Vector3,direction: Vector3,length: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(point,point+direction*length,1)
	query.collide_with_areas = false
	var hit := space.intersect_ray(query)
	return length if hit.is_empty() else point.distance_to(hit.position)

## 球形净空：半径 r 内不得与任何结构相交，用来排除「贴墙站得下但镜头怼砖面」。
func _wide_clearance(point: Vector3,radius: float) -> bool:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY,point)
	query.collision_mask = 1
	query.collide_with_areas = false
	query.collide_with_bodies = true
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

## 入水后先按「最开阔方向」摆正镜头，避免一睁眼就是一面砖墙。
func _face_city() -> void:
	var facing := Vector2.ZERO
	if _entry_face.length_squared()>0.0001: facing = Vector2(_entry_face.x,_entry_face.z)
	if facing.length_squared()<0.0001: facing = Vector2(0,-1)
	facing = facing.normalized()
	# Godot 相机朝 -Z；yaw 让 -Z 指向该水平方向，略向下俯视街道。
	_yaw = atan2(-facing.x,-facing.y)
	# 稍俯看让水面边缘移到头顶以上；从略仰的入水机位柔和下压至此。
	_pitch = 0.16
	if dive_controller != null:
		dive_controller.set_entry_view(Vector3(facing.x, 0.0, facing.y), _pitch)

func _build_dive_lamp() -> void:
	_lamp = SpotLight3D.new()
	_lamp.name = "DiveLamp"
	_lamp.light_color = Color(1.0,0.93,0.78)
	_lamp.light_energy = 2.2
	_lamp.spot_range = 26.0
	_lamp.spot_angle = 40.0
	_lamp.shadow_enabled = false
	$Camera.add_child(_lamp)

## 地图层适配端口：沿用旧语义强制进入 exit；玩家“只能在水面附近上浮”由
## DiveSession 的公开命令先做门禁，不在地图层重复限制测试/工具。
func surface() -> bool:
	return bool(dive_controller.request_surface(true)) if dive_controller != null else false

func abort_to_surface() -> void:
	# 失败/回滚收束不受玩家「深处先自动上浮」门禁限制。
	if dive_controller != null: dive_controller.abort_to_surface()

func _finish_dive() -> void:
	_diving = false
	_exit_left = -1.0
	entry_verified = false
	if _lamp != null: _lamp.visible = false
	exited.emit()

## 家园海底没有宝箱：进度仍按旧 v4 结构返回空表，存档键不扩张。
func to_dict() -> Dictionary: return {"found":[],"opened":[]}
func from_dict(_data: Dictionary) -> void: pass
func chest_count() -> int: return 0
func discovered_count() -> int: return 0
func opened_chests() -> int: return 0
func uses_underwater_environment() -> bool: return _diving

func swim_to(destination: Vector3) -> bool:
	return dive_controller.swim_to(destination) if dive_controller != null else false

func swim_to_screen(screen: Vector2) -> bool:
	return dive_controller.swim_to_screen(screen) if dive_controller != null else false

func cancel_navigation() -> void:
	if dive_controller != null: dive_controller.cancel_navigation()

func navigate_path(points: Array) -> bool:
	return dive_controller.navigate_path(points) if dive_controller != null else false

func toggle_lamp() -> void:
	if dive_controller != null: dive_controller.toggle_lamp()

func debug_teleport(p: Vector3) -> void:
	if dive_controller != null: dive_controller.debug_teleport(p)

func snapshot() -> Dictionary:
	return dive_controller.snapshot() if dive_controller != null else {}

func move_viewer(displacement: Vector3) -> Vector3:
	return dive_move(displacement)

func set_viewer_position(world_position: Vector3) -> void:
	dive_set_position(world_position)

## 沙层压痕与扬沙只在真正潜水时推进；预览机位不留下脚印。
func _update_seabed_sand(delta: float) -> void:
	var sand := seabed_sand()
	if sand == null or not _diving or dive_controller == null:
		return
	var state: Dictionary = dive_controller.snapshot()
	var response: Dictionary = state.get("swim_response", {})
	var position: Vector3 = state.get("position", dive_position())
	var speed: float = float(state.get("speed", 0.0))
	sand.update_sand(delta, position, float(response.get("bottom_clearance", 99.0)), speed)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or _diving: return
	# F6 预览保留家园自己的 ViewerBody 移动；潜水输入由共享控制器独占。
	if not _drag: return
	var direction := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): direction.z -= 1
	if Input.is_physical_key_pressed(KEY_S): direction.z += 1
	if Input.is_physical_key_pressed(KEY_A): direction.x -= 1
	if Input.is_physical_key_pressed(KEY_D): direction.x += 1
	if Input.is_physical_key_pressed(KEY_E): direction.y += 1
	if Input.is_physical_key_pressed(KEY_Q): direction.y -= 1
	if direction.length_squared() > 0.0:
		var speed := 18.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 8.0
		move_viewer($Camera.global_basis * direction.normalized() * speed * _delta)

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _diving: return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_drag = event.pressed
	elif event is InputEventMouseMotion and _drag:
		_yaw -= event.relative.x * 0.004
		_pitch = clampf(_pitch - event.relative.y * 0.004, -1.4, 1.4)
		$Camera.rotation = Vector3(_pitch, _yaw, 0)
