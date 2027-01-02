extends Node3D
## Layout projection: render, walk surfaces, farm registration. Owns no saved state.
const LampPolicy = preload("res://src/building/building_lamp_policy.gd")
const Catalog = preload("res://src/building/building_catalog.gd")
const Space = preload("res://src/building/building_space.gd")
const Deck = preload("res://scenes/buildables/wood_deck.tscn")
const Plot = preload("res://scenes/buildables/cultivation_bed.tscn")
const PlotModel = preload("res://scenes/buildables/cultivation_bed_model.tscn")
const ConstructionAnimation = preload("res://src/building/construction_animation.gd")
const Furnishing = preload("res://src/building/home_furnishing.gd")
var service: RefCounted
var area: Node3D
var zone: Node3D
var field: Node3D
var bind_plot: Callable
var geometry_changed: Callable
var _base_rects: Array=[]
var _nodes := {}
var _starter: Node3D
var _completed := {}
var _fixed_footprints: Array=[]
var revision := 0
var prop_action: Callable
var home_action: Callable
var _assembly_walk: Node3D

func configure(model: RefCounted, site_zone: Node3D, ground: Node3D, farm_field: Node3D, bind: Callable, invalidate: Callable) -> void:
	add_to_group("building_lamp_power")
	zone = site_zone
	service=model;area=ground;field=farm_field;bind_plot=bind;geometry_changed=invalidate
	# These rectangles describe valid actor CENTERS, with body clearance already
	# applied to the union and its obstacles. A WalkArea-level inset would erode
	# each thin strip/seam a second time and make compact gardens unreachable.
	if "body_radius" in area: area.body_radius=0.0
	_base_rects=area.rects.duplicate()
	_starter = zone.get_node_or_null("WorkshopStarter")
	_fixed_footprints.clear()
	# Fixed planting beds are pass-through by default. Only explicitly solid
	# component metadata reserves a footprint; crops never supply collision.
	for plot in field.plots:
		if str(plot.zone_id)!="zone5" or str(plot.plot_id).begins_with("dynamic/"): continue
		if not bool(plot.get_meta("blocks_actor",false)): continue
		_fixed_footprints.append(_fixed_plot_rect(plot))
	service.changed.connect(sync)
	service.completed.connect(_play_construction)
	sync()

var _sequence: Array = []
var _shown := 0

func sequence_parts(ids: Array) -> void:
	_sequence = ids.duplicate()
	_shown = 0
	for id in ids:
		var part := node_for(id)
		if part: part.hide()

func _process(_delta: float) -> void:
	_update_lights(_delta)
	if _sequence.is_empty(): return
	var progress: float = (service.WORK_SECONDS-service.work_left)/(service.WORK_SECONDS-1.3)
	while _shown < _sequence.size() and _shown <= progress*_sequence.size():
		var id: String = _sequence[_shown]
		_shown += 1
		var part := node_for(id)
		if part:
			part.show()
			_animate_part(id)
	if _shown == _sequence.size(): _sequence.clear()

func _play_construction(id: String) -> void:
	if service.row(id).has("estate") and service.work_left>0: return
	_animate_part(id)

func _animate_part(id: String) -> void:
	var component := node_for(id)
	var row: Dictionary = service.row(id)
	if component == null or row.is_empty() or not _completed.get(id, false) or component.has_node("Construction"):
		return
	var overlay := ConstructionAnimation.new()
	overlay.name = "Construction"
	component.add_child(overlay)
	overlay.play(component, str(row.kind))

func _fixed_plot_rect(plot: Node3D) -> Rect2:
	var center: Vector3=plot.global_position-Catalog.ORIGIN
	var extent:=Vector2(1.30*absf(plot.global_basis.get_scale().x),0.90*absf(plot.global_basis.get_scale().z))
	if absf(sin(plot.global_rotation.y))>0.5: extent=Vector2(extent.y,extent.x)
	return Rect2(Vector2(center.x,center.z)-extent/2,extent)
func fixed_occupied_rects() -> Array:
	var result: Array=[]
	for plot: Node3D in field.plots:
		if str(plot.zone_id)=="zone5" and not str(plot.plot_id).begins_with("dynamic/"): result.append(_fixed_plot_rect(plot))
	return result
