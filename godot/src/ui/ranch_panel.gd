extends Control
## 顶层牧场的投料与领取共用一张纸。只保留选择与回执，不在界面内推进日历或扣料。
signal closed

const Clock := preload("res://src/time/world_clock.gd")
const Cozy := preload("res://src/ui/cozy_ui.gd")
const Paper := preload("res://src/ui/island_paper.gd")
const CloseButton := preload("res://src/ui/close_button.gd")
const Icon := preload("res://src/ui/icon_tile.gd")
const Items := preload("res://src/inventory/item_db.gd")
const LEAF := Color("#2b7464")
const SLOT := Color("#f1ead5")

var _query: Callable
var _command: Callable
var _selected := ""
var _action := ""
var _after_claim := false
var _sheet := Control.new()
var _paper := Paper.new()
var _close := CloseButton.new()
var _submit := Button.new()
var _tiles: Array[Button] = []
var _water: Label
var _title: Label
var _transfer: Label
var _usage: Label
var _feedback: Label
var _strip := Panel.new()
var _refresh_left := 0.0
var _last_state := {}
var _activation_frame := -1

func _init() -> void:
	name = "RanchPanel"
	set_meta("cozy_skip", true)
	hide()

func _ready() -> void:
	set_process(false)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# HUD owns the shared backdrop. This full-screen control shields world clicks.
	mouse_filter = MOUSE_FILTER_STOP
	add_child(_sheet)
	_sheet.mouse_filter = MOUSE_FILTER_STOP
	_sheet.add_child(_paper)
	_paper.outset = Cozy.PAPER_OUTSET
	_paper.stitched = true
	_label(_sheet, "顶层牧场", 36, LEAF).position = Vector2(45, 28)
	_label(_sheet, "温室留种，风车制肥。每天共用一份水。", 21).position = Vector2(45, 87)
	_water = _label(_sheet, "", 21, LEAF)
	_water.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_strip.add_theme_stylebox_override("panel", Cozy.surface(Color("#dfefd7"), 28))
	_sheet.add_child(_strip)
	_title = _label(_strip, "", 26, LEAF)
	_title.position = Vector2(25, 16)
	_transfer = _label(_strip, "", 23)
	_transfer.position = Vector2(25, 62)
	_usage = _label(_strip, "", 19, LEAF)
	_usage.position = Vector2(25, 107)
	_submit.name = "Submit"
	_style_button(_submit, Cozy.GOLD)
	_submit.size = Vector2(208, 62)
	_submit.pressed.connect(_perform)
	_strip.add_child(_submit)
	_feedback = _label(_sheet, "", 21)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_close.name = "Close"
	add_child(_close)
	_close.pressed.connect(close)
	resized.connect(_layout)

func open(query: Callable, command: Callable) -> void:
	_query = query
	_command = command
	_selected = ""
	_after_claim = false
	_feedback.text = ""
	_activation_frame = Engine.get_process_frames()
	show()
	_render(_query.call())
	set_process(true)
	_restore_focus()

func _restore_focus() -> void:
	if _action == "claim" and not _submit.disabled:
		_submit.grab_focus()
	else:
		for tile in _tiles:
			if not tile.disabled and str(tile.get_meta("recipe")) == _selected:
				tile.grab_focus()
				return
		_close.grab_focus()

func close() -> void:
	if not visible: return
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused): focused.release_focus()
	hide()
	set_process(false)
	_query = Callable()
	_command = Callable()
	closed.emit()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _paper.get_global_rect().has_point(event.global_position):
			accept_event()
			close()

## Keyboard dispatch belongs to HUD.owned_modal_input. Mouse activation and
## keyboard activation use the same buttons, focus order and service command.
func handle_input(event: InputEvent) -> bool:
	if not visible or not event is InputEventKey or not event.pressed: return false
	if event.echo: return true
	var key: int = event.physical_keycode if event.physical_keycode else event.keycode
	if key == KEY_ESCAPE:
		close()
		return true
	var choices: Array[Button] = []
	for tile in _tiles:
		if not tile.disabled: choices.append(tile)
	if not _submit.disabled: choices.append(_submit)
	choices.append(_close)
	var focused := get_viewport().gui_get_focus_owner() as Button
	var index := choices.find(focused)
	if index < 0:
		_restore_focus()
		return true
	match key:
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E:
			if _activation_frame != Engine.get_process_frames():
				focused.pressed.emit()
		KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D, KEY_TAB:
			var back: bool = key in [KEY_LEFT,KEY_A] or (key == KEY_TAB and event.shift_pressed)
			_focus_choice(choices[posmod(index + (-1 if back else 1), choices.size())])
		KEY_UP, KEY_W, KEY_DOWN, KEY_S:
			var step := -1 if key in [KEY_UP, KEY_W] else 1
			if focused in _tiles:
				var next := index + step * _columns()
				if next >= 0 and next < _tiles.size():
					_focus_choice(_tiles[next])
				elif step > 0 and not _submit.disabled:
					_submit.grab_focus()
				else:
					_close.grab_focus()
			elif focused == _submit and step < 0 and _action != "claim":
				_restore_focus()
			else:
				_focus_choice(choices[posmod(index + step, choices.size())])
	return true

