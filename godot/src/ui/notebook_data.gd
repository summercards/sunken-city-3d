extends RefCounted
## Presentation snapshots only: rules and counts come from the injected owners.
const Items = preload("res://src/inventory/item_db.gd")
const Scope = preload("res://src/core/play_scope.gd")
const FishCatalog = preload("res://src/fishing/fish_catalog.gd")

## 鱼类图鉴按栖息地分三段，段内按鱼种表顺序（即动森图鉴编号 → legacy → 其余）。
const FISH_GROUPS := [["sea", "开阔海面"], ["mouth", "近岸水道"], ["pier", "栈桥边"]]
## 月份写成「1–3 月」这种区间段，连续的月份合并，缺的用逗号列。
const MONTH_NAMES := ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十", "十一", "十二"]

static func entries(economy: Node, calendar: Dictionary, ticket := {}, outlets := {}) -> Dictionary:
	var farm=economy.farm
	var pending: Dictionary=economy.daily.query()
	var plants: Array=[]
	var goods: Array=[]
	var plots: Array=[]
	for id in farm.crop_definitions():
		var crop: Dictionary=farm.crop_def(id)
		var yield_text: PackedStringArray=[]
		for item in farm.yield_of(id): yield_text.append("%s ×%d" % [Items.label(item),int(farm.yield_of(id)[item])])
		var icon: String=str(crop.get("yield",{}).keys()[0])
		var outlet: Dictionary = outlets.get(id, {})
		var action := "shop" if outlet.get("id") == "shop_general" else ""
		var button := "去综合商店买种子"
		if not outlet.is_empty() and action.is_empty():
			action = "visit:" + str(outlet.vendor)
			button = "指路 · " + str(outlet.name)
		var after := "收后空地，可以再播种。" if int(crop.harvests) == 1 else "每隔 %d 个浇水日再收，共 %d 茬。" % [crop.regrow_days,crop.harvests]
		plants.append(card("crop/"+id,crop.name,icon,"种子 ×%d" % economy.count(crop.seed),
			"作物资料", "浇水后睡一觉，缺水只暂停生长。%s\n\n种子来源：%s" % [after,outlet.get("name", "暂未上架")],
			["首熟  %d 个浇水日" % farm.grow_days(id),"收获  "+"、".join(yield_text),"种子  %d 瓶盖 / 包" % int(crop.seed_price)], action, button))
	for row in farm.plot_specs():
		if not Scope.zone_enabled(str(row.zone)): continue
		var id:=str(row.id)
		var state: Dictionary=farm.state(id)
		var crop: Dictionary=farm.crop_def(str(state.crop))
		var reason: String=farm.access_reason(id)
		var status: String=reason if reason!="" else farm.status_text(id)
		var icon: String=str(crop.get("yield",{"vegetable":0}).keys()[0])
		plots.append(card("plot/"+id,row.name,icon,status,"种植记录",
			"%s\n\n前往种植格后按 E 打开操作，再选择播种、浇水或收获；鼠标点击仍可使用。" % ("这块地还空着，可以种下新的期待。" if farm.is_empty(id) else str(crop.get("name","作物"))),
			["状态  "+status,"水壶  %d / %d" % [farm.watering_can,farm.WATER_CAPACITY]],"plot:"+id,"在附近操作"))
	for entry in plots:
		var plot_id:=str(entry.action).trim_prefix("plot:")
		var reason: String=farm.access_reason(plot_id)
		entry["disabled"]=reason!="";entry["reason"]=reason
	plants.append_array(plots)
	for id in Items.all_ids():
		if not economy.daily.accepts(id): continue
		goods.append(card("item/"+id,Items.label(id),id,"背包 ×%d" % economy.count(id),"物产记录",
			str(Items.get_item(id).get("desc",""))+"\n\n需要卖出时，先放进出货箱。仓库中的物品会一直保管。",
			["背包  ×%d" % economy.count(id),"仓库  ×%d" % economy.warehouse.count(id),"出货单价  %d 瓶盖" % Items.sell_price(id)],"shipping","查看出货箱"))
	var today: Array=[
		card("today","海上的今天","sleep",str(calendar.get("text","日历")),"今日概况","06:00 醒来，昨天浇过水的菜长一天；07:00 收货员来取货。\n\n慢慢照料，享受今天的海风。",["瓶盖  %d" % economy.count("coins"),"背包  %d / %d 格" % [economy.inventory.slots_used(),economy.inventory.capacity()]],"category:plant", "查看种植与照料"),
		card("garden","我的小菜园","vegetable","%d 块种植格" % plots.size(),"种植目录","作物资料与每一块种植格的状态，都收在种植分页里。",["水壶  %d / %d" % [farm.watering_can,farm.WATER_CAPACITY],"种子种类  %d" % farm.crop_definitions().size()],"category:plant","翻到种植"),
		card("shipment","早七点的出货","shipping","待收 %d 瓶盖" % pending.expected,"收货记录","收货员每天07:00收走箱内货物，结算前可以取回。",_receipt(pending),"shipping","查看出货箱"),
		card("pocket","随身的小宝贝","bag","%d / %d 格" % [economy.inventory.slots_used(),economy.inventory.capacity()],"背包记录","随身物品按真实堆叠占格；瓶盖不占格。\n\n多余的物品可以存进保管仓库。",["仓库  %d / %d 格" % [economy.warehouse.slots_used(),economy.warehouse.capacity()]],"bag","打开背包")]
	var life: Array=[
		card("care","种植与照料","water","每天一点照料","生活指南","走近空菜箱，按 E 或点击选种，每天浇水一次。\n\n睡一觉就是一天：醒来时只有浇过水的作物长一天。成熟后点击收获，满包时作物会留在地里。",["岸上可免费补满水壶"],"category:plant","查看种植记录"),
		card("trade","收获与买卖","shop","让收成换来新种子","生活指南","每天 07:00 收货。早起摘的菜，七点前装箱，当天就能换到瓶盖。\n\n结算前可以取回。仓库只保管，不自动卖出。",["待收货  %d 瓶盖" % pending.expected],"shop","打开商店"),
		card("storage","保管小物","storage","随时存取，不会卖出","生活指南","多余的种子与材料可以存进仓库；用方向键选物品，确认后可存取1件或整叠。",["仓库  %d / %d 格" % [economy.warehouse.slots_used(),economy.warehouse.capacity()]],"storage","打开保管仓库"),
		card("rest","睡个好觉","sleep","06:00醒来","生活指南","走进阳光房，到床边睡觉；23:00 会自动休息。\n\n醒来时，昨天浇过水的作物长一天；07:00 再看出货账单。",[],"", ""),
		card("sailing","出门与回家","anchor","小船与泊位","生活指南","用方向键或 WASD 走到船边，按 E 上船。方向键划船，Shift 加速，F 找回镜头。\n\n停船按 Alt 选潜水，或在鱼影旁钓鱼。点「上浮」回船，靠近泊位按 E 上岸。",[],"map","打开航海图")]
	var neighbors: Array = []
	if not ticket.is_empty():
		var progress := "已问候 %d / %d" % [ticket.count, ticket.rows.size()]
		if ticket.active:
			var story := "外婆寄来的船票背面，有八个人的笔迹。去问问画里藏了什么吧。\n\n想先见谁都行，不用赶时间。"
			var facts := ["下一位", ticket.suggestion]
			if not ticket.closing.is_empty():
				story = ticket.closing
				facts = ["外婆的船票 · 画读完了", "以后也常来坐坐吧。"]
			today.append(card("return_ticket","外婆的船票","rope",progress,"归途手记",story,facts,"category:ticket","翻看邻居的笔迹"))
		for row in ticket.rows:
			var title: String = row.name
			var tag: String = "邻居 · 怎么去"
			var body: String = row.way
			if ticket.active:
				tag = "船票背面  /  " + progress
				if row.done:
					title += " · 已问候"
					body += "\n" + row.memory
				elif row.id == ticket.next: title += " · 下一位"
			var tracking: bool = ticket.get("tracked", "") == row.id
			var facts := [row.role, row.service]
			if row.done:
				facts.append("小节目 · " + str(row.program))
				if not row.status.is_empty(): facts.append(row.status)
			neighbors.append(card(row.id,title,row.icon,row.place,tag,body,
				facts,"visit:" + row.id,"收起指引" if tracking else "给我指路 · " + row.name))
	var letters: Array = []
	if ticket.has("picture"):
		var note: Dictionary = ticket.picture
		today.append(card("ninth_picture", "第九幅画", "shell", note.subtitle, "外婆的船票 · 第一卷",
			note.body, note.facts, note.action, note.button))
		for key in note.letters:
			var draft: Array = note.letters[key]
			letters.append(card("letter/" + key, draft[0], draft[3], "看看这句", "留给晚归的人",
				"“%s”" % draft[1], ["选好就写在船票背面。", "只能写一次，也可以晚点写。"], "story:write:" + key, "写下这句话"))
		if not letters.is_empty():
			letters.append(card("letter/back", "晚点再写", "back", "把纸夹回去", "第九幅画", "纸先夹在这里。", [], "category:overview", "回到总目录"))
	return {"letters":letters,"overview":today,"plant":plants,"goods":goods,"life":life,"fish":fish_cards(economy),"ticket":neighbors}


