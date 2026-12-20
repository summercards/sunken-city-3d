extends SceneTree
const Post = preload("res://src/goals/tide_post.gd")
const Save = preload("res://src/save/save_game.gd")
const SLOT := "user://tide-post-test.json"
var main
var checks := 0
var failures := 0
var day := 1
var level := 1

func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("[tide-post] FAIL ", label)
		failures += 1

func tap(key: Key) -> void:
	for pressed in [true,false]:
		var e := InputEventKey.new()
		e.keycode = key
		e.physical_keycode = key
		e.pressed = pressed
		root.push_input(e,true)
		await process_frame

func routes() -> void:
	var bag := Inventory.new(2)
	var p := Post.new()
	p.configure(bag,func(): return day,func(): return level)
	p.reminders(true,false,false,false)
	check(p.rows().is_empty(),"新档第一天不堆信")
	for i in [2,3,5,6]:
		day = i
		p.reminders(true,false,false,false)
		var before := p.to_dict()
		p.reminders(true,false,false,false)
		check(before == p.to_dict(),"同一天不重投")
	check(p.has_mail("order") and p.has_mail("garden") and p.has_mail("gear") and p.has_mail("search"),"漏遇仍可推进")
	p.from_dict(Post.empty())
	p.landed([{"id":"keepsake_mug","count":0}])
	check(not p.has_mail("find"),"空包不虚报")
	p.landed([{"id":"nutrient_mud","count":1},{"id":"keepsake_mug","count":1},{"id":"keepsake_tea_kettle_worn","count":1}])
	check(p.has_mail("mud") and p.has_mail("find") and p.has_mail("repair") and not p.has_mail("order"),"先下潜，混包两线")
	p.harvested("",{"vegetable":2})
	check(not p.has_mail("soil"),"先拿泥不催找泥")
	p.settled({"income":0,"items":{"keepsake_mug":1}})
	p.settled({"income":6,"items":{"vegetable":1}})
	check(not p.has_mail("display"),"无关成交")
	p.settled({"income":24,"items":{"keepsake_mug":1}})
	check(p.has_mail("display"),"已成交才投递")
	level = 2
	day += 1
	p.reminders(true,true,true,true)
	p.placed("keepsake_mug")
	check(not p.has_mail("room"),"已扩屋不催")
	p.from_dict(Post.empty())
	bag.add_all({"vegetable":2,"wood":1})
	var before := bag.all()
	check(not p.act("deliver").ok and before == bag.all() and p.rows().is_empty(),"满包不扣菜")
	bag.remove("wood",1)
	var nested := func(_id,_value): check(not p.act("deliver").ok, "同步回调不能重入")
	bag.changed.connect(nested)
	check(p.act("deliver").ok and bag.count("vegetable")==1 and bag.count("parts")==1 and bag.count("coins")==12,"不读信直接交付")
	bag.changed.disconnect(nested)
	check(not p.act("deliver").ok and not p.act("upgrade:2").ok and bag.count("parts")==1,"防重复和缺钱")
	bag.add("coins",40)
	check(not p.act("upgrade:3").ok and p.act("upgrade:2").ok and not p.act("upgrade:2").ok,"按报价逐级")
	bag.add("parts",2)
	check(p.act("upgrade:3").ok and p.level()==3 and not p.act("upgrade:4").ok and bag.count("coins")==4,"满级")
	check(Post.validate(p.to_dict())=="", "顺序无关")
	for field in ["level","read","sent","delivered","sale"]:
		var bad := p.to_dict()
		bad[field] = {"level":4,"read":{"find":true},"sent":{"unknown":1},"delivered":false,"sale":"wood"}[field]
		check(Post.validate(bad)!="", "坏字段："+field)

