extends SceneTree
const Rules = preload("res://src/npc/season_festivals.gd")
const Save = preload("res://src/save/save_game.gd")
const Clock = preload("res://src/time/world_clock.gd")
var main
var host
var checks := 0
var failures := 0

func _init() -> void: run.call_deferred()
func check(ok: bool, label: String) -> bool:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL [seasons] ",label)
	return ok

func set_date(day:int,hour:float) -> void:
	main.world_clock.day=day
	main.world_clock.seconds=hour*3600
	main.world_clock.changed.emit(main.world_clock.query())

func key(code:Key) -> void:
	for pressed in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=pressed
		root.push_input(e,true)
	await process_frame

func visit(card_id:="festival") -> void:
	var book=main.hud.notebook
	main.hud.open_tab("notes")
	book.show_category("life")
	var i:int=book.entries.find_custom(func(row):return row.id==card_id)
	if not check(i>=0 and i<6,"first life page "+card_id):return
	book.select_card(i)
	await process_frame
	if not check(book.action_button.visible,"visit button"):return
	book.action_button.pressed.emit()
	await process_frame

func advance() -> void:
	if main.hud.dialogue.line_label.visible_characters>=0: await key(KEY_SPACE)
	await key(KEY_ENTER)

func choose(index:int, keyboard:=false) -> bool:
	var dialogue=main.hud.dialogue
	if dialogue.line_label.visible_characters>=0: await key(KEY_SPACE)
	if not check(dialogue.choice_panel.visible and dialogue.choice_buttons.size()==2,"two choices on %s [%s]" % [dialogue.line_label.text,main.ranch.story._runner.state().get("phase","")]): return false
	if keyboard:
		if index==1: await key(KEY_DOWN)
		await key(KEY_ENTER)
	else:
		dialogue.choice_buttons[index].pressed.emit()
		await process_frame
	return true

func check_setup(season:String, step:int) -> void:
	var date:=Rules.calendar(main.world_clock.query())
	check(date.setup_step==step and not date.festival_active,"preparation calendar "+season)
	check(host.feast.visible and host.feast.present_count()==2,"set the table "+season)
	check(host.feast._season==season and host.feast._setup_step==step,"progressive scenery "+season)
	var crew: Array=Rules.PREPARATIONS[season][date.prep_index]
	for actor in host.feast._guests:
		check(actor.is_visible_in_tree()==(actor.display_name in [crew[1],crew[3]]),"the two speakers are here")
	var card:Dictionary=host.invitation()
	check(card.id=="festival" and card.action=="festival" and card.button=="去看看","preview invitation "+season)

func visit_setup(season:String, step:int, night_answer:=-1) -> void:
	check_setup(season,step)
	var before:Dictionary=host.events.to_dict()
	var cam:=root.get_camera_3d()
	await visit()
	if not check(host.visiting() and root.get_camera_3d()!=cam,"preview from notebook"): return
	await advance()
	check(host.visiting(),"two preparation pages")
	if night_answer>=0:
		check(host.shoal.visible,"summer lights during preparation")
		if not await choose(night_answer,night_answer==1): return
		check(host.visiting(),"summer preview answer")
	await advance()
	check(not host.visiting() and root.get_camera_3d()==cam,"preview camera returned")
	check(host.events.to_dict()==before,"preview never counts as attendance")

func spring_crafts(dumpling:int, lantern:int) -> bool:
	if not await choose(dumpling): return false
	check(host.feast._dumpling==dumpling and host.feast._lantern==-1,"dumpling before lantern")
	await advance()
	if not await choose(lantern,true): return false
	check(host.feast._lantern==lantern and host.feast._dumpling==dumpling,"paper lantern and dish together")
	check(host.events.memory("spring").is_empty(),"crafts not saved before the wish")
	await advance()
	return true

