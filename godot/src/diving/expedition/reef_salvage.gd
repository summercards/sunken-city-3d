extends Node3D
## Physical pickups and supplies belong to one dive. No equipment is an inventory item.
const VENT = preload("res://scenes/underwater/dive_supplies/oxygen_vent.tscn")
const CASE = preload("res://scenes/underwater/dive_supplies/supply_case.tscn")
const LABELS := {"oxygen": "便携氧气瓶", "regulator": "节氧调节器", "net": "扩网盘", "nutrient_mud": "营养泥"}
const POINTS := [
	["vent", Vector3(6,49.96,12), -0.24],
	["oxygen", Vector3(22.3,49.964,24.3), 0.33, "soil_roof"],
	["regulator", Vector3(-5.7,49.964,-9.7), -0.63],
	["net", Vector3(36.3,0.955,-35.7), 0.28],
	["vent", Vector3(-18,2.05,10), 0.73],
	["oxygen", Vector3(-30,5.13,6), -0.84],
	["vent", Vector3(-38,-14.05,28), 1.1],
	["oxygen", Vector3(-10,5.49,40), 0.85],
	["vent", Vector3(0,-8.46,-16), -1.35],
	["oxygen", Vector3(-13.7,0.127,-31.7), 0.13]
]
var trip
var stations: Dictionary = {}
var near: Node3D
var active: Node3D
var action := ""
var progress := 0.0
var reserve := 0
var extended := false
var using_bottle := false
var vault_ready := false
var low_ping := false
var roof_case: Node3D
var _mud: Node3D


func setup(parent_trip: Node3D) -> void:
	trip = parent_trip
	for site in POINTS:
		var vent: bool = site[0] == "vent"
		var model = VENT.instantiate() if vent else CASE.instantiate()
		if not vent: model.set_loot(site[0])
		model.position = site[1]
		model.rotation.y = site[2]
		add_child(model)
		if site.size() > 3 and site[3] == "soil_roof" and trip.region.air.gear_level > 0:
			roof_case = model
		stations[model] = {"item":site[0], "left": 42.0 if vent else 1.0, "open":false, "wait":0.0}


func _exit_tree() -> void:
	if is_instance_valid(trip) and is_instance_valid(trip.region):
		trip.region.air.regulator = false


func point(obj: Node3D) -> Vector3:
	if not stations.has(obj): return obj.global_position
	var info: Dictionary = stations[obj]
	return obj.global_position + Vector3.UP * (0.95 if info.open or info.item == "vent" else 0.46)


func label(obj: Node3D) -> String:
	if obj == trip.echoes: return "声贝宝箱"
	if stations.has(obj):
		var info: Dictionary = stations[obj]
		if info.item == "vent": return "氧气裂缝"
		if obj == roof_case and not info.open: return "屋顶营养箱"
		return LABELS[info.item] if info.open else "潜水补给箱"
	return obj.label


func available(obj: Node3D) -> bool:
	if obj == trip.echoes: return vault_ready and not trip.claimed
	if stations.has(obj): return stations[obj].left > 0.0 and stations[obj].wait <= 0
	return obj.landed


func _in_reach(obj: Node3D) -> bool:
	if not available(obj): return false
	var p := point(obj)
	var from: Vector3 = trip.region.dive_position()
	var distance := 1.95
	if stations.has(obj) and stations[obj].item == "vent": distance = 2.8
	return from.distance_to(p) <= distance and trip._clear(from, p)


func seek(oxygen_only := false) -> void:
	var choices: Array = []
	for station in stations:
		if stations[station].left <= 0: continue
		if oxygen_only and stations[station].item != "vent": continue
		choices.append(station)
	var pos: Vector3 = trip.region.dive_position()
	choices.sort_custom(func(a,b): return pos.distance_squared_to(a.position) < pos.distance_squared_to(b.position))
	if choices.is_empty():
		trip._say("本次补给已用完，请留意返程氧气")
		return
	trip.tracking = choices[0 if oxygen_only else (choices.find(trip.tracking) + 1) % choices.size()]
	trip.scan_time = 1.35
	trip._sound(2)


func prompt() -> String:
	if active: return {"air":"正在补氧", "open":"正在开箱", "pickup":"正在拾取"}[action]
	if not near: return ""
	if stations.has(near):
		var info: Dictionary = stations[near]
		if info.item == "vent": return "G  补氧    裂缝余量 %d%%" % ceili(info.left)
		if not info.open: return "G  打开" + label(near)
		if info.item == "nutrient_mud": return "G  采营养泥"
		return "G  取出%s   ·   仅本次下潜" % label(near)
	return "G  拾取%s" % ("珍珠" if near == trip.echoes else label(near))


func cancel() -> void:
	active = null
	action = ""
	progress = 0
	using_bottle = false


func interact(bottle := false) -> bool:
	if active or trip.casting: return true
	if bottle:
		if reserve == 0:
			trip._say("还没有氧气瓶 · C 寻找补给")
			return true
		active = self
		using_bottle = true
		action = "air"
	else:
		if not near or not _in_reach(near): return false
		active = near
		action = "pickup"
		if stations.has(active):
			var info: Dictionary = stations[active]
			if info.item == "vent": action = "air"
			elif not info.open: action = "open"
	if action == "air" and trip.region.air.air >= 99.5:
		trip._say("氧气充足，留着稍后用")
		cancel()
		return true
	trip.ctrl.cancel_navigation()
	trip.hold = 0
	trip.visual.set_capture_pose(-1, false)
	trip.visual.dive_interact(action, trip.region.dive_position() + Vector3.UP * 0.2 if bottle else point(active))
	trip._sound(0)
	return true


