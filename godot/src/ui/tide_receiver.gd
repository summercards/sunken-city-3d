extends Control
## HUD 下的便携收信机。只保存显示快照；已读、操作结果都以宿主回传的 rows 为准。
signal requested(command: String)
signal closed

const Clock := preload("res://src/time/world_clock.gd")
const UiFont = preload("res://src/ui/ui_font.gd")
const CASE_SIZE := Vector2(844, 604)
const SLOTS := 5
const INK := Color("143f39")
const SECONDARY := Color("356157")
const LIGHT := Color("d4f5d6")
const PLASTIC := "d6cdbb"
const PRINT := Color("5c594f")
const ENVELOPE := ["111111111111", "110000000011", "101000000101", "100100001001", "100011110001", "100000000001", "100000000001", "111111111111"]
const OPEN_MAIL := ["000001100000", "000110011000", "011000000110", "111111111111", "101000000101", "100100001001", "100011110001", "100000000001", "100000000001", "111111111111"]

enum Page { INBOX, LETTER, CONFIRM }
var _rows: Array = []
var _index := -1
var _first := 0
var _page := Page.INBOX
var _unread := 0
var _device: Control
var _slots: Array[Button] = []
var _up: Button
var _down: Button
var _back: Button
var _primary: Button
var _scroll: ScrollContainer
var _subject: Label
var _body: Label
var _font: Font


func _init() -> void:
	set_meta("cozy_skip", true)
	hide()
	mouse_filter = MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_font = UiFont.embedded()
	_device = Control.new()
	_device.name = "Terminal"
	_device.size = CASE_SIZE
	_device.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_device)
	_device.draw.connect(_draw_terminal)
	resized.connect(_fit)
	_fit()
	for i in SLOTS:
		var slot := Button.new()
		slot.name = "Message%d" % i
		slot.position = Vector2(58, 136 + 65 * i)
		slot.size = Vector2(718, 63)
		slot.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed", "focus"]:
			slot.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		slot.draw.connect(_draw_slot.bind(slot, i))
		slot.pressed.connect(_select.bind(i))
		_device.add_child(slot)
		_slots.append(slot)
	_up = _key("Up", 48, 82, _move.bind(-1))
	_down = _key("Down", 144, 82, _move.bind(1))
	_up.draw.connect(_draw_arrow.bind(_up, -1))
	_down.draw.connect(_draw_arrow.bind(_down, 1))
	_back = _key("Back", 404, 132, _go_back)
	_primary = _key("Primary", 554, 242, _activate, true)
	_build_letter()
	if visible:
		_render()


func _fit() -> void:
	var factor := minf(size.x / 1280.0, size.y / 720.0)
	_device.scale = Vector2.ONE * factor
	_device.position = ((size - CASE_SIZE * factor) * 0.5).round()
	queue_redraw()


func open(rows: Array) -> void:
	_page = Page.INBOX
	_index = -1
	_first = 0
	show()
	refresh(rows)


func refresh(rows: Array) -> void:
	var previous := _current()
	_rows = rows.duplicate(true)
	_unread = 0
	for row in _rows:
		if row.unread:
			_unread += 1
	var found := _find(str(previous.id)) if not previous.is_empty() else -1
	if found < 0:
		_page = Page.INBOX
		_index = mini(maxi(0, _index), _rows.size() - 1)
	else:
		_index = found
		# 新信插队不打断阅读，但不能把旧确认转给已变更的操作。
		if _page == Page.CONFIRM and previous != _current():
			_page = Page.LETTER
	if visible and is_node_ready():
		_render()


func close() -> void:
	if not visible:
		return
	hide()
	_page = Page.INBOX
	closed.emit()


func select_message(id: String) -> void:
	var found := _find(id)
	if found < 0:
		return
	_page = Page.INBOX
	_index = found
	if visible and is_node_ready():
		_render()


func _find(id: String) -> int:
	for i in _rows.size():
		if _rows[i].id == id:
			return i
	return -1


func _current() -> Dictionary:
	return _rows[_index] if _index >= 0 else {}


func _select(slot: int) -> void:
	if visible and _page == Page.INBOX and _first + slot < _rows.size():
		_index = _first + slot
		_render()


