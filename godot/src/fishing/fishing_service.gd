extends RefCounted
## 钓鱼规则：一次抛竿的完整流程与收获结算。
##
## 状态机只管「现在到哪一步」和「这一竿钓到什么」，不碰世界、相机、输入或 UI。
## 表现层（手臂、浮漂、钓线、鱼影）由 fishing_action.gd / fishing_rig.gd 读这里的
## 阶段、鱼情与进度自己去摆姿势 —— 与 rowing 的「规则归 Boat、表现归 rig」同一分层。
##
## 鱼情四段（2026-12-10 用户要求，参考动物之森）：
##   1 游过 pass   —— 鱼影从远处游向浮漂，还在路上；
##   2 探饵 nibble —— 凑到浮漂边一下一下地试探，浮漂只是轻点；
##   3 咬饵 bite   —— 浮漂整个沉下去，**只有这一段按 E 才算提竿成功**；
##   4 挣扎 thrash —— 被线拎着出水，一路扑腾（纯表现，不再要按键）。
## 探饵时按 E = 把鱼吓跑，这一竿白抛；游过阶段按 E = 没反应（鱼还没看到饵）。
##
## 举鱼待选：出水后进入 hold，玩家选「收回包裹」或「放生」：
##   · 收回包裹 —— 原子入账 + 扣体力；
##   · 放生     —— 不进包、不扣体力，**图鉴照记**（用户拍板）；
##   · 举鱼期间强制收竿（船开动 / ESC）按放生算。
##
## 结算端口与 FisheryModel 同构：
##   · 原子入账 `receive_all`（整条鱼一次进包，装不下就零入账）；
##   · 体力只在**收回包裹那条路**上扣，钓空 / 跑鱼 / 放生都不白掉体力。
##
## 鱼种表用 preload 而非 class_name —— 与本工程多数规则模块一致，
## 新增 class_name 要重建全局类缓存，漏了那一步会直接 parse error。
const FishCatalog = preload("res://src/fishing/fish_catalog.gd")

signal changed
## 一竿结束（无论成败）时发出；`caught` 为空表示没有鱼进背包。
signal resolved(result: Dictionary)

const IDLE := "idle"
const CASTING := "casting"
const WAITING := "waiting"
const BITING := "biting"
const LANDING := "landing"
## 渔获已出水、举在手上等玩家选「收回包裹 / 放生」。不自动超时。
const HOLD := "hold"
const DONE := "done"

## 鱼情四段。`phase` 回答「现在到哪一步」，`mood` 回答「鱼此刻在干什么」。
## 两轴分开是刻意的：phase 集合保持稳定（存档、测试、表现层的阶段分支都按它走），
## 鱼情只往下细分 `waiting` 与 `landing` 两段。
const MOOD_NONE := ""
const MOOD_PASS := "pass"
const MOOD_NIBBLE := "nibble"
const MOOD_BITE := "bite"
const MOOD_THRASH := "thrash"
const MOOD_HOLD := "hold"

## 各阶段时长（秒）。抛竿与提竿是固定动作，其余随机。
##
## 2026-12-09 用户要求整体节奏放慢约 50%：原先 CAST 0.9 / LAND 1.5 / 窗口 1.6 / 等待 1.8–5.5
## 一竿下来只有 4–8 秒，抛竿动作一闪而过看不清。现在抛竿 1.35、提竿 2.25、窗口 2.4。
const CAST_TIME := 1.35
const LAND_TIME := 2.25
## 咬钩后可提竿的窗口。给足反应时间，仍要按一下。
const BITE_WINDOW := 2.4
## 游过：鱼影从远处游到浮漂边的时长。
const PASS_MIN := 2.2
const PASS_MAX := 4.5
## 探饵：每次轻点的时长与次数。次数随机 —— 玩家必须等到浮漂整个沉下去才按，
## 看到轻点就按会把鱼吓跑，这是这一竿唯一的技巧点。
const NIBBLE_MIN := 0.85
const NIBBLE_MAX := 1.55
const NIBBLE_COUNT_MIN := 1
const NIBBLE_COUNT_MAX := 3

