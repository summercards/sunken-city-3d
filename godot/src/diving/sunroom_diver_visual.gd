extends Node3D
## 家园特有的装备涂装、蹬水和选中提示。运动、镜头、拾取仍由原控制器决定。

const Outfit = preload("res://src/diving/capture_outfit.gd")
var _outfit := Outfit.new()
var _touch := preload("res://src/diving/diver_touch.gd").new()
const GEAR = preload("res://shaders/home_diver_gear.gdshader")
const BADGE = preload("res://shaders/home_pickup_cue.gdshader")
const BUBBLES = preload("res://shaders/sunroom_underwater_particles.gdshader")
const CAPACITY := 32
const PICKUPS := [^"DiveKeepsakes", ^"SeabedMaterials"]

var _fins: Array[MeshInstance3D] = []
var _wake := MultiMeshInstance3D.new()
var _badge := MeshInstance3D.new()
var _badge_material := ShaderMaterial.new()
var _bubble_material := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()
var _clock := 0.0
var _credit := 0.0
var _previous_tips: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _points: Array[Dictionary] = []
var _close := false


func dive_interact(action: String, target_world: Vector3) -> void:
	_touch.interact(action,target_world)


func dive_pose_state() -> Dictionary:
	return _touch.snapshot()


func set_capture_pose(index: int, aiming: bool, target_world: Vector3 = Vector3.INF) -> void:
	_outfit.select_tool(index, aiming, target_world)


func capture_action(action: String) -> void:
	_outfit.trigger(action)


func capture_origin() -> Vector3:
	var origin := _outfit.effect_origin()
	return origin if origin.is_finite() else get_parent().dive_position()


func _ready() -> void:
	# Read the current camera and the two foot poses after their normal updates.
	process_priority = 10
	_rng.seed = 10563
	_badge.name = "PickupCue"
	_badge.mesh = QuadMesh.new()
	_badge_material.shader = BADGE
	_badge.material_override = _badge_material
	_wake.name = "FinWake"
	_wake.multimesh = MultiMesh.new()
	_wake.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_wake.multimesh.use_colors = true
	_wake.multimesh.mesh = QuadMesh.new()
	_wake.multimesh.instance_count = CAPACITY
	_wake.multimesh.visible_instance_count = 0
	_bubble_material.shader = BUBBLES
	_bubble_material.set_shader_parameter("opacity", 0.95)
	_bubble_material.set_shader_parameter("tint", Color("#befff5"))
	_bubble_material.set_shader_parameter("soft_contact_distance", 0.10)
	_bubble_material.set_shader_parameter("water_fade", 1.0)
	_wake.material_override = _bubble_material
	for effect: GeometryInstance3D in [_badge, _wake]:
		effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		effect.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		effect.hide()
		add_child(effect)


func _process(delta: float) -> void:
	sample_presentation(delta)


func sample_presentation(delta: float) -> void:
	var actor := get_node_or_null("DiverCharacter") as Character
	var region := get_parent()
	var controller := region.get_node_or_null("DiveRuntimeController")
	if actor == null or controller == null or not actor.visible:
		_reset_effects(actor)
		return
	if _fins.is_empty(): _paint_equipment(actor)
	_outfit.install(actor)
	if controller.transition_frozen:
		_badge.hide()
		return
	var camera: Camera3D = controller.camera
	var subject: Vector3 = region.dive_position()
	var distance := camera.global_position.distance_to(subject)
	# In a narrow opening the collision boom may collapse inside the swimmer.
	# Hysteresis keeps the body from flickering as the camera clears the wall.
	var tight := distance < (1.70 if _close else 1.32)
	if tight != _close:
		_close = tight
		actor.body_pivot.visible = not _close
	if controller.machine.current != "swim":
		_touch.suspend()
		_outfit.suspend()
		_badge.hide()
		_clear_wake()
		return
	_clock += delta
	_touch.ground(actor,subject,controller.velocity,delta)
	_outfit.sample(delta)
	_touch.hands(actor,delta,_outfit.aiming)
	var power := smoothstep(0.06, 1.25, actor.swim_speed_ratio) * (1.0-actor.swim_brace)
	for i in _fins.size():
		var load_wave := sin(actor._swim_phase + (PI if i == 1 else 0.0) - 1.51)
		_fins[i].set_instance_shader_parameter("flex",load_wave * power)
	_update_badge(region, camera)
	_update_wake(minf(delta, 0.10), controller.velocity, subject, region.water_level)


