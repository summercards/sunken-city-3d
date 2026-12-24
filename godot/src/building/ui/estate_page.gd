extends Control
## Illustrated phase quote. The controller rechecks and owns construction.
const Cozy = preload("res://src/ui/cozy_ui.gd")
const Icon = preload("res://src/ui/project_icon.gd")
const Items = preload("res://src/inventory/item_db.gd")
const TEAL := Color("#21665d")
const RED := Color("#a54128")
const RAIL := Color("#86583d")
const TIMBER := Color("#e4ab6c")
const IVORY := Color("#fff7d9")

var measuring:=false
var fee: Label
var submit: Button
var borrow: Button
var repay: Button
var confirm: Button
var cancel: Button
var message: Label
var confirming := false
var borrowing := false
var _heading: Label
var _materials: Label
var _owed: Label
var _icons: Array[Icon] = []
var _stage := -1
var _stages: Array = []
var _cost: Dictionary = {}
var _review_cost: Dictionary = {}
var _review_owed: Dictionary = {}
var _review_stage := -1
var _review_done := false
var _done := false
var _reason := ""
var _owed_now: Dictionary = {}
var _working := false
var quoting_done := false
var _feedback := ""
var _feedback_error := false

func setup(book: Control) -> void:
	name = "EstatePage"
	position = Vector2(38,76)
	size = Vector2(866,610)
	hide()
	var signature: Label = book._label("自建海区  ·  35 × 25 米",Vector2(560,-53),20,self)
	signature.add_theme_color_override("font_color",TEAL)
	_heading = book._label("",Vector2(22,448),23,self)
	_heading.add_theme_color_override("font_color",TEAL)
	_materials = book._label("",Vector2(22,487),20,self)
	_materials.size = Vector2(465,33)
	message = book._label("",Vector2(22,525),19,self)
	message.name = "EstateMessage"
	message.size = Vector2(442,64)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.max_lines_visible = 3
	message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for kind in ["wood","soil"]:
		var icon := Icon.new()
		icon.set_kind(kind)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		icon.size = Vector2(32,32)
		icon.position = Vector2(22+_icons.size()*217,484)
		add_child(icon)
		_icons.append(icon)
	fee=book._label("",Vector2(550,553),19,self)
	_owed=book._label("",Vector2(550,574),16,self)
	_owed.name="EstateOwed"
	_owed.size=Vector2(306,22)
	_owed.add_theme_color_override("font_color",RED)
	submit = book._button("请木头叔施工",Vector2(556,488),Vector2(278,58),self)
	submit.name = "EstateBuild"
	(submit.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Cozy.MINT
	borrow = book._button("先借料开工",Vector2(691,488),Vector2(147,58),self)
	borrow.name = "EstateBorrow"
	borrow.add_theme_font_size_override("font_size",20)
	(borrow.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Color("#f6d590")
	repay = book._button("还清借料",Vector2(526,488),Vector2(312,58),self)
	repay.name = "EstateRepay"
	repay.add_theme_font_size_override("font_size",22)
	(repay.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Color("#f6d590")
	cancel = book._button("先等等",Vector2(691,488),Vector2(147,58),self)
	cancel.name = "EstateCancel"
	confirm = book._button("确认开工",Vector2(526,488),Vector2(155,58),self)
	confirm.name = "EstateConfirm"
	(confirm.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Color("#fac76f")
	reset()

func reset() -> void:
	confirming = false
	borrowing = false
	_feedback = ""
	_feedback_error = false
	cancel.hide()
	confirm.hide()

func begin_review(borrow_materials := false) -> void:
	_review_stage = _stage
	_review_cost = _cost.duplicate()
	_review_owed = _owed_now.duplicate(true)
	_review_done = _done
	_feedback = ""
	borrowing = borrow_materials
	confirming = true

func feedback(result: Dictionary) -> void:
	_feedback_error = not result.get("ok",false)
	_feedback = str(result.get("reason",""))
	if not _feedback_error and result.get("borrowed",false):
		_feedback = "木头叔先把这一期的材料借给你了。等这期交付完成，还清借料再开下一期。"
	elif not _feedback_error and result.get("repaid",false):
		_feedback = _feedback if not _feedback.is_empty() else "上一期的借料还清了，木头叔说下一期随时可以开工。"
	elif not _feedback_error and (_done or not _reason.is_empty()):
		_feedback = ""
	elif _feedback.is_empty():
		_feedback = "暂时没能开工，请再看看材料。" if _feedback_error else "木头叔接下了这一期，去甲板上看看吧。"
	_message()

func _message() -> void:
	var ink := TEAL
	if confirming and borrowing:
		message.text = "这期的材料和 %d 枚瓶盖，木头叔先借给你？完工并还清借料后，才能开下一期。"%int(_cost.get("coins",0))
	elif confirming:
		message.text = "确认支付材料和 %d 枚瓶盖？本期工时 6 秒。"%int(_cost.get("coins",0))
	elif not _feedback.is_empty():
		message.text = _feedback
		if _feedback_error: ink = RED
	elif not _owed_now.is_empty():
		if _working:
			message.text = "上一期先从木头叔那里借了材料。交付完成并付清借料，才能接着建下一期。"
		elif _done:
			message.text = "木头叔先借的材料还没还清。付清了，这份人情就结清了。"
			ink = RED
		else:
			message.text = "借料还没还清。付清了，木头叔就接着建下一期。"
			ink = RED
	elif _done:
		message.text = "从左侧木梯上楼，沿前廊走到右边，就能登上天台。"
	elif not _reason.is_empty():
		message.text = _reason
		ink = RED
	elif not quoting_done:
		message.text = "木头叔分期施工。手头够就付清，不够可先请他借料。"
	else:
		message.text = "木头叔分期施工，每一期只收这张单上的材料。"
	message.add_theme_color_override("font_color",ink)
	message.tooltip_text = message.text

func render(quote: Dictionary, stock: Dictionary, connected: bool) -> void:
	var stage := int(quote.get("stage",0))
	measuring=quote.get("tool",false) and not quote.get("measured",false)
	var phases: Array = quote.get("stages",[])
	var done := bool(quote.get("done",false))
	var reason := str(quote.get("reason",""))
	if not connected or (not done and (stage<0 or stage>=phases.size())):
		reason = "木头叔还在核对图纸，稍后再来吧。"
	if _stage != stage or _stages != phases or _done != done:
		_stage = stage
		_stages = phases.duplicate()
		_done = done
		_feedback = ""
		queue_redraw()
	if reason != _reason: _feedback = ""
	_reason = reason
	_cost = quote.get("cost",{})
	_owed_now = quote.get("owed",{})
	_working = bool(quote.get("working",false))
	quoting_done = done
	if confirming and (_review_cost != _cost or _review_stage != _stage or _review_owed != _owed_now or done != _review_done or not reason.is_empty()):
		reset()
		if reason.is_empty() and not done:
			_feedback_error = true
			_feedback = "图纸有变化，请再核对一次本期用料。"
	var title := str(phases[stage]) if stage>=0 and stage<phases.size() else "施工安排"
	_heading.text = "潮汐小筑已落成" if done else "第 %d 期  ·  %s" % [stage+1,title]
	if not quote.get("measured",false): _heading.text="第一步  ·  到木台边使用测量器"
	var owes := not _owed_now.is_empty()
	fee.text="瓶盖 %d / %d    ·    工时 6 秒"%[int(stock.get("coins",0)),int(_cost.get("coins",0))] if _cost.has("coins") else ""
	fee.add_theme_color_override("font_color",RED if int(stock.get("coins",0))<int(_cost.get("coins",0)) else TEAL)
	_owed.text = "待还借料：" + _owed_text(_owed_now) if owes else ""
	_materials.visible = done
	_materials.text = "清早去菜园，傍晚在海景露台喝杯茶。"
	for i in _icons.size():
		var id: String = _icons[i].kind
		var need := int(_cost.get(id,0))
		_icons[i].visible = not done and need>0 and not owes
		if not _icons[i].visible: continue
		var have := int(stock.get(id,0))
		var label: Label = _icons[i].get_node_or_null("Count")
		if not label:
			label = Label.new()
			label.name = "Count"
			label.position = Vector2(36,2)
			label.mouse_filter = MOUSE_FILTER_IGNORE
			label.add_theme_font_override("font",Cozy.ui_font())
			label.add_theme_font_size_override("font_size",20)
			_icons[i].add_child(label)
		label.text = "%s %d / %d" % [Items.label(id),have,need]
		label.add_theme_color_override("font_color",RED if have<need else TEAL)
	var can_build := not done and not measuring and not owes and not _working and reason.is_empty()
	submit.visible = not confirming and not owes
	if submit.visible:
		if measuring:
			_fit_button(submit,Vector2(556,488),Vector2(278,58),24)
			submit.disabled=false; submit.text="使用测量器"
		elif done:
			_fit_button(submit,Vector2(556,488),Vector2(278,58),24)
			submit.disabled=true; submit.text="全部落成"
		elif _working:
			_fit_button(submit,Vector2(556,488),Vector2(278,58),24)
			submit.disabled=true; submit.text="施工中…"
		else:
			_fit_button(submit,Vector2(520,488),Vector2(170,58),23)
			submit.disabled=not can_build; submit.text="交料开工"
	submit.mouse_default_cursor_shape = CURSOR_ARROW if submit.disabled else CURSOR_POINTING_HAND
	borrow.visible = not confirming and can_build
	borrow.disabled = not borrow.visible
	if borrow.visible: _fit_button(borrow,Vector2(700,488),Vector2(166,58),19)
	repay.visible = not confirming and owes
	repay.disabled = not repay.visible or _working
	repay.text = "完工后还清借料" if _working else "还清借料"
	if repay.visible: _fit_button(repay,Vector2(520,488),Vector2(330,58),22)
	confirm.visible = confirming
	cancel.visible = confirming
	confirm.disabled = not confirming
	confirm.text = "确认借料开工" if borrowing else "确认开工"
	if borrowing:
		_fit_button(confirm,Vector2(472,488),Vector2(208,58),20)
		_fit_button(cancel,Vector2(692,488),Vector2(166,58),22)
	else:
		_fit_button(confirm,Vector2(528,488),Vector2(150,58),22)
		_fit_button(cancel,Vector2(692,488),Vector2(166,58),22)
	_message()

func _fit_button(button: Button, at: Vector2, extent: Vector2, text_size: int) -> void:
	button.position = at
	button.custom_minimum_size = extent
	button.size = extent
	button.add_theme_font_size_override("font_size", text_size)

func _owed_text(owed: Dictionary) -> String:
	var parts: Array[String]=[]
	for id in ["wood","soil","coins"]:
		if int(owed.get(id,0))>0: parts.append("%s %d"%[Items.label(id),int(owed[id])])
	return " · ".join(parts)

func _line(x: float,y: float,u: float,v: float,ink: Color,w := 2.0) -> void:
	draw_line(Vector2(x,y),Vector2(u,v),ink,w,true)

func _shape(vertices: PackedVector2Array, fill: Color) -> void:
	draw_colored_polygon(vertices,fill)

func _text(at: Vector2, words: String, pixels: int, ink: Color, width := -1) -> void:
	draw_string(Cozy.ui_font(),at,words,HORIZONTAL_ALIGNMENT_LEFT,width,pixels,ink)

func _draw() -> void:
	draw_style_box(Cozy.surface(Color("#fffdf3"),17),Rect2(0,0,529,426))
	draw_style_box(Cozy.surface(Color("#efe4c9"),17),Rect2(543,0,323,426))
	draw_style_box(Cozy.surface(Color("#fffdf3"),17),Rect2(0,438,866,158))
	_text(Vector2(562,37),"木头叔的施工单",23,TEAL)
	_text(Vector2(782,36),"%d / %d" % [mini(_stage,_stages.size()),_stages.size()],19,TEAL)
	var step := minf(44.0,361.0/maxi(1,_stages.size()))
	for i in _stages.size():
		var y := 53+step*(i+.5)
		var active := i==_stage and not _done
		var finished := i<_stage or _done
		if active:
			draw_style_box(Cozy.surface(Color("#fffcdf"),13),Rect2(553,y-step*.47,303,step*.94))
		draw_circle(Vector2(575,y),12,TEAL if finished else (Color("#f2b656") if active else Color("#dbceaf")),true,-1,true)
		if finished:
			_line(569,y,574,y+5,IVORY,2.5)
			_line(574,y+5,582,y-5,IVORY,2.5)
		else:
			_text(Vector2(566 if i>=9 else 570,y+6),str(i+1),16,Cozy.INK)
		var words := str(_stages[i])
		var pixels := 20
		while pixels>15 and Cozy.ui_font().get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x>252: pixels-=1
		_text(Vector2(597,y+7),words,pixels,TEAL if active or finished else Cozy.INK,252)
	if not _done: _text(Vector2(620,474),"背包已有 / 本期所需",17,TEAL)
	_map()
	_text(Vector2(17,365),"草顶下，楼下是大客厅和厨房，楼上只留一间卧室。",18,TEAL)
	_text(Vector2(17,390),"阅读角挨着花房侧廊，向右走，登上海景露台。",18,Cozy.INK)
	_text(Vector2(17,414),"制造区接出四十八畦菜园，装上太阳能板和海水净化器。",18,Cozy.INK)

func _map() -> void:
	draw_style_box(Cozy.surface(Color("#98d1d2"),13),Rect2(7,7,515,332))
	for i in 93:
		var x := 14+fmod(i*77.6,486)
		var y := 17+fmod(i*29.3,316)
		_line(x,y,x+9+i%11,y,Color("#eaf8dcad") if i%3 else Color("#639fac98"))
	# The little bridge on the left starts at the existing workshop.
	draw_rect(Rect2(14,180,109,36),RAIL)
	for i in 11: draw_rect(Rect2(14+i*10,181,9,29),TIMBER)
	draw_rect(Rect2(8,166,29,62),RAIL)
	for i in 6: draw_rect(Rect2(8,167+i*10,29,9),Color("#f5ce89"))
	_text(Vector2(15,154),"制造区",17,TEAL)
	_shape([Vector2(96,100),Vector2(448,100),Vector2(500,313),Vector2(50,313)],Color("#548d87"))
	_shape([Vector2(96,94),Vector2(448,94),Vector2(500,307),Vector2(50,307)],RAIL)
	_shape([Vector2(96,90),Vector2(448,90),Vector2(500,298),Vector2(50,298)],Color("#edc181"))
	for i in 23:
		var y := 95+i*9
		_line(97-i*2,y,447+i*2.25,y,Color("#d19b5e"),1.25)
	_cabin()
	# Six by four beds in each wing. The open strip through the centre stays walkable.
	for side in [-1,1]:
		for row in 4:
			for col in 6:
				var x: float = 274+side*(44+col*26+row*3)
				var y: float = 219+row*20
				draw_rect(Rect2(x-12,y-6,24,16),RAIL)
				draw_rect(Rect2(x-10,y-5,20,12),Color("#694536"))
				for plant in [-1,1]:
					var center := Vector2(x+plant*4,y-3)
					draw_circle(center,6,Color("#3e794c"),true,-1,true)
					draw_circle(center+Vector2(-1,-3),4,Color("#99c34d"),true,-1,true)
					if (row+col)%3 == 0: draw_circle(center,3,Color("#e55736"),true,-1,true)
	_text(Vector2(100,329),"西菜园",17,TEAL)
	_text(Vector2(386,329),"东菜园",17,TEAL)
	_text(Vector2(231,329),"迎海步道",17,TEAL)

func _cabin() -> void:
	# South elevation. The loft and both floors are one cottage with a shared gable.
	const CORAL := Color("#d96653")
	const MINT := Color("#62b3a3")
	const SEA := Color("#347778")
	draw_rect(Rect2(177,82,204,117),Color("#4e8a80"))
	draw_rect(Rect2(180,74,142,120),MINT)
	_shape([Vector2(179,76),Vector2(251,22),Vector2(323,76)],MINT)
	for i in 18:
		var x := 182+i*8
		_line(x,26+absf(251-x)*.72,x,193,Color("#448f81"),1.4)
	_line(181,74,181,194,IVORY,6)
	_line(320,74,320,194,IVORY,6)
	# Thick, staggered straw bundles around the triangular attic light.
	for side in [-1,1]:
		var edge: int = 251 + side*83
		_line(251,24,edge,83,RAIL,19)
		_line(251,20,edge,79,CORAL,17)
		_line(251,19,edge,78,Color("#e0a146"),13)
		for i in 23:
			var tuft := Vector2(251+side*i*3.85,17+i*2.63)
			draw_circle(tuft,6.3+sin(i*4.0),Color("#f2bf63"),true,-1,true)
			_line(tuft.x-side*2,tuft.y-3,tuft.x+side*4,tuft.y+2,Color("#ffe39b"),2.3)
	var loft := PackedVector2Array([Vector2(250,42),Vector2(226,64),Vector2(274,64),Vector2(250,42)])
	draw_colored_polygon(loft.slice(0,3),SEA)
	draw_polyline(loft,IVORY,3,true)
	_line(250,43,250,64,IVORY)
	# Upstairs reading nook and bedroom, downstairs kitchen and living room.
	for level in 2:
		var y := 86+level*55
		_shutters(198,y,36)
		_shutters(266,y,36)
		_line(176,y+45,383,y+45,RAIL,6)
		_line(176,y+42,383,y+42,IVORY,4)
	draw_rect(Rect2(235,152,31,40),IVORY)
	draw_rect(Rect2(239,155,23,36),SEA)
	draw_rect(Rect2(242,159,17,13),Color("#ffd788"))
	draw_circle(Vector2(257,179),2,IVORY)
	# Flower gallery and the sun deck on the eastern side.
	draw_rect(Rect2(324,83,55,101),SEA)
	for x in [328,344,360]:
		draw_rect(Rect2(x,87,13,31),Color("#aadcd3"))
		_line(x,87,x,126,IVORY,3)
		_line(x,104,x+13,104,IVORY,2)
		draw_rect(Rect2(x,144,13,27),Color("#ffdf9a"))
	_flower_box(327,120,48)
	_shape([Vector2(323,36),Vector2(366,36),Vector2(393,80),Vector2(323,80)],Color("#f2bd7f"))
	_line(322,82,393,82,RAIL,5)
	for j in 4: _line(329+20*j,67,329+20*j,81,IVORY)
	_line(326,67,392,67,IVORY,3)
	draw_circle(Vector2(350,55),10,RAIL,true,-1,true)
	draw_circle(Vector2(350,53),10,TIMBER,true,-1,true)
	for x in [333,367]: draw_circle(Vector2(x,54),5,RAIL,true,-1,true)
	_line(373,54,373,19,RAIL,2)
	_shape([Vector2(373,19),Vector2(394,25),Vector2(373,33)],CORAL)
	_text(Vector2(295,27),"海景露台",17,TEAL)
	_stairs(114,205,142,133)
	_stairs(401,133,376,82)
	_text(Vector2(54,71),"上二楼",17,TEAL)
	_line(115,74,153,131,TEAL)
	_text(Vector2(424,54),"上天台",17,TEAL)
	_line(417,59,395,82,TEAL)
	# Harvest sunlight on the deck. Leave the path between the two gardens open.
	for x in [103,137]: _line(x,131,x,144,RAIL,4)
	var solar := PackedVector2Array([Vector2(98,109),Vector2(138,109),Vector2(145,133),Vector2(91,133)])
	draw_colored_polygon(solar,Color("#315875"))
	for i in 5: _line(98+10*i,109,91+i*13.5,133,IVORY,1.3)
	for i in 3: _line(98-i*3.5,109+12*i,138+i*3.5,109+12*i,IVORY,1.3)
	draw_style_box(Cozy.surface(SEA,7),Rect2(409,158,37,39))
	draw_style_box(Cozy.surface(Color("#b6e6df"),5),Rect2(412,161,31,31))
	_line(409,179,399,179,RAIL,4)
	_line(399,179,399,190,RAIL,4)
	_line(416,168,439,168,SEA,3)
	_line(416,179,439,179,SEA,3)
	draw_circle(Vector2(399,195),3,Color("#54b9d1"),true,-1,true)

func _shutters(x: float,y: float,w: float) -> void:
	draw_rect(Rect2(x-2,y-2,w+4,33),IVORY)
	draw_rect(Rect2(x+1,y+1,w-2,27),Color("#336669"))
	draw_rect(Rect2(x+3,y+3,w-6,23),Color("#ffda88"))
	for edge in [x-11,x+w+2]:
		draw_rect(Rect2(edge,y,9,29),IVORY)
		for j in 5: _line(edge+1,y+4+5*j,edge+8,y+4+5*j,Color("#cea985"),1.5)
	for side in [-1,1]:
		var s: float = x if side<0 else x+w
		_shape([Vector2(s,y+1),Vector2(s-side*14,y+1),Vector2(s-side*6,y+17),Vector2(s-side*8,y+27),Vector2(s,y+27)],Color("#fffdf3"))
	_line(x+w/2,y,x+w/2,y+28,IVORY)
	_line(x,y+13,x+w,y+13,IVORY)
	_flower_box(x-1,y+30,w+2)

func _flower_box(x: float,y: float,w: float) -> void:
	draw_rect(Rect2(x,y,w,9),Color("#ad4539"))
	draw_rect(Rect2(x,y,w,6),Color("#ee7d66"))
	for j in 6:
		var p := Vector2(x+4+j*(w-8)/5.0,y-1-sin(j*4.0)*2)
		draw_circle(p,4.8,Color("#478154"),true,-1,true)
		draw_circle(p+Vector2(1,-3),2.8,Color("#fff3c8") if j%2 else Color("#f96150"),true,-1,true)

func _stairs(x: float,y: float,u: float,v: float) -> void:
	for i in 10:
		var p := lerpf(x,u,i/9.0)
		var q := lerpf(y,v,i/9.0)
		_line(p,q,p+35,q,RAIL,7)
		_line(p,q-1,p+35,q-1,IVORY,4)
	for edge in [0,35]: _line(x+edge,y,u+edge,v,RAIL,3)
