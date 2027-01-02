extends SceneTree
## Offline packer. No editor import settings, gameplay state or live scene changes.
func _initialize() -> void:
	var src := OS.get_environment("ROUND_HOME_SOURCE")
	if src.is_empty() or not str(ProjectSettings.get_setting("application/config/custom_user_dir_name", "")).ends_with("/round-home-bake"):
		quit(2)
		return
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var parts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src.path_join("parts.json")))
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(src.path_join("shell.glb")), "", state) != OK:
		quit(1)
		return
	var model := doc.generate_scene(state) as Node3D
	var above := Node3D.new()
	above.name = &"Envelope"
	var deep := Node3D.new()
	deep.name = &"SubmergedLevels"
	deep.set_meta("visual_only",true)
	deep.set_meta("building_class","underwater")
	var mat := StandardMaterial3D.new()
	mat.resource_name = "RoundHomeStone"
	mat.albedo_texture = _atlas(src,"BaseColor")
	mat.normal_enabled = true
	mat.normal_texture = _atlas(src,"Normal")
	mat.metallic = 1
	mat.metallic_texture = _atlas(src,"Metallic")
	mat.roughness_texture = _atlas(src,"Roughness")
	mat.texture_repeat = false
	for obj: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var pose := obj.transform
		for i in obj.mesh.get_surface_count():
			obj.mesh.surface_set_material(i,mat)
		if obj.name == &"Storey":
			for i in 20:
				var level := MeshInstance3D.new()
				level.mesh = obj.mesh
				level.name = "Storey%02d" % (i+1)
				level.transform = pose.translated(Vector3.DOWN*3.6*i)
				deep.add_child(level)
				level.owner = deep
		else:
			var entry: Array = parts[str(obj.name)]
			obj.set_meta("from",int(entry[0]))
			obj.set_meta("until",int(entry[1]))
			obj.visible = int(entry[0]) == 0
			obj.reparent(above,false)
			obj.owner = above
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://outputs"))
	for root_node in [above,deep]:
		var packed := PackedScene.new()
		if packed.pack(root_node) != OK or ResourceSaver.save(packed,"res://outputs/"+str(root_node.name)+".scn",ResourceSaver.FLAG_COMPRESS) != OK:
			quit(1)
			return
	print("[round-home-bake] %d parts, %d levels" % [above.get_child_count(),deep.get_child_count()])
	for node in [above,deep,model]: node.free()
	quit()

func _atlas(src: String, key: String) -> ImageTexture:
	var image := Image.load_from_file(src.path_join("maps/"+key+".png"))
	assert(image.get_width()==1024 and image.get_height()==1024)
	image.generate_mipmaps(key=="Normal")
	return ImageTexture.create_from_image(image)
