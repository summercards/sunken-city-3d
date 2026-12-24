extends SceneTree
class Sea extends Node3D:
	func wake_uniform() -> Vector4: return Vector4.ZERO
	func travel_direction() -> Vector2: return Vector2.UP
	func sample_surface(at: Vector2) -> Vector3: return Vector3(sin(at.x)*.2,0,0)

var checks := 0
var failures := 0

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",why)

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var life := preload("res://src/ambient/pelagic_life.gd").new()
	var boat := Sea.new()
	var sea := Sea.new()
	root.add_child(life)
	root.add_child(boat)
	root.add_child(sea)
	var s := {"region":"home_seabed","tempest":0.,"mist":.0}
	life.present(1.,s,10.,false,sea,boat)
	check(not life.visible and life.get_child_count()==0,"home")
	var grid := preload("res://src/diving/dive_grid.gd")
	check(life.GROUPS.size()==28,"chart")
	for area in grid._sectors():
		s.region = area.source
		s.tempest = 0.
		life.present(3.4,s,10.,false,sea,boat)
		check(life.visible and life.groups.size()==life.GROUPS[area.source.trim_prefix("offshore_")].size(),"area "+area.source)
		for k in life.groups:
			var first: Node3D = life.groups[k].members[0].body
			check(first.visible and first.transform.is_finite(),"visible "+k)
			life.present(.01,s,22.,false,sea,boat)
			check(first.visible==(k not in ["gull","tern","petrel"]),"night "+k)
			life.present(.01,s,10.,false,sea,boat)
		s.tempest = 1.
		life.present(6.,s,10.,false,sea,boat)
		check(life.groups.has("arm")==(s.region in ["offshore_e2","offshore_e3","offshore_e4"]),"east only")
		life.present(.1,s,10.,true,sea,boat)
		check(not life.visible and life.groups.is_empty(),"interior")
	s.region = "offshore_e4"
	life.present(6.,s,11.,false,sea,boat)
	var arms: Array = life.groups.arm.members
	for arm in arms:
		check(arm.body.visible and arm.body.position.distance_to(boat.position)>110.,"distant")
	boat.position.z = -80
	life.present(.1,s,11.,false,sea,boat)
	for arm in arms: check(not arm.body.visible,"approach")
	life.present(13.,s,11.,false,sea,boat)
	for arm in arms: check(not arm.body.visible,"interval")
	check(life.find_children("*","CollisionObject3D",true,false).is_empty(),"no collision")
	s.region = "offshore_s4"
	s.tempest = 0.
	life.present(3.5,s,11.,false,sea,boat)
	check(life.groups.whale.members[0].spray.visible,"blow")
	s.region = "offshore_e1"
	boat.position = Vector3.ZERO
	var compressed := 0.
	var dispersion := 0.
	var near_count := 0
	for i in 260:
		boat.position.z = -minf(32.,i/5.)
		life.present(1./24.,s,10.,false,sea,boat)
		var school = life.shoal
		compressed = maxf(compressed,school.compression)
		if i==73:
			var samples := Array(school.delays.slice(0,school.count))
			dispersion = samples.max()-samples.min()
			for j in school.count:
				if school.positions[j].distance_to(boat.position)<1.5: near_count += 1
	check(life.shoal.count==166 and compressed>.8,"hull compresses school")
	check(near_count==0 and dispersion>.24,"avoid hull, stagger response")
	check(life.shoal.compression<.05,"regroup")
	s.region = "home_seabed"
	life.present(.1,s,10.,false,sea,boat)
	check(not life.shoal.visible and life.shoal.count==0,"return home")
	_check_art(life,sea,boat)
	life.free()
	boat.free()
	sea.free()
	print("[wild] %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _check_surface(mesh: Mesh, label: String) -> void:
	var a := mesh.surface_get_arrays(0)
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var reversed := 0
	for i in range(0,idx.size(),3):
		var x := idx[i]
		var y := idx[i+1]
		var z := idx[i+2]
		# Godot's front faces are clockwise.
		var normal := (p[z]-p[x]).cross(p[y]-p[x])
		if normal.dot(n[x]+n[y]+n[z])<=0.: reversed += 1
	check(reversed==0,"%s inverted/degenerate faces %d" % [label,reversed])

func _check_art(life, sea, boat) -> void:
	var state := {"region":"offshore_se2","tempest":0.,"mist":0.}
	boat.position = Vector3.ZERO
	life.present(.01,state,10.,false,sea,boat)
	for k in ["whale","fish","shark","dolphin","silver"]:
		_check_surface(life.models.meshes[k],k)
		var body = life.shoal if k=="silver" else life.pool[k][0].body
		check(body.get_meta("asset_id")==life.ASSET[k] and body.get_meta("visual_only"),k+" registration")
		check(not body.material_override.shader.code.contains("EMISSION"),k+" reflected light")
	var closest := INF
	var leap: Dictionary = life.groups.fish.members[0]
	var lead: MeshInstance3D = leap.body
	for tick in 150:
		life.present(1./24.,state,10.,false,sea,boat)
		if tick==2: check(lead.position.y< -3.8,"submerged approach")
		if tick==49: check(lead.position.y>1. and not leap.spray.visible,"clear glide")
		if tick==71:
			check(leap.spray.visible and leap.spray.position.x<lead.position.x-.7,"tail strikes behind head")
			check(lead.material_override.get_shader_parameter("skimming")>.9,"surface kick")
		if tick==130: check(lead.position.y< -2. and lead.material_override.get_shader_parameter("extension")==0.,"fold and return")
		var school: Array = life.groups.fish.members
		for i in school.size():
			var fish: Node3D = school[i].body
			if not fish.visible: continue
			for j in i:
				var other: Node3D = school[j].body
				if other.visible:
					closest = minf(closest,fish.position.distance_to(other.position))
	check(is_finite(closest) and closest>1.77,"fins clear %.3f" % closest)
	check(is_equal_approx(life.pool.fish[0].body.scale.x,2.0),"lead flying fish")
	state.region = "offshore_s4"
	life.present(3.6,state,10.,false,sea,boat)
	check(is_equal_approx(life.pool.whale[0].body.scale.x,24.),"lead whale")
	check(life.pool.whale[0].spray.position.y>sea.position.y+1.,"blow above skin")
