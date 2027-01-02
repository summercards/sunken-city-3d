extends SceneTree
## Near-shore cities. Both modes test the production capsule and controller.
## WATERLIFE_REVIEW=plates or movie adds particle A/B and two tracks.
## CITY_ZONE optionally selects a single map. The renderer also requires an
## absolute CITY_OUT to export outside the isolated project. CITY_MOVIE=1 adds three 72-frame camera tracks per map.
## CITY_DEPTH_MOVIE=1 adds a 96-frame 5–50 m descent per map and the home reference.
## CITY_REEF_MOVIE=1 adds matched habitat plates and two 72-frame habitat shots per map.
## CITY_ROAD_REVIEW=plates or movie inspects roadway subsidence.
## CITY_GARDEN_SWEEP=1 records 24 s of sway while passing and looking back.

const Region = preload("res://src/diving/offshore_region.gd")
const FishPathEmitter = preload("res://src/diving/fish_path_emitter.gd")
const Seaweed = preload("res://src/diving/seaweed_patch.gd")
const ZONES := ["w1", "s1", "e1", "n1"]
const EXAMPLES := {"w1": "w1_gallery", "s1": "s1_station", "e1": "e1_parking", "n1": "n1_terminal"}
const ATLAS_SIZE := Vector2i(1920, 1440)
const SHOT_SIZE := Vector2i(1280, 720)
const SHOT_FRAMES := 72
const TRACKS := 3
var region: Region
var camera: Camera3D
var atlas: SubViewport
var review: Dictionary
var route: Array[Vector3] = []
var ground: Vector3
var folder: String
var zone: String
var checks := 0
var failures := 0
var visual := false
var movie := false
var reef_movie := false
var detail: Node
var components: Array[Node3D] = []
var example: MeshInstance3D
var catalogued := {}
var daylight_reference := {}


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", zone, " ", label)
	return ok


