extends SceneTree
## SEA-FISHING：钓鱼玩法专项。
##
## 分两段，各自回答不同的问题：
##   A. 规则层（fishing_service + fish_catalog，不起场景）—— 五段鱼情（潜伏 / 游过 /
##      探饵 / 咬饵 / 挣扎）、只有咬饵期提竿才算数、落水到咬钩 30 秒硬上限、
##      鱼情档案（稀有度 + 体长位置 → 力气 → 各项反馈强度）、钓竿参数档、
##      举鱼待选两选项（收回包裹 / 放生）、原子入账、体力只在收回包裹那条路上扣、
##      图鉴、存档往返。
##   B. 主场景接线（真实 main.tscn）—— 入口收窄到钓点区域、钓鱼期间 E 归钓鱼、
##      举鱼气泡两枚圆按钮、强制收竿四路径、结算后这一片黑影整群消失。
##
## 旧「停船 1.6 秒捞一条鱼」那条链已被本功能整体替换（2026-12-10 用户要求去掉采集功能）：
## 钓点区域现在只能钓鱼，每个区域只产一条鱼，钓走之后整片黑影消失
## （props.deplete_school —— 不入账、也不发任何信号）。
const SchoolVisual = preload("res://src/pickups/fish_school_visual.gd")
const SchoolMeshes = preload("res://src/diving/fish_mesh_library.gd")
const Geometry = preload("res://src/ambient/animal_mesh.gd")
const RigScript = preload("res://src/fishing/fishing_rig.gd")
const ShadowScript = preload("res://src/fishing/fishing_shadow.gd")
const Service = preload("res://src/fishing/fishing_service.gd")
const Catalog = preload("res://src/fishing/fish_catalog.gd")

## 动森图鉴的权威鱼影档位 / 栖息地（nookipedia）。1–6 = 特小…特大，thin 细长，fin 背鳍。
const ACNH_SHADOW := {
	31: "5", 32: "6", 46: "6", 47: "1", 48: "1", 49: "1", 50: "2", 51: "2", 52: "6",
	53: "3", 54: "3", 55: "3", 56: "2", 57: "2", 58: "3", 59: "5", 60: "4", 61: "3",
	62: "5", 63: "3", 64: "thin", 65: "thin", 66: "6", 67: "6", 68: "5", 69: "5",
	70: "fin", 71: "5", 72: "fin", 73: "fin", 74: "fin", 75: "fin", 76: "fin", 77: "4",
	78: "6", 79: "2", 80: "6",
}
const ACNH_HABITAT := {
	31: "mouth", 32: "mouth", 46: "mouth",
	66: "pier", 67: "pier", 68: "pier", 69: "pier",
}

var checks := 0
var failures := 0
var main
var economy


func _init() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[fishing] FAIL ", label)


## 推进到指定阶段。规则层是纯时间推进，直接喂 delta 即可，不依赖场景。
func drive(service, delta: float, limit := 2000) -> void:
	var guard := 0
	while guard < limit:
		service.tick(delta)
		guard += 1
		if guard >= limit:
			break


## 夹具的流水与背包放在这个独立对象里，闭包只捕获它、不捕获 service 自身。
##
## 为什么需要它：端口闭包存在 `service.ports` 里，若闭包又反过来持有 service，
## 就形成环 —— RefCounted 不会回收，退出时报 "resources still in use at exit"，
## runner 会把任何 `ERROR:` 行算作 unexpected_errors，0 failures 也会被记成 FAIL。
class Purse extends RefCounted:
	var log: Array = []
	var bag: Dictionary = {}
	var can_receive := true
	var tired := ""
	var reject_receive := false
	## 图鉴端口收到的记录（每成功一竿一条）。
	var noted: Array = []

	func accept(amounts: Dictionary) -> bool:
		if reject_receive:
			log.append(["receive_all_rejected", {}])
			return false
		for id in amounts:
			bag[id] = int(bag.get(id, 0)) + int(amounts[id])
		log.append(["receive_all", amounts.duplicate(true)])
		return true


## 一份只记流水、不真给物的规则层夹具。
func make_service(overrides: Dictionary = {}) -> Object:
	var service = Service.new()
	var purse := Purse.new()
	purse.can_receive = bool(overrides.get("can_receive", true))
	purse.tired = str(overrides.get("tired", ""))
	purse.reject_receive = bool(overrides.get("reject_receive", false))
	service.configure({
		"receive_all": purse.accept,
		"can_receive": func() -> bool: return purse.can_receive,
		"energy_reason": func(_kind: String) -> String: return purse.tired,
		"energy_spend": func(kind: String) -> void: purse.log.append(["energy_spend", kind]),
		"record": func(id: String, record: Dictionary) -> void: purse.noted.append([id, record.duplicate(true)]),
	})
	service.set_meta("purse", purse)
	return service


## 夹具的流水 / 背包（测试里原本读 `get_meta("log")` / `get_meta("bag")`）。
func purse_of(service: Object) -> Purse:
	return service.get_meta("purse")


## 一直 tick 到目标阶段；超时返回 false（阶段永不出现）。
##
## ⚠️ `limit` 默认从规则层的**硬上限**推导，不能写死步数。
## 2026-12-11 r5 把「落水到咬钩」的上限放到 `ARRIVAL_BUDGET`（30 秒），而这里原本是
## 写死的 `400 × 0.05 = 20 秒` —— 潜伏(3–9) + 游过(3.5–7) + 探饵(0.9–1.7 × 1–6 次)
## 最长 26 秒，鱼来得慢的那一竿夹具就超时了：咬饵没走到 → 后面的图鉴 / 存档断言连带红。
## 表现为「同一份代码有时全绿有时 3 条红」的偶发失败。
## 现在按「抛竿 + 30 秒预算 + 提竿」的总时长除以步长给上限，规则层改上限时这里自动跟上。
func advance_to(service, phase: String, delta := 0.05, limit := -1) -> bool:
	var steps := limit
	if steps < 0:
		steps = ceili((Service.CAST_TIME + Service.ARRIVAL_BUDGET + Service.LAND_TIME + 2.0) / delta)
	for _i in steps:
		if str(service.phase) == phase:
			return true
		service.tick(delta)
	return str(service.phase) == phase


## 一直 tick 到指定鱼情（游过 / 探饵 / 咬饵 / 挣扎）；超时返回 false。
## `limit` 默认同 `advance_to`：从 `ARRIVAL_BUDGET` 推导，不写死步数（见上面的说明）。
func advance_to_mood(service, mood: String, delta := 0.05, limit := -1) -> bool:
	var steps := limit
	if steps < 0:
		steps = ceili((Service.CAST_TIME + Service.ARRIVAL_BUDGET + Service.LAND_TIME + 2.0) / delta)
	for _i in steps:
		if str(service.mood()) == mood:
			return true
		service.tick(delta)
	return str(service.mood()) == mood


# ---------------------------------------------------------------- A. 规则层

