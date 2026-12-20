extends RefCounted
## 鱼种表：钓鱼能钓到什么、概率、出没条件、体长与克数。
##
## 只有这张表是唯一来源。新鱼种加在这里 + items.json（物品定义），其余白名单
## （出货、存档校验、图标、图鉴）由本表派生，不再各处硬编码 —— 上一轮盘点出五处
## 硬编码 `["fish","vegetable",...]`，漏改任一处会让新档拒绝加载。
##
## `item` 是物品 ID，也是出货与图鉴的键；`legacy: true` 表示它由旧的「捞鱼群」
## 产出、不是本功能新增，但同样能钓上来，所以照样进出货箱。
##
## 刻意不加 class_name：本工程多数规则模块用 preload 引用，只有少数核心节点用
## class_name；新增 class_name 要重建全局类缓存，漏了那一步会直接 parse error。

const Clock := preload("res://src/time/world_clock.gd")
const TABLE := "res://assets/data/fish.json"

## 栖息地三档。判定只看「落水点离最近水阻挡物有多远」，不需要水深或离岸距离接口
## （water_navigation 只给 is_open_water，没有这两个量）。
##   · pier  栈桥边 —— 船贴着栈桥 / 平台 / 建筑停，落水点离阻挡物 < 4 m；
##   · mouth 近岸水道 —— 离阻挡物 4–14 m；
##   · sea   开阔海面 —— 离阻挡物 >= 14 m。
const HABITAT_PIER_MAX := 4.0
const HABITAT_SEA_MIN := 14.0
## 探测「离阻挡物多远」时往外走的步长与最多探几步（米）。
## 步长 1 m、最远 24 m：两个阈值（4 m / 14 m）都要分得准，步长 2 m 会把离岸 2–4 m
## 的落水点报成近岸水道，贴着栈桥停船时栈桥鱼就钓不到了。
const HABITAT_PROBE_STEP := 1.0
const HABITAT_PROBE_STEPS := 24
const HABITAT_LABELS := {"sea": "开阔海面", "mouth": "近岸水道", "pier": "栈桥边"}
const RARITY_LABELS := {"common": "常见", "uncommon": "少见", "rare": "稀有", "legend": "传说"}

static var _data: Dictionary = {}
static var _loaded := false
## `_rows` 是按表内顺序排好的解析结果（`all()` 每次深拷贝太贵，图鉴与 roll 都要遍历）。
static var _rows: Array = []


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	if not (raw is Dictionary) or not (raw.get("fish") is Array):
		push_error("鱼种表缺失或格式不对：" + TABLE)
		_data = {}
		return
	_data = raw
	_rows = []
	for row in _data.get("fish", []):
		if row is Dictionary and not str(row.get("item", "")).is_empty():
			_rows.append(row)


static func reload() -> void:
	## 测试用：改完表文件后强制重读（正常流程不会走到）。
	_loaded = false
	_rows = []
	_load()


## 全部鱼种定义，按表内顺序（也是图鉴顺序）。
static func all() -> Array:
	_load()
	var rows: Array = []
	for row in _rows:
		rows.append(row.duplicate(true))
	return rows


static func ids() -> Array[String]:
	_load()
	var result: Array[String] = []
	for row in _rows:
		result.append(str(row.item))
	return result


static func has(id: String) -> bool:
	_load()
	for row in _rows:
		if str(row.item) == id:
			return true
	return false


static func entry(id: String) -> Dictionary:
	_load()
	for row in _rows:
		if str(row.item) == id:
			return row.duplicate(true)
	return {}


## 可出货的鱼种：出货箱与存档校验共用这一份，避免两处白名单漂移。
static func shippable_ids() -> Array[String]:
	_load()
	var result: Array[String] = []
	for row in _rows:
		if bool(row.get("shippable", true)):
			result.append(str(row.item))
	return result


## 稀有度标签（图鉴与钓获提示共用）。
static func rarity_label(id: String) -> String:
	var row := entry(id)
	var label := str(row.get("rarity_label", ""))
	if label != "":
		return label
	return str(RARITY_LABELS.get(str(row.get("rarity", "")), ""))


