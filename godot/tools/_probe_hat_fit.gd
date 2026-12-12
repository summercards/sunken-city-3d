extends SceneTree
## One-off: measure how much of each hair style pokes out of each hat, in head
## space, using the same hat solids the visual module builds. The old procedural
## hair flattened its crown and dropped buns/braids under a hat; imported meshes
## cannot, so this quantifies the regression before choosing a fix.
const Support = preload("res://tests/avatar_customization_support.gd")
const Catalog = preload("res://src/avatar/avatar_catalog.gd")
const D = preload("res://src/avatar/avatar_dimensions.gd")

var actor

func _init() -> void: call_deferred("run")

## The hat solids, expressed in hat-local metres, mirroring avatar_visual._hat.
## Each entry is [top_radius, bottom_radius, y_min, y_max] of a cylinder.
func hat_solids(style: String) -> Array:
	match style:
		"fedora":
			return [[0.30, 0.31, 0.206, 0.224], [0.215, 0.25, 0.240, 0.430]]
		"bucket":
			return [[0.28, 0.34, 0.1925, 0.2375], [0.19, 0.25, 0.218, 0.338]]
		"beanie":
			return [[0.275, 0.275, 0.19, 0.33], [0.052, 0.052, 0.283, 0.387]]
	return []

func run() -> void:
	var world := Node3D.new(); root.add_child(world)
	actor = preload("res://src/player/character.gd").new()
	world.add_child(actor); actor.build()
	actor.set_process(false); actor.set_physics_process(false)
	actor._reset_action_pose()
	var worst_overall := 0
	for hat in ["fedora", "bucket", "beanie"]:
		var solids := hat_solids(hat)
		for option in Catalog.options("hair_style"):
			var style: String = option.id
			var morphs: Dictionary = Catalog.morph_defaults()
			morphs.merge({"hair_length": 1.0, "hair_volume": 1.0, "hair_sweep": 1.0}, true)
			actor.apply_avatar(Support.profile({"hair_style": style, "hat": hat, "hair_accessory": "none"}, morphs))
			var head: Node3D = actor.head_pivot.get_node("AvatarHead")
			var hat_node: Node3D = actor.hat
			# head space -> hat-local metres, using the real mounted transforms.
			var to_hat := hat_node.global_transform.affine_inverse() * head.global_transform
			var samples := 0
			var above := 0
			var top_y := -INF
			var top_local := Vector3.ZERO
			for mesh in Support.meshes(head, "hair"):
				for p in Support.points(mesh, head, true):
					samples += 1
					var local := to_hat * p
					# Outside every solid means it is visibly poking out.
					var inside := false
					for solid in solids:
						var radius := lerpf(float(solid[1]), float(solid[0]),
							clampf((local.y - float(solid[2])) / (float(solid[3]) - float(solid[2])), 0.0, 1.0))
						if local.y > float(solid[2]) and local.y < float(solid[3]) \
							and Vector2(local.x, local.z).length() < radius:
							inside = true
							break
					if inside:
						continue
					# Count only what rises above the crown of the hat body.
					var crown := 0.43 if hat == "fedora" else (0.338 if hat == "bucket" else 0.33)
					if local.y > crown and Vector2(local.x, local.z).length() < 0.26:
						above += 1
						if local.y > top_y:
							top_y = local.y
							top_local = local
			worst_overall = maxi(worst_overall, above)
			print("[hat-fit] %-7s %-10s samples=%-5d above_crown=%-4d top_hat_y=%.4f top_xyz=(%.3f,%.3f,%.3f)" % [
				hat, style, samples, above, top_y if above > 0 else 0.0,
				top_local.x, top_local.y, top_local.z])
	print("[hat-fit] worst above_crown=%d" % worst_overall)
	quit(0)
