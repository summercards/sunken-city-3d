extends PanelContainer
const Trim = preload("res://src/building/cottage_trim.gd")
const COLORS := [Color.TRANSPARENT,Color("43b9b0"),Color("eb8e84"),Color("ffefcd"),Color("416997"),Color("e0a149"),Color("8ba578")]
const NAMES := ["原色","浅海","珊瑚","贝壳","靛蓝","蜂蜜","鼠尾草"]
const TYPES := ["wall_5m","window_wall_5m","door_frame_5m","roof_slope_5x5","roof_flat_5x5","post_5m","beam_5m","stairs_5m","platform_5x5","railing_5m"]
var selected := 1
var swatches: Array[Button] = []
var title:=Label.new()
var bucket := ""

static func accepts(kind: String) -> bool:
	return kind in TYPES

static func apply_to(node: Node3D, row: Dictionary) -> void:
	var idx:=int(row.get("paint",0))
	node.set_meta("paint_index",idx)
	var model:=node.get_node("Model") as Node3D
	var tint: Color=COLORS[idx]
	Trim.paint(model,tint)
	var finish: StandardMaterial3D
	if idx:
		finish=StandardMaterial3D.new()
		finish.albedo_color=tint
		finish.roughness=0.8
	for child in model.get_children():
		if child is MeshInstance3D and str(child.name).begins_with("part_"):
			if row.kind in ["door_frame_5m","wall_5m","window_wall_5m"]:
				var depth: float=child.get_aabb().size.z
				if absf(depth-0.045)>0.002: continue
			child.material_override=finish

func configure(exit: Callable) -> void:
	var paper:=StyleBoxFlat.new()
	paper.bg_color=Color("fff4da")
	paper.set_corner_radius_all(16)
	paper.set_content_margin_all(14)
	add_theme_stylebox_override("panel",paper)
	var column:=VBoxContainer.new()
	add_child(column)
	title.add_theme_color_override("font_color",Color("244e52"))
	title.add_theme_font_size_override("font_size",20)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var line:=HBoxContainer.new()
	column.add_child(line)
	for i in COLORS.size():
		var btn:=Button.new()
		btn.text=NAMES[i]
		btn.custom_minimum_size=Vector2(80,44)
		btn.focus_mode=Control.FOCUS_NONE
		btn.pressed.connect(choose.bind(i))
		swatches.append(btn)
		line.add_child(btn)
	var close:=Button.new()
	close.text="收起"
	close.pressed.connect(exit)
	line.add_child(close)
	choose(1)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal=Control.GROW_DIRECTION_BOTH
	grow_vertical=Control.GROW_DIRECTION_BEGIN
	offset_top-=32
	offset_bottom-=32
	hide()

func choose(index: int) -> void:
	selected=index
	title.text="油漆桶   ·   "+NAMES[index]+"    点选建筑区块涂刷    数字键选色    Esc 收起"
	for i in swatches.size():
		var style:=StyleBoxFlat.new()
		style.bg_color=Color.WHITE if i==0 else COLORS[i]
		style.set_corner_radius_all(9)
		style.set_border_width_all(4 if i==index else 1)
		style.border_color=Color("143540") if i==index else Color("d5c9a9")
		for state in ["normal","hover","pressed"]: swatches[i].add_theme_stylebox_override(state,style)
		for state in ["font_color","font_hover_color","font_pressed_color"]:
			swatches[i].add_theme_color_override(state,Color.WHITE if i==4 else Color("18333e"))
