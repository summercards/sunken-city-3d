extends SceneTree
## One-off: prove the new hair style IDs survive a cold process restart.
## test_avatar_restart.gd asserts before main._ready finishes its awaited load,
## so this waits for the load to land before reading the restored profile.
var main: Node
var checks := 0
var failures := 0

func _init() -> void: call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print("[hair-restart] ", "PASS " if ok else "FAIL ", label)

func run() -> void:
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	main._autosave_on = false
	# main._ready awaits two frames before load_game(); give it room.
	for i in 12:
		await process_frame
		if main.avatar_profile.query().completed: break
	var p: Dictionary = main.avatar_profile.query()
	print("[hair-restart] profile=", JSON.stringify(p.appearance))
	check(p.completed and p.name == "海风小满", "cold startup restores completed Chinese name")
	check(p.appearance.hair_style == "twin_buns", "cold startup restores new imported hair style id")
	check(main.player.get_meta("avatar_appearance").hair_style == "twin_buns", "actor renders restored imported hair style")
	var hair: Dictionary = main.player.avatar_geometry_report().hair
	print("[hair-restart] hair=", JSON.stringify(hair))
	check(hair.style == "twin_buns" and float(hair.minimum_skull_q) >= 0.97, "restored hair sits outside the skull")
	print("[hair-restart] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
