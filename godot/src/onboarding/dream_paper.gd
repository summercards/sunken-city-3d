extends RefCounted
## Layered cut-paper dream panels, aligned to the original v002 illustrations.
## Office: print + body + head (tiny sleeping nod) + two gentle plants + envelope,
## with procedural rain, flickering lamp glow and a couple of far windows lighting up.
## Farm: staggered layer drift with faster-moving clouds, rotating windmill blades,
## breathing cat and envelope entering from off screen.

const OFFICE_BG: Texture2D = preload("res://assets/textures/onboarding/last_ferry_office_bg.png")
const OFFICE_BODY: Texture2D = preload("res://assets/textures/onboarding/last_ferry_office_body.png")
const OFFICE_HEAD: Texture2D = preload("res://assets/textures/onboarding/last_ferry_office_head.png")
const OFFICE_LEAF_LEFT: Texture2D = preload("res://assets/textures/onboarding/last_ferry_office_leaf_left.png")
const OFFICE_LEAF_RIGHT: Texture2D = preload("res://assets/textures/onboarding/last_ferry_office_leaf_right.png")
const OFFICE_ENVELOPE: Texture2D = preload("res://assets/textures/onboarding/last_ferry_office_envelope.png")
const FARM_BG: Texture2D = preload("res://assets/textures/onboarding/last_ferry_farm_bg.png")
const FARM_CLOUDS: Texture2D = preload("res://assets/textures/onboarding/last_ferry_farm_clouds.png")
const FARM_LAND: Texture2D = preload("res://assets/textures/onboarding/last_ferry_farm_land.png")
const FARM_WINDMILL: Texture2D = preload("res://assets/textures/onboarding/last_ferry_farm_windmill.png")
const FARM_FOREGROUND: Texture2D = preload("res://assets/textures/onboarding/last_ferry_farm_foreground.png")
const FARM_CAT: Texture2D = preload("res://assets/textures/onboarding/last_ferry_farm_cat.png")
const FARM_ENVELOPE: Texture2D = preload("res://assets/textures/onboarding/last_ferry_farm_envelope.png")

const PANEL := Vector2(2048.0, 1152.0)
const OFFICE_ENVELOPE_OFF := Vector2(0.0, 0.0)
const OFFICE_ENVELOPE_SIZE := Vector2(2048.0, 1152.0)
const FARM_ENVELOPE_OFF := Vector2(564.0, 777.0)
const FARM_ENVELOPE_SIZE := Vector2(538.0, 334.0)
const SEAL := Vector2(1457.0, 885.0)
const ENVELOPE_CENTER := Vector2(1467.0, 893.0)
const FARM_ENVELOPE_CENTER := Vector2(833.0, 944.0)
const CAT_BASE := Vector2(1359.0, 845.0)
const ROTOR_CENTER := Vector2(606.0, 347.0)
const SLEEPER_HEAD_AT := Vector2(0.0, 0.0)
const SLEEPER_HEAD_PIVOT := Vector2(706.0, 846.0)
const BODY_AT := Vector2(0.0, 0.0)
const LEAF_LEFT_AT := Vector2(0.0, 419.0)
const LEAF_LEFT_PIVOT := Vector2(52.0, 650.0)
const LEAF_RIGHT_AT := Vector2(1873.0, 292.0)
const LEAF_RIGHT_PIVOT := Vector2(1985.0, 552.0)
const LAMP_BULB := Vector2(1598.0, 343.0)
const WINDOW_PANES := [Rect2(8, 0, 238, 548), Rect2(334, 0, 760, 554)]
## Far building windows that light up during the office page (two dark panes).
const LIGHT_WINDOWS := [Rect2(464.0, 181.0, 17.0, 17.0), Rect2(464.0, 256.0, 18.0, 20.0)]
const LIGHT_ON_AT := [0.7, 1.9]

## Full composite view (no push-in); 0.94 keeps the full panel inside the frame.
const VIEW_ZOOM := 0.94
## Office: whole print stays nearly fixed; only tiny breathing layers move.
const OFFICE_PAN := Vector2(18.0, 3.0)
## Farm: each layer drifts on its own phase so the stack slides against itself.
## Sky base (with the sun and its rays) stays fixed; land through envelope drift on staggered phases.
const FARM_DRIFT := [Vector2.ZERO, Vector2(38.0, 5.0), Vector2(48.0, 6.0), Vector2(56.0, 7.0), Vector2(50.0, 6.0), Vector2(110.0, 10.0)]
const FARM_PHASE := [0.0, 1.1, 2.0, 0.6, 1.7, 2.6]
## Clouds glide back and forth on a short 9 s cycle (other farm layers use 24 s),
## so they read as clearly faster without any wrap-around jump at the seam.
const CLOUD_SWING := 110.0
const CLOUD_PERIOD := 9.0
const PAN_PERIOD := 24.0

