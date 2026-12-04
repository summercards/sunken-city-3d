extends RefCounted
## Shared by design atlas exports only; not part of gameplay coordinate logic.

const CELL_M := 50

static func cell_of(position: Vector3) -> Vector2i:
	return Vector2i(floori(position.x / CELL_M), floori(position.z / CELL_M))

static func cell_label(cell: Vector2i) -> String:
	return "%s%02d·%s%02d" % ["W" if cell.x < 0 else "E", absi(cell.x), "N" if cell.y < 0 else "S", absi(cell.y)]
