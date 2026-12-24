extends RefCounted
## Feature-owned rules. External state is accessed only through configured ports.
signal resources_changed
signal upgraded(level: int)
signal vessel_changed
var berth_free := Callable()
const Catalog = preload("res://src/ship/vessel_catalog.gd")
const Transfer = preload("res://src/inventory/inventory_transfer.gd")
const SHIP_RECIPE = Catalog.SHIPS.sail.cost
var active_id := "skiff"
var _built := {}
var _stories := {}
var _gear := {}
var _hold = preload("res://src/inventory/inventory.gd").new(Catalog.SHIPS.cargo.capacity)
var dredge = preload("res://src/ship/dredge.gd").new()
var _hauls := {}
var _bag: RefCounted
var _energy: Node
var ship_level := 1
var ports: Dictionary = {}
var _busy := false

func is_busy() -> bool:
	return _busy
func configure(boundary: Dictionary) -> void:
	assert(boundary.has("construction_pay") and boundary["construction_pay"].is_valid(), "Missing port: construction_pay")
	assert(boundary.has("construction_has") and boundary["construction_has"].is_valid(), "Missing port: construction_has")
	assert(boundary.has("construction_missing_text") and boundary["construction_missing_text"].is_valid(), "Missing port: construction_missing_text")
	ports = boundary.duplicate()

func construction_pay(cost: Dictionary) -> bool:
	return ports["construction_pay"].call(cost)

func construction_has(cost: Dictionary) -> bool:
	return ports["construction_has"].call(cost)

func construction_missing_text(cost: Dictionary) -> String:
	return ports["construction_missing_text"].call(cost)


func bind_supplies(bag: RefCounted, energy: Node) -> void:
	_bag = bag
	_energy = energy

func maxed() -> bool:
	return ship_level >= 3

func can_upgrade_ship() -> bool:
	return not maxed() and construction_has(ship_cost())

func ship_cost() -> Dictionary:
	return Catalog.SHIPS["sail" if ship_level == 1 else "work"].cost.duplicate()

func active_spec() -> Dictionary:
	var spec: Dictionary = Catalog.SHIPS[active_id].duplicate(true)
	spec.id = active_id
	if _gear.has("fin"): spec.resistance = 1.0 - (1.0 - spec.resistance) * 0.75
	if _gear.has("motor"): spec.speed *= 1.08
	return spec

func extra_reach() -> float:
	return 2.0 if _gear.has("winch") else 0.0

func _owns(id: String) -> bool:
	if id in Catalog.BASE: return Catalog.BASE.find(id) < ship_level
	return _built.has(id)

func _change_error(id: String) -> String:
	if id == active_id: return "已经在用这艘船"
	if berth_free.is_valid() and not berth_free.call(id): return "船身会碰岸，先把船移到宽一点的水面"
	if _gear.size() > Catalog.SHIPS[id].racks: return "请先在船舱卸下多出的器械"
	if Catalog.count_cargo(_hold.all()) > Catalog.SHIPS[id].capacity: return "请先取出超出新船容量的物资"
	return ""

func offerings() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id in Catalog.SHIPS:
		var owned := _owns(id)
		var upgrade: bool = not maxed() and id == Catalog.BASE[ship_level]
		if not owned and not upgrade and not (maxed() and _stories.has(id)): continue
		var row: Dictionary = Catalog.SHIPS[id].duplicate(true)
		row.id = id
		row.length_m = Catalog.SIZE[id].z * 6.07
		row.beam_m = Catalog.SIZE[id].x * 3.14
		row.handling = Catalog.HANDLING[id]
		row.owned = owned
		row.active = id == active_id
		row.kind = "upgrade_ship" if upgrade else "build_vessel"
		row.reason = "" if row.active else _change_error(id)
		if owned:
			row.cost = {}
			row.kind = "" if row.active else "switch_vessel"
		elif row.reason == "" and not construction_has(row.cost):
			row.reason = construction_missing_text(row.cost)
		rows.append(row)
	return rows

func upgrade_ship() -> Dictionary:
	if maxed(): return _deny("船已经满级")
	return _commission(Catalog.BASE[ship_level], true)

func build_vessel(id: String) -> Dictionary:
	if not maxed() or not _stories.has(id) or not id in Catalog.SPECIAL: return _deny("还没有这张船图")
	if _owns(id): return _deny("这艘船已经造好了")
	return _commission(id, false)

func switch_vessel(id: String) -> Dictionary:
	if not _owns(id): return _deny("这艘船尚未造好")
	return _commission(id, false)

func _deny(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason}

func _commission(id: String, upgrade: bool) -> Dictionary:
	if _busy or dredge.phase != "": return _deny("船只正在作业")
	var blocked := _change_error(id)
	if blocked != "": return _deny(blocked)
	_busy = true
	var owned := _owns(id)
	if not owned:
		var cost: Dictionary = Catalog.SHIPS[id].cost.duplicate()
		if not construction_pay(cost):
			_busy = false
			var missing := construction_missing_text(cost)
			return _deny(missing if missing != "" else "暂时无法交付材料")
		if upgrade: ship_level += 1
		else: _built[id] = true
	active_id = id
	if upgrade: upgraded.emit(ship_level)
	vessel_changed.emit()
	resources_changed.emit()
	_busy = false
	return {"ok":true,"level":ship_level,"message":("已换上" if owned else "已造好") + str(Catalog.SHIPS[id].title)}

func record_passage(distance: float, storm: float) -> void:
	if _busy or active_id == "skiff": return
	if distance >= 600.0: _stories.swift = true
	if storm >= 0.45: _stories.storm = true

