extends Node
## One event calendar drives the physical scene, notebook and temporary visit.
const Festivals = preload("res://src/npc/season_festivals.gd")
const Notes = preload("res://src/ui/notebook_data.gd")
var events := Festivals.new()
var feast := preload("res://src/facilities/season_feast.gd").new()
var shoal := preload("res://src/ambient/summer_jellies.gd").new()
var garlands := preload("res://src/facilities/festival_garlands.gd").new()
var flotilla := preload("res://src/ambient/festival_flotilla.gd").new()
var _ranch
var _sea_page := ""
var _sea_notice := -1
var _clock: Callable
var _story
var _visit := {}
var _answer := -1
var _dumpling := -1
var _lantern := -1
var _dish := false
var _water := false
var _closeup := false
var _focus := Vector3.ZERO
var _zoom := 0.0
var _previewed_day := -1
var _stamp := Vector2i(-1,-1)
var _notified_day := -1
var _hud: CanvasLayer
var _can_visit: Callable

func configure(roof: Node3D, home: Node3D, water: Node3D, clock, story, hud: CanvasLayer, can_visit: Callable, ranch) -> void:
	_story = story
	_hud = hud
	_can_visit = can_visit
	_clock = clock.query
	feast.name = "SeasonFeast"
	roof.add_child(feast)
	shoal.name = "SummerJellies"
	add_child(shoal)
	shoal.configure(roof,home,water)
	_ranch = ranch
	garlands.name = "FestivalGarlands"
	garlands.configure(roof)
	flotilla.name = "LanternFlotilla"
	add_child(flotilla)
	flotilla.configure(roof,water)
	_ranch.changed.connect(_refresh_scene)
	hud.sea_lights_query = sea_invitation
	hud.sea_lights_requested.connect(visit.bind(true))
	hud.festival_query = invitation
	hud.festival_requested.connect(visit)
	clock.changed.connect(_on_time)
	refresh()

# The existing repair and garden state is the only source of coverage.
func tier() -> int:
	return 1+_ranch.grove_stage() if _ranch.built() else 0

func refresh() -> void:
	_sea_notice = -1
	_notified_day = -1
	_previewed_day = -1
	_refresh_scene()

func _refresh_scene() -> void:
	_stamp = Vector2i(-1,-1)
	_on_time(_clock.call(),true)

func _on_time(clock: Dictionary, silent := false) -> void:
	var stamp := Vector2i(clock.day,int(clock.hour*60))
	if stamp == _stamp: return
	_stamp = stamp
	var day := Festivals.calendar(clock)
	# A New Year table can already stand on the roof in late winter. Only the
	# display changes seasons early, never the world clock or saved memory.
	var scene := day.duplicate()
	scene.season = day.occasion
	if day.festival_active: scene.trio = Festivals.supper(day).cast
	if day.preparing:
		var crew: Array = Festivals.PREPARATIONS[day.occasion][day.prep_index]
		scene.helpers = [crew[1],crew[3]]
	var record := events.memory(day.season) if not day.preparing and events.attended(day) else {}
	scene.feast_choice = record.get("choice",-1)
	scene.dumpling = record.get("dumpling",-1)
	scene.lantern = record.get("lantern",-1)
	feast.sync(scene)
	shoal.sync(day)
	var sea := Festivals.sea_calendar(day)
	var coverage := tier()
	var watch := not sea.is_empty()
	var step: int = 3-sea.days_left if watch else day.setup_step
	garlands.sync(day.occasion,coverage if day.decorated or watch else -1,step,day.hour)
	flotilla.sync(coverage if sea.get("active",false) else -1,day.hour)
	if silent: return
	if watch:
		_sea_reminder(day,sea)
		return
	if day.preparing:
		if day.day==_previewed_day or day.hour<9.0: return
	elif not day.festival_active or day.day==_notified_day or record.get("day",-1)==day.day: return
	if not _hud.visible or _hud.is_modal() or not _can_visit.call(): return
	var notice: Dictionary = _hud.toast_snapshot()
	if notice.text!="" and notice.alpha>0: return
	var program: Dictionary = Festivals.PROGRAM[day.occasion]
	if day.preparing:
		var cue: Array = Festivals.PREPARATIONS[day.occasion][day.prep_index]
		_hud.toast("%s捎话 · %s\n海岛笔记 → 生活" % [cue[1],cue[0]],5.0)
		_previewed_day = day.day
	else:
		if record.is_empty():
			_hud.toast("%s喊你来楼顶 · %s\n海岛笔记 → 生活" % [program.host,program.name],5.0)
		else:
			var tonight := Festivals.supper(day)
			_hud.toast("%s留了个位子 · %s\n海岛笔记 → 生活" % [tonight.cast[0][0],tonight.title],5.0)
		_notified_day = day.day

