extends SubViewportContainer
## Uses the same fitted model as the moored vessel. No actor, hull, or world contacts.
func show_vessel(id: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(240, 226)
	stretch = true
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	var stand := Node3D.new()
	view.add_child(stand)
	var model := preload("res://scenes/props/reference_skiff.tscn").instantiate()
	model.name = "Model"
	stand.add_child(model)
	preload("res://src/ship/vessel_outfit.gd").new().apply(stand,id)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, 42, 0)
	light.light_energy = 1.25
	view.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = {"cargo":13.8,"storm":10.3,"work":6.8,"sail":6.95}.get(id,5.8)
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("f6f9ff")
	camera.environment.ambient_light_energy = 0.67
	view.add_child(camera)
	var aim := Vector3.UP * (2.03 if id == "sail" else (1.52 if id in ["cargo","storm"] else 0.79))
	camera.look_at_from_position(aim + Vector3(9,5.7,-5), aim, Vector3.UP)
	camera.make_current()
