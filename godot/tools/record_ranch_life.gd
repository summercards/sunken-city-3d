extends SceneTree
## visual-ranch-life-video：顶层牧场修复、经营与存读实机录像。
## 仅隔离工程、真实渲染器；连续读取绘制帧并另存 JPG，由外部编码为 MP4。
const TAG := "[ranch-video]"
const OUTPUT := "res://outputs/ranch-life-video"
const FPS := 24
var main
var checks := 0
var failures := 0
var frames := 0
var zone
var camera := Camera3D.new()

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		print(TAG, " FAIL ", label)
	return ok

func _isolated() -> bool:
	var project := ProjectSettings.globalize_path("res://").replace("\\", "/").trim_suffix("/")
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", ""))
	return project.ends_with("/project") and user.ends_with("/visual-ranch-life-video") \
		and OS.get_cmdline_user_args() == PackedStringArray(["--skip-title", "--nosave"]) \
		and DisplayServer.get_name() != "headless"

func _watch(count: int) -> void:
	for i in count:
		await process_frame

func _capture() -> void:
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		_check(false, "帧读取失败 %d" % frames)
		return
	if image.save_jpg(OUTPUT.path_join("%05d.jpg" % frames), 0.95) != OK:
		_check(false, "写帧失败 %d" % frames)
		return
	frames += 1

func _hold(count: int) -> void:
	for i in count:
		await process_frame
		await RenderingServer.frame_post_draw
		_capture()

func _click(button: Control) -> bool:
	if not _check(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled, "可见可用按钮 " + str(button.name)):
		return false
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	await _watch(2)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await _watch(2)
	return true

func _spot(id: String) -> void:
	var spot = zone.get_node("RepairPrompts/"+id)
	var pos: Vector3 = spot.global_position + Vector3.UP*0.01
	main.actor_controller.restore_pose({"mode":0,"player":[pos.x,pos.y,pos.z]})
	main.player.set_scene_ground(true)
	root.get_node("GameState").enter_zone("rooftop_ranch")
	main.interactor.active = true
	main.interactor.set_interaction_context("shore")
	await _watch(5)
	_check(main.actor_controller.interact_here(spot),"interact "+id)
	await _watch(5)

func _view(x: float, width: float) -> void:
	var target: Vector3 = zone.to_global(Vector3(x,63.0-zone.get_meta("lowered_m"),1.0))
	camera.size = width
	camera.position = target+Vector3(-16,28,38)
	camera.look_at(target)
	camera.make_current()

func _run() -> void:
	if not _check(_isolated(), "isolated"): quit(2); return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.world_clock.paused = true
	main.weather_service.paused = true
	main.world_clock.seconds = 10.0*3600.0
	main.world_clock.changed.emit(main.world_clock.query())
	main.weather_service.set_weather("clear")
	await _watch(24)
	if main._title_active:
		main.title_camera.finish(main.cam)
		main._resume_after_avatar_or_title()
	await _watch(8)
	main.journey.begin_new_journey()
	zone = main.get_node("World/SeaStructures/rooftop_ranch")
	var desk = zone.get_node("RepairPrompts/construction")
	var bag = root.get_node("Economy").inventory
	bag.set_count("tomato",3)
	bag.set_count("fish",6)
	var seeds: int = bag.count("tomato_seed")
	var mud: int = bag.count("nutrient_mud")
	main.restore_world_state({"mode":0,"player":[desk.global_position.x,desk.global_position.y,desk.global_position.z],"zone":"rooftop_ranch","landing":"main","boat":[]})
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view(0,34)
	await _watch(10)
	_check(not zone.can_repair("west"),"locked")
	await _hold(32)
	main.ranch.greet()
	for i in 3:
		await _hold(64)
		await _click(main.hud.dialogue.close_button)
	_check(zone.can_repair("west"),"unlock")
	await _hold(58)
	for area in ["west","house","center","east","greenhouse_floor","greenhouse","tower_floor","tower"]:
		if area in ["west","center","greenhouse_floor","tower_floor"]:
			_view({"west":-11,"center":0,"greenhouse_floor":9,"tower_floor":15}[area],16)
		await _spot(area)
		await _hold(35 if area=="house" else 25)
		if main.ranch.story.visible: main.ranch.story.finish()
		_check(zone.repair_progress(area)=="complete",area)
	_check(main.journey.task_done("ranch"),"tutorial")
	_view(0,34)
	await _hold(26)
	await _spot("construction")
	await _hold(116)
	_check(main.ranch.service.built(),"built")
	var panel = main.ranch.panel
	await _spot("construction")
	if not _check(panel.visible,"open desk"):
		_finish()
		return
	await _hold(37)
	await _click(panel.find_child("Recipe1",true,false))
	await _hold(33)
	var submit = panel.find_child("Submit",true,false)
	await _click(submit)
	await _hold(46)
	_check(bag.count("tomato")==2,"input")
	panel.close()
	var save = preload("res://src/save/save_game.gd")
	var path := "user://ranch_video.json"
	_check(save.write(path,main).ok,"save game")
	var read: Dictionary = save.read(path,main.save_registry)
	_check(read.ok and save.restore(main,read.snapshot).ok and main.ranch.service.query().batch=="tomato","load game")
	main.world_clock.wake_to_morning()
	_view(0,29)
	await _hold(36)
	main.hud.open_tab("notes")
	main.hud.notebook.show_category("life")
	await _watch(8)
	_check(main.hud.notebook.selected=="ranch", "notebook batch")
	await _hold(62)
	main.hud.close_card()
	await _watch(8)
	await _spot("construction")
	await _hold(39)
	await _click(submit)
	_check(bag.count("tomato_seed")==seeds+2,"seeds collected")
	await _hold(45)
	await _click(panel.find_child("Recipe6",true,false))
	await _hold(35)
	await _click(submit)
	await _hold(40)
	_check(bag.count("fish")==3,"fish spent")
	main.world_clock.wake_to_morning()
	await _hold(50)
	await _click(submit)
	await _hold(45)
	_check(bag.count("nutrient_mud")==mud+1,"mud collected")
	await _click(panel.find_child("Close",true,false))
	_check(not panel.visible and not main.hud.is_modal(),"close")
	_view(0,34)
	await _hold(36)
	_finish()

func _finish() -> void:
	print(TAG," %d checks, %d failures frames=%d" % [checks,failures,frames])
	quit(0 if failures==0 else 1)
