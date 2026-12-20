extends "res://tests/test_return_ticket.gd"
## Real Main, isolated saves. Position fixtures use the same berth/feet validation as the ticket.
## Relationship thresholds are advanced with a validated snapshot, never a second save format.
const Catalog = preload("res://src/npc/npc_catalog.gd")
const Visits = preload("res://src/npc/npc_visits.gd")
const Runner = preload("res://src/npc/npc_dialogue_runner.gd")
const SAILOR := "npc_ji_chen"
const FLOWER := "npc_hua_yi"
const KEEPER := "npc_bai_shi"
const GARDENER := "npc_xiaoman"
const GROCER := "npc_bao_he"
var bag
var session
var panel
var career
var economy

func run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name", "")).begins_with("sea-verification/"):
		quit(2); return
	visual = DisplayServer.get_name() != "headless"
	if visual: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://outputs"))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	world = main.npc_world_presenter
	book = main.hud.notebook
	service = main.npc_service
	panel = world.panel
	session = panel.session
	career = main.npc_career_panel
	economy = root.get_node("Economy")
	bag = economy.inventory
	main.world_clock.paused = true
	await frames(12)
	catalog_contract()
	if not visual: await schedules()
	if not failures: await activities()
	if not failures: await letters()
	if not failures: await errands()
	if not failures: await archive()
	if not failures: await counter()
	if not failures: await journal()
	if not failures: await nursery()
	print("[npc-visits] %d checks, %d failures" % [checks, failures])
	main.queue_free()
	await process_frame
	quit(1 if failures else 0)

func catalog_contract() -> void:
	check(Catalog.validate().is_empty(), "valid visit and service content")
	var expected := {CAPTAIN:"ship", GARDEN:"cultivation", SAILOR:"salvage", CARPENTER:"building", KEEPER:"archive", FLOWER:"shop_flower", GROCER:"shop_general"}
	var replies := {}
	for id in Ticket.STOPS:
		var person := Catalog.get_npc(id)
		var speaker: String = Ticket.Cafe.DISPLAY_NAME if id == CAFE else person.display_name
		if id != CAFE:
			check(Catalog.provider_of(expected[id]) == id and not person.service_label.is_empty(), "unique provider " + id)
			check(not service.start_program(id).ok, "meet before joining " + id)
		for day in [1,2]:
			var pages := Visits.program(id, speaker, day)
			check(pages == Visits.program(id, speaker, day+2) and pages != Visits.program(id, speaker, day+1), "stable rotation " + id)
			for branch in [0,1]:
				var runner = Runner.new()
				check(runner.start(id, pages).ok and runner.advance().revealed, "type prompt " + id)
				check(not runner.advance().ok and runner.choose(pages[0].choices[branch].id).ok, "must explicitly choose " + id)
				var reply: Dictionary = runner.state()
				check(reply.page.speaker == speaker and not replies.has(reply.page.text) and not reply.has_next, "distinct answer " + id)
				replies[reply.page.text] = true
				check(runner.advance().revealed and runner.advance().completed, "end branch " + id)
	check(replies.size() == 32, "eight hosts times two rounds times two endings")
	var echoes := {}
	for event in Catalog.events():
		for page in event.pages:
			for choice in page.get("choices", []):
				for id in event.npc_ids:
					var memory := Visits.recollection(id, {event.id:{"day":1, "choices":{page.id:choice.id}}})
					check(not memory.is_empty() and not echoes.has(memory), "choice has personal callback: %s/%s/%s" % [event.id, choice.id, id])
					echoes[memory] = true
	check(echoes.size() == 44, "all choices including both participants")
	var day: int = main.world_clock.day
	for person in Catalog.all():
		main.world_clock.day = int(person.birthday)
		check(service.welcome(person.id) == Visits.line(person.id, "birthday"), "birthday greeting " + person.id)
	main.world_clock.day = day
	var cloned: Dictionary = service.to_dict()
	for id in Catalog.ids(): cloned.graph.met[id] = true
	cloned.seen_events = {"seed_2":{}, "flower_2":{}}
	var gathering := Catalog.get_event("relation_seed_color")
	check("晴天" in Catalog.event_lock(gathering, {"weather":"rain", "hour":8.0}, cloned), "rain condition explains next visit")
	check("06:00–17:00" in Catalog.event_lock(gathering, {"weather":"clear", "hour":17.0}, cloned), "closing instant is exclusive")
	check(Catalog.event_lock(gathering, {"weather":"clear", "hour":6.0}, cloned).is_empty(), "opening instant is inclusive")
	check(Runner.visible_letters("打声招呼",0.0,false)==4 and Runner.visible_letters("打声招呼",0.0,true)==0,"shared reduced-motion text rule")
	var original: Dictionary = Catalog._data.roster.duplicate(true)
	for pair in [[0,"career_id","archive"], [1,"relay_via",GARDEN], [0,"relay_via",GARDEN], [1,"career_id","typo"], [5,"career_id","ship"], [2,"service_label",""]]:
		Catalog._data.roster.npcs[pair[0]][pair[1]] = pair[2]
		check(not Catalog.validate().is_empty(), "reject invalid outlet or relay " + str(pair))
		Catalog._data.roster = original.duplicate(true)
	check(not career.open_service(SAILOR, "ship").ok and not career.is_open(), "mismatched operator blocked")
	check(not main.shop_panel.open_shop("shop_flower", GROCER).ok and not main.shop_panel.is_open(), "mismatched shop blocked")
	check(not main._npc_career_command("salvage", {"id":"do_salvage"}).ok and not main._npc_career_command("ship", {"id":"shop_general"}).ok, "cannot bypass quote or switch role")
	check(not world.read_archive("route_1").ok and not world.is_modal(), "no unearned archive")
	check(world._behavior_presentation("listen_to_water")=="" and world._behavior_presentation("collect_seeds")=="harvesting", "listening is not watering")

