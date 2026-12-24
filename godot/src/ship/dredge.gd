extends RefCounted
## Transient hook timing. ShipService alone commits the catch and daily limit.
const LENGTH := {"drop":3.5, "lift":2.4, "miss":1.0, "open":0.9}
const TOLERANCE := 0.095
const HINT := {"drop":"金区按 E 收钩", "lift":"正在收缆…", "miss":"落空了，正在收钩",
	"locked":"E 打开旧箱", "open":"正在开箱…"}
var phase := ""
var region := ""
var day := 0
var target := 0.0
var progress := 0.0
var caught := 0.0
var rating := ""
var payout := {}
var destination := ""
var blocked := false

func begin(area: String, today: int) -> void:
	region = area
	day = today
	target = 0.46 + float(("%s/%d" % [area,today]).hash() % 401) * 0.001
	phase = "drop"
	progress = 0.0
	rating = ""
	payout = {}
	destination = ""
	blocked = false

func advance(delta: float) -> void:
	if not LENGTH.has(phase): return
	progress = clampf(progress + delta / LENGTH[phase],0.0,1.0)
	if progress < 1.0: return
	match phase:
		"drop": hook()
		"miss": phase = ""
		"lift": phase = "locked"

func hook() -> void:
	if phase != "drop": return
	caught = progress
	progress = 0.0
	var error := absf(target - caught)
	if error > TOLERANCE:
		phase = "miss"
		return
	phase = "lift"
	rating = "正中" if error <= TOLERANCE * 0.30 else "挂住了"
	var seed_id := ("%d-%s" % [day,region]).hash()
	var salvage := ["wood","parts","rope","glass"]
	var first: String = salvage[seed_id % 4]
	var second: String = salvage[(seed_id + 1 + (seed_id / 4) % 3) % 4]
	payout[first] = 2 if region == "home_seabed" else 3
	payout[second] = 1 + (seed_id / 12) % 2
	if rating == "正中": payout["shell"] = 2

func snapshot() -> Dictionary:
	if phase == "": return {}
	var depth := 0.0
	if phase == "drop": depth = progress
	if phase in ["lift","miss"]: depth = caught * (1.0 - progress)
	var hint: String = HINT[phase]
	if blocked: hint = "空间不足，Esc 整理后再捞"
	if phase == "open" and progress >= 1.0: hint = "已放入%s   E 收好" % destination
	return {"phase":phase, "target":target, "width":TOLERANCE, "progress":progress,
		"depth":depth, "hint":hint, "rating":rating, "reward":payout.duplicate() if phase == "open" else {}}