var phase := IDLE
var _mood := MOOD_NONE
var _left := 0.0
var _span := 1.0
var _nibbles_left := 0
var _hook_id := ""
## 这一竿咬钩时锁定的具体渔获（体长 + 克数）。与 _hook_id 同生共死。
var _hook_spec := {}
## 钓点区域预先定好的渔获（每个鱼群区域只产一条鱼 —— 用户 2026-12-10 要求）。
## 主场景抛竿前经 `lock_catch()` 交进来，进入等待期时用掉即焚。
var _locked_id := ""
var _locked_length_cm := 0.0
var _last_strike := ""
var _result := {}
var _busy := false
var _rng := RandomNumberGenerator.new()
var ports: Dictionary = {}
## 钓点上下文：{"only":[...], "exclude":[...], "habitat":"sea", "month":1, "hour":12.0}
## 交给 FishCatalog.roll 收窄鱼池；主场景每竿抛竿前按落水点与时钟填好。
## 只在区域没有预锁渔获时用（区域有锁定时这条鱼已经存在了，不再按此刻的时钟过滤）。
var spot_context: Dictionary = {}
## 图鉴记录：{鱼种ID: {"count": 钓到几条, "best_length_cm": 最大体长, "best_weight_g": 最大克数}}。
## 由 `record` 端口之外的 `record` 回调维护 —— 这里只存，进出都走 to_dict / from_dict。
var records: Dictionary = {}


func configure(boundary: Dictionary) -> void:
	for key in ["receive_all", "energy_reason", "energy_spend"]:
		assert(boundary.has(key) and boundary[key].is_valid(), "Missing fishing port: " + key)
	ports = boundary.duplicate()
	if ports.has("seed"):
		_rng.seed = int(ports.seed)


func is_busy() -> bool:
	return _busy


func is_active() -> bool:
	return phase != IDLE and phase != DONE


## 现在能不能开始抛竿。空串表示能，否则是给玩家看的原因。
##
## `can_receive` 必须是**零参**端口（"任意一条鱼能不能进包"）—— 抛竿时还不知道会钓到什么，
## 没法像渔场那样预检具体物品。绝不能把 `inventory.can_add` 直接接过来：它要 `(id, amount)`，
## 这里无参调用会直接抛参数数量错误。真正的原子保证在 `_settle_keep()` 的 `receive_all`，
## 这道预检只为提前给玩家一句提示。
func cast_reason() -> String:
	if ports.is_empty():
		return "渔具还没准备好"
	if phase != IDLE and phase != DONE:
		return "已经抛竿了"
	if ports.has("can_receive") and not bool(ports.can_receive.call()):
		return "背包已满，先把物品存入仓库"
	if ports.has("energy_reason"):
		var tired: String = str(ports.energy_reason.call("fishing"))
		if tired != "":
			return tired
	return ""


## 抛竿前把「这个区域只能钓到的那一条」定下来。
##
## 鱼群区域的水下黑影在生成时就按这条鱼的体型与体长缩放（用户要求黑影大小按能钓上的鱼设计），
## 所以这条鱼必须在抛竿之前就定，不能等咬钩时才 roll。传空串表示区域没有预锁，
## 规则层退回按 `spot_context` 现 roll（旧存档的鱼群没有预锁字段时走这条路）。
func lock_catch(id: String, length_cm := 0.0) -> void:
	_locked_id = id if FishCatalog.has(id) else ""
	_locked_length_cm = maxf(length_cm, 0.0)


## 抛竿。成功返回空串，失败返回原因。
func cast() -> String:
	var blocked := cast_reason()
	if blocked != "":
		return blocked
	_busy = true
	_result = {}
	_hook_id = ""
	_hook_spec = {}
	_nibbles_left = 0
	_mood = MOOD_NONE
	_last_strike = ""
	phase = CASTING
	_left = CAST_TIME
	_span = CAST_TIME
	changed.emit()
	return ""


