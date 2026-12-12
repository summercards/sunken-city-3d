extends SceneTree
## 一次性探针：用完即删。**不要删** —— 结论要写进 build_fish_paths.gd 的注释。
##
## 用途：验证「散兵层」拓扑的可行参数窗口。
##
## 用户 2026-12-11：「鱼群的感受也要跟图片中一样。多，然后范围大，并且交错，
## 不会现在这么密度高。」（参考图 C：上百条小鱼极度松散地散布在整个水体里，
## 不抱团、不成球，前后层叠交错。）
##
## ⚠️ 参考图要的是**另一种拓扑**，不是把现有鱼群调稀：
##   · 把 `school_radius` 调大去「降密度」→ 群内最近邻超 3 体长 → 成群判据红，
##     而且实拍读成「零散几条鱼」而不是鱼群（这正是上一轮踩过的坑）。
##   · 正确做法：**群内保持紧凑**（保住成群判据与真实生态），
##     靠**群数大增 + 群间拉开**（`spread_length`）让宏观上铺满水体。
##     画面上「密度低」是**群与群之间**的密度低，不是群内的密度低。
##
## 本探针量三件事（缺一件结论就不可信）：
##   1. SAT 间距判据全部满足（`school_overlaps == 0`）—— 半径下界；
##   2. 群内平均最近邻 < 3 体长 —— 成群度上界（与 `_probe_fish_schools_density.gd` 同判据）；
##   3. **同一条路线上不同群之间的最小间距**（体长倍数）—— 群间是否真的拉开了，
##      以及会不会有跨群擦身（`_probe_fish_overlap.gd` 的跨群判据）。
##
## ⚠️ 第 3 项是本探针的新增项：现有探针只查「同群不穿插」和「跨群不穿插」，
## **没有任何一条判据管「群与群离得多远」** —— 群间过密时实拍读成「一大坨」，
## 正是用户说的「密度高」。

const EMITTER := "res://src/diving/fish_path_emitter.gd"
const SpeciesLib = preload("res://src/diving/fish_species.gd")

## 待测鱼种：只测要改成「散兵层」的那几种（浅层小鱼）。
##
## 第五轮（2026-12-11）补了中段水柱要用的两种冷色鱼：`blue_tang` / `emerald_wrasse`。
## 中段（y 13–53）不能用暖色 —— 红光在水里被吸收得最狠，暖色下到 60 m 以下会被洗成暗褐
## （见 `fish_species.gd` 的注释），所以中段散兵层只放蓝 / 绿 / 银 / 青。
const SPECIES_IDS: Array[String] = [
	"mint_chromis", "rose_sprite", "lemon_tetra", "silver_fusilier",
	"sunset_butterfly", "gold_anthias", "amber_damselfish",
	"blue_tang", "emerald_wrasse",
]
## 单群规模。散兵层的思路是「群小、群多」—— 试 4 / 6 / 8 / 12。
const SIZES: Array[int] = [4, 6, 8, 12]
## 群内拉伸。散兵层应该接近球形（1.0）—— 拉开靠群间，不靠群内。
const STRETCHES: Array[float] = [1.0, 1.5]
## 半径由小到大扫。
const RADII: Array[float] = [0.3, 0.4, 0.5, 0.6, 0.8, 1.0, 1.3]
## 群内间距（体长倍数）。1.3 = 默认；调大 = 群内更松。
const SPACINGS: Array[float] = [1.3, 1.8, 2.2]
const SEEDS: Array[int] = [9001, 9002, 9003]
const MAX_NN_RATIO := 3.0
const FREEZE_TIME := 3.7

var _path: Path3D


func _init() -> void:
	call_deferred("run")


## 一条 400 m 的水平直线（与 `_probe_school_capacity.gd` 同构）。
func _make_path() -> Path3D:
	var path := Path3D.new()
	var curve := Curve3D.new()
	curve.add_point(Vector3(-200.0, 0.0, 0.0), Vector3.ZERO, Vector3(50.0, 0.0, 0.0))
	curve.add_point(Vector3(200.0, 0.0, 0.0), Vector3(-50.0, 0.0, 0.0), Vector3.ZERO)
	curve.bake_interval = 0.5
	path.curve = curve
	return path


