extends "res://src/player/character_motor.gd"
class_name Character
## 原创圆润旅人；移动、节点动作与可替换外观独立维护。
##
## 网页版用一个 Torso/Head/四肢 pivot 组成，靠 gameplay 更新旋转；
## 这里保持同样的骨架层级，动画在 _process 里按状态驱动。

const Cloth := Color("#ed934d")
const Dark := Color("#244757")
const SkinTone := Color("#ffdbb8")
const Gold := Color("#edc064")
const Rubber := Color("#18333e")
const Hair := Color("#55372f")
const HairLight := Color("#79503a")
const Lip := Color("#bd786f")
const Dimensions = preload("res://src/avatar/avatar_dimensions.gd")
const AvatarCatalog = preload("res://src/avatar/avatar_catalog.gd")
const Morphology = preload("res://src/avatar/avatar_morphology.gd")

var body_pivot: Node3D
var head_pivot: Node3D
var left_arm: Node3D
var right_arm: Node3D
var item_socket: Marker3D
var _carrying_keepsake := false
var _keepsake_throw_left := 0.0
var left_leg: Node3D
var right_leg: Node3D
var left_elbow: Node3D
var right_elbow: Node3D
var left_knee: Node3D
var right_knee: Node3D
var hat: Node3D
var gear: Node3D
var mask: Node3D
var limb_skinning

var _avatar_visual = preload("res://src/avatar/avatar_visual.gd").new()
var _avatar_morphs := AvatarCatalog.morph_defaults()
var _avatar_factors := Morphology.factors(_avatar_morphs,AvatarCatalog.defaults())

func apply_appearance(appearance: Dictionary) -> void:
	apply_avatar({"appearance":appearance,"morphs":_avatar_morphs})

func apply_avatar(profile: Dictionary) -> void:
	_avatar_morphs=AvatarCatalog.effective_morphs(profile.get("morphs",{}))
	var appearance: Dictionary=profile.get("appearance",AvatarCatalog.defaults())
	_avatar_factors=Morphology.factors(_avatar_morphs,appearance)
	if body_pivot != null:
		_avatar_visual.apply(self,appearance,_avatar_morphs,_avatar_factors,not _diving)
		Morphology.apply(self,_avatar_factors)
		set_meta("avatar_morphs",_avatar_morphs.duplicate(true))

func avatar_shoulder(side: int) -> Vector3: return Morphology.shoulder(side,_avatar_factors)
func avatar_rest_hand(side: int) -> Vector3: return Morphology.rest_hand(side,_avatar_factors)
func avatar_portrait_scale() -> float:
	return maxf(1.0,float(_avatar_factors.head)*float(_avatar_factors.head_width)/0.95)
func avatar_arm_front_clearance() -> float:
	return (0.16+maxf(0.0,float(_avatar_factors.head)-1.0)*0.65+maxf(0.0,float(_avatar_factors.head_width)-0.95)*0.55+maxf(0.0,float(_avatar_factors.arm)-1.35)*0.12)*Dimensions.SCALE
func avatar_geometry_report() -> Dictionary:
	return {"factors":_avatar_factors.duplicate(true),"morphs":_avatar_morphs.duplicate(true),"face":_avatar_visual.face_metrics(),"hair":_avatar_visual.hair_metrics()}

func set_preview_yaw(value: float) -> void:
	if body_pivot != null:
		_turn_velocity = clampf(wrapf(value - body_pivot.rotation.y, -PI, PI) * 3.5, -1.5, 1.5)
		body_pivot.rotation.y = value

func trigger_customize_pulse() -> void:
	_customize_pulse = 1.0

var _cheer_left := 0.0

func celebrate() -> void:
	_cheer_left = 0.92

func end_celebration() -> void:
	if _cheer_left > 0.0 and _action == "idle": _reset_action_pose()
	_cheer_left = 0.0

