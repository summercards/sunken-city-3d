extends Node3D
## The missing paver keeps its load-bearing surface. The soil, bole, birds and
## lanterns share local coordinates and have no independent save or game clock.
const Plant := preload("res://src/facilities/grove_geometry.gd")
const Canopy := preload("res://src/facilities/grove_foliage.gdshader")
const ROOT := Vector3(-1.075,-.069,-1.145)
const TILE := "Models/Paving_08_04_192/Visual"
var stage := 0
var soil := 0
var crown := MeshInstance3D.new()
var beds := MeshInstance3D.new()
var birds := preload("res://src/facilities/grove_seabirds.gd").new()
var colony := preload("res://src/facilities/grove_colony.gd").new()
var deck := preload("res://src/facilities/grove_deck.gd").new()
var cats := preload("res://src/facilities/grove_cats.gd").new()
var porch := preload("res://src/facilities/grove_porch.gd").new()
var trellis := preload("res://src/facilities/grove_trellis.gd").new()
var _paper := MeshInstance3D.new()
var _body := StaticBody3D.new()
var _tile: Node3D
var _paint := ShaderMaterial.new()
var _focus: Callable
var _clock := 0.0
var _growth: Tween
var _lights: Array[OmniLight3D] = []
var _moon := SpotLight3D.new()
var _showing := false
var _watch_focus := Vector3.INF

func configure(zone: Node3D, focus: Callable) -> void:
	name = "Paradise"
	zone.add_child(self)
	transform = zone.get_node("Models").transform.translated_local(Vector3.UP * 10.2)
	add_child(deck)
	deck.configure(zone)
	cats.transform = deck.transform
	trellis.transform = deck.transform
	porch.transform = deck.transform
	add_child(cats)
	add_child(colony)
	colony.position = ROOT
	_tile = zone.get_node(TILE)
	zone.get_node("BuildingAnimation").animation_started.connect(func(clip):
		if clip == &"center": _tile.hide())
	_focus = focus
	_paint.shader = Canopy
	add_child(porch)
	add_child(trellis)
	trellis.configure(_paint)
	for mesh in [crown,beds,_paper]:
		add_child(mesh)
		mesh.material_override = _paint
		mesh.extra_cull_margin = .16
	crown.name = "Tree"
	crown.position = ROOT
	beds.name = "Terraces"
	_paper.name = "LanternGlass"
	_paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.name = "TreeBed"
	_body.collision_layer = 0
	_body.collision_mask = 0
	_body.position = ROOT
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.height = 1.7
	shape.shape = cylinder
	shape.position.y = cylinder.height*.5
	_body.add_child(shape)
	add_child(_body)
	birds.name = "SeaSwallows"
	add_child(birds)
	_moon.hide()
	add_child(_moon)
	hide()
	set_process(false)

func _fixtures(tree: RefCounted, terrace: RefCounted) -> void:
	# A single translucent paper mesh covers the hand-built ribs. Only a few
	# hanging lamps light the deck. Their sources sit just below the sockets.
	var glass := Plant.new()
	for i in tree.lanterns.size():
		var end: Vector3 = ROOT+tree.lanterns[i]
		_glass(glass,end,.235 if i%2 == 0 else .19)
		if i%2 == 0 and end.z > -.7:
			_lamp(end, .235, .78 if i==tree.lanterns.size()-1 else 2.75)
	for i in terrace.lanterns.size():
		var end: Vector3 = terrace.lanterns[i]
		_glass(glass,end,.19 if i<2 else .107)
		if i<2: _lamp(end,.19,2.25)
	_paper.mesh = glass.bake()
	# A local, cool sky contribution with occlusion, never a second world sun.
	_moon.position = Vector3(9,25,17)
	_moon.rotation_degrees = Vector3(-53,28,0)
	_moon.spot_angle = 54.0
	_moon.spot_range = 67.0
	_moon.spot_attenuation = .34
	_moon.spot_angle_attenuation = .8
	_moon.shadow_enabled = true
	_moon.shadow_blur = 2.0
	_moon.light_color = Color("bad7ff")
	_moon.hide()

func _glass(geo: RefCounted, end: Vector3, radius: float) -> void:
	geo._dome(end,Vector3(1,1.35,1)*radius,Color("ffca84"),0,1)

