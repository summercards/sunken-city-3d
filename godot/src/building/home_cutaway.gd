extends Node
## Only the visual children of a finished DIY bay are cut away. Its collisions,
## supports, actor, plot registration and save data stay untouched.
const Catalog := preload("res://src/building/building_catalog.gd")
var projection: Node3D
var viewer: Callable
var _revision := -1
var _roofs: Array[Dictionary] = []
var _walls: Array[Dictionary] = []
var _hidden := {}
var _last_roof := ""
var _exterior := false
var _grid := {}
var _upper: Array[Dictionary] = []
var _nearby: Array[Dictionary] = []
var _last_actor := Vector3.INF
var _last_eye := Vector3.INF

## A fly-around can retain the entire house even if the actor is left indoors.
func set_exterior(enabled: bool) -> void:
	_exterior = enabled
	if enabled: _restore()

func _cell(point: Vector2) -> Vector2i:
	return Vector2i((point / 5.0).floor())

func _is_cover(row: Dictionary) -> bool:
	if Catalog.elevation(row) < 0.4: return false
	return row.kind in ["roof_flat_5x5","roof_slope_5x5","platform_5x5"]

func _index() -> void:
	_restore()
	_roofs.clear()
	_walls.clear()
	_grid.clear()
	_revision = projection.revision
	for row: Dictionary in projection.service.query():
		if row.left > 0: continue
		var rect := Catalog.footprint_rect(row)
		# Each bay is no wider than 5 m. Index overlaps, including edge neighbours.
		var first := _cell(rect.position - Vector2.ONE * 0.02)
		var last := _cell(rect.end + Vector2.ONE * 0.02)
		for x in range(first.x,last.x+1):
			for z in range(first.y,last.y+1):
				var key := Vector2i(x,z)
				if not _grid.has(key): _grid[key] = []
				_grid[key].append(row)
		if _is_cover(row):
			_roofs.append(row)
		elif row.kind in ["wall_5m","window_wall_5m","door_frame_5m"]:
			_walls.append(row)

	_dress_eaves()

## Decorate the *outside* of complete, aligned 5 m bays. A wall between
## two roofs is an interior division. Nothing here is a support or an item.
const CANOPY := preload("res://scenes/components/solar_cabin/awning.tscn")
const VINE := preload("res://scenes/components/solar_cabin/vine.tscn")

func _dress_eaves() -> void:
	var edges := {}
	for cover in _roofs:
		var center := Catalog.footprint_rect(cover).get_center()
		for side: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			var at := center + side * 2.5
			var key := Vector3(at.x,Catalog.elevation(cover),at.y).snapped(Vector3.ONE*0.01)
			edges[key] = Vector2.ZERO if edges.has(key) else side
	for wall in _walls:
		if wall.kind == "wall_5m" or wall.get("estate","")=="coast": continue
		var at := Catalog.footprint_rect(wall).get_center()
		var key := Vector3(at.x,Catalog.elevation(wall)+Catalog.LAYER_HEIGHT,at.y).snapped(Vector3.ONE*0.01)
		var side: Vector2 = edges.get(key,Vector2.ZERO)
		var node: Node3D = projection.node_for(wall.id)
		if node == null: continue
		var model: Node3D = node.get_node("Model")
		var trim := model.get_node_or_null("Eaves") as Node3D
		var normal := node.global_basis.z.dot(Vector3(side.x,0,side.y))
		if absf(normal) < 0.99:
			if trim != null:
				model.remove_child(trim)
				trim.queue_free()
			continue
		if trim == null:
			trim = Node3D.new()
			trim.name = "Eaves"
			model.add_child(trim)
			var window: bool = wall.kind == "window_wall_5m"
			var awning := CANOPY.instantiate() as Node3D
			awning.position = Vector3(0,3.72 if window else 3.24,0.51)
			awning.scale.x = 1.14 if window else 0.91
			trim.add_child(awning)
			for sign_x in [-1,1]:
				var vine := VINE.instantiate() as Node3D
				vine.scale = Vector3.ONE*(0.83 if sign_x==1 else 0.58)
				vine.position = Vector3(sign_x*(1.91 if window else 1.53), (3.94 if window else 3.52)-1.43*vine.scale.y,0.16)
				trim.add_child(vine)
		trim.rotation.y = 0.0 if normal > 0 else PI

func _process(_delta: float) -> void:
	if _revision != projection.revision: _index()
	if _exterior or _roofs.is_empty(): return
	var cam := get_viewport().get_camera_3d()
	var actor: Vector3 = viewer.call()
	if cam == null or not actor.is_finite():
		_restore()
		return
	update_view(actor, cam.global_position)