## 玩家按 E。返回这一下之后的阶段；这一下算不算数看 `last_strike()`。
##
##   · 游过：鱼还没看到饵，按了没反应（不结束这一竿）；
##   · 探饵：鱼被吓跑，这一竿白抛（reason = early）；
##   · 咬饵：提竿成功，进入挣扎与出水；
##   · 其余阶段：原样返回，交给主场景的按键路由。
func strike() -> String:
	if phase == WAITING:
		if _mood == MOOD_NIBBLE:
			_last_strike = "scared"
			_finish({"caught": "", "reason": "early"})
			return phase
		_last_strike = "ignored"
		return phase
	if phase == BITING:
		_last_strike = "hooked"
		phase = LANDING
		_mood = MOOD_THRASH
		_left = LAND_TIME
		_span = LAND_TIME
		changed.emit()
		return phase
	_last_strike = ""
	return phase


## 上一次按 E 的结果：`"hooked"` 提竿成功 / `"scared"` 把鱼吓跑 / `"ignored"` 没反应 / 空串没按过。
func last_strike() -> String:
	return _last_strike


## 举鱼时选「收回包裹」。只有 hold 阶段有效。
func keep() -> bool:
	if phase != HOLD:
		return false
	_settle_keep()
	return true


## 举鱼时选「放生」。不进背包、不扣体力，但图鉴照记。
func release() -> bool:
	if phase != HOLD:
		return false
	_settle_release()
	return true


func tick(delta: float) -> void:
	# hold 刻意不推进：举鱼期间一直等玩家选（用户拍板不自动超时）。
	if phase == IDLE or phase == DONE or phase == HOLD:
		return
	if not is_finite(delta) or delta <= 0.0:
		return
	_left = maxf(_left - delta, 0.0)
	if _left > 0.0:
		return
	match phase:
		CASTING:
			_begin_wait()
		WAITING:
			if _mood == MOOD_PASS:
				_begin_nibble()
			elif _nibbles_left > 1:
				_nibbles_left -= 1
				_span = _rng.randf_range(NIBBLE_MIN, NIBBLE_MAX)
				_left = _span
				changed.emit()
			else:
				_nibbles_left = 0
				phase = BITING
				_mood = MOOD_BITE
				_left = BITE_WINDOW
				_span = BITE_WINDOW
				changed.emit()
		BITING:
			# 窗口内没提竿：鱼跑了。
			_finish({"caught": "", "reason": "escaped"})
		LANDING:
			_begin_hold()


func _begin_wait() -> void:
	phase = WAITING
	_mood = MOOD_PASS
	_span = _rng.randf_range(PASS_MIN, PASS_MAX)
	_left = _span
	_nibbles_left = 0
	# 鱼种与体长在**进入等待期**就定下来，而不是咬钩那一刻：
	# 咬钩前水下的鱼影要按这一竿的体型和体长缩放（玩家靠影子大小判断这条大不大），
	# 而影子在等待期一开始就要出现。放在咬钩时才 roll 会让影子与渔获对不上。
	if _locked_id != "":
		_hook_id = _locked_id
		if _locked_length_cm > 0.0:
			# 区域已经把这条鱼的体长定死了（黑影按它缩放），克数照公式推。
			_hook_spec = {"length_cm": _locked_length_cm,
				"weight_g": FishCatalog.weight_grams(_hook_id, _locked_length_cm)}
		else:
			_hook_spec = FishCatalog.roll_specimen(_hook_id, _rng)
	else:
		_hook_id = FishCatalog.roll(_rng, spot_context)
		_hook_spec = FishCatalog.roll_specimen(_hook_id, _rng) if _hook_id != "" else {}
	# 用掉即焚：下一竿如果没人再锁，就退回按 spot_context 现 roll。
	_locked_id = ""
	_locked_length_cm = 0.0
	changed.emit()


func _begin_nibble() -> void:
	_mood = MOOD_NIBBLE
	_nibbles_left = _rng.randi_range(NIBBLE_COUNT_MIN, NIBBLE_COUNT_MAX)
	_span = _rng.randf_range(NIBBLE_MIN, NIBBLE_MAX)
	_left = _span
	changed.emit()


func _begin_hold() -> void:
	phase = HOLD
	_mood = MOOD_HOLD
	_left = 0.0
	_span = 1.0
	changed.emit()


