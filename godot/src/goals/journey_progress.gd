extends RefCounted
## 新手旅程的功能解锁进度（SEA-QUEST-R09 主线随行解锁）。
## 只拥有「哪些功能已解锁」这一份状态；各功能自身规则、库存、时间与场景不在这里。
## 默认（未经过新旅程建档的 Main 实例、旧档迁移、直接建档的既有玩家）按全部已解锁处理；
## 只有新旅程建档成功时才由装配层调用 begin_new_journey() 进入逐步解锁。
signal changed
signal unlocked(ids: Array)
signal task_completed(feature: String)
signal garden_letter(id: String)
const MILESTONES := ["water","harvest","flower","sale","bed","plan_salt","plan_attic","roof"]
const GROUND := ["platform_5x5","planter","planter_small","deck","raft_4x4","raft_2x4"]
const TOOLS := ["railing_5m","railing","water_barrel","storage_crate","oil_lamp","flower_pot"]
const FURNISHINGS := ["cottage_bed","cottage_sofa","cottage_kitchen","cottage_lantern","cottage_solar","cottage_purifier","cottage_paint","lamp_post","windmill","flag","table","stool","wind_chime"]
const WALLS := ["post_5m","beam_5m","wall_5m","window_wall_5m","door_frame_5m","stairs_5m",
	"roof_slope_5x5","roof_flat_5x5","post","beam","wall","window_wall","door_frame","stairs",
	"upper_floor","roof_slope","roof_flat"]

const FEATURES := {
	"fishing": {"label": "钓鱼", "hint": "和船老大打招呼后解锁（霓虹花园左楼旁停稳按 J）"},
	"diving": {"label": "潜水", "hint": "第一次收成后听阿海寄来的装备信，或去顶层牧场找阿海解锁"},
	"craft": {"label": "自建建造", "hint": "和木头叔打招呼后解锁（隧道街一楼）"},
	"storage": {"label": "保管仓库", "hint": "和豆豆打招呼后解锁（霓虹花园菜园桥下按 H）"},
	"ranch": {"label": "顶层牧场", "hint": "到顶层牧场认识小满，或认识木头叔后读她的信"},
	"room_decorate": {"label": "卧室装饰", "hint": "和灯伯打招呼后解锁（顶层牧场）"},
	"coffeehouse": {"label": "海上咖啡屋", "hint": "先和一位邻居聊聊，收到阿汐的来信后解锁"},
	"shop_general": {"label": "综合商店", "hint": "去海上浮店认识阿店后解锁"},
	"shop_flower": {"label": "花店", "hint": "去隧道街二楼认识小花后解锁"},
	"salvage": {"label": "阿海打捞与修理", "hint": "去顶层牧场认识阿海后解锁"},
	"archive": {"label": "灯火与档案", "hint": "去顶层牧场认识灯伯后解锁"},
	"home_expand": {"label": "木屋扩建", "hint": "去隧道街一楼认识木头叔后解锁"},
	"ship_upgrade": {"label": "小船升级", "hint": "和船老大打招呼后解锁（霓虹花园左楼旁停稳按 J）"},
	"fishery": {"label": "浅水养殖", "hint": "认识阿海后解锁"},
}
const NPC_FEATURES := {
	"npc_luo_yan": ["fishing", "ship_upgrade"],
	"npc_mu_he": ["storage"],  # 种子保管人：解锁整理与保管仓库
	"npc_ji_chen": ["diving", "salvage", "fishery"],
	"npc_nan_zhi": ["craft", "home_expand"],
	"npc_bai_shi": ["archive", "room_decorate"],
	"npc_xiaoman": ["ranch"],
	"npc_hua_yi": ["shop_flower"],
	"npc_bao_he": ["shop_general"],
}
## 潮汐通信来信 id → 随信解锁的功能（tide_post.letter_sent）。
const LETTER_FEATURES := {
	"order": ["coffeehouse"],
	"gear": ["diving"],
}
## 每个成长功能解锁后附带的入门小任务（教材式一步指引），完成条件由装配层接入各所有者公开事件。
const TASKS := {
	"fishing": {"title": "第一竿", "guide": "把船停到水里的鱼影旁，按 Alt 选「钓鱼」，钓起一条鱼。"},
	"diving": {"title": "看看海底", "guide": "上船停稳，按 Alt 选「潜水」，下潜后再回到海面。"},
	"craft": {"title": "第一块自建木板", "guide": "木头叔说，先给菜留个向阳的地方。按 K 铺一块平台或添一畦培养土。"},
	"storage": {"title": "腾出背包", "guide": "把背包里的材料存进保管仓库（右上角菜单 → 仓库）。"},
	"ranch": {"title": "让屋顶再长出绿意", "guide": "认识木头叔后，小满每天会补一处屋顶。你也可以亲手帮她修。"},
	"room_decorate": {"title": "摆一件进屋", "guide": "进屋后按 I 打开装饰，把一件收藏品摆到地上或柜面。"},
	"coffeehouse": {"title": "坐下喝一杯", "guide": "去海上咖啡屋坐到吧凳上，和阿汐聊完一次。"},
	"shop_general": {"title": "逛一次综合商店", "guide": "打开右上角菜单 → 商店，或在海上浮店找阿店买一样东西。"},
	"shop_flower": {"title": "挑一枝花", "guide": "去隧道街二楼找小花，在花店买一包花种或一件花礼。"},
	"salvage": {"title": "委托一次打捞", "guide": "去顶层牧场找阿海，选「打捞与修理」，委托一次打捞。"},
	"archive": {"title": "收一件旧物", "guide": "带上收藏品去顶层牧场找灯伯，在「灯火与档案」里出售，或回看一段已收录的故事。"},
	"home_expand": {"title": "扩建主卧", "guide": "攒够材料后去隧道街一楼找木头叔，请他开工扩建木屋。"},
	"ship_upgrade": {"title": "换一条结实点的船", "guide": "攒够瓶盖和材料后去霓虹花园左楼旁找船老大，把船升到二级。"},
	"fishery": {"title": "建一座渔场", "guide": "凑齐木板 100、鱼 50 后，在家园打捞台旁的木牌把补给站建成渔场。"},
}

