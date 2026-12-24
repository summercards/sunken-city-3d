extends Node3D
## Sea surface only. Sample the same waves as the keel. No collision or progress state.
const BIRD := preload("res://src/ambient/bird.gd")
const GROUPS := {
	"n1":{"gull":6,"fish":4}, "n2":{"gull":4,"dolphin":2}, "n3":{"petrel":3,"shark":1}, "n4":{"whale":1,"shark":1},
	"e1":{"tern":3,"fish":7}, "e2":{"fish":5,"shark":1}, "e3":{"petrel":2,"shark":2}, "e4":{},
	"s1":{"gull":3,"dolphin":3}, "s2":{"dolphin":4,"fish":5}, "s3":{"whale":1,"dolphin":2}, "s4":{"whale":2},
	"w1":{"gull":4,"fish":6}, "w2":{"shark":1,"fish":4}, "w3":{"shark":2}, "w4":{"shark":1},
	"ne1":{"petrel":5,"fish":3}, "ne2":{"petrel":3,"fish":4}, "ne3":{"petrel":2,"whale":1}, "se1":{"tern":4,"fish":10}, "se2":{"tern":2,"fish":6}, "se3":{"fish":12,"dolphin":2},
	"sw1":{"tern":5,"dolphin":2}, "sw2":{"dolphin":2,"fish":4}, "sw3":{"dolphin":3,"whale":1}, "nw1":{"gull":5,"shark":1}, "nw2":{"gull":2,"shark":2}, "nw3":{"shark":2,"whale":1}
}
const PERIOD := {"whale":24., "dolphin":11., "shark":17., "fish":9., "arm":32.}
const LENGTH := {"whale":24., "dolphin":3.1, "shark":5.4, "fish":2.0}
const ASSET := {
	"fish":"SEA-DECO-ANIMAL-FLYING-FISH", "whale":"SEA-DECO-ANIMAL-SPERM-WHALE",
	"shark":"SEA-DECO-ANIMAL-SHARK", "dolphin":"SEA-DECO-ANIMAL-DOLPHIN",
	"silver":"SEA-DECO-ANIMAL-SILVER-SHOAL", "arm":"SEA-DECO-ANIMAL-STORM-ARMS"
}
var models := preload("res://src/ambient/pelagic_models.gd").new()
const School := preload("res://src/ambient/silver_shoal.gd")
var shoal: School
var threats: Array[Vector3] = []
var pool := {}
var groups := {}
var region := ""
var time := 0.0
var water
var observer: Vector3
var forward: Vector3

func present(delta: float, state: Dictionary, hour: float, hidden: bool, surface, boat) -> void:
	var source := str(state.region)
	var key := source.trim_prefix("offshore_")
	var storm := float(state.tempest) >= .5
	var active := source.begins_with("offshore_") and GROUPS.has(key) and not hidden
	var next := key if active else ""
	if active and storm: next = "arm" if key in ["e2","e3","e4"] else ""
	if next != region: _change(next)
	visible = not region.is_empty()
	if not visible: return
	water = surface
	observer = boat.global_position
	var dir: Vector2 = boat.travel_direction()
	forward = Vector3(dir.x,0,dir.y).normalized()
	if forward.is_zero_approx(): forward = Vector3.FORWARD
	time += delta
	threats.clear()
	var speed: float = boat.wake_uniform().w
	for kind in groups:
		var track: Dictionary = groups[kind]
		var period: float = PERIOD.get(kind,19.)
		var pass_id := floori(time/period)
		if pass_id != track.cycle:
			track.cycle = pass_id
			var lead: float = {"whale":4.8,"shark":3.6,"arm":6.,"dolphin":2.,"fish":2.3}.get(kind,2.)
			track.origin = observer + forward*speed*lead
			track.along = forward.rotated(Vector3.UP,.28*sin(pass_id*2.23))
			track.across = track.along.cross(Vector3.UP) * (1 if pass_id%2 == 0 else -1)
		var t := fmod(time,period)
		for i in track.members.size():
			var member: Dictionary = track.members[i]
			member.body.visible = false
			if member.spray: member.spray.visible = false
			match kind:
				"arm": _arm(member,track,t,i)
				"gull","tern","petrel":
					if hour>=6 and hour<18 and (state.mist<.9 or i==0): _bird(member,track,t,i)
				_: _swim(member,track,t,i,kind)

	if groups.has("whale") and water is GeometryInstance3D:
		var whales: Array = groups.whale.members
		water.set_instance_shader_parameter("whale_track_a",_waterline(whales[0].body))
		water.set_instance_shader_parameter("whale_track_b",_waterline(whales[1].body) if whales.size()>1 else Vector4.ZERO)
	shoal.advance(delta,observer,forward,speed,water,threats)

