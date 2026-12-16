extends RefCounted
## The receiver keeps delivery history, not a second inventory, clock, or quest cursor.
const Items = preload("res://src/inventory/item_db.gd")
const Dive = preload("res://src/diving/dive_session.gd")
const COSTS := {2:{"coins":16,"parts":1}, 3:{"coins":32,"parts":2}}
const LETTERS := {
	"garden":["豆豆", "船票上的菜", "屋前的菜箱还空着吗？走近按 E，选生菜，再浇水。浇足三天，第四天早上就能摘。别笑我多嘴，你外婆第一回也忘了浇水。"],
	"hello":["豆豆", "桥上那双泥手", "我在霓虹花园的菜园桥上。手上全是泥，没法给你挥手。划到桥下停稳，按 H 喊我就好。\n\n按 N 看「邻居」，也能先去别家串门。"],
	"order":["阿汐", "委托 · 少一份生菜", "末班船临时多了位客人。我还差一份生菜卷。摘下来的蔬菜留我一份好吗？这封信能叫跑船的来取，屋前出货箱旁也能交。\n\n不赶时间。另一份，留给你自己。"],
	"thanks":["阿汐", "卷得有点歪", "客人吃完，又要了一个。幸好你那棵生菜叶子够大。\n\n捎来的零件是阿海给的，说给你那套潜水装备留着。"],
	"soil":["豆豆", "屋顶下的黑泥", "花盆都冲走了，泥倒在箱底攒了好多年。家园下潜按 C 找「屋顶营养箱」，约 52 米。靠近按 G 开箱、取瓶，再按 G 采泥。一天只够一份。\n\n带回来，趁新苗还没长，给它施上。"],
	"mud":["豆豆", "趁苗还小", "这泥可比买来的土金贵。新播种的格子旁按 E，选「施营养泥」，一份能省一个浇水日。别忘了浇水！已经长过一晚的苗，就留给下一茬吧。"],
	"gear":["阿海", "船座底下那套", "镜带我换过了，先用初级的。上船停稳，按 Alt 选潜水。升级用随身零件，顶层牧场找我打捞就有。\n\n外海 E1–H3 浅水有鲨鱼。百米以下留神梭鱼，看到预警就往侧面游。"],
	"find":["灯伯", "收旧物，带故事的也收", "我在顶层牧场屋顶，和阿海同一层。跟我打声招呼，进「灯火与档案」找「收购收藏品」。完好和修好的，当面点清瓶盖。\n\n只想问价也成，不卖我不留。"],
	"repair":["灯伯", "先别扔", "老旧、破损的，我不压价收。拿到同层阿海的整理台，选「打捞与修理」再看「修理旧物」。他会告诉你缺什么，零件带在身上。修好再来，照完好价算。"],
	"display":["灯伯", "柜上还有一块空地方", "瓶盖收好。下次捞着喜欢的，带回卧室按 I，选「装饰」，地上、空柜面都能试摆。\n\n有些东西，早上睁眼就能看见，比卖给我划算。"],
	"room":["木头叔", "门口留条路", "摆不下就来隧道街一楼找我，西翼上岸就到。先看扩屋报价，不用急着付钱。\n\n我替你量屋子，哪一件摆哪儿，得你自己拿主意。"],
	"search":["灯伯", "捡东西别只盯着街面", "家园旧城的屋顶也留着东西。看见闪光，游近等提示，按 G 收进电包。留足回程的气。要是缺氧，带上来的东西可就少了。"]}

var _data := empty()
var _busy := false
var _day: Callable
var _house: Callable
var _bag: Inventory

static func empty() -> Dictionary:
	return {"version":1, "sent":{}, "sequence":[], "read":{}, "level":0, "delivered":false, "sale":"", "placed":false}

static func schema() -> Dictionary:
	var fields := {"version":{"type":"integer","min":1,"max":1},
		"sequence":{"type":"array","items":{"type":"string"},"max":LETTERS.size()},
		"sent":{"type":"object","values":{"type":"integer","min":1}},
		"read":{"type":"object","values":{"type":"bool","enum":[true]}},
		"level":{"type":"integer","min":0,"max":3}, "delivered":{"type":"bool"},
		"sale":{"type":"string"}, "placed":{"type":"bool"}}
	return {"type":"object","fields":fields,"required":fields.keys()}

static func validate(data: Dictionary) -> String:
	var error := preload("res://src/core/record_contract.gd").check(data, schema(), "tide_post")
	if error != "": return error
	if data.size() != empty().size(): return "收件箱字段不符"
	if data.sequence.size() != data.sent.size(): return "投递顺序缺失"
	for id in data.sent:
		if data.sequence.count(id) != 1: return "投递顺序重复"
		if not LETTERS.has(id): return "未知来信"
	for id in data.read:
		if not data.sent.has(id): return "尚未投递"
	if (data.level > 0) != data.sent.has("gear"): return "装备记录不符"
	if data.delivered != data.sent.has("thanks") or (data.delivered and not data.sent.has("order")): return "首单记录不符"
	if data.sale != "" and not Items.is_keepsake(data.sale): return "成交品相无效"
	if (data.sale != "") != data.sent.has("display"): return "收购记录不符"
	return ""

func configure(bag: Inventory, day: Callable, house: Callable) -> void:
	_bag = bag
	_day = day
	_house = house

func to_dict() -> Dictionary: return _data.duplicate(true)
func from_dict(data: Dictionary) -> void:
	_data = data.duplicate(true)
	_data.version = int(data.version)
	_data.level = int(data.level)
	for id in data.sent: _data.sent[id] = int(data.sent[id])
