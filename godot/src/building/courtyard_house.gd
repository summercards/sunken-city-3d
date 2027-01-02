extends Node3D
## Completed courtyard prefab. Only lamp shades emit, never their caps or furniture.
const Daylight = preload("res://src/rendering/daylight_rig.gd")
const Policy = preload("res://src/building/building_lamp_policy.gd")
const WARM := Color("#ffb672")
@export_enum("Always", "Off", "Auto") var lamp_mode: int = Policy.Mode.AUTO
const BOUNCE_LAYER := 19
# V4 is baked at 25 m. Match light reach and inverse-power falloff to the larger rooms.
const PLAN_SCALE := 1.25
var _lattice: StandardMaterial3D
var _rig: Daylight
var _power: Node
var _clock: RefCounted
var _bulbs: Array[OmniLight3D] = []
var _shades: Array[StandardMaterial3D] = []
var _previous := -1
var _until_power_check := 0.0

func _ready() -> void:
	for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
		mesh.set_layer_mask_value(BOUNCE_LAYER, true)
		if mesh.has_meta("lattice_surface"):
			var slot := int(mesh.get_meta("lattice_surface"))
			if _lattice == null:
				_lattice = mesh.get_active_material(slot).duplicate() as StandardMaterial3D
				_lattice.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				_lattice.emission_texture = _lattice.albedo_texture
				_lattice.emission = Color("#ffbd77")
				_lattice.emission_energy_multiplier = 0.36
			mesh.set_surface_override_material(slot, _lattice)
		if not mesh.has_meta("paper_surface"): continue
		var index := int(mesh.get_meta("paper_surface"))
		var shade := mesh.get_active_material(index).duplicate() as StandardMaterial3D
		shade.emission = Color("#ffb963")
		shade.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		shade.emission_texture = shade.albedo_texture
		shade.emission_energy_multiplier = 0.44 if mesh.get_meta("lamp_kind") == "bed" else 0.76
		mesh.set_surface_override_material(index, shade)
		var lamp: OmniLight3D = mesh.get_node("WarmLamp")
		lamp.light_color = WARM
		lamp.light_specular = 0.12
		lamp.omni_attenuation = 0.58 if mesh.get_meta("lamp_kind") == "bed" else 0.90
		lamp.light_size = 0.18 * PLAN_SCALE
		_bulbs.append(lamp)
		_shades.append(shade)
	_refresh(0.0)

func bind_clock(clock: RefCounted) -> void:
	# Standalone workshop or a host without DaylightRig. Never advance a second clock.
	_clock = clock
	_previous = -1
	if is_node_ready(): _refresh(0.0)

func _process(delta: float) -> void:
	_refresh(delta)

func _refresh(delta: float) -> void:
	if not is_instance_valid(_rig):
		_rig = get_tree().get_first_node_in_group(Daylight.GROUP) as Daylight
	var hour: float = _rig.hour() if _rig else (_clock.seconds / 3600.0 if _clock else 12.0)
	var night := Policy.night(hour)
	var lit := Policy.enabled(lamp_mode, night)
	var state := int(lit) + 2 * int(night)
	_until_power_check -= delta
	# Local moon bounce for the two roofed floors. Leave the sky, sea and other buildings untouched.
	var moon := smoothstep(18.0,19.25,hour) if hour>=12.0 else 1.0-smoothstep(5.4,6.0,hour)
	$MoonBounce.visible = moon > 0.0
	$MoonBounce.light_energy = 0.24 * pow(PLAN_SCALE, $MoonBounce.omni_attenuation) * moon
	if state == _previous and (not lit or not night or _until_power_check > 0.0): return
	_until_power_check = 0.40
	if not is_instance_valid(_power):
		_power = get_tree().get_first_node_in_group("building_lamp_power")
	if _lattice and state != _previous: _lattice.emission_enabled = lit
	for i in _bulbs.size():
		var bulb := _bulbs[i]
		if state != _previous:
			bulb.visible = lit
			_shades[i].emission_enabled = lit
		var bed: bool = bulb.get_parent().get_meta("lamp_kind") == "bed"
		var powered: bool = lit and night and _power != null and _power.has_lamp_power(bulb.global_position)
		var base := (0.31 if bed else 0.40) * pow(PLAN_SCALE, bulb.omni_attenuation)
		bulb.light_energy = base * (1.22 if powered else 1.0) if lit else 0.0
		bulb.omni_range = (4.8 if bed else 4.0) * PLAN_SCALE + (0.45 if powered else 0.0)
	_previous = state
