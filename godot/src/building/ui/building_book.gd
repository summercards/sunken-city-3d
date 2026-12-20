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
var recipe_buttons: Dictionary={}
var cards: Dictionary={}
var counts: Label
var page_label: Label
var page:=0
var category:="all"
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
	if _home_tab.visible: rows.push_front([_home_tab])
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
	_book_title = _label("建造手册",Vector2(38,10),40)
	_next_note = _label("",Vector2(465,10),19)
	_next_note.name = "RecipeNote"
	_next_note.size = Vector2(438,59)
	_next_note.max_lines_visible = 2
	_next_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_next_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_next_note.add_theme_color_override("font_color",Cozy.TEAL.darkened(.34))
	# HUD owns the single close control and routes it to BuildingController.
	var labels: Array[String]=["全部","拼接平台","框架结构","生活摆件","种植"]
	var keys: Array[String]=["all","platform","structure","decoration","planting"]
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
	counts=_label("",Vector2(323,643),18)
	_home_tab = _button("家园培育", Vector2(240,15), Vector2(204,50), self)
	_home_tab.name = "HomeTab"
	_home_tab.pressed.connect(show_home)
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
		grove_active = false
		_grove.hide()
		_home_message.text = ""
		set_process(false)
	else:
		refresh()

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
	home_active = false
	refresh()
	restore_focus()

func show_grove(notebook := false) -> void:
	if not home_active or not grove_query.is_valid(): return
	from_notes = notebook
	grove_active = true
	refresh()
	restore_focus()

func _back_from_home() -> void:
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
	if home_active and is_visible_in_tree(): refresh()
func _cost_text(kind: String) -> String:
	var parts: Array[String]=[]
	for id in Catalog.RECIPES[kind].cost:
		parts.append("%s ×%d"%[preload("res://src/inventory/item_db.gd").label(id),Catalog.RECIPES[kind].cost[id]])
	return "  ".join(parts)
## Reading order of the combined page: platform, frame, furniture, planting.
func _rank(kind: String) -> int:
	if Catalog.is_platform(kind): return 0
	if Catalog.category(kind)==Catalog.CATEGORY_STRUCTURE: return 1
	if Catalog.is_furnishing(kind) and Catalog.role(kind)=="planter": return 3
	return 2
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
	if rows.is_empty(): home_active = false
	var report: Dictionary = grove_query.call() if home_active and grove_active and grove_query.is_valid() else {}
	grove_active = not report.is_empty()
	_grove.visible = grove_active
	_book_title.text = "屋顶家书" if grove_active else "建造手册"
	_build_tab.text = ("返回笔记" if from_notes else "返回家园培育") if grove_active else "自由建造"
	_home_tab.visible = not home_active and not rows.is_empty()
	_build_tab.visible = home_active
	_next_note.text = str(_recipe_hint.call()) if not home_active and _recipe_hint.is_valid() else ""
	_next_note.visible = not _next_note.text.is_empty()
	if _home_page.visible != (home_active and not grove_active):
		_home_page.visible = home_active and not grove_active
		home_changed.emit()
	set_process(home_active)
	for node in category_buttons.values() + [_previous,_next,page_label,counts,recipe_buttons.move,recipe_buttons.remove]:
		node.visible = not home_active
	if home_active:
		for card in _visible_cards: card.hide()
		_visible_cards.clear()
		if grove_active:
			_grove.render(report)
		else:
			_render_home(rows)
		if had_focus and (not _home_buttons().has(focus) or str(focus.get_meta("project","")) != project):
			_restore_project(project)
		return
	var groups := {"all":[]}
	for kind: String in Catalog.RECIPES:
		var entry: Dictionary=Catalog.RECIPES[kind];cards[kind].hide()
		if not Catalog.enabled(kind) or recipe_reason(kind) != "": continue
		# Two content classes: platforms (legacy boards and both rafts) join
		# edge to edge; frames and loose furniture stand on them.
		var group: String="platform" if Catalog.is_platform(kind) else str(entry.get("group","planting"))
		groups.all.append(kind)
		if not groups.has(group): groups[group]=[]
		groups[group].append(kind)
	var visible_groups := 0
	for key in category_buttons:
		var tab: Button = category_buttons[key]
		tab.visible = groups.has(key)
		if tab.visible:
			tab.position.x = 38 + visible_groups*178
			visible_groups += 1
	if not groups.has(category): category="all";page=0
	var filtered: Array[String]=[]
	filtered.assign(groups[category])
	# "All" reads bottom-up: the platforms come first, then the frames and the
	# furniture that stand on them. Catalog order alone mixed a raft between
	# two beds and made the two classes look like three.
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
	counts.text=""
	for key in category_buttons:
		var node: Button=category_buttons[key];node.modulate=Color.WHITE if key==category else Color(.83,.83,.75)
	# Repacking temporarily hides every card, including one still allowed.
	if focus != null and is_ancestor_of(focus) and not focus.has_focus():
		restore_focus()

func _draw() -> void:
	var shadow:=StyleBoxFlat.new();shadow.bg_color=Color(.22,.25,.16,.2);shadow.set_corner_radius_all(27)
	draw_style_box(shadow,Rect2(7,9,940,700))
	var paper:=StyleBoxFlat.new();paper.bg_color=Color("#e9e5c8");paper.set_corner_radius_all(24);paper.set_border_width_all(2);paper.border_color=Color("#faf6df")
	draw_style_box(paper,Rect2(0,0,940,700))
	# Gentle paper grain, generated as vector flecks so it scales with the menu.
	for i in 180:
		var point:=Vector2(18+fmod(i*73.7,904),14+fmod(i*127.3,672))
		draw_circle(point,.7,Color(.69,.67,.42,.10),true,-1,true)
