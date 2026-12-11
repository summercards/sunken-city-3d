extends RefCounted
## Owns queued shipments and the dawn watermark. Clock/farm/inventory are ports.
signal changed
signal settled(receipt: Dictionary)
const Items = preload("res://src/inventory/item_db.gd")
const Transfer = preload("res://src/inventory/inventory_transfer.gd")
const FishCatalog = preload("res://src/fishing/fish_catalog.gd")
## 出货箱收的东西 = 农产品 + 鱼种表里标了 shippable 的鱼 + ItemDB 登记的各品相收藏品。
## 鱼种白名单只从 FishCatalog 派生（SEA-FISHING），不再在这里硬编码 —— 之前
## 硬编码 `["fish","vegetable","tomato","pumpkin"]`，加新鱼种漏改这里就出不了货。
const PRODUCE := ["vegetable","tomato","pumpkin"]
var cargo = preload("res://src/inventory/inventory.gd").new(48)
var inventory: RefCounted
var grow: Callable
var sync_day: Callable
var _last_morning := -1
var _receipt: Dictionary = {}
var _busy := false

func accepts(id: String) -> bool:
	return accepts_id(id)

## 静态版本：存档校验只需要查一个 ID，不该为此实例化整个出货模块（连带一个 48 格货箱）。
static func accepts_id(id: String) -> bool:
	return id in PRODUCE or FishCatalog.has(id) or Items.is_keepsake(id)

func deposit(id: String, amount: int) -> Dictionary:
	if _busy: return {"blocked":"正在结算"}
	if not accepts(id): return {"blocked":"出货箱只收鱼、农产品和收藏品"}
	var result := Transfer.move(inventory,cargo,id,amount)
	changed.emit()
	return result

func withdraw(id: String, amount: int) -> Dictionary:
	if _busy: return {"blocked":"正在结算"}
	var result := Transfer.move(cargo,inventory,id,amount)
	changed.emit()
	return result

func query() -> Dictionary:
	var total := 0
	for id in cargo.all(): total += cargo.count(id)*Items.sell_price(id)
	return {"items":cargo.all(),"capacity":cargo.capacity(),"slots_used":cargo.slots_used(),"expected":total,"last_morning":_last_morning,"receipt":_receipt.duplicate(true)}

func observe(clock: Dictionary) -> void:
	if _busy: return
	var day := int(clock.day)
	var morning := day if float(clock.hour) >= preload("res://src/time/day_schedule.gd").MORNING_HOUR else day-1
	if _last_morning < 0:
		_last_morning = morning
		if sync_day.is_valid(): sync_day.call(day)
		return
	if morning <= _last_morning: return
	_busy = true
	var income := int(query().expected)
	var items: Dictionary = cargo.all()
	# Complete inventory state and watermark before publishing rewards.
	var blocked: bool = inventory.is_blocking_signals()
	inventory.set_block_signals(true)
	cargo.clear()
	inventory.add("coins",income)
	_last_morning = morning
	_receipt = {"day":day,"income":income,"items":items}
	# 生长按「日历日」结算（SEA-FARM-R14）：把当天日期交给种植模块，
	# 它自己保证同一天只长一次。醒来时已经长过的那一天，这里就是空操作。
	if grow.is_valid(): grow.call(day)
	if sync_day.is_valid(): sync_day.call(day)
	inventory.set_block_signals(blocked)
	_busy = false
	inventory.changed.emit("coins",income)
	changed.emit()
	settled.emit(_receipt.duplicate(true))

func to_dict() -> Dictionary:
	return {"version":1,"cargo":cargo.to_dict(),"last_morning":_last_morning,"receipt":_receipt.duplicate(true)}

func from_dict(data: Dictionary) -> void:
	cargo.from_dict(data.get("cargo",{"capacity":48,"counts":{}}))
	_last_morning = int(data.get("last_morning",-1))
	_receipt = data.get("receipt",{}).duplicate(true)
	changed.emit()

func is_settling() -> bool: return _busy