# ------------------------------------------------------------------ 鱼类图鉴

## 鱼类图鉴：把鱼种表整张列出，每条带「钓到过没有 / 最大体长 / 最大克数 / 出没条件」。
##
## 未钓到过的鱼也列出来（动物之森式的「?」条目）：玩家要能看见「这里还缺什么」，
## 否则图鉴只是一份已拥有的清单，起不到「下次去钓什么」的引导作用。
## 但未钓到过的不给精确体长范围 —— 那等于直接剧透，留给玩家去钓。
static func fish_cards(economy: Node) -> Array:
	var rows: Array = []
	var fishing = economy.fishing
	for group in FISH_GROUPS:
		for row in FishCatalog.all():
			if str(row.get("habitat", "sea")) != str(group[0]):
				continue
			var id := str(row.item)
			var record: Dictionary = fishing.record_of(id) if fishing != null else {}
			var caught := not record.is_empty()
			var months: Array = row.get("months", [])
			var hours: Array = row.get("hours", [])
			var facts: Array = []
			if caught:
				facts.append("钓到过  %d 条" % int(record.get("count", 0)))
				facts.append("最大体长  %s" % FishCatalog.length_text(float(record.get("best_length_cm", 0.0))))
				facts.append("最大克数  %s" % FishCatalog.weight_text(float(record.get("best_weight_g", 0.0))))
			else:
				facts.append("还没有钓到过")
			facts.append("出没  " + _months_text(months))
			facts.append("时段  " + _hours_text(hours))
			facts.append("栖息  " + str(group[1]))
			facts.append("售价  %d 瓶盖" % Items.sell_price(id))
			var body := str(Items.get_item(id).get("desc", "")) if caught else "这种鱼还没有钓到过。\n\n图鉴只记下它出没的季节与时段 —— 具体长什么样、多大多重，钓上来才知道了。"
			var entry := card("fish/" + id, str(row.get("name", Items.label(id))) if caught else "？？？", id,
				("最大 %s" % FishCatalog.weight_text(float(record.get("best_weight_g", 0.0)))) if caught else str(group[1]),
				str(FishCatalog.rarity_label(id)), body, facts, "", "")
			# 未钓到：图标走剪影。正文已经写了「具体长什么样钓上来才知道」，
			# 图标却画出真实体型与花色就是自相矛盾（也会让图鉴失去探索感）。
			entry["silhouette"] = not caught
			rows.append(entry)
	return rows


