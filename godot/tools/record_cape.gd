extends SceneTree
## Production world, 24 fps. Change the boat's test position, not the shader or the ocean clock.
const OUT := "res://outputs/cape"
const TAG := "[cape-film]"
var main
var sea
var page
var camera: Camera3D
var caption := Label.new()
var frame := 0
var checks := 0
var failures := 0
var stages := {}
var home: Vector3
var shots := []
var panel_shift := 0.0
var caption_layer := CanvasLayer.new()

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr(TAG, " FAIL ", message)
	return ok

func _stage(id: String, title: String) -> void:
	stages[id] = frame
	caption.text = title
	print(TAG, " ", frame, " ", id)

func _view(angle: float, radius: float, h: float, aim: float) -> void:
	var p: Vector3 = main.boat.global_position
	main.cam.target = p
	camera.global_position = p + Vector3(sin(angle) * radius, h, cos(angle) * radius)
	camera.look_at(p + Vector3.UP * aim)
	camera.h_offset = panel_shift

func _capture(count: int, azimuth: float, turn: float, radius: float, h: float, aim: float) -> void:
	for i in count:
		_view(azimuth + turn * float(i) / count, radius, h, aim)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.save_jpg(OUT.path_join("%05d.jpg" % frame), 0.96) != OK:
			_check(false, "frame export")
			return
		var state: Dictionary = sea.query()
		var pose: Vector3 = main.boat.model.rotation
		var point: Vector3 = main.boat.global_position
		var wave: Vector3 = main.water_node.sample_surface(Vector2(point.x, point.z))
		shots.append([frame, state.region, state.label, state.wind, state.rain, state.swell, state.mist, wave.x,
			main.boat.model.position.y, pose.x, pose.z, state.manual, state.remaining])
		frame += 1
		await process_frame

func _station(x: float, z: float) -> void:
	main.boat.global_position = Vector3(x, home.y, z)
	main.cam.target = main.boat.global_position
	await process_frame

