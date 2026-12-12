extends SceneTree
## 一次性探针：用完即删。**不要删** —— 结论要写进 build_fish_paths.gd 的注释。
##
## 用途：对**正式场景里已经生成的路线**逐群量成群度与跨群间距，
## 找出「最松的那一群」并给出安全半径。
##
## ⚠️ 为什么不能只靠 `_probe_fish_scatter.gd` 的参数窗口：
##   那个探针扫的是「8 群 × 8 条、三个种子」的合成场景。正式场景是 16–24 群、
##   路线各不同，随机序列一变，最松的那一群就会出界（实测 SunsetShoal 群0 = 3.5 体长、
##   RoseCloud 群6 = 3.4 体长，都是 3.0 判据之外）。**参数窗口是必要条件，不是充分条件。**
##
## 本探针直接在正式场景上按半径重扫，读出每条路线「多大的半径仍能让**全部群**满足
## 成群度判据」—— 正式场景的实测值，不是合成场景的外推。

const PATH := "res://scenes/underwater/sunroom_region.tscn"
const FREEZE_TIME := 3.7
const MAX_NN_RATIO := 3.0
## 只扫第四轮改过的那几条（浅层散兵层）。
const ROUTES: Array[String] = [
	"SunsetShoal", "RoseCloud", "LemonDart", "ChromisCloud", "SilverRush",
	# ⚠️ 第六轮（2026-12-11）新增：街道路线的 `school_size` 从 10–16 降到 6，
	# 群规模减半后**原半径会让球里太稀** —— TetraLane（体长 0.16 m、半径 0.60 m）
	# 实测群内最近邻 3.6 体长，`_probe_fish_schools_density.gd` 报红（判据 < 3.0）。
	# 半径必须跟着群规模一起重扫，不能沿用旧值。
	"MainStreet", "LowerStreet", "CrossStreet", "TetraLane", "GobyShallows", "AngelfishCourt",
]
## 半径由大到小扫：第一个让**全部群**都满足判据的就是安全半径。
## ⚠️ 第六轮向下补了 0.45–0.30：街道路线的小鱼（体长 0.16–0.26 m）6 条一群时
## 安全半径会落到 0.50 以下，原列表最小只到 0.50 会扫不出值。
const RADII: Array[float] = [
	1.30, 1.15, 1.00, 0.90, 0.80, 0.70, 0.60, 0.50, 0.45, 0.40, 0.35, 0.30,
]


func _init() -> void:
	call_deferred("run")


## 一条路线在给定半径下「最差那一群的平均最近邻（体长倍数）」与「跨群最小间距（体长）」。
func _measure(emitter: Node, radius: float) -> Vector2:
	emitter.set("school_radius", radius)
	var transforms: Array[Transform3D] = emitter.call("agent_transforms", FREEZE_TIME)
	var schools: PackedInt32Array = emitter.call("agent_schools")
	var agents: Array = emitter.get("_agents")
	var species: Dictionary = preload("res://src/diving/fish_species.gd").get_species(
		String(emitter.get("species")))
	var body_length := float(species["length"])

	var members := {}
	var points := PackedVector3Array()
	var school_of := PackedInt32Array()
	for i in mini(transforms.size(), schools.size()):
		if float(emitter.call("_fade", agents[i], FREEZE_TIME)) <= 0.0:
			continue
		var world: Vector3 = emitter.global_transform * transforms[i].origin
		points.append(world)
		school_of.append(schools[i])
		if not members.has(schools[i]):
			members[schools[i]] = []
		(members[schools[i]] as Array).append(world)

	var worst_nn := 0.0
	for key in members:
		var group: Array = members[key]
		if group.size() < 2:
			continue
		var nn_sum := 0.0
		for i in group.size():
			var best := INF
			for j in group.size():
				if i == j:
					continue
				best = minf(best, (group[i] as Vector3).distance_to(group[j]))
			nn_sum += best
		worst_nn = maxf(worst_nn, nn_sum / float(group.size()) / body_length)

	var cross := INF
	for i in points.size():
		for j in points.size():
			if school_of[i] == school_of[j]:
				continue
			cross = minf(cross, points[i].distance_to(points[j]))
	if cross == INF:
		cross = 0.0
	return Vector2(worst_nn, cross / body_length)


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 8:
		await physics_frame
	var paths := scene.get_node("FishPaths")

	print("[safe] 正式场景实测：全部群满足「群内平均最近邻 < %.1f 体长」的最大半径" % MAX_NN_RATIO)
	print("[safe] 群间 = 不同群两条鱼的最小距离（体长倍数）")
	for route_name in ROUTES:
		var route := paths.get_node_or_null(route_name)
		if route == null:
			print("[safe] %s 不存在" % route_name)
			continue
		var emitter: Node = route.get_node("Emitter")
		var declared := float(emitter.get("school_radius"))
		var line := ""
		var safe := -1.0
		for radius in RADII:
			var result := _measure(emitter, radius)
			var ok := result.x < MAX_NN_RATIO
			line += "  r%.2f:%.2f%s" % [radius, result.x, "✓" if ok else "✗"]
			if ok and safe < 0.0:
				safe = radius
		print("[safe] %-14s 现值 r%.2f  安全半径 %s  | %s" % [
			route_name, declared, ("r%.2f" % safe) if safe > 0.0 else "无", line])
		emitter.set("school_radius", declared)
	quit(0)
