extends RefCounted
## Sole layout owner. All scene, route, inventory and crop policies are injected.
const Assembly = preload("res://src/building/assembly_rules.gd")
const Catalog = preload("res://src/building/building_catalog.gd")
signal changed
signal completed(id: String)
signal restored
var _rows: Array = []
var _fixed: Dictionary = {}
var _next_id := 1
var _ports: Dictionary = {}
var _committing := false
var _by_id: Dictionary = {}
var _deck_cells: Dictionary = {}
var _finished_tiles: Array = []
var _starter_planters_initialized := false
var _introduced_planters: Array[String] = []
var _recipe_access: Callable

## A journey controls only new work. Never edit the shared recipe table or
## carry this policy into the independent save validator.
func set_recipe_access(query: Callable) -> void:
	_recipe_access = query

func recipe_reason(kind: String) -> String:
	if _recipe_access.is_null(): return ""
	if not _recipe_access.is_valid(): return "图纸还在整理，稍后再来看看。"
	return str(_recipe_access.call(kind))

func configure(ports: Dictionary, fixed: Array = []) -> void:
	for key in ["eligibility","space_reason","pay"]:
		assert(ports.has(key) and ports[key].is_valid())
	_ports=ports.duplicate()
	_fixed.clear()
	for item: Dictionary in fixed:
		_fixed[item.id] = item.duplicate(true)
func catalog() -> Dictionary:
	var allowed := Catalog.RECIPES.duplicate(true)
	if not _recipe_access.is_null():
		for kind: String in Catalog.RECIPES:
			if recipe_reason(kind) != "": allowed.erase(kind)
	return allowed
func query() -> Array: return _rows.duplicate(true)
func layout() -> Array: return _fixed.values().duplicate(true) + query()
func busy() -> bool: return _committing
func context_reason() -> String:
	var drift:=Catalog.content_reason()
	if drift!="": return drift
	var reason: String=_ports.eligibility.call() if _ports.has("eligibility") else "建造未就绪"
	return reason if reason!="" else Catalog.content_reason()
func row(id: String) -> Dictionary:
	return (_by_id.get(id,_fixed.get(id,{})) as Dictionary).duplicate(true)

func _index(item: Dictionary) -> void:
	_by_id[item.id]=item
	if Catalog.is_deck(str(item.kind)) and float(item.left)<=0: _finished_tiles.append(Catalog.footprint_rect(item))
	if Catalog.grid_deck(item):
		_deck_cells[Vector2i(int(item.x),int(item.z))]=item
func _reindex() -> void:
	_by_id.clear();_deck_cells.clear();_finished_tiles.clear()
	for item in _rows: _index(item)

## A sparse frontier, with no fixed scan rectangle and no gameplay size cap.
## Independent foundations are selected directly on the sea; this list only
## supplies useful adjacent suggestions for existing platforms.
func candidates() -> Array:
	if recipe_reason("deck") != "": return []
	var cells: Dictionary={}
	for x in 3:
		for z in 2: cells[Vector2i(x,z)]=true
	for cell: Vector2i in _deck_cells:
		if float(_deck_cells[cell].left)<=0.0: cells[cell]=true
	var frontier: Dictionary={}
	for cell: Vector2i in cells:
		for direction in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var next: Vector2i=cell+direction
			if not Catalog.allowed_cell(next.x,next.y) or _deck_cells.has(next): continue
			frontier[next]=true
	var keys: Array=frontier.keys()
	keys.sort_custom(func(a: Vector2i,b: Vector2i) -> bool: return a.x<b.x or (a.x==b.x and a.y<b.y))
	var result: Array=[]
	for cell: Vector2i in keys:
		result.append({"kind":"deck","x":cell.x,"z":cell.y,"px":0.0,"pz":0.0,"turn":0,"support":""})
	return result

func geometry_reason(request: Dictionary, strict_join: bool=true) -> String:
	var drift:=Catalog.content_reason()
	if drift!="": return drift
	var kind := str(request.get("kind",""))
	if not Catalog.RECIPES.has(kind): return "未知配方"
	var existing: Dictionary = _by_id.get(str(request.get("exclude_id","")),{})
	if existing.get("kind","") != kind:
		var denied := recipe_reason(kind)
		if denied != "": return denied
	if request.has("positioned") and (kind!="deck" or not request.positioned is bool): return "木板定位格式无效"
	var grid:=Catalog.grid_deck(request)
	for key in (["x","z"] if grid else ["px","pz"]):
		var value: Variant=request.get(key)
		if not (value is int or value is float) or not is_finite(float(value)): return "位置格式无效"
		if grid and float(value)!=floor(float(value)): return "木板必须对齐拼接网格"
		# Vector2i keys must never silently wrap an extreme untrusted integer.
		if grid and (float(value)<-2147483648.0 or float(value)>2147483647.0): return "位置超出数值精度"
	var rotation: Variant=request.get("turn",0)
	if not (rotation is int or rotation is float) or not is_finite(float(rotation)) or rotation!=floor(rotation) or rotation<0 or rotation>3:
		return "朝向无效"
	var geometry_request:=request
	if grid:
		geometry_request=request.duplicate();geometry_request.px=0.0;geometry_request.pz=0.0;geometry_request.support=""
	if strict_join and site_reserved():
		for area: Rect2 in Estate.areas(site):
			if area.grow(-0.001).intersects(Catalog.footprint_rect(request)) or (Catalog.is_dock(kind) and area.intersects(Catalog.dock_water(request))):
				return "图纸预留范围内不能建造"
	elif strict_join and site.is_empty() and _estate_phase>0 and _estate_phase<Estate.STAGES.size() and _fixed.has("@starter/DeckSE"):
		var anchor: Dictionary=_fixed["@starter/DeckSE"]
		var center:=Vector2(anchor.px+25,anchor.pz+Estate.OFFSETS[_estate_plot])
		var site:=Rect2(center-Vector2(17.5,12.5),Vector2(35,25)).grow(-0.001)
		var claimed:=site.intersects(Catalog.footprint_rect(request))
		if Catalog.is_dock(kind): claimed=claimed or site.intersects(Catalog.dock_water(request))
		if claimed and not _repair_in_site(request,anchor):
			return "木头叔正在这里施工，请在区块外拼装。"
	var geometry:=Assembly.reason(geometry_request,layout(),strict_join)
	if geometry!="": return geometry
	return _platform_join_reason(request) if strict_join else ""

