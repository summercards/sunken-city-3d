extends RefCounted
## Solid marks on flat colour fields. Knockouts reuse the exact surface colour.
const P = preload("res://src/diving/ui/tide_ink.gd")
const Shared = preload("res://src/ui/illustrated_icons.gd")
const FIELDS := {"lamp": Color("64a3c1"), "bag": Color("4eaa92"), "pause": Color("a59ac5"),
	"sonar": Color("65b4c2"), "case": Color("e58e78"), "bottle": Color("64a3c1")}


# Match the resting 68-unit disk and 42-unit glyph of the surface launcher.
static func orb(c: Control, id: String, center: Vector2, fit: float, fill: Color) -> void:
	P.bead(c, center, 34 * fit, fill, P.RIM, 2 * fit)
	paint(c, id, center, 42 * fit, fill, P.PAPER)


class Mark:
	var canvas: Control
	var start: Vector2
	var unit: float
	var ink: Color
	var cut: Color

	func _init(c: Control, center: Vector2, size: float, fg: Color, bg: Color) -> void:
		canvas = c
		start = center - Vector2.ONE * size * 0.5
		unit = size / 64.0
		ink = fg
		cut = bg

	func at(x: float, y: float) -> Vector2:
		return start + Vector2(x,y) * unit

	func dot(x: float, y: float, r: float, hole := false) -> void:
		canvas.draw_circle(at(x,y), r*unit, cut if hole else ink, true,-1,true)

	func line(x: float, y: float, u: float, v: float, w: float, hole := false) -> void:
		canvas.draw_line(at(x,y),at(u,v),cut if hole else ink,w*unit,true)
		dot(x,y,w/2,hole)
		dot(u,v,w/2,hole)

	func poly(xy: Array, hole := false) -> void:
		var points := PackedVector2Array()
		for i in range(0,xy.size(),2): points.append(at(xy[i],xy[i+1]))
		canvas.draw_colored_polygon(points,cut if hole else ink)
		points.append(points[0])
		canvas.draw_polyline(points,cut if hole else ink,maxf(0.6,unit),true)

	func box(x: float,y: float,w: float,h: float,r: float,hole := false) -> void:
		P.box(canvas,Rect2(at(x,y),Vector2(w,h)*unit),cut if hole else ink,roundi(r*unit))


static func paint(c: Control, id: String, center: Vector2, size: float, bg := P.PAPER, fg := P.INK) -> void:
	if size <= 0: return
	if id == "bag" or id == "hand":
		var icon := Shared.texture(id, true)
		if icon:
			var span := Vector2.ONE * size
			c.draw_texture_rect(icon, Rect2(center - span * 0.5, span), false, fg)
			return
	var m := Mark.new(c,center,size,fg,bg)
	match id:
		"speargun":
			m.line(23,39,26,55,10)
			m.poly([4,32,16,34,28,21,40,15,49,25,42,36,21,43,12,53,12,42])
			m.line(41,23,54,12,8)
			m.dot(54,12,6)
			m.dot(36,25,3.8,true)
		"net":
			m.line(11,53,28,35,8)
			m.poly([12,24,24,10,42,7,53,13,58,27,55,48,39,44,24,38])
			m.poly([18,25,28,15,41,12,48,15,40,24,27,29,21,29],true)
			m.line(39,33,46,39,3,true)
			m.line(44,29,51,35,3,true)
			m.line(40,39,51,28,3,true)
		"bell":
			m.dot(32,12,6)
			m.dot(32,31,18)
			m.poly([14,29,50,29,51,39,57,45,57,48,7,48,7,45,13,39])
			m.line(29,54,35,54,7)
		"bag","case":
			m.box(21,6,22,19,7)
			m.box(26,11,12,8,3,true)
			if id == "bag":
				m.box(10,15,44,43,13)
				m.box(5,32,54,22,7)
				m.box(18,34,28,17,5,true)
				m.box(22,39,20,9,3)
			else:
				m.box(5,16,54,38,7)
				m.box(15,31,34,8,3,true)
				m.box(28,23,8,24,3,true)
		"sonar":
			m.dot(32,32,26)
			m.poly([16,49,25,24,49,15,39,40],true)
			m.dot(32,32,5)
		"bottle":
			m.line(25,8,39,8,6)
			m.box(28,8,8,12,2)
			m.box(17,15,30,45,11)
			m.box(15,31,34,6,1,true)
		"surface":
			m.poly([7,29,32,5,57,29,50,36,38,24,38,45,26,45,26,24,14,36])
			m.line(12,54,52,54,7)
		"lamp":
			m.line(16,50,36,30,16)
			m.poly([15,18,27,6,58,37,46,49,27,40,23,36])
			m.line(44,7,57,20,5)
		"mask":
			m.box(3,14,58,35,14)
			m.box(10,21,19,19,7,true)
			m.box(35,21,19,19,7,true)
			m.poly([23,50,32,39,41,50],true)
		"shell":
			for i in range(-2,3):
				m.line(32+i*3,47,32+sin(i*0.55)*22,36-cos(i*0.55)*20,13)
			m.line(24,55,40,55,5)
		"hand":
			m.box(16,25,40,30,14)
			m.line(9,30,25,48,10)
			for i in 4: m.line(20+i*10,33,20+i*10,[14,7,11,19][i],8)
			m.box(24,49,23,10,4)
		"vent":
			m.dot(21,40,14)
			m.dot(42,16,10)
			m.dot(50,43,6)
		"pause":
			m.box(14,11,13,42,5)
			m.box(37,11,13,42,5)