func progress() -> float:
	return clampf(1.0 - _left / maxf(_span, 0.001), 0.0, 1.0)


func remaining() -> float:
	return _left


## 鱼此刻在干什么（游过 / 探饵 / 咬饵 / 挣扎 / 举鱼）。表现层按它摆鱼影与浮漂。
func mood() -> String:
	return _mood


## 还剩几次探饵轻点（含正在进行的那一次）。
func nibbles_left() -> int:
	return _nibbles_left


## 浮漂该下沉多少（0..1）。
##   · 咬饵：整个沉下去（1.0）—— 这是玩家唯一该按 E 的信号；
##   · 探饵：每次轻点只沉一小半，起来后等下一次；
##   · 游过：随波轻微起伏；
##   · 挣扎：随出水逐步收起。
func bob_depth() -> float:
	if phase == BITING:
		return 1.0
	if phase == LANDING:
		return 1.0 - progress()
	if phase == WAITING:
		if _mood == MOOD_NIBBLE:
			# 每次轻点一个半正弦脉冲：后半段沉下去、末尾回弹。幅度只有咬饵的四成。
			var pulse := sin(clampf((progress() - 0.45) / 0.55, 0.0, 1.0) * PI)
			return 0.42 * pulse
		return 0.18 * sin(progress() * TAU * 1.5) + 0.12
	return 0.0


## 挣扎强度（0..1）。出水瞬间最猛，越往上提越弱；表现层拿它驱动甩尾与钓线甩动。
func thrash() -> float:
	if phase != LANDING:
		return 0.0
	return 1.0 - 0.55 * progress()


## 这一竿当前锁定的鱼（抛竿结束进入等待期后就有），用于表现层做渔获模型与鱼影。
##
## 等待期就暴露是刻意的：鱼影在等待期出现，要按这一竿的鱼种体型与体长缩放。
## 玩家在等待期看不到任何暴露鱼种的东西（影子是剪影），所以不构成剧透。
## hold 阶段仍然返回：举在手上的就是这条鱼，放生 / 收回包裹之后才清掉。
func hooked() -> String:
	return _hook_id if phase in [WAITING, BITING, LANDING, HOLD] else ""


## 这一竿锁定的具体渔获（体长 + 克数），等待期起就有。
func hooked_spec() -> Dictionary:
	return _hook_spec.duplicate(true) if phase in [WAITING, BITING, LANDING, HOLD] else {}


func result() -> Dictionary:
	return _result.duplicate(true)


## 图鉴：这条鱼钓到过吗。
func is_recorded(id: String) -> bool:
	return records.has(id)


## 图鉴：这条鱼的记录（没钓到过返回空字典）。
func record_of(id: String) -> Dictionary:
	var row: Variant = records.get(id, {})
	return (row as Dictionary).duplicate(true) if row is Dictionary else {}


## 图鉴已解锁几种 / 共几种。
func recorded_count() -> int:
	return records.size()


## 强制收竿。举鱼期间（船开动 / ESC）按放生算 —— 鱼已经出水了，不能凭空没收。
func cancel() -> void:
	if phase == IDLE:
		return
	if phase == HOLD:
		_settle_release()
		return
	_finish({"caught": "", "reason": "cancelled"})


## 举鱼选「收回包裹」：体力预检 → 原子入账 → 扣体力 → 记图鉴。
func _settle_keep() -> void:
	var caught := _hook_id
	if caught == "":
		_finish({"caught": "", "reason": "empty"})
		return
	if ports.has("energy_reason"):
		var tired: String = str(ports.energy_reason.call("fishing"))
		if tired != "":
			_finish({"caught": "", "reason": "tired", "message": tired})
			return
	# 原子入账：装不下就整条不入，不能出现「鱼没了但包也没多」。
	var accepted: Variant = ports.receive_all.call({caught: 1})
	if not (accepted is bool) or not accepted:
		_finish({"caught": "", "reason": "full", "message": "背包已满，鱼放回海里了"})
		return
	if ports.has("energy_spend"):
		ports.energy_spend.call("fishing")
	_finish(_caught_result(caught, "caught", 1))


