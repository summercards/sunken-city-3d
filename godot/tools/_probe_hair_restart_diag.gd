extends SceneTree
## One-off: diagnose why a cold start reads the save file but the in-memory
## profile stays at defaults.
var main: Node

func _init() -> void: call_deferred("run")

func run() -> void:
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	main._autosave_on = false
	for i in 12:
		await process_frame
		if main.avatar_profile.query().completed: break
	print("[diag] after ready: completed=", main.avatar_profile.query().completed,
		" protected=", main._save_protected, " path=", main._save_path)
	var doc: Dictionary = preload("res://src/save/save_game.gd").read_recoverable(
		main._save_path, main.save_registry, Callable(main, "_repair_world_pose"))
	print("[diag] read_recoverable ok=", doc.get("ok", false), " reason=", doc.get("reason", ""),
		" repaired=", doc.get("repaired", false))
	if doc.get("ok", false):
		var snap: Dictionary = doc.get("snapshot", {})
		print("[diag] snapshot profile=", JSON.stringify(snap.get("profile", {})))
		var validation: Dictionary = preload("res://src/save/save_game.gd").Schema.validate_result(snap)
		print("[diag] schema ok=", validation.get("ok", false), " reason=", validation.get("reason", ""))
		var res: Dictionary = preload("res://src/save/save_game.gd").restore(main, snap)
		print("[diag] restore ok=", res.get("ok", false), " reason=", res.get("reason", ""))
	print("[diag] final profile=", JSON.stringify(main.avatar_profile.query().appearance))
	quit(0)
