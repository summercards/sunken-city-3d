@tool
extends MeshInstance3D
## Adaptive, continuous grid: 0.5 m near the view target, coarser toward the horizon.
## Waves are shared with the boat and wake, using one simulation clock.
@export var ocean_waves := PackedVector4Array([
	Vector4(0.94, 0.34, 0.16, 12.0),
	Vector4(-0.42, 0.91, 0.085, 7.6),
	Vector4(0.72, -0.69, 0.0325, 4.9),
	Vector4(-0.85, -0.53, 0.0105, 2.55),
])
## 出厂波幅。写在默认值上而不是 `main.tscn` 的节点属性里：
## 场景覆盖会被编辑器重写丢掉（实测丢过一次），默认值不会。
@export_range(0.0, 2.0, 0.05) var wave_scale := 1.2
## 可选的水面方案。`material_override` 始终指向当前生效的那一份，
## 键是方案 id（`original` / `absorption`），值是各自的运行时材质实例。
##
## 两套水共用这一个节点：网格、波场、尾迹、桨环、岸线图全是同一份，
## 切换只换材质。这样「对比」比的是着色模型，不是两个世界。
var schemes := {}
## 当前方案 id。切了以后 `material_override` 跟着变。
var scheme := "original"
var shoreline: RefCounted
var time := 0.0
var wake: Node3D
var boat_contact := preload("res://src/rendering/boat_water_contact.gd").new()
var _was_moving := false
var _ripples := PackedVector4Array()
var _ripple_index := 0
var _runtime_contacts := PackedVector4Array()
var _runtime_contact_count := 0
var _all_runtime_contacts: Array=[]
var _contact_focus:=Vector2.INF
var _material_static_state := {}
var static_sync_count := 0
## Additional wave numbers are fixed in world space. Wind steers their energy,
## never their phase, so turning wind cannot sweep a kilometre of water sideways.
const SWELL_LENGTHS := [43.0, 33.5, 48.5, 36.0, 45.5, 32.0]
var sea_spectrum := PackedVector4Array([
	Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO,
	Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO,
	Vector4.ZERO, # Tempest, dense fog, lightning.
])


func set_sea_state(weather: Dictionary, wind_dir: Vector2, home_center: Vector2 = Vector2(6.158, 1.813), flash := 0.0, flash_index := 0.0) -> void:
	var swell := clampf(float(weather.get("swell", 0.2)), 0.0, 1.0)
	var wind := clampf(float(weather.get("wind", 0.0)), 0.0, 1.0)
	var rain := clampf(float(weather.get("rain", 0.0)), 0.0, 1.0)
	var cloud := clampf(float(weather.get("cloud", 0.0)), 0.0, 1.0)
	var mist := clampf(float(weather.get("mist", 0.0)), 0.0, 1.0)
	var heading := Vector2.RIGHT if wind_dir.is_zero_approx() else wind_dir.normalized()
	var energy := (swell - 0.2) * (1.25 if swell > 0.2 else 2.5)
	var state := Vector4(energy, wind, rain, cloud * 0.7 + mist * 0.3)
	var reference := Vector4(heading.x, heading.y, home_center.x, home_center.y)
	var tempest := clampf(float(weather.get("tempest",0.0)),0.0,1.0)
	var sky := Vector4(tempest, smoothstep(0.88,1.0,mist)*(1.0-tempest),flash,flash_index)
	if state == sea_spectrum[0] and reference == sea_spectrum[1] and sky == sea_spectrum[8]:
		return
	sea_spectrum[0] = state
	sea_spectrum[1] = reference
	sea_spectrum[8] = sky
	for i in SWELL_LENGTHS.size():
		var direction := Vector2.from_angle(TAU * float(i) / 6.0 + 0.17)
		var k := TAU / float(SWELL_LENGTHS[i])
		var alignment := maxf(0.0, direction.dot(heading))
		# Only the downwind half of the circle carries energy. For six fixed
		# directions sum(max(dot, 0)^4) = 9/8, independent of wind heading.
		var amplitude := lerpf(1.14,1.94,tempest) * alignment * alignment
		sea_spectrum[i + 2] = Vector4(direction.x * k, direction.y * k, sqrt(9.81 * k), amplitude)
	for mat: ShaderMaterial in schemes.values():
		mat.set_shader_parameter("sea_spectrum", sea_spectrum)

