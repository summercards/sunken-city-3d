extends SceneTree
## 跨区使用经过正式存档规则校验的落脚/船位夹具。问候只通过现场按键和鼠标，不调用 talk 或写进度。
const Ticket = preload("res://src/goals/return_ticket.gd")
const Days = preload("res://src/goals/first_days.gd")
const GARDEN := Ticket.GARDENER
const CAFE := Ticket.Cafe.ID
const CAPTAIN := "npc_luo_yan"
const CARPENTER := "npc_nan_zhi"
const SLOT := "user://ticket.json"
var main
var world
var book
var service
var checks := 0
var failures := 0
var visual := false

func _initialize() -> void: call_deferred("run")

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("[ticket-fail] ", label)
	return ok

func frames(n := 2) -> void:
	for i in n:
		await physics_frame
		await process_frame

func key(code: Key, down: bool, held := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	if held:
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	else: root.push_input(event, true)

func tap(code: Key) -> void:
	# Interactor polls the physical E action; UI controls listen to viewport events.
	key(code, true, code == KEY_E)
	await frames(4 if code == KEY_E else 2)
	key(code, false, code == KEY_E)
	await frames()

func click(control: Control) -> void:
	if not check(control.is_visible_in_tree() and control.size.x > 0, "click visible control " + control.name): return
	var point := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	await process_frame
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		root.push_input(event, true)
		await frames()

func shot(id: String) -> void:
	if not visual: return
	await frames(10)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image != null and not image.is_empty() and image.save_png("res://outputs/ticket-" + id + ".png") == OK, "render " + id)

func ticket() -> Dictionary: return main._ticket_snapshot()

func notebook() -> void:
	var start: Vector3 = main.player.global_position
	check(ticket().active and ticket().count == 0 and ticket().next == CAPTAIN and ticket().closing.is_empty(), "blank ticket before conversations")
	check(main._first_note._label.text.contains("选种") and not main._first_note._label.text.contains("邻居"), "planting comes before the greeting invitation")
	check(not main.tide_post.has_mail("hello"), "no planting invitation before sowing; the ticket is still available")
	await tap(KEY_N)
	if not check(book.is_visible_in_tree() and book.entries.size() == 6 and book.entries[4].id == "return_ticket" and book.entries[5].id == "ninth_picture", "N: fifth card ticket, sixth independent letter"): return
	await click(book.cards[4])
	check(book.selected == "return_ticket" and book.detail_facts.text.contains("船老大"), "suggested first stop")
	await shot("overview")
	await click(book.action_button)
	if not check(book.category == "ticket" and book.page_count() == 2 and book.entries.size() == 8, "two pages of neighbors"): return
	for row in book.entries:
		check(not row.body.contains(Ticket.STOPS[row.id].memory) and not row.title.contains("已问候"), "no spoilers " + row.id)
	await shot("neighbors")
	if visual:
		var original := root.size
		# Use actual client sizes that fit the test display, not desktop-clamped requests.
		for resolution in [Vector2i(960,540), Vector2i(1280,720), Vector2i(1600,900)]:
			root.size = resolution
			await frames(8)
			var bounds: Rect2 = book.get_global_rect()
			check(root.size == resolution and root.get_visible_rect().encloses(bounds), "fits window " + str(resolution))
			check(bounds.encloses(book.categories.ticket.get_global_rect()) and bounds.encloses(book.action_button.get_global_rect()), "tab and directions fit")
			await click(book.cards[0])
			check(book.selected == CAPTAIN and book.detail_body.text.contains("按 J"), "captain directions at " + str(resolution))
			await shot("window-" + str(resolution.x))
		root.size = original
		await frames(8)
	await tap(KEY_PAGEDOWN)
	check(book.page == 1 and book.cards[1].get_meta("entry_id") == CAFE, "second page includes facility host")
	await click(book.cards[1])
	await shot("counter-route")
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	check(not book.visible and ticket().tracked == CAFE and main._guide.route.is_visible_in_tree(), "keyboard confirm: pin cafe")
	check(main._neighbor_target(CAFE) == main._current_landing() and main._guide.route.text.contains("上船"), "shore points to current boarding place")
	var directions := Ticket.new()
	check(directions.bearing(CAPTAIN, Vector3.ZERO, Vector3.UP*6, Vector3.FORWARD, false, true).contains("检修梯"), "not in reach on a different floor")
	check(directions.bearing(CAFE, Vector3.ZERO, Vector3.RIGHT*10, Vector3.FORWARD, true, false).contains("右侧") and directions.bearing(CAFE, Vector3.ZERO, Vector3.RIGHT*10, Vector3.BACK, true, false).contains("左侧"), "directions rotate with camera")
	await click(main._guide.route)
	check(ticket().tracked.is_empty() and not main._guide.visible, "unpin from HUD")
	await tap(KEY_N)
	await click(book.categories.ticket)
	await click(book.cards[1])
	await click(book.action_button)
	check(ticket().tracked == GARDEN and main.player.global_position.distance_to(start) < 0.1 and ticket().count == 0, "select a different first stop without auto-walking")

