extends RefCounted
## Surface launcher colours and typography, without applying a theme to the hit controls.
const Cozy = preload("res://src/ui/cozy_ui.gd")
const INK := Cozy.INK
const GREEN := Color("438f83")
const SEA := Color("163d48c9")
const PAPER := Cozy.CREAM
const IVORY := Color.WHITE
const MINT := Color("c6f4df")
const HONEY := Color("e6c36e")
const BLOOM := Color("c8604e")
const SHADE := Color(0.06, 0.20, 0.22, 0.16)
const RIM := Color(1, 0.98, 0.88, 0.8)
const SHADOW := Color(0.07, 0.17, 0.20, 0.55)


static func box(c: Control, rect: Rect2, fill: Color, r: int, line := Color.TRANSPARENT, weight := 0, drop := 0) -> void:
	var b := StyleBoxFlat.new()
	b.set_corner_radius_all(r)
	b.bg_color = fill
	b.set_border_width_all(weight)
	b.border_color = line
	if drop:
		b.shadow_size = drop
		b.shadow_color = SHADE
		b.shadow_offset = Vector2(0, drop * 0.74)
	c.draw_style_box(b, rect)


static func width(s: String, px: int) -> float:
	return Cozy.ui_font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


static func words(c: Control, xy: Vector2, s: String, px: int, color: Color, bold := false, align := 0.5) -> void:
	if s.is_empty(): return
	# Small captions already use the bundled 700 weight; avoid filling in the counters.
	var face := Cozy.world_font() if bold and px >= 20 else Cozy.ui_font()
	var span := face.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := (xy + Vector2(-span * align, (face.get_ascent(px) - face.get_descent(px)) * 0.5)).round()
	c.draw_string(face, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


static func world(c: Control, xy: Vector2, s: String, px: int, align := 0.5) -> void:
	words(c, xy + Vector2(1, 2), s, px, SHADOW, true, align)
	words(c, xy, s, px, IVORY, true, align)


# Radius includes the rim. As on the surface, the shadow doesn't enlarge the disk.
static func bead(c: Control, p: Vector2, radius: float, fill: Color, edge := RIM, weight := 1.5) -> void:
	if radius <= 0.0: return
	c.draw_circle(p + Vector2(0, 3 * radius / 34), radius, SHADE, true, -1, true)
	c.draw_circle(p, radius, fill, true, -1, true)
	if radius > weight:
		c.draw_arc(p, radius - weight, 0, TAU, 64, edge, weight, true)


static func star(c: Control, p: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(p + Vector2.from_angle(i * PI / 4) * r * (1.0 if i%2 == 0 else 0.36))
	c.draw_colored_polygon(pts, color)


static func wave(c: Control, p: Vector2, w: float, color: Color, weight := 2.5) -> void:
	var pts := PackedVector2Array()
	for i in 33: pts.append(p + Vector2(i * w / 32, sin(i * PI / 8) * 2.5))
	c.draw_polyline(pts, color, weight, true)
