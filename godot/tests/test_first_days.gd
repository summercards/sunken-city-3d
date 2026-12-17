extends SceneTree
## New-profile opt-in, interrupted story, actual farm / shipping / pickup ports.
const Days = preload("res://src/goals/first_days.gd")
const Save = preload("res://src/save/save_game.gd")
const Cozy = preload("res://src/ui/cozy_ui.gd")
var checks := 0
var failures := 0
var main: Node
var reentered := false

func _init() -> void: call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[first-days] FAIL ",label)

func test_claims() -> void:
	var days := Days.new()
	days.mark("water")
	check(not days.pending(),"inactive travelers do not receive back pay")
	days.commit_traveler(func(): return {"ok":false})
	check(days.to_dict() == Days.empty(),"failed first save rolls back opt-in")
	days.commit_traveler(func(): return {"ok":true})
	days.mark("drift")
	check(days.story_pending() and not days.pending(),"no world credit during the dream")
	days.begin_life()
	days.collected("barrel","",{"parts":1})
	days.landed_fish({"reason":"released","caught":"fish","amount":1})
	days.settled({"income":0})
	check(days.to_dict().events.is_empty(),"no credit for release, empty bin or unrelated pickups")
	days.landed_fish({"reason":"caught","caught":"fish","amount":1})
	check(days.seen("catch"),"successful catch counts")
	var bag := preload("res://src/inventory/inventory.gd").new(1)
	bag.add("wood",1)
	days.mark("water")
	check(days.deliver(bag.add_all).is_empty() and days.pending() and bag.count("flower_seed_blue")==0,"full bag holds first gift")
	var reloaded := Days.new()
	reloaded.from_dict(JSON.parse_string(JSON.stringify(days.to_dict())))
	check(reloaded.pending() and reloaded.suggestion({"day":5}).contains("腾"),"pending gift survives load and day four")
	bag.remove("wood",1)
	var probe := func(_id, _delta):
		reentered = reloaded.busy() and reloaded.deliver(bag.add_all).is_empty()
	bag.changed.connect(probe)
	check(not reloaded.deliver(bag.add_all).is_empty() and reentered,"no reentrant claim during inventory notifications")
	bag.changed.disconnect(probe)
	reloaded.mark("water")
	check(reloaded.deliver(bag.add_all).is_empty() and bag.count("flower_seed_blue")==1,"one deferred gift, no duplication")
	check(reloaded.suggestion({"day":5}).is_empty(),"regular hints expire")

func send_escape() -> void:
	for pressed in [true,false]:
		var key := InputEventKey.new()
		key.pressed=pressed; key.keycode=KEY_ESCAPE; key.physical_keycode=KEY_ESCAPE
		root.push_input(key,true)

func read_page(story) -> void:
	story._process(10.0)
	story.advance()

func check_bedroom_layouts() -> void:
	var service = main.room_service
	for layout in ["moved", "no_route", "blocked"]:
		check(main.load_game().ok and main.first_days.story_pending(), "isolated bedroom: " + layout)
		var scene = main.arrival_flow.story
		var route: Callable = service.route_query
		if layout == "moved":
			check(service.place_bed(Vector3(0.9, 0, -0.9), PI/2.0).ok, "move and turn the bed")
		elif layout == "no_route":
			service.route_query = func(_from, _to): return []
		read_page(scene); read_page(scene)
		# The wake beat itself opens the bedroom; advance once more into rise/walk.
		if scene.beat == "wake": read_page(scene)
		var start: Vector3 = main.player.global_position
		check(start.is_equal_approx(main.room.wake_position()), "use current wake point: " + layout)
		if layout == "no_route":
			check(start.is_equal_approx(main.room.entry_position()), "unsafe bedside uses the foyer")
		service.route_query = route
		var wall: StaticBody3D
		if layout == "blocked":
			# Obstruction after route selection, with actual collisions still enabled.
			wall = StaticBody3D.new()
			var box := CollisionShape3D.new()
			box.shape = BoxShape3D.new()
			box.shape.size = Vector3(15, 3, 0.25)
			wall.add_child(box)
			main.add_child(wall)
			wall.collision_layer = main.player.collision_mask
			wall.global_position = start + Vector3(0, 1.0, 1.3)
		read_page(scene)
		var deadline := Time.get_ticks_msec()+14000
		while scene.beat in ["rise", "walk"] and Time.get_ticks_msec() < deadline: await physics_frame
		if layout == "moved":
			check(scene.beat == "door" and main.player.global_position.distance_to(start)>1.0, "physical route from the moved bed reaches the door")
		else:
			check(scene.beat == "closing" and main.room.visible and not main.actor_controller.walking(), "close in place: " + layout)
			var travel: Vector3 = main.player.global_position - start
			check(travel.length() < 0.01 if layout == "no_route" else travel.z > 0.1 and travel.z < 1.3, "no visible teleport: " + layout)
		if wall != null: wall.queue_free()
		send_escape()
		await process_frame
		check(main.arrival_flow.story==null and not main.room.visible and not main.sleep_curtain.visible, "clean exit: " + layout)