func _sea_reminder(day: Dictionary, sea: Dictionary) -> void:
	if day.day==_sea_notice or day.hour<9 or day.hour>=23: return
	if sea.days_left==0 and not sea.active: return
	if not _hud.visible or _hud.is_modal() or not _can_visit.call(): return
	var notice: Dictionary = _hud.toast_snapshot()
	if notice.text!="" and notice.alpha>0: return
	var story: Dictionary = Festivals.WATCH
	var message: String = "水边的灯备好了" if sea.active else "在为%s做准备" % story.name
	_hud.toast("%s · %s\n海岛笔记 → 生活" % [story.host,message],5.0)
	_sea_notice = day.day

func sea_invitation() -> Dictionary:
	var date: Dictionary = _clock.call()
	var sea := Festivals.sea_calendar(date)
	if sea.is_empty(): return {}
	var story: Dictionary = Festivals.WATCH
	var body: String = story.early[2-sea.days_left] if sea.days_left else story.invite
	if date.season_day==sea.end:
		body = "灯伯来借铅笔了。今晚得把最后一条船记上。小满说，屋顶朝里那一边，留给鸟儿睡觉。"
	var subtitle := "去海边点灯" if sea.active else "今晚七点见"
	if sea.days_left: subtitle = "明晚见" if sea.days_left==1 else "后天见"
	elif date.hour>=23: subtitle = "今夜已收灯"
	var ready: bool = sea.active and _can_visit.call()
	if sea.active and not ready: subtitle = "回到室外再来吧"
	var facts := ["%s%d–%d日 · 19:00–23:00" % [date.season_name,sea.start,sea.end],"牧场外海 · "+story.host]
	return Notes.card("sea_lights",story.name,"water",subtitle,"海边的约定",body,facts,
		"sea_lights" if ready else "","一起点灯" if ready else "")

func invitation() -> Dictionary:
	var day := Festivals.calendar(_clock.call())
	var program: Dictionary = Festivals.PROGRAM[day.occasion]
	var title: String = program.name
	var body: String = program.invite
	var index := Festivals.Clock.SEASONS.find(day.occasion)
	var season_name: String = Festivals.Clock.SEASON_NAMES[index]
	var facts := ["%s%d–%d日 · %02d:00 开席" % [season_name,program.start,program.end,program.hour],
		"楼顶 · "+Festivals.PLACE[day.occasion],Festivals.MENU[day.occasion]]
	var button := ""
	var subtitle := "%s的邀请" % program.host
	if day.preparing:
		var cue: Array = Festivals.PREPARATIONS[day.occasion][day.prep_index]
		subtitle = cue[0]
		body = "%s捎话说，%s" % [cue[1],cue[2]]
		if day.glow: body+=" 去看看，还能顺路跟水母打招呼。"
		if day.occasion!=day.season: facts[0] = "明年"+facts[0]
		button = "去看看"
	elif day.festival_active:
		if events.attended(day):
			button = "再坐一会儿"
			var evening := Festivals.supper(day)
			subtitle = evening.title
			var tip: Array = evening.cast[0 if day.season=="spring" else 2]
			body = "%s\n%s说，「%s」" % [evening.note,tip[0],tip[2]]
			var record := events.memory(day.season)
			facts[2] = program.answers[record.choice][0]
			if day.season=="spring":
				button = "猜个灯谜"
				if record.has("dumpling"):
					facts[1] = "%s · %s" % [["元宝饺","花边饺"][record.dumpling],["金鱼灯","星星灯"][record.lantern]]
		else:
			subtitle = "大家在等你"
			button = "一起过节"
	else:
		if day.season_day>program.end:
			body = program.after if events.attended(day) else "桌子收好了，空椅子还在。明年再聚，给你留着老位置。"
			subtitle = "散席后的字条"
			var next := (index+1)%4
			var coming: Dictionary = Festivals.PROGRAM[Festivals.Clock.SEASONS[next]]
			var later := "下回 · %s%d日 · %s" % [Festivals.Clock.SEASON_NAMES[next],coming.start,coming.name]
			facts = ["夏夜 19:00 · 家园码头和牧场木梯",later] if day.season=="summer" else [later]
		if day.season=="summer":
			body = "每晚七点，家园码头和楼下的木梯边会游来一群发光的小水母。今晚记得朝海面照一照。"
			if day.glow:
				button = "跟水母打招呼"
				subtitle = "海面亮起来了"
	if button!="" and not _can_visit.call():
		button = ""
		subtitle = "回到室外再来吧"
		facts.append("等手边的事忙完，在室外打开这张邀请。")
	return Notes.card("festival",title,program.icon,subtitle,"%s · %s" % [season_name,program.host],body,facts,
		"festival" if button!="" else "",button)

