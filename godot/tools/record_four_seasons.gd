extends "res://tools/record_ranch_life.gd"
const OUT := "res://outputs/four-seasons"
var feast
var shoal
var proof := false
var host

func _run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name","")).ends_with("/visual-four-seasons") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	proof = OS.get_environment("YEAR_CHECK") == "1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.world_clock.paused = true
	main.weather_service.paused = true
	main.weather_service.set_weather("clear")
	await _watch(24)
	if main._title_active:
		main.title_camera.finish(main.cam)
		main._resume_after_avatar_or_title()
	# Allow the title transition and deferred HUD cleanup to finish even
	# when proof mode cuts the first camera move down to a single frame.
	await _watch(48)
	main.journey.begin_new_journey()
	zone = main.get_node("World/SeaStructures/rooftop_ranch")
	host = main.festivals
	feast = host.feast
	shoal = host.shoal
	root.add_child(camera)
	RenderingServer.frame_pre_draw.connect(_hide_travel_markers)
	if OS.get_environment("NEIGHBOR_FILM")=="1" or OS.get_environment("SEA_LIGHTS")=="1":
		if OS.get_environment("NEIGHBOR_FILM")=="1": await _neighbors()
		else: await _sea_nights()
		print("[year-film] %d checks, %d failures frames=%d" % [checks,failures,frames])
		quit(0 if failures==0 else 1)
		return
	for row in [[1,10.5],[1,19.4],[2,18.9],[38,11.5],[39,15.5],[40,20],[69,11.5],[70,15.0],[71,17.2],
			[106,15.5],[107,17.45],[108,19.5],[111,12],[112,16.4],[113,19.1]]:
		var day:int = row[0]
		await _date(day,row[1])
		if day==113: _check(main.world_clock.query().year==2,"second year")
		var prep:bool=host.feast._setup_step<3
		await _travel(feast,38 if prep else 55)
		if prep and host.feast._setup_step==1:
			_check(feast.present_count()==2,"early setup before dinner")
			continue
		if not await _event(day,prep): break
	_check(feast._guests.size()==9 and shoal._bays.size()==2,"guests and water")
	print("[year-film] %d checks, %d failures frames=%d" % [checks,failures,frames])
	quit(0 if failures==0 else 1)

func _hide_travel_markers() -> void:
	if is_instance_valid(main) and is_instance_valid(main.markers):
		main.markers.hide()
		if is_instance_valid(main._fishery_marker): main._fishery_marker.hide()

func _capture() -> void:
	var picture := root.get_texture().get_image()
	if picture.save_jpg(OUT.path_join("%05d.jpg" % frames),.96)!=OK:
		_check(false,"write frame")
	frames+=1

func _date(day:int,hour:float) -> void:
	main.world_clock.day = day
	main.world_clock.seconds = hour*3600
	main.world_clock.changed.emit(main.world_clock.query())
	main.hud.toast("",.001)
	await _watch(10)
	_check(main.hud.clock_label.text.contains(main.world_clock.date_text(day)),"calendar "+str(day))

func _travel(subject:Node3D, count:int) -> void:
	camera.fov = 46 if subject==shoal else 38
	camera.make_current()
	var eye:Vector3 = subject.camera_eye()
	var goal:Vector3 = subject.camera_target()
	var side := (goal-eye).normalized().cross(Vector3.UP)
	for i in (1 if proof else count):
		main.markers.hide()
		camera.global_position = eye+(eye-goal)*.14*(1.-i/float(count))+side*(i/float(count)-.5)*.74
		camera.look_at(goal)
		await _hold(1)

func _beat(count:int) -> void:
	if proof: await _watch(32)
	await _hold(1 if proof else count)

func _tap(code:Key) -> void:
	for pressed in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=code
		key.physical_keycode=code
		key.pressed=pressed
		root.push_input(key,true)
		await process_frame

func _reply(index:int) -> bool:
	var buttons:Array = main.hud.dialogue.choice_buttons
	if not _check(buttons.size()==2,"two replies"): return false
	return await _click(buttons[index])

func _event(day:int, prep:bool) -> bool:
	var book=main.hud.notebook
	main.hud.open_tab("notes")
	book.show_category("life")
	var index:int = book.entries.find_custom(func(row): return row.id=="festival")
	if not _check(index>=0,"party card"): return false
	book.select_card(index)
	await _watch(3)
	if proof or day in [1,2,112] or prep: await _beat(67)
	if not _check(book.is_visible_in_tree() and book.action_button.is_visible_in_tree(),"invitation ready on day "+str(day)): return false
	if not await _click(book.action_button): return false
	if not _check(host.visiting(),"join the party"): return false
	await _beat(69)
	if prep:
		await _tap(KEY_ENTER)
		await _beat(72)
		await _tap(KEY_ENTER)
		return _check(not host.visiting() and feast.present_count()==2,"visit during preparations")
	if day==2:
		if not await _reply(1): return false
		for j in 3:
			await _beat(74)
			await _tap(KEY_ENTER)
		return _check(not host.visiting() and host.events.memory("spring").choice==0,"after supper riddle")
	if day==113:
		_check(main.hud.dialogue.line_label.text.contains("归"),"they remember")
		# Use the second year's dinner to show the other two crafts.
	await _tap(KEY_ENTER)
	await _beat(65)
	if day in [1,113]:
		for craft in [0,1]:
			if not await _reply(craft if day==1 else 1-craft): return false
			await _beat(68)
			await _tap(KEY_ENTER)
			await _beat(60)
	if not await _reply(0 if day in [1,40] else 1): return false
	await _beat(76 if day!=40 else 115)
	await _tap(KEY_ENTER)
	if not _check(not host.visiting() and host.events.attended(main.world_clock.query()),"kept our reply"): return false
	await _travel(shoal if day==40 else feast,46)
	return true

