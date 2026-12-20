extends RefCounted
## Pure content policy. Stable IDs, support sockets and 3D separation; no scene reads.
const Catalog=preload("res://src/building/building_catalog.gd")
## 纯吸附实现由规则层持有；Catalog 旧入口按需显式装配，不依赖静态初始化顺序。
static func snap_stairs(request: Dictionary,rows: Array,edge_assist: bool=true) -> Dictionary:
	var result:=request.duplicate(true)
	var supports: Array=support_ids(result,rows)
	result.support="" if supports.is_empty() else supports[0]
	if not edge_assist: return result
	var cursor:=Vector2(float(request.px),float(request.pz))
	var extent:=Catalog.platform_extent(str(request.kind),int(request.get("turn",0)))
	var guides: Array=[]
	for other in rows:
		if float(other.left)>0.0: continue
		if Catalog.is_platform(str(other.kind)) and Catalog.same_level(Catalog.elevation(other),Catalog.elevation(request)): guides.append({"rect":Catalog.footprint_rect(other),"stair":{}})
		elif profile(other)=="stairs":
			if Catalog.same_level(Catalog.elevation(other),Catalog.elevation(request)) or Catalog.same_level(Catalog.elevation(other)+Catalog.stair_rise(other),Catalog.elevation(request)): guides.append({"rect":Catalog.footprint_rect(other),"stair":other})
	if Catalog.same_level(Catalog.elevation(request),0.0) and not Catalog.has_starter(rows): guides.append({"rect":Catalog.BASE,"stair":{}})
	guides.sort_custom(func(a,b): return not a.stair.is_empty() and b.stair.is_empty())
	var best_distance:=Catalog.STAIR_SNAP_DISTANCE*Catalog.STAIR_SNAP_DISTANCE
	var stair_match:=false
	for entry in guides:
		if stair_match and entry.stair.is_empty(): continue
		var guide: Rect2=entry.rect
		if not entry.stair.is_empty() and (Catalog.stairs_parallel(result,entry.stair) or supports.has(str(entry.stair.id))) and reason(result,rows)=="": return result
		var xs: Array=[cursor.x,guide.position.x-extent.x/2,guide.end.x+extent.x/2,guide.position.x+extent.x/2,guide.end.x-extent.x/2,guide.get_center().x]
		var zs: Array=[cursor.y,guide.position.y-extent.y/2,guide.end.y+extent.y/2,guide.position.y+extent.y/2,guide.end.y-extent.y/2,guide.get_center().y]
		for x: float in xs:
			for z: float in zs:
				var distance:=cursor.distance_squared_to(Vector2(x,z))
				if distance<0.000000001 or distance>=best_distance: continue
				var candidate:=request.duplicate(true);candidate.px=x;candidate.pz=z
				var ids: Array=support_ids(candidate,rows)
				if ids.is_empty(): continue
				candidate.support=ids[0]
				if not entry.stair.is_empty() and not Catalog.stairs_parallel(candidate,entry.stair) and not ids.has(str(entry.stair.id)): continue
				if reason(candidate,rows)!="": continue
				best_distance=distance;result=candidate
				if not entry.stair.is_empty(): stair_match=true
	return result
static func profile(row: Dictionary) -> String: return str(Catalog.RECIPES.get(str(row.get("kind","")),{}).get("profile",""))
static func is_overhead(kind: String) -> bool:
	return Catalog.RECIPES.get(kind,{}).get("profile","") in ["roof","beam"]

## Roofs sit on top. A beam finishes flush with the same sockets.
static func mounting_height(kind: String, support: Dictionary) -> float:
	if support.is_empty() or support.left>0 or profile(support) not in ["post","wall","door","window","beam"]: return INF
	var top:=Catalog.elevation(support)+Catalog.component_height(support)
	return top-(float(Catalog.RECIPES[kind].height) if Catalog.RECIPES[kind].profile=="beam" else 0.0)

## A player at the foot of this upright can finish this storey from below.
## Use the same real bearing as placement, never an arbitrary support ID.
static func reachable_from_below(row: Dictionary,support: Dictionary,feet: float) -> bool:
	if not is_overhead(str(row.kind)) or profile(support) not in ["post","wall","door","window"]: return false
	return absf(feet-Catalog.elevation(support))<0.5 and not bearing_ids(row,[support]).is_empty()

static func center(row: Dictionary) -> Vector2: return Catalog.footprint_rect(row).get_center()
static func turn_point(p: Vector2, row: Dictionary) -> Vector2:
	return center(row)+p.rotated(-float(row.get("turn",0))*PI/2)
