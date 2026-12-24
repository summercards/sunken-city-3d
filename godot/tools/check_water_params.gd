extends SceneTree
## 水面参数清单核对：两套水的「清单 ↔ 着色器 ↔ 材质资源」三方对账。
##
## 面板是照着清单生成的，所以清单少一项＝玩家永远调不到那个参数。
## 这个脚本从着色器反读每个 uniform 的类型和 hint_range，对着清单查三件事：
##   1. 着色器有、清单没有，且不在豁免名单里 —— 漏了
##   2. 清单有、着色器没有 —— 名字拼错或改过忘了同步
##   3. 类型 / 范围 / 步长对不上 —— 面板会给滑块一个错的区间
## 再查材质资源：参数有没有值、`source_color` 的 vec3 是不是存成 Color、
## 接触数据、海雾与外海色是否符合实际写入方，资源中有没有残留实况数据。
##
## 用法：Godot --headless --path godot --script res://tools/check_water_params.gd
## 退出码：0 全对，1 有差异。

const ParamsLib = preload("res://src/rendering/water_params.gd")
const ParamsLibAbs = preload("res://src/rendering/water_params_absorption.gd")
const Surface = preload("res://src/rendering/water_surface.gd")
const Contact = preload("res://src/rendering/boat_water_contact.gd")
const Lighting = preload("res://src/rendering/daylight_rig.gd")

## 两套材质都要有接触输入。只有原版有与云天同步的海雾、按日照重算的外海色。
## 按负责写入的模块核验类型和出厂状态，不得作为普通控件再次写入。
const CONTACT_INPUTS := {
	"boat_hull_count": TYPE_INT, "boat_blade_count": TYPE_INT, "runtime_contact_count": TYPE_INT,
	"boat_contact_strength": TYPE_FLOAT, "boat_oar_strength": TYPE_FLOAT,
}
const LIGHT_INPUTS := {"haze_color": TYPE_COLOR, "outer_sea_color": TYPE_VECTOR3}

## 不进面板的参数：要么每帧被别的系统写，要么是采样器/数组。
## 值写清理由 —— 想往里塞新名字之前，先确认它真的不该给玩家调。
## 两套水共用一张表：某个名字只出现在其中一套里也无妨，两边都豁免。
const EXEMPT := {
	"cross_ripple_mask": "卡通十字波纹灰度贴图，两方案共用采样器",
	"water_level": "main.gd 按 WATER_LEVEL 写，还牵着节点 Y 与船吃水",
	"u_reverse_z": "render_flags.gd 按渲染后端换算",
	"emission_gain": "render_flags.gd 的兼容后端补偿",
	"u_time": "water_surface.gd 的模拟时钟",
	"u_boat": "船的位置/朝向/速度",
	"u_ripples": "8 圈桨纹，数组",
	"u_ripple_count": "桨纹环形缓冲的计数",
	"ocean_waves": "4 条波的方向/振幅/波长，数组",
	"wake_points": "尾迹折线，数组",
	"wake_strengths": "尾迹强度，数组",
	"wake_count": "尾迹点计数",
	"shore_distance": "岸线距离图，采样器",
	"shore_bounds": "岸线图的包围盒，rebuild_shoreline 写",
	"shore_texel": "岸线图纹素尺寸，rebuild_shoreline 写",
	"shore_enabled": "有没有岸线图，rebuild_shoreline 写",
	"large_wave_normals": "法线条带贴图，采样器（原版方案）",
	"ripple_pattern": "波纹等高线贴图，采样器（原版方案）",
	"contact_foam_pattern": "吃水线泡沫贴图，采样器（原版方案）",
	"normal_map": "法线条带贴图，采样器（吸收式方案，与原版共用同一张）",
	"screen_tex": "屏幕纹理",
	"depth_tex": "深度纹理",
}

## Variant.Type 里属于「数组」的那一段（PACKED_*_ARRAY）。
const TYPE_PACKED_MIN := 29
const TYPE_PACKED_MAX := 38


func _init() -> void:
	var schemes := [
		{
			"label": "原版",
			"params": ParamsLib,
			"atmosphere": true,
			"shader": "res://shaders/water.gdshader",
			"material": "res://assets/materials/water.tres",
		},
		{
			"label": "吸收式",
			"params": ParamsLibAbs,
			"atmosphere": false,
			"shader": "res://shaders/water_absorption.gdshader",
			"material": "res://assets/materials/water_absorption.tres",
		},
	]
	var failed := 0
	for scheme in schemes:
		var problems := _check_scheme(scheme)
		if problems.is_empty():
			print("[water-params] PASS %s · %d 个面板参数、接触数据与运行时基准一致"
				% [scheme.label, scheme.params.flat().size()])
			continue
		failed += 1
		for p in problems:
			print("[water-params] FAIL %s · %s" % [scheme.label, p])
		print("[water-params] %s 有 %d 处差异" % [scheme.label, problems.size()])
	quit(0 if failed == 0 else 1)