func _move(step: int) -> void:
	if _page != Page.INBOX:
		_scroll.scroll_vertical += step * 68
	elif not _rows.is_empty():
		_index = clampi(_index + step, 0, _rows.size() - 1)
		_render()


func _go_back() -> void:
	if _page == Page.INBOX:
		close()
		return
	_page = Page.LETTER if _page == Page.CONFIRM else Page.INBOX
	_render()


func _activate() -> void:
	if not visible or _primary.disabled:
		return
	var row := _current()
	# 先切页再发信号：宿主可以在 requested 回调里同步 refresh 或 close。
	match _page:
		Page.INBOX:
			_page = Page.LETTER
			_scroll.scroll_vertical = 0
			_render()
			requested.emit("read:" + str(row.id))
		Page.LETTER:
			_page = Page.CONFIRM
			_scroll.scroll_vertical = 0
			_render()
		Page.CONFIRM:
			_page = Page.LETTER
			_render()
			_primary.disabled = true
			requested.emit(str(row.action))


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			get_viewport().set_input_as_handled()
			if event.pressed:
				_move(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		elif event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			# 同一次双击不能连续穿过阅读、确认两层。
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed:
		return
	var key: int = event.physical_keycode if event.physical_keycode else event.keycode
	var button: Button
	match key:
		KEY_UP: button = _up
		KEY_DOWN: button = _down
		KEY_ENTER, KEY_KP_ENTER: button = _primary
		KEY_ESCAPE: button = _back
		_: return
	if not button.disabled and (not event.echo or button == _up or button == _down):
		button.pressed.emit()


func _render() -> void:
	var inbox := _page == Page.INBOX
	var row := _current()
	_first = clampi(_first, 0, maxi(0, _rows.size() - SLOTS))
	if _index >= 0:
		_first = clampi(_first, _index - SLOTS + 1, _index)
	for i in SLOTS:
		_slots[i].visible = inbox and _first + i < _rows.size()
		_slots[i].queue_redraw()
	_scroll.visible = not inbox
	if inbox:
		_back.text = "关闭"
		_primary.text = "阅读"
		_primary.disabled = row.is_empty()
		if not row.is_empty() and is_visible_in_tree():
			_slots[_index - _first].grab_focus()
	elif _page == Page.LETTER:
		_subject.text = str(row.title)
		_body.text = str(row.body)
		_back.text = "返回"
		_primary.disabled = str(row.action).is_empty()
		_primary.text = _action_name(row) if not _primary.disabled else "已阅读"
	else:
		_subject.text = "确定要「%s」吗？" % _action_name(row)
		_body.text = "来自 %s 的信\n%s" % [row.sender, row.title]
		if row.has("confirm"): _body.text += "\n" + row.confirm
		_back.text = "取消"
		_primary.text = "确认"
		_primary.disabled = false
	_sync_arrows()
	_device.queue_redraw()


func _action_name(row: Dictionary) -> String:
	return str(row.button) if not str(row.button).is_empty() else "办理"


func _sync_arrows() -> void:
	if _page == Page.INBOX:
		_up.disabled = _index <= 0
		_down.disabled = _index >= _rows.size() - 1
	else:
		var bar := _scroll.get_v_scroll_bar()
		_up.disabled = bar.value <= 0
		_down.disabled = bar.value >= bar.max_value - bar.page


func _build_letter() -> void:
	_scroll = ScrollContainer.new()
	_scroll.name = "Letter"
	_scroll.position = Vector2(80, 148)
	_scroll.size = Vector2(700, 302)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_device.add_child(_scroll)
	var bar := _scroll.get_v_scroll_bar()
	var track := _box(Color("143f3920"), 4)
	track.content_margin_left = 5
	track.content_margin_right = 5
	bar.add_theme_stylebox_override("scroll", track)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(state, _box(SECONDARY, 4))
	bar.changed.connect(_sync_arrows)
	bar.value_changed.connect(func(_value: float): _sync_arrows())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(column)
	_subject = _paragraph(column, 27)
	_body = _paragraph(column, 22)


func _paragraph(parent: Control, pixels: int) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", INK)
	label.add_theme_constant_override("line_spacing", 6)
	label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	parent.add_child(label)
	return label


func _key(id: String, x: int, width: int, callback: Callable, accent := false) -> Button:
	var button := Button.new()
	button.name = id
	button.position = Vector2(x, 514)
	button.size = Vector2(width, 58)
	button.focus_mode = FOCUS_NONE
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 22)
	var face := Color("387871") if accent else Color("eee6d4")
	for state in ["normal", "hover", "pressed", "disabled"]:
		var color := face
		if state == "pressed": color = face.darkened(0.13)
		if state == "hover": color = face.lightened(0.12)
		if state == "disabled": color = Color("c5bdad")
		var cap := _box(color, 14)
		cap.border_color = color.lightened(0.42)
		cap.border_width_top = 2
		cap.content_margin_left = 12
		cap.content_margin_right = 12
		cap.content_margin_top = 5 if state == "pressed" else 0
		cap.expand_margin_bottom = 4 if state == "pressed" else 0
		button.add_theme_stylebox_override(state, cap)
		var prop := "font_color" if state == "normal" else "font_%s_color" % state
		button.add_theme_color_override(prop, Color("fff9e6") if accent and state != "disabled" else PRINT)
	button.pressed.connect(callback)
	_device.add_child(button)
	return button