const ENVELOPE_DELAY := 0.35
const ENVELOPE_SPAN := 1.6
const OFFICE_ENVELOPE_FROM := Vector2(900.0, 140.0)
const OFFICE_ENVELOPE_TILT := 0.10
const FARM_ENVELOPE_FROM := Vector2(80.0, 620.0)
const FARM_ENVELOPE_TILT := -0.08

const SLEEPER_HEAD_PERIOD := 3.7
const SLEEPER_HEAD_TILT := 0.014
const CAT_BREATH_PERIOD := 3.0
const CAT_BREATH := 0.020
const LEAF_PERIOD := 4.6
const LEAF_SWAY := 0.035

static var _env_mask: Image

static func _around(pivot: Vector2, angle: float, shift := Vector2.ZERO) -> Transform2D:
	return Transform2D(angle, pivot + shift - pivot.rotated(angle))

static func _region() -> Rect2:
	var extent := PANEL * VIEW_ZOOM
	return Rect2((PANEL - extent) * 0.5, extent)

static func _view(canvas_size: Vector2) -> Transform2D:
	var region := _region()
	return Transform2D(0.0, -region.position).scaled(canvas_size / region.size)

static func _office_pan(seconds: float) -> Vector2:
	var angle := seconds * TAU / PAN_PERIOD
	return Vector2(-cos(angle) * OFFICE_PAN.x, sin(angle * 2.0) * OFFICE_PAN.y)

static func _layer_transform(office: bool, index: int, seconds: float, motion: bool) -> Transform2D:
	if not motion:
		return Transform2D.IDENTITY
	if office:
		return Transform2D(0.0, -_office_pan(seconds))
	var wave := sin(seconds * TAU / PAN_PERIOD + float(FARM_PHASE[index]))
	# Farm layers each drift on a staggered phase, back layers less than front ones.
	var d: Vector2 = FARM_DRIFT[index]
	return Transform2D(0.0, Vector2(wave * d.x, sin(seconds * TAU / PAN_PERIOD * 2.0 + float(FARM_PHASE[index])) * d.y))

static func _clouds_transform(seconds: float, motion: bool) -> Transform2D:
	if not motion:
		return Transform2D.IDENTITY
	var t := seconds * TAU / CLOUD_PERIOD
	return Transform2D(0.0, Vector2(sin(t) * CLOUD_SWING, sin(t * 2.0 + 0.6) * 5.0))

static func envelope_progress(seconds: float, motion: bool) -> float:
	if not motion:
		return 1.0
	var u := clampf((seconds - ENVELOPE_DELAY) / ENVELOPE_SPAN, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)

static func envelope_landed(seconds: float, motion: bool) -> bool:
	return envelope_progress(seconds, motion) >= 0.9999

static func _envelope_transform(office: bool, seconds: float, motion: bool) -> Transform2D:
	var tr := _layer_transform(office, 2 if office else 5, seconds, motion)
	if not motion:
		return tr
	var remaining := 1.0 - envelope_progress(seconds, motion)
	if remaining <= 0.0001:
		return tr
	var center := ENVELOPE_CENTER if office else FARM_ENVELOPE_CENTER
	var from := OFFICE_ENVELOPE_FROM if office else FARM_ENVELOPE_FROM
	var tilt := OFFICE_ENVELOPE_TILT if office else FARM_ENVELOPE_TILT
	return tr * _around(center, tilt * remaining, from * remaining)

static func _head_transform(seconds: float, motion: bool) -> Transform2D:
	var tr := _layer_transform(true, 0, seconds, motion)
	if not motion:
		return tr
	var nod := SLEEPER_HEAD_TILT * sin(seconds * TAU / SLEEPER_HEAD_PERIOD)
	var shift := Vector2(0.0, sin(seconds * TAU / SLEEPER_HEAD_PERIOD + 0.8) * 1.6)
	return tr * _around(SLEEPER_HEAD_PIVOT, nod, shift)

