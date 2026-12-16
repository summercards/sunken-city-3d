extends RefCounted
## One map's spawn reservations, not inventory. Count the X/Z footprint across storeys.
const BLOCK := 16.0
const MIN_GAP := 6.0
var _blocks := {}

func _cell(p: Vector2) -> Vector2i:
	return Vector2i((p / BLOCK).floor())

func reserve(p: Vector2) -> void:
	var cell := _cell(p)
	if not _blocks.has(cell): _blocks[cell] = PackedVector2Array()
	_blocks[cell].append(p)

func allows(p: Vector2) -> bool:
	# Any third point in a sliding BLOCK square must fit with both neighbours
	# along BOTH axes. Checking the cell count alone misses pairs across seams.
	var cell := _cell(p)
	var nearby := PackedVector2Array()
	for x in range(cell.x - 1, cell.x + 2):
		for z in range(cell.y - 1, cell.y + 2):
			for a: Vector2 in _blocks.get(Vector2i(x, z), []):
				if p.distance_squared_to(a) < MIN_GAP * MIN_GAP: return false
				if not _within_block(p, a): continue
				for b in nearby:
					if _within_block(a, b): return false
				nearby.append(a)
	return true

func _within_block(a: Vector2, b: Vector2) -> bool:
	return absf(a.x - b.x) <= BLOCK and absf(a.y - b.y) <= BLOCK