func node_for(id: String) -> Node3D:
	if _starter != null and id.begins_with("@starter/"):
		return _starter.get_node_or_null(id.trim_prefix("@starter/"))
	return _nodes.get(id)

func change_ambience(spot: Node3D) -> Dictionary:
	if node_for(spot.instance_id) != spot or not spot.can_interact(): return {}
	var count := int(service.AMBIENCE_MAX.get(spot.content_id,0))+1
	var value: int = (spot.style_index + 1) % count
	if spot.has_node("WarmLamp"): value=[2,0,1][spot.style_index]
	if not service.set_ambience(spot.instance_id, value):
		return {"blocked":"暂时无法布置，请稍后再试"}
	return Furnishing.show_style(spot, value)
func position_for(row: Dictionary) -> Vector3:
	var p: Vector2=Catalog.footprint_rect(row).get_center()
	return Catalog.ORIGIN+Vector3(p.x,Catalog.elevation(row),p.y)
func sync() -> void:
	revision+=1
	var rows: Array=service.query()
	var live := {}
	for item in rows: live[item.id]=true
	for id in _nodes.keys():
		if not live.has(id): _remove(id)
	for item in rows:
		var done: bool=item.left<=0
		# 存档槽之间可以有相同的本地编号。换了配方的实例必须先撤销旧投影。
		if _nodes.has(item.id) and (_completed[item.id]!=done or _nodes[item.id].get_meta("building_kind", "") != item.kind or _nodes[item.id].get_meta("estate","") != item.get("estate","")):
			_remove(item.id)
		if _nodes.has(item.id):
			# Moving a furnishing changes only its pose. Unregistering/recreating
			# a FarmPlot here would erase its crop, water and growth state.
			var existing: Node3D=_nodes[item.id]
			existing.position=position_for(item)
			existing.rotation.y=int(item.turn)*PI/2
			_scale_stairs(existing, item)
			if done and existing.get_meta("paint_index",0)!=item.get("paint",0): preload("res://src/building/cottage_paint.gd").apply_to(existing,item)
			if done and Furnishing.VERBS.has(item.kind):
				Furnishing.show_style(existing, int(item.get("ambience", 0)))
			continue
		var node: Node3D
		if item.kind=="deck":
			node=Deck.instantiate();node.ghost=not done
		elif Catalog.is_kit(str(item.kind)):
			node=load(Catalog.RECIPES[item.kind].prefab).instantiate()
			node.ghost=not done;node.instance_id=str(item.id)
			node.home_action=home_action
			node.curtained=item.kind=="window_wall_5m" and item.get("estate","")=="coast"
			node.rotation.y=int(item.turn)*PI/2
			if prop_action.is_valid(): node.action_requested.connect(func(action): prop_action.call(action))
		elif done and Catalog.role(str(item.kind))=="planter":
			node=Plot.instantiate();node.plot_id="dynamic/"+item.id;node.zone_id="zone5";node.plot_name="培养土种植格"
			node.scale=planter_scale(str(item.kind))
			node.farm_model=field.farm_model
		else:
			node=ghost_planter(str(item.kind))
			node.rotation.y=int(item.turn)*PI/2
		node.name=item.id;node.position=position_for(item);node.rotation.y=int(item.turn)*PI/2
		_scale_stairs(node, item)
		add_child(node);_nodes[item.id]=node;_completed[item.id]=done
		if done and Furnishing.VERBS.has(item.kind):
			Furnishing.show_style(node, int(item.get("ambience", 0)))
		node.set_meta("building_instance_id",str(item.id))
		node.set_meta("building_kind",str(item.kind))
		if item.has("estate"):
			node.set_meta("estate",item.estate)
			if done and item.estate=="grove":
				preload("res://src/building/cottage_garden.gd").plant(node.get_node("Model"))
			elif done and (item.estate=="coast" or item.estate.begins_with("thatch_")):
				preload("res://src/building/cottage_trim.gd").dress(node.get_node("Model"),item)
				if node.curtained: preload("res://src/building/cottage_garden.gd").flowers(node.get_node("Model"))
				if node.curtained: preload("res://src/building/cottage_trim.gd").set_curtains(node.get_node("Model"),int(item.get("ambience",0))==1)
			elif done and item.estate!="house" and node.has_node("Model"):
				preload("res://src/building/estate_trim.gd").dress(node.get_node("Model"),item)
		if done and item.has("paint"): preload("res://src/building/cottage_paint.gd").apply_to(node,item)
		if Catalog.is_dock(item.kind):
			node.get_node("DockWalk/Berth").landing_id = "built:" + str(item.id) + ":dock"
		if Catalog.role(str(item.kind))=="planter" and done:
			field.register_node(node)
			bind_plot.call(node)
	var layout: Array = service.layout()
	var previous:=get_node_or_null("FoundationMarker")
	if previous!=null:
		remove_child(previous)
		previous.queue_free()
	var walkable:=layout
	if service.has_method("awaiting_foundation") and service.awaiting_foundation():
		var fence:=preload("res://src/building/survey_boundary.gd").new()
		fence.name="FoundationMarker"
		add_child(fence)
		fence.global_position=Catalog.ORIGIN
		fence.draw_site(service.site,true,true)
		walkable=layout.filter(func(part): return not part.has("estate"))
	area.polygons.clear()
	area.rects=walk_rects(walkable)
	_sync_assembly(walkable)
	# Every placement can change another plot's usable operation side. Refresh
	# all anchors after projecting the complete candidate walking surface.
	for item in rows:
		if Catalog.is_furnishing(str(item.kind)) and float(item.left)<=0.0 and _nodes.has(item.id):
			_nodes[item.id].set_meta("approach_points",approach_points(item))
	for plot: Node3D in field.plots:
		if str(plot.zone_id)!="zone5" or str(plot.plot_id).begins_with("dynamic/"): continue
		plot.set_meta("approach_points",_world_operation_points(_fixed_plot_rect(plot),bool(plot.get_meta("blocks_actor",false))))
	geometry_changed.call()

	_lamps.clear()
	_panels.clear()
	for row in rows:
		if row.left>0: continue
		var fixture := node_for(row.id)
		if fixture==null: continue
		if row.kind=="cottage_solar": _panels.append(fixture)
		if fixture.has_node("WarmLamp"): _lamps.append(fixture)
	_update_lights(0)