func _waterline(b: Node3D) -> Vector4:
	if not b.visible: return Vector4.ZERO
	var half_body := b.global_basis.x*.5
	return Vector4(b.global_position.x,b.global_position.z,half_body.x,half_body.z)

func _change(next: String) -> void:
	if groups.has("whale") and water is GeometryInstance3D:
		water.set_instance_shader_parameter("whale_track_a",Vector4.ZERO)
		water.set_instance_shader_parameter("whale_track_b",Vector4.ZERO)
	for track in groups.values():
		for member in track.members:
			member.body.hide()
			if member.spray: member.spray.hide()
	groups.clear()
	region = next
	time = 0.
	var spec: Dictionary = {"arm":3} if next=="arm" else GROUPS.get(next,{})
	var density := 0
	if not spec.is_empty() and next!="arm":
		density = 104
		if spec.has("fish"): density = 96+10*spec.fish
		if spec.has("shark"): density = 224
		if spec.has("dolphin"): density = 256
		if next=="s4": density = 64
	if not shoal:
		shoal = School.new()
		add_child(shoal)
		shoal.set_meta("asset_id",ASSET.silver)
		shoal.set_meta("visual_only",true)
		shoal.setup(models.silver())
	shoal.start(density)
	for kind in spec:
		if not pool.has(kind): pool[kind] = []
		var members := []
		for i in spec[kind]:
			if pool[kind].size() <= i: pool[kind].append(_create(kind,i))
			members.append(pool[kind][i])
		groups[kind] = {"members":members, "cycle":-1}

func _create(kind: String, i: int) -> Dictionary:
	var body: Node3D
	var spray: Node3D
	if kind in ["gull","tern","petrel"]:
		var bird := BIRD.new()
		bird.shape = kind
		bird.baked_variant = i%7
		bird.wing_scale = 1.35 if kind=="tern" else 1.65
		bird.plumage = "storm" if kind=="petrel" else "silver"
		bird.phase = i*.57
		bird.flap_speed = 5.3 + sin(i*3.7)
		body = bird
	else:
		body = models.arm(i) if kind=="arm" else models.swimmer(kind)
		spray = models.spray(kind=="whale")
		spray.material_override.set_shader_parameter("tail_trail",kind=="fish")
		add_child(spray)
		spray.hide()
	body.set_meta("asset_id", ASSET.get(kind,"SEA-DECO-ANIMAL-BIRD"))
	body.set_meta("visual_only",true)
	body.name = kind + str(i)
	add_child(body)
	body.set_process(false)
	body.hide()
	return {"body":body,"spray":spray}

func _level(p: Vector3) -> float:
	return water.global_position.y + water.sample_surface(Vector2(p.x,p.z)).x

func _bird(m: Dictionary, g: Dictionary, t: float, i: int) -> void:
	var b = m.body
	b.flight_center = g.origin + g.along * 19. + g.across * (i-2.0)*2.8
	b.radius = Vector2(11+i,8+i)
	b.altitude = 6. + sin(i*4.)*1.8 + 39.*(1.-smoothstep(0.,4.,minf(t,19.-t)))
	b.speed = .43 - .015*i
	b.sample(t+.24*i)
	b.rotation.z = -.20 + .13*sin(t+i)
	b.visible = true

# Seconds, height above local surface in metres, vertical speed in m/s.
# Preserve momentum through emergence and entry instead of easing to a stop.
const FLIGHT := [
	Vector3(0.,-4.4,.45),Vector3(.63,-3.2,3.2),Vector3(1.30,.08,3.4),
	Vector3(1.50,.34,1.25),Vector3(1.72,.98,2.15),Vector3(2.09,1.34,0.),
	Vector3(2.78,.33,-1.4),Vector3(2.95,.235,0.),Vector3(3.26,.28,.45),
	Vector3(3.55,.77,1.1),Vector3(3.86,.92,0.),Vector3(4.48,.0,-3.1),
	Vector3(5.25,-2.75,-3.2),Vector3(6.3,-5.2,-1.75)]