static func _leaf_transform(left: bool, seconds: float, motion: bool) -> Transform2D:
	var tr := _layer_transform(true, 0, seconds, motion)
	if not motion:
		return tr
	var phase := 0.0 if left else 1.7
	var angle := LEAF_SWAY * sin(seconds * TAU / LEAF_PERIOD + phase)
	var pivot := LEAF_LEFT_PIVOT if left else LEAF_RIGHT_PIVOT
	return tr * _around(pivot, angle)

static func _cat_transform(seconds: float, motion: bool) -> Transform2D:
	var tr := _layer_transform(false, 4, seconds, motion)
	if not motion:
		return tr
	var breath := CAT_BREATH * sin(seconds * TAU / CAT_BREATH_PERIOD)
	if absf(breath) <= 0.00001:
		return tr
	return tr * Transform2D(0.0, CAT_BASE).scaled(Vector2(1.0 + breath * 0.45, 1.0 + breath)) * Transform2D(0.0, -CAT_BASE)

static func _rotor_transform(seconds: float, motion: bool) -> Transform2D:
	var tr := _layer_transform(false, 2, seconds, motion)
	if not motion:
		return tr
	return tr * _around(ROTOR_CENTER, seconds * 0.62)

static func _lamp_level(seconds: float) -> float:
	# Gentle 忽明忽暗 flicker between about 0.45 and 1.0.
	return 0.72 + 0.22 * sin(seconds * 2.3) + 0.06 * sin(seconds * 5.7 + 0.6)

static func envelope_on_stage(office: bool, seconds: float, motion := true) -> bool:
	var region := _region()
	var inv: Transform2D = _envelope_transform(office, seconds, motion).affine_inverse()
	var corners: Array[Vector2] = [region.position, Vector2(region.end.x, region.position.y), region.end,
		Vector2(region.position.x, region.end.y)]
	var local: Vector2 = inv * corners[0]
	var bounds := Rect2(local, Vector2.ZERO)
	for i in range(1, 4):
		local = inv * corners[i]
		bounds = bounds.expand(local)
	var rect := Rect2(1150.0, 731.0, 633.0, 323.0) if office else Rect2(FARM_ENVELOPE_OFF, FARM_ENVELOPE_SIZE)
	return bounds.grow(-2.0).intersects(rect)

static func hits_letter(point: Vector2, size: Vector2, seconds: float, motion := true) -> bool:
	var region := _region()
	var panel := region.position + point / size * region.size
	var local := _envelope_transform(true, seconds, motion).affine_inverse() * panel
	var px := roundi(local.x - OFFICE_ENVELOPE_OFF.x)
	var py := roundi(local.y - OFFICE_ENVELOPE_OFF.y)
	if px < 0 or py < 0 or px >= int(OFFICE_ENVELOPE_SIZE.x) or py >= int(OFFICE_ENVELOPE_SIZE.y):
		return false
	if _env_mask == null:
		var image := OFFICE_ENVELOPE.get_image()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		_env_mask = image
	return _env_mask.get_pixel(px, py).a > 0.35

static func envelope_point(size: Vector2, seconds: float, motion := true) -> Vector2:
	var view := _view(size)
	return view * (_envelope_transform(true, seconds, motion) * SEAL)

static func _blit(canvas: Control, tex: Texture2D, off: Vector2, transform: Transform2D, view: Transform2D) -> void:
	canvas.draw_set_transform_matrix(view * transform)
	canvas.draw_texture_rect(tex, Rect2(off, tex.get_size()), false, Color.WHITE)

static func _draw_rain(canvas: Control, seconds: float, view: Transform2D, transform: Transform2D) -> void:
	# Persistent thin rain streaks clipped inside the two window panes.
	canvas.draw_set_transform_matrix(view * transform)
	for i in 30:
		var pane: Rect2 = WINDOW_PANES[0] if i < 7 else WINDOW_PANES[1]
		var speed := 230.0 + float((i * 17) % 90)
		var phase := fposmod(float(i) * 97.3, pane.size.y + 90.0)
		var y := fposmod(seconds * speed + phase, pane.size.y + 90.0) - 50.0
		var lane := fposmod(float(i) * 0.618034 + 0.13, 1.0)
		var x := pane.position.x + lane * pane.size.x
		var drop_len := 20.0 + float(i % 4) * 6.0
		var y0 := y
		var y1 := y + drop_len
		if y0 < 0.0 or y1 > pane.size.y:
			continue
		var slant := 0.20
		var p0 := Vector2(x + slant * y0, pane.position.y + y0)
		var p1 := Vector2(x + slant * y1, pane.position.y + y1)
		canvas.draw_line(p0, p1, Color(0.82, 0.93, 1.0, 0.34), 2.4, true)

