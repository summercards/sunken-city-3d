extends Control
## Sketch pinned into unused space on short recipe pages. No extra buttons.
const Cozy = preload("res://src/ui/cozy_ui.gd")
const Icon = preload("res://src/ui/project_icon.gd")
const TIPS := {
	"planting": ["种下第二茬", "两种培养土都能种一株。\n木板边上还剩一点空，就铺小畦吧。", "sprout"],
	"platform": ["把院子伸向海面", "站在甲板边接一块新木台。\n想另起一座小岛，就带上木板，乘船到空旷的水面。", "repair"],
	"structure": ["让窗朝着菜园", "先把墙立在木台上。\n站在门边往屋里看，就能顺着墙头试放屋顶。", "birdhouse"],
	"living": ["一间自己的屋子", "在床边留个放书的角落。\n再把沙发朝向窗外，坐下来就能看见海。", "birdhouse"],
	"lamps": ["把海风带进屋", "门边的灯，窗下的花盆。\n等天色暗下来，回家的路还亮着。", "gull"],
	"utilities": ["阳光和海水", "给太阳能板留一处向阳的空地。\n再给净水设备挑个顺手的位置。", "repair"],
	"decoration": ["留一盏回家的灯", "把油灯放在下船的地方。\n夜里从海上望过去，就认得回家的那块木板。", "gull"],
	"all": ["第一畦留给生菜", "手边的木板不多？\n先把小块培养土铺在空甲板上，等下一次收成。", "sprout"],
}
var _note: Panel
var _title: Label
var _body: Label
var _badge: TextureRect
var _landscape := true

func setup() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	position = Vector2(38,145)
	size = Vector2(870,452)
	_note = Panel.new()
	_note.mouse_filter = MOUSE_FILTER_IGNORE
	var paper := Cozy.surface(Color("#fff2c1"),12)
	paper.shadow_size = 4
	paper.shadow_offset = Vector2(0,3)
	_note.add_theme_stylebox_override("panel",paper)
	add_child(_note)
	_title = _label(Vector2(20,20),25,Color("#396453"))
	_body = _label(Vector2(20,73),20,Color("#65563f"))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_badge = Icon.new()
	_badge.size = Vector2(65,65)
	_badge.mouse_filter = MOUSE_FILTER_IGNORE
	_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_note.add_child(_badge)

func _label(at: Vector2,pixels: int, ink: Color) -> Label:
	var label := Label.new()
	label.position = at
	label.add_theme_font_override("font",Cozy.ui_font())
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",ink)
	label.add_theme_constant_override("line_spacing",6)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	_note.add_child(label)
	return label

func present(count: int, group: String, first_page: bool) -> void:
	_landscape = count <= 5
	_note.visible = count <= 3 or count in [6,7,8]
	visible = _landscape or _note.visible
	if not visible: return
	queue_redraw()
	if not _note.visible: return
	var slots := count if _landscape else count-5
	var tip := group
	if group == "all" and not first_page: tip = "planting"
	elif group == "all" and count > 5: tip = "structure"
	var entry: Array = TIPS.get(tip, TIPS.all)
	_note.position = Vector2(176*slots,5 if _landscape else 238)
	_note.size = Vector2(870-176*slots,209)
	_title.text = entry[0]
	_body.size = Vector2(_note.size.x-40,126)
	_body.text = entry[1]
	_badge.set_kind(entry[2])
	_badge.position = Vector2(_note.size.x-78,5)