const SOUNDING := [
	Vector3(0.,-9.,1.65),Vector3(1.95,-3.25,2.3),Vector3(3.48,-1.18,.31),
	Vector3(4.4,-1.045,0.),Vector3(6.45,-1.23,-.08),Vector3(7.85,-1.15,.0),
	Vector3(9.4,-1.95,-1.35),Vector3(11.7,-7.5,-3.2),Vector3(14.8,-18.,-3.)]

func _height(curve: Array, t: float) -> float:
	for i in range(1,curve.size()):
		var a: Vector3 = curve[i-1]
		var b: Vector3 = curve[i]
		if t>b.x: continue
		var dt := b.x-a.x
		var v := clampf((t-a.x)/dt,0.,1.)
		return lerpf(a.y,b.y,v*v*(3.-2.*v)) + dt*v*(1.-v)*((1.-v)*a.z-v*b.z)
	return curve[-1].y

func _swim(m: Dictionary, g: Dictionary, t: float, i: int, kind: String) -> void:
	var b: MeshInstance3D = m.body
	var size: float = LENGTH[kind]*(1.-.075*(i%3))
	if region=="w4": size *= 1.52
	var u := t
	var x := 0.
	var d := 0.
	var y := 0.
	var pitch := 0.
	var yaw := 0.
	var bank := 0.
	var spray := 0.
	var rate := 5.
	match kind:
		"fish":
			u -= i*.148
			if u<0. or u>6.3: return
			# Accelerate under water, coast above it, then bleed speed on entry.
			var run := minf(u,1.5)
			x = -17.3 + 4.6*run + run*run + 7.6*maxf(u-1.5,0.) - .66*pow(maxf(u-4.52,0.),2.)
			x += .16*sin(i*2.13)
			d = 8.95 + (i%4)*2.24 + .14*sin(i*4.2+u)
			var beat := smoothstep(2.69,2.91,u)*(1.-smoothstep(3.24,3.42,u))
			var air := smoothstep(1.29,1.68,u)*(1.-smoothstep(4.08,4.55,u))
			var tap := sin(31.*u+i)
			y = _height(FLIGHT,u) + beat*.045*tap + .12*air*(1.-beat)*sin(i*4.42)
			var climb := (_height(FLIGHT,u+.015)-_height(FLIGHT,u-.015))/.03
			pitch = atan2(climb,4.6+2.*run)
			pitch = lerpf(pitch,.047+climb*.062,air)
			pitch = lerpf(pitch,.18+.045*tap,beat)
			bank = .125*sin(i+u*3.)*(1.-beat)
			rate = 31.
			b.material_override.set_shader_parameter("extension",air*(1.-.14*beat))
			b.material_override.set_shader_parameter("thrust",maxf(1.-.93*air,beat))
			b.material_override.set_shader_parameter("skimming",beat)
			spray = maxf(beat*(.54+.19*tap),.92*(1.-smoothstep(.04,.58,absf(y))))
		"dolphin":
			u -= i*.41
			var step := fmod(u,2.22)
			if u<0. or step>1.51 or u>4.41: return
			var v := step/1.51
			var h := 3.23*(.92+.12*sin(i*4.))
			x = 5.45*(u-1.86) + sin(i*3.6)*1.52
			var side := 1. if i%2 else -1.
			d = 14. + side*(2.2 + 1.5*sin(u*1.24)) + i*.67
			yaw = atan2(side*1.86*cos(u*1.24),5.45)
			y = h*4.*v*(1.-v)-1.28
			pitch = atan2(h*4.*(1.-2.*v)/1.51,5.45)
			bank = .23*sin(i+u*3.)
			rate = 6.8
			spray = (1.-smoothstep(.14,.74,absf(y)))*1.16
		"shark":
			u -= i*.95
			if u<0 or u>13.: return
			x = -13. + 2.45*u
			d = 12. + i*6. + 3.4*sin(.46*u+i)
			yaw = atan2(1.56*cos(.46*u+i),2.45)
			y = size*(-.107+.018*sin(u*2.1)-.23*(1.-smoothstep(0.,2.,minf(u,13.-u))))
			spray = .28*smoothstep(-.16,-.09,y/size)
			rate = 3.6
		"whale":
			u = (t-2.35*i)*(1.+.053*i)
			if u<0. or u>14.8: return
			x = (u-5.)*2.08-4.*i - .062*pow(maxf(0.,u-8.),2.)
			d = 22. + i*13. + .48*sin(.67*u+i)
			var dive := smoothstep(7.3,11.55,u)
			var arc := smoothstep(6.25,8.75,u)*(1.-smoothstep(9.1,11.9,u))
			y = _height(SOUNDING,u)*size/24.
			pitch = .245*(1.-smoothstep(1.,3.95,u)) - .87*dive + .022*sin(1.43*u+i)
			bank = .051*sin(.75*u+i)
			yaw = .08*cos(.67*u+i)
			rate = 1.48
			# The back arches before the flukes lift. Quieter tail while breathing.
			b.material_override.set_shader_parameter("arch",arc)
			b.material_override.set_shader_parameter("thrust",1.-.77*smoothstep(2.,3.65,u)*(1.-dive))
			spray = size*.255*smoothstep(3.04,3.68,u)*(1.-smoothstep(4.15,5.37,u))
	var p: Vector3 = g.origin+g.across*x+g.along*d
	var avoid := 3.2+size*.52
	y -= (size*.75+2.)*(1.-smoothstep(avoid,avoid+3.,p.distance_to(observer)))
	var surface_y := _level(p)
	p.y = surface_y+y
	var travel: Vector3 = g.across*cos(yaw)+g.along*sin(yaw)
	b.transform = Transform3D(Basis(Vector3.UP,atan2(-travel.z,travel.x))*Basis(Vector3.BACK,pitch)*Basis(Vector3.RIGHT,bank),p)
	b.scale = Vector3.ONE*size
	b.material_override.set_shader_parameter("phase",u*rate+i)
	var fade := 1.
	if kind == "dolphin":
		fade = smoothstep(0.,.17,minf(fmod(u,2.22),1.51-fmod(u,2.22)))
	if kind == "fish": fade = smoothstep(0.,.12,minf(u,6.3-u))
	if kind == "whale": fade = smoothstep(0.,1.3,minf(u,14.8-u))
	if kind == "shark": fade = smoothstep(0.,1.3,minf(u,13.-u))
	b.material_override.set_shader_parameter("presence",fade)
	if kind in ["dolphin","shark"]: threats.append(p)
	b.show()
	if spray>.02 and y>-.65*size and (kind!="whale" or y>-.1*size):
		if kind=="whale":
			p += b.basis * Vector3(.418,.117,.026)
			if p.y < _level(p): return
		elif kind=="fish":
			# Follow the crossing point from snout to tail, including the second run.
			var contact := clampf(-y/maxf(absf(sin(pitch)),.08)*signf(pitch),-.46*size,.46*size)
			if u>2.7 and u<3.45: contact = -.455*size
			p += travel*contact
			p.y = _level(p)+.018
			m.spray.rotation.y = atan2(-travel.z,travel.x)
		else:
			p.y = _level(p)+.03
		_spray(m,p,spray,u*(.8 if kind=="whale" else 2.4))

func _arm(m: Dictionary, g: Dictionary, t: float, i: int) -> void:
	var u: float = t - [0.,1.4,2.35][i]
	if u<0. or u>=12.: return
	var p: Vector3 = g.origin + g.along*(120.+8.*i) + g.across*[-12.,10.,27.][i]
	var rise := smoothstep(.2,4.,u)*(1.-smoothstep(7.3,12.,u))*smoothstep(77.,103.,p.distance_to(observer))
	if rise<.02: return
	var b: MeshInstance3D = m.body
	var size: float = [1.,.82,.58][i]
	p.y = _level(p)
	b.position = p - Vector3.UP * (4.+(1.-rise)*38.*size)
	b.rotation.y = atan2(-g.along.x,-g.along.z) + .28*sin(u*.76+i)
	b.scale = Vector3.ONE*size
	b.material_override.set_shader_parameter("phase",u*.88+i*1.81)
	b.show()
	if rise>.45: _spray(m,p,4.5*size*smoothstep(.45,.8,rise),u*1.15)

func _spray(m: Dictionary, p: Vector3, size: float, age: float) -> void:
	m.spray.position = p
	m.spray.scale = Vector3.ONE*size
	m.spray.material_override.set_shader_parameter("age",age)
	m.spray.show()
