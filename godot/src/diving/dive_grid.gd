extends RefCounted
## Production dive routing in a fixed chart. These are not surface gameplay zones.
const CELL_M := 50
const ORIGIN := Vector2(-150, -150)
const CENTER := Vector2(6.158, 1.813)
const REGIONS := {"home_seabed": Rect2i(2, 3, 2, 2)}
const ENTRY := Rect2(-24, 18, 48, 32)
const DIRECTIONS := ["n", "ne", "e", "se", "s", "sw", "w", "nw"]
const AXIS_RADII := [300, 600, 850, 1000, 1500]
const CROSS_RADII := [300, 850, 1500]
# A float32 world position can be a fraction of a millimetre off the exact chart line.
const DISTANCE_EPS := 0.0002
const ANGLE_EPS := 0.00002

static func chart_cell(point: Vector2) -> Vector2i:
	# Floor before shifting the aligned origin so points immediately west/north
	# of zero are not rounded across that grid line by the addition.
	return Vector2i((point / float(CELL_M)).floor()) - Vector2i(ORIGIN / CELL_M)

static func label(cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0: return "(%d,%d)" % [cell.x, cell.y]
	var column := cell.x + 1
	var letters := ""
	while column > 0:
		column -= 1
		letters = String.chr(65 + column % 26) + letters
		column = floori(column / 26.0)
	return letters + str(cell.y + 1)

static func world_rect(cells: Rect2i) -> Rect2:
	return Rect2(ORIGIN + Vector2(cells.position) * CELL_M, Vector2(cells.size) * CELL_M)

# The chart starts at 335° north. The alternating 50°/40° sectors fill each quadrant.
static func _sectors() -> Array[Dictionary]:
	var sectors: Array[Dictionary] = []
	var start := 0
	for i in DIRECTIONS.size():
		var width := 50 if i % 2 == 0 else 40
		var radii := AXIS_RADII if i % 2 == 0 else CROSS_RADII
		for j in range(1, radii.size()):
			sectors.append({"source": "offshore_%s%d" % [DIRECTIONS[i], j],
				"start": start, "width": width, "radius": [radii[j - 1], radii[j]]})
		start += width
	return sectors

static var _chart := _sectors()

static func resolve(surface_point: Vector3) -> Dictionary:
	if not surface_point.is_finite(): return {}
	var point := Vector2(surface_point.x, surface_point.z)
	var dx := point.x - CENTER.x
	var dz := point.y - CENTER.y
	var radius := sqrt(dx * dx + dz * dz)
	if radius > 1500.0 + DISTANCE_EPS: return {}
	var cell := chart_cell(point)
	if REGIONS.home_seabed.has_point(cell):
		return {"source": "home_seabed", "cell": cell, "bounds": world_rect(Rect2i(cell, Vector2i.ONE)), "point": point}
	if radius <= 300.0 + DISTANCE_EPS: return {}
	var angle := fposmod(rad_to_deg(atan2(dx, -dz)) + 25.0, 360.0)
	if absf(angle - roundf(angle)) < ANGLE_EPS: angle = fposmod(roundf(angle), 360.0)
	for sector: Dictionary in _chart:
		if angle < sector.start or angle >= sector.start + sector.width: continue
		var near_m: float = sector.radius[0]
		var far_m: float = sector.radius[1]
		if radius <= near_m + DISTANCE_EPS or radius > far_m + DISTANCE_EPS: continue
		var uv := Vector2((angle - sector.start) / sector.width, clampf(inverse_lerp(near_m, far_m, radius), 0, 1))
		return {"source": sector.source, "cell": cell, "bounds": ENTRY, "point": ENTRY.position + ENTRY.size * uv}
	return {}

static func atlas_index() -> Dictionary:
	var tiles: Rect2i = REGIONS.home_seabed
	var home := world_rect(tiles)
	var surface := [home.position.x, home.position.y, home.size.x, home.size.y]
	var regions: Array[Dictionary] = [{"source": "home_seabed", "first": label(tiles.position),
		"last": label(tiles.end - Vector2i.ONE), "columns": tiles.size.x, "rows": tiles.size.y,
		"surface": surface, "target": surface}]
	for sector: Dictionary in _chart:
		var first := posmod(int(sector.start) - 25, 360)
		regions.append({"source": sector.source, "azimuth": [first, (first + sector.width) % 360],
			"radius": sector.radius.duplicate(), "target": [ENTRY.position.x, ENTRY.position.y, ENTRY.size.x, ENTRY.size.y]})
	return {"origin": [ORIGIN.x, ORIGIN.y], "center": [CENTER.x, CENTER.y], "cell_m": CELL_M, "regions": regions}

static func validate() -> String:
	var catalog := preload("res://src/diving/dive_map_catalog.gd").source_ids()
	for sector: Dictionary in _chart:
		if not catalog.has(sector.source): return "海域重复或未登记：" + sector.source
		catalog.erase(sector.source)
	if not catalog.is_empty(): return "海域没有对应坐标：" + catalog[0]
	return ""
