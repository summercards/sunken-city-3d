extends SceneTree
const PATH := "res://scenes/underwater/sunroom_region.tscn"
var checks := 0
var failures := 0
var scene: Node3D
var report := {}
func _init() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)
func serialized_pose(text: String,node_name: String) -> Transform3D:
	var pattern := RegEx.new()
	pattern.compile('\\[node name="'+node_name+'"[^\\n]*\\]\\ntransform = Transform3D\\(([^\\n]+)\\)')
	var match = pattern.search(text)
	if match == null: return Transform3D.IDENTITY
	var a := match.get_string(1).split(",")
	return Transform3D(Vector3(float(a[0]),float(a[1]),float(a[2])),Vector3(float(a[3]),float(a[4]),float(a[5])),Vector3(float(a[6]),float(a[7]),float(a[8])),Vector3(float(a[9]),float(a[10]),float(a[11])))
func bounds_of(node: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for mesh_node in node.find_children("*","MeshInstance3D",true,false):
		if mesh_node.mesh == null: continue
		var box: AABB = mesh_node.global_transform*mesh_node.mesh.get_aabb()
		bounds=box if first else bounds.merge(box)
		first=false
	return bounds
func shot(tag: String,position: Vector3,target: Vector3) -> void:
	var camera: Camera3D = scene.get_node("Camera")
	camera.global_position=position
	camera.look_at(target)
	camera.make_current()
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image!=null and not image.is_empty(),"real frame "+tag)
	if image!=null and not image.is_empty():
		if tag.begins_with("far-fog-") and tag!="far-fog-north":
			# Outer terrain is fully absorbed: scan for hard colour discontinuities,
			# excluding HUD and allowing a smooth vertical water gradient.
			var worst := 0.0
			for y in range(100,image.get_height()-2,3):
				for x in range(4,image.get_width()-4,4):
					var a := image.get_pixel(x,y)
					for b in [image.get_pixel(x+2,y),image.get_pixel(x,y+2)]:
						worst=maxf(worst,maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b))))
			check(worst<0.025,"far water pixel continuity "+tag+" max="+str(worst))
			report["pixel_continuity_"+tag]=worst
		check(image.save_png("res://outputs/sunroom-underwater-"+tag+".png")==OK,"saved "+tag)