## A platform extends the surface it touches: it has to be walked to. Only the
## boat, which carried the material there, may start one in open water.
func _platform_join_reason(request: Dictionary) -> String:
	if not Catalog.is_deck(str(request.get("kind",""))): return ""
	if str(request.get("origin","shore"))=="boat" and Catalog.same_level(Catalog.elevation(request),0.0): return ""
	var own:=str(request.get("exclude_id",""))
	var rows: Array=[]
	for item in layout():
		if str(item.id)!=own: rows.append(item)
	if Catalog.platform_contact(Catalog.footprint_rect(request),rows,Catalog.elevation(request))>=Catalog.JOIN_MIN: return ""
	# Historical upper floors can still use their actual wall/post support.
	if not Assembly.bearing_ids(request,rows).is_empty(): return ""
	return "木板要接在同层平台边或楼梯顶部；独立海面起点请乘船施工"

func _record(request: Dictionary, id: String, seconds: float) -> Dictionary:
	# Only consume fields that geometry validated for this placement kind.
	# A furnishing request's unused x/z (or a deck's px/pz/support) must never
	# reach numeric conversions or turn into an unsaveable committed record.
	if Catalog.is_kit(str(request.kind)):
		return {"id":id,"kind":str(request.kind),"x":0,"z":0,"px":float(request.px),"pz":float(request.pz),"py":float(request.get("py",0)),"turn":int(request.get("turn",0)),"support":str(request.get("support","")),"left":seconds}
	var result: Dictionary
	if str(request.kind)=="deck":
		if not Catalog.grid_deck(request):
			result={"id":id,"kind":"deck","x":0,"z":0,"positioned":true,"px":float(request.px),"pz":float(request.pz),"turn":int(request.get("turn",0)),"support":"","left":seconds}
		else:
			result={"id":id,"kind":"deck","x":int(request.x),"z":int(request.z),"px":0.0,"pz":0.0,"turn":0,"support":"","left":seconds}
	else:
		result={"id":id,"kind":str(request.kind),"x":0,"z":0,"px":float(request.px),"pz":float(request.pz),"turn":int(request.get("turn",0)),"support":str(request.support),"left":seconds}
	if request.has("py") or not Catalog.same_level(Catalog.elevation(request),0.0): result.py=Catalog.elevation(request)
	return result

## Optional cosmetic selection belongs to the finished instance, never to a
## placement request. Old rows omit the field. No geometry or timer is touched.
const AMBIENCE_MAX := {"cottage_lantern":2, "window_wall_5m":1, "cottage_solar":1,"table":2, "flower_pot":2, "oil_lamp":2, "lamp_post":2}

func set_ambience(id: String, value: int) -> bool:
	if _committing or not _by_id.has(id): return false
	var item: Dictionary = _by_id[id]
	if item.left > 0 or value < 0 or value > int(AMBIENCE_MAX.get(item.kind,-1)): return false
	if int(item.get("ambience",0)) == value: return true
	var after := query()
	for row in after:
		if row.id != id: continue
		if value == 0: row.erase("ambience")
		else: row.ambience = value
		break
	if _layout_bytes(after,_next_id) > Catalog.MAX_LAYOUT_BYTES: return false
	if _ports.get("capacity_reason",Callable()).is_valid() and _ports.capacity_reason.call(after) != "": return false
	if value == 0: item.erase("ambience")
	else: item.ambience = value
	return true

func _proposed(request: Dictionary, operation: String, id: String) -> Array:
	var result: Array=[]
	for item in _rows:
		if item.id!=id: result.append(item.duplicate(true))
	if operation!="remove":
		var next := _record(request,id,0.0 if operation=="move" else float(Catalog.RECIPES[request.kind].seconds))
		if operation=="move" and _by_id.get(id,{}).has("ambience"): next.ambience=_by_id[id].ambience
		result.append(next)
	return _rebind(result) if operation=="remove" else result

func _layout_reason(request: Dictionary, operation: String, id: String) -> String:
	var drift:=Catalog.verify_content()
	if drift!="": return drift
	var context: Dictionary=request.duplicate(true)
	context.operation=operation
	context.id=id
	var proposed:=_proposed(request,operation,id)
	if _layout_bytes(proposed,_next_id+1)>Catalog.MAX_LAYOUT_BYTES:
		return "建造布局已接近存档容量，请先回收不需要的物件"
	if _ports.has("capacity_reason") and _ports.capacity_reason.is_valid():
		var capacity_error: String=_ports.capacity_reason.call(proposed)
		if capacity_error!="": return capacity_error
		drift=Catalog.verify_content()
		if drift!="": return drift
	if not _ports.has("layout_reason") or not _ports.layout_reason.is_valid(): return Catalog.verify_content()
	var fixed: Array = _fixed.values().duplicate(true)
	var reason: String=_ports.layout_reason.call(fixed + query(),fixed + proposed,context)
	return reason if reason!="" else Catalog.verify_content()

