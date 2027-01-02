extends "res://tools/record_ranch_life.gd"
## Staged Main capture. The fixture supplies the seven repaired sections, pantry and clock.
## Post each gift from the notebook, leave the garden to its keeper and visit by choice.
const Save := preload("res://src/save/save_game.gd")
var garden
var book
var service
var preview := OS.get_environment("GROVE_PREVIEW") == "1"

func _run() -> void:
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name",""))
	if not user.ends_with("/visual-canopy") or DisplayServer.get_name()=="headless" or not "--nosave" in OS.get_cmdline_user_args():
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.world_clock.paused = true
	main.weather_service.paused = true
	main.weather_service.set_weather("clear")
	await _watch(23)
	if main._title_active:
		main.title_camera.finish(main.cam)
		main._resume_after_avatar_or_title()
	await _watch(7)
	zone = main.get_node("World/SeaStructures/rooftop_ranch")
	var desk = zone.get_node("RepairPrompts/construction")
	var bag = root.get_node("Economy").inventory
	service = main.ranch.service
	book = main.building_controller.book
	garden = main.ranch.garden
	if OS.get_environment("WARM_PORCH") == "1":
		await _blue_cloth()
		_finish_film()
		return
	if OS.get_environment("XIAOMAN_VISIT") == "1":
		await _garden_visit()
		_finish_film()
		return
	var snapshot := Save.encode(main)
	snapshot.ranch.completed = service.AREAS.duplicate()
	snapshot.ranch.completed.erase("center")
	_check(Save.restore(main,snapshot).ok,"roof restored")
	for step in service.GROVE_STEPS:
		for id in step.cost: bag.set_count(id,bag.count(id)+step.cost[id])
	bag.set_count("vegetable",20)
	bag.set_count("fish",12)
	main.restore_world_state({"mode":0,"player":[desk.global_position.x,desk.global_position.y,desk.global_position.z],"zone":"rooftop_ranch","landing":"main","boat":[]})
	root.add_child(camera)
	_hour(10)
	_place(Vector3(-10,18,33),Vector3(0,1,0))
	await _watch(7)
	await _shot(28)
	_place(Vector3(-3,7,8),Vector3(-.8,0,-1))
	await _spot("center")
	for i in 30:
		if main.ranch.story.visible: break
		await _hold(1)
	await _story()
	_check(service.soil_state()==1,"soil")
	_place(Vector3(-11,16,35),Vector3(0,1,0))
	await _spot("construction")
	await _shot(104)
	if not _check(service.built(),"built"):
		_finish_film()
		return
	main.world_clock.wake_to_morning()
	_hour(9)
	_check(service.soil_state()==2,"next day")
	_place(garden.ROOT+Vector3(-.95,.81,1.37),garden.ROOT+Vector3.UP*.26)
	await _watch(6)
	await _shot(54)
	_place(Vector3(-10,18,33),Vector3(0,1,0))
	# Return to the ordinary home before the first letter. No desk or roof triggers.
	main._wake_at_home()
	await _watch(4)
	for index in 5:
		var step: Dictionary = service.GROVE_STEPS[index]
		_hour(10)
		main.hud.open_tab("notes")
		main.hud.notebook.show_category("life")
		await _watch(6)
		if index==0: await _shot(52)
		await _click(main.hud.notebook.action_button)
		if not _check(book.grove_active,"keeper letter opens"):
			_finish_film()
			return
		print("Letter ",index," starts ",frames)
		await _shot(88)
		await _click(book.find_child("GroveSubmit",true,false))
		_check(service.grove().sent and garden.stage==index,"posted once, growth waits")
		await _shot(60)
		main.building_controller.close()
		for i in step.days:
			main.world_clock.wake_to_morning()
			if index==3 and i in [0,2] or index==4 and i==5:
				_hour(10)
				await _observe()
		if not _check(garden.stage==index+1 and garden.visible,"stage "+str(index)):
			_finish_film()
			return
		_hour(10)
		await _observe()
		var cam_at: Vector3 = [Vector3(-4,4.1,7),Vector3(-7,7,12),Vector3(-10,10,19),Vector3(-12,14,29),Vector3(-13,14,39)][index]
		var y: float = [1.12,2.4,3.45,3.0,4.55][index]
		_place(cam_at,Vector3(-.68,y,-1.12))
		await _shot(36)
		_place(Vector3(-14,16,40),Vector3(0,4.6,0))
		if index in [1,4]: await _shot(40)
		print("Stage ",index+1," frames ",frames," tree ",garden.crown.mesh.get_aabb()," vertices ",garden.beds.mesh.surface_get_array_len(0))
	_hour(19.25)
	await _watch(14)
	await _observe()
	_hour(10)
	await _watch(12)
	main.hud.hide()
	await _watch(3)
	print("Tour starts ",frames)
	_place(garden.deck.transform*Vector3(-17,6,23),garden.deck.transform*Vector3(-7,-1,8))
	await _shot(82)
	_place(garden.deck.transform*Vector3(-8.7,-.68,10.95),garden.deck.transform*Vector3(-9,-1.24,8.24))
	await _shot(64)
	_place(garden.ROOT+Vector3(-2.9,1.55,4.15),garden.ROOT+Vector3.UP*.84)
	await _shot(62)
	for nest in garden.colony.get_children():
		var point: Vector3 = garden.ROOT+nest.position
		_place(point+Vector3(.45,.97,2.25),point+Vector3.UP*.24)
		await _shot(57)

	_place(Vector3(8,4.1,11),Vector3(-2,3,0))
	await _shot(58)
	_place(Vector3(-6,2.1,4.8),Vector3(-.2,3,0))
	await _shot(50)
	_place(Vector3(-20,10,42),Vector3(0,4.4,0))
	await _shot(48)
	_hour(17.8)
	await _watch(22)
	# Slowly approach the completed roof at dusk.
	for i in (1 if preview else 84):
		var t := smoothstep(0.0,1.0,i/83.0)
		_place(Vector3(-20+12*t,10+3*t,42-2*t),Vector3(0,4.4,0))
		await _hold(1)
	_hour(19.25)
	await _watch(16)
	await _shot(56)
	_place(Vector3(-7,4.4,12),Vector3(0,2,-1))
	await _shot(55)
	_place(garden.anchor()+Vector3(.45,1,2.2),garden.anchor()+Vector3.UP*.27)
	await _shot(68)
	_place(Vector3(-18,11,40),Vector3(0,4.4,0))
	await _shot(56)
	_finish_film()