var _lamps: Array[Node3D]=[]
var _panels: Array[Node3D]=[]
var _elapsed:=0.0

func has_lamp_power(at: Vector3) -> bool:
	return LampPolicy.solar_near(at, _panels)

func _update_lights(delta: float) -> void:
	if _lamps.is_empty(): return
	_elapsed+=delta
	var hour: float= get_parent().world_clock.seconds/3600.0 if "world_clock" in get_parent() else 12.0
	var night := LampPolicy.night(hour)
	for fixture in _lamps:
		var lamp: OmniLight3D=fixture.get_node("WarmLamp")
		var lit := LampPolicy.enabled(fixture.style_index, night)
		if lit!=lamp.visible:
			lamp.visible=lit
			for flame in fixture.get_node("Model").find_children("emission_flame*", "MeshInstance3D", true, false):
				flame.visible=lit
		if not lit: continue
		var powered := night and has_lamp_power(fixture.global_position)
		var t:=_elapsed*5+fixture.position.x*3+fixture.position.z
		# Modest solar lift without washing out the deck or stacking broad pools of light.
		lamp.light_energy=fixture.LAMP_ENERGY*(1.22 if powered else 1.0)*(1.0+0.022*sin(t)+0.012*sin(t*2.71))
		lamp.omni_range=fixture.LAMP_RANGE+0.45 if powered else fixture.LAMP_RANGE
		if night and lamp.global_position.y<4 and not lamp.has_node("Ripple"):
			_add_glint(lamp)
		if lamp.has_node("Ripple"):
			var ripple: Node3D=lamp.get_node("Ripple")
			ripple.visible=night
			var cam:=get_viewport().get_camera_3d()
			if cam:
				var v:=cam.global_position-lamp.global_position
				v.y=0
				ripple.global_position=lamp.global_position+v.normalized()*3.2
				ripple.global_position.y=0.095
				ripple.global_rotation.y=atan2(v.x,v.z)

