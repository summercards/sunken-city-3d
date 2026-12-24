extends Control
## 海上整备。面板只展示船务快照，所有存取、进食和器械变更都交回船务服务复核。
signal requested(action: String, id: String, amount: int)

const Cozy := preload("res://src/ui/cozy_ui.gd")
const Paper := preload("res://src/ui/island_paper.gd")
const CloseButton := preload("res://src/ui/close_button.gd")
const Icon := preload("res://src/ui/icon_tile.gd")
const SHEET := Vector2(1080, 612)
const SEA := Color("#236959")
const MUTED := Color("#786d59")
const SAND := Color("#f3ecd9")
const MINT := Color("#dcefdc")

var _sheet := Control.new()
var _scroll := ScrollContainer.new()
var _cargo := Control.new()
var _gear := Control.new()
var _single: Button
var _batch: Button
var _title: Label
var _capacity: Label
var _racks: Label
var _energy: Label
var _bar := ProgressBar.new()
var _feedback: Label
var _bulk := false
var _snapshot := {}

func _init() -> void:
	name = "ShipHold"
	set_meta("cozy_skip", true)
	hide()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	var shade := ColorRect.new()
	shade.color = Color(0.035, 0.13, 0.16, 0.52)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_sheet)
	_sheet.size = SHEET
	var paper := Paper.new()
	paper.stitched = true
	_sheet.add_child(paper)
	paper.size = SHEET
	_icon(_sheet, "anchor", Rect2(36, 25, 49, 49))
	_label(_sheet, "船舱", Rect2(96, 18, 110, 60), 36, SEA)
	_title = _label(_sheet, "", Rect2(204, 27, 355, 48), 24)
	_energy = _label(_sheet, "", Rect2(590, 26, 202, 44), 21, SEA)
	_energy.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bar.show_percentage = false
	_bar.mouse_filter = MOUSE_FILTER_IGNORE
	_bar.add_theme_stylebox_override("background", _box(Color("#e7e2cc"), 8))
	_bar.add_theme_stylebox_override("fill", _box(Cozy.TEAL, 8))
	_sheet.add_child(_bar)
	_bar.position = Vector2(808, 42)
	_bar.size = Vector2(196, 14)
	var close := CloseButton.new()
	close.name = "Close"
	_sheet.add_child(close)
	close.position = Vector2(1028, -12)
	close.pressed.connect(hide)

	_label(_sheet, "物资", Rect2(40, 92, 80, 46), 25, SEA)
	_capacity = _label(_sheet, "", Rect2(122, 94, 277, 42), 20, MUTED)
	_single = _button(_sheet, "Single", "单件", Rect2(464, 94, 94, 42), SAND)
	_batch = _button(_sheet, "Batch", "批量", Rect2(568, 94, 94, 42), SAND)
	_single.pressed.connect(_set_bulk.bind(false))
	_batch.pressed.connect(_set_bulk.bind(true))
	_label(_sheet, "名称", Rect2(56, 143, 120, 36), 17, MUTED)
	_label(_sheet, "背包", Rect2(224, 143, 62, 36), 17, MUTED, true)
	_label(_sheet, "舱内", Rect2(286, 143, 62, 36), 17, SEA, true)
	_sheet.add_child(_scroll)
	_scroll.position = Vector2(38, 183)
	_scroll.size = Vector2(650, 344)
	_scroll.focus_mode = FOCUS_NONE
	_scroll.follow_focus = true
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.add_child(_cargo)
	_label(_sheet, "船用器械", Rect2(714, 92, 156, 46), 25, SEA)
	_racks = _label(_sheet, "", Rect2(874, 94, 166, 42), 20, MUTED)
	_racks.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label(_sheet, "器械单独装配，不占物资舱位", Rect2(714, 143, 330, 36), 17, MUTED)
	_sheet.add_child(_gear)
	_gear.position = Vector2(710, 183)
	_gear.size = Vector2(334, 344)
	var band := _panel(_sheet, Rect2(38, 539, 1006, 49), MINT)
	_feedback = _label(band, "", Rect2(18, 0, 970, 49), 19, SEA, true)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var factor := minf(1.0, minf(size.x / (SHEET.x + 58.0), size.y / (SHEET.y + 64.0)))
	_sheet.scale = Vector2.ONE * factor
	_sheet.position = ((size - SHEET * factor) * 0.5).round()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _sheet.get_global_rect().has_point(event.global_position):
			accept_event()
			hide()

func open_hold(snapshot: Dictionary) -> void:
	_bulk = false
	_scroll.scroll_vertical = 0
	show()
	refresh(snapshot, "")
	_single.grab_focus()

func refresh(snapshot: Dictionary, message: String) -> void:
	_snapshot = snapshot.duplicate(true)
	_title.text = snapshot.title
	_capacity.text = "%d / %d 件" % [snapshot.used, snapshot.capacity]
	_energy.text = "体力  %d / %d" % [snapshot.energy, snapshot.maximum]
	_bar.max_value = maxf(1.0, snapshot.maximum)
	_bar.value = snapshot.energy
	_feedback.text = message
	if message.is_empty():
		_feedback.text = "先存入果蔬，就能在船上吃一份补充体力。"
		if snapshot.capacity == 0: _feedback.text = "这条船没有储物舱，找船老大造一条双舷帆舟吧。"
	_render()

func _set_bulk(value: bool) -> void:
	_bulk = value
	_feedback.text = "批量存入会装到舱满为止，批量取出会取走舱内同种物资。" if value else "每次存取一件物资。"
	_render()