static func _box(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("17373566"))


func _draw_terminal() -> void:
	var shell := Rect2(Vector2.ZERO, CASE_SIZE)
	var shadow := _box(Color("524d43"), 48)
	shadow.shadow_color = Color("10272566")
	shadow.shadow_size = 25
	shadow.shadow_offset = Vector2(0, 11)
	_device.draw_style_box(shadow, shell)
	_plate(shell.grow(-2), "a59a88", 46)
	_plate(Rect2(3, 2, 838, 590), "817969", 45)
	_plate(Rect2(3, 2, 838, 586), "fff6dd", 45)
	_plate(Rect2(6, 7, 832, 580), PLASTIC, 42)
	# 移印标、接收指示灯与两枚一字螺钉。
	for x in [39, 805]:
		_device.draw_circle(Vector2(x, 32), 7, Color("efe5d0"))
		_device.draw_circle(Vector2(x, 31), 6, Color("aaa08e"))
		_device.draw_line(Vector2(x - 3, 34), Vector2(x + 3, 28), PRINT, 2, true)
	for i in 3:
		_device.draw_line(Vector2(67 + 8 * i, 39), Vector2(76 + 8 * i, 23), Color("3a736c"), 5, true)
	_text(_device, "潮汐通信   /   TR-07", 106, 31, 290, 17, PRINT)
	_text(_device, "RX", 703, 31, 36, 16, PRINT)
	_plate(Rect2(738, 24, 30, 14), "7c7666", 7)
	_plate(Rect2(741, 26, 24, 9), "f2b55c" if _unread else "928977", 5)
	# 凹入的护框和浅青绿反射式液晶屏；纹理在文字下面。
	_plate(Rect2(25, 51, 794, 446), "f7ecd4", 29)
	_plate(Rect2(25, 49, 794, 445), "887f70", 29)
	_plate(Rect2(29, 53, 786, 440), "454d46", 26)
	_plate(Rect2(38, 60, 768, 423), "203d36", 18)
	_plate(Rect2(42, 65, 760, 414), "89b6a0", 14)
	_plate(Rect2(44, 69, 756, 408), "b3d9bc", 12)
	for y in range(79, 469, 4):
		_device.draw_rect(Rect2(46, y, 752, 1), Color("2958470a"))
	_draw_header()
	for button in [_up, _down, _back, _primary]:
		var rect: Rect2 = button.get_rect()
		_plate(rect.grow(4).expand(rect.end + Vector2(4, 10)), "8e8472", 18)
		rect.position.y += 6
		_plate(rect, "31544e" if button == _primary and not button.disabled else "ad9f8a", 14)
	for i in 7:
		var x := 259 + 16 * i
		_plate(Rect2(x, 526, 8, 43), "f9eed5", 4)
		_plate(Rect2(x, 524, 8, 43), "8e8676", 4)
		_plate(Rect2(x + 1, 524, 6, 39), "645f54", 3)


