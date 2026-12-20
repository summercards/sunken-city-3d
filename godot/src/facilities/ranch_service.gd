extends RefCounted
## SEA-RANCH. A batch occupies the only workbench until collected. Calendar days
## come from WorldClock. The water tower cannot accumulate offline credit.
signal changed
const Letters := preload("res://src/facilities/grove_letters.gd")
const AREAS := ["west", "center", "east", "greenhouse_floor", "tower_floor", "house", "greenhouse", "tower"]
const BUILD := "construction"
const CROPS := ["lettuce", "tomato", "pumpkin", "flower_blue", "flower_sun", "flower_coral"]
const MILL := "compost"
const Items := preload("res://src/inventory/item_db.gd")
# A gift supports one household need. Only the calendar moves the garden on.
const GROVE_STEPS: Array[Dictionary] = [
	{"stage":1,"title":"给小苗盖一层土","days":1,"cost":{"soil":1},
		"detail":"早上去扫砖缝，扫出两片小叶子。能匀一捧土给我吗？根太嫩，我怕风一吹就干了。",
		"hint":"阿店那儿有土壤，一捧就够了。","reply":"寄去一捧土","thanks":"土轻轻盖好了。你猜怎么着？我刚松手，它就直起腰来了。"},
	{"stage":2,"title":"给漂来的小客人留条路","days":2,"cost":{"wood":6},
		"detail":"潮水送来一块旧筏子，上头有两双眼睛。能捎几块木板吗？我想给它们搭个避风的小屋。",
		"hint":"漂流物里的木板就好，我把钉子拔干净。","reply":"寄木板给小满","thanks":"木头晒干了。我把窗台刨低了一点，个子小也能望见海。"},
	{"stage":3,"title":"给海鸟留一根稳当的枝","days":4,"cost":{"wood":4,"rope":2},
		"detail":"海水淹了树林，鸟只好在浮标上过夜。今早有一只叼着树枝飞来。帮我找点木头和绳子，托住那根杈吧。",
		"hint":"木板托住枝头，缆绳缠上软布。","reply":"捎去木板和缆绳","thanks":"我把支架绑好了。那只鸟来来回回，已经衔了三趟草。"},
	{"stage":4,"title":"替守巢的那一对找吃的","days":6,"cost":{"sea_worm":3},
		"detail":"守窝的那只连午饭都没顾上吃。你下回潜到家园海底，能帮我捉三条海虫吗？我把小碟放在树杈边。",
		"hint":"家园旧码头水下约 52 米。找海草边的橘色海虫，游近按 G。","reply":"捎去三条海虫","thanks":"海虫刚放下就叼走了。今天头一回见它们挨着打盹，我走路都放轻了。"},
	{"stage":5,"title":"在树下等它们回家","days":8,"cost":{"flower_blue":2,"tomato":2},
		"detail":"小家伙开始扑扇翅膀了。寄两朵蓝星花作路标吧。再捎点番茄？等它们飞回来，我请你喝碗汤。",
		"hint":"从花圃摘两朵蓝星花，再带两个熟番茄。","reply":"把花和番茄寄去","thanks":"花先搁在木梯口，番茄我放到窗边了。等它再红一点，咱们煮汤。"},
]
var _state := empty()
var _ports: Dictionary
var _recipes := {}
var _busy := false

static func empty() -> Dictionary:
	return {"version": 1, "completed": [], "batch": "", "started": 0}

static func schema() -> Dictionary:
	return {"type":"object", "required":empty().keys(), "fields":{
		"parcel_day":{"type":"integer","min":1,"max":1000000000},
		"mended_day":{"type":"integer","min":1,"max":1000000000},
		"soil_day":{"type":"integer","min":1,"max":1000000000},
		"grove":{"type":"object","required":["stage","since","batches"],"fields":{
			"stage":{"type":"integer","min":1,"max":GROVE_STEPS.size()},
			"since":{"type":"integer","min":1,"max":1000000000},
			"batches":{"type":"integer","min":0,"max":1000000000}}},
		"nest":{"type":"object","required":["fed_day","roof"],"fields":{
			"fed_day":{"type":"integer","min":0,"max":1000000000},"roof":{"type":"string"}}},
		"version":{"type":"integer","min":1,"max":1},
		"completed":{"type":"array","max":AREAS.size()+1,"items":{"type":"string","enum":AREAS+[BUILD]}},
		"batch":{"type":"string","enum":CROPS+[MILL,""]},
		"started":{"type":"integer","min":0,"max":1000000000}}}

