extends Node3D
## One independent animal. Positions are in the surveyed home seabed frame.
const Fish = preload("res://src/diving/expedition/reef_fish.gd")
const FAUNA := {
	"hare": preload("res://scenes/underwater/fauna/lantern_hare.tscn"),
	"puffer": preload("res://scenes/underwater/fauna/shell_puffer.tscn"),
	"jelly": preload("res://scenes/underwater/fauna/aurora_jelly.tscn")
}
const SPOTS := {
	"silver": ["青花鱼", Vector3(12,89,12), "fish_mackerel", 0],
	"passing": ["金鳞鲷", Vector3(18,90.2,12.8), "fish_bream", 1],
	"outer": ["青花鱼", Vector3(36,78,6), "fish_mackerel", 0],
	"west": ["拟刺尾鲷", Vector3(-24,31,12), "fish_surgeon", 2],
	"hare": ["灯笼兔鱼", Vector3(14,78,25), "fish_football", 1.86],
	"gold": ["金鳞鲷", Vector3(0,78,18), "fish_bream", 1],
	"puffer": ["螺壳河豚", Vector3(-18,63,18), "fish_puffer", 2.3],
	"jelly": ["极光狮鬃水母", Vector3(0,63,36), "fish_sea_butterfly", 3.7],
	"blue": ["拟刺尾鲷", Vector3(12,2,6), "fish_surgeon", 2],
	# Below the home dock, in the first swim view. Fixed world sites, not player spawns.
	"inlet": ["青花鱼", Vector3(-2.6,94.8,10.5), "fish_mackerel", 0],
	"sunbeam": ["金鳞鲷", Vector3(7.9,94.1,11.8), "fish_bream", 1],
	"drift": ["拟刺尾鲷", Vector3(0.15,90.0,6.0), "fish_surgeon", 2]
}
const REACTION_TIME := 0.64
var kind: String
var label: String
var key: String
var home: Vector3
var body
var ordinary: bool
var phase := 0.0
var escaped := 0.0
var retired := false
var landed := false
var recover_in := 0.0
var _rest_pose := Basis.IDENTITY
var _rest_age := 0.0
var _swim_data: Color
var release := 0.0


func spawn(id: String) -> void:
	kind = id
	key = "reef_" + kind
	label = SPOTS[kind][0]
	home = SPOTS[kind][1]
	ordinary = not FAUNA.has(kind)
	body = Fish.new() if ordinary else FAUNA[kind].instantiate()
	add_child(body)
	if ordinary:
		body.populate(SPOTS[kind][3])
		_swim_data = body.multimesh.get_instance_custom_data(0)
	else:
		body.scale = Vector3.ONE * SPOTS[kind][3]
	position = home


# The special models are centered on their rest bounds, longest side one metre.
# Use rest size so the marker doesn't bounce when a fish rolls or inflates.
func screen_radius(camera: Camera3D, pin: Vector2) -> float:
	if ordinary: return 0.0
	var edge := global_position + camera.global_basis.x * (float(SPOTS[kind][3]) * 0.5)
	return camera.unproject_position(edge).x - pin.x


# A close-up bell can be well over a hundred pixels above the jelly's origin.
# Only extend the click area inside the body, not across the surrounding water.
func covers_pixel(camera: Camera3D, pin: Vector2, pixel: Vector2) -> bool:
	if ordinary: return false
	var radius := screen_radius(camera, pin)
	if kind == "jelly":
		var bell := camera.unproject_position(global_position + body.global_basis.y * 0.19)
		return pixel.distance_to(bell) < radius * 0.44
	return pixel.distance_to(pin) < radius * 0.62


func reset(claimed: bool) -> void:
	release = 0.0
	escaped = 0.0
	body.position = Vector3.ZERO
	_rest_pose = Basis.IDENTITY.scaled(Vector3.ONE * (1.0 if ordinary else float(SPOTS[kind][3])))
	_resume_swim()
	retired = claimed
	visible = not claimed


