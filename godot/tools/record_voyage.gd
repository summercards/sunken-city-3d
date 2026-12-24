extends SceneTree
## Production world, 24 fps. Change the boat's test position, not the shader or the ocean clock.
const OUT := "res://outputs/voyage"
const TAG := "[voyage-film]"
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
	if not _check(user.begins_with("sea-verification/") and user.ends_with("/visual-voyage") and DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--nosave"), "isolated renderer") or not _check(DirAccess.make_dir_recursive_absolute(OUT) == OK, "frame folder"):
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

func _walk(code: Key, count: int) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = true
	root.push_input(key,true)
	await _capture(count,1.9,0,14,6,1)
	key.pressed = false
	root.push_input(key,true)
	await process_frame

func _change(id: String) -> bool:
	main.boat.stop_drive()
	for i in 4: await process_frame
	var result: Dictionary = eco.ship.switch_vessel(id)
	for i in 6: await process_frame
	return _check(result.ok, "change to " + id + str(result.get("reason","")))

func _tour() -> void:
	eco = root.get_node("Economy")
	# Isolated save fixture with the four long-range ships already commissioned.
	var owned := {"swift":true,"cargo":true,"storm":true}
	await _station(645,-115)
	main.boat.place_at(main.boat.position,0)
	eco.ship.from_dict({"ship_level":3,"fleet":{"active":"cargo","built":owned,"stories":owned,
		"hold":{"vegetable":8,"rope":11,"wood":94,"parts":7}}})
	page.choose("clear")
	for i in 30: await process_frame
	_stage("cargo","丰仓补给船    /    慢速远洋  ·  120 件物资  ·  3 处机架")
	_check(eco.ship.hold_snapshot().used==120,"120 in hold")
	await _key(KEY_R)
	_check(main.boat.cruising,"cargo moving")
	await _capture(71,-2.55,1.21,19.0,8.4,1.4)
	await _key(KEY_R)
	for i in 120: await process_frame
	_check(main.boat.is_still(),"stopped")
	var anchor: Vector3 = main.boat.position
	_stage("inside","")
	caption.hide()
	await _key(KEY_U)
	if not _check(main.ship_cabin.is_open(),"enter by U"): return
	await _capture(31,1.9,0,14,6,1)
	await _walk(KEY_D,21)
	_check(main.ship_cabin.near_action()=="hold","inside at chest")
	await _capture(10,1.9,0,14,6,1)
	await _key(KEY_E)
	if not _check(main.hold_panel.visible,"open inner hold"): return
	await _capture(39,1.9,0,14,6,1)
	await _key(KEY_O)
	_check(main.ship_cabin.is_open() and not main.hold_panel.visible,"return to room")
	await _walk(KEY_A,21)
	await _walk(KEY_W,16)
	await _walk(KEY_A,13)
	_check(main.ship_cabin.near_action()=="lamp","at lamp")
	await _key(KEY_E)
	_check(not main.ship_cabin._interior.lamp.visible,"lamp off")
	await _capture(12,1.9,0,14,6,1)
	await _key(KEY_E)
	_check(main.ship_cabin._interior.lamp.visible,"lamp on")
	await _walk(KEY_D,13)
	await _capture(10,1.9,0,14,6,1)
	await _key(KEY_E)
	if not _check(not main.ship_cabin.is_open() and anchor.distance_to(main.boat.position)<0.01,"exit by door without drifting"): return
	caption.show()
	# Unload at the cut, before reducing capacity.
	for id in eco.ship.to_dict().fleet.hold:
		var n: int = eco.ship.to_dict().fleet.hold[id]
		_check(eco.ship.stow("withdraw",id,n).ok,"unload " + id)
	if not await _change("work"): return
	_stage("work","远航工作船    /    停稳后按 G 放钩")
	await _capture(38,1.85,-0.55,10.7,5.2,1.0)
	await _key(KEY_G)
	var job = eco.ship.dredge
	if not _check(job.phase=="drop","launch dredge"): return
	_stage("drop","看准金色标记按 E 收钩    /    越靠近中心，收获越多")
	await _capture(roundi((job.target-job.progress)*84),1.35,0,10,5,1)
	_check(main.boat.model.get_node("Helm").winch_depth>0.3,"lever pushed")
	await _key(KEY_E)
	if not _check(job.phase=="lift" and job.rating=="正中","hook"): return
	_stage("lift","")
	await _capture(75,1.35,0,10,5,1)
	if not _check(job.phase=="locked" and eco.ship.hold_snapshot().used==0,"no advance payout"): return
	await _key(KEY_E)
	_stage("open","")
	await _capture(57,1.35,0,10,5,1)
	_check(eco.ship.hold_snapshot().used>0 and job.phase=="open","loot")
	await _key(KEY_E)
	_check(not main.dredge_view.visible and camera.current and not main.input_blocked(),"return to deck")
	await _key(KEY_G)
	_check(not main.dredge_view.visible,"spent today")
	if not await _change("swift"): return
	_stage("swift","逐风快艇    /    小船身  ·  双机推进  ·  航速 ×2")
	await _key(KEY_R)
	var start: Vector3 = main.boat.position
	await _capture(63,-1.95,1.43,8.6,3.7,0.85)
	_check(main.boat.cruising and start.distance_to(main.boat.position)>3,"fast crossing")
	_stage("tempest","暴风雨将至    /    快艇自动停航")
	page.choose("tempest")
	await _capture(32,-0.52,-0.9,10,3.7,1.25)
	_check(main.boat.stormbound() and not main.boat.cruising,"emergency stop")
	start = main.boat.position
	await _key(KEY_R)
	await _capture(52,-1.42,-0.32,10,2.9,1.65)
	_check(main.boat.position.distance_to(start)<0.01 and main.boat.is_still(),"no drive in storm")
	if not await _change("storm"): return
	_stage("rescue","守潮救援艇    /    狭长船身  ·  暴风雨中仍能航行")
	await _key(KEY_R)
	await _capture(104,-2.72,1.8,12.8,5.1,1.0)
	_check(main.boat.cruising and sea.query().tempest>=0.5 and start.distance_to(main.boat.position)>5,"rescue crosses")
	main.boat.stop_drive()
	for i in 10: await process_frame
	page.choose("clear")
	for i in 25: await process_frame
	await _station(913,-110)
	if not await _change("work"): return
	await _key(KEY_G)
	_check(main.dredge_view.visible,"other sector ready")
	await _key(KEY_ESCAPE)
	_check(not main.dredge_view.visible and camera.current,"cancel restores helm")
	await _key(KEY_G)
	page.choose("tempest")
	for i in 27: await process_frame
	_check(main.boat.stormbound() and not main.dredge_view.visible and not eco.ship.hauled(sea.region,main.world_clock.day),"storm abort free")
	await _key(KEY_G)
	_check(not main.dredge_view.visible, "storm refuses launch")
	page.choose("clear")
	for i in 26: await process_frame
	if not await _change("cargo"): return
	for id in eco.ship.to_dict().fleet.hold:
		var n: int = eco.ship.to_dict().fleet.hold[id]
		_check(eco.ship.stow("withdraw",id,n).ok,"unload salvage " + id)
	eco.inventory.set_count("wood",150)
	_check(eco.ship.stow("deposit","wood",120).ok,"single item > 60")
	var file := "user://voyage_fixture.json"
	var before: Dictionary = eco.ship.to_dict()
	var saved: Dictionary = main.save_game(file,true)
	if _check(saved.ok,"save "+str(saved.get("reason",""))):
		eco.ship.from_dict({"ship_level":1})
		var loaded: Dictionary = main.load_game(file)
		if eco.ship.to_dict()!=before: print(TAG," before=",before," restored=",eco.ship.to_dict())
		_check(loaded.ok and eco.ship.to_dict()==before,"restore hold + hauls " + str(loaded.get("reason","")))
