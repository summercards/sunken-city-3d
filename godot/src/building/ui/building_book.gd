extends Control
## Concise recipe cards; content and material costs are read from the build catalog.
const Catalog=preload("res://src/building/building_catalog.gd")
const Card=preload("res://src/building/ui/recipe_card.gd")
const Cozy = preload("res://src/ui/cozy_ui.gd")
const Icon=preload("res://src/ui/project_icon.gd")
signal selected(recipe: String)
signal closed
signal home_changed
var home_summary: Callable
var _home_supplies: Label
var start_measure: Callable
var estate_query: Callable
var estate_build: Callable
var estate_repay: Callable
var estate_active := false
var estate_tab: Button
var estate_page := preload("res://src/building/ui/estate_page.gd").new()
var home_query: Callable
var home_command: Callable
var home_active := false
var grove_query: Callable
var grove_command: Callable
var grove_observe: Callable
var grove_active := false
var _grove := preload("res://src/building/ui/grove_page.gd").new()
var _home_tab: Button
var _build_tab: Button
var _home_page: Control
var _home_message: Label
var _home_rows: Array[Panel] = []
var _last_command := -1
var _poll := 0.0
var font: Font=Cozy.ui_font()
var inventory_query: Callable
var recipe_access: Callable
var _recipe_hint: Callable
var _next_note: Label
var _sketch := preload("res://src/building/ui/harbor_note.gd").new()
var recipe_buttons: Dictionary={}
var cards: Dictionary={}
var counts: Label
var page_label: Label
var page:=0
# Keep the original keys used by the keyboard router and recipe bindings.
# "all" is now the whole construction section, "decoration" the whole facilities section.
var category:="all"
const FACILITY_TABS := ["decoration","living","lamps","utilities"]
const FACILITY_ORDER := [
	"cottage_bed","cottage_sofa","cottage_kitchen","cottage_lantern","cottage_paint",
	"cottage_solar","cottage_purifier","table","stool","oil_lamp"
]
var category_buttons: Dictionary={}
const PER_PAGE:=10
var _visible_cards: Array[Button]=[]
var _last_focus: Button
var _previous: Button
var _next: Button

func recipe_reason(kind: String) -> String:
	return str(recipe_access.call(kind)) if recipe_access.is_valid() else ""

func set_recipe_hint(query: Callable) -> void:
	_recipe_hint = query
	if is_visible_in_tree(): refresh()

func restore_focus() -> void:
	if not is_visible_in_tree(): return
	if home_active:
		_build_tab.grab_focus()
		return
	if is_instance_valid(_last_focus) and _last_focus.is_visible_in_tree() and not _last_focus.disabled:
		_last_focus.grab_focus()
	elif not _visible_cards.is_empty(): _visible_cards[0].grab_focus()
	else: category_buttons[category].grab_focus()

func handle_key(event: InputEventKey) -> bool:
	var code: int=event.physical_keycode if event.physical_keycode else event.keycode
	if not event.pressed or event.echo: return true
	if home_active:
		return _home_key(code, event.shift_pressed)
	if code in [KEY_PAGEUP,KEY_PAGEDOWN]:
		page+=-1 if code==KEY_PAGEUP else 1
		refresh();restore_focus();return true
	var focus:=get_viewport().gui_get_focus_owner()
	if focus==null or not is_ancestor_of(focus):
		restore_focus();focus=get_viewport().gui_get_focus_owner()
	if code in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]:
		if focus is Button and not focus.disabled: focus.pressed.emit()
		return true
	var categories := category_buttons.values().filter(func(item: Button): return item.visible)
	var rows: Array=[categories,_visible_cards.slice(0,5),_visible_cards.slice(5),[_previous,_next,recipe_buttons.move,recipe_buttons.remove]]
	var tabs := [_home_tab,estate_tab].filter(func(button: Button): return button.visible)
	if not tabs.is_empty(): rows.push_front(tabs)
	rows=rows.filter(func(row: Array): return not row.is_empty())
	for y in rows.size():
		var x: int=rows[y].find(focus)
		if x<0: continue
		if code in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D,KEY_TAB]:
			var offset: int=-1 if code in [KEY_LEFT,KEY_A] or (code==KEY_TAB and event.shift_pressed) else 1
			rows[y][posmod(x+offset,rows[y].size())].grab_focus()
		elif code in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
			var next_y: int=posmod(y+(-1 if code in [KEY_UP,KEY_W] else 1),rows.size())
			rows[next_y][mini(x,rows[next_y].size()-1)].grab_focus()
		return true
	if code in [KEY_DOWN,KEY_S,KEY_TAB]: restore_focus()
	return true