func set_runtime_contact_rects(rects: Array) -> void:
	_all_runtime_contacts=rects.duplicate()
	_contact_focus=Vector2.INF
	_select_contact_rects(Vector2(position.x,position.z))

func _select_contact_rects(focus: Vector2) -> void:
	# The shader's 24 slots are a local visual budget, never a construction cap.
	# Merge touching rectangles first; select by view focus for scattered islands.
	var merged: Array=[]
	for raw: Vector4 in _all_runtime_contacts:
		var next:=Rect2(Vector2(raw.x-raw.z,raw.y-raw.w),Vector2(raw.z,raw.w)*2.0)
		var repeat:=true
		while repeat:
			repeat=false
			for i in merged.size():
				var prior: Rect2=merged[i]
				var horizontal:=is_equal_approx(prior.position.y,next.position.y) and is_equal_approx(prior.size.y,next.size.y) and prior.grow(0.001).intersects(next)
				var vertical:=is_equal_approx(prior.position.x,next.position.x) and is_equal_approx(prior.size.x,next.size.x) and prior.grow(0.001).intersects(next)
				if horizontal or vertical:
					next=next.merge(prior);merged.remove_at(i);repeat=true;break
		merged.append(next)
	merged.sort_custom(func(a: Rect2,b: Rect2):
		return a.get_center().distance_squared_to(focus)<b.get_center().distance_squared_to(focus))
	_runtime_contact_count=mini(merged.size(),24)
	_runtime_contacts.resize(24)
	_runtime_contacts.fill(Vector4.ZERO)
	for i in _runtime_contact_count:
		var rect: Rect2=merged[i]
		var center:=rect.get_center()
		_runtime_contacts[i]=Vector4(center.x,center.y,rect.size.x*0.5,rect.size.y*0.5)
	_contact_focus=focus
	for mat in schemes.values(): _sync_contacts(mat)

func _sync_contacts(mat: ShaderMaterial) -> void:
	if _runtime_contacts.is_empty(): _runtime_contacts.resize(24)
	mat.set_shader_parameter("runtime_contact_rects",_runtime_contacts)
	mat.set_shader_parameter("runtime_contact_count",_runtime_contact_count)

func _ready() -> void:
	mesh = _make_grid()
	extra_cull_margin = 7.0
	if material_override != null:
		if not Engine.is_editor_hint():
			material_override = material_override.duplicate()
		schemes[scheme] = material_override
		_sync(material_override)
	_ripples.resize(8)
	for i in 8: _ripples[i] = Vector4(0, 0, -100, 0)


## 登记一套可选材质。默认复制一份运行时实例，改参数不会写回 `.tres`；
## 传 `copy = false` 用于已经是从场景复制出来的实例（`material_override`）。
func register_scheme(id: String, mat: ShaderMaterial, copy := true) -> void:
	if mat == null:
		return
	var live: ShaderMaterial = mat
	if copy and not Engine.is_editor_hint():
		live = mat.duplicate() as ShaderMaterial
	schemes[id] = live
	_sync(live)
	# 岸线图是按材质绑定写入的，新材质不绑就只剩没有泡沫的干净水面。
	if shoreline != null:
		shoreline.bind(live)


## 切换当前方案。返回 false 表示这套没登记过（调用方该报错而不是静默）。
func use_scheme(id: String) -> bool:
	if not schemes.has(id):
		return false
	scheme = id
	var live: ShaderMaterial = schemes[id]
	material_override = live
	_sync(live)
	if shoreline != null:
		shoreline.bind(live)
	return true


