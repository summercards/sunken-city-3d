extends Node
## The book binds existing world interactions to a fixed list. No second
## inventory, construction layout or production timer belongs to this view.
var pet_view := preload("res://src/facilities/rooftop_pet_view.gd").new()
var _ports: Dictionary
var _controller: Node
var _building: RefCounted
var _world: Node3D
var _ranch: Node
var _desk: Node3D
var _fishery: RefCounted
var _roof_positions := {}
var _roofs_dirty := true

func configure(controller: Node, ranch: Node, zone: Node3D, fishery: RefCounted, ports: Dictionary) -> void:
	_controller = controller
	_building = controller.service
	_world = controller.world
	_ranch = ranch
	_desk = zone.get_node("RepairPrompts/construction")
	_fishery = fishery
	_ports = ports
	controller.book.home_query = projects
	controller.book.home_summary = summary
	controller.book.home_command = execute
	controller.book.grove_query = _grove_report
	controller.book.return_to_notes.connect(func():
		_controller.close()
		_controller.hud.open_tab("notes")
		_controller.hud.notebook.show_category("life"))
	controller.book.grove_command = _grow_grove
	controller.book.grove_observe = _observe_grove
	pet_view.name = "RooftopCompanion"
	pet_view.configure(zone)
	_building.changed.connect(_layout_changed)
	ranch.service.changed.connect(refresh)
	ranch.project_book = open_here
	refresh()

func _layout_changed() -> void:
	_roofs_dirty = true
	_ranch.service.recover_pet()
	refresh()

func refresh() -> void:
	var bird: Dictionary = _ranch.service.pet()
	pet_view.apply_roof(null if bird.roof == "" else _world.node_for(bird.roof))
	pet_view.apply_state(bird.built, bird.present)

func open_here() -> Dictionary:
	if not _ports.unlocked.call("craft"): return _ranch.open_workbench()
	_controller.open()
	_controller.book.show_home()
	return {"event":"home_projects"}

func _nearest_roof() -> String:
	var at: Vector3 = _controller.actor_state.call().position
	var best := ""
	var distance := INF
	# The book refreshes while open. Only re-read the layout when it changes.
	if _roofs_dirty:
		_roof_positions.clear()
		for row in _building.query():
			if row.kind == "roof_flat_5x5" and row.left <= 0:
				_roof_positions[row.id] = _world.position_for(row)
		_roofs_dirty = false
	for id in _roof_positions:
		var d := at.distance_squared_to(_roof_positions[id])
		if d < distance:
			distance = d
			best = id
	return best

func summary() -> String:
	var service = _ranch.service
	var hint := "到家园打捞台查看渔场，建成后记得回来收鱼。"
	if service.allowed():
		if not service.built():
			hint = "先修复楼顶，完工后带一份收成来留种。"
			if service.soil_state() == 1: hint = "中央地块少了一块砖，底下露出旧土。明天再来看看。"
			if service.soil_state() == 2: hint = "砖缝里冒出了新芽。先修好楼顶，再帮它修排水沟。"
		else:
			var bird: Dictionary = service.pet()
			if bird.present:
				hint = "拆掉平顶时，小浪会回到鸟巢。" if bird.roof != "" else "靠近想让小浪住的平顶，再选择「放到自建屋顶」。"
			elif bird.fed: hint = "小浪明天会来。它住下后，就可以搬到你的新家了。"
			elif bird.built: hint = "留一条鱼给小浪，它就会在第二天住进来。"
			else: hint = "搭好鸟巢，再留一条普通鱼。明天回来看看谁搬来了。"
	return "随身带着    木板 ×%d     普通鱼 ×%d\n%s" % [_ports.count.call("wood"), _ports.count.call("fish"), hint]

