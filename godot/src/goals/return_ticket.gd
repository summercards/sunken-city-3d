extends RefCounted
## The order is a suggested trip, not a prerequisite chain. Never save a second roster.
const Catalog = preload("res://src/npc/npc_catalog.gd")
const Cafe = preload("res://src/npc/coffehouse_barista.gd")
const GARDENER := "npc_mu_he"
const CAPTAIN := "npc_luo_yan"
# The old stair-foot berth is submerged. Address the actual people from open water.
const HAIL_RADIUS := {GARDENER:32.0, CAPTAIN:18.0}
const CLOSING := "八个人，八颗糖。我把船票翻来覆去，终于读懂了外婆托他们带的那句话。\n\n“回来啦？汤还热着呢。”"
const STOPS := {
	CAPTAIN: {"zone":"neon_garden_quarter", "place":"霓虹花园·左楼顶", "icon":"rope",
		"way":"划到左楼旁，不用上岸。松开方向键，停稳后按 J 或点“呼叫船老大”。",
		"memory":"一拉就开的绳结。外婆说，想走就走，想回来她去接。"},
	GARDENER: {"zone":"neon_garden_quarter", "place":"霓虹花园·菜园桥", "icon":"vegetable",
		"way":"别爬楼，划到菜园桥下。松开方向键，停稳后按 H 或点“回应豆豆”。",
		"memory":"一棵皱生菜。种袋的字泡没了，外婆还认得我爱吃的那种。"},
	"npc_ji_chen": {"zone":"rooftop_ranch", "place":"顶层牧场", "icon":"anchor",
		"way":"在牧场下层码头上岸，沿消防梯到屋顶。找整理打捞物的阿海，按 E 打招呼。",
		"memory":"绕弯的虚线。船老大沿着它找了阿海一整夜。"},
	"npc_bai_shi": {"zone":"rooftop_ranch", "place":"顶层牧场", "icon":"glass",
		"way":"从牧场码头沿消防梯上屋顶。灯伯和阿海在同一层。走近后按 E 聊聊。",
		"memory":"两盏灯。高的照海面，矮的照家门口的钥匙孔。"},
	"npc_nan_zhi": {"zone":"tunnel_floor_01", "place":"隧道街·一楼", "icon":"wood",
		"way":"从隧道街西翼码头上岸，留在一楼。走近木头叔按 E，他还会帮忙扩建木屋。",
		"memory":"一张矮凳。搁下热汤，外婆就能腾出双手抱我。"},
	"npc_hua_yi": {"zone":"tunnel_floor_01", "place":"隧道街·二楼", "icon":"seed",
		"way":"从隧道街西翼码头上岸，沿楼梯上二楼。走近小花按 E，不买花也能聊天。",
		"memory":"旧糖瓶里有朵蓝星花。海上亮着灯的窗那么多，我也能认出家。"},
	"npc_bao_he": {"zone":"sea_supply", "place":"海上浮店", "icon":"shop",
		"way":"靠着浮店的甲板上岸，走近阿店按 E。先打声招呼，不用买东西。",
		"memory":"货单上只有八颗糖。每颗糖，托一个人带句话。"},
	Cafe.ID: {"zone":"coffehouse", "place":"海上咖啡屋", "icon":"hand",
		"way":"上岸后走到吧凳外侧，按 E 坐下，再按 E 和阿汐说话。选“就坐一会儿”也好。",
		"memory":"一只杯子。末班船靠岸再晚，阿汐都留着一把空凳。"}
}

var _names := {}

func _init() -> void:
	for id in STOPS:
		_names[id] = Cafe.DISPLAY_NAME if id == Cafe.ID else Catalog.snapshot_npc(id).display_name

func visited(id: String, residents, days) -> bool:
	return days.seen("barista") if id == Cafe.ID else residents.has_talked(id)

func snapshot(residents, days, legacy_open := false, legacy_cafe := false) -> Dictionary:
	var rows: Array = []
	var first := ""
	var count := 0
	var notes: Dictionary = residents.visit_notes()
	for id in STOPS:
		var row: Dictionary = STOPS[id].duplicate()
		row.id = id
		row.name = _names[id]
		row.done = visited(id, residents, days) or (legacy_cafe and id == Cafe.ID)
		var person := Catalog.snapshot_npc(id)
		row.role = person.get("role", Cafe.ROLE)
		row.service = person.get("service_label", "吧台闲聊与静坐")
		row.program = Catalog.Visits.line(id, "program")
		row.relay = _names.get(person.get("relay_via", ""), "")
		row.status = notes.get(id, "")
		if not row.relay.is_empty() and row.done:
			row.way = ("停船按 J 找船老大。" if id == CAPTAIN else "停船按 H 回应豆豆。") + "\n找%s打声招呼，选「聊聊」。\n听完选「给%s捎信」。" % [row.relay, row.name]
		if row.done: count += 1
		elif first.is_empty(): first = id
		rows.append(row)
	var active: bool = days.active() or legacy_open
	return {"rows":rows, "active":active, "count":count, "next":first,
		"suggestion":"" if first.is_empty() else "%s · %s" % [_names[first], STOPS[first].place],
		"closing":CLOSING if active and first.is_empty() else ""}

## A bearing to a real landmark, not a path through obstacles. Never move the player.
func bearing(id: String, from: Vector3, target: Vector3, forward: Vector3, afloat: bool, here: bool) -> String:
	var height := target.y - from.y
	var delta := target - from
	delta.y = 0.0
	var meters := delta.length()
	var angle := atan2(delta.dot(forward.cross(Vector3.UP)), delta.dot(forward))
	var direction: String = ["前方","右前","右侧","右后","后方","左后","左侧","左前"][posmod(roundi(angle * 4.0 / PI), 8)]
	var stop: Dictionary = STOPS[id]
	var goal := str(stop.place)
	if not afloat and (not here or id == GARDENER):
		goal = "先上船"
		if meters <= 1.15 and absf(height) <= 0.2: return "去找%s · 在泊位按 E 上船" % _names[id]
	elif afloat and HAIL_RADIUS.has(id):
		if meters <= HAIL_RADIUS[id]:
			return "左楼旁 · 松开方向键，停稳再呼叫船老大" if id == CAPTAIN else "菜园桥下 · 松开方向键，停稳再回应豆豆"
		goal = "划到左楼旁" if id == CAPTAIN else "划到菜园桥下"
	elif afloat and meters < 3.0: return "%s · 靠近泊位按 E 上岸" % goal
	elif not afloat and here:
		if absf(height) > 2.0:
			if stop.zone == "tunnel_floor_01": goal = "沿楼梯上二楼" if height > 0 else "沿楼梯下一楼"
			elif stop.zone == "rooftop_ranch": goal = "沿消防梯上屋顶"
			elif stop.zone == "neon_garden_quarter": goal = "沿检修梯上左楼顶"
			if meters < 3.0: return "%s · %s" % [_names[id], goal]
		elif meters < 3.0:
			if id == Cafe.ID: return "阿汐 · 靠近吧凳按 E 坐下，再按 E 聊聊"
			return "%s就在附近 · 走近按 E 聊聊" % _names[id]
	return "%s  /  %s  ·  %s约 %d 米" % [_names[id], goal, direction, roundi(meters)]
