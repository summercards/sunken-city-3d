extends RefCounted
## 第一卷手记。只保存无法从库存、船票和施工现场反推的经历，不发奖励、不替换玩家目标。
const Items = preload("res://src/inventory/item_db.gd")
const Catalog = preload("res://src/npc/npc_catalog.gd")
const PUBLIC = preload("res://src/keepsakes/keepsake_repair_service.gd").PUBLIC
const LETTERS := {
	"light":["一盏矮灯", "到了就敲门，钥匙孔在亮的地方。", "我从水上看见了。你家那盏，比别人的都低一点。", "glass"],
	"stool":["一张矮凳", "东西先放下。两只手都空了再进来。", "那我就敢端两碗去了。以前总要分两趟。", "wood"],
	"lettuce":["一片皱生菜", "最嫩的那片给你。第二嫩的我先吃了。", "我看了两遍。你还特意把第二片画大了。", "vegetable"]}
var _data := empty()

static func empty() -> Dictionary:
	return {"version":1, "landed":"", "repaired":{}, "practice":false,
		"keepsake":"", "destination":"", "recipient":"", "place":"", "letter":"", "heard":false,
		"legacy_ticket":false, "legacy_cafe":false}

static func schema() -> Dictionary:
	var fields := {"version":{"type":"integer", "min":1, "max":1},
		"repaired":{"type":"object", "values":{"type":"bool", "enum":[true]}}}
	for key in empty():
		if not fields.has(key): fields[key] = {"type":"bool" if empty()[key] is bool else "string"}
	return {"type":"object", "fields":fields, "required":fields.keys()}

static func validate(data: Dictionary) -> String:
	var error := preload("res://src/core/record_contract.gd").check(data, schema(), "ninth_picture")
	if not error.is_empty(): return error
	if data.size() != empty().size(): return "手记有未知字段"
	if data.landed != "" and not Items.is_keepsake(data.landed): return "未知的返航旧物"
	for id in data.repaired:
		if not id is String or not Items.is_keepsake(id) or Items.get_item(id).condition != "repaired": return "无效的修理记录"
	if data.place not in ["", "home", "deck"]: return "未知的待客位置"
	if data.destination not in ["", "keep", "display", "sale", "gift"]: return "未知的旧物去向"
	if data.destination == "":
		if data.keepsake != "": return "旧物去向缺失"
	elif not data.repaired.has(data.keepsake):
		if data.destination not in ["sale", "display"] or not Items.is_keepsake(data.keepsake) or Items.get_item(data.keepsake).condition != "intact": return "去向缺少对应实物"
	if data.destination == "gift":
		if not Catalog.ids().has(data.recipient): return "收件人无效"
	elif data.recipient != "": return "没有送出的旧物不能有收件人"
	if data.letter != "":
		if not LETTERS.has(data.letter) or data.place == "" or (data.destination == "" and not data.practice): return "回信缺少经历"
	elif data.heard: return "未写信不能有回音"
	return ""

## 整档其余模块通过各自校验后，再核对不能逆转的事实。
static func check_history(data: Dictionary, save: Dictionary) -> String:
	var days: Dictionary = save.get("first_days", {})
	var active: bool = days.get("stage", "inactive") == "life"
	if days.get("stage", "inactive") != "inactive" and (data.legacy_ticket or data.legacy_cafe): return "首程与旧船票重复"
	if data.place == "home" and save.economy.site_levels.get("home_cabin", 1) < 2: return "回家记录早于扩建"
	if data.place == "deck" and save.economy.get("sunroom", {}).get("stage", "ruined") == "ruined": return "上楼记录早于修梯"
	var npc: Dictionary = save.get("npc", {})
	if data.destination == "gift" and not npc.get("gift_memories", {}).get(data.recipient, {}).has(data.keepsake): return "没有对应的收礼回忆"
	if data.letter != "":
		if not (active and days.events.has("barista")) and not (data.legacy_ticket and data.legacy_cafe): return "回信缺少咖啡屋问候"
		for id in Catalog.ids():
			if npc.get("graph", {}).get("last_talk_day", {}).get(id, -1) < 1: return "回信缺少邻居问候"
	return ""