func spring_riddles() -> void:
	var history:Dictionary=host.events.to_dict()
	var questions:={}
	for day in [1,2,3]:
		set_date(day,19.0)
		check(host.invitation().button=="猜个灯谜","riddle invitation")
		await visit()
		var question:String=main.hud.dialogue.line_label.text
		check(not question.is_empty() and not questions.has(question),"a new riddle each evening")
		questions[question]=true
		if not await choose(day%2,day==2): return
		check(host.visiting() and main.hud.dialogue.line_label.text!=question,"riddle response")
		for n in [1,2]:
			await advance()
			check_role(n)
		await advance()
		check(not host.visiting() and host.events.to_dict()==history,"riddles keep the family memory")
		check(host.feast._dumpling==1 and host.feast._lantern==0 and host.feast._choice==0,"scenery stays through New Year")

func check_role(index:int) -> void:
	var beat:=Rules.supper(main.world_clock.query())
	var part:Array=beat.cast[index]
	var actor=host.feast._focus
	if not check(actor!=null and actor.display_name==part[0],"speaker framed "+part[0]):return
	check(actor.action_playback().get("id","")=="feast_"+part[1],"character gesture "+part[1])
	check(host._closeup and not host._water,"stay with the neighbours")
	if index<2 or main.world_clock.query().season=="spring":
		var line:String=part[2].format({"snowman":"小白船","seed":"南瓜籽"})
		check(main.hud.dialogue.line_label.text==line,"actor line "+part[0])

func check_roster(season:String, day:int) -> void:
	var people:Dictionary={}
	var names:Dictionary={}
	for actor in host.feast._guests:names[actor.display_name]=actor.npc_id
	for n in 3:
		var date:=Clock.calendar_date(day+n)
		var beat:=Rules.supper(date)
		for role in beat.cast:
			check(names.has(role[0]) and not people.has(role[0]),"one job per resident "+role[0]+" "+season)
			people[role[0]]=true
			check(role[1] in host.feast.MOTIONS,"known gesture")
		if season=="spring":
			check(beat.cast[0][0]==Rules.RIDDLES[n][0],"riddle matches the character")
		else:
			for speaker in beat.hints:
				var id:String="gardener" if speaker=="小满" else names[speaker]
				check(Rules.greeting(id,day+n)==beat.hints[speaker],"daytime cue "+speaker)
	check(people.size()==9,"all nine neighbours get a turn "+season)

func evenings(day:int) -> void:
	var history:Dictionary=host.events.to_dict()
	var cam:=root.get_camera_3d()
	for n in 3:
		set_date(day+n,20.)
		var beat:=Rules.supper(main.world_clock.query())
		check(host.invitation().subtitle==beat.title,"notebook shows tonight's story")
		var replay:=Rules.new()
		var date:=Rules.calendar(main.world_clock.query())
		if date.season in ["autumn","winter"] and n==(1 if date.season=="autumn" else 0):
			check(replay.finish(date,date.day,1 if date.season=="autumn" else 0),"alternate dinner")
			var other:String=replay.pages(date)[1].text
			check(other.contains("蓝星花种" if date.season=="autumn" else "不化"),"alternate seed and snowman")
		var occupied:Dictionary={}
		for actor in host.feast._guests:occupied[actor.position]=true
		check(occupied.size()==9,"nine distinct seats")
		for reply in 2:
			await visit()
			check_role(0)
			await advance()
			check_role(1)
			if not await choose(reply,reply==1):return
			check_role(2)
			check(main.hud.dialogue.line_label.text==beat.answers[reply][1].replace("{seed}","南瓜籽"),"choice changes the reply")
			if reply==0: await key(KEY_ESCAPE)
			else: await advance()
			check(not host.visiting() and root.get_camera_3d()==cam and host.feast._focus==null,"return from neighbour visit")
			check(host.events.to_dict()==history,"do not rewrite the family memory")

func check_lights(active:bool) -> void:
	var card:Dictionary=host.sea_invitation()
	var when:String=main.world_clock.query().text
	check((host.flotilla.count()>0)==active,"fleet schedule "+when)
	check((card.get("action","")=="sea_lights")==active,"sea command schedule "+when)
	if active:
		check(card.get("id","")=="sea_lights" and card.get("button","")!="","sea invitation "+when)