func _focus_choice(button: Button) -> void:
	if button in _tiles:
		_selected = str(button.get_meta("recipe"))
		_feedback.text = ""
		_render(_query.call())
		if button not in _tiles:
			_restore_focus()
			return
	button.grab_focus()

func _process(delta: float) -> void:
	if not visible or not _query.is_valid(): return
	# 面板若跨过午夜，仍以日历所有者的答复为准。
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = 0.5
		var state: Dictionary = _query.call()
		if state != _last_state:
			var was_waiting := _action == "claim" and _submit.disabled
			_feedback.text = ""
			_render(state)
			if (was_waiting and not _submit.disabled) or get_viewport().gui_get_focus_owner() == null:
				_restore_focus()

func _render(state: Dictionary) -> void:
	_last_state = state.duplicate(true)
	var busy := str(state.batch) != ""
	var ready := busy and int(state.day) >= int(state.ready_day)
	_water.text = "%s   水塔 · %s" % [Clock.date_text(state.day), "余 1 份" if state.water else "今日已用完"]
	var rows: Array = state.recipes
	# The same number of lessons can expose different recipes in another save.
	# The icon, tooltip and pressed callback all belong to the recipe, not its index.
	var ids := rows.map(func(row): return str(row.id))
	var replaced := _tiles.map(func(tile): return tile.get_meta("recipe")) != ids
	var refocus := replaced and (get_viewport().gui_get_focus_owner() in _tiles or _submit.has_focus())
	if replaced:
		_build_tiles(rows)
	if busy:
		_selected = str(state.batch)
	elif _selected not in ids:
		_selected = ""
		for row: Dictionary in rows:
			if str(row.blocked).is_empty():
				_selected = str(row.id)
				break
		if _selected.is_empty() and not rows.is_empty(): _selected = str(rows[0].id)
	var recipe := {}
	for i in rows.size():
		var row: Dictionary = rows[i]
		var tile := _tiles[i]
		var selected := str(row.id) == _selected
		if selected: recipe = row
		tile.disabled = busy
		tile.add_theme_stylebox_override("normal", Cozy.surface(Cozy.GOLD if selected else SLOT, 24))
		tile.add_theme_stylebox_override("disabled", Cozy.surface(Cozy.GOLD if selected else SLOT, 24))
		tile.modulate.a = 0.54 if not selected and (busy or int(row.owned) < int(row.amount)) else 1.0
		tile.get_node("Stock").text = "%s ×%d" % [Items.label(str(row.cost)), int(row.owned)]
	_layout()
	if recipe.is_empty():
		_action = ""
		_submit.disabled = true
		_title.text = "暂无可用配方"
		_transfer.text = ""
		_usage.text = ""
		if refocus: _restore_focus()
		return
	var material := Items.label(str(recipe.cost))
	var result := Items.label(str(recipe.reward))
	_title.text = "%s  ·  %s" % [recipe.station, recipe.name]
	_transfer.text = "%s ×%d  →  %s ×%d" % [material, recipe.amount, result, recipe.quantity]
	_usage.text = "新苗生长前用，少等一个浇水日。" if recipe.reward == "nutrient_mud" else "种在空的培养土里，记得浇水。"
	_action = "claim" if busy else str(recipe.id)
	var reason := str(state.claim_blocked if busy else recipe.blocked)
	_submit.disabled = not reason.is_empty() or _after_claim or (busy and not ready)
	if refocus: _restore_focus()
	_submit.text = "领取到背包" if ready else ("制作中" if busy else "用水开工")
	if _after_claim: _submit.text = "请重新选料"
	if _feedback.text.is_empty():
		if busy and not ready:
			_feedback.text = "%s就能领了。成品会留在这里，晚点来也没关系。" % Clock.date_text(state.ready_day)
		elif not reason.is_empty():
			_feedback.text = reason
		elif ready:
			_feedback.text = "做好了！领走这批，再选今天要做的。"
		elif _after_claim:
			_feedback.text = "选一份材料，开始下一批。"
		else:
			_feedback.text = "从背包取料，明天可领。一次只做一批，成品会一直留到你来。"

