extends VBoxContainer
## Transient directions only. The boat, NPC and notebook keep their own controls.
const Cozy = preload("res://src/ui/cozy_ui.gd")
signal unpin_requested
var route := Button.new()
var reply := Button.new()
var hail := Button.new()
var shipyard := Button.new()

func _ready() -> void:
	name = "NeighborGuide"
	set_meta("cozy_skip", true)
	mouse_filter = MOUSE_FILTER_IGNORE
	position = Vector2(36, 150)
	alignment = BoxContainer.ALIGNMENT_BEGIN
	add_theme_constant_override("separation", 10)
	for button: Button in [route, reply, hail, shipyard]:
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.size_flags_horizontal = SIZE_SHRINK_BEGIN
		button.add_theme_font_override("font", Cozy.ui_font())
		button.add_theme_font_size_override("font_size", 21)
		for state in ["normal", "hover", "pressed"]:
			var fill := Cozy.CREAM if button == route else Cozy.GOLD
			var box := Cozy.surface(fill if state == "normal" else Cozy.MINT, 18)
			box.shadow_size = 5
			button.add_theme_stylebox_override(state, box)
			button.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", Color("#205553"))
		add_child(button)
		button.hide()
	route.tooltip_text = "收起指引，也可在 N · 邻居里更换目的地"
	route.pressed.connect(unpin_requested.emit)
	reply.text = "H   回应菜园桥上的豆豆"
	shipyard.text = "Y   船老大 · 造船与换船"
	hail.text = "J   呼叫左楼的船老大"
	hide()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED: hide()

func present(direction: String, can_reply: bool, can_hail: bool, speech: Rect2, ship_ready := false) -> void:
	shipyard.visible = can_hail and ship_ready
	route.visible = not direction.is_empty()
	if route.visible: route.text = direction + "     ×"
	reply.visible = can_reply
	hail.visible = can_hail
	visible = route.visible or reply.visible or hail.visible
	if not visible: return
	# 不跟着气泡逐帧挪按钮。左上被说话的人占用时，整组让到左下状态栏上方。
	var usual := Rect2(Vector2(36, 150), get_combined_minimum_size())
	position = usual.position
	if speech.has_area() and usual.intersects(speech.grow(24.0)):
		position.y = get_viewport_rect().size.y - 160.0 - usual.size.y