func hold_snapshot() -> Dictionary:
	var spec: Dictionary = Catalog.SHIPS[active_id]
	var items: Array[Dictionary] = []
	var equipment: Array[Dictionary] = []
	for id in Catalog.GEAR:
		var device: Dictionary = Catalog.GEAR[id].duplicate()
		if not _owns(device.source): continue
		device.fitted = _gear.has(id)
		device.id = id
		equipment.append(device)
	var ids: Array = _hold.ordered_ids()
	for id in _bag.ordered_ids():
		if not ids.has(id) and Catalog.accepts(id): ids.append(id)
	for id in ids:
		items.append({"id":id, "title":Catalog.DB.label(id), "bag":_bag.count(id),
			"hold":_hold.count(id), "meal":Catalog.MEALS.get(id,0)})
	return {"title":spec.title, "capacity":spec.capacity, "racks":spec.racks,
		"used":Catalog.count_cargo(_hold.all()), "items":items, "equipment":equipment,
		"energy":_energy.current,"maximum":_energy.maximum}

func stow(action: String, id: String, amount: int) -> Dictionary:
	if _busy or _bag == null or _bag.is_busy() or _hold.is_busy(): return _deny("物资正在清点")
	if active_id == "skiff" or amount <= 0: return _deny("无法装载")
	_busy = true
	var result := _stow(action, id, amount)
	if result.ok:
		if action == "gear": vessel_changed.emit()
		resources_changed.emit()
	_busy = false
	return result

func _stow(action: String, id: String, amount: int) -> Dictionary:
	var spec: Dictionary = Catalog.SHIPS[active_id]
	if action == "gear":
		if amount != 1 or not Catalog.GEAR.has(id) or not _owns(Catalog.GEAR[id].source): return _deny("没有这件器械")
		if _gear.has(id):
			_gear.erase(id)
			return {"ok":true,"message":"已收起" + str(Catalog.GEAR[id].title)}
		if _gear.size() >= spec.racks: return _deny("器械位已满，请先卸下一件")
		_gear[id] = true
		return {"ok":true,"message":"已装上" + str(Catalog.GEAR[id].title)}
	if not Catalog.accepts(id): return _deny("只能装食物和物料")
	if action == "eat":
		if amount != 1 or not Catalog.MEALS.has(id) or _hold.count(id) < 1: return _deny("船舱里没有这份食物")
		if _energy.current >= _energy.maximum or _energy.current <= 0: return _deny("现在不用补充体力")
		if not _hold.remove(id,1): return _deny("食物不足")
		var gain: float = _energy.have_meal(Catalog.MEALS[id])
		return {"ok":true,"message":"吃了%s，体力 +%d" % [Catalog.DB.label(id),gain]}
	if action not in ["deposit","withdraw"]: return _deny("未知操作")
	var load_in := action == "deposit"
	if load_in and amount > spec.capacity - Catalog.count_cargo(_hold.all()): return _deny("船舱装不下这么多")
	var moved := Transfer.move(_bag if load_in else _hold, _hold if load_in else _bag, id, amount)
	if not moved.get("ok",false): return _deny(moved.get("blocked","暂时无法转移"))
	if Catalog.count_cargo(_hold.all()) >= 6: _stories.cargo = true
	return moved

func to_dict() -> Dictionary:
	return {"ship_level":ship_level,"fleet":{"version":1,"active":active_id,"built":_built.duplicate(),
		"stories":_stories.duplicate(),"gear":_gear.duplicate(),"hold":_hold.all(),"hauls":_hauls.duplicate()}}

func from_dict(data: Dictionary) -> void:
	ship_level = clampi(int(data.get("ship_level",1)),1,3)
	var fleet: Dictionary = data.get("fleet",{})
	active_id = fleet.get("active",Catalog.BASE[ship_level-1])
	_built = fleet.get("built",{}).duplicate()
	_stories = fleet.get("stories",{}).duplicate()
	_gear = fleet.get("gear",{}).duplicate()
	dredge.phase = ""
	_hauls = {}
	for area in fleet.get("hauls",{}): _hauls[str(area)] = int(fleet.hauls[area])
	_hold.from_dict({"capacity":Catalog.SHIPS.cargo.capacity,"counts":fleet.get("hold",{}).duplicate()})
	vessel_changed.emit()
	resources_changed.emit()

func hauled(area: String, day: int) -> bool:
	return _hauls.get(area,0) >= day

func begin_dredge(area: String, day: int) -> Dictionary:
	if _busy or active_id != "work" or dredge.phase != "": return _deny("现在不能下钩")
	if day < 1 or not Catalog.fishing_ground(area): return _deny("请在海区内作业")
	if hauled(area,day): return _deny("这片海今天捞过了，去别处试试吧。")
	dredge.begin(area,day)
	return {"ok":true}

func dredge_press() -> void:
	if _busy or active_id != "work": return
	match dredge.phase:
		"drop": dredge.hook()
		"open":
			if dredge.progress >= 1.0: dredge.phase = ""
		"locked":
			if hauled(dredge.region,dredge.day): return
			_busy = true
			var items: Dictionary = dredge.payout
			var used := Catalog.count_cargo(_hold.all())
			var fits: bool = used + Catalog.count_cargo(items) <= Catalog.SHIPS.work.capacity
			var dest = _hold if fits else _bag
			var receipt: Dictionary = dest.begin_add_all(items) if dest != null else {}
			if not receipt.get("ok",false):
				dredge.blocked = true
			else:
				_hauls[dredge.region] = dredge.day
				if Catalog.count_cargo(_hold.all()) >= 6: _stories.cargo = true
				dredge.blocked = false
				dredge.destination = "船舱" if fits else "背包"
				dredge.phase = "open"
				dredge.progress = 0.0
				dest.commit_add_all(receipt)
				resources_changed.emit()
			_busy = false