static var glint_material: ShaderMaterial
func _add_glint(lamp: OmniLight3D) -> void:
	if not glint_material:
		glint_material=ShaderMaterial.new()
		glint_material.shader=Shader.new()
		glint_material.shader.code="""shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
void fragment(){
 vec2 p=UV*2.-1.;
 float w=sin(p.y*43.+TIME*2.)+sin(p.y*87.-TIME*1.6+p.x*4.);
 p.x+=0.1*w;
 ALBEDO=vec3(0.72,0.32,0.10);
 ALPHA=0.23*smoothstep(0.15,1.8,w)*(1.-smoothstep(0.0,1.,length(p)));
}"""
	var glint:=MeshInstance3D.new()
	glint.name="Ripple"
	var plane:=PlaneMesh.new()
	plane.size=Vector2(2.2,6)
	glint.mesh=plane
	glint.material_override=glint_material
	glint.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(glint)

func _scale_stairs(node: Node3D, item: Dictionary) -> void:
	var recipe: Dictionary = Catalog.RECIPES[item.kind]
	if recipe.get("profile", "") == "stairs":
		node.scale.y = Catalog.stair_rise(item) / float(recipe.height)

func _sync_assembly(rows: Array) -> void:
	if _assembly_walk==null:
		_assembly_walk=preload("res://src/navigation/walk_area.gd").new()
		_assembly_walk.name="AssemblyWalk";_assembly_walk.area_id="zone5_assembly";_assembly_walk.zone_id="zone5"
		_assembly_walk.body_radius=0.0;_assembly_walk.surface_y=Catalog.ORIGIN.y+Catalog.LAYER_HEIGHT
		_assembly_walk.scene_collision = true
		add_child(_assembly_walk);_assembly_walk.global_position=Catalog.ORIGIN
		zone.walk_areas.append(_assembly_walk)
		zone.ground_space.configure(zone.walk_areas)
	_assembly_walk.surface_triangles=preload("res://src/building/assembly_surfaces.gd").faces(rows)
	_assembly_walk.physical_surface_triangles=preload("res://src/building/assembly_surfaces.gd").faces(rows,0.0)
	area.open_surface_junctions.clear()
	for row in rows:
		if row.left<=0 and Catalog.RECIPES[row.kind].get("profile","")=="stairs":
			var rect:=Catalog.footprint_rect(row);rect.position+=Vector2(Catalog.ORIGIN.x,Catalog.ORIGIN.z)
			area.open_surface_junctions.append(rect)

func _remove(id: String) -> void:
	var node: Node3D=_nodes[id]
	if "plot_id" in node: field.unregister_node(node)
	remove_child(node);node.queue_free();_nodes.erase(id);_completed.erase(id)
func reset_projection() -> void:
	for id in _nodes.keys(): _remove(id)
func walk_rects(rows: Array) -> Array:
	return Space.walk_rects(_base_rects,rows,_fixed_footprints)
## Splits `a` around `b`, producing non-overlapping strips that avoid polygon holes.
static func _subtract(a: Rect2, b: Rect2) -> Array:
	return Space.subtract(a,b)
func approach_points(item: Dictionary) -> Array[Vector3]:
	if Catalog.elevation(item)>.5 and _assembly_walk!=null:
		var result: Array[Vector3]=[]
		var at:=position_for(item)
		for offset: Vector3 in [Vector3.ZERO,Vector3(0,0,.7),Vector3(0,0,-.7),Vector3(.7,0,0),Vector3(-.7,0,0)]:
			var point: Vector3=_assembly_walk.surface_point(at+offset)
			if point.is_finite() and absf(point.y-at.y)<.3: result.append(point)
		return result
	return _world_operation_points(Catalog.plot_rect(item),Catalog.blocks_actor(str(item.kind)))
func _world_operation_points(rect: Rect2, blocks_actor: bool) -> Array[Vector3]:
	var walk: Array=area.rects
	var result: Array[Vector3]=[]
	for at: Vector2 in Space.operation_points_for(rect,walk,blocks_actor):
		result.append(Catalog.ORIGIN+Vector3(at.x,0,at.y))
	return result
## Free placement can push the four probes off the deck edge; pull each one back
## onto the nearest walkable strip so a built planter stays usable.
static func _nearest_walk(rects: Array, p: Vector2) -> Vector2:
	return Space.nearest(rects,p)

func closest_walk_point(point: Vector3, max_distance: float=INF) -> Vector3:
	var local:=Vector2(point.x-Catalog.ORIGIN.x,point.z-Catalog.ORIGIN.z)
	var nearest:=Space.nearest(area.rects,local,max_distance)
	return Vector3.INF if nearest==Vector2.INF else Catalog.ORIGIN+Vector3(nearest.x,0,nearest.y)