func visiting() -> bool: return not _visit.is_empty()

func visit(seaward := false) -> void:
	if visiting() or _story.visible: return
	if not _can_visit.call():
		_hud.toast("等手边的事忙完，在室外再打开邀请吧。")
		return
	var date := Festivals.calendar(_clock.call())
	var pages := events.offshore_pages(date,tier()) if seaward else events.pages(date)
	if pages.is_empty():
		_hud.toast("晚上七点到十一点有灯。再看看海边的约定吧。" if seaward else "大家已经散了，海岛笔记里留了下次的日子。")
		return
	_visit = date
	_sea_page = "shore" if seaward else ""
	_answer = -1
	_dumpling = -1
	_lantern = -1
	_dish = false
	_zoom = 0.0
	_water = date.glow and not date.preparing and not date.festival_active
	_closeup = date.festival_active and events.attended(date)
	_focus = feast.camera_target()
	if not _story.celebrate(self,pages):
		_visit.clear()
		return
	if seaward:
		_sea_notice = date.day
		return
	if date.preparing: _previewed_day = date.day
	elif date.festival_active:
		_notified_day = date.day
	if _water: shoal.respond()

# Use the same dialogue page as the camera cue. A reveal/skip is idempotent.
func stage(page: String, speaker: String) -> void:
	if _sea_page!="":
		_sea_page = page
		return
	if _visit.preparing or _visit.festival_active: feast.greet(speaker)
	_dish = page.begins_with("dumpling") or (page=="tomorrow" and _visit.setup_step==2) or (page=="ask" and _visit.season!="spring")

func frame(camera: Camera3D) -> void:
	if _sea_page!="":
		camera.fov = 45
		if _sea_page=="shore":
			camera.global_position = garlands.camera_eye(tier())
			camera.look_at(garlands.camera_target(tier()))
		else:
			camera.global_position = flotilla.camera_eye()
			camera.look_at(flotilla.camera_target())
		return
	if _closeup:
		var speed := 1.0-exp(-6.5*camera.get_process_delta_time())
		if not preload("res://src/ui/cozy_ui.gd").motion_enabled: speed = 1.0
		_focus = _focus.lerp(feast.speaker_target(),speed)
		camera.fov = 38
		camera.global_position = _focus+feast.global_basis*Vector3(.05,1.46,4.3)
		camera.look_at(_focus)
		return
	if _water:
		camera.fov = 46
		camera.global_position = shoal.camera_eye()
		camera.look_at(shoal.camera_target())
		return
	_zoom = move_toward(_zoom,1.0 if _dish else 0.0,camera.get_process_delta_time()*1.25)
	var mix := smoothstep(0.,1.,_zoom)
	camera.fov = 38
	camera.global_position = feast.camera_eye().lerp(feast.dish_eye(),mix)
	camera.look_at(feast.camera_target().lerp(feast.dish_target(),mix))

# Only a choice accepted by the shared resident dialogue runner reaches here.
func react(id: String) -> void:
	var choice := int(id.right(1))
	var action := id.left(-1)
	match action:
		"beacon":
			flotilla.respond(choice)
			return
		"dumpling","lantern":
			if action=="dumpling": _dumpling = choice
			else: _lantern = choice
			feast.spring_activity(action,choice)
		"ask":
			_answer = choice
			feast.respond(choice)
			_water = _visit.glow
		"evening": _water = choice==0
		"help","riddle": return
	if _water: shoal.respond()

func leave(completed: bool) -> void:
	feast.end_conversation()
	_closeup = false
	_sea_page = ""
	if completed and _answer>=0:
		events.finish(_clock.call(),_visit.day,_answer,_dumpling,_lantern)
	_visit.clear()
	_answer = -1
	_dumpling = -1
	_lantern = -1
	_refresh_scene()
