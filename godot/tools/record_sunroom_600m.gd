extends SceneTree
## 600m-diameter Sunroom Underwater World orthographic top-down, district stills & acceptance video capture.

var region: Node3D
var cam: Camera3D
var out_dir: String
var frames_dir: String
var checks := 0
var failures := 0
var frame_idx := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _init() -> void:
	call_deferred("run")

func run() -> void:
	out_dir = OS.get_environment("TIDE_600_OUT")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://outputs/sunroom-600m")
	frames_dir = out_dir.path_join("frames")
	DirAccess.make_dir_recursive_absolute(frames_dir)

	root.size = Vector2i(1280, 720)
	region = (load("res://scenes/underwater/sunroom_region.tscn") as PackedScene).instantiate()
	root.add_child(region)
	cam = region.get_node("Camera") as Camera3D
	cam.make_current()
	region.get_node("RegionHUD").hide()

	# Wait for physics & all 61 seaweed patches + outer reef multimeshes to build
	for i in 32:
		await physics_frame
		await process_frame

	check(region.city_bounds == Rect2(-300, -300, 600, 600), "600m diameter city_bounds")
	check(region.get_node_or_null("ExistingModels/OuterCity") != null, "OuterCity present")
	check(region.get_node_or_null("OuterReefLandscape") != null, "OuterReefLandscape present")

	# ------------------------------------------------------------------
	# 1. Capture 2048x2048 Real-Engine Orthographic Top-Down Render
	# ------------------------------------------------------------------
	await _capture_ortho_topdown()

	# ------------------------------------------------------------------
	# 2. Capture 8 Curated 1280x720 District & Palette Stills
	# ------------------------------------------------------------------
	region.dive_controller.set_process(false)
	region.dive_controller.set_physics_process(false)
	region.dive_controller.character.visible = false
	region._diving = false

	# Still 1: Harmonized analogous blue-slate palette on Bay Coffee & inner street
	var cafe: Node3D = region.get_node("ExistingModels/SunkenCity/coffee_steps_instance_002")
	var cafe_door: Vector3 = cafe.get_meta("door")
	await _still(cafe.to_global(cafe_door + Vector3(2.8, 2.2, 16.5)), cafe.to_global(cafe_door + Vector3(0.0, 1.4, 2.0)), 58.0, "still_01_palette_harmony")

	# Still 2: Mid-ring stepped mid-rise & coastal boulevard from open elevated vantage
	await _still(Vector3(132.0, 6.0, -112.0), Vector3(148.0, -10.0, -68.0), 58.0, "still_02_stepped_midrise")

	# Still 3: East Harbour Elevated Viaduct continuous spans & portal piers crossing the valley
	await _still(Vector3(140.0, 2.0, 44.0), Vector3(184.0, -14.0, 14.0), 58.0, "still_03_east_viaduct")

	# Still 4: Open Northeast Tidal Civic Square (v3 open pavilion, wide plaza clearing & reef garden)
	await _still(Vector3(122.0, -8.0, -108.0), Vector3(144.0, -24.0, -130.0), 60.0, "still_04_ne_civic_plaza")

	# Still 5: Open West Sunken Botanical Amphitheater & stepped stone terraces
	await _still(Vector3(-136.0, -8.0, -12.0), Vector3(-174.0, -22.0, 16.0), 60.0, "still_05_west_botanical_park")

	# Still 6: Dramatic ~25-degree Leaning Outer Skyscrapers (t0 / v13 high-rises on the deep outer slope)
	await _still(Vector3(198.0, -18.0, -88.0), Vector3(244.0, -32.0, -52.0), 60.0, "still_06_outer_leaning")

	# Still 7: Outer Rim Collapsed Viaduct (v5 plunging deck, fallen tram & rubble at -62m)
	await _still(Vector3(234.0, -34.0, 58.0), Vector3(262.0, -52.0, 34.0), 58.0, "still_07_collapsed_viaduct")

	# Still 8: Deep Outer Rim Collapsed Ruins & Giant Kelp Forest (-61m seabed)
	await _still(Vector3(118.0, -38.0, 212.0), Vector3(144.0, -52.0, 238.0), 60.0, "still_08_deep_kelp_ruins")
	# Still 9: Standing at playable edge looking out into the four-corner submarine reef, giant kelp & remnant vista
	await _still(Vector3(198.0, -42.0, -196.0), Vector3(258.0, -54.0, -245.0), 60.0, "still_09_corner_vista")

	# ------------------------------------------------------------------
	# 3. Record Playable Real-Engine Acceptance Video (24 fps, 1280x720)
	# ------------------------------------------------------------------
	# Shot A (4.5s): High sweeping overview from sunlit inner core out toward East Viaduct
	await _clip(4.5, Vector3(-28.0, 48.0, 42.0), Vector3(58.0, 32.0, 38.0), Vector3(45.0, 8.0, -12.0), Vector3(165.0, -12.0, 12.0), 58.0)
	# Shot B (4.5s): Harmonized analogous blue-slate facades & sunlit rooftop corals
	await _clip(4.5, Vector3(-86.0, 74.0, 86.0), Vector3(-76.0, 72.0, 56.0), Vector3(-110.0, 82.0, 108.0), Vector3(-82.0, 75.0, 54.0), 54.0)
	# Shot C (5.0s): Gliding beside East Harbour Elevated Viaduct & golden anthias school
	await _clip(5.0, Vector3(132.0, -3.0, 32.0), Vector3(196.0, -14.0, 42.0), Vector3(168.0, -16.0, 10.0), Vector3(228.0, -34.0, 24.0), 58.0)
	# Shot D (4.5s): Open Northeast Tidal Civic Square & mid-ring stepped architecture
	await _clip(4.5, Vector3(118.0, -4.0, -104.0), Vector3(132.0, -11.0, -114.0), Vector3(144.0, -24.0, -130.0), Vector3(150.0, -22.0, -134.0), 58.0)
	# Shot E (5.0s): Gliding past towering ~25-degree Leaning Outer Skyscrapers in the deep slope
	await _clip(5.0, Vector3(194.0, -14.0, -92.0), Vector3(202.0, -20.0, 56.0), Vector3(244.0, -32.0, -52.0), Vector3(238.0, -34.0, 98.0), 60.0)
	# Shot F (4.5s): Outer Rim Snapped Viaduct plunging into -62m abyss
	await _clip(4.5, Vector3(230.0, -30.0, 58.0), Vector3(252.0, -42.0, 54.0), Vector3(260.0, -50.0, 34.0), Vector3(278.0, -52.0, 48.0), 58.0)
	# Shot F2 (4.5s): Looking from playable edge out into the NE/NW corner giant kelp forest, coral atolls & distant remnants
	await _clip(4.5, Vector3(192.0, -40.0, -190.0), Vector3(208.0, -44.0, -206.0), Vector3(256.0, -52.0, -244.0), Vector3(276.0, -50.0, -262.0), 60.0)
	# Shot G (4.5s): Real Diver swimming actively at deepened outer depth (-44m = 145.6m water depth!)
	await _diver_clip(4.5, Vector3(212.0, -36.0, 52.0), Vector3(230.0, -44.5, 46.0), Vector3(-5.2, 2.0, 5.2), 58.0)

	check(frame_idx >= 700, "recorded >= 700 real frames (actual %d)" % frame_idx)
	print("[sunroom-600m] %d checks, %d failures, %d frames" % [checks, failures, frame_idx])
	quit(1 if failures > 0 else 0)

