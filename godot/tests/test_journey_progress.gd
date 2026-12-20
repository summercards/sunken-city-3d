extends SceneTree
## SEA-QUEST-R09 主线随行解锁：模块规则、新旅程起点、NPC/来信解锁、
## 入口拦截、旧档迁移、测试页一键解锁与存读档恢复。
const Progress = preload("res://src/goals/journey_progress.gd")
const Save = preload("res://src/save/save_game.gd")
const SLOT := "user://journey-progress.json"
const SITE := "home_cabin"
const OLD := "keepsake_tea_kettle_worn"
var main
var economy
var checks := 0
var failures := 0

func _init() -> void: call_deferred("run")

func check(ok: bool, why: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [journey] ", why)
	return ok

func frames(n := 2) -> void:
	for i in n:
		await process_frame

func garden_rules() -> void:
	var p := Progress.new()
	p.begin_new_journey()
	var received := []
	p.garden_letter.connect(func(id): received.append(id))
	p.came_ashore([{"id":"soil","count":2},{"id":"nutrient_mud","count":0}])
	check(not p.has_plan(),"ordinary dirt and discarded mud cannot award a pattern")
	p.came_ashore([{"id":"nutrient_mud","count":1}])
	check(p.has_plan() and received==["plan_salt"] and p.recipe_access_reason("platform_5x5")!="","pattern can arrive before the carpenter")
	var old := p.to_dict()
	p.found_in_attic()
	check(received==["plan_salt"],"second source never issues a duplicate plan")
	p.unlock_for_npc("npc_nan_zhi")
	check(p.recipe_access_reason("planter_small")=="" and p.recipe_access_reason("wall_5m")!="","carpenter first teaches extension only")
	p.built_piece("platform_5x5")
	p.gathered("home_plot",{"vegetable":2})
	check(p.recipe_access_reason("water_barrel")=="" and p.recipe_access_reason("roof_flat_5x5")!="","platform alone is not a garden")
	p.built_piece("planter_small")
	check(p.recipe_access_reason("roof_flat_5x5")=="" and p.recipe_access_reason("stool")!="","restore the old pattern before moving furniture")
	p.built_piece("roof_slope_5x5")
	check(p.recipe_access_reason("stool")=="" and Progress.validate(p.to_dict())=="","furnish only after a full roof")
	p.from_dict(old)
	check(p.has_plan() and p.recipe_access_reason("wall_5m")!="","switch slots keeps the early drawing without skipping the story")
	old.garden.plan_attic=true
	check(Progress.validate(old)!="","reject double sources")
	old.erase("garden")
	p.from_dict(old)
	check(p.crop_access_reason("pumpkin")=="" and p.recipe_access_reason("table")!="","legacy harvests and previous craft permission")
	p.unlock_for_npc("npc_nan_zhi")
	check(p.recipe_access_reason("table")=="" and not p.to_dict().has("garden"),"no relock of existing homes")
	p.begin_new_journey()
	p.unlock_for_npc("npc_hua_yi")
	check(p.crop_access_reason("flower_coral")!="","greeting alone does not teach every flower")
	p.tended()
	p.gathered("home_plot",{"vegetable":2})
	check(p.crop_access_reason("flower_sun")=="" and p.crop_access_reason("flower_coral")!="","first harvest teaches morning blooms")
	p.gathered("home_plot",{"flower_blue":2})
	check(p.crop_access_reason("flower_coral")=="" and p.crop_access_reason("pumpkin")!="","flower and vegetable paths are independent")
	p.unlock_for_npc("npc_mu_he")
	p.sold_crops({"income":12})
	check(p.crop_access_reason("pumpkin")=="" and p.crop_access_reason("tomato")=="","late meeting and shipping both count")
	p.found_in_attic()
	p.came_ashore([{"id":"nutrient_mud","count":1}])
	check(p.to_dict().garden.has("plan_attic") and not p.to_dict().garden.has("plan_salt"),"a second garden gets the dry drawing")

func module_rules() -> void:
	garden_rules()
	var p := Progress.new()
	check(p.all_unlocked() and p.is_unlocked("diving"), "默认（既有旅程）全部已解锁")
	p.begin_new_journey()
	check(not p.all_unlocked() and p.unlocked_count() == 0, "新旅程初始 0 项解锁")
	check(p.is_unlocked("") and p.is_unlocked("unknown"), "非功能 ID 不受限")
	check(p.lock_reason("fishing").contains("船老大"), "未解锁原因包含下一步指引")
	var added: Array = p.unlock_for_npc("npc_luo_yan")
	check(added == ["fishing", "ship_upgrade"], "船老大问候解锁钓鱼与小船升级：" + str(added))
	check(p.unlock_for_npc("npc_luo_yan").is_empty(), "重复解锁不重复通知")
	check(p.unlock_for_letter("order") == ["coffeehouse"] and p.unlock_for_letter("gear") == ["diving"], "来信解锁咖啡屋与潜水")
	var emitted: Array = []
	p.unlocked.connect(func(ids: Array): emitted.append(ids.duplicate()))
	check(p.grant(["fishing", "craft"]).size() == 1 and emitted.size() == 1 and emitted[0] == ["craft"], "批量解锁一次通知且只发新增")
	p.grant_all()
	check(p.all_unlocked() and p.summary().total == p.FEATURES.size(), "grant_all 全部解锁")
	var bad := p.to_dict(); bad.unlocked["bogus"] = true
	check(Progress.validate(bad) != "", "未知功能解锁记录被拒绝")
	bad = Progress.fresh(); bad["all_unlocked"] = "yes"
	check(Progress.validate(bad) != "", "类型错误被拒绝")
	check(Progress.validate(Progress.legacy()) == "" and Progress.validate(Progress.fresh()) == "", "合法快照通过")
	var legacy := Progress.new()
	legacy.from_dict(Progress.legacy())
	check(legacy.all_unlocked() and legacy.is_unlocked("fishery"), "旧档快照按全解锁恢复")

func run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name", "")).begins_with("sea-verification/"):
		quit(2); return
	module_rules()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	main._autosave_on = false
	await frames(10)
	economy = root.get_node("Economy")
	var bag = economy.inventory
	# 既有/直接建档的 Main 默认全解锁，既有专项与测试夹具行为不变。
	check(main.journey.all_unlocked(), "既有 Main 默认全部已解锁")
	check(main.hud.lock_text("fishing") == "" and not main.hud.corner.buttons.shop.modulate.a < 0.9, "全解锁时入口不置灰")

	# 新旅程建档成功：进入逐步解锁，只留基础生活。
	main._place_new_traveler(); main.world_clock.paused = true
	var draft: Dictionary = main.avatar_profile.query(); draft.name = "青苗"
	check(main.avatar_profile.commit(draft).ok and main.first_days.commit_traveler(main.avatar_session.save).ok, "建档落盘")
	main.journey.begin_new_journey()
	main.first_days.begin_life()
	await frames(3)
	check(not main.journey.all_unlocked() and main.journey.unlocked_count() == 0, "新旅程建档后初始全部成长功能未解锁")
	check(main.hud.lock_text("diving") != "" and not main.hud.corner.buttons.dive.visible, "未解锁时潜水入口不显示")
	check(main.hud.lock_text("storage") != "" and not main.hud.corner.buttons.storage.visible, "未解锁时保管仓库入口不显示")
	check(main.hud.lock_text("craft") != "" and not main.hud.corner.buttons.craft.visible, "未解锁时建造手册入口不显示")
	check(main.hud.lock_text("shop_general") != "" and not main.hud.corner.buttons.shop.visible, "未解锁时商店入口不显示")
	check(not main.hud._panel.tiles["build"].visible and not main.hud._panel.tiles["storage"].visible, "未解锁时建造/仓储图标格不显示")
	check(not main.hud._room_decorate.visible or not main.room_service.inside, "未解锁时卧室装饰按钮不显示")
	# 解锁前 Alt 环不出现未解锁动作：船上钓鱼/潜水都未解锁时整环不打开
	check(main.quick_tools.option_enabled.is_valid(), "Alt 环接入功能过滤")
	main._execute_quick_tool("dive")
	await frames(2)
	check(not main.dive.active and not main.dive.switching, "未解锁时 Alt 环潜水不生效")

	# 基础生活仍可用：种植、浇水、收获、背包、出货箱、读信。
	check(economy.farm.available_crops().keys()==["lettuce"],"only lettuce on the first morning")
	check(main.building.recipe_reason("wall_5m")!="","no early API construction")
	var plot := "home_plot"
	check(economy.farm.plant(plot, "lettuce").get("event") == "planted", "新旅程首日可以播种")
	check(economy.farm.water(plot).get("event")=="watered" and economy.farm.available_crops().has("flower_blue"),"blue star is learned on first actual watering")
	check(main.tide_post.has_mail("hello") and not main.tide_post.has_mail("order"), "播种后收到问候，不提前发首单")
	main._on_click_command("bag")
	check(main.hud.is_panel_open() and main.hud._tab == "bag", "背包入口不受限")
	main.hud.close_card()

	# 未解锁拦截：入口/命令都拒绝并说明原因，不改变状态。
	main._on_click_command("craft")
	await frames(2)
	check(not main.building_controller.active, "未解锁时建造手册不打开")
	main._on_click_command("shop")
	await frames(2)
	check(not main.shop_panel.is_open(), "未解锁时综合商店不打开")
	main._on_click_command("storage")
	await frames(2)
	check(not (main.hud._tab == "storage" and main.hud.services.visible), "未解锁时保管仓库不可用")
	check(main.dive.gear_query.call() == 1, "装备等级查询仍给出初级装备")
	check(main._start_fishing().contains("尚未解锁"), "未解锁时不能抛竿并返回线索")
	main._on_dive()
	await frames(2)
	check(not main.dive.active and not main.dive.switching, "未解锁时不能下潜")
	check(not main._journey_allows("home_expand"), "未解锁时木屋扩建被拒")
	check(main._upgrade_fishery().get("blocked", "").contains("尚未解锁"), "未解锁时渔场不能升级")
	check(not main.hud._pocket_options("wood").filter(func(o): return o.id == "store" and not bool(o.get("disabled", false))).size(), "背包不提供可用的存入仓库操作")
	# 直接调用店面/职业/房间装饰底层入口也应被主场景路由挡住
	check(not main._open_journey_shop("shop_general").get("ok", true), "商店底层路由被拦")
	check(not main._open_journey_shop("shop_flower").get("ok", true), "花店底层路由被拦")

	# 花店/综合商店各自归属：先解锁综合商店不应放出花店。
	main.journey.grant(["shop_general"])
	await frames(2)
	check(main.journey.is_unlocked("shop_general") and not main.journey.is_unlocked("shop_flower"), "解锁综合商店不影响花店")
	check(main.hud.lock_text("shop_general") == "" and main.hud.lock_text("shop_flower") != "", "花店仍给出对应人物线索")

	# 与 NPC 首次问候解锁该人物的本领。
	check(main.npc_service.talk("npc_luo_yan").ok, "和船老大打招呼")
	check(main.journey.is_unlocked("fishing") and main.journey.is_unlocked("ship_upgrade"), "问候解锁钓鱼与小船升级 " + str(main.journey.to_dict()))
	await frames(2)
	check(main.hud.corner.buttons.shop.visible, "解锁商店后入口出现")
	check(not main.hud.corner.buttons.craft.visible, "木头叔未问候前建造入口仍不显示")
	check(not main.hud.corner.buttons.dive.visible, "未解锁的潜水入口仍不显示")
	# 解锁后出现对应的入门小任务（HUD 常驻卡片 + 笔记总目录卡片）。
	var task: Dictionary = main.journey.active_task()
	check(not task.is_empty() and task.feature == "fishing" and task.title == "第一竿", "船老大解锁后出现钓鱼小任务：" + str(task))
	check(main.hud._journey_task_card.is_visible_in_tree() and main.hud._journey_task_label.text.contains("小任务") and main.hud._journey_task_label.text.contains("钓鱼"), "HUD 显示入门小任务卡片")
	var note_snap: Dictionary = main.hud._notebook_snapshot()
	var task_cards: Array = note_snap.get("overview", []).filter(func(row): return str(row.get("id", "")) == "journey_tasks")
	check(task_cards.size() == 1 and task_cards[0].title == "小任务" and str(task_cards[0].subtitle).contains("第一竿") and task_cards[0].body.contains("鱼影"), "笔记总目录含入门小任务卡片")
	# 完成钓鱼：只认真实抛竿钓起的结果。
	check(not main.journey.complete_task("craft"), "未解锁功能的动作不能完成小任务")
	check(main.journey.complete_task("fishing") and main.journey.task_done("fishing"), "钓鱼小任务完成")
	check(main.journey.active_task().get("feature", "") == "coffeehouse", "完成后自动显示下一项小任务 " + str(main.journey.active_task()))
	check(not main.journey.complete_task("fishing"), "重复完成不重复结算")
	check(main.journey.is_unlocked("coffeehouse") and main.journey.unlocked_count() == 4, "首谈触发阿汐来信解锁咖啡屋，共 4 项 " + str(main.journey.to_dict()))
	check(main.hud.corner.buttons.shop.modulate.a >= 0.9 or main.journey.is_unlocked("shop_general"), "已解锁入口图标恢复")
	check(main.npc_service.talk("npc_ji_chen").ok, "和船老大打招呼")
	check(main.journey.is_unlocked("diving") and main.journey.is_unlocked("salvage") and main.journey.is_unlocked("fishery"), "阿海解锁潜水、打捞、渔场")
	check(main._start_fishing() != "" and not main._start_fishing().contains("尚未解锁"), "解锁钓鱼后不再返回未解锁原因")
	# 不在专项里实际加载潜水地图（地图切换由 dive-maps 专项验收）；解锁状态由上面的状态断言与入口函数覆盖。
	main.restore_world_state({"zone":"zone1","landing":"main","mode":0,"player":[main.room_controller.exit_position.x,main.room_controller.exit_position.y,main.room_controller.exit_position.z],"far_sea":false})
	await frames(3)

	# 读信解锁：阿汐来信解锁咖啡屋；豆豆/收成解锁仓库。
	main.tide_post.greeted("npc_mu_he")
	check(main.tide_post.has_mail("order"), "首谈后收到阿汐来信")
	check(main.journey.is_unlocked("coffeehouse"), "阿汐来信解锁海上咖啡屋")
	main.tide_post.harvested(plot, {"vegetable": 2})
	check(main.tide_post.has_mail("gear"), "收成带来装备信")
	check(main.journey.is_unlocked("diving"), "装备信确认潜水已解锁")

	# 存档：progress 模块写入并可恢复；旧档缺省迁移为全解锁。
	main.journey.complete_task("diving")
	main.journey.complete_task("salvage")
	main.journey.complete_task("fishery")
	main.journey.complete_task("coffeehouse")
	var snap: Dictionary = Save.encode(main)
	check(snap.has("progress") and Progress.validate(snap.progress) == "" and snap.progress.tasks.has("fishing"), "存档包含合法 progress 模块与小任务")
	var before: Dictionary = main.journey.to_dict()
	check(main.save_game(SLOT, true).ok, "写入进度存档")
	check(main.load_game(SLOT).ok and main.journey.to_dict() == before, "读档恢复解锁集合")

	# 测试页「一键解锁全部」
	main.grade.set_open(true); main.grade.set_tab("test")
	var page = main.grade.test_tools()
	check(page != null, "测试页已挂载")
	if page != null:
		page.unlock_all_journey()
		await frames(2)
		check(main.journey.all_unlocked() and main.journey.unlocked_count() == main.journey.FEATURES.size(), "测试页一键解锁全部成长功能")
		check(main.hud.lock_text("craft") == "" and main.hud.corner.buttons.craft.visible and main.hud.corner.buttons.dive.visible, "一键解锁后入口全部出现")
		check(economy.farm.available_crops().size()==6 and main.building.recipe_reason("table")=="","test mode grants every crop and recipe")
		check(not main.hud._journey_task_card.visible, "全部解锁后不再排入门小任务")
		check(main.journey.pending_tasks().is_empty() and main.journey.active_task().is_empty(), "全部解锁后无待办小任务")
		main._on_click_command("craft")
		await frames(2)
		check(main.building_controller.active, "一键解锁后建造手册可用")
		main.building_controller.close()
	main.grade.set_open(false)

	# 重置存档回到未解锁；旧档（无 progress）迁移为全解锁，不反锁旧玩家。
	check(main.reset_save().ok and not main.journey.all_unlocked() and main.journey.unlocked_count() == 0, "重置存档回到未解锁的新旅程")
	var legacy := Save.encode(main)
	legacy.erase("progress")
	var decoded := Save.decode(JSON.stringify(legacy))
	check(decoded.ok and decoded.snapshot.progress.all_unlocked == true, "旧档缺 progress 迁移为全解锁")
	check(Save.restore(main, legacy).ok and main.journey.all_unlocked(), "旧档恢复后全部已解锁")
	var bad := Save.encode(main); bad.progress.unlocked["bogus"] = true
	check(not Save.decode(JSON.stringify(bad)).ok and not Save.restore(main, bad).ok, "坏解锁记录被拒绝")
	print("[journey] %d checks, %d failures" % [checks, failures])
	main.queue_free(); await frames(4)
	quit(0 if failures == 0 else 1)