signal return_to_notes
var from_notes := false
var _book_title: Label

func _ready() -> void:
	set_meta("cozy_skip",true);size=Vector2(940,700);mouse_filter=Control.MOUSE_FILTER_STOP
	_book_title = _label("建造手册",Vector2(40,10),40)
	_book_title.add_theme_color_override("font_color",Color("#275b56"))
	_sketch.name = "HarborNote"
	add_child(_sketch)
	_sketch.setup()
	_next_note = _label("",Vector2(465,10),19)
	_next_note.name = "RecipeNote"
	_next_note.size = Vector2(438,59)
	_next_note.max_lines_visible = 2
	_next_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_next_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_next_note.add_theme_color_override("font_color",Cozy.TEAL.darkened(.34))
	# HUD owns the single close control and routes it to BuildingController.
	var labels: Array[String]=["建造","设施","平台与码头","墙体与屋顶","种植","室内起居","灯饰与花木","水电与工具"]
	var keys: Array[String]=["all","decoration","platform","structure","planting","living","lamps","utilities"]
	for i in labels.size():
		var key: String=keys[i]
		var node:=_button(labels[i],Vector2(38+i*178,78),Vector2(168,40))
		node.pressed.connect(func(): category=key;page=0;refresh());category_buttons[key]=node
	for kind: String in Catalog.RECIPES:
		var entry: Dictionary=Catalog.RECIPES[kind]
		var node:=Card.new();node.configure(kind,str(entry.name),_cost_text(kind),font);node.hide();add_child(node)
		node.pressed.connect(func(): selected.emit(kind));cards[kind]=node;recipe_buttons[kind]=node
		node.focus_entered.connect(func(): _last_focus=node)
	_previous=_button("‹",Vector2(38,637),Vector2(40,36));_previous.pressed.connect(func(): page=maxi(0,page-1);refresh();restore_focus())
	_next=_button("›",Vector2(236,637),Vector2(40,36));_next.pressed.connect(func(): page+=1;refresh();restore_focus())
	page_label=_label("",Vector2(82,642),19);page_label.size=Vector2(150,24);page_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var move:=_button("搬移",Vector2(644,637),Vector2(116,36));move.pressed.connect(func(): selected.emit("move"));recipe_buttons.move=move
	var remove:=_button("拆除",Vector2(774,637),Vector2(130,36));remove.pressed.connect(func(): selected.emit("remove"));recipe_buttons.remove=remove
	counts=_label("",Vector2(277,642),18)
	counts.size = Vector2(365,34)
	counts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counts.add_theme_color_override("font_color",Color("#376762"))
	_home_tab = _button("家园培育", Vector2(240,15), Vector2(137,50), self)
	_home_tab.name = "HomeTab"
	_home_tab.pressed.connect(show_home)
	estate_tab = _button("潮汐小筑图纸", Vector2(388,15), Vector2(176,50), self)
	estate_tab.name = "EstateTab"
	(estate_tab.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Color("#f8cb76")
	estate_tab.pressed.connect(show_estate)
	add_child(estate_page)
	estate_page.setup(self)
	estate_page.submit.pressed.connect(_review_estate)
	estate_page.borrow.pressed.connect(_review_estate_borrow)
	estate_page.repay.pressed.connect(_repay_estate)
	estate_page.cancel.pressed.connect(_cancel_estate)
	estate_page.confirm.pressed.connect(_submit_estate)
	_build_tab = _button("自由建造", Vector2(240,15), Vector2(204,50), self)
	_build_tab.name = "BuildTab"
	_build_tab.pressed.connect(_back_from_home)
	_home_page = Control.new()
	_home_page.name = "HomePage"
	_home_page.position = Vector2(38,76)
	_home_page.size = Vector2(866,610)
	add_child(_home_page)
	_label("家园培育", Vector2(0,0), 24, _home_page)
	_home_supplies = _label("", Vector2(6,460), 20, _home_page)
	_home_supplies.size = Vector2(854,96)
	_home_supplies.max_lines_visible = 3
	_home_supplies.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_home_supplies.add_theme_color_override("font_color", Cozy.TEAL.darkened(.34))
	_home_message = _label("", Vector2(0,564), 19, _home_page)
	_home_message.size = Vector2(866,42)
	_home_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_home_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_grove)
	_grove.setup(self)
	_grove.submit.pressed.connect(_submit_grove)
	_grove.observe.pressed.connect(func():
		if not grove_active or _grove.observe.disabled or not grove_observe.is_valid(): return
		if _last_command == Engine.get_process_frames(): return
		_last_command = Engine.get_process_frames()
		grove_observe.call())
	visibility_changed.connect(_on_book_visibility)
	refresh()