static func sockets(row: Dictionary) -> Array[Vector2]:
	var result: Array[Vector2]=[]
	if profile(row)=="post": result.append(center(row))
	if profile(row) in ["wall","window","door","beam"]:
		result.append(turn_point(Vector2(-Catalog.RECIPES[row.kind].footprint.x/2,0),row));result.append(turn_point(Vector2(Catalog.RECIPES[row.kind].footprint.x/2,0),row))
	return result
static func required_sockets(row: Dictionary) -> Array[Vector2]:
	var extent: Vector2=Catalog.RECIPES[row.kind].footprint
	var result: Array[Vector2]=[]
	if profile(row)=="beam":
		result.append(turn_point(Vector2(-Catalog.RECIPES[row.kind].footprint.x/2,0),row));result.append(turn_point(Vector2(Catalog.RECIPES[row.kind].footprint.x/2,0),row))
	else:
		for x in [-extent.x/2,extent.x/2]:
			for z in [-extent.y/2,extent.y/2]: result.append(turn_point(Vector2(x,z),row))
	return result
static func joint_points(row: Dictionary) -> Array[Vector2]:
	if profile(row)=="post": return [center(row)]
	var half: float=Catalog.RECIPES[row.kind].footprint.x/2
	return [turn_point(Vector2(-half,0),row),turn_point(Vector2(half,0),row)]
static func joint_overlap(a: Dictionary,b: Dictionary) -> bool:
	var overlap:=Catalog.footprint_rect(a).intersection(Catalog.footprint_rect(b))
	if overlap.size.x>.32 or overlap.size.y>.32: return false
	for point in joint_points(a):
		for other in joint_points(b):
			if point.distance_to(other)<=.23: return true
	return false
## Every socket owner at a required point counts. A post corner and the end of a
## wall are the same point, so taking only the first match let build order decide
## whether a floor found the bearing its `support` names — validation then failed
## a layout that had been accepted moments earlier.
static func bearing_ids(row: Dictionary, rows: Array) -> Array[String]:
	var ids: Array[String]=[]
	var own:=str(row.get("exclude_id",row.get("id","")))
	var shape:=Catalog.footprint_rect(row).grow(0.26)
	var target:=Catalog.elevation(row)
	if profile(row)=="beam": target+=float(Catalog.RECIPES[row.kind].height)
	for other in rows:
		if str(other.id)==own or other.left>0: continue
		if not Catalog.same_level(Catalog.elevation(other)+Catalog.component_height(other),target): continue
		for socket in sockets(other):
			if shape.has_point(socket):
				ids.append(str(other.id));break
	return ids
## All placement consumers use the same height-aware support lookup. A stair's
## high edge is a connection, never a pretend rectangular floor under a prop.
static func support_ids(row: Dictionary,rows: Array) -> Array[String]:
	var ids: Array[String]=[]
	var kind:=str(row.get("kind",""))
	if not Catalog.RECIPES.has(kind): return ids
	var own:=str(row.get("exclude_id",row.get("id","")))
	var height:=Catalog.elevation(row)
	var shape:=Catalog.footprint_rect(row)
	if Catalog.is_platform(kind):
		if Catalog.same_level(height,0.0) and not Catalog.has_starter(rows) and Catalog.contact_length(shape,Catalog.BASE)>=Catalog.JOIN_MIN: ids.append("@base")
		for other in rows:
			if str(other.id)==own or float(other.left)>0.0: continue
			if Catalog.is_platform(str(other.kind)) and Catalog.same_level(Catalog.elevation(other),height) and Catalog.contact_length(shape,Catalog.footprint_rect(other))>=Catalog.JOIN_MIN: ids.append(str(other.id))
			elif profile(other)=="stairs" and Catalog.same_level(Catalog.elevation(other)+Catalog.stair_rise(other),height) and Catalog.stairs_top_contact(shape,other)>=Catalog.JOIN_MIN: ids.append(str(other.id))
		return ids
	if profile(row)=="stairs": return Catalog.stair_support_ids(row,rows)
	if Catalog.same_level(height,0.0) and not Catalog.has_starter(rows) and Catalog.BASE.grow(.11).intersects(shape): ids.append("@base")
	for other in Catalog.platform_rows_at_level(rows,height):
		if str(other.id)!=own and Catalog.footprint_rect(other).grow(.11).intersects(shape): ids.append(str(other.id))
	if str(Catalog.RECIPES[kind].get("placement",""))=="top":
		for id in bearing_ids(row,rows):
			if not ids.has(id): ids.append(id)
	return ids