func _cheer(delta: float) -> void:
	if _action != "idle":
		_cheer_left = 0.0
		return
	_cheer_left = maxf(0.0, _cheer_left - delta)
	var t := 1.0 - _cheer_left / 0.92
	var reach := smoothstep(0.05,0.32,t) * (1.0 - smoothstep(0.62,1.0,t))
	var lift := sin(PI * clampf((t-0.12)/0.55,0.0,1.0))
	body_pivot.position.y = 0.16 * lift - 0.035 * sin(t*PI*3.0)
	body_pivot.rotation.x = -0.08 * reach
	left_arm.rotation.z = -lerpf(float(_avatar_factors.arm_rest), 2.38, reach)
	right_arm.rotation.z = -left_arm.rotation.z
	left_elbow.rotation.x = -0.48 * reach
	right_elbow.rotation.x = -0.48 * reach

func preview_expression(id: String, duration:=2.8) -> void:
	_avatar_visual.expression.preview(id,duration)
	_avatar_visual.expression.sample(_t,_action,action_progress(),0.0)

func expression_state() -> Dictionary: return _avatar_visual.expression.query()

var _t := 0.0
var _customize_pulse := 0.0
var _turn_velocity := 0.0
var _rowing := false
var _boat_seated := false
var _farm_action_left := 0.0
## 步频 ↔ 地速耦合（SEA-MOVE-R23）。
##
## 走路动画的相位原来直接吃 `_t * 6.4`：不管人走多快，腿都按同一个频率摆。
## 加减速一上来，这就成了「脚在原地划水」—— 起步时脚比身体快，停下时身体
## 还在滑。改成由 SEA-MOVE 每物理帧写 `walk_speed_ratio`（0…1.50），
## 这里积分真实相位，脚就永远踩在地上。
##
## 6.4 rad/s 是原采样频率，满速时相位推进与旧实现逐帧一致（不改变既有观感）；
## 下限 0.35 让「刚起步的 0.1 秒」也还有轻微摆动，不然像滑行。
const WALK_PHASE_RATE := 6.4
const WALK_PHASE_FLOOR := 0.35
## 步频倍率（纯表现，不在地速里）。1.0 = 上面的原采样频率；玩家由
## `ActorController` 设成 2.2（R29 ×2.0，R30 再 ×1.1）。
## NPC 保持 1.0：他们按 2.0 m/s 走，跟着翻倍会变成 4 步/秒的碎步，反而更滑。
var walk_phase_scale := 1.0
var walk_speed_ratio := 0.0
var _walk_phase := 0.0
var _sprinting := false
var _run_blend := 0.0
var gait_weight := 0.0
const RUN_BLEND_TAU := 0.12
## 轻跑步频相对走路的**总**倍率固定为 1.15：地速倍率已经由 `walk_speed_ratio`
## 带进来了，这里只把「额外补足到 15%」折算成当前地速倍率的除数。
##
## 2026-11-11 地速倍率从 1.12 提到 1.456（快跑再快 30%）后，除数必须同步：
##   旧式 1.15/1.12 → 总倍率 1.456 × 1.027 = 1.495（轻跑步频 21.05 rad/s = 6.70 步/秒，碎步）
##   新式 1.15/1.456 → 总倍率 1.456 × 0.790 = 1.15（轻跑步频 16.19 rad/s = 5.15 步/秒，大步）
## 保留旧式会让「轻跑步频比走路快 15%」这条设计语义漂移成 49.5%，且等于把用户
## 刚刚砍掉的碎步档（6.11 步/秒）又加回来。
const JOG_PHASE_MULTIPLIER := 1.15 / 1.456

func set_sprinting(on: bool) -> void:
	# _action 要到表现帧才更新，起步只看已提交的基础动作，不能丢首帧。
	var can_jog := _walking and _base_action == "walking" and _action_playback.capture().is_empty()
	_sprinting = on and can_jog
	if not can_jog:
		_run_blend = 0.0

func sprinting() -> bool: return _sprinting
func run_blend() -> float: return _run_blend
func walk_phase() -> float: return _walk_phase

func play_farm_action(event: String, payload: Dictionary = {}) -> void:
	play_action("watering" if event in ["watered","浇水"] else ("harvesting" if event in ["harvested","收获"] else "planting"),payload)