func sea_visit(answer:int, cancel:=false) -> void:
	var before:Dictionary=main.save_registry.capture()
	var cam:=root.get_camera_3d()
	await visit("sea_lights")
	if not check(host.visiting() and not main.hud.notebook.visible and root.get_camera_3d()!=cam,
			"sea card opens a live view"): return
	check(main.hud.dialogue.conversation_owner==&"ranch","sea view shares the resident dialogue")
	var shore:=root.get_camera_3d().global_position
	check(shore.distance_to(host.garlands.camera_eye(host.tier()))<.01,"sea gathering opens on the roof")
	await advance()
	var cue:=main.ranch.story._runner.state().page as Dictionary
	check(cue.speaker==["阿海","灯伯"][answer],"a different watch leader each night")
	if not await choose(answer,answer==1): return
	check(host.visiting(),"sea reply remains on screen")
	var sea:=root.get_camera_3d().global_position
	check(sea.distance_to(shore)>1.0 and sea.distance_to(host.flotilla.camera_eye())<.01,"the reply looks over the flotilla")
	if cancel: await key(KEY_ESCAPE)
	else: await advance()
	check(not host.visiting() and root.get_camera_3d()==cam,"sea view returns the original camera")
	var after:Dictionary=main.save_registry.capture()
	for field in ["festivals","ranch","progress","time"]:
		check(after[field]==before[field],"no sea visit mutation "+field)
	check(after.economy.inventory==before.economy.inventory and after.economy.warehouse==before.economy.warehouse,
		"no inventory or storage exchange at sea")

func sea_calendar() -> void:
	# Only two nights a year have the command. Even a cached action cannot
	# summon a fleet at dinner or during last year's summer shell dates.
	for day in range(1,Clock.DAYS_PER_YEAR+1):
		set_date(day,20)
		check_lights(day in [97,98])
		check(host.sea_invitation().is_empty()==(day not in [95,96,97,98]),"only winter watch has a card "+str(day))
		if day in [1,40,49,50,71,108]:
			main.hud.sea_lights_requested.emit()
			check(not host.visiting(),"outdated sea command ignored")
			if day in [49,50]:
				check(host.invitation().button=="跟水母打招呼" and host.shoal.visible,"jellyfish without lamps")
			else:
				check(host.invitation().action=="festival" and host.feast.visible,"only the seasonal table")
	var first:=Clock.DAYS_PER_YEAR+3*Clock.DAYS_PER_SEASON+13
	for day in [first-2,first-1]:
		set_date(day,20)
		check_lights(false)
		check(host.sea_invitation().get("id","")=="sea_lights","sea preview two days ahead")
		main.hud.sea_lights_requested.emit()
		check(not host.visiting(),"stale command cannot open the preview")
	set_date(first,18.99)
	check_lights(false)
	for day in [first,first+1]:
		set_date(day,19)
		check_lights(true)
		check(not host.feast.visible,"sea event without a rooftop feast")
		await sea_visit(day-first,day==first+1)
		set_date(day,22.99)
		check_lights(true)
		set_date(day,23)
		check_lights(false)
	set_date(first+2,20)
	check_lights(false)


func sea_growth() -> void:
	# Change the garden at a fixed minute, then use the real restore signal (service
	# signals are blocked during save restore). Neither case gets an extra clock tick.
	set_date(2*Clock.DAYS_PER_YEAR+3*Clock.DAYS_PER_SEASON+13,20)
	var bare:=Save.encode(main)
	var small:int=host.flotilla.count()
	check(host.tier()==0 and small==3 and not host.garlands.visible,"lights reach an unfinished roof")
	var service=main.ranch.service
	var built:Dictionary=service.to_dict()
	built.completed=service.AREAS+[service.BUILD]
	built.soil_day=1
	service.from_dict(built)
	check(host.tier()==1 and host.flotilla.count()==5 and host.garlands.visible,"assembly signals light the garlands")
	for stage in range(1,6):
		built.grove={"stage":stage,"since":30,"batches":0}
		service.from_dict(built)
		check(host.tier()==stage+1 and host.flotilla.count()==5+stage*2 and host.garlands.visible,"growth signal "+str(stage))
	var large:int=host.flotilla.count()
	check(large==15,"the mature garden attracts more visitors")
	var grown:=Save.encode(main)
	var restored_bare:Dictionary=Save.restore(main,bare)
	check(restored_bare.ok and host.tier()==0 and host.flotilla.count()==small and not host.garlands.visible,
		"earlier save clears mature decoration and extra boats")
	var restored_grown:Dictionary=Save.restore(main,grown)
	check(restored_grown.ok and host.tier()==6 and host.flotilla.count()==large and host.garlands.visible,
		"mature save restores the full party at the same minute")
	for day in [1,40,71,108]:
		set_date(3*Clock.DAYS_PER_YEAR+day,20)
		check(host.garlands.visible and host.feast.visible and host.sea_invitation().is_empty(),"roof decorations stand alone")
		check_lights(false)
	set_date(4*Clock.DAYS_PER_YEAR+18,12)
	check(not host.garlands.visible and host.flotilla.count()==0,"no leftover lights on an ordinary day")