func to_dict() -> Dictionary: return _data.duplicate(true)
func from_dict(data: Dictionary) -> void: _data = data.duplicate(true)
func practice_done() -> bool: return _data.practice
func legacy_ticket() -> bool: return _data.legacy_ticket
func legacy_cafe() -> bool: return _data.legacy_cafe

func landed(rows: Array) -> void:
	if _data.landed != "": return
	for row in rows:
		if row.count > 0 and Items.is_keepsake(row.id):
			_data.landed = row.id
			return

func repaired(id: String) -> void:
	if id == PUBLIC: _data.practice = true
	elif Items.is_keepsake(id) and Items.get_item(id).condition == "repaired": _data.repaired[id] = true

func _remember(id: String, destination: String, recipient := "") -> bool:
	if not _data.repaired.has(id) or _data.destination != "": return false
	_data.keepsake = id
	_data.destination = destination
	_data.recipient = recipient
	return true

func _own_choice(id: String, destination: String) -> void:
	if _data.destination != "" or not Items.is_keepsake(id): return
	if Items.get_item(id).condition == "intact":
		_data.keepsake = id
		_data.destination = destination
	else: _remember(id, destination)

func sold(id: String) -> void: _own_choice(id, "sale")
func placed(id: String) -> void: _own_choice(id, "display")
func given(recipient: String, id: String) -> void: _remember(id, "gift", recipient)
func settled(receipt: Dictionary) -> void:
	if receipt.income <= 0: return
	for id in receipt.items:
		if receipt.items[id] > 0 and _remember(id, "sale"): return

func visited_home(level: int) -> void:
	if level >= 2 and _data.place == "": _data.place = "home"

func visited_deck() -> void:
	if _data.place == "": _data.place = "deck"

func cafe_line() -> String:
	return LETTERS[_data.letter][2] if _data.letter != "" and not _data.heard else ""

func coffee_finished(active: bool) -> void:
	if not active: _data.legacy_cafe = true
	if _data.letter != "": _data.heard = true

func _ready_to_write(ticket: Dictionary) -> bool:
	return ticket.active and ticket.count == ticket.rows.size() and _data.place != "" \
		and (_data.practice or _data.destination != "") and _data.letter == ""

func act(command: String, ticket: Dictionary, inside: bool, bag: Inventory) -> bool:
	if command == "open" and not ticket.active and not _data.legacy_ticket:
		_data.legacy_ticket = true
		return true
	if command.begins_with("keep:"):
		var id := command.trim_prefix("keep:")
		return bag.count(id) > 0 and _remember(id, "keep")
	if command.begins_with("write:") and inside and _ready_to_write(ticket):
		var letter := command.trim_prefix("write:")
		if not LETTERS.has(letter): return false
		_data.letter = letter
		return true
	return false

func _destination_note() -> String:
	var name := Items.definition_label(Items.get_item(_data.keepsake).base_id) if _data.keepsake != "" else ""
	match _data.destination:
		"keep": return name + "，我先留着。以后再决定。"
		"display": return name + "曾摆在家里。进门就能看见。"
		"sale": return name + "换成了瓶盖。"
		"gift": return "%s交给了%s。" % [name, Catalog.snapshot_npc(_data.recipient).display_name]
	return "公用壶留在整理台，给上岸的人烧水。" if _data.practice else ""