func run() -> void:
	scene=load(PATH).instantiate()
	root.add_child(scene)
	current_scene=scene
	for i in 3: await process_frame
	check(scene.scene_file_path==PATH,"new independent scene")
	var main_text := FileAccess.get_file_as_string("res://scenes/main.tscn")
	var solar_text := FileAccess.get_file_as_string("res://scenes/facilities/solar_cabin.tscn")
	var city: Node3D = scene.get_node("ExistingModels/SunkenCity")
	var base: Node3D = scene.get_node("ExistingModels/SolarCabinBase2")
	var seabed = scene.get_node("ExistingModels/SunkenSeabed")
	# The home map now owns editable local layout wrappers; compare their local
	# transform contracts to the hand-placed source while keeping the source placement
	# and terrain data shared by explicit metadata.
	var city_source_pose := serialized_pose(main_text,"SunkenCity")
	var water_source_pose := serialized_pose(main_text,"Water")
	check(is_equal_approx(city.position.y,43.487442) and city.transform.basis.is_equal_approx(Basis.IDENTITY),"city local pose equals current hand-placed source")
	# 家园海底的基座是本地可编辑包装：横竖放大 3/4/3、抬到 Y=44.123947 是这份地图自己的尺度
	# （用户明确要求保留已调好的组件放大），不再与源场景姿态比对。
	check(base.transform.is_equal_approx(Transform3D(Vector3(3,0,0),Vector3(0,4,0),Vector3(0,0,3),Vector3(-1.9797206,44.123947,1.8911695))),"base keeps the home map 3/4/3 enlargement and lift")
	check(is_equal_approx(scene.get_node("Water").position.y,101.587442) and scene.get_node("Water").transform.basis.is_equal_approx(Basis.IDENTITY),"water surface raised to 101.587442 with identity basis")
	check(city.get_meta("local_layout",false) and seabed.get_meta("local_layout",false),"home scene uses editable local layout wrappers")
	check(is_equal_approx(scene.water_level,101.587442),"sea surface sits exactly 120m above the -18.412558 street datum")
	check(is_equal_approx(scene.target_depth_m,120.0) and is_equal_approx(scene.viewer_min_y,-18.412558) and is_equal_approx(scene.outer_target_depth_m,150.0) and is_equal_approx(scene.outer_viewer_min_y,-48.412558),"inner 120m street datum plus 150m deepened outer basin contract")
	# 2026-11-08 用户要求外圈围高楼。这一圈只新增，不删任何原有实例：
	# 位置归用户所有，与旧矮楼在基座处重叠的地方由他手工取舍。
	var ring_count := 0
	for child in city.get_children():
		if String(child.name).begins_with("tall_"):
			ring_count += 1
	check(ring_count==40,"40 tall canyon instances placed along the rectangle edges")
	check(city.get_child_count()==423,"383 local instances plus 40 canyon = 423, nothing removed")
	# 2026-11-08 之前，本地布局相对 reference 已自带 7 处缺口（用户手工整理时删掉的矮楼），
	# 记录在这里，本次不动它们，也不把缺口当成本轮引入。
	const PRE_EXISTING_LOCAL_GAP := [
		"roof_garden_shell_instance_001", "terraced_tower_instance_001",
		"half_tower_instance_001", "low_foundation_instance_003",
		"cutaway_tenement_instance_003",
		"balcony_tenement_instance_003", "DETAIL2_canal_shell_002",
	]
	var reference: Node3D = load("res://scenes/world/sunken_city.tscn").instantiate()
	var same_path := true
	var components := {}
	var sealed_count := 0
	var interior_count := 0
	for lot in city.get_children():
		var token: String = lot.scene_file_path.get_file().get_basename()
		components[token] = true
		same_path = same_path and lot.scene_file_path == "res://scenes/underwater/tideward/"+token+".tscn"
		same_path = same_path and lot.get_meta("asset_id","") == "SEA-TIDEWARD-"+token.to_upper()
		if lot.has_meta("door"): interior_count += 1
		if lot.get_meta("sealed_interior",false): sealed_count += 1
	var hand_adjusted := 0
	var gap_absent := 0
	for instance in reference.get_children():
		var actual: Node3D = city.get_node_or_null(NodePath(instance.name))
		if instance.name in PRE_EXISTING_LOCAL_GAP:
			gap_absent += 1 if actual==null else 0
			continue
		if actual==null:
			same_path=false
			continue
		same_path = same_path and actual.scene_file_path!=instance.scene_file_path and actual.get_meta("key","")==instance.get_meta("key","")
		# 本地布局的位置归用户所有：他挪过 39 处。只记录数量，不要求等于源场景。
		if not actual.transform.is_equal_approx(instance.transform):
			hand_adjusted += 1
	check(gap_absent==PRE_EXISTING_LOCAL_GAP.size(),"the 7 pre-existing local gaps are unchanged by this round")
	check(same_path and components.size()==62 and sealed_count==48 and interior_count==27,"all home components rebuilt with the same roles and expected access")
	check(hand_adjusted==39,"39 local instances are user hand placement, left untouched (drift stays visible)")
	reference.free()
	check(scene.city_bounds==Rect2(-300,-300,600,600),"600m diameter (600m by 600m) home seabed domain")
	check(scene.terrain_bounds==Rect2(-512,-512,1024,1024),"same full 1024m terrain coverage")
	check(seabed.data.get_region_count()==4 and seabed.vertex_spacing==2.0,"same four-region 2m terrain data")
	check(seabed.data_directory=="res://terrain/sunken_seabed","same terrain source, no regenerated heightmap")
	var minimum := INF
	var maximum := -INF
	var total := 0
	for rz in range(-1,1):
		for rx in range(-1,1):
			var region = seabed.data.get_region(Vector2i(rx,rz))
			check(region!=null,"terrain region "+str(Vector2i(rx,rz)))
			if region==null: continue
			var image: Image = region.height_map
			for y in image.get_height():
				for x in image.get_width():
					var height := image.get_pixel(x,y).r
					minimum=minf(minimum,height)
					maximum=maxf(maximum,height)
					total+=1
	check(total==262144 and is_equal_approx(minimum,-62.0),"same full seabed pixels and -62m minimum")
	check(absf((scene.water_level-minimum)-163.587)<0.05,"maximum terrain depth %.3fm under the raised surface" % (scene.water_level-minimum))
	var bbox := bounds_of(city)
	check(bbox.size.x>=239.0 and bbox.size.z>=239.0,"reused inner city full horizontal mesh coverage")
	var outer_city := scene.get_node_or_null("ExistingModels/OuterCity") as Node3D
	check(outer_city != null, "outer 600m urban expansion node present")
	if outer_city != null:
		var full_box := bbox.merge(bounds_of(outer_city))
		check(full_box.size.x >= 530.0 and full_box.size.z >= 530.0, "full 600m diameter world horizontal coverage (%.1f x %.1f m)" % [full_box.size.x, full_box.size.z])
	var ecological: Node3D = scene.get_node("Ecology")
	check(ecological.get_node("CoralClusters").get_child_count()==32,"32 individually editable coral clusters")
	check(ecological.get_node("FacilityLights").get_child_count()==24,"24 independently editable facility lamps")
	var grounded := 0
	var largest_grounding_delta := 0.0
	for item in scene.grounding_results:
		grounded+=int(item.ok)
		largest_grounding_delta=maxf(largest_grounding_delta,absf(float(item.position[1])-float(item.expected_y)))
	check(grounded==56,"all coral and lights grounded to real surfaces")
	# 用户移动本地楼体后，父场景 grounding_owner 按新真实支撑接地；旧的
	# “启动前后 Y 必须一样”假设不再成立。严格验真实支撑，偏差逐节点保留在报告。
	var grounded_to_real_support := true
	for item in scene.grounding_results:
		var offset := 0.015 if str(item.node).contains("CoralClusters") else 0.01
		grounded_to_real_support = grounded_to_real_support and item.ok and absf(float(item.position[1])-float(item.height)-offset)<0.001
	check(grounded_to_real_support,"all ecology aligns to current real support within 1mm; author-to-support deltas remain reported")
	var lamp_bounds := []
	for assembly in ecological.get_node("FacilityLights").get_children():
		lamp_bounds.append({"name":str(assembly.name),"visual_bounds":str(bounds_of(assembly.get_node("Visual"))),"light_position":str(assembly.get_node("Point").global_position)})
	var lights := 0
	var shadow_lights := 0
	for i in range(1,9):
		var lamp: Node3D = ecological.get_node("FacilityLights/LightAssembly%02d" % i)
		check(lamp.get_node("Point").position.is_equal_approx(Vector3(1.075,6.8,0)),"street light source matches original lens "+str(i))
	for light in ecological.find_children("*","Light3D",true,false):
		lights+=1
		shadow_lights+=int(light.shadow_enabled)
		check(light.light_energy>0 and light.is_visible_in_tree(),"active real lamp "+str(light.name))
	check(lights==24 and shadow_lights<=4,"real underwater lights with bounded shadow cost")
	# 鱼群已换成「路径 + 发射器」系统：旧 10 群 decorative_fish_school 下掉，
	# FishPaths 下每条路线由一个 Path3D + Emitter 带动一组或多组观赏鱼。
	# ⚠️ 变换一律走 agent_transforms()：headless 是 dummy renderer，
	#    MultiMesh.get_instance_transform() 读回来恒为恒等变换，会把朝向/缩放误判成全错。
	var emitters: Array = scene.fish_emitters()
	var total_fish := 0
	var fish_changed := 0
	var emitters_ok := true
	var in_water := true
	var heading_ok := true
	var scale_ok := true
	for emitter in emitters:
		var stats: Dictionary = emitter.statistics()
		total_fish += int(stats["count"])
		check(int(stats["count"]) >= int(stats["school_size"]) and int(stats["school_size"]) > 1,
			str(emitter.get_parent().name) + " 至少一组观赏鱼")
		# 每条鱼必须真的绑在一条曲线上，否则鱼会堆在原点。
		emitters_ok = emitters_ok and bool(stats["has_path"]) and float(stats["path_length"]) > 10.0
		var before: Array[Transform3D] = emitter.agent_transforms(0.0)
		var after: Array[Transform3D] = emitter.agent_transforms(2.0)
		for i in mini(before.size(), after.size()):
			fish_changed += int(not before[i].origin.is_equal_approx(after[i].origin))
		var curve: Curve3D = emitter.get_parent().curve
		var length: float = float(stats["path_length"])
		var steps := int(length / 2.0) + 1
		for i in steps:
			var local := curve.sample_baked(length * float(i) / float(steps), true)
			var point: Vector3 = emitter.get_parent().to_global(local + emitter.center_offset)
			in_water = in_water and point.y < scene.water_level - 2.0
		# 朝向必须跟路径切线同向（-Z 指向行进方向），体长必须是鱼种体长而不是 1 m。
		# 体长带 size_jitter（默认 ±15%），所以判据是「落在抖动区间内」而不是等于体长。
		#
		# ⚠️ 取的是 **z** 轴（体长轴）不是 x：12-10 第二轮起鱼有**体型**（非等比缩放，
		# 体侧 / 背腹 / 体长），x 轴长度是「体型.x × 体长」（梭鱼只有 0.52 倍），
		# 拿它比体长会把所有非标准体型的鱼误判成没缩放。体型 z 恒为 1.0，所以 z 才是体长。
		var body_length: float = preload("res://src/diving/fish_species.gd").get_species(emitter.species)["length"]
		var jitter: float = emitter.size_jitter
		for pose in after:
			var forward := -pose.basis.z.normalized()
			var best := -2.0
			for k in 48:
				var along := length * float(k) / 48.0
				var tangent := (curve.sample_baked(minf(along + 0.5, length)) - curve.sample_baked(maxf(along - 0.5, 0.0))).normalized()
				best = maxf(best, forward.dot(tangent))
			heading_ok = heading_ok and best > 0.8
			var size := pose.basis.get_scale().z
			scale_ok = scale_ok and absf(size - body_length) <= body_length * (jitter + 0.001)
	# 第四轮（2026-12-11）：1241 → 1407（浅层五条改成小群 + 群数翻倍 + 沿路径铺开）。
	# 第五轮（2026-12-11）：1407 → 1967，22 → 25 条（补三条中段水柱散兵层）。
	# 第六轮（2026-12-11）：1967 → 2339（六条街道路线同样改「小群 + 沿路径铺开」，
	# 让玩家身边 10–20 m 的鱼从「读得出 0–39 条」涨上来）。
	# ⚠️ 这条断言在第四轮之后就该跟着改，漏改过一次（实拍探针先红了才补）。
	check(scene.get_node("SeabedSand/ShoreCrabs").get_child_count()==36,"36 crabs in home region")
	var shelf_count := 0
	for shelf in scene.get_node("TerraceGardens").get_children():
		if shelf is MultiMeshInstance3D:
			shelf_count += shelf.multimesh.instance_count
	check(shelf_count == 17, "上层两处楼顶与露台的珊瑚群")
	var turtles = scene.get_node("UpperTurtles")
	check(turtles.get_child_count() == 3, "东侧上层海龟群")
	turtles.sample_at(0.0)
	var lead_start: Vector3 = turtles.get_child(0).global_position
	turtles.sample_at(3.0)
	check(turtles.get_child(0).global_position.distance_to(lead_start) > 2.0, "海龟沿上层回路前进")
	var meadow_count := 0
	for patch in scene.get_node("SeabedSand").get_children():
		if patch is MultiMeshInstance3D and str(patch.name).begins_with("Meadow"):
			meadow_count+=patch.multimesh.instance_count
	check(meadow_count==2394, "all meadow plants and reef clusters loaded")
	check(emitters.size() == 66 and total_fish == 6048 and fish_changed == total_fish,
		"六十六条景观路线、6048 尾鱼，全部随时间移动（实测 routes=%d fish=%d animated=%d）"
		% [emitters.size(), total_fish, fish_changed])
	check(emitters_ok, "每个发射器都绑在一条真实曲线上（长度 > 10 m）")
	check(in_water, "所有路径全程在水面以下")
	check(heading_ok, "鱼头朝向跟随路径切线")
	check(scale_ok, "鱼体长取自鱼种表（不是 1 m 的未缩放模型）")
	check(scene.get_node_or_null("FishSchools") == null, "旧 decorative_fish_school 鱼群已下掉")
	# A single merged quay replaces the previous per-part MultiMesh proxies.
	var blocked_lots := {}
	var blocked_base := false
	for body in scene.collision_runtime.get_children():
		if not body.has_meta("proxy_assembly_path") or not body.has_node("ExactMesh"): continue
		var assembly: String = body.get_meta("proxy_assembly_path")
		if assembly.begins_with("ExistingModels/SunkenCity/"): blocked_lots[assembly]=true
		if assembly=="ExistingModels/SolarCabinBase2": blocked_base=true
	var blocked_outer := {}
	for body in scene.collision_runtime.get_children():
		if body.has_meta("proxy_assembly_path") and body.has_node("ExactMesh"):
			var ap: String = body.get_meta("proxy_assembly_path")
			if ap.begins_with("ExistingModels/OuterCity/"): blocked_outer[ap] = true
	check(blocked_lots.size()==423 and blocked_outer.size()>=250 and blocked_base,"every inner lot, outer 600m urban assembly and quay has exact mesh blocking")
	check(seabed.collision_mode==3,"local seabed enables full game collision")
	var environment_main: Environment = scene.get_node("WorldEnvironment").environment
	check(not environment_main.fog_enabled and scene.has_node("Camera/WaterFogPass"),"one common depth fog composite, no double environmental fog")
	check(environment_main.fog_density==1.0 and environment_main.fog_depth_end<=110,"far scenery fully dissolves before camera culling")
	check(environment_main.sky!=null and environment_main.fog_aerial_perspective==1.0 and environment_main.fog_sun_scatter==0,"background and terminal fog share gradient sky water color")
	check(scene.get_node("Camera").far>environment_main.fog_depth_end*3,"camera clipping hidden deep in fog")
	var atmosphere = scene.get_node("Atmosphere")
	var air_stats: Dictionary = atmosphere.statistics()
	check(air_stats.bubble_instances==192 and air_stats.mote_instances==200 and air_stats.beam_instances==10,"bubbles dust and real water shafts present")
	var zero: Dictionary = atmosphere.snapshot(0.0)
	var later: Dictionary = atmosphere.snapshot(2.0)
	check(not zero.bubbles[0].transform.is_equal_approx(later.bubbles[0].transform) and later.bubbles[0].transform.origin.y>zero.bubbles[0].transform.origin.y,"bubbles actually rise")
	check(not zero.motes[0].transform.is_equal_approx(later.motes[0].transform),"motes drift")
	check(zero.rays[0].midpoint_flow!=later.rays[0].midpoint_flow,"water shaft flow animates")
	var within_water := true
	for at in [0.0,2.0,20.0,60.0]:
		for bubble in atmosphere.snapshot(at).bubbles:
			within_water=within_water and bubble.transform.origin.y<scene.water_level-0.6
	check(within_water,"bubbles fade before breaching sea level")
	check(scene.get_node("Water").visible and scene.get_node("Water").material_override.shader.code.contains("underside_surface"),"visible water ceiling uses shared optics and the single screen depth composite")
	check(not main_text.contains("sunroom_region.tscn"),"original main scene not rewired")
	# 家园海底按 2026-11-07 要求接进潜水路由；目录里只允许出现这一处世界对齐引用，
	# 九个海域来源与其宝箱基数不得被顺带改动。
	var catalog_text := FileAccess.get_file_as_string("res://src/diving/dive_map_catalog.gd")
	check(catalog_text.count("sunroom_region.tscn")==1,"home seabed is the only catalog use of this scene")
	report={"city_bounds":str(bbox),"city_domain":str(scene.city_bounds),"terrain_domain":str(scene.terrain_bounds),"water_level":scene.water_level,"height_min":minimum,"height_max":maximum,"max_depth":scene.water_level-minimum,"city_pose":str(city.transform),"base_pose":str(base.transform),"grounding":scene.grounding_results,"lamp_bounds":lamp_bounds,"fish":total_fish,"lights":lights,"shadow_lights":shadow_lights,"max_grounding_delta":largest_grounding_delta,"blocking":scene.collision_runtime.stats,"atmosphere":air_stats,"fog":{"mode":environment_main.fog_mode,"begin":environment_main.fog_depth_begin,"end":environment_main.fog_depth_end,"curve":environment_main.fog_depth_curve,"max_intensity":environment_main.fog_density}}
	if DisplayServer.get_name()!="headless":
		await shot("overview",Vector3(115,-3,150),Vector3(0,-17,0))
		await shot("home-base",Vector3(22,-5,34),Vector3(3,-12,4))
		await shot("coral-street",Vector3(-85,-11,78),Vector3(-98,-17,64))
		# 旧街心机位已在电车背后，改从南街广场看车窗外的红笛鲷。
		await shot("fish-shoal",Vector3(19.44,-12.12,46.82),Vector3(17.9,-12.12,43.1))
		await shot("coral-close",Vector3(-104,-14.5,84),Vector3(-98,-17,78))
		await shot("canal-lights",Vector3(-25,-15,-12),Vector3(-45,-22,-36))
		await shot("bridge",Vector3(48,-6,48),Vector3(20,-14,15))
		await shot("outer-slope",Vector3(-150,-24,60),Vector3(-115,-24,35))
		# Historical street camera is behind a sealed wall at 112m; keep the
		# shot, but test day shafts in the 20m band where sunlight still reaches.
		await shot("ray-street",Vector3(-67,-11,38),Vector3(-80,-9,23))
		var shaft_camera := Vector3(-160.0, scene.water_level - 20.0, -160.0)
		var shaft_target := shaft_camera + Vector3(0.0, 0.23, -1.0)
		scene.set_process(false)
		atmosphere.autonomous = false
		scene.sample_underwater_optical_time(0.001)
		atmosphere.sample(0.001)
		var camera: Camera3D = scene.get_node("Camera")
		camera.global_position = shaft_camera
		scene._update_underwater_view()
		await shot("ray-20m-on", shaft_camera, shaft_target)
		var shafts_on: Image = root.get_texture().get_image()
		atmosphere.get_node("LightShafts").hide()
		await shot("ray-20m-off", shaft_camera, shaft_target)
		var shafts_off := root.get_texture().get_image()
		var lit_pixels := 0
		for y in range(100,shafts_on.get_height()-5,3):
			for x in range(5,shafts_on.get_width()-5,3):
				var lit := shafts_on.get_pixel(x,y)
				var unlit := shafts_off.get_pixel(x,y)
				if lit.get_luminance()-unlit.get_luminance()>0.008: lit_pixels+=1
		check(lit_pixels>150,"real shaft on/off render has visible illuminated pixels")
		report["shaft_lit_pixel_samples"]=lit_pixels
		atmosphere.get_node("LightShafts").show()
		atmosphere.autonomous = true
		scene.set_process(true)
		await shot("bubble-close",Vector3(-75,-12.5,30),Vector3(-79,-11.5,25))
		await shot("deep-layer",Vector3(-170,-26,42),Vector3(-112,-19,35))
		await shot("far-fog-north",Vector3(0,-12,-18),Vector3(0,-12,-220))
		await shot("far-fog-edge",Vector3(415,-22,415),Vector3(600,-22,600))
		await shot("far-fog-corner-close",Vector3(495,-25,495),Vector3(560,-25,560))
		await shot("far-fog-west",Vector3(-470,-18,0),Vector3(-600,-18,0))
		var environment: Environment = scene.get_node("WorldEnvironment").environment
		var ambient: float = environment.ambient_light_energy
		var sun_energy: float = scene.get_node("SunRays").light_energy
		var fill_energy: float = scene.get_node("CoolFill").light_energy
		environment.ambient_light_energy=0.24
		scene.get_node("SunRays").light_energy=0.10
		scene.get_node("CoolFill").light_energy=0.05
		var close_lamp: Node3D = ecological.get_node("FacilityLights/LightAssembly09")
		var lamp_pos := close_lamp.global_position
		await shot("facility-lights-dim",lamp_pos+Vector3(-2,1.5,4),lamp_pos+Vector3(0,0.3,0))
		var street_lamp: Node3D = ecological.get_node("FacilityLights/LightAssembly01")
		await shot("street-lamp-dim",street_lamp.global_position+Vector3(-5,4,7),street_lamp.global_position+Vector3(0,3,0))
		await shot("street-lamp-head",street_lamp.global_position+Vector3(1,5.5,4),street_lamp.global_position+Vector3(1.1,6.8,0))
		environment.ambient_light_energy=ambient
		scene.get_node("SunRays").light_energy=sun_energy
		scene.get_node("CoolFill").light_energy=fill_energy
	FileAccess.open("res://outputs/sunroom-underwater-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	scene.queue_free()
	await process_frame
	print("[sunroom-underwater] %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