func _paint_equipment(actor: Character) -> void:
	var left := actor.left_knee.get_node_or_null("Foot/DiveFin") as MeshInstance3D
	var right := actor.right_knee.get_node_or_null("Foot/DiveFin") as MeshInstance3D
	if left == null or right == null: return
	_fins.assign([left, right])
	var rubber := ShaderMaterial.new()
	rubber.shader = GEAR
	for fin in _fins: fin.material_override = rubber


func _update_badge(region: Node, camera: Camera3D) -> void:
	# Same order as DiveMapHUD, no second raycast or independent selection.
	if not region.get_meta("underwater_surface_debug_open", false):
		for source: NodePath in PICKUPS:
			var owner_node := region.get_node_or_null(source)
			if owner_node == null: continue
			var anchor: Vector3 = owner_node.pickup_anchor()
			if not anchor.is_finite(): continue
			if not camera.is_position_in_frustum(anchor): break
			_badge_material.set_shader_parameter("keepsake", source == ^"DiveKeepsakes")
			var span := clampf(camera.global_position.distance_to(anchor) * 0.055, 0.16, 0.68)
			_badge.global_position = anchor + Vector3.UP * (0.52 * span + 0.04 * sin(_clock * 3.1))
			_badge.scale = Vector3.ONE * span
			_badge.show()
			return
	_badge.hide()


func _update_wake(dt: float, velocity: Vector3, subject: Vector3, surface: float) -> void:
	if _fins.is_empty() or dt <= 0.0: return
	# Emit from whichever blade is moving fastest relative to the swimmer.
	var force := 0.0
	var tip := Vector3.ZERO
	var kick := Vector3.ZERO
	for i in _fins.size():
		var p := _fins[i].to_global(Vector3(0, 0, 0.296))
		var previous: Vector3 = _previous_tips[i]
		_previous_tips[i] = p
		if not previous.is_finite() or p.distance_squared_to(previous) > 2.25: continue
		var relative := (p - previous) / dt - velocity
		if relative.length() > force:
			force = relative.length()
			kick = relative.limit_length(3.0)
			tip = p
	var speed := velocity.length()
	if speed > 0.75 and force > 0.1 and not _close:
		_credit += dt * lerpf(6.0, 36.0, smoothstep(1.0, 7.0, speed)) * smoothstep(0.1, 1.25, force)
		while _credit >= 1.0:
			_credit -= 1.0
			if _points.size() >= CAPACITY: continue
			var drift := Vector3(_rng.randf() - 0.5, 0.8, _rng.randf() - 0.5)
			_points.append({"p": tip + drift * 0.045, "v": -velocity * 0.14 + kick * 0.22 + drift * 0.32,
				"age": 0.0, "life": _rng.randf_range(0.34, 0.76), "size": _rng.randf_range(0.041, 0.094)})
	for i in range(_points.size() - 1, -1, -1):
		var bubble := _points[i]
		bubble.age += dt
		if bubble.age >= bubble.life or subject.distance_squared_to(bubble.p) > 64.0:
			_points.remove_at(i)
			continue
		bubble.v = bubble.v.lerp(Vector3.UP * 0.56, 1.0 - exp(-dt * 4.0))
		bubble.p += bubble.v * dt
	_wake.visible = not _points.is_empty()
	if not _wake.visible: return
	_bubble_material.set_shader_parameter("water_level", surface)
	_bubble_material.set_shader_parameter("dive_depth", maxf(0.0, surface - subject.y))
	_wake.custom_aabb = AABB(to_local(subject) - Vector3.ONE * 8.2, Vector3.ONE * 16.4)
	_wake.multimesh.visible_instance_count = _points.size()
	for i in _points.size():
		var bubble := _points[i]
		var t: float = bubble.age / bubble.life
		var size: float = bubble.size * (1.0 + t * 0.25)
		var pose := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), to_local(bubble.p))
		_wake.multimesh.set_instance_transform(i, pose)
		_wake.multimesh.set_instance_color(i, Color(1, 1, 1, 1.0 - smoothstep(0.20, 1.0, t)))


func _clear_wake() -> void:
	_wake.hide()
	_points.clear()
	_credit = 0.0
	_previous_tips.fill(Vector3.INF)


func _reset_effects(actor: Character) -> void:
	_touch.suspend()
	_outfit.suspend()
	_badge.hide()
	_clear_wake()
	if _close and actor != null:
		actor.body_pivot.show()
	_close = false