## 月份的可读写法：连续的合并成区间（1–3 月），不连续的逐段列。
##
## 按**环形**合并而不是按数字排序后合并：动森里跨年的出没季（11–4 月）很常见，
## 数字排序会把它拆成「1–4 月、11–12 月」两段，读起来像两个不相干的季节。
static func _months_text(months: Array) -> String:
	var present: Array[bool] = []
	present.resize(13)
	present.fill(false)
	var total := 0
	for month in months:
		var value := int(month)
		if value >= 1 and value <= 12 and not present[value]:
			present[value] = true
			total += 1
	if total >= 12 or total == 0:
		return "全年"
	# 找起点：某个月在表里、但它的前一个月不在。从那里开始往后数才不会把跨年的段切断。
	var origin := 1
	for month in range(1, 13):
		if present[month] and not present[posmod(month - 2, 12) + 1]:
			origin = month
			break
	var parts: Array = []
	var run_start := -1
	var previous := -1
	for offset in 12:
		var month := posmod(origin - 1 + offset, 12) + 1
		if present[month]:
			if run_start == -1:
				run_start = month
			previous = month
		elif run_start != -1:
			parts.append(_month_span(run_start, previous))
			run_start = -1
			previous = -1
	if run_start != -1:
		parts.append(_month_span(run_start, previous))
	return "、".join(PackedStringArray(parts))


static func _month_span(start: int, stop: int) -> String:
	if start == stop:
		return "%s月" % MONTH_NAMES[start - 1]
	return "%s–%s月" % [MONTH_NAMES[start - 1], MONTH_NAMES[stop - 1]]


## 时段的可读写法：跨零点的写成「下午4点 – 次日上午9点」。
static func _hours_text(hours: Array) -> String:
	if hours.size() < 2:
		return "全天"
	var start := int(hours[0])
	var stop := int(hours[1])
	if start == stop or (start <= 0 and stop >= 24):
		return "全天"
	if start < stop:
		return "%s – %s" % [_clock_text(start), _clock_text(stop)]
	return "%s – 次日%s" % [_clock_text(start), _clock_text(stop)]


static func _clock_text(hour: int) -> String:
	var h := posmod(hour, 24)
	var period := "凌晨" if h < 6 else ("上午" if h < 12 else ("下午" if h < 18 else "晚上"))
	if h == 0:
		return "午夜"
	if h == 12:
		return "正午"
	var display := h if h <= 12 else h - 12
	return "%s%d点" % [period, display]


static func _receipt(pending: Dictionary) -> Array:
	var receipt: Dictionary=pending.receipt
	return ["结算前可随时取回货物"] if receipt.is_empty() else ["上次收货  第%d天" % int(receipt.day),"上次收入  %d 瓶盖" % int(receipt.income)]

static func card(id: String, title: String, icon: String, subtitle: String, tag: String, body: String, facts: Array, action: String, button: String) -> Dictionary:
	return {"id":id,"title":title,"icon":icon,"subtitle":subtitle,"tag":tag,"body":body,"facts":facts,"action":action,"button":button}