var _data := legacy()

## 新旅程：全部成长功能尚未解锁，只留基础生活（移动、航行、种植、采集、出货、存档）。
static func fresh() -> Dictionary:
	return {"version": 1, "unlocked": {}, "all_unlocked": false, "tasks": {}, "garden": {}}

## 旧档 / 既有旅程（模块出现前或直接建档的既有玩家）按已解锁处理，避免反锁已有进度。
static func legacy() -> Dictionary:
	return {"version": 1, "unlocked": {}, "all_unlocked": true, "tasks": {}}

static func schema() -> Dictionary:
	var flags := {"type": "object", "values": {"type": "bool", "enum": [true]}}
	return {"type": "object", "fields": {"version": {"type": "integer", "min": 1, "max": 1},
		"unlocked": flags, "all_unlocked": {"type": "bool"}, "tasks": flags, "garden": flags}, "required": ["version", "unlocked", "all_unlocked"]}

static func validate(data: Dictionary) -> String:
	var error := preload("res://src/core/record_contract.gd").check(data, schema(), "progress")
	if error != "": return error
	if data.size() != 3 + int(data.has("tasks")) + int(data.has("garden")): return "解锁进度字段不符"
	var events: Dictionary = data.get("garden",{})
	for key in events:
		if not MILESTONES.has(key): return "菜园经历不明"
	if events.has("plan_salt") and events.has("plan_attic"): return "屋图来历重复"
	if events.has("flower") and not events.has("harvest"): return "种花经历缺少收成"
	if events.has("roof") and not (events.has("bed") and events.has("harvest") and (events.has("plan_salt") or events.has("plan_attic"))):
		return "屋顶缺少菜畦或图纸"
	for id in data.unlocked:
		if not FEATURES.has(id): return "未知功能解锁记录"
	for id in data.get("tasks", {}):
		if not FEATURES.has(id): return "未知小任务记录"
		if not bool(data.unlocked.get(id, false)) and not bool(data.all_unlocked): return "未解锁功能不能有小任务记录"
	return ""

func to_dict() -> Dictionary: return _data.duplicate(true)

func from_dict(data: Dictionary) -> void:
	_data = fresh()
	# Earlier journeys had unrestricted planting and all recipes on greeting.
	if data.has("garden"): _data.garden = data.garden.duplicate()
	else: _data.erase("garden")
	_data.all_unlocked = bool(data.get("all_unlocked", false))
	for id in data.get("unlocked", {}):
		if FEATURES.has(id) and bool(data.unlocked[id]): _data.unlocked[id] = true
	for id in data.get("tasks", {}):
		if FEATURES.has(id) and bool(data.tasks[id]): _data.tasks[id] = true
	changed.emit()

