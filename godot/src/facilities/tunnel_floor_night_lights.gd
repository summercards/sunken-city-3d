extends Node3D
## Asset-local lights use the effective time of the existing daylight rig, including previews.
const Daylight = preload("res://src/rendering/daylight_rig.gd")

var _rig: Daylight
var _lamps: Dictionary[Light3D, float] = {}
var _last_amount := -1.0

func _ready() -> void:
	for child in get_children():
		var lamp := child as Light3D
		if lamp != null:
			_lamps[lamp] = lamp.light_energy
	_apply_amount(0.0)

func _process(_delta: float) -> void:
	if not is_instance_valid(_rig):
		_rig = get_tree().get_first_node_in_group(Daylight.GROUP) as Daylight
	_apply_amount(Daylight.lamp_amount(_rig.hour()) if is_instance_valid(_rig) else 0.0)

func _apply_amount(amount: float) -> void:
	if is_equal_approx(_last_amount, amount):
		return
	_last_amount = amount
	for lamp in _lamps:
		lamp.light_energy = _lamps[lamp] * amount
		lamp.visible = amount > 0.0