func run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name","")).begins_with("sea-verification/"):
		quit(2); return
	routes()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	main._autosave_on = false
	for i in 10: await process_frame
	main._place_new_traveler()
	main.journey.begin_new_journey()
	main.world_clock.paused = true
	var profile: Dictionary = main.avatar_profile.query()
	profile.name = "青苗"
	check(main.avatar_profile.commit(profile).ok,"旅人")
	check(main.first_days.commit_traveler(main.avatar_session.save).ok,"首程")
	main.first_days.begin_life()
	var economy = root.get_node("Economy")
	var bag = economy.inventory
	var f = economy.farm
	var p = main.tide_post
	var box = main.receiver
	var plot := "home_plot"
	check(f.plant(plot,"lettuce").get("event")=="planted" and p.has_mail("hello"),"播种后才收到问候")
	check(not p.has_mail("order"),"没有提前发首单")
	main.npc_service.talk("npc_mu_he")
	check(p.has_mail("order"),"真正问候后收到委托")
	for i in 3:
		check(f.water(plot).get("event")=="watered","浇水")
		main.world_clock.rest_to_morning()
		f.advance_to_day(main.world_clock.day)
		economy.daily.observe(main.world_clock.query())
		await process_frame
	check(f.harvest(plot).get("event")=="harvested" and p.has_mail("soil") and p.has_mail("gear"),"收成到缺泥和初级装备")
	check(f.available_crops().has("pumpkin") and p.has_mail("squash") and not f.available_crops().has("tomato"),"豆豆和第一茬收成教会南瓜")
	# Branch from the same harvest to exercise the physical handoff without opening any mail.
	var before_delivery := "user://tide-harvest.json"
	check(main.save_game(before_delivery,true).ok,"保留收菜分支")
	var shipping = main._zone_nodes.zone1.get_node("Models/太阳能木屋/Facilities/ShippingBox")
	for i in 16:
		var anchor: Vector3 = shipping.global_position + Vector3.BACK.rotated(Vector3.UP, TAU*i/16.0)*1.2
		var feet: Vector3 = main._berth_transfer.safe_feet(main.player,anchor,0.45,0.45)
		if not feet.is_finite(): continue
		main.player.global_position = feet
		await physics_frame
		if main.interactor.candidates().has(shipping): break
	main.cam.restore_follow(main.player)
	for i in 15: await process_frame
	check(main.interactor.candidates().has(shipping),"箱边站稳")
	main._open_spot_bubbles(shipping)
	await create_timer(0.35).timeout
	var menu = main.hud.world_actions
	check(menu.active and menu.buttons.size()==2,"箱边交互两项：" + str(menu.entries))
	for button in menu.buttons:
		if button.get_meta("action_id","") == "first_delivery":
			menu.select_index(menu.buttons.find(button))
			await tap(KEY_ENTER)
			break
	for i in 90:
		await process_frame
		if p.to_dict().delivered: break
	check(p.to_dict().delivered and not p.to_dict().read.has("order") and bag.count("vegetable")==1 and bag.count("coins")==92 and bag.count("parts")==1,"箱边交菜不用读信")
	check(f.available_crops().has("tomato"),"交菜后知道番茄种法")
	check(not p.act("deliver").ok,"两路只结一次")
	for i in 12: await process_frame
	check(main.load_game(before_delivery).ok and bag.count("vegetable")==2,"重回收菜现场")
	await process_frame
	check(not f.available_crops().has("tomato"),"切回首单前的档位时不串种法")
	var unread: int = p.unread()
	await tap(KEY_L)
	box.select_message("order")
	check(box.visible and main.input_blocked() and p.unread()==unread,"列表不读信，阻断世界")
	await tap(KEY_ENTER)
	check(p.unread()==unread-1 and bag.count("vegetable")==2,"阅读不交付")
	await tap(KEY_ENTER); await tap(KEY_ESCAPE)
	check(box.visible and bag.count("vegetable")==2,"二次确认可取消")
	await tap(KEY_ENTER); await tap(KEY_ENTER)
	check(p.to_dict().delivered and bag.count("coins")==92 and bag.count("parts")==1,"真实确认交单")
	box.select_message("gear")
	await tap(KEY_ENTER); await tap(KEY_ENTER); await tap(KEY_ENTER)
	check(p.level()==2 and main.dive.gear_query.call()==2 and bag.count("coins")==76,"真实升级")
	await tap(KEY_ESCAPE); await tap(KEY_ESCAPE)
	check(not box.visible and not main.input_blocked(),"退出还权")
	bag.add("nutrient_mud",2)
	check(not main.journey.has_plan(),"有泥不等于从海里带回过图纸")
	main.dive.catch_returned.emit([{"id":"nutrient_mud","count":1}])
	main.dive.catch_returned.emit([{"id":"nutrient_mud","count":1}])
	check(main.journey.has_plan() and p.to_dict().sequence.count("plan_salt")==1,"成功返航只留一张图")
	check(f.enrich(plot).has("blocked"),"空地不能用")
	f.plant(plot,"lettuce")
	check(f.enrich(plot).get("days")==2 and f.is_dry(plot),"少一天但不会自动浇水")
	check(f.enrich(plot).has("blocked") and bag.count("nutrient_mud")==1,"同株不重复施泥")
	var snap: Dictionary = Save.encode(main)
	var old := snap.duplicate(true); old.erase("tide_post")
	var decoded := Save.decode(JSON.stringify(old))
	check(decoded.ok and decoded.snapshot.tide_post == Post.empty(),"旧档缺收件箱：" + str(decoded.get("reason","")))
	var future := snap.duplicate(true); future.tide_post.sent.order=99
	check(not Save.decode(JSON.stringify(future)).ok,"未来信件拒绝")
	var saved: Dictionary = main.save_game(SLOT,true)
	check(saved.ok,"写档：" + str(saved.get("reason","")))
	var recorded: Dictionary = p.to_dict()
	var ordered: Array = p.rows()
	p.from_dict(Post.empty())
	check(main.load_game(SLOT).ok,"重读")
	check(p.to_dict()==recorded and p.rows()==ordered,"收件历史：" + str(p.to_dict()) + " vs " + str(recorded))
	check(not p.act("deliver").ok and p.level()==2 and bag.count("coins")==76, "重读不重复交单、升级")
	check(f.enrich(plot).has("blocked") and f.state(plot).remaining==2,"施泥不重复："+str(f.state(plot)))
	main.queue_free()
	for i in 4: await process_frame
	print("[tide-post] %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
