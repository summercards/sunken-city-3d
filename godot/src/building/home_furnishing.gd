extends RefCounted
## 自建屋的即时布置。动的是家具的展示层，不生成背包物品、掉落物或第二份布局。
const Items = preload("res://src/inventory/item_db.gd")
const Motor = preload("res://src/player/character_motor.gd")
const Daisy = preload("res://scenes/components/solar_cabin/daisy.tscn")
const VERBS := {
	"cottage_bed":"睡到明天","cottage_sofa":"坐下","cottage_lantern":"吹熄船灯",
	"cottage_kitchen":"煮蔬菜汤","cottage_purifier":"净化海水","cottage_solar":"接通太阳能",
	"cottage_paint":"打开油漆桶","window_wall_5m":"拉上窗帘",
	"table": "沏一壶茶", "stool": "坐一会儿", "flower_pot": "换成珊瑚粉",
	"oil_lamp": "吹熄油灯", "lamp_post": "吹熄油灯"
}

static func show_style(spot: Node3D, value: int) -> Dictionary:
	if spot.style_index == value: return {}
	spot.style_index = value
	match spot.content_id:
		"table":
			return _table(spot)
		"flower_pot":
			return _flowers(spot)
		"cottage_solar":
			spot.verb="断开太阳能" if value else "接通太阳能"
			return {"event":"solar_on" if value else "solar_off","message":"太阳能已接通 · 白天净水，夜间增强附近灯光" if value else "太阳能已断开"}
		"window_wall_5m":
			if not spot.curtained: return {}
			preload("res://src/building/cottage_trim.gd").set_curtains(spot.get_node("Model"),value==1)
			spot.verb="拉开窗帘" if value else "拉上窗帘"
			return {"event":"curtain_closed" if value else "curtain_open"}
		"cottage_lantern","lamp_post", "oil_lamp":
			var lamp: OmniLight3D = spot.get_node("WarmLamp")
			lamp.visible = value == 0
			for part in spot.get_node("Model").find_children("emission_flame*", "MeshInstance3D", true, false):
				part.visible = lamp.visible
			spot.verb = ["常亮 · 切换自动","关闭 · 切换常亮","自动 · 关闭灯光"][value]
			if value==2: return {"event":"lamp_auto","message":"自动照明 · 18 点亮灯，6 点熄灯"}
			return {"event": "lamp_on" if lamp.visible else "lamp_off"}
	return {}

static func _marker(spot: Node3D, key: String) -> Marker3D:
	var marker := spot.get_node_or_null(key) as Marker3D
	if marker == null:
		marker = Marker3D.new()
		marker.name = key
		spot.add_child(marker)
	return marker

static func sit(spot: Node3D, controller: RefCounted) -> Dictionary:
	var actor: Node3D = controller.actor
	var here := actor.global_position
	var offset := here - spot.global_position
	if absf(offset.y) > 0.14 or offset.length() > controller.BAR_ENTRY_RADIUS:
		return {"blocked":"再靠近矮凳一些吧"}
	# 头顶和腿部都不能隔着墙、栏杆或其他家具入座。
	var space := actor.get_world_3d().direct_space_state
	for height: float in [0.63, 1.05]:
		var lift := Vector3.UP * (maxf(height,1.2) if spot.content_id=="cottage_sofa" else height)
		var ray := PhysicsRayQueryParameters3D.create(here + lift, spot.global_position + lift, Motor.SCENE_GROUND_LAYER)
		if not space.intersect_ray(ray).is_empty(): return {"blocked":"请从矮凳旁的空地坐下"}
	var seat := _marker(spot, "HomeSeat")
	seat.position = Vector3(0,0.45,0.10 if spot.content_id=="cottage_sofa" else 0.0)
	seat.set_meta("home_stool", true)
	# 默认背朝来路。身边有同层木桌时，面朝最近的那一张。
	var facing := -offset
	var nearest := 1.9
	for other: Node in spot.get_parent().get_children():
		if not other.has_meta("building_instance_id") or not "content_id" in other: continue
		if other.content_id != "table" or other.ghost or other.has_node("Construction"): continue
		var delta: Vector3 = other.global_position - spot.global_position
		if absf(delta.y) > 0.05 or delta.length() >= nearest: continue
		nearest = delta.length()
		facing = delta
	if spot.content_id=="cottage_sofa": facing=spot.global_basis.z
	seat.global_rotation = Vector3(0.0, atan2(facing.x, facing.z), 0.0)
	var stand := _marker(spot, "HomeStand")
	stand.global_position = here
	# 走交互菜单时角色先进入 interacting。结束这一次操作再交给正式坐姿状态。
	if controller.state_id() == "interacting": controller.complete_interaction()
	if not controller.sit_at_bar(seat, stand):
		return {"blocked":"请在矮凳旁站稳再坐下"}
	return {"event":"home_seated"}

