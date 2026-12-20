extends SceneTree
## SEA-RANCH-R12/R13/R16. Run a whole season on Main. Travel and nights are
## abbreviated. Nothing is added to the pantry after preparing the fixture.
const Save := preload("res://src/save/save_game.gd")
const STARTERS := ["lettuce","lettuce","flower_blue","tomato","pumpkin"]
const START := {2:"compost",3:"compost",4:"lettuce",6:"lettuce",8:"tomato",10:"tomato",
	12:"lettuce",14:"lettuce",19:"lettuce",21:"lettuce"}
const CLAIM := [3,4,5,7,9,11,13,19,20,22]
const SEND := [2,3,5,9,15]
const GROWN := [3,5,9,15,23]
const SLOT := "user://grove-season.json"
var main
var ranch
var farm
var bag
var desk: Node3D
var checks := 0
var failures := 0
var harvest := {}
var first_day: Dictionary

func _init() -> void:
	run.call_deferred()

func check(value: bool, why: String) -> bool:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL [grove-season] day %s %s" % [main.world_clock.day,why])
	return value

func run() -> void:
	var user := str(ProjectSettings.get_setting("application/config/custom_user_dir_name",""))
	if not user.begins_with("sea-verification/") or not user.ends_with("/grove-season"):
		quit(2)
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main._autosave_on = false
	main.world_clock.paused = true
	main.weather_service.paused = true
	main.weather_service.set_weather("clear")
	main.set_process(false)
	main.set_physics_process(false)
	var economy := root.get_node("Economy")
	economy.set_process(false)
	for i in 4: await physics_frame
	ranch = main.ranch.service
	desk = main.get_node("World/SeaStructures/rooftop_ranch/RepairPrompts/construction")
	farm = economy.farm
	bag = economy.inventory
	main.journey.begin_new_journey()
	for npc in ["npc_nan_zhi","npc_xiaoman","npc_ji_chen","npc_mu_he"]:
		main.journey.unlock_for_npc(npc)
	# This established garden has already watered, harvested and sold a first crop.
	main.journey.tended("home_plot")
	main.journey.gathered("home_plot",{"vegetable":2})
	main.journey.sold_crops({"income":6})
	check(not main.journey.all_unlocked() and STARTERS.all(func(id): return farm.available_crops().has(id))
		and not farm.available_crops().has("flower_coral"),"沿用前一季的种法，保留未学会的花种")
	bag.clear()
	# Keep the upfront cost of the optional fishery separate from tree costs.
	economy.warehouse.set_count("wood",100)
	economy.warehouse.set_count("fish",50)
	check(main._upgrade_fishery().get("event")=="fishery_unlocked","upgrade home supply")
	check(economy.warehouse.count("wood")==0 and economy.warehouse.count("fish")==0,"upgrade paid")
	check(bag.add_all({"wood":10,"rope":2,"soil":1,"sea_worm":3,"lettuce_seed":2,
		"tomato_seed":1,"pumpkin_seed":1,"flower_seed_blue":1}),"starter inventory")
	repair()
	first_day = Save.encode(main)
	for day in range(1,24):
		if day>1:
			main.world_clock.wake_to_morning()
			main._wake_at_home()
		check(main.world_clock.day==day,"calendar advanced one day")
		if day==2:
			var result: Dictionary = economy.fishery.harvest()
			check(result.get("fish",0)>=6 and bag.count("fish")==result.get("fish",0),"catch for two compost batches")
			print("[grove-season] fish caught ",bag.count("fish"))
		tend(day)
		if day in SEND:
			check(main._land_reach_reason(desk)!="" and ranch.send_parcel(SEND.find(day)+1).ok,"deliver from home")
		if day in GROWN:
			check(ranch.grove_stage()==GROWN.find(day)+1,"grows on its own")
		if day in START or day in CLAIM:
			await visit()
			work(day)
		if day in [15,16,17,18]:
			check(main._land_reach_reason(desk)!="" and ranch.query().batch=="lettuce" and ranch.grove().batches==7,
				"four days away leave a single pending batch")
		if day in [5,17,22]: reload_season()
		print("[grove-season] day %d stage %d claims %d pending '%s' bag %s" % [
			day,ranch.grove_stage(),ranch.grove().batches,ranch.query().batch,bag.all()])
		if failures: break
	check(harvest=={"vegetable":8,"flower_blue":2,"tomato":6,"pumpkin":3},"all harvests accounted for "+str(harvest))
	check(ranch.grove_stage()==5 and ranch.grove().batches==10 and ranch.grove().since==23,"four days away fit the earliest final date")
	for item in ["wood","rope","soil","sea_worm","flower_blue"]:
		check(bag.count(item)==0,"no extra "+item)
	check(bag.count("pumpkin")==3 and bag.count("tomato")==2 and bag.count("nutrient_mud")==2 and bag.count("vegetable")==2 and bag.count("lettuce_seed")==10 and bag.count("tomato_seed")==4,"surplus for the next season")
	print("[grove-season] %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)

func repair() -> void:
	var zone = main.get_node("World/SeaStructures/rooftop_ranch")
	var animation := zone.get_node("BuildingAnimation") as AnimationPlayer
	for part in ranch.AREAS+[ranch.BUILD]:
		if not check(zone.play_repair(part),"repair "+part): return
		animation.advance(animation.get_animation(part).length+.1)
		if main.ranch.story.visible: main.ranch.story.finish()
	check(ranch.built() and ranch.soil_state()==1,"roof finished before sprout")

func tend(day: int) -> void:
	for i in 6:
		var plot := "dynamic/built_%d" % (i+1)
		if farm.phase(plot)=="ready":
			var result: Dictionary = farm.harvest(plot)
			if not check(result.get("event")=="harvested","harvest "+plot+" "+str(result)): return
			for item in result.reward:
				harvest[item] = harvest.get(item,0)+result.reward[item]
		if day==1 and i<STARTERS.size():
			check(farm.plant(plot,STARTERS[i]).get("event")=="planted","plant "+plot)
		# The first greenhouse collection on day 5 supplies these two beds.
		if day==6 and i in [0,5]:
			check(farm.plant(plot,"lettuce").get("event")=="planted","replant greenhouse seed "+plot)
		if farm.is_dry(plot):
			if farm.watering_can==0: farm.refill()
			check(farm.water(plot).get("event")=="watered","water "+plot)

func visit() -> void:
	var p := desk.global_position
	main.restore_world_state({"mode":0,"zone":"rooftop_ranch","landing":"main","boat":[],"player":[p.x,p.y,p.z]})
	await physics_frame
	await physics_frame
	check(main._land_reach_reason(desk)=="","visit workbench")

func work(day: int) -> void:
	if day in CLAIM:
		var before: int = ranch.grove().batches
		check(ranch.command("claim").ok and ranch.grove().batches==before+int(ranch.grove_stage()>0),"claim one")
		check(not ranch.command("claim").ok,"no duplicate claim")
	if day in START:
		var result: Dictionary = ranch.command(START[day])
		check(result.ok,"start "+str(result))
		check(not ranch.command(START[day]).ok,"single daily supply")

func reload_season() -> void:
	var before: Dictionary = ranch.to_dict()
	var inventory: Dictionary = bag.to_dict()
	var plots: Dictionary = farm.to_dict().plots
	var write := Save.write(SLOT,main)
	if not check(write.ok,"disk save "+str(write.get("reason",""))): return
	var read := Save.read(SLOT,main.save_registry)
	if not check(read.ok,"disk read "+str(read.get("reason",""))): return
	check(Save.restore(main,first_day).ok and ranch.soil_state()==1 and ranch.grove_stage()==0,"switch to day one")
	var loaded := Save.restore(main,read.snapshot)
	if not check(loaded.ok,"restore "+str(loaded.get("reason",""))): return
	# JSON maps integral save numbers to floats. Compare values on the same side of serialization.
	check(JSON.parse_string(JSON.stringify(ranch.to_dict()))==JSON.parse_string(JSON.stringify(before))
		and bag.to_dict()==inventory,"no duplicate claim or payment")
	for i in 6:
		var plot := "dynamic/built_%d" % (i+1)
		check(farm.state(plot)==plots[plot],"preserve crop and water "+plot)
	check(main.ranch.garden.stage==ranch.grove_stage() and not main.ranch.story.visible,"restore appearance without playback")