func current_material() -> ShaderMaterial:
	return material_override as ShaderMaterial

func _sync(mat: ShaderMaterial, force_static := true) -> void:
	if mat == null: return
	var id := mat.get_instance_id()
	var prior: Dictionary = _material_static_state.get(id,{})
	var shader_id := mat.shader.get_instance_id() if mat.shader != null else 0
	if force_static or prior.is_empty() or prior.shader_id != shader_id or prior.waves != ocean_waves or prior.scale != wave_scale:
		_sync_contacts(mat)
		preload("res://src/rendering/night_water_params.gd").ensure_defaults(mat)
		mat.set_shader_parameter("ocean_waves", ocean_waves)
		mat.set_shader_parameter("sea_spectrum", sea_spectrum)
		mat.set_shader_parameter("wave_scale", wave_scale)
		_material_static_state[id] = {"shader_id":shader_id,"waves":ocean_waves.duplicate(),"scale":wave_scale}
		static_sync_count += 1
	mat.set_shader_parameter("u_time", time)

func sample_surface(p: Vector2, at_time: float = -1.0) -> Vector3:
	var t := time if at_time < 0.0 else at_time
	var result := Vector3.ZERO
	for i in ocean_waves.size():
		var w := ocean_waves[i]
		var d := Vector2(w.x, w.y).normalized()
		var k := TAU / maxf(w.w, 0.01)
		var cross_dir := Vector2(-d.y, d.x)
		var cross_k := k * 0.61
		var cross_phase := cross_k * cross_dir.dot(p) + float(i) * 2.31 - t * 0.19
		var envelope := 0.72 + 0.28 * sin(cross_phase)
		var envelope_grad := cross_dir * (0.28 * cross_k * cos(cross_phase))
		var phase := k * d.dot(p) - sqrt(9.81 * k) * t + float(i) * 1.73 + 0.85 * sin(cross_phase * 0.83 + 0.7)
		var phase_grad := k * d + cross_dir * (0.85 * 0.83 * cross_k * cos(cross_phase * 0.83 + 0.7))
		var height := sin(phase) + 0.18 * sin(phase * 2.0)
		var derivative := cos(phase) + 0.36 * cos(phase * 2.0)
		result.x += w.z * envelope * height
		var slope := w.z * (envelope_grad * height + envelope * phase_grad * derivative)
		result.y += slope.x
		result.z += slope.y
	# Mirror ocean_waves.gdshaderinc, including the derivative of the shelter
	# mask. A value of 0.2 retains the authored wave field exactly.
	var energy := sea_spectrum[0].x
	if energy <= 0.0:
		return result * ((1.0 + energy) * wave_scale)
	var offset := p - Vector2(sea_spectrum[1].z, sea_spectrum[1].w)
	var radius := offset.length()
	var u := clampf((radius - 80.0) / 260.0, 0.0, 1.0)
	var exposure := 0.085 + 0.915 * u * u * (3.0 - 2.0 * u)
	var gradient := offset * (0.915 * 6.0 * u * (1.0 - u) / (260.0 * maxf(0.001, radius)))
	var storm := Vector3.ZERO
	for i in range(2, 8):
		var band := sea_spectrum[i]
		if band.w <= 0.0:
			continue
		# A group of about three waves travels at half phase speed. Its
		# crests bend across the wind and grow, then subside as they pass.
		var axis := Vector2(band.x, band.y)
		var lateral := Vector2(-band.y, band.x) * 0.61
		var along := axis.dot(p)
		var advance := t * band.z
		var across := lateral.dot(p) + float(i) * 1.47 - advance * 0.095
		var bend := sin(across)
		var bend_grad := lateral * cos(across)
		var group_phase := 0.33 * (along - 0.5 * advance) + 0.52 * bend + float(i) * 2.17
		var weight := 0.76 + 0.24 * sin(group_phase)
		var weight_grad := (0.33 * axis + 0.52 * bend_grad) * (0.24 * cos(group_phase))
		var phase := along - advance + 0.62 * bend + float(i) * 2.17
		var s := sin(phase)
		var c := cos(phase)
		var h := s + 0.34 * (s * s - 0.5) - 0.12 * s * c
		var derivative := c * (1.0 + 0.68 * s) - 0.12 * (c * c - s * s)
		var slope := weight_grad * h + (axis + 0.62 * bend_grad) * (weight * derivative)
		storm += Vector3(weight * h, slope.x, slope.y) * band.w
	# Concentrate shorter waves on the shoulders instead of amplifying
	# chop equally throughout the trough. Include the gain's derivative.
	var chop := 0.19 + 0.18 * storm.x
	storm += chop * result + (0.18 * result.x) * Vector3(0.0, storm.y, storm.z)
	result += energy * (exposure * storm + storm.x * Vector3(0.0, gradient.x, gradient.y))
	return result * wave_scale

