extends CanvasLayer
## Dive-local command surface. Keep gameplay in the session, region and trip owners.
const P = preload("res://src/diving/ui/tide_ink.gd")
const Paper = preload("res://src/diving/ui/tide_paper.gd")
const Chip = preload("res://src/diving/ui/tide_button.gd")
const TOOLS := ["speargun","net","bell"]
const HOME := ["speargun","net","bell","sonar","case","bottle"]
var session: Node3D
var trip
var command_buttons: Dictionary = {}
var menu_buttons: Dictionary = {}
var action_buttons: Dictionary = {}
var _root: Control
var _sea: Control
var _veil: Control
var _menu: Control
var _bag_panel: Control
var _bag_buttons: Array[Button] = []
var _bag_discard
var _bag_selected := -1
var _bag_signature := ""
var confirming := false
var entries: Array = []
var _notice: Label
var _notice_left := 0.0
var _surface_button: Button
var _keepsake_panel: Control
var _status := ""
var zone := ""
var _oxygen := -1.0
var _depth := 0.0
var _lamp_on := false
var _found := 0
var _total := 0
var _view_size := Vector2.ZERO
var icon_scale := 1.0
var _action := 0
var _modal_motion: Tween
var loot_id := ""
var loot_time := 0.0
var material_hint := ""
var gear: Dictionary = {}
var danger: Dictionary = {}
var _voice := AudioStreamPlayer.new()
var _sounds: Array[AudioStreamWAV] = []


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_meta("cozy_skip", true)
	_root = Control.new()
	_root.name = "DiveHudRoot"
	_root.set_meta("cozy_skip",true)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_sea = _paper(_root,"sea",Vector2.ZERO)
	_sea.name = "DiveActionPanel"
	_build_commands()
	_build_menus()
	_layout()
	session.message.connect(_on_message)
	session.bag_changed.connect(_refresh_bag)
	_refresh_bag()
	add_child(_voice)
	_voice.volume_db = -16
	for pitch in [470.0,650.0,865.0]: _sounds.append(_pop_sound(pitch))


func _paper(parent: Control, page: String, span: Vector2) -> Control:
	var node := Paper.new()
	node.hud = self
	node.page = page
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE if page == "sea" else Control.MOUSE_FILTER_STOP
	node.size = span
	parent.add_child(node)
	return node


func _chip(parent: Control, span: Vector2, icon: String, key: String, callback: Callable, kind := "orb", copy := "") -> Button:
	var b := Chip.new()
	b.kind = kind
	b.icon_id = icon
	b.keycap = key
	b.text = copy
	b.size = span
	b.name = icon.capitalize() + "Button"
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func _build_commands() -> void:
	var bar := Control.new()
	bar.name = "DiveCommandPanel"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.size = Vector2(135,52)
	_sea.add_child(bar)
	_surface_button = _chip(bar,bar.size,"surface","",_surface,"command","上浮")
	_surface_button.name = "DiveSurfaceButton"
	command_buttons.surface = _surface_button
	for row in [["bag","B","查看潜水电包"],["pause","","暂停探索"],["lamp","F","切换头灯"],
			["speargun","1","飞鱼渔枪 · 单只击晕"],["net","2","大潮网 · 范围捕捉"],["bell","3","回声铃 · 击晕或敲响声贝"],
			["sonar","V","声呐寻迹"],["case","C","寻找补给"],["bottle","H","使用氧气瓶"]]:
		var id := str(row[0])
		var diameter := 74 if id in TOOLS else 60
		var b = _chip(_sea,Vector2.ONE * diameter,id,row[1],_click.bind(id))
		b.hint_label = row[2]
		action_buttons[id] = b
		b.visible = id not in HOME
	action_buttons.interact = _chip(_sea,Vector2(190,60),"hand","G",_click.bind("interact"),"action")
	_keepsake_panel = action_buttons.interact
	_keepsake_panel.name = "KeepsakePickupCue"
	_keepsake_panel.hide()
	_notice = Label.new()
	_notice.set_meta("cozy_skip",true)
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_notice.add_theme_font_override("font", P.Cozy.world_font())
	_notice.add_theme_font_size_override("font_size",18)
	_notice.add_theme_color_override("font_color",P.IVORY)
	_notice.add_theme_color_override("font_shadow_color", P.SHADOW)
	_notice.add_theme_constant_override("shadow_offset_x", 1)
	_notice.add_theme_constant_override("shadow_offset_y", 2)
	_notice.add_theme_constant_override("outline_size", 0)
	_sea.add_child(_notice)
	_notice.hide()


