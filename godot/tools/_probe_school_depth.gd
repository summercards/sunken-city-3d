extends SceneTree
## 一次性探针：按每个钓点**真实预锁的鱼种与体长**算出群外沿，
## 在真实碰撞体上验「下沉 3–5 m 不会穿进建筑 / 栈桥 / 海床」。
##
## 为什么不能用固定环带半径：群外沿是按体长反推的（fish_school_visual._layout），
## 4 cm 的海蝴蝶外沿只有 2.44 m，480 cm 的鲸鲨有 6.29 m。固定 7 m 环带对小鱼是
## 过度保守、对大鱼才是必要的 —— 两边都不对。这里逐个钓点按自己的体长算。
##
## 验两件事：
##   1. 群外沿圆盘内、从浪面到「最深那条鱼的最低点」之间没有任何碰撞体；
##   2. 实际建出来的 offsets 外沿不超过 _layout 算出来的上限（否则第 1 条白验）。
const FishVisual = preload("res://src/pickups/fish_school_visual.gd")

## school_offsets 的抖动上限（`rng.randf_range(0.80, 1.16)` 的上界）。
const OFFSET_JITTER_MAX := 1.16


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var world: World3D = main.get_world_3d()
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	var props = main.props
	print("schools=", props.schools.size())
	var hits := 0
	var worst_outer := 0.0
	var worst_actual := 0.0
	for s in props.schools:
		var b: Vector3 = s.base
		var species := str(s.get("species", ""))
		var length_cm := float(s.get("length_cm", 0.0))
		var root: Node3D = s.root
		var group_size: float = root._size_for(species, length_cm)
		var layout: Dictionary = root._layout(group_size)
		var spread: float = layout["spread"]
		var orbit: float = layout["orbit"]
		var min_gap: float = layout["min_gap"]
		var outer := spread * OFFSET_JITTER_MAX + orbit
		# 实际建出来的外沿（offsets 是 build() 真跑出来的，不是推算的）。
		var actual := 0.0
		var actual_gap := INF
		for i in root.offsets.size():
			var o: Vector3 = root.offsets[i]
			actual = maxf(actual, Vector2(o.x, o.z).length())
			for j in range(i + 1, root.offsets.size()):
				var o2: Vector3 = root.offsets[j]
				actual_gap = minf(actual_gap, Vector2(o.x - o2.x, o.z - o2.z).length())
		actual += orbit
		worst_outer = maxf(worst_outer, outer)
		worst_actual = maxf(worst_actual, actual)
		# 最深那条鱼的最低点：沉深上限 + 鱼身全高（体长 × 背腹比 0.4235）。
		var body_len := group_size * FishVisual.FISH_JITTER_MAX * FishVisual.MODEL_LENGTH_REF
		var deepest := FishVisual.SUBMERGE_MAX + body_len * 0.4235
		var local_hits := 0
		var report := ""
		# 圆盘：按外沿的 25% / 50% / 75% / 100% 四圈，每个高度从浪面打到 deepest。
		for ring_k: float in [0.25, 0.50, 0.75, 1.0]:
			var ring_r := outer * ring_k
			for ang: int in 24:
				var off := Vector3(cos(ang * TAU / 24.0) * ring_r, 0.0, sin(ang * TAU / 24.0) * ring_r)
				var q := PhysicsRayQueryParameters3D.create(
					Vector3(b.x + off.x, b.y, b.z + off.z),
					Vector3(b.x + off.x, b.y - deepest - 0.2, b.z + off.z))
				var hit: Dictionary = space.intersect_ray(q)
				if not hit.is_empty():
					local_hits += 1
					var col: Object = hit["collider"]
					var node := col as Node
					report += "\n    HIT ring=%.2f ang=%d pos=%s path=%s" % [
						ring_r, ang, str(hit["position"]), str(node.get_path()) if node != null else "?"]
		hits += local_hits
		print("school@%.1f,%.1f species=%s len=%.0fcm -> body=%.2f orbit=%.2f gap=%.2f spread=%.2f 外沿上限=%.2f 实测外沿=%.2f 实测最小间距=%.2f 最深=%.2f 命中=%d%s" % [
			b.x, b.z, species, length_cm, body_len, orbit, min_gap, spread, outer, actual, actual_gap, deepest, local_hits, report])
	print("=== 汇总：外沿上限最大 %.2f m，实测外沿最大 %.2f m，总命中 %d ===" % [worst_outer, worst_actual, hits])
	main.queue_free()
	await process_frame
	await process_frame
	quit(0)