func _resume_swim() -> void:
	landed = false
	recover_in = 0.0
	body.basis = _rest_pose
	if ordinary: body.multimesh.set_instance_custom_data(0, _swim_data)
	else: body.set_motion("swim")


func immobilize(net: bool) -> void:
	if landed or retired: return
	landed = true
	_rest_pose = body.basis
	_rest_age = 0.0
	recover_in = 0.0 if net else 40.0
	if ordinary:
		var still := _swim_data
		still.g = 0.05
		body.multimesh.set_instance_custom_data(0, still)
	else:
		body.set_motion("idle", 0.3)


func reaction_progress() -> float:
	return minf(_rest_age / REACTION_TIME, 1.0) if landed else 1.0


# Only the visual child reacts. The hit point, including the pickup and sonar
# anchors, stays exactly where the tool connected, even during a double catch.
func _react() -> void:
	var t := reaction_progress()
	var pulse := smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.30, 1.0, t))
	var settle := smoothstep(0.12, 0.86, t)
	var sway := sin(_rest_age * 2.3) * 0.05
	var roll := (1.26 + sway) * settle
	var tilt := 0.0
	var twist := 0.0
	var stretch := Vector3.ONE
	# Ordinary reactions follow the species, not the individual fishing site.
	match SPOTS[kind][2] if ordinary else kind:
		"hare": # Startle nose-up, then flop onto the other side.
			tilt = -0.84 * pulse
			roll = -roll
		"puffer":
			stretch += Vector3(0.43, 0.43, 0.13) * pulse
			roll *= 0.68
		"jelly": # Two bell contractions, then hang upright.
			var close := sin(t * TAU * 2.0) * (1.0 - t)
			stretch += Vector3(-0.28, 0.24, -0.28) * close
			roll = (0.22 + sway) * settle
		"fish_mackerel":
			twist = sin(t * TAU * 2.5) * 0.55 * (1.0 - t)
		"fish_bream": # Ordinary meshes point down local -Z, unlike the hare.
			tilt = -0.66 * pulse
			roll = -roll
		"fish_surgeon":
			roll += 0.93 * pulse
	body.basis = _rest_pose * Basis.from_euler(Vector3(tilt, twist, roll)) * Basis.from_scale(stretch)


func caught() -> void:
	landed = false
	retired = true
	release = 0.62


func advance(dt: float, diver: Vector3, sprint: bool) -> String:
	if landed:
		_rest_age += dt
		_react()
		if recover_in > 0.0:
			recover_in = maxf(0.0, recover_in - dt)
			if recover_in <= 0.0:
				_resume_swim()
				return "wake"
		return ""
	if retired:
		if release > 0:
			release = maxf(0, release - dt)
			body.position = Vector3.UP * 0.14 * (1.0 - release / 0.62)
			var fade := 1.0 - smoothstep(0.0, 0.58, release)
			body.scale = Vector3.ONE * lerpf(1.0, 0.012, fade) * (1.0 if ordinary else float(SPOTS[kind][3]))
			if release <= 0: hide()
		return ""
	var distance := diver.distance_to(global_position)
	visible = distance <= 72.0
	if not visible: return ""
	var speed := 0.69
	if kind == "hare":
		escaped = move_toward(escaped, 1.0 if sprint and distance < 9 else 0.0, dt * 1.6)
		speed = 1.04 + escaped * 1.7
	if ordinary: speed = 0.48 + 0.07 * SPOTS[kind][3]
	phase += dt * speed
	var r := 2.5 + escaped * 3.3
	position = home + Vector3(r * sin(phase), sin(phase * 1.6) * 0.7, -cos(phase) * r * 0.65)
	if ordinary:
		var direction := -1.0 if kind in ["passing", "sunbeam"] else 1.0
		position.x = home.x + direction * r * sin(phase)
		body.basis = Basis.looking_at(Vector3(direction * r * cos(phase), 1.12 * cos(phase * 1.6), r * 0.65 * sin(phase)))
	else:
		var yaw := atan2(cos(phase), sin(phase) * 0.65)
		body.rotation.y = lerp_angle(body.rotation.y, yaw, minf(dt * 4, 1.0))
	return ""
