extends MultiMeshInstance3D
## One batch per encounter. Persistent individual motion in world metres, +X nose.
const CAP := 256
var slots := PackedVector3Array()
var positions := PackedVector3Array()
var velocities := PackedVector3Array()
var phases := PackedFloat32Array()
var delays := PackedFloat32Array()
var count := 0
var origin := Vector3.ZERO
var flank := Vector3.ZERO
var along := Vector3.ZERO
var across := Vector3.ZERO
var elapsed := 0.
var pulse := 50.
var reset := true
var turn := 0.
var school_center := Vector3.ZERO
var compression := 0.

func setup(mesh: Mesh) -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = CAP
	multimesh.visible_instance_count = 0
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/silver_shoal.gdshader")
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng := RandomNumberGenerator.new()
	rng.seed = 72519
	for i in CAP:
		var angle := i*2.39996
		var radius := sqrt(rng.randf_range(.025,1.))
		slots.append(Vector3(radius*cos(angle),rng.randf_range(-1.,1.)*sqrt(1.-radius*.7),radius*sin(angle)))
		phases.append(rng.randf()*TAU)
	positions.resize(CAP)
	velocities.resize(CAP)
	delays.resize(CAP)
	hide()

func start(n: int) -> void:
	count = mini(CAP,n)
	reset = true
	hide()

func advance(dt: float, boat: Vector3, heading: Vector3, speed: float, water, threats: Array[Vector3]) -> void:
	if count==0: return
	var step := minf(dt,.075)
	# If the boat has passed, let the old school sound before seeding another.
	if reset or elapsed>=16.:
		origin = boat + heading*(14.+speed*3.)
		along = heading
		across = heading.cross(Vector3.UP)
		flank = across
		elapsed = 0.
		pulse = 50.
		compression = 0.
		turn = 0.
		multimesh.visible_instance_count = count
		show()
		reset = true
	elapsed += step
	pulse += step
	var dist := minf(elapsed,16.-elapsed)
	school_center = origin + across*(6.-elapsed*1.12) + along*(sin(elapsed*.74)*1.55)
	var wave: Vector3 = water.sample_surface(Vector2(school_center.x,school_center.z))
	var level: float = water.global_position.y + wave.x
	school_center.y = level - 1.27 - 10.*(1.-smoothstep(0.,1.9,dist))
	flank = heading.cross(Vector3.UP) if speed>.2 else across
	var bow := boat + heading * minf(3.25,speed*.65)
	var nearest := bow
	var proximity := bow.distance_to(school_center)
	for enemy in threats:
		var d := enemy.distance_to(school_center)
		if d<proximity:
			proximity = d
			nearest = enemy
	if proximity<8. and pulse>3.3:
		pulse = 0.
		for i in count:
			delays[i] = minf(1.5,positions[i].distance_to(nearest)*.098) if not reset else 0.
	compression = move_toward(compression,1.-smoothstep(3.,10.,proximity),step*(1.42 if proximity<8. else .32))
	turn += step*(.09+1.19*compression)
	for i in count:
		var q := slots[i]
		var lag := pulse-delays[i]
		var roll := smoothstep(0.,.24,lag)*(1.-smoothstep(.24,.83,lag))
		var fear := maxf(roll,compression*.75)
		var angle := turn+.34*roll+.15*sin(elapsed*1.65+q.x*3.)
		var local := q.rotated(Vector3.UP,angle)
		var x := local.x*lerpf(6.6,2.35,compression)
		var z := local.z*lerpf(2.45,2.20,compression)+sin(x*.73+elapsed*1.6)*(.7-.52*compression)
		var target := school_center + across*x + along*z
		target.y += q.y*(.82+compression*.45)+.17*sin(i+elapsed*2.7)+roll*.34
		if reset:
			positions[i] = target
			velocities[i] = -across
		var p := positions[i]
		var velocity := velocities[i]
		var evade := _veer(p,boat,4.1,flank)+_veer(p,bow,3.7,flank)
		for enemy in threats: evade += _veer(p,enemy,2.65,along)
		# Local neighbours in the spiral are 13 and 21 indices apart.
		var separate := Vector3.ZERO
		var align := Vector3.ZERO
		for offset in [13,21,-13,-21]:
			var j := posmod(i+offset,count)
			var diff := p-positions[j]
			var d2 := diff.length_squared()
			if d2<1.8: align += (velocities[j]-velocity)*.09
			if d2<.18: separate += diff*(.18-d2)*28.
		var desired := ((target-p)*3.25 + evade + separate + align - across*.78).limit_length(3.1+fear*2.5)
		velocity = velocity.move_toward(desired,step*(6.8+fear*14.))
		p += velocity*step
		p.y = minf(p.y,level-.34)
		positions[i] = p
		velocities[i] = velocity
		var dir := velocity.normalized() if velocity.length_squared()>.001 else -across
		var yaw := atan2(-dir.z,dir.x)
		var tilt := clampf(asin(clampf(dir.y,-1.,1.)),-.55,.55)
		var bank := .13*sin(phases[i]*.3)+roll*1.12*signf(q.z)
		var basis_swim := Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,tilt)*Basis(Vector3.RIGHT,bank)
		var size := .405 + .11*sin(i*79.86)
		phases[i] = fmod(phases[i]+step*(9.5+velocity.length()*3.6+6.*fear),TAU)
		multimesh.set_instance_transform(i,Transform3D(basis_swim.scaled(Vector3.ONE*size),p))
		multimesh.set_instance_custom_data(i,Color(phases[i],fear,roll,1.))
	reset = false

func _veer(fish: Vector3, obstacle: Vector3, radius: float, side: Vector3) -> Vector3:
	var diff := fish-obstacle
	diff.y *= .32
	var d := diff.length()
	if d>=radius: return Vector3.ZERO
	var outward := side if diff.dot(side)>0 else -side
	return (diff.normalized()+outward*.65)*(radius-d)*4.2
