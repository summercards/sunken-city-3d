extends Node3D
## The helm stays visible when the camera passes behind the cabin. The
## detached shipyard preview has no character and always shows the full house.
var _sections: Array[GeometryInstance3D] = []
var _fade := 0.0
const HOUSE := AABB(Vector3(-2.19,0.52,1.84),Vector3(4.38,2.96,4.40))


func _ready() -> void:
	if not get_node_or_null("../../../..") is CharacterBody3D:
		set_process(false)
		return
	for child in get_children():
		if child is GeometryInstance3D: _sections.append(child)


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	var eye := to_local(camera.global_position)
	var blocked: bool = HOUSE.intersects_segment(eye,Vector3(0,1.65,0.704)) != null \
		or HOUSE.intersects_segment(eye,Vector3(0,1.08,0.327)) != null
	var target := 0.93 if blocked else 0.0
	if _fade == target: return
	_fade = move_toward(_fade, target, delta * 4.5)
	for section in _sections:
		section.transparency = _fade