func _observe() -> void:
	var before: Dictionary = service.to_dict()
	main.hud.open_tab("notes")
	main.hud.notebook.show_category("life")
	await _watch(4)
	await _click(main.hud.notebook.action_button)
	await _shot(29)
	await _click(book.find_child("GroveObserve",true,false))
	print("Observation ", main.world_clock.day, " ",service.garden_life(), " starts ",frames)
	await _story()
	_check(before==service.to_dict(),"observing is free")

func _story() -> void:
	if not _check(main.ranch.story.visible,"story started"): return
	var start := frames
	for i in 500:
		if not main.ranch.story.visible: break
		if not main.ranch.story.observing():
			var duration := roundi(main.ranch.story.LENGTHS[garden.stage]*FPS)
			if i==duration/2 or i==duration:
				await _click(main.hud.dialogue.close_button)
		if preview and i%46 != 16:
			await _watch(1)
		else:
			await _hold(1)
	print("Story ",garden.stage," frames ",start,"-",frames)
	_check(not main.ranch.story.visible and camera.current,"camera restored")

func _hour(h: float) -> void:
	main.world_clock.seconds = h*3600
	main.world_clock.changed.emit(main.world_clock.query())

func _place(eye: Vector3,target: Vector3) -> void:
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 40.0
	camera.global_position = garden.to_global(eye)
	camera.look_at(garden.to_global(target))
	camera.make_current()

func _shot(count: int) -> void:
	if preview: await _watch(count)
	await _hold(1 if preview else count)

func _finish_film() -> void:
	print("[canopy-film] %d checks, %d failures frames=%d" % [checks,failures,frames])
	quit(0 if failures==0 else 1)

