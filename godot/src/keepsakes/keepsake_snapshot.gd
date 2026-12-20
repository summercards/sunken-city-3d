extends RefCounted
## Optional v4 snapshot payload. No dependency on physics or an attached scene.
const Items = preload("res://src/inventory/item_db.gd")
const Catalog = preload("res://src/diving/dive_map_catalog.gd")
const Contract = preload("res://src/core/record_contract.gd")
const MAX_LAND := 160
const MAX_PER_DIVE := 24
const SLOTS := 10
const HOME_MAP_ID: String = Catalog.HOME_SEABED["map_id"]
const AUTHORED_SLOT := -2
# 首批 20 件是内容数量，不是存档上限；仍限制输入规模并验证基 ID 去重。
const MAX_HOME_AUTHORED := 256

static func empty() -> Dictionary:
	return {"version": 1, "next_uid": 1, "land": [], "taken": {}, "submerged": {}}

static func schema() -> Dictionary:
	var uid := {"type": "integer", "min": 1, "max": 1000000000}
	var coords := {"type": "number", "min": -1000000, "max": 1000000}
	var pos := {"type": "array", "sizes": [3], "items": coords}
	var pose := {"type": "array", "sizes": [6], "items": coords}
	var id := {"type": "string"}
	var land := {"type": "object", "required": ["uid", "item_id", "space", "pose", "safe", "placed"], "fields": {
		"uid": uid, "item_id": id, "space": {"type": "string", "enum": ["shore", "room"]},
		"pose": pose, "safe": pos, "placed": {"type": "bool"}}}
	var day_mask := {"type": "object", "required": ["day", "mask"], "fields": {"day": uid,
		"mask": {"type": "integer", "min": 1, "max": (1 << SLOTS) - 1}}}
	var water := {"type": "object", "required": ["item_id", "fallback", "last"], "fields": {"item_id": id, "fallback": pose, "last": pos}}
	return {"type": "object", "required": ["version", "next_uid", "land", "taken", "submerged"], "fields": {
		"version": {"type": "integer", "min": 1, "max": 1}, "next_uid": uid,
		"land": {"type": "array", "max": MAX_LAND, "items": land},
		"taken": {"type": "object", "values": day_mask},
		"home_taken": {"type": "array", "items": id, "max": MAX_HOME_AUTHORED},
		"submerged": {"type": "object", "values": {"type": "array", "max": MAX_PER_DIVE, "items": water}}}}

static func validate(data: Dictionary, latest_day := 1000000000) -> String:
	var error := Contract.check(data, schema(), "keepsakes")
	if error != "": return error
	var ids := {}
	for row: Dictionary in data.land:
		if ids.has(int(row.uid)) or int(row.uid) >= int(data.next_uid) or not Items.is_keepsake(str(row.item_id)):
			return "收藏品落物 ID 无效或重复"
		if not _rotation_valid(row.pose) or (row.placed and row.space != "room"):
			return "收藏品地面姿态无效"
		ids[int(row.uid)] = true
	var home := {}
	var bases := Items.keepsake_ids()
	for base: String in data.get("home_taken", []):
		if home.has(base) or not bases.has(base): return "家园海底收藏品收取记录无效或重复"
		home[base] = true
	var maps := {HOME_MAP_ID: true}
	for key in Catalog.retired_ids(): maps[str(Catalog.preview_map(key).map_id)] = true
	for key in data.taken:
		if not maps.has(key) or int(data.taken[key].day) > latest_day: return "收藏品海域日期无效"
	for key in data.submerged:
		if not maps.has(key): return "收藏品海域 ID 无效"
		for row: Dictionary in data.submerged[key]:
			if not Items.is_keepsake(str(row.item_id)) or not _rotation_valid(row.fallback): return "收藏品水下落物无效"
	return ""

static func _rotation_valid(row: Array) -> bool:
	for i in range(3, 6):
		if absf(float(row[i])) > TAU: return false
	return true

static func pack_vector(value: Vector3) -> Array:
	return [value.x, value.y, value.z]

static func unpack_vector(value: Array) -> Vector3:
	return Vector3(float(value[0]), float(value[1]), float(value[2]))

static func pack_pose(value: Transform3D) -> Array:
	return pack_vector(value.origin) + pack_vector(value.basis.orthonormalized().get_euler())

static func unpack_pose(value: Array) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(float(value[3]), float(value[4]), float(value[5]))), unpack_vector(value))