func _draw_header() -> void:
	var inbox := _page == Page.INBOX
	_mail(_device, Vector2(68, 85), not inbox, INK)
	_text(_device, ["收件箱", "来信", "确认操作"][_page], 120, 96, 142, 28, INK)
	if inbox:
		_text(_device, "未读 %02d" % _unread, 234, 97, 210, 20, SECONDARY)
		_text(_device, "%02d  /  %02d" % [_index + 1, _rows.size()], 460, 97, 184, 19, INK, HORIZONTAL_ALIGNMENT_RIGHT)
		if _rows.is_empty():
			_mail(_device, Vector2(404, 250), true, SECONDARY)
			_text(_device, "暂时没有来信", 222, 317, 400, 23, SECONDARY, HORIZONTAL_ALIGNMENT_CENTER)
		elif _rows.size() > SLOTS:
			_device.draw_rect(Rect2(784, 140, 5, 315), Color("143f3926"))
			var length := maxf(16, 315.0 * SLOTS / _rows.size())
			var top := (315 - length) * _first / (_rows.size() - SLOTS)
			_device.draw_rect(Rect2(784, 140 + top, 5, length), SECONDARY)
	else:
		var row := _current()
		_text(_device, str(row.sender), 269, 97, 166, 21, INK)
		_text(_device, Clock.date_text(row.day), 444, 97, 200, 19, SECONDARY, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 4:
		_device.draw_rect(Rect2(671 + 8 * i, 102 - i * 5, 5, 5 + i * 5), INK)
	_device.draw_rect(Rect2(719, 87, 42, 20), INK, false, 3)
	_device.draw_rect(Rect2(762, 92, 5, 10), INK)
	for i in 3:
		_device.draw_rect(Rect2(724 + 11 * i, 91, 9, 12), INK)
	_device.draw_rect(Rect2(60, 124, 724, 3), SECONDARY)


func _draw_slot(slot: Button, i: int) -> void:
	var pos := _first + i
	if _page != Page.INBOX or pos >= _rows.size():
		return
	var row: Dictionary = _rows[pos]
	var selected := pos == _index
	var ink := LIGHT if selected else INK
	var muted := Color("acddbf") if selected else SECONDARY
	if selected or slot.is_hovered():
		slot.draw_rect(Rect2(Vector2.ZERO, slot.size), INK if selected else Color("d2ebc7"))
	if row.unread:
		slot.draw_rect(Rect2(10, 28, 7, 7), ink)
	_mail(slot, Vector2(26, 20), not row.unread, ink if row.unread else muted)
	_text(slot, str(row.title), 82, 31, 346, 22, ink)
	_text(slot, str(row.sender), 432, 31, 94, 19, muted)
	_text(slot, Clock.date_text(row.day), 532, 31, 170, 18, muted, HORIZONTAL_ALIGNMENT_RIGHT)
	if not selected and i < SLOTS - 1:
		slot.draw_rect(Rect2(8, 62, 702, 1), Color("143f3936"))


func _draw_arrow(button: Button, direction: int) -> void:
	var center := button.size * 0.5
	if button.button_pressed: center.y += 3
	for i in 5:
		button.draw_rect(Rect2(center.x - 3 * i - 2, center.y + direction * (6 - 3 * i) - 2, 4 + 6 * i, 3), Color("968e80") if button.disabled else PRINT)


func _mail(canvas: Control, origin: Vector2, opened: bool, ink: Color) -> void:
	var pixels := OPEN_MAIL if opened else ENVELOPE
	if opened: origin.y -= 3
	for y in pixels.size():
		for x in 12:
			if pixels[y][x] == "1":
				canvas.draw_rect(Rect2(origin + Vector2(x, y) * 3, Vector2(3, 3)), ink)


func _plate(rect: Rect2, hex: String, radius: int) -> void:
	_device.draw_style_box(_box(Color(hex), radius), rect)


func _text(canvas: Control, value: String, x: int, y: int, width: int, pixels: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var baseline := y + roundf((_font.get_ascent(pixels) - _font.get_descent(pixels)) * 0.5)
	canvas.draw_string(_font, Vector2(x, baseline), value, align, width, pixels, color)