func _capture_ortho_topdown() -> void:
	var water_node: MeshInstance3D = region.get_node("Water")
	var fog_pass: Node3D = cam.get_node_or_null("WaterFogPass")
	water_node.hide()
	if fog_pass != null:
		fog_pass.hide()

	# Temporarily lift distance culling on MultiMeshes & force seaweed near LOD for crisp 600m map
	var saved_vis: Array = []
	for mm in region.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := mm as MultiMeshInstance3D
		if mmi.visibility_range_end > 0.0:
			saved_vis.append([mmi, mmi.visibility_range_end])
			mmi.visibility_range_end = 0.0
	for patch in region.get_node("SeaweedLayout").get_children():
		patch.set("force_lod", 0)

	var vp := SubViewport.new()
	vp.size = Vector2i(2048, 2048)
	vp.world_3d = root.world_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)

	var ortho_env := Environment.new()
	ortho_env.background_mode = Environment.BG_COLOR
	ortho_env.background_color = Color(0.08, 0.24, 0.33, 1.0)
	ortho_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ortho_env.ambient_light_color = Color(0.76, 0.90, 0.95, 1.0)
	ortho_env.ambient_light_energy = 0.88
	ortho_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	ortho_env.tonemap_exposure = 1.02
	ortho_env.ssao_enabled = true
	ortho_env.ssao_radius = 2.0
	ortho_env.ssao_intensity = 1.1

	var ortho_cam := Camera3D.new()
	ortho_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	ortho_cam.size = 640.0
	ortho_cam.near = 1.0
	ortho_cam.far = 420.0
	ortho_cam.environment = ortho_env
	vp.add_child(ortho_cam)
	# North (-Z) at top of image, East (+X) at right of image!
	ortho_cam.global_transform = Transform3D(
		Vector3(1, 0, 0),
		Vector3(0, 0, -1),
		Vector3(0, 1, 0),
		Vector3(6.158, 180.0, 1.813)
	)
	var sun: DirectionalLight3D = region.get_node("SunRays")
	var old_shadow_dist := sun.directional_shadow_max_distance
	var old_energy := sun.light_energy
	sun.directional_shadow_max_distance = 420.0
	sun.light_energy = 1.15

	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var ortho_img := vp.get_texture().get_image()
	var ortho_path := out_dir.path_join("sunroom_600m_ortho_topdown.png")
	check(ortho_img != null and not ortho_img.is_empty() and ortho_img.save_png(ortho_path) == OK, "saved 2048x2048 ortho topdown")

	# Restore runtime state
	sun.directional_shadow_max_distance = old_shadow_dist
	sun.light_energy = old_energy
	for pair in saved_vis:
		(pair[0] as MultiMeshInstance3D).visibility_range_end = float(pair[1])
	for patch in region.get_node("SeaweedLayout").get_children():
		patch.set("force_lod", -1)
	water_node.show()
	if fog_pass != null:
		fog_pass.show()
	vp.queue_free()
	cam.make_current()
	for i in 4:
		await process_frame

