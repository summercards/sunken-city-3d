extends SceneTree
## 测鱼群发射器的 CPU 开销：`sample()` 每帧要把**每条鱼**的变换重算一遍
## （含一次 `Curve3D.sample_baked_with_rotation`），所以开销随鱼总数线性增长。
##
## 用户要「有一部分是非常多的那种」大群 —— 扩容之前必须知道现在花多少，
## 否则做完大群才发现掉帧，就只能回退重来。
## 12-10 实测：421 条 0.88 ms/帧；扩容到 1241 条后 2.12 ms/帧（占帧预算 12.7%）。
##
## 判据：`sample()` 单次耗时换算到 60 FPS 的帧预算（16.7 ms）里占比。
## 鱼群只是场景的一部分，所以给它的预算是 **≤ 3 ms / 帧**（约 18% 帧预算）。
##
## 用法：Godot --headless --path godot --script res://tools/_probe_fish_cost.gd

const PATH := "res://scenes/underwater/sunroom_region.tscn"
const WARMUP := 20
const FRAMES := 240
## 60 FPS 下一帧的毫秒数，以及鱼群允许占的份额。
const FRAME_BUDGET_MS := 16.7
const FISH_SHARE := 0.18


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var scene: Node3D = (load(PATH) as PackedScene).instantiate()
	root.add_child(scene)
	for i in 8:
		await process_frame
	for i in 8:
		await physics_frame

	var paths := scene.get_node("FishPaths")
	var emitters: Array[Node] = []
	var total := 0
	for route in paths.get_children():
		var emitter: Node = route.get_node_or_null("Emitter")
		if emitter == null:
			continue
		emitters.append(emitter)
		total += int(emitter.get("count"))
	print("[cost] 路线 %d 条，鱼 %d 条" % [emitters.size(), total])

	for i in WARMUP:
		for emitter in emitters:
			emitter.call("sample", float(i) * 0.016)
	var begin := Time.get_ticks_usec()
	for i in FRAMES:
		var time := float(i) * 0.016
		for emitter in emitters:
			emitter.call("sample", time)
	var elapsed_usec := Time.get_ticks_usec() - begin
	var per_frame_ms := float(elapsed_usec) / float(FRAMES) / 1000.0
	var per_fish_usec := float(elapsed_usec) / float(FRAMES) / float(maxi(total, 1))
	print("[cost] sample() 单帧 %.3f ms（%d 帧平均），每条鱼 %.2f µs" % [
		per_frame_ms, FRAMES, per_fish_usec])
	print("[cost] 占 60 FPS 帧预算 %.1f%%（预算 %.1f ms）" % [
		per_frame_ms / FRAME_BUDGET_MS * 100.0, FRAME_BUDGET_MS])
	# 换算：按每条鱼的实测单价，鱼群预算（帧预算 × FISH_SHARE）能养多少条。
	var budget_usec := FRAME_BUDGET_MS * FISH_SHARE * 1000.0
	var capacity := int(budget_usec / maxf(per_fish_usec, 0.001))
	print("[cost] 按实测单价，鱼群预算 %.1f ms 可养约 %d 条鱼（现有 %d 条）" % [
		budget_usec / 1000.0, capacity, total])
	quit(0)
