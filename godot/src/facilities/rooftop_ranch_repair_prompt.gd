@tool
extends "res://src/interaction/interactable.gd"

@export var repair_area: StringName

var manage: Callable

func can_interact() -> bool:
	if Engine.is_editor_hint(): return false
	if manage.is_valid(): return true
	return get_parent().get_parent().can_repair(repair_area)

func interact(_actor: Node3D) -> Dictionary:
	if manage.is_valid(): return manage.call()
	get_parent().get_parent().play_repair(repair_area)
	return {}