static func validate(data: Dictionary, day := 1000000000) -> String:
	var error := preload("res://src/core/record_contract.gd").check(data, schema(), "ranch")
	if error != "": return error
	if data.size() != empty().size() + int(data.has("nest")) + int(data.has("grove")) + int(data.has("soil_day")) + int(data.has("parcel_day")) + int(data.has("mended_day")): return "牧场字段异常"
	var seen := {}
	for area in data.completed:
		if seen.has(area): return "牧场修复区重复"
		seen[area] = true
	if seen.has(BUILD) and seen.size() != AREAS.size()+1: return "牧场未修完就已搭建"
	var soil_day := int(data.get("soil_day", 0))
	if data.has("soil_day") and (not seen.has("center") or soil_day > day):
		return "中央地块修复日异常"
	if data.has("mended_day") and (seen.is_empty() or data.mended_day > day): return "小满修缮日期异常"
	if data.has("parcel_day"):
		var current := int(data.get("grove",{}).get("stage",0))
		if not seen.has(BUILD) or current >= GROVE_STEPS.size(): return "没有待照料的屋顶"
		var first := maxi(soil_day+1,int(data.get("grove",{}).get("since",1)))
		if data.parcel_day < first or data.parcel_day > day or data.parcel_day + GROVE_STEPS[current].days <= day:
			return "小满收件日期异常"
	if data.has("nest"):
		var nest: Dictionary = data.nest
		if not seen.has(BUILD) or nest.size() != 2: return "鸟巢缺少屋顶设施或字段异常"
		if nest.fed_day > day: return "鸟巢投喂日超前"
		if nest.roof != "" and (nest.fed_day == 0 or nest.fed_day >= day):
			return "海鸥尚未入住"
	if data.started > day: return "牧场开工日晚于存档"
	if data.batch != "" and (not seen.has(BUILD) or data.started == 0): return "牧场生产条件无效"
	if data.batch == "" and data.started != 0: return "牧场空批次带有日期"
	if data.has("grove"):
		var tree: Dictionary = data.grove
		if not seen.has(BUILD) or tree.size() != 3: return "屋顶花园缺少牧场设施或字段异常"
		var stage := int(tree.stage)
		var earliest := soil_day + 1
		for i in range(1,stage):
			earliest += int(GROVE_STEPS[i].days)
		if tree.since < earliest or tree.since > day: return "屋顶花园建成日异常"
		# A pending batch occupies the bench. No collections can follow its start day.
		var last_claim := int(data.started) if data.batch != "" else day
		var first_claim := maxi(2, int(tree.since) if stage == 1 else soil_day + 1)
		if tree.batches > maxi(0, last_claim - first_claim + 1): return "屋顶花园领取批次异常"
	return ""

func configure(ports: Dictionary, crops: Dictionary) -> void:
	for key in ["allowed", "day", "count", "can_add", "exchange"]:
		assert(ports[key].is_valid())
	_ports = ports.duplicate()
	for id in CROPS:
		var crop: Dictionary = crops[id]
		_recipes[id] = {"id":id, "station":"温室", "name":str(crop.name)+"留种",
			"cost":crop.produce, "amount":1, "reward":crop.seed, "quantity":2}
	_recipes[MILL] = {"id":MILL, "station":"风车", "name":"研制营养泥",
		"cost":"fish", "amount":3, "reward":"nutrient_mud", "quantity":1}

func is_busy() -> bool: return _busy
func to_dict() -> Dictionary: return _state.duplicate(true)
func from_dict(data: Dictionary) -> void:
	_state = data.duplicate(true)
	_state.started = int(data.started)
	for key in ["soil_day","parcel_day","mended_day"]:
		if data.has(key): _state[key] = int(data[key])
	if _state.has("grove"):
		for key in ["stage","since","batches"]:
			_state.grove[key] = int(data.grove[key])
	changed.emit()