func _check_scheme(scheme: Dictionary) -> PackedStringArray:
	var problems := PackedStringArray()
	var shader: Shader = load(String(scheme.shader))
	if shader == null:
		problems.append("读不到 " + String(scheme.shader))
		return problems

	var uniforms := {}
	for u in shader.get_shader_uniform_list():
		uniforms[String(u.name)] = u

	var spec: Dictionary = scheme.params.flat()
	var managed := CONTACT_INPUTS.duplicate()
	if scheme.atmosphere:
		managed.merge(LIGHT_INPUTS)
	for key in managed:
		if spec.has(key):
			problems.append("%s 已由运行时控制，不能再挂普通滑块" % key)
		if not uniforms.has(key) or int(uniforms[key].type) != managed[key]:
			problems.append("%s 缺失或类型与写入方不符，应为 %s" % [key, type_string(managed[key])])

	# ---- 1. 着色器 → 清单 ---------------------------------------------------
	for name in uniforms.keys():
		if spec.has(name) or managed.has(name) or EXEMPT.has(name):
			continue
		var u: Dictionary = uniforms[name]
		if int(u.type) == TYPE_OBJECT or (int(u.type) >= TYPE_PACKED_MIN and int(u.type) <= TYPE_PACKED_MAX):
			continue  # 采样器与数组本来就不该做滑块
		problems.append("漏了 %s（着色器里有，清单里没有；类型 %d）" % [name, int(u.type)])

	# ---- 2. 清单 → 着色器 ---------------------------------------------------
	for name in spec.keys():
		if not uniforms.has(name):
			problems.append("清单里的 %s 在着色器里找不到" % name)
			continue
		var u: Dictionary = uniforms[name]
		var row: Dictionary = spec[name]
		var kind := String(row.kind)

		var expect := _kind_of(u)
		if kind == "node":
			# 节点属性，材质里只有一个同名 float 兜底（每帧被 _sync 覆盖）。
			if expect != "float":
				problems.append("%s 标成 node，但着色器里是 %s" % [name, expect])
			continue
		if kind != expect:
			problems.append("%s 清单标 %s，着色器是 %s" % [name, kind, expect])
			continue

		# ---- 3. 范围 / 步长 -------------------------------------------------
		if expect != "float":
			continue
		var hint := int(u.hint)
		if hint != PROPERTY_HINT_RANGE:
			problems.append("%s 没有 hint_range，面板的区间是清单自己编的" % name)
			continue
		var parts := String(u.hint_string).split(",")
		if parts.size() < 2:
			continue
		var lo := float(parts[0])
		var hi := float(parts[1])
		var step := float(parts[2]) if parts.size() > 2 else 0.0
		_check_range(problems, name, "min", lo, float(row.min))
		_check_range(problems, name, "max", hi, float(row.max))
		_check_range(problems, name, "step", step, float(row.step))

	problems.append_array(_check_material(spec, scheme))
	return problems