func run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name", "")).begins_with("sea-verification/"):
		quit(2); return
	test_claims()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on = false
	await physics_frame; await process_frame
	main._place_new_traveler()
	var econ = root.get_node("Economy")
	var bag = econ.inventory
	var farm = econ.farm
	var daily = econ.daily
	var clock = main.world_clock
	var days = main.first_days
	var draft: Dictionary = main.avatar_profile.query()
	draft.name = "归帆"
	check(main.avatar_profile.commit(draft).ok,"valid traveler")
	check(days.commit_traveler(main.avatar_session.save).ok,"save the original dock and story together")
	var original := Save.encode(main)
	var legacy := original.duplicate(true)
	legacy.erase("first_days")
	var decoded := Save.decode(JSON.stringify(legacy))
	check(decoded.ok and decoded.snapshot.first_days == Days.empty(),"v4 without module stays inactive")
	check(Save.restore(main,legacy).ok and not days.story_pending() and not days.active(),"direct legacy restore also opts out")
	var bad := original.duplicate(true)
	bad.first_days.version=2
	check(Save.decode(JSON.stringify(bad)).get("future",false),"future module version is protected")
	bad.first_days.version=1; bad.first_days.stage="life"; bad.first_days.received.water=true
	check(not Save.restore(main,bad).ok and not days.active(),"reject unearned gift before mutating owners")
	bad.first_days.events.water=false
	check(not Save.decode(JSON.stringify(bad)).ok,"false is not a claimable event")
	bad.first_days=Days.empty(); bad.first_days.stage="story"; bad.profile.completed=false
	check(not Save.decode(JSON.stringify(bad)).ok,"story needs completed profile")
	bad.erase("profile")
	check(not Save.decode(JSON.stringify(bad)).ok and not Save.restore(main,bad).ok,"truncated story cannot invent an anonymous traveler")
	legacy.erase("profile")
	check(Save.decode(JSON.stringify(legacy)).snapshot.profile.completed,"true legacy saves still receive a default profile")
	check(main.load_game().ok and main.arrival_flow.phase=="story" and not main.avatar_session.active(),"manual recovery of checkpoint resumes rather than re-edits")
	send_escape()
	check(days.active() and not main._title_active and not main.hud.menu.active,"Esc skips without leaking to pause")
	await process_frame
	await check_bedroom_layouts()
	var front := main.room.get_node("Shell/Porch/FrontDoor") as Node3D
	var originals := {}
	for part in front.find_children("LeftSliding", "Node3D", true, false) + front.find_children("RightSliding", "Node3D", true, false):
		originals[part] = part.transform
	for cut in ["letter", "wake", "rise", "walk", "door", "closing", "opening", "behind", "house", "sea", "birds"]:
		check(main.load_game().ok and days.story_pending(), "restart at the dock for " + cut)
		var scene = main.arrival_flow.story
		var dock: Transform3D = main.player.global_transform
		var lens: float = main.cam.fov
		read_page(scene)
		if cut != "letter": read_page(scene)
		if cut not in ["letter", "wake"]: read_page(scene)
		var deadline := Time.get_ticks_msec()+18000
		while Time.get_ticks_msec()<deadline and scene.beat!="lines":
			if scene.beat==cut and (cut=="wake" or scene.elapsed>=(0.9 if cut in ["walk","door"] else 0.25)): break
			if scene.beat in scene.TOUR and scene.beat!=cut: scene._process(scene.LENGTH[scene.beat])
			else: await process_frame
		check(scene.beat == cut, "reach cut " + cut)
		if scene.beat!=cut: quit(1); return
		send_escape()
		check(not main.room_controller.is_inside() and not main.room.visible and not main.bird_root.suppressed and main.player.global_transform.is_equal_approx(dock), "Esc restores the outdoor world and pose from " + cut)
		check(days.active() and main.cam.follow_enabled and main.cam.is_processing() and is_equal_approx(main.cam.fov, lens) and not main.input_blocked(), "Esc restores follow and input from " + cut)
		check(not main.room_controller.busy and main.sleep_curtain.phase=="idle" and not main.sleep_curtain.visible, "Esc cancels the iris from " + cut)
		check(main.player.action_playback().is_empty() and not main.actor_controller.walking(), "no leftover stride or reach: " + cut)
		check(originals.keys().all(func(part): return part.transform.is_equal_approx(originals[part])), "restore sliding glass door leaves: " + cut)
		await process_frame; await process_frame
		check(main.arrival_flow.story==null and not main.sleep_curtain.visible and not main.room.visible, "stale transition cannot reopen: " + cut)
	check(main.load_game("",true).ok and days.story_pending(),"startup restore retains unfinished checkpoint")
	main._begin_title()
	Cozy.motion_enabled=false
	main._enter_game()
	var wait_story := Time.get_ticks_msec()+6000
	while (not is_instance_valid(main.arrival_flow.story) or main.sleep_curtain.phase!="idle") and Time.get_ticks_msec()<wait_story:
		await process_frame
	var story = main.arrival_flow.story
	check(story!=null and story.beat=="office" and story.next_button.visible,"reduced motion allows immediate interaction")
	for page in ["office", "letter", "wake"]:
		check(story.beat==page and story._art.text_complete() and not story._art.visible_line(1).is_empty(), "immediately readable: " + page)
		story._process(1.0)
		check(story._art.elapsed==0.0, "motion stays off: " + page)
		story.advance()
	for id in ["walk", "door", "closing", "opening", "behind", "house", "sea", "birds", "reaction"]:
		check(story.beat == id and not main.hud.narrative_active(), "reduced motion shows a quiet still: " + id)
		var still: Transform3D = main.cam.global_transform
		var until := Time.get_ticks_msec()+10000
		var fixed := true
		while story.beat==id and Time.get_ticks_msec()<until:
			fixed = fixed and still.is_equal_approx(main.cam.global_transform)
			await process_frame
		check(fixed and story.beat!=id, "no camera travel: " + id)
	check(main.hud.narrative_active() and main.player._cheer_left==0.0,"reduced motion keeps the punchline, no jump")
	main._autosave_on=true
	send_escape()
	Cozy.motion_enabled=true
	check(days.active() and not main.hud.narrative_active() and not main.hud.menu.active and not main.input_blocked(),"Esc during shared dialogue returns control once")
	check(Save.read(Save.SLOT_PATH).snapshot.first_days.stage=="life","skip is durable")
	main._autosave_on=false
	await process_frame
	check(main.load_game().ok and days.active() and main.arrival_flow.phase=="idle","completed save never replays")
	check(bag.count("coins")==80 and bag.count("lettuce_seed")==3 and farm.watering_can>0,"starting supplies unchanged")
	var goal: String = econ.tracked_goal
	var plot := ""
	for row in farm.plot_specs():
		if row.zone=="zone1" and farm.access_reason(row.id).is_empty() and farm.is_empty(row.id):
			plot=row.id; break
	check(not plot.is_empty(),"a home bed is available without repairs")
	main._tick_first_days(1.0,clock.query())
	check(main._first_note.visible and main._first_note._label.text.contains("选种"),"initial note is an invitation to plant")
	main.hud.menu.show_menu()
	check(not main._first_note.visible,"the pause menu hides the note even when gameplay isn't ticking")
	main.hud.menu.close_menu()
	main._tick_first_days(0.1,clock.query())
	check(main._first_note.visible,"resume the remaining hint after unpausing")
	check(farm.water(plot).has("blocked") and not days.seen("water"),"invalid watering is not rewarded")
	check(farm.plant(plot,"lettuce").get("event")=="planted" and days.seen("plant") and bag.count("lettuce_seed")==2,"plant spends one seed")
	check(days.suggestion(main._first_day_view(clock.query())).contains("浇水"),"dry soil changes the hint")
	daily.observe(clock.query())
	for day in [2,3,4]:
		check(farm.water(plot).get("event")=="watered" and farm.water(plot).has("blocked"),"one watering per day %d" % (day-1))
		main._tick_first_days(6.0,clock.query())
		check(bag.count("flower_seed_blue")==1,"only first watering pays")
		clock.wake_to_morning(); main._wake_at_home()
		check(clock.day==day and clock.query().hour==6.0 and main._growth_at_wake.grew==1,"real wake advances watered bed once")
		check((farm.phase(plot)=="ready")== (day==4),"lettuce matures on day four")
		var bedside: Dictionary = main._first_day_view(clock.query())
		bedside.inside = true
		var hint: String = days.suggestion(bedside)
		check(hint.contains("按 X") and not hint.contains("睡一觉") and (day < 4 or hint.contains("七点前")), "morning note helps you get outside, not back into bed")
		if day == 4:
			bedside.lettuce_ready = false
			check(not days.suggestion(bedside).contains("装箱"), "do not promise shipping for a bed of flowers")
		if day<4:
			clock.tick(clock.day_length/24.0); daily.observe(clock.query())
			check(not days.seen("sale") and farm.is_dry(plot),"empty seven o'clock collection neither pays nor regrows")
	check(not farm.harvest(plot).has("blocked") and days.seen("harvest") and bag.count("vegetable")==2,"real first harvest gives two")
	check(days.suggestion(main._first_day_view(clock.query())).contains("生菜卷") and bag.count("vegetable")==2,"first harvest recalls the dream without spending the player's food")
	main.hud.open_tab("shipping")
	check(main.hud.services.visible and main.hud.services.caption.text.contains("每天 07:00"),"six o'clock shipping caption does not imply tomorrow")
	main.hud.close_card()
	daily.deposit("vegetable",1)
	var amount: int = daily.query().expected
	daily.observe(clock.query())
	check(amount>0 and bag.count("coins")==80 and not days.seen("sale"),"no payment before seven")
	clock.tick(clock.day_length/24.0); daily.observe(clock.query()); daily.observe(clock.query())
	main._tick_first_days(6.0,clock.query())
	check(days.seen("sale") and bag.count("coins")==80+amount and bag.count("tomato_seed")==1,"one shipment, one receipt, one seed")
	print("[first-days] day ",clock.day," hour ",clock.query().hour," first sale +",amount," coins")
	main.props.sync_population(clock.query(),main.boat.position)
	check(not main.props.crates.is_empty(),"actual ocean has floating wood")
	if not main.props.crates.is_empty():
		var before: int=bag.count("wood")
		var receipt: Dictionary=main.props.collect_crate(main.props.crates[0])
		main._tick_first_days(6.0,clock.query())
		check(receipt.has("reward") and days.seen("drift") and bag.count("wood")==before+receipt.reward.wood+2,"actual pickup plus two bonus boards")
	check(goal==econ.tracked_goal,"first days never takes ownership of goals")
	check(main.save_game("",true).ok and main.load_game().ok,"round trip all three claims")
	check(days.to_dict().received.size()==3 and not days.pending() and days.deliver(bag.add_all).is_empty(),"no gift on reload")
	check(main.reset_save().ok and days.to_dict()==Days.empty(),"reset returns to opt-in only")
	main.queue_free(); await process_frame
	print("[first-days] %d checks, %d failures" % [checks,failures]); quit(0 if failures==0 else 1)
