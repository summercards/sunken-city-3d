extends Button
## Native focus, keyboard activation and pointer capture. Artwork is independent of theme.
const P = preload("res://src/diving/ui/tide_ink.gd")
const Art = preload("res://src/diving/ui/tide_icons.gd")
const Catch = preload("res://src/diving/ui/tide_catch.gd")
var icon_id := ""
var keycap := ""
var caption := ""
var kind := "orb"
var selected := false
var amount := ""
var tint := P.PAPER
var progress := -1.0
var hot := 0.0
var bounce := 0.0
var hover := false
var hint_label := ""
var icon_scale := 1.0


func _init() -> void:
	set_meta("cozy_skip", true)
	focus_mode = Control.FOCUS_NONE
	flat = true
	clip_text = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_filter = Control.MOUSE_FILTER_STOP
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for variant in ["font_color","font_pressed_color","font_hover_color","font_disabled_color","font_focus_color","font_hover_pressed_color"]:
		add_theme_color_override(variant, Color.TRANSPARENT)
	mouse_entered.connect(func(): hover = true)
	mouse_exited.connect(func(): hover = false)
	pressed.connect(pop)


func pop() -> void:
	bounce = 1.0


func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	var goal := 1.0 if (hover or has_focus()) and not disabled else 0.0
	if hot == goal and bounce <= 0.0: return
	hot = move_toward(hot, goal, dt * 9)
	bounce = maxf(0.0, bounce - dt * 3.6)
	queue_redraw()


func _draw() -> void:
	var p := size * 0.5
	if P.Cozy.motion_enabled:
		var zoom := 1.0 + hot * 0.08 + sin(PI * bounce) * 0.045 - (0.07 if button_pressed else 0.0)
		draw_set_transform(p * (1.0 - zoom), 0, Vector2.ONE * zoom)
	match kind:
		"orb": _orb(p)
		"slot": _slot(p)
		_: _pill(p)


func _orb(p: Vector2) -> void:
	var fill: Color = P.HONEY if selected else Art.FIELDS.get(icon_id, P.GREEN)
	fill = Color("90a6a0") if disabled else fill.lightened(hot * 0.12)
	Art.orb(self, icon_id, p, icon_scale, fill)
	if amount:
		var w := maxf(18, P.width(amount, 13) + 10)
		var center := p + Vector2(25, 31) * icon_scale
		P.box(self, Rect2(center - Vector2(w / 2, 9), Vector2(w, 18)), P.PAPER, 9)
		P.words(self, center, amount, 13, P.INK)


func _slot(p: Vector2) -> void:
	if icon_id.is_empty():
		draw_circle(p, 8, Color("e9e2ce"), true, -1, true)
		return
	var center := p - Vector2(0, 5)
	var fill := P.GREEN if selected else P.PAPER
	if selected: draw_circle(center, 32, fill, true, -1, true)
	if has_focus() or hover: draw_arc(center, 35, 0, TAU, 64, P.HONEY, 2, true)
	Catch.paint(self, icon_id, center, 50, fill, selected)
	P.words(self, size - Vector2(7, 14), amount, 16, P.INK, true, 1)


func _pill(p: Vector2) -> void:
	var modal := kind == "pill"
	var span := size if modal else Vector2(128 if kind == "action" else 108, 42)
	var rect := Rect2(p - span * 0.5, span)
	var fill := Color("eee9d5") if modal and tint == P.PAPER else tint
	fill = Color("e9e6d9") if disabled else fill.lightened(hot * 0.12)
	var ink := P.IVORY if tint in [P.GREEN, P.BLOOM] else P.INK
	if disabled: ink = P.Cozy.DIM
	P.box(self, rect, fill, int(span.y / 2), P.HONEY, 2 if has_focus() else 0, 2)
	var label := caption if caption else text
	var offset := 0.0
	if icon_id:
		var side := 31 if modal else 26
		offset = (side + 6) * 0.5 if keycap.is_empty() else 0.0
		var x := p.x + offset - P.width(label, 17) / 2 - side / 2.0 - 6
		Art.paint(self, icon_id, Vector2(x, p.y), side, fill, P.GREEN if tint == P.PAPER and not disabled else ink)
	P.words(self, p + Vector2(offset, 0), label, 17, ink, true)
	if keycap:
		draw_line(p + Vector2(29, -8), p + Vector2(29, 8), Color(ink, 0.28), 1, true)
		P.words(self, p + Vector2(44, 0), keycap, 15, ink, true)
	if progress >= 0:
		var start := Vector2(rect.position.x + 20, rect.end.y - 5)
		draw_line(start, start + Vector2((span.x - 40) * progress, 0), P.GREEN, 3, true)
