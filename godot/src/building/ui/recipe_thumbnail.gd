extends TextureRect
## A cached photograph of the actual component geometry in an isolated 3D world.
## Thumbnails never create gameplay nodes, farm registration, lights or interactions.
const Catalog=preload("res://src/building/building_catalog.gd")
static var cache: Dictionary={}
var kind:=""
var viewport: SubViewport
var _rendering:=false

func configure(recipe: String) -> void:
	kind=recipe;mouse_filter=Control.MOUSE_FILTER_IGNORE
	expand_mode=TextureRect.EXPAND_IGNORE_SIZE;stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if cache.has(kind): texture=cache[kind]
func request_image() -> void:
	if DisplayServer.get_name()=="headless": return
	if texture!=null or _rendering or kind=="": return
	if cache.has(kind): texture=cache[kind];return
	_rendering=true
	viewport=SubViewport.new();viewport.size=Vector2i(288,240);viewport.transparent_bg=true
	viewport.own_world_3d=true;viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d=Viewport.MSAA_4X;viewport.handle_input_locally=false;add_child(viewport)
	var world:=Node3D.new();viewport.add_child(world)
	var environment:=WorldEnvironment.new();var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR;env.background_color=Color(0,0,0,0)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#e5f0f7");env.ambient_light_energy=.36
	env.tonemap_mode=Environment.TONE_MAPPER_ACES;environment.environment=env;world.add_child(environment)
	var model:=_model()
	world.add_child(model)
	# Include transforms from the authored model hierarchy.
	var box:=AABB();var first:=true
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var bounds: AABB=mesh.global_transform*mesh.get_aabb()
		box=bounds if first else box.merge(bounds);first=false
	if first: box=AABB(Vector3(-.5,0,-.5),Vector3.ONE)
	var center:=box.get_center()
	var camera:=Camera3D.new();world.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	var radius:=box.size.length()*.5
	camera.position=center+Vector3(1.1,.85,1.45).normalized()*maxf(3.0,radius*4.0)
	camera.look_at(center);camera.current=true;camera.near=.01;camera.far=100
	# Frame the projected bounds, including very long beams and upright posts.
	var projected: AABB = camera.global_transform.affine_inverse()*box
	camera.size=maxf(.35,maxf(projected.size.x/1.2,projected.size.y)*1.12)
	var key:=DirectionalLight3D.new();key.rotation_degrees=Vector3(-40,-35,0);key.light_color=Color("#fff7e6");key.light_energy=.86;world.add_child(key)
	var fill:=DirectionalLight3D.new();fill.rotation_degrees=Vector3(-20,135,0);fill.light_color=Color("#dae7e0");fill.light_energy=.23;world.add_child(fill)
	texture=viewport.get_texture()
	# Allow deferred resources and rendering to settle before copying the transparent frame.
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if not is_inside_tree(): return
	var rendered:=viewport.get_texture().get_image()
	if rendered!=null and not rendered.is_empty():
		var photo:=ImageTexture.create_from_image(rendered);cache[kind]=photo;texture=photo
	viewport.queue_free();viewport=null;_rendering=false

func _model() -> Node3D:
	if Catalog.is_kit(kind):
		var component: Node3D = load(Catalog.RECIPES[kind].prefab).instantiate()
		var model: Node3D = component.get_node("Model")
		component.remove_child(model)
		component.free()
		for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			for i in mesh.mesh.get_surface_count():
				var source: Material=mesh.mesh.surface_get_material(i);var role:="matte"
				if source!=null:
					if source.resource_name=="SEA_SunnyMatte":
						mesh.set_surface_override_material(i,preload("res://assets/materials/solar_cabin/sunny_matte.tres"))
						continue
					for name in ["Metal","Gloss","Emission"]:
						if name in source.resource_name: role=name.to_lower()
				mesh.set_surface_override_material(i,load("res://assets/materials/building_kit/"+role+".tres"))
		return model
	if kind=="deck": return load("res://scenes/buildables/wood_deck.tscn").instantiate()
	var model := preload("res://scenes/buildables/cultivation_bed_model.tscn").instantiate() as Node3D
	var footprint: Vector2=Catalog.RECIPES[kind].footprint
	model.scale=Vector3(footprint.x/1.30,.65,footprint.y/.90)
	return model