func _run() -> void:
	var selected := OS.get_environment("CITY_ZONE").strip_edges().to_lower()
	var output := OS.get_environment("CITY_OUT")
	visual = DisplayServer.get_name() != "headless"
	movie = OS.get_environment("CITY_MOVIE") == "1"
	reef_movie = OS.get_environment("CITY_REEF_MOVIE") == "1"
	_check(selected.is_empty() or selected in ZONES, "CITY_ZONE must be w1/s1/e1/n1")
	if visual:
		if output.is_empty():
			output = ProjectSettings.globalize_path("res://outputs/city-levels")
		_check(output.is_absolute_path(), "visual mode needs an absolute CITY_OUT")
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		root.content_scale_size = Vector2i.ZERO
	if failures == 0:
		if visual:
			root.size = SHOT_SIZE
		zone = "home"
		folder = output.path_join(zone)
		await _home_light_reference()
		for code: String in ZONES:
			if not selected.is_empty() and code != selected:
				continue
			zone = code
			folder = output.path_join(code)
			var start_checks := checks
			var start_failures := failures
			await _test_zone()
			print("[city-levels/", zone, "] ", checks-start_checks, " checks, ",
				failures-start_failures, " failures")
			if is_instance_valid(region):
				region.queue_free()
				await process_frame
				await physics_frame
	print("[city-levels] %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _point(xyz: Array) -> Vector3:
	return ground + Vector3(xyz[0], xyz[1], xyz[2])


func _home_light_reference() -> void:
	# Obtain reference readings from the actual home map in this run. Never
	# instantiate two maps simultaneously, as they share a world and fish cache.
	var packed := load("res://scenes/underwater/sunroom_region.tscn") as PackedScene
	if not _check(packed != null, "load home reference"):
		return
	var home := packed.instantiate() as Node3D
	root.add_child(home)
	home.get_node("DiveRuntimeController").set_process(false)
	home.get_node("DiveRuntimeController").set_physics_process(false)
	home.get_node("RegionHUD").hide()
	# Spawn validation can restore the preview pose after the second physics
	# frame. Wait for its actual result before positioning the measuring camera.
	var viewer: Node = home.get("collision_runtime").viewer
	for tick in 12:
		if viewer.get_meta("spawn_validation", "pending") != "pending":
			break
		await physics_frame
	_check(viewer.get_meta("spawn_validation", "") == "valid", "home preview spawn validated")
	await _depth_review(home, true)
	home.queue_free()
	await process_frame
	await physics_frame


func _test_lamp() -> void:
	var lamp := region.get_node("Camera/DiveLamp") as SpotLight3D
	var initial: bool = region.air.lamp
	region.dive_content_tick(0.0)
	var before := (region.get_node("Sun") as DirectionalLight3D).light_energy
	for i in 2:
		region.toggle_lamp()
		region.dive_content_tick(0.0)
		_check(lamp.visible == region.air.lamp and lamp.visible == (initial if i else not initial),
			"lamp toggle in swim phase")
		_check(is_equal_approx(lamp.light_energy, 2.2) and is_equal_approx(lamp.spot_range, 26.0)
			and is_equal_approx(lamp.spot_angle, 40.0), "lamp profile")
	_check(is_equal_approx(before, (region.get_node("Sun") as DirectionalLight3D).light_energy),
		"lamp independent of daylight")


func _lamp_review() -> void:
	# Real swim toggle, zero sun, locked view. Lower centre looks at the sand
	# inside lamp range. The top corners are outside the 40-degree cone.
	var original := camera.global_transform
	var old_pos := region.diver_pos
	var old_light: bool = region.air.lamp
	var diver := region.get_node("DiverVisual") as Node3D
	var old_visible := diver.visible
	diver.hide()
	var eye := ground + Vector3(0, 6, 34)
	var aim := ground + Vector3(0, 0, 26)
	region.dive_set_position(eye)
	camera.look_at_from_position(eye, aim)
	region.call("configure_underwater_light", {"strength":0.0})
	var readings := []
	for enabled in [false, true]:
		if region.air.lamp != enabled:
			region.toggle_lamp()
		region.dive_content_tick(0.0)
		for frame in 5:
			await process_frame
		await _save_image("lamp-on.jpg" if enabled else "lamp-off.jpg", SHOT_SIZE)
		var image := root.get_texture().get_image()
		var direct := 0.0
		var outside := 0.0
		for y in 40:
			for x in 80:
				direct += image.get_pixel(560+2*x,320+2*y).get_luminance()
				outside += image.get_pixel(x,y).get_luminance()
		readings.append(Vector2(direct, outside)/3200.0)
	var delta: Vector2 = readings[1]-readings[0]
	print("[",zone,"] lamp change (near, outside) ",delta)
	_check(delta.x > .003 and absf(delta.y) < .02, "local lamp without global lift")
	if old_light != region.air.lamp:
		region.toggle_lamp()
	region.dive_set_position(old_pos)
	camera.global_transform = original
	diver.visible = old_visible
	region.call("configure_underwater_light", {})


func _column(map: Node3D, level: float, forward: Vector3) -> Vector3:
	# Keep one vertical line, FOV and direction for all depths. Prefer a
	# street in the core district, with a clear near field down the whole path.
	var space := map.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	ray.hit_from_inside = true
	for xz: Vector2 in [Vector2(0,34), Vector2(-6,31), Vector2(8,47), Vector2(0,50),
			Vector2(0,-35), Vector2(25,-35), Vector2(-25,-35), Vector2(0,-60), Vector2(-60,-60)]:
		var base := Vector3(xz.x,level,xz.y)
		var clear := true
		for off: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			ray.from = base + off + Vector3.DOWN*4.0
			ray.to = base + off + Vector3.DOWN*51.0
			if not space.intersect_ray(ray).is_empty():
				clear = false
				break
		if not clear:
			continue
		for depth in range(5,51):
			ray.from = base + Vector3.DOWN*depth
			ray.to = ray.from + forward*3.0
			if not space.intersect_ray(ray).is_empty():
				clear = false
				break
		if clear:
			return base
	_check(false, "no clear 5–50 m camera column")
	return Vector3(0,level,34)


func _depth_review(map, home: bool) -> void:
	for method: String in ["configure_underwater_light", "underwater_surface_debug_runtime",
			"underwater_far_fog_materials", "underwater_surface_debug_materials", "sample_underwater_optical_time"]:
		if not _check(map.has_method(method), "required water optics "+method):
			return
	if visual and not _check(DirAccess.make_dir_recursive_absolute(folder) == OK, "optical output"):
		return
	var lens := map.get_node("Camera") as Camera3D
	var fog := lens.get_node_or_null("WaterFogPass") as MeshInstance3D
	var env := (map.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sun := map.get_node("SunRays" if home else "Sun") as DirectionalLight3D
	var far_mats: Array = map.underwater_far_fog_materials()
	var surface: Array = map.underwater_surface_debug_materials()
	if not _check(fog != null and fog.is_visible_in_tree() and not env.fog_enabled
			and not env.volumetric_fog_enabled and env.sky != null and env.sky.sky_material in far_mats
			and fog.material_override in far_mats and far_mats.size()==2 and surface.size()==1,
			"one screen fog, active sky and surface"):
		return
	_check(env.ambient_light_source == Environment.AMBIENT_SOURCE_SKY and
		env.background_mode == Environment.BG_SKY, "sky irradiance")
	var old_pose := lens.global_transform
	var old_fov := lens.fov
	# The home lamp is only instantiated when a dive begins.
	var lamp := lens.get_node_or_null("DiveLamp") as SpotLight3D
	var diver := map.get_node("DiverVisual") as Node3D
	var old_lamp := lamp != null and lamp.visible
	var old_diver := diver.visible
	if lamp != null:
		lamp.hide()
	diver.hide()
	lens.make_current()
	lens.fov = 66.0
	var level: float = map.dive_water_level()
	var forward := Vector3(0.08,-0.10,-1).normalized()
	var base := _column(map,level,forward)
	var afternoon := Vector3(0.5191,0.7787,-0.3523).normalized()
	var materials: Array = surface + far_mats
	var intensity := {}
	var was_processing: bool = map.is_processing()
	# Keep wave and caustic phases identical for the matched stills. Each
	# configuration refreshes the complete view state, including camera depth.
	map.set_process(false)
	for sample: Array in [[5,1.0,1.370,"05"],[25,1.0,1.213,"25"],[50,1.0,.793,"50"],
			[25,.25,.30325,"25-weak"],[25,0.0,0.0,"25-night"]]:
		var depth := float(sample[0])
		var strength := float(sample[1])
		var tag := str(sample[3])
		lens.look_at_from_position(base+Vector3.DOWN*depth,base+Vector3.DOWN*depth+forward)
		map.configure_underwater_light({"strength":strength,"direction":afternoon})
		for tick in (5 if visual else 2):
			await process_frame
		map.sample_underwater_optical_time(2.0)
		var runtime: Dictionary = map.underwater_surface_debug_runtime()
		_check(absf(float(runtime.get("view_depth",-1))-depth)<.001 and
			is_equal_approx(float(runtime.get("sun_strength",-1)), strength), tag+" runtime depth and light")
		_check(absf(sun.light_energy-float(sample[2])) < .002, tag+" absolute sun curve")
		var uniforms := {"view_depth": depth,"water_level": level,"sun_strength": strength}
		for mat: ShaderMaterial in materials:
			for param: String in uniforms:
				var value = mat.get_shader_parameter(param)
				var wanted: float = uniforms[param]
				_check(value != null and absf(float(value)-wanted)<.001, tag+" "+param+" "+mat.shader.resource_path)
		if home:
			daylight_reference[tag] = [sun.light_energy,sun.light_color,sun.shadow_opacity,sun.global_basis,
				env.ambient_light_energy]
		elif _check(daylight_reference.has(tag), tag+" available home light"):
			var ref: Array = daylight_reference[tag]
			_check(is_equal_approx(sun.light_energy, ref[0]) and sun.light_color.is_equal_approx(ref[1])
				and is_equal_approx(sun.shadow_opacity,ref[2]) and sun.global_basis.is_equal_approx(ref[3])
				and is_equal_approx(env.ambient_light_energy,ref[4]), tag+" home daylight match")
		print("[%s] depth=%s sun=%.4f position=%s color=%s strength=%s" %
			[zone,tag,sun.light_energy,lens.global_position,sun.light_color,strength])
		if visual:
			await _save_image("depth-"+tag+".jpg", SHOT_SIZE, intensity)
	if visual and intensity.size() == 5:
		# Compare the same framing. Across different depths the geometry may
		# change, so do not require the 50 m road to be darker than open water.
		_check(intensity["depth-25.jpg"] > intensity["depth-25-weak.jpg"]
			and intensity["depth-25-weak.jpg"] > intensity["depth-25-night.jpg"],
			"rendered daylight, weak sun and night ordered: "+str(intensity))
		print("[%s] rendered luminance %s" % [zone,intensity])
	if visual:
		lens.look_at_from_position(base+Vector3.DOWN*50.0,base+Vector3.DOWN*50.0+Vector3(.25,.92,-.3))
		map.configure_underwater_light({})
		map.sample_underwater_optical_time(2.0)
		for tick in 4:
			await process_frame
		await _save_image("surface-up.jpg", SHOT_SIZE)
		lens.look_at(lens.global_position+forward)
	map.set_process(was_processing)
	map.configure_underwater_light({})
	if visual and OS.get_environment("CITY_DEPTH_MOVIE") == "1" and _check(
			DirAccess.make_dir_recursive_absolute(folder.path_join("descent")) == OK, "descent output"):
		for frame in 96:
			lens.global_position = base+Vector3.DOWN*lerpf(5.0,50.0,smoothstep(0.0,1.0,frame/95.0))
			if frame == 0:
				for tick in 5:
					await process_frame
			await process_frame
			await _save_image("descent/%04d.jpg" % frame, SHOT_SIZE)
	lens.global_transform = old_pose
	lens.fov = old_fov
	if lamp != null:
		lamp.visible = old_lamp
	diver.visible = old_diver
	await process_frame


func _test_zone() -> void:
	var packed := load("res://scenes/underwater/offshore/%s.tscn" % zone) as PackedScene
	if not _check(packed != null, "load map"):
		return
	region = packed.instantiate() as Region
	if not _check(region != null, "production offshore region"):
		return
	root.add_child(region)
	region.dive_controller.set_process(false)
	region.dive_controller.set_physics_process(false)
	camera = region.get_node("Camera") as Camera3D
	review = region.get_meta("review", {})
	if not _check(review.has_all(["depth", "route", "pois", "views"]), "review metadata"):
		return
	ground = Vector3.DOWN * float(review.depth)
	route.clear()
	for waypoint: Array in review.route:
		route.append(_point(waypoint))
	if not _check(route.size() >= 2 and route[0].distance_to(Vector3(0,-4.8,34)) < .01,
			"route starts at the centre dive entry"):
		return
	_check(region.map_id == "dive_offshore_" + zone, "map_id")
	_check(review.pois.size() >= 4 and review.views.size() >= TRACKS, "landmarks and viewpoints")
	region.air.gear_level = 1
	await physics_frame
	await physics_frame
	preload("res://tools/check_city_waterlife.gd").check(region, zone, _check)
	_test_fish()
	detail = region.get_node_or_null("Detail")
	if not _check(detail != null and detail.has_method("force_level")
			and detail.has_method("update_for") and detail.has_method("counts"), "LOD controller"):
		return
	_test_lods()
	_check_road_falls()
	detail.force_level(-1)
	detail.update_for(camera.global_position)
	await _entries()
	_traverse()
	_test_lamp()
	if visual and _check(DirAccess.make_dir_recursive_absolute(folder) == OK, "lamp output"):
		await _lamp_review()
	region.abort_to_surface()
	_check(region.phase == "surface", "controller reset")
	await _depth_review(region, false)
	_test_reef()
	preload("res://tools/check_city_gardens.gd").check(region, zone, _check)
	if visual and _check(DirAccess.make_dir_recursive_absolute(folder) == OK, "create " + folder):
		await _render()


func _test_reef() -> void:
	var reef := region.get_node_or_null("HomeReef") as Node3D
	if not _check(reef != null and reef.is_visible_in_tree(), "home reef present"):
		return
	_check(reef.find_children("*", "CollisionObject3D", true, false).is_empty(), "visual reef only")
	# Assert actual Mesh identity with the three home packs, independent of node names.
	var packs := {}
	var totals := {"lagoon_reef":0, "tidepool":0, "meadow":0}
	for key: String in totals:
		var library := load("res://assets/models/underwater/%s.glb" % key) as PackedScene
		var source := library.instantiate()
		for part: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
			packs[part.mesh] = key
		source.free()
	var atlases := [Seaweed.RIBBON_ATLAS, Seaweed.KELP_ATLAS, Seaweed.MOSS_ATLAS]
	var plants := [0,0,0]
	var ledges := 0
	var clearance := INF
	var materials := {}
	for child in reef.get_children():
		if child is MultiMeshInstance3D:
			var batch := (child as MultiMeshInstance3D).multimesh
			if not _check(batch != null and batch.instance_count > 0 and packs.has(batch.mesh),
					str(child.name)+" original home mesh"):
				continue
			var group: String = packs[batch.mesh]
			totals[group] += batch.instance_count
			var mat := child.material_override as ShaderMaterial
			_check(mat != null and mat.shader == load("res://shaders/%s.gdshader" % group),
				str(child.name)+" home reef shader")
			materials[mat] = true
		elif child is Seaweed:
			var patch := child as Seaweed
			var s := patch.statistics()
			_check(not patch.wall_attach, str(patch.name)+" no random facade growth")
			if str(patch.name).begins_with("Ledge_"):
				ledges += 1
				_check(patch.kind == Seaweed.Kind.RIBBON, "home ribbon on ledge")
				print("[",zone,"] native ledge ",patch.name," count=",s.placed)
				for root_pos: Vector3 in s.plant_roots:
					_check(absf(root_pos.y - (patch.global_position.y - .4)) < .20, "ledge elevation")
			var visible_plants: int = s.lod_visible[0]+s.lod_visible[1]+s.lod_visible[2]
			if not _check(s.placed > 0 and visible_plants == s.placed and patch.is_visible_in_tree()
					and patch.get_child_count() == s.chunks*3, str(patch.name)+" rooted LOD plants"):
				continue
			plants[patch.kind] += s.placed
			var cards := patch.get_child(0) as MultiMeshInstance3D
			var mat := cards.material_override as ShaderMaterial
			_check(mat != null and mat.shader == Seaweed.SHADER and mat.get_shader_parameter("atlas")
				== atlases[patch.kind], str(patch.name)+" home atlas")
			materials[mat] = true
			if patch.kind == Seaweed.Kind.KELP:
				for root_pos: Vector3 in s.plant_roots:
					var xz := Vector2(root_pos.x,root_pos.z)
					for i in range(1,route.size()):
						var a := Vector2(route[i-1].x,route[i-1].z)
						var b := Vector2(route[i].x,route[i].z)
						var closest := a if a == b else Geometry2D.get_closest_point_to_segment(xz,a,b)
						clearance = minf(clearance,xz.distance_to(closest))
	var beds := 0
	for group in ["OuterReef", "Reef"]:
		for marker in region.get_node(group).get_children():
			if marker.has_meta("habitat"):
				beds += 1
	_check(beds > 300 and int(reef.get("supported_beds")) >= .90 * beds and totals.meadow >= beds and totals.lagoon_reef > 30, "home beds populated")
	var expected: Dictionary = reef.get("stats")
	for key: String in totals:
		_check(totals[key] > 0 and totals[key] == expected.get(key), key+" live colony count")
	_check(ledges == 2, "both ledges bound to buildings")
	_check(plants[0] > 0 and plants[1] > 0 and clearance >= 2.4, "ribbons and giant kelp off route")
	for mat: ShaderMaterial in materials:
		_check(mat != null and mat.get_shader_parameter("water_level") == region.dive_water_level()
			and mat.get_shader_parameter("sun_strength") == 1.0, "reef waterline and sun")
	print("[",zone,"] reef ",totals," ribbons/kelp/moss ",plants," min kelp route distance ",clearance)


func _test_fish() -> void:
	var total := 0
	var groups := 0
	var species := {}
	var paths := 0
	var space := region.get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	probe.shape = sphere
	probe.collision_mask = 1
	for path in region.get_node("Life").get_children():
		if not path is Path3D:
			continue
		var school := path.get_node_or_null("School") as FishPathEmitter
		var label := str(path.name)
		if not _check(school != null, label+" emitter"):
			continue
		var stats := school.statistics()
		var count := int(stats.count)
		var length := float(stats.body_length)
		paths += 1
		total += count
		groups += int(stats.school_count)
		species[stats.species] = true
		_check(stats.has_path and stats.loop and stats.path_length >= 20.0, label+" closed route")
		_check(stats.school_size > 1 and stats.school_count*stats.school_size == count,
			label+" complete schools")
		_check(stats.school_overlaps == 0, "%s spacing rejects %d" % [label,stats.school_overlaps])
		var active: Array = stats.lod_visible
		_check(active[0]+active[1]+active[2] == count, label+" each fish assigned one LOD")
		# Check actual positions as well as the emitter's rejection-sampling
		# metric. Include neighbours from other groups moving on the same path.
		sphere.radius = .55*length
		var nearest := INF
		var hits := 0
		for t: float in [0.0, 3.7, 8.0, 15.0, 22.5, 30.0, 45.0, 60.0]:
			var points := school.agent_world_positions(t)
			if not _check(points.size() == count, "%s positions t=%.1f" % [label,t]):
				continue
			for i in count:
				var point := points[i]
				probe.transform = Transform3D(Basis.IDENTITY,point)
				if not space.intersect_shape(probe,1).is_empty():
					hits += 1
				for j in i:
					nearest = minf(nearest, point.distance_squared_to(points[j]))
		nearest = sqrt(nearest)
		_check(nearest >= .12*length, "%s min centre separation %.3f m" % [label,nearest])
		_check(hits == 0, "%s fish near solids %d" % [label,hits])
		print("[%s] %s %s groups=%d fish=%d separation=%.3fm overlaps=%d solid_hits=%d" %
			[zone,label,stats.species,stats.school_count,count,nearest,stats.school_overlaps,hits])
	_check(paths == 7 and species.size() >= 6, "seven populated fish paths")
	_check(groups >= int({"w1":47, "s1":52, "e1":48, "n1":46}[zone]), "landmark shoals")
	print("[%s] fish routes=%d species=%d schools=%d fish=%d" % [zone,paths,species.size(),groups,total])


func _triangles(mesh: ArrayMesh) -> int:
	var indices := 0
	for surface in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			return 0
		var entries := mesh.surface_get_array_index_len(surface)
		if entries <= 0:
			entries = mesh.surface_get_array_len(surface)
		if entries <= 0 or entries%3 != 0:
			return 0
		indices += entries
	return int(indices/3.0)


func _physics_state(component: Node3D) -> Array:
	# Keep shape identity and position, including what was intentionally absent.
	var state := []
	for child in component.find_children("*","CollisionShape3D",true,false):
		var collider := child as CollisionShape3D
		var body := collider.get_parent() as CollisionObject3D
		state.append([body.get_rid(), body.collision_layer, body.collision_mask,
			collider.shape, collider.disabled, collider.global_transform])
	return state



func _check_road_falls() -> void:
	var floor_body := region.get_node("Floor") as StaticBody3D
	var probes: Array = floor_body.get_meta("road_probes", [])
	var space := region.get_world_3d().direct_space_state
	var max_drop := 0.0
	var count := 0
	_check(probes.size() == {"w1":14, "s1":17, "e1":17, "n1":14}[zone] and floor_body.get_node("Collision").shape is ConcavePolygonShape3D,
		"open sand mesh and populated damage sites")
	for row: Array in probes:
		var bottom := float(row[1][1])
		var lip := float(row[3][1])
		max_drop = maxf(max_drop, lip-bottom)
		_check(lip-bottom >= .449 and lip-bottom <= 1.201 and -bottom < region.max_depth_m,
			str(row[0]) + " shallow decorative road")
		var entry := Vector3(row[1][0],lip+1.4,row[1][2])
		# Cross the long axis at swimming height in both directions.
		var delta := Vector3(row[3][0]-entry.x, 0, row[3][2]-entry.z)
		var run := Vector3(delta.x,0,0) if absf(delta.x)>absf(delta.z) else Vector3(0,0,delta.z)
		var a := entry - run
		var b := entry + run
		_check(region._clear(a,b) and region._clear(b,a), str(row[0]," blocked road ",a," -> ",b))
		var floor_hit := 0.0
		var down := Vector3(entry.x,bottom+1.1,entry.z)
		_check(region._clear(entry,down) and region._clear(down,entry),
			str(row[0]," vertical pocket clearance ",entry," -> ",down))
		_check(not region._clear(down,down+Vector3.DOWN*2.0), str(row[0]," stops diver at bottom"))
		for i in range(1,4):
			var p := Vector3(row[i][0],row[i][1],row[i][2])
			var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x,lip+3.5,p.z),p+Vector3.DOWN*.45,1)
			var hit := space.intersect_ray(ray)
			if not _check(not hit.is_empty(), str(row[0]," missing support ",i," at ",p)):
				continue
			var actual: Vector3 = hit.position
			var body: StaticBody3D = hit.collider
			_check(body.get_parent().name == row[0] and absf(actual.y-p.y)<.015,
				str(row[0]," target ",i," at ",p," got ",body.get_parent().name," ",actual))
			if i == 1:
				floor_hit = actual.y
			if i == 3:
				var measured := actual.y-floor_hit
				_check(measured >= .449 and measured <= 1.201, str(row[0]," measured drop ",measured))
			if i == 2:
				_check(absf(hit.normal.y) < .98, str(row[0]," slab is tilted"))
			count += 1
	print("[",zone,"] roads=",probes.size()," contacts=",count," deepest=",max_drop)