func run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name","")).ends_with("/season-festivals"):
		quit(2)
		return
	main=load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene=main
	main._autosave_on=false
	main.world_clock.paused=true
	main.weather_service.paused=true
	await process_frame
	await physics_frame
	main.set_process(false)
	main.set_physics_process(false)
	host=main.festivals
	main.journey.begin_new_journey()
	var original:=Save.encode(main)
	var cam:=root.get_camera_3d()
	var dialogue=main.hud.dialogue
	for npc in Rules.NEW_YEAR:
		check(Rules.greeting(npc,1)!="" and Rules.greeting(npc,4)=="" and Rules.greeting(npc,113)!="","resident "+npc)
	var seating:=[]
	for i in 4:
		var season: String=Clock.SEASONS[i]
		var event: Dictionary=Rules.PROGRAM[season]
		var day:int=i*28+event.start
		if i>0:
			set_date(day-3,14)
			check(not host.feast.visible,"no premature decor "+season)
			set_date(day-2,14)
			await visit_setup(season,1)
			set_date(day-1,14)
			await visit_setup(season,2)
			if season=="summer":
				set_date(day-1,20)
				await visit_setup(season,2,0)
				await visit_setup(season,2,1)
		set_date(day,float(event.hour)-.1)
		if i==0: await visit_setup(season,2)
		else: check_setup(season,2)
		set_date(day,event.hour)
		check_roster(season,day)
		check(host.feast.present_count()==9,"all neighbours "+season)
		check(host.feast._setup_step==3 and host.feast._season==season,"full setting "+season)
		var seats:Array=host.feast._guests.map(func(actor):return actor.position)
		check(not seating.has(seats),"unique guest layout "+season)
		seating.append(seats)
		check(main.daylight_rig.season()==season,"lighting calendar")
		check(host.invitation().button=="一起过节","event available "+season)
		if i==0:
			var ready:Callable=host._can_visit
			host._can_visit=func(): return false
			check(host.invitation().action=="","no misleading join during indoor or busy state")
			host.refresh()
			set_date(day,event.hour+.05)
			check(host._notified_day!=day,"defer a loaded evening invitation")
			host._can_visit=ready
			main.hud.toast("",.001)
			set_date(day,event.hour+.10)
			check(main.hud.toast_snapshot().text.contains(event.host),"invite after returning outside")
			main.hud.toast("",.001)
			set_date(day,event.hour+.15)
			check(main.hud.toast_snapshot().text=="","no repeated reminder")
			await visit()
			await advance()
			if not await spring_crafts(0,1): break
			if not await choose(1): break
			check(host.feast._choice==1 and host.events.memory(season).is_empty(),"wish is provisional")
			await key(KEY_ESCAPE)
			check(not host.visiting() and root.get_camera_3d()==cam,"cancel restores camera")
			check(host.feast._choice==-1 and host.feast._dumpling==-1 and host.feast._lantern==-1,"cancel rolls back all three props")
			check(host.events.memory(season).is_empty(),"cancel does not consume New Year")
		await visit()
		if not check(host.visiting() and dialogue.conversation_owner==&"ranch","real notebook and shared dialogue"): break
		check(root.get_camera_3d()!=cam and not main.hud.notebook.visible,"view without menu")
		await advance()
		if i==0:
			if not await spring_crafts(1,0): break
		if not await choose(i%2,i%2==1): break
		check(host.events.memory(season).is_empty(),"no commit on choice alone")
		check(host.feast._choice==i%2,"live reply "+season)
		await advance()
		check(not host.visiting() and root.get_camera_3d()==cam,"camera returned")
		check(host.events.memory(season).get("choice",-1)==i%2,"one memory "+season)
		if i==0:
			check(host.events.memory(season)=={"day":1,"choice":0,"dumpling":1,"lantern":0},"all three replies saved together")
			host.refresh()
			await spring_riddles()
		else:
			check(host.invitation().button=="再坐一会儿","encore")
			check(not host.events.finish(main.world_clock.query(),day,1-i%2),"no overwrite")
			await evenings(day)
		set_date(day+2,22.9)
		check(host.feast.present_count()==9,"last evening")
		set_date(day+3,21)
		check(host.feast.present_count()==(2 if season=="winter" else 0),"wrap on time")
		if i==1:
			check(host.invitation().facts[0].contains("码头") and host.invitation().facts[1].contains("秋15日"),"distinguish tonight from next season")
			set_date(day+6,18.99)
			check(not host.shoal.visible,"no daylight jellies")
			set_date(day+6,19)
			check(host.shoal.visible and host.shoal._bays.size()==2 and host.invitation().action=="festival","summer 18 after event")
			await visit()
			check(host.visiting(),"summer glow is independent")
			await advance()
			check(not host.visiting(),"leave summer shore")
		if season=="winter":
			check(main.world_clock.query().season=="winter","calendar stays winter during New Year preparations")
			await visit_setup("spring",1)
			set_date(day+4,14)
			await visit_setup("spring",2)
	check(not host.shoal.visible and not main.journey.is_unlocked("ranch"),"season cleanup and no early unlock")
	var end:=Save.encode(main)
	var path:="user://year.json"
	var disk:=Save.write(path,main)
	check(disk.ok,"disk "+str(disk))
	var snapshot:=Save.read(path,main.save_registry)
	check(snapshot.ok,"read")
	if snapshot.ok:
		check(Save.restore(main,original).ok and host.events.to_dict().is_empty(),"switch to earlier day")
		check(Save.restore(main,snapshot.snapshot).ok and host.events.to_dict()==end.festivals,"read memories")
		check_setup("spring",2)
	var first_year:=end.duplicate(true)
	first_year.festivals.spring={"day":1,"choice":0}
	check(Save.restore(main,first_year).ok and host.events.to_dict()==first_year.festivals,"old wish without crafts")
	check(Save.restore(main,end).ok and host.events.to_dict()==end.festivals,"restore crafts")
	for patch in [{"winter":{"day":999,"choice":0}},{"spring":{"day":2,"choice":4}},{"other":{"day":1,"choice":0}},{"winter":{"day":1,"choice":0}},
			{"spring":{"day":1,"choice":0,"dumpling":0}},{"spring":{"day":1,"choice":0,"lantern":1}},
			{"spring":{"day":1,"choice":0,"dumpling":0,"lantern":2}},{"spring":{"day":1,"choice":0,"dumpling":-1,"lantern":0}},
			{"winter":{"day":108,"choice":1,"dumpling":1,"lantern":0}}]:
		var bad:=end.duplicate(true)
		bad.festivals=patch
		check(not Save.restore(main,bad).ok and host.events.to_dict()==end.festivals,"reject invalid date or decision")
	set_date(112,21)
	main.world_clock.wake_to_morning()
	check(main.world_clock.query().text=="第2年 春1日 06:00","year transition")
	set_date(113,18)
	var date:=Rules.calendar(main.world_clock.query())
	check(host.invitation().button=="一起过节" and host.events.pages(date)[0].text.contains("归"),"next year remembers")
	check(host.feast._dumpling==-1 and host.feast._lantern==-1 and host.feast._choice==-1,"new table leaves room for new wishes")
	var legacy:=end.duplicate(true)
	legacy.erase("festivals")
	check(Save.restore(main,legacy).ok and host.events.to_dict().is_empty(),"old save")
	if check(Save.restore(main,original).ok,"start sea calendar from a new journey"):
		await sea_calendar()
		sea_growth()
	print("[seasons] %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
