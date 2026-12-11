extends SceneTree
## 扫「单群规模的可行半径窗口」：一个群到底能放多少条鱼。
##
## 用户要「有一部分是非常多的那种」大群。发射器的间距约束是**拒绝采样**：
## `school_radius` 太小而 `school_size` 太大时，`SPACING_ATTEMPTS` 次候选全被挡住，
## 发射器取「分离余量最大」的那个并标记 `school_overlaps > 0` —— 那就是穿插。
##
## ⚠️ 但半径不是「越小越好」：**成群度**判据（`_probe_fish_schools_density.gd`）要求
## 群内**平均**最近邻 < 3 个体长，半径太大群就散了。所以可行的是一个**窗口**：
##   · 下界 = SAT 间距判据能全部满足的最小半径（`school_overlaps == 0`）
##   · 上界 = 平均最近邻还 < 3 体长的最大半径
## 两侧必须一起扫 —— 只扫下界会做出「不穿插但散成一片」的大群，那不是鱼群。
##
## 半径下界随**体长与体型**剧烈变化（实测）：0.13 m 的柠檬灯鱼 80 条只要 0.45 m，
## 1.16 m 的银鲹王 4.4 m 也只放得下 24 条 —— 结大群的是小鱼，这正合真实生态。
##
## 用法：Godot --headless --path godot --script res://tools/_probe_school_capacity.gd

const EMITTER := "res://src/diving/fish_path_emitter.gd"
const SpeciesLib = preload("res://src/diving/fish_species.gd")

## 待测鱼种：**全部 17 种**。
## ⚠️ 不能拿邻近体长外推 —— 同体长档里高身鱼（蝶鱼 shape.y 1.28）的背腹半长
## 比标准鱼大 28%、修长鱼（梭鱼 shape 0.52/0.50）小一半，容量差很多。
const SPECIES_IDS: Array[String] = [
	"lemon_tetra", "rose_sprite", "azure_goby", "sunset_butterfly", "gold_anthias",
	"mint_chromis", "clown_reef", "violet_anthias", "amber_damselfish", "ocean_angelfish",
	"silver_fusilier", "emerald_wrasse", "blue_tang", "crimson_snapper", "jade_trevally",
	"midnight_barracuda", "silver_kingfish",
]
## 待测单群规模。用户要「非常多的那种」—— 现有最大是 SunsetShoal 的 18 条。
const SIZES: Array[int] = [40, 80, 120]
## 待测群内拉伸。> 1 时群沿行进方向拉成长流（横向 / 竖向不变），
## 窄巷里放不下球形大群，但放得下一条长流。
const STRETCHES: Array[float] = [1.0, 2.5]
## 半径由小到大扫：第一个让 SAT 全部满足的就是下界。
const RADII: Array[float] = [0.3, 0.45, 0.6, 0.8, 1.0, 1.3, 1.6, 2.0, 2.6, 3.4, 4.4]
## 三个种子都要满足 —— 发射器的采样是随机的，单个种子过不代表参数稳。
const SEEDS: Array[int] = [9001, 9002, 9003]
## 成群度上限（体长倍数），与 `_probe_fish_schools_density.gd` 同判据。
const MAX_NN_RATIO := 3.0
## 与 `_probe_fish_schools_density.gd` 同口径的冻结时刻（含游走与群心漂移）。
const FREEZE_TIME := 3.7

var _path: Path3D


func _init() -> void:
	call_deferred("run")


## 一条 400 m 的水平直线：群心沿它散开，路径长度远大于 spread_length，
## 所以不同群之间不会互相挤占 —— 唯一的变量是单群规模与半径。
func _make_path() -> Path3D:
	var path := Path3D.new()
	var curve := Curve3D.new()
	curve.add_point(Vector3(-200.0, 0.0, 0.0), Vector3.ZERO, Vector3(50.0, 0.0, 0.0))
	curve.add_point(Vector3(200.0, 0.0, 0.0), Vector3(-50.0, 0.0, 0.0), Vector3.ZERO)
	curve.bake_interval = 0.5
	path.curve = curve
	return path