func schedules() -> void:
	var hub = main.get_node("NpcAnchorHub")
	var anchors: Dictionary = hub.anchor_snapshot()
	var ports := preload("res://src/npc/npc_world_ports.gd").new()
	ports.configure(hub, main._npc_world_query, main._on_npc_interaction_requested)
	ports.begin_batch()
	for row in Catalog.all():
		for rule in row.schedule:
			var place := ports.resolve(rule.anchor, row, {"hour":rule.from}, rule.action)
			check(place.get("zone") == Ticket.STOPS[row.id].zone, "schedule stays at own site: %s/%s" % [row.id, rule.action])
	check("菜园桥" in hub.home_labels().residence_sunroom_greenhouse, "bridge label, not retired roof sign")
	for hour in [7.0,12.0,18.0,22.0]:
		main.world_clock.seconds = hour*3600.0
		world.sync_world(main._npc_world_query(), true)
		for tick in 720:
			await physics_frame
			if tick > 15 and world._garden_route.path.is_empty() and world.world_snapshot().residents.values().all(func(value): return value.remaining_waypoints == 0): break
		anchors = hub.anchor_snapshot()
		var key := "residence_sunroom_greenhouse" + str({7.0:"_work", 12.0:"_social", 18.0:"", 22.0:"_rest"}[hour])
		var gardener: Node3D = world.actor(GARDENER)
		check(anchors[key].npc_id == GARDENER and gardener.visible and gardener.global_position.distance_to(anchors[key].position) < 0.08,
			"小满按时走到天台苗圃，豆豆继续在菜园桥 " + str(hour) + " " + str(gardener.global_position))
		for id in Catalog.ids():
			var row: Dictionary = world.world_snapshot().residents[id]
			var goal: Vector3 = anchors[row.anchor_id].position
			var delta: Vector3 = row.position - goal
			check(not row.fallback and row.remaining_waypoints==0 and row.state=="performing" and Vector2(delta.x,delta.z).length() <= world.ARRIVAL, "arrived %s %s %s" % [id,hour,row])
			if absf(delta.y)>0.06:
				var hit := KinematicCollision3D.new()
				var from := Transform3D(Basis.IDENTITY,goal+Vector3.UP*0.55)
				check(world.actor(id).test_move(from,Vector3.DOWN*0.75,hit,0.001,true) and absf((from.origin+hit.get_travel()).y-row.position.y)<0.06 and hit.get_normal().y>0.67,"raised floor actually supports " + id)
	main.world_clock.seconds = 7*3600.0
	world.sync_world(main._npc_world_query(), true)
	await frames(80)