func _choose(id: String) -> void:
	if not visible or _action == "claim": return
	_activation_frame = Engine.get_process_frames()
	_selected = id
	_after_claim = false
	_feedback.text = ""
	_render(_query.call())
	if not _submit.disabled: _submit.grab_focus()

func _perform() -> void:
	if _submit.disabled or not visible or _activation_frame == Engine.get_process_frames(): return
	_activation_frame = Engine.get_process_frames()
	_submit.disabled = true
	var reply: Dictionary = _command.call(_action)
	if not visible: return
	# 领取后必须再次选择，避免双击把刚领完的按钮当作开工键。
	_after_claim = _action == "claim" and reply.ok
	_feedback.text = str(reply.message)
	_render(_query.call())
	_restore_focus()

func _build_tiles(rows: Array) -> void:
	for tile in _tiles:
		_sheet.remove_child(tile)
		tile.queue_free()
	_tiles.clear()
	for i in rows.size():
		var row: Dictionary = rows[i]
		var tile := Button.new()
		tile.name = "Recipe%d" % i
		tile.set_meta("recipe", str(row.id))
		tile.tooltip_text = "%s · %s" % [row.station, row.name]
		tile.pressed.connect(_choose.bind(str(row.id)))
		_style_button(tile, SLOT)
		_sheet.add_child(tile)
		_tiles.append(tile)
		var icon := Icon.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		icon.set_kind(str(row.cost))
		tile.add_child(icon)
		icon.size = Vector2(84, 84)
		icon.position = Vector2(16, 3)
		var stock := _label(tile, "", 19)
		stock.name = "Stock"
		stock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stock.size = Vector2(117, 32)
		stock.position.y = 84

func _columns() -> int:
	return 4 if size.x < 870 and size.y > 600 else 7

func _layout() -> void:
	var columns := _columns()
	var width := 90.0 + columns * 129.0 - 12.0
	var bottom := 140.0 + ceilf(float(_tiles.size()) / columns) * 136.0
	_sheet.size = Vector2(width, bottom + 248)
	_paper.position = -Vector2.ONE * Cozy.PAPER_OUTSET
	_paper.size = _sheet.size + Vector2.ONE * 2 * Cozy.PAPER_OUTSET
	var room := size - Vector2(40, 156)
	_sheet.scale = Vector2.ONE * clampf(minf(room.x / _paper.size.x, room.y / _paper.size.y), 0.1, 1.0)
	_sheet.position = (size - _sheet.size * _sheet.scale) * 0.5 - Vector2(0, 18)
	_close.position = size - Vector2.ONE * CloseButton.DIAMETER - Vector2(34, 30)
	_water.size = Vector2(350, 42)
	_water.position = Vector2(width - 395, 32)
	for i in _tiles.size():
		_tiles[i].size = Vector2(117, 124)
		_tiles[i].position = Vector2(45 + (i % columns) * 129, 130 + floorf(float(i) / columns) * 136)
	_strip.position = Vector2(45, bottom)
	_strip.size = Vector2(width - 90, 156)
	_transfer.add_theme_font_size_override("font_size", 19 if columns == 4 else 23)
	_usage.add_theme_font_size_override("font_size", 17 if columns == 4 else 19)
	_submit.size.x = 164 if columns == 4 else 208
	_submit.position = Vector2(_strip.size.x - _submit.size.x - 24, 43)
	_feedback.position = Vector2(45, bottom + 175)
	_feedback.size = Vector2(width - 90, 64)

func _label(parent: Control, value: String, px: int, color := Cozy.INK) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", Cozy.ui_font())
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	label.text = value
	parent.add_child(label)
	return label

func _style_button(button: Button, fill: Color) -> void:
	Cozy.style_tree(button)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_color_override("font_disabled_color", Cozy.INK)
	button.add_theme_stylebox_override("normal", Cozy.surface(fill, 28))
	button.add_theme_stylebox_override("hover", Cozy.surface(Cozy.MINT, 28))
