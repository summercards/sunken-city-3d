extends SceneTree
## Convert the signed Blender export to an editable Godot scene in the isolated verification project.
const Motor = preload("res://src/player/character_motor.gd")

func _initialize() -> void:
	call_deferred("_bake")

func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _bake() -> void:
	var source := OS.get_environment("COURTYARD_SOURCE")
	if source.is_empty() or not str(ProjectSettings.get_setting("application/config/custom_user_dir_name", "")).ends_with("/courtyard-bake"):
		quit(2)
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(source.path_join("assembly.json")))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var bytes := FileAccess.get_file_as_bytes(source.path_join("house.glb"))
	if doc.append_from_buffer(bytes, "", state) != OK:
		quit(1)
		return
	var model := doc.generate_scene(state) as Node3D
	model.name = "Courtyard"
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	for mesh: MeshInstance3D in meshes:
		var part: Dictionary = data.parts[str(mesh.name)]
		mesh.set_meta("level", part.level)
		mesh.set_meta("stage", int(part.phase))
		for i in mesh.mesh.get_surface_count():
			var exterior := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if exterior.resource_name.begins_with("Courtyard_Window"):
				mesh.set_meta("lattice_surface", i)
				exterior.emission_enabled = false
	var lamps := 0
	for lamp in data.lamps:
		var mesh := model.get_node(lamp.name) as MeshInstance3D
		var shade := -1
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if mat.resource_name.begins_with("Courtyard_Paper"):
				mat.emission_enabled = false
				shade = i
		if shade < 0:
			push_error("Unmapped shade on " + lamp.name)
			quit(1)
			return
		mesh.set_meta("paper_surface", shade)
		mesh.set_meta("lamp_kind", lamp.kind)
		var bulb := OmniLight3D.new()
		bulb.name = "WarmLamp"
		bulb.position = _vec(lamp.position)
		bulb.visible = false
		mesh.add_child(bulb)
		bulb.owner = model
		lamps += 1
	var leaves := 0
	for entry in data.proxies:
		# The finished-house preview owns no site reservation, berth or water-space registration.
		if entry.role in ["Site", "Hull", "Marker"]: continue
		var mesh := model.get_node(entry.part) as MeshInstance3D
		var body := mesh.get_node_or_null("ActorBody") as StaticBody3D
		if not body:
			body = StaticBody3D.new()
			body.name = "ActorBody"
			body.collision_layer = Motor.SCENE_GROUND_LAYER
			body.collision_mask = 0
			mesh.add_child(body)
			body.owner = model
		var cs := CollisionShape3D.new()
		cs.name = entry.name
		var center := _vec(entry.center)
		cs.position = center - mesh.position
		if entry.role == "Slope" or (entry.role == "Guard" and entry.part.begins_with("Struct_Stair_")):
			var hull := ConvexPolygonShape3D.new()
			var vertices := PackedVector3Array()
			for p in entry.points: vertices.append(_vec(p) - center)
			hull.points = vertices
			hull.margin = 0.001
			cs.shape = hull
		else:
			var box := BoxShape3D.new()
			box.size = _vec(entry.size)
			if entry.part == "Int2F_BambooScreen_West":
				# The 0.22 m gameplay capsule is narrower than a traveller's face.
				# Keep the panel length intact and allow 0.18 m per normal in the game only.
				cs.set_meta("leaf_thickness", box.size.z)
				box.size.z += 0.36
			box.margin = 0.001
			cs.shape = box
			cs.rotation.y = float(entry.yaw)
		if entry.part == "Int2F_BambooScreen_West": leaves += 1
		body.add_child(cs)
		cs.owner = model
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://outputs"))
	var packed := PackedScene.new()
	if packed.pack(model) != OK or ResourceSaver.save(packed, "res://outputs/courtyard.scn", ResourceSaver.FLAG_COMPRESS) != OK:
		quit(1)
		return
	print("[courtyard-bake] %d parts, %d lamps, %d leaves" % [meshes.size(), lamps, leaves])
	model.free()
	quit()
