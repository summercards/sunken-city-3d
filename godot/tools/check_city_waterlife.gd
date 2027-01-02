extends RefCounted
## Exercise the live batches without moving the camera or advancing the Life clock.
const WaterLife := preload("res://src/diving/submerged_city_waterlife.gd")


static func check(region: Node3D, zone: String, verify: Callable) -> void:
	var fx := region.get_node_or_null("Life/WaterLife") as WaterLife
	var expected := int({"w1":4, "s1":3, "e1":4, "n1":6}.get(zone, 0))
	var ready := fx != null and expected > 0 and fx.sites.size() == expected
	verify.call(ready, zone + " bubble source count")
	if not ready:
		return
	verify.call(fx._level == region.call("dive_water_level"), zone + " particle waterline")
	verify.call((fx._grains != null) == (zone == "w1"), zone + " sand only in the park")
	verify.call((fx._trail != null) == (zone == "s1"), zone + " silver library trail")
	var life := fx.get_parent() as Node3D
	var old_visible := life.visible
	var old_eye := fx._foam.position
	var old_time := float(life.get("_elapsed"))
	var shown := {}
	for batch in fx.get_children():
		shown[batch] = batch.visible
	life.show()
	var space := region.get_world_3d().direct_space_state
	var cylinder := CylinderShape3D.new()
	cylinder.radius = .82
	cylinder.height = 10.0
	var column := PhysicsShapeQueryParameters3D.new()
	column.shape = cylinder
	column.collision_mask = 1
	for i in fx.sites.size():
		var site := fx.sites[i]
		var label := "%s vent %d " % [zone, i]
		var p := fx.to_global(site)
		var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP*.2, p - Vector3.UP*.2, 1)
		var hit := space.intersect_ray(ray)
		verify.call(not hit.is_empty() and hit.position.distance_to(p) < .02 and hit.normal.y > .9,
			label + "supported by real geometry")
		column.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP*5.08)
		verify.call(space.intersect_shape(column, 1).is_empty() and fx._height + .12 < 10.08
			and site.y + fx._height + .12 < fx._level, label + "clear rise")
		_sample(fx, site + Vector3.UP*2.0, .7 + i, label, verify)

	if fx._trail != null:
		# Test the silver trail's curved envelope separately from the vents.
		cylinder.height = .22
		for step in range(1,161):
			var age := float(step)*.1
			cylinder.radius = .11 + .23*smoothstep(0,3,age)
			var center := fx._trail.to_global(fx.return_center(age))
			column.transform = Transform3D(Basis.IDENTITY, center)
			verify.call(space.intersect_shape(column, 1).is_empty(), "S1 trail height %.1f m" % age)

	_sample(fx, Vector3(150, fx._level - 5, 150), 12.5, zone + " distant ", verify)
	fx.sample(Vector3.UP*fx._level, 13.0)
	for batch in fx.get_children():
		verify.call(not batch.visible, zone + " surface hides " + str(batch.name))
	fx.sample(old_eye, old_time)
	for batch in shown:
		batch.visible = shown[batch]
	life.visible = old_visible


static func _sample(fx: WaterLife, eye: Vector3, t: float, label: String, verify: Callable) -> void:
	fx.sample(eye, t)
	# Instance transforms may not read back on a headless renderer. Check the
	# submitted live ranges and observer-relative fields instead.
	var foam := fx._free
	var sand := 0
	var plankton := fx._open_water
	for site in fx.sites:
		if site.distance_to(eye) < 42.0:
			foam += fx._per_site
		if site.distance_to(eye) < 19.0:
			plankton += fx._swarm
		if site.distance_to(eye) < 23.0:
			sand += WaterLife.GRAINS
	for batch: MultiMeshInstance3D in [fx._foam, fx._motes, fx._plankton]:
		verify.call(batch.is_visible_in_tree() and batch.position.is_equal_approx(eye)
			and batch.multimesh.instance_count > 0, label + str(batch.name))
	verify.call(fx._foam.multimesh.visible_instance_count == foam, label + "bubble budget")
	verify.call(fx._plankton.multimesh.visible_instance_count == plankton and fx._open_water > 0
		and fx._swarm > 0, label + "open water and local plankton budget")
	if fx._grains != null:
		verify.call(fx._grains.visible == (sand > 0) and fx._grains.multimesh.visible_instance_count == sand,
			label + "sand budget")
	if fx._trail != null:
		verify.call(fx._trail.visible == (eye.distance_to(fx._trail.position) < 62.0), label + "return trail")