## 举鱼选「放生」：不进背包、不扣体力，图鉴照记（用户拍板）。
func _settle_release() -> void:
	var caught := _hook_id
	if caught == "":
		_finish({"caught": "", "reason": "empty"})
		return
	_finish(_caught_result(caught, "released", 0))


## 记图鉴并拼结算结果。`caught` 为空串表示这条鱼没有进背包（放生）。
func _caught_result(id: String, reason: String, amount: int) -> Dictionary:
	# 图鉴记录只在渔获真的到手之后写：跑鱼 / 抛空不能把鱼记进图鉴。
	var record := _note_record(id, _hook_spec)
	if ports.has("record"):
		ports.record.call(id, record)
	return {"caught": id if amount > 0 else "", "species": id, "reason": reason, "amount": amount,
		"length_cm": float(record.get("length_cm", 0.0)),
		"weight_g": float(record.get("weight_g", 0.0)),
		"first_time": bool(record.get("first_time", false)),
		"new_best": bool(record.get("new_best", false))}


## 记一笔图鉴：条数 +1，体长 / 克数各取历史最大。
## 返回这一笔的结果（`first_time` 首次钓到，`new_best` 刷新了体长或克数纪录）。
func _note_record(id: String, specimen: Dictionary) -> Dictionary:
	var length := float(specimen.get("length_cm", 0.0))
	var grams := float(specimen.get("weight_g", 0.0))
	var had := records.has(id)
	var row: Dictionary = records.get(id, {}) if had else {}
	var first_time := not had
	var new_best := false
	if first_time:
		row = {"count": 0, "best_length_cm": 0.0, "best_weight_g": 0.0}
	row["count"] = int(row.get("count", 0)) + 1
	# 体长与克数各判各的：克数刷新而体长没刷新也算破纪录（同一鱼种体长与克数不是
	# 严格单调 —— 两次 roll 体长更短但更肥的鱼，克数完全可能更大）。
	if length > float(row.get("best_length_cm", 0.0)):
		row["best_length_cm"] = length
		new_best = true
	if grams > float(row.get("best_weight_g", 0.0)):
		row["best_weight_g"] = grams
		new_best = true
	records[id] = row
	return {"length_cm": length, "weight_g": grams, "first_time": first_time, "new_best": new_best and not first_time}


func _finish(result: Dictionary) -> void:
	_result = result.duplicate(true)
	phase = DONE
	_mood = MOOD_NONE
	_left = 0.0
	_span = 1.0
	_nibbles_left = 0
	_hook_id = ""
	_hook_spec = {}
	_busy = false
	changed.emit()
	resolved.emit(_result.duplicate(true))


## 表现层把「举鱼」演完之后调它回到空闲；也可以直接留着 DONE 等下一次 cast()。
func reset() -> void:
	if phase == DONE:
		phase = IDLE
		_result = {}
		changed.emit()


func to_dict() -> Dictionary:
	# version 2：加了图鉴记录。旧档（version 1）没有 `records`，读进来按空图鉴起步。
	# 鱼情四段与举鱼待选都不进存档（只存 rng 与图鉴），所以不需要再升版本。
	return {"version": 2, "rng": str(_rng.state), "records": records.duplicate(true)}


func from_dict(data: Dictionary) -> bool:
	if data.has("rng") and str(data.rng).is_valid_int():
		_rng.state = int(str(data.rng))
	records = {}
	var saved: Variant = data.get("records", {})
	if saved is Dictionary:
		for id in saved:
			var row: Variant = saved[id]
			# 脏数据直接跳过：图鉴少一条不致命，让整档拒绝加载才致命。
			if not (row is Dictionary):
				continue
			records[str(id)] = {
				"count": maxi(0, int(row.get("count", 0))),
				"best_length_cm": maxf(0.0, float(row.get("best_length_cm", 0.0))),
				"best_weight_g": maxf(0.0, float(row.get("best_weight_g", 0.0))),
			}
	return true


static func validate_snapshot(_data: Dictionary) -> String:
	return ""