static func _layout_bytes(rows: Array, sequence: int) -> int:
	# Include the module nesting used by SaveGame's tab-indented serialization.
	return JSON.stringify({"building":{"version":1,"next_id":sequence,"instances":rows}},"\t").to_utf8_buffer().size()

func can_place(request: Dictionary) -> String:
	var drift:=Catalog.verify_content()
	if drift!="": return drift
	var reason := context_reason()
	if reason!="": return reason
	reason=geometry_reason(request)
	if reason!="": return reason
	reason=_ports.space_reason.call(request)
	if reason!="": return reason
	var excluded := str(request.get("exclude_id",""))
	if excluded!="": return _layout_reason(request,"move",excluded)
	return _layout_reason(request,"begin","built_%d"%_next_id)

## 轻预览仍逐字段检查公开目录，但不复制或序列化全目录/布局。
## 显式 full 预览与真实命令使用 can_place/can_move，包含完整目录和布局校验。
func preview_reason(request: Dictionary, full_layout: bool=false) -> String:
	if full_layout: return can_place(request)
	var reason:=context_reason()
	if reason!="": return reason
	reason=geometry_reason(request)
	if reason!="": return reason
	reason=str(_ports.space_reason.call(request))
	return reason if reason!="" else Catalog.content_reason()

## Near an outer edge, snap back inside the whole wooden surface. The precision
## mode supplies its own position; exact old save coordinates are never rounded.
func snap_planter(request: Dictionary) -> Dictionary:
	if not Catalog.is_furnishing(str(request.get("kind",""))) or not request.has("px") or not request.has("pz"): return request.duplicate()
	for key in ["px","pz"]:
		var value: Variant=request[key]
		if not (value is float or value is int) or not is_finite(float(value)): return request.duplicate()
	var rotation: Variant=request.get("turn",0)
	if not (rotation is float or rotation is int) or not is_finite(float(rotation)) or rotation!=floor(rotation) or rotation<0 or rotation>3:
		return request.duplicate()
	if Catalog.covered(Catalog.plot_rect(request).grow(Catalog.PLANTER_MARGIN),Catalog.platform_tiles_at_level(layout(),Catalog.elevation(request))): return request.duplicate()
	var base:=Vector2(float(request.px),float(request.pz))
	var best: Dictionary={}
	var best_distance:=INF
	var raw_step: Variant=request.get("snap_step",0.1)
	var step: float=clampf(float(raw_step),0.01,0.1) if (raw_step is int or raw_step is float) and is_finite(float(raw_step)) else 0.1
	var steps:=int(floor(0.4/step))
	for i in range(-steps,steps+1):
		for j in range(-steps,steps+1):
			var candidate: Dictionary=request.duplicate()
			candidate.px=snappedf(base.x+float(i)*step,step)
			candidate.pz=snappedf(base.y+float(j)*step,step)
			var distance:=base.distance_squared_to(Vector2(candidate.px,candidate.pz))
			if distance>0.16001 or distance>=best_distance: continue
			if geometry_reason(candidate)!="": continue
			best_distance=distance;best=candidate
	return best if not best.is_empty() else request.duplicate()

func begin(request: Dictionary) -> Dictionary:
	if _committing: return {"ok":false,"reason":"正在提交建造"}
	var reason:=Catalog.verify_content()
	if reason!="": return {"ok":false,"reason":reason}
	if str(request.get("exclude_id",""))!="": return {"ok":false,"reason":"搬移请使用搬移命令"}
	if not Catalog.api_enabled(str(request.get("kind",""))): return {"ok":false,"reason":"该配方已停用"}
	# A queued request is caller-owned, including during inventory callbacks.
	request = request.duplicate(true)
	reason=can_place(request)
	if reason!="": return {"ok":false,"reason":reason}
	var tired := _energy_blocked("build")
	if tired!="": return {"ok":false,"reason":tired}
	reason=recipe_reason(str(request.kind))
	if reason!="": return {"ok":false,"reason":reason}
	reason=Catalog.verify_content()
	if reason!="": return {"ok":false,"reason":reason}
	var recipe: Dictionary=Catalog.RECIPES[request.kind]
	_committing=true
	if not _ports.pay.call(recipe.cost.duplicate(true)):
		_committing=false
		return {"ok":false,"reason":"材料不足，请拾取浮木或到商店买土壤"}
	_spend_energy("build")
	var item := _record(request,"built_%d"%_next_id,float(recipe.seconds))
	_next_id+=1
	_rows.append(item);_index(item)
	_committing=false
	changed.emit()
	return {"ok":true,"id":item.id}

## 体力预检与扣费（SEA-ENERGY）。端口没接就没有体力系统，建造照常跑。
func _energy_blocked(action: String) -> String:
	if not _ports.has("energy_reason") or not _ports.energy_reason.is_valid(): return ""
	return str(_ports.energy_reason.call(action))

func _spend_energy(action: String) -> void:
	if _ports.has("spend_energy") and _ports.spend_energy.is_valid(): _ports.spend_energy.call(action)

func can_move(id: String, request: Dictionary) -> String:
	if site_reserved() and (id==site.anchor or row(id).has("estate")): return "请等工程竣工"
	if _fixed.has(id): return "初始建造区不能搬移"
	var drift:=Catalog.verify_content()
	if drift!="": return drift
	var item: Dictionary=_by_id.get(id,{})
	if item.is_empty(): return "摆件已经不存在"
	if item.left>0.0: return "施工完成后才能搬移"
	if not bool(Catalog.RECIPES[item.kind].get("movable",false)): return "木板请拆除后重新拼接"
	if str(request.get("kind",item.kind))!=item.kind: return "不能改变摆件种类"
	var candidate:=item.duplicate(true)
	candidate.merge(request,true)
	candidate.exclude_id=id
	return can_place(candidate)