func built() -> bool: return _state.completed.has(BUILD)
func allowed() -> bool: return _ports.allowed.call()
func remaining() -> Array:
	return AREAS.filter(func(area): return not _state.completed.has(area))

func repair_news() -> String:
	if _state.completed.is_empty(): return "今天把屋顶扫了好几遍，风一吹，角落里又多了一把沙子。"
	return Letters.repair(_state.completed)

func help_repair() -> bool:
	var day := int(_ports.day.call())
	if built() or not allowed() or not _ports.craft.call() or _busy or day<=int(_state.get("mended_day",0)): return false
	var left := remaining()
	_state.mended_day = day
	return finish(left.front() if not left.is_empty() else BUILD)

func finish(area: String) -> bool:
	if not allowed() or _state.completed.has(area): return false
	if area == BUILD:
		if not remaining().is_empty(): return false
	elif not area in AREAS: return false
	_state.completed.append(area)
	if area == "center": _state.soil_day = int(_ports.day.call())
	changed.emit()
	return true

func _crop_block(id: String) -> String:
	if not _ports.has("crop_access") or not id in CROPS: return ""
	return str(_ports.crop_access.call(id))

func _reason(id: String, day: int) -> String:
	if _busy: return "正在交接物资"
	if not allowed(): return "先去顶层牧场认识小满"
	if not built(): return "请先修好八处并搭建牧场设施"
	if id == "claim":
		if _state.batch == "": return "还没有开工"
		if day <= _state.started: return "明天再来领取"
		var product: Dictionary = _recipes[_state.batch]
		if not _ports.can_add.call(product.reward, product.quantity): return "背包已满，成品会为你保留"
	else:
		if _crop_block(id)!="": return _crop_block(id)
		if not _recipes.has(id): return "未知配方"
		if _state.batch != "": return "请先领取成品" if day > _state.started else "今天已经开工了"
		var recipe: Dictionary = _recipes[id]
		if _ports.count.call(recipe.cost) < recipe.amount: return "背包原料不足"
	return ""

func query() -> Dictionary:
	var day := int(_ports.day.call())
	var rows := []
	for id in _recipes:
		if _crop_block(id)!="" and _state.batch!=id: continue
		var row: Dictionary = _recipes[id].duplicate()
		row.owned = _ports.count.call(row.cost)
		row.blocked = _reason(id, day)
		rows.append(row)
	return {"day":day, "water":built() and day > _state.started, "batch":_state.batch,
		"ready_day":0 if _state.batch == "" else _state.started+1, "recipes":rows,
		"claim_blocked":_reason("claim", day)}

func command(id: String) -> Dictionary:
	var day := int(_ports.day.call())
	var reason := _reason(id, day)
	if reason != "": return {"ok":false,"message":reason}
	var claim := id == "claim"
	var row: Dictionary = _recipes[_state.batch if claim else id]
	_busy = true
	var result: Dictionary = _ports.exchange.call({} if claim else {row.cost:row.amount},
		{row.reward:row.quantity} if claim else {})
	if result.ok:
		_state.batch = "" if claim else id
		_state.started = 0 if claim else day
		if claim and _state.has("grove"):
			_state.grove.batches += 1
		changed.emit()
	_busy = false
	if not result.ok: return {"ok":false,"message":result.reason}
	var message := "已开工，明天来取。晚些来也会留着。"
	if claim:
		message = "营养泥已入包，趁新苗还没长大时施用。" if row.id == MILL else "种子已入包，回到空地就能播种。"
	return {"ok":true,"message":message}

func grove_stage() -> int:
	return int(_state.get("grove",{}).get("stage",0))

## A repaired centre in an older save already has a sprout. No harvest or NPC gate.
func soil_state() -> int:
	if not _state.completed.has("center"): return 0
	if not _state.has("soil_day") or _state.has("grove"): return 2
	return 2 if int(_ports.day.call()) > _state.soil_day else 1

func knows_builder() -> bool:
	return _ports.has("craft") and _ports.craft.call()

func grove_visible() -> bool:
	return built() and allowed() and knows_builder()