func _shape(points: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(points,color)

func _line(a: Vector2,b: Vector2,ink: Color,w := 2.0) -> void:
	draw_line(a,b,ink,w,true)

func _draw() -> void:
	if not _landscape: return
	# Postcard. The sketch occupies the empty second row, with a sea cottage and garden.
	draw_set_transform(Vector2(0,236))
	draw_style_box(Cozy.surface(Color("#fffdf3"),13),Rect2(0,0,870,214))
	draw_style_box(Cozy.surface(Color("#b6dfe2"),9),Rect2(7,7,856,200))
	draw_circle(Vector2(448,61),36,Color("#ffe7a5"),true,-1,true)
	for cloud in [Vector2(386,37),Vector2(787,55),Vector2(482,83)]:
		for i in 4:
			draw_circle(cloud+Vector2(i*15,-sin(i)*6),12+sin(i)*4,Color("#fff9e6"),true,-1,true)
	for bird in [Vector2(520,36),Vector2(544,53),Vector2(703,32)]:
		for sign_x in [-1,1]:
			_line(bird,bird+Vector2(8*sign_x,-5),Color("#50798b"),2.6)
	_shape([Vector2(7,114),Vector2(273,75),Vector2(355,105),Vector2(424,84),Vector2(530,108),Vector2(710,72),Vector2(780,100),Vector2(863,77),Vector2(863,132),Vector2(7,132)],Color("#85b6ad"))
	draw_style_box(Cozy.surface(Color("#5aafaf"),8),Rect2(7,114,856,93))
	for i in 86:
		var p := Vector2(30+fmod(i*103.3,795.0),118+fmod(i*37.6,85.0))
		_line(p,p+Vector2(6+i%22,0),Color("#e4fcde91") if i%2 else Color("#348d9560"),2.0)
	# A small sailboat on the horizon.
	_shape([Vector2(416,128),Vector2(473,128),Vector2(462,140),Vector2(428,140)],Color("#a04e39"))
	_line(Vector2(444,126),Vector2(444,81),Color("#7b523d"))
	_shape([Vector2(440,86),Vector2(440,124),Vector2(420,124)],Color("#fffaf2"))
	_shape([Vector2(448,92),Vector2(448,124),Vector2(469,124)],Color("#ffcc78"))
	_cottage()
	# Taped journal excerpt on the left.
	draw_style_box(Cozy.surface(Color("#fffbed"),6),Rect2(28,22,332,163))
	for y in [104,141]: _line(Vector2(47,y),Vector2(340,y),Color("#e6dcca"))
	for p in [Vector2(21,36),Vector2(305,171)]:
		_shape([p,p+Vector2(48,-26),p+Vector2(57,-11),p+Vector2(9,15)],Color("#eaa38cc4"))
	var face := Cozy.ui_font()
	draw_string(face,Vector2(55,66),"木头叔的手记",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color("#32756c"))
	draw_string(face,Vector2(54,98),"搭房子，先给窗户挑个风景。",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Cozy.INK)
	draw_string(face,Vector2(54,135),"我那一扇，望出去全是番茄。",HORIZONTAL_ALIGNMENT_LEFT,-1,20,Cozy.INK)
	draw_set_transform(Vector2.ZERO)

func _cottage() -> void:
	# Warm siding behind a broad red roof, slatted deck and a row of tomatoes.
	const POST := Color("#875239")
	for x in [534,581,685,788]:
		_line(Vector2(x,163),Vector2(x,196),POST,9)
	_shape([Vector2(495,175),Vector2(565,135),Vector2(761,135),Vector2(824,175)],Color("#f6c583"))
	for x in range(502,824,23):
		_line(Vector2(x,174),Vector2(663+(x-663)*.59,136),Color("#cf9561"))
	_line(Vector2(495,177),Vector2(824,177),Color("#a55e43"),7)
	_shape([Vector2(567,145),Vector2(567,82),Vector2(630,32),Vector2(692,82),Vector2(692,145)],Color("#fff4cc"))
	draw_rect(Rect2(692,82,65,63),Color("#efc78a"))
	for y in range(94,144,10): _line(Vector2(569,y),Vector2(755,y),Color("#bb8a502f"))
	draw_rect(Rect2(695,25,19,36),POST)
	_shape([Vector2(628,28),Vector2(708,28),Vector2(774,88),Vector2(692,88)],Color("#cc6447"))
	for x in range(637,710,14): _line(Vector2(x,30),Vector2(x+60,86),Color("#e7835d"),5)
	for x in [556,697]: _line(Vector2(629,30),Vector2(x,88),Color("#a95340"),10)
	for x in [568,690,754]: _line(Vector2(x,86),Vector2(x,146),Color("#fff9e9"),6)
	draw_circle(Vector2(628,67),13,POST,true,-1,true)
	draw_circle(Vector2(628,67),9,Color("#88c6cc"),true,-1,true)
	draw_rect(Rect2(613,96,32,51),Color("#347977"))
	draw_circle(Vector2(638,122),3,Color("#ffcf64"))
	for x in [578,654,707]:
		draw_rect(Rect2(x,97,26,29),POST)
		draw_rect(Rect2(x+3,100,20,23),Color("#80b6ca"))
		_line(Vector2(x+13,100),Vector2(x+13,123),Color.WHITE)
		_line(Vector2(x+2,111),Vector2(x+24,111),Color.WHITE)
	for x in [555,714,768]:
		draw_rect(Rect2(x-22,144,45,18),Color("#a76142"))
		for i in 7:
			var p := Vector2(x-19+i*6,139-sin(i*2)*7)
			draw_circle(p,10,Color("#548557") if i%2 else Color("#87ab59"),true,-1,true)
			if i%2==0: draw_circle(p+Vector2(0,5),4.5,Color("#ed6442"),true,-1,true)
