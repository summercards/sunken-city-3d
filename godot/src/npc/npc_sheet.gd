extends RefCounted
## A single paper layout for the journal, work quotes and confirmations. No game commands.
const Cozy = preload("res://src/ui/cozy_ui.gd")
enum Placement { BODY, TAB, FOOTER }
var overlay := Control.new()
var shade := ColorRect.new()
var paper := PanelContainer.new()
var title: Label
var identity: Label
var tabs := HBoxContainer.new()
var scroll := ScrollContainer.new()
var body := VBoxContainer.new()
var footer := HBoxContainer.new()

func _init(layer: CanvasLayer, overlay_name: String) -> void:
	overlay.name = overlay_name
	overlay.set_meta("cozy_skip", true)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(overlay)
	var theme := Theme.new()
	theme.default_font = Cozy.ui_font()
	theme.default_font_size = 22
	overlay.theme = theme
	shade.color = Color(0.09,0.19,0.18,0.36)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	paper.name = "ResidentPaper"
	paper.anchor_left = 0.20
	paper.anchor_right = 0.80
	paper.anchor_top = 0.105
	paper.anchor_bottom = 0.895
	var surface := Cozy.surface(Cozy.CREAM, 32)
	surface.content_margin_left = 36
	surface.content_margin_right = 36
	surface.content_margin_top = 26
	surface.content_margin_bottom = 26
	surface.shadow_size = 12
	paper.add_theme_stylebox_override("panel", surface)
	overlay.add_child(paper)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	paper.add_child(box)
	title = label(box, "", 32)
	identity = label(box, "", 21, Color("#38665c"))
	var rule := ColorRect.new()
	rule.color = Color("#e8ddbf")
	rule.custom_minimum_size.y = 2
	box.add_child(rule)
	tabs.hide()
	tabs.add_theme_constant_override("separation", 10)
	box.add_child(tabs)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = false
	box.add_child(scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.hide()
	box.add_child(footer)
	overlay.hide()

func clear() -> void:
	scroll.scroll_vertical = 0
	tabs.hide()
	footer.hide()
	for container in [tabs, body, footer]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()

static func label(parent: Node, text: String, size := 22, color := Cozy.INK) -> Label:
	var row := Label.new()
	row.text = text
	row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_font_size_override("font_size", size)
	row.add_theme_color_override("font_color", color)
	parent.add_child(row)
	return row

func button(text: String, disabled: bool, quiet: bool, placement: Placement = Placement.BODY) -> Button:
	var tab := placement == Placement.TAB
	var row := Button.new()
	row.text = text
	row.disabled = disabled
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT if placement == Placement.BODY else HORIZONTAL_ALIGNMENT_CENTER
	row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.custom_minimum_size.y = 49
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var fill := Color("#e6eedb") if not quiet else Color("#f4edd9")
		if state == "disabled": fill = Cozy.MINT if tab else Color("#f1ece0")
		elif state in ["hover", "pressed"]: fill = Cozy.GOLD
		elif state == "focus": fill = Color.TRANSPARENT
		var style := Cozy.surface(fill, 16)
		if state == "focus":
			style.border_color = Color("#4e9180")
			style.set_border_width_all(3)
		row.add_theme_stylebox_override(state, style)
		row.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", Color("#736b5a") if state == "disabled" else Cozy.INK)
	if tab:
		tabs.show()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if disabled: row.add_theme_color_override("font_disabled_color", Cozy.INK)
		tabs.add_child(row)
	elif placement == Placement.FOOTER:
		footer.show()
		row.custom_minimum_size.x = 146
		footer.add_child(row)
	else:
		body.add_child(row)
	return row