func rules_case() -> void:
	# 鱼种表：每个 item 必须在物品表里有定义，否则出货/存档校验会拒绝整档。
	var ids := Catalog.ids()
	check(ids.size() == 80, "鱼种表正好 80 种（实测 %d）" % ids.size())
	check(Catalog.shippable_ids().size() == ids.size(), "全部鱼种可进出货箱")
	check(Catalog.has("fish"), "旧的「鱼」仍在表里（legacy，钓鱼也能钓到）")
	var item_db = load("res://src/inventory/item_db.gd")
	var missing: Array = []
	for id in ids:
		if not item_db.has(id):
			missing.append(id)
	check(missing.is_empty(), "每个鱼种在物品表里都有定义（缺：%s）" % str(missing))
	var labels: Array = []
	for id in ids:
		labels.append(Catalog.rarity_label(id))
	check(not labels.has(""), "每个鱼种都有稀有度标签（图鉴要用）")

	# 照动森收的 37 种：编号、影子档位、栖息地必须与图鉴一致。
	var acnh: Array = []
	for row in Catalog.all():
		if str(row.get("source", "")) == "acnh":
			acnh.append(row)
	check(acnh.size() == 37, "照动森收的鱼种 37 个（实测 %d）" % acnh.size())
	var shadow_bad: Array = []
	var habitat_bad: Array = []
	for row in acnh:
		var no := int(row.get("acnh_no", 0))
		var want_shadow: String = str(ACNH_SHADOW.get(no, ""))
		var want_habitat: String = str(ACNH_HABITAT.get(no, ""))
		if want_shadow != "" and Catalog.shadow_of(str(row.item)) != want_shadow:
			shadow_bad.append("%d %s %s≠%s" % [no, row.name, Catalog.shadow_of(str(row.item)), want_shadow])
		if want_habitat != "" and str(row.get("habitat", "")) != want_habitat:
			habitat_bad.append("%d %s %s≠%s" % [no, row.name, row.get("habitat"), want_habitat])
	check(shadow_bad.is_empty(), "动森鱼影档位与图鉴一致（%s）" % str(shadow_bad))
	check(habitat_bad.is_empty(), "动森栖息地与图鉴一致（%s）" % str(habitat_bad))
	# shadow_of 必须把 JSON 数字归一成 "5" 而不是 "5.0"（表现层按字符串比较档位）。
	check(Catalog.shadow_of("fish_sea_bass") == "5" and Catalog.shadow_of("fish_moray") == "thin"
		and Catalog.shadow_of("fish_whale_shark") == "fin",
		"鱼影档位归一（数字不带 .0，thin / fin 原样）")
	check(Catalog.shadow_of("fish_nothing_at_all") == "", "表外 ID 的鱼影档位为空")

	# 售价量级：用户拍板压缩到 2–60 瓶盖，不破现有经济（船升级 25 / 60）。
	var price_bad: Array = []
	for id in ids:
		var price := int(item_db.sell_price(id))
		if price < 2 or price > 60:
			price_bad.append("%s=%d" % [id, price])
	check(price_bad.is_empty(), "鱼价全部落在 2–60 瓶盖（%s）" % str(price_bad))

	# 体长与克数：范围必须为正、克数必须有限且在合理量级。
	var size_bad: Array = []
	for row in Catalog.all():
		var span: Array = row.get("length_cm", [])
		if span.size() != 2 or float(span[0]) <= 0.0 or float(span[1]) < float(span[0]):
			size_bad.append(str(row.get("item", "?")) + " 体长范围")
			continue
		var grams := Catalog.weight_grams(str(row.item), float(span[1]))
		if not is_finite(grams) or grams <= 0.0 or grams > 2.0e6:
			size_bad.append("%s 最大 %s 克" % [row.get("item", "?"), str(grams)])
	check(size_bad.is_empty(), "体长范围与克数推算都合理（%s）" % str(size_bad))

	# roll 出来的体长必须落在物种范围内，且克数与体长单调（更长 = 更重）。
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261209
	var length_bad := false
	for id in ids:
		var row := Catalog.entry(id)
		var span: Array = row.get("length_cm", [0.0, 0.0])
		for _i in 40:
			var length := Catalog.roll_length_cm(id, rng)
			if length < float(span[0]) - 0.001 or length > float(span[1]) + 0.001:
				length_bad = true
	check(not length_bad, "roll 出的体长始终落在物种范围内")
	var heavier_ok := true
	for id in ids:
		var row := Catalog.entry(id)
		var span: Array = row.get("length_cm", [0.0, 0.0])
		if Catalog.weight_grams(id, float(span[1])) <= Catalog.weight_grams(id, float(span[0])):
			heavier_ok = false
	check(heavier_ok, "同鱼种体长更长则克数更重")
	check(Catalog.weight_text(850.0) == "850 克" and Catalog.weight_text(12500.0) == "12.50 公斤",
		"克数文案：克 / 公斤两档")
	check(Catalog.length_text(42.35) == "42.4 厘米" or Catalog.length_text(42.35) == "42.3 厘米",
		"体长文案保留一位小数")

	# 出没条件：月份 / 时段 / 栖息地三个都要真的过滤。
	check(Catalog.is_available("fish_sea_butterfly", 1, 12.0), "海蝴蝶 1 月出没（12–3 月）")
	check(not Catalog.is_available("fish_sea_butterfly", 6, 12.0), "海蝴蝶 6 月不出没")
	check(Catalog.is_available("fish_puffer", 12, 23.0), "圆球河豚夜里 23 点出没（21–4 点）")
	check(Catalog.is_available("fish_puffer", 12, 2.0), "圆球河豚跨零点后 2 点仍出没")
	check(not Catalog.is_available("fish_puffer", 12, 12.0), "圆球河豚中午不出没")
	check(Catalog.is_available("fish_sea_bass", 6, 12.0), "鲈鱼全年全天出没")
	var sea_ids := Catalog.available_ids("sea", 6, 12.0)
	check(not sea_ids.is_empty() and not sea_ids.has("fish_salmon"), "开阔海面 6 月正午不含河口鱼（鲑鱼）")
	# 任何时刻、任何栖息地都不能无鱼可钓 —— 否则玩家会连续几个月必空。
	var empty_slots: Array = []
	for habitat in ["sea", "mouth", "pier"]:
		for month in range(1, 13):
			for hour in range(24):
				if Catalog.available_ids(habitat, month, float(hour)).is_empty():
					empty_slots.append("%s/%d月/%d点" % [habitat, month, hour])
	check(empty_slots.is_empty(), "三个栖息地 × 12 月 × 24 时都有鱼可钓（空档：%s）" % str(empty_slots.slice(0, 6)))

	# 栖息地判定：贴着岸 = 栈桥边，中等 = 近岸水道，探不到岸（或岸在 14 m 外）= 开阔海面。
	# 岸 = 以原点为中心、半边长 4 m 的方块；probe 的 is_open_water 参数是「是不是水」。
	# 探测步长 1 m：从落水点沿 away 往外，第 n 步落在 z = 落水点 z - n。
	#   z=6  → 第 3 步到 z=3 进岸，距离 3 m  → pier
	#   z=7  → 第 4 步到 z=3 进岸，距离 4 m  → mouth（pier 档的边界）
	#   z=10 → 第 7 步到 z=3 进岸，距离 7 m  → mouth
	#   z=16 → 第 13 步到 z=3 进岸，距离 13 m → mouth（sea 档的边界内侧）
	#   z=18 → 第 15 步到 z=3 进岸，距离 15 m → sea（≥ 14）
	#   z=60 → 24 步最多探到 z=36，探不到岸    → sea
	var land_at := func(x: float, z: float) -> bool:
		return not (absf(x) < 4.0 and absf(z) < 4.0)
	var sea_all := func(_x: float, _z: float) -> bool: return true
	check(Catalog.habitat_at(0.0, 6.0, Vector2(0, -1), land_at) == "pier",
		"离岸 3 m → 栈桥边")
	check(Catalog.habitat_at(0.0, 7.0, Vector2(0, -1), land_at) == "mouth",
		"离岸 4 m → 近岸水道（pier 档的边界）")
	check(Catalog.habitat_at(0.0, 10.0, Vector2(0, -1), land_at) == "mouth",
		"离岸 7 m → 近岸水道")
	check(Catalog.habitat_at(0.0, 16.0, Vector2(0, -1), land_at) == "mouth",
		"离岸 13 m → 近岸水道（sea 档的边界内侧）")
	check(Catalog.habitat_at(0.0, 18.0, Vector2(0, -1), land_at) == "sea",
		"离岸 15 m → 开阔海面（sea 档的边界）")
	check(Catalog.habitat_at(0.0, 60.0, Vector2(0, -1), land_at) == "sea",
		"离岸 56 m → 开阔海面（24 步探不到岸）")
	check(Catalog.habitat_at(100.0, 100.0, Vector2(0, 1), sea_all) == "sea", "四望无岸 → 开阔海面")
	check(Catalog.habitat_at(0.0, 6.0, Vector2.ZERO, land_at) == "sea", "away 为零向量时退化但不炸")
	check(Catalog.habitat_at(0.0, 6.0, Vector2(0, -1), Callable()) == "sea", "is_open_water 无效时按开阔海面")

	# roll 收窄：only / exclude / 栖息地 / 月份时段都必须真的生效，且永不返回表外的东西。
	var only_hits := true
	for _i in 200:
		if Catalog.roll(rng, {"only": ["fish_puffer"]}) != "fish_puffer":
			only_hits = false
	check(only_hits, "context.only 严格收窄到指定鱼种")
	var exclude_hits := true
	for _i in 400:
		if Catalog.roll(rng, {"exclude": ["fish"]}) == "fish":
			exclude_hits = false
	check(exclude_hits, "context.exclude 绝不抽到被排除的鱼种")
	var all_in_table := true
	for _i in 400:
		if not ids.has(Catalog.roll(rng)):
			all_in_table = false
	check(all_in_table, "roll 永不返回表外 ID")
	var habitat_hits := true
	for _i in 400:
		if Catalog.roll(rng, {"habitat": "mouth"}) != "" and str(Catalog.entry(Catalog.roll(rng, {"habitat": "mouth"})).get("habitat", "")) != "mouth":
			habitat_hits = false
	check(habitat_hits, "context.habitat 只抽该栖息地的鱼")
	var season_hits := true
	for _i in 400:
		var id := Catalog.roll(rng, {"month": 6, "hour": 12.0})
		if id != "" and not Catalog.is_available(id, 6, 12.0):
			season_hits = false
	check(season_hits, "context.month + hour 只抽当季当时的鱼")

	# The player's codex and the fishing pool share each whole season.
	check(Catalog.seasons_text([12.0,1.0,2.0,3.0])=="春、冬" and Catalog.seasons_text([])=="全年",
		"跨年鱼群的图鉴只列季节")
	for season in ["spring","summer","autumn","winter"]:
		var expected: bool = season in ["spring","winter"]
		var sample := Catalog.roll(rng, {"only":["fish_sea_butterfly"], "season":season, "hour":12.0})
		check(expected == (sample=="fish_sea_butterfly"),"海蝴蝶按整季出没 "+season)
		for water in ["sea","mouth","pier"]:
			var varied := true
			for hour in range(24):
				var species := Catalog.roll(rng, {"habitat":water, "season":season, "hour":float(hour)})
				if species.is_empty() or Catalog.entry(species).habitat!=water: varied=false
			check(varied,"每个小时都能钓到相应栖息地的鱼 "+water+" "+season)
	check(Catalog.roll(rng, {"only":["fish_puffer"], "season":"winter", "hour":12.0})==""
		and Catalog.roll(rng, {"only":["fish_puffer"], "season":"winter", "hour":22.0})=="fish_puffer",
		"季节与跨午夜时段共同生效")

	# 完整成功一竿：抛竿 → 游过 → 探饵 → 咬饵 → 提竿（挣扎）→ 举鱼待选 → 收回包裹。
	var service = make_service()
	var results: Array = []
	service.resolved.connect(func(result: Dictionary): results.append(result))
	check(service.cast_reason() == "", "初始可抛竿")
	check(service.cast() == "", "抛竿成功")
	check(str(service.phase) == Service.CASTING, "进入抛竿阶段")
	check(service.cast() != "", "抛竿期间不能再抛")
	check(service.hooked() == "", "抛竿期还没锁定鱼种")
	check(advance_to(service, Service.WAITING), "抛竿结束进入等待期")
	# 游过期的浮漂随波轻微起伏（正弦会略微探到 0 以下，表现层自己夹回 0..1）。
	check(service.bob_depth() <= 1.0 and service.bob_depth() >= -0.1,
		"等待期浮漂深度在合理范围（%.2f）" % service.bob_depth())
	# 鱼种在**进入等待期**就定下来（咬钩前的水下鱼影要按这一竿的体型与体长缩放）。
	# 玩家看不到任何暴露鱼种的东西（影子是纯剪影），所以这不构成剧透。
	check(service.hooked() != "" and ids.has(service.hooked()), "等待期已锁定这一竿的鱼种（给鱼影用）")
	var waiting_spec: Dictionary = service.hooked_spec()
	var waiting_length := float(waiting_spec.get("length_cm", 0.0))
	check(waiting_length > 0.0 and float(waiting_spec.get("weight_g", 0.0)) > 0.0,
		"等待期已定下体长与克数（%.1f cm）" % waiting_length)
	# 鱼情 0 潜伏：落水后水里**还没有鱼**（用户 2026-12-11 要求「不要一下杆就有鱼跑过来」）。
	# 这一段按 E 没反应 —— 鱼还没看到饵，这一竿不结束（不能白抛）。
	check(str(service.mood()) == Service.MOOD_LURK, "等待期先是潜伏（水里什么都没有）")
	check(service.strike() == Service.WAITING and service.last_strike() == "ignored"
		and results.is_empty() and str(service.phase) == Service.WAITING,
		"潜伏期按 E = 没反应，这一竿继续（鱼还没看到饵）")
	# 鱼情 1 游过：鱼影从远处游来，还在路上。按 E 同样没反应。
	check(advance_to_mood(service, Service.MOOD_PASS), "潜伏之后进入游过")
	check(str(service.mood()) == Service.MOOD_PASS and str(service.phase) == Service.WAITING,
		"游过期鱼情是游过（鱼影从远处游来）")
	check(service.strike() == Service.WAITING and service.last_strike() == "ignored"
		and results.is_empty() and str(service.phase) == Service.WAITING,
		"游过期按 E = 没反应，这一竿继续（鱼还没看到饵）")
	# 鱼情 2 探饵：凑到漂边一下一下地试，浮漂只轻点（沉不到底）。
	check(advance_to_mood(service, Service.MOOD_NIBBLE), "游过之后进入探饵")
	check(str(service.phase) == Service.WAITING and service.nibbles_left() >= 1,
		"探饵期仍是等待阶段，且至少还有一次轻点")
	var nibble_peak := 0.0
	for _i in 120:
		service.tick(0.01)
		if str(service.mood()) != Service.MOOD_NIBBLE:
			break
		nibble_peak = maxf(nibble_peak, service.bob_depth())
	# 探饵幅度按这一竿的力气给（`nibble_depth` = 0.20–0.52），所以上限从旧的 0.42 抬到 0.52；
	# 再留 0.03 的浮点余量，免得 sin(π/2)=1.0000001 把断言打红。**恒小于咬饵的 1.0** 是硬约束。
	check(nibble_peak > 0.05 and nibble_peak <= 0.55,
		"探饵期浮漂只轻点（实测峰值 %.2f，咬饵才是 1.0）" % nibble_peak)
	# 鱼情 3 咬饵：浮漂整个沉下去，**只有这一段按 E 才算提竿成功**。
	check(advance_to(service, Service.BITING), "探饵结束进入咬钩期")
	check(str(service.mood()) == Service.MOOD_BITE, "咬钩期鱼情是咬饵")
	check(service.hooked() != "" and ids.has(service.hooked()), "咬钩期锁定一条表内鱼种")
	check(is_equal_approx(float(service.hooked_spec().get("length_cm", 0.0)), waiting_length),
		"等待期到咬钩期鱼种与体长不变（影子与渔获对得上）")
	check(is_equal_approx(service.bob_depth(), 1.0), "咬钩期浮漂沉到底")
	check(service.strike() == Service.LANDING and service.last_strike() == "hooked",
		"咬饵期按 E 提竿成功")
	# 鱼情 4 挣扎：被线拎着出水，纯表现，不再要按键。
	check(str(service.mood()) == Service.MOOD_THRASH and service.thrash() > 0.0,
		"提竿期鱼情是挣扎（挣扎强度 %.2f）" % service.thrash())
	check(service.hooked() != "", "提竿期仍握着那条鱼")
	check(advance_to(service, Service.HOLD), "提竿结束进入举鱼待选")
	check(str(service.mood()) == Service.MOOD_HOLD and results.is_empty(),
		"举鱼待选：还没结算（鱼在手上看得到）")
	check(service.hooked() != ""
		and is_equal_approx(float(service.hooked_spec().get("length_cm", 0.0)), waiting_length),
		"举鱼期仍握着同一条鱼（体长不变）")
	# 用户拍板「一直等玩家选」：举鱼期规则层不推进，再喂多少秒都不自动结算。
	for _i in 200:
		service.tick(0.05)
	check(str(service.phase) == Service.HOLD and results.is_empty(),
		"举鱼待选不自动超时（又过了 10 秒仍在等）")
	check(service.cast() != "" and service.cast_reason() == "已经抛竿了", "举鱼期不能再抛竿")
	check(service.keep(), "举鱼期选「收回包裹」生效")
	check(str(service.phase) == Service.DONE and results.size() == 1, "选完才结算，一竿只结算一次")
	var result: Dictionary = results[0]
	var caught := str(result.get("caught", ""))
	check(caught == service.result().get("caught", ""), "result() 与 resolved 信号一致")
	check(caught != "" and ids.has(caught), "结算拿到一条表内鱼种（%s）" % caught)
	check(str(result.get("reason", "")) == "caught" and int(result.get("amount", 0)) == 1,
		"收回包裹：reason = caught、amount = 1")
	check(str(result.get("species", "")) == caught, "species 与 caught 是同一条鱼")
	var purse := purse_of(service)
	check(int(purse.bag.get(caught, 0)) == 1, "原子入账：那条鱼进了包")
	check(purse.log.size() == 2 and str(purse.log[1][0]) == "energy_spend", "入账后扣一次体力")

	# 结算结果带这一竿的体长与克数，且落在物种范围内；图鉴记下这一条。
	var caught_row := Catalog.entry(caught)
	var caught_span: Array = caught_row.get("length_cm", [0.0, 0.0])
	var length := float(result.get("length_cm", 0.0))
	var grams := float(result.get("weight_g", 0.0))
	check(length >= float(caught_span[0]) - 0.001 and length <= float(caught_span[1]) + 0.001,
		"结算体长落在物种范围内（%.1f ∈ [%.1f, %.1f]）" % [length, float(caught_span[0]), float(caught_span[1])])
	check(grams > 0.0 and is_equal_approx(grams, Catalog.weight_grams(caught, length)),
		"结算克数由体长推算（%.1f cm → %.1f g）" % [length, grams])
	check(bool(result.get("first_time", false)), "首次钓到这一种：first_time 为真")
	# 图鉴只记钓到过的那一种：找一条表里、但这一竿没钓到的鱼当对照。
	var other := ""
	for id in ids:
		if id != caught:
			other = id
			break
	check(service.is_recorded(caught) and not service.is_recorded(other),
		"图鉴只记钓到过的那一种（对照：%s）" % other)
	var first_record: Dictionary = service.record_of(caught)
	check(int(first_record.get("count", 0)) == 1, "图鉴记条数 1")
	check(is_equal_approx(float(first_record.get("best_length_cm", 0.0)), length), "图鉴最大体长 = 这一竿")
	check(is_equal_approx(float(first_record.get("best_weight_g", 0.0)), grams), "图鉴最大克数 = 这一竿")
	check(service.recorded_count() == 1, "图鉴已解锁 1 种")
	check(purse.noted.size() == 1 and str(purse.noted[0][0]) == caught, "record 端口收到这一竿（1 条）")
	# 同一鱼种再钓一条更长的：条数 +1、最大体长 / 最大克数刷新，且 new_best 为真。
	var again_spec := {"length_cm": float(caught_span[1]), "weight_g": Catalog.weight_grams(caught, float(caught_span[1]))}
	var second: Dictionary = service._note_record(caught, again_spec)
	check(int(service.record_of(caught).get("count", 0)) == 2, "同鱼种第二条：条数累计到 2")
	check(not bool(second.get("first_time", true)) and bool(second.get("new_best", false)),
		"更长的第二条：new_best 为真、first_time 为假")
	check(is_equal_approx(float(service.record_of(caught).get("best_length_cm", 0.0)), float(caught_span[1])),
		"最大体长刷新到第二条")
	# 克数刷新而体长没刷新也要算破纪录（同一鱼种体长与克数不是严格单调）。
	var short_fat := {"length_cm": float(caught_span[0]), "weight_g": float(again_spec.get("weight_g", 0.0)) + 1.0}
	var third: Dictionary = service._note_record(caught, short_fat)
	check(bool(third.get("new_best", false)), "体长更短但克数更重：仍算破纪录")
	check(is_equal_approx(float(service.record_of(caught).get("best_length_cm", 0.0)), float(caught_span[1])),
		"最大体长不被更短的那条改小")

	# 探饵时乱按 = 把鱼吓跑：白抛，不给物、不扣体力。
	var early = make_service()
	var early_results: Array = []
	early.resolved.connect(func(result: Dictionary): early_results.append(result))
	early.cast()
	advance_to(early, Service.WAITING)
	advance_to_mood(early, Service.MOOD_NIBBLE)
	check(str(early.mood()) == Service.MOOD_NIBBLE and str(early.phase) == Service.WAITING,
		"夹具确实走到了探饵（游过期按 E 不结算，测不到这一条）")
	early.strike()
	check(str(early.phase) == Service.DONE and early.last_strike() == "scared", "探饵期按键把鱼吓跑")
	check(early_results.size() == 1 and str(early_results[0].get("reason", "")) == "early", "收竿原因是 early")
	check(str(early_results[0].get("caught", "")) == "" and str(early_results[0].get("species", "")) == "",
		"提前收竿不给鱼（species 也为空：鱼没离水）")
	check(purse_of(early).bag.is_empty(), "提前收竿不入账")
	check(purse_of(early).log.is_empty(), "提前收竿不扣体力")
	check(early.recorded_count() == 0, "提前收竿不写图鉴")

	# 跑鱼：咬钩窗口内不按 = 鱼跑，不给物、不扣体力。
	var escaped = make_service()
	var escaped_results: Array = []
	escaped.resolved.connect(func(result: Dictionary): escaped_results.append(result))
	escaped.cast()
	advance_to(escaped, Service.BITING)
	check(str(escaped.phase) == Service.BITING and str(escaped.mood()) == Service.MOOD_BITE,
		"夹具确实走到了咬饵（不是被提前拒绝）")
	advance_to(escaped, Service.DONE)
	check(escaped_results.size() == 1 and str(escaped_results[0].get("reason", "")) == "escaped", "不按即跑鱼")
	check(str(escaped_results[0].get("caught", "")) == "" and str(escaped_results[0].get("species", "")) == "",
		"跑鱼不给鱼（species 为空：鱼没离水，这一片钓点必须留在水里）")
	check(purse_of(escaped).bag.is_empty() and purse_of(escaped).log.is_empty(),
		"跑鱼不入账也不扣体力")
	check(escaped.recorded_count() == 0, "跑鱼不写图鉴")

	# 背包满：整条鱼不入账（不能出现「鱼没了包也没多」）。
	var full = make_service({"reject_receive": true})
	var full_results: Array = []
	full.resolved.connect(func(result: Dictionary): full_results.append(result))
	full.cast()
	advance_to(full, Service.BITING)
	full.strike()
	advance_to(full, Service.HOLD)
	check(full_results.is_empty(), "举鱼待选期间还没结算（装不装得下要等玩家选）")
	check(full.keep(), "满包时选「收回包裹」")
	check(str(full_results[0].get("reason", "")) == "full", "装不下时原因是 full")
	check(str(full_results[0].get("caught", "")) == "", "装不下时不报「钓到了」")
	check(str(full_results[0].get("species", "")) == "",
		"装不下时鱼没离水（species 为空：这一片钓点不能被消耗）")
	check(purse_of(full).log.size() == 1, "装不下时不扣体力")
	check(full.recorded_count() == 0, "装不下不写图鉴（鱼放回海里了）")

	# 抛竿前预检：零参 can_receive 为假 / 体力见底，都必须挡在抛竿之前。
	var no_room = make_service({"can_receive": false})
	check(no_room.cast_reason() != "" and no_room.cast() != "", "背包满时抛竿被拒")
	check(str(no_room.phase) == Service.IDLE, "被拒时停在空闲，不进抛竿")
	var tired = make_service({"tired": "体力见底了"})
	check(tired.cast_reason() != "" and tired.cast() != "", "体力见底时抛竿被拒")

	# 结算那一刻体力见底：这一竿不带上来，也不入账。
	#
	# 夹具时序很重要：`tired` 必须在 cast() **之后**才打开 —— cast_reason() 也查体力，
	# 提前打开会直接拒绝抛竿，后面 advance_to(BITING) 只会超时，测不到结算那一刻。
	var tired_late = make_service()
	var late_purse := purse_of(tired_late)
	check(tired_late.cast() == "", "体力够时可以抛竿")
	advance_to(tired_late, Service.BITING)
	check(str(tired_late.phase) == Service.BITING, "夹具确实走到了咬钩（不是被提前拒绝）")
	tired_late.strike()
	advance_to(tired_late, Service.HOLD)
	late_purse.tired = "体力见底了"
	check(tired_late.keep(), "体力见底时选「收回包裹」")
	check(str(tired_late.result().get("reason", "")) == "tired", "结算时体力见底 = 这一竿不带上来")
	check(late_purse.bag.is_empty(), "体力见底这一竿不入账")
	check(tired_late.recorded_count() == 0, "体力见底这一竿不写图鉴")

	# ---- 2026-12-11：潜伏段 / 30 秒硬上限 / 鱼情档案 / 钓竿参数档 ----
	# 用户要求：「不要一下杆就有鱼跑过来，模拟一下真实的钓鱼感受。也不要太久，最慢 30 秒也要来鱼」
	# 「根据鱼的不同情况也要做不同反馈」「给后续的升级钓竿做空间」。
	#
	# (a) 节奏：落水到鱼影出现至少 lurk_min；落水到咬钩最慢也不超过 30 秒硬上限。
	var lurk_fastest := INF
	var bite_slowest := 0.0
	for _i in 60:
		var probe = make_service()
		probe.cast()
		advance_to(probe, Service.WAITING, 0.02, 400)
		var lurk := 0.0
		while str(probe.mood()) == Service.MOOD_LURK and lurk < 40.0:
			probe.tick(0.02)
			lurk += 0.02
		lurk_fastest = minf(lurk_fastest, lurk)
		var total := lurk
		while str(probe.phase) != Service.BITING and str(probe.phase) != Service.DONE and total < 40.0:
			probe.tick(0.02)
			total += 0.02
		bite_slowest = maxf(bite_slowest, total)
	check(lurk_fastest >= float(Service.ROD_BASE.lurk_min) - 0.06,
		"落水到鱼影出现至少 %.1f 秒（不要一下杆就有鱼跑过来；60 竿实测最快 %.2f 秒）"
		% [float(Service.ROD_BASE.lurk_min), lurk_fastest])
	check(bite_slowest > 6.0 and bite_slowest <= Service.ARRIVAL_BUDGET,
		"落水到咬钩最慢 %.2f 秒，不超过 30 秒硬上限（60 竿实测）" % bite_slowest)

	# (b) 30 秒硬上限**不是可调数值**：把各段拉得再长也照样到点咬钩。
	var capped = make_service()
	capped.set_rod({"lurk_min": 100.0, "lurk_max": 200.0, "pass_min": 100.0, "pass_max": 200.0,
		"nibble_min": 100.0, "nibble_max": 200.0})
	capped.cast()
	advance_to(capped, Service.WAITING, 0.02, 400)
	var capped_waited := 0.0
	while str(capped.phase) != Service.BITING and capped_waited < 40.0:
		capped.tick(0.02)
		capped_waited += 0.02
	check(str(capped.phase) == Service.BITING and capped_waited <= Service.ARRIVAL_BUDGET + 0.05,
		"升级钓竿把各段拉到 100 秒以上，30 秒硬上限照样到点咬钩（实测 %.2f 秒）" % capped_waited)
	# 写不进去：未知键忽略，类型不对的键也忽略（脏档不该让整竿抛不出去）。
	capped.set_rod({"arrival_budget": 1.0, "ARRIVAL_BUDGET": 1.0})
	var capped_rod: Dictionary = capped.rod()
	check(not capped_rod.has("arrival_budget") and not capped_rod.has("ARRIVAL_BUDGET"),
		"30 秒上限写不进钓竿档（它是给玩家的承诺，不是可调数值）")
	# 类型不符必须用**新**夹具判：capped 的 lurk_min 上一轮已经被设成 100，
	# 在它上面断言「等于 ROD_BASE」会因为它本来就该是 100 而假红。
	var dirty_rod = make_service()
	dirty_rod.set_rod({"lurk_min": "不是数字", "nibble_scare": 1, "bite_window_scale": 2.0})
	var dirty_profile: Dictionary = dirty_rod.rod()
	check(is_equal_approx(float(dirty_profile.lurk_min), float(Service.ROD_BASE.lurk_min))
		and bool(dirty_profile.nibble_scare) and is_equal_approx(float(dirty_profile.bite_window_scale), 2.0),
		"类型不对的键被忽略、其余键照常生效（lurk_min 保持 %.1f、nibble_scare 保持 true、窗口倍率改成 2.0）"
		% float(dirty_profile.lurk_min))
	# 数值键必须允许 int / float 互转：将来钓竿档若从 JSON 读进来，数字一律是 float，
	# 死卡 typeof 会让 `nibble_count_bonus`（ROD_BASE 里是 int）整档被静默忽略。
	var json_like = make_service()
	json_like.set_rod({"nibble_count_bonus": 2.0, "lurk_min": 4.0})
	var json_profile: Dictionary = json_like.rod()
	check(int(json_profile.nibble_count_bonus) == 2 and json_profile.nibble_count_bonus is int
		and is_equal_approx(float(json_profile.lurk_min), 4.0),
		"JSON 来的 float 能写进 int 键（nibble_count_bonus = 2，不会被静默忽略）")
	# 时长类强制保序：min > max 会让 randf_range 返回范围外的值。
	capped.set_rod({"lurk_min": 9.0, "lurk_max": 1.0})
	check(float(capped.rod().lurk_max) >= float(capped.rod().lurk_min),
		"钓竿档的时长类强制保序（min ≤ max）")

	# (c) 钓竿档真的改变行为：潜伏 / 游过压到 0.05 秒后照样走到探饵；
	#     「钝口不跑」的竿在探饵期按 E 不吓跑。
	var quick = make_service()
	quick.set_rod({"lurk_min": 0.05, "lurk_max": 0.05, "pass_min": 0.05, "pass_max": 0.05})
	quick.cast()
	advance_to(quick, Service.WAITING, 0.02, 400)
	check(advance_to_mood(quick, Service.MOOD_NIBBLE, 0.02, 60),
		"升级钓竿把潜伏与游过压到 0.05 秒后照样走到探饵（规则层读的是 _rod 不是常量）")
	var blunt = make_service()
	blunt.set_rod({"nibble_scare": false})
	blunt.cast()
	advance_to(blunt, Service.WAITING, 0.02, 400)
	advance_to_mood(blunt, Service.MOOD_NIBBLE, 0.02, 2000)
	blunt.strike()
	check(str(blunt.mood()) == Service.MOOD_NIBBLE and blunt.last_strike() == "ignored" and blunt.is_active(),
		"「钝口不跑」的升级竿：探饵期按 E 不吓跑，这一竿继续")

	# (d) 鱼情档案：稀有度 + 体长在物种范围内的位置 → 力气 → 各项反馈强度。
	#     只按稀有度分档，同一鱼种里破纪录的那条和最小的那条手感会完全一样。
	var temper_of := func(id: String, length: float) -> Dictionary:
		return make_service()._roll_temper(id, {"length_cm": length})
	var common_mid: Dictionary = temper_of.call("fish_salmon", 77.5)
	var common_small: Dictionary = temper_of.call("fish_salmon", 55.0)
	var common_big: Dictionary = temper_of.call("fish_salmon", 100.0)
	var legend_mid: Dictionary = temper_of.call("fish_whale_shark", 450.0)
	check(float(legend_mid.power) > float(common_mid.power) + 0.3,
		"稀有度越高力气越大（常见 %.2f → 传说 %.2f）" % [float(common_mid.power), float(legend_mid.power)])
	check(float(common_big.power) > float(common_mid.power) and float(common_mid.power) > float(common_small.power),
		"同一鱼种里体长越大力气越大（%.2f < %.2f < %.2f）"
		% [float(common_small.power), float(common_mid.power), float(common_big.power)])
	check(int(legend_mid.nibbles) > int(common_small.nibbles),
		"大鱼试探得更久（常见小鱼 %d 次 → 传说 %d 次）" % [int(common_small.nibbles), int(legend_mid.nibbles)])
	check(float(legend_mid.nibble_depth) > float(common_small.nibble_depth)
		and float(legend_mid.nibble_depth) < 1.0,
		"探饵幅度随力气变大但**恒小于咬饵的 1.0**（%.2f → %.2f）"
		% [float(common_small.nibble_depth), float(legend_mid.nibble_depth)])
	check(float(legend_mid.bite_window) < float(common_small.bite_window),
		"力气越大咬钩窗口越短（%.2f → %.2f 秒）" % [float(common_small.bite_window), float(legend_mid.bite_window)])
	check(float(legend_mid.splash) > float(common_small.splash) and float(legend_mid.wag) > float(common_small.wag)
		and float(legend_mid.shake) > float(common_small.shake),
		"水花 / 甩尾 / 浮漂抖动都随力气变大")
	# 窗口再短也有硬下限 1.2 秒 —— 再短就变成「根本没机会按」。
	var tight = make_service()
	tight.set_rod({"bite_window_scale": 0.01})
	tight.lock_catch("fish_whale_shark", 550.0)
	tight.cast()
	advance_to(tight, Service.BITING, 0.02, 2000)
	check(is_equal_approx(tight.remaining(), 1.2),
		"咬钩窗口有 1.2 秒硬下限（竿把倍率压到 0.01 也一样；实测 %.2f）" % tight.remaining())
	# 进行中的一竿不跨存档：钓竿档与鱼情档案都不进快照。
	var snap_keys: Array = make_service().to_dict().keys()
	check(not snap_keys.has("rod") and not snap_keys.has("temper"),
		"钓竿档与鱼情档案都不进存档（进行中的一竿不跨存档）")

	# 取消：任何阶段都能收，且收完能重新抛。
	var cancelled = make_service()
	cancelled.cast()
	advance_to(cancelled, Service.WAITING)
	cancelled.cancel()
	check(str(cancelled.phase) == Service.DONE and str(cancelled.result().get("reason", "")) == "cancelled",
		"取消落到 cancelled")
	cancelled.reset()
	check(str(cancelled.phase) == Service.IDLE, "reset 回到空闲")
	check(cancelled.cast() == "", "收竿后能重新抛")

	# 举鱼期不能直接再抛（鱼还在手上）；选完之后（done）不 reset 也能直接再抛。
	var again = make_service()
	again.cast()
	advance_to(again, Service.BITING)
	again.strike()
	advance_to(again, Service.HOLD)
	check(again.is_active() and again.cast() != "", "举鱼期不能再抛（cast 只接受 idle / done）")
	again.keep()
	check(str(again.phase) == Service.DONE, "选完落到 done")
	check(again.cast() == "", "结算后可直接再抛（cast 接受 DONE）")
	check(again.is_active(), "再抛后重新进入进行中")

	# 放生（用户拍板）：不进背包、不扣体力，但**图鉴照记**。
	var freed = make_service()
	var freed_results: Array = []
	freed.resolved.connect(func(result: Dictionary): freed_results.append(result))
	freed.cast()
	advance_to(freed, Service.BITING)
	freed.strike()
	advance_to(freed, Service.HOLD)
	var freed_id := str(freed.hooked())
	check(freed.release(), "举鱼期选「放生」生效")
	check(freed_results.size() == 1 and str(freed_results[0].get("reason", "")) == "released",
		"放生落到 released")
	check(str(freed_results[0].get("caught", "")) == "" and int(freed_results[0].get("amount", 0)) == 0,
		"放生不进背包")
	check(freed_id != "" and str(freed_results[0].get("species", "")) == freed_id,
		"放生仍报出这一竿的鱼种（主场景据此把这一片钓点消耗掉）")
	check(purse_of(freed).bag.is_empty() and purse_of(freed).log.is_empty(),
		"放生不入账也不扣体力")
	check(freed.recorded_count() == 1 and freed.is_recorded(freed_id)
		and bool(freed_results[0].get("first_time", false)),
		"放生也记图鉴（用户拍板），且算首次钓到")
	# 举鱼期间被强制收竿（船开动 / ESC）按放生算 —— 鱼已经出水了，不能凭空没收。
	var forced = make_service()
	forced.cast()
	advance_to(forced, Service.BITING)
	forced.strike()
	advance_to(forced, Service.HOLD)
	forced.cancel()
	check(str(forced.phase) == Service.DONE and str(forced.result().get("reason", "")) == "released",
		"举鱼期强制收竿按放生结算")
	check(purse_of(forced).bag.is_empty() and forced.recorded_count() == 1,
		"强制放生不入账，图鉴照记")

	# 区域预锁（用户要求「每个鱼的区域只能钓到一只鱼」）：抛竿前 lock_catch 定下这一竿，
	# 等待期原样用掉 —— 钓点黑影按它缩放，所以钓上来的必须就是这一条。
	var locked = make_service()
	locked.lock_catch("fish_whale_shark", 480.0)
	locked.cast()
	advance_to(locked, Service.WAITING)
	check(str(locked.hooked()) == "fish_whale_shark"
		and is_equal_approx(float(locked.hooked_spec().get("length_cm", 0.0)), 480.0),
		"区域预锁的鱼种与体长原样进入这一竿")
	check(is_equal_approx(float(locked.hooked_spec().get("weight_g", 0.0)),
		Catalog.weight_grams("fish_whale_shark", 480.0)), "预锁体长的克数按公式推算")
	# 用掉即焚：下一竿没人再锁就退回按 spot_context 现 roll。
	locked.cancel()
	locked.lock_catch("fish_sea_bass")
	locked.cast()
	advance_to(locked, Service.WAITING)
	check(str(locked.hooked()) == "fish_sea_bass" and float(locked.hooked_spec().get("length_cm", 0.0)) > 0.0,
		"只锁鱼种不锁体长：体长按物种范围现 roll")
	locked.cancel()
	# 表外 ID 等于没锁：绝不钓出表外的东西。
	locked.lock_catch("fish_nothing_at_all", 30.0)
	locked.cast()
	advance_to(locked, Service.WAITING)
	check(str(locked.hooked()) != "fish_nothing_at_all" and ids.has(str(locked.hooked())),
		"表外 ID 视为没锁：退回现 roll，永不钓出表外的东西")

	# 存档往返：rng 状态可还原，图鉴记录跟着走，脏数据不炸。
	var saved = make_service()
	saved.cast()
	advance_to(saved, Service.BITING)
	saved.strike()
	advance_to(saved, Service.HOLD)
	saved.keep()
	var saved_caught := str(saved.result().get("caught", ""))
	check(saved_caught != "" and saved.recorded_count() == 1, "存档前图鉴里有一条记录")
	var snapshot: Dictionary = saved.to_dict()
	check(int(snapshot.get("version", 0)) == 2 and snapshot.has("rng") and snapshot.has("records"),
		"to_dict 带版本 2、rng 与图鉴记录")
	var restored = make_service()
	check(restored.from_dict(snapshot), "from_dict 接受合法快照")
	check(str(restored.phase) == Service.IDLE, "读档后回到空闲（进行中的一竿不跨存档）")
	check(restored.recorded_count() == 1 and restored.is_recorded(saved_caught), "图鉴记录跟着存档往返")
	check(is_equal_approx(float(restored.record_of(saved_caught).get("best_length_cm", 0.0)),
		float(saved.record_of(saved_caught).get("best_length_cm", 0.0))), "读档后最大体长不变")
	check(restored.from_dict({}), "from_dict 容忍缺字段（可选模块）")
	check(restored.recorded_count() == 0, "空快照读进来是空图鉴")
	# 脏记录：图鉴少一条不致命，让整档拒绝加载才致命。
	# 一条非字典（整条丢掉）+ 一条字段越界（清成 0）。
	var dirty := snapshot.duplicate(true)
	dirty["records"] = {saved_caught: "不是字典", "fish_sea_bass": {"count": -3, "best_length_cm": -1.0}}
	check(restored.from_dict(dirty), "from_dict 容忍脏图鉴记录")
	check(restored.recorded_count() == 1 and int(restored.record_of("fish_sea_bass").get("count", -1)) == 0,
		"脏记录被清成 0 而非丢弃整档")
	check(Service.validate_snapshot(snapshot) == "", "快照通过校验")


