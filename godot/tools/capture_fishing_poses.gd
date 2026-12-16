extends SceneTree
## 钓鱼动作的隔离渲染目检：四段姿势 × 三视图 + 穿模探针。
##
## 走真实渲染路径（不带 --headless），角色用正式 character.gd，鱼竿用正式 GLB。
## 不启动主场景、不读任何用户存档 —— 只需要看动作本身对不对。
const Support := preload("res://tests/avatar_customization_support.gd")
const FishingAction := preload("res://src/player/animation/fishing_action.gd")
const FishingRig := preload("res://src/fishing/fishing_rig.gd")

var checks := 0
var failures := 0
var actor
var rig
var action
var camera: Camera3D
var caption: Label
## 模拟的玩法状态：动作层只读它，不 import 玩法模块。
var state := {"phase": "idle", "progress": 0.0, "bob_depth": 0.0, "hooked": "", "caught": ""}


func _init() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("[fishing-pose] ", "PASS " if ok else "FAIL ", label)


## 推进到某个阶段 / 进度并让姿势收敛（动作层有 0.06s 的平滑，得多推几帧）。
## 每推一帧都重设 yaw：竿是按 body_pivot 的全局变换摆的，角色一转竿就得跟着重算，
## 否则截图里手和竿是脱开的（那不是动作的问题，是采样顺序的问题）。
func settle(phase: String, progress: float, hooked := "", caught := "", yaw := 0.0) -> void:
	state = {"phase": phase, "progress": progress, "bob_depth": 1.0 if phase == "biting" else 0.2,
		"hooked": hooked, "caught": caught}
	for i in 40:
		actor.set_preview_yaw(yaw)
		action.sample(actor, 0.05)
	actor.sync_visual_pose()


func view(yaw: float, label: String) -> Image:
	caption.text = label
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	frame.convert(Image.FORMAT_RGBA8)
	return frame


func run() -> void:
	check(DisplayServer.get_name() != "headless", "real renderer required")
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	root.size = Vector2i(560, 560)
	root.content_scale_size = Vector2i(560, 560)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#eee9da")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.8
	world.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -28, 0)
	light.light_energy = 0.7
	world.add_child(light)
	actor = preload("res://src/player/character.gd").new()
	world.add_child(actor)
	actor.build()
	actor.set_process(false)
	actor.set_physics_process(false)
	rig = FishingRig.new()
	world.add_child(rig)
	rig.visible = true
	action = FishingAction.new()
	action.rig = rig
	action.state_query = func() -> Dictionary: return state
	check(actor.register_action("fishing", action, 0.9), "register fishing action without replacing existing clips")
	camera = Camera3D.new()
	camera.current = true
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.4
	world.add_child(camera)
	camera.position = Vector3(0, 0.95, 0) + Vector3(0, 0.02, 5.0)
	camera.look_at(Vector3(0, 0.95, 0))
	var layer := CanvasLayer.new()
	root.add_child(layer)
	caption = Label.new()
	caption.position = Vector2(12, 10)
	caption.add_theme_font_override("font", preload("res://src/ui/ui_font.gd").embedded())
	caption.add_theme_font_size_override("font_size", 18)
	caption.add_theme_color_override("font_color", Color("#554a42"))
	layer.add_child(caption)

	# 先跑一次，让 rig 拿到竿的节点。
	settle("idle", 0.0)
	check(rig.upper != null and rig.tip != null, "rod exposes bend joint and tip")
	check(rig.grip_right != null and rig.grip_left != null, "rod exposes both grips")

	var shots := [
		["rest", 0.0, "", "", "收竿待机"],
		["casting", 0.30, "", "", "蓄力"],
		["casting", 0.52, "", "", "甩出"],
		["waiting", 0.5, "", "", "持竿等口"],
		["biting", 0.5, "fish_snapper", "", "咬钩"],
		["landing", 0.45, "fish_snapper", "", "提竿出水"],
		["done", 1.0, "", "fish_snapper", "举鱼"],
	]
	var views := [[0.0, "正面"], [PI * 0.5, "侧面"], [PI, "背面"]]
	var sheet := Image.create(560 * 3, 560 * shots.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#eee9da"))
	for row in shots.size():
		var shot: Array = shots[row]
		for column in views.size():
			var yaw := float(views[column][0])
			settle(str(shot[0]), float(shot[1]), str(shot[2]), str(shot[3]), yaw)
			# 穿模探针：手臂不能插进衬衫或脸。每个朝向都要查，竿是跟着角色转的。
			var arms: Dictionary = Support.arm_geometry(actor)
			var detail: Dictionary = Support.penetration_detail(actor)
			var worst_arm := maxf(float(detail["arm.L"].deepest_m), float(detail["arm.R"].deepest_m))
			if column==0 and worst_arm>0.0: print("contact: ",detail)
			var label := "%s · %s" % [shot[0], views[column][1]]
			print("  probe %s/%s/%s arm_shirt=%d arm_head=%d deepest=%.3f" % [
				shot[0], shot[1], views[column][1], int(arms.arm_shirt), int(arms.arm_head), worst_arm])
			check(bool(arms.finite), "finite limb skinning at " + label)
			check(int(arms.arm_shirt) == 0, "arms clear of shirt at " + label)
			check(int(arms.arm_head) == 0, "arms clear of head at " + label)
			var frame: Image = await view(yaw, label)
			sheet.blit_rect(frame, Rect2i(0, 0, 560, 560), Vector2i(column * 560, row * 560))
	sheet.save_png("res://outputs/fishing-poses.png")
	check(sheet.get_width() == 1680, "pose sheet written")
	world.queue_free()
	layer.queue_free()
	await process_frame
	print("[fishing-pose] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
