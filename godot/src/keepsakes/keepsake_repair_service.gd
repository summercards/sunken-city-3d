extends RefCounted
## 阿海只动随身背包。报价不占物，确认时重读总表与库存；一次性交换后才通知手记。
signal repaired(item_id: String)

const Items = preload("res://src/inventory/item_db.gd")
const PUBLIC := "shared_kettle"
const KETTLE := "keepsake_tea_kettle_worn"
var _bag: Inventory
var _practice_done: Callable
var _busy := false

func _init(bag: Inventory, practice_done: Callable) -> void:
	_bag = bag
	_practice_done = practice_done

func is_busy() -> bool:
	return _busy

func offers() -> Array:
	var rows := []
	for id in _bag.ordered_ids():
		if not Items.is_keepsake(id): continue
		var row := quote(id)
		if row.ok: rows.append(row)
	var shared := quote(PUBLIC)
	if shared.ok: rows.append(shared)
	return rows

func quote(id: String) -> Dictionary:
	var shared := id == PUBLIC
	if shared:
		if not _practice_done.is_valid() or _practice_done.call() or not repaired.has_connections():
			return {"ok":false, "reason":"整理台的壶已经修好了。"}
	elif not Items.is_keepsake(id) or _bag.count(id) < 1:
		return {"ok":false, "reason":"先把要修的旧物带在身上吧。"}
	var item := Items.get_item(KETTLE if shared else id)
	var grade: String = item.condition
	if grade not in ["worn", "broken"]:
		return {"ok":false, "reason":"这件好着呢，不用再拆了。"}
	var recipe: Dictionary = item.repair
	var costs := {}
	var stock := []
	var missing := []
	for key in recipe[grade]:
		var amount := int(recipe[grade][key])
		var have := _bag.count(key)
		costs[key] = amount
		stock.append("%s × %d（带了 %d）" % [Items.label(key), amount, have])
		if have < amount: missing.append("%s × %d" % [Items.label(key), amount - have])
	var output := "" if shared else Items.keepsake_id(item.base_id, "repaired")
	return {"ok":true, "item_id":id, "label":"整理台的公用壶" if shared else item.label,
		"inspect":recipe.inspect, "cost":costs, "stock":"、".join(stock), "output":output,
		"can_execute":missing.is_empty(), "reason":"" if missing.is_empty() else "还缺：" + "、".join(missing),
		"after":"修好留在整理台。不取你的壶，也不占送礼次数。" if shared else "修好归你，能摆在家里、送人或装箱出货。",
		"reply":"往后谁上岸，都能在这儿倒杯热水了。" if shared else recipe.reply}

func commit(id: String) -> Dictionary:
	if _busy: return {"ok":false, "reason":"手上这件还没修完。"}
	var row := quote(id)
	if not row.ok: return row
	if not row.can_execute: return {"ok":false, "reason":row.reason}
	var cost: Dictionary = row.cost.duplicate()
	var gains := {}
	if id != PUBLIC:
		cost[id] = 1
		gains[row.output] = 1
	_busy = true
	var result := _bag.exchange(cost, gains)
	if result.ok:
		result.item_id = PUBLIC if id == PUBLIC else row.output
		result.message = "%s\n%s" % ["公用壶已交回整理台" if id == PUBLIC else Items.label(row.output), row.reply]
		repaired.emit(result.item_id)
	_busy = false
	return result