func move(id: String, request: Dictionary) -> Dictionary:
	if _committing: return {"ok":false,"reason":"正在提交建造"}
	var reason:=can_move(id,request)
	if reason!="": return {"ok":false,"reason":reason}
	var target: Dictionary=_by_id[id]
	var candidate:=target.duplicate(true)
	candidate.merge(request,true)
	var updated:=_record(candidate,id,0.0)
	if target.has("paint"): updated.paint = target.paint
	if target.has("estate"): updated.estate = target.estate
	if target.has("ambience"): updated.ambience = target.ambience
	# Tapping twice at the same pose must not count as work. A piece on a
	# seam may resolve to another equivalent support, so keep its old binding.
	if int(updated.turn)==int(target.turn) and absf(float(updated.px)-float(target.px))<0.0001 \
			and absf(float(updated.pz)-float(target.pz))<0.0001 \
			and absf(Catalog.elevation(updated)-Catalog.elevation(target))<0.0001:
		return {"ok":true,"id":id,"unchanged":true}
	var tired:=_energy_blocked("move")
	if tired!="": return {"ok":false,"reason":tired}
	reason=Catalog.verify_content()
	if reason!="": return {"ok":false,"reason":reason}
	_committing=true
	_spend_energy("move")
	target.clear();target.merge(updated)
	_reindex()
	_committing=false
	changed.emit()
	return {"ok":true,"id":id}

func can_remove(id: String) -> String:
	if site_reserved() and (id==site.anchor or row(id).has("estate")): return "请等工程竣工"
	if _fixed.has(id): return "初始建造区不能拆除"
	var drift:=Catalog.verify_content()
	if drift!="": return drift
	var reason:=context_reason()
	if reason!="": return reason
	var item: Dictionary=_by_id.get(id,{})
	if item.is_empty(): return "摆件已经不存在"
	if item.left>0.0: return "施工完成后才能回收"
	if not bool(Catalog.RECIPES[item.kind].get("removable",false)): return "这个物件不能回收"
	var remaining: Array=[]
	for other in _rows:
		if other.id!=id: remaining.append(other)
	remaining=_rebind(remaining)
	var fixed := _fixed.values()
	var old_rooted:=Assembly.rooted_ids(fixed + _rows)
	var new_rooted:=Assembly.rooted_ids(fixed + remaining)
	for other in remaining:
		if old_rooted.has(str(other.id)) and not new_rooted.has(str(other.id)): return "先拆除依附在此构件上的结构或摆件"
		if (not Catalog.is_platform(str(other.kind)) or Catalog.is_dock(other.kind)) and Assembly.reason(other,fixed + remaining,false)!="": return "先拆除依附在此构件上的结构或摆件"
	var request: Dictionary=item.duplicate(true)
	request.operation="remove"
	return _layout_reason(request,"remove",id)

func remove(id: String) -> Dictionary:
	if _committing: return {"ok":false,"reason":"正在提交建造"}
	var reason:=can_remove(id)
	if reason!="": return {"ok":false,"reason":reason}
	if not _ports.has("refund") or not _ports.refund.is_valid(): return {"ok":false,"reason":"回收材料服务未就绪"}
	var tired:=_energy_blocked("remove")
	if tired!="": return {"ok":false,"reason":tired}
	reason=Catalog.verify_content()
	if reason!="": return {"ok":false,"reason":reason}
	var item: Dictionary=_by_id[id]
	var cost: Dictionary=Catalog.RECIPES[item.kind].cost.duplicate(true)
	_committing=true
	if not _ports.refund.call(cost):
		_committing=false
		return {"ok":false,"reason":"背包空间不足，请先整理再回收"}
	_spend_energy("remove")
	_rows.erase(item);_rows=_rebind(_rows);_reindex()
	_committing=false
	changed.emit()
	return {"ok":true,"id":id,"refund":cost}

func _rebind(rows: Array) -> Array:
	return Assembly.rebind_supports(_fixed.values() + rows).filter(func(item): return not _fixed.has(item.id))

func tick(delta: float) -> void:
	if work_left>0:
		work_left=maxf(0.0,work_left-maxf(delta,0.0))
		if work_left==0: changed.emit()
	# 公开目录没有可追踪写入代次；逐字段检查，不复用上一帧的安全结论。
	if Catalog.content_reason()!="": return
	var done: Array[String]=[]
	for item in _rows:
		if item.left<=0: continue
		item.left=maxf(0,float(item.left)-maxf(0,delta))
		if item.left==0: done.append(item.id)
	if not done.is_empty():
		_reindex()
		changed.emit()
		for id in done: completed.emit(id)
func to_dict() -> Dictionary:
	var snapshot := {"version":1,"next_id":_next_id,"instances":query()}
	if surveyor: snapshot.surveyor=true
	if not site.is_empty(): snapshot.site=site.duplicate()
	if work_left>0: snapshot.work_left=work_left
	if _estate_phase>0:
		snapshot.estate_phase=_estate_phase
		snapshot.estate_plot=_estate_plot
		if not _estate_borrowed.is_empty(): snapshot.estate_borrowed=_estate_borrowed.duplicate(true)
		if not _old_estate: snapshot.cottage=true
	if _starter_planters_initialized:
		snapshot.starter_planters = true
		snapshot.starter_planters_packed = true
	return snapshot
