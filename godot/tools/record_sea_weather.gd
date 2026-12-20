extends SceneTree
## Production world, 24 fps. Change the boat's test position, not the shader or the ocean clock.
const OUT := "res://outputs/sea-weather"
const TAG := "[sea-weather-film]"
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
	if not _check(user.begins_with("sea-verification/") and user.ends_with("/visual-sea-weather") and DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--nosave"), "isolated renderer") or not _check(DirAccess.make_dir_recursive_absolute(OUT) == OK, "frame folder"):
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
	caption_layer.layer = 12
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

func _tour() -> void:
	_stage("home", "阳光小屋    /    初航 · 晴")
	await _capture(84, -0.53, 0.43, 13.5, 5.6, 1.35)
	_check(sea.query().region == "home_seabed" and not sea.query().manual, "home")
	# Seek an actual pair of differing forecasts. The 16 second change is not accelerated.
	await _station(1406.158, 1.813)
	sea.set_region("offshore_e4", true)
	var forecast = preload("res://src/weather/weather_service.gd").new()
	forecast.configure(JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/weather.json")))
	forecast.set_region("offshore_e4", true)
	var next_label := ""
	for i in 120:
		forecast.tick(forecast.remaining)
		next_label = str(forecast.query().label)
		if sea.query().label in ["晴","多云"] and next_label == "大风浪": break
		sea.tick(sea.remaining)
	var before := str(sea.query().label)
	var seed_id: int = sea.seed_value
	sea.tick(sea.remaining - 17.5)
	_stage("cycle", "东部深海巨沟    /    自动轮换    " + before + " → " + next_label)
	await _capture(498, -1.24, 0.96, 11.6, 3.6, 0.74)
	_check(sea.seed_value != seed_id and sea.query().label == next_label and not sea.query().manual, "automatic forecast")
	var max_turn := 0.0
	for i in range(int(stages.cycle) + 1, frame):
		max_turn = maxf(max_turn, absf(shots[i][5] - shots[i-1][5]))
	_check(max_turn > 0.0 and max_turn < 0.012, "continuous swell curve")
	# Test the production router: choose a different forecast within the same cycle.
	var chosen := ""
	var title := ""
	for sample in [[-1243.842,1.813],[6.158,-1198.187],[6.158,1101.813],[-807.015,-811.360]]:
		var where := Vector3(sample[0], home.y, sample[1])
		chosen = main._dive_source_at(where)
		forecast.set_region(chosen,true)
		if forecast.query().label != next_label:
			title = preload("res://src/diving/dive_map_catalog.gd").get_map(chosen).label
			await _station(where.x, where.z)
			break
	var previous: float = sea.query().swell
	_stage("cross", "跨区渐变    /    " + title + " · " + str(forecast.query().label))
	await _capture(157, -0.28, 0.42, 11.6, 3.6, 0.74)
	_check(sea.query().region == chosen and absf(shots[int(stages.cross)][5]-previous)<0.01, "no jump on crossing")
	_check(absf(sea.query().swell - forecast.query().swell) < 0.001, "local sea reached")
	await _station(6.158, 1101.813)
	main.grade.set_open(true)
	main.grade.set_tab("sea")
	panel_shift = 2.9
	_stage("panel", "南部沉默之城    /    P · 海况")
	page.buttons["clear"].pressed.emit()
	await _capture(60, -0.62, 0.1, 11.0, 3.6, 0.68)
	_check(not main.grade._side.visible and page.is_visible_in_tree(), "live controls")
	page.buttons["rain"].pressed.emit()
	await _capture(75, -0.52, 0.16, 11.0, 3.6, 0.68)
	_check(main.weather_view.volume.visible and sea.query().rain >= 0.99, "3D rain")
	_stage("adjust", "手动调节    /    风力与浪涌")
	for i in 54:
		page.sliders.wind.value = 59.0 + 35.0 * i / 53.0
		page.sliders.swell.value = 48.0 + 44.0 * i / 53.0
		await _capture(1, -0.36, 0, 11.0, 3.6, 0.68)
	await _capture(50, -0.36, 0.12, 11.0, 3.6, 0.68)
	_check(sea.query().manual and absf(sea.query().swell - 0.92) < 0.01, "sliders")
	main.grade.set_open(false)
	panel_shift = 0.0
	_stage("rain", "南部沉默之城    /    强风雨 · 水面视角")
	await _capture(104, -0.9, 0.35, 9.6, 3.1, 0.75)
	_stage("gale", "南部沉默之城    /    长涌与浪尖")
	page.choose("gale")
	await _capture(97, -0.55, 0.31, 15.0, 9.7, 0.0)
	await _station(-1243.842, 1.813)
	page.choose("fog")
	_stage("mist", "西部无人古城    /    海雾")
	await _capture(110, 0.41, 0.38, 11.5, 2.85, 0.75)
	_check(sea.query().mist > 0.8 and not main.weather_view.volume.visible, "fog clears rain")
	main.world_clock.seconds = 18.0 * 3600.0
	main.world_clock.changed.emit(main.world_clock.query())
	_stage("evening", "西部无人古城    /    夕照 · 云隙")
	page.choose("cloudy")
	await _capture(104, 1.22, 0.61, 11.4, 3.1, 0.85)
	main.world_clock.seconds = 21.5 * 3600.0
	main.world_clock.changed.emit(main.world_clock.query())
	main.water_node.use_scheme("absorption")
	await _station(6.158,-1198.187)
	page.choose("rain")
	_stage("night", "北部海沟巨轮    /    夜雨 · 吸收式水面")
	await _capture(104, -1.12, 0.55, 10.2, 3.95, 0.9)
	_check(main.weather_view.volume.visible and main.water_node.scheme == "absorption", "night rain")
	main.water_node.use_scheme("original")
	main.world_clock.seconds = 9 * 3600
	main.world_clock.changed.emit(main.world_clock.query())
	await _station(home.x,home.z)
	page.buttons[""].pressed.emit()
	_stage("auto", "阳光小屋    /    恢复自动")
	await _capture(108, -0.55, 0.42, 15.5, 5.7, 2.2)
	_check(not sea.query().manual and sea.query().region == "home_seabed", "automatic restored")
	_check(frame == 1605, "full recording (%d)" % frame)