func garden() -> void:
	main.actor_controller.restore_pose({"mode":1})
	await frames(6)
	check(main.actor_controller.state_id() == "boat_idle" and not main._hail_neighbor(GARDEN), "cannot hear a distant boat")
	for row in ticket().rows:
		var target: Node3D = main._neighbor_target(row.id)
		if row.id in [GARDEN, CAPTAIN]: check(target == world.actor(row.id), "hail direction follows the resident rather than the submerged dock")
		else:
			var dock = main._zone_nodes[row.zone].landing_point(row.zone if row.zone == "tunnel_floor_01" else "main")
			check(dock != null and target == dock.get_node("BoatPark"), "true boat marker: " + row.name)
	await shot("bearing")
	var body: Node3D = world.actor(GARDEN)
	var water := Vector3.INF
	for i in 16:
		var candidate := body.global_position + Vector3.BACK.rotated(Vector3.UP, i * TAU / 16.0) * 12.0
		candidate.y = main.boat.WATER_LEVEL
		if main.navigation.is_geometric_water(candidate.x, candidate.z) and main.boat.hull_clear_at(Transform3D(Basis.IDENTITY, candidate)) \
			and main.props.nearest_crate(candidate, main.props.PICKUP_RADIUS).is_empty():
			water = candidate
			break
	if not check(water.is_finite(), "clear navigable water near actual bridge"): return
	main.boat.place_at(water, 0.0)
	main.cam.restore_follow(main.player)
	main.cam.apply_pose()
	await frames(18)
	var guide = main._guide
	check(main._garden_spoken_day == main.world_clock.day and ticket().count == 0, "automatic shout is not a visit")
	if not check(guide.reply.is_visible_in_tree(), "bridge reply available when boat is still: " + main.actor_controller.state_id()): return
	await shot("bridge")
	var bubble = main._garden_bubble
	if bubble.visible:
		check(not main._first_note.visible and not bubble.get_global_rect().intersects(guide.reply.get_global_rect()) and not bubble.get_global_rect().intersects(guide.route.get_global_rect()), "bridge speech stays legible")
	check(not world.open_npc(CARPENTER, true).ok, "no remote conversation outside the two hail targets")
	# Hold each blocker for a single synchronous probe, without starting a fake business action.
	for gate in [[main,"_fishing_engaged",true], [main,"_pick_phase",main.PICK_PHASE_GATHERING], [main,"_surface_has_focus",false], [main.building_controller,"active",true], [main.dive,"active",true]]:
		var was: Variant = gate[0].get(gate[1])
		gate[0].set(gate[1], gate[2])
		check(not main._hail_neighbor(GARDEN), "ignore stale reply during " + str(gate[1]))
		gate[0].set(gate[1], was)
	paused = true
	check(not main._hail_neighbor(GARDEN), "pause blocks reply")
	paused = false
	key(KEY_W, true, true)
	check(not main._hail_neighbor(GARDEN), "held direction blocks reply before hull moves")
	await frames(5)
	key(KEY_W, false, true)
	check(not main._hail_neighbor(GARDEN), "coasting boat cannot reply")
	main.boat.place_at(water, 0.0)
	await frames(8)
	await tap(KEY_N)
	check(not guide.visible and not main._hail_neighbor(GARDEN), "menu blocks stale clicks")
	await tap(KEY_ESCAPE)
	check(not book.visible and guide.reply.is_visible_in_tree(), "back from notes to bridge")
	var start: Vector3 = main.boat.global_position
	var yaw: float = main.player.rotation.y
	await tap(KEY_H)
	if not check(world.is_modal() and world.panel.session.npc_id == GARDEN, "H opens bridge dialogue"): return
	check(not world.panel.session.command("gifts").ok and not world.panel.session.command("function").ok, "speech only, no gifts or services")
	await tap(KEY_ESCAPE)
	check(not world.is_modal() and not service.to_dict().graph.met[GARDEN] and not service.has_talked(GARDEN) and ticket().count == 0, "cancel does not record a bridge meeting")
	await click(guide.reply)
	await read_intro(GARDEN)
	check(not world.is_modal() and ticket().count == 1 and ticket().tracked.is_empty() and ticket().next == CAPTAIN, "first stop can be the gardener; closes without shop")
	var affinity: int = service.to_dict().graph.affinity[GARDEN]
	await tap(KEY_H)
	check(service.dialogue_state().get("total") == 1, "daily response stays available after shout")
	if service.dialogue_state().get("typing",false): await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	check(not world.is_modal() and ticket().count == 1 and service.to_dict().graph.affinity[GARDEN] == affinity, "repeat does not duplicate credit")
	check(main.actor_controller.state_id() == "boat_idle" and main.boat.global_position.distance_to(start) < 0.05 and is_equal_approx(main.player.rotation.y, yaw), "same boat pose after conversation")
	key(KEY_W, true, true)
	await frames(5)
	check(main.boat.starts_sailing() or not main.boat.is_still(), "movement restored after remote dialogue")
	key(KEY_W, false, true)
	main.boat.stop_drive()
	await frames(5)

