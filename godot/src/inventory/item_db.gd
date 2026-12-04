extends RefCounted
class_name ItemDB
## 物品定义表。唯一来源是 assets/data/items.json。
##
## 为什么单独一层：
##   旧实现里「资源」是 economy.gd 里的 9 个 int 变量，新增一种就要改 4 处
##   （变量、add_resource 分支、HUD 拼接、费用文案）。现在物品是数据，
##   名称/图标/堆叠/售价/描述都在表里，代码只认 id。

const TABLE := "res://assets/data/items.json"

const CONDITION_TEXT := {"intact": "完好", "worn": "老旧", "broken": "破损"}
const CONDITION_PRICE := {"intact": 1.0, "worn": 0.62, "broken": 0.28}
static var _items: Dictionary = {}
static var _order: Array = []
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
		if id == "":
			continue
		if str(row.get("category", "")) == "keepsake":
			_register_keepsake(id, row)
		else:
			_items[id] = row
			_order.append(id)


static func _register_keepsake(base: String, row: Dictionary) -> void:
	_keepsake_bases.append(base)
	for condition: String in CONDITION_TEXT:
		var key := _condition_key(base, condition)
		var variant := row.duplicate(true)
		variant.id = key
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