func _build_menus() -> void:
	_veil = _paper(_root,"veil",Vector2.ZERO)
	_veil.hide()
	_menu = _paper(_veil,"pause",Vector2(585,427))
	_menu.name = "PauseMenu"
	_menu.hide()
	menu_buttons.resume = _chip(_menu,Vector2(233,57),"mask","",_resume,"pill","继续探索")
	menu_buttons.resume.position = Vector2(41,339)
	menu_buttons.resume.tint = P.GREEN
	menu_buttons.surface = _chip(_menu,Vector2(240,57),"surface","",_surface,"pill","上浮返回海面")
	menu_buttons.surface.position = Vector2(300,339)
	for b in menu_buttons.values(): b.focus_mode = Control.FOCUS_ALL
	_bag_panel = _paper(_veil,"bag",Vector2(740,451))
	_bag_panel.name = "DiveBagPanel"
	_bag_panel.hide()
	for i in 8:
		var slot := _chip(_bag_panel,Vector2(86,86),"","",_select_bag.bind(i),"slot")
		slot.name = "DiveBagSlot%d" % i
		slot.position = Vector2(41+(i%4)*98,109+int(i/4)*99)
		slot.focus_mode = Control.FOCUS_ALL
		_bag_buttons.append(slot)
	_bag_discard = _chip(_bag_panel,Vector2(140,48),"","",_discard_bag,"pill","丢弃整格")
	_bag_discard.position = Vector2(393,378)
	_bag_discard.focus_mode = Control.FOCUS_ALL
	var back := _chip(_bag_panel,Vector2(140,48),"","",_resume,"pill","收起来")
	back.position = Vector2(551,378)
	back.tint = P.GREEN
	back.focus_mode = Control.FOCUS_ALL


func _layout() -> void:
	_view_size = get_viewport().get_visible_rect().size
	var factor := clampf(minf(_view_size.x / 1190, _view_size.y / 670), 0.33, 1.24)
	_root.scale = Vector2.ONE * factor
	# Only the artwork follows corner_hud.place(). Keep the larger dive hit areas and modal scale.
	var surface_fit := minf(1.0, minf(_view_size.x / 1600.0, _view_size.y / 1000.0))
	icon_scale = surface_fit / factor
	for button in action_buttons.values():
		button.icon_scale = icon_scale
		button.queue_redraw()
	var area := _view_size / factor
	_root.size = area
	_sea.size = area
	_veil.size = area
	for panel in [_menu,_bag_panel]:
		panel.position = (area-panel.size)*0.5
		panel.pivot_offset = panel.size/2
	var right := area.x-26
	_surface_button.get_parent().position = Vector2(right-210,33)
	action_buttons.pause.position = Vector2(right-60,29)
	action_buttons.bag.position = Vector2(right-293,29)
	action_buttons.lamp.position = Vector2(right-371,29)
	for i in 3:
		action_buttons[TOOLS[i]].position = Vector2(34+i*88,area.y-102-6*(i%2))
		action_buttons[["sonar","case","bottle"][i]].position = Vector2(right-218+i*77,area.y-93)
	_keepsake_panel.position = Vector2(area.x*0.5-95,area.y-93)
	_notice.size = Vector2(area.x*0.58,45)
	_notice.position = Vector2(area.x*0.21,area.y-195)


func _click(id: String) -> void:
	if session.switching or get_tree().paused: return
	if id in ["bag","pause"]:
		_open(id)
		return
	var map = session.runtime
	if not is_instance_valid(map) or map.get_meta("underwater_surface_debug_open",false): return
	if id == "lamp":
		var ctrl = map.get_node_or_null("DiveRuntimeController")
		if not ctrl and "dive_controller" in map: ctrl = map.dive_controller
		if ctrl: ctrl.toggle_lamp()
		_pop(1)
		return
	if id == "interact":
		if _action == KEY_G:
			if is_instance_valid(trip) and trip.command(KEY_G): return
			for owner in [session.material_runtime(),session.keepsake_runtime()]:
				if is_instance_valid(owner) and owner.queue_key(KEY_G): return
		elif is_instance_valid(trip): trip.command(_action)
		return
	if not is_instance_valid(trip): return
	var keys := {"speargun":KEY_1,"net":KEY_2,"bell":KEY_3,"sonar":KEY_V,"case":KEY_C,"bottle":KEY_H}
	if id in TOOLS and trip.gear == TOOLS.find(id): trip.command(KEY_X)
	elif trip.command(keys[id]) and id in TOOLS: _pop(1)


func _select_bag(index: int) -> void:
	if session.switching or not _bag_panel.visible or index >= entries.size(): return
	_bag_selected = index
	confirming = false
	_pop(1)
	_refresh_bag()