func read_intro(id: String) -> void:
	var before: int = ticket().count
	var text := ""
	var drawings := {CAPTAIN:"绳结", GARDEN:"生菜", CARPENTER:"小板凳", "npc_bai_shi":"钥匙孔", "npc_bao_he":"八颗", "npc_hua_yi":"蓝星花", "npc_ji_chen":"虚线"}
	for i in 3:
		var state: Dictionary = service.dialogue_state()
		if not check(state.active and state.total == 3 and state.index == i and state.dialogue_id == id + "_intro", "intro page %d: %s" % [i, id]): return
		if state.typing: await tap(KEY_ENTER)
		check(not service.has_talked(id) and ticket().count == before and not service.dialogue_state().get("typing", true), "reading isn't completion " + id)
		text += str(state.page.text)
		if i == 2: check(text.contains("船票") and text.contains(drawings[id]), "personal drawing: " + id)
		if (id == GARDEN and i == 1) or (id == CARPENTER and i == 2) or (id == CAPTAIN and i == 1): await shot(id)
		await tap(KEY_ENTER)
	check(service.has_talked(id) and ticket().count == before + 1 and service.to_dict().graph.affinity[id] == 16, "one completed hello: " + id)

func stand_at(id: String, target: Node3D) -> bool:
	var zone: String = Ticket.STOPS[id].zone
	var berth := zone if zone == "tunnel_floor_01" else "main"
	var dock = main._zone_nodes[zone].landing_point(berth)
	if not check(dock != null, "berth exists: " + id): return false
	var park: Node3D = dock.get_node("BoatPark")
	var pos: Vector3 = park.global_position
	var feet := Vector3.INF
	for i in 16:
		var anchor := target.global_position
		if id != CAFE: anchor += Vector3.BACK.rotated(Vector3.UP, TAU * i / 16.0) * 1.05
		feet = main._berth_transfer.safe_feet(main.player, anchor, 0.45, 0.45)
		if feet.is_finite(): break
	if not check(feet.is_finite(), "supported standing point near " + id): return false
	var fixture := {"zone":zone,"landing":berth,"mode":0,"far_sea":false,"player":[feet.x,feet.y,feet.z],"boat":[pos.x,pos.y,pos.z,park.global_rotation.y]}
	var reason: String = main.validate_world_state(fixture)
	if not check(reason.is_empty(), "valid pose: " + id + " " + reason): return false
	main.restore_world_state(fixture)
	var delta := target.global_position - feet
	main.player.rotation.y = atan2(delta.x, delta.z) if id != CAFE else target.global_rotation.y
	main.cam.restore_follow(main.player)
	main.cam.apply_pose()
	await frames(12)
	check(main._neighbor_target(id) == target, "onshore follows live destination: " + id)
	return check(main.actor_controller.state_id() == "ashore_idle" and main.player.is_on_floor(), "standing at " + id)

