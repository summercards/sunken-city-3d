extends SceneTree

const Outfit = preload("res://src/diving/capture_outfit.gd")
var failures := 0
var checks := 0

func _init() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("[capture-outfit] FAIL ", label)

func run() -> void:
	var room := Node3D.new()
	root.add_child(room)
	var actor := Character.new()
	room.add_child(actor)
	actor.build()
	actor.set_diving(true)
	actor.set_grounded_motion(false)
	actor.set_process(false)
	var outfit := Outfit.new()
	outfit.install(actor)
	var camera := Camera3D.new()
	room.add_child(camera)
	camera.position = Vector3(0.06,2.88,-3.1)
	camera.look_at(Vector3(0.16,0.83,0.22))
	camera.fov = 38.0
	camera.current = true
	var light := DirectionalLight3D.new()
	room.add_child(light)
	light.rotation = Vector3(-0.92,2.7,0.0)
	light.light_energy = 0.57
	var ambient := Environment.new()
	ambient.background_mode = Environment.BG_COLOR
	ambient.background_color = Color("#28576b")
	ambient.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambient.ambient_light_color = Color("#daeeff")
	ambient.ambient_light_energy = 0.54
	camera.environment = ambient
	var socket: Node3D = actor.item_socket
	var grip := socket.get_node("CaptureGrip") as Node3D
	check(grip.get_child_count() == 3, "three prefabs")
	check(grip.find_children("*","CollisionObject3D",true,false).is_empty(), "no mechanics")
	check(actor.gear.has_node("ReefPack"), "backpack")
	var rubber := ShaderMaterial.new()
	rubber.shader = preload("res://shaders/home_diver_gear.gdshader")
	for fin in actor.find_children("DiveFin","MeshInstance3D",true,false):
		fin.material_override = rubber
		fin.set_instance_shader_parameter("flex", 0.5)
	var original := actor.transform
	var standalone := Outfit.TOOLS[0].instantiate() as Node3D
	check(standalone.name == "ItemRoot" and standalone.get_meta("asset_id") == "SEA-ITEM-REEF-SPEARGUN-001", "first slot: flying fish")
	room.add_child(standalone)
	var meshes := standalone.find_children("*", "MeshInstance3D", true, false)
	check(meshes.size() == 1 and standalone.transform == Transform3D.IDENTITY, "one standalone enamel model")
	var painted := meshes[0] as MeshInstance3D
	var bounds := painted.global_transform * painted.get_aabb()
	check(bounds.size.distance_to(Vector3(0.23,0.37,0.92)) < 0.001 and bounds.position.distance_to(Vector3(-0.115,0,-0.46)) < 0.001, "authored bounds, bottom center")
	check(standalone.get_node("Tip").position.distance_to(Vector3(0,0.261696,-0.460022)) < 0.001 and
			standalone.get_node("HoldAnchor").position.distance_to(Vector3(0,0.10971,0.215327)) < 0.001, "two authored markers")
	var palette := {}
	for color in painted.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]: palette[color] = true
	check(palette.size() == 6 and painted.mesh.get_surface_count() == 1, "six enamel colors on one surface")
	standalone.free()
	for index in 3:
		outfit.select_tool(index,true,Vector3(0.0,0.83,8.0))
		actor.set_swim_motion(0.72,0.0,0.0,false)
		for frame in 35:
			actor._process(1.0/60)
			outfit.sample(1.0/60)
		await process_frame
		await process_frame
		var item := grip.get_child(index) as Node3D
		var anchor := item.get_node("HoldAnchor") as Node3D
		var visual := item.find_children("*","MeshInstance3D",true,false).front() as MeshInstance3D
		check(visual.material_override.vertex_color_use_as_albedo, "enamel uses imported colors")
		check(not visual.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR].is_empty(), "vertex colors present")
		check(anchor.global_position.distance_to(socket.global_position)<0.001,"hold alignment")
		check(item.is_visible_in_tree() and item.scale.is_equal_approx(Vector3.ONE),"visible and unit scale")
		check(outfit.effect_origin().distance_to(anchor.global_position)>0.21,"tip offset")
		for j in 3: check(grip.get_child(j).visible == (j==index),"only one active")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.save_png("res://outputs/capture_tool_%d.png" % index)
			var pose := camera.transform
			camera.position = Vector3(1.45,0.0,3.62)
			camera.look_at(Vector3(0.16,0.83,0.22))
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://outputs/capture_front_%d.png" % index)
			camera.transform = pose
		if index == 0:
			check(outfit._frames("cast").size() == 13 and outfit._frames("reel").size() == 16, "flying fish gesture lengths")
			check(outfit._frames("cast")[-1] == outfit._frames("reel")[0], "matching wrist and arm at handoff")
		else:
			check(outfit._frames("cast") == Outfit.TRACKS.cast and outfit._frames("reel") == Outfit.TRACKS.reel, "net and bell keep original gestures")
		for event in ["cast","reel","caught","hit"]:
			outfit.trigger(event)
			var first := actor.right_arm.rotation.x
			var amplitude := 0.0
			for frame in 43:
				actor._process(1.0/60)
				outfit.sample(1.0/60)
				amplitude = maxf(amplitude,absf(actor.right_arm.rotation.x-first))
			check(amplitude > 0.12, event + " shoulder gesture")
	check(actor.transform == original,"no gameplay movement")
	outfit.select_tool(-1,false,Vector3.INF)
	outfit.sample(0.2)
	check(not grip.visible, "stow")
	room.queue_free()
	await process_frame
	print("[capture-outfit] %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
