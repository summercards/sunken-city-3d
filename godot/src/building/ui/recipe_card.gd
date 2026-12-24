extends Button
## A photograph and a shopping list. An incomplete list still allows a preview.
const Thumb = preload("res://src/building/ui/recipe_thumbnail.gd")
const Icon = preload("res://src/ui/project_icon.gd")
const Items = preload("res://src/inventory/item_db.gd")
const Cozy = preload("res://src/ui/cozy_ui.gd")
const Catalog = preload("res://src/building/building_catalog.gd")
const READY := Color("#216153")
const SHORT := Color("#a44028")
var kind := ""
var image: TextureRect
var _hover := false
var _focused := false
var _lift := 0.0
var _base := Vector2.ZERO
var _cost: Label
var _name: Label
var font: Font
var shortage := false
var _costs: Dictionary = {}
var _paper: StyleBoxFlat
var _mat: StyleBoxFlat
var _edge: StyleBoxFlat

func configure(recipe: String, title: String, cost: String, face: Font) -> void:
	kind = recipe
	font = face
	custom_minimum_size = Vector2(166,219)
	size = custom_minimum_size
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus"]: add_theme_stylebox_override(state,StyleBoxEmpty.new())
	_paper = Cozy.surface(Color("#fffdf4"),15)
	_paper.shadow_size = 4
	_paper.shadow_offset = Vector2(0,3)
	_mat = Cozy.surface(Color("#cee4dd"),10)
	if Catalog.is_platform(kind): _mat.bg_color = Color("#bfdedc")
	elif Catalog.role(kind) == "planter": _mat.bg_color = Color("#d6e4c2")
	elif Catalog.category(kind) == Catalog.CATEGORY_DECORATION: _mat.bg_color = Color("#f6ddbb")
	_edge = Cozy.surface(Color.TRANSPARENT,17)
	_edge.set_border_width_all(3)
	_edge.border_color = Color("#208370")
	_name = _label(title,Vector2(5,136),20)
	_name.size = Vector2(156,27)
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.add_theme_color_override("font_color",Color("#3d5149"))
	_fit(_name,20,16)
	tooltip_text = title+"\n"+cost
	image = Thumb.new()
	image.position = Vector2(10,8)
	image.size = Vector2(146,122)
	image.configure(recipe)
	add_child(image)
	var needs: Dictionary = Catalog.RECIPES[kind].cost
	var y := 166 if needs.size()>1 else 176
	for id in needs:
		var icon := Icon.new()
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(13,y-2)
		icon.size = Vector2(25,25)
		icon.set_kind(id)
		add_child(icon)
		var row := _label("",Vector2(38,y-1),17)
		row.size = Vector2(120,23)
		row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_costs[id] = row
		if _cost == null: _cost = row
		y += 23
	mouse_entered.connect(func(): _hover=true; _animate())
	mouse_exited.connect(func(): _hover=false; _animate())
	focus_entered.connect(func(): _focused=true; _animate())
	focus_exited.connect(func(): _focused=false; _animate())
	visibility_changed.connect(func(): if is_visible_in_tree(): image.request_image())
	set_process(false)

func set_stock(stock: Dictionary) -> void:
	shortage = false
	var lines: Array[String] = [_name.text]
	for id in _costs:
		var have := int(stock.get(id,0))
		var need := int(Catalog.RECIPES[kind].cost[id])
		var missing := have < need
		var row: Label = _costs[id]
		var desc := "%s %d/%d" % [Items.label(id),have,need]
		if missing:
			shortage = true
			desc += " 缺%d" % (need-have)
		lines.append(desc)
		if desc == row.text: continue
		row.text = desc
		row.add_theme_color_override("font_color",SHORT if missing else READY)
		_fit(row,17,13)
	tooltip_text = "\n".join(lines)

func _fit(label: Label, pixels: int, minimum: int) -> void:
	while pixels>minimum and font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x>label.size.x:
		pixels-=1
	label.add_theme_font_size_override("font_size",pixels)

func place(at: Vector2) -> void:
	_base=at
	position=at-Vector2(0,_lift)

func _label(value: String, at: Vector2, pixels: int) -> Label:
	var node := Label.new()
	node.text = value
	node.position = at
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_override("font",font)
	node.add_theme_font_size_override("font_size",pixels)
	add_child(node)
	return node

func _animate() -> void:
	queue_redraw()
	set_process(true)

func _process(delta: float) -> void:
	var goal := 4.0 if Cozy.motion_enabled and (_hover or _focused) else 0.0
	_lift = move_toward(_lift,goal,delta*42)
	position = _base-Vector2(0,_lift)
	if _lift == goal: set_process(false)

func _draw() -> void:
	var bounds := Rect2(Vector2.ZERO,size)
	draw_style_box(_paper,bounds)
	draw_style_box(_mat,Rect2(7,7,152,125))
	# Faint graph paper lets pale beams, railings and rooftops read clearly.
	for x in range(23,154,16): draw_line(Vector2(x,9),Vector2(x,130),Color("#fffef636"))
	for y in range(20,126,16): draw_line(Vector2(9,y),Vector2(157,y),Color("#fffef636"))
	draw_line(Vector2(14,163),Vector2(152,163),Color("#dedccc"))
	if _hover or _focused:
		_edge.border_color = Color("#208370") if _focused else Color("#ca8b3c")
		draw_style_box(_edge,bounds.grow(1.5))
