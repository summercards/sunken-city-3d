extends RefCounted
## Independent, optional v4 owner. Fresh profiles opt in only inside the initial
## save transaction. No inferred grants from inventory counts or legacy saves.
const GIFTS := {
	"water": {"items":{"flower_seed_blue":1}, "text":"种袋夹层里，藏着一包蓝星花种子。"},
	"drift": {"items":{"wood":2}, "text":"解开绳结，又抖出两块木板！"},
	"sale": {"items":{"tomato_seed":1}, "text":"第一笔收入！收货员还捎来一包番茄种子。"}
}
const EVENTS := ["plant", "water", "board", "drift", "catch", "surface", "harvest", "sale", "barista"]
var _data := empty()
var _granting := false

static func empty() -> Dictionary:
	return {"version":1, "stage":"inactive", "events":{}, "received":{}}

static func schema() -> Dictionary:
	var flags := {"type":"object", "values":{"type":"bool", "enum":[true]}}
	return {"type":"object", "fields":{
		"version":{"type":"integer","min":1,"max":1},
		"stage":{"type":"string","enum":["inactive","story","life"]},
		"events":flags, "received":flags}, "required":["version","stage","events","received"]}

static func validate(data: Dictionary) -> String:
	var error := preload("res://src/core/record_contract.gd").check(data,schema(),"first_days")
	if not error.is_empty(): return error
	if data.size() != 4: return "首程字段不匹配"
	if data.stage != "life" and (not data.events.is_empty() or not data.received.is_empty()): return "尚未开始生活"
	for key in data.events:
		if key not in EVENTS: return "未知首程事件"
	for key in data.received:
		if not GIFTS.has(key) or not data.events.has(key): return "首程补给与事件不符"
	return ""

func to_dict() -> Dictionary: return _data.duplicate(true)
func from_dict(data: Dictionary) -> void: _data = data.duplicate(true)
func story_pending() -> bool: return _data.stage == "story"
func active() -> bool: return _data.stage == "life"
func busy() -> bool: return _granting
func seen(id: String) -> bool: return _data.events.has(id)

func commit_traveler(save: Callable) -> Dictionary:
	var before := _data
	_data = empty()
	_data.stage = "story"
	var result: Dictionary = save.call()
	if not result.get("ok",false): _data = before
	return result

func begin_life() -> void:
	if story_pending(): _data.stage = "life"

func mark(id: String) -> void:
	if active() and id in EVENTS: _data.events[id] = true

func landed_fish(result: Dictionary) -> void:
	if result.get("reason") == "caught" and not str(result.get("caught","")).is_empty() and int(result.get("amount",0)) > 0:
		mark("catch")

func collected(_kind: String, _label: String, reward: Dictionary) -> void:
	if int(reward.get("wood",0)) > 0: mark("drift")

func settled(receipt: Dictionary) -> void:
	if int(receipt.get("income",0)) > 0: mark("sale")

func pending() -> bool:
	for id in GIFTS:
		if seen(id) and not _data.received.has(id): return true
	return false

## Run outside the original business signal. A full bag leaves the event
## claimable, including through save/reload; do not block other stackable gifts.
func deliver(add_all: Callable) -> String:
	if _granting or not active(): return ""
	for id in GIFTS:
		if not seen(id) or _data.received.has(id): continue
		_granting = true
		var success: bool = add_all.call(GIFTS[id].items.duplicate())
		if success: _data.received[id] = true
		_granting = false
		if success: return GIFTS[id].text
	return ""

## One thought at a time. These are invitations, not gates or a task queue.
func suggestion(view: Dictionary) -> String:
	if not active(): return ""
	if pending(): return "行囊装满了。腾个位置，补给还给你留着。"
	if view.day > 4 or (seen("sale") and seen("harvest") and seen("surface")): return ""
	if view.inside:
		if view.hour < 12:
			if view.hour < 7 and view.lettuce_ready and not seen("sale"): return "生菜熟了！按 X 出门，七点前装箱，今天就能收到瓶盖。"
			return "早啊。按 X 出门，去看看屋前的菜箱吧。" if view.dry else "按 X 出门，开始今天的生活。"
		return "困了就去床边睡一觉。明早六点见。"
	if view.hour >= 21: return "天晚了。回屋找床，或等十一点自动休息。"
	if view.afloat:
		if not seen("drift") and not view.ladder: return "靠近漂流木停船，按 E 收取。按 Alt 也能钓鱼或潜水。"
		if not seen("surface") and not seen("catch"): return "停船按 Alt 选「潜水」，或到鱼影旁试试「钓鱼」。"
		if not seen("catch"): return "在鱼影旁停船，按 Alt 选「钓鱼」。回到泊位按 E 上岸。"
		if not seen("surface"): return "好奇水下有什么？停船后按 Alt，选「潜水」。"
		return ""
	if view.cargo and not seen("sale"): return "货已装箱。早上七点收货，之前都能取回。"
	if seen("harvest") and view.lettuce >= 2 and not seen("sale"):
		return "一棵放进出货箱，一棵留着做生菜卷。给自己干活，倒也不赖。"
	if view.shippable and not seen("sale"): return "想赚瓶盖？把收获放进出货箱，早上七点结账。"
	if not view.home: return ""
	if view.ready: return "熟啦！走到菜箱旁收获，留一份给自己吧。"
	if view.dry: return "海水可不行。再靠近菜箱，选「浇水」。"
	if view.can_fix: return "木板够了！可以修好阳光房的梯子，上楼看海。"
	if not seen("plant") and view.seeds: return "用 WASD 或方向键走到屋前菜箱，按 E 选种。"
	if not view.ladder and not seen("drift"): return "修梯子还差 %d 块木板。到船边按 E，去捞漂流木吧。" % view.missing
	if not seen("surface"): return "梦里的农场……不会就在脚下吧？上船后按 Alt 选「潜水」。"
	if not view.ladder: return "再找 %d 块木板，就能修梯子去露台了。" % view.missing
	if not seen("harvest") and view.growing: return "今天浇过水了。睡一觉，明早再来看。"
	return ""
