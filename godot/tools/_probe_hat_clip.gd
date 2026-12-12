extends SceneTree
## One-off: reproduce the hat clip test on the CPU and report what survives, so
## the shader's two thresholds are chosen from measurements instead of from
## looking at renders. The shader discards a fragment when
##   y > ceiling_y  OR  (y > floor_y AND r < radius)
## so "survivors" here are exactly the samples the renderer still draws.
const Support = preload("res://tests/avatar_customization_support.gd")
const Catalog = preload("res://src/avatar/avatar_catalog.gd")

## Same numbers as avatar_hair.HAT_COLUMN.
const HAT_COLUMN := {
	"fedora": {"floor_y": 0.1742, "radius": 0.310, "ceiling_y": 0.1922},
	"bucket": {"floor_y": 0.1607, "radius": 0.340, "ceiling_y": 0.2057},
	"beanie": {"floor_y": 0.1095, "radius": 0.279, "ceiling_y": 0.1695},
}

var actor

func _init() -> void: call_deferred("run")

func run() -> void:
	var world := Node3D.new(); root.add_child(world)
	actor = preload("res://src/player/character.gd").new()
	world.add_child(actor); actor.build()
	actor.set_process(false); actor.set_physics_process(false)
	actor._reset_action_pose()
	for hat in HAT_COLUMN:
		var column: Dictionary = HAT_COLUMN[hat]
		for option in Catalog.options("hair_style"):
			var style: String = option.id
			var morphs: Dictionary = Catalog.morph_defaults()
			morphs.merge({"hair_length": 1.0, "hair_volume": 1.0, "hair_sweep": 1.0}, true)
			actor.apply_avatar(Support.profile({"hair_style": style, "hat": hat, "hair_accessory": "none"}, morphs))
			var head: Node3D = actor.head_pivot.get_node("AvatarHead")
			var to_hat: Transform3D = actor.hat.global_transform.affine_inverse() * head.global_transform
			var total := 0
			var survivors := 0
			var highest := -INF
			var widest := 0.0
			var highest_at := Vector3.ZERO
			for mesh in Support.meshes(head, "hair"):
				for p in Support.points(mesh, head, true):
					total += 1
					var r := Vector2(p.x, p.z).length()
					if p.y > float(column.ceiling_y) or (p.y > float(column.floor_y) and r < float(column.radius)):
						continue
					survivors += 1
					if p.y > highest:
						highest = p.y
						highest_at = p
					widest = maxf(widest, r)
			# The hat's own solids, for reference: what does a survivor overlap?
			var crown_top := 0.3982 if hat == "fedora" else (0.3062 if hat == "bucket" else 0.3095)
			print("[hat-clip] %-7s %-10s total=%-5d survivors=%-5d highest_y=%.4f widest_r=%.3f above_crown=%s at=(%.3f,%.3f,%.3f)" % [
				hat, style, total, survivors, highest if survivors > 0 else 0.0, widest,
				str(highest > crown_top), highest_at.x, highest_at.y, highest_at.z])
	quit(0)
