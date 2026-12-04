extends SceneTree
## coffehouse 摆进主场景后的**实际场景截图验证**（godot-model-asset-import-standard 要求）。
##
## 全部对着正式 main.tscn 的真实摆位 (95, 1.12, 60) 拍，不新建展示场景、不挪实例。
## 拍之前钉到 12 点整：读档时刻若在半夜，整张图只有月光，几何对不对根本看不清。
##
## 视角约定：Blender 的 -Y（参考图观察侧 / 正面）→ Godot 的 +Z。
## 泊位踏台在局部 z=3.11，也就是 +Z 侧 —— 正面同时是登船侧。
##
##   --script res://tools/capture_coffehouse.gd -- --skip-title --nosave
##
## 两个参数都不能少：
##   --skip-title  标题屏（StartScreen，CanvasLayer layer=100）不是场景里的节点，而是
##                 main.gd:477 在 _ready 里动态 new 的，只在不带 --skip-title / --capture
##                 时才建。不传它，SEA 大字和「开始游戏」会压在画面上。
##   --nosave      存档里角色是在卧室里的。跳过标题屏后读档会走
##                 main.gd:3744 → room_controller.resync_inside() → _hide_outdoor()，
##                 把 World/SeaStructures 整个容器藏掉（11 个设施全部 in_tree=false）。
##                 这是正确的游戏逻辑（人在屋里当然看不见屋外），不是 bug ——
##                 但拍照必须看室外，所以不读档、走全新开局。

const OUT_DIR := "res://outputs/coffehouse"

var main: Node
var checks := 0
var errors := 0


func _init() -> void:
	call_deferred("run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	print(("  OK   " if ok else "  FAIL ") + label)
	if not ok:
		errors += 1


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.get_width() > 0, "抓到图 %s（%dx%d）" % [tag, image.get_width(), image.get_height()])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var path := "%s/%s.png" % [OUT_DIR, tag]
	image.save_png(path)
	print("  -> ", path)


func _frame(eye: Vector3, target: Vector3, fov: float) -> void:
	var cam: Camera3D = main.cam as Camera3D
	cam.fov = fov
	cam.global_position = eye
	cam.look_at(target, Vector3.UP)
	for i in 8:
		await process_frame


func run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main._autosave_on = false
	main.set_process(false)
	main.set_physics_process(false)
	main.cam.set_process(false)
	main.cam.suspend_follow()
	if main.get("world_clock") != null:
		main.world_clock.paused = true
	for i in 40:
		await process_frame
	# 保险：万一参数没生效（StartScreen 仍被建出来），直接把它隐藏。
	for node in main.find_children("*", "CanvasLayer", true, false):
		if node.name == "StartScreen":
			node.hide()
			node.process_mode = Node.PROCESS_MODE_DISABLED
	_check(not main.get("_title_active"), "标题屏未启动（--skip-title 生效）")
	var structures := main.get_node("World/SeaStructures") as Node3D
	_check(structures.visible, "World/SeaStructures 容器可见（角色不在卧室里）")

	print("=== 准备 ===")
	var before := -1.0
	if main.get("world_clock") != null:
		before = float(main.world_clock.query().get("hour", -1.0))
		print("  存档时刻 %.1f 点 → 钉到 12.0 点" % before)
		main.world_clock.seconds = 12.0 * 3600.0
		if main.get("daylight_rig") != null:
			main.daylight_rig.set_preview(12.0)
		for i in 8:
			await process_frame
	if main.get("hud") != null:
		main.hud.visible = false

	var site: Node3D = main.get_node("World/SeaStructures/coffehouse")
	_check(site != null, "World/SeaStructures/coffehouse 存在")
	_check(site.is_visible_in_tree(), "在默认最小范围下可见（未被 _apply_play_scope 隐藏）")
	var origin: Vector3 = site.global_position
	print("  世界位 = (%.2f, %.2f, %.2f)" % [origin.x, origin.y, origin.z])
	_check(absf(origin.y - 1.12) < 0.01, "Y = 水面 1.12（局部原点 y=0 即水面）")

	var hub := origin + Vector3(0.0, 1.6, 0.0)
	var views := [
		# 远景 3/4 俯视：看整栋在水里的体量与水面高度对不对。
		{"tag": "01_overview", "eye": hub + Vector3(-13.0, 9.0, 15.0), "target": hub, "fov": 50.0},
		# 正面平视（+Z 侧 = 参考图观察侧 = 登船侧）。
		{"tag": "02_front", "eye": hub + Vector3(0.0, 1.4, 15.0), "target": hub, "fov": 48.0},
		# 斜近景：吧台 / 顶棚 / 卧室舱。
		{"tag": "03_bar_close", "eye": hub + Vector3(-6.5, 2.4, 7.5), "target": hub + Vector3(-0.8, 0.6, 0.0), "fov": 52.0},
		# 登船侧：踏台 / 斜坡 / 泊位。
		{"tag": "04_berth", "eye": hub + Vector3(4.5, 2.6, 10.5), "target": hub + Vector3(1.35, -0.6, 2.6), "fov": 50.0},
		# 屋顶咖啡园俯视。
		{"tag": "05_roof_garden", "eye": hub + Vector3(-5.0, 8.5, 6.5), "target": hub + Vector3(0.6, 2.4, -0.4), "fov": 46.0},
		# 船尾侧（+X）看排水管与船尾。
		{"tag": "06_stern", "eye": hub + Vector3(13.0, 3.0, 6.0), "target": hub + Vector3(1.0, 0.8, 0.0), "fov": 50.0},
	]
	for v: Dictionary in views:
		print("=== %s ===" % v["tag"])
		_frame(v["eye"], v["target"], float(v["fov"]))
		await _shot(str(v["tag"]))

	print("[capture-cfh] checks=%d errors=%d" % [checks, errors])
	quit(0 if errors == 0 else 1)