## 新旅程建档成功时由装配层调用：清空全部成长功能，按主线随行解锁。
func begin_new_journey() -> void:
	_data = fresh()
	changed.emit()

func all_unlocked() -> bool: return bool(_data.all_unlocked)
func has_feature(id: String) -> bool: return FEATURES.has(id)
func is_unlocked(id: String) -> bool:
	if id == "" or not FEATURES.has(id): return true
	return bool(_data.all_unlocked) or _data.unlocked.has(id)
func unlocked_count() -> int:
	if bool(_data.all_unlocked): return FEATURES.size()
	return _data.unlocked.size()
func summary() -> Dictionary:
	return {"unlocked": unlocked_count(), "total": FEATURES.size(), "all": bool(_data.all_unlocked)}
func list_features() -> Array:
	var rows: Array = []
	for id in FEATURES:
		rows.append({"id": id, "label": FEATURES[id].label, "unlocked": is_unlocked(id)})
	return rows
## 未解锁时的原因与下一步指引；已解锁返回空串。
func lock_reason(id: String) -> String:
	if is_unlocked(id): return ""
	var row: Dictionary = FEATURES.get(id, {})
	return "尚未解锁 · %s：%s" % [str(row.get("label", id)), str(row.get("hint", "继续跟着主线走"))]

## 当前最靠前、尚未完成的入门小任务；全部解锁（旧档/测试）时不排队列教程。
func active_task() -> Dictionary:
	if bool(_data.all_unlocked): return {}
	for id in FEATURES:
		if not _data.unlocked.has(id) or _data.tasks.has(id): continue
		var row: Dictionary = TASKS.get(id, {})
		return {"feature": id, "label": str(FEATURES[id].get("label", id)),
			"title": str(row.get("title", "")), "guide": str(row.get("guide", "")),
			"done": false}
	return {}

## 列出全部已解锁但未完成的小任务（供小任务卡按顺序显示）。
func pending_tasks() -> Array:
	if bool(_data.all_unlocked): return []
	var rows: Array = []
	for id in FEATURES:
		if not _data.unlocked.has(id) or _data.tasks.has(id): continue
		var row: Dictionary = TASKS.get(id, {})
		rows.append({"feature": id, "label": str(FEATURES[id].get("label", id)),
			"title": str(row.get("title", "")), "guide": str(row.get("guide", ""))})
	return rows

func task_done(feature: String) -> bool:
	return _data.tasks.has(feature)

func task_for(feature: String) -> Dictionary:
	if not FEATURES.has(feature) or not TASKS.has(feature): return {}
	var row: Dictionary = TASKS[feature]
	return {"feature": feature, "label": str(FEATURES[feature].get("label", feature)),
		"title": str(row.get("title", "")), "guide": str(row.get("guide", ""))}

## 各功能完成入门动作后由装配层调用；只认已解锁功能的未完成任务，失败/未解锁忽略。
func complete_task(feature: String) -> bool:
	if bool(_data.all_unlocked): return false
	if not FEATURES.has(feature) or not TASKS.has(feature): return false
	if not _data.unlocked.has(feature) or _data.tasks.has(feature): return false
	_data.tasks[feature] = true
	task_completed.emit(feature)
	changed.emit()
	return true

## 一次提交一组解锁，只发一次通知；返回本次新增的功能 ID。
func grant(ids: Array) -> Array:
	if bool(_data.all_unlocked): return []
	var added: Array = []
	for raw in ids:
		var id := str(raw)
		if not FEATURES.has(id) or _data.unlocked.has(id): continue
		_data.unlocked[id] = true
		added.append(id)
	if added.is_empty(): return []
	changed.emit()
	unlocked.emit(added)
	if added.has("craft") and _data.has("garden"): garden_letter.emit("bedside")
	_teach_crops()
	return added

func unlock_for_npc(npc_id: String) -> Array:
	return grant(NPC_FEATURES.get(npc_id, []))

func unlock_for_letter(letter_id: String) -> Array:
	if letter_id=="thanks" and _remember("sale"): changed.emit()
	return grant(LETTER_FEATURES.get(letter_id, []))

func grant_all() -> void:
	if bool(_data.all_unlocked): return
	_data.all_unlocked = true
	_data.tasks.clear()
	changed.emit()

func unlock_all() -> void: grant_all()

## The journey remembers things the player has done. Removing a planter or
## spending an item cannot make them forget a pattern. No inventory polling.
func _remember(fact: String) -> bool:
	if all_unlocked() or not _data.has("garden") or _data.garden.has(fact): return false
	_data.garden[fact] = true
	return true