func validate_layout_snapshot(data: Dictionary) -> String:
	return validate_snapshot(data, _fixed.values())

func from_dict(data: Dictionary) -> bool:
	if validate_layout_snapshot(data)!="": return false
	surveyor=data.get("surveyor",false)
	site=data.get("site",{}).duplicate()
	work_left=float(data.get("work_left",0))
	_estate_phase=int(data.get("estate_phase",0))
	_estate_plot=int(data.get("estate_plot",0)) if _estate_phase>0 or not site.is_empty() else -1
	_old_estate=_estate_phase>=6 and not data.get("cottage",false)
	_estate_borrowed.clear()
	for key in data.get("estate_borrowed",{}):
		if str(key) in ["wood","soil","coins"]:
			_estate_borrowed[str(key)]=int(data.estate_borrowed[key])
	_rows=data.instances.duplicate(true);_next_id=int(data.next_id)
	_introduced_planters.clear()
	_starter_planters_initialized = bool(data.get("starter_planters", false))
	if _fixed.has("@starter/DeckSE"):
		var beds := _packed_starter_planters()
		if not _starter_planters_initialized:
			_place_starter_planters(beds)
		elif not data.get("starter_planters_packed", false):
			_reposition_starter_planters(beds)
	_reindex()
	restored.emit()
	changed.emit()
	return true

func take_introduced_planters() -> Array[String]:
	var ids := _introduced_planters.duplicate()
	_introduced_planters.clear()
	return ids

func _packed_starter_planters() -> Array[Dictionary]:
	var front: Dictionary = _fixed["@starter/DeckSE"]
	var center := Vector2(front.px, front.pz) + Vector2(-.2, -2.5)
	var size: Vector2 = Catalog.RECIPES.planter.footprint
	var beds: Array[Dictionary] = []
	for z in range(-1, 2):
		for x: float in [-.5, .5]:
			var point := center + Vector2(x, z) * size
			var support: String = front.id
			for tile: Dictionary in _fixed.values():
				if Catalog.footprint_rect(tile).has_point(point):
					support = tile.id
					break
			beds.append({"kind":"planter","px":point.x,"pz":point.y,"turn":0,"support":support})
	return beds

func _reposition_starter_planters(beds: Array[Dictionary]) -> void:
	var front: Dictionary = _fixed["@starter/DeckSW"]
	var moved := {}
	var index := 0
	for z: float in [-3.55, -0.35]:
		for x: float in [-0.9, 2.5, 5.9]:
			for row: Dictionary in _rows:
				if row.kind == "planter" and row.turn == 0 and row.left == 0 \
					and Catalog.same_level(Catalog.elevation(row), 0.0) and str(row.support).begins_with("@starter/") \
					and Vector2(row.px, row.pz).is_equal_approx(Vector2(front.px, front.pz) + Vector2(x, z)):
					moved[row.id] = row.merged(beds[index], true)
					break
			index += 1
	if moved.is_empty(): return
	var occupied := _fixed.values() + _rows.filter(func(row): return not moved.has(row.id))
	for bed: Dictionary in moved.values():
		if Assembly.reason(bed, occupied) != "": return
	for i in _rows.size():
		if moved.has(_rows[i].id): _rows[i] = moved[_rows[i].id]

func _place_starter_planters(beds: Array[Dictionary]) -> void:
	_starter_planters_initialized = true
	var proposed := _fixed.values() + _rows
	# Check against the existing layout first. The six computed footprints
	# share their edges, so the usual clearance between loose items is unnecessary here.
	if beds.all(func(bed): return Assembly.reason(bed, proposed) == ""):
		for bed in beds: _add_starter_planter(bed)
		return
	var front: Dictionary = _fixed["@starter/DeckSW"]
	# Occupied legacy spots can use another free place on the same starter deck.
	for z in range(-6, 4):
		for x in range(-3, 14):
			var request := {"kind":"planter","px":float(front.px)+x*.5,"pz":float(front.pz)+z*.5,"turn":0}
			for support: Dictionary in _fixed.values():
				if Catalog.is_dock(support.kind): continue
				request.support = support.id
				if Assembly.reason(request, proposed) != "": continue
				_add_starter_planter(request)
				proposed.append(_rows.back())
				break
			if _introduced_planters.size() == 6: return

func _add_starter_planter(request: Dictionary) -> void:
	var item := _record(request, "built_%d" % _next_id, 0.0)
	_rows.append(item)
	_introduced_planters.append(item.id)
	_next_id += 1

static func empty_snapshot() -> Dictionary: return {"version":1,"next_id":1,"instances":[]}