func _test_lods() -> void:
	components.clear()
	example = null
	var initial := {}
	var types := {}
	var samples: Array[Mesh] = []
	for node in region.find_children("*","Node3D",true,false):
		if not node.scene_file_path.begins_with("res://scenes/underwater/submerged_city/"):
			continue
		var component := node as Node3D
		var kind := component.scene_file_path.get_file().get_basename()
		var layers := component.get_node("Visual").find_children("*","MeshInstance3D",true,false)
		if kind in ["flats", "office", "shop", "condo", "block"]:
			var frame := component.get_node_or_null("EntryFrame") as MeshInstance3D
			var sill := component.get_node_or_null("Threshold") as MeshInstance3D
			if _check(frame != null and sill != null, str(node.name)+" finished entrance"):
				var bounds := frame.transform * frame.get_aabb()
				var step := sill.transform * sill.get_aabb()
				_check(is_equal_approx(bounds.position.y, .5) and is_equal_approx(bounds.end.y, 2.9)
					and is_equal_approx(step.position.y, .5) and bounds.size.x >= 4.2
					and step.size.x > 4.0 and step.end.y < .59, str(node.name)+" slab, jambs and lintel")
		if not _check(layers.size() == 1, str(node.name)+" one continuous mesh instance"):
			continue
		var mi := layers[0] as MeshInstance3D
		var limits: Vector2 = component.get_meta("lod_range",Vector2.ZERO)
		_check(limits in [Vector2(42,94),Vector2(22,50)], str(node.name)+" LOD ranges")
		if kind == EXAMPLES[zone] and example == null:
			example = mi
			_check(limits == Vector2(42,94), kind+" architectural ranges")
		components.append(component)
		types[kind] = true
		initial[component] = {"mesh": mi, "transform": mi.global_transform,
			"material": mi.material_override, "physics": _physics_state(component)}
	if not _check(not components.is_empty() and example != null, "populated district and test building"):
		return
	var cache := {}
	var totals := [0,0,0]
	var reference := AABB()
	for level in 3:
		detail.force_level(level)
		detail.update_for(camera.global_position)
		var expected := [0,0,0]
		expected[level] = components.size()
		_check(detail.counts() == expected, "all components at LOD%d" % level)
		for component in components:
			var row: Dictionary = initial[component]
			var mi: MeshInstance3D = row.mesh
			var label := "%s LOD%d " % [component.name,level]
			_check(_physics_state(component) == row.physics, label+"physics unchanged")
			if not _check(mi.is_visible_in_tree() and mi.mesh is ArrayMesh
					and mi.global_transform == row.transform, label+"visible and anchored"):
				continue
			_check(mi.material_override is ShaderMaterial and mi.material_override == row.material,
				label+"stable shader")
			if not cache.has(mi.mesh):
				cache[mi.mesh] = _triangles(mi.mesh)
			var triangles: int = cache[mi.mesh]
			var box := mi.global_transform * mi.get_aabb()
			if level == 0:
				row.bounds = box
				if mi == example:
					reference = box
			var original: AABB = row.get("bounds",AABB())
			_check(box.intersects(original) and box.size.length() >= original.size.length()*.6
				and box.get_center().distance_to(original.get_center()) <= original.size.length()*.25,
				label+"silhouette retained")
			_check(triangles > 0 and (level == 0 or triangles < int(row.get("triangles",0))),
				label+"decreasing triangles: %d" % triangles)
			row.triangles = triangles
			totals[level] += triangles
		samples.append(example.mesh)
	detail.force_level(-1)
	_test_distance(reference,samples)
	print("[%s] LOD types=%d instances=%d scene triangles=%s" %
		[zone,types.size(),components.size(),totals])


