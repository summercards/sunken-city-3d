extends RefCounted
## Coordinates on the unlettered 2048 × 2304 sheet. Each moving cutout has
## a companion patch covering its original outline, including the old shadow.
const SHEET: Texture2D = preload("res://assets/textures/onboarding/last_ferry.png")
const PIECES: Texture2D = preload("res://assets/textures/onboarding/last_ferry_layers.png")
const ENVELOPE := [Vector2(1294,734), Vector2(1776,793), Vector2(1668,1033), Vector2(1165,944)]
const SEAL := Vector2(1457,887)
const AXLE := Vector2(608,1488)
const LEFT_PANE := Rect2(0,0,252,248)
const MAIN_PANE := Rect2(326,0,773,548)

static func _around(pivot: Vector2, angle: float, shift := Vector2.ZERO) -> Transform2D:
	return Transform2D(angle, pivot + shift - pivot.rotated(angle))

static func _letter(seconds: float) -> Transform2D:
	var lift := (1.0 - cos(seconds * 2.4)) * 0.5
	return _around(SEAL, -0.017 * sin(seconds * 2.4), Vector2(2.5,-15) * lift)

static func _region(office: bool, seconds: float) -> Rect2:
	# Push in without ever crossing the seam at y ≈ 1140.
	var extent := Vector2(2000,1125) * (1.0 - 0.0208 * smoothstep(0.0,3.8,seconds))
	var focus := Vector2(0.71,0.78) if office else Vector2(0.41,0.79)
	return Rect2((Vector2(2048,1134) - extent) * focus + Vector2(0,0 if office else 1154), extent)

static func hits_letter(point: Vector2, size: Vector2, seconds: float) -> bool:
	var region := _region(true, seconds)
	var on_sheet := region.position + point / size * region.size
	return Geometry2D.is_point_in_polygon(_letter(seconds).affine_inverse() * on_sheet, PackedVector2Array(ENVELOPE))

static func _rain(canvas: Control, pane: Rect2, count: int, seconds: float) -> void:
	# Clip each of the five sampled raindrops, not just its pivot, at the window frame.
	for i in count:
		var scale_factor := 0.56 + (i * 7 % 11) * 0.044
		var extent := Vector2(80,128) * scale_factor
		var speed := 142.0 + 205.0 * scale_factor
		var y := fposmod(seconds * speed + i * 193.0 + pane.position.x, pane.size.y + extent.y) - extent.y
		var lane := fposmod(0.618034 * i + 0.23, 1.0)
		var x := pane.position.x + pane.size.x * lane - 0.51 * (y - pane.size.y * 0.42) - extent.x * 0.5
		var drop := Rect2(Vector2(x,y),extent)
		var clipped := drop.intersection(pane)
		if not clipped.has_area(): continue
		var uv := Vector2(800 + i%5 * 88,1216) + (clipped.position - drop.position) / scale_factor
		canvas.draw_texture_rect_region(PIECES, clipped, Rect2(uv,clipped.size / scale_factor), Color(1,1,1,scale_factor))

static func _piece(canvas: Control, at: Vector2, source: Rect2) -> void:
	canvas.draw_texture_rect_region(PIECES, Rect2(at, source.size), source)

static func draw(canvas: Control, office: bool, seconds: float, motion: bool) -> void:
	var region := _region(office, seconds)
	canvas.draw_texture_rect_region(SHEET, Rect2(Vector2.ZERO,canvas.size), region)
	if not motion: return # Reduced motion uses the untouched illustration.
	var view := Transform2D(0.0, -region.position).scaled(canvas.size / region.size)
	canvas.draw_set_transform_matrix(view)
	if office:
		_piece(canvas, Vector2.ZERO, Rect2(0,0,1120,584))
		_rain(canvas, LEFT_PANE, 4, seconds)
		_rain(canvas, MAIN_PANE, 15, seconds)
		_piece(canvas, Vector2(1112,704), Rect2(0,600,704,376))
		canvas.draw_set_transform_matrix(view * _letter(seconds))
		_piece(canvas, Vector2(1112,704), Rect2(720,600,704,376))
	else:
		_piece(canvas, Vector2(320,1148), Rect2(0,992,576,200))
		_piece(canvas, Vector2(320 + 46*sin(seconds*0.21),1148), Rect2(592,992,576,200))
		_piece(canvas, Vector2(800,1408), Rect2(0,1216,304,128))
		# Let the sunlit cloud drift through the whole letter before it turns.
		_piece(canvas, Vector2(800 + 40*sin(seconds*0.17),1408), Rect2(320,1216,304,128))
		_piece(canvas, Vector2(424,1340), Rect2(1136,0,384,304))
		canvas.draw_set_transform_matrix(view * _around(AXLE, seconds * 0.61))
		_piece(canvas, Vector2(464,1360), Rect2(1136,320,288,256))
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