func shore(id: String) -> void:
	main._track_neighbor(id)
	if not await stand_at(id, world.actor(id)): return
	var node: Node3D = main._near_action().get("node")
	for i in 6:
		if node != null and node.get("id") == id: break
		await tap(KEY_Q)
		node = main._near_action().get("node")
	if not check(node != null and node.get("id") == id and main.interactor.is_within_reach(node), "real near target: %s, found %s" % [id,node]): return
	await tap(KEY_E)
	if not check(world.is_modal() and world.panel.session.npc_id == id, "E opens " + id): return
	if id == CARPENTER:
		await tap(KEY_ESCAPE)
		check(service.to_dict().graph.met[id] and not service.has_talked(id) and ticket().tracked == id, "meeting without reading does not count")
		await frames(7)
		await tap(KEY_E)
	await read_intro(id)
	var buttons: Array = main.hud.dialogue.choice_buttons
	check(buttons.size() == 2 and buttons[1].get_meta("npc_action") == "chat" and buttons[1].text == "聊聊"
		and main.hud.command_buttons.close.is_visible_in_tree(), "service, chat and separate close: " + id)
	if id == CARPENTER and not buttons.is_empty():
		check(buttons[0].text.contains("造房子"), "carpenter retains house expansion")
		await shot("services")
	if id in ["npc_hua_yi", "npc_bao_he"] and not buttons.is_empty(): check(buttons[0].text.contains("商店"), "shopkeeper retains shop")
	await tap(KEY_ESCAPE)
	check(not world.is_modal() and ticket().tracked.is_empty(), "successful greeting clears target: " + id)

