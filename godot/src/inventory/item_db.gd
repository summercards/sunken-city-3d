extends RefCounted
class_name ItemDB
## 物品的统一查询层：普通物品读 items.json，收藏品只读 collectibles.json。
## 保留 keepsake 分类、ID 与兼容查询名，三种自然品相与修后品相只在此派生。
const TABLE := "res://assets/data/items.json"
const COLLECTIBLES_TABLE := "res://assets/data/collectibles.json"

const CONDITION_TEXT := {"intact": "完好", "worn": "老旧", "broken": "破损", "repaired": "已修复"}
const CONDITION_PRICE := {"intact": 1.0, "worn": 0.62, "broken": 0.28, "repaired": 1.0}
## 家园海底与房间陈设的最小展示最长边；与 DiveKeepsakes 的同一口径。
const HOME_MIN_SPAN_M := 1.70
static var _items: Dictionary = {}
static var _order: Array = []
static var _definition_labels: Dictionary = {}
static var _keepsake_bases: Array[String] = []
static var _capacity: int = 24
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var f := FileAccess.open(TABLE, FileAccess.READ)
	if f == null:
		push_error("找不到物品表：%s" % TABLE)
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	if not (data is Dictionary):
		push_error("物品表格式不对：%s" % TABLE)
		return
	_capacity = int(data.get("capacity", 24))
	for row in data.get("items", []):
		if not (row is Dictionary):
			continue
		var id := str(row.get("id", ""))
		if id.is_empty(): continue
		if _items.has(id) or str(row.get("category", "")) == "keepsake":
			push_error("普通物品表重复登记或混入收藏品：" + id)
			continue
		_items[id] = row
		_definition_labels[id] = str(row.get("label", id))
		_order.append(id)
	var collection: Variant = JSON.parse_string(FileAccess.get_file_as_string(COLLECTIBLES_TABLE))
	if not collection is Dictionary or collection.get("version", 0) != 1 or not collection.get("collectibles") is Array:
		push_error("找不到有效的收藏品总表：" + COLLECTIBLES_TABLE)
		return
	for row in collection.collectibles:
		if row is Dictionary: _register_keepsake(str(row.get("id", "")), row)


static func _register_keepsake(base: String, row: Dictionary) -> void:
	if base.is_empty() or base.ends_with("_worn") or base.ends_with("_broken") or base.ends_with("_repaired"):
		push_error("无效的收藏品基 ID：" + base)
		return
	for condition: String in CONDITION_TEXT:
		if _items.has(_condition_key(base, condition)):
			push_error("收藏品与现有物品 ID 冲突：" + base)
			return
	_keepsake_bases.append(base)
	_definition_labels[base] = str(row.get("label", base))
	for condition: String in CONDITION_TEXT:
		var key := _condition_key(base, condition)
		var variant := row.duplicate(true)
		variant.id = key
		variant.category = "keepsake"
		variant.base_id = base
		variant.condition = condition
		variant.electronic = bool(row.get("electronic", false))
		variant.label = "%s · %s" % [row.label, CONDITION_TEXT[condition]]
		variant.sell = maxi(1, roundi(float(row.sell) * float(CONDITION_PRICE[condition])))
		_items[key] = variant
		_order.append(key)


static func _condition_key(base: String, condition: String) -> String:
	return base if condition == "intact" else base + "_" + condition


static func keepsake_id(base: String, condition: String) -> String:
	ensure_loaded()
	if not _keepsake_bases.has(base) or not CONDITION_TEXT.has(condition): return ""
	return _condition_key(base, condition)


static func keepsake_ids() -> Array[String]:
	ensure_loaded()
	return _keepsake_bases.duplicate()


static func is_keepsake(id: String) -> bool:
	ensure_loaded()
	return str(_items.get(id, {}).get("category", "")) == "keepsake"


static func collectible_can(id: String, capability: String) -> bool:
	return capability in ["place_room", "throw"] and _collectible_capabilities(id).get(capability, false) == true


static func collectible_mount(id: String) -> String:
	return str(_collectible_capabilities(id).get("mount", "none"))


## 能否作为底座，让其他已摆陈设放在它的顶面。必须是可摆放的收藏品。
static func collectible_supports(id: String) -> bool:
	var caps := _collectible_capabilities(id)
	return is_keepsake(id) and caps.get("place_room", false) == true and caps.get("supports_place", false) == true


## 声明不等于可执行：场景与口袋还须向实际处理器再查一次。
static func collectible_action(id: String, context: String) -> Dictionary:
	if context not in ["room_use", "held_use"]: return {}
	var caps := _collectible_capabilities(id)
	if context == "room_use" and caps.get("place_room", false) != true: return {}
	if context == "held_use" and caps.get("mount", "") != "right_hand": return {}
	var action: Variant = caps.get(context)
	if not action is Dictionary or not action.get("conditions") is Array: return {}
	var grade: String = _items[id].condition
	if not action.conditions.has("intact" if grade == "repaired" else grade) or str(action.get("id", "")).is_empty(): return {}
	return action.duplicate(true)


## 家园海底和房间陈设共用的展示最长边（米）；0 表示只用原模型尺寸。
## 手持、其他海域和玩家丢出的落物仍用原模型，只有这两处陈设按同一尺度显示。
static func collectible_display_span(id: String) -> float:
	if not is_keepsake(id): return 0.0
	var dive: Variant = _items[id].get("dive")
	if not dive is Dictionary: return 0.0
	var span := float(dive.get("home_span_m", 0.0))
	return maxf(HOME_MIN_SPAN_M, span) if span > 0.0 else HOME_MIN_SPAN_M


static func _collectible_capabilities(id: String) -> Dictionary:
	return _items[id].get("capabilities", {}) if is_keepsake(id) else {}


## NPC 合同仍消费基物品 ID，不把派生品相自动变为新礼物类型。
static func definition_ids() -> Array:
	ensure_loaded()
	return _definition_labels.keys()


static func definition_label(id: String) -> String:
	ensure_loaded()
	return str(_definition_labels.get(id, id))


static func capacity() -> int:
	ensure_loaded()
	return _capacity


static func has(id: String) -> bool:
	ensure_loaded()
	return _items.has(id)


static func get_item(id: String) -> Dictionary:
	ensure_loaded()
	return _items.get(id, {}).duplicate(true)


static func all_ids() -> Array:
	ensure_loaded()
	return _order.duplicate()


static func ids_in(category: String) -> Array:
	ensure_loaded()
	var out: Array = []
	for id in _order:
		if str(_items[id].get("category", "")) == category:
			out.append(id)
	return out


## 显示名；未知 id 直接回显 id，避免 UI 出现空白。
static func label(id: String) -> String:
	var it := get_item(id)
	return str(it.get("label", id))


static func icon(id: String) -> String:
	var it := get_item(id)
	return str(it.get("icon", "•"))


static func color(id: String) -> Color:
	var it := get_item(id)
	var hex := str(it.get("color", "#ffffff"))
	return Color(hex) if Color.html_is_valid(hex) else Color.WHITE


static func stack_limit(id: String) -> int:
	var it := get_item(id)
	return int(it.get("stack", 1))


static func sell_price(id: String) -> int:
	var it := get_item(id)
	return int(it.get("sell", 0))


static func is_currency(id: String) -> bool:
	return str(get_item(id).get("category", "")) == "currency"
