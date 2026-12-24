extends SceneTree
## Production world, 24 fps. Change the boat's test position, not the shader or the ocean clock.
const OUT := "res://outputs/wild"
const TAG := "[wild-film]"
var main
var sea
var camera: Camera3D
var caption := Label.new()
var frame := 0
var checks := 0
var failures := 0
var stages := {}
var home: Vector3
var shots := []
var focus := Vector3.ZERO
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
	camera.global_position = p + focus + Vector3(sin(angle) * radius, h, cos(angle) * radius)
	camera.look_at(p + focus + Vector3.UP * aim)
	

func _capture(count: int, azimuth: float, turn: float, radius: float, h: float, aim: float) -> void:
	for i in count:
		if follow_school:
			var lead: MeshInstance3D = main.pelagic_life.groups.fish.members[0].body
			focus.x = lead.position.x - main.boat.global_position.x - .6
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

func _run() -> void:
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	if not _check(user.begins_with("sea-verification/") and user.ends_with("/visual-wild") and DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--nosave"), "isolated renderer") or not _check(DirAccess.make_dir_recursive_absolute(OUT) == OK, "frame folder"):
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
	await _tour()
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


var eco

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

func _tour() -> void:
	eco = root.get_node("Economy")
	var owned := {"swift":true,"cargo":true,"storm":true}
	eco.ship.from_dict({"ship_level":3,"fleet":{"active":"storm","built":owned,"stories":owned}})
	for i in 8: await process_frame
	main._surface_has_focus = true
	var life = main.pelagic_life
	if OS.get_environment("SEA_WILD_BREACH")=="1":
		await _breach()
		return
	await _weather_at(Vector3(415,1.12,420),"晴")
	_stage("se1","玻璃浅滩    /    燕鸥与飞鱼")
	_check(life.groups.has("fish"),"flying fish")
	focus = Vector3(0,0,-12)
	await _capture(102,-.36,.42,8,3.8,.65)
	await _weather_at(Vector3(24,1.12,470),"晴")
	_stage("s1","钟楼街    /    海豚群")
	focus = Vector3(0,0,-16)
	await _capture(120,.49,-.52,12,2.8,1.1)
	_check(life.groups.has("dolphin"),"dolphin")
	await _weather_at(Vector3(20,1.12,-420),"晴")
	for i in 94: await process_frame
	_stage("n1","浮箱湾    /    顺风盘旋的海鸥")
	focus = Vector3(0,0,-15)
	await _capture(84,-.75,.95,23,7,4.)
	_check(life.groups.has("gull"),"gulls")
	await _weather_at(Vector3(-950,1.12,15),"晴")
	for i in 54: await process_frame
	_stage("w3","无声门    /    鲨鱼逼近，鱼群收拢")
	focus = Vector3(0,0,-14)
	await _capture(105,.35,-.55,9,9.,-.45)
	_stage("shoal","无声门    /    鱼群转向，重新汇合")
	focus = Vector3(-5,0,-13)
	await _capture(122,.18,-.44,4.,7.,-1.)
	_check(life.groups.has("shark"),"shark")
	await _weather_at(Vector3(380,1.12,-84),"晴")
	_stage("passage","双音礁    /    船头两侧的鱼群")
	var start: Vector3 = main.boat.global_position
	main._surface_has_focus = true
	var key := InputEventKey.new()
	key.keycode = KEY_R
	key.physical_keycode = KEY_R
	key.pressed = true
	root.push_input(key,true)
	await process_frame
	key.pressed = false
	root.push_input(key,true)
	await process_frame
	_check(main.boat.cruising,"cruise")
	focus = Vector3(0,0,-3)
	await _capture(154,.12,.42,7,17,-.3)
	_check(start.distance_to(main.boat.global_position)>14.,"underway")
	main.boat.cancel_cruise()
	await _weather_at(Vector3(0,1.12,1205),"晴")
	_stage("s4","沉默之城    /    抹香鲸浮出换气")
	focus = Vector3(-3,0,-24)
	await _capture(276,.52,-.86,23,5.8,1.4)
	_check(life.groups.has("whale"),"whale")
	var live_track: Vector4 = main.water_node.get_instance_shader_parameter("whale_track_b")
	_check(Vector2(live_track.z,live_track.w).length()>5.,"whale contact active")
	await _weather_at(Vector3(1215,1.12,53),"暴风雨")
	_check(main.water_node.get_instance_shader_parameter("whale_track_b")==Vector4.ZERO,"clear whale contact")
	_stage("e4","深海巨沟    /    风暴中的远影")
	focus = Vector3(0,0,-14)
	await _capture(144,.29,-.14,27,5.1,3.7)
	_check(life.groups.has("arm"),"storm encounter")
	for m in life.groups.arm.members:
		_check(m.body.visible and m.body.global_position.distance_to(main.boat.global_position)>100,"far")
	focus = Vector3(0,0,-115)
	await _capture(162,-.11,.16,76,4.7,10.)


	# Repeat at a grazing sun angle and retain the same rescue boat for scale.
	main.world_clock.seconds = 16.75*3600.
	main.world_clock.changed.emit(main.world_clock.query())
	await _weather_at(Vector3(415,1.12,420),"晴")
	_stage("wing","玻璃浅滩    /    逆光下的胸鳍")
	focus = Vector3(0,0,-12.)
	await _capture(99,.21,-.42,6.8,2.35,1.0)
	await _weather_at(Vector3(0,1.12,1205),"晴")
	_stage("scale","南部外海    /    抹香鲸与救援艇")
	focus = Vector3(0,0,-13.)
	await _capture(172,.48,-.38,30,19,1.)
	_check(main.world_clock.query().hour>16.,"afternoon sun")
	_check(life.groups.whale.members[0].body.scale.x>23.,"whale scale")
	_stage("fluke","沉默之城    /    下潜")
	focus = Vector3(0,0,-24.)
	await _capture(114,-.37,.37,25,3.9,2.3)

var follow_school := false

func _breach() -> void:
	var life = main.pelagic_life
	await _weather_at(Vector3(415,1.12,420),"晴")
	_check(life.groups.has("fish"),"glass shoal")
	_stage("rise","玻璃浅滩    /    水下加速与破水")
	follow_school = true
	focus = Vector3(0,0,-11.)
	await _capture(49,-.12,.36,7.8,4.5,-.7)
	_stage("beat","飞鱼    /    尾鳍拍水")
	await _capture(48,.24,-.21,6.3,1.86,.6)
	_stage("entry","飞鱼    /    收鳍入水")
	await _capture(45,-.14,.16,8.,5.6,-.9)
	follow_school = false
	_check(life.pool.fish[0].body.position.y< -2.,"resubmerged")
	await _weather_at(Vector3(0,1.12,1205),"晴")
	_stage("blow","南部外海    /    上浮与换气")
	focus = Vector3(-3.,0,-24.)
	await _capture(146,.52,-.46,23,5.8,1.4)
	_check(life.groups.has("whale") and main.water_node.scheme=="original","surface encounter")
	_stage("sound","抹香鲸    /    弓背下潜")
	focus = Vector3(4.,0,-23.)
	await _capture(199,.06,-.48,26,7.7,.8)
	_check(life.groups.whale.members[0].body.position.y< -12.,"sounded")
	_check(main.water_node.use_scheme("absorption"),"switch to absorption")
	await _weather_at(Vector3(415,1.12,420),"晴")
	_check(main.water_node.get_instance_shader_parameter("whale_track_a")==Vector4.ZERO,"off route")
	_stage("shoal","玻璃浅滩    /    群体滑翔")
	focus = Vector3(0,0,-12.)
	await _capture(158,-.24,.41,13.,8.2,.25)
	await _weather_at(Vector3(0,1.12,1205),"晴")
	_stage("crossing","南部外海    /    吸收式水面")
	focus = Vector3(-1.,0,-21.)
	await _capture(151,.46,-.25,29.,14.5,.6)
	_check(main.water_node.get_instance_shader_parameter("whale_track_b")!=Vector4.ZERO,"absorption track")
	_stage("flukes","南部外海    /    尾叶没入海中")
	focus = Vector3(4.,0,-22.)
	await _capture(197,-.28,.41,29.,9.,1.2)
	_check(main.water_node.use_scheme("original"),"restore original")