## 返回 [school_overlaps, 群内平均最近邻(体长), 群间最小间距(体长)]。
## 群间最小间距 = 不同群的两条鱼之间的最小距离（只看没淡出的）。
func _measure(
	script: Script, species_id: String, size: int, radius: float,
	stretch: float, spacing: float, spread_length: float, seed_value: int,
	layout: int = 0
) -> Vector3:
	var emitter := Node3D.new()
	emitter.set_script(script)
	_path.add_child(emitter)
	emitter.set("species", species_id)
	emitter.set("count", size * 8)
	emitter.set("school_size", size)
	emitter.set("school_radius", radius)
	emitter.set("school_stretch", stretch)
	emitter.set("school_spacing", spacing)
	emitter.set("school_layout", layout)
	emitter.set("spread_width", radius + 1.0)
	emitter.set("spread_height", radius * 0.6 + 0.5)
	emitter.set("spread_length", spread_length)
	emitter.set("speed", 0.5)
	emitter.set("seed_value", seed_value)
	emitter.set("size_jitter", 0.12)
	emitter.call("_ensure_built")
	var stats: Dictionary = emitter.call("statistics")
	var overlaps := int(stats["school_overlaps"])

	var transforms: Array[Transform3D] = emitter.call("agent_transforms", FREEZE_TIME)
	var schools: PackedInt32Array = emitter.call("agent_schools")
	var agents: Array = emitter.get("_agents")
	var points := PackedVector3Array()
	var school_of := PackedInt32Array()
	for i in mini(transforms.size(), schools.size()):
		if float(emitter.call("_fade", agents[i], FREEZE_TIME)) <= 0.0:
			continue
		points.append(transforms[i].origin)
		school_of.append(schools[i])

	var length := float(SpeciesLib.get_species(species_id)["length"])
	# 群内平均最近邻。
	var nn_sum := 0.0
	var nn_count := 0
	for i in points.size():
		var best := INF
		for j in points.size():
			if i == j or school_of[i] != school_of[j]:
				continue
			best = minf(best, points[i].distance_to(points[j]))
		if best < INF:
			nn_sum += best
			nn_count += 1
	var ratio := nn_sum / float(maxi(nn_count, 1)) / length

	# 群间最小间距。
	var cross := INF
	for i in points.size():
		for j in points.size():
			if school_of[i] == school_of[j]:
				continue
			cross = minf(cross, points[i].distance_to(points[j]))
	if cross == INF:
		cross = 0.0

	_path.remove_child(emitter)
	emitter.free()
	return Vector3(float(overlaps), ratio, cross / length)


func run() -> void:
	var script := load(EMITTER) as Script
	_path = _make_path()
	root.add_child(_path)

	print("[scatter] 可行窗口：SAT 下界（overlaps==0）→ 成群度上界（群内近邻 < %.1f 体长）" % MAX_NN_RATIO)
	print("[scatter] 群间 = 不同群的两条鱼的最小距离（体长倍数）—— 越大越「交错不抱团」")
	print("[scatter] 8 群 × size 条；spread_length 取 14 m（散兵层的典型值）")
	print("[scatter] ⚠️ 每格报**两端**：最小可行半径（最紧的球）与最大可行半径（最松的散布）")
	print("[scatter]    参考图 C 要的是「松散铺满、不抱团」→ 取**最大**可行半径那一端")
	for layout in [0, 1]:
		print("")
		print("[scatter] ===== 群心布局 = %s =====" % ("随机" if layout == 0 else "沿路径铺开"))
		for stretch in STRETCHES:
			for spacing in SPACINGS:
				print("")
				print("[scatter] --- 拉伸 ×%.1f  群内间距 ×%.1f ---" % [stretch, spacing])
				print("[scatter] %-18s %5s | %s" % ["鱼种", "体长", "size → 4 / 6 / 8 / 12（最小r·邻 / 最大r·邻）"])
				for species_id in SPECIES_IDS:
					var length := float(SpeciesLib.get_species(species_id)["length"])
					var row := ""
					for size in SIZES:
						var loosest := ""
						var tightest := ""
						for radius in RADII:
							var ok := true
							# ⚠️ 群间最小值要从 INF 起步 —— 初值 0 会让 minf 恒返回 0（第一版就栽在这）。
							var worst := Vector3(0.0, 0.0, INF)
							for seed_value in SEEDS:
								var result := _measure(script, species_id, size, radius,
									stretch, spacing, 14.0, seed_value, layout)
								if result.x > 0.0:
									ok = false
									break
								worst = Vector3(
									worst.x, maxf(worst.y, result.y), minf(worst.z, result.z))
							if not ok:
								# ⚠️ SAT 失败 = 半径**太小**（候选全被已放入的成员挡住）。
								# 这里**不能 break** —— 更大的半径可能放得下。
								# 第一版把「SAT 失败」和「成群度超界」写进同一个 break，
								# 于是 0.38–0.42 m 的鱼在最小半径 r0.30 上失败后直接跳出，
								# 整行报 ✗，而它们的可行窗口其实在更大的半径上
								# （反证：正式场景 SilverRush r1.00 实测 1.2–2.2 体长通过）。
								continue
							if worst.y >= MAX_NN_RATIO:
								# 成群度超界 = 半径**太大**。近邻随半径单调增，
								# 再往上只会更散，可以停。
								break
							var cell := "r%.2f·%.1f" % [radius, worst.y]
							if tightest == "":
								tightest = cell
							loosest = cell
						row += "  %-24s" % (
							"%s / %s" % [tightest, loosest] if tightest != "" else "✗")
					print("[scatter] %-18s %5.2f | %s" % [species_id, length, row])
	quit(0)