func _test_distance(box: AABB, meshes: Array[Mesh]) -> void:
	# Distances are from the original box's front face. Test both sides
	# of each 3 m hold interval on departure and on approach.
	var previous := camera.global_position
	var front := box.get_center()
	front.z = box.end.z
	for step: Array in [[5.0,0], [44.9,0], [45.1,1], [96.9,1], [97.1,2],
			[91.1,2], [90.9,1], [39.1,1], [38.9,0]]:
		camera.global_position = front + Vector3.BACK*float(step[0])
		detail.update_for(camera.global_position)
		_check(example.is_visible_in_tree() and example.mesh == meshes[step[1]],
			"%s distance %.1f m expected LOD%d" % [example.name,step[0],step[1]])
	camera.global_position = previous
	detail.update_for(previous)
	print("[%s] %s automatic LOD 0/1/2/1/0 with 3m hysteresis" % [zone,example.name])


func _entries() -> void:
	# Leave centre entry in swim phase. The first move on the route then
	# starts where the fixed-step entry actually ended, without a teleport.
	var entered := 0
	for x in [-24, 24, 0]:
		for z in [18, 50, 34]:
			var target := Vector3(x, -4.8, z)
			var label := "entry " + str(target)
			region.abort_to_surface()
			if not _check(region.begin_dive(Vector3(x,0,z)), label + " accepted"):
				continue
			# _verify_entry() awaits the two physics submissions internally.
			for tick in 3:
				await physics_frame
			if not _check(region.entry_verified, label + " capsule sweep"):
				continue
			for tick in 54:
				if region.phase != "enter":
					break
				region.phase_machine.tick(1.0/30.0)
			if _check(region.phase == "swim" and region.diver_pos.distance_to(target) <= .08,
					label + " reached " + str(region.diver_pos)):
				entered += 1
	print("[", zone, "] entries ", entered, "/9, phase ", region.phase,
		", start ", region.diver_pos)


