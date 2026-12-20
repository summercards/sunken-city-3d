extends SceneTree
## Exercise five remote deliveries through the notebook, with real clock and inventory events.
const Save := preload("res://src/save/save_game.gd")
const DAYS := [1, 2, 4, 6, 8]
const COSTS := [
	{"soil":1}, {"wood":6}, {"wood":4,"rope":2},
	{"sea_worm":3}, {"flower_blue":2, "tomato":2}
]
var main
var service
var bag
var desk
var book
var checks := 0
var failures := 0
var legacy: Dictionary

func _init() -> void: run.call_deferred()

func check(ok: bool, reason: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [canopy] ", reason)
	return ok

func visit() -> void:
	var p: Vector3 = desk.global_position
	main.restore_world_state({"mode":0,"zone":"rooftop_ranch","landing":"main","boat":[],"player":[p.x,p.y,p.z]})
	await physics_frame
	await physics_frame
	check(main._land_reach_reason(desk) == "", "within the real rooftop trigger")

func denied(target: int, reason: String) -> void:
	var before: Dictionary = service.to_dict()
	var inventory: Dictionary = bag.to_dict()
	var result: Dictionary = service.send_parcel(target)
	check(not result.ok and result.message != "", "reject " + reason)
	check(service.to_dict() == before and bag.to_dict() == inventory, "no payment or progress on " + reason)

func open_letter() -> Button:
	var controller = main.building_controller
	if not controller.active: controller.open()
	book.show_home()
	await process_frame
	var entry := book.find_child("HomeAction2",true,false) as Button
	if not check(entry != null and entry.is_visible_in_tree() and not entry.disabled and entry.get_meta("project") == "grove", "letter available without the fishery"): return null
	entry.pressed.emit()
	await process_frame
	var submit := book.find_child("GroveSubmit",true,false) as Button
	if not check(book.grove_active and submit != null and (submit.is_visible_in_tree() or (service.grove_stage()==5 and submit.disabled)), "letter page opens from home projects"): return null
	return submit

func key_press(code: Key, echo := false) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	key.echo = echo
	root.push_input(key,true)
	key.pressed = false
	key.echo = false
	root.push_input(key,true)

func first_sprout() -> void:
	var zone := main.get_node("World/SeaStructures/rooftop_ranch") as Node3D
	var anim := zone.get_node("BuildingAnimation") as AnimationPlayer
	var garden = main.ranch.garden
	var story = main.ranch.story
	var original := Save.encode(main)
	var cam := root.get_camera_3d()
	check(service.soil_state()==0 and not garden.visible,"unrepaired roof has no open soil")
	if not check(zone.play_repair("center"),"start central paving repair"): return
	anim.advance(anim.get_animation("center").length+.1)
	check(story.visible and root.get_camera_3d()!=cam and main.hud.dialogue.conversation_owner==&"ranch","missing brick starts a shot")
	check(service.soil_state()==1 and garden.soil==1 and garden.visible and not garden.crown.visible,"only old soil on repair day")
	check(not zone.get_node(garden.TILE).visible and garden.get_node("TreeBed").collision_layer==0,"missing brick has no obstacle")
	var dialogue = main.hud.dialogue
	check(dialogue.speaker_label.text.contains("小满") and dialogue.page_label.text=="1 / 2","uses resident dialogue first page")
	check(not main.hud._backdrop.visible and not main.hud.command_buttons.close.is_visible_in_tree(),"story has no menu dim or duplicate close")
	await process_frame
	await process_frame
	var text_before: String = dialogue.line_label.text
	key_press(KEY_E,true)
	check(dialogue.line_label.text==text_before and story.visible,"held interact never advances")
	if dialogue.line_label.visible_characters>=0:
		key_press(KEY_SPACE)
		check(dialogue.line_label.text==text_before and dialogue.line_label.visible_characters==-1,"space reveals only "+ str([dialogue.page_label.text,dialogue.line_label.visible_characters,story._activation,Engine.get_process_frames()]))
		await process_frame
	key_press(KEY_ENTER)
	check(story.visible and dialogue.page_label.text=="2 / 2","confirm advances one page "+str([dialogue.page_label.text,dialogue.line_label.visible_characters,story._activation,Engine.get_process_frames()]))
	var day_one := Save.encode(main)
	check(day_one.ranch.get("soil_day")==main.world_clock.day,"persist repair date")
	check(Save.restore(main,day_one).ok and not story.visible and root.get_camera_3d()==cam,"restore interrupts shot without replay")
	check(not dialogue.panel.visible and dialogue.conversation_owner==&"", "shared paper released")
	main.hud.show_dialogue("测试","可以继续交谈")
	check(dialogue.line_label.text=="可以继续交谈" and dialogue.panel.visible,"other speaker can reuse same dialogue")
	dialogue.close_line()
	check(service.soil_state()==1 and not garden.crown.visible,"same day restore does not grow a shoot")
	for bad_day in [0,1.5,main.world_clock.day+1]:
		var bad := day_one.duplicate(true)
		bad.ranch.soil_day = bad_day
		check(not Save.restore(main,bad).ok and service.to_dict()==day_one.ranch, "reject invalid soil date %s" % bad_day)
	var no_brick := original.duplicate(true)
	no_brick.ranch.soil_day = main.world_clock.day
	check(not Save.restore(main,no_brick).ok and service.to_dict()==day_one.ranch,"reject repair date without central paving")
	var finished := day_one.duplicate(true)
	finished.ranch.completed = service.AREAS + [service.BUILD]
	check(Save.restore(main,finished).ok,"roof can be completed before the shoot emerges")
	main.journey.unlock_for_npc("npc_nan_zhi")
	await visit()
	for id in COSTS[0]: bag.set_count(id,COSTS[0][id])
	check(service.grove().blocked.contains("明天"), "the bare-earth day blocks the first purchase")
	denied(1, "same-day protection even with the materials")
	check(Save.restore(main,day_one).ok,"return to the initial central repair")
	main.world_clock.wake_to_morning()
	check(not service.built() and service.soil_state()==2 and garden.crown.visible and garden.crown.mesh!=null,"a shoot appears after one night before any facility")
	check(not story.visible and not garden.birds.visible and service.grove_stage()==0,"waking does not force a shot, buy an upgrade or attract birds")
	var dawn := Save.encode(main)
	check(Save.restore(main,original).ok and not garden.visible and zone.get_node(garden.TILE).visible,"earlier slot clears the sprout and resets the paver")
	var loaded := Save.restore(main,dawn)
	check(loaded.ok and garden.soil==2 and not story.visible, "new dawn restores the shoot without replay %s, service %d, garden %d" % [loaded,service.soil_state(),garden.soil])
	check(Save.restore(main,day_one).ok and service.soil_state()==1 and garden.soil==1,"returning to the repair day hides the shoot")
	check(Save.restore(main,original).ok,"return to the first day")

func night_lights() -> void:
	var garden = main.ranch.garden
	var lamps: Array = garden.find_children("*","OmniLight3D",false,false)
	var sky: Array = garden.find_children("*","SpotLight3D",false,false)
	var morning := Save.encode(main)
	main.world_clock.seconds = 12 * 3600
	await process_frame
	await process_frame
	check(lamps.all(func(light): return not light.visible) and sky.size()==1 and not sky[0].visible,"artificial illumination off at noon")
	main.world_clock.seconds = 21 * 3600
	await process_frame
	await process_frame
	check(sky.size()==1 and sky[0].visible and sky[0].shadow_enabled and sky[0].light_energy>0,"moon casts shadows after dark")
	check(lamps.size()>=2 and lamps.all(func(light): return light.visible and light.shadow_enabled and light.light_energy>0),"lanterns cast shadows after dark")
	check(garden.birds.hour==21,"birds share the clock at night")
	check(Save.restore(main,morning).ok,"restore all clocks after night lighting probe")
	await process_frame
	await process_frame

func roundtrip(stage: int) -> bool:
	var slot := "user://canopy_%d.json" % stage
	var before: Dictionary = service.to_dict()
	var inventory: Dictionary = bag.to_dict()
	var written := Save.write(slot,main)
	if not check(written.ok,"disk save stage %d %s" % [stage,written.reason]): return false
	var disk := Save.read(slot,main.save_registry)
	if not check(disk.ok, "read stage %d %s" % [stage,disk.reason]): return false
	# JSON decodes numbers as floats; compare individual values before the owner casts them.
	var grove: Dictionary = disk.snapshot.ranch.grove
	for key in ["stage", "since", "batches"]:
		check(grove[key] == before.grove[key], "disk stage %d preserves %s" % [stage,key])
	if not check(Save.restore(main,legacy).ok and service.grove().stage == 0 and service.grove().batches == 0,"pre-letter slot clears stage %d" % stage): return false
	var garden = main.ranch.garden
	check(garden.visible and garden.soil==2 and garden.stage==0 and garden.get_node("TreeBed").collision_layer == 0 and garden.crown.mesh != null, "legacy repaired slot exposes the shoot without a trunk obstacle")
	var loaded := Save.restore(main,disk.snapshot)
	if not check(loaded.ok, "restore stage %d %s" % [stage,loaded.get("reason","")]): return false
	check(JSON.parse_string(JSON.stringify(service.to_dict())) == JSON.parse_string(JSON.stringify(before)), "recover all ranch fields at stage %d" % stage)
	check(bag.to_dict() == inventory, "restore without double payment at stage %d" % stage)
	await physics_frame
	await physics_frame
	check(not main.ranch.story.visible and garden.visible and garden.stage == stage and garden.crown.scale.is_equal_approx(Vector3.ONE), "restore complete canopy without replay")
	check(garden.cats.visible==(stage>=2) and garden.cats.settled==(stage>=2),"cats recover at shelter")
	check(garden.colony.visible==(stage>=4),"swallows arrive in fourth phase")
	if stage>=4:
		check(garden.colony.get_node("Finches").visible==(stage==5),"finches arrive in fifth phase")
	check(garden.birds.settled == (stage>=3),"only a mature fork hosts a settled wild nest on restore")
	check(not before.has("nest"),"wild birds never create the player's pet")
	if stage>=3:
		var nest := garden.birds.get_node("WildNest") as Node3D
		check(nest.position.is_equal_approx(garden.anchor()),"nest sits on this stage's fork")
		for n in 2:
			check(nest.get_node("Parent%d"%n).is_visible_in_tree(),"wild parent %d is home" % n)
			check(nest.get_node("Chick%d"%n).is_visible_in_tree()==(stage>=4),"chick %d hatches only after the fourth build" % n)
	check(garden.crown.mesh.get_aabb().size.y > [0,1,3,6,9,13][stage], "distinct canopy height")
	var bed = garden.get_node("TreeBed")
	# Transform both endpoints. The placed roof is scaled, so fixed world offsets
	# can start the ray inside the mature trunk.
	var trunk: Vector3 = garden.ROOT + Vector3.UP*.8
	var query := PhysicsRayQueryParameters3D.create(garden.to_global(trunk + Vector3.RIGHT*1.5), garden.to_global(trunk),8192)
	var hit := bed.get_world_3d().direct_space_state.intersect_ray(query) as Dictionary
	check(hit.get("collider") == bed, "walking into the trunk is blocked by the tree at the missing brick " + str(hit))
	check(main.ranch.card().icon=="paradise" and main.ranch.card().action=="ranch_letter","notebook tracks current garden")
	if stage==5: await night_lights()
	return check(main._land_reach_reason(desk) != "", "delivery stays remote")

func clutch() -> void:
	var birds := main.ranch.garden.birds as Node3D
	var nest := birds.get_node("WildNest")
	var before := Save.encode(main)
	var first := {}
	for days in 5:
		var eggs := int(days>=1) + int(days>=3)
		check(service.grove().life.eggs==eggs,"clutch day %d" % days)
		check(nest.get_node("Egg0").visible==(eggs>0) and nest.get_node("Egg1").visible==(eggs==2),"actual spotted eggs day %d" % days)
		check(not main.ranch.story.visible and not nest.get_node("Chick0").visible,"no unsolicited shot or premature hatch")
		if days == 1: first = Save.encode(main)
		main.world_clock.wake_to_morning()
	check(Save.restore(main,first).ok and nest.get_node("Egg0").visible and not nest.get_node("Egg1").visible,"one egg on earlier date")
	check(Save.restore(main,before).ok and not nest.get_node("Egg0").visible,"empty on nesting day")

func observe() -> void:
	var submit := await open_letter()
	if submit == null: return
	var button := book.find_child("GroveObserve",true,false) as Button
	if not check(button!=null and button.is_visible_in_tree() and not button.disabled,"visit button available"): return
	var previous := root.get_camera_3d()
	var state: Dictionary = service.to_dict()
	var inventory: Dictionary = bag.to_dict()
	button.pressed.emit()
	await process_frame
	check(main.ranch.story.visible and not book.grove_active and previous!=root.get_camera_3d(),"live visit starts")
	var garden = main.ranch.garden
	for i in range(garden.stage-3):
		main.ranch.story._process(6.5)
		check(main.ranch.story._view_index == i+1 and garden._watch_focus.is_finite(),"secondary nest gets unobstructed day view")
		check(garden._paint.get_shader_parameter("focus")==garden._watch_focus,"foliage follows the selected nest")
	main.ranch.story.finish()
	check(not garden._watch_focus.is_finite(),"no stale cutout after observation")
	check(previous==root.get_camera_3d() and service.to_dict()==state and bag.to_dict()==inventory,"observation restores control without mutations")

func mail(index: int) -> bool:
	var target := index+1
	var cost: Dictionary = COSTS[index]
	var step: Dictionary = service.grove().steps[index]
	check(step.stage == target and step.days == DAYS[index] and step.cost == cost, "letter costs %d" % target)
	denied(target+1,"skip a letter")
	var key: String = cost.keys().back()
	var held: int = bag.count(key)
	bag.set_count(key,cost[key]-1)
	denied(target,"one material short")
	bag.set_count(key,held)
	var before: Dictionary = bag.to_dict().counts
	main.hud.open_tab("notes")
	main.hud.notebook.show_category("life")
	main.hud.notebook.action_button.pressed.emit()
	await process_frame
	var submit := book.find_child("GroveSubmit",true,false) as Button
	if not check(book.grove_active and submit!=null and not submit.disabled and book.from_notes,"remote letter %d"%target): return false
	var reentries: Array = []
	var reenter := func(id,_delta):
		if cost.has(id): reentries.append(not service.send_parcel(target).ok and main.save_registry.capture().is_empty())
	bag.changed.connect(reenter)
	submit.pressed.emit()
	bag.changed.disconnect(reenter)
	check(reentries.size()==cost.size() and not reentries.has(false),"no reentry or partial saves")
	await process_frame
	check(not submit.visible and service.grove().sent and service.grove_stage()==index,"delivery is separate from growth")
	for id in cost: check(bag.count(id)==before[id]-cost[id],"send once "+id)
	denied(target,"duplicate letter")
	book._back_from_home()
	check(main.hud.notebook.visible and main.hud.notebook.category=="life","letter returns to notebook")
	main.hud.close_card()
	var pending := Save.encode(main)
	var wrong := pending.duplicate(true)
	wrong.ranch.parcel_day += 1
	check(not Save.restore(main,wrong).ok,"cannot post in the future")
	check(Save.restore(main,pending).ok and service.grove().sent,"recover posted package")
	var previous_camera := root.get_camera_3d()
	var previous_page := ""
	var garden = main.ranch.garden
	var buds := -1
	var flowers := -1
	for offset in DAYS[index]:
		var report: Dictionary = service.grove()
		check(report.stage==index and report.life.wait==offset, "calendar follows the parcel")
		check(report.letter != previous_page,"a different note with each passing night")
		previous_page = report.letter
		if index==1:
			check(garden.porch.blanket,"the blue cloth dries on the line")
		if index==2:
			check(garden.cats.get_node("BlueQuilt").visible==(offset>=1) and garden.porch.blanket==(offset==0),"the same cloth moves downstairs")
			check(garden.cats.get_node("PawPatch").visible==(offset>=2),"the paw patch appears after two nights")
		if index==3:
			check(garden.trellis.buds>buds,"buds spread down the rail")
			buds = garden.trellis.buds
		if index==4:
			check(garden.trellis.flowers>flowers,"a new stretch of blue stars opens")
			flowers = garden.trellis.flowers
			check(garden.porch.table==(offset>=4) and garden.porch.supper==(offset>=6),"the table arrives before the soup")
		main.world_clock.wake_to_morning()
	if index==0:
		check(main.journey.has_plan() and main.tide_post.has_mail("plan_attic"),"Xiaoman sends the plan after the roots have taken")
	var now: Dictionary = service.grove()
	if not check(now.stage==target and now.since==main.world_clock.day and not now.sent,"natural growth %d"%target): return false
	check(not main.ranch.story.visible and previous_camera==root.get_camera_3d(),"calendar cannot take camera")
	await open_letter()
	book.grove_observe.call()
	await process_frame
	check(main.ranch.story.visible and main.hud.dialogue.panel.is_visible_in_tree(),"optional scene")
	key_press(KEY_ESCAPE)
	await process_frame
	check(not main.ranch.story.visible and root.get_camera_3d()==previous_camera,"skip restores camera")
	denied(target,"outdated letter")
	return await roundtrip(target)

func verify_corruption() -> void:
	var saved := Save.encode(main)
	var before: Dictionary = service.to_dict()
	var inventory: Dictionary = bag.to_dict()
	for patch in [{"stage":0},{"stage":6},{"stage":2.5},{"since":0},{"since":20},{"since":main.world_clock.day+1},{"batches":-1},{"batches":main.world_clock.day},{"parcel_day":1},{"unexpected":true}]:
		var bad := saved.duplicate(true)
		bad.ranch.grove.merge(patch,true)
		check(not Save.restore(main,bad).ok and service.to_dict() == before and bag.to_dict() == inventory,"reject corrupt grove " + str(patch))
	var no_roof := saved.duplicate(true)
	no_roof.ranch.completed = []
	check(not Save.restore(main,no_roof).ok and service.to_dict() == before,"reject missing rooftop facilities")

func run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name","")).begins_with("sea-verification/"):
		quit(2)
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.world_clock.paused = true
	main.set_process(false)
	main.set_physics_process(false)
	for i in 4: await physics_frame
	service = main.ranch.service
	bag = root.get_node("Economy").inventory
	book = main.building_controller.book
	desk = main.get_node("World/SeaStructures/rooftop_ranch/RepairPrompts/construction")
	main.journey.begin_new_journey()
	main.journey.unlock_for_npc("npc_nan_zhi")
	denied(1,"missing ranch permission")
	check(main.ranch.card().action=="gardener_letter" and main._unlocked_text(["craft"]).contains("小满"),"woodworker introduces remote caretaker")
	main.hud.open_tab("notes")
	main.hud.notebook.show_category("life")
	await process_frame
	main.hud.notebook.action_button.pressed.emit()
	await process_frame
	key_press(KEY_ESCAPE)
	await process_frame
	check(not service.allowed() and not main.ranch.story.visible and main.ranch.card().action=="gardener_letter","cancel keeps first letter available")
	main.hud.open_tab("notes")
	main.hud.notebook.show_category("life")
	await process_frame
	main.hud.notebook.action_button.pressed.emit()
	check(main.ranch.story.visible and not main.hud.notebook.visible, "invitation opens from the notebook")
	for i in 7:
		await process_frame
		if not main.ranch.story.visible: break
		key_press(KEY_SPACE)
	check(service.allowed() and not main.ranch.story.visible, "read first letter away from roof")
	check(not main.journey.is_unlocked("archive") and not main._unlocked_text(["craft"]).contains("小满"),"no archive unlock or stale invitation")
	main.journey.unlock_for_npc("npc_xiaoman")
	denied(1,"unfinished roof")
	main.journey.begin_new_journey()
	main.journey.unlock_for_npc("npc_xiaoman")
	await first_sprout()
	var built := Save.encode(main)
	built.ranch.completed = service.AREAS + [service.BUILD]
	built.progress.tasks.ranch = true
	check(Save.restore(main,built).ok and not service.to_dict().has("grove"), "old completed rooftop remains unplanted")
	for cost in COSTS:
		for id in cost: bag.set_count(id,bag.count(id)+cost[id])
	bag.set_count("vegetable",9)
	bag.set_count("fish",15)
	await visit()
	denied(1,"missing construction permission")
	main.journey.unlock_for_npc("npc_nan_zhi")
	main._wake_at_home()
	await physics_frame
	check(main._land_reach_reason(desk)!="","off the roof")
	var submit := await open_letter()
	check(submit!=null and not submit.disabled,"remote reply available")
	var escape := InputEventKey.new()
	escape.keycode=KEY_ESCAPE
	escape.pressed=true
	main.building_controller.handle_input(escape)
	check(book.home_active and not book.grove_active,"escape from the home route")
	main.building_controller.close()
	legacy = Save.encode(main)
	var planted_day: int = main.world_clock.day
	for index in 5:
		if not await mail(index): break
		if index==2: clutch()
		await observe()
	check(main.world_clock.day == planted_day + 21 and service.grove().stage==5 and service.grove().batches==0,"no desk or production gate")
	if service.grove().stage == 5:
		denied(5,"rebuilding the final stage")
		denied(6,"going beyond the final stage")
		var complete := await open_letter()
		check(complete != null and complete.disabled,"completed letter cannot submit")
		main.building_controller.close()
		verify_corruption()
	var offsite := Save.encode(main)
	offsite.ranch = service.empty()
	offsite.progress.tasks.erase("ranch")
	var start := Save.restore(main,offsite)
	check(start.ok,"new unattended garden "+str(start.get("reason","")))
	for i in 9:
		main.world_clock.wake_to_morning()
		main.world_clock.day_changed.emit(main.world_clock.day)
		check(service.to_dict().completed.size()==i+1,"keeper repairs exactly one a day")
	check(service.built() and service.soil_state()==2 and not main.ranch.story.visible,"keeper finishes without player")
	print("[canopy] %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