func _discard_bag() -> void:
	if not _bag_panel.visible or session.switching or _bag_selected < 0: return
	if _bag_signature != session.dive_bag_signature():
		_refresh_bag()
		return
	if not confirming:
		confirming = true
		_pop(0)
		_refresh_bag()
		return
	var result: Dictionary = session.discard_bag_entry(_bag_selected)
	_bag_selected = -1
	confirming = false
	_refresh_bag()
	if not result.ok:
		_resume()
		_on_message(str(result.reason))
	else:
		_pop(2)


func _refresh_bag() -> void:
	if not is_instance_valid(session) or not session.has_method("dive_bag_entries"): return
	var signature := str(session.dive_bag_signature())
	if _bag_signature != signature:
		confirming = false
		_bag_selected = -1
		action_buttons.bag.pop()
	_bag_signature = signature
	var updated: Array = session.dive_bag_entries()
	if not _veil.visible:
		for i in updated.size():
			if i >= entries.size() or (entries[i].id == updated[i].id and entries[i].count < updated[i].count):
				loot_id = str(updated[i].id)
				loot_time = 0.84
				break
	entries = updated
	action_buttons.bag.amount = "%d/8" % entries.size()
	action_buttons.bag.queue_redraw()
	for i in 8:
		var b = _bag_buttons[i]
		b.disabled = i >= entries.size()
		b.icon_id = "" if b.disabled else entries[i].id
		b.amount = "" if b.disabled else str(entries[i].count)
		b.selected = i == _bag_selected
		b.queue_redraw()
	_bag_discard.disabled = _bag_selected < 0
	_bag_discard.tint = P.BLOOM if confirming else P.PAPER
	_bag_discard.text = "确认丢弃" if confirming else "丢弃整格"
	_bag_discard.queue_redraw()