func coffee() -> void:
	var cafe = main.coffehouse_gameplay
	main._track_neighbor(CAFE)
	var stand: Node3D = cafe.counter_destination()
	if not await stand_at(CAFE, stand): return
	var spot := stand.get_parent().get_node("SeatInteraction")
	for i in 4:
		if main._near_action().get("node") == spot: break
		await tap(KEY_Q)
	if not check(main._near_action().get("node") == spot, "counter stool found by sensor"): return
	await tap(KEY_E)
	if not check(main.actor_controller.is_bar_seated(), "E sits at the bar"): return
	var before: int = ticket().count
	for cancel in [true, false]:
		if main._near_action().get("kind") == "coffee_stand": await tap(KEY_Q)
		await tap(KEY_E)
		if not check(cafe.is_talking(), "talk from the stool"): return
		if cafe.dialogue_snapshot().typing: await tap(KEY_ENTER)
		await tap(KEY_ENTER)
		if cafe.dialogue_snapshot().typing: await tap(KEY_ENTER)
		var choices: Array = main.hud.dialogue.choice_buttons
		if not check(choices.size() == 4 and main.hud.dialogue.line_label.text.contains("船票"), "cup clue before all four choices"): return
		if cancel:
			await tap(KEY_ESCAPE)
			check(not cafe.is_talking() and ticket().count == before and not main.first_days.seen("barista"), "back out without credit")
			continue
		await shot("coffee")
		await click(choices[3])
		if not check(cafe.dialogue_snapshot().get("page",{}).get("id") == "quiet", "choose to sit quietly"): return
		if cafe.dialogue_snapshot().typing: await tap(KEY_E)
		check(ticket().count == before, "choosing a branch is not completing it")
		await tap(KEY_E)
	check(main.first_days.seen("barista") and ticket().count == before+1 and not service.to_dict().graph.met.has(CAFE), "barista uses one life event, not an eighth resident")
	check(main._near_action().get("kind") == "coffee_stand", "can get up after chat")
	await tap(KEY_E)
	await frames(5)
	check(not main.actor_controller.is_bar_seated() and not cafe.is_talking(), "return control after sitting")

func round_trip() -> void:
	var before := ticket()
	main._track_neighbor(CAPTAIN)
	var result: Dictionary = main.save_game(SLOT, true)
	if not check(result.ok, "save ticket: " + str(result.get("reason", ""))): return
	if not check(main.load_game(SLOT).ok, "restore ticket"): return
	await frames(6)
	check(ticket().tracked.is_empty() and main._new_greeting.is_empty() and not main.actor_controller.is_bar_seated(), "no transient target, note, or seat on restore")
	check(ticket().rows == before.rows and ticket().count == before.count and ticket().closing == before.closing, "exact per-person progress restored")
	check(not main._coffehouse_world_query().unread_ticket, "the cup story is not new after reloading")

func captain() -> void:
	# The authored float is under water. Do not restore a player straight onto the roof.
	main.actor_controller.restore_pose({"mode":1})
	await frames(6)
	check(not world.open_npc(CAPTAIN, true).ok, "cannot call the captain from a distant boat")
	await tap(KEY_N)
	await click(book.categories.ticket)
	await click(book.cards[0])
	await click(book.action_button)
	check(ticket().tracked == CAPTAIN and main._neighbor_target(CAPTAIN) == world.actor(CAPTAIN), "captain marker follows the person")
	var body: Node3D = world.actor(CAPTAIN)
	var gardener: Node3D = world.actor(GARDEN)
	var water := Vector3.INF
	for i in 32:
		var candidate := body.global_position + Vector3.BACK.rotated(Vector3.UP, i * TAU / 32.0) * 13.0
		candidate.y = main.boat.WATER_LEVEL
		if candidate.distance_to(gardener.global_position) < 30.0 and main.navigation.is_geometric_water(candidate.x, candidate.z) \
			and main.boat.hull_clear_at(Transform3D(Basis.IDENTITY, candidate)) \
			and main.props.nearest_crate(candidate, main.props.PICKUP_RADIUS).is_empty():
			water = candidate
			break
	if not check(water.is_finite(), "open water within earshot of both neighbors"): return
	main.boat.place_at(water, 0.0)
	main.cam.restore_follow(main.player)
	main.cam.apply_pose()
	await frames(18)
	var guide = main._guide
	# Drifting crates can spawn when the boat arrives. Wait for actual gathering
	# to end without stealing its input or fast-forwarding the pickup.
	for i in 480:
		if main._pick_phase == main.PICK_PHASE_IDLE and guide.hail.is_visible_in_tree(): break
		await frames(1)
	if not check(guide.hail.is_visible_in_tree() and guide.reply.is_visible_in_tree() and guide.route.text.contains("船老大"),
		"different shortcuts at the same stop: " + str([guide.route.text, main._pick_phase, main.actor_controller.state_id()])): return
	check(not guide.reply.get_global_rect().intersects(guide.hail.get_global_rect()), "distinct hit areas")
	await shot("left-roof")
	await click(guide.hail)
	check(world.is_modal() and world.panel.session.npc_id == CAPTAIN and not world.panel.session.command("function").ok, "click captain, not gardener; no remote service")
	await tap(KEY_ESCAPE)
	check(ticket().count == 7 and not service.has_talked(CAPTAIN), "cancelled hail is not the ending")
	await tap(KEY_J)
	if not check(world.is_modal() and world.panel.session.npc_id == CAPTAIN, "J addresses captain without landing"): return
	await read_intro(CAPTAIN)
	check(not world.is_modal() and ticket().tracked.is_empty() and main.actor_controller.state_id() == "boat_idle", "last conversation releases the boat")

