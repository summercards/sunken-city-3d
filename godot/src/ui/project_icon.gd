extends "res://src/ui/icon_tile.gd"
## Illustrated 72 px project tiles. Keep normal inventory art for material IDs.
const OUTLINE := Color("714d39")
const HONEY := Color("fcb549")
const TIMBER := Color("d88644")
const LEAF := Color("619b50")
const FERN := Color("3b7859")
const SEA := Color("3699a5")
const BLUE := Color("325e78")
const CLOUD := Color("fff8e4")
const PINE_COLOR := Color("b16f40")
const STEPS := ["sprout","shade","nest","chicks","fledge"]
const FACILITIES := ["repair","conservatory","birdhouse","gull","pond","paradise","soil","nutrient_mud"]

func set_kind(value: String, as_silhouette := false) -> void:
	if value not in FACILITIES and value not in STEPS:
		super.set_kind(value,as_silhouette)
		return
	if kind==value and not silhouette: return
	silhouette = false
	kind = value
	texture = null
	modulate = Color.WHITE
	queue_redraw()

func _draw() -> void:
	if kind not in FACILITIES and kind not in STEPS:
		super._draw()
		return
	var factor := minf(size.x,size.y)/72.0
	if factor<=0.0: return
	draw_set_transform(size*.5-Vector2.ONE*36*factor,0,Vector2.ONE*factor)
	_oval(36,61,24,4,Color("92692a32"),0)
	match kind:
		"soil","nutrient_mud":
			_oval(36,45,30,15,PINE_COLOR)
			_oval(28,37,18,11,TIMBER)
			_oval(48,40,14,9,OUTLINE)
			if kind=="nutrient_mud":
				_oval(27,24,15,8,LEAF,2,.59)
				_oval(43,20,13,8,FERN,2,-.71)
		"repair": _repair()
		"conservatory": _greenhouse()
		"birdhouse": _house()
		"gull": _gull(false)
		"pond": _pond()
		"paradise","shade": _tree(kind=="paradise")
		"sprout": _sprout()
		"nest","chicks": _nest(kind=="chicks")
		"fledge": _gull(true)
	draw_set_transform(Vector2.ZERO)

func _line(x: float,y: float,u: float,v: float,ink: Color,w := 2.0) -> void:
	draw_line(Vector2(x,y),Vector2(u,v),ink,w,true)
	draw_circle(Vector2(x,y),w*.5,ink,true,-1,true)
	draw_circle(Vector2(u,v),w*.5,ink,true,-1,true)

func _shape(points: PackedVector2Array,fill: Color,stroke := 1.7) -> void:
	var colors := PackedColorArray()
	for p in points:
		colors.append(fill.lightened(.16-.002*p.y) if p.y<31 else fill.darkened(.003*(p.y-31)))
	draw_polygon(points,colors)
	if stroke>0:
		points.append(points[0])
		draw_polyline(points,fill.darkened(.43),stroke,true)

func _oval(x: float,y: float,w: float,h: float,fill: Color,stroke := 1.7,angle := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 22:
		pts.append(Vector2(x,y)+(Vector2.from_angle(i*TAU/22)*Vector2(w,h)).rotated(angle))
	_shape(pts,fill,stroke)

func _block(x: float,y: float,w: float,h: float,fill: Color) -> void:
	_shape([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h),Vector2(x,y+h)],fill)

func _repair() -> void:
	_shape([Vector2(6,32),Vector2(22,18),Vector2(48,18),Vector2(61,32),Vector2(61,54),Vector2(6,54)],CLOUD)
	_block(10,34,44,22,Color("f2cc8b"))
	_block(18,41,12,15,SEA)
	_shape([Vector2(4,33),Vector2(20,14),Vector2(48,14),Vector2(63,33)],Color("c65a3e"))
	for i in 3: _line(17+i*12,30,25+i*8,18,Color("ff9459"),3)
	_line(34,59,55,23,OUTLINE,10)
	_line(34,59,55,23,HONEY,6)
	_shape([Vector2(41,16),Vector2(47,8),Vector2(64,20),Vector2(67,31),Vector2(57,26),Vector2(55,30)],BLUE)
	_line(48,12,59,20,CLOUD,2)

func _greenhouse() -> void:
	_shape([Vector2(6,56),Vector2(6,32),Vector2(21,16),Vector2(43,16),Vector2(56,33),Vector2(56,56)],Color("91deda"))
	_line(8,34,53,34,CLOUD,3)
	for x in [13,24,35,46]: _line(x,32,x,55,Color("f3ffe3"),2)
	_line(14,30,23,19,CLOUD,3)
	_line(25,30,31,19,CLOUD,3)
	for i in 3:
		_oval(13+i*13,47,7,4,LEAF,1,-.58)
		_oval(19+i*13,49,5,3,FERN,1,.44)
	_block(5,54,53,5,TIMBER)
	_shape([Vector2(39,59),Vector2(46,24),Vector2(56,24),Vector2(62,59)],Color("f4cb89"))
	_block(47,47,7,12,BLUE)
	for i in 4:
		var d := Vector2.from_angle(.53+i*PI*.5)
		var p := Vector2(51,25)
		_shape([p,p+d*12+d.orthogonal()*5,p+d*19,p+d*10-d.orthogonal()*2],Color("e97044"))
	_oval(51,25,4,4,HONEY)

