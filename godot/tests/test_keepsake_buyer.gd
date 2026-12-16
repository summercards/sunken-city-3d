extends SceneTree
## 灯伯职业页 → 实际 NpcCareers → 随身 Inventory。无需邮件、订单或 Main。
const Careers = preload("res://src/npc/npc_careers.gd")
const CareerPanel = preload("res://src/npc/npc_career_panel.gd")
const Residents = preload("res://src/npc/npc_service.gd")
const Items = preload("res://src/inventory/item_db.gd")
const Bag = preload("res://src/inventory/inventory.gd")
const Shipping = preload("res://src/orders/daily_shipping.gd")
const LAMP := "npc_bai_shi"
const BASE := "keepsake_globe"
const FIXED := BASE + "_repaired"
const WORN := BASE + "_worn"
const BROKEN := BASE + "_broken"
var checks := 0
var failures := 0
var bag := Bag.new(8)
var residents := Residents.new()
var repairs := preload("res://src/keepsakes/keepsake_repair_service.gd").new(bag, Callable())
var salvage := preload("res://src/salvage/salvage_rewards.gd").new()
var careers := Careers.new(residents, bag, null, null, null, salvage, func(): return 1.0, Callable(), repairs)
var panel := CareerPanel.new()
var sold: Array[String] = []
var commands := 0
var routed := ""

func _init() -> void: call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [keepsake-buyer] ", label)

func _navigate(id: String, _command: Dictionary) -> Dictionary:
	routed = id
	return {"ok":true}

func _perform(action: String, command: Dictionary) -> Dictionary:
	commands += 1
	return careers.execute(action, command, panel.panel_snapshot(), _navigate)

func _button(command: String, id := "") -> Button:
	for button in panel._buttons:
		if button.get_meta("career_command") != command: continue
		if id.is_empty() or button.get_meta("career_event").get("item_id") == id: return button
	return null

func _press(command: String, id := "") -> void:
	var button := _button(command, id)
	check(button != null and not button.disabled, command + " " + id)
	if button != null and not button.disabled: button.pressed.emit()

func _text() -> String:
	var text := ""
	for child in panel._body.get_children(): text += child.text + "\n"
	return text

func _esc() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	check(panel.handle_input(event), "Esc 被职业面板消费")

func _attempt(id: String, snapshot: Dictionary) -> Dictionary:
	return careers.execute("archive", {"id":"sell_confirm", "npc_id":LAMP, "item_id":id}, snapshot, _navigate)

func _catalog() -> void:
	for base in Items.keepsake_ids():
		for grade in ["intact", "repaired", "worn", "broken"]:
			var id := Items.keepsake_id(base, grade)
			bag.add(id, 1)
			var before := bag.to_dict()
			var offers: Array = careers.query("archive").buyer
			check(offers.size() == 1 and offers[0].item_id == id and before == bag.to_dict(), id + " 只读报价")
			var row: Dictionary = offers[0]
			if grade in ["intact", "repaired"]:
				check(row.can_execute and row.price == Items.sell_price(id), id + " 原价")
			else:
				check(not row.can_execute and row.inspect == Items.get_item(id).repair.inspect and not row.inspect.is_empty(), id + " 总表诊断")
			bag.remove(id, 1)

func _navigation() -> void:
	bag.add("wood", 1)
	check(not panel.open_service("npc_ji_chen", "archive").ok, "不接受非本人")
	check(panel.open_service(LAMP, "archive").ok, "无邮件也能进档案")
	_press("open_events")
	check(routed == "open_events" and _text().contains("已收录"), "保留档案和本人故事")
	routed = ""
	_press("buyer")
	check(_text().contains("背包里没有收藏品") and _button("sell_quote") == null, "空包与非收藏品")
	_press("buyer_back")
	bag.add(BASE, 3)
	for id in [FIXED, WORN, BROKEN]: bag.add(id, 1)
	var before := bag.to_dict()
	_press("buyer")
	var text := _text()
	check(text.contains("打捞台") and text.contains("阿海修理"), "同页给出去处")
	for id in [WORN, BROKEN]:
		check(text.contains(Items.label(id)) and text.contains(Items.get_item(id).repair.inspect) and _button("sell_quote", id) == null, "只诊断：" + id)
	_press("sell_quote", BASE)
	check(_text().contains(Items.label(BASE)) and _text().contains("%d 瓶盖" % Items.sell_price(BASE)), "按品相确认一件")
	var stale: Callable = _button("sell_confirm").pressed.get_connections()[0].callable
	_esc()
	check(_button("sell_quote", BASE) != null and not panel.panel_snapshot().confirming, "确认退回列表")
	_esc()
	check(_button("buyer") != null and panel.is_open(), "列表退回职业页")
	_esc()
	check(not panel.is_open(), "职业页关闭")
	panel.open_service(LAMP, "archive")
	_press("buyer")
	_press("sell_quote", FIXED)
	stale.call()
	_press("cancel")
	check(before == bag.to_dict() and sold.is_empty() and commands == 1, "重开、旧按钮和取消不提交")