## A visit never grants progress. Time away counts from the real completion day.
func garden_life() -> Dictionary:
	var stage := grove_stage()
	var days := maxi(0,int(_ports.day.call()) - int(_state.get("grove",{}).get("since",0))) if stage else 0
	var eggs := int(days>=1) + int(days>=3) if stage==3 else 0
	var age := mini(days,8) if stage==4 else 0
	var note := ""
	match stage:
		0: note = "只有泥土和碎石。等明早再来看吧。" if soil_state()<2 else "一小片绿，正从砖缝里探出头来。"
		1: note = "根已经钻到砖底下了。海风吹来，只有嫩叶在动。"
		2: note = "树荫落在露台上。要是能把风挡住，这里也能安个巢。"
		3:
			note = ["新巢还空着，衔来的细枝上还带着叶子。","巢里多了一颗带斑点的蛋。","两颗蛋紧挨着，都有浅褐色的斑点。"][eggs]
		4:
			note = "两只雏鸟小得能躲在巢沿后面。"
			if age>=3: note = "雏鸟长高了，探出头就能望见海。"
			if age>=6: note = "翅膀已经长齐了。它们还在树杈上练习。"
		5: note = "风再大，海上也有一根能让它们回来的树杈了。"
	# By the time the nest is ready, the cats have had at least four nights.
	var cat_days := 3 if stage>2 else (mini(3,days) if stage==2 else 0)
	var wait := int(_ports.day.call())-int(_state.parcel_day) if _state.has("parcel_day") else -1
	return {"stage":stage,"eggs":eggs,"age":age,"note":note,"days":days,"wait":wait,"cat_days":cat_days}

func grove() -> Dictionary:
	var day := int(_ports.day.call())
	var tree: Dictionary = _state.get("grove", {})
	var stage := grove_stage()
	var since := int(tree.get("since", 0))
	var elapsed := maxi(0, day - since) if stage > 0 else 0
	var sent := _state.has("parcel_day")
	var report := {"day":day,"stage":stage,"since":since,"batches":int(tree.get("batches",0)),
		"elapsed":elapsed,"soil_state":soil_state(),"life":garden_life(),"sent":sent,
		"steps":GROVE_STEPS.duplicate(true),"blocked":_grove_reason(stage),
		"letter":"它们飞过了海平线。我在树底下坐到天黑，忽然听见四声叫。都回来了。你的那碗汤还热着。",
		"request":"灯下等你回来","reply":"都回来了","hint":"想它们了，随时来看看。"}
	if stage < GROVE_STEPS.size():
		var step := GROVE_STEPS[stage]
		report.merge({"request":step.title,"letter":step.detail,"reply":step.reply,"hint":step.hint},true)
		if soil_state()<2:
			report.request = "少了一块砖"
			report.letter = "来回数了三遍，偏偏就少一块。底下的土还是湿的，先让它透透气吧。"
			report.hint = "明早我再去看看。"
		elif sent:
			report.request = "你寄来的东西收到了"
			report.letter = step.thanks
			report.hint = "你放心出海吧，我会照看好它们。"
	var page := Letters.today(report.life)
	report.scene = ["sprout","line","cats","nest","nest","table"][stage]
	if not page.is_empty():
		report.request = page[0]
		report.letter = page[1]
		report.scene = page[2]
		report.hint = "等你有空，再回来坐坐。" if stage==5 else "家里我照看着。你慢慢来。"
	return report

func _grove_reason(stage: int) -> String:
	if _busy: return "正在交接物资"
	if not allowed(): return "先去顶层牧场认识小满"
	if not _ports.craft.call(): return "先去隧道街认识木头叔"
	if not built(): return "小满正在修屋顶"
	if soil_state() < 2: return "明天再看看那块旧土吧。"
	if stage >= GROVE_STEPS.size(): return "小鸟都回家了"
	if _state.has("parcel_day"): return "东西已经寄到了"
	var step := GROVE_STEPS[stage]
	for id in step.cost:
		var missing := int(step.cost[id]) - int(_ports.count.call(id))
		if missing > 0: return "还差%s ×%d，不着急。" % [Items.label(id), missing]
	return ""

