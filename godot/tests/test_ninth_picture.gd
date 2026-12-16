extends SceneTree
const Save = preload("res://src/save/save_game.gd")
const Picture = preload("res://src/goals/ninth_picture.gd")
const Ticket = preload("res://src/goals/return_ticket.gd")
const Catalog = preload("res://src/npc/npc_catalog.gd")
const Repair = preload("res://src/keepsakes/keepsake_repair_service.gd")
const AH := "npc_ji_chen"
const OLD := "keepsake_tea_kettle_worn"
const DONE := "keepsake_tea_kettle_repaired"
const SITE := "home_cabin"
const SLOT := "user://ninth-picture.json"
var main
var economy
var panel
var book
var bag
var story
var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("run")
func check(ok: bool, why: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [ninth-picture] ", why)
	return ok

func frames(n := 2) -> void:
	for i in n:
		await physics_frame
		await process_frame

func button(id: String, item := "") -> Button:
	for b in panel._buttons:
		if b.get_meta("career_command") == id and (item == "" or b.get_meta("career_event").get("item_id") == item): return b
	return null

func press(id: String, item := "") -> void:
	var target := button(id, item)
	if check(target != null and not target.disabled, "可点 " + id + " " + item): target.pressed.emit()

func snapshot() -> Dictionary: return story.to_dict()
func ticket() -> Dictionary: return main._ticket_snapshot()

func at_home() -> void:
	main.room_controller.enter(true)
	await frames()
	check(main.room_service.inside, "进入住宅")

func career() -> void:
	bag.add(OLD, 1)
	check(panel.open_service(AH, "salvage").ok and button("repairs") == null, "初见前不挂修理")
	panel.close()
	check(main.npc_service.talk(AH).ok and panel.open_service(AH, "salvage").ok, "初见后可到打捞台")
	var before: Dictionary = bag.to_dict()
	press("repairs"); press("repair_quote", OLD)
	check(button("repair_confirm") != null and button("repair_confirm").disabled, "无零件可看报价不能扣")
	press("cancel"); press("repair_back")
	check(bag.to_dict() == before and snapshot().repaired.is_empty(), "取消报价不动库存和手记")
	press("prepare"); press("confirm"); press("repairs"); press("repair_quote", OLD)
	check(bag.count("parts") == 2 and panel.panel_snapshot().confirming, "收绞盘时仍可修理")
	bag.remove("parts", 2); press("repair_confirm")
	check(bag.count(OLD) == 1 and bag.count(DONE) == 0 and panel.panel_snapshot().feedback.contains("缺"), "过期报价回列表，不收原件")
	bag.add("parts", 2); panel.close(); panel.open_service(AH, "salvage")
	press("repairs"); press("repair_quote", OLD)
	var submit := button("repair_confirm")
	if not check(submit != null, "真实确认按钮"): return
	var stale: Callable = submit.pressed.get_connections()[0].callable
	press("repair_confirm"); stale.call()
	check(bag.count(DONE) == 1 and bag.count(OLD) == 0 and bag.count("parts") == 1 and snapshot().repaired.has(DONE), "旧回调不能再扣")
	check(panel.panel_snapshot().feedback.contains("这种壶本来就不响") and button("repair_back") != null, "修好留在列表听阿海说话")
	check(not main._npc_career_command("salvage", {"id":"repair_confirm", "npc_id":AH, "item_id":Repair.PUBLIC}).ok, "不能绕过报价")
	panel.close()

func notebook() -> void:
	main._on_click_command("notes")
	book.show_category("overview")
	for i in book.entries.size():
		if book.entries[i].id == "ninth_picture":
			book.select_card(i)
			return
	check(false, "总目录缺少手记")

func practice_and_deck() -> void:
	bag.add("wood", 5); bag.add("parts", 1)
	economy.sunroom.repair_ladder()
	check(snapshot().place == "", "修梯不冒充登楼")
	var bottom: Node3D = main.sunroom_surface.find_child("SunroomLadderBottom", true, false)
	var top: Node3D = main.sunroom_surface.find_child("SunroomLadderTop", true, false)
	main.actor_controller.reconcile_mode(0)
	if main.player.get_parent() != main: main.player.reparent(main, true)
	main.player.global_position = bottom.global_position
	var climbed: Dictionary = main.actor_controller.climb_ladder(bottom.global_position, top.global_position, bottom)
	check(climbed.get("event") == "ladder_climb_started", "真实爬梯")
	for i in 420:
		await physics_frame
		if not main.actor_controller.climbing(): break
	check(snapshot().place == "deck" and economy.construction.site_level(SITE) == 1, "先登露台无需买房")
	main.npc_service.talk(AH); panel.open_service(AH, "salvage")
	press("repairs"); press("repair_quote", Repair.PUBLIC); press("repair_confirm"); panel.close()
	check(story.practice_done() and bag.count(DONE) == 0 and bag.count("parts") == 0 and not main.keepsake_repairs.commit(Repair.PUBLIC).ok, "公用壶交还，不能再领")
	check(main.npc_service.to_dict().graph.gift_count[AH] == 0 and main.npc_service.to_dict().graph.affinity[AH] == 16, "公用壶不算礼物")
	var saved := Save.encode(main)
	check(Save.decode(JSON.stringify(saved)).ok, "露台和练习可读回")

func display_and_keep() -> void:
	var clock := "keepsake_alarm_clock_repaired"
	bag.add("keepsake_alarm_clock_worn", 1); bag.add("parts", 1)
	check(main.keepsake_repairs.commit("keepsake_alarm_clock_worn").ok, "修闹钟")
	var before := Save.encode(main)
	notebook()
	check(book.action_button.text == "我先留着", "主动决定保留")
	book.action_button.pressed.emit(); main.hud.close_card()
	check(snapshot().destination == "keep" and bag.count(clock) == 1, "保留不锁定库存")
	check(Save.restore(main, before).ok, "回到尚未决定去向的存档")
	await at_home()
	main.room_decoration.open(); await frames()
	var failed: Dictionary = main.keepsakes.place_room_decoration(clock, "unknown", Vector2.ZERO, 0.0)
	check(not failed.ok and snapshot().destination == "", "无效摆点不推进")
	var placed: Dictionary = main.keepsakes.place_room_decoration(clock, "floor", Vector2(0.90,-0.50), 0.0)
	if check(placed.ok and snapshot().destination == "display", "真实陈设：" + str(placed)):
		var body = main.keepsakes.fixture_state().room[0]
		check(main.keepsakes.reclaim_room_decoration(body).ok and bag.count(clock) == 1 and snapshot().destination == "display", "收回不抹记忆")
	main.room_decoration.close(); main.room_controller.exit(true)

func coffee_reply() -> void:
	var cafe = main.coffehouse_gameplay
	var stand: Node3D = cafe.counter_destination()
	var zone: String = Ticket.STOPS[Ticket.Cafe.ID].zone
	var park: Node3D = main._zone_nodes[zone].landing_point("main").get_node("BoatPark")
	var p := park.global_position
	var feet: Vector3 = main._berth_transfer.safe_feet(main.player, stand.global_position, 0.45, 0.45)
	if not check(feet.is_finite(), "咖啡屋站位"): return
	main.restore_world_state({"zone":zone,"landing":"main","mode":0,"far_sea":false,"player":[feet.x,feet.y,feet.z],"boat":[p.x,p.y,p.z,park.global_rotation.y]})
	await frames(10)
	var spot := stand.get_parent().get_node("SeatInteraction")
	if not check(cafe._sit(spot).has("event"), "坐到吧台"): return
	await frames()
	for cancel in [true, false]:
		if not check(cafe._talk().has("event"), "阿汐真实会话"): return
		check(cafe.dialogue_snapshot().page.text == Picture.LETTERS.stool[2], "回信优先于当班问候")
		if cancel:
			cafe.close_dialogue(); await frames()
			check(not snapshot().heard, "中断不吞回应")
			continue
		var reader = cafe._conversation
		reader.advance(); reader.advance(); reader.advance(); reader.choose("rest"); reader.advance(); reader.advance()
		check(snapshot().heard and story.cafe_line() == "", "真正读完才收起回应")

func seed_save() -> void:
	career()
	var gift: Dictionary = main.npc_service.give_gift(AH, DONE)
	check(gift.ok and gift.delta == 40 and snapshot().destination == "gift" and snapshot().recipient == AH, "阿海认礼一次 +40：" + str(gift))
	var stamp := snapshot()
	story.placed(DONE); story.settled({"income":10,"items":{DONE:1}})
	check(stamp == snapshot(), "后续同款不改写第一份去向")
	for id in Catalog.ids():
		if not main.npc_service.has_talked(id): main.npc_service.talk(id)
	main._coffee_finished()
	check(ticket().count == 8 and ticket().closing == Ticket.CLOSING and ticket().rows.size() == 8, "原结尾不等扩建")
	check(not story.act("write:stool", ticket(), true, bag), "没有待客位置不写信")
	bag.add("wood", 1); bag.add("parts", 1)
	var money: int = bag.count("coins")
	check(economy.construction.begin_site_upgrade(SITE, 1).ok and bag.count("coins") == money - 20, "实际付费开工")
	await at_home()
	check(snapshot().place == "", "施工期间尚未回访")
	main.room_controller.exit(true); economy.tick_sites(20.0)
	check(snapshot().place == "" and economy.construction.site_level(SITE) == 2, "不能以完成工单代替进屋")
	await at_home()
	if not check(snapshot().place == "home", "完工回家"): return
	var unwritten := Save.encode(main)
	for key in Picture.LETTERS:
		var copy := Picture.new(); copy.from_dict(snapshot())
		check(not copy.act("write:" + key, ticket(), false, bag), "在海上不能写")
		check(copy.act("write:" + key, ticket(), true, bag) and copy.cafe_line() == Picture.LETTERS[key][2], "回信分支 " + key)
		check(not copy.act("write:light", ticket(), true, bag), "不能涂改")
	notebook(); book.action_button.pressed.emit()
	check(book.category == "letters" and book.entries.size() == 4, "三份草稿和稍后再写")
	main.hud.close_card()
	check(snapshot().letter == "", "关笔记不默认代选")
	notebook(); book.action_button.pressed.emit(); book.select_card(1); book.action_button.pressed.emit()
	check(snapshot().letter == "stool" and book.detail_body.text.contains("今天换我等"), "按钮写下矮凳回信")
	main.hud.close_card()
	var saved: Dictionary = main.save_game(SLOT, true)
	check(saved.ok, "保存结局：" + str(saved.get("reason", "")))
	for field in ["place", "letter", "recipient", "destination", "keepsake", "landed", "unknown"]:
		var bad := unwritten.duplicate(true)
		bad.ninth_picture[field] = "bogus"
		check(not Save.decode(JSON.stringify(bad)).ok and not Save.restore(main, bad).ok and snapshot().letter == "stool", "坏档不污染现场：" + field)
	var future := unwritten.duplicate(true); future.npc.gift_memories[AH][DONE] = future.time.day + 1
	check(not Save.decode(JSON.stringify(future)).ok, "未来认礼日期")

func restart() -> void:
	if not check(main.load_game(SLOT).ok, "新进程读取"): return
	await frames(4)
	check(ticket().closing == Ticket.CLOSING and snapshot().letter == "stool" and not snapshot().heard, "两种结尾都还在")
	check(bag.count(DONE) == 0 and bag.count("coins") == 60 and main.npc_service.to_dict().graph.affinity[AH] == 56, "没有补发或重复扣款")
	check(main.load_game(SLOT).ok and bag.count("coins") == 60 and economy.construction.site_level(SITE) == 2, "复读不再付款")
	main.room_controller.exit(true); await frames()
	await coffee_reply()

func run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name", "")).begins_with("sea-verification/"):
		quit(2); return
	var phase := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--picture-phase="): phase = arg.trim_prefix("--picture-phase=")
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main); current_scene = main
	main._autosave_on = false
	await frames(8)
	economy = root.get_node("Economy"); bag = economy.inventory; panel = main.npc_career_panel
	story = main.ninth_picture; book = main.hud.notebook
	main._place_new_traveler(); main.world_clock.paused = true
	if phase == "ninth-picture-restart":
		await restart()
	else:
		var draft: Dictionary = main.avatar_profile.query(); draft.name = "归帆"
		check(main.avatar_profile.commit(draft).ok, "旅人建档")
		var legacy := Save.encode(main)
		legacy.erase("ninth_picture"); legacy.erase("first_days"); legacy.npc.erase("gift_memories")
		legacy.economy.site_levels[SITE] = 3
		var decoded := Save.decode(JSON.stringify(legacy))
		if phase == "ninth-picture":
			var pristine := Save.encode(main)
			check(decoded.ok and Save.restore(main, decoded.snapshot).ok, "缺少新模块的 v4 旧档")
			notebook(); book.action_button.pressed.emit(); main.hud.close_card()
			check(not main.first_days.active() and ticket().active and not main.first_days.pending(), "旧档自愿翻开，不启用首程补给")
			await at_home(); check(snapshot().place == "home" and bag.count("coins") == 80, "旧档三级回访，不重付")
			var inside_old := Save.encode(main)
			inside_old.erase("ninth_picture")
			check(Save.restore(main, inside_old).ok and main.room_service.inside and snapshot().place == "", "读回屋内旧档只恢复场景，不代替主动进门")
			main.room_controller.exit(true)
			await at_home()
			check(snapshot().place == "home", "旧档离开再推门才算回访")
			main.room_controller.exit(true)
			check(Save.restore(main, pristine).ok, "恢复初始状态")
		check(main.first_days.commit_traveler(main.avatar_session.save).ok, "首程落盘")
		var in_intro := Save.encode(main)
		in_intro.ninth_picture.legacy_ticket = true
		check(not Save.decode(JSON.stringify(in_intro)).ok, "开场尚未结束不能混入旧船票")
		main.first_days.begin_life(); await frames(3)
		if phase == "ninth-picture-seed": await seed_save()
		else:
			var fresh := Save.encode(main)
			story.landed([]); story.landed([{"id":"wood","count":1}]); check(snapshot().landed == "", "空包和材料不算旧物")
			story.landed([{"id":OLD,"count":1}]); check(snapshot().landed == OLD, "返航的真实品相")
			check(not main.keepsakes.collect_dive("dive_home_seabed", 0, DONE).ok, "自然槽拒绝修复件")
			await practice_and_deck()
			check(Save.restore(main, fresh).ok, "恢复未修档")
			await frames(4); await display_and_keep()
	main.queue_free(); await frames(4)
	print("[ninth-picture] %d checks, %d failures" % [checks, failures]); quit(1 if failures else 0)