## 资源本身的两类坑：
##   1. 参数在 .tres 里没有值 —— 面板会读到 null，滑块停在 0，看着像「参数无效」
##   2. `source_color` 的 vec3 存成 Vector3 —— 读出来一模一样，但只要用
##      `ResourceSaver` 存一次（编辑器里点保存也算），就会写成 `= null`，值就没了
func _check_material(spec: Dictionary, scheme: Dictionary) -> PackedStringArray:
	var problems := PackedStringArray()
	var mat_path := String(scheme.material)
	var mat: ShaderMaterial = ResourceLoader.load(mat_path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if mat == null:
		problems.append("读不到 " + mat_path)
		return problems
	var file := mat_path.get_file()
	if mat.shader == null or mat.shader.resource_path != String(scheme.shader):
		problems.append("%s 未绑定 %s" % [file, scheme.shader])
		return problems
	# New night controls have an explicit migration default for existing user
	# materials. This is the same in-memory initialization as WaterSurface.
	preload("res://src/rendering/night_water_params.gd").ensure_defaults(mat)
	for name in spec.keys():
		var row: Dictionary = spec[name]
		if String(row.kind) == "node":
			continue
		var v: Variant = mat.get_shader_parameter(name)
		if v == null:
			problems.append("%s 在 %s 里没有值" % [name, file])
			continue
		if String(row.kind) == "color" and not (v is Color):
			problems.append("%s 存成了 %s，必须存 Color，否则一保存就丢"
				% [name, type_string(typeof(v))])
	_check_surface(mat, mat_path, problems)
	if scheme.atmosphere:
		_check_lighting(mat, problems)
	return problems


## 原版资源带空缓冲，吸收式省略空缓冲。逐项比对出厂值，拒收错误长度、
## 残留坐标、非零计数、错版波场或保存成 null 的值。只修改独立加载的副本。
func _check_surface(mat: ShaderMaterial, path: String, problems: PackedStringArray) -> void:
	var surface := Surface.new()
	surface.schemes = {"test": mat}
	var text := FileAccess.get_file_as_string(path)
	var rest := {
		"u_time": 0.0, "u_boat": Vector4.ZERO, "u_ripple_count": 0, "wake_count": 0,
		"boat_hull_count": 0, "boat_blade_count": 0, "runtime_contact_count": 0,
		"ocean_waves": surface.ocean_waves, "sea_spectrum": surface.sea_spectrum,
		"boat_contact_strength": 1.0, "boat_oar_strength": 1.0,
	}
	var sizes := {
		"u_ripples": 8, "wake_points": 32, "wake_strengths": 32,
		"boat_hull_points": Contact.MAX_OUTLINE, "boat_blade_points": Contact.MAX_BLADES,
		"runtime_contact_rects": 24,
	}
	for key in sizes:
		var buffer: Variant = PackedVector4Array()
		if key == "wake_strengths":
			buffer = PackedVector2Array()
		buffer.resize(sizes[key])
		rest[key] = buffer
	for key in rest:
		var value: Variant = mat.get_shader_parameter(key)
		if value == null and not text.contains("shader_parameter/%s =" % key):
			continue
		if typeof(value) != typeof(rest[key]) or value != rest[key]:
			problems.append("%s 的 %s 不是空缓冲或写入方的出厂值" % [path.get_file(), key])

	# 船壳/桨对照试验临时关掉这两项。未显式保存时，由共享 include 的默认值保证开启。
	var source := FileAccess.get_file_as_string("res://shaders/boat_water_contact.gdshaderinc")
	for key in ["boat_contact_strength", "boat_oar_strength"]:
		var declaration := RegEx.create_from_string("(?m)^\\s*uniform\\s+float\\s+%s\\s*=\\s*1(?:\\.0+)?\\s*;" % key)
		if declaration.search(source) == null:
			problems.append("%s 的船体接触默认倍率应为 1" % key)

	# 在副本上经过真实接触点筛选与材质写入，检查启用与清空两个方向。
	surface.set_runtime_contact_rects([Vector4(5, 2, 1, 1)])
	if mat.get_shader_parameter("runtime_contact_count") != 1:
		problems.append("WaterSurface 没有同步建筑接触点")
	surface.set_runtime_contact_rects([])
	mat.set_shader_parameter("boat_hull_count", 1)
	surface.boat_contact.update_hull(null, null, mat)
	if mat.get_shader_parameter("runtime_contact_count") != 0 or mat.get_shader_parameter("boat_hull_count") != 0:
		problems.append("移除船体或建筑后，接触计数未清零")
	surface.free()


func _check_lighting(mat: ShaderMaterial, problems: PackedStringArray) -> void:
	var rig := Lighting.new()
	rig._water_query = func() -> ShaderMaterial: return mat
	rig._sync_water_material()
	var sky := ResourceLoader.load("res://assets/materials/ocean_sky.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as Sky
	rig._sky = sky.sky_material.duplicate() if sky and sky.sky_material else null
	var haze: Variant = mat.get_shader_parameter("haze_color")
	if rig._sky == null or not (haze is Color) or haze != rig._sky_read("haze_color"):
		problems.append("水面雾色基准必须与天空材质的 haze_color 同步")
	for key in ["haze_start", "haze_falloff", "haze_strength", "outer_sea_color"]:
		if not rig.owns("water", key):
			problems.append("昼夜装置未采集水面基准 " + key)
	var probe := Color(0.12, 0.24, 0.36)
	rig._write_haze(probe)
	if mat.get_shader_parameter("haze_color") != probe or rig._sky_read("haze_color") != probe:
		problems.append("昼夜装置没有同时刷新天空和水面的雾色")
	# 历史材质可能以 Color 保存线性 RGB。跟随真实昼夜写入，结果必须是 vec3。
	var base: Variant = rig.base_of("water", "outer_sea_color")
	rig._apply_water({"warm": 0.0, "night": 0.0, "sun_energy": 1.0, "ambient_energy": 1.0})
	if not (base is Color or base is Vector3) or not (mat.get_shader_parameter("outer_sea_color") is Vector3):
		problems.append("外海基色必须能经昼夜装置写成线性 Vector3")
	rig.free()


func _check_range(problems: PackedStringArray, name: String, field: String, shader_value: float, list_value: float) -> void:
	if absf(shader_value - list_value) > 0.0005:
		problems.append("%s 的 %s：着色器 %.4f，清单 %.4f" % [name, field, shader_value, list_value])


## 从 uniform 的类型 / hint 反推面板该用哪种控件。
func _kind_of(u: Dictionary) -> String:
	match int(u.type):
		TYPE_BOOL:
			return "bool"
		TYPE_COLOR:
			# `vec3 color : source_color` 带 NO_ALPHA，`vec4` 不带。
			return "color" if int(u.hint) == PROPERTY_HINT_COLOR_NO_ALPHA else "color4"
		TYPE_VECTOR3:
			return "vec3"
		TYPE_VECTOR2:
			return "vec2"
		TYPE_INT, TYPE_FLOAT:
			return "float"
		TYPE_OBJECT:
			return "sampler"
	return "array"
