extends SceneTree
## Diagnostic orthographic render, not a player view or a route test.
const Catalog = preload("res://src/diving/dive_map_catalog.gd")
const Scope = preload("res://src/core/play_scope.gd")
const DiveGrid = preload("res://src/diving/dive_grid.gd")
const OUT := "res://outputs/dive-atlas"
const Coordinates = preload("res://tools/design_coordinates.gd")
const CELL := Coordinates.CELL_M

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	printerr("[dive-atlas] ", reason)
	quit(1)

func _run() -> void:
	if DisplayServer.get_name() == "headless" or not Scope.minimal():
		_fail("requires a real renderer and default play scope")
		return
	var problem: String = Catalog.validate()
	if problem.is_empty(): problem = DiveGrid.validate()
	if not problem.is_empty():
		_fail(problem)
		return
	var grid := DiveGrid.atlas_index()
	var routes := {}
	for region: Dictionary in grid.regions:
		if routes.has(region.source):
			_fail("duplicate atlas route: " + str(region.source))
			return
		routes[region.source] = region
	if DirAccess.make_dir_recursive_absolute(OUT) != OK:
		_fail("cannot create atlas output directory")
		return
	var atlas: Array[Dictionary] = []
	for id in ["home_seabed"] + Catalog.source_ids():
		var record := await _capture(id, routes.get(id, {}))
		if record.is_empty():
			_fail("could not capture " + id)
			return
		atlas.append(record)
	var index := FileAccess.open(OUT + "/index.json", FileAccess.WRITE)
	if index == null:
		_fail("cannot save atlas index")
		return
	index.store_string(JSON.stringify({"capture_date": Time.get_date_string_from_system(), "dive_grid": grid, "maps": atlas}, "\t") + "\n")
	index.close()
	print("[dive-atlas] %d maps, 0 failures" % atlas.size())
	quit()