static func validate_snapshot(data: Dictionary, fixed: Array = []) -> String:
	var drift:=Catalog.verify_content()
	if drift!="": return drift
	if not data.get("cottage",false) is bool: return "Invalid cottage plan"
	var phase: Variant=data.get("estate_phase",0)
	if not (phase is float or phase is int) or not is_finite(float(phase)) or phase!=floor(phase) or phase<0 or phase>Estate.STAGES.size(): return "Invalid estate phase"
	if not data.get("surveyor",false) is bool: return "Invalid survey tool"
	var remaining: Variant=data.get("work_left",0)
	if typeof(remaining) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(remaining) or remaining<0 or remaining>WORK_SECONDS or (remaining>0 and phase==0): return "Invalid site time"
	if data.has("site"):
		var mark: Variant=data.site
		if not mark is Dictionary or mark.size()!=4 or not mark.get("anchor") is String or not data.get("surveyor",false): return "Invalid site"
		for key in ["x","z","turn"]:
			if typeof(mark.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(mark[key]) or absf(mark[key])>100000: return "Invalid dimensions"
		if mark.turn!=floor(mark.turn) or mark.turn<0 or mark.turn>3: return "Invalid orientation"
		if not data.get("instances") is Array: return "Invalid site data"
		if phase<Estate.STAGES.size() or remaining>0:
			var found:=false
			for part in fixed+data.instances:
				if not part is Dictionary: return "Invalid component"
				if part.get("id")==mark.anchor and part.get("kind")=="platform_5x5" and part.get("px")==mark.x and part.get("pz")==mark.z and part.get("left")==0 and part.get("py",0)==0: found=true
			if not found and (not fixed.is_empty() or not mark.anchor.begins_with("@starter/")): return "Missing anchor"
	if data.has("estate_plot"):
		var plot: Variant=data.estate_plot
		if phase==0 or not (plot is int or plot is float) or not is_finite(plot) or plot!=floor(plot) or plot<0 or plot>=Estate.PLOTS.size(): return "Invalid estate plot"
	if data.has("estate_borrowed"):
		var borrowed: Variant=data.estate_borrowed
		if not borrowed is Dictionary or borrowed.is_empty() or float(phase)<=0.0: return "Invalid estate borrowed supplies"
		for key in borrowed:
			if not str(key) in ["wood","soil","coins"]: return "Invalid estate borrowed supplies"
			var amount: Variant=borrowed[key]
			if typeof(amount) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(amount)) or float(amount)!=floor(float(amount)) or float(amount)<=0.0 or float(amount)>1000000.0:
				return "Invalid estate borrowed supplies"
	for key in ["starter_planters", "starter_planters_packed"]:
		if data.has(key) and not data[key] is bool: return "Invalid starter planter state"
	if data.get("version")!=1 or not data.get("instances") is Array: return "Invalid building snapshot"
	var sequence: Variant=data.get("next_id")
	if not (sequence is float or sequence is int) or not is_finite(float(sequence)) or sequence<1 or sequence!=floor(sequence):
		return "Invalid building sequence"
	var validator=load("res://src/building/building_service.gd").new()
	var ids: Dictionary={}
	var needs_starter := false
	# Validate scalar contracts first. All supports are indexed before any
	# furnishing is checked: a moved box can use a deck built later than itself.
	for raw in data.instances:
		if not raw is Dictionary: return "Invalid building record"
		if raw.has("exclude_id") or raw.has("operation") or raw.has("snap_step") or raw.has("origin"):
			return "Transient building command cannot be saved as layout"
		for key in ["id","kind","support"]:
			if not raw.get(key) is String: return "Missing building string: "+key
		if raw.has("positioned") and (raw.kind!="deck" or not raw.positioned is bool): return "Invalid positioned board"
		for key in ["x","z","px","pz","turn","left"]:
			var value: Variant=raw.get(key)
			if not (value is float or value is int) or not is_finite(float(value)): return "Invalid building number: "+key
		for key in ["x","z","turn"]:
			if raw[key]!=floor(raw[key]): return "Fractional building grid"
		if raw.turn<0 or raw.turn>3 or raw.left<0: return "Invalid building rotation/timer"
		if not Catalog.RECIPES.has(raw.kind) or raw.left>Catalog.RECIPES[raw.kind].seconds: return "Invalid building recipe/timer"
		if raw.has("estate") and (not raw.estate is String or not raw.estate in Estate.TRIMS): return "Invalid estate finish"
		if raw.has("paint"):
			var colour: Variant=raw.paint
			if not (colour is int or colour is float) or not is_finite(float(colour)) or colour!=floor(colour) or colour<1 or colour>=Paint.COLORS.size() or not Paint.accepts(raw.kind) or raw.left>0: return "Invalid paint"
		if raw.has("ambience"):
			var choice: Variant = raw.ambience
			if not (choice is int or choice is float) or not is_finite(choice) or choice != floor(choice) or choice < 0 or choice > int(AMBIENCE_MAX.get(raw.kind,-1)) or raw.left > 0:
				return "Invalid furnishing ambience"
		needs_starter = needs_starter or raw.support.begins_with("@starter/") or Catalog.is_dock(raw.kind)
		var suffix: String=raw.id.trim_prefix("built_")
		if not suffix.is_valid_int() or raw.id!="built_%d"%int(suffix) or int(suffix)<1 or int(suffix)>=sequence or ids.has(raw.id):
			return "Invalid building identity"
		ids[raw.id]=true
		if raw.has("py"):
			var height: Variant=raw.py
			if not (height is float or height is int) or not is_finite(float(height)): return "Invalid building height"
		validator._rows.append(raw.duplicate(true))
	# 先拒绝非有限标量，再计算JSON容量，避免坏档进入序列化器产生NaN警告。
	if _layout_bytes(data.instances,int(sequence))>Catalog.MAX_LAYOUT_BYTES: return "Building layout exceeds save byte budget"
	if fixed.is_empty() and needs_starter: fixed = Catalog.starter_rows()
	for item: Dictionary in fixed: validator._fixed[item.id] = item
	var elevated_platforms: Array=[]
	for raw in validator._rows:
		var request: Dictionary = raw.duplicate()
		request.exclude_id = raw.id
		if validator.geometry_reason(request,false)!="": return "Invalid building support or overlap"
		if Catalog.is_platform(str(raw.kind)) and not Catalog.same_level(Catalog.elevation(raw),0.0): elevated_platforms.append(raw)
	if not elevated_platforms.is_empty():
		# 恢复允许历史水面孤台，但高层必须从真实完工承载根派生。
		# 在完整候选集上求不动点，不能让互接平台或命名引用自行形成根。
		var rooted: Array[String]=Assembly.rooted_ids(validator.layout())
		for raw in elevated_platforms:
			if not rooted.has(str(raw.id)): return "Elevated building platform has no rooted support"
	return ""