static func habitat_label(id: String) -> String:
	var row := entry(id)
	var label := str(row.get("habitat_label", ""))
	if label != "":
		return label
	return str(HABITAT_LABELS.get(str(row.get("habitat", "")), ""))


## 鱼影档位（动森式）：`"1"`–`"6"` 特小…特大、`"thin"` 细长、`"fin"` 背鳍。
##
## 表里存的是 JSON 数字（解析成 float），直接 `str()` 会得到 `"5.0"`；
## 表现层按字符串比较档位，所以这里统一成整数写法。
static func shadow_of(id: String) -> String:
	var row := entry(id)
	var raw: Variant = row.get("shadow", "")
	if raw is float or raw is int:
		return str(int(raw))
	return str(raw)


# ------------------------------------------------------------------ 出没条件

## 落水点属于哪一档栖息地。`is_open_water` 是零参以外的唯一输入：
## 一个 `Callable(x, z) -> bool`（本项目里就是 navigation.is_open_water）。
##
## 做法：从落水点沿「背离船」的方向（由调用方给 `away`）往外探，
## 探到第一处不是开阔水面的地方就是「岸」。探不到岸就按开阔海面算。
## 为什么不探四面：栈桥 / 平台都是长条，贴着它停船时只有一侧有岸，
## 四面探测会把「贴着栈桥」误判成「开阔海面」，栈桥鱼就永远钓不到了。
static func habitat_at(x: float, z: float, away: Vector2, is_open_water: Callable) -> String:
	if not is_open_water.is_valid():
		return "sea"
	var length := away.length()
	var direction := away / length if length > 0.0001 else Vector2(0, 1)
	for step in range(1, HABITAT_PROBE_STEPS + 1):
		var reach := HABITAT_PROBE_STEP * float(step)
		var px := x + direction.x * reach
		var pz := z + direction.y * reach
		if not bool(is_open_water.call(px, pz)):
			# 第一处「不是水」就是岸：按这个距离分档。
			if reach < HABITAT_PIER_MAX:
				return "pier"
			if reach < HABITAT_SEA_MIN:
				return "mouth"
			# 14 m 开外才探到岸：玩家已经离岸够远，按开阔海面算。
			return "sea"
	return "sea"


## 原鱼种表保留月份数据。任一月出没即覆盖该季，图鉴与真实抽取共用这个判断。
const SEASON_MONTHS := {"spring":[3,4,5], "summer":[6,7,8], "autumn":[9,10,11], "winter":[12,1,2]}

static func _in_season(months: Array, season: String) -> bool:
	if not SEASON_MONTHS.has(season): return false
	if months.is_empty(): return true
	for value in months:
		if SEASON_MONTHS[season].has(int(value)): return true
	return false

static func seasons_text(months: Array) -> String:
	var seasons := PackedStringArray()
	for i in Clock.SEASONS.size():
		if _in_season(months, Clock.SEASONS[i]): seasons.append(Clock.SEASON_NAMES[i])
	return "全年" if seasons.size()==Clock.SEASONS.size() else "、".join(seasons)


## 检查旧数据的单月条件。`month` 1–12，`hour` 0–24。
##
## hours 跨零点写成「起 > 止」（如 [16, 9] = 下午四点到次日上午九点）。
static func is_available(id: String, month: int, hour: float) -> bool:
	var row := entry(id)
	if row.is_empty():
		return false
	var months: Array = row.get("months", [])
	if not months.is_empty():
		# JSON 的数字一律解析成 float，`Array.has(int)` 会因为类型不同而失配 ——
		# 必须逐个转成 int 再比，否则整张表的月份过滤会全部失效（每条鱼看起来都不出没）。
		var hit := false
		for value in months:
			if int(value) == month:
				hit = true
				break
		if not hit:
			return false
	return _within_hours(row.get("hours", []), hour)

static func _within_hours(hours: Array, hour: float) -> bool:
	if hours.size() < 2:
		return true
	var start := float(hours[0])
	var stop := float(hours[1])
	if is_equal_approx(start, stop) or (start <= 0.0 and stop >= 24.0):
		return true
	if start < stop:
		return hour >= start and hour < stop
	# 起 > 止 = 跨零点
	return hour >= start or hour < stop