func _on_book_visibility() -> void:
	if not visible:
		from_notes = false
		home_active = false
		estate_active = false
		estate_page.reset()
		grove_active = false
		_grove.hide()
		_home_message.text = ""
		set_process(false)
	else:
		refresh()

func show_estate() -> void:
	if not estate_query.is_valid() or home_active or not is_visible_in_tree(): return
	estate_page.reset()
	estate_active = true
	home_active = true
	refresh()
	restore_focus()

func _review_estate() -> void:
	if not estate_active or estate_page.confirming or estate_page.submit.disabled: return
	if _last_command == Engine.get_process_frames(): return
	_last_command = Engine.get_process_frames()
	if estate_page.measuring:
		if start_measure.is_valid(): start_measure.call()
		return
	estate_page.begin_review(false)
	refresh()
	if estate_page.confirming: estate_page.cancel.grab_focus()
	else: restore_focus()

func _review_estate_borrow() -> void:
	if not estate_active or estate_page.confirming or estate_page.borrow.disabled: return
	if _last_command == Engine.get_process_frames(): return
	_last_command = Engine.get_process_frames()
	estate_page.begin_review(true)
	refresh()
	if estate_page.confirming: estate_page.cancel.grab_focus()
	else: restore_focus()

func _repay_estate() -> void:
	if not estate_active or estate_page.confirming or estate_page.repay.disabled or not estate_repay.is_valid(): return
	if _last_command == Engine.get_process_frames(): return
	_last_command = Engine.get_process_frames()
	var result: Dictionary = estate_repay.call()
	if not estate_active: return
	refresh()
	estate_page.feedback(result)
	restore_focus()

func _cancel_estate() -> void:
	if not estate_active or not estate_page.confirming: return
	estate_page.reset()
	refresh()
	if not estate_page.submit.disabled: estate_page.submit.grab_focus()
	else: restore_focus()

func _submit_estate() -> void:
	if not estate_active or not estate_page.confirming: return
	if _last_command == Engine.get_process_frames(): return
	_last_command = Engine.get_process_frames()
	# Re-read the quote before spending. Never accept a different phase silently.
	refresh()
	if not estate_page.confirming or estate_page.confirm.disabled: return
	var borrow_materials: bool = estate_page.borrowing
	estate_page.reset()
	var result: Dictionary = estate_build.call(borrow_materials)
	if not estate_active: return
	refresh()
	estate_page.feedback(result)
	restore_focus()

func show_home() -> void:
	if not home_query.is_valid() or home_active: return
	var rows: Array = home_query.call()
	if rows.is_empty(): return
	home_active = true
	_home_message.text = ""
	show()
	refresh()
	restore_focus()