func select(action: String, id := "", alternate := false) -> Button:
	for b in panel._buttons:
		var payload: Dictionary = b.get_meta("npc_payload", {})
		if b.get_meta("npc_action", "") != action or (id != "" and payload.get("id") != id): continue
		if payload.get("alternative",false) == alternate: return b
	return null

func choose(action: String, id := "", alternate := false) -> bool:
	await frames()
	var button := select(action, id, alternate)
	if not check(button!=null and not button.disabled and button.is_visible_in_tree(),"visible choice %s/%s %s" % [action, id, session.section]): return false
	if panel._scroll.is_ancestor_of(button):
		panel._scroll.ensure_control_visible(button)
		await frames()
	await click(button)
	return true

func work(action: String) -> bool:
	await frames()
	for button in career._buttons:
		if button.get_meta("career_command", "") == action and not button.disabled:
			career._scroll.ensure_control_visible(button)
			await frames()
			await click(button)
			return true
	return check(false,"career control " + action)

func read_out(branch := 0) -> void:
	for i in 30:
		var line: Dictionary = service.dialogue_state()
		if not line.active: return
		if line.phase == "WAIT_CHOICE":
			if not await choose("choice",line.page.choices[branch].id): return
		else: await tap(KEY_ENTER)
	check(false,"dialogue should have closed")

func nearby(id: String) -> bool:
	if not await stand_at(id,world.actor(id)): return false
	for i in 7:
		var node = main._near_action().get("node")
		if node != null and node.get("id") == id: break
		await tap(KEY_Q)
	await tap(KEY_E)
	if not check(world.is_modal() and session.npc_id == id,"real E " + id): return false
	await read_out()
	return check(session.npc_id == id and session.section == "home", "correct home menu: " + id)

func chat() -> bool:
	if not await choose("chat"): return false
	var line: Dictionary = service.dialogue_state()
	if line.active:
		if not check(line.total == 1 and panel.dialogue_view.choice_buttons.is_empty() and panel.dialogue_view.footer_buttons.is_empty(), "a real line before the invitation"): return false
		await read_out()
	var ui = panel.dialogue_view
	return check(session.section == "chat" and ui.line_label.text == Visits.line(session.npc_id, "invitation")
		and select("program") != null and select("program").text == Visits.line(session.npc_id, "join") and select("topics") != null
		and ui.choice_buttons.size() == (3 if select("relay") != null else 2) and ui.footer_buttons == [select("back")], "only relevant replies: " + session.npc_id)