## Pure geometry: overlap, floor, bearings. Whether a new platform may start
## where it stands is a build-eligibility question and lives in BuildingService.
static func rooted_ids(rows: Array) -> Array[String]:
	# 只从水面平台和固定底板向外扩展，平台互接不能凭循环制造承载根。
	var ids: Array[String]=[]
	var resolved: Array=[]
	var pending:=rows.duplicate()
	var changed:=true
	while changed:
		changed=false
		for row in pending.duplicate():
			var candidate: Dictionary=row.duplicate()
			var ready:=Catalog.is_platform(str(row.kind)) and Catalog.same_level(Catalog.elevation(row),0.0)
			var supports:=support_ids(candidate,resolved)
			if not ready and Catalog.is_platform(str(row.kind)):
				ready=not supports.is_empty() or not bearing_ids(candidate,resolved).is_empty()
			elif not Catalog.is_platform(str(row.kind)):
				for id in supports:
					candidate.support=id
					if reason(candidate,resolved,false)=="": ready=true;break
			if not ready: continue
			ids.append(str(row.id));pending.erase(row);changed=true
			# 施工预留有承载依赖，但尚不能支撑下一件。
			if float(row.left)<=0.0: resolved.append(row)
	return ids
static func rebind_supports(rows: Array) -> Array:
	var result:=rows.duplicate(true)
	for row in result:
		var ids:=support_ids(row,result)
		if Catalog.is_platform(str(row.kind)):
			ids=bearing_ids(row,result)
			# 平台共边关系不存为主支撑，防止保存出 A↔B 循环。
			for other in result:
				if str(other.id)!=str(row.id) and float(other.left)<=0.0 and profile(other)=="stairs" and Catalog.same_level(Catalog.elevation(other)+Catalog.stair_rise(other),Catalog.elevation(row)) and Catalog.stairs_top_contact(Catalog.footprint_rect(row),other)>=Catalog.JOIN_MIN: ids.append(str(other.id))
		if not ids.has(str(row.get("support",""))):
			ids.sort()
			row.support=""
			for id in ids:
				row.support=id
				if reason(row,result,false)=="": break
	return result
