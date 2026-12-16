extends "res://tools/record_keepsake_story.gd"
## Reuse the isolated continuous-frame recorder, posed travel, real buttons and pickup checks.
const LAMP := "npc_bai_shi"
const PLOT := "home_plot"

func _isolated() -> bool:
	var project := ProjectSettings.globalize_path("res://").trim_suffix("/")
	return project.ends_with("/project") and ProjectSettings.get_setting("application/config/custom_user_dir_name") == "sea-verification/" + project.get_base_dir().get_file() + "/visual-tide-post-video" \
		and OS.get_cmdline_user_args() == PackedStringArray(["--skip-title","--nosave"]) and DisplayServer.get_name() != "headless"

func _preroll() -> bool:
	clock.paused = true
	await _watch(12)
	conditions = {"clock":"日历冻结，跳过三夜，按日推进菜地；仅切换旅人站位和潜水近景。","args":Array(OS.get_cmdline_user_args()), "initial":bag.all()}
	return _check(not main._autosave_on and bag.count("vegetable")==0 and bag.count("parts")==0 and bag.count("nutrient_mud")==0 and bag.count(CARGO)==0 and main.tide_post.rows().is_empty(),"初始行囊无预置")

func _finish() -> void:
	print("[tide-post-video] %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _mail(id: String, confirm := false) -> bool:
	var box = main.receiver
	if not box.visible: await _tap(KEY_L)
	if not _check(box.visible and main.tide_post.has_mail(id),"来信："+id): return false
	box.select_message(id)
	_mark("inbox_"+id)
	await _watch(23)
	await _tap(KEY_ENTER)
	if not _check(main.tide_post.to_dict().read.has(id),"信已打开"): return false
	_mark("read_"+id, {"letter":box._body.text})
	await _watch(70)
	if confirm:
		await _tap(KEY_ENTER)
		_mark("confirm_"+id)
		await _watch(25)
		await _tap(KEY_ENTER)
		await _watch(26)
	await _tap(KEY_ESCAPE); await _tap(KEY_ESCAPE)
	return _check(not box.visible and not main.input_blocked(),"返回现场")

func _crop(action: String) -> bool:
	var plot = main.farm_field.find(PLOT)
	main._open_spot_bubbles(plot)
	await _watch(14)
	var menu = main.hud.world_actions
	if not _check(menu.active, "菜箱操作：" + action): return false
	var commands := [action]
	if action == "plant": commands.append("seed:lettuce")
	for id in commands:
		var found := false
		for button in menu.buttons:
			if button.get_meta("action_id","") == id:
				found = true
				menu.select_index(menu.buttons.find(button))
				await _watch(14)
				await _tap(KEY_ENTER)
				break
		if not _check(found,"选项：" + id): return false
		await _watch(14)
	await _watch(21)
	return not failures

func _garden() -> bool:
	var plot = main.farm_field.find(PLOT)
	if not await _stand("zone1",plot.focus_position()): return false
	_mark("plant")
	if not await _crop("plant") or not await _crop("water"): return false
	if not _check(economy.farm.crop_of(PLOT)=="lettuce" and not economy.farm.is_dry(PLOT),"生菜浇水"): return false
	if not await _mail("hello"): return false
	if not await _talk(SAILOR,true): return false
	if not await _click(main.hud.command_buttons.close,"告别"): return false
	if not await _mail("order"): return false
	if not await _stand("zone1",plot.focus_position()): return false
	for i in 3:
		_cut("next_morning",{"day":clock.day+1})
		clock.rest_to_morning()
		economy.daily.observe(clock.query())
		await _watch(14)
		if i < 2 and not await _crop("water"): return false
	_mark("harvest")
	if not await _crop("harvest"): return false
	if not _check(bag.count("vegetable")==2,"实际收成"): return false
	if not await _mail("order",true): return false
	if not _check(bag.count("vegetable")==1 and bag.count("coins")==92 and bag.count("parts")==1,"首单交货"): return false
	if not await _mail("soil"): return false
	return await _mail("gear",true) and _check(main.tide_post.level()==2 and bag.count("coins")==76,"升级成功")

func _expedition() -> bool:
	_mark("depart")
	var corner = main.hud.corner
	if not await _click(corner.menu_button,"菜单"): return false
	await _watch(10)
	if not await _click(corner.buttons.dive,"潜水"): return false
	if not await _until(func(): return not dive.switching,60*FPS,"家园下潜"): return false
	if not _check(dive.active and dive.gear_status().level==2 and dive.runtime.map_id==Snapshot.HOME_MAP_ID,"二级装备"): return false
	var region = dive.runtime
	var shallow: Vector3 = region.dive_position()
	await _tap(KEY_X)
	var trip = region.get_node("ReefTrip")
	var bin: Node3D = trip.salvage.roof_case
	for i in 10:
		await _tap(KEY_C)
		if trip.tracking == bin: break
	if not _check(trip.tracking==bin,"找到营养箱"): return false
	await _watch(26)
	_mark("roof")
	_cut("roof",{"to":_xyz(bin.global_position)})
	var mover = region.dive_controller
	mover.set_process(false)
	region.debug_teleport(bin.global_position+Vector3(1.1,1.15,0))
	var camera: Camera3D = mover.camera
	camera.global_position = bin.global_position + Vector3(1.7,2.5,3.5)
	camera.look_at(bin.global_position + Vector3.UP * 0.7)
	camera.reset_physics_interpolation()
	await _watch(28)
	for i in 3:
		if not await _until(func(): return not trip.salvage.active and trip.salvage.near==bin,3*FPS,"等待箱盖与拾取提示 "+str(i)): return false
		_mark("case_"+str(i),{"prompt":trip.salvage.prompt()})
		await _watch(15)
		await _tap(KEY_G)
		await _watch(35)
	mover.set_process(true)
	if not _check(bag.count("nutrient_mud")==1,"采到营养泥"): return false
	_mark("hunter")
	var deep := Vector3(-90,region.dive_water_level()-107,0)
	_cut("deep",{"to":_xyz(deep)})
	region.debug_teleport(deep)
	if not await _until(func():return dive.danger_status().get("kind")=="hunter",70,"深水梭鱼"): return false
	await _watch(104)
	if not _check(dive.danger_status().hit,"梭鱼冲刺接触"): return false
	if not await _pickup(WORN,"kettle",38,26): return false
	if not await _pickup(CARGO,"mug",35,28): return false
	return await _surface(shallow)

func _route() -> void:
	if not await _garden() or not await _expedition(): return
	if not await _mail("mud"): return
	var plot = main.farm_field.find(PLOT)
	if not await _stand("zone1",plot.focus_position()): return
	_mark("enrich")
	if not await _crop("plant") or not await _crop("enrich"): return
	if not _check(economy.farm.state(PLOT).remaining==2 and bag.count("nutrient_mud")==0,"新苗省一天"): return
	if not await _mail("find") or not await _mail("repair"): return
	if not await _talk(LAMP,true) or not await _choose(panel,"function"): return
	if not await _choose(career,"buyer"): return
	_mark("condition")
	await _watch(66)
	if not await _choose(career,"sell_quote",CARGO): return
	await _watch(34)
	if not await _choose(career,"sell_confirm"): return
	_mark("paid",{"receipt":career.panel_snapshot().feedback})
	if not _check(bag.count("coins")==100 and bag.count(WORN)==1 and bag.count(CARGO)==0,"只出售完好件"): return
	await _watch(48)
	if not await _choose(career,"close"): return
	if world.is_modal(): await _tap(KEY_ESCAPE)
	if not await _mail("display"): return
	_mark("done")
	await _watch(18)

func _review() -> void:
	_check(marks.has_all(["plant","harvest","confirm_order","confirm_gear","case_2","hunter","enrich","condition","paid","read_display","done"]),"主线关键镜头")
	_check(not shots.is_empty() and shots.back().drawn-shots.front().drawn==shots.size()-1,"真实连续帧")
