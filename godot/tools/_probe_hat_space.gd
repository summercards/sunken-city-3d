extends SceneTree
## One-off: measure, in AvatarHead space, where each hat's brim and crown
## actually sit on the mounted rig, plus how much of each hair style survives
## above a given cut height. The clip plane for hatted characters is chosen
## from these numbers.
const Support = preload("res://tests/avatar_customization_support.gd")
const Catalog = preload("res://src/avatar/avatar_catalog.gd")

var actor

func _init() -> void: call_deferred("run")

func run() -> void:
	var world := Node3D.new(); root.add_child(world)
	actor = preload("res://src/player/character.gd").new()
	world.add_child(actor); actor.build()
	actor.set_process(false); actor.set_physics_process(false)
	actor._reset_action_pose()
	# Where the hat solids land in head space, measured from the real rig.
	for hat in ["fedora", "bucket", "beanie"]:
		actor.apply_avatar(Support.profile({"hat": hat, "hair_style": "bob"}))
		var head: Node3D = actor.head_pivot.get_node("AvatarHead")
		var to_head: Transform3D = head.global_transform.affine_inverse() * actor.hat.global_transform
		var lowest := INF
		var highest := -INF
		for mesh in actor.hat.find_children("*", "MeshInstance3D", true, false):
			var instance: MeshInstance3D = mesh
			var aabb: AABB = instance.get_aabb()
			var corners: Array[Vector3] = [aabb.position, aabb.end,
				Vector3(aabb.position.x, aabb.end.y, aabb.position.z),
				Vector3(aabb.end.x, aabb.position.y, aabb.position.z)]
			for corner in corners:
				var local: Vector3 = to_head * (instance.transform * corner)
				lowest = minf(lowest, local.y)
				highest = maxf(highest, local.y)
		print("[hat-space] %-7s brim_y=%.4f crown_y=%.4f (head space)" % [hat, lowest, highest])
	# Hair extent per style at full sliders, to see what a cut would remove.
	for option in Catalog.options("hair_style"):
		var style: String = option.id
		var morphs: Dictionary = Catalog.morph_defaults()
		morphs.merge({"hair_length": 1.0, "hair_volume": 1.0, "hair_sweep": 1.0}, true)
		actor.apply_avatar(Support.profile({"hair_style": style, "hat": "none"}, morphs))
		var head: Node3D = actor.head_pivot.get_node("AvatarHead")
		var top := -INF
		var total := 0
		var above := {}
		for cut in [0.15, 0.18, 0.20, 0.22, 0.25]:
			above[cut] = 0
		for mesh in Support.meshes(head, "hair"):
			for p in Support.points(mesh, head, true):
				total += 1
				top = maxf(top, p.y)
				for cut in above:
					if p.y > float(cut): above[cut] += 1
		var parts := ""
		for cut in above:
			parts += " y>%.2f:%d" % [float(cut), int(above[cut])]
		print("[hair-top] %-10s samples=%-5d top_y=%.4f%s" % [style, total, top, parts])
	quit(0)