func find_stand_point(actor: Vector3, center: Vector3, max_distance: float=2.8, request: Dictionary={}) -> Vector3:
	# 有请求时以真实矩形边界衡量施工距离，不能把5米平台中心当作接缝。
	var target_rect:=Catalog.footprint_rect(request) if not request.is_empty() else Rect2(Vector2(center.x-Catalog.ORIGIN.x,center.z-Catalog.ORIGIN.z),Vector2.ZERO)
	var boundary_probes: Array[Vector3]=[]
	if not request.is_empty():
		for side in 4:
			for fraction in [0.0,0.25,0.5,0.75,1.0]:
				var at:=Vector2(target_rect.position.x+target_rect.size.x*fraction,target_rect.position.y if side==0 else target_rect.end.y)
				if side>=2: at=Vector2(target_rect.position.x if side==2 else target_rect.end.x,target_rect.position.y+target_rect.size.y*fraction)
				boundary_probes.append(Catalog.ORIGIN+Vector3(at.x,Catalog.elevation(request),at.y))
	if center.y>Catalog.ORIGIN.y+.5 and _assembly_walk!=null:
		var best_3d:=Vector3.INF;var best_score:=INF
		var probes_3d: Array[Vector3]=boundary_probes.duplicate()
		for dx in [-2.0,-1.0,0.0,1.0,2.0]:
			for dz in [-2.0,-1.0,0.0,1.0,2.0]:
				probes_3d.append(center+Vector3(dx,0,dz))
		for row in service.query():
			if row.left>0 or Catalog.RECIPES[row.kind].get("profile","")!="stairs": continue
			var edge:=Catalog.stairs_top_edge(row)
			var middle: Vector2=(edge[0]+edge[1])/2
			var inward:=Vector2(0,.035).rotated(-float(row.turn)*PI/2)
			probes_3d.append(Catalog.ORIGIN+Vector3(middle.x+inward.x,Catalog.elevation(row)+Catalog.stair_rise(row),middle.y+inward.y))
		for probe: Vector3 in probes_3d:
			var point: Vector3=_assembly_walk.surface_point(probe)
			if not point.is_finite() or absf(point.y-center.y)>.4: continue
			var near:=point.distance_to(center) if request.is_empty() else Catalog.rect_distance(target_rect,Vector2(point.x-Catalog.ORIGIN.x,point.z-Catalog.ORIGIN.z))
			if near>max_distance: continue
			if not request.is_empty() and Catalog.is_furnishing(str(request.get("kind",""))) and Catalog.blocks_actor(str(request.get("kind",""))) and Catalog.footprint_rect(request).grow(.22).has_point(Vector2(point.x-Catalog.ORIGIN.x,point.z-Catalog.ORIGIN.z)): continue
			if zone.ground_space.native_route(actor,point).is_empty(): continue
			var rank:=actor.distance_to(point)+point.distance_to(center)*.2
			if rank<best_score: best_score=rank;best_3d=point
		if best_3d.is_finite(): return best_3d
	if actor.y>Catalog.ORIGIN.y+0.5 and _assembly_walk!=null:
		for offset: Vector3 in [Vector3(1,0,0),Vector3(-1,0,0),Vector3(0,0,1),Vector3(0,0,-1)]:
			var candidate: Vector3=_assembly_walk.surface_point(center+offset)
			if not candidate.is_finite() or absf(candidate.y-center.y)>.4: continue
			var near:=candidate.distance_to(center) if request.is_empty() else Catalog.rect_distance(target_rect,Vector2(candidate.x-Catalog.ORIGIN.x,candidate.z-Catalog.ORIGIN.z))
			if near>max_distance: continue
			if not zone.ground_space.native_route(actor,candidate).is_empty(): return candidate
	if center.y>Catalog.ORIGIN.y+.5: return Vector3.INF
	var walk: Array=area.rects
	var groups:=Space.components(walk)
	var local:=Vector2(actor.x-Catalog.ORIGIN.x,actor.z-Catalog.ORIGIN.z)
	var target:=Vector2(center.x-Catalog.ORIGIN.x,center.z-Catalog.ORIGIN.z)
	var actor_groups:=Space.point_components(walk,groups,local)
	if actor_groups.is_empty(): return Vector3.INF
	var best:=Vector2.INF
	var score:=INF
	var future_box:=Rect2(target-Catalog.PLOT_EXTENT/2,Catalog.PLOT_EXTENT).grow(Space.RADIUS)
	if not request.is_empty() and Catalog.is_furnishing(str(request.get("kind",""))): future_box=Catalog.plot_rect(request).grow(Space.RADIUS)
	var probes: Array[Vector2]=[target]
	for point in boundary_probes: probes.append(Vector2(point.x-Catalog.ORIGIN.x,point.z-Catalog.ORIGIN.z))
	var direction:=local-target
	if direction.length_squared()<0.001: direction=Vector2.UP
	direction=direction.normalized()
	for radius in [1.0,1.25,1.5,1.9,2.4]:
		probes.append(target+direction*radius)
		for d: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]: probes.append(target+d*radius)
	for i in walk.size():
		if not actor_groups.has(groups[i]): continue
		for probe in probes:
			var point:=Space.nearest([walk[i]],probe,max_distance)
			if point==Vector2.INF: continue
			var distance:=point.distance_to(target) if request.is_empty() else Catalog.rect_distance(target_rect,point)
			if (request.is_empty() and distance<0.95) or distance>max_distance: continue
			if future_box.has_point(point): continue
			var rank:=local.distance_to(point)+distance*0.15
			if rank<score: best=point;score=rank
	if best==Vector2.INF: return Vector3.INF
	return Catalog.ORIGIN+Vector3(best.x,0,best.y)