func _render() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	var refocus := str(focus.name) if focus != null and (_cargo.is_ancestor_of(focus) or _gear.is_ancestor_of(focus)) else ""
	for group: Control in [_cargo, _gear]:
		for child in group.get_children():
			group.remove_child(child)
			child.queue_free()
	_single.add_theme_stylebox_override("normal", _box(SAND if _bulk else Cozy.GOLD, 21))
	_batch.add_theme_stylebox_override("normal", _box(Cozy.GOLD if _bulk else SAND, 21))
	var items: Array = _snapshot.items
	_cargo.custom_minimum_size = Vector2(624, maxi(1, items.size()) * 69 - 7)
	if items.is_empty():
		_label(_cargo, "背包和船舱里还没有可存取的物资", Rect2(0, 0, 624, 62), 20, MUTED, true)
	for i in items.size():
		_render_item(items[i], i)
	var fitted := 0
	var equipment: Array = _snapshot.equipment
	for device: Dictionary in equipment:
		if device.fitted: fitted += 1
	_racks.text = "%d / %d 位" % [fitted, _snapshot.racks]
	if equipment.is_empty():
		_label(_gear, "暂无船用器械", Rect2(0, 0, 334, 62), 20, MUTED, true)
	for i in equipment.size():
		var device: Dictionary = equipment[i]
		var row := _panel(_gear, Rect2(0, i * 116, 334, 106), MINT if device.fitted else SAND)
		_label(row, device.title, Rect2(18, 10, 182, 44), 22, SEA)
		_label(row, device.note, Rect2(18, 54, 304, 38), 17, Cozy.INK)
		var blocked: bool = not device.fitted and fitted >= _snapshot.racks
		var verb := "卸下" if device.fitted else ("已满" if blocked else "装上")
		_action(row, "gear", device.id, verb, Rect2(218, 11, 100, 41), Cozy.CREAM if device.fitted else Cozy.GOLD, 0 if blocked else 1)
	if not refocus.is_empty() and visible:
		var replacement := _sheet.find_child(refocus, true, false) as Button
		if replacement != null and not replacement.disabled:
			replacement.grab_focus()
		elif _bulk:
			_batch.grab_focus()
		else:
			_single.grab_focus()

func _render_item(item: Dictionary, index: int) -> void:
	var row := _panel(_cargo, Rect2(0, index * 69, 624, 62), SAND)
	_icon(row, item.id, Rect2(10, 8, 46, 46))
	_label(row, item.title, Rect2(62, 0, 122, 62), 18)
	_label(row, str(item.bag), Rect2(186, 0, 62, 62), 20, MUTED, true)
	_label(row, str(item.hold), Rect2(248, 0, 62, 62), 20, SEA, true)
	var available := maxi(0, _snapshot.capacity - _snapshot.used)
	var load_in := mini(available, item.bag)
	var take_out := int(item.hold)
	if not _bulk:
		load_in = mini(load_in, 1)
		take_out = mini(take_out, 1)
	var deposit := "存入 %d" % load_in if _bulk and load_in > 0 else "存入"
	var withdraw := "取出 %d" % take_out if _bulk and take_out > 0 else "取出"
	_action(row, "deposit", item.id, deposit, Rect2(316, 10, 91, 42), Cozy.GOLD, load_in)
	_action(row, "withdraw", item.id, withdraw, Rect2(416, 10, 91, 42), Cozy.SKY, take_out)
	if item.meal > 0:
		var can_eat: bool = item.hold > 0 and _snapshot.energy > 0 and _snapshot.energy < _snapshot.maximum
		_action(row, "eat", item.id, "吃 +%d" % item.meal, Rect2(516, 10, 96, 42), Cozy.MINT, 1 if can_eat else 0)

func _action(row: Control, action: String, id: String, title: String, rect: Rect2, fill: Color, amount: int) -> void:
	var button := _button(row, action + "_" + id, title, rect, fill)
	button.disabled = amount <= 0
	if not button.disabled:
		button.pressed.connect(func() -> void:
			if visible: requested.emit(action, id, amount))

func _icon(parent: Control, kind: String, rect: Rect2) -> void:
	var icon := Icon.new()
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_kind(kind)
	parent.add_child(icon)
	icon.position = rect.position
	icon.size = rect.size

func _label(parent: Control, value: String, rect: Rect2, px: int, color := Cozy.INK, centered := false) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", Cozy.ui_font())
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if centered: label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.text = value
	parent.add_child(label)
	label.position = rect.position
	label.size = rect.size
	return label

func _box(fill: Color, radius: int) -> StyleBoxFlat:
	var style := Cozy.surface(fill, radius)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, 0)
	return style

func _panel(parent: Control, rect: Rect2, fill: Color) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = MOUSE_FILTER_PASS
	panel.add_theme_stylebox_override("panel", _box(fill, 19))
	parent.add_child(panel)
	panel.position = rect.position
	panel.size = rect.size
	return panel

func _button(parent: Control, key: String, title: String, rect: Rect2, fill: Color) -> Button:
	var button := Button.new()
	button.name = key
	button.text = title
	button.add_theme_font_override("font", Cozy.ui_font())
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_stylebox_override("normal", _box(fill, 21))
	button.add_theme_stylebox_override("hover", _box(Cozy.MINT, 21))
	button.add_theme_stylebox_override("pressed", _box(Cozy.GOLD, 21))
	button.add_theme_stylebox_override("disabled", _box(Color("#e8e4d7"), 21))
	var ring := _box(Color.TRANSPARENT, 21)
	ring.border_color = Cozy.TEAL
	ring.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", ring)
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, Cozy.INK)
	button.add_theme_color_override("font_disabled_color", Color("#958f80"))
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	parent.add_child(button)
	button.position = rect.position
	button.size = rect.size
	return button
