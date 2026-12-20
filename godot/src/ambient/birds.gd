extends Node3D
## Flock placement only. The bird prefab owns its visual and motion.
const Bird = preload("res://scenes/decorations/animals/bird.tscn")
## 烘焙 baseY 是 Three 原型的坐标（5.8~9.2），搬进 Godot 要抬到屋顶之上。
## 原先抬 12 → 整群飞在 18.8~21.2 m，比屋顶（实测 11.84）高 7 m，实机像贴着画面上沿。
## 改成 8.5 → 14.3~17.7 m 时太阳房屋脊还是 11.84 m；2026-12-18 实测阳光房
## 最高点已到 15.83 m，8.5 会让最低几只穿进屋顶。抬到 13.2 → 19.0~22.4 m，
## 最低轨迹点对 15.83 m 屋脊仍留 1 m 以上净空（decorations 屋顶 +1 m 断言）。
@export var altitude_offset := 13.2
## 海鸥只在白天飞：06:00 出现，过了 18:00 整群收掉。
##
## 只读 WorldClock 的小时，不存第二份时间、不碰日程规则 —— 鸟是装饰，
## 不该有自己的闹钟。18:00 之后海面只剩船灯与水面，这也是「过了 6 点不再出现」
## 的字面口径（傍晚六点，不是清晨六点）。
const FIRST_HOUR := 6.0
const LAST_HOUR := 18.0
var _birds: Array = []
var _hour := -1.0
## 上一次真正应用的可见状态。三态：-1 = 还没应用过（build 之后第一次 set_hour 必生效）。
##
## 不能初始成 false：`build()` 把根节点设成可见（新局默认白天），
## 若读档刚好停在 19:00，第一次 `set_hour(19)` 算出 shown=false，
## 与初值 false 相等就被当成"状态没变"提前返回 —— 鸟群留在可见。
var _shown := -1
## 室内抑制（见 `set_interior_hidden`）。房间是室内，海鸥不该飞进来。
var suppressed := false
func build() -> void:
	for child in get_children(): child.free()
	_birds.clear()
	var data: Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/baked/birds.json"))
	for i in data.size():
		var b: Dictionary=data[i]
		var bird=Bird.instantiate()
		bird.baked_variant=i
		bird.name="Bird%02d" % i;bird.instance_id="surface/bird/%02d" % i
		bird.flight_center=Vector3(b.center[0],0,b.center[2]);bird.radius=Vector2(b.radiusX,b.radiusZ)
		bird.flap_speed=float(b.flapSpeed)
		bird.altitude=float(b.baseY)+altitude_offset;bird.speed=float(b.speed);bird.phase=float(b.phase)
		# 羽色/形体/体型轮换，让常驻家园上空的老鸥群也分出几种。
		bird.plumage = ["white", "silver", "cream", "storm", "white", "rose", "charcoal"][i % 7]
		bird.shape = ["gull", "glider", "gull", "tern", "gull", "petrel", "glider"][i % 7]
		bird.wing_scale = [1.0, 1.08, 0.92, 0.98, 1.12, 1.02, 0.95][i % 7]
		add_child(bird)
		_birds.append({"root":bird})
	# build 是「重建整群」，不是「现在是白天」：室内抑制仍然有效。
	visible = not suppressed
	_shown = -1
	# build() 之后若已经有时刻，立刻按它定位一次：19:00 读档不该先闪一群鸟。
	if _hour >= 0.0: set_hour(_hour)
## 按时段收起/放出整群。
##
## 隐藏用**根节点的 visible + 子节点停止 process**，不是只改可见性：
## 只改 visible 的话每只鸟还在算 `sample()`（十二次三角与矩阵），夜里白跑一整晚；
## 停掉 process 后重新出现会从冻结相位接着飞，不会瞬移。
func set_hour(hour: float) -> void:
	_hour = hour
	var shown := 1 if (hour >= FIRST_HOUR and hour < LAST_HOUR) else 0
	if shown == _shown: return
	_shown = shown
	_apply(shown == 1)


## 室内抑制。房间是室内，海鸥不该飞进来。
##
## **只靠「进屋时把节点藏起来」不够**：`set_hour` 在时段切换时会直接把
## `visible` 设回去，而它写在 `_shown` 里的状态并不知道有人在外面动过
## `visible`。于是「在屋里睡一觉到天亮」这一条路径 ——
## 进屋（藏）→ 睡到次日 06:00（`set_hour(6)` 发现 0→1）→ 鸟群又被点亮 ——
## 就会有一群海鸥穿过卧室。这是 2026-11-06 用户截图里那几个白色剪影的真身。
##
## 房间控制器在进屋/出门时调这个接口，名字写成 `set_interior_hidden`
## 是为了让任何「按时段自动显示」的环境节点都能用同一句话接进来。
func set_interior_hidden(hidden: bool) -> void:
	if suppressed == hidden: return
	suppressed = hidden
	_apply(is_flying_hour())


func _apply(shown: bool) -> void:
	var live := shown and not suppressed
	visible = live
	for entry in _birds:
		var bird: Node = entry["root"]
		if is_instance_valid(bird): bird.set_process(live)
func is_flying_hour() -> bool:
	return _hour >= FIRST_HOUR and _hour < LAST_HOUR