func _run() -> void:
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	if not _check(user.begins_with("sea-verification/") and user.ends_with("/visual-cape") and DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--nosave"), "isolated renderer") or not _check(DirAccess.make_dir_recursive_absolute(OUT) == OK, "frame folder"):
		quit(1)
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.world_clock.paused = true
	main.world_clock.seconds = 10.0 * 3600.0
	main.world_clock.changed.emit(main.world_clock.query())
	sea = main.weather_service
	page = main.grade.sea_page
	for i in 20: await process_frame
	if main.actor_controller.mode() == 0: main.actor_controller.board_player()
	home = main.boat.global_position
	print(TAG, " berth ", home, " home ", main._sea_home)
	main.cam.set_process(false)
	main.cam.follow_enabled = false
	main.hud.visible = false
	camera = Camera3D.new()
	camera.fov = 46
	camera.near = 0.12
	camera.far = 1750
	root.add_child(camera)
	camera.make_current()
	root.add_child(caption_layer)
	caption_layer.layer = 62
	caption_layer.add_child(caption)
	caption.position = Vector2(32, 26)
	caption.add_theme_font_size_override("font_size", 23)
	caption.add_theme_constant_override("outline_size", 6)
	caption.add_theme_color_override("font_outline_color", Color("152f3b"))
	_view(-0.45, 11, 5, 0.45)
	for i in 10: await process_frame
	if OS.get_environment("SEA_HOMEWARD")=="1": await _return_test()
	else: await _tour()
	var f := FileAccess.open(OUT.path_join("capture.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"fps":24,"frames":frame,"marks":stages,"checks":checks,"failures":failures,
		"columns":["frame","region","weather","wind","rain","swell","mist","keel_sample","heave","pitch","roll","manual","remaining"], "samples":shots}))
	f.close()
	camera.free()
	caption_layer.free()
	current_scene = null
	main.dive.dispose()
	main.free()
	await process_frame
	await process_frame
	print(TAG, " %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _key(key: Key) -> void:
	main._surface_has_focus = true
	var e := InputEventKey.new()
	e.keycode = key
	e.physical_keycode = key
	e.pressed = true
	root.push_input(e,true)
	await process_frame
	e.pressed = false
	root.push_input(e,true)
	await process_frame

var eco

func _change(id: String) -> bool:
	main.boat.stop_drive()
	for i in 4: await process_frame
	var result: Dictionary = eco.ship.switch_vessel(id)
	for i in 6: await process_frame
	return _check(result.ok, "change to " + id + str(result.get("reason","")))


func _weather_at(point: Vector3, label: String) -> void:
	main.boat.stop_drive()
	main.boat.place_at(point,0)
	main.cam.target = main.boat.global_position
	sea.override_conditions({})
	sea.set_region(main._weather_source(),true)
	for i in 120:
		if sea.query().label == label and sea.remaining > 40: break
		sea.tick(sea.remaining)
	_check(sea.query().label == label and not sea.query().manual,"forecast at "+str(point))
	for i in 8: await process_frame

func _verify_body(id: String) -> void:
	var b = main.boat
	_check(not b.model.get_node("Parts").visible and not b.model.get_node("BoatLamp").visible,"replace old hull "+id)
	_check(b.hull_visual() != null and b.hull_visual().is_visible_in_tree(),"visible "+id)
	var dim: Vector3 = b.hull_local_aabb().size * b.model.scale
	print(TAG, " hull ",id, " ",dim," water points ",main.water_node.boat_contact.outline.size())
	_check(dim.z > (12.5 if id=="cargo" else 8.5),"size "+id)
	_check(main.water_node.boat_contact.outline.size()>=4,"waterline "+id)
	_check(b.rowing_pose().get("helm","")==id,"at wheel "+id)

func _check_layers(label: String) -> void:
	var surface: ShaderMaterial = main.water_node.current_material()
	var drops: MultiMeshInstance3D = main.weather_view.volume
	var material := drops.material_override as ShaderMaterial
	_check(drops.visible and material.render_priority > surface.render_priority, label+" rain follows ocean")
	_check(surface.shader.code.contains("depth_draw_always") and not material.shader.code.contains("depth_test_disabled"),label+" waves write depth and rain tests it")
	# Compare the same frame twice, without advancing clocks or moving the camera.
	RenderingServer.force_draw(false)
	var wet := root.get_texture().get_image()
	drops.hide()
	RenderingServer.force_draw(false)
	var dry := root.get_texture().get_image()
	drops.show()
	var changes := 0
	for y in range(int(wet.get_height()*0.73),wet.get_height(),3):
		for x in range(0,wet.get_width(),3):
			if absf(wet.get_pixel(x,y).get_luminance()-dry.get_pixel(x,y).get_luminance())>0.045:
				changes += 1
	print(TAG," ",label," foreground rain samples ",changes)
	_check(changes > 45,label+" rain visible over water below the horizon")

func _tour() -> void:
	eco = root.get_node("Economy")
	for id in ["storm","cargo"]:
		var park: Vector3 = main._fit.mooring(main.boat.global_transform,id)
		print(TAG, " berth for ",id," ",park)
		_check(park.is_finite(), "home berth " + id)
	var owned := {"swift":true,"cargo":true,"storm":true}
	eco.ship.from_dict({"ship_level":3,"fleet":{"active":"cargo","built":owned,"stories":owned}})
	for i in 8: await process_frame
	main._surface_has_focus = true
	var park: Vector3 = main._fit.mooring(main.boat.global_transform,"cargo")
	if not park.is_finite(): return
	main.boat.place_at(park,main.boat.rotation.y)
	for i in 8: await process_frame
	_check(main.boat.hull_clear(), "houseboat clears the dock")
	_check(main.actor_controller.transfer_berth(true), "step ashore from houseboat")
	for i in 20: await process_frame
	_check(main.boat.hull_clear(), "moored hull remains clear")
	_check(main.actor_controller.transfer_berth(false),"reboard houseboat")
	for i in 25: await process_frame
	await _weather_at(Vector3(705,1.12,-65),"晴")
	_verify_body("cargo")
	_stage("cargo","丰仓补给船     /     双浮筒房船    ·    13.35 米")
	await _key(KEY_R)
	_check(main.boat.cruising,"cargo cruise")
	await _capture(106,-2.84,1.55,16.6,7.7,1.45)
	_stage("house","宽甲板    ·    货架    ·    驾驶位与独立小屋")
	await _capture(56,1.55,0.66,13.3,4.05,1.56)
	main.boat.stop_drive()
	for i in 6: await process_frame
	caption.hide()
	await _key(KEY_U)
	_check(main.ship_cabin.is_open(),"cabin available")
	await _capture(34,2,0,14,4,1)
	await _key(KEY_U)
	caption.show()
	await _weather_at(Vector3(20,1.12,1175),"大雾")
	_stage("south","南方   ·   沉默之城     /     大雾")
	await _key(KEY_R)
	await _capture(70,2.61,-0.93,18.2,5.3,1.87)
	_check(sea.query().mist==1.0 and not main.boat.stormbound(),"fog can sail")
	if not await _change("storm"): return
	await _weather_at(Vector3(705,1.12,-85),"晴")
	_verify_body("storm")
	_stage("rescue","守潮救援艇     /     高艏深 V 船体    ·    9.96 米")
	await _key(KEY_R)
	await _capture(111,2.99,-1.93,13.45,5.3,1.18)
	await _weather_at(Vector3(6,1.12,-1180),"大雾")
	_stage("north","北方   ·   海沟巨轮     /     大雾")
	await _key(KEY_R)
	await _capture(63,-0.78,-0.98,14.2,4.2,1.8)
	_check(sea.query().mist==1.0 and not main.boat.stormbound(),"north fog")
	await _weather_at(Vector3(1215,1.12,53),"暴风雨")
	_stage("boss","东部深海巨沟     /     常驻暴风雨")
	_check(sea.region=="offshore_e4" and not sea.query().manual,"natural trench storm")
	await _key(KEY_R)
	var start: Vector3 = main.boat.position
	await _capture(90,-1.86,0.64,16.8,3.75,2.95)
	_stage("bow","守潮救援艇     /     顶浪航行")
	await _capture(108,2.76,-1.51,14.2,6.5,1.0)
	await _capture(92,0.96,-1.31,16.6,5.8,1.55)
	_check(main.boat.cruising and start.distance_to(main.boat.position)>15,"rescue underway")
	_check(sea.query().tempest==1.0 and not main.boat.stormbound(),"permanent storm")
	await _capture(77,-1.09,-0.77,16.8,3.8,3.0)
	_check_layers("original")
	_check(main.water_node.use_scheme("absorption"),"alternate sea")
	_stage("absorption","吸收式水面    /    低机位迎浪")
	await _capture(86,-1.86,0.62,16.8,3.8,3.0)
	_check_layers("absorption")
	main.water_node.use_scheme("original")
	main.boat.stop_drive()
	# An older save might leave a different boat in now permanent bad weather.
	if not await _change("cargo"): return
	_check(main.boat.stormbound(),"old vessel cannot drive")
	await _key(KEY_R)
	_check(sea.region!="offshore_e4" and not main.boat.cruising,"tow out")
	main.water_node.use_scheme("absorption")
	for i in 12: await process_frame
	_check(main.water_node.boat_contact.outline.size()>3,"alternate scheme waterline")
	main.water_node.use_scheme("original")

func _menu_choice(title: String) -> void:
	_view(.52,20,10,1.)
	main.cam.global_transform = camera.global_transform
	main.cam.fov = camera.fov
	print(TAG," before ",main._quick_tools_context())
	await _key(KEY_ALT)
	print(TAG," open ",main._quick_tools_context(),main.quick_tools.is_open())
	var menu = main.hud.world_actions
	await _capture(25,.52,0.,20,10,1.)
	_check(menu.active and menu.hint_box==null,"quick without heading")
	var i: int = menu.buttons.size()-1
	if not _check(i>=0 and menu.buttons[i].caption==title,title): return
	menu.select_index(i)
	await _capture(24,.52,0.,20,10,1.)
	menu.buttons[i].pressed.emit()
	await process_frame

func _return_test() -> void:
	eco = root.get_node("Economy")
	var owned := {"swift":true,"cargo":true,"storm":true}
	eco.ship.from_dict({"ship_level":3,"fleet":{"active":"storm","built":owned,"stories":owned}})
	for i in 10: await process_frame
	main.hud.visible = true
	caption.position.y = 135
	await _weather_at(Vector3(4,1.12,428),"晴")
	var start: float = main._home_distance()
	var price := ceili(start/50.)
	_stage("return","")
	await _menu_choice("自动返航")
	await _capture(104,.52,.41,20,10,1.)
	_check(main._returning and main._home_distance()<start-8.,"moving home")
	_check(eco.energy.current==100.-price+main._due and main._due<price,"progress paid")
	await _menu_choice("跳过返航")
	_stage("skip","")
	await _capture(51,.64,-.35,21,10,1.)
	_check(main._home_distance()<4. and eco.energy.current==100.-price,"skip charge")
	await _weather_at(Vector3(4,1.12,520),"晴")
	eco.energy.from_dict({"current":2.})
	_stage("weak","外海   /   体力不足")
	await _key(KEY_M)
	await _capture(43,.28,.2,21,10,1.)
	await _key(KEY_M)
	_check(main._exhausted_rest and is_instance_valid(main._rescuer),"launch")
	_stage("rescue","船老大   /   接你回家")
	await _capture(77,.48,.32,24,12,1.)
	for i in 22:
		if not main._exhausted_rest and not main.sleep_cycle.busy: break
		await _capture(16,.8,0.,24,13,1.)
	_stage("wake","次日清晨   /   阳光小屋")
	await _capture(48,.8,-.21,24,13,1.)
	print(TAG,"wake ",main._home_distance()," energy ",eco.energy.maximum," rest ",main._exhausted_rest)
	_check(main._home_distance()<4. and eco.energy.maximum==50 and not main._exhausted_rest and not main.sleep_cycle.busy,"next day")

