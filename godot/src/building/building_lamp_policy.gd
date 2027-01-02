extends RefCounted
## SEA-BUILDING-R71. The world owns time, the fixture owns its local material.
enum Mode { ALWAYS, OFF, AUTO }

static func night(hour: float) -> bool:
	var h := fposmod(hour, 24.0)
	return h >= 18.0 or h < 6.0

static func enabled(mode: int, is_night: bool) -> bool:
	return mode == Mode.ALWAYS or (mode == Mode.AUTO and is_night)

static func solar_near(position: Vector3, panels: Array[Node3D]) -> bool:
	for panel in panels:
		if is_instance_valid(panel) and panel.style_index == 1 and panel.global_position.distance_squared_to(position) <= 900.0:
			return true
	return false