func activities() -> void:
	main._place_new_traveler()
	var draft: Dictionary = main.avatar_profile.query()
	draft.name = "小满"
	check(main.avatar_profile.commit(draft).ok and main.first_days.commit_traveler(main.avatar_session.save).ok, "set up the existing journey")
	main.first_days.begin_life()
	# Before a real hail, the messenger cannot substitute for an introduction.
	if not await nearby(SAILOR): return
	if not await chat(): return
	check(select("relay")==null and not session.command("relay").ok and not service.has_talked(CAPTAIN),"no remote first greeting")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	for id in Catalog.ids():
		if not service.has_talked(id): check(service.talk(id).ok,"set up existing acquaintances " + id)
	var baseline: Dictionary = service.to_dict()
	var bag_before: Dictionary = bag.to_dict()
	for id in Catalog.ids():
		var host: String = Catalog.get_npc(id).get("relay_via",id)
		if not await nearby(host): return
		if id != host:
			if not await chat(): return
			if not await choose("relay"): return
			check(session.npc_id == id and session.in_relay(),"letter opened for the right person")
		var ui = main.hud.dialogue
		check(ui.choice_buttons.size() == 2 and select("requests") == null and select("program") == null, "no empty errands or chat shortcuts " + id)
		if id == KEEPER:
			check(session.snapshot().home == "顶层牧场 · 灯伯的档案站", "灯伯的活动点与常驻档案站一致")
			check(ui.line_label.text == service.welcome(KEEPER), "灯伯保留自己的问候和档案")
		if id == FLOWER:
			check("浇足" in ui.line_label.text,"flower advice beside the shop")
			await shot("flower-home")
		if id == GROCER: check("格" in ui.line_label.text,"general store counts free slots")
		if not await chat(): return
		check(root.get_visible_rect().encloses(ui.choice_panel.get_global_rect()) and not ui.choice_panel.get_global_rect().intersects(ui.panel.get_global_rect()),"menu fits " + id)
		check((select("relay") != null) == (id in [SAILOR, FLOWER]), "letters only at the two hosts " + id)
		if id == FLOWER:
			await shot("visit-flower")
			if not await choose("program"): return
			await tap(KEY_ESCAPE)
			check(select("program") != null and ui.line_label.text == Visits.line(id,"invitation"), "an interrupted question can be retried")
		if not await choose("program"): return
		if service.dialogue_state().get("typing",false): await tap(KEY_ENTER)
		if not check(service.dialogue_state().phase=="WAIT_CHOICE" and ui.choice_buttons.size()==2,"two options " + id): return
		await shot("show-" + id)
		await read_out(1)
		check(session.section == "chat" and service.to_dict()==baseline and bag.to_dict()==bag_before,"play is optional, no cost " + id)
		check(ui.line_label.text == Visits.line(id, "after_program") and select("program") == null
			and select("topics") != null and select("back") != null, "no immediate repeat invitation " + id)
		if id == FLOWER:
			await shot("after-flower")
			await choose("topics")
			await choose("back")
			check(select("program") == null and select("relay") != null, "a finished question stays finished while browsing")
		if id != host:
			await tap(KEY_ESCAPE)
			await tap(KEY_ESCAPE)
			check(session.npc_id==host and session.section == "chat" and not session.in_relay()
				and select("program") != null and ui.line_label.text == Visits.line(host, "invitation"), "back to actual host with a separate invitation, no chain")
		await click(main.hud.command_buttons.close)
		check(not world.is_modal() and not ui.panel.visible and ui.footer_buttons.is_empty(), "single corner exit ends the visit " + id)
		await frames(6)

func letters() -> void:
	var before: Dictionary = service.to_dict()
	if not await nearby(SAILOR): return
	if not await chat(): return
	var prior := select("relay")
	if not check(prior!=null,"captain handoff"): return
	var stale: Callable = prior.pressed.get_connections()[0].callable
	await choose("relay")
	stale.call()
	check(session.npc_id==CAPTAIN and not session.command("vendor").ok, "host stamp, no shop in captain letter")
	if not await choose("profile"): return
	await shot("notes-profile")
	if not await choose("relationships"): return
	check(select("relationships").disabled and session.npc_id == CAPTAIN and session.in_relay(), "notes stay with the writer")
	var back_rect: Rect2 = select("back").get_global_rect()
	check(panel._paper.get_global_rect().encloses(back_rect) and not panel._scroll.get_global_rect().intersects(back_rect), "notes return is outside the scrolling text")
	await shot("notes-relationships")
	await tap(KEY_PAGEDOWN)
	check(panel._scroll.scroll_vertical > 0 and select("back").get_global_rect() == back_rect, "long notes scroll without moving the back button")
	await tap(KEY_PAGEUP)
	check(panel._scroll.scroll_vertical == 0, "scroll back up by keyboard")
	if not await choose("events"): return
	check(select("event","route_1").disabled and "184" in select("event","route_1").text and not "重写停靠表" in select("event","route_3").text, "real remaining affinity and no ending spoilers")
	await shot("locked")
	bag.set_count("rope", 4)
	await choose("back")
	check(session.section == "home" and session.npc_id == CAPTAIN, "all notes tabs return to the letter")
	if not await choose("gifts"): return
	await choose("gift", "rope")
	await choose("confirm")
	check(bag.count("rope")==3 and service.npc_snapshot(CAPTAIN).runtime.affinity==56 and service.npc_snapshot(SAILOR).runtime.affinity==before.graph.affinity[SAILOR] and Visits.line(CAPTAIN,"favorite") in session.feedback, "the recipient gets the gift, not the messenger")
	await shot("letter-gift")
	await choose("back")
	await choose("function")
	check(career.is_open() and career.panel_snapshot().action_id=="ship" and career.panel_snapshot().view.item_labels.rope=="缆绳", "real ship quote in a letter")
	await shot("quote-ship")
	career.close()
	await frames()
	if not await nearby(FLOWER): return
	if not await chat(): return
	await choose("relay")
	await choose("function")
	check(career.is_open() and career.panel_snapshot().view.crops.size() == economy.farm.crop_definitions().size(),"seed keeper uses all real crops")
	await shot("quote-seeds")
	await work("shop_flower")
	check(not career.is_open() and main.shop_panel.is_open() and main.shop_panel._shop_id=="shop_flower","only the flower catalog opens")
	main.shop_panel.close()
	await frames()