func water_shapes(saved: Variant = null) -> Array:
	var rows: Array=service.layout() if saved==null else saved
	var result: Array=[]
	for item in rows:
		if not Catalog.is_deck(str(item.kind)) or not Catalog.same_level(Catalog.elevation(item),0.0): continue
		# Reserve water as soon as work starts, so a boat cannot enter during construction.
		var rect:=Catalog.footprint_rect(item)
		var p:=rect.get_center()+Vector2(Catalog.ORIGIN.x,Catalog.ORIGIN.z)
		result.append({"x":p.x,"z":p.y,"hx":rect.size.x/2,"hz":rect.size.y/2,"round":false})
	return result
func contact_rects() -> Array:
	var result: Array=[]
	for item in service.layout():
		if not Catalog.is_deck(str(item.kind)) or item.left>0 or not Catalog.same_level(Catalog.elevation(item),0.0): continue
		var rect:=Catalog.footprint_rect(item)
		var center:=rect.get_center()+Vector2(Catalog.ORIGIN.x,Catalog.ORIGIN.z)
		result.append(Vector4(center.x,center.y,rect.size.x/2,rect.size.y/2))
	return result
func contains_saved(point: Vector3, rows: Array) -> bool:
	if preload("res://src/building/assembly_surfaces.gd").contains(point-Catalog.ORIGIN,rows): return true
	if absf(point.y-Catalog.ORIGIN.y)>0.5: return false
	var p:=Vector2(point.x-Catalog.ORIGIN.x,point.z-Catalog.ORIGIN.z)
	# Old saves may contain positions in former narrow paths. They remain valid
	# candidate data; the restore adapter may pull the actor to current safe ground.
	var legacy: Array=_base_rects.duplicate()
	legacy.append_array(Catalog.deck_tiles(rows))
	var cuts: Array=[]
	for row in rows:
		if Catalog.is_furnishing(str(row.kind)) and Catalog.blocks_actor(str(row.kind)) and Catalog.elevation(row)<0.5:
			cuts.append(Catalog.plot_rect(row).grow(0.05))
	for rect in Space.cut_all(legacy,cuts):
		if preload("res://src/navigation/ground_path.gd").contains([Catalog.polygon(rect)],p): return true
	return false
static func planter_scale(kind: String) -> Vector3:
	var footprint: Vector2 = Catalog.RECIPES[kind].footprint
	return Vector3(footprint.x / 1.30, 0.65, footprint.y / 0.90)

static func ghost_planter(kind: String) -> Node3D:
	var node := PlotModel.instantiate() as Node3D
	node.scale = planter_scale(kind)
	var mat:=StandardMaterial3D.new();mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority=10
	mat.albedo_color=Color(0.55,0.95,0.78,0.48);mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for mesh: MeshInstance3D in node.get_children():
		mesh.material_override = mat
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