func _house() -> void:
	_block(31,39,9,24,TIMBER)
	_shape([Vector2(12,26),Vector2(33,9),Vector2(56,26),Vector2(55,52),Vector2(13,52)],HONEY)
	for x in [18,28,40,50]: _line(x,27,x,50,TIMBER,1.3)
	_shape([Vector2(6,27),Vector2(33,5),Vector2(63,27),Vector2(58,32),Vector2(33,15),Vector2(10,32)],SEA)
	_line(11,26,33,9,Color("a7ede5"),2)
	_oval(34,33,10,10,OUTLINE)
	_oval(34,44,5,3,TIMBER)
	_block(10,50,49,5,SEA)
	_oval(58,46,9,4,LEAF,1,-.77)

func _pond() -> void:
	_oval(35,45,30,16,TIMBER)
	_oval(35,42,29,14,Color("75d1cf"),2.5)
	_oval(36,44,21,6,SEA,1)
	_shape([Vector2(29,35),Vector2(13,29),Vector2(18,39),Vector2(11,47),Vector2(31,45)],Color("ed7448"))
	_oval(39,33,18,11,Color("fe8c50"),1.8,-.36)
	_oval(36,36,4,9,CLOUD,0,-.38)
	_oval(47,28,2.6,2.7,OUTLINE,0)
	_line(8,20,13,25,SEA,3.4)
	_oval(20,16,3,5,Color("75d1cf"),1,-.35)
	_oval(58,10,3,3,Color("75d1cf"),1)
	_oval(63,18,2,2,SEA,1)
	_line(24,49,32,50,CLOUD,2)
	_line(46,45,52,43,CLOUD,2)

func _tree(island: bool) -> void:
	if island:
		_oval(36,56,32,9,SEA)
		_block(11,40,48,17,Color("f3ca8b"))
		for i in 4: _block(16+i*11,45,6,7,BLUE)
		_line(9,39,62,39,FERN,6)
	else:
		_oval(36,56,26,6,LEAF)
	_line(35,54 if not island else 39,35,21,OUTLINE,10)
	_line(37,52 if not island else 38,37,21,TIMBER,5)
	_line(35,40,22,27,OUTLINE,5)
	_line(36,39,51,26,OUTLINE,5)
	var y := 22 if island else 26
	for p in [Vector2(18,y+5),Vector2(49,y+6),Vector2(31,y-3),Vector2(42,y-1)]:
		_oval(p.x,p.y,14,12,FERN)
	for p in [Vector2(17,y+2),Vector2(51,y+2),Vector2(32,y-5),Vector2(39,y)]:
		_oval(p.x,p.y,12,10,LEAF,0)
		_oval(p.x-5,p.y-5,5,2.5,Color("bddd68"),0,-.43)
	if island:
		for p in [Vector2(19,33),Vector2(32,21),Vector2(47,31),Vector2(52,17)]:
			_oval(p.x,p.y,3.4,3.3,Color("ff9170"),1)
		for x in [12,22,51,58]: _line(x,39,x,45+x%6,LEAF,3)

func _sprout() -> void:
	_oval(35,52,28,9,TIMBER)
	_oval(28,49,11,7,Color("96663b"))
	_line(36,49,34,24,FERN,5)
	_oval(21,27,16,9,Color("8ec44f"),2,.54)
	_oval(48,21,16,10,LEAF,2,-.64)
	_line(14,23,34,35,Color("e2ed98"),2)
	_line(36,31,54,17,Color("d7ee8a"),2)
	_oval(52,32,3.4,4.3,Color("8be0e8"),1)
	_oval(51,31,1.2,1.4,Color.WHITE,0)

func _nest(chicks: bool) -> void:
	_oval(35,45,28,15,Color("98582e"))
	for i in 2:
		var x := 25+21*i
		_oval(x,30,11,15,CLOUD,1.4,(i-.5)*.72)
		if chicks:
			_oval(x,21,12,11,Color("ffd97e"))
			_oval(x-4,20,2,2,OUTLINE,0)
			_oval(x+4,20,2,2,OUTLINE,0)
			_oval(x,25,3.2,1.8,Color("f08831"),1)
		else:
			for p in [Vector2(-4,0),Vector2(1,-6),Vector2(4,2)]:
				_oval(x+p.x,30+p.y,1.9,1.6,TIMBER,0)
	for i in 4:
		_oval(35,44+i*4,27-i*3,4,TIMBER,1.2,(i%2-.5)*.31)
	_line(12,41,37,49,HONEY,2.5)
	_line(35,53,54,47,HONEY,2)
	_oval(56,43,9,4,LEAF,1,-.49)

func _gull(flying: bool) -> void:
	if flying:
		_shape([Vector2(34,36),Vector2(47,12),Vector2(67,5),Vector2(58,24),Vector2(42,43)],Color("8cafc1"),2)
		_line(6,52,20,49,SEA,2.5)
		_line(16,61,32,56,SEA,2.5)
	else:
		for x in [31,42]: _line(x,43,x,59,TIMBER,4)
		_line(18,59,51,59,PINE_COLOR,4)
	_oval(33,39,20,13,CLOUD,1.7,-.15)
	_oval(47,28,13,13,CLOUD)
	_oval(50,25,2.5,2.6,OUTLINE,0)
	_oval(45,32,3,1.9,Color("ffc1a4"),0)
	_shape([Vector2(57,27),Vector2(67,32),Vector2(56,34)],HONEY)
	if flying:
		_shape([Vector2(37,41),Vector2(21,35),Vector2(4,11),Vector2(23,18),Vector2(41,32)],Color("b6d3dc"))
		_line(12,18,28,33,CLOUD,3)
	else: _oval(26,39,16,7,Color("8cafc1"),1.5,-.26)
