extends SceneTree
## Real renderer check for the standalone first-creation studio backdrop.
var main: Node
var checks := 0
var failures := 0

func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print("[avatar-stage-render] ", "PASS " if ok else "FAIL ", label)
func settle(frames := 6) -> void:
	for i in frames: await process_frame
func wait_phase(value: String) -> void:
	var deadline := Time.get_ticks_msec() + 8000
	while main.avatar_session.phase != value and Time.get_ticks_msec() < deadline: await process_frame
	check(main.avatar_session.phase == value, "session reaches " + value)
func shot(id: String) -> Image:
	await settle(); await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png("res://outputs/avatar-stage-" + id + ".png") == OK, "capture " + id)
	return image

func run() -> void:
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	main._autosave_on = false
	main._begin_title()
	await settle(30)
	main._enter_game()
	await wait_phase("editing")
	await settle(24)
	var stage = main.avatar_session.stage()
	check(is_instance_valid(stage), "first creation creates standalone stage")
	check(stage.get_node_or_null("BackdropWall") is MeshInstance3D and stage.get_node_or_null("BackdropFloor") is MeshInstance3D, "solid plane wall and floor exist")
	var water := main.world_root.get_node_or_null("Water") as Node3D
	check(water != null and not water.visible, "live world hidden behind standalone stage")
	check(main.cam.environment == stage._environment, "studio environment overrides world look during creation")
	var mat: ShaderMaterial = stage.backdrop_material()
	check(mat != null and mat.shader.resource_path.ends_with("creation_stage_backdrop.gdshader"), "unshaded backdrop shader active")
	check(mat.get_shader_parameter("icon_grid") == Vector2(70.0, 40.0), "icon tile grid wraps the 7x4 atlas")
	var fmat: ShaderMaterial = stage.floor_material()
	check(fmat != null and fmat.shader.resource_path.ends_with("creation_stage_backdrop.gdshader") 		and fmat.get_shader_parameter("icon_atlas") != null 		and fmat.get_shader_parameter("base_color") == mat.get_shader_parameter("base_color") 		and fmat.get_shader_parameter("pattern_color") == mat.get_shader_parameter("pattern_color") 		and fmat.get_shader_parameter("icon_grid") != mat.get_shader_parameter("icon_grid"),
		"floor uses the same patterned backdrop shader as the wall")
	check(mat.get_shader_parameter("icon_atlas") != null and stage.atlas_cells() >= 28, "hand-drawn icon atlas tiled")
	var first_time: float = stage.motion_time()
	var a: Image = await shot("name")
	await settle(18)
	var b: Image = await shot("name-later")
	check(stage.motion_time() > first_time + 0.05, "watermark time advances")
	# Backdrop area on the left, far from the character, should change as icons move.
	var changed := 0
	for y in range(40, a.get_height() - 40, 4):
		for x in range(a.get_width() / 2 - 250, a.get_width() / 2 - 20, 4):
			var ca := a.get_pixel(x, y); var cb := b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.03: changed += 1
	check(changed > 40, "tiled watermark animates over time: " + str(changed))
	main.avatar_session.leave(true)
	await wait_phase("idle")
	check(not is_instance_valid(stage), "stage is removed after creation")
	check(water != null and water.visible and main.cam.environment == null, "world and camera environment restored after creation")
	print("[avatar-stage-render] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
