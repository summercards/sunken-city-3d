extends RefCounted
## Adapter for the five professions. Owners commit through injected ports.
## No world nodes, modal or save state.
signal keepsake_sold(item_id: String)

const Clock := preload("res://src/time/world_clock.gd")
const Catalog = preload("res://src/npc/npc_catalog.gd")
const Items = preload("res://src/inventory/item_db.gd")
const Scope = preload("res://src/core/play_scope.gd")
const HOME := "home_cabin"
const COMMANDS := {
	"ship":["upgrade_ship", "build_vessel", "switch_vessel"],
	"salvage":["do_salvage", "repair_confirm"], "building":["upgrade_home", "open_building", "survey_cottage"],
	"cultivation":["open_plant", "shop_general", "shop_flower"], "archive":["open_events", "replay_event", "sell_confirm"]
}
var _residents
var _bag
var _farm
var _ship
var _construction
var _salvage
var _repairs
var _selling := false
var _clock: Callable
var _depth: Callable

func _init(residents, bag, farm, ship, construction, salvage, clock: Callable, depth: Callable, repairs = null) -> void:
	_residents = residents
	_bag = bag
	_farm = farm
	_ship = ship
	_construction = construction
	_salvage = salvage
	_clock = clock
	_depth = depth
	_repairs = repairs

func query(action: String) -> Dictionary:
	var id := Catalog.provider_of(action)
	if id.is_empty() or not COMMANDS.has(action): return {"ok":false, "reason":"找不到这份工作"}
	var npc := Catalog.snapshot_npc(id)
	var result := {"ok":true, "display_name":npc.display_name, "role":npc.role}
	match action:
		"ship":
			var maxed: bool = _ship.maxed()
			var cost: Dictionary = {} if maxed else _ship.ship_cost().duplicate()
			var offerings: Array[Dictionary] = _ship.offerings()
			var labels := _labels(cost)
			for row in offerings: labels.merge(_labels(row.cost))
			result.merge({"ship_level":_ship.ship_level, "maxed":maxed, "cost":cost, "item_labels":labels,
				"offerings":offerings, "active_id":_ship.active_id,
				"description":"旧船我给你系着。哪天想换，来喊我一声就行。",
				"can_execute":_ship.can_upgrade_ship(), "reason":"" if maxed else _ship.construction_missing_text(cost)})
		"salvage":
			if _repairs != null and _residents.has_talked(id):
				result.repairs = _repairs.offers()
			var now := float(_clock.call())
			var haul: Dictionary = _salvage.standard_haul()
			var fits: bool = _bag.can_add_all(haul)
			var ready: bool = _salvage.can_salvage(now)
			result.merge({"cooldown_left":_salvage.salvage_cooldown_left(now), "can_execute":ready and fits,
				"description":"这趟能分出%s。先腾好地方，我再给你搬。" % _items(haul),
				"reason":"绞盘还在收线。" if not ready else ("" if fits else "背包放不下这一整份，先腾点地方吧。")})
		"cultivation": result.merge(_crop_advice())
		"building": result.merge(_quote_home())
		"archive":
			result.buyer = []
			for item_id in _bag.ordered_ids():
				if Items.is_keepsake(item_id): result.buyer.append(_buyer_quote(item_id))
			result.coins = _bag.count("coins")
			var records := []
			for event in _residents.list_events():
				if not event.completed: continue
				var names := PackedStringArray()
				for person in event.npc_ids: names.append(Catalog.snapshot_npc(person).display_name)
				records.append({"id":event.id, "npc_id":event.npc_ids[0], "completed":true, "title":event.title,
					"byline":"   /   %s · %s" % ["、".join(names), Clock.date_text(event.record.day)]})
			result.merge({"events":records, "description":"等你听完谁的故事，我就在这里夹一张书签。" if records.is_empty() else "纸页能翻回去。再选个别的回答也好，当年那句话我替你留着。"})
	return result