func _rejections() -> void:
	_press("sell_quote", BASE)
	var state := panel.panel_snapshot()
	var before := bag.to_dict()
	check(not _attempt(BASE, state).ok, "未提交不能成交")
	state.busy = true
	state.submitted = true
	check(not _attempt(FIXED, state).ok, "不得换另一品相")
	for id in [WORN, BROKEN, "wood", "unknown"]:
		state.sell_id = id
		check(not _attempt(id, state).ok, "伪造确认拒绝 " + id)
	state.sell_id = BASE
	state.view.buyer[0].price = 1
	check(not _attempt(BASE, state).ok and bag.to_dict() == before, "篡改报价不扣货")
	bag.remove(BASE, 1)
	before = bag.to_dict()
	_press("sell_confirm")
	check(bag.to_dict() == before and not panel.panel_snapshot().confirming, "报价后同品相数量变动须重选")
	_press("sell_quote", FIXED)
	bag.remove(FIXED, 1)
	before = bag.to_dict()
	_press("sell_confirm")
	check(bag.to_dict() == before and _button("sell_quote", FIXED) == null, "原件消失不扣同款")
	bag.add(FIXED, 1)
	bag.set_count("coins", 1000000000)
	_press("sell_quote", BASE)
	before = bag.to_dict()
	_press("sell_confirm")
	check(bag.to_dict() == before and sold.is_empty() and not careers.is_busy(), "瓶盖上限导致交换失败，货币和原件均不变、无信号")
	bag.set_count("coins", 10)

func _trade() -> void:
	var ship := Shipping.new()
	ship.inventory = bag
	ship.observe({"day":1, "hour":7.0})
	bag.add(WORN, 1)
	ship.deposit(WORN, 1)
	var cargo := ship.to_dict()
	_press("sell_quote", BASE)
	var stale: Callable = _button("sell_confirm").pressed.get_connections()[0].callable
	var expected := bag.count("coins") + Items.sell_price(BASE)
	var count := commands
	bag.changed.connect(func(_id, _delta):
		check(careers.is_busy() and bag.count(BASE) == 1 and bag.count("coins") == expected and sold.is_empty(), "首个库存通知前已原子提交")
		stale.call(), CONNECT_ONE_SHOT)
	careers.keepsake_sold.connect(func(id):
		var state := panel.panel_snapshot()
		state.view = careers.query("archive")
		check(careers.is_busy() and not bag.is_busy() and not _attempt(id, state).ok, "成交信号重入即使重报也拒绝")
		stale.call(), CONNECT_ONE_SHOT)
	_press("sell_confirm")
	stale.call()
	check(commands == count + 1 and sold == [BASE] and not careers.is_busy(), "同回调只提交一次")
	check(bag.count(BASE) == 1 and bag.count(FIXED) == 1 and bag.count("coins") == expected, "完好只卖一件")
	check(panel.panel_snapshot().feedback.contains(Items.label(BASE)) and _text().contains("%d 瓶盖" % expected), "反馈与余额刷新")
	_press("sell_quote", FIXED)
	_press("sell_confirm")
	expected += Items.sell_price(FIXED)
	check(sold == [BASE, FIXED] and bag.count(FIXED) == 0 and bag.count(BASE) == 1 and bag.count("coins") == expected, "修复件独立成交并发原 ID")
	check(bag.count(WORN) == 1 and bag.count(BROKEN) == 1 and ship.to_dict() == cargo and routed.is_empty(), "诊断不扣，出货箱和路由不动")
	ship.observe({"day":2, "hour":7.0})
	check(bag.count("coins") == expected + Items.sell_price(WORN) and sold.size() == 2, "晨间仅结原出货箱，不重发成交信号")

func _repair_and_return() -> void:
	var prior := sold.size()
	residents.talk("npc_ji_chen", 1)
	bag.add("parts", 1)
	panel.open_service("npc_ji_chen", "salvage")
	_press("repairs")
	_press("repair_quote", WORN)
	check(panel.panel_snapshot().repair_id == WORN and _button("sell_confirm") == null, "阿海仍显示原修理确认")
	_esc()
	_press("repair_quote", WORN)
	_press("repair_confirm")
	check(bag.count(WORN) == 0 and bag.count(FIXED) == 1 and sold.size() == prior, "修理不是成交")
	panel.open_service(LAMP, "archive")
	_press("buyer")
	_press("sell_quote", FIXED)
	_press("sell_confirm")
	check(bag.count(FIXED) == 0 and sold.size() == prior + 1 and sold.back() == FIXED, "真实修后件可当面卖给灯伯")

func run() -> void:
	root.add_child(panel)
	panel.configure(careers.query, _perform)
	careers.keepsake_sold.connect(func(id): sold.append(id))
	_catalog()
	_navigation()
	_rejections()
	_trade()
	_repair_and_return()
	panel.dispose()
	panel.free()
	await process_frame
	print("[keepsake-buyer] %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
