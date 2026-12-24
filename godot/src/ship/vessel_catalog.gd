extends RefCounted
## 船的固定规格和读档边界。船级只表示建造经历，不能代替当前船。
const DB = preload("res://src/inventory/item_db.gd")
const BASE := ["skiff", "sail", "work"]
const SPECIAL := ["swift", "storm", "cargo"]
# X is beam, Z is length. Keep seat height and waterline constant.
const SIZE := {"skiff":Vector3.ONE, "sail":Vector3(1.02,1,1.06),
	"work":Vector3(1.12,1,1.16), "swift":Vector3(0.82,1,0.87),
	"storm":Vector3(1.0,1,1.64), "cargo":Vector3(1.74,1,2.20)}
const HANDLING := {"skiff":"用力划桨", "sail":"握舵收帆绳", "work":"双杆操纵", "swift":"俯身压把", "storm":"迎浪稳舵", "cargo":"双手转舵"}
const GEAR := {
	"winch":{"title":"手绞盘","note":"打捞距离 +2 米","source":"sail"},
	"fin":{"title":"减摇器","note":"剩余风浪影响减少 25%","source":"work"},
	"motor":{"title":"副推进器","note":"航速 +8%","source":"swift"}
}
const MEALS := {"vegetable":6, "tomato":8, "pumpkin":12}
const SHIPS := {
	"skiff":{"title":"屋前木舟","story":"家门口的短桨，慢慢划，刚好看清水下的街。","range_m":300.0,"speed":1.0,"resistance":0.0,"cruise":false,"capacity":0,"racks":0,"cost":{}},
	"sail":{"title":"双舷帆舟","story":"给两舷补上靠木，挂张帆。顺手给你配把手绞盘，捞木头省力。","range_m":1000.0,"speed":1.0,"resistance":0.15,"cruise":false,"capacity":12,"racks":1,"cost":{"coins":25,"wood":6,"parts":4,"rope":2}},
	"work":{"title":"远航工作船","story":"停稳按 G 放钩，看准金线按 E 捞箱子。给你装好双杆，再配个减摇器。","range_m":2200.0,"speed":1.15,"resistance":0.45,"cruise":true,"capacity":24,"racks":2,"cost":{"coins":60,"wood":10,"parts":8,"rope":4}},
	"swift":{"title":"逐风快艇","story":"六百米外的浪标你都见过了。换双机，天黑前还能多跑一趟。副推进器也归你。","range_m":2200.0,"speed":2.0,"resistance":0.2,"cruise":true,"capacity":12,"racks":1,"cost":{"coins":90,"wood":6,"parts":14,"rope":3}},
	"storm":{"title":"守潮救援艇","story":"那回浪都打进舷里了吧？去东边的深海巨沟，得靠这艘尖头救援艇顶着暴风雨走。","range_m":2200.0,"speed":1.2,"resistance":0.95,"cruise":true,"capacity":30,"racks":2,"cost":{"coins":100,"wood":12,"parts":12,"rope":6}},
	"cargo":{"title":"丰仓补给船","story":"看你往舱里码了好几层。给你造艘双浮筒房船，停稳按 U 进屋歇脚。开得慢，能带足远洋的干粮。","range_m":2200.0,"speed":0.8,"resistance":0.6,"cruise":true,"capacity":120,"racks":3,"cost":{"coins":85,"wood":20,"parts":8,"rope":6}}
}

static func accepts(id: String) -> bool:
	return DB.has(id) and DB.get_item(id).get("category","") in ["material","produce"]

static func count_cargo(counts: Dictionary) -> int:
	var total := 0
	for qty in counts.values(): total += int(qty)
	return total

static func fishing_ground(region: String) -> bool:
	return not preload("res://src/diving/dive_map_catalog.gd").get_map(region).is_empty()

static func validate(data: Dictionary, today := 2147483647) -> String:
	if not data.has("fleet"): return ""
	var f: Dictionary = data.fleet
	var level := int(data.ship_level)
	var expected: Array = BASE.slice(0, level)
	var hauls: Dictionary = f.get("hauls",{})
	for region in hauls:
		if level < 3 or not fishing_ground(region) or hauls[region] < 1 or hauls[region] > today: return "无效打捞记录"
	for id in f.stories:
		if not id in SPECIAL or not f.stories[id] or level < 2: return "无效航行经历"
	for id in f.built:
		if not id in SPECIAL or not f.built[id] or not f.stories.has(id) or level < 3: return "无效建造记录"
		expected.append(id)
	if not f.active in expected: return "尚未造好这艘船"
	var spec: Dictionary = SHIPS[f.active]
	for item in f.hold:
		if not accepts(item): return "无效舱内物品"
	if count_cargo(f.hold) > spec.capacity or f.gear.size() > spec.racks: return "船舱超载"
	for key in f.gear:
		if not GEAR.has(key) or not f.gear[key] or GEAR[key].source not in expected: return "无效船用器械"
	return ""