## Read-only replies for the two shops. The caller supplies their open catalog,
## never price or purchase authority. Use the player's actual bag and growing days.
func counter_tip(shop: Dictionary) -> String:
	if not shop.get("enabled", false): return ""
	if shop.get("kind") == "flower":
		var quickest := ""
		var days := 0
		for product in shop.products:
			if not product.has("crop_id"): continue
			var duration: int = _farm.grow_days(product.crop_id)
			if quickest.is_empty() or duration < days:
				days = duration
				quickest = _farm.crop_name(product.crop_id)
		return "想早点看见花？试试%s，照你现在的种法，浇足 %d 天就能开。" % [quickest, days] if not quickest.is_empty() else ""
	if shop.get("kind") == "general":
		for request in _residents.list_requests():
			if request.runtime.status != "open" or request.can_fulfill or not _residents.has_talked(request.npc_id): continue
			for product in shop.products:
				if not request.costs.has(product.item): continue
				var amount := int(request.costs[product.item]) - int(_bag.count(product.item))
				if amount > 0: return "我帮你对过货单了。给%s的%s还差 %d 份，店里有，不急着买。" % [Catalog.snapshot_npc(request.npc_id).display_name, product.label, amount]
		var left: int = _bag.capacity() - _bag.slots_used()
		return "你包里还有 %d 个空格。要给人捎东西，留一格在手边。" % left if left > 0 else "你包里的格子都占了。能叠的还能叠，添新东西前可得先腾一格。"
	return ""

func _labels(cost: Dictionary) -> Dictionary:
	var result := {}
	for item in cost: result[item] = Items.label(item)
	return result

func _items(amounts: Dictionary) -> String:
	var parts := PackedStringArray()
	for item in amounts: parts.append("%s ×%d" % [Items.label(item), amounts[item]])
	return "、".join(parts)

func _crop_advice() -> Dictionary:
	var dry := 0
	var ready := 0
	var empty := 0
	for row in _farm.plot_specs():
		if not Scope.zone_enabled(row.zone) or _farm.access_reason(row.id) != "": continue
		if _farm.is_dry(row.id): dry += 1
		elif _farm.phase(row.id) == "ready": ready += 1
		elif _farm.is_empty(row.id): empty += 1
	var advice := "浇过的就让它睡一觉，明早再看。"
	if dry > 0: advice = "先给那 %d 格干土浇水，水壶还剩 %d 份。" % [dry, _farm.watering_can]
	elif empty > 0: advice = "还空着 %d 格。先挑一包手边有的种子吧。" % empty
	if ready > 0: advice = "有 %d 格可以收啦！记得给背包留点位置。" % ready + (advice if dry > 0 else "")
	var crops := []
	for id in _farm.available_crops():
		var crop: Dictionary = _farm.crop_def(id)
		crops.append({"display_name":"%s种子 ×%d" % [crop.name, _bag.count(crop.seed)],
			"growth_text":"%d 个浇水日" % _farm.grow_days(id), "status_text":"首收 " + _items(_farm.yield_of(id))})
	return {"crops":crops, "description":advice, "flower_vendor":not Catalog.provider_of("shop_flower").is_empty()}

func _quote_home() -> Dictionary:
	var level: int = _construction.site_level(HOME)
	var working: bool = _construction.is_building(HOME)
	var maxed: bool = _construction.site_maxed(HOME)
	var cost: Dictionary = {} if working or maxed else _construction.site_next_cost(HOME).duplicate()
	var reason := ""
	if maxed: reason = "一楼三房已建成。Lv.4 二楼与外观、Lv.5 海底房间尚未开放。"
	elif not working: reason = _construction.construction_missing_text(cost)
	var description := "比方说，你拎着壶，我递你一碗汤。好，现在掏钥匙。……瞧，门边得空出一张凳子的位置。我把主卧往后扩，家具不用动。" if level == 1 else "再接出阅读室和手作间，两扇门从主卧进去。"
	return {"description":"一楼三间房都做好了。还想搭个水上平台的话，翻翻手册。" if maxed else description,
		"home_level":level, "coins":_bag.count("coins"), "cost":cost, "item_labels":_labels(cost),
		"seconds":_construction.site_build_seconds(HOME), "next_room_depth":_depth.call(level + 1) if _depth.is_valid() and not maxed else 0.0,
		"working":working, "seconds_left":_construction.site_work_left(HOME),
		"can_execute":_depth.is_valid() and not working and not maxed and reason.is_empty(),
		"reason":reason if _depth.is_valid() else "木屋室内暂不可扩建。"}

func commission_salvage() -> Dictionary:
	var result: Dictionary = _salvage.commit_salvage_result(_clock.call(), _salvage.standard_haul())
	if result.ok: result.message = "打捞整理完成 · " + _items(result.added)
	return result

func is_busy() -> bool:
	return _selling

func _buyer_quote(id: String) -> Dictionary:
	var item := Items.get_item(id)
	var price := Items.sell_price(id) if item.condition in ["intact", "repaired"] else 0
	return {"item_id":id, "label":item.label, "count":_bag.count(id), "price":price,
		"can_execute":price > 0, "inspect":"" if price > 0 else item.repair.inspect}