func nursery() -> void:
	await frames()
	main.journey.begin_new_journey()
	var keeper: Node3D = world.actor(GARDENER)
	var zone: Node3D = main._zone_nodes.rooftop_ranch
	var baseline: Dictionary = service.to_dict()
	check(keeper.get_parent() == world and keeper.get("display_name") == "小满", "苗圃岗位由居民系统持有")
	check(keeper.global_basis.get_scale().is_equal_approx(Vector3.ONE), "世界尺寸不随建筑缩放 " + str(keeper.global_basis.get_scale()))
	check(service.npc_snapshot(GARDENER).is_empty() and not world.actors.has(GARDENER), "小满没有第八份社交状态")
	var park: Node3D = zone.landing_point("main").get_node("BoatPark")
	var pos := park.global_position
	var feet := Vector3.INF
	for i in 16:
		var at := keeper.global_position + Vector3.BACK.rotated(Vector3.UP, TAU * i / 16.0) * 1.05
		feet = main._berth_transfer.safe_feet(main.player, at, 0.45, 0.45)
		if feet.is_finite(): break
	if not check(feet.is_finite(), "苗圃附近有可踩的玩家站位"): return
	var pose := {"zone":"rooftop_ranch","landing":"main","mode":0,"far_sea":false,"player":[feet.x,feet.y,feet.z],"boat":[pos.x,pos.y,pos.z,park.global_rotation.y]}
	if not check(main.validate_world_state(pose).is_empty(), "苗圃脚点可读档"): return
	main.restore_world_state(pose)
	var delta := keeper.global_position - feet
	main.player.rotation.y = atan2(delta.x, delta.z)
	await frames(12)
	for attempt in 2:
		var trigger := keeper.get_node("NpcInteractable")
		for i in 7:
			if main._near_action().get("node") == trigger: break
			await tap(KEY_Q)
		if not check(main._near_action().get("node") == trigger and main.interactor.is_within_reach(trigger), "真实 E 可选到小满"): return
		await tap(KEY_E)
		if not check(main.ranch.story.visible and not world.is_modal() and main.hud.dialogue.conversation_owner == &"ranch", "小满使用共用对话框，不开七人社交页"): return
		if attempt == 0:
			await tap(KEY_ESCAPE)
			check(not main.ranch.story.visible and not main.journey.is_unlocked("ranch"), "取消交谈不解锁牧场")
		else:
			for page in 8:
				if not main.ranch.story.visible: break
				await tap(KEY_ENTER)
			check(not main.ranch.story.visible and main.journey.is_unlocked("ranch"), "读完小满初见解锁牧场")
	check(service.to_dict() == baseline and keeper == world.actor(GARDENER), "初见不改七人社交账，角色不重建")
	await frames()