func send_parcel(target: int) -> Dictionary:
	var stage := grove_stage()
	if target != stage + 1: return {"ok":false,"message":"这封信已经回过了。"}
	var reason := _grove_reason(stage)
	if reason != "": return {"ok":false,"message":reason}
	_busy = true
	var paid: Dictionary = _ports.exchange.call(GROVE_STEPS[stage].cost.duplicate(), {})
	if paid.ok:
		_state.parcel_day = int(_ports.day.call())
		changed.emit()
	_busy = false
	if not paid.ok: return {"ok":false,"message":paid.reason}
	return {"ok":true,"message":"小满收到了你的包裹。"}

func next_morning() -> bool:
	if _busy or not _state.has("parcel_day"): return false
	var stage := grove_stage()
	var due := int(_state.parcel_day)+int(GROVE_STEPS[stage].days)
	if int(_ports.day.call()) < due: return false
	_state.erase("parcel_day")
	_state.grove = {"stage":stage+1,"since":due,"batches":int(_state.get("grove",{}).get("batches",0))}
	changed.emit()
	return true

## Only a completed player-built flat roof may host the companion. Check this
## against the candidate layout, even when another slot is currently displayed.
static func validate_host(data: Dictionary, rows: Array) -> String:
	var target: String = data.get("nest",{}).get("roof","")
	if target == "": return ""
	for row in rows:
		if row.id == target and row.kind == "roof_flat_5x5" and row.left <= 0: return ""
	return "宠物缺少完工的平屋顶"

func pet() -> Dictionary:
	var nest: Dictionary = _state.get("nest",{})
	var day := int(nest.get("fed_day",0))
	return {"built":not nest.is_empty(), "fed":day > 0, "present":day > 0 and int(_ports.day.call()) > day,
		"roof":str(nest.get("roof",""))}

func bird_project() -> Dictionary:
	var bird := pet()
	var project := {"id":"nest","title":"楼顶鸟巢","icon":"wood","detail":"木板 ×4 · 搭一间海鸥小屋","action":"搭鸟巢","blocked":""}
	if bird.fed:
		project.merge({"id":"waiting","detail":"已留下一条鱼，明天小浪会来住。","action":"等候海鸥","blocked":"无需重复投喂"},true)
	elif bird.built:
		project.merge({"id":"feed","icon":"fish","detail":"普通鱼 ×1 · 邀请海鸥小浪入住","action":"留一条鱼"},true)
		if _ports.count.call("fish") < 1: project.blocked = "背包缺少普通鱼"
	elif _ports.count.call("wood") < 4:
		project.blocked = "背包还差 %d 块木板" % (4-int(_ports.count.call("wood")))
	return project

func tend_bird(id: String, roof := "") -> Dictionary:
	if _busy or not allowed() or not built() or not _ports.craft.call():
		return {"ok":false,"message":"请先解锁建造并修好楼顶"}
	var bird := pet()
	if id in ["move_pet","recall"]:
		if not bird.present: return {"ok":false,"message":"小浪还没有入住"}
		if id == "move_pet":
			if roof == "" or not _ports.roof_ready.call(roof): return {"ok":false,"message":"先建好平屋顶"}
			_state.nest.roof = roof
		else:
			_state.nest.roof = ""
		changed.emit()
		return {"ok":true,"message":"小浪回到楼顶鸟巢了" if id == "recall" else "小浪搬到了自建房的平屋顶"}
	if id not in ["nest","feed"] or id != bird_project().id or not _ports.at_desk.call():
		return {"ok":false,"message":"请到屋顶前沿中央查看鸟巢"}
	_busy = true
	var paid: Dictionary = _ports.exchange.call({"wood":4} if id == "nest" else {"fish":1},{})
	if paid.ok:
		_state.nest = {"fed_day":0 if id == "nest" else int(_ports.day.call()),"roof":""}
		changed.emit()
	_busy = false
	if not paid.ok: return {"ok":false,"message":paid.reason}
	return {"ok":true,"message":"鸟巢搭好了。留一条普通鱼给小浪吧。" if id == "nest" else "明天再来看看鸟巢吧。"}

func recover_pet() -> void:
	var roof: String = pet().roof
	if roof != "" and not _ports.roof_ready.call(roof):
		_state.nest.roof = ""
		changed.emit()
