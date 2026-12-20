extends Node
## Project the ledger onto the existing rooftop prompts. No polling or extra triggers.
signal modal_changed(active: bool)
signal repaired
signal roots_set
signal notice(message: String)
const Service := preload("res://src/facilities/ranch_service.gd")
var service := Service.new()
var garden := preload("res://src/facilities/grove_view.gd").new()
var story := preload("res://src/facilities/grove_story.gd").new()
var panel := preload("res://src/ui/ranch_panel.gd").new()
var _zone: Node3D
var _desk: Node3D
var project_book: Callable
var _at_desk: Callable
var _news := -1
var _day: Callable

func configure(zone: Node3D, hud: CanvasLayer, ports: Dictionary, crops: Dictionary) -> void:
	_zone = zone
	_day = ports.day
	_at_desk = ports.at_desk
	garden.configure(zone, ports.get("grove_view",Callable()))
	add_child(story)
	story.configure(garden,hud)
	story.playing_changed.connect(modal_changed.emit)
	service.configure(ports, crops)
	_desk = _zone.get_node("RepairPrompts/construction")
	_zone.repair_allowed = service.allowed
	_zone.repair_finished.connect(_finish)
	hud.add_child(panel)
	panel.closed.connect(func(): modal_changed.emit(false))
	service.changed.connect(refresh)
	refresh()

func busy() -> bool:
	return service.is_busy() or _zone.repairing()

func restore(data: Dictionary) -> void:
	_news = -1
	story.finish()
	service.from_dict(data)
	_zone.restore_repairs(data.completed)
	garden.deck.sync_walk()
	refresh()
	garden.settle()

func refresh() -> void:
	garden.observe(service.garden_life(), service.soil_state(), service.is_busy())
	var work := service.allowed() and service.built()
	_desk.manage = _open if work else Callable()
	_desk.verb = "经营" if work else "搭建"
	_desk.label = "牧场设施"
	if not work:
		panel.close()
		return
	var report := service.query()
	if report.batch != "":
		_desk.label = "牧场 · 明日可取" if report.day < report.ready_day else "牧场 · 可领取"
	elif service.grove_stage() == 0 and service.soil_state() == 2:
		_desk.label = "缺砖处 · 有新芽"
	else:
		_desk.label = "牧场 · 温室与风车"

func greet() -> void:
	if modal_active(): return
	var new_year := preload("res://src/time/world_clock.gd").calendar_date(_day.call())
	var wishes := "新年好！" if new_year.season=="spring" and new_year.season_day<=3 else ""
	if not service.allowed():
		story.talk([wishes+"我叫小满，住在屋顶。今早有只鸟衔着草，在这儿绕了好几圈。", "海水把树都淹了，它找不到地方搭窝。我想试试，能不能在屋顶种出一棵树。", "我留下来收拾屋顶。你安心出海吧，缺什么我就写信告诉你，夹在海岛笔记里。"],true)
		return
	var preparation := preload("res://src/npc/season_festivals.gd").greeting("gardener",_day.call())
	if preparation!="": wishes = preparation+"\n"
	if not service.built():
		var news := service.repair_news()
		var next := "木头叔教过我怎么补屋顶。你要是路过隧道街，替我问他好呀。"
		if service.knows_builder():
			next = "剩下的我慢慢补。明早你要出海，记得带点吃的呀。"
			if service.remaining().is_empty(): next = "明早就能搭温室啦。我给门口那排小苗留了个向阳的位置。"
		story.talk([wishes+news,next],false)
		return
	if not service.grove_visible():
		story.talk([wishes+"温室有水了。昨晚落在玻璃顶上的雨，我全都接住了。","去隧道街找木头叔聊聊吧。他知道怎样让根扎进砖底下。"],false)
		return
	var message := service.grove()
	if message.stage==5 and garden.birds.hour>=17:
		story.talk([wishes+"听。楼下叮的一声，是两只碗碰在一起了。","从前我煮一锅汤，要分好几天喝。现在好了。来，趁热。"],false)
	else:
		story.talk([wishes+message.letter,message.life.note if message.sent or message.stage==5 else message.hint],false)

func new_day(day: int) -> void:
	if not busy() and service.help_repair():
		_zone.restore_repairs(service.to_dict().completed)
		repaired.emit()
		if service.built(): notice.emit("小满捎了封信，夹在海岛笔记的生活页里。")
		elif service.to_dict().get("soil_day",0)==day:
			notice.emit("小满说，屋顶少了一块砖。砖下还有湿润的土。")
	if service.next_morning():
		if service.grove_stage()==1: roots_set.emit()
		_news = service.grove_stage()
		notice.emit("小满来信 · "+service.garden_life().note)
	elif service.grove_visible() and service.to_dict().get("soil_day", -2)==day-1:
		notice.emit("小满来信 · 小苗冒头了！能帮我捎一捧土吗？")
	refresh()

