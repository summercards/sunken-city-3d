extends SceneTree
const Save := preload("res://src/save/save_game.gd")
const Service := preload("res://src/facilities/ranch_service.gd")
const SLOT := "user://ranch_life.json"
var main
var zone
var checks := 0
var failures := 0

func _init() -> void: run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	printerr("FAIL [ranch-life] ",why)

func run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name","")).begins_with("sea-verification/"):
		quit(2)
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.world_clock.paused = true
	for i in 8: await process_frame
	var farm = root.get_node("Economy").farm
	var bag = root.get_node("Economy").inventory
	var owner = main.ranch.service
	zone = main.get_node("World/SeaStructures/rooftop_ranch")
	var desk = zone.get_node("RepairPrompts/construction")
	var west = zone.get_node("RepairPrompts/west")
	var growth = zone.get_node("Models/RuinVegetation/Regions/west")
	var anim = zone.get_node("BuildingAnimation")
	var guards = zone.get_node("DamagedRoofSafetyGuards")
	var n: int = guards.get_child_count()
	main.journey.begin_new_journey()
	check(not west.can_interact() and not zone.play_repair("west"), "repair entry locked")
	check(not owner.command("lettuce").ok and main.ranch.card().is_empty(), "production and notebook locked")
	check(main.npc_service.talk("npc_bai_shi").ok and not west.can_interact(),"archivist does not unlock gardening")
	main.ranch.greet()
	check(main.ranch.story.visible and main.hud.dialogue.speaker_label.text.contains("小满"),"gardener introduction")
	main.ranch.story.finish()
	check(not owner.allowed(),"cancel before greeting")
	main.ranch.greet()
	for page in 6:
		await process_frame
		if not main.ranch.story.visible: break
		main.hud.dialogue.conversation_advance.emit()
	check(west.can_interact() and not main.ranch.story.visible,"finish gardener conversation")
	check(main.journey.active_task().feature == "ranch" and main.hud._notebook_snapshot().life.any(func(c):return c.id=="ranch" and c.icon=="repair"), "tutorial and notebook repair icon")
	check(not desk.can_interact() and not owner.finish("construction"), "early build rejected")
	var original := Save.encode(main)
	var old := original.duplicate(true)
	old.erase("ranch")
	old.progress.unlocked.erase("ranch")
	var legacy := Save.decode(JSON.stringify(old))
	check(legacy.ok and legacy.snapshot.progress.unlocked.has("ranch") and legacy.snapshot.ranch==Service.empty(), "previous greeting migrates")
	for id in Service.AREAS+[Service.BUILD]:
		check(zone.play_repair(id), "start "+id)
		check(main.save_registry.capture().is_empty() and not zone.play_repair(id), "no partial save "+id)
		anim.advance(anim.get_animation(id).length+0.1)
		check(owner.to_dict().completed.has(id) and not zone.play_repair(id), "commit "+id)
		if id=="west":
			check(main.journey.task_done("ranch") and not growth.visible, "first clip finishes tutorial")
			var partial := Save.encode(main)
			var point: Vector3 = zone.to_global(Vector3(-9.675,62.60-zone.get_meta("lowered_m"),3.435))
			partial.game.merge({"zone":"rooftop_ranch","landing":"main","mode":0,"player":[point.x,point.y,point.z],"boat":[]},true)
			check(Save.restore(main,original).ok and growth.visible and west.can_interact(), "restore ruined")
			await physics_frame
			check(guards.get_child_count()==n, "guards restored")
			check(zone.supports_saved(point,["west"]) and not zone.supports_saved(point,["east"]), "candidate tile support")
			var applied := Save.restore(main,partial)
			check(applied.ok and not growth.visible and main.player.global_position.distance_to(point)<0.05,"restore partial on repaired paving "+str(applied))
	check(owner.built() and desk.can_interact() and desk.verb=="经营","desk now opens")
	check(main.hud._notebook_snapshot().overview.any(func(c):return c.id=="ranch" and c.icon=="conservatory" and c.subtitle.contains("开工")), "notebook pre-trip supplies")
	check(owner.query().recipes.map(func(row): return row.id)==["lettuce","compost"] and owner.query().water,"初见只留生菜种或用鱼制肥")
	bag.set_count("tomato",1)
	check(not owner.command("tomato").ok and bag.count("tomato")==1 and owner.query().water,"捡到番茄也不能跳过种植教学")
	# 两份旅程分别只学了浇水和出货。两种目录同样有三项，中间的种子不同。
	var fresh: Dictionary = main.journey.to_dict()
	main.journey.tended("home_plot")
	var panel = main.ranch.panel
	panel.open(owner.query,owner.command)
	check(panel._tiles.size()==3 and panel._tiles[1].get_meta("recipe")=="flower_blue","初次浇水可见蓝星花")
	panel._focus_choice(panel._tiles[1])
	main.journey.from_dict(fresh)
	main.journey.sold_crops({"income":6})
	panel._process(1.0)
	check(panel._tiles.size()==3 and panel._tiles[1].get_meta("recipe")=="tomato"
		and panel._tiles[1].get_child(0).kind=="tomato" and panel._tiles[1].tooltip_text.contains("番茄"),"同数量换种时同步图标和名称")
	check(panel._tiles.any(func(tile): return tile.has_focus() and tile.get_meta("recipe")==panel._selected),"旧选择消失后焦点留在有效配方")
	panel._tiles[1].pressed.emit()
	check(panel._action=="tomato" and panel._submit.has_focus(),"重建的按钮和开工命令一致")
	panel.close()
	main.journey.tended("home_plot")
	main.journey.gathered("home_plot",{"vegetable":2})
	main.journey.unlock_for_npc("npc_mu_he")
	main.journey.unlock_for_npc("npc_hua_yi")
	check(owner.query().recipes.size()==6 and not owner.command("flower_coral").ok,"第一朵花开放前仍未学会珊瑚花")
	main.journey.gathered("home_plot",{"flower_blue":2})
	check(owner.query().recipes.size()==7 and owner.query().water,"学完六种留种方法与风车制肥")
	bag.set_count("vegetable",0)
	check(not owner.command("lettuce").ok and owner.query().water, "no cost no work")
	bag.set_count("vegetable",2)
	bag.set_count("fish",3)
	var before: int = bag.count("lettuce_seed")
	var calls := []
	var reenter := func(id, _amount):
		if id=="vegetable":
			calls.append(owner.command("compost").ok or not main.save_registry.capture().is_empty())
	bag.changed.connect(reenter)
	check(owner.command("lettuce").ok and bag.count("vegetable")==1 and calls==[false],"atomic pay, reentry guard")
	bag.changed.disconnect(reenter)
	check(not owner.command("compost").ok and not owner.command("claim").ok and not owner.query().water,"not today")
	var saved := Save.write(SLOT,main)
	check(saved.ok, "write "+str(saved.get("reason","")))
	check(Save.restore(main,original).ok and not owner.built() and not desk.can_interact(),"clear built")
	var restored := Save.read(SLOT,main.save_registry)
	if restored.ok:
		check(Save.restore(main,restored.snapshot).ok and owner.built() and desk.can_interact(),"restore built")
	else:
		check(false, str(restored))
	check(owner.query().batch=="lettuce" and not owner.command("claim").ok,"pending persists")
	var corrupt := Save.encode(main)
	for patch in [{"completed":["west","west"]},{"completed":["construction"]},{"started":99999},{"batch":"fish"},{"started":0},{"batch":""},{"version":2},{"completed":[]}]:
		var bad := corrupt.duplicate(true)
		bad.ranch.merge(patch,true)
		check(not Save.restore(main,bad).ok and owner.to_dict()==corrupt.ranch, "reject "+str(patch))
	main.world_clock.wake_to_morning()
	check(main.ranch.card().subtitle.contains("可领取"), "ready in notebook")
	check(owner.query().water and not owner.command("tomato").ok,"pending blocks next batch")
	var inventory := bag.to_dict() as Dictionary
	bag.from_dict({"capacity":1,"counts":{"wood":1}})
	check(not owner.command("claim").ok and owner.query().batch=="lettuce","full bag holds entire batch")
	bag.from_dict(inventory)
	main.world_clock.wake_to_morning()
	check(owner.command("claim").ok and bag.count("lettuce_seed")==before+2 and not owner.command("claim").ok, "late, exactly once")
	var mud: int = bag.count("nutrient_mud")
	check(owner.command("compost").ok and bag.count("fish")==0,"same day mill")
	main.world_clock.wake_to_morning()
	check(owner.command("claim").ok and bag.count("nutrient_mud")==mud+1,"compost")
	check(farm.plant("home_plot","lettuce").get("event")=="planted" and farm.can_enrich("home_plot"),"sow")
	var left: int = farm.state("home_plot").remaining
	farm.enrich("home_plot")
	check(farm.state("home_plot").remaining==left-1 and bag.count("nutrient_mud")==mud and not farm.can_enrich("home_plot"),"fertilize once")
	for crop in Service.CROPS:
		var definition: Dictionary = farm.crop_def(crop)
		bag.set_count(definition.produce,1)
		var count: int = bag.count(definition.seed)
		check(owner.command(crop).ok and bag.count(definition.produce)==0, "plant material "+crop)
		main.world_clock.wake_to_morning()
		check(owner.command("claim").ok and bag.count(definition.seed)==count+2, "seed return "+crop)
	check(Save.restore(main,original).ok and not desk.can_interact() and growth.visible,"return to ruins")
	main.journey.begin_new_journey()
	main.journey.grant_all()
	check(west.can_interact() and not owner.built(), "test unlock never grants repairs")
	print("[ranch-life] %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
