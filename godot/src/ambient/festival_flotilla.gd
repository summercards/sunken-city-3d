extends Node3D
## A procession seen from the lower timber steps. One shared mesh and two
## borrowed pools of light. The floats never join navigation or interactions.
# Local X, Z and scale. The tail turns twice as further lights join.
const ROUTE := [
	Vector3(-1.42,.19,1.16),Vector3(.69,-.54,1.02),Vector3(2.34,-1.89,.85),
	Vector3(2.02,-3.65,.90),Vector3(.65,-4.73,.82),Vector3(-1.12,-5.32,.95),
	Vector3(-2.89,-5.77,.81),Vector3(-4.61,-6.65,.90),Vector3(-4.39,-8.61,.78),
	Vector3(-2.88,-9.96,.92),Vector3(-1.09,-10.82,.79),Vector3(.89,-11.44,.89),
	Vector3(2.78,-11.94,.83),Vector3(4.64,-12.68,.94),Vector3(6.18,-14.2,.77)]
# The inherited feast geometry encodes lamp strength in UV.y. Instance data
# modulates the wick while leaving the timber and painted hull readable.
const WICK := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
varying vec3 flame;
void vertex() {
	flame = INSTANCE_CUSTOM.xyz;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.76;
	float rim = pow(1.0-abs(dot(NORMAL, VIEW)), 3.0);
	float light = UV.y * (0.32 + flame.y * 0.27 + flame.z * 1.24);
	EMISSION = COLOR.rgb * ((0.10 + 0.12 * flame.y + 0.14 * rim) +
		light * (0.92 + 0.18 * flame.x)) + vec3(0.24,0.15,0.06) * UV.y * flame.z;
}
"""
var _water: Node3D
var _fleet := MultiMeshInstance3D.new()
var _lights: Array[OmniLight3D] = []
var _tier := -1
var _dusk := 0.0
var _time := 0.0
var _reply := 10.0
var _together := false

func configure(roof: Node3D, water: Node3D) -> void:
	hide()
	set_process(false)
	var models := roof.get_node("Models") as Node3D
	# Beyond the jelly shoal, on the opposite side from Pier_Dock_123.
	var start := models.to_global(Vector3(-1.3,0,20.65))
	start.y = water.global_position.y
	global_transform = Transform3D(models.global_basis.orthonormalized().rotated(Vector3.UP,PI),start)
	_water = water
	var shader := Shader.new()
	shader.code = WICK
	var material := ShaderMaterial.new()
	material.shader = shader
	_fleet.material_override = material
	_fleet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fleet.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_fleet.visibility_range_end = 104.0
	_fleet.name = "Procession"
	add_child(_fleet)
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_custom_data = true
	group.instance_count = ROUTE.size()
	group.visible_instance_count = 0
	group.custom_aabb = AABB(Vector3(-6.4,-2,-16),Vector3(15,6,18))
	_fleet.multimesh = group
	for i in 2:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("fff3a3")
		lamp.omni_range = 2.85
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 31.0
		lamp.distance_fade_length = 11.0
		add_child(lamp)
		_lights.append(lamp)

func count() -> int:
	return 3+2*_tier if visible and _tier>=0 else 0

func sync(tier: int, hour: float) -> void:
	if tier<0:
		_tier = -1
		hide()
		set_process(false)
		return
	_dusk = maxf(smoothstep(16.8,19.2,hour),1.0-smoothstep(5.1,7.2,hour))
	if visible and tier==_tier: return
	if _fleet.multimesh.mesh==null:
		_fleet.multimesh.mesh = Lantern.new().build()
	_tier = clampi(tier,0,6)
	_reply = 10.0
	show()
	_fleet.multimesh.visible_instance_count = count()
	set_process(true)
	_process(0.0)

func respond(choice: int) -> void:
	if not visible: return
	_together = choice==1
	_reply = 0.0

func camera_eye() -> Vector3:
	return to_global(Vector3(.16,3.18+.122*_tier,4.75+.145*_tier))

func camera_target() -> Vector3:
	return to_global(Vector3(.32-.064*_tier,.22,-.74-.145*_tier))

func _process(delta: float) -> void:
	_time += delta
	_reply += delta
	for i in count():
		var slot: Vector3 = ROUTE[i]
		var phase := _time*.84+2.39*i
		var point := Vector3(slot.x+.12*cos(phase),0,slot.y+.092*sin(phase+.5))
		var world := to_global(point)
		var wave: Vector3 = _water.sample_surface(Vector2(world.x,world.z))
		# sample_surface returns elevation and both horizontal derivatives.
		# The keel stays in the water, even when the direction of swell changes.
		point.y = wave.x
		var up := global_basis.inverse()*Vector3(-wave.y,1,-wave.z).normalized()
		var axes := Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,.23*sin(phase*.61)+.16*cos(i*4.3))
		_fleet.multimesh.set_instance_transform(i,Transform3D(axes.scaled(Vector3.ONE*slot.z),point))
		var t := _reply if _together else _reply-i*.185
		var answer := smoothstep(0.,.21,t)*(1.-smoothstep(.52,1.38,t))
		var flicker := .5+.36*cos(phase*2.1)+.14*sin(phase*5.8)
		_fleet.multimesh.set_instance_custom_data(i,Color(flicker,_dusk,answer,1))
		if i<_lights.size():
			_lights[i].position = point+Vector3.UP*.61
			_lights[i].light_energy = .055+_dusk*(.15+.052*flicker)+.24*answer

class Lantern:
	extends "res://src/facilities/season_table.gd"

	func build() -> ArrayMesh:
		_beacon()
		return bake()

	func _face(a: Vector3, b: Vector3, d: Vector3, hue: Color, light: float) -> void:
		var norm := (d-a).cross(b-a).normalized()
		var first := v.size()
		for p: Vector3 in [a,b,d]:
			v.append(p)
			n.append(norm)
			uv.append(Vector2(0,light))
			c.append(hue.srgb_to_linear())
		ix.append_array([first,first+1,first+2])

	func _beacon() -> void:
		_tube([-UP*.134,UP*.119,UP*.231],[.32,.448,.366],Color("be1928"),14)
		_disc(UP*.136,.45,.084,BONE,14)
		_disc(UP*.256,.374,.058,FIR,14)
		for i in 12:
			var axis := _dir(TAU*i/12.)
			_dome(axis*.332+UP*.283,Vector3.ONE*.043,GOLD,0,1.22)
		_disc(UP*.477,.121,.419,GOLD,10)
		# A faceted illuminated five-point star held clear of the water.
		var centre := UP*.882
		for i in 10:
			var edge := UP.rotated(Vector3.BACK,i*PI/5)*(.512 if i%2==0 else .223)
			var next := UP.rotated(Vector3.BACK,(i+1)*PI/5)*(.223 if i%2==0 else .512)
			for side: float in [-1.,1.]:
				_face(centre+Vector3.BACK*(.188*side),centre+edge,centre+next,
					Color("ffe968") if i%2 else Color("ffad2b"),1.35 if i%2 else .86)
			_strand(centre+edge,centre+next,.022,BONE)
		_dome(centre+Vector3.BACK*.16,Vector3.ONE*.081,BONE,0,2.1)