## Successful gameplay commands may use this port for a crop produce item.
## It displays one representative item and never changes inventory quantities.
func play_receive_item(crop_id: String) -> int:
	return play_action("harvesting",{"crop":crop_id})

var _walking := false
var _climbing := false
var _diving := false
var _hat_visible_before_diving := true

## 主线程每帧提交的潜水运动量；实际表现值在 swimming action 中平滑跟随。
var swim_speed_ratio := 0.0
var swim_vertical_ratio := 0.0
var swim_turn_ratio := 0.0
var swim_sprint_blend := 0.0
var _swim_phase := 0.0
var _swim_speed_target := 0.0
var _swim_vertical_target := 0.0
var _swim_turn_target := 0.0
var _swim_sprint_target := 0.0
## Only the dive controller feeds these presentation channels; they never move the motor.
var swim_trim := 0.0
var swim_reverse := 0.0
var swim_brace := 0.0
var swim_bottom := 0.0
var swim_brake := 0.0
var swim_entry := -1.0
var _swim_style_target := Vector4.ZERO
var _swim_brake_target := 0.0
var _dive_fins: Array[MeshInstance3D] = []
const SWIM_MOTION_TAU := 0.18
const SWIM_SPRINT_TAU := 0.14

func set_swim_motion(speed_ratio: float, vertical_ratio: float, turn_ratio: float, sprint: bool) -> void:
	_swim_speed_target = clampf(speed_ratio if is_finite(speed_ratio) else 0.0, 0.0, 1.65)
	_swim_vertical_target = clampf(vertical_ratio if is_finite(vertical_ratio) else 0.0, -1.0, 1.0)
	_swim_turn_target = clampf(turn_ratio if is_finite(turn_ratio) else 0.0, -1.0, 1.0)
	_swim_sprint_target = 1.0 if sprint else 0.0

func set_swim_style(trim: float, reverse: float, brace: float, bottom: float, brake: float, entry: float) -> void:
	_swim_style_target = Vector4(clampf(trim, -1.0, 1.0), reverse, brace, bottom)
	_swim_brake_target = brake
	swim_entry = entry

func swim_snapshot() -> Dictionary:
	return {"action":_action,"speed_ratio":swim_speed_ratio,"vertical_ratio":swim_vertical_ratio,
		"turn_ratio":swim_turn_ratio,"sprint":_swim_sprint_target > 0.5,
		"phase":_swim_phase,"blend":swim_sprint_blend,"sprint_blend":swim_sprint_blend,
		"trim":swim_trim,"reverse":swim_reverse,"brace":swim_brace,"bottom":swim_bottom,
		"brake":swim_brake,"entry":swim_entry}

func set_climbing(on: bool) -> void:
	_climbing = on
	if on:
		# 攀爬不是地面走路的别名：必须让表现层消费 climbing_action，
		# 否则角色虽然沿梯子移动，手脚仍会播放 walking，视觉上像悬空滑升。
		_base_action = "climbing"
		cancel_action("climbing")
	elif _base_action == "climbing":
		_base_action = "walking" if _walking else "idle"

