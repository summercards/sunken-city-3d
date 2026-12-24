extends RefCounted
## Production dive routing in a fixed chart. These are not surface gameplay zones.
const CELL_M := 50
const ORIGIN := Vector2(-150, -150)
const CENTER := Vector2(6.158, 1.813)
const REGIONS := {"home_seabed": Rect2i(-3, -3, 12, 12)}
const ENTRY := Rect2(-24, 18, 48, 32)
const DIRECTIONS := ["n", "ne", "e", "se", "s", "sw", "w", "nw"]
const AXIS_RADII := [300, 800, 1150, 1550, 2200]
const CROSS_RADII := [300, 1150, 1550, 2200]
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

## 50 米大格归属：与 sea_grid.json / build_grid.py 同一判格规则。
## 大格与 2200 米圆有交才入图；A1–F6 固定家园；其余按格心方位角与半径归区；
## 300 米内、家园外的格心归该方向第一段；圆外边界格归该方向最外段。
static func zone_for_cell(cell: Vector2i) -> String:
	var cx := ORIGIN.x + (float(cell.x) + 0.5) * CELL_M
	var cz := ORIGIN.y + (float(cell.y) + 0.5) * CELL_M
	var dx := cx - CENTER.x
	var dz := cz - CENTER.y
	var radius := sqrt(dx * dx + dz * dz)
	var x0 := ORIGIN.x + float(cell.x) * CELL_M
	var z0 := ORIGIN.y + float(cell.y) * CELL_M
	var px := clampf(CENTER.x, x0, x0 + CELL_M)
	var pz := clampf(CENTER.y, z0, z0 + CELL_M)
	if sqrt((px - CENTER.x) * (px - CENTER.x) + (pz - CENTER.y) * (pz - CENTER.y)) > float(AXIS_RADII[-1]) + 0.000001:
		return ""
	if radius <= 300.0 + DISTANCE_EPS:
		return "home_seabed"
	var angle := fposmod(rad_to_deg(atan2(dx, -dz)) + 25.0, 360.0)
	var sector := _sector_for_angle(angle)
	if sector.is_empty(): return ""
	var outer := float(sector.radius[1])
	if radius > float(AXIS_RADII[-1]):
		var best: Dictionary = sector
		for candidate: Dictionary in _chart:
			if angle >= float(candidate.start) and angle < float(candidate.start) + float(candidate.width):
				if float(candidate.radius[1]) > float(best.radius[1]): best = candidate
		return str(best.source)
	if radius <= 300.0:
		return str(sector.source)
	if not (radius > float(sector.radius[0]) and radius <= outer):
		for candidate: Dictionary in _chart:
			if angle >= float(candidate.start) and angle < float(candidate.start) + float(candidate.width):
				if radius > float(candidate.radius[0]) and radius <= float(candidate.radius[1]):
					return str(candidate.source)
	return str(sector.source)

static func _sector_for_angle(angle: float) -> Dictionary:
	for sector: Dictionary in _chart:
		if angle >= float(sector.start) and angle < float(sector.start) + float(sector.width):
			return sector
	return {}

static func resolve(surface_point: Vector3) -> Dictionary:
	if not surface_point.is_finite(): return {}
	var point := Vector2(surface_point.x, surface_point.z)
	var cell := chart_cell(point)
	if point.distance_to(CENTER) <= 300.0 + DISTANCE_EPS:
		return {"source": "home_seabed", "cell": cell, "bounds": world_rect(Rect2i(cell, Vector2i.ONE)), "point": point}
	var source := zone_for_cell(cell)
	if source == "home_seabed":
		var ang0 := fposmod(rad_to_deg(atan2(point.x - CENTER.x, -(point.y - CENTER.y))) + 25.0, 360.0)
		source = str(_sector_for_angle(ang0).get("source", ""))
	if source.is_empty(): return {}
	if source == "home_seabed":
		return {"source": source, "cell": cell, "bounds": world_rect(Rect2i(cell, Vector2i.ONE)), "point": point}
	var dx := point.x - CENTER.x
	var dz := point.y - CENTER.y
	var radius := sqrt(dx * dx + dz * dz)
	var angle := fposmod(rad_to_deg(atan2(dx, -dz)) + 25.0, 360.0)
	if absf(angle - roundf(angle)) < ANGLE_EPS: angle = fposmod(roundf(angle), 360.0)
	var sector: Dictionary = {}
	for candidate: Dictionary in _chart:
		if candidate.source == source:
			sector = candidate
			break
	if sector.is_empty(): return {}
	var near_m: float = sector.radius[0]
	var far_m: float = sector.radius[1]
	var rel := fposmod(angle - float(sector.start) + 180.0, 360.0) - 180.0
	var u := clampf(rel / float(sector.width), 0.0, 1.0)
	var v := clampf(inverse_lerp(near_m, far_m, radius), 0.0, 1.0)
	var uv := Vector2(u, v)
	return {"source": sector.source, "cell": cell, "bounds": ENTRY, "point": ENTRY.position + ENTRY.size * uv}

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