func show_build() -> void:
	var was_estate := estate_active
	estate_active = false
	home_active = false
	estate_page.reset()
	refresh()
	if was_estate and estate_tab.visible: estate_tab.grab_focus()
	else: restore_focus()

func show_grove(notebook := false) -> void:
	if not home_active or estate_active or not grove_query.is_valid(): return
	from_notes = notebook
	grove_active = true
	refresh()
	restore_focus()

func _back_from_home() -> void:
	if estate_active and estate_page.confirming:
		_cancel_estate()
		return
	if from_notes and grove_active:
		return_to_notes.emit()
		return
	if not grove_active:
		show_build()
		return
	grove_active = false
	refresh()
	for i in _home_rows.size():
		var action: Button = _home_rows[i].get_node("HomeAction%d" % i)
		if action.is_visible_in_tree() and not action.disabled and action.get_meta("project") == "grove":
			action.grab_focus()
			return
	restore_focus()

func _submit_grove() -> void:
	if not grove_active or _grove.submit.disabled or not grove_command.is_valid(): return
	if _last_command == Engine.get_process_frames(): return
	_last_command = Engine.get_process_frames()
	var result: Dictionary = grove_command.call(_grove.target)
	if not grove_active: return
	refresh()
	if not grove_active: return
	if result.get("ok",false):
		_grove.observe.grab_focus()
	else:
		_grove.message.text = str(result.message)

func _home_buttons() -> Array[Button]:
	var buttons: Array[Button] = [_build_tab]
	if estate_active:
		for action: Button in [estate_page.submit,estate_page.borrow,estate_page.repay,estate_page.cancel,estate_page.confirm]:
			if action.visible and not action.disabled: buttons.append(action)
		return buttons
	if grove_active and not _grove.observe.disabled: buttons.append(_grove.observe)
	if grove_active and not _grove.submit.disabled: buttons.append(_grove.submit)
	for i in _home_rows.size():
		var button: Button = _home_rows[i].get_node("HomeAction%d" % i)
		if button.is_visible_in_tree() and not button.disabled:
			buttons.append(button)
	return buttons

func _restore_project(project: String) -> void:
	for action in _home_buttons():
		if project != "" and action.get_meta("project","") == project:
			action.grab_focus()
			return
	# Lost or blocked actions fall back to a safe, non-spending option.
	_build_tab.grab_focus()

func _home_key(code: int, shift: bool) -> bool:
	if code == KEY_ESCAPE:
		_back_from_home()
		return true
	var buttons := _home_buttons()
	var index := buttons.find(get_viewport().gui_get_focus_owner())
	if index < 0:
		_build_tab.grab_focus()
	elif code in [KEY_UP, KEY_LEFT, KEY_W, KEY_A, KEY_DOWN, KEY_RIGHT, KEY_S, KEY_D, KEY_TAB]:
		var back := code in [KEY_UP, KEY_LEFT, KEY_W, KEY_A] or (code == KEY_TAB and shift)
		buttons[posmod(index + (-1 if back else 1), buttons.size())].grab_focus()
	elif code in [KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_SPACE]:
		buttons[index].pressed.emit()
	return true

func _make_home_row(index: int) -> Panel:
	var panel := Panel.new()
	panel.name = "Project%d" % index
	panel.position = Vector2(0, 43 + index * 130)
	panel.size = Vector2(866,120)
	var paper := Cozy.surface(Cozy.CREAM,22)
	paper.set_border_width_all(2)
	paper.shadow_size = 3
	paper.shadow_color = Color("#6046291f")
	panel.add_theme_stylebox_override("panel", paper)
	_home_page.add_child(panel)
	var icon := Icon.new()
	icon.name = "Icon"
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position = Vector2(16,23)
	icon.size = Vector2(74,74)
	panel.add_child(icon)
	_label("", Vector2(106,9), 24, panel).name = "Title"
	var detail := _label("", Vector2(106,44), 19, panel)
	detail.name = "Detail"
	detail.size = Vector2(532,66)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.max_lines_visible = 3
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var action := _button("", Vector2(654,36), Vector2(192,48), panel)
	action.name = "HomeAction%d" % index
	action.pressed.connect(_submit_home.bind(action))
	_home_rows.append(panel)
	return panel