static func _flowers(spot: Node3D) -> Dictionary:
	const SHADES := ["#ef7280", "#769aff"]
	const NAMES := ["珊瑚粉", "海风蓝"]
	var petals: StandardMaterial3D
	if spot.style_index > 0:
		petals = StandardMaterial3D.new()
		petals.albedo_color = Color(SHADES[spot.style_index - 1])
		petals.roughness = 0.82
	for part in spot.get_node("Model").find_children("petal*", "MeshInstance3D", true, false):
		part.material_override = petals
	spot.verb = "换回原来的花" if spot.style_index == SHADES.size() else "换成" + NAMES[spot.style_index]
	return {"event":"flowers"}

static func _table(spot: Node3D) -> Dictionary:
	var old := spot.get_node_or_null("TableSetting")
	if old != null:
		spot.remove_child(old)
		old.queue_free()
	spot.verb = ["沏一壶茶", "摆上航海笔记", "收好桌面"][spot.style_index]
	if spot.style_index == 0: return {"event":"table_cleared"}
	var scene := Node3D.new()
	scene.name = "TableSetting"
	scene.position.y = 0.85
	spot.add_child(scene)
	var runner := preload("res://scenes/components/room/rug.tscn").instantiate() as Node3D
	runner.name = "WovenCloth"
	runner.scale = Vector3(0.42,0.24,0.37)
	runner.position.y = 0.002
	scene.add_child(runner)
	var vase := _display(scene, "vase", Vector3(0.38,0,-0.21), 0.0, 0.92)
	var flowers := Daisy.instantiate() as Node3D
	flowers.position = Vector3(0,0.26,0)
	flowers.scale = Vector3.ONE * 0.39
	vase.add_child(flowers)
	if spot.style_index == 1:
		_display(scene, "tea_kettle", Vector3(-0.14,0,-0.16), -0.42, 1.18)
		for x: float in [-0.36,0.24]:
			var mug := _display(scene, "mug", Vector3(x,0,0.18), x, 1.1)
			_steam(mug)
		return {"event":"tea"}
	_display(scene, "book", Vector3(-0.14,0,0.03), -0.27, 1.62)
	_display(scene, "compass", Vector3(0.26,0,0.14), 0.35, 1.06)
	return {"event":"reading"}

## 只取收藏品自有的 Visual，包装节点、碰撞和拾取能力都不随桌面进入场景。
static func _display(parent: Node3D, key: String, at: Vector3, turn: float, factor: float) -> Node3D:
	var scene: PackedScene = load(Items.get_item("keepsake_" + key).prefab)
	var wrapper := scene.instantiate()
	var visual := wrapper.get_node("Visual") as Node3D
	visual.owner = null
	wrapper.remove_child(visual)
	wrapper.free()
	visual.name = key
	visual.position = at
	visual.rotation.y = turn
	visual.scale *= factor
	parent.add_child(visual, true)
	return visual

static func _steam(mug: Node3D) -> void:
	var mist := CPUParticles3D.new()
	mist.name = "Steam"
	mist.position.y = 0.18
	mist.local_coords = true
	mist.amount = 8
	mist.lifetime = 1.9
	mist.preprocess = 0.8
	mist.gravity = Vector3(0.035,0.04,0.0)
	mist.direction = Vector3.UP
	mist.spread = 12.0
	mist.initial_velocity_min = 0.15
	mist.initial_velocity_max = 0.21
	mist.color_ramp = Gradient.new()
	mist.color_ramp.colors = PackedColorArray([Color(1,0.98,0.86,0.16), Color(1,1,1,0)])
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5,0.5)
	fade.fill_to = Vector2(0.5,0.0)
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = fade
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var puff := QuadMesh.new()
	puff.size = Vector2(0.11,0.17)
	puff.material = mat
	mist.mesh = puff
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mug.add_child(mist)
