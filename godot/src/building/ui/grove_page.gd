extends Control
## One letter in the building book. The service owns the request and checks the displayed target.
const Illustration := preload("res://src/ui/project_icon.gd")
const Items := preload("res://src/inventory/item_db.gd")
const Cozy := preload("res://src/ui/cozy_ui.gd")
const LEAF := Color("#2d685d")
const RUST := Color("#a04a32")
var observe: Button
var submit: Button
var target := 0
var message: Label
var _heading: Label
var _letter: Label
var _art: Illustration
var _today: Label
var _request: Label
var _materials: Control
var _garden_note: Label
var _hint: Label
var _label: Callable

func setup(book: Control) -> void:
	name = "GrovePage"
	size = Vector2(866,610)
	position = Vector2(38,76)
	hide()
	_label = Callable(book, "_label")
	var paper := Panel.new()
	paper.size = Vector2(440,594)
	paper.add_theme_stylebox_override("panel", Cozy.surface(Cozy.CREAM,22))
	paper.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(paper)
	paper.draw.connect(_draw_stationery.bind(paper))
	_heading = _text(paper, Rect2(32,25,280,44), 27, LEAF)
	_art = _illustration(paper, Vector2(142,58), 156)
	_letter = _text(paper, Rect2(32,228,376,250), 23)
	_letter.add_theme_constant_override("line_spacing", 9)
	var signature := _text(paper, Rect2(270,504,128,48), 26, LEAF)
	signature.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	signature.text = "小满"
	signature.rotation = -0.035

	_today = _text(self, Rect2(472,24,384,38), 21, LEAF)
	_request = _text(self, Rect2(472,70,384,79), 26)
	_materials = Control.new()
	_materials.position = Vector2(472,158)
	_materials.size = Vector2(374,235)
	add_child(_materials)
	var caption := _text(_materials, Rect2(0,0,374,31), 18, LEAF)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caption.text = "背包已有 / 需要"
	_garden_note = _text(self, Rect2(472,170,374,192), 22)
	_garden_note.add_theme_constant_override("line_spacing", 8)
	_garden_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint = _text(self, Rect2(472,398,380,60), 20, LEAF)
	message = _text(self, Rect2(472,462,380,60), 19, RUST)
	observe = book._button("看看花园",Vector2(465,534),Vector2(156,54),self)
	observe.name = "GroveObserve"
	submit = book._button("给小满寄材料",Vector2(635,534),Vector2(220,54),self)
	submit.name = "GroveSubmit"
	var style := submit.get_theme_stylebox("normal") as StyleBoxFlat
	style.bg_color = Cozy.MINT

func _text(parent: Control, rect: Rect2, pixels: int, ink := Cozy.INK) -> Label:
	var line: Label = _label.call("",rect.position,pixels,parent)
	line.size = rect.size
	line.add_theme_color_override("font_color",ink)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return line

func _illustration(parent: Control, at: Vector2, side: float) -> Illustration:
	var art := Illustration.new()
	art.position = at
	art.size = Vector2.ONE * side
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(art)
	return art

# The postmark and small pen strokes belong to the letter, not a separate popup.
func _draw_stationery(paper: Panel) -> void:
	var stamp := Color("#b15b428e")
	for radius in [23.0,28.0]:
		paper.draw_arc(Vector2(375,57),radius,0,TAU,48,stamp,1.6,true)
	for off in [-7,0,7]:
		var wave := PackedVector2Array()
		for x in 75:
			wave.append(Vector2(318+x,54+off+sin(x*.15)*2))
		paper.draw_polyline(wave,stamp,1.7,true)
	for x in [56,298]:
		paper.draw_line(Vector2(x,177),Vector2(x+85,177),Cozy.SKY,2,true)
		paper.draw_line(Vector2(x+26,186),Vector2(x+60,185),Cozy.SKY,2,true)
	paper.draw_polyline(PackedVector2Array([Vector2(327,552),Vector2(383,548),Vector2(369,553),Vector2(401,550)]),Cozy.TEAL,2,true)

func _show_items(cost: Dictionary, owned: Dictionary) -> void:
	var index := 0
	for id in cost:
		var row := _materials.get_node_or_null("Material%d"%index) as Control
		if row == null:
			row = Control.new()
			row.name = "Material%d"%index
			row.size = Vector2(374,60)
			_materials.add_child(row)
			_illustration(row,Vector2(0,2),54).name = "Item"
			_text(row,Rect2(70,12,185,38),22).name = "Label"
			var amount := _text(row,Rect2(252,12,122,38),22)
			amount.name = "Amount"
			amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.show()
		row.position.y = 34 + index * 66
		row.get_node("Item").set_kind(str(id))
		row.get_node("Label").text = Items.label(id)
		var available := int(owned.get(id,0))
		var needed := int(cost[id])
		var quantity := row.get_node("Amount") as Label
		quantity.text = "%d / %d" % [available, needed]
		quantity.add_theme_color_override("font_color",LEAF if available >= needed else RUST)
		index += 1
	while _materials.has_node("Material%d"%index):
		_materials.get_node("Material%d"%index).hide()
		index += 1

func render(report: Dictionary) -> void:
	var stage := int(report.stage)
	target = stage + 1
	var complete: bool = stage >= report.steps.size()
	var sent := bool(report.sent) or complete
	var waiting := sent or int(report.soil_state) < 2
	_heading.text = "小满的回信" if sent else "小满的来信"
	_letter.text = str(report.letter)
	var picture: String = ["sprout","sprout","shade","nest","chicks","paradise"][clampi(stage,0,5)]
	_art.set_kind("soil" if int(report.soil_state)<2 else picture)
	_today.text = "花园近况" if waiting else "今日一件事"
	_request.text = str(report.request)
	_materials.visible = not waiting
	_garden_note.visible = waiting
	_garden_note.text = str(report.life.note)
	if not waiting:
		_show_items(report.steps[stage].cost, report.owned)
	_hint.text = str(report.hint)
	var reason := str(report.blocked)
	message.text = "" if waiting or reason == _hint.text else reason
	observe.disabled = false
	observe.position.x = 465 if not waiting else 581
	submit.text = str(report.reply)
	submit.visible = not waiting
	submit.disabled = waiting or reason != ""
	submit.tooltip_text = reason if submit.disabled else ""
	submit.mouse_default_cursor_shape = CURSOR_ARROW if submit.disabled else CURSOR_POINTING_HAND