func _render_home(rows: Array) -> void:
	if home_summary.is_valid(): _home_supplies.text = home_summary.call()
	var compact := rows.size() == 4
	_home_supplies.position.y = 482 if compact else 460
	_home_supplies.size.y = 78 if compact else 96
	for i in maxi(rows.size(), _home_rows.size()):
		var panel := _home_rows[i] if i < _home_rows.size() else _make_home_row(i)
		panel.visible = i < rows.size()
		if not panel.visible: continue
		panel.position.y = 43 + i * (108 if compact else 130)
		panel.size.y = 102 if compact else 120
		panel.get_node("Icon").position.y = 14 if compact else 23
		panel.get_node("Detail").position.y = 40 if compact else 44
		panel.get_node("Detail").max_lines_visible = 2 if compact else 3
		var row: Dictionary = rows[i]
		panel.get_node("Icon").set_kind(str(row.icon))
		panel.get_node("Title").text = str(row.title)
		var detail := str(row.detail)
		if str(row.blocked) != "": detail += "\n" + str(row.blocked)
		panel.get_node("Detail").text = detail
		panel.tooltip_text = detail
		var action: Button = panel.get_node("HomeAction%d" % i)
		action.position.y = 27 if compact else 36
		action.set_meta("project", str(row.id))
		action.text = str(row.action)
		action.disabled = str(row.blocked) != "" or not home_command.is_valid()
		action.mouse_default_cursor_shape = CURSOR_ARROW if action.disabled else CURSOR_POINTING_HAND
		action.tooltip_text = str(row.blocked)

func _submit_home(action: Button) -> void:
	if not home_active or not action.is_visible_in_tree() or action.disabled: return
	if not home_command.is_valid() or _last_command == Engine.get_process_frames(): return
	_last_command = Engine.get_process_frames()
	var result: Dictionary = home_command.call(str(action.get_meta("project")))
	if not home_active: return
	refresh()
	_home_message.text = str(result.message)
	if home_active and not grove_active and action.disabled and action.has_focus(): restore_focus()

func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0: return
	_poll = 0.5
	if not is_visible_in_tree(): return
	if home_active: refresh()
	else: _update_stock()

func _update_stock() -> void:
	var stock: Dictionary = inventory_query.call() if inventory_query.is_valid() else {}
	var ready := 0
	for card in _visible_cards:
		card.set_stock(stock)
		if not card.shortage: ready += 1
	counts.text = "背包 / 所需    ·    本页备齐 %d 款" % ready

func _cost_text(kind: String) -> String:
	var parts: Array[String]=[]
	for id in Catalog.RECIPES[kind].cost:
		parts.append("%s ×%d"%[preload("res://src/inventory/item_db.gd").label(id),Catalog.RECIPES[kind].cost[id]])
	return "  ".join(parts)
func _section(kind: String) -> String:
	if Catalog.is_platform(kind): return "platform"
	if Catalog.role(kind) == "planter": return "planting"
	if Catalog.category(kind) != Catalog.CATEGORY_DECORATION: return "structure"
	match kind:
		"cottage_solar","cottage_purifier","cottage_paint","water_barrel": return "utilities"
		"cottage_lantern","oil_lamp","lamp_post","windmill","flag","wind_chime","flower_pot": return "lamps"
		_: return "living"

func _rank(kind: String) -> int:
	if Catalog.is_platform(kind): return 0
	if Catalog.role(kind) == "planter": return 2
	if Catalog.category(kind) != Catalog.CATEGORY_DECORATION: return 1
	var index := FACILITY_ORDER.find(kind)
	return index if index >= 0 else FACILITY_ORDER.size()

