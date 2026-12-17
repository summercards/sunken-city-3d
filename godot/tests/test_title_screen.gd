extends SceneTree
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)
func _init() -> void: call_deferred("run")
func run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on = false
	check(main._title_active and main.start_screen != null,"default boot shows title")
	check(root.content_scale_size == Vector2i(1600,900) and root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP, "fixed 16:9 game canvas")
	check(is_equal_approx(root.get_visible_rect().size.aspect(), 16.0/9.0), "actual game canvas stays 16:9 in the host window")
	check(is_equal_approx(main.cam.fov,31.0), "title lens remains 31 degrees")
	var time: Dictionary = main.world_clock.to_dict()
	var coins: int = root.get_node("Economy").coins
	var pickups: Dictionary = main.props.to_dict()
	check(not main.props.visible,"title hides collectible rings")
	for entry in main._title_layers:
		check(not entry.node.visible,"title hides "+entry.node.name)
	main._on_click_command("bag")
	check(not main.hud.is_panel_open() and not main.boat.starts_sailing(),"title blocks gameplay commands")
	await create_timer(2.1).timeout
	check(main.world_clock.to_dict()==time and root.get_node("Economy").coins==coins,"title does not advance economy or clock")
	check(main.props.to_dict()==pickups,"title freezes fish respawn timers")
	check(main.start_screen.logo.modulate.a>0.99 and main.start_screen.start_button.modulate.a>0.99,"elegant reveal finishes")
	check(main.start_screen.start_button.text=="开始游戏","single start action")
	check(main.start_screen.start_button.get_theme_font("font")==main.start_screen.logo.get_child(0).get_theme_font("font"),"logo and start use same custom face")
	if DisplayServer.get_name() != "headless":
		await process_frame
		root.get_texture().get_image().save_png("res://outputs/sea-start-screen.png")
	# This test owns the returning-traveler path. Fresh creation is covered by
	# test_onboarding.gd; it deliberately cannot enter gameplay after 1.9s.
	var traveler: Dictionary=main.avatar_profile.query()
	traveler.name="续行旅人"
	check(main.avatar_profile.commit(traveler).ok,"completed traveler fixture commits")
	# Deliver an actual GUI click, not a direct game-start call.
	var button: Button = main.start_screen.start_button
	# KEEP aspect adds a letterbox transform on non-16:9 hosts; inject in window pixels.
	var position: Vector2 = button.get_screen_transform() * (button.size*0.5)
	for pressed in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = position
		click.pressed = pressed
		root.push_input(click,true)
		await process_frame
	var deadline := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline and (main._title_active or main.start_screen != null or main.sleep_curtain.phase != "idle" or main.sleep_curtain.visible):
		await process_frame
	check(not main._title_active and main.start_screen==null and main.sleep_curtain.phase=="idle" and not main.sleep_curtain.visible,"actual start click enters world through the shared black iris")
	var cam: OrbitCam = main.cam
	check(is_equal_approx(cam.fov,46.0), "title hands off to selected outdoor lens")
	check(is_equal_approx(cam.distance,cam.zoom_max) and absf(cam.global_position.distance_to(cam._cur_target)-cam.zoom_max)<.01 and absf(rad_to_deg(asin(cam.global_basis.z.y))-38.0)<.05, "continuing traveler enters at the far outdoor pose")
	check(main.hud.visible and main.markers.visible,"gameplay UI restored")
	check(main.world_clock.seconds>float(time.seconds),"world time resumes")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://outputs/sea-start-entered.png") == OK, "captured returning traveler at the start of play")
	main._on_click_command("bag")
	check(main.hud.is_panel_open(),"backpack controls work after entry")
	print("[title-screen] ",checks," checks, ",failures," failures")
	main.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