func _traverse() -> void:
	var length := 0.0
	var worst := 0.0
	var consumed := 0.0
	# First check a negative control. A clear route with no solid world would
	# otherwise pass the two-way movement test.
	_check(not region._clear(ground + Vector3.UP*6.0, ground + Vector3.DOWN*2.0), "floor stops capsule")
	var world := region.get_world_3d().direct_space_state
	var solid_hits := 0
	for item: Array in review.pois:
		var p := _point(item[1])
		var query := PhysicsRayQueryParameters3D.create(Vector3(p.x,-0.1,p.z), Vector3(p.x,ground.y+.05,p.z),1)
		if not world.intersect_ray(query).is_empty():
			solid_hits += 1
	_check(solid_hits >= 4, "physical landmarks above sand: %d" % solid_hits)
	var root_group := region.get_node("Landmarks")
	var rendered := 0
	for scene in root_group.get_children():
		var instance := scene.get_node("Visual").get_child(0) as MeshInstance3D
		if instance and instance.get_active_material(0) is ShaderMaterial:
			rendered += 1
	_check(rendered > 0 and rendered == root_group.get_child_count(), "all landmark shaders bound")
	_check(region.get_node("Life").get_child_count() >= 5, "shoals and particulates")
	for direction in [1, -1]:
		for j in range(1, route.size()):
			var i: int = j if direction > 0 else route.size()-1-j
			var a: Vector3 = route[i-direction]
			var b := route[i]
			var label := "segment %s -> %s" % [a,b]
			_check(region._clear(a,b), label + " blocked in capsule sweep")
			var distance := a.distance_to(b)
			_check(distance > .01, label + " nonzero")
			var steps := maxi(1, ceili(distance / .32))
			var drift := 0.0
			for step in range(1, steps+1):
				var delta := region.dive_move((b-a)/steps)
				length += delta.length()
				var duration := delta.length() / Region.Controller.CRUISE_SPEED
				consumed += duration * float(region.air.drain_rate(-region.diver_pos.y, true, false))
				var expected := a.lerp(b, float(step)/steps)
				drift = maxf(drift, region.diver_pos.distance_to(expected))
			# Movement in this test runs without idle frames. Update at each
			# waypoint so actual distance choices are exercised on the return too.
			detail.update_for(region.diver_pos)
			var buckets: Array = detail.counts()
			_check(buckets[0]+buckets[1]+buckets[2] == components.size(), label+" automatic LOD")
			worst = maxf(worst, drift)
			_check(drift < .08, "%s dive_move drift %.3f m, actual %s" % [label,drift,region.diver_pos])
	_check(consumed > 0.0 and consumed < region.air.MAX, "cruise oxygen budget")
	print("[%s] gear 1 cruise estimate %.2f / 100, %d solid landmarks" % [zone, consumed, solid_hits])
	_check(region.diver_pos.distance_to(route[0]) < .08, "returned to entry")
	print("[%s] swim %d segments each way, actual %.2f m, max error %.4f m, end %s" % [
		zone, route.size()-1, length, worst, region.diver_pos])


