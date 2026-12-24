extends MeshInstance3D
## Only the fitted vessel needs a cutaway. Its helm is attached after outfitting.
func _ready() -> void:
	set_process(get_node_or_null("../../..") is CharacterBody3D)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not is_visible_in_tree() or camera == null: return
	var eye := to_local(camera.global_position)
	var bounds := get_aabb()
	var obscures: bool = bounds.intersects_segment(eye, Vector3(0, 1.56, 0.32)) != null \
		or bounds.intersects_segment(eye, Vector3(0, 1.12, 0.06)) != null
	transparency = move_toward(transparency, 0.86 if obscures else 0.0, delta * 5.0)
