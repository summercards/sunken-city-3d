extends SceneTree
## 天空适配层冒烟测试：验证 _get/_set 拦截、属性列表、以及 ResourceSaver 往返。
##   Godot --headless --path godot --script res://tools/probe_sky_adapter.gd

const SkyMat = preload("res://src/rendering/ocean_sky_material.gd")

var checks := 0
var failures := 0


func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("[sky-adapter] FAIL ", text)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var shader := load("res://shaders/ocean_sky.gdshader") as Shader
	check(shader != null, "读得到着色器")
	var mat := SkyMat.new()
	mat.shader = shader

	# 1) 走 set/get（昼夜装置与面板用的是 obj.set(prop, v) / obj.get(prop)）
	mat.set("sky_top_color", Color(0.2, 0.4, 0.6))
	var got: Variant = mat.get("sky_top_color")
	check(got is Color, "get 返回 Color（实际 %s）" % str(got))
	if got is Color:
		var c := got as Color
		check(absf(c.r - 0.2) < 0.02 and absf(c.g - 0.4) < 0.02 and absf(c.b - 0.6) < 0.02,
			"set→get 往返一致（实际 %s）" % str(c))
	var sc: Variant = mat.get("sky_curve")
	check(sc != null and absf(float(sc) - float(SkyMat.DEFAULTS["sky_curve"])) < 0.01,
		"sky_curve 默认值来自着色器（实际 %s）" % str(sc))
	mat.set("sky_curve", 0.55)
	check(absf(float(mat.get("sky_curve")) - 0.55) < 0.001, "sky_curve 可写")

	# 2) 着色器参数确实跟着变（否则画面不动）
	var raw: Variant = mat.get_shader_parameter("sky_curve")
	check(raw != null and absf(float(raw) - 0.55) < 0.001, "写属性等于写 uniform（实际 %s）" % str(raw))

	# 3) 面板用 get_indexed / set_indexed，昼夜装置用 get/set，两条路都要通
	mat.set_indexed(NodePath("sky_horizon_color"), Color(0.9, 0.8, 0.7))
	var via_indexed: Variant = mat.get_indexed(NodePath("sky_horizon_color"))
	check(via_indexed is Color and absf((via_indexed as Color).r - 0.9) < 0.02,
		"set_indexed/get_indexed 可用（实际 %s）" % str(via_indexed))

	# 4) 属性列表里有这些项（检查脚本的 _has_property 靠它）
	var names := {}
	for p in mat.get_property_list():
		names[String(p.name)] = true
	for key in SkyMat.COMPAT_KEYS:
		check(names.has(key), "属性列表含 %s" % key)

	# 4b) 云/霾四项也必须桥接 —— 这是第一版漏掉的一半。
	#
	# 漏掉的后果不报错，所以必须在这里钉死：`_write_base()` 用 `set()` 把基准铺
	# 回场景（07:00–11:00 走的就是这条早退分支），云/霾四项写不进去被静默丢弃，
	# 夜里的霾色和云色一路带到第二天上午；`test_daylight_rig.gd` 用 `get()` 核对
	# 基准拿到 null，协程中断、进程挂满超时（exit 124）。
	for key in SkyMat.EXTRA_KEYS:
		check(names.has(key), "属性列表含云/霾项 %s" % key)
		var v: Variant = mat.get(key)
		check(v != null, "get(%s) 不返回 null（实际 %s）" % [key, str(v)])

	# 4c) 桥接表必须与 DaylightRig.SKY_EXTRA_KEYS 对齐。漂移的写法是「改了装置
	# 忘了改适配层」或反过来 —— 两边都不报错，只有这一条能发现。
	var rig_keys: Array = DaylightRig.SKY_EXTRA_KEYS
	for key in rig_keys:
		check(SkyMat.EXTRA_KEYS.has(String(key)),
			"DaylightRig.SKY_EXTRA_KEYS 的 %s 在适配层 EXTRA_KEYS 里" % key)
	for key in SkyMat.EXTRA_KEYS:
		check(rig_keys.has(key),
			"适配层 EXTRA_KEYS 的 %s 在 DaylightRig.SKY_EXTRA_KEYS 里" % key)

	# 4d) 云/霾四项写进去之后，着色器 uniform 真的跟着变。
	mat.set("haze_color", Color(0.5, 0.6, 0.7))
	var raw_haze: Variant = mat.get_shader_parameter("haze_color")
	check(raw_haze is Color and absf((raw_haze as Color).r - 0.5) < 0.02,
		"写 haze_color 属性等于写 uniform（实际 %s）" % str(raw_haze))
	mat.set("haze_strength", 0.31)
	check(absf(float(mat.get_shader_parameter("haze_strength")) - 0.31) < 0.001,
		"写 haze_strength 属性等于写 uniform")

	# 5) 不认识的属性不能被 _get 吞掉（返回 null 即交给父类）
	check(mat.get("shader") != null, "非兼容属性仍走父类（shader 读得到）")

	# 6) 保存往返：写成 .tres 再读回来，七项还在
	var tmp := "user://_sky_adapter_probe.tres"
	var err := ResourceSaver.save(mat, tmp)
	check(err == OK, "ResourceSaver 写入成功（%s）" % error_string(err))
	var back := load(tmp) as ShaderMaterial
	check(back != null, "回读成功")
	if back != null:
		var t: Variant = back.get_shader_parameter("sky_top_color")
		check(t != null, "回读后 sky_top_color 有值（实际 %s）" % str(t))
		var s: Variant = back.get_shader_parameter("sky_curve")
		check(s != null and absf(float(s) - 0.55) < 0.001, "回读后 sky_curve 保住（实际 %s）" % str(s))
		# 回读出来的如果是普通 ShaderMaterial，_get 就没有了 —— 这正是要防的。
		var is_adapter := back is SkyMat
		print("[sky-adapter] 回读类型=", back.get_class(), " 是否适配层=", is_adapter)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))

	print("[sky-adapter] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