## One carpentry commission per stage. Construct a private candidate in support
## order. Only after the last check do we settle and publish the whole batch.
const Estate = preload("res://src/building/estate_plan.gd")
var _estate_phase := 0
var _old_estate := false
var _commissioning := false
## Materials and caps Woodworker has let the player use for the delivered stage.
var _estate_borrowed: Dictionary = {}

var _estate_plot := -1

# Permit exact replacements for dismantled supports in finished phases.
func _repair_in_site(request: Dictionary, anchor: Dictionary) -> bool:
	if Catalog.is_furnishing(request.kind): return false
	for phase in _estate_phase:
		for piece in Estate.new(anchor,phase,_old_estate,_estate_plot).rows:
			if piece.kind!=request.kind or piece.turn!=request.get("turn",0): continue
			if Catalog.same_level(piece.py,Catalog.elevation(request)) and Catalog.footprint_rect(request).is_equal_approx(Catalog.footprint_rect(piece)):
				return true
	return false

const WORK_SECONDS := 6.0
var surveyor := false
var site: Dictionary={}
var work_left := 0.0

func take_surveyor() -> Dictionary:
	var reason:=recipe_reason("estate_cottage")
	if reason!="": return {"ok":false,"reason":reason}
	if _estate_phase>0 or not site.is_empty(): return {"ok":false,"reason":"已有住宅工程，请查看施工单。"}
	surveyor=true
	return {"ok":true,"message":"已领取测量器 · 到制造区木台边按 K 使用"}

func awaiting_foundation() -> bool:
	return not site.is_empty() and (_estate_phase<3 or (_estate_phase==3 and work_left>0))

func site_reserved() -> bool:
	return not site.is_empty() and (_estate_phase<Estate.STAGES.size() or work_left>0)

func measure(turn: int) -> Dictionary:
	var report: Dictionary={"reason":"请到制造区已完工的木台边测量","mark":{}}
	if not surveyor or not site.is_empty() or _estate_phase!=0 or turn<0 or turn>3 or not _ports.has("actor"): return report
	var actor: Dictionary=_ports.actor.call()
	if actor.mode!=0 or context_reason()!="": return report
	var at: Vector3=actor.position-Catalog.ORIGIN
	if absf(at.y)>0.5: return report
	var tiles:=layout()
	for tile in tiles:
		if tile.kind!="platform_5x5" or tile.left>0 or Catalog.elevation(tile)>0.01: continue
		if not Catalog.footprint_rect(tile).has_point(Vector2(at.x,at.z)): continue
		report.mark={"anchor":tile.id,"x":tile.px,"z":tile.pz,"turn":turn}
		report.reason=_site_issue(report.mark,tiles)
		break
	return report

func _site_issue(mark: Dictionary, tiles: Array) -> String:
	for area: Rect2 in Estate.areas(mark):
		for item in tiles:
			if area.grow(-0.002).intersects(Catalog.footprint_rect(item)): return "已有建筑占地，请换方向或换一块木台"
			if Catalog.is_dock(item.kind) and area.intersects(Catalog.dock_water(item)): return "请保留码头水道"
	for phase in 3:
		var plan:=Estate.new({"px":mark.x,"pz":mark.z},phase)
		plan.align(mark)
		for tile in plan.rows:
			var reason: String=_ports.space_reason.call(tile)
			if reason!="": return reason
	return ""

func stake(mark: Dictionary) -> Dictionary:
	if _commissioning or _committing or mark.is_empty(): return {"ok":false,"reason":"请重新测量"}
	var actual:=measure(int(mark.turn))
	if actual.mark!=mark or actual.reason!="": return {"ok":false,"reason":"位置已变或有阻挡，请重新测量"}
	var reason:=recipe_reason("estate_cottage")
	if reason!="": return {"ok":false,"reason":reason}
	site=actual.mark.duplicate()
	_estate_plot=0
	changed.emit()
	return {"ok":true}

# Preserve the original save cursor. Only older paid projects can be
# partway through the former three floor batches.
func _stage_number() -> int:
	return maxi(0,_estate_phase-2) if _estate_phase>=3 else 0

func _current_plan():
	var plan:=Estate.new(_fixed["@starter/DeckSE"],_estate_phase,_old_estate,maxi(0,_estate_plot))
	if _estate_phase<3:
		for batch in range(_estate_phase+1,3):
			plan.rows.append_array(Estate.new(_fixed["@starter/DeckSE"],batch,_old_estate,maxi(0,_estate_plot)).rows)
	if not site.is_empty(): plan.align(site)
	return plan

func estate_status() -> Dictionary:
	var info := {"stage":_stage_number(),"stages":["引桥与整片木台"]+Estate.STAGES.slice(3),"cost":{},"reason":"","done":_estate_phase==Estate.STAGES.size() and work_left<=0,"owed":_estate_borrowed.duplicate(true),"working":work_left>0.0}
	info.measured=not site.is_empty() or _estate_phase>0
	info.tool=surveyor
	if info.done: return info
	if work_left>0:
		info.reason="正在施工 · 还需 %d 秒"%ceili(work_left)
		info.stage=maxi(0,_stage_number()-1)
		return info
	if not info.measured:
		info.reason="站在制造区木台边，用测量器朝外划地。" if surveyor else "去隧道街找木头叔，选择潮汐小筑领取测量器。"
		return info
	info.reason=context_reason()
	if info.reason!="" or not _fixed.has("@starter/DeckSE"): return info
	var plan=_current_plan()
	info.cost=plan.cost()
	info.cost.coins=[18,13,7][_estate_phase] if _estate_phase<3 else 5+_estate_phase
	if not _estate_borrowed.is_empty():
		info.reason="上一期先借的料还没还清。还上了，木头叔就接着建下一期。"
		return info
	for part in plan.rows:
		info.reason = recipe_reason(part.kind)
		if info.reason != "": return info
	info.reason = _energy_blocked("build")
	return info