func errands() -> void:
	var data: Dictionary = service.to_dict()
	for id in [FLOWER, CAPTAIN]: data.graph.affinity[id] = 200
	check(service.from_dict(data).ok,"validated story fixture")
	bag.set_count("wood",2)
	bag.set_count("shell",0)
	if not await nearby(FLOWER): return
	if not check(service.has_record("flower_1"),"finished first personal story"): return
	if not check(select("requests") != null and select("requests").text == "查看委托", "short on both materials, view only"): return
	await choose("requests")
	check(select("close") == null and select("back") != null, "paper has only one return control")
	bag.set_count("wood",3)
	await choose("back")
	check(select("requests").text == "交付委托" and panel.dialogue_view.choice_buttons.size() == 3, "ready on one route, third option on home")
	await shot("flower-ready")
	await choose("requests")
	var disabled := select("request","request_flower_pot")
	if not check(disabled!=null and disabled.disabled and "还差贝壳" in disabled.text, "missing original is not charged"): return
	await shot("request")
	if not await choose("request","request_flower_pot",true): return
	check("木板" in session.confirmation.text,"explicit substitute quote")
	await choose("back")
	check(bag.count("wood")==3 and not service.fulfill_request("request_flower_pot").ok,"cancelling and failing cannot auto-substitute")
	await choose("request","request_flower_pot",true)
	bag.set_count("wood",2)
	bag.set_count("shell",3)
	await choose("confirm")
	check(bag.count("wood")==2 and bag.count("shell")==3 and service.list_requests(FLOWER)[0].runtime.status=="open", "inventory changed; don't silently switch back")
	bag.set_count("wood",3)
	await choose("back")
	await choose("requests")
	await choose("request","request_flower_pot",true)
	await choose("confirm")
	check(service.fulfill_request("request_flower_pot").already and bag.count("wood")==0 and bag.count("shell")==3 and service.npc_snapshot(FLOWER).runtime.affinity==240,"one payment, one story credit")
	await shot("thanks")
	await choose("back")
	check(select("requests") == null and panel.dialogue_view.choice_buttons.size() == 2, "delivered errand leaves home")
	world.cancel_session()
	await frames()
	if not await nearby(SAILOR): return
	if not await chat(): return
	if not await choose("relay"): return
	if not await choose("profile"): return
	if not await choose("events"): return
	await choose("event","route_1")
	await read_out(1)
	if not check(service.has_record("route_1"),"personal story conducted by letter"): return
	await choose("back")
	if not await chat(): return
	await choose("topics")
	await choose("topic","plans")
	check("新结" in service.dialogue_state().page.text,"plans remember the actual choice")
	if service.dialogue_state().typing: await tap(KEY_ENTER)
	await shot("memory")
	await read_out()
	world.cancel_session()
	await frames()
	bag.set_count("rope",0)
	if not await nearby(GROCER): return
	check("船老大" in main.hud.dialogue.line_label.text and "缆绳" in main.hud.dialogue.line_label.text, "clerk identifies an open request and the exact missing supply")
	await shot("supply")
	world.cancel_session()
	await frames()

func archive() -> void:
	if not await nearby(KEEPER): return
	await choose("function")
	if not check(career.is_open() and career.panel_snapshot().view.events.size()==2, "two and only two earned stories"): return
	await shot("index")
	var before: Dictionary = service.to_dict()
	await work("replay_event")
	if not check(service.dialogue_state().get("replay", false) and session.npc_id==CAPTAIN,"replay owner is the original author"): return
	for cmd in ["function","vendor","gift","event","relay","talk","requests"]: check(not session.command(cmd).ok, "read only: "+cmd)
	await read_out(0)
	check(not world.is_modal() and before==service.to_dict(), "other choice cannot overwrite the record")
	check(main.save_game(SLOT,true).ok and main.load_game(SLOT).ok,"round trip letters")
	await frames()
	check(service.to_dict()==before and not world.is_modal() and service.start_topic(CAPTAIN,"plans").ok,"no relay or replays resumed")
	check("新结" in service.dialogue_state().page.text,"original choice survives reload")
	service.close_dialogue()