func _pan_lights(view:int, count:int) -> void:
	main.hud.hide()
	camera.make_current()
	var eye:Vector3=host.garlands.camera_eye(view)
	var goal:Vector3=host.garlands.camera_target(view)
	var side:Vector3=(goal-eye).normalized().cross(Vector3.UP)
	camera.fov=45
	for i in (1 if proof else count):
		var t:=.5 if proof else smoothstep(0.,1.,float(i)/float(count-1))
		camera.global_position=eye+side*(t-.5)*3.3+(eye-goal)*.04*(1.-t)
		camera.look_at(goal)
		await _hold(1)

	main.hud.show()

func _sea_nights() -> void:
	main.journey.unlock_all()
	var ranch=main.ranch
	var service=ranch.service
	var bag=root.get_node("Economy").inventory
	var stages: Array = [service.to_dict()]
	for parcel in service.GROVE_STEPS:
		for item in parcel.cost: bag.set_count(item,bag.count(item)+parcel.cost[item])
	for i in 9: main.world_clock.wake_to_morning()
	if not _check(service.built(),"Xiaoman finished the roof"): return
	stages.append(service.to_dict())
	for parcel in service.GROVE_STEPS:
		if not _check(service.send_parcel(parcel.stage).ok,"letter %d" % parcel.stage): return
		for i in parcel.days: main.world_clock.wake_to_morning()
		if not _check(service.grove_stage()==parcel.stage,"real growth"): return
		stages.append(service.to_dict())
	# Compare the same date and angle. Replay only the states reached above.
	await _date(97,19.35)
	for i in stages.size():
		ranch.restore(stages[i])
		await _watch(10)
		_check(host.tier()==i and host.flotilla.count()==3+2*i,"coverage %d" % i)
		await _pan_lights(6,48)
		if i in [1,3,5]: await _pan_lights(i,55)
	for day in [1,40,71,97,108]:
		await _date(112+day,19.55)
		await _pan_lights(6,56)
		if day!=97:
			_check(host.sea_invitation().is_empty() and host.flotilla.count()==0,"no floating lights at dinner")
			await _travel(feast,53)
			if not await _event(day,false): return
			continue
		_check(not feast.visible and host.flotilla.count()==15,"the watch has no dinner")
		var book=main.hud.notebook
		main.hud.open_tab("notes")
		book.show_category("life")
		var i:int=book.entries.find_custom(func(row): return row.id=="sea_lights")
		if not _check(i>=0,"sea invitation"): return
		book.select_card(i)
		await _watch(4)
		await _beat(76)
		if not await _click(book.action_button): return
		if not _check(host.visiting(),"night on the water"): return
		await _beat(86)
		await _tap(KEY_ENTER)
		await _beat(74)
		if not await _reply(0): return
		await _beat(122)
		await _tap(KEY_ENTER)
		if not _check(not host.visiting(),"return from the water"): return
		await _travel(host.flotilla,53)

# Reopen a table with the annual dinner already completed. Date and family
# memory are fixtures. The real notebook, choices, runner and camera are live.
func _neighbors() -> void:
	for day in [1,2,3,40,41,42,71,72,73,97,98,108,109,110]:
		await _date(day,19.55)
		var watch:bool = day in [97,98]
		var spring:bool = day<=3
		if day in [1,40,71,108]:
			if not _check(host.events.finish(main.world_clock.query(),day,0,0 if spring else -1,1 if spring else -1),"annual dinner"): return
			host.refresh()
			await _travel(feast,40)
		elif day==97: await _pan_lights(host.tier(),40)
		var before:Dictionary = host.events.to_dict()
		var book=main.hud.notebook
		main.hud.open_tab("notes")
		book.show_category("life")
		var card:String="sea_lights" if watch else "festival"
		var index:int=book.entries.find_custom(func(row):return row.id==card)
		if not _check(index>=0,"tonight's card"):return
		book.select_card(index)
		await _watch(4)
		print("[neighbor] day=",day," frame=",frames)
		await _beat(49)
		if not await _click(book.action_button):return
		if not _check(host.visiting(),"live conversation"):return
		await _beat(82)
		if not spring:
			await _tap(KEY_ENTER)
			await _beat(86)
		if not await _reply(1 if day in [2,41,42,72,98] else 0):return
		for j in (3 if spring else 1):
			await _beat(88)
			await _tap(KEY_ENTER)
		if not _check(not host.visiting() and host.events.to_dict()==before,"keep the original dinner"):return