## 现在这个钓点此刻能钓到的鱼种。三个条件同时生效：栖息地、月份、时段。
static func available_ids(habitat: String, month: int, hour: float) -> Array[String]:
	_load()
	var result: Array[String] = []
	for row in _rows:
		var id := str(row.item)
		if str(row.get("habitat", "sea")) != habitat:
			continue
		if not is_available(id, month, hour):
			continue
		result.append(id)
	return result


# ------------------------------------------------------------------ 体长与克数

## 体长（厘米）按物种范围 roll：偏向范围中段而不是均匀分布 ——
## 均匀分布会大量出「刚好卡在上下限」的怪值，读起来像 bug。
static func roll_length_cm(id: String, rng: RandomNumberGenerator) -> float:
	var row := entry(id)
	var span: Array = row.get("length_cm", [])
	if span.size() < 2:
		return 0.0
	var low := float(span[0])
	var high := float(span[1])
	# 两次均匀取平均 = 三角分布：峰值在中点，两端稀疏。
	var t := (rng.randf() + rng.randf()) * 0.5
	return snappedf(lerpf(low, high, t), 0.1)


## 由体长（厘米）推算克数：W(g) = weight_a * L(cm)^weight_b。
static func weight_grams(id: String, length_cm: float) -> float:
	var row := entry(id)
	if row.is_empty() or length_cm <= 0.0:
		return 0.0
	var a := float(row.get("weight_a", 0.0))
	var b := float(row.get("weight_b", 3.0))
	if a <= 0.0:
		return 0.0
	return a * pow(length_cm, b)


## 一条具体的渔获：体长 + 克数。返回 `{"length_cm": float, "weight_g": float}`。
static func roll_specimen(id: String, rng: RandomNumberGenerator) -> Dictionary:
	var length := roll_length_cm(id, rng)
	return {"length_cm": length, "weight_g": weight_grams(id, length)}


## 克数给玩家看的写法：不到 1 公斤按克，1 公斤以上按公斤（保留两位）。
static func weight_text(grams: float) -> String:
	if grams <= 0.0:
		return "—"
	if grams < 1000.0:
		return "%d 克" % roundi(grams)
	return "%.2f 公斤" % (grams / 1000.0)


static func length_text(length_cm: float) -> String:
	if length_cm <= 0.0:
		return "—"
	return "%.1f 厘米" % length_cm


# ------------------------------------------------------------------ 钓点池

## 钓点池按权重抽一条鱼。
##
## `context` 允许收窄：
##   {"only": [...]}      只在这些鱼种里抽；
##   {"exclude": [...]}   排除这些；
##   {"habitat": "sea"}   按栖息地过滤；
##   {"season": "spring"} 游戏内季节，优先于单月数据检查；
##   {"month": 1..12}     出没月份过滤；
##   {"hour": 0..24}      出没时段过滤。
## 返回物品 ID；池为空时返回 ""，调用方必须处理（不能凭空给一条不存在的鱼）。
static func roll(rng: RandomNumberGenerator, context: Dictionary = {}) -> String:
	_load()
	var only: Array = context.get("only", [])
	var exclude: Array = context.get("exclude", [])
	var habitat := str(context.get("habitat", ""))
	var season := str(context.get("season", ""))
	var has_month := context.has("month")
	var has_hour := context.has("hour")
	var month := int(context.get("month", 1))
	var hour := float(context.get("hour", 12.0))
	var pool: Array = []
	var total := 0.0
	for row in _rows:
		var id := str(row.item)
		if not only.is_empty() and not only.has(id):
			continue
		if exclude.has(id):
			continue
		if habitat != "" and str(row.get("habitat", "sea")) != habitat:
			continue
		if not season.is_empty():
			if not _in_season(row.get("months", []), season) or not _within_hours(row.get("hours", []), hour):
				continue
		elif has_month or has_hour:
			if not is_available(id, month, hour):
				continue
		var weight := float(row.get("weight", 1.0))
		if weight <= 0.0:
			continue
		pool.append([id, weight])
		total += weight
	if pool.is_empty() or total <= 0.0:
		return ""
	var ticket := rng.randf() * total
	for item in pool:
		ticket -= float(item[1])
		if ticket <= 0.0:
			return str(item[0])
	return str(pool[pool.size() - 1][0])