func projects() -> Array:
	var rows := []
	if not _ports.unlocked.call("craft"): return rows
	var service = _ranch.service
	if service.allowed():
		var near: bool = _ports.near.call(_desk)
		var hint := "" if near else "到顶层牧场屋顶前沿中央操作"
		if not service.built():
			var left: int = service.remaining().size()
			rows.append({"id":"repair","title":"楼顶花园","icon":"repair",
				"detail":"已修好 %d / 8 处 · 小满每天会补一处" % (8-left) if left else "八处都补好了，小满明天搭温室",
				"action":"查看航海图","blocked":""})
		else:
			var report: Dictionary = service.query()
			var detail := "每日选一批 · 1 份收成换 2 包种子，或 3 条鱼换 1 份营养泥"
			if report.batch != "":
				for recipe in report.recipes:
					if recipe.id == report.batch:
						detail = recipe.name + (" · 明天可取" if report.day < report.ready_day else " · 可领取")
			rows.append({"id":"greenhouse","title":"温室与风车","icon":"conservatory","detail":detail,
				"action":"查看培育","blocked":hint})
			var bird: Dictionary = service.pet()
			if bird.present:
				var away: bool = bird.roof != ""
				var ready := away or _nearest_roof() != ""
				rows.append({"id":"recall" if away else "move_pet","title":"宠物 · 小浪","icon":"gull",
					"detail":"正在自建房屋顶玩耍" if away else "住在楼顶鸟巢 · 可搬到离你最近的平顶",
					"action":"接回鸟巢" if away else "放到自建屋顶",
					"blocked":"" if ready else "先在框架结构里建好 5×5 米平顶遮棚"})
			else:
				var nest: Dictionary = service.bird_project()
				nest.icon = "birdhouse"
				if not near and nest.id != "waiting": nest.blocked = hint
				rows.append(nest)
	if _ports.unlocked.call("fishery"):
		var built: bool = _fishery.unlocked
		var spot: Node3D = _ports.fish_spot.call()
		var reason: String = _fishery.harvest_reason() if built else ""
		if not _ports.near.call(spot): reason = "到家园打捞台旁的鱼池操作"
		rows.append({"id":"harvest" if built else "fishery","title":"鱼池 · 渔场","icon":"pond",
			"detail":"已养成 %d / %d 条 · 每 %d 小时增加 %d 条" % [_fishery.pending,_fishery.CAPACITY,_fishery.INTERVAL_HOURS,_fishery.BATCH] if built else "从补给站升级 · 木板 ×%d 和普通鱼 ×%d" % [_fishery.COST.wood,_fishery.COST.fish],
			"action":"收获鱼类" if built else "查看建造","blocked":reason})
	if service.allowed() and service.built():
		var grove: Dictionary = service.grove()
		rows.append({"id":"grove","title":"小满来信","icon":"paradise",
			"detail":grove.request,"action":"读信与回信","blocked":""})
	return rows

func read_letter() -> void:
	if not _ranch.service.grove_visible() or _ranch.modal_active(): return
	_controller.open()
	_controller.book.show_home()
	_controller.book.show_grove(true)

func _grove_report() -> Dictionary:
	var service = _ranch.service
	if not _ports.unlocked.call("craft") or not service.allowed() or not service.built(): return {}
	var report: Dictionary = service.grove()
	var owned := {}
	for step in report.steps:
		for id in step.cost:
			if not owned.has(id): owned[id] = _ports.count.call(id)
	report.owned = owned
	report.near = _ports.near.call(_desk)
	return report

func _observe_grove() -> void:
	if not _controller.active or not _controller.book.grove_active: return
	var report := _grove_report()
	if report.is_empty() or _ranch.story.visible: return
	_controller.close()
	_ranch.watch_garden(report)

func _grow_grove(target: int) -> Dictionary:
	if not _controller.active or not _controller.book.grove_active or _grove_report().is_empty():
		return {"ok":false,"message":"请先读小满的来信。"}
	return _ranch.service.send_parcel(target)

func execute(id: String) -> Dictionary:
	var blocked := "项目状态已变化，请重新选择"
	for row in projects():
		if row.id == id: blocked = row.blocked
	if blocked != "" or not _controller.active or not _controller.book.home_active:
		return {"ok":false,"message":blocked if blocked != "" else "请打开家园培育页"}
	if id == "grove":
		_controller.book.show_grove()
		return {"ok":true,"message":""}
	if id in ["nest","feed","move_pet","recall"]:
		var result: Dictionary = _ranch.service.tend_bird(id, _nearest_roof() if id=="move_pet" else "")
		if result.ok:
			_controller.close()
			_controller.hud.toast(result.message)
		return result
	_controller.close()
	match id:
		"repair": _controller.hud.open_tab("map")
		"greenhouse": _ranch.open_workbench()
		"fishery": _ports.upgrade.call()
		"harvest": _ports.collect.call()
	return {"ok":true,"message":""}