func _render() -> void:
	camera.make_current()
	var water := region.get_node("Water") as Node3D
	var env := (region.get_node("WorldEnvironment") as WorldEnvironment).environment
	var fog := env.fog_enabled
	var fog_volume := env.volumetric_fog_enabled
	var surface := water.visible
	var fog_pass := camera.get_node_or_null("WaterFogPass") as MeshInstance3D
	if not _check(fog_pass != null and fog_pass.is_visible_in_tree(), "screen fog before plans"):
		return
	var diver := region.get_node("DiverVisual") as Node3D
	var previous_diver_visibility := diver.visible
	var sun := region.get_node("Sun") as DirectionalLight3D
	var shadow_distance := sun.directional_shadow_max_distance
	sun.directional_shadow_max_distance = 900.0
	var life = region.get_node("Life")
	life.set_process(false)
	life.hide()
	water.hide()
	fog_pass.hide()
	diver.hide()
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	var lens := camera
	atlas = SubViewport.new()
	atlas.size = ATLAS_SIZE
	atlas.msaa_3d = Viewport.MSAA_2X
	atlas.world_3d = region.get_world_3d()
	atlas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(atlas)
	camera = Camera3D.new()
	atlas.add_child(camera)
	camera.make_current()
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	detail.force_level(0)
	detail.update_for(camera.global_position)
	# Top and full fit the north/south extent; the 4:3 side margins show
	# adjacent streets. The tilted view fits the diagonal and roof heights.
	await _ortho("top", 180.0)
	await _ortho("iso", 218.0)
	await _ortho("full", 528.0)
	var reef := region.get_node_or_null("HomeReef") as Node3D
	if reef != null:
		reef.hide() # Isolate the building during its three LOD catalogue plates.
	if example != null:
		await _capture_lods()
	if OS.get_environment("CITY_CATALOG") == "1":
		await _catalog()
	if reef != null:
		reef.show()
	camera = lens
	atlas.queue_free()
	atlas = null
	env.fog_enabled = fog
	env.volumetric_fog_enabled = fog_volume
	sun.directional_shadow_max_distance = shadow_distance
	life.set_process(true)
	life.show()
	water.visible = surface
	fog_pass.show()
	_check(fog_pass.is_visible_in_tree() and not env.fog_enabled, "single fog pass restored")
	root.size = SHOT_SIZE
	camera.set_perspective(60.0, .1, 1000.0)
	detail.force_level(-1)
	detail.update_for(camera.global_position)
	if movie and not _check(DirAccess.make_dir_recursive_absolute(folder.path_join("frames")) == OK,
			"create frame folder"):
		return
	var recorded := 0
	for i in review.views.size():
		var pair: Array = review.views[i]
		var target := _point(pair[1])
		var rail := _rail(_point(pair[0]), target)
		if not _check(rail.size() == 2, "safe camera path for view %d" % (i+1)):
			continue
		print("[", zone, "] view ", i+1, " ", rail[0], " -> ", rail[1], " target ", target)
		camera.look_at_from_position(rail[0], target, Vector3.UP)
		for tick in 4:
			await process_frame
		var buckets: Array = detail.counts()
		_check(buckets[0]+buckets[1]+buckets[2] == components.size(), "visual LOD assignment")
		print("[%s] view %d automatic LOD counts %s" % [zone,i+1,buckets])
		await _save_image("view_%02d.jpg" % (i+1), SHOT_SIZE)
		if movie and i < TRACKS:
			recorded += await _film_rail("frames",i,rail,target)
		if reef_movie and reef != null:
			await _reef_plates(reef,i+1,rail,target)
	if movie:
		_check(recorded == TRACKS*SHOT_FRAMES, "all movie frames")
		print("[", zone, "] recorded ", recorded, " frames at 24 fps")
	if reef_movie and reef != null and _check(
			DirAccess.make_dir_recursive_absolute(folder.path_join("reef")) == OK,"reef output"):
		var views: Array = reef.get("review_views")
		var frames := 0
		for i in views.size():
			var target := _point(views[i][1])
			var rail := _rail(_point(views[i][0]), target)
			if not _check(rail.size() == 2, "safe reef camera path %d" % (i+1)):
				continue
			print("[",zone,"] reef shot ",i+1," ",rail," target ",target)
			await _reef_plates(reef,review.views.size()+i+1,rail,target)
			frames += await _film_rail("reef",i,rail,target)
		_check(views.size() == 2 and frames == 2*SHOT_FRAMES, "both reef tracks")
	var waterlife := OS.get_environment("WATERLIFE_REVIEW")
	if waterlife in ["plates", "movie"]:
		await _waterlife_review(waterlife == "movie")
	if OS.get_environment("CITY_GARDEN_SWEEP") == "1":
		await _garden_sweep()
	var roads := OS.get_environment("CITY_ROAD_REVIEW")
	if roads in ["plates","movie"]:
		await _road_review(roads == "movie")
	diver.visible = previous_diver_visibility