func counter() -> void:
	var cafe = main.coffehouse_gameplay
	var stand: Node3D = cafe.counter_destination()
	if not await stand_at(CAFE,stand): return
	for i in 5:
		if main._near_action().get("node") == stand.get_parent().get_node("SeatInteraction"): break
		await tap(KEY_Q)
	await tap(KEY_E)
	if not check(main.actor_controller.is_bar_seated(), "real coffee stool"): return
	var before: Dictionary = service.to_dict()
	for visit in 2:
		if main._near_action().get("kind")=="coffee_stand": await tap(KEY_Q)
		await tap(KEY_E)
		for step in 5:
			if cafe.dialogue_snapshot().get("phase")=="WAIT_CHOICE": break
			await tap(KEY_ENTER)
		var buttons: Array = main.hud.dialogue.choice_buttons
		if not check(buttons.size()==4+visit,"extra program only after a completed visit"): return
		await click(buttons[3 if visit==0 else 4])
		if cafe.dialogue_snapshot().get("typing",false): await tap(KEY_ENTER)
		if visit==1:
			if not check(cafe.dialogue_snapshot().phase=="WAIT_CHOICE", "café has the same program choice contract"): return
			await shot("cafe")
			await tap(KEY_ENTER)
			if cafe.dialogue_snapshot().get("typing",false): await tap(KEY_ENTER)
		await tap(KEY_ENTER)
		check(not cafe.is_talking() and before==service.to_dict() and main.actor_controller.is_bar_seated(), "coffee only changes the cup memory")
	await tap(KEY_E)
	await frames()

func journal() -> void:
	await tap(KEY_N)
	await click(book.categories.ticket)
	for i in 8:
		if i==6: await tap(KEY_PAGEDOWN)
		await click(book.cards[i%6])
		var row: Dictionary = ticket().rows[i]
		check(row.done and row.role in book.detail_facts.text and row.program in book.detail_facts.text, "notes: " + row.name)
		if not row.relay.is_empty():
			check(row.relay in book.detail_body.text and "选「聊聊」" in book.detail_body.text
				and ("给%s捎信" % row.name) in book.detail_body.text, "notebook gives the visible replies for " + row.name)
		check(book.detail_facts.get_combined_minimum_size().y <= book.action_button.position.y-book.detail_facts.position.y and book.detail_body.get_combined_minimum_size().y <= book.detail_facts.position.y-book.detail_body.position.y,"facts fit " + row.name)
		if i in [0,1,5]: await shot("note-"+row.id)
	await click(book.categories.plant)
	var outlets: Dictionary = main.shop_service.seed_outlets()
	for row in book.entries:
		if not row.id.begins_with("crop/"): continue
		var source: Dictionary = outlets[row.id.trim_prefix("crop/")]
		check(source.name in row.body and row.action == ("shop" if source.id=="shop_general" else "visit:"+FLOWER), "correct seed outlet "+row.id)
	await click(book.cards[3])
	await shot("seed-shop")
	if visual:
		var image := root.get_texture().get_image()
		for i in [3,4,5]:
			var tile: Button = book.cards[i]
			var at := tile.get_global_transform_with_canvas() * Vector2(99, 59)
			var center := Vector2i(at * Vector2(image.get_size()) / root.get_visible_rect().size)
			var tint := preload("res://src/inventory/item_db.gd").color(book.entries[i].icon)
			var pixels := 0
			for x in range(center.x-28,center.x+28):
				for y in range(center.y-28,center.y+28):
					var c := image.get_pixel(x,y)
					if absf(c.r-tint.r)+absf(c.g-tint.g)+absf(c.b-tint.b) < 0.09: pixels += 1
			check(pixels > 45,"real petal pixels %s: %d" % [book.entries[i].icon,pixels])
	await click(book.action_button)
	check(ticket().tracked==FLOWER and not main.shop_panel.is_open() and not book.visible,"flower page points to the real counter")
	await tap(KEY_N)
	await click(book.categories.plant)
	await click(book.cards[0])
	await click(book.action_button)
	check(main.shop_panel.is_open() and main.shop_panel._shop_id=="shop_general" and not book.visible,"generic seed opens one store and dismisses notebook")
	main.shop_panel.close()
