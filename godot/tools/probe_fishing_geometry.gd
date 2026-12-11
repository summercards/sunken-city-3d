extends SceneTree
## 钓鱼姿势的数值诊断：打印握点 / 竿身采样点相对身体的位置，找出穿模的具体原因。
const Support := preload("res://tests/avatar_customization_support.gd")
const FishingAction := preload("res://src/player/animation/fishing_action.gd")
const FishingRig := preload("res://src/fishing/fishing_rig.gd")

var actor
var rig
var action
var state := {"phase": "idle", "progress": 0.0, "bob_depth": 0.0, "hooked": "", "caught": ""}


func _init() -> void:
	call_deferred("run")


func settle(phase: String, progress: float, hooked := "", caught := "") -> void:
	state = {"phase": phase, "progress": progress, "bob_depth": 1.0 if phase == "biting" else 0.2,
		"hooked": hooked, "caught": caught}
	for i in 40:
		action.sample(actor, 0.05)
	actor.sync_visual_pose()


func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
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
	actor.register_action("fishing", action, 0.9)
	settle("idle", 0.0)

	var shirt: MeshInstance3D = actor.body_pivot.get_node("AvatarBody/Shirt")
	var solid := Support.shirt_solid(shirt, actor.body_pivot)
	var face: MeshInstance3D = actor.head_pivot.get_node("AvatarHead/Face")
	print("shirt bounds=", solid.bounds, " head_face_local_bounds=", face.get_aabb())
	print("shoulderL=", actor.avatar_shoulder(-1), " shoulderR=", actor.avatar_shoulder(1))
	print("hip_y=", actor._avatar_factors.hip_y, " arm_length=", actor._avatar_factors.arm_length)
	var reach := (0.172 + 0.177375) * 1.5 * float(actor._avatar_factors.arm_length)
	print("arm reach=", reach)

	for id in ["rest", "back", "out", "hold", "bite", "strike", "show"]:
		var pose: Dictionary = FishingAction.POSES[id]
		var xf: Transform3D = action._rod_transform(actor, pose)
		var line := "%-7s at=%s dir=%s" % [id, str(xf.origin.snapped(Vector3.ONE * 0.001)), str(xf.basis.y.snapped(Vector3.ONE * 0.001))]
		# 竿身沿线采样，看哪一段进了衬衫 / 头。
		var worst_shirt := 0.0
		var worst_head := 0.0
		var where_shirt := Vector3.ZERO
		var where_head := Vector3.ZERO
		for i in 40:
			var s := 0.02 + float(i) / 39.0 * 1.85
			var p := xf * Vector3(0, s, 0)
			var d := Support.shirt_depth(p, solid)
			if d > worst_shirt:
				worst_shirt = d
				where_shirt = p
			# 头骨真实半径按 body 空间判（Support.RADII × SCALE）；脸网格是局部单位球，
			# 拿局部坐标比 1.06 会把头放大一圈，报出一堆假阳性。
			var head_center: Vector3 = actor.head_pivot.position
			var k := 1.5
			var q := Vector3((p.x - head_center.x) / (Support.RADII.x * k),
				(p.y - head_center.y) / (Support.RADII.y * k),
				(p.z - head_center.z) / (Support.RADII.z * k))
			if q.length() < 1.06:
				worst_head = maxf(worst_head, (1.06 - q.length()) * Support.RADII.y * k)
				where_head = p
		line += " | rod_in_shirt=%.3f@%s rod_in_head=%s" % [worst_shirt, str(where_shirt.snapped(Vector3.ONE * 0.001)), str(where_head.snapped(Vector3.ONE * 0.001))]
		print(line)
		# 实际解出来的手腕位置 vs 目标握点。
		settle({"rest": "idle", "back": "casting", "out": "casting", "hold": "waiting", "bite": "biting",
			"strike": "landing", "show": "done"}[id], {"rest": 0.0, "back": 0.30, "out": 0.52, "hold": 0.5,
			"bite": 0.5, "strike": 0.45, "show": 1.0}[id], "fish_snapper" if id in ["bite", "strike"] else "",
			"fish_snapper" if id == "show" else "")
		var target_r: Vector3 = actor.body_pivot.to_local(rig.grip_target_right())
		var target_l: Vector3 = actor.body_pivot.to_local(rig.grip_target_left())
		var wrist_r: Vector3 = actor.body_pivot.to_local(actor.right_elbow.get_node("Hand").global_position)
		var wrist_l: Vector3 = actor.body_pivot.to_local(actor.left_elbow.get_node("Hand").global_position)
		print("        targetR=%s wristR=%s gap=%.3f | targetL=%s wristL=%s gap=%.3f" % [
			str(target_r.snapped(Vector3.ONE * 0.001)), str(wrist_r.snapped(Vector3.ONE * 0.001)),
			target_r.distance_to(wrist_r),
			str(target_l.snapped(Vector3.ONE * 0.001)), str(wrist_l.snapped(Vector3.ONE * 0.001)),
			target_l.distance_to(wrist_l)])
		var detail: Dictionary = Support.penetration_detail(actor)
		print("        arm.L deepest=%.3f at=%s | arm.R deepest=%.3f at=%s" % [
			float(detail["arm.L"].deepest_m), detail["arm.L"].point_body,
			float(detail["arm.R"].deepest_m), detail["arm.R"].point_body])
	quit(0)