func is_busy() -> bool: return _busy
func level() -> int: return maxi(1, int(_data.level))
func has_mail(id: String) -> bool: return _data.sent.has(id)
func unread() -> int: return _data.sent.size() - _data.read.size()
func order_available() -> bool: return not _data.delivered and _bag.count("vegetable") > 0

func _send(id: String) -> void:
	if has_mail(id): return
	_data.sent[id] = int(_day.call())
	_data.sequence.append(id)

func equip() -> void:
	if _data.level > 0: return
	_data.level = 1
	_send("gear")

func greeted(_id: String) -> void:
	_send("order")

func harvested(_plot: String, rewards: Dictionary) -> void:
	if rewards.get("vegetable", 0) > 0: _send("order")
	if not has_mail("mud"): _send("soil")
	equip()

func planted(_plot: String, _crop: String) -> void:
	if not has_mail("order"): _send("hello")

## Only missing leads age into reminders. Never use the act of reading as a prerequisite.
func reminders(started: bool, planted_already: bool, known: bool, harvested_already: bool) -> void:
	var day := int(_day.call())
	if known or _bag.count("vegetable") > 0: _send("order")
	if _data.sale != "" and day > _data.sent.display: _room_hint()
	if not started: return
	if day >= 2 and not planted_already and not harvested_already: _send("garden")
	if planted_already and not known: planted("", "")
	if day >= 3 and not has_mail("order"): _send("order")
	if harvested_already or day >= 5:
		if not has_mail("mud"): _send("soil")
		equip()
	if day >= 6 and not has_mail("find") and not _data.placed and _data.sale == "": _send("search")

func landed(entries: Array) -> void:
	equip()
	for row in entries:
		if row.count < 1: continue
		if row.id == "nutrient_mud": _send("mud")
		if not Items.is_keepsake(row.id): continue
		if _data.sale == "": _send("find")
		if Items.get_item(row.id).condition in ["worn","broken"]: _send("repair")

func _room_hint() -> void:
	if int(_house.call()) == 1: _send("room")

func placed(_id: String) -> void:
	_data.placed = true
	_room_hint()

func settled(receipt: Dictionary) -> void:
	if receipt.income <= 0: return
	for id in receipt.items:
		if receipt.items[id] > 0 and Items.is_keepsake(id): sold(id)

func sold(id: String) -> void:
	if _data.sale != "" or not Items.is_keepsake(id): return
	_data.sale = id
	_send("display")

func rows() -> Array:
	var result := []
	for id in _data.sequence:
		var text: Array = LETTERS[id]
		var row := {"id":id,"sender":text[0],"title":text[1],"body":text[2],"day":int(_data.sent[id]),
			"unread":not _data.read.has(id),"action":"","button":""}
		match id:
			"order":
				if _data.delivered: row.title = "已交付 · 一份生菜"
				else:
					row.body += "\n蔬菜 %d / 1　报酬：12 瓶盖、零件 ×1" % _bag.count("vegetable")
					if order_available():
						row.action = "deliver"
						row.button = "交给阿汐 · 蔬菜 ×1"
			"gear":
				var kit := Dive.gear_profile(level())
				row.title = ["", "初级潜水装备", "加固潜水装备", "深潜装备"][level()]
				row.body += "\n当前 %d 米 · 耗氧 %d%%" % [kit.max_depth, roundi(kit.drain_factor*100)]
				if level() < 3:
					var target := level() + 1
					var next := Dive.gear_profile(target)
					var cost: Dictionary = COSTS[target]
					row.body += " → %d 米 · %d%%" % [next.max_depth,roundi(next.drain_factor*100)]
					row.confirm = "升级需要：%d 瓶盖、零件 ×%d" % [cost.coins, cost.parts]
					row.body += "\n" + row.confirm
					row.button = "升级到 %d 级" % target
					if _bag.has_all(cost): row.action = "upgrade:%d" % target
					else: row.body += "\n还缺：" + _missing(cost)
			"display":
				row.body = Items.label(_data.sale) + " · 已成交\n" + row.body
				if int(_house.call()) == 1: row.body += "\n嫌挤，去隧道街一楼找木头叔扩屋。"
		result.push_front(row)
	return result

func _missing(cost: Dictionary) -> String:
	var bits := PackedStringArray()
	for id in _bag.missing(cost): bits.append("%s ×%d" % [Items.label(id),cost[id]-_bag.count(id)])
	return "、".join(bits)

func act(command: String) -> Dictionary:
	if _busy: return {"ok":false,"reason":"正在交接"}
	if command.begins_with("read:"):
		var id := command.trim_prefix("read:")
		if not has_mail(id): return {"ok":false,"reason":"还没有这封信"}
		_data.read[id] = true
		return {"ok":true}
	var delivery := command == "deliver"
	var target := level() + 1
	if delivery:
		if not order_available(): return {"ok":false,"reason":"已交付或随身缺少蔬菜"}
	elif not has_mail("gear") or target > 3 or command != "upgrade:%d" % target:
		return {"ok":false,"reason":"请重新查看装备"}
	_busy = true
	var payment := _bag.exchange({"vegetable":1}, {"coins":12,"parts":1}) if delivery else _bag.exchange(COSTS[target], {})
	if payment.ok:
		if delivery:
			_send("order")
			_data.delivered = true
			_send("thanks")
			if not has_mail("mud"): _send("soil")
			equip()
		else: _data.level = target
	_busy = false
	return payment