func note(ticket: Dictionary, inside: bool, bag: Inventory, construction, sold: bool) -> Dictionary:
	var page := {"subtitle":"壶里有一片海", "body":"潜下去看看旧城。带回一件旧物，去顶层牧场找阿海。舍不得拆自己的，也能帮他修公用壶。",
		"facts":["阿海 · 打捞与修理", "打捞能分到木板和零件。"], "action":"visit:npc_ji_chen", "button":"指路 · 阿海", "letters":{}}
	if not ticket.active:
		page.merge({"subtitle":"一张旧船票", "body":"要翻开外婆留下的船票吗？以前问候过的邻居、修过的旧物和扩过的屋子都作数。", "facts":["不重做首程，不补领物资。"], "action":"story:open", "button":"翻开旧船票"}, true)
		return page
	if _data.letter != "":
		var letter: Array = LETTERS[_data.letter]
		page.merge({"subtitle":letter[0], "body":"“%s”\n\n今天换我等。晚一点也行。" % letter[1], "facts":["阿汐：“%s”" % letter[2] if _data.heard else "下次去咖啡屋，坐下和阿汐说说话。"], "action":"", "button":""}, true)
		return page
	if _data.landed != "":
		page.subtitle = "烧开了也不响" if _data.landed.begins_with("keepsake_tea_kettle") else "晾一晾海风"
		page.body = "头一回带上来的是%s。阿海说，坏了的东西别急着扔，先拿到打捞台给他看看。" % Items.label(_data.landed)
	if _data.landed != "" and Items.get_item(_data.landed).condition == "intact":
		page.body = "头一回带上来的是%s。灯伯在顶层牧场收旧物。也能带回卧室，给它找个位置。" % Items.label(_data.landed)
		page.facts = ["按 L 读来信", "卧室里按 I 装饰"]
		page.action = "visit:npc_bai_shi"
		page.button = "指路 · 灯伯"
	if not _data.repaired.is_empty() and _data.destination == "" and not _data.practice:
		page.subtitle = "修好以后"
		page.body = "修好的旧物，可以摆在卧室、送给邻居、卖给灯伯，或装箱等七点收货。想留着，就记在这里。"
		page.facts = ["装箱不算卖出。", "也能找阿海修公用壶。"]
		for id in bag.ordered_ids():
			if _data.repaired.has(id) and bag.count(id) > 0:
				page.facts = [Items.label(id), "记下自留，不会锁住它。"]
				page.action = "story:keep:" + id
				page.button = "我先留着"
				break
	var memory := _destination_note()
	if memory == "": return page
	page.subtitle = "门口别摆满"
	page.body = memory + "\n木头叔说，门边留张凳子，客人就能腾出手来掏钥匙。"
	page.action = "visit:npc_nan_zhi"
	page.button = "指路 · 木头叔"
	if _data.place == "":
		if construction.site_level("home_cabin") >= 2 or construction.is_building("home_cabin"):
			page.facts = ["主卧扩好后，回家看看。", "也可以亲自爬上阳光房露台。"]
		else:
			var cost: Dictionary = construction.site_next_cost("home_cabin")
			page.facts = ["扩主卧 · %d / %d 瓶盖" % [bag.count("coins"), cost.coins], "已有出货收入。" if sold else "鱼和旧物能出货。", "不扩屋也能修梯上露台。"]
		return page
	page.body = memory + ("\n木头叔留了张纸：铅笔找着了。在耳朵上。门边那块，我没替你摆。" if _data.place == "home" else "\n露台上，连末班船拐弯的地方都看得见。")
	page.facts = ["船票上的笔迹 · %d / %d" % [ticket.count, ticket.rows.size()], ticket.suggestion]
	page.action = "category:ticket"
	page.button = "翻看邻居的笔迹"
	if _ready_to_write(ticket):
		page.subtitle = "背面还空着"
		page.facts = ["船票夹着的那张纸，背面还空着。" if inside else "回到家，翻开笔记写封回信。"]
		page.action = "category:letters" if inside else ""
		page.button = "给晚归的人留一句话"
		if inside: page.letters = LETTERS.duplicate(true)
	return page