func _sell_one(id: String, panel: Dictionary) -> Dictionary:
	if panel.get("offer_list") != "buyer" or not panel.get("confirming", false) or not panel.get("submitted", false) \
			or panel.get("sell_id") != id or not Items.is_keepsake(id) or _bag.count(id) < 1:
		return {"ok":false, "reason":"请重新选一件随身的收藏品。"}
	var quote := _buyer_quote(id)
	if not quote.can_execute or not panel.get("view", {}).get("buyer", []).has(quote):
		return {"ok":false, "reason":"请让灯伯重新看一下这件收藏品。"}
	# Inventory 同时提交原品相和瓶盖；直到所有成交监听者返回才解锁。
	_selling = true
	var result: Dictionary = _bag.exchange({id:1}, {"coins":quote.price})
	if result.ok:
		result.message = "已卖给灯伯：%s × 1，收到 %d 瓶盖。" % [quote.label, quote.price]
		keepsake_sold.emit(id)
	_selling = false
	return result

func _confirm_vessel(kind: String, command: Dictionary, panel: Dictionary) -> Dictionary:
	var view: Dictionary = panel.get("view", {})
	var selected := str(panel.get("vessel_id", ""))
	if selected.is_empty() or not panel.get("confirming", false) or not panel.get("submitted", false) \
			or (kind != "upgrade_ship" and command.get("vessel_id") != selected):
		return {"ok":false, "reason":"请先选好船，再跟我确认一遍。"}
	if view.get("ship_level") != _ship.ship_level or view.get("active_id") != _ship.active_id:
		return {"ok":false, "reason":"码头的船换了，请重新看一下图纸。"}
	# The service only lists discovered vessels. Recheck the selected quote,
	# including ownership, price and eligibility, before dispatching it.
	for row: Dictionary in _ship.offerings():
		if row.id != selected or row.kind != kind: continue
		if not str(row.reason).is_empty(): return {"ok":false, "reason":row.reason}
		if not view.get("offerings", []).has(row): break
		if kind == "switch_vessel": return _ship.switch_vessel(selected)
		if kind == "build_vessel": return _ship.build_vessel(selected)
		if view.get("cost") != row.cost: break
		var upgraded: Dictionary = _ship.upgrade_ship()
		if upgraded.ok: upgraded.message = "%s下水了！旧船也给你留好了。" % row.title
		return upgraded
	return {"ok":false, "reason":"这张报价单已经变了，咱们重新核对一下。"}

func execute(action: String, command: Dictionary, panel: Dictionary, navigate: Callable) -> Dictionary:
	if _selling: return {"ok":false, "reason":"灯伯还在清点瓶盖。"}
	var id := str(command.get("id", ""))
	var npc := str(command.get("npc_id", ""))
	if not panel.get("open", false) or not panel.get("busy", false) or panel.get("npc_id") != npc or panel.get("action_id") != action \
		or npc.is_empty() or Catalog.provider_of(action) != npc or id not in COMMANDS.get(action, []):
		return {"ok":false, "reason":"请从这位邻居的服务页重新选择。"}
	match id:
		"upgrade_ship", "build_vessel", "switch_vessel":
			return _confirm_vessel(id, command, panel)
		"do_salvage": return commission_salvage()
		"repair_confirm":
			var selected := str(command.get("item_id", ""))
			if _repairs == null or not _residents.has_talked(npc) or selected.is_empty() \
					or not panel.get("confirming", false) or not panel.get("submitted", false) \
					or panel.get("repair_id") != selected:
				return {"ok":false, "reason":"请让阿海再看看这件旧物。"}
			return _repairs.commit(selected)
		"upgrade_home":
			var level := int(command.get("expected_level", 0))
			if not _depth.is_valid() or level < 1 or panel.view.get("home_level") != level: return {"ok":false, "reason":"请重新查看扩建报价。"}
			var order: Dictionary = _construction.begin_site_upgrade(HOME, level)
			if order.ok: order.message = "料收齐了，我这就开工。完工后回木屋看看。"
			return order
		"sell_confirm": return _sell_one(str(command.get("item_id", "")), panel)
		"replay_event":
			var event := Catalog.get_event(str(command.get("event_id", "")))
			if event.is_empty() or command.get("event_npc_id") != event.npc_ids[0] or not _residents.has_record(event.id):
				return {"ok":false, "reason":"这段故事尚未收录。"}
	return navigate.call(id, command)