## 建一个单群发射器并返回 `[school_overlaps, 平均最近邻体长倍数]`。
func _measure(script: Script, species_id: String, size: int, radius: float, stretch: float, seed_value: int) -> Vector2:
	var emitter := Node3D.new()
	emitter.set_script(script)
	_path.add_child(emitter)
	emitter.set("species", species_id)
	# 单群：count == school_size，路径包络给足，只测「一个群里能放多少」。
	emitter.set("count", size)
	emitter.set("school_size", size)
	emitter.set("school_radius", radius)
	emitter.set("school_stretch", stretch)
	emitter.set("spread_width", radius + 1.0)
	emitter.set("spread_height", radius * 0.6 + 0.5)
	emitter.set("spread_length", radius * stretch + 1.0)
	emitter.set("speed", 0.5)
	emitter.set("seed_value", seed_value)
	emitter.set("school_spacing", 1.4)
	emitter.set("size_jitter", 0.12)
	emitter.call("_ensure_built")
	var stats: Dictionary = emitter.call("statistics")
	var overlaps := int(stats["school_overlaps"])

	# 平均最近邻（与 _probe_fish_schools_density.gd 同式：每条鱼到自己最近同伴的距离的均值）。
	var transforms: Array[Transform3D] = emitter.call("agent_transforms", FREEZE_TIME)
	var points := PackedVector3Array()
	for xform in transforms:
		points.append(xform.origin)
	var nn_sum := 0.0
	for i in points.size():
		var best := INF
		for j in points.size():
			if i == j:
				continue
			best = minf(best, points[i].distance_to(points[j]))
		nn_sum += best
	var length := float(SpeciesLib.get_species(species_id)["length"])
	var ratio := nn_sum / float(maxi(points.size(), 1)) / length

	_path.remove_child(emitter)
	emitter.free()
	return Vector2(float(overlaps), ratio)


func run() -> void:
	var script := load(EMITTER) as Script
	_path = _make_path()
	root.add_child(_path)

	print("[cap] 可行半径窗口 = SAT 下界（overlaps==0）到成群度上界（平均最近邻 < %.1f 体长）" % MAX_NN_RATIO)
	print("[cap] 种子 %s 全部满足才算；半径档 %s" % [str(SEEDS), str(RADII)])
	print("[cap] 「✓」= 该规模可行，数字 = 最小可行半径与该半径下的平均最近邻体长倍数")
	for stretch in STRETCHES:
		print("")
		print("[cap] ===== 群内拉伸 ×%.1f =====" % stretch)
		print("[cap] %-18s %5s %5s | %s" % ["鱼种", "体长", "体型", "规模 →  40            80            120"])
		for species_id in SPECIES_IDS:
			var length := float(SpeciesLib.get_species(species_id)["length"])
			var shape := SpeciesLib.body_shape(species_id)
			var row := ""
			for size in SIZES:
				var found := ""
				for radius in RADII:
					var ok := true
					var ratio := 0.0
					for seed_value in SEEDS:
						var result := _measure(script, species_id, size, radius, stretch, seed_value)
						if result.x > 0.0:
							ok = false
							break
						ratio = maxf(ratio, result.y)
					if not ok:
						continue
					# SAT 过了但群已经散了 —— 记下来但不可行，继续往上找也只会更散。
					if ratio >= MAX_NN_RATIO:
						found = "散(%.1f体长@%.2f)" % [ratio, radius]
						break
					found = "✓%.2f/%.1f" % [radius, ratio]
					break
				row += "  %-13s" % (found if found != "" else "✗放不下")
			print("[cap] %-18s %5.2f %5.2f | %s" % [species_id, length, shape.y, row])
	quit(0)