func update_view(actor: Vector3, eye: Vector3) -> void:
	if _revision != projection.revision: _index()
	if _exterior or not actor.is_finite() or not eye.is_finite():
		_restore()
		return
	var local := actor - Catalog.ORIGIN
	var at := Vector2(local.x, local.z)
	var cover: Dictionary = {}
	for roof: Dictionary in _grid.get(_cell(at), []):
		if not _is_cover(roof): continue
		var gap := Catalog.elevation(roof) - local.y
		if gap < 0.4 or gap > Catalog.LAYER_HEIGHT + 0.3: continue
		if Catalog.footprint_rect(roof).has_point(at) and (cover.is_empty() or gap < Catalog.elevation(cover) - local.y):
			cover = roof
	if cover.is_empty():
		_restore()
		return
	if cover.id != _last_roof:
		_restore()
		_last_roof = cover.id
		_collect_storey(cover)
	elif actor.distance_squared_to(_last_actor) < 0.0004 and eye.distance_squared_to(_last_eye) < 0.0004:
		return
	_last_actor = actor
	_last_eye = eye
	var rect := Catalog.footprint_rect(cover)
	var cam := eye - Catalog.ORIGIN
	var facing := Vector2i(_side(cam.x,rect.position.x,rect.end.x),_side(cam.z,rect.position.y,rect.end.y))
	var above := cam.y > Catalog.elevation(cover) - 0.05
	var cut := {}
	if above:
		for row in _upper: cut[row.id] = row
	for row in _nearby:
		if _obscures(row,rect,facing,local,cam): cut[row.id] = row
	# Keep persistent cuts in place during a pan. Never touch a physics or trigger node.
	for id in _hidden.keys():
		if not cut.has(id): _reveal(id)
	for id in cut:
		if not _hidden.has(id): _conceal(cut[id])

## One flood fill on entering a new bay. Follow common edges at the same
## elevation, and actual overlap upwards. Never traverse across a corner,
## a gap or down to the flooring under the player.
func _collect_storey(cover: Dictionary) -> void:
	var ceiling := Catalog.elevation(cover)
	var layer := ceiling - Catalog.LAYER_HEIGHT
	var queue: Array[Dictionary] = [cover]
	var added := {cover.id:true}
	var upper := {}
	var nearby := {}
	var index := 0
	while index < queue.size():
		var bay: Dictionary = queue[index]
		index += 1
		var rect := Catalog.footprint_rect(bay)
		var cell := _cell(rect.get_center())
		var here := Catalog.elevation(bay)
		for x in range(cell.x-1,cell.x+2):
			for z in range(cell.y-1,cell.y+2):
				for row: Dictionary in _grid.get(Vector2i(x,z),[]):
					if upper.has(row.id) or nearby.has(row.id): continue
					var floor_y := Catalog.elevation(row)
					if floor_y < layer - Catalog.LEVEL_EPS: continue
					var footprint := Catalog.footprint_rect(row)
					if _is_cover(row) and not added.has(row.id):
						var beside := Catalog.same_level(here,floor_y) and Catalog.contact_length(rect,footprint) >= Catalog.JOIN_MIN
						var over := floor_y > here and floor_y <= here+Catalog.LAYER_HEIGHT+Catalog.LEVEL_EPS and rect.intersects(footprint)
						if not beside and not over: continue
						added[row.id] = true
						queue.append(row)
					var profile: String = Catalog.RECIPES[row.kind].get("profile","")
					if floor_y >= ceiling - Catalog.LEVEL_EPS or (profile == "beam" and Catalog.same_level(floor_y+Catalog.component_height(row),ceiling)):
						if added.has(row.id) or rect.grow(0.02).intersects(footprint): upper[row.id] = row
					elif profile in ["wall","door","window","post","railing","stairs"] and rect.grow(0.12).intersects(footprint):
						nearby[row.id] = row
	_upper.assign(upper.values())
	_nearby.assign(nearby.values())

func _obscures(row: Dictionary, room: Rect2, facing: Vector2i, actor: Vector3, eye: Vector3) -> bool:
	var rect := Catalog.footprint_rect(row)
	var profile: String = Catalog.RECIPES[row.kind].get("profile","")
	var center := rect.get_center()
	# An exterior stair may touch the house along one side. Never remove
	# a stair that the actor is actually climbing.
	if profile == "stairs" and rect.has_point(Vector2(actor.x,actor.z)): return false
	var offset := center - room.get_center()
	if profile in ["wall","door","window","railing"]:
		var axis := 0 if rect.size.x < rect.size.y else 1
		var position_on_axis := eye.x if axis == 0 else eye.z
		if facing[axis] * offset[axis] > 0.1 and facing[axis] * (position_on_axis - center[axis]) > 0:
			return true
	# Adjacent rooms, corner posts and exterior stairs can still be in the
	# camera path when their centre isn't aligned with the occupied bay.
	var bounds := AABB(Vector3(rect.position.x,Catalog.elevation(row),rect.position.y),
			Vector3(rect.size.x,Catalog.component_height(row),rect.size.y)).grow(0.16)
	return bounds.intersects_segment(actor+Vector3.UP*0.85,eye) != null

func _side(value: float, low: float, high: float) -> int:
	if value < low-0.1: return -1
	if value > high+0.1: return 1
	return 0

func _conceal(row: Dictionary) -> void:
	var node: Node3D = projection.node_for(row.id)
	if not is_instance_valid(node): return
	var visuals: Array[Node3D] = []
	for child in node.get_children():
		if not child is Node3D or not child.visible: continue
		if child.name in [&"Model",&"TableSetting",&"WarmLamp",&"Rotor",&"Crop",&"ContactShadow",&"Construction"]:
			visuals.append(child)
			child.hide()
	_hidden[row.id] = visuals

func _reveal(id: String) -> void:
	for visual in _hidden[id]:
		if is_instance_valid(visual): visual.show()
	_hidden.erase(id)

func _restore() -> void:
	if _last_roof.is_empty(): return
	for id in _hidden.keys(): _reveal(id)
	_upper.clear()
	_nearby.clear()
	_last_roof = ""
	_last_actor = Vector3.INF
	_last_eye = Vector3.INF

func _exit_tree() -> void:
	_restore()