func commission_estate(expected: int, borrow := false) -> Dictionary:
	if _committing or _commissioning or expected!=_stage_number(): return {"ok":false,"reason":"进度已变，请重看图纸。"}
	if work_left>0: return {"ok":false,"reason":"本期尚未竣工"}
	var info := estate_status()
	if info.done: return {"ok":false,"reason":"庄园已竣工。"}
	if info.reason!="": return {"ok":false,"reason":info.reason}
	_commissioning=true
	var result := _estate_transaction(info, borrow)
	_commissioning=false
	_committing=false
	if result.ok:
		changed.emit()
		for id in result.ids: completed.emit(id)
	return result

func repay_estate() -> Dictionary:
	if _committing or _commissioning: return {"ok":false,"reason":"正在结算，请稍后再来。"}
	if work_left>0: return {"ok":false,"reason":"正在施工，等这一期交付完成再还。"}
	if _estate_borrowed.is_empty(): return {"ok":false,"reason":"没有待还的借料。"}
	var drift := Catalog.verify_content()
	if drift != "": return {"ok":false,"reason":drift}
	_committing = true
	var paid: bool = _ports.pay.call(_estate_borrowed.duplicate(true))
	_committing = false
	if not paid: return {"ok":false,"reason":"木板、泥土或瓶盖还不够，备齐了再来还清。"}
	_estate_borrowed.clear()
	changed.emit()
	return {"ok":true,"reason":"上一期的借料还清了，木头叔说下一期随时可以开工。"}

func _estate_transaction(info: Dictionary, borrow := false) -> Dictionary:
	var plan=_current_plan()
	var before := layout()
	var candidate := before.duplicate()
	var additions: Array[Dictionary] = []
	var ids: Array[String] = []
	for part in plan.rows:
		if not Catalog.api_enabled(part.kind): return {"ok":false,"reason":"本期配方已停用。"}
		var row: Dictionary = _record(part,"built_%d"%(_next_id+ids.size()),0.0)
		row.estate = part.estate
		if row.kind in ["oil_lamp","lamp_post","cottage_lantern"]: row.ambience=2
		if part.has("ambience"): row.ambience=part.ambience
		var supports := Assembly.support_ids(row,candidate)
		if Assembly.profile(row)=="roof": supports=Assembly.bearing_ids(row,candidate)
		if Catalog.is_platform(row.kind):
			if supports.is_empty() and Assembly.bearing_ids(row,candidate).is_empty():
				return {"ok":false,"reason":"缺少连接木台，请先补回拆掉的支撑。"}
		elif not supports.is_empty(): row.support=supports.front()
		var reason := Assembly.reason(row,candidate)
		if reason=="": reason=_ports.space_reason.call(row)
		if reason!="": return {"ok":false,"reason":Catalog.RECIPES[row.kind].name+" · "+reason}
		candidate.append(row)
		additions.append(row)
		ids.append(row.id)
	var proposed := query()+additions
	if _layout_bytes(proposed,_next_id+ids.size())>Catalog.MAX_LAYOUT_BYTES:
		return {"ok":false,"reason":"建造存档空间不足"}
	if _ports.has("capacity_reason"):
		var limit: String = _ports.capacity_reason.call(proposed)
		if limit!="": return {"ok":false,"reason":limit}
	if _ports.has("layout_reason"):
		var command: Dictionary = additions.front().duplicate()
		command.operation="estate"
		var issue: String = _ports.layout_reason.call(before,candidate,command)
		if issue!="": return {"ok":false,"reason":issue}
	var drift := Catalog.verify_content()
	if drift!="": return {"ok":false,"reason":drift}
	_committing=true
	if not borrow:
		if not _ports.pay.call(info.cost.duplicate()):
			return {"ok":false,"reason":"材料不足，备齐本期再来。"}
	else:
		_estate_borrowed=info.cost.duplicate(true)
	_spend_energy("build")
	_rows.append_array(additions)
	_next_id+=ids.size()
	work_left=WORK_SECONDS
	_estate_phase=maxi(3,_estate_phase+1)
	_reindex()
	return {"ok":true,"ids":ids,"reason":"","borrowed":borrow}

const Paint = preload("res://src/building/cottage_paint.gd")
func paint_piece(bucket: String,id: String,colour: int) -> bool:
	if _committing or _commissioning or context_reason()!="" or colour<0 or colour>=Paint.COLORS.size(): return false
	var tool := row(bucket)
	if tool.get("kind")!="cottage_paint" or tool.left>0 or not _by_id.has(id): return false
	var item: Dictionary=_by_id[id]
	if item.left>0 or not Paint.accepts(item.kind): return false
	var after := query()
	for piece in after:
		if piece.id==id:
			if colour: piece.paint=colour
			else: piece.erase("paint")
			break
	if _layout_bytes(after,_next_id)>Catalog.MAX_LAYOUT_BYTES: return false
	if _ports.get("capacity_reason",Callable()).is_valid() and _ports.capacity_reason.call(after)!="": return false
	if colour: item.paint=colour
	else: item.erase("paint")
	return true
