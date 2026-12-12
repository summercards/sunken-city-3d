extends SceneTree
## One-off: per hat solid, its y range in AvatarHead space on the mounted rig,
## so the clip height for hatted characters can be taken from the real brim
## rather than guessed.
const Support = preload("res://tests/avatar_customization_support.gd")

var actor

func _init() -> void: call_deferred("run")

func run() -> void:
	var world := Node3D.new(); root.add_child(world)
	actor = preload("res://src/player/character.gd").new()
	world.add_child(actor); actor.build()
	actor.set_process(false); actor.set_physics_process(false)
	actor._reset_action_pose()
	for hat in ["fedora", "bucket", "beanie"]:
		for head_size in [0.0, 0.5, 1.0]:
			actor.apply_avatar(Support.profile({"hat": hat, "hair_style": "bob"}, {"head_size": head_size}))
			var head: Node3D = actor.head_pivot.get_node("AvatarHead")
			var to_head: Transform3D = head.global_transform.affine_inverse() * actor.hat.global_transform
			var line := "[hat-solid] %-7s head_size=%.1f" % [hat, head_size]
			var index := 0
			for mesh in actor.hat.find_children("*", "MeshInstance3D", true, false):
				var instance: MeshInstance3D = mesh
				var data: Array = instance.mesh.surface_get_arrays(0)
				var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
				var lowest := INF
				var highest := -INF
				var widest := 0.0
				for vertex in vertices:
					var local: Vector3 = to_head * (instance.transform * vertex)
					lowest = minf(lowest, local.y)
					highest = maxf(highest, local.y)
					widest = maxf(widest, Vector2(local.x, local.z).length())
				line += "  #%d y=%.4f..%.4f r<=%.3f" % [index, lowest, highest, widest]
				index += 1
			print(line)
	quit(0)