func _label(value: String,pos: Vector2,pixels: int,parent: Node=null) -> Label:
	var node:=Label.new();node.text=value;node.position=pos;node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_override("font",font);node.add_theme_font_size_override("font_size",pixels)
	node.add_theme_color_override("font_color",Cozy.INK);(self if parent==null else parent).add_child(node);return node
func _button(value: String,pos: Vector2,extent: Vector2,parent: Node=null) -> Button:
	var node := Button.new()
	node.text = value
	node.position = pos
	node.focus_mode = Control.FOCUS_ALL
	# Fixed-size catalog controls share the HUD capsule, focus ring and motion.
	var compact := extent.y < 44
	Cozy.style_tree(node,compact)
	node.add_theme_font_size_override("font_size",20 if compact else 24)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var style := node.get_theme_stylebox(state) as StyleBoxFlat
		style.set_corner_radius_all(int(extent.y*.5))
		style.content_margin_left = 6
		style.content_margin_right = 6
		style.content_margin_top = 0
		style.content_margin_bottom = 0
	node.custom_minimum_size = extent
	node.size = extent
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	(self if parent==null else parent).add_child(node)
	if parent==null: node.focus_entered.connect(func(): _last_focus=node)
	return node

func refresh() -> void:
	if counts==null: return
	var focus := get_viewport().gui_get_focus_owner()
	var had_focus := home_active and focus != null and is_ancestor_of(focus)
	var project := str(focus.get_meta("project","")) if had_focus else ""
	var rows: Array = home_query.call() if home_query.is_valid() else []
	if rows.is_empty() and not estate_active: home_active = false
	var report: Dictionary = grove_query.call() if home_active and grove_active and grove_query.is_valid() else {}
	grove_active = not report.is_empty()
	_grove.visible = grove_active
	_book_title.text = "潮汐小筑" if estate_active else ("屋顶家书" if grove_active else "建造手册")
	_build_tab.text = ("返回笔记" if from_notes else "返回家园培育") if grove_active else "自由建造"
	_home_tab.visible = not home_active and not rows.is_empty()
	_build_tab.visible = home_active
	estate_tab.visible = not home_active and estate_query.is_valid()
	estate_tab.position.x = 388 if _home_tab.visible else 240
	var crowded := estate_tab.visible and _home_tab.visible
	_next_note.position = Vector2(578,3) if crowded else Vector2(445,8)
	_next_note.size = Vector2(329,70) if crowded else Vector2(459,61)
	_next_note.max_lines_visible = 3 if crowded else 2
	_next_note.add_theme_font_size_override("font_size",17 if crowded else 19)
	_next_note.text = str(_recipe_hint.call()) if not home_active and _recipe_hint.is_valid() else ""
	_next_note.visible = not _next_note.text.is_empty()
	var show_projects := home_active and not grove_active and not estate_active
	if _home_page.visible != show_projects or estate_page.visible != estate_active:
		_home_page.visible = show_projects
		estate_page.visible = estate_active
		home_changed.emit()
	set_process(visible)
	queue_redraw()
	for node in category_buttons.values() + [_previous,_next,page_label,counts,recipe_buttons.move,recipe_buttons.remove]:
		node.visible = not home_active
	if home_active:
		_sketch.hide()
		for card in _visible_cards: card.hide()
		_visible_cards.clear()
		if estate_active:
			var quote: Dictionary = estate_query.call() if estate_query.is_valid() else {}
			var stock: Dictionary = inventory_query.call() if inventory_query.is_valid() else {}
			estate_page.render(quote,stock,estate_build.is_valid())
		elif grove_active:
			_grove.render(report)
		else:
			_render_home(rows)
		if had_focus and (not _home_buttons().has(focus) or str(focus.get_meta("project","")) != project):
			_restore_project(project)
		return
	var groups := {"all":[]}
	for kind: String in Catalog.RECIPES:
		cards[kind].hide()
		if not Catalog.enabled(kind) or recipe_reason(kind) != "": continue
		var group := _section(kind)
		var section := "decoration" if group in FACILITY_TABS else "all"
		if not groups.has(section): groups[section]=[]
		if not groups.has(group): groups[group]=[]
		groups[section].append(kind)
		groups[group].append(kind)
	if not groups.has(category):
		category = "decoration" if category in FACILITY_TABS and groups.has("decoration") else "all"
		page = 0
	var facilities := category in FACILITY_TABS
	var visible_groups := 0
	for key in category_buttons:
		var tab: Button = category_buttons[key]
		var section_tab: bool = key in ["all","decoration"]
		tab.visible = groups.has(key) and (section_tab or facilities == (key in FACILITY_TABS))
		if not tab.visible: continue
		tab.position.x = 38 + visible_groups*178
		visible_groups += 1
		var is_selected: bool = key == category or (section_tab and facilities == (key == "decoration"))
		var pill := tab.get_theme_stylebox("normal") as StyleBoxFlat
		if section_tab:
			tab.text = ("建造" if key=="all" else "设施") + "  ·  %d" % groups[key].size()
			pill.bg_color = Color("#286f65") if is_selected else Color("#bfdcd2")
		else:
			pill.bg_color = Cozy.GOLD if is_selected else Color("#f0e3c7")
		var ink := Color("#fffcef") if section_tab and is_selected else Cozy.INK
		tab.add_theme_color_override("font_color",ink)
		tab.add_theme_color_override("font_focus_color",ink)
	var filtered: Array[String]=[]
	filtered.assign(groups[category])
	var ordered: Array=[]
	for i in filtered.size(): ordered.append({"kind":filtered[i],"rank":_rank(filtered[i]),"order":i})
	ordered.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return a.rank<b.rank if a.rank!=b.rank else a.order<b.order)
	filtered.assign(ordered.map(func(item: Dictionary) -> String: return str(item.kind)))
	var pages:=maxi(1,ceili(filtered.size()/float(PER_PAGE)));page=clampi(page,0,pages-1)
	_visible_cards.clear()
	for j in mini(PER_PAGE,filtered.size()-page*PER_PAGE):
		var card: Button=cards[filtered[page*PER_PAGE+j]];card.place(Vector2(38+(j%5)*176,145+floori(j/5.0)*233));card.show()
		_visible_cards.append(card)
		card.image.request_image()
	page_label.text="%d / %d"%[page+1,pages]
	_update_stock()
	_sketch.present(_visible_cards.size(),category,page==0)
	# Repacking temporarily hides every card, including one still allowed.
	if focus != null and is_ancestor_of(focus) and not focus.has_focus():
		restore_focus()