func _unobstructed_eye(pos: Vector3, target: Vector3) -> Vector3:
	var space := root.world_3d.direct_space_state
	# Try candidate offsets above/around pos if a building blocks the sightline from target to pos
	for lift in [0.0, 8.0, 15.0, 22.0]:
		for side in [0.0, -10.0, 10.0]:
			var dir := (pos - target)
			var horiz := Vector3(-dir.z, 0.0, dir.x).normalized()
			var cand: Vector3 = pos + Vector3(0.0, float(lift), 0.0) + horiz * float(side)
			var q := PhysicsRayQueryParameters3D.create(target + Vector3(0, 2.0, 0), cand, 1)
			q.collide_with_areas = false
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				var sq := PhysicsShapeQueryParameters3D.new()
				var sp := SphereShape3D.new()
				sp.radius = 2.5
				sq.shape = sp
				sq.transform = Transform3D(Basis.IDENTITY, cand)
				sq.collision_mask = 1
				if space.intersect_shape(sq, 1).is_empty():
					return cand
	return pos + Vector3(0.0, 18.0, 0.0)

func _still(pos: Vector3, target: Vector3, fov_deg: float, name_tag: String) -> void:
	cam.fov = fov_deg
	cam.global_position = _unobstructed_eye(pos, target)
	cam.look_at(target)
	region._update_underwater_view()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img.save_jpg(out_dir.path_join(name_tag + ".jpg"), 0.95) == OK, "saved " + name_tag)

func _clip(seconds: float, p0: Vector3, p1: Vector3, t0: Vector3, t1: Vector3, fov_deg: float) -> void:
	p0 = _unobstructed_eye(p0, t0)
	p1 = _unobstructed_eye(p1, t1)
	var n := maxi(2, roundi(seconds * 24.0))
	cam.fov = fov_deg
	for i in n:
		var u := smoothstep(0.0, 1.0, float(i) / float(n - 1))
		cam.global_position = p0.lerp(p1, u)
		cam.look_at(t0.lerp(t1, u))
		region._update_underwater_view()
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img.save_jpg(frames_dir.path_join("%05d.jpg" % frame_idx), 0.94) != OK:
			failures += 1
			return
		frame_idx += 1

func _diver_clip(seconds: float, p0: Vector3, p1: Vector3, cam_offset: Vector3, fov_deg: float) -> void:
	var ctrl = region.dive_controller
	ctrl.debug_teleport(p0)
	ctrl.character.set_diving(true)
	ctrl.character.visible = true
	ctrl.character.set_process(true)
	ctrl.velocity = (p1 - p0) / seconds
	ctrl.update_character(0.0)
	region._diving = true
	cam.fov = fov_deg
	var n := maxi(2, roundi(seconds * 24.0))
	for i in n:
		var u := float(i) / float(n - 1)
		var desired := p0.lerp(p1, u)
		region.dive_move(desired - region.dive_position())
		ctrl.update_character(1.0 / 24.0)
		var dpos: Vector3 = region.dive_position()
		cam.global_position = dpos + cam_offset
		cam.look_at(dpos + (p1 - p0).normalized() * 3.0 + Vector3.UP * 0.4)
		region._update_underwater_view()
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img.save_jpg(frames_dir.path_join("%05d.jpg" % frame_idx), 0.94) != OK:
			failures += 1
			return
		frame_idx += 1
	check(region.dive_position().y < -36.0, "diver actually swam deeper than -36m in outer ring (y=%.2f)" % region.dive_position().y)
	region._diving = false
	ctrl.character.visible = false