# ---------------------------------------------------------------- B. 主场景
#
# 这一段只回答「主场景怎么接线」，规则本身已经在 A 段验过：
#   · 入口收窄到钓点区域（不在黑影范围内抛不了竿）；
#   · 每个区域只产一条鱼 —— 鱼真的离水之后这一片黑影整群消失；
#   · 黑影是水下剪影（不透明、不吃光照、无眼睛、无波纹），高低各档、大小按预锁的体长；
#   · 四段鱼情在主场景里真的依次出现，且只有咬饵期按 E 才提竿成功；
#   · E 提示收成一个小方块徽标；
#   · 钓线是带甩动的多段管状网格；提竿起钩上就是实体鱼；
#   · 出水后竿与线收起、单手拿鱼，头顶两枚圆按钮：收回包裹 / 放生。


func boot() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main._autosave_on = false
	main.set_process(false)
	economy = root.get_node("Economy")
	economy.set_process(false)
	main.interactor.set_process(false)
	main.cam.set_process(false)
	main.cam.follow_enabled = false


## 把相机对准角色。举鱼气泡的锚点是「角色头顶的屏幕投影」——
## 相机不跟着船走时投影会出屏，气泡会按「目标丢了」自己收起来（那不是被测行为）。
func frame_camera(point: Vector3) -> void:
	main.cam.follow_enabled = false
	main.cam.global_position = point + Vector3(0, 18, 23)
	main.cam.look_at(point + Vector3.UP)


