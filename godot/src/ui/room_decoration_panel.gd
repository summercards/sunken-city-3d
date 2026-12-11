extends Control
## The room editor's HUD. It shows supplied inventory/candidate data and emits only intent.
signal item_requested(id: String)
signal rotate_requested
signal place_requested
signal catalog_requested
signal close_requested
signal reclaim_requested

const Cozy = preload("res://src/ui/cozy_ui.gd")
const Icon = preload("res://src/ui/ac_icon.gd")
const DARK := Color("#344f49")
const SOFT := Color("#686451")
const GOOD := Color("#225e4c")
const BAD := Color("#984738")

var _paper: PanelContainer
var _heading: Label
var _note: Label
var _catalog: ScrollContainer
var _rows: GridContainer
var _empty: Label
var _selection: VBoxContainer
var _item_name: Label
var _selection_actions: HBoxContainer
var _reclaim: Button
var _reclaim_mode := false
var _feedback: Label
var _place: Button
var _close: Button
var _items: Dictionary = {}

func _ready() -> void:
	set_meta("cozy_skip", true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_paper = PanelContainer.new()
	_paper.name = "DecorationCard"
	_paper.position = Vector2(26, 26)
	_paper.add_theme_stylebox_override("panel", _card())
	add_child(_paper)
	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 320.0
	content.add_theme_constant_override("separation", 12)
	_paper.add_child(content)
	var bar := HBoxContainer.new()
	content.add_child(bar)
	_heading = _label("卧室装饰", 29, DARK)
	_heading.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.add_child(_heading)
	_close = _button("关闭", 15)
	_close.name = "CloseDecoration"
	_close.pressed.connect(func():
		if _reclaim_mode: catalog_requested.emit()
		else: close_requested.emit())
	bar.add_child(_close)
	_note = _label("从随身背包里选一件摆件。", 17, SOFT)
	content.add_child(_note)
	_catalog = ScrollContainer.new()
	_catalog.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_catalog.follow_focus = true
	content.add_child(_catalog)
	_rows = GridContainer.new()
	_rows.columns = 3
	_rows.size_flags_horizontal = SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("h_separation", 8)
	_rows.add_theme_constant_override("v_separation", 8)
	_catalog.add_child(_rows)
	_empty = _label("还没有可摆的收藏品。\n潜水时拾取发光的物品，带回这里。", 17, SOFT)
	content.add_child(_empty)

	_selection = VBoxContainer.new()
	_selection.add_theme_constant_override("separation", 10)
	content.add_child(_selection)
	_item_name = _label("", 21, DARK)
	_selection.add_child(_item_name)
	_feedback = _label("", 17, GOOD)
	_feedback.custom_minimum_size.y = 26
	_selection.add_child(_feedback)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	_selection_actions = buttons
	_selection.add_child(buttons)
	for entry in [["换一件", catalog_requested], ["旋转 45°", rotate_requested], ["摆放", place_requested]]:
		var button := _button(entry[0], 16)
		var action: Signal = entry[1]
		button.pressed.connect(func(): action.emit())
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		buttons.add_child(button)
		if action == place_requested:
			_place = button
			_place.name = "ConfirmDecoration"
			_place.add_theme_stylebox_override("normal", Cozy.surface(Cozy.MINT, 13))
	_reclaim = _button("收回这件摆件", 16)
	_reclaim.name = "ReclaimDecoration"
	_reclaim.add_theme_stylebox_override("normal", Cozy.surface(Cozy.MINT, 13))
	_reclaim.pressed.connect(func(): reclaim_requested.emit())
	_reclaim.hide()
	_selection.add_child(_reclaim)
	var keys := _label("左键 / Enter 摆放 · R 旋转\n方向键微调 · U 切换地面 / 矮柜\n右键环视 · 滚轮缩放 · Esc 取消", 16, SOFT)
	_selection.add_child(keys)
	resized.connect(_fit_catalog)
	hide()

func show_catalog(rows: Array) -> void:
	for node in _rows.get_children():
		_rows.remove_child(node)
		node.queue_free()
	_items.clear()
	for row: Dictionary in rows:
		var id := str(row.id)
		var icon := Icon.new()
		icon.name = "DecorationItem" + id
		icon.font = Cozy.ui_font()
		icon.kind = id
		icon.caption = ""
		icon.pocket = false
		icon.managed_selection = true
		icon.mouse_filter = MOUSE_FILTER_STOP
		icon.focus_mode = FOCUS_ALL
		icon.set_amount(int(row.count), false)
		_rows.add_child(icon)
		icon.pressed.connect(func(): item_requested.emit(id))
		_items[id] = icon
	_catalog.visible = not rows.is_empty()
	_empty.visible = rows.is_empty()
	_reclaim_mode = false
	_selection_actions.visible = true
	_reclaim.hide()
	_selection.hide()
	_note.text = "点击方形物品图标，确认摆放才会取出。摆件按家园海底的尺寸显示，放不下矮柜台面时会提示改放地面。"
	_close.text = "关闭"
	_catalog.scroll_vertical = 0
	_fit_catalog()
	show()
	var focus: Button = _close if rows.is_empty() else _items.values()[0]
	focus.grab_focus()

func show_placement(label: String) -> void:
	_reclaim_mode = false
	_catalog.hide()
	_empty.hide()
	_selection.show()
	_selection_actions.visible = true
	_reclaim.hide()
	_note.text = "选择要放的地方"
	_item_name.text = label
	_close.text = "取消"
	_paper.reset_size()
	show()
	show_candidate({})

func show_reclaim_target(label: String) -> void:
	_reclaim_mode = true
	_catalog.hide()
	_empty.hide()
	_selection.show()
	_selection_actions.hide()
	_reclaim.show()
	_note.text = "已选中房间里的摆件"
	_item_name.text = label
	_feedback.text = "收回后会回到背包"
	_feedback.add_theme_color_override("font_color", GOOD)
	_close.text = "返回列表"
	_paper.reset_size()
	show()
	_reclaim.grab_focus()

func show_candidate(candidate: Dictionary) -> void:
	var valid := bool(candidate.get("valid", false))
	var text := ("可摆放 · " + str(candidate.target)) if valid else str(candidate.get("reason", "指向卧室地面或矮柜台面"))
	if _feedback.text != text: _feedback.text = text
	_feedback.add_theme_color_override("font_color", GOOD if valid else BAD)
	_place.disabled = not valid

func is_ui_point(point: Vector2) -> bool:
	return is_visible_in_tree() and _paper.get_global_rect().has_point(point)

func item_button(id: String) -> Button:
	return _items.get(id) if _catalog.visible else null

func _fit_catalog() -> void:
	_catalog.custom_minimum_size.y = minf(294.0, minf(_items.size() * 49.0, maxf(46.0, size.y - 190.0)))
	_paper.reset_size()

func _label(text: String, pixels: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", Cozy.ui_font())
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", color)
	return label

func _card() -> StyleBoxFlat:
	var style := Cozy.surface(Cozy.CREAM, 22)
	style.set_border_width_all(2)
	style.border_color = Color("#dbd5ba")
	style.shadow_size = 9
	style.content_margin_left = 17
	style.content_margin_right = 17
	style.content_margin_top = 14
	style.content_margin_bottom = 15
	return style

func _button(text: String, pixels: int) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 42
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", Cozy.ui_font())
	button.add_theme_font_size_override("font_size", pixels)
	for mode: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var color: Color = {"normal": Color("#f0ead6"), "hover": Cozy.GOLD,
			"pressed": Cozy.GOLD.darkened(0.06), "disabled": Color("#ebe7d7"), "focus": Color.TRANSPARENT}[mode]
		var style := Cozy.surface(color, 13)
		style.content_margin_left = 11
		style.content_margin_right = 11
		style.content_margin_top = 6
		style.content_margin_bottom = 6
		if mode == "focus":
			style.set_border_width_all(2)
			style.border_color = Cozy.TEAL
		button.add_theme_stylebox_override(mode, style)
	for mode: String in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(mode, DARK)
	button.add_theme_color_override("font_disabled_color", Color("#788079"))
	return button
