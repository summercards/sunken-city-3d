extends RefCounted
## Sole layout owner. All scene, route, inventory and crop policies are injected.
const Assembly = preload("res://src/building/assembly_rules.gd")
const Catalog = preload("res://src/building/building_catalog.gd")
signal changed
signal completed(id: String)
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

func _proposed(request: Dictionary, operation: String, id: String) -> Array:
	var result: Array=[]
	for item in _rows:
		if item.id!=id: result.append(item.duplicate(true))
	if operation!="remove":
		result.append(_record(request,id,0.0 if operation=="move" else float(Catalog.RECIPES[request.kind].seconds)))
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
	var tired:=_energy_blocked("move")
	if tired!="": return {"ok":false,"reason":tired}
	reason=Catalog.verify_content()
	if reason!="": return {"ok":false,"reason":reason}
	_committing=true
	_spend_energy("move")
	var target: Dictionary=_by_id[id]
	var candidate:=target.duplicate(true)
	candidate.merge(request,true)
	var updated:=_record(candidate,id,0.0)
	target.clear();target.merge(updated)
	_reindex()
	_committing=false
	changed.emit()
	return {"ok":true,"id":id}

func can_remove(id: String) -> String:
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
	if _starter_planters_initialized:
		snapshot.starter_planters = true
		snapshot.starter_planters_packed = true
	return snapshot
func validate_layout_snapshot(data: Dictionary) -> String:
	return validate_snapshot(data, _fixed.values())

func from_dict(data: Dictionary) -> bool:
	if validate_layout_snapshot(data)!="": return false
	_rows=data.instances.duplicate(true);_next_id=int(data.next_id)
	_introduced_planters.clear()
	_starter_planters_initialized = bool(data.get("starter_planters", false))
	if _fixed.has("@starter/DeckSE"):
		var beds := _packed_starter_planters()
		if not _starter_planters_initialized:
			_place_starter_planters(beds)
		elif not data.get("starter_planters_packed", false):
			_reposition_starter_planters(beds)
	_reindex();changed.emit()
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
