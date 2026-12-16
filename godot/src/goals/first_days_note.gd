extends PanelContainer
## Short-lived corner note. No mouse target, no focus and no shared toast slot.
const Cozy = preload("res://src/ui/cozy_ui.gd")
var _label := Label.new()
var _last := ""
var _ttl := 0.0
var _gift := false

func _ready() -> void:
	name = "FirstDaysNote"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_meta("cozy_skip",true)
	mouse_filter = MOUSE_FILTER_IGNORE
	position = Vector2(36,42)
	var paper := Cozy.surface(Color("#fff7ddf5"),18)
	paper.border_color = Color("#f2bd70")
	paper.border_width_left = 6
	paper.shadow_size = 6
	paper.content_margin_left = 22
	paper.content_margin_right = 22
	add_theme_stylebox_override("panel",paper)
	_label.mouse_filter = MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font",Cozy.ui_font())
	_label.add_theme_font_size_override("font_size",22)
	_label.add_theme_color_override("font_color",Color("#205553"))
	add_child(_label)
	hide()

func _notification(what: int) -> void:
	# While the pause menu is up Main no longer ticks the note.
	if what == NOTIFICATION_PAUSED: hide()

func reset() -> void:
	_last = ""
	_ttl = 0.0
	_gift = false
	hide()

func show_note(text: String, gift := false) -> void:
	if not gift and (_gift or text == _last): return
	_last = "" if gift else text
	_gift = gift
	_ttl = 4.8 if gift else 9.0
	_label.text = text
	reset_size()
	visible = not text.is_empty()
	modulate.a = 1.0

func showing_gift() -> bool: return _gift

func tick(delta: float, allowed: bool) -> void:
	if not allowed:
		hide()
		return
	_ttl = maxf(0.0,_ttl-delta)
	if _ttl == 0.0: _gift = false
	visible = _ttl > 0.0 and not _label.text.is_empty()
	if visible and Cozy.motion_enabled: modulate.a = smoothstep(0.0,0.45,_ttl)