func watch_garden(report: Dictionary) -> void:
	if _news == report.stage and report.elapsed == 0 and not report.sent:
		_news = -1
		if report.stage==2: garden.cats.display(2,true)
		if report.stage==3: garden.birds.display(3,garden.anchor(),true)
		story.play(report.stage)
	else:
		story.play(report.stage,report.life.note,report.day,report.scene)

func _open() -> Dictionary:
	if project_book.is_valid(): return project_book.call()
	return open_workbench()

func open_workbench() -> Dictionary:
	if not service.allowed() or not service.built(): return {"blocked":"牧场尚未开放"}
	if not _at_desk.call(): return {"blocked":"请到屋顶前沿中央操作"}
	panel.open(service.query, _submit_work)
	modal_changed.emit(true)
	return {"event":"ranch_opened"}

func _submit_work(id: String) -> Dictionary:
	if not panel.visible or not _at_desk.call():
		return {"ok":false,"message":"请到屋顶前沿中央操作"}
	return service.command(id)

func modal_active() -> bool:
	return story.visible or panel.visible

func close_modal() -> void:
	if story.visible: story.finish()
	elif panel.visible: panel.close()

func handle_input(event: InputEvent) -> bool:
	if story.visible and event is InputEventKey: return story.handle_key(event)
	return panel.visible and panel.handle_input(event)

func _finish(area: StringName) -> void:
	if not service.finish(str(area)): return
	repaired.emit()
	if area == &"center": story.play(0)
	notice.emit(_step())

func _step() -> String:
	if service.built(): return "屋顶已完工！到前沿中央查看培育项目"
	var todo := service.remaining()
	if todo.is_empty(): return "八处已修好，去屋顶前沿中央搭建牧场设施"
	var prompt := _zone.get_node("RepairPrompts/" + str(todo[0]))
	return "牧场修复 %d/8 · 下一处可去%s" % [8-todo.size(), prompt.label]

func card() -> Dictionary:
	if not service.allowed():
		if not service.knows_builder(): return {}
		return preload("res://src/ui/notebook_data.gd").card("xiaoman","屋顶来的信","sprout",
			"一封沾了点泥的信","小满","木头叔说你也喜欢种东西。我把信晾干了才寄，纸角还是蹭上了一点泥。",[],"gardener_letter","读小满的信")
	var title := "已修复 %d / 8 处" % (8-service.remaining().size())
	var body := service.repair_news()
	if not service.knows_builder(): body += "\n木头叔住在隧道街，他会教我们搭木板。"
	var facts: Array = []
	if not service.built():
		if service.remaining().is_empty():
			title = "可以搭建设施了"
			body += "\n明早就能把温室搭起来了。你在海上慢慢划，不用赶。" if service.knows_builder() else "\n你也能在屋顶前沿中央搭起温室。"
		else:
			var names: PackedStringArray = []
			for area in service.remaining():
				names.append(_zone.get_node("RepairPrompts/"+str(area)).label)
			facts.append("下回想搭把手，可以去"+str(names[0])+"。")
	else:
		var report := service.query()
		title = "今天可以开工"
		body = "到屋顶前沿中央开工。带一份菜或花留两包种子，或带三条普通鱼制一份营养泥。每天选一批，次日可取。"
		if report.batch == "":
			var produce := 0
			for row in report.recipes:
				if row.id != Service.MILL: produce += int(row.owned)
			facts.append("随身可留种的菜和花  ×%d" % produce)
			facts.append("随身普通鱼  ×%d" % report.recipes.filter(func(r): return r.id == Service.MILL).front().owned)
		else:
			for row in report.recipes:
				if row.id == report.batch:
					title = row.name + (" · 明日可取" if report.day < report.ready_day else " · 可领取")
					facts.append("成品会保留，领取后才能开下一批。")
	if service.grove_stage()==0 and service.soil_state()>0:
		facts.append("中央少一块砖，明天回来看一眼。" if service.soil_state()==1 else "砖下的旧土里，冒出了一棵小树苗。")
	if service.grove_visible():
		var letter := service.grove()
		facts = [letter.hint,"温室与风车 · "+title]
		return preload("res://src/ui/notebook_data.gd").card("ranch","小满来信","paradise",
			letter.request,"小满的屋顶",letter.letter,facts,"ranch_letter","读信与回信")
	var illustration := "repair"
	if service.built(): illustration = "conservatory"
	return preload("res://src/ui/notebook_data.gd").card("ranch","顶层牧场",illustration,title,
		"小满的屋顶",body,facts,"map","打开航海图")