func boat_pose(point := Vector3(400, 1.12, 400)) -> void:
	main.boat.place_at(point, 0.0)
	main.actor_controller.restore_pose({"mode": 1})
	frame_camera(main.player.global_position)


## 准备一个带真实可视 root 的钓点夹具，只用正式恢复端口。
##
## `species` / `length_cm` 是这个区域**预锁的渔获**：水下黑影按它缩放，
## 抛竿时原样交给规则层。留空表示旧档那种「没锁」的鱼群（规则层现 roll）。
func seed_school(species := "", length_cm := 0.0) -> Dictionary:
	var data: Dictionary = main.props.to_dict().duplicate(true)
	var entry := {"id": 90002, "slot": "fishing-case", "base": [406.0, 1.12, 400.0],
		"phase": 0.0, "count": 4}
	if species != "":
		entry["species"] = species
		entry["length_cm"] = length_cm
	data["schools"] = [entry]
	data["next_id"] = 90003
	main.props.from_dict(data)
	return main.props.schools[0]


## 一竿到举鱼待选为止：抛竿 → 游过 → 探饵 → 咬饵 → 提竿 → 出水。
##
## 结算（收回包裹 / 放生）**不**在这里做：举鱼期必须由玩家选，测试替玩家选
## 就测不到「两枚按钮」这条链了。返回这一竿的 resolved 记录与途中出现过的鱼情。
func play_to_hold(school: Dictionary = {}) -> Dictionary:
	var seen: Array = []
	var watcher := func(result: Dictionary): seen.append(result)
	economy.fishing.resolved.connect(watcher)
	var reason: String = main._start_fishing(school)
	check(reason == "", "主场景抛竿入口可用（%s）" % reason)
	if reason != "":
		economy.fishing.resolved.disconnect(watcher)
		return {}
	var moods := {}
	# 800 × 0.05 = 40 秒：基准竿最慢约 23 秒来鱼，留足余量。
	for _i in 800:
		var mood := str(economy.fishing.mood())
		if mood != "":
			moods[mood] = true
		if str(economy.fishing.phase) == "biting":
			break
		economy.fishing.tick(0.05)
	check(str(economy.fishing.phase) == "biting", "主场景推进到咬饵")
	check(moods.has("lurk") and moods.has("pass") and moods.has("nibble"),
		"咬饵之前依次经过潜伏 / 游过 / 探饵（实测 %s）" % str(moods.keys()))
	check(str(economy.fishing.strike()) == "landing" and economy.fishing.last_strike() == "hooked",
		"咬饵期按 E 才提竿成功")
	check(str(economy.fishing.mood()) == "thrash", "提竿后进入挣扎")
	check(advance_to(economy.fishing, "hold", 0.05, 200), "出水后进入举鱼待选")
	economy.fishing.resolved.disconnect(watcher)
	return {"seen": seen, "moods": moods}