func _road_review(film: bool) -> void:
	# Match these rails before and after a change. Coordinates are relative to sand.
	var rails: Array = {
		"w1": [[[-13,12,37],[-4,9,40],[1,0,29]], [[31,6,-1],[26,4,-9],[28,-.6,-18]]],
		"s1": [[[4,11,33],[16,10,36],[18,0,26]], [[49,12,16],[48,9,11],[48,-1,1]]],
		"e1": [[[1,8,3],[-3,5,-3],[0,-.9,-11]], [[-4,8,62],[3,6,57],[0,0,46]]],
		"n1": [[[-52,18,0],[-47,15,-7],[-45,5,-18]], [[44,12,29],[50,10,25],[48,5,15]]],
	}[zone]
	if not _check(DirAccess.make_dir_recursive_absolute(folder.path_join("roads")) == OK, "road folder"):
		return
	for i in rails.size():
		var track: Array = rails[i]
		var start := _point(track[0])
		var end := _point(track[1])
		var target := _point(track[2])
		_check(region._clear(start, end) and region._clear(end, start), "road camera path %d" % i)
		for frame in (96 if film else 3):
			var t := float(frame) / (95.0 if film else 2.0)
			camera.look_at_from_position(start.lerp(end, smoothstep(0.0,1.0,t)), target, Vector3.UP)
			if frame == 0:
				for tick in 5:
					await process_frame
			await process_frame
			if not await _save_image("roads/%04d.jpg" % (i*96 + frame), SHOT_SIZE):
				return


func _garden_sweep() -> void:
	# Travel along the boundary rather than dollying straight into one plant.
	# At 24 Hz, 576 frames cover a full main wave of the slow ribbon shader.
	var route_view: Array = {
		"w1":[[-26,6.4,17],[0,6.1,17],[-24,3.3,9],[-2,3,9]],
		"s1":[[-21,5.4,14.5],[-10,4.8,15],[-21,1.5,5],[-16,1.5,11]],
		"e1":[[0,4.4,19],[0,4,-3],[6.3,1.5,15],[7.6,1.9,1]],
		"n1":[[-4,10.4,13],[-4,10.4,-9],[3,7.3,11],[2,7.4,-6]],
	}[zone]
	if not _check(DirAccess.make_dir_recursive_absolute(folder.path_join("sweep")) == OK, "sweep folder"):
		return
	var start := _point(route_view[0])
	var end := _point(route_view[1])
	if not _check(region._clear(start,end) and region._clear(end,start), "garden sweep camera clearance"):
		return
	for frame in 576:
		var t := .5-.5*cos(TAU*frame/576.0)
		var target := _point(route_view[2]).lerp(_point(route_view[3]), t)
		camera.look_at_from_position(start.lerp(end, t),target,Vector3.UP)
		await process_frame
		if not await _save_image("sweep/%04d.jpg" % frame, SHOT_SIZE):
			return


func _film_rail(directory: String, index: int, rail: PackedVector3Array, target: Vector3) -> int:
	var recorded := 0
	for frame in SHOT_FRAMES:
		var t := float(frame)/(SHOT_FRAMES-1)
		var pose := rail[0].lerp(rail[1], t*t*(3.0-2.0*t))
		camera.look_at_from_position(pose, target, Vector3.UP)
		await process_frame
		if await _save_image("%s/%04d.jpg" % [directory,index*SHOT_FRAMES+frame], SHOT_SIZE):
			recorded += 1
	return recorded


func _reef_plates(reef: Node3D, index: int, rail: PackedVector3Array, target: Vector3) -> void:
	# Let distance-based seaweed cards settle first. Keep camera and simulation
	# at a common instant, toggling only the previously absent home layer.
	camera.look_at_from_position(rail[0].lerp(rail[1],.5),target,Vector3.UP)
	detail.update_for(camera.global_position)
	for child in reef.get_children():
		if child is Seaweed:
			(child as Seaweed)._update_lod(true)
	for tick in 4:
		await process_frame
	var old_pause := paused
	paused = true
	for stage in ["before","after"]:
		reef.visible = stage == "after"
		await process_frame
		await _save_image("reef_%s_%02d.jpg" % [stage,index],SHOT_SIZE)
	paused = old_pause


func _capture_lods() -> void:
	# One orthographic framing computed from the original mesh. Hide adjacent
	# blocks for this plate only, then restore them before gameplay shots.
	var hidden: Array[Node3D] = []
	for component in components:
		if component.visible and not component.is_ancestor_of(example):
			hidden.append(component)
			component.hide()
	var box := example.global_transform * example.get_aabb()
	var target := box.get_center()
	camera.look_at_from_position(target + Vector3(85,79,160),target,Vector3.UP)
	var projected := camera.global_transform.affine_inverse() * box
	var factor := float(ATLAS_SIZE.y)/ATLAS_SIZE.x
	camera.set_orthogonal(maxf(projected.size.y,projected.size.x*factor)*1.16,1.0,1400.0)
	for level in 3:
		detail.force_level(level)
		detail.update_for(camera.global_position)
		for tick in 3:
			await process_frame
		_check(example.is_visible_in_tree() and detail.counts()[level] == components.size(),
			"comparison plate LOD%d" % level)
		await _save_image("%s-lod%d.png" % [zone,level],ATLAS_SIZE)
	for component in hidden:
		component.show()


func _catalog() -> void:
	# Isolate one instance of every distinct component for the LOD proof.
	# Frame against the full-detail box at all distances for a fair comparison.
	var size := Vector2i(640,480)
	atlas.size = size
	var floor_mesh := region.get_node("Floor/Mesh") as MeshInstance3D
	var was_visible := floor_mesh.visible
	var visible_before: Array[Node3D] = []
	floor_mesh.hide()
	for part in components:
		if part.visible:
			visible_before.append(part)
			part.hide()
	for part in visible_before:
		var key := part.scene_file_path.get_file().get_basename()
		if catalogued.has(key):
			continue
		catalogued[key] = true
		part.show()
		detail.force_level(0)
		var visual_part := part.get_node("Visual").get_child(0) as MeshInstance3D
		var box := visual_part.global_transform * visual_part.get_aabb()
		var target := box.get_center()
		var offset := part.global_basis * Vector3(88,85,162)
		camera.look_at_from_position(target+offset,target,Vector3.UP)
		var projected := camera.global_transform.affine_inverse() * box
		camera.set_orthogonal(maxf(projected.size.y,projected.size.x*.75)*1.12,.2,1200.0)
		for level in 3:
			detail.force_level(level)
			await process_frame
			await process_frame
			await _save_image("asset-%s-%d.jpg" % [key,level],size)
		part.hide()
	for part in visible_before:
		part.show()
	floor_mesh.visible = was_visible
	atlas.size = ATLAS_SIZE
	print("[%s] catalogued %d unique components so far" % [zone,catalogued.size()])


