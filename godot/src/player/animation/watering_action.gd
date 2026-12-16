extends RefCounted
## 提起、倾倒、平扫、收手。手柄跟随登记者的手掌，水滴只读本次成功操作的土面。
const Held = preload("res://src/keepsakes/keepsake_body.gd")
# v001 壶嘴在模型 +X；make_held 已把 HoldAnchor 对到原点。
const SPOUT := Vector3(0.47,0.055,0.0)
var tool: Node3D
var grip: Node3D
var soil: Vector3
var drops: Array[MeshInstance3D] = []

func prepare(a, target: Vector3) -> void:
	if not is_instance_valid(tool):
		var visual := Held.make_held("keepsake_watering_can")
		if visual == null:
			push_warning("无法取得浇水壶握点，保留浇水动作")
			return
		tool = Node3D.new()
		tool.name = "WateringTool"
		a.add_child(tool)
		grip = Node3D.new()
		tool.add_child(grip)
		grip.add_child(visual)
		var bead := SphereMesh.new()
		bead.radius = 0.019
		bead.height = 0.055
		bead.radial_segments = 8
		bead.rings = 4
		bead.material = a._mat(Color("#8aeaff"))
		for i in 14:
			var drop := MeshInstance3D.new()
			drop.mesh = bead
			drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tool.add_child(drop)
			drops.append(drop)
	tool.hide()
	soil = a.to_local(target) if target.is_finite() else Vector3(0,0.33,1.28)

func clear() -> void:
	if is_instance_valid(tool): tool.hide()

func _pour(a, t: float, lift: float, pour: float, sweep: float) -> void:
	if not is_instance_valid(tool): return
	tool.visible = lift > 0.01
	if not tool.visible: return
	var hand: Marker3D = a.right_elbow.get_node("Hand")
	grip.position = tool.to_local(hand.global_position)
	grip.basis = Basis(Vector3.UP, -PI * 0.5 - 0.27 * lift + 0.28 * sweep) * Basis(Vector3.BACK,-0.68 * pour)
	grip.scale = Vector3.ONE * smoothstep(0.0,0.55,lift)
	var source := grip.transform * SPOUT
	for i in drops.size():
		var bead := drops[i]
		var phase := fposmod((t-0.30)*4.5 - float(i)/drops.size(),1.0)
		var emitted := t - phase / 4.5
		bead.visible = emitted >= 0.30 and emitted < 0.66
		if not bead.visible: continue
		var aim := soil + Vector3(sin(i*2.4)*0.14 + sweep*0.32,0.01,cos(i*2.4)*0.12)
		bead.position = source.lerp(aim, phase) + Vector3.UP * 0.45 * phase * (1.0-phase)

func sample(a, delta: float) -> void:
	a._farm_action_left = maxf(0.0, a._farm_action_left-delta)
	var t: float = 1.0-a._farm_action_left/1.1
	var lift := smoothstep(0.0,0.27,t) * (1.0-smoothstep(0.73,1.0,t))
	var pour := smoothstep(0.20,0.41,t) * (1.0-smoothstep(0.65,0.82,t))
	var sweep := (smoothstep(0.30,0.69,t)-0.5) * pour
	a.body_pivot.rotation.x = 0.13*lift + 0.11*pour
	a.body_pivot.rotation.z = -0.08*pour
	a.ground_farm_stance(0.0)
	a.head_pivot.rotation.x = 0.18*lift
	a.head_pivot.rotation.y = 0.29*sweep
	a.left_arm.rotation.x = -0.69*lift
	a.left_elbow.rotation.x = -0.60*lift
	a.right_arm.rotation.x = -1.18*lift + 0.17*pour
	a.right_arm.rotation.z = float(a._avatar_factors.arm_rest) - 0.25*lift + 0.46*sweep
	a.right_elbow.rotation.x = -0.42*lift + 0.35*pour
	a.right_elbow.rotation.z = a.Morphology.REST_ELBOW_OUT + 0.39*pour
	_pour(a, t, lift, pour, sweep)