func build() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 20
	sphere.rings = 12

	body_pivot = Node3D.new()
	body_pivot.name = "BodyPivot"
	add_child(body_pivot)

	head_pivot = Node3D.new()
	head_pivot.name = "HeadLook"
	head_pivot.position = Vector3(0, Dimensions.HEAD_CENTER, 0)
	body_pivot.add_child(head_pivot)

	# 四肢（pivot → 肘/膝 → 手脚）
	left_arm = _limb("LeftArm", Dimensions.shoulder(-1))
	right_arm = _limb("RightArm", Dimensions.shoulder(1))
	left_elbow = _elbow(left_arm, "LeftElbow", -1)
	right_elbow = _elbow(right_arm, "RightElbow", 1)
	left_leg = _limb("LeftLeg", Vector3(-Dimensions.HIP_X, Dimensions.HIP_Y, 0))
	right_leg = _limb("RightLeg", Vector3(Dimensions.HIP_X, Dimensions.HIP_Y, 0))
	left_knee = _knee(left_leg, "LeftKnee")
	right_knee = _knee(right_leg, "RightKnee")
	limb_skinning=preload("res://src/avatar/avatar_limb_skinning.gd").new()
	body_pivot.add_child(limb_skinning)
	limb_skinning.configure(self)
	var hand_bone := BoneAttachment3D.new()
	hand_bone.name = "RightHandAttachment"
	limb_skinning.add_child(hand_bone)
	hand_bone.bone_name = "arm.R.tip"
	item_socket = Marker3D.new()
	item_socket.name = "ItemSocket"
	item_socket.position = Vector3(0.0, -0.016, 0.034)
	item_socket.rotation.y = PI
	hand_bone.add_child(item_socket)
	_item_receive.build(self)

	# 潜水装备（默认隐藏，和网页版一致）
	gear = Node3D.new()
	gear.name = "DivingEquipment"
	gear.visible = false
	body_pivot.add_child(gear)
	var tank := CylinderMesh.new()
	tank.top_radius = 0.112*Dimensions.SCALE
	tank.bottom_radius = 0.112*Dimensions.SCALE
	tank.height = 0.32*Dimensions.SCALE
	tank.radial_segments = 16
	var tank_mi := MeshInstance3D.new()
	tank_mi.mesh = tank
	tank_mi.material_override = _mat(Color("#c4d5cb"), true)
	# 让瓶顶止于肩胛，不顶进最大头围的后发；前后间隙仍由体型适配。
	tank_mi.position = Vector3(0, 0.48, -0.205)*Dimensions.SCALE
	gear.add_child(tank_mi)

	mask = Node3D.new()
	mask.name = "DiveMask"
	mask.visible = false
	head_pivot.add_child(mask)
	mask.scale=Dimensions.HEAD_SCALE*Dimensions.SCALE
	preload("res://src/avatar/avatar_face.gd").new().build_dive_mask(mask)
	apply_appearance(preload("res://src/avatar/avatar_catalog.gd").defaults())

## The ankle marker already drives leg.*.tip in the continuous skin. The fin
## rides that same control and never enters the CharacterMotor collision rig.
func _ensure_dive_fins() -> void:
	if not _dive_fins.is_empty(): return
	var outline := PackedVector2Array([
		Vector2(-0.052, -0.040), Vector2(0.052, -0.040), Vector2(0.084, 0.245),
		Vector2(0.065, 0.308), Vector2(-0.065, 0.308), Vector2(-0.084, 0.245)])
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Closed tapered blade plus foot pocket, in the avatar's existing metre scale.
	for face in [0, 1]:
		for i in range(1, outline.size() - 1):
			for j in ([0, i, i + 1] if face == 0 else [0, i + 1, i]):
				builder.add_vertex(_fin_vertex(outline[j], face))
	for i in outline.size():
		var p := outline[i]
		var q := outline[(i + 1) % outline.size()]
		for vertex in [_fin_vertex(p, 0), _fin_vertex(q, 1), _fin_vertex(q, 0),
				_fin_vertex(p, 0), _fin_vertex(p, 1), _fin_vertex(q, 1)]:
			builder.add_vertex(vertex)
	builder.generate_normals()
	var blade := builder.commit()
	var rubber := _mat(Color("#22646b"))
	var rib_material := _mat(Color("#76b0a5"))
	var rib := BoxMesh.new()
	rib.size = Vector3(0.022, 0.011, 0.145)
	for knee in [left_knee, right_knee]:
		var fin := MeshInstance3D.new()
		fin.name = "DiveFin"
		fin.mesh = blade
		fin.material_override = rubber
		knee.get_node("Foot").add_child(fin)
		var stripe := MeshInstance3D.new()
		stripe.mesh = rib
		stripe.material_override = rib_material
		stripe.position = Vector3(0, 0.018, 0.180)
		fin.add_child(stripe)
		_dive_fins.append(fin)

static func _fin_vertex(point: Vector2, face: int) -> Vector3:
	return Vector3(point.x, (1.0 if face == 0 else -1.0) * lerpf(0.032, 0.008, smoothstep(0.0, 0.31, point.y)), point.y)