func _tap(keycode: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = down
		if keycode == KEY_E:
			Input.parse_input_event(event)
			Input.flush_buffered_events()
		else:
			root.push_input(event,true)
		await _watch(4 if down else 2)

func _garden_visit() -> void:
	main.journey.begin_new_journey()
	main.journey.unlock_for_npc("npc_nan_zhi")
	_hour(9)
	await _watch(12)
	var girl: Node3D = main.npc_world_presenter.actor("npc_xiaoman")
	if not _check(is_instance_valid(girl) and girl.is_visible_in_tree(),"gardener at nursery"): return
	var point: Vector3 = girl.global_position
	var feet: Vector3 = main._berth_transfer.safe_feet(main.player,point+Vector3(-.9,0,.72),.45,.45)
	if not _check(feet.is_finite(),"stand by nursery"): return
	main.restore_world_state({"mode":0,"player":[feet.x,feet.y,feet.z],"zone":"rooftop_ranch","landing":"main","boat":[]})
	main.player.rotation.y = atan2(point.x-feet.x,point.z-feet.z)
	root.add_child(camera)
	camera.fov = 43
	camera.global_position = point+Vector3(-.94,2.67,3.70)
	camera.look_at(point+Vector3(-.51,1.05,.21))
	camera.make_current()
	await _watch(16)
	for i in 6:
		var node = main._near_action().get("node")
		if node != null and node.get("id")=="npc_xiaoman": break
		await _tap(KEY_Q)
	await _shot(40)
	await _tap(KEY_E)
	if not _check(main.ranch.story.visible and main.hud.dialogue.speaker_label.text.contains("小满"),"E talks to Xiaoman"): return
	for i in 3:
		await _shot(102)
		await _click(main.hud.dialogue.close_button)
	if not _check(service.allowed() and not main.ranch.story.visible,"greeting unlock"): return
	main._wake_at_home()
	for i in 9: main.world_clock.wake_to_morning()
	await _watch(8)
	if not _check(service.built(),"keeper then mends from afar"): return
	_place(Vector3(-11,13,29),Vector3(0,1,0))
	await _shot(42)
	root.get_node("Economy").inventory.set_count("soil",1)
	main.hud.open_tab("notes")
	main.hud.notebook.show_category("life")
	await _watch(6)
	await _shot(48)
	await _click(main.hud.notebook.action_button)
	if not _check(book.grove_active,"letter in notebook"): return
	await _shot(85)
	await _click(book.find_child("GroveSubmit",true,false))
	_check(service.grove().sent,"package delivered")
	await _shot(72)
	main.building_controller.close()
	main.world_clock.wake_to_morning()
	await _observe()

# WARM_PORCH=1 captures the same cloth on successive days without calling
# display() or injecting a garden stage. Each parcel is paid via the owner.
func _porch_cut(label: String, eye: Vector3, target: Vector3, shift: Vector3, count: int) -> void:
	print("[BlueCloth] ",label," at ",frames," day ",main.world_clock.day)
	_place(eye,target)
	await _watch(6)
	for i in (1 if preview else count):
		var t := .5 if preview else smoothstep(0.,1.,float(i)/(count-1))
		_place(eye+shift*t,target+.15*shift*t)
		camera.fov = 38
		await _hold(1)

func _send_to_roof(stage: int) -> bool:
	var paid: Dictionary = service.send_parcel(stage)
	return _check(paid.ok and service.grove().sent and garden.stage==stage-1,"posted "+str(stage))

func _mornings(count: int, h := 10.0) -> void:
	for day in count: main.world_clock.wake_to_morning()
	_hour(h)
	await _watch(6)

func _blue_cloth() -> void:
	main.journey.begin_new_journey()
	main.journey.unlock_all()
	var bag = root.get_node("Economy").inventory
	for step in service.GROVE_STEPS:
		for id in step.cost: bag.set_count(id,bag.count(id)+step.cost[id])
	root.add_child(camera)
	_place(Vector3(-9,7,27),Vector3(-4,0,2))
	main.hud.hide()
	main.markers.hide()
	main.hover.hide()
	await _mornings(9)
	if not _check(service.built() and service.soil_state()==2,"Xiaoman mended the roof while away"): return
	if not _send_to_roof(1): return
	await _mornings(1)
	var porch = garden.porch
	var vine = garden.trellis
	if not _check(porch.blanket and not porch.table and garden.stage==1,"a blanket in the breeze"): return
	await _porch_cut("steps",garden.deck.transform*Vector3(-10,4.7,25),garden.deck.transform*Vector3(-5,-.3,5),Vector3(3,-.85,-2),65)
	await _porch_cut("cloth",porch.shot_eye("line"),porch.shot_target("line"),Vector3(-.8,-.14,-.33),78)
	if not _send_to_roof(2): return
	await _mornings(2)
	var bed: Vector3 = garden.cats.transform*garden.cats.BED
	if not _check(garden.stage==2 and porch.blanket,"arrival day"): return
	await _porch_cut("cats arrive",bed+Vector3(.42,.94,2.51),bed+Vector3(0,.46,.14),Vector3(-.24,0,-.2),58)
	if not _send_to_roof(3): return
	await _mornings(1)
	if not _check(not porch.blanket,"cloth taken down"): return
	await _porch_cut("laundry",porch.shot_eye("line"),porch.shot_target("line"),Vector3(-.43,-.27,-.39),46)
	await _mornings(3,11)
	if not _check(garden.stage==3 and service.garden_life().cat_days>=3,"the cats are home"): return
	await _porch_cut("quilt",bed+Vector3(.32,.84,2.22),bed+Vector3(0,.54,.24),Vector3(-.46,-.04,-.21),118)
	_hour(18.13)
	await _porch_cut("nap",bed+Vector3(-.27,.86,2.06),bed+Vector3(0,.47,.15),Vector3(.19,-.01,-.18),69)
	if not _send_to_roof(4): return
	await _mornings(6,10)
	if not _check(vine.buds>0 and vine.flowers==0,"the vine has buds"): return
	await _porch_cut("buds",vine.eye(),vine.target(),Vector3(.38,.04,-.16),53)
	if not _send_to_roof(5): return
	await _mornings(2,10)
	var first: int = vine.flowers
	if not _check(first>0 and not porch.table,"the first blue stars"): return
	await _porch_cut("bloom",vine.eye(),vine.target(),Vector3(.83,0,-.17),61)
	await _mornings(2,15)
	if not _check(porch.table and not porch.supper and vine.flowers>first,"the table is set"): return
	await _porch_cut("set",porch.shot_eye("table"),porch.shot_target("table"),Vector3(.48,.12,-.03),52)
	await _mornings(2,17)
	if not _check(porch.supper and service.grove().sent,"soup is on, still awaiting the birds"): return
	_place(Vector3(-8,9,33),Vector3(0,3,1))
	main.hud.show()
	main.hud.toast("",.001)
	main.hud.open_tab("notes")
	main.hud.notebook.show_category("life")
	await _watch(6)
	if not await _click(main.hud.notebook.action_button): return
	if not _check(book.grove_active,"read Xiaoman's note"): return
	print("[BlueCloth] letter at ",frames," ",service.grove().letter)
	await _hold(1 if preview else 110)
	main.building_controller.close()
	main.hud.hide()
	main.markers.hide()
	main.hover.hide()
	await _mornings(2,17.4)
	if not _check(garden.stage==5 and porch.supper and porch.lit_windows==4,"homecoming"): return
	await _porch_cut("all stars",Vector3(-17,2,18),Vector3(-9.01,-.77,11),Vector3(7,-1.6,.1),88)
	await _porch_cut("low flight",Vector3(-6.4,-1.04,14.9),Vector3(-4,-1.84,11.4),Vector3(1.41,.26,-.68),60)
	_hour(19.06)
	await _porch_cut("windows",porch.shot_eye("windows"),porch.shot_target("windows"),Vector3(1.66,.1,-1),66)
	await _porch_cut("two bowls",porch.shot_eye("table"),porch.shot_target("table"),Vector3(.88,-.21,-.18),106)
	await _porch_cut("harbour",Vector3(-11,8,37),Vector3(-.8,4.9,0),Vector3(-5,2.4,5),104)