func _draw() -> void:
	# A soft, cloth-backed field book with brass binding rings.
	var cloth := Cozy.surface(Color("#35786d"),25)
	cloth.shadow_size=8
	cloth.shadow_offset=Vector2(1,7)
	draw_style_box(cloth,Rect2(-6,-4,952,712))
	draw_style_box(Cozy.surface(Color("#d7b985"),24),Rect2(0,4,940,700))
	draw_style_box(Cozy.surface(Color("#fff6e2"),23),Rect2(0,0,940,700))
	draw_line(Vector2(26,21),Vector2(26,680),Color("#ead7b2"),1.5)
	for i in 9:
		var y := 50+i*75
		draw_circle(Vector2(13,y),6,Color("#937657"),true,-1,true)
		draw_line(Vector2(-7,y+1),Vector2(13,y+1),Color("#b08149"),7,true)
		draw_line(Vector2(-7,y-1),Vector2(13,y-1),Color("#ffe5a0"),3,true)
	if not home_active:
		for x in range(40,895,12):
			draw_line(Vector2(x,620),Vector2(x+6,620),Color("#d2bc99"),1.7)
		# A pair of folded leaves by the title.
		draw_colored_polygon([Vector2(209,44),Vector2(212,32),Vector2(228,24),Vector2(224,39)],Color("#669766"))
		draw_colored_polygon([Vector2(209,46),Vector2(221,43),Vector2(232,48),Vector2(220,53)],Color("#94b65f"))