static func _draw_lamp_glow(canvas: Control, seconds: float, view: Transform2D, transform: Transform2D) -> void:
	canvas.draw_set_transform_matrix(view * transform)
	var level := _lamp_level(seconds)
	# Wide warm cone wash and soft bulb core pulse.
	canvas.draw_circle(LAMP_BULB, 210.0, Color(1.0, 0.80, 0.42, 0.085 * level))
	canvas.draw_circle(LAMP_BULB, 120.0, Color(1.0, 0.87, 0.58, 0.12 * level))
	canvas.draw_circle(LAMP_BULB + Vector2(0, 4), 46.0, Color(1.0, 0.97, 0.86, 0.42 * level))
	canvas.draw_circle(LAMP_BULB + Vector2(0, 4), 24.0, Color(1.0, 1.0, 0.94, 0.55 * level))

static func _draw_lit_windows(canvas: Control, seconds: float, view: Transform2D, transform: Transform2D, motion: bool) -> void:
	canvas.draw_set_transform_matrix(view * transform)
	for i in 2:  # two far windows in the office skyline switch on
		var rect: Rect2 = LIGHT_WINDOWS[i]
		var amount := clampf((seconds - float(LIGHT_ON_AT[i])) / 0.7, 0.0, 1.0) if motion else 1.0
		if amount <= 0.0:
			continue
		amount = amount * amount * (3.0 - 2.0 * amount)
		var center := rect.get_center()
		canvas.draw_circle(center, rect.size.x * 1.6, Color(1.0, 0.84, 0.48, 0.16 * amount))
		canvas.draw_rect(rect, Color(1.0, 0.82, 0.46, 0.92 * amount))
		canvas.draw_rect(rect.grow(-2.5), Color(1.0, 0.95, 0.76, 0.9 * amount))

static func _draw_office(canvas: Control, seconds: float, motion: bool, view: Transform2D) -> void:
	var base := _layer_transform(true, 0, seconds, motion)
	_blit(canvas, OFFICE_BG, Vector2(0, 0), base, view)
	if motion:
		_draw_rain(canvas, seconds, view, base)
	_draw_lit_windows(canvas, seconds, view, base, motion)
	_blit(canvas, OFFICE_BODY, BODY_AT, base, view)
	_blit(canvas, OFFICE_HEAD, SLEEPER_HEAD_AT, _head_transform(seconds, motion), view)
	_blit(canvas, OFFICE_LEAF_LEFT, LEAF_LEFT_AT, _leaf_transform(true, seconds, motion), view)
	_blit(canvas, OFFICE_LEAF_RIGHT, LEAF_RIGHT_AT, _leaf_transform(false, seconds, motion), view)
	if motion:
		_draw_lamp_glow(canvas, seconds, view, base)
	_blit(canvas, OFFICE_ENVELOPE, OFFICE_ENVELOPE_OFF, _envelope_transform(true, seconds, motion), view)

static func _draw_farm(canvas: Control, seconds: float, motion: bool, view: Transform2D) -> void:
	_blit(canvas, FARM_BG, Vector2(0, 0), _layer_transform(false, 0, seconds, motion), view)
	# The isolated cloud layer glides noticeably faster than the rest; the sun and
	# far rays stay painted in the static sky base so they never move with clouds.
	_blit(canvas, FARM_CLOUDS, Vector2.ZERO, _clouds_transform(seconds, motion), view)
	_blit(canvas, FARM_LAND, Vector2(0, 320), _layer_transform(false, 1, seconds, motion), view)
	_blit(canvas, FARM_WINDMILL, Vector2(482, 232), _rotor_transform(seconds, motion), view)
	_blit(canvas, FARM_FOREGROUND, Vector2(0, 707), _layer_transform(false, 3, seconds, motion), view)
	_blit(canvas, FARM_CAT, Vector2(1236, 697), _cat_transform(seconds, motion), view)
	_blit(canvas, FARM_ENVELOPE, FARM_ENVELOPE_OFF, _envelope_transform(false, seconds, motion), view)

static func draw(canvas: Control, office: bool, seconds: float, motion: bool) -> void:
	if not motion:
		seconds = 0.0
	var view := _view(canvas.size)
	if office:
		_draw_office(canvas, seconds, motion, view)
	else:
		_draw_farm(canvas, seconds, motion, view)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