func _has(fact: String) -> bool:
	return _data.get("garden",{}).has(fact)

func tended(_plot := "") -> void:
	if _remember("water"): changed.emit()

func gathered(_plot: String, items: Dictionary) -> void:
	var flowers := false
	for key in ["flower_blue","flower_sun","flower_coral"]:
		if items.get(key,0)>0: flowers = true
	if not flowers and items.get("vegetable",0)<=0 and items.get("tomato",0)<=0 and items.get("pumpkin",0)<=0: return
	var first := _remember("harvest")
	var bloom := flowers and _remember("flower")
	if first or bloom:
		changed.emit()
		_teach_crops()

func sold_crops(receipt: Dictionary) -> void:
	if receipt.get("income",0)>0 and _remember("sale"): changed.emit()

func _teach_crops() -> void:
	if all_unlocked() or not _data.has("garden"): return
	if _has("harvest") and is_unlocked("storage"): garden_letter.emit("squash")
	if _has("harvest") and is_unlocked("shop_flower"):
		garden_letter.emit("pollen" if _has("flower") else "dawn")

func crop_access_reason(crop: String) -> String:
	if all_unlocked() or not _data.has("garden"): return ""
	match crop:
		"lettuce": return ""
		"flower_blue": return "" if _has("water") else "给第一畦菜浇水，翻翻种袋的夹层。"
		"tomato": return "" if _has("sale") else "送一份菜给阿汐，或把收成交给出货箱。"
		"pumpkin":
			if not _has("harvest"): return "先摘一回自己种的菜。"
			return "" if is_unlocked("storage") else "去霓虹花园菜园桥下按 H，问豆豆怎么留瓜藤。"
		"flower_sun","flower_coral":
			if not is_unlocked("shop_flower"): return "去隧道街二楼认识小花。"
			if crop=="flower_sun": return "" if _has("harvest") else "等第一茬收成，再翻小花的种袋。"
			return "" if _has("flower") else "亲手摘一朵花，再翻小花的种袋。"
	return "先问问豆豆这种种子怎么种。"

func has_plan() -> bool:
	return _has("plan_salt") or _has("plan_attic")

func _keep_drawing(source: String) -> void:
	if has_plan() or not _remember(source): return
	garden_letter.emit(source)
	changed.emit()

func came_ashore(items: Array) -> void:
	for row in items:
		if row.get("id","")=="nutrient_mud" and row.get("count",0)>0:
			_keep_drawing("plan_salt")
			return

func found_in_attic() -> void:
	_keep_drawing("plan_attic")

func built_piece(kind: String) -> void:
	if kind in ["planter","planter_small"] and _remember("bed"):
		changed.emit()
		if not has_plan(): garden_letter.emit("lostplan")
	elif kind in ["roof_flat_5x5","roof_slope_5x5","roof_flat","roof_slope"] and recipe_access_reason(kind)=="" and _remember("roof"):
		changed.emit()
		garden_letter.emit("chairs")

func recipe_access_reason(kind: String) -> String:
	if not is_unlocked("craft"): return "到隧道街一楼，问木头叔借把锤子。"
	if all_unlocked() or not _data.has("garden") or kind in GROUND: return ""
	if not _has("harvest"): return "先摘一回自己种的菜或花。"
	if kind in TOOLS: return ""
	if not _has("bed"): return "先亲手给菜园添一块培养土。"
	if kind=="workshop_dock": return ""
	if not has_plan(): return "阿海说，旧屋图纸和屋顶的营养泥装在一起。"
	# The recovered drawing includes the whole house as well as the wall pieces.
	if kind=="estate_cottage" or kind in WALLS: return ""
	if kind in FURNISHINGS: return "" if _has("roof") else "等屋顶遮住雨，再搬桌椅进来。"
	return "这张图纸还没找到。"

func recipe_hint() -> String:
	if all_unlocked() or not _data.has("garden"): return ""
	if not _has("harvest"): return "木头叔 · 先铺一畦，等第一茬收成。"
	if not _has("bed"): return "旧屋图收好了，先给菜园添块培养土。" if has_plan() else "木头叔 · 再添块培养土，菜就有地方长了。"
	if not has_plan(): return "阿海 · 下潜按 C 找屋顶营养箱，带泥上浮。\n小满给树苗护好根，也能捎来一张旧图。"
	if not _has("roof"): return "旧屋图 · 立墙架梁，留一扇看得见菜的窗。"
	return "木头叔 · 屋里放两把凳子，晚些我来。"
