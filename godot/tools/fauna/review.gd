extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.5
	cam.position = Vector3(0, 0, 6)
	cam.make_current()
	var sun := DirectionalLight3D.new()
	stage.add_child(sun)
	sun.rotation_degrees = Vector3(-28, -25, 0)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("144068")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("9bdff3")
	environment.ambient_light_energy = 0.48
	cam.environment = environment
	var ids := ["coral_leviathan", "lantern_hare", "shell_puffer", "aurora_jelly"]
	for i in ids.size():
		var packed := load("res://scenes/underwater/fauna/" + ids[i] + ".tscn") as PackedScene
		if packed == null:
			quit(1)
			return
		var actor := packed.instantiate() as Node3D
		stage.add_child(actor)
		actor.position = Vector3(-0.84 + 1.68 * (i % 2), 0.61 if i < 2 else -0.61, 0)
		actor.rotation_degrees = Vector3(17, -38, 0)
		var player := actor.find_child("*AnimationPlayer*", true, false) as AnimationPlayer
		var skeleton := actor.find_child("*Skeleton*", true, false) as Skeleton3D
		var draw := actor.find_child("PigmentSkin", true, false) as MeshInstance3D
		if player == null or skeleton == null or draw == null or draw.material_override == null:
			printerr("Invalid mesh or rig ", ids[i])
			quit(2)
			return
		var dimensions := draw.mesh.get_aabb().size
		var extent := dimensions.y if i == 3 else dimensions.z
		if absf(extent - 1.0) > 0.01:
			printerr("Unexpected body extent ", extent)
			quit(3)
			return
		for clip in ["idle","attack","swim"]:
			actor.set_motion(clip)
			player.advance(0.2)
			var first := skeleton.get_bone_pose(0)
			player.advance(0.22)
			if player.current_animation != clip or skeleton.get_bone_pose(0).is_equal_approx(first):
				printerr("Animation failed ", clip)
				quit(4)
				return
		var second := packed.instantiate() as Node3D
		stage.add_child(second)
		second.set_enraged(true)
		if actor._skin.get_shader_parameter("rage") != 0.0 or second._skin.get_shader_parameter("rage") != 1.0:
			quit(5)
			return
		second.queue_free()
		print(ids[i], " extent=", extent, " bones=", skeleton.get_bone_count(), " animations=",player.get_animation_list())
	for i in 6:
		await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://outputs/fauna"))
		if root.get_texture().get_image().save_png("res://outputs/fauna/actors.png") != OK:
			quit(6)
			return
	print("fauna check complete")
	quit()
