extends Node3D
## Multiple gull-flock variants owned by one visual-only group.
## Clock injection reaches the group root; each child flock owns its own birds.

var _hour := -1.0
var _suppressed := false

func _ready() -> void:
	set_meta("visual_only", true)
	set_meta("water_layer", "surface")
	set_meta("water_layer_role", "none")

func set_hour(hour: float) -> void:
	_hour = hour
	visible = _daytime(hour) and not _suppressed
	for child in get_children():
		if child.has_method("set_hour"):
			child.set_hour(hour)

func set_interior_hidden(hidden: bool) -> void:
	_suppressed = hidden
	visible = (not hidden) and (_hour < 0.0 or _daytime(_hour))
	for child in get_children():
		if child.has_method("set_interior_hidden"):
			child.set_interior_hidden(hidden)

func _daytime(hour: float) -> bool:
	return hour >= 6.0 and hour < 18.0