func update_surface(t: float, boat: Node3D, focus: Vector3) -> void:
	time = t
	if _all_runtime_contacts.size()>24 and _contact_focus.distance_to(Vector2(focus.x,focus.z))>4.0:
		_select_contact_rects(Vector2(focus.x,focus.z))
	# Snapping only changes tessellation placement; wave phase stays in world space.
	position.x = snappedf(focus.x, 0.5)
	position.z = snappedf(focus.z, 0.5)
	var mat := material_override as ShaderMaterial
	_sync(mat, false)
	mat.set_shader_parameter("u_boat", boat.wake_uniform())
	var moving: bool = boat.starts_sailing()
	boat_contact.update(t,boat,self)
	if _was_moving and not moving:
		emit_ripple(Vector2(boat.position.x, boat.position.z), 0.5)
	_was_moving = moving
	mat.set_shader_parameter("u_ripples", _ripples)
	mat.set_shader_parameter("u_ripple_count", 8)
	if wake != null:
		wake.update_wake(t, boat, self)

func emit_ripple(p: Vector2, strength := 1.0) -> void:
	_ripples[_ripple_index] = Vector4(p.x, p.y, time, strength)
	_ripple_index = (_ripple_index + 1) % 8

func _make_grid() -> ArrayMesh:
	var axis := PackedFloat32Array()
	# 257 x 257 vertices, no overlapping LOD rings or cracks. The outer
	# 48 m of half-metre samples, then a gradual transition through the
	# visible swell field. The outer skirt reaches 4096 m in each direction.
	for i in range(-128, 129):
		var a := float(absi(i))
		var distance := a * 0.5
		if a > 96.0:
			var u := (a - 96.0) / 32.0
			distance += 180.0 * u * u + 3852.0 * pow(u, 6.0)
		axis.append(signf(float(i)) * distance)
	var n := axis.size()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	verts.resize(n * n)
	normals.resize(n * n)
	for z in n:
		for x in n:
			verts[z * n + x] = Vector3(axis[x], 0, axis[z])
			normals[z * n + x] = Vector3.UP
	for z in n - 1:
		for x in n - 1:
			var a := z * n + x
			indices.append_array(PackedInt32Array([a, a + 1, a + n, a + 1, a + n + 1, a + n]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result

func rebuild_shoreline(roots: Array, region := Rect2(), outline_rects: Array = []) -> void:
	shoreline = preload("res://src/rendering/shore_distance.gd").new()
	shoreline.rebuild(roots, global_position.y, 1536, region, outline_rects)
	# 每套已登记的方案都要拿到同一张距线图：只绑当前那套，切过去就没泡沫了。
	if schemes.is_empty():
		shoreline.bind(material_override as ShaderMaterial)
	else:
		for id in schemes:
			shoreline.bind(schemes[id])
	print("[shoreline] geometry segments=", shoreline.segments.size(), " bounds=", shoreline.bounds)
