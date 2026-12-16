extends RefCounted
## One item-table palette for the notebook, pocket and shop. Coordinates in a 72 px tile.
const Items = preload("res://src/inventory/item_db.gd")

static func handles(id: String) -> bool:
	return id in ["flower_blue", "flower_sun", "flower_coral", "flower_bundle"]

static func draw(canvas: CanvasItem, id: String, at: Vector2, factor := 1.0) -> void:
	var petal := Items.color(id)
	var bundle := id == "flower_bundle"
	if not bundle:
		canvas.draw_line(at + Vector2(0,26)*factor, at + Vector2(0,2)*factor, Color("#45876b"), 4*factor, true)
		canvas.draw_line(at + Vector2(0,12)*factor, at + Vector2(-12,2)*factor, Color("#629c67"), 3*factor, true)
	ring(canvas, at + Vector2(-8,-4)*factor if bundle else at, petal, 9*factor)
	ring(canvas, at + Vector2(11,-9)*factor, Items.color("flower_sun") if bundle else petal, 8*factor)
	if bundle:
		canvas.draw_line(at + Vector2(-9,14)*factor, at + Vector2(10,24)*factor, Color("#d59bdc"), 4*factor, true)
		canvas.draw_line(at + Vector2(-6,20)*factor, at + Vector2(3,25)*factor, Color("#c98ccf"), 3*factor, true)

static func ring(canvas: CanvasItem, center: Vector2, tint: Color, radius: float) -> void:
	for i in 5:
		var angle := TAU * i / 5 - PI / 2
		canvas.draw_circle(center + Vector2.from_angle(angle)*radius*0.62, radius*0.6, tint, true,-1.0,true)
	canvas.draw_circle(center, radius*0.42, Color("#fff3d0"), true,-1.0,true)