func _ortho(tag: String, height: float) -> void:
	camera.set_orthogonal(height, 1.0, 1400.0)
	if tag == "iso":
		var target := ground + Vector3.UP*16.0
		camera.look_at_from_position(target + Vector3(240.0,240.0*sqrt(2.0),240.0),
			target, Vector3.UP)
	else:
		camera.look_at_from_position(ground + Vector3.UP*480.0, ground, Vector3.FORWARD)
	for tick in 5:
		await process_frame
	if not await _save_image(tag+".png", ATLAS_SIZE):
		return
	var span := height * float(ATLAS_SIZE.x) / ATLAS_SIZE.y
	var projection := {"pois": [], "route": [], "span": span}
	for item: Array in review.pois:
		var p := _point(item[1])
		var uv := camera.unproject_position(p)
		projection.pois.append([item[0], [uv.x,uv.y], -p.y])
		_check(Rect2(Vector2.ZERO, Vector2(ATLAS_SIZE)).has_point(uv), tag+" POI "+str(item[0]))
	for p in route:
		var uv := camera.unproject_position(p)
		projection.route.append([uv.x, uv.y, -p.y])
	var out := FileAccess.open(folder.path_join(tag+".json"), FileAccess.WRITE)
	if _check(out != null, "open "+tag+".json"):
		out.store_string(JSON.stringify(projection, "  "))
		out.flush()
		_check(out.get_error() == OK, "save "+tag+".json")


func _rail(eye: Vector3, target: Vector3) -> PackedVector3Array:
	# Use a capsule sweep in both directions for the entire dolly, plus
	# sight lines from each end to reject near-field occlusion at the lens.
	var space := region.get_world_3d().direct_space_state
	for lift in [0, 2, 5, 9, 14, 20]:
		var start := eye + Vector3.UP*float(lift)
		if start.y >= -1.0:
			continue
		var forward := start.direction_to(target)
		var right := forward.cross(Vector3.UP).normalized()
		var travel := minf(start.distance_to(target)*.23, 7.5)
		for side in [.25, -.25, 0.0]:
			var desired: Vector3 = start + (forward+right*float(side))*travel
			var end := region.dive_camera_clip(start, desired, .72)
			if start.distance_to(end) < .55 or not region._clear(start,end) or not region._clear(end,start):
				continue
			var clear := true
			for p: Vector3 in [start, end]:
				var to := p.lerp(target, minf(.44, 6.0/p.distance_to(target)))
				var ray := PhysicsRayQueryParameters3D.create(p,to,1)
				if not space.intersect_ray(ray).is_empty():
					clear = false
			if clear:
				return PackedVector3Array([start, end])
	return PackedVector3Array()


func _save_image(path: String, size: Vector2i, intensity: Dictionary = {}) -> bool:
	await RenderingServer.frame_post_draw
	var img := atlas.get_texture().get_image() if atlas != null else root.get_texture().get_image()
	if not _check(img != null and not img.is_empty() and img.get_size() == size,
			"read "+path+" "+str(size)):
		return false
	if path.begins_with("depth-"):
		var total := 0.0
		var samples := 0
		for y in range(8,size.y,16):
			for x in range(8,size.x,16):
				total += img.get_pixel(x,y).get_luminance()
				samples += 1
		intensity[path] = total/samples
		_check(float(intensity[path])>.001 and float(intensity[path])<.999, "valid exposure "+path)
	var dest := folder.path_join(path)
	var status := img.save_png(dest) if path.ends_with(".png") else img.save_jpg(dest, .96)
	return _check(status == OK, "write "+path)


# WATERLIFE_REVIEW=plates or movie. Record the production effect at the real
# waterline. Hold scene animation, camera and simulation phase for A/B pairs.
func _waterlife_review(film: bool) -> void:
	var layer = region.get_node("Life/WaterLife")
	var lamp := camera.get_node("DiveLamp") as SpotLight3D
	var saved_lamp := lamp.visible
	var saved_mode := paused
	var count := 0
	if not _check(DirAccess.make_dir_recursive_absolute(folder.path_join("drift")) == OK, "drift output"):
		return
	camera.fov = 53
	for shot in 2:
		var source: Vector3 = layer.sites[0]
		var target := source + Vector3.UP*2.0
		var start := source + Vector3(0,3.4,6)
		if zone == "w1":
			start = source + Vector3(2.3,2.8,4.5)
			target = source + Vector3.UP*1.5
		if zone == "s1":
			start = source + Vector3(3.1,2.85,5.2)
		if shot == 1:
			match zone:
				"w1":
					source = layer.sites[1]
					start = source + Vector3(2.5,2.85,3.0)
					target = source + Vector3.UP*1.36
				"s1":
					source = layer.get_node("ReturnBubbles").position
					start = source + Vector3(-3.55,1.4,7.29)
					target = source + Vector3.UP*1.8
				"e1":
					source = layer.sites[1]
					start = source + Vector3(1.72,1.95,2.98)
					target = source + Vector3.UP*1.7
				"n1":
					source = layer.sites[3]
					start = source + Vector3(1.3,3.4,6)
					target = source + Vector3.UP*2.35
		var rail := _rail(start, target)
		if not _check(rail.size() == 2, "drift rail "+zone):
			continue
		for light in ([1.0,0.0] if shot == 0 else [1.0]):
			camera.look_at_from_position(start,target,Vector3.UP)
			region.configure_underwater_light({"strength": light})
			lamp.visible = false
			for tick in 6:
				await process_frame
			paused = true
			var tag := "drift/%d-%s-" % [shot,"day" if light > 0 else "dark"]
			for stage in ["off","on","lamp"]:
				layer.visible = stage != "off"
				lamp.visible = stage == "lamp"
				await process_frame
				await _save_image(tag+stage+".png",SHOT_SIZE)
			paused = saved_mode
			lamp.visible = false
		if shot == 0:
			region.configure_underwater_light({})
			# Real elapsed time per submitted frame, not the fixed physics dt.
			for enabled in [false,true]:
				layer.visible = enabled
				for tick in 6:
					await process_frame
				var begin := Time.get_ticks_usec()
				for tick in 18:
					await process_frame
				var wall_ms := (Time.get_ticks_usec()-begin)/18000.0
				var active := 0
				for batch: MultiMeshInstance3D in layer.get_children():
					if batch.is_visible_in_tree():
						var mm := batch.multimesh
						active += mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
				print("[%s] waterlife=%s wall_ms=%.3f calls=%d instances=%d" % [zone,enabled,
					wall_ms, RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), active])
		if film:
			if zone == "e1" and shot == 1:
				region.configure_underwater_light({"strength": .07})
			for tick in 5:
				await process_frame
			count += await _film_rail("drift",shot,rail,target)
	if film:
		_check(count == 2*SHOT_FRAMES,"waterlife tracks")
	lamp.visible = saved_lamp
	camera.fov = 60
	region.configure_underwater_light({})