func _capture(id: String, route: Dictionary) -> Dictionary:
	var spec: Dictionary = Catalog.get_map(id)
	var home := id == "home_seabed"
	if route.is_empty() or (not home and not spec.get("offshore", false)): return {}
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = Vector2i(100, 100)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_4X
	root.add_child(view)
	var scene: Node3D = (load(spec.scene_path) as PackedScene).instantiate()
	view.add_child(scene)
	var points: Array[Dictionary] = []
	var frame: Rect2
	var water_y: float
	var design_depth: Variant = null
	var source_label: String
	var region_labels: Array[String] = []
	if home:
		source_label = "家园海域 · %s–%s" % [route.first, route.last]
		water_y = scene.water_level
		design_depth = scene.target_depth_m
		var city: Node3D = scene.get_node("ExistingModels/SunkenCity")
		frame = scene.city_bounds
		for path in ["Water", "Atmosphere", "FishPaths", "DiverVisual"]:
			scene.get_node(path).hide()
		var housing: Node3D = scene.get_node("ExistingModels/SolarCabinBase2")
		points.append(_point("house_base", "阳光房水下基座", housing.global_position, "scenery", "设施模型原点，不是固定入水点"))
		for pair in [["tram_wreck_instance_001", "沉没电车"], ["tall_outer_00_slender_tower", "外圈高楼 · 北侧"], ["tall_outer_12_balcony_tenement", "外圈高楼 · 南段"]]:
			var site := city.get_node_or_null(str(pair[0])) as Node3D
			if site != null:
				points.append(_point(str(pair[0]), str(pair[1]), site.global_position, "scenery", "取场景实例原点，仅用于定位"))
		region_labels = ["沉没旧城", "旧城外围海床", "阳光房水下基座"]
	else:
		var landmark := scene.get_node_or_null("ReviewTarget") as Node3D
		if landmark == null or scene.map_id != spec.map_id or route.get("target", []).size() != 4 \
				or route.get("azimuth", []).size() != 2 or route.get("radius", []).size() != 2:
			view.free()
			return {}
		source_label = "%s · %d°–%d° · 离家 %d–%d 米" % [id.trim_prefix("offshore_").to_upper(),
			route.azimuth[0], route.azimuth[1], route.radius[0], route.radius[1]]
		water_y = scene.dive_water_level()
		design_depth = scene.max_depth_m
		region_labels.append(spec.label)
		scene.get_node("Water").hide()
		scene.get_node("DiverVisual").hide()
		# Include the full projected entry window and the actual rotated whitebox geometry.
		frame = Rect2(route.target[0], route.target[1], route.target[2], route.target[3])
		var center := frame.get_center()
		points.append(_point("entry", "入水窗中心", Vector3(center.x, water_y, center.y),
			"entry", "按船所在方位和离家距离在入口窗内投影"))
		points.append(_point("review_target", spec.label, landmark.global_position,
			"scenery", "白盒主景观察目标，仅作定位"))
		for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh == null or not mesh.is_visible_in_tree(): continue
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			frame = frame.merge(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	for row in points:
		frame = frame.expand(Vector2(row.x, row.z))
	frame = frame.grow(6.0)
	var lo := Vector2i(floor(frame.position.x / CELL), floor(frame.position.y / CELL))
	var hi := Vector2i(ceil(frame.end.x / CELL), ceil(frame.end.y / CELL))
	var cells := hi - lo
	if cells.x < 1 or cells.y < 1 or maxi(cells.x, cells.y) > 40:
		view.free()
		return {}
	var scale := floori((1800.0 if home else 1400.0) / maxi(cells.x, cells.y))
	view.size = cells * scale
	for layer in scene.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	for old_camera in scene.find_children("*", "Camera3D", true, false):
		old_camera.clear_current(false)
		for overlay in old_camera.get_children():
			if overlay is GeometryInstance3D:
				overlay.hide()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("153744")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d4efee")
	env.ambient_light_energy = 0.85
	var authored_environment := scene.get_node("WorldEnvironment") as WorldEnvironment
	authored_environment.environment = env
	var light := DirectionalLight3D.new()
	light.light_color = Color("fff4d9")
	light.light_energy = 0.9
	light.rotation_degrees = Vector3(-58, -24, 0)
	view.add_child(light)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = cells.y * CELL
	# The east trench extends 1,000 m below the water, plus the aerial camera offset.
	cam.far = maxf(900.0, 310.0 - water_y + float(design_depth) + 100.0)
	var middle := Vector2(lo + hi) * CELL * 0.5
	cam.position = Vector3(middle.x, 310, middle.y)
	cam.rotation_degrees.x = -90
	view.add_child(cam)
	cam.make_current()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	var nw := cam.unproject_position(Vector3(lo.x * CELL, water_y, lo.y * CELL))
	var se := cam.unproject_position(Vector3(hi.x * CELL, water_y, hi.y * CELL))
	if nw.length() > 0.15 or se.distance_to(Vector2(view.size)) > 0.15:
		view.free()
		return {}
	for i in 9:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != view.size:
		view.free()
		return {}
	# Reject uniform frames (e.g., if only the background rendered).
	var first := image.get_pixel(0, 0)
	var contrast := 0.0
	for gy in 25:
		for gx in 25:
			var sample := image.get_pixel(floori(gx * (image.get_width() - 1) / 24.0), floori(gy * (image.get_height() - 1) / 24.0))
			contrast = maxf(contrast, Vector3(sample.r-first.r, sample.g-first.g, sample.b-first.b).length())
	var success := contrast > 0.05 and image.save_jpg(OUT + "/" + id + ".jpg", 0.90) == OK
	view.free()
	await process_frame
	if not success:
		return {}
	print("[dive-atlas] ", id, " image=", image.get_size(), " landmarks=", points.size())
	return {"id": id, "map_id": spec.map_id, "label": spec.label, "source_label": source_label,
		"source": spec.scene_path, "projection": "orthographic_down_negative_y", "scope": "default_source",
		"world_aligned": home, "water_y": water_y, "regions": region_labels,
		"design_depth_m": design_depth, "grid_m": CELL,
		"bounds_xz_m": [lo.x * CELL, lo.y * CELL, hi.x * CELL, hi.y * CELL], "landmarks": points}

func _point(id: String, label: String, p: Vector3, kind: String, reason: String) -> Dictionary:
	return {"id": id, "name": label, "x": p.x, "y": p.y, "z": p.z,
		"cell": Coordinates.cell_label(Coordinates.cell_of(p)),
		"status": kind, "reason": reason}
