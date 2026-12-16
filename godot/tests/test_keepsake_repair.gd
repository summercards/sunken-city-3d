extends SceneTree
const Items = preload("res://src/inventory/item_db.gd")
const Bag = preload("res://src/inventory/inventory.gd")
const Repair = preload("res://src/keepsakes/keepsake_repair_service.gd")
const Picture = preload("res://src/goals/ninth_picture.gd")
const Shipping = preload("res://src/orders/daily_shipping.gd")
const TEA := "keepsake_tea_kettle_worn"
const DONE := "keepsake_tea_kettle_repaired"
var checks := 0
var failures := 0
var guarded := false

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [keepsake-repair] ", label)

func _init() -> void: call_deferred("run")

func run() -> void:
	if not str(ProjectSettings.get_setting("application/config/custom_user_dir_name", "")).begins_with("sea-verification/"):
		quit(2); return
	check(Items.keepsake_ids().size() == 20, "20 个基础件")
	for base in Items.keepsake_ids():
		var output := Items.keepsake_id(base, "repaired")
		check(output == base + "_repaired" and not Items.definition_ids().has(output), base + " 独立品相")
		check(Items.sell_price(output) == Items.sell_price(base) and Items.get_item(output).prefab == Items.get_item(base).prefab, base + " 估价和模型")
		for context in ["held_use", "room_use"]:
			check(Items.collectible_action(output, context) == Items.collectible_action(base, context), base + context)
		for grade in ["worn", "broken"]:
			var id := Items.keepsake_id(base, grade)
			var recipe: Dictionary = Items.get_item(id).repair[grade]
			var bag := Bag.new(1 + recipe.size())
			var book := Picture.new()
			var service := Repair.new(bag, book.practice_done)
			service.repaired.connect(book.repaired)
			bag.add(id, 1)
			var before := bag.to_dict()
			var quote := service.quote(id)
			check(quote.ok and not quote.can_execute and quote.reason.contains("还缺") and not quote.inspect.is_empty(), id + " 诊断")
			check(not service.commit(id).ok and before == bag.to_dict() and book.to_dict() == Picture.empty(), id + " 无料不扣")
			for key in recipe: bag.add(key, int(recipe[key]) + 1)
			check(bag.slots_free() == 0 and service.quote(id).can_execute, id + " 满包")
			quote.cost.clear()
			check(service.commit(id).ok and bag.count(output) == 1 and bag.count(id) == 0, id + " 净交换")
			for key in recipe: check(bag.count(key) == 1, id + " 真实成本 " + key)
			check(not service.commit(id).ok and not service.commit(output).ok and book.to_dict().repaired.has(output), id + " 不重交")
			var copy := Bag.new()
			copy.from_dict(bag.to_dict())
			check(copy.count(output) == 1 and copy.count(base) == 0, id + " 品相持久化")
	var bag := Bag.new()
	var book := Picture.new()
	var service := Repair.new(bag, book.practice_done)
	service.repaired.connect(book.repaired)
	bag.add(TEA, 1); bag.add("parts", 4); bag.add("keepsake_tea_kettle", 1)
	check(not service.quote("keepsake_tea_kettle").ok and not service.quote("parts").ok, "完好和材料不可修")
	bag.remove(TEA, 1)
	check(not service.commit(TEA).ok and bag.count("parts") == 4, "报价后移走原物")
	bag.changed.connect(func(_id, _n): guarded = not service.commit(Repair.PUBLIC).ok, CONNECT_ONE_SHOT)
	check(service.commit(Repair.PUBLIC).ok and guarded and not service.commit(Repair.PUBLIC).ok, "练习不可重入和重放")
	check(bag.count("parts") == 3 and bag.count(DONE) == 0 and bag.count("keepsake_tea_kettle") == 1 and book.practice_done(), "公用壶不动私物、无产出")
	bag.add(TEA, 1); service.commit(TEA)
	var ship := Shipping.new()
	ship.inventory = bag
	ship.settled.connect(book.settled)
	ship.observe({"day":1,"hour":7.0})
	ship.deposit(DONE, 1); ship.withdraw(DONE, 1); ship.deposit("keepsake_tea_kettle", 1)
	ship.observe({"day":2,"hour":7.0})
	check(book.to_dict().destination == "" and bag.count(DONE) == 1, "撤回、卖完好同款均不算")
	ship.deposit(DONE, 1); ship.observe({"day":3,"hour":6.99})
	check(book.to_dict().destination == "", "只装箱不算")
	var coins := bag.count("coins")
	ship.observe({"day":3,"hour":7.0}); ship.observe({"day":3,"hour":7.5})
	check(book.to_dict().destination == "sale" and bag.count("coins") == coins + Items.sell_price(DONE), "真实成交一次")
	print("[keepsake-repair] %d checks, %d failures" % [checks, failures]); quit(1 if failures else 0)