func advance(dt: float) -> void:
	var pos: Vector3 = trip.region.dive_position()
	var air = trip.region.air
	if air.air <= 0 or air.emptied:
		cancel()
		return
	if air.air > 35: low_ping = false
	if air.air < 25 and not low_ping:
		low_ping = true
		if reserve > 0:
			trip._say("氧气不足 · 按 H 使用氧气瓶")
		else:
			seek(true)
			trip._say("氧气不足，留意最近裂缝或及时上浮")
	near = null
	var closest := INF
	for info in stations.values():
		info.wait = maxf(0.0, info.wait - dt)
	for obj in trip.animals.values() + stations.keys() + [trip.echoes]:
		if not available(obj): continue
		var d := point(obj).distance_squared_to(pos)
		if d < closest and _in_reach(obj):
			closest = d
			near = obj
	if not active: return
	if not using_bottle and not _in_reach(active):
		cancel()
		trip._say("距离太远，已中断")
		return
	if action == "air" and not using_bottle:
		var supply: Dictionary = stations[active]
		var gain: float = air.replenish(minf(supply.left, dt * 13))
		supply.left = maxf(0.0, supply.left - gain)
		progress = air.ratio()
		if supply.left <= 0.01 or progress >= 0.9999:
			if supply.left <= 0.01:
				supply.left = 0
				active.set_flow(false)
			_finish("补氧完成  ·  氧气 %d%%" % roundi(air.air))
		return
	progress = minf(1, progress + dt / (0.78 if action == "pickup" else 1.04))
	if progress < 1: return
	if using_bottle:
		var gain: float = air.replenish(36)
		if gain > 0: reserve -= 1
		_finish("氧气瓶  +%d%%" % roundi(gain))
	elif stations.has(active):
		_use_station()
	elif active == trip.echoes:
		if trip._award({trip.VAULT:"pearl"}):
			vault_ready = false
			trip.claimed = true
			trip.echoes.set_claimed(true)
			if trip.tracking == active: trip.tracking = null
		cancel()
	elif active.landed:
		if trip._award({active.key:trip.Encounter.SPOTS[active.kind][2]}):
			active.caught()
			if trip.tracking == active: trip.tracking = null
		cancel()
	near = null


func _use_station() -> void:
	var info: Dictionary = stations[active]
	if not info.open:
		active.open_lid()
		info.open = true
		info.wait = 0.88
		trip._sound(2)
		trip._say("发现%s · 靠近按 G 取出" % LABELS[info.item])
		cancel()
		return
	if info.item == "nutrient_mud":
		var result: Dictionary = trip.session.collect_material(trip.region.map_id, "soil_roof", info.item, 1)
		if not result.ok:
			_finish(result.reason)
			return
		info.left = 0
		_mud.queue_free()
		_finish("营养泥 +1 · 已放入潜水电包")
		return
	match info.item:
		"oxygen": reserve += 1
		"regulator": trip.region.air.regulator = true
		"net": extended = true
	active.take_loot()
	# 与瓶子共用一个落点；不另占每日槽，也不把瓶子写进永久库存。
	if active == roof_case and not trip.session.material_taken(trip.region.map_id, "soil_roof"):
		info.item = "nutrient_mud"
		_mud = preload("res://scenes/components/items/seabed_materials/v001/soil_pile.tscn").instantiate()
		active.add_child(_mud)
		_mud.position.y = 0.60
		_mud.scale = Vector3.ONE * 0.65
		_finish("氧气瓶 +1 · 再按 G 采箱底营养泥")
		return
	info.left = 0
	var text := {"oxygen":"氧气瓶 +1 · H 使用", "regulator":"节氧器已装配 · 耗氧降低 26%", "net":"扩网盘已装配 · 网口半径增至 5 米"}
	_finish(text[info.item])


func _finish(text: String) -> void:
	if active == trip.tracking and stations.has(active) and stations[active].left == 0:
		trip.tracking = null
	cancel()
	near = null
	trip._sound(3)
	trip._say(text)


## A distant click routes through the controller. A second click in reach
## starts the existing interaction, with the same occlusion and capacity gates.
func point_at(pixel: Vector2, fish_gap: float) -> bool:
	if active or trip.casting: return false
	var cam: Camera3D = trip.camera
	var pos: Vector3 = trip.region.dive_position()
	var best: Node3D
	var score := fish_gap
	for obj in trip.animals.values() + stations.keys() + [trip.echoes]:
		if not available(obj): continue
		var p := point(obj)
		var meters := pos.distance_to(p)
		if meters > 27 or cam.is_position_behind(p): continue
		var pin := cam.unproject_position(p)
		if not get_viewport().get_visible_rect().has_point(pin): continue
		var badge: Vector2 = trip.hud.badge_position(obj, pin, meters)
		var cost := minf(pixel.distance_to(pin), pixel.distance_to(badge))
		if cost >= 34.0 and (obj not in trip.animals.values() or not obj.covers_pixel(cam, pin, pixel)): continue
		if cost >= score or not trip._clear(cam.global_position, p): continue
		score = cost
		best = obj
	if not best: return false
	if _in_reach(best):
		near = best
		return interact()
	var hit := point(best)
	var goal := hit + hit.direction_to(pos) * 1.12
	if stations.has(best): goal.y = maxf(goal.y,best.global_position.y + 1.03)
	if trip.ctrl.swim_to(goal):
		trip.tracking = best
		trip._say("正在靠近" + label(best) + " · 游近后再点一次")
	return true
