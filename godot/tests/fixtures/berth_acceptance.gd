extends RefCounted
## 读取「已接受的靠泊降级」登记（tests/fixtures/berth_acceptance.json）。
## 只做查询：把实测值与登记值比对，供测试判断该泊位应当可用、还是应当维持已记录不可用。

const PATH := "res://tests/fixtures/berth_acceptance.json"
const TOL := 0.10
const DOCK_ABOVE_WATER := 0.30

static func load_all() -> Dictionary:
	var out := {}
	if not FileAccess.file_exists(PATH):
		return out
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		return out
	var data = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return out
	for entry in data.get("entries", []):
		if typeof(entry) == TYPE_DICTIONARY and entry.has("site"):
			out[str(entry["site"])] = entry
	return out

static func find(entries: Dictionary, site_path: String) -> Dictionary:
	return entries.get(site_path, {})

static func is_accepted(entry: Dictionary) -> bool:
	return not entry.is_empty()

## 实测泊位高出水面的量，与登记值是否一致（容差 0.10 m）。
static func dock_matches(entry: Dictionary, dock_above_water: float) -> bool:
	if entry.is_empty():
		return false
	return absf(dock_above_water - float(entry.get("dock_above_water", 1e9))) <= TOL

static func park_matches(entry: Dictionary, park_above_water: float) -> bool:
	if entry.is_empty():
		return false
	return absf(park_above_water - float(entry.get("park_above_water", 1e9))) <= TOL

## 已登记为不可用的泊位，其「泊位应高出水面 0.30 m」不再作为通过条件，
## 改为核对登记值；未登记的泊位仍按规范要求 0.30 m。
static func dock_height_ok(entry: Dictionary, dock_above_water: float) -> bool:
	if entry.is_empty():
		return absf(dock_above_water - DOCK_ABOVE_WATER) < 0.03
	return dock_matches(entry, dock_above_water)
