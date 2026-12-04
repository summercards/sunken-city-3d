extends RefCounted
## Production dive routing in a fixed chart. These are not surface gameplay zones.
const CELL_M := 50
const ORIGIN := Vector2(-150, -150)
# Each rectangle is authored sea-space column/row indices, with an exclusive end.
# Old scenes use the same shallow basin; this interior target is split into
# distinct sub-cells, not repeated at the same spawn point for every sea cell.
const BASIN_ENTRY := Rect2(-18, -24, 36, 48)
const REGIONS := {
	"rooftop_ranch": Rect2i(0, 0, 2, 7), # A1–B7
	"zone2": Rect2i(2, 0, 2, 3),         # C1–D3
	"home_seabed": Rect2i(2, 3, 2, 2),   # C4–D5
	"zone1": Rect2i(2, 5, 2, 2),         # C6–D7
	"zone5": Rect2i(4, 0, 4, 3),         # E1–H3
	"neon_garden_quarter": Rect2i(4, 3, 4, 1), # E4–H4
	"sea_supply": Rect2i(4, 4, 4, 3),    # E5–H7
}

static func chart_cell(point: Vector2) -> Vector2i:
	# Floor before shifting the aligned origin so points immediately west/north
	# of zero are not rounded across that grid line by the addition.
	return Vector2i((point / float(CELL_M)).floor()) - Vector2i(ORIGIN / CELL_M)

static func label(cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0: return ""
	var column := cell.x + 1
	var letters := ""
	while column > 0:
		column -= 1
		letters = String.chr(65 + column % 26) + letters
		column = floori(column / 26.0)
	return letters + str(cell.y + 1)

static func world_rect(cells: Rect2i) -> Rect2:
	return Rect2(ORIGIN + Vector2(cells.position) * CELL_M, Vector2(cells.size) * CELL_M)

static func resolve(surface_point: Vector3) -> Dictionary:
	if not surface_point.is_finite(): return {}
	var point := Vector2(surface_point.x, surface_point.z)
	var cell := chart_cell(point)
	for id: String in REGIONS:
		var region: Rect2i = REGIONS[id]
		if not region.has_point(cell): continue
		var sea := world_rect(Rect2i(cell, Vector2i.ONE))
		if id == "home_seabed":
			return {"source": id, "cell": cell, "bounds": sea, "point": point}
		var size := BASIN_ENTRY.size / Vector2(region.size)
		var bounds := Rect2(BASIN_ENTRY.position + Vector2(cell - region.position) * size, size)
		var ratio := (point - sea.position) / CELL_M
		# At a representable sea point just below a high edge, the scaled local
		# float can round to the edge itself. Keep the result in the source cell.
		var projected := (bounds.position + ratio * size).clamp(bounds.position, bounds.end - Vector2(0.00001, 0.00001))
		return {"source": id, "cell": cell, "bounds": bounds, "point": projected}
	return {}

static func atlas_index() -> Dictionary:
	var regions: Array[Dictionary] = []
	for id: String in REGIONS:
		var tiles: Rect2i = REGIONS[id]
		var surface := world_rect(tiles)
		var target := surface if id == "home_seabed" else BASIN_ENTRY
		regions.append({"source": id, "first": label(tiles.position), "last": label(tiles.end - Vector2i.ONE),
			"columns": tiles.size.x, "rows": tiles.size.y,
			"surface": [surface.position.x, surface.position.y, surface.size.x, surface.size.y],
			"target": [target.position.x, target.position.y, target.size.x, target.size.y]})
	return {"origin": [ORIGIN.x, ORIGIN.y], "cell_m": CELL_M, "regions": regions}

static func validate() -> String:
	var occupied := {}
	for id: String in REGIONS:
		var region: Rect2i = REGIONS[id]
		if region.size.x < 1 or region.size.y < 1 or region.position.x < 0 or region.position.y < 0:
			return "无效潜水格范围：" + id
		for row in range(region.position.y, region.end.y):
			for column in range(region.position.x, region.end.x):
				var cell := Vector2i(column, row)
				if occupied.has(cell): return "潜水格重复：" + label(cell)
				occupied[cell] = id
	return ""