func _lamp(end: Vector3, radius: float, intensity: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = end - Vector3.UP*radius*1.46
	lamp.light_color = Color("ffc68c")
	lamp.set_meta("intensity",intensity)
	lamp.omni_range = 12.2
	lamp.omni_attenuation = 1.32
	lamp.light_size = .27
	lamp.shadow_enabled = true
	lamp.shadow_blur = 1.65
	lamp.shadow_bias = .04
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 88.0
	lamp.distance_fade_shadow = 78.0
	lamp.distance_fade_length = 22.0
	lamp.hide()
	add_child(lamp)
	_lights.append(lamp)

func anchor() -> Vector3:
	return ROOT + Plant.fork_at(stage)

func _land(animate: bool) -> void:
	birds.display(stage,anchor(),animate)
	colony.display(stage)
	_paper.show()

func settle() -> void:
	cats.settle()
	if _growth:
		_growth.kill()
		_growth = null
	crown.scale = Vector3.ONE
	if stage >= 3: _land(false)

func set_story(on: bool, settle_growth := true) -> void:
	_showing = on
	_watch_focus = Vector3.INF
	if not on and settle_growth: settle()

func watch_nest(point: Vector3) -> void:
	# Use the same local occlusion cutout as the player, in front of the nest rim.
	_watch_focus = to_global(point + Vector3(0,.38,.4))
	_paint.set_shader_parameter("focus",_watch_focus)
	_paint.set_shader_parameter("reveal",1.0)

func observe(life: Dictionary, ground: int, animate: bool) -> void:
	birds.observe(life)
	display(life.stage,ground,animate)
	cats.observe(life)
	porch.observe(life)
	trellis.observe(life)

func display(next: int, ground: int, animate: bool) -> void:
	if next == stage and ground == soil:
		return
	stage = next
	get_parent().get_node("Models/RoundHome").garden_stage(stage)
	deck.display(stage)
	cats.display(stage,animate)
	soil = ground
	_tile.visible = soil == 0
	visible = soil > 0
	set_process(visible)
	_body.collision_layer = 8192 if stage > 0 else 0
	_body.get_child(0).shape.radius = [.08,.19,.39,.67,.88,1.07][stage]
	if _growth: _growth.kill()
	_growth = null
	crown.scale = Vector3.ONE
	crown.visible = soil == 2
	birds.display(0,Vector3.ZERO,false)
	colony.display(0)
	for lamp in _lights: lamp.free()
	_lights.clear()
	_moon.hide()
	_paint.set_shader_parameter("dusk",0.0)
	_paper.mesh = null
	if not visible:
		crown.mesh = null
		beds.mesh = null
		return
	var tree := Plant.new()
	var terrace := Plant.new()
	crown.mesh = tree.tree(stage) if stage > 0 else (tree.shoot() if soil==2 else null)
	beds.mesh = terrace.beds(stage, ROOT)
	if stage == 5: _fixtures(tree,terrace)
	if animate and is_inside_tree():
		_paper.hide()
		crown.scale = Vector3.ONE * [0.08,.23,.39,.56,.74,.78][stage]
		_growth = create_tween()
		_growth.tween_property(crown,"scale",Vector3.ONE,1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_growth.tween_callback(_land.bind(true))
	else:
		_land(false)
	_process(0.0)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_clock += delta
	_paint.set_shader_parameter("seconds",_clock)
	if not _focus.is_valid(): return
	var data: Vector4 = _focus.call()
	birds.hour = data.w
	cats.hour = data.w
	porch.hour = data.w
	colony.hour = data.w
	var at := Vector3(data.x,data.y,data.z)
	var nearby := not _showing and at.distance_squared_to(global_position) < 23.0*23.0
	_paint.set_shader_parameter("reveal",1.0 if nearby or _watch_focus.is_finite() else 0.0)
	if nearby: _paint.set_shader_parameter("focus",at + Vector3.UP*.92)
	if stage != 5: return
	var dusk := smoothstep(5.1,7.0,absf(data.w-12.0))
	_paint.set_shader_parameter("dusk",dusk)
	_moon.visible = dusk>.001
	_moon.light_energy = 1.68*dusk
	for lamp in _lights:
		lamp.visible = _paper.visible and dusk > 0.01
		if lamp.visible: lamp.light_energy = dusk * float(lamp.get_meta("intensity"))
