extends Node3D
## The restored services and the live garden own all progress, including slot changes.
# Keep the five repair masks independent, including the two facility floors.
const BREAKS := {
	&"west": &"RuptureWest", &"center": &"RuptureCenter", &"east": &"RuptureEast",
	&"tower_floor": &"RuptureTower", &"greenhouse_floor": &"RuptureGreenhouse",
}
var _growth := 0
var _repairs := {}
var _rotor: Node3D
var _rest: Transform3D
var _angle := 0.0

func _ready() -> void:
	_rotor = $Envelope/Rotor
	_rest = _rotor.transform
	_refresh()

func restore_shell(completed: Dictionary) -> void:
	_repairs = completed.duplicate()
	_refresh()

func garden_stage(stage: int) -> void:
	_growth = stage
	_refresh()

func fractured_floor(area: StringName) -> Node3D:
	if not BREAKS.has(area):
		return null
	return $Envelope.get_node(NodePath(BREAKS[area])) as Node3D

func _refresh() -> void:
	for piece in $Envelope.get_children():
		var phase := 2 + _growth if _repairs.has(&"construction") else 0
		var area: Variant = BREAKS.find_key(piece.name)
		if area != null:
			piece.visible = not _repairs.has(area)
			continue
		match piece.name:
			&"Cistern", &"Storm", &"Rotor":
				if _repairs.has(&"tower"): phase = maxi(1, phase)
			&"DomeGlass":
				if _repairs.has(&"greenhouse"): phase = maxi(1, phase)
		piece.visible = phase >= int(piece.get_meta("from")) and phase < int(piece.get_meta("until"))
	set_process(_rotor != null and _rotor.visible)

func _process(delta: float) -> void:
	# Imported pivot is the assembly base. Orbit the actual hub in Models space.
	var hub := Vector3(-10,17.72,-10.94)
	_angle = fmod(_angle + delta*.39, TAU)
	var step := Basis(Vector3.BACK,_angle)
	_rotor.transform = Transform3D(step*_rest.basis,hub+step*(_rest.origin-hub))