func _mat(color: Color, metal := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.62 if metal else 0.78
	m.metallic = 0.35 if metal else 0.0
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


func _blob(parent: Node3D, color: Color, pos: Vector3, scale: Vector3, mesh: SphereMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.position = pos
	mi.scale = scale
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _limb(name: String, pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name=name; pivot.position=pos; body_pivot.add_child(pivot)
	var guide:=Marker3D.new(); guide.name="UpperGuide"; pivot.add_child(guide)
	return pivot

func _elbow(parent: Node3D, name: String, _side: int) -> Node3D:
	var elbow:=Node3D.new(); elbow.name=name
	elbow.position=Vector3(0,-Dimensions.UPPER_ARM,0); parent.add_child(elbow)
	var guide:=Marker3D.new(); guide.name="ForearmGuide"; elbow.add_child(guide)
	var hand:=Marker3D.new(); hand.name="Hand"
	hand.position=Vector3(0,-Dimensions.LOWER_ARM,0.006*Dimensions.SCALE); elbow.add_child(hand)
	return elbow

func _knee(parent: Node3D, name: String) -> Node3D:
	var knee:=Node3D.new(); knee.name=name
	knee.position=Vector3(0,-Dimensions.THIGH,0); parent.add_child(knee)
	var guide:=Marker3D.new(); guide.name="ShinGuide"; knee.add_child(guide)
	var foot:=Marker3D.new(); foot.name="Foot"
	foot.position=Vector3(0,-Dimensions.SHIN,0.025*Dimensions.SCALE); knee.add_child(foot)
	return knee

func sync_visual_pose() -> void:
	if limb_skinning == null: return
	# Foot is forward of the ankle. Roll the marker and its fin together around
	# the heel on a kick; derive from rest so repeated syncs cannot accumulate.
	var rest := Vector3(0, -Dimensions.SHIN * float(_avatar_factors.leg_length), 0.025 * Dimensions.SCALE)
	var lever := Vector3(0, 0, rest.z + 0.020 * Dimensions.SCALE)
	for knee in [left_knee, right_knee]:
		var foot := knee.get_node("Foot") as Node3D
		foot.position = rest + (foot.basis * lever - lever) * smoothstep(0.0, 0.65, foot.rotation.x)
	limb_skinning.sync_pose()


func set_walking(on: bool) -> void:
	_walking=on
	if on:
		_base_action="walking"
		cancel_action("walking")
	else:
		if _base_action=="walking": _base_action="idle"
		set_sprinting(false)

func set_rowing(on: bool) -> void:
	_rowing=on
	if on:
		_base_action="rowing"
		set_sprinting(false)
		cancel_action("rowing")
	elif _base_action=="rowing" and not _boat_seated: _base_action="idle"

func set_boat_seated(on: bool) -> void:
	var leaving_seat := _boat_seated and not on
	_boat_seated=on
	if on:
		_base_action="rowing"
		set_sprinting(false)
	elif _base_action=="rowing": _base_action="idle"
	if leaving_seat: _reset_action_pose()

func set_bar_seated(on: bool) -> void:
	if on:
		cancel_action("bar_seated")
		_base_action = "bar_seated"
	elif _base_action == "bar_seated":
		_base_action = "idle"
	_action = _base_action
	_reset_action_pose()
	if body_pivot != null and on:
		_actions[_base_action].sample(self, 0.0)
		sync_visual_pose()

func set_diving(on: bool) -> void:
	if on and not _diving:
		_hat_visible_before_diving = hat != null and hat.visible
	_diving = on
	_base_action = "swimming" if on else "idle"
	set_sprinting(false)
	cancel_action("diving" if on else "restore")
	if gear:
		gear.visible = on
	if mask:
		mask.visible = on
	_avatar_visual.set_hat_visible(self, not on and _hat_visible_before_diving, _avatar_morphs)
	if on and left_knee != null: _ensure_dive_fins()
	for fin in _dive_fins: fin.visible = on
	if not on:
		swim_trim = 0.0
		swim_reverse = 0.0
		swim_brace = 0.0
		swim_bottom = 0.0
		swim_brake = 0.0
		set_swim_style(0.0, 0.0, 0.0, 0.0, 0.0, -1.0)
		swim_speed_ratio = 0.0
		swim_vertical_ratio = 0.0
		swim_turn_ratio = 0.0
		swim_sprint_blend = 0.0
		_swim_phase = 0.0
		_swim_speed_target = 0.0
		_swim_vertical_target = 0.0
		_swim_turn_target = 0.0
		_swim_sprint_target = 0.0


var rowing_query: Callable
var rowing_pose_query: Callable
var _action := "idle"
var _base_action := "idle"
var _last_action := ""
var _actions := {
	"swimming":preload("res://src/player/animation/swimming_action.gd").new(),
	"idle":preload("res://src/player/animation/idle_action.gd").new(),
	"walking":preload("res://src/player/animation/walking_action.gd").new(),
	"climbing":preload("res://src/player/animation/climbing_action.gd").new(),
	"rowing":preload("res://src/player/animation/rowing_action.gd").new(),
	"bar_seated":preload("res://src/player/animation/bar_seated_action.gd").new(),
	"planting":preload("res://src/player/animation/planting_action.gd").new(),
	"watering":preload("res://src/player/animation/watering_action.gd").new(),
	"harvesting":preload("res://src/player/animation/harvesting_action.gd").new()}

## These events report presentation only. Inventory, interaction completion and
## rewards remain owned by their gameplay services, never by an animation event.
signal action_started(action_id: String, token: int)
signal action_finished(action_id: String, token: int)
signal action_cancelled(action_id: String, token: int, reason: String)
var _item_receive = preload("res://src/player/animation/item_receive.gd").new()
var _action_durations := {"planting":1.1,"watering":1.1,"harvesting":2.4}
var _action_playback = preload("res://src/player/animation/action_playback.gd").new()
var _action_events: Array[Dictionary] = []
var _dispatching_action_events := false

## Add future inspect/collect/tool clips without coupling character code to a
## gameplay service. A sampler implements sample(character, delta), like the
## existing seven procedural clips. Existing clips cannot be silently replaced.
func register_action(action_id: String, sampler: RefCounted, duration: float) -> bool:
	if action_id.is_empty() or _actions.has(action_id) or sampler == null or not sampler.has_method("sample"):
		return false
	if not is_finite(duration) or duration <= 0.0: return false
	_actions[action_id] = sampler
	_action_durations[action_id] = duration
	return true

## Returns a unique token, or 0 without changing the current action on rejection.
func play_action(action_id: String, context: Dictionary = {}) -> int:
	if _base_action == "bar_seated" or not _action_durations.has(action_id): return 0
	if action_id == "harvesting" and not _item_receive.Produce.supports(str(context.get("crop","lettuce"))): return 0
	var result: Dictionary = _action_playback.start(action_id, float(_action_durations[action_id]))
	if result.is_empty(): return 0
	set_sprinting(false)
	_item_receive.clear()
	_actions.watering.clear()
	_reset_action_pose()
	if action_id == "harvesting": _item_receive.prepare(self,str(context.get("crop","lettuce")))
	if action_id == "watering": _actions.watering.prepare(self, context.get("soil", Vector3.INF))
	_farm_action_left = _action_playback.remaining()
	_action = action_id
	_last_action = ""
	if not result.replaced.is_empty():
		_action_events.append({"kind":"cancelled","id":result.replaced.id,"token":result.replaced.token,"reason":"replaced"})
	_action_events.append({"kind":"started","id":action_id,"token":result.token})
	_flush_action_events()
	return int(result.token)

func cancel_action(reason: String = "cancelled") -> bool:
	var previous: Dictionary = _action_playback.cancel()
	_farm_action_left = 0.0
	if previous.is_empty(): return false
	_item_receive.clear()
	_actions.watering.clear()
	_reset_action_pose()
	_action = _base_action
	_action_events.append({"kind":"cancelled","id":previous.id,"token":previous.token,"reason":reason})
	_flush_action_events()
	return true

func action_progress() -> float: return _action_playback.progress()
func action_playback() -> Dictionary: return _action_playback.capture()

## Bend about the hips, not the soles. Use the traveler's current leg lengths;
## only BodyPivot and the local joint poses move, never the collision capsule.
func ground_farm_stance(knee_angle: float) -> void:
	var hip := Vector3.UP * left_leg.position.y
	var thigh := Basis(Vector3.RIGHT, -0.5 * knee_angle)
	var upper := body_pivot.basis.inverse() * thigh
	left_leg.basis = upper
	right_leg.basis = upper
	for knee in [left_knee, right_knee]:
		knee.rotation.x = knee_angle
		knee.get_node("Foot").rotation.x = -0.5 * knee_angle
	var foot: Vector3 = left_knee.get_node("Foot").position
	var ankle_at_rest := hip + left_knee.position + foot
	var ankle_bent := body_pivot.basis * hip + thigh * (left_knee.position + left_knee.basis * foot)
	body_pivot.position = ankle_at_rest - ankle_bent

func _reset_action_pose() -> void:
	if body_pivot == null: return
	for joint in [body_pivot,head_pivot,left_arm,right_arm,left_elbow,right_elbow,left_leg,right_leg,left_knee,right_knee]:
		joint.rotation = Vector3.ZERO
	body_pivot.position = Vector3.ZERO
	left_knee.get_node("Foot").rotation = Vector3.ZERO
	right_knee.get_node("Foot").rotation = Vector3.ZERO
	left_arm.position = avatar_shoulder(-1)
	right_arm.position = avatar_shoulder(1)
	left_arm.scale = Vector3.ONE
	right_arm.scale = Vector3.ONE
	left_elbow.rotation.z=-Morphology.REST_ELBOW_OUT
	right_elbow.rotation.z=Morphology.REST_ELBOW_OUT
	left_arm.rotation.z=-float(_avatar_factors.arm_rest)
	right_arm.rotation.z=float(_avatar_factors.arm_rest)
	_item_receive.set_arm_length(left_arm,left_elbow,float(_avatar_factors.arm_length))
	_item_receive.set_arm_length(right_arm,right_elbow,float(_avatar_factors.arm_length))
	left_elbow.get_node("Hand").position.z=0.006*Dimensions.SCALE
	right_elbow.get_node("Hand").position.z=0.006*Dimensions.SCALE
	_last_action = ""
	sync_visual_pose()

func _flush_action_events() -> void:
	if _dispatching_action_events: return
	_dispatching_action_events = true
	while not _action_events.is_empty():
		var event: Dictionary = _action_events.pop_front()
		match event.kind:
			"started": action_started.emit(str(event.id), int(event.token))
			"finished": action_finished.emit(str(event.id), int(event.token))
			"cancelled": action_cancelled.emit(str(event.id), int(event.token), str(event.reason))
	_dispatching_action_events = false

func _process(delta: float) -> void:
	if not is_finite(delta) or delta < 0.0: return
	_t += delta
	_customize_pulse = maxf(0.0, _customize_pulse - delta * 2.2)
	_turn_velocity = move_toward(_turn_velocity, 0.0, delta * 4.5)
	if body_pivot==null: return
	var preserved_yaw := body_pivot.rotation.y
	var playback: Dictionary = _action_playback.capture()
	_action = str(playback.id) if not playback.is_empty() else _base_action
	_farm_action_left = _action_playback.remaining()
	if _last_action != _action:
		# Idle eases every walking joint to rest. Keep the outgoing step instead of
		# snapping all ten joints to neutral on the first stationary frame.
		if not (_last_action == "walking" and _action == "idle"):
			_reset_action_pose()
			body_pivot.rotation.y = preserved_yaw
		_last_action = _action
	# 步频只在本帧真的在走路时推进；其余状态冻结相位，切回走路时从脚下开始。
	if _action == "walking":
		# Blend amplitude independently of cadence. A wall stops the phase now;
		# the lifted foot settles over the next few presentation samples.
		var amplitude := smoothstep(0.0,0.72,walk_speed_ratio)
		gait_weight = lerpf(gait_weight, amplitude, 1.0-exp(-delta/0.045))
		var target_blend := 1.0 if _sprinting and walk_speed_ratio > 0.001 else 0.0
		_run_blend = lerpf(_run_blend, target_blend, 1.0 - exp(-delta / RUN_BLEND_TAU))
		if walk_speed_ratio > 0.001:
			var phase_rate := WALK_PHASE_RATE * walk_phase_scale * maxf(WALK_PHASE_FLOOR, walk_speed_ratio)
			phase_rate *= lerpf(1.0, JOG_PHASE_MULTIPLIER, _run_blend)
			_walk_phase = fmod(_walk_phase + delta * phase_rate, TAU)
	else:
		_walk_phase = 0.0
		gait_weight = 0.0
		_sprinting = false
		_run_blend = 0.0
	# 潜水输入由控制器每帧提交；只有真正处于 swimming 表现状态时才追赶目标并推进相位。
	if _action == "swimming":
		var swim_k := 1.0 - exp(-delta / SWIM_MOTION_TAU)
		var sprint_k := 1.0 - exp(-delta / SWIM_SPRINT_TAU)
		swim_speed_ratio = lerpf(swim_speed_ratio,_swim_speed_target,swim_k)
		swim_vertical_ratio = lerpf(swim_vertical_ratio,_swim_vertical_target,swim_k)
		swim_turn_ratio = lerpf(swim_turn_ratio,_swim_turn_target,swim_k)
		swim_sprint_blend = lerpf(swim_sprint_blend,_swim_sprint_target,sprint_k)
		var pose_k := 1.0 - exp(-delta / 0.10)
		swim_trim = lerpf(swim_trim, _swim_style_target.x, pose_k)
		swim_reverse = lerpf(swim_reverse, _swim_style_target.y, pose_k)
		swim_brace = lerpf(swim_brace, _swim_style_target.z, pose_k)
		swim_bottom = lerpf(swim_bottom, _swim_style_target.w, pose_k)
		swim_brake = lerpf(swim_brake, _swim_brake_target, pose_k)
		# A very slow tangential scrape is an unpowered glide, not a kick cycle.
		var kick_threshold := lerpf(0.025, 0.075, swim_brace)
		if _swim_speed_target > kick_threshold and (swim_entry < 0.0 or swim_entry > 0.25):
			var rate := lerpf(2.2, 7.2, clampf(swim_speed_ratio / 1.65, 0.0, 1.0))
			rate *= lerpf(1.0, 0.72, swim_reverse) * lerpf(1.0, 1.12, swim_sprint_blend)
			_swim_phase = fposmod(_swim_phase + delta * rate, TAU)
	_actions[_action].sample(self,delta)
	if _cheer_left > 0.0: _cheer(delta)
	_apply_keepsake_pose(delta)
	var visible_progress:=action_progress()
	if not playback.is_empty(): visible_progress=clampf((float(playback.elapsed)+delta)/float(playback.duration),0.0,1.0)
	_avatar_visual.expression.sample(_t,_action,visible_progress,delta)
	if not playback.is_empty():
		var completed: Dictionary = _action_playback.advance(delta)
		_farm_action_left = _action_playback.remaining()
		if not completed.is_empty():
			_item_receive.clear()
			_actions.watering.clear()
			_action_events.append({"kind":"finished","id":completed.id,"token":completed.token})
			_flush_action_events()
	sync_visual_pose()

func set_carrying_keepsake(value: bool) -> void:
	_carrying_keepsake = value

func animate_keepsake_throw() -> void:
	_keepsake_throw_left = 0.32

func _apply_keepsake_pose(delta: float) -> void:
	var remaining := _keepsake_throw_left
	_keepsake_throw_left = maxf(0.0, remaining - delta)
	if _action not in ["idle", "walking"]: return
	if remaining > 0.0:
		var swing := sin(PI * (remaining / 0.32))
		right_arm.rotation.x = lerpf(right_arm.rotation.x, -1.30, swing)
		right_elbow.rotation.x = lerpf(right_elbow.rotation.x, -0.20, swing)
	elif _carrying_keepsake:
		right_arm.rotation.x = -0.24 + 0.08 * sin(_walk_phase)
		right_elbow.rotation.x = -0.59

func animation_state() -> String: return _action