## 气泡里的两枚圆按钮。
func choice_ids() -> Array:
	var ids: Array = []
	for entry in main.hud.world_actions.entries:
		ids.append(str((entry as Dictionary).get("id", "")))
	return ids


func scene_case() -> void:
	check(main.fishing_rig != null and is_instance_valid(main.fishing_rig), "钓具 rig 已装配")
	check(main.fishing_action != null, "钓鱼动作已注册")
	check(main.player.action_playback() is Dictionary, "动作播放控制器可用（capture 返回字典）")

	# ---- 入口守卫：不在船上 / 船在开 / 潜水中 / 不在钓点区域，一律拒绝并给原因 ----
	# 2026-12-10 起「附近没有鱼影」也是拒绝原因之一，所以先放一片鱼影再测守卫。
	var guard_school: Dictionary = seed_school()
	boat_pose()
	check(main._fishing_block_reason() == "", "停稳在船上且在钓点区域内：可抛竿")
	main.boat.set_drive(Vector2(0, -1))
	check(main._fishing_block_reason() != "", "船在航行：拒绝抛竿")
	main.boat.stop_drive()
	# 上岸必须同时给 mode 与 player 坐标 —— restore_pose 只给 mode 会走 board.execute 留在船上。
	main.actor_controller.restore_pose({"mode": 0, "player": [402.0, 1.12, 400.0]})
	check(main.actor_controller.mode() == 0, "夹具确实把人放上岸了")
	check(main._fishing_block_reason() != "", "人在岸上：拒绝抛竿")
	boat_pose()

	# 入口收窄：船心离鱼影中心超过 FISH_PICKUP_RADIUS 就抛不了竿（用户要求「进入这个区域才能钓鱼」）。
	var reach: float = main.props.FISH_PICKUP_RADIUS
	check(reach > 3.2, "钓点范围比旧捕捞半径宽（%.1f m）" % reach)
	check(main.props.nearest_school(main.boat.global_position, reach) == guard_school,
		"范围内能锁定到夹具鱼影")
	boat_pose(Vector3(400.0 + reach + 15.0, 1.12, 400.0))
	check(main.props.nearest_school(main.boat.global_position, reach).is_empty(),
		"船心离鱼影 %.0f m 之外：范围内没有鱼影" % (reach + 15.0))
	check(main._start_fishing() != "" and str(main._fishing_block_reason()).contains("鱼影"),
		"不在钓点区域内：拒绝抛竿并说明原因（%s）" % main._fishing_block_reason())
	check(not main._fishing_engaged and str(economy.fishing.phase) == "idle",
		"被拒绝的那一下不进入钓鱼状态")
	boat_pose()

	# 落水点必须是开阔水面。
	var anchor: Vector3 = main._fishing_anchor()
	check(anchor != Vector3.INF and main.navigation.is_open_water(anchor.x, anchor.z),
		"落水点落在开阔水面（%s）" % str(anchor))

	# ---- 钓点区域的水下黑影（用户要求 C）----
	var big: Dictionary = seed_school("fish_whale_shark", 480.0)
	var big_root = big.get("root")
	var big_fish: Array = big_root.fish
	check(big_fish.size() == 4, "夹具鱼群按记录重建出 4 条黑影")
	var has_ripple := false
	for child in big_root.get_children():
		if String(child.name).begins_with("SurfaceRipple"):
			has_ripple = true
	check(not has_ripple and big_root.ripple == null, "鱼群不再画波纹圈")
	var first: Node3D = big_fish[0]
	# 本测试把 main 的 _process 关了（见 boot），`_animate_population` 不会跑，
	# 所以鱼还全都堆在原点 —— 间距与朝向断言必须先自己驱动一帧才有意义。
	big_root.animate(0.0, main.props.water_surface)
	# 2026-12-10 用户要求「换成海底的做的那个鱼的模型」：网格来自 sea_fish.fbx
	# （fish_mesh_library.gd 烘焙的近景 LOD，647 面），不再是 animal_mesh 的椭球 + 三角扇。
	# 摆尾改由 fish_silhouette.gdshader 按 UV.x 脊椎参数在 GPU 上做，
	# 所以**不再有 Tail 节点**，也不再有 profile meta。
	var first_mesh := first as MeshInstance3D
	var school_mesh: ArrayMesh = SchoolMeshes.mesh(0)
	check(first_mesh != null and first_mesh.mesh == school_mesh
		and first.get_node_or_null("Tail") == null and not first.has_meta("profile"),
		"黑影用海底鱼模型（sea_fish.fbx 近景 LOD，%d 面），摆尾走着色器所以没有 Tail 节点"
		% SchoolMeshes.triangle_counts()["fish_lod0"])
	var silhouette: ShaderMaterial = first_mesh.material_override as ShaderMaterial
	check(silhouette != null and silhouette.shader != null
		and silhouette.shader.resource_path.ends_with("fish_silhouette.gdshader"),
		"黑影用专用剪影着色器（不吃光照、不给花色、不画眼睛 —— 读作影子而不是真鱼）")
	# 不透明是硬约束：水面 shader 读屏幕与深度纹理，透明物体不写深度会被整片抹掉。
	# 判据必须先剥注释 —— 着色器注释里就写着「不写 ALPHA」，直接 contains 会假阴性。
	var shader_code := silhouette.shader.code if silhouette != null and silhouette.shader != null else ""
	var stripped := ""
	for line in shader_code.split("\n"):
		var cut := line.find("//")
		stripped += (line.substr(0, cut) if cut >= 0 else line) + "\n"
	check(not stripped.contains("ALPHA") and stripped.contains("depth_draw_opaque")
		and stripped.contains("unshaded"),
		"剪影着色器不透明且不吃光照（透明会被水面 shader 整片抹掉）")
	var phases := {}
	for f in big_fish:
		phases[(f as MeshInstance3D).get_instance_shader_parameter("phase")] = true
	check(phases.size() == big_fish.size(),
		"逐条相位不同（%d 条 %d 种相位，全群共用一份材质）" % [big_fish.size(), phases.size()])
	var depths: Array[float] = []
	for motion in big_root.motions:
		depths.append(float(motion.w))
	# 用户 2026-12-10 要求「要往下挪一些，只少 3–5 米」；沉深按条分档铺开。
	check(depths.min() >= SchoolVisual.SUBMERGE_MIN - 0.001 and depths.max() <= SchoolVisual.SUBMERGE_MAX + 0.001
		and SchoolVisual.SUBMERGE_MIN >= 3.0,
		"黑影沉在浪面下 3–5 m（实测 %.2f–%.2f m）" % [depths.min(), depths.max()])
	check(depths.max() - depths.min() > 1.0,
		"高低不一样：整群沉深跨度 %.2f m（按条分档，不靠随机取样）" % (depths.max() - depths.min()))
	# 朝向：海底鱼模型吻端在 -Z（animal_mesh 是 +Z），搞反了鱼就是倒着游。
	var nose_ok := true
	for i in big_fish.size():
		var node: Node3D = big_fish[i]
		var m: Vector4 = big_root.motions[i]
		var axis_ratio := 0.72 + 0.20 * sin(m.x * 1.7)
		var heading := Vector3(-sin(m.x) * m.y, 0.0, cos(m.x) * m.y * axis_ratio)
		if heading.length() > 0.0001 and (-node.global_basis.z).dot(heading.normalized()) < 0.999:
			nose_ok = false
	check(nose_ok, "黑影吻端（-Z）朝向游动方向，不是倒着游")
	# 间距：用户要求「不要凑这么挤在一起」。判据是理论下限（体长 + 余量），
	# 不是「不叠」—— 两条鱼擦身而过也是挤。
	var min_pair := INF
	var max_body := 0.0
	for i in big_fish.size():
		max_body = maxf(max_body, (big_fish[i] as Node3D).scale.y)
		for j in range(i + 1, big_fish.size()):
			var pa: Vector3 = (big_fish[i] as Node3D).global_position
			var pb: Vector3 = (big_fish[j] as Node3D).global_position
			min_pair = minf(min_pair, Vector2(pa.x - pb.x, pa.z - pb.z).length())
	check(min_pair >= max_body + SchoolVisual.GAP_MARGIN - 0.001,
		"黑影不再挤在一起：最近 %.2f m ≥ 体长 %.2f + 余量 %.2f m"
		% [min_pair, max_body, SchoolVisual.GAP_MARGIN])
	var big_scale: float = first.scale.x
	var small_root = seed_school("fish_sea_butterfly", 4.0).get("root")
	var small_fish: Array = small_root.fish
	var small_scale: float = (small_fish[0] as Node3D).scale.x
	var ratio := big_scale / small_scale
	var expect := Geometry.shadow_scale(480.0, SchoolVisual.SIZE_SCALE) \
		/ Geometry.shadow_scale(4.0, SchoolVisual.SIZE_SCALE)
	check(absf(ratio - expect) < 0.01 and big_scale > small_scale * 2.0,
		"黑影大小按预锁体长缩放（480 cm → %.2f m，4 cm → %.2f m，比值 %.2f）"
		% [big_scale, small_scale, ratio])

	# ---- Alt 环「钓鱼」：锁定范围内最近的鱼影并抛竿 ----
	var school: Dictionary = seed_school()
	main._execute_quick_tool("fish")
	check(main._fishing_engaged, "Alt 环「钓鱼」进入钓鱼状态")
	check(str(economy.fishing.phase) != "idle", "Alt 环真的抛了竿")
	# 提示条状态由 main 每帧 _process 喂入，而本测试把 main 的 _process 关了，
	# 所以这里测仲裁函数本身（它决定那几帧该怎么喂），组件行为在下面单独测。
	check(not main._fishing_badge_visible(), "抛竿过程中不亮徽标（此时按 E 没意义）")
	main._end_fishing()
	check(not main._fishing_engaged and str(economy.fishing.phase) in ["idle", "done"], "收竿回到空闲")
	check(not main._fishing_badge_visible(), "收竿后退出只画徽标")

	# ---- 游过期按 E 没反应；探饵期按 E 把鱼吓跑 ----
	var school_pass: Dictionary = seed_school()
	check(main._start_fishing(school_pass) == "", "游过/探饵夹具抛竿成功")
	check(advance_to_mood(economy.fishing, "pass", 0.05, 600), "推进到游过")
	check(str(economy.fishing.strike()) == "waiting" and economy.fishing.last_strike() == "ignored"
		and economy.fishing.is_active(),
		"游过期按 E 没反应，鱼还在游（这一竿不结束）")
	check(advance_to_mood(economy.fishing, "nibble", 0.05, 600), "推进到探饵")
	check(economy.fishing.nibbles_left() >= 1, "探饵期至少还有一次轻点（实测 %d）" % economy.fishing.nibbles_left())
	# `_finish()` 会同步发 resolved → 主场景 `_end_fishing()` → `reset()`，
	# 所以 `strike()` 真正返回时阶段已经被复位成 idle；判「这一竿结束」要看 is_active()。
	# `_finish()` 会同步发 resolved → 主场景 `_end_fishing()` → `reset()`，
	# 所以 `strike()` 真正返回时阶段已经被复位成 idle —— 判「这一竿结束」不能看返回值，
	# 要看 `last_strike()` 与 `is_active()`。
	economy.fishing.strike()
	check(economy.fishing.last_strike() == "scared" and not economy.fishing.is_active(),
		"探饵期按 E 把鱼吓跑，这一竿白抛")
	check(main.props.schools.has(school_pass) and not main._fishing_engaged,
		"吓跑的那一竿鱼没离水：鱼影留在水里，玩家可以再试")
	# 收竿路径里有 `hud.world_actions.close(true)` 与 `player.cancel_action`；
	# 让它们在同一帧走完，后面这一竿才不会再被判成「已经抛竿了」。
	await process_frame

	# ---- 成功一竿：选「收回包裹」----
	var before: Dictionary = economy.inventory.to_dict()
	var school2: Dictionary = seed_school()
	var played: Dictionary = play_to_hold(school2)
	check((played.get("seen", []) as Array).is_empty(), "举鱼待选期间还没有结算")
	var caught := str(economy.fishing.hooked())
	check(caught != "" and Catalog.has(caught), "举在手上的就是这一竿锁定的表内鱼种（%s）" % caught)
	check(not main._fishing_press(), "举鱼期 E 归气泡，不替玩家决定收不收")
	check(not main._fishing_badge_visible(), "举鱼期不再只亮 E 徽标（按键已归气泡）")
	check(main._fishing_engaged, "举鱼期间仍占用钓鱼状态（挡住方向键与再抛）")
	check(economy.fishing.phase == "hold" and economy.fishing.hooked() != "",
		"举鱼待选不自动超时（规则层 hold 不推进）")
	for _i in 200:
		economy.fishing.tick(0.05)
	check(str(economy.fishing.phase) == "hold", "举鱼待选一直等玩家选（实测 10 秒后仍在举鱼）")
	check(economy.count(caught) == int(before.get("counts", {}).get(caught, 0)),
		"举鱼期间鱼还没进背包（结算必须等玩家选）")

	# 头顶两枚圆按钮：收回包裹 / 放生。
	main._update_fishing(0.016)
	var bubbles = main.hud.world_actions
	check(bubbles.is_open() and choice_ids() == ["keep", "release"],
		"举鱼气泡恰好两枚：收回包裹 / 放生（实测 %s）" % str(choice_ids()))
	check(bubbles.presentation == "world" and bubbles.back_action.is_valid(),
		"气泡是世界气泡，ESC 兜底为放生")
	check(bubbles.buttons.size() == 2
		and bubbles.buttons[0].custom_minimum_size == Vector2(76, 76)
		and bubbles.buttons[1].custom_minimum_size == Vector2(76, 76),
		"两枚都是 76×76 的圆按钮图标")
	check(bubbles.buttons[0].kind == "bag" and bubbles.buttons[1].kind == "fish",
		"图标分别是包裹与鱼")
	check(not str(main.hud.toast_snapshot().get("text", "")).contains("钓到")
		and not str(main.hud.toast_snapshot().get("text", "")).contains("放生"),
		"举鱼待选不弹结算文案（画面上只有鱼和两枚圆按钮）")

	bubbles.activate(0)
	await process_frame
	check(str(economy.fishing.phase) in ["idle", "done"] and not main._fishing_engaged,
		"选「收回包裹」后这一竿结束并收竿")
	check(int(economy.count(caught)) == int(before.get("counts", {}).get(caught, 0)) + 1,
		"整条鱼入账（%s）" % caught)
	check(not main.props.schools.has(school2), "每个区域只产一条鱼：这一片黑影整群消失")
	check(main._fishing_school.is_empty(), "鱼群句柄已清空，不会重复钓走")
	check(main._start_fishing() != "", "鱼影已消失的区域不能再抛第二竿")
	check(economy.fishing.is_recorded(caught), "收回包裹照记图鉴")
	check(main.pickup_progress.rewards.size() <= 1,
		"头顶只弹一条收获浮层（实测 %d）" % main.pickup_progress.rewards.size())
	check(str(main.hud.toast_snapshot().get("text", "")).contains("钓到"),
		"HUD 提示是钓鱼文案（%s）" % str(main.hud.toast_snapshot().get("text", "")))

	# ---- 放生：不进包、不扣体力，但图鉴照记（用户拍板）----
	var school_free: Dictionary = seed_school()
	check(main._start_fishing(school_free) == "", "放生夹具抛竿成功")
	check(advance_to(economy.fishing, "biting"), "放生夹具推进到咬饵")
	economy.fishing.strike()
	check(advance_to(economy.fishing, "hold", 0.05, 200), "放生夹具推进到举鱼")
	var freed := str(economy.fishing.hooked())
	var freed_before: int = economy.count(freed)
	var energy_before: float = energy_now()
	main._update_fishing(0.016)
	check(choice_ids() == ["keep", "release"], "放生夹具同样弹出两枚按钮")
	await process_frame
	bubbles.activate(1)
	check(economy.count(freed) == freed_before, "放生不进背包")
	check(energy_now() == energy_before, "放生不扣体力")
	check(economy.fishing.is_recorded(freed), "放生照记图鉴")
	check(not main.props.schools.has(school_free), "放生也算「钓过了」：这一片黑影整群消失")
	check(str(main.hud.toast_snapshot().get("text", "")).contains("放生"),
		"HUD 提示是放生文案（%s）" % str(main.hud.toast_snapshot().get("text", "")))

	# ---- 举鱼期强制收竿（船开动）按放生算 ----
	var school_boat: Dictionary = seed_school()
	check(main._start_fishing(school_boat) == "", "强制收竿夹具抛竿成功")
	check(advance_to(economy.fishing, "biting"), "强制收竿夹具推进到咬饵")
	economy.fishing.strike()
	check(advance_to(economy.fishing, "hold", 0.05, 200), "强制收竿夹具推进到举鱼")
	main._update_fishing(0.016)
	var boat_caught := str(economy.fishing.hooked())
	var boat_count_before: int = economy.count(boat_caught)
	main.boat.set_drive(Vector2(0, -1))
	main._update_fishing(0.016)
	check(not main._fishing_engaged, "船一开动就强制收竿")
	check(not main.fishing_rig.visible, "收竿后钓具隐藏")
	check(economy.count(boat_caught) == boat_count_before, "强制收竿按放生算：不进背包")
	check(economy.fishing.is_recorded(boat_caught), "强制收竿按放生算：图鉴照记")
	check(not main.props.schools.has(school_boat), "强制收竿按放生算：这一片黑影整群消失")
	boat_pose()

	# ---- 失败一竿：鱼没离水，鱼群必须留在水里 ----
	var school3: Dictionary = seed_school()
	check(main._start_fishing(school3) == "", "失败一竿夹具抛竿成功")
	for _i in 600:
		if str(economy.fishing.phase) == "biting":
			break
		economy.fishing.tick(0.05)
	for _i in 200:
		if str(economy.fishing.phase) == "done" or str(economy.fishing.phase) == "idle":
			break
		economy.fishing.tick(0.05)
	check(str(economy.fishing.phase) in ["idle", "done"], "咬饵窗口内不提竿：鱼跑了")
	check(main.props.schools.has(school3), "跑鱼后鱼群仍留在水里，玩家可以再试")

	# ---- 取消路径：ESC / 读档 / 睡觉都走 _cancel_action 或 _end_fishing，幂等 ----
	var school5: Dictionary = seed_school()
	check(main._start_fishing(school5) == "", "取消夹具抛竿成功")
	main._cancel_action()
	check(not main._fishing_engaged, "取消动作时收竿")
	main._end_fishing()
	main._end_fishing()
	check(not main._fishing_engaged, "重复收竿幂等")

	# ---- 收竿后能再抛（rig 必须被 resume 亮回来）----
	var school6: Dictionary = seed_school()
	check(main._start_fishing(school6) == "", "收竿后可以重新抛竿")
	check(main.fishing_rig.visible, "重新抛竿后钓具重新出现")
	main._end_fishing()

	# ---- 2026-12-11 用户要求：过程里的鱼模型换掉 / 不要一下杆就有鱼 / 反馈多一些 ----
	#
	# 一竿连续实跑（规则 tick + 表现采样），沿途记四件事：
	#   · 潜伏期水里有没有鱼影（必须**没有**）；
	#   · 鱼影第一次出现是在哪一段鱼情（必须是游过）；
	#   · 探饵期发过几朵水花（必须等于轻点次数）；
	#   · 徽标什么时候亮（只有探饵 / 咬饵才亮）。
	var school_lurk: Dictionary = seed_school()
	check(main._start_fishing(school_lurk) == "", "潜伏夹具抛竿成功")
	var shadow_during_lurk := false
	var first_shadow_mood := ""
	var badge_during_lurk := false
	var nibble_bursts := 0
	var nibbles_expected := 0
	var last_age := -1.0
	for _i in 1600:
		var phase_now := str(economy.fishing.phase)
		if phase_now != "casting" and phase_now != "waiting":
			break
		economy.fishing.tick(0.05)
		main.fishing_action.sample(main.player, 0.05)
		var mood_now := str(economy.fishing.mood())
		if mood_now == "lurk":
			shadow_during_lurk = shadow_during_lurk or main.fishing_rig.shadow.visible
			badge_during_lurk = badge_during_lurk or main._fishing_badge_visible()
		if first_shadow_mood == "" and main.fishing_rig.shadow.visible:
			first_shadow_mood = mood_now
		if mood_now == "nibble":
			nibbles_expected = maxi(nibbles_expected, economy.fishing.nibbles_left())
		# 水花是「重新发过」才算一次 —— burst() 把 `_age` 归零，所以拿它回退当判据。
		# 必须在推进 `_process` **之前**读，否则新发的水花读出来已经和上一帧同岁了。
		var age := float(main.fishing_rig.splash.get("_age"))
		if mood_now == "nibble" and age >= 0.0 and (last_age < 0.0 or age < last_age - 0.001):
			nibble_bursts += 1
		last_age = age
		main.fishing_rig.splash._process(0.05)
	check(not shadow_during_lurk, "潜伏期水里没有鱼影（不要一下杆就有鱼跑过来）")
	check(not badge_during_lurk, "潜伏期不亮 E 徽标（此时按 E 没反应，亮着会骗玩家去按）")
	check(first_shadow_mood == "pass", "鱼影在游过阶段出现（实测 %s）" % first_shadow_mood)
	check(nibbles_expected >= 1 and nibble_bursts == nibbles_expected,
		"每次探饵轻点都发一朵水花（%d 次轻点 → %d 朵）" % [nibbles_expected, nibble_bursts])
	check(str(economy.fishing.phase) == "biting", "潜伏夹具走到咬饵")
	check(main._fishing_badge_visible(), "咬饵期亮 E 徽标（只有这一段按 E 才算提竿成功）")
	# 鱼影与渔获是**同一个网格 + 同一份剪影材质**：两处影子不会各改各的。
	var shadow_body: Node3D = main.fishing_rig.shadow.get_node("Body")
	var shadow_fish: MeshInstance3D = shadow_body.get_node_or_null("Fish") as MeshInstance3D
	var school_first: MeshInstance3D = school_lurk.get("root").fish[0] as MeshInstance3D
	var shadow_meshes := shadow_body.find_children("*", "MeshInstance3D", true, false)
	check(shadow_fish != null and shadow_meshes.size() == 1 and shadow_fish.mesh == SchoolMeshes.mesh(0),
		"咬钩前的鱼影用海底鱼模型（sea_fish.fbx 近景 LOD），不再是 animal_mesh 的椭球拼件")
	check(shadow_fish != null and shadow_fish.material_override == school_first.material_override
		and shadow_fish.material_override == SchoolMeshes.silhouette_material(),
		"咬钩鱼影与钓点黑影拿的是**同一个材质对象**（颜色 / 着色器只有一处）")
	# 鱼影入场距离比旧版远（4.4 m → 6.5 m）：鱼是「远远出现再游过来」。
	check(ShadowScript.APPROACH_DISTANCE >= 6.0,
		"鱼影从 %.1f m 外游来（旧版 4.4 m，配合潜伏段拉远）" % ShadowScript.APPROACH_DISTANCE)
	main._end_fishing()
	await process_frame

	# 探饵时把鱼吓跑 → 收竿之后水面留一朵水花（旧版跑鱼 / 吓跑完全没有反馈）。
	# ⚠️ 场景里 `_finish()` 同步发 resolved → 主场景当场收竿并 reset，
	# 所以判「这一竿结束」不能看 phase（已经是 idle），要看 `last_strike()` 与 `is_active()`。
	var school_scare: Dictionary = seed_school()
	check(main._start_fishing(school_scare) == "", "吓跑夹具抛竿成功")
	check(advance_to_mood(economy.fishing, "nibble", 0.05, 600), "吓跑夹具推进到探饵")
	economy.fishing.strike()
	check(economy.fishing.last_strike() == "scared" and not economy.fishing.is_active(),
		"探饵期按 E 把鱼吓跑")
	check(main.fishing_rig.splash.is_bursting() and main.fishing_rig.splash.visible,
		"鱼被吓跑之后水面留一朵水花（收竿后仍可见）")
	check(main.fishing_rig.splash.get_parent() != main.fishing_rig,
		"水花不挂在 rig 下（rig 收竿隐藏会连带把它藏掉）")
	check(main.props.schools.has(school_scare), "吓跑的那一竿鱼没离水：鱼影留在水里")
	main.fishing_rig.splash.clear()
	await process_frame

	# 咬钩窗口内不提竿 → 鱼跑了，同样留一朵水花。
	var school_escape: Dictionary = seed_school()
	check(main._start_fishing(school_escape) == "", "跑鱼夹具抛竿成功")
	check(advance_to(economy.fishing, "biting"), "跑鱼夹具推进到咬饵")
	for _i in 200:
		if not economy.fishing.is_active():
			break
		economy.fishing.tick(0.05)
	check(not economy.fishing.is_active(), "咬钩窗口内不提竿：鱼跑了")
	check(main.fishing_rig.splash.is_bursting(), "鱼跑了之后水面留一朵水花")
	check(main.props.schools.has(school_escape), "跑鱼那一竿鱼没离水：鱼影留在水里")
	main.fishing_rig.splash.clear()
	await process_frame

	# ---- 2026-12-09 / 2026-12-10 用户反馈的表现修改 ----
	# 鱼竿加长加粗：v002 竿长 2.44 m，握点位置不动（手臂 IK 依赖 0.28 m 握距）。
	var rod: Node3D = main.fishing_rig.rod
	check(rod != null and str(rod.scene_file_path).contains("fishing_rod/v002"), "钓具用的是 v002 鱼竿")
	check(main.fishing_rig.tip != null and main.fishing_rig.upper != null, "v002 仍暴露弯竿关节与竿尖")
	var tip_from_grip: Vector3 = rod.global_transform.affine_inverse() * main.fishing_rig.tip.global_position
	check(tip_from_grip.y > 2.2, "竿尖沿握点 2.2 m 以上（实测 %.2f）" % tip_from_grip.y)
	var grip_span: Vector3 = rod.global_transform.affine_inverse() * main.fishing_rig.grip_left.global_position
	check(absf(grip_span.y - 0.28) < 0.005, "左手握点仍在竿上 0.28 m（IK 依赖）")
	# 钓线必须是不透明材质：透明材质不写深度，会被读屏幕深度的水面 shader 整条吃掉。
	var line_material: BaseMaterial3D = main.fishing_rig.line.material_override
	check(line_material != null and line_material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED,
		"钓线是不透明材质（透明会被水面 shader 吃掉）")
	# 用户要求「把鱼线的面增加，不用省面」：线是一根沿曲线铺的管子，不是几条直线段。
	check(RigScript.LINE_SEGMENTS >= 40 and RigScript.LINE_SIDES >= 8,
		"钓线不省面（%d 段 × %d 边）" % [RigScript.LINE_SEGMENTS, RigScript.LINE_SIDES])
	check(RigScript.LINE_WHIP_AMPLITUDE > 0.0 and RigScript.LINE_SPRING > 0.0,
		"钓线带甩动行波与弹簧阻尼控制点（甩幅 %.2f / 刚度 %.1f）"
		% [RigScript.LINE_WHIP_AMPLITUDE, RigScript.LINE_SPRING])
	# 水花与鱼影必须装上，且也是不透明材质。
	check(main.fishing_rig.splash != null and main.fishing_rig.shadow != null, "水花与鱼影已装配")
	# 节奏放慢约 50%：抛竿 / 提竿 / 窗口都拉长。
	check(Service.CAST_TIME >= 1.2 and Service.LAND_TIME >= 2.0 and Service.BITE_WINDOW >= 2.0,
		"节奏已放慢（抛 %.2f / 提 %.2f / 窗口 %.2f）" % [Service.CAST_TIME, Service.LAND_TIME, Service.BITE_WINDOW])

	# ---- 一竿实跑：验证水花 / 鱼影 / 浮漂 / 钓线这些**可见反馈**真的按阶段出现 ----
	var school7: Dictionary = seed_school()
	check(main._start_fishing(school7) == "", "实跑夹具抛竿成功")
	var saw_shadow := false
	var saw_splash := false
	var saw_line := false
	for _i in 600:
		if str(economy.fishing.phase) == "biting":
			break
		economy.fishing.tick(0.05)
		main.fishing_action.sample(main.player, 0.05)
		saw_shadow = saw_shadow or main.fishing_rig.shadow.visible
		saw_splash = saw_splash or main.fishing_rig.splash.visible
		saw_line = saw_line or main.fishing_rig.line.visible
	check(str(economy.fishing.phase) == "biting", "慢节奏下仍能在上限内走到咬钩")
	check(saw_shadow, "咬钩前水下出现鱼影")
	check(saw_splash, "落水时发过水花")
	check(saw_line, "出线后钓线可见")
	check(main.fishing_rig.line.mesh is ImmediateMesh,
		"钓线是每帧重建的 ImmediateMesh 管状网格（不是几条直线段）")
	economy.fishing.strike()
	main.fishing_action.sample(main.player, 0.05)
	check(not main.fishing_rig.shadow.visible and not main.fishing_rig.shadow.is_active(),
		"提竿一开始水下鱼影就隐藏（水面上下不能同时有两条鱼）")
	check(main.fishing_rig.catch != null and main.fishing_rig.catch.visible
		and main.fishing_rig.catch_item() != "",
		"从提竿那一刻起钩上就是实体鱼的模型")
	# 2026-12-11 用户要求「钓鱼的过程中的那个鱼的模型也要换掉」：渔获与鱼影同一套模型。
	var catch_mesh: MeshInstance3D = main.fishing_rig.catch.get_node("Fish") as MeshInstance3D
	var catch_mat := catch_mesh.material_override as ShaderMaterial if catch_mesh != null else null
	check(catch_mesh != null and catch_mesh.mesh == SchoolMeshes.mesh(0)
		and main.fishing_rig.catch.get_node_or_null("Tail") == null,
		"渔获用海底鱼模型（sea_fish.fbx 近景 LOD），摆尾走着色器所以没有 Tail 节点")
	check(catch_mat != null and catch_mat.shader != null
		and catch_mat.shader.resource_path.ends_with("fish_catch.gdshader"),
		"渔获用专用着色器（彩色 + 眼睛 + GPU 摆尾）")
	# 渔获必须**不透明**：提竿时有一截在水下被往水面拎，透明会被水面 shader 整片抹掉。
	var catch_code := catch_mat.shader.code if catch_mat != null and catch_mat.shader != null else ""
	var catch_stripped := ""
	for line in catch_code.split("\n"):
		var cut := line.find("//")
		catch_stripped += (line.substr(0, cut) if cut >= 0 else line) + "\n"
	check(not catch_stripped.contains("ALPHA") and catch_stripped.contains("depth_draw_opaque"),
		"渔获着色器不透明（透明会被水面 shader 整片抹掉）")
	check(not catch_stripped.contains("uw_common"),
		"渔获着色器不套水下雾（举在空气里的鱼不能再被染成水下青灰）")
	# 挂点：模型原点被挪到鱼嘴，动作层 place_catch 直接给「嘴在哪」。
	var bounds := SchoolMeshes.body_bounds()
	var bounds_center: Vector3 = bounds[0]
	var bounds_half: Vector3 = bounds[1]
	var expect_mouth := -Vector3(0.0, bounds_center.y, bounds_center.z - bounds_half.z)
	check(catch_mesh != null and catch_mesh.position.is_equal_approx(expect_mouth),
		"渔获网格原点挪到鱼嘴（按实测包围盒，吻端 -Z）")
	# 展示尺寸：新模型体长归一 1.0 m（旧 animal_mesh 是 0.6 m），三档跟着换算。
	check(is_equal_approx(RigScript.CATCH_MODEL_LENGTH, 1.0)
		and RigScript.CATCH_SPAN_MIN < RigScript.CATCH_DISPLAY_SPAN
		and RigScript.CATCH_DISPLAY_SPAN < RigScript.CATCH_SPAN_MAX,
		"展示尺寸按新模型体长 1 m 口径（%.2f–%.2f m，中档 %.2f）"
		% [RigScript.CATCH_SPAN_MIN, RigScript.CATCH_SPAN_MAX, RigScript.CATCH_DISPLAY_SPAN])
	check(is_equal_approx(RigScript._display_span(0.0), RigScript.CATCH_SPAN_FALLBACK)
		and is_equal_approx(RigScript._display_span(40.0), RigScript.CATCH_DISPLAY_SPAN)
		and RigScript._display_span(500.0) > RigScript._display_span(5.0),
		"体长 → 展示尺寸对数映射：未知按中档、40 cm 居中、大鱼明显更大")
	# 2026-12-11 目检近景发现第一版配色读不出分区（背 / 体侧 / 腹 / 鳍 / 眼全糊成一片纯色），
	# 根因是「全部 lighten」把 80 种偏亮的物品色一起推成近白。配色派生规则必须被测住，
	# 否则下一次还会被改回去 —— 这里直接验四色两两分得开，而不是只验「参数填了」。
	var item_db = load("res://src/inventory/item_db.gd")
	var hooked_id := str(main.fishing_rig.catch_item())
	var palette := RigScript.catch_palette(item_db.color(hooked_id))
	var p_body: Color = palette["body"]
	var p_back: Color = palette["back"]
	var p_belly: Color = palette["belly"]
	var p_fin: Color = palette["fin"]
	check(p_body.is_equal_approx(item_db.color(hooked_id)),
		"体侧色就是物品色（玩家靠它认出这是哪条鱼，派生色不改色相）")
	check(p_back.get_luminance() < p_body.get_luminance() * 0.75
		and p_body.get_luminance() < p_belly.get_luminance(),
		"背比体侧暗、腹比体侧亮（背 %.2f / 体侧 %.2f / 腹 %.2f）"
		% [p_back.get_luminance(), p_body.get_luminance(), p_belly.get_luminance()])
	# ⚠️ 阈值必须与下面「80 种全扫」那份**完全一致**（都是 0.02）。
	# 2026-12-11 第一版单条卡 0.04、全扫卡 0.02，两者不一致：「珊瑚鲷」鳍色与背色差 0.024
	# 正好夹在中间 —— 全扫放行、单条判红，而钓上它是随机的（海面池权重 1.9%），
	# 于是表现为「同一条代码有时绿有时红」的偶发失败。全扫已经覆盖当前这一条，
	# 单条再卡更严的阈值没有额外保护，只会把随机性引进测试。
	check(absf(p_fin.get_luminance() - p_body.get_luminance()) > 0.02
		and absf(p_fin.get_luminance() - p_back.get_luminance()) > 0.02,
		"鳍色与体侧、背都分得开（鳍 %.2f / 体侧 %.2f / 背 %.2f）"
		% [p_fin.get_luminance(), p_body.get_luminance(), p_back.get_luminance()])
	check(p_belly.get_luminance() < 0.97,
		"腹部提亮不到顶（%.2f；再亮就连体侧一起冲成近白）" % p_belly.get_luminance())
	# 全部 80 种鱼都要过一遍：物品色亮度跨度大（实测 140–222），只测当前这一条不够。
	var all_separated := true
	var worst := ""
	var worst_gap := INF
	for row in Catalog.all():
		var pal := RigScript.catch_palette(item_db.color(str(row.item)))
		var b: Color = pal["body"]
		var k: Color = pal["back"]
		var f: Color = pal["fin"]
		var gap := minf(absf(f.get_luminance() - b.get_luminance()),
			absf(f.get_luminance() - k.get_luminance()))
		if gap < worst_gap:
			worst_gap = gap
			worst = str(row.item)
		if gap <= 0.02 or k.get_luminance() >= b.get_luminance() * 0.9:
			all_separated = false
	check(all_separated,
		"80 种鱼的鳍色都与体侧 / 背分得开（最接近的是 %s，差 %.3f）" % [worst, worst_gap])
	check(main.fishing_rig.line.visible, "提竿全程钓线都在（线的那一头是水里的鱼）")
	check(float(main.fishing_rig.get("_whip")) > 0.0, "挣扎把钓线甩起来（甩动能量 %.2f）"
		% float(main.fishing_rig.get("_whip")))
	check(advance_to(economy.fishing, "hold", 0.05, 200), "实跑夹具推进到举鱼")
	main.fishing_action.sample(main.player, 0.05)
	check(main.fishing_rig.is_held(), "出水后竿与线收起，改成单手拿鱼")
	check(not main.fishing_rig.line.visible and not main.fishing_rig.bobber.visible,
		"单手拿鱼时钓线与浮漂都不再画")
	check(main.fishing_rig.catch != null and main.fishing_rig.catch.visible,
		"鱼仍然拿在手上")
	for _i in 10:
		main.fishing_action.sample(main.player, 0.05)
	check(not main.fishing_rig.rod.visible, "收竿过渡走完后鱼竿不再显示")
	main._end_fishing()
	check(not main.fishing_rig.visible, "收竿后钓具整体隐藏")
	check(not main.fishing_rig.shadow.visible and not main.fishing_rig.splash.visible,
		"收竿后水花与鱼影都收掉")

	# ---- 提示条组件本身：badge_only 下只能看到一个小方块徽标 ----
	var prompt = main.prompt
	var badge_size: float = float(prompt.BADGE_ONLY_SIZE)
	prompt.enabled = true
	var full_left: float = prompt._panel.offset_left
	var full_right: float = prompt._panel.offset_right
	prompt.badge_only = true
	prompt.update_from(null)
	check(prompt.visible and prompt._text.visible == false and prompt._bar.visible == false,
		"只画徽标：文字与进度条都收起")
	check(prompt._key_label.visible and prompt._key_label.text == "E", "只画徽标：屏幕上只有 E")
	check(absf(prompt._panel.offset_right - prompt._panel.offset_left - badge_size) < 0.5
		and absf(prompt._panel.offset_bottom - prompt._panel.offset_top - badge_size) < 0.5,
		"面板收成 %.0f px 见方的小图标（实测 %.0f×%.0f）" % [badge_size,
			prompt._panel.offset_right - prompt._panel.offset_left,
			prompt._panel.offset_bottom - prompt._panel.offset_top])
	check(prompt._panel.has_meta("paper_hidden") and bool(prompt._panel.get_meta("paper_hidden")),
		"奶油色的「纸」撤掉，屏幕下半幅不再被横成一条")
	prompt.badge_only = false
	prompt.shortcut = "上船"
	prompt.update_from(null)
	check(prompt._text.visible and prompt._text.text == "上船", "退出只画徽标后文字恢复")
	check(absf(prompt._panel.offset_left - full_left) < 0.01 and absf(prompt._panel.offset_right - full_right) < 0.01,
		"退出只画徽标后完整布局原样还原（不写死初值）")
	prompt.shortcut = ""
	prompt.unavailable_hint = ""
	prompt.enabled = false
	prompt.update_from(null)
	check(not prompt.visible, "提示条关闭后不再显示")


func energy_now() -> float:
	return float(economy.energy.current)


func run() -> void:
	rules_case()
	boot()
	await scene_case()
	print("[fishing] %d checks, %d failures" % [checks, failures])
	# 必须先拆场景再退出：runner 会把任何 `ERROR:` 行算作 unexpected_errors，
	# 而带着未释放的主场景退出时 Godot 会报 "resources still in use at exit"，
	# 明明 0 failures 也会被记成 FAIL。
	if is_instance_valid(main):
		main.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures > 0 else 0)