func ending() -> void:
	check(ticket().count == 8 and ticket().next.is_empty() and ticket().closing.contains("汤还热着呢"), "all eight, regardless of order")
	# A pickup gift can be ahead of the closing note, or the ending may already
	# be visible. Observe the real queue instead of jumping over a 4.8 s message.
	for i in 720:
		if main._first_note.is_visible_in_tree() and main._first_note._label.text.contains("汤还热着呢"): break
		await frames(1)
	check(main._first_note.is_visible_in_tree() and main._first_note._label.text.contains("汤还热着呢"), "closing after day four")
	await shot("home")
	await round_trip()
	await tap(KEY_N)
	await click(book.categories.ticket)
	for i in 8:
		if i == 6: await tap(KEY_PAGEDOWN)
		await click(book.cards[i % 6])
		var row: Dictionary = ticket().rows[i]
		check(book.selected == row.id and book.detail_title.text.contains("已问候") and book.detail_body.text.contains(row.memory), "read back memory: " + row.name)
		check(book.detail_body.get_combined_minimum_size().y <= book.detail_facts.position.y - book.detail_body.position.y, "no overlap: " + row.name)
		if i == 4: await shot("memories")
	await click(book.categories.overview)
	await click(book.cards[4])
	check(book.detail_body.text == Ticket.CLOSING and book.entries[4].subtitle.contains("8 / 8"), "persistent final page")
	await shot("ending")

func run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name", "")).begins_with("sea-verification/"):
		quit(2); return
	visual = DisplayServer.get_name() != "headless"
	if visual: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://outputs"))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	await frames(10)
	world = main.npc_world_presenter
	book = main.hud.notebook
	service = main.npc_service
	var days = main.first_days
	main._place_new_traveler()
	var legacy: Dictionary = main.hud._notebook_snapshot()
	check(not days.active() and legacy.overview.size() == 5 and legacy.overview[4].action == "story:open" and legacy.ticket.size() == 8, "inactive save: opt-in only, addresses remain")
	var bad := Days.empty()
	bad.stage = "life"
	bad.events.barista = false
	check(not Days.validate(bad).is_empty(), "false credit rejected")
	var draft: Dictionary = main.avatar_profile.query()
	draft.name = "归帆"
	check(main.avatar_profile.commit(draft).ok and days.commit_traveler(main.avatar_session.save).ok, "register traveler")
	days.begin_life()
	main.world_clock.paused = true
	await frames(5)
	await notebook()
	if failures == 0: await garden()
	if failures == 0: await shore(CARPENTER)
	if failures == 0: await coffee()
	if failures == 0: await round_trip()
	if failures == 0:
		main._debug_set_clock(5, 9*3600.0)
		await frames(8)
		for id in ["npc_bao_he", "npc_bai_shi", "npc_hua_yi", "npc_ji_chen"]:
			await shore(id)
			if failures != 0: break
	if failures == 0: await captain()
	if failures == 0: await ending()
	print("[return-ticket] %d checks, %d failures" % [checks, failures])
	main.queue_free()
	await process_frame
	quit(1 if failures else 0)