static func reason(row: Dictionary, rows: Array,strict_clearance: bool=true) -> String:
	var kind:=str(row.get("kind",""))
	if not Catalog.RECIPES.has(kind): return "未知组件"
	for key in ["px","pz","py"]:
		var v: Variant=row.get(key,0.0)
		if not (v is float or v is int) or not is_finite(float(v)): return "组件坐标格式错误"
	var shape:=Catalog.footprint_rect(row)
	if not shape.position.is_finite() or not shape.size.is_finite(): return "组件坐标超出数值精度"
	var own:=str(row.get("exclude_id",row.get("id","")))
	var p:=profile(row)
	var h:=Catalog.elevation(row)
	var definition: Dictionary=Catalog.RECIPES[kind]
	for other: Dictionary in rows:
		if other.id == own: continue
		if Catalog.is_dock(other.kind):
			if shape.grow(-0.001).intersects(Catalog.footprint_rect(other)): return "码头甲板只用于上下船"
			if Catalog.same_level(h, 0.0) and shape.grow(-0.001).intersects(Catalog.dock_water(other)): return "请保留码头外侧的停船水面"
			if Catalog.is_dock(kind) and Catalog.dock_water(row).grow(-0.001).intersects(Catalog.dock_water(other)):
				return "请留出独立的停船水面"
		if Catalog.is_dock(kind) and (shape.grow(-0.001).intersects(Catalog.footprint_rect(other)) or (Catalog.same_level(Catalog.elevation(other), 0.0) and Catalog.dock_water(row).grow(-0.001).intersects(Catalog.footprint_rect(other)))):
			return "码头需要空甲板和外侧停船水面"
	if Catalog.is_dock(kind):
		if not Catalog.same_level(h, 0.0): return "码头只能建在水面层"
		if not Catalog.has_starter(rows) and Catalog.dock_water(row).grow(-0.001).intersects(Catalog.BASE): return "码头朝外的一侧需要停船水面"
		var platforms := rows.filter(func(other): return other.id != own and not Catalog.is_dock(other.kind))
		if not Catalog.dock_join(row, Catalog.platform_tiles_at_level(platforms, 0.0)):
			return "请把码头后沿接到已完工的木平台"
	if Catalog.is_platform(kind):
		if not Catalog.valid_level(h): return "平台需要放在有效的楼层平面"
		var named:=str(row.get("support",""))
		if named!="" and not support_ids(row,rows).has(named) and not bearing_ids(row,rows).has(named): return "平台指定的承载构件没有真实同高接缝或顶部挂点"
		if not Catalog.has_starter(rows) and Catalog.same_level(h,0.0) and shape.grow(-0.001).intersects(Catalog.BASE): return "不能覆盖原有平台"
		for other in rows:
			if str(other.id)!=own and Catalog.is_platform(str(other.kind)) and Catalog.same_level(Catalog.elevation(other),h) and Catalog.footprint_rect(other).grow(-0.001).intersects(shape): return "同一楼层的平台不能重叠"
		return ""
	var support: Dictionary={}
	if str(row.get("support",""))=="@base": support=Catalog.fixed_support()
	for other in rows:
		if str(other.id)==str(row.get("support","")): support=other;break
	if support.get("id") == "@base" and Catalog.has_starter(rows):
		for other in rows:
			if str(other.id).begins_with("@starter/") and not Catalog.is_dock(other.kind) and Catalog.footprint_rect(other).grow(.11).intersects(shape):
				support = other
				break
		if support.id == "@base": return "原平台已替换，请选择组件脚下的实际支撑"
	if support.is_empty() or support.left>0 or str(support.id)==own: return "需要已完工的承载组件"
	var top:=str(definition.get("placement",""))=="top"
	var bearing_support:=top and bearing_ids(row,rows).has(str(support.id))
	if p=="stairs":
		if not Catalog.valid_level(h) or not Catalog.valid_level(h+Catalog.stair_rise(row)): return "楼梯高度超出有效范围"
		if not Catalog.stair_support_ids(row,rows).has(str(support.id)): return "楼梯低端需要至少0.6米真实同高接缝"
	elif not bearing_support:
		if not Catalog.valid_level(h): return "请选择已有平台或楼梯顶部的楼层平面"
		var tiles:=Catalog.platform_tiles_at_level(rows,h)
		if not ((str(support.id)=="@base" and Catalog.same_level(h,0.0)) or (Catalog.is_platform(str(support.kind)) and Catalog.same_level(Catalog.elevation(support),h))): return "支撑楼层不匹配"
		var supporting_rect: Rect2=Catalog.BASE if str(support.id)=="@base" else Catalog.footprint_rect(support)
		if not supporting_rect.grow(.11).intersects(shape): return "请选择组件脚下的实际支撑"
		# Structural joints may meet exactly at the outside edge; decorations stay inside.
		var inset:=0.0 if definition.get("group","")=="structure" else 0.04
		var test_shape:=shape.grow(inset)
		if p in ["wall","window","door","railing","post"]: test_shape=shape.grow(-minf(shape.size.x,shape.size.y)*0.49)
		if definition.get("group","")=="structure":
			for i in tiles.size(): tiles[i]=tiles[i].grow(.01)
		if not Catalog.covered(test_shape,tiles):
			# A saved wall may have shared its end with the former fixed starter deck.
			# Keep the saved transform when its named board still carries the wall.
			var end_inset := Vector2(.15, 0).rotated(int(row.turn) * PI / 2.0).abs()
			var carried := Rect2(test_shape.position + end_inset, test_shape.size - end_inset * 2)
			if strict_clearance or not Catalog.has_starter(rows) or not Catalog.same_level(h, 0.0) \
				or p not in ["wall","window","door","railing"] or not str(support.id).begins_with("built_") \
				or not Catalog.covered(carried,[supporting_rect.grow(.01)]) \
				or not Catalog.covered(test_shape,tiles + Catalog.previous_starter_tiles(false)):
				return "组件需要完整落在当前楼层承载面内"
	for other in rows:
		if str(other.id)==own or Catalog.is_deck(str(other.kind)): continue
		var other_h:=Catalog.elevation(other)
		var other_height:=Catalog.component_height(other)
		if h>=other_h+other_height-0.015 or other_h>=h+Catalog.component_height(row)-0.015: continue
		var structural_joint: bool=definition.get("group","")=="structure" and Catalog.RECIPES[other.kind].get("group","")=="structure"
		var clearance: float=-0.008 if structural_joint or not strict_clearance else 0.0195
		if p=="stairs" and profile(other)=="stairs": clearance=-0.000001
		if not shape.grow(clearance).intersects(Catalog.footprint_rect(other)): continue
		if structural_joint:
			if kind==other.kind and center(row).distance_to(center(other))<0.02 and int(row.turn)==int(other.turn): return "挂点已有相同构件"
			# Ends/corners are real join sockets, not mutually exclusive furniture slots.
			if p in ["wall","window","door","post","beam","railing"] and profile(other) in ["wall","window","door","post","beam","railing"] and joint_overlap(row,other): continue
		return "同一高度的实体不能重叠"
	return ""