func _open(page: String) -> void:
	if _veil.visible or get_tree().paused or session.switching: return
	var panel: Control = _menu if page == "pause" else _bag_panel
	get_tree().paused = true
	_sea.hide()
	if is_instance_valid(trip): trip.hud.hide()
	_veil.show()
	panel.show()
	_pop(2)
	if panel == _menu: menu_buttons.resume.grab_focus()
	else:
		_bag_selected = -1
		confirming = false
		_refresh_bag()
		if not entries.is_empty(): _bag_buttons[0].grab_focus()
	if _modal_motion: _modal_motion.kill()
	panel.scale = Vector2.ONE * 0.89
	_modal_motion = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_modal_motion.tween_property(panel,"scale",Vector2.ONE,0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _resume() -> void:
	if not _veil.visible: return
	get_tree().paused = false
	_menu.hide()
	_bag_panel.hide()
	_veil.hide()
	_sea.show()
	if is_instance_valid(trip) and trip.available(): trip.hud.show()
	_pop(0)


func _input(event: InputEvent) -> void:
	if not is_instance_valid(session) or session.switching: return
	if is_instance_valid(session.runtime) and session.runtime.get_meta("underwater_surface_debug_open",false): return
	if not (event is InputEventKey and event.pressed and not event.echo): return
	var code: int = event.keycode if event.keycode else event.physical_keycode
	if code not in [KEY_TAB,KEY_B,KEY_ESCAPE]: return
	if _veil.visible: _resume()
	elif not get_tree().paused: _open("pause" if code == KEY_ESCAPE else "bag")
	else: return
	get_viewport().set_input_as_handled()


func _surface() -> void:
	_resume()
	if is_instance_valid(session): session.surface()


func _on_message(message: String) -> void:
	if message in ["头灯 开启","头灯 关闭"]: return
	_notice.text = message
	_notice_left = 2.5


func _process(dt: float) -> void:
	if not is_instance_valid(session): return
	if get_viewport().get_visible_rect().size != _view_size: _layout()
	var frozen := bool(session.switching)
	if frozen: _resume()
	var map = session.runtime
	if not is_instance_valid(map): return
	if not is_instance_valid(trip): trip = map.get_node_or_null("ReefTrip")
	if not _veil.visible: _sea.visible = not map.get_meta("underwater_surface_debug_open", false)
	var auto := session.has_method("auto_surfacing") and bool(session.auto_surfacing())
	_surface_button.disabled = frozen
	_surface_button.text = "上浮中" if auto else "上浮"
	for b in menu_buttons.values(): b.disabled = frozen
	for id in action_buttons:
		var b = action_buttons[id]
		if id in HOME: b.visible = is_instance_valid(trip)
		b.disabled = frozen or (auto and id in HOME)
	if session.has_method("dive_bag_signature") and _bag_signature != session.dive_bag_signature(): _refresh_bag()
	if not get_tree().paused:
		_notice_left = maxf(0,_notice_left-dt)
		if loot_time > 0:
			loot_time = maxf(0,loot_time-dt)
			if loot_time == 0.0: action_buttons.bag.pop()
	_notice.visible = _notice_left > 0
	var air = map.get("air")
	_oxygen = air.ratio() if air else -1.0
	_lamp_on = bool(air.lamp) if air else false
	_depth = float(map.get("depth"))
	if session.has_method("gear_status"):
		gear = session.gear_status()
		danger = session.danger_status()
	_found = int(map.discovered_count()) if map.has_method("discovered_count") else 0
	_total = int(map.chest_count()) if map.has_method("chest_count") else 0
	zone = str(map.get("map_label"))
	if zone.is_empty(): zone = str(map.get("map_id"))
	_status = zone
	if not gear.is_empty(): _status += " · 装备 %d 级 · 限深 %d m · 预计 %d 秒" % [gear.level,gear.max_depth,gear.seconds_left]
	if _total: _status += " · 发现 %d/%d" % [_found,_total]
	if _oxygen >= 0 and _oxygen <= 0.30: _status += "\n氧气危急" if _oxygen <= 0.15 else "\n氧气偏低"
	_highlight(action_buttons.lamp,_lamp_on)
	if is_instance_valid(trip):
		for i in 3: _highlight(action_buttons[TOOLS[i]],trip.gear == i)
		var count := str(trip.salvage.reserve)
		if action_buttons.bottle.amount != count:
			action_buttons.bottle.amount = count
			action_buttons.bottle.queue_redraw()
	_update_action(frozen or auto or get_tree().paused)


func _highlight(b: Button, value: bool) -> void:
	if b.get("selected") != value:
		b.set("selected",value)
		b.queue_redraw()


func _update_action(blocked: bool) -> void:
	var b = action_buttons.interact
	_action = 0
	material_hint = ""
	if blocked:
		b.hide()
		return
	var icon := "hand"
	var title := ""
	var progress := -1.0
	if is_instance_valid(trip) and trip.available():
		var s = trip.salvage
		if s.active or trip.casting:
			title = "中断" if s.active else "收起"
			progress = s.progress if s.active else trip.elapsed / trip.TIMES[trip.gear]
			_action = KEY_X
		elif s.near:
			title = "拾取"
			if s.stations.has(s.near):
				var info: Dictionary = s.stations[s.near]
				if info.item == "vent":
					title = "补氧"
					icon = "vent"
				elif info.item == "nutrient_mud":
					title = "采营养泥"
				elif not info.open:
					title = "开箱"
					icon = "case"
				else: title = "取出"
			_action = KEY_G
	if not _action:
		for owner in [session.material_runtime(),session.keepsake_runtime()]:
			if is_instance_valid(owner) and not owner.pickup_hint().is_empty():
				material_hint = owner.pickup_hint()
				title = "采集" if "采集" in material_hint else "拾取"
				_action = KEY_G
				break
	if not _action and is_instance_valid(trip) and trip.available() and trip.focus and trip.reachable(trip.focus):
		var tool: int = trip.effective_gear()
		title = ["发射","撒网","摇铃"][tool]
		icon = TOOLS[tool]
		_action = KEY_J
	if not _action:
		b.hide()
		return
	b.visible = true
	b.keycap = OS.get_keycode_string(_action)
	b.tint = P.HONEY if _action == KEY_G else P.PAPER
	b.icon_id = icon
	b.progress = progress
	b.caption = title
	b.queue_redraw()


static func air_color(ratio: float) -> Color:
	if ratio < 0.0: return Color.WHITE
	if ratio <= 0.15: return Color("#D4573F")
	if ratio <= 0.30: return Color("#E08B4A")
	return Color.WHITE


func presentation_snapshot() -> Dictionary:
	return {"oxygen": _oxygen,"depth":_depth,"lamp_on":_lamp_on,"found":_found,"total":_total,
		"text":_status,"color":air_color(_oxygen),"paused":get_tree().paused,"menu_open":_menu.visible,
		"bag_open":_bag_panel.visible,"action":_action}


func _pop(id: int) -> void:
	if _sounds.is_empty(): return
	_voice.stream = _sounds[id]
	_voice.play()


func _pop_sound(pitch: float) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.mix_rate = 22050
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	var pcm := PackedByteArray()
	pcm.resize(5292)
	for i in 2646:
		var t := i/22050.0
		var value := sin(TAU*pitch*t*(1.0+2.1*t))*exp(-40*t)*minf(1,t*300)
		pcm.encode_s16(i*2,roundi(value*19000))
	sound.data = pcm
	return sound
