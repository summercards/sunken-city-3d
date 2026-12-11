extends RefCounted
## 潜水电包：只在水下使用的 8 格临时容器。
##
## 它不复制库存：每格对应现实背包里已经存在的一份/一堆物品，记录的是「这次下潜
## 捞到了什么」。容量只限制下潜期间能带走多少，返回海面后物品仍归 Inventory 唯一所有。
## 氧气耗尽时按件数只保留不超过一半，其余从现实背包里移除，等价于遗落在海里。
const Items = preload("res://src/inventory/item_db.gd")
const CAPACITY := 8

## 按获得顺序排列的堆：{"id": String, "count": int}
var _rows: Array[Dictionary] = []


func clear() -> void:
	_rows.clear()


func capacity() -> int:
	return CAPACITY


func slots_used() -> int:
	return _rows.size()


func total_items() -> int:
	var total := 0
	for row in _rows: total += int(row.count)
	return total


func count(id: String) -> int:
	var total := 0
	for row in _rows:
		if str(row.id) == id: total += int(row.count)
	return total


func entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in _rows.size():
		var row := _rows[i]
		result.append({"index": i, "id": str(row.id), "count": int(row.count),
			"label": Items.label(str(row.id)), "icon": _icon(str(row.id))})
	return result


func signature() -> String:
	var parts: PackedStringArray = []
	for row in _rows: parts.append("%s:%d" % [str(row.id), int(row.count)])
	return "|".join(parts)


## 还能再收多少件该物品：已有的未满堆优先续装，其余每堆按 stack 上限新开一格。
func can_add(id: String, amount := 1) -> bool:
	if amount <= 0 or not Items.has(id): return false
	var limit := maxi(1, Items.stack_limit(id))
	var room := 0
	for row in _rows:
		if str(row.id) == id and int(row.count) < limit: room += limit - int(row.count)
	return room + (CAPACITY - _rows.size()) * limit >= amount


func add(id: String, amount := 1) -> bool:
	if not can_add(id, amount): return false
	var limit := maxi(1, Items.stack_limit(id))
	var left := amount
	for row in _rows:
		if left <= 0: break
		if str(row.id) != id or int(row.count) >= limit: continue
		var moved := mini(left, limit - int(row.count))
		row.count = int(row.count) + moved
		left -= moved
	while left > 0:
		var moved := mini(left, limit)
		_rows.append({"id": id, "count": moved})
		left -= moved
	return true


## 丢出/使用掉一件时同步记录；从最后获得的堆开始扣。
func take_one(id: String) -> bool:
	for i in range(_rows.size() - 1, -1, -1):
		var row := _rows[i]
		if str(row.id) != id: continue
		row.count = int(row.count) - 1
		if int(row.count) <= 0: _rows.remove_at(i)
		return true
	return false


func remove_at(index: int) -> Dictionary:
	if index < 0 or index >= _rows.size(): return {}
	return _rows.pop_at(index).duplicate()


## 氧气耗尽：按件数只保留不超过一半（向下取整），返回被丢弃的堆（后获得的一半）。
func halve() -> Array[Dictionary]:
	var total := total_items()
	var keep := total / 2
	var drop := total - keep
	var lost: Array[Dictionary] = []
	while drop > 0 and not _rows.is_empty():
		var row: Dictionary = _rows.back()
		var take := mini(drop, int(row.count))
		row.count = int(row.count) - take
		drop -= take
		lost.push_front({"id": str(row.id), "count": take})
		if int(row.count) <= 0: _rows.pop_back()
	return lost


func _icon(id: String) -> String:
	var icon := Items.icon(id)
	if not icon.is_empty(): return icon
	var label := Items.label(id)
	return label.substr(0, 1) if not label.is_empty() else "·"
